//
//  ImageConverter.swift
//  PixDeluxe
//
//  Created by Engineer on 6/1/24.
//

import AppKit
import ImageIO
import OSLog
import UniformTypeIdentifiers

enum ImageConversionError: LocalizedError {
    case invalidPlaneCount(Int)
    case imageLoadFailed(URL)
    case unsupportedImageDimensions(URL, width: Int, height: Int)
    case quantizationFailed(URL)

    var errorDescription: String? {
        switch self {
        case .invalidPlaneCount(let count):
            return "Only 1–8 bitplanes are supported (received \(count))."
        case .imageLoadFailed(let url):
            return "Could not load \(url.lastPathComponent) as an image."
        case .unsupportedImageDimensions(let url, let width, let height):
            return "Could not convert \(url.lastPathComponent): dimensions \(width)×\(height) are outside the supported 1–\(UInt16.max) range."
        case .quantizationFailed(let url):
            return "Could not quantize \(url.lastPathComponent)."
        }
    }
}

private enum ImageExportError: LocalizedError {
    case unsupportedFormat(String)
    case encodingFailed(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext):
            return "Unsupported export format “\(ext)”."
        case .encodingFailed(let ext):
            return "Could not encode the image as \(ext.uppercased())."
        }
    }
}

struct RGBColor: Equatable, Hashable, Sendable {
    let r: UInt8
    let g: UInt8
    let b: UInt8
}

struct ColorBucket {
    let colors: [RGBColor]

    var channelRanges: (r: Int, g: Int, b: Int) {
        guard let first = colors.first else {
            return (0, 0, 0)
        }

        var minR = first.r
        var maxR = first.r
        var minG = first.g
        var maxG = first.g
        var minB = first.b
        var maxB = first.b

        for color in colors {
            if color.r < minR { minR = color.r }
            if color.r > maxR { maxR = color.r }
            if color.g < minG { minG = color.g }
            if color.g > maxG { maxG = color.g }
            if color.b < minB { minB = color.b }
            if color.b > maxB { maxB = color.b }
        }

        return (Int(maxR) - Int(minR), Int(maxG) - Int(minG), Int(maxB) - Int(minB))
    }

    var range: Int {
        let ranges = channelRanges
        return max(ranges.r, ranges.g, ranges.b)
    }

    var averageColor: RGBColor {
        guard !colors.isEmpty else {
            return RGBColor(r: 0, g: 0, b: 0)
        }

        var sumR = 0
        var sumG = 0
        var sumB = 0
        for color in colors {
            sumR += Int(color.r)
            sumG += Int(color.g)
            sumB += Int(color.b)
        }

        let count = Double(colors.count)
        let r = UInt8(clamping: Int((Double(sumR) / count).rounded()))
        let g = UInt8(clamping: Int((Double(sumG) / count).rounded()))
        let b = UInt8(clamping: Int((Double(sumB) / count).rounded()))
        return RGBColor(r: r, g: g, b: b)
    }
}

