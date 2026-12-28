import Foundation
import Testing
@testable import PixDeluxe

struct IFFWrapperTests {
    @Test("Decodes big-endian page dimensions, CAMG viewport mode, metadata, and chunky data")
    func decodesMetadataViewportModeAndChunkyHexdump() throws {
        // 8x2, 2-plane (4-color) ILBM with asymmetric big-endian page size (320x200) and HAM CAMG (0x00000800)
        // Row 0 indices: [0, 1, 2, 3, 0, 1, 2, 3]
        //   plane 0 bits: 01010101 = 0x55
        //   plane 1 bits: 00110011 = 0x33
        // Row 1 indices: [3, 2, 1, 0, 3, 2, 1, 0]
        //   plane 0 bits: 10101010 = 0xAA
        //   plane 1 bits: 11001100 = 0xCC
        // Note: ILBM row stride is word-aligned (2 bytes per row for width 8).
        let body: [UInt8] = [
            0x55, 0x00, // row 0, plane 0
            0x33, 0x00, // row 0, plane 1
            0xAA, 0x00, // row 1, plane 0
            0xCC, 0x00, // row 1, plane 1
        ]
        let cmap: [UInt8] = [
            0, 0, 0,       // index 0: black
            255, 0, 0,     // index 1: red
            0, 255, 0,     // index 2: green
            0, 0, 255,     // index 3: blue
        ]
        let data = makeSyntheticILBM(
            width: 8,
            height: 2,
            depth: 2,
            xAspect: 10,
            yAspect: 11,
            pageWidth: 320,
            pageHeight: 200,
            camgViewMode: 0x00000800,
            cmap: cmap,
            body: body
        )

        let url = URL(fileURLWithPath: "/tmp/sample-ham.iff")
        let parsed = try #require(IFFWrapper().parse(data: data, fileURL: url))

        #expect(parsed.details.fileName == "sample-ham.iff")
        #expect(parsed.details.width == 8)
        #expect(parsed.details.height == 2)
        #expect(parsed.details.depth == 2)
        #expect(parsed.details.colors == 4)
        #expect(parsed.details.compression == "None")
        #expect(parsed.details.masking == "None")
        #expect(parsed.details.aspectRatio == "10:11")
        #expect(parsed.details.pageDimensions == "320x200")
        #expect(parsed.details.viewportMode == "0x00000800")
        #expect(parsed.details.formType == "ILBM")
        #expect(parsed.details.hasCMAP == true)

        let chunky = try #require(parsed.chunkyData)
        #expect(chunky.count == 8 * 2)
        #expect(chunky == [0, 1, 2, 3, 0, 1, 2, 3, 3, 2, 1, 0, 3, 2, 1, 0])

        let hexdump = HexdumpGenerator.format(data: chunky)
        #expect(!hexdump.isEmpty)
        #expect(hexdump.hasPrefix("00000000  00 01 02 03 00 01 02 03"))

        let document = try PixDeluxeDocument(data: data, filename: "sample-ham.iff")
        #expect(document.cgImage != nil)
        #expect(document.details?.fileName == "sample-ham.iff")
        #expect(document.details?.width == 8)
        #expect(document.details?.height == 2)
        #expect(document.details?.depth == 2)
        #expect(document.details?.pageDimensions == "320x200")
        #expect(document.details?.viewportMode == "0x00000800")
        #expect(document.chunkyData == chunky)
    }

