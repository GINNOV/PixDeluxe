import AppKit
import CoreGraphics
import Foundation

enum TestImageFormat {
    case png
    case jpeg

    var fileExtension: String {
        switch self {
        case .png:
            "png"
        case .jpeg:
            "jpg"
        }
    }

    var bitmapType: NSBitmapImageRep.FileType {
        switch self {
        case .png:
            .png
        case .jpeg:
            .jpeg
        }
    }
}

struct TestRGB: Equatable {
    let r: UInt8
    let g: UInt8
    let b: UInt8

    func maxChannelDistance(to other: TestRGB) -> Int {
        max(
            abs(Int(r) - Int(other.r)),
            abs(Int(g) - Int(other.g)),
            abs(Int(b) - Int(other.b))
        )
    }
}

enum TestImageFactory {
    static func writeImage(
        named name: String,
        format: TestImageFormat,
        to directory: URL
    ) throws -> URL {
        let width = 16
        let height = 8
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: width * 4,
            bitsPerPixel: 32
        ), let pixels = bitmap.bitmapData else {
            throw TestFixtureError.bitmapCreationFailed
        }

        for y in 0..<height {
            for x in 0..<width {
                let value: UInt8 = (x + y).isMultiple(of: 2) ? 255 : 0
                let offset = y * bitmap.bytesPerRow + x * 4
                pixels[offset] = value
                pixels[offset + 1] = value
                pixels[offset + 2] = value
                pixels[offset + 3] = 255
            }
        }

        guard let data = bitmap.representation(
            using: format.bitmapType,
            properties: format == .jpeg ? [.compressionFactor: 0.9] : [:]
        ) else {
            throw TestFixtureError.encodingFailed
        }

        let url = directory
            .appendingPathComponent(name)
            .appendingPathExtension(format.fileExtension)
        try data.write(to: url, options: .atomic)
        return url
    }

    static func writeColorGridImage(
        named name: String,
        format: TestImageFormat,
        columns: Int,
        rows: Int,
        cellSize: Int,
        colors: [TestRGB],
        to directory: URL
    ) throws -> URL {
        precondition(colors.count == columns * rows, "Color count must equal columns * rows")
        let width = columns * cellSize
        let height = rows * cellSize

        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: width * 4,
            bitsPerPixel: 32
        ), let pixels = bitmap.bitmapData else {
            throw TestFixtureError.bitmapCreationFailed
        }

        for row in 0..<rows {
            for col in 0..<columns {
                let color = colors[row * columns + col]
                for dy in 0..<cellSize {
                    let y = row * cellSize + dy
                    for dx in 0..<cellSize {
                        let x = col * cellSize + dx
                        let offset = y * bitmap.bytesPerRow + x * 4
                        pixels[offset] = color.r
                        pixels[offset + 1] = color.g
                        pixels[offset + 2] = color.b
                        pixels[offset + 3] = 255
                    }
                }
            }
        }

        guard let data = bitmap.representation(
            using: format.bitmapType,
            properties: format == .jpeg ? [.compressionFactor: 0.98] : [:]
        ) else {
            throw TestFixtureError.encodingFailed
        }

        let url = directory
            .appendingPathComponent(name)
            .appendingPathExtension(format.fileExtension)
        try data.write(to: url, options: .atomic)
        return url
    }

    static func rgbaBytes(from cgImage: CGImage) throws -> [UInt8] {
        let width = cgImage.width
        let height = cgImage.height
        let bytesPerRow = width * 4
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        let drawn = buffer.withUnsafeMutableBytes { rawBuffer -> Bool in
            guard let baseAddress = rawBuffer.baseAddress,
                  let context = CGContext(
                      data: baseAddress,
                      width: width,
                      height: height,
                      bitsPerComponent: 8,
                      bytesPerRow: bytesPerRow,
                      space: colorSpace,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                return false
            }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }

        guard drawn else {
            throw TestFixtureError.bitmapCreationFailed
        }
        return buffer
    }

    static func pixel(in rgba: [UInt8], width: Int, x: Int, y: Int) -> TestRGB {
        let offset = (y * width + x) * 4
        return TestRGB(r: rgba[offset], g: rgba[offset + 1], b: rgba[offset + 2])
    }
}

enum TestFixtureError: Error {
    case bitmapCreationFailed
    case encodingFailed
}