final class ImageConverter: Sendable {
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.theblifemovement.PixDeluxe",
        category: "ImageConverter"
    )

    func export(cgImage: CGImage, fileExtension: String, suggestedFileName: String? = nil) {
        Task { @MainActor in
            let normalizedExtension = fileExtension.lowercased()
            let fileType: NSBitmapImageRep.FileType
            switch normalizedExtension {
            case "png":
                fileType = .png
            case "jpg", "jpeg":
                fileType = .jpeg
            default:
                let error = ImageExportError.unsupportedFormat(fileExtension)
                Self.logger.error("Export failed: \(error.localizedDescription, privacy: .public)")
                Self.presentExportError(message: error.localizedDescription)
                return
            }

            let savePanel = NSSavePanel()
            if let type = UTType(filenameExtension: normalizedExtension) {
                savePanel.allowedContentTypes = [type]
            }
            savePanel.canCreateDirectories = true
            savePanel.nameFieldStringValue = Self.sanitizedBaseName(from: suggestedFileName)

            guard savePanel.runModal() == .OK, let url = savePanel.url else {
                Self.logger.debug("Export cancelled by user.")
                return
            }

            let exportResult: Result<Void, Error> = await Task.detached(priority: .userInitiated) {
                let bitmap = NSBitmapImageRep(cgImage: cgImage)
                guard let data = bitmap.representation(using: fileType, properties: [:]) else {
                    return .failure(ImageExportError.encodingFailed(normalizedExtension))
                }

                do {
                    try data.write(to: url, options: .atomic)
                    return .success(())
                } catch {
                    return .failure(error)
                }
            }.value

            switch exportResult {
            case .success:
                Self.logger.info("Exported image to \(url.lastPathComponent, privacy: .public)")
            case .failure(let error):
                Self.logger.error("Export failed: \(error.localizedDescription, privacy: .public)")
                Self.presentExportError(message: error.localizedDescription)
            }
        }
    }

    func convert(url: URL, nPlanes: Int, outputURL: URL) async throws {
        guard (1...8).contains(nPlanes) else {
            throw ImageConversionError.invalidPlaneCount(nPlanes)
        }

        try Task.checkCancellation()
        Self.logger.debug("Starting conversion of \(url.lastPathComponent, privacy: .public) with \(nPlanes) bitplanes")

        let cgImage = try loadCGImage(from: url)
        let numColors = 1 << nPlanes

        let (indexedPixels, palette, width, height) = try quantize(
            cgImage: cgImage,
            url: url,
            numberOfColors: numColors
        )

        try Task.checkCancellation()
        try createIFFFile(
            indexedPixels: indexedPixels,
            palette: palette,
            width: width,
            height: height,
            nPlanes: nPlanes,
            outputURL: outputURL
        )

        Self.logger.info("Converted \(url.lastPathComponent, privacy: .public) -> \(outputURL.lastPathComponent, privacy: .public)")
    }

    private func loadCGImage(from url: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ImageConversionError.imageLoadFailed(url)
        }
        return cgImage
    }

    private func quantize(
        cgImage: CGImage,
        url: URL,
        numberOfColors: Int
    ) throws -> (indexedPixels: [UInt8], palette: [RGBColor], width: Int, height: Int) {
        let width = cgImage.width
        let height = cgImage.height

        guard width > 0, height > 0,
              width <= Int(UInt16.max), height <= Int(UInt16.max) else {
            throw ImageConversionError.unsupportedImageDimensions(url, width: width, height: height)
        }

        let bpp = 4
        let (bpr, bprOverflow) = width.multipliedReportingOverflow(by: bpp)
        let (totalBytes, totalOverflow) = height.multipliedReportingOverflow(by: bpr)
        guard !bprOverflow, !totalOverflow else {
            throw ImageConversionError.unsupportedImageDimensions(url, width: width, height: height)
        }

        var pixelData = [UInt8](repeating: 0, count: totalBytes)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let didDraw = pixelData.withUnsafeMutableBytes { rawBuffer -> Bool in
            guard let baseAddress = rawBuffer.baseAddress,
                  let ctx = CGContext(
                      data: baseAddress,
                      width: width,
                      height: height,
                      bitsPerComponent: 8,
                      bytesPerRow: bpr,
                      space: colorSpace,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                return false
            }
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }

        guard didDraw else {
            throw ImageConversionError.quantizationFailed(url)
        }

        let pixelCount = width * height
        var pixels = [RGBColor]()
        pixels.reserveCapacity(pixelCount)
        for offset in stride(from: 0, to: totalBytes, by: bpp) {
            pixels.append(
                RGBColor(
                    r: pixelData[offset],
                    g: pixelData[offset + 1],
                    b: pixelData[offset + 2]
                )
            )
        }

        Self.logger.debug("Extracted \(pixels.count) pixels from \(url.lastPathComponent, privacy: .public)")

        let sampled: [RGBColor]
        if pixels.count > 4096 {
            let sampleStride = max(1, pixels.count / 4096)
            sampled = Swift.stride(from: 0, to: pixels.count, by: sampleStride)
                .prefix(4096)
                .map { pixels[$0] }
        } else {
            sampled = pixels
        }

        let palette = try medianCutQuantization(pixels: sampled, numberOfColors: numberOfColors)

        var indexed = [UInt8]()
        indexed.reserveCapacity(pixels.count)
        for (index, color) in pixels.enumerated() {
            if index.isMultiple(of: 4096) {
                try Task.checkCancellation()
            }
            indexed.append(findNearestColorIndex(pixel: color, palette: palette))
        }

        Self.logger.debug("Quantized \(url.lastPathComponent, privacy: .public) into \(palette.count) colors")
        return (indexed, palette, width, height)
    }

    private func medianCutQuantization(pixels: [RGBColor], numberOfColors: Int) throws -> [RGBColor] {
        guard !pixels.isEmpty else {
            return [RGBColor(r: 0, g: 0, b: 0)]
        }

        var buckets: [ColorBucket] = [ColorBucket(colors: pixels)]
        while buckets.count < numberOfColors {
            try Task.checkCancellation()
            var bestIndex: Int?
            var bestRange = 0
            for (index, bucket) in buckets.enumerated() where bucket.colors.count > 1 {
                let bucketRange = bucket.range
                if bucketRange > bestRange {
                    bestRange = bucketRange
                    bestIndex = index
                }
            }
            guard let indexToSplit = bestIndex else { break }
            let (b1, b2) = splitBucket(buckets[indexToSplit])
            buckets[indexToSplit] = b1
            buckets.append(b2)
        }
        return buckets.map(\.averageColor)
    }

    private func splitBucket(_ bucket: ColorBucket) -> (ColorBucket, ColorBucket) {
        let colors = bucket.colors
        let ranges = bucket.channelRanges

        let sorted: [RGBColor]
        if ranges.r >= ranges.g && ranges.r >= ranges.b {
            sorted = colors.sorted { $0.r < $1.r }
        } else if ranges.g >= ranges.b {
            sorted = colors.sorted { $0.g < $1.g }
        } else {
            sorted = colors.sorted { $0.b < $1.b }
        }

        let mid = sorted.count / 2
        return (
            ColorBucket(colors: Array(sorted[..<mid])),
            ColorBucket(colors: Array(sorted[mid...]))
        )
    }

    private func findNearestColorIndex(pixel: RGBColor, palette: [RGBColor]) -> UInt8 {
        var best = 0
        var bestDist = Int.max
        let pr = Int(pixel.r)
        let pg = Int(pixel.g)
        let pb = Int(pixel.b)

        for (index, candidate) in palette.enumerated() {
            let dr = pr - Int(candidate.r)
            let dg = pg - Int(candidate.g)
            let db = pb - Int(candidate.b)
            let dist = dr * dr + dg * dg + db * db
            if dist < bestDist {
                bestDist = dist
                best = index
                if dist == 0 { break }
            }
        }
        return UInt8(best)
    }

    private static func convertToBitPlanes(indexedPixels: [UInt8], width: Int, height: Int, nPlanes: Int) -> Data {
        let bytesPerRow = ((width + 15) / 16) * 2
        let totalSize = bytesPerRow * height * nPlanes
        var planar = Data(count: totalSize)

        for y in 0..<height {
            for x in 0..<width {
                let color = indexedPixels[y * width + x]
                for plane in 0..<nPlanes {
                    let bit = (color >> plane) & 1
                    let byteIndex = (y * nPlanes + plane) * bytesPerRow + (x / 8)
                    let mask = UInt8(1 << (7 - (x % 8)))
                    if bit == 1 {
                        planar[byteIndex] |= mask
                    }
                }
            }
        }
        return planar
    }

    static func encodeILBM(
        indexedPixels: [UInt8],
        palette: [RGBColor],
        width: Int,
        height: Int,
        nPlanes: Int
    ) throws -> Data {
        guard (1...8).contains(nPlanes) else {
            throw ImageConversionError.invalidPlaneCount(nPlanes)
        }
        guard width > 0, height > 0,
              width <= Int(UInt16.max), height <= Int(UInt16.max) else {
            throw ImageConversionError.unsupportedImageDimensions(
                URL(fileURLWithPath: "Untitled.iff"),
                width: width,
                height: height
            )
        }
        let (pixelCount, pixelOverflow) = width.multipliedReportingOverflow(by: height)
        guard !pixelOverflow, indexedPixels.count == pixelCount, !palette.isEmpty else {
            throw ImageConversionError.quantizationFailed(URL(fileURLWithPath: "Untitled.iff"))
        }

        let maxColors = 1 << nPlanes
        var normalizedPalette = Array(palette.prefix(maxColors))
        if normalizedPalette.count < maxColors {
            normalizedPalette.append(contentsOf: repeatElement(RGBColor(r: 0, g: 0, b: 0), count: maxColors - normalizedPalette.count))
        }

        let planarData = convertToBitPlanes(
            indexedPixels: indexedPixels,
            width: width,
            height: height,
            nPlanes: nPlanes
        )

        let pageWidth = min(width, Int(Int16.max))
        let pageHeight = min(height, Int(Int16.max))

        var data = Data()
        data.append(contentsOf: "FORM".utf8)
        let sizeOffset = data.count
        data.append(contentsOf: [0, 0, 0, 0])
        data.append(contentsOf: "ILBM".utf8)

        // BMHD
        data.append(contentsOf: "BMHD".utf8)
        data.append(contentsOf: [0, 0, 0, 20])
        data.append(contentsOf: [
            UInt8((width >> 8) & 0xFF), UInt8(width & 0xFF),
            UInt8((height >> 8) & 0xFF), UInt8(height & 0xFF),
            0, 0, 0, 0,
            UInt8(nPlanes), 0, 0, 0,
            0, 0, 1, 1,
            UInt8((pageWidth >> 8) & 0xFF), UInt8(pageWidth & 0xFF),
            UInt8((pageHeight >> 8) & 0xFF), UInt8(pageHeight & 0xFF)
        ])

        // CMAP
        data.append(contentsOf: "CMAP".utf8)
        var cmap = [UInt8]()
        cmap.reserveCapacity(normalizedPalette.count * 3)
        for color in normalizedPalette {
            cmap.append(color.r)
            cmap.append(color.g)
            cmap.append(color.b)
        }
        let cmapLen = cmap.count
        data.append(contentsOf: [
            UInt8((cmapLen >> 24) & 0xFF), UInt8((cmapLen >> 16) & 0xFF),
            UInt8((cmapLen >> 8) & 0xFF), UInt8(cmapLen & 0xFF)
        ])
        data.append(contentsOf: cmap)
        if cmapLen % 2 == 1 { data.append(0) }

        // BODY
        data.append(contentsOf: "BODY".utf8)
        let bodySize = planarData.count
        data.append(contentsOf: [
            UInt8((bodySize >> 24) & 0xFF), UInt8((bodySize >> 16) & 0xFF),
            UInt8((bodySize >> 8) & 0xFF), UInt8(bodySize & 0xFF)
        ])
        data.append(planarData)
        if bodySize % 2 == 1 { data.append(0) }

        // FORM size
        let finalSize = data.count - 8
        data.replaceSubrange(sizeOffset..<(sizeOffset + 4), with: [
            UInt8((finalSize >> 24) & 0xFF), UInt8((finalSize >> 16) & 0xFF),
            UInt8((finalSize >> 8) & 0xFF), UInt8(finalSize & 0xFF)
        ])

        return data
    }

    private func createIFFFile(
        indexedPixels: [UInt8],
        palette: [RGBColor],
        width: Int,
        height: Int,
        nPlanes: Int,
        outputURL: URL
    ) throws {
        let data = try Self.encodeILBM(
            indexedPixels: indexedPixels,
            palette: palette,
            width: width,
            height: height,
            nPlanes: nPlanes
        )

        try data.write(to: outputURL, options: .atomic)
        Self.logger.debug("Wrote \(data.count) bytes to \(outputURL.lastPathComponent, privacy: .public)")
    }

    private static func sanitizedBaseName(from suggestedFileName: String?) -> String {
        guard let raw = suggestedFileName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return "Untitled"
        }

        let lastComponent = URL(fileURLWithPath: raw).lastPathComponent
        let withoutExtension = (lastComponent as NSString).deletingPathExtension
        let sanitized = withoutExtension
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))

        return sanitized.isEmpty ? "Untitled" : sanitized
    }

    @MainActor
    private static func presentExportError(message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Export Failed"
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
