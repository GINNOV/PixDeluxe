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
    }

    func parse(data: Data, fileURL: URL) -> ParseResult? {
        do {
            let decoded = try IFFDecoder.decode(
                data: data,
                withAlpha: true,
                includeChunkyData: true
            )
            let details = makeDetails(from: decoded.metadata, fileURL: fileURL)
            return ParseResult(
                cgImage: decoded.cgImage,
                details: details,
                chunkyData: decoded.chunkyData
            )
        } catch {
            Self.logger.error(
                "Failed to decode IFF image \(fileURL.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)"
            )
            return nil
        }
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
