import CoreGraphics
import Foundation
import Testing
@testable import PixDeluxe

struct ImageConverterTests {
    private static let fourColors: [TestRGB] = [
        TestRGB(r: 255, g: 0, b: 0),     // Red
        TestRGB(r: 0, g: 255, b: 0),     // Green
        TestRGB(r: 0, g: 0, b: 255),     // Blue
        TestRGB(r: 255, g: 255, b: 255), // White
    ]

    private static let sixteenColors: [TestRGB] = [
        TestRGB(r: 0, g: 0, b: 0),
        TestRGB(r: 255, g: 255, b: 255),
        TestRGB(r: 220, g: 20, b: 20),
        TestRGB(r: 20, g: 200, b: 20),
        TestRGB(r: 20, g: 40, b: 220),
        TestRGB(r: 230, g: 220, b: 20),
        TestRGB(r: 20, g: 210, b: 210),
        TestRGB(r: 210, g: 20, b: 210),
        TestRGB(r: 128, g: 128, b: 128),
        TestRGB(r: 230, g: 120, b: 20),
        TestRGB(r: 120, g: 20, b: 20),
        TestRGB(r: 20, g: 110, b: 20),
        TestRGB(r: 20, g: 20, b: 120),
        TestRGB(r: 130, g: 120, b: 20),
        TestRGB(r: 20, g: 120, b: 130),
        TestRGB(r: 140, g: 40, b: 140),
    ]

    @Test("PNG conversion produces a readable IFF")
    func pngConversionProducesReadableIFF() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let inputURL = try TestImageFactory.writeImage(
            named: "source",
            format: .png,
            to: directory
        )
        let outputURL = directory.appendingPathComponent("source.iff")

        try await ImageConverter().convert(
            url: inputURL,
            nPlanes: 2,
            outputURL: outputURL
        )

        let parseResult = try parseWithProductionReader(outputURL)
        let parsed = try #require(parseResult)
        #expect(parsed.cgImage.width == 16)
        #expect(parsed.cgImage.height == 8)
        #expect(parsed.details.depth == 2)
    }

    @Test("JPEG conversion produces a readable IFF")
    func jpegConversionProducesReadableIFF() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let inputURL = try TestImageFactory.writeImage(
            named: "photo",
            format: .jpeg,
            to: directory
        )
        let outputURL = directory.appendingPathComponent("photo.iff")

        try await ImageConverter().convert(
            url: inputURL,
            nPlanes: 4,
            outputURL: outputURL
        )

        let parseResult = try parseWithProductionReader(outputURL)
        let parsed = try #require(parseResult)
        #expect(parsed.details.depth == 4)
        #expect(parsed.cgImage.width == 16)
        #expect(parsed.cgImage.height == 8)
    }

    @Test("4-color (2-plane) PNG round-trip preserves decoded RGB pixel values")
    func fourColorPNGRoundTripPreservesPixels() async throws {
        try await assertColorGridRoundTrip(
            format: .png,
            columns: 2,
            rows: 2,
            cellSize: 8,
            nPlanes: 2,
            colors: Self.fourColors,
            maxChannelTolerance: 2
        )
    }

    @Test("4-color (2-plane) JPEG round-trip preserves decoded RGB pixel values")
    func fourColorJPEGRoundTripPreservesPixels() async throws {
        try await assertColorGridRoundTrip(
            format: .jpeg,
            columns: 2,
            rows: 2,
            cellSize: 16,
            nPlanes: 2,
            colors: Self.fourColors,
            maxChannelTolerance: 24
        )
    }

    @Test("16-color (4-plane) PNG round-trip preserves decoded RGB pixel values")
    func sixteenColorPNGRoundTripPreservesPixels() async throws {
        try await assertColorGridRoundTrip(
            format: .png,
            columns: 4,
            rows: 4,
            cellSize: 8,
            nPlanes: 4,
            colors: Self.sixteenColors,
            maxChannelTolerance: 2
        )
    }

    @Test("16-color (4-plane) JPEG round-trip preserves decoded RGB pixel values")
    func sixteenColorJPEGRoundTripPreservesPixels() async throws {
        try await assertColorGridRoundTrip(
            format: .jpeg,
            columns: 4,
            rows: 4,
            cellSize: 16,
            nPlanes: 4,
            colors: Self.sixteenColors,
            maxChannelTolerance: 30
        )
    }

    @Test(
        "Supported bitplane boundaries are preserved in the IFF header",
        arguments: [1, 8]
    )
    func supportedBitplaneBoundaries(nPlanes: Int) async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let inputURL = try TestImageFactory.writeImage(
            named: "boundary-\(nPlanes)",
            format: .png,
            to: directory
        )
        let outputURL = directory.appendingPathComponent("boundary.iff")

        try await ImageConverter().convert(
            url: inputURL,
            nPlanes: nPlanes,
            outputURL: outputURL
        )

        let parseResult = try parseWithProductionReader(outputURL)
        let parsed = try #require(parseResult)
        #expect(parsed.details.depth == nPlanes)
    }

    private func assertColorGridRoundTrip(
        format: TestImageFormat,
        columns: Int,
        rows: Int,
        cellSize: Int,
        nPlanes: Int,
        colors: [TestRGB],
        maxChannelTolerance: Int
    ) async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let inputURL = try TestImageFactory.writeColorGridImage(
            named: "grid-\(colors.count)-\(format.fileExtension)",
            format: format,
            columns: columns,
            rows: rows,
            cellSize: cellSize,
            colors: colors,
            to: directory
        )
        let outputURL = directory.appendingPathComponent("grid.iff")

        try await ImageConverter().convert(
            url: inputURL,
            nPlanes: nPlanes,
            outputURL: outputURL
        )

        let parsed = try #require(try parseWithProductionReader(outputURL))
        let expectedWidth = columns * cellSize
        let expectedHeight = rows * cellSize

        #expect(parsed.cgImage.width == expectedWidth)
        #expect(parsed.cgImage.height == expectedHeight)
        #expect(parsed.details.depth == nPlanes)
        #expect(parsed.details.pageDimensions == "\(expectedWidth)x\(expectedHeight)")

        let chunky = try #require(parsed.chunkyData)
        #expect(chunky.count == expectedWidth * expectedHeight)

        let rgba = try TestImageFactory.rgbaBytes(from: parsed.cgImage)
        for row in 0..<rows {
            for col in 0..<columns {
                let sampleX = col * cellSize + cellSize / 2
                let sampleY = row * cellSize + cellSize / 2
                let actual = TestImageFactory.pixel(in: rgba, width: expectedWidth, x: sampleX, y: sampleY)
                let expected = colors[row * columns + col]
                let distance = actual.maxChannelDistance(to: expected)
                #expect(
                    distance <= maxChannelTolerance,
                    "Cell (\(col),\(row)) expected \(expected) but decoded \(actual) (distance \(distance) > \(maxChannelTolerance))"
                )
            }
        }
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PixDeluxeTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true
        )
        return url
    }

    private func parseWithProductionReader(_ url: URL) throws -> IFFWrapper.ParseResult? {
        try IFFWrapper().parse(
            data: Data(contentsOf: url),
            fileURL: url
        )
    }
}
