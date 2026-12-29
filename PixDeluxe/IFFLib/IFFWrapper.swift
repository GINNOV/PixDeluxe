//
//  IFFWrapper.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/8/25.
//

import CoreGraphics
import Foundation
import os
import SwiftLibIFF

class IFFWrapper {
    private static let logger = Logger(subsystem: "com.theblifemovement.PixDeluxe", category: "IFFWrapper")

    struct ParseResult {
        let cgImage: CGImage
        let details: IFFImageDetails
        let chunkyData: [UInt8]?
        let palette: [RGBColor]?
        let isHAM: Bool
    }

    func parse(data: Data, fileURL: URL) -> ParseResult? {
        do {
            let decoded = try IFFDecoder.decode(
                data: data,
                withAlpha: true,
                includeChunkyData: true
            )
            let details = makeDetails(from: decoded.metadata, fileURL: fileURL)
            let isHAM = ((decoded.metadata.viewMode ?? 0) & 0x0800) != 0 && decoded.metadata.depth >= 5
            let palette = isHAM ? nil : extractPalette(from: data, metadata: decoded.metadata)
            return ParseResult(
                cgImage: decoded.cgImage,
                details: details,
                chunkyData: decoded.chunkyData,
                palette: palette,
                isHAM: isHAM
            )
        } catch {
            Self.logger.error(
                "Failed to decode IFF image \(fileURL.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)"
            )
            return nil
        }
    }

    private func extractPalette(from data: Data, metadata: IFFMetadata) -> [RGBColor]? {
        guard (1...8).contains(metadata.depth) else { return nil }
        let expectedColors = 1 << metadata.depth

        if !metadata.hasCMAP {
            let denominator = max(1, expectedColors - 1)
            return (0..<expectedColors).map { index in
                let value = UInt8((index * 255) / denominator)
                return RGBColor(r: value, g: value, b: value)
            }
        }

        let bytes = [UInt8](data)
        guard bytes.count >= 12,
              bytes[0] == 0x46, bytes[1] == 0x4F, bytes[2] == 0x52, bytes[3] == 0x4D else { // "FORM"
            return nil
        }

        let declaredSize = readUInt32BE(bytes, at: 4)
        guard declaredSize >= 4, UInt64(declaredSize) <= UInt64(bytes.count - 8) else {
            return nil
        }
        let formEnd = 8 + Int(declaredSize)
        var offset = 12
        var cmapSlice: ArraySlice<UInt8>?

        while offset < formEnd {
            guard formEnd - offset >= 8 else { return nil }
            let identifier = readUInt32BE(bytes, at: offset)
            let chunkSize = readUInt32BE(bytes, at: offset + 4)
            offset += 8
            guard UInt64(chunkSize) <= UInt64(formEnd - offset) else { return nil }
            let size = Int(chunkSize)
            if identifier == 0x434D_4150 { // "CMAP"
                cmapSlice = bytes[offset..<(offset + size)]
            }
            let padded = size + (size & 1)
            guard padded <= formEnd - offset else { return nil }
            offset += padded
        }

        guard let cmap = cmapSlice, cmap.count % 3 == 0 else { return nil }
        let cmapCount = cmap.count / 3
        guard cmapCount <= 256 else { return nil }

        var palette = [RGBColor]()
        palette.reserveCapacity(max(expectedColors, cmapCount))
        var cursor = cmap.startIndex
        for _ in 0..<cmapCount {
            palette.append(RGBColor(r: cmap[cursor], g: cmap[cursor + 1], b: cmap[cursor + 2]))
            cursor += 3
        }

        let isEHB = ((metadata.viewMode ?? 0) & 0x0080) != 0 && metadata.depth == 6 && cmapCount <= 32
        if isEHB {
            if palette.count < 64 {
                palette.append(contentsOf: repeatElement(RGBColor(r: 0, g: 0, b: 0), count: max(0, 32 - palette.count)))
            }
            for i in 0..<cmapCount {
                let base = palette[i]
                palette.append(RGBColor(r: base.r / 2, g: base.g / 2, b: base.b / 2))
            }
        }

        if palette.count < expectedColors {
            palette.append(contentsOf: repeatElement(RGBColor(r: 0, g: 0, b: 0), count: expectedColors - palette.count))
        } else if palette.count > expectedColors {
            palette = Array(palette.prefix(expectedColors))
        }
        return palette
    }

    private func readUInt32BE(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        (UInt32(bytes[offset]) << 24)
            | (UInt32(bytes[offset + 1]) << 16)
            | (UInt32(bytes[offset + 2]) << 8)
            | UInt32(bytes[offset + 3])
    }

    private func makeDetails(from metadata: IFFMetadata, fileURL: URL) -> IFFImageDetails {
        let colors: Int
        if metadata.colorCount > 0 {
            colors = metadata.colorCount
        } else if (1...8).contains(metadata.depth) {
            colors = 1 << metadata.depth
        } else {
            colors = 0
        }

        return IFFImageDetails(
            fileName: fileURL.lastPathComponent,
            filePath: fileURL.path,
            width: metadata.width,
            height: metadata.height,
            depth: metadata.depth,
            colors: colors,
            compression: metadata.compressionName,
            masking: metadata.maskingName,
            aspectRatio: "\(metadata.xAspect):\(metadata.yAspect)",
            pageDimensions: "\(metadata.pageWidth)x\(metadata.pageHeight)",
            viewportMode: metadata.viewMode.map { String(format: "0x%08X", $0) },
            formType: metadata.formType.rawValue,
            hasCMAP: metadata.hasCMAP
        )
    }
}