    @Test(
        "Formats CAMG viewport modes verbatim instead of lace-only flag",
        arguments: [
            (UInt32(0x00000080), "0x00000080"),
            (UInt32(0x00000800), "0x00000800"),
            (UInt32(0x00008004), "0x00008004"),
        ]
    )
    func formatsCAMGViewportModes(viewMode: UInt32, expectedHex: String) throws {
        let data = makeSyntheticILBM(
            width: 8,
            height: 1,
            depth: 1,
            pageWidth: 640,
            pageHeight: 512,
            camgViewMode: viewMode,
            cmap: [0, 0, 0, 255, 255, 255],
            body: [0xF0, 0x00]
        )

        let parsed = try #require(
            IFFWrapper().parse(data: data, fileURL: URL(fileURLWithPath: "/tmp/camg.iff"))
        )
        #expect(parsed.details.viewportMode == expectedHex)
        #expect(parsed.details.pageDimensions == "640x512")
    }

    @Test("Omitting CAMG produces nil viewportMode")
    func omittingCAMGProducesNilViewportMode() throws {
        let data = makeSyntheticILBM(
            width: 8,
            height: 1,
            depth: 1,
            pageWidth: 320,
            pageHeight: 256,
            camgViewMode: nil,
            cmap: [0, 0, 0, 255, 255, 255],
            body: [0xAA, 0x00]
        )

        let parsed = try #require(
            IFFWrapper().parse(data: data, fileURL: URL(fileURLWithPath: "/tmp/nocamg.iff"))
        )
        #expect(parsed.details.viewportMode == nil)
        #expect(parsed.details.pageDimensions == "320x256")
    }

    @Test("Malformed IFF payloads return nil from IFFWrapper and throw from PixDeluxeDocument")
    func malformedIFFPayloadsAreRejected() {
        let validBase = makeSyntheticILBM(
            width: 8,
            height: 1,
            depth: 1,
            pageWidth: 320,
            pageHeight: 200,
            camgViewMode: nil,
            cmap: [0, 0, 0, 255, 255, 255],
            body: [0xAA, 0x00]
        )

        let truncatedForm = Data(validBase.prefix(16))

        var oversizedChunk = Data("FORM".utf8)
        appendUInt32BE(&oversizedChunk, 20)
        oversizedChunk.append(contentsOf: "ILBM".utf8)
        oversizedChunk.append(contentsOf: "BMHD".utf8)
        appendUInt32BE(&oversizedChunk, 0x7FFF_FFFF)
        oversizedChunk.append(contentsOf: [UInt8](repeating: 0, count: 8))

        var truncatedCMAP = Data("FORM".utf8)
        let badCMAPPayload: Data = {
            var payload = Data("ILBM".utf8)
            payload.append(makeChunk(id: "BMHD", payload: makeBMHD(width: 8, height: 1, depth: 1, pageWidth: 8, pageHeight: 1)))
            payload.append(contentsOf: "CMAP".utf8)
            appendUInt32BE(&payload, 999) // claims 999 bytes, truncated immediately
            payload.append(contentsOf: [0xFF, 0x00])
            return payload
        }()
        appendUInt32BE(&truncatedCMAP, UInt32(badCMAPPayload.count))
        truncatedCMAP.append(badCMAPPayload)

        let zeroDimensionIFF = makeSyntheticILBM(
            width: 0,
            height: 8,
            depth: 1,
            pageWidth: 0,
            pageHeight: 8,
            camgViewMode: nil,
            cmap: [0, 0, 0, 255, 255, 255],
            body: []
        )

        let invalidDepthIFF = makeSyntheticILBM(
            width: 8,
            height: 1,
            depth: 99,
            pageWidth: 8,
            pageHeight: 1,
            camgViewMode: nil,
            cmap: [0, 0, 0, 255, 255, 255],
            body: [0xAA, 0x00]
        )

        let malformedCases: [(name: String, data: Data)] = [
            ("empty.iff", Data()),
            ("not-form.iff", Data("NOT_AN_IFF_FILE_PAYLOAD".utf8)),
            ("truncated-form.iff", truncatedForm),
            ("oversized-chunk.iff", oversizedChunk),
            ("truncated-cmap.iff", truncatedCMAP),
            ("zero-width.iff", zeroDimensionIFF),
            ("invalid-depth.iff", invalidDepthIFF),
        ]

        let wrapper = IFFWrapper()
        for testCase in malformedCases {
            let url = URL(fileURLWithPath: "/tmp/\(testCase.name)")
            #expect(
                wrapper.parse(data: testCase.data, fileURL: url) == nil,
                "Expected nil from IFFWrapper.parse for \(testCase.name)"
            )
            #expect(throws: PixDeluxeDocumentError.unreadableImage(testCase.name)) {
                _ = try PixDeluxeDocument(data: testCase.data, filename: testCase.name)
            }
        }
    }

    // MARK: - Synthetic ILBM Builders

    private func makeSyntheticILBM(
        width: UInt16,
        height: UInt16,
        depth: UInt8,
        xAspect: UInt8 = 1,
        yAspect: UInt8 = 1,
        pageWidth: Int16,
        pageHeight: Int16,
        camgViewMode: UInt32?,
        cmap: [UInt8]?,
        body: [UInt8]
    ) -> Data {
        var formBody = Data("ILBM".utf8)
        formBody.append(
            makeChunk(
                id: "BMHD",
                payload: makeBMHD(
                    width: width,
                    height: height,
                    depth: depth,
                    xAspect: xAspect,
                    yAspect: yAspect,
                    pageWidth: pageWidth,
                    pageHeight: pageHeight
                )
            )
        )
        if let cmap {
            formBody.append(makeChunk(id: "CMAP", payload: Data(cmap)))
        }
        if let camgViewMode {
            var camgPayload = Data()
            appendUInt32BE(&camgPayload, camgViewMode)
            formBody.append(makeChunk(id: "CAMG", payload: camgPayload))
        }
        formBody.append(makeChunk(id: "BODY", payload: Data(body)))

        var file = Data("FORM".utf8)
        appendUInt32BE(&file, UInt32(formBody.count))
        file.append(formBody)
        return file
    }

    private func makeBMHD(
        width: UInt16,
        height: UInt16,
        depth: UInt8,
        xAspect: UInt8 = 1,
        yAspect: UInt8 = 1,
        pageWidth: Int16,
        pageHeight: Int16
    ) -> Data {
        var data = Data()
        appendUInt16BE(&data, width)
        appendUInt16BE(&data, height)
        appendInt16BE(&data, 0) // x
        appendInt16BE(&data, 0) // y
        data.append(depth)
        data.append(0) // masking = none
        data.append(0) // compression = none
        data.append(0) // pad1
        appendUInt16BE(&data, 0) // transparentColor
        data.append(xAspect)
        data.append(yAspect)
        appendInt16BE(&data, pageWidth)
        appendInt16BE(&data, pageHeight)
        return data
    }

    private func makeChunk(id: String, payload: Data) -> Data {
        var chunk = Data(id.utf8)
        appendUInt32BE(&chunk, UInt32(payload.count))
        chunk.append(payload)
        if payload.count % 2 == 1 {
            chunk.append(0)
        }
        return chunk
    }

    private func appendUInt16BE(_ data: inout Data, _ value: UInt16) {
        var big = value.bigEndian
        withUnsafeBytes(of: &big) { data.append(contentsOf: $0) }
    }

    private func appendInt16BE(_ data: inout Data, _ value: Int16) {
        var big = value.bigEndian
        withUnsafeBytes(of: &big) { data.append(contentsOf: $0) }
    }

    private func appendUInt32BE(_ data: inout Data, _ value: UInt32) {
        var big = value.bigEndian
        withUnsafeBytes(of: &big) { data.append(contentsOf: $0) }
    }
}
