//
//  PreviewViewController.swift
//  IFFViewer Extension
//
//  Created by Mario Esposito on 7/7/25.
//

import Cocoa
import Quartz
import SwiftLibIFF
import SwiftUI
import os

private let logger = Logger(subsystem: "com.theblifemovement.PixDeluxe.PreviewExtension", category: "Preview")

class PreviewViewController: NSViewController, QLPreviewingController {
    func preparePreviewOfFile(at url: URL) async throws {
        logger.debug("Starting preview for file: \(url.lastPathComponent, privacy: .public)")

        let fileData: Data
        do {
            fileData = try Data(contentsOf: url, options: .mappedIfSafe)
            logger.debug("Read \(fileData.count) bytes from IFF file.")
        } catch {
            logger.error("Failed to read file data: \(error.localizedDescription, privacy: .public)")
            throw error
        }

        let decoded: DecodedIFFImage
        do {
            decoded = try IFFDecoder.decode(data: fileData, withAlpha: true)
        } catch {
            logger.error("Image decoding failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }

        let finalImage = decoded.cgImage
        logger.debug("Decoded IFF image (\(finalImage.width)x\(finalImage.height)). Preparing preview.")

        let swiftUIView = IFFPreviewView(image: finalImage)
        let hostingController = NSHostingController(rootView: swiftUIView)

        self.view.subviews.forEach { $0.removeFromSuperview() }
        self.view.addSubview(hostingController.view)
        hostingController.view.frame = self.view.bounds
        hostingController.view.autoresizingMask = [.width, .height]

        self.preferredContentSize = NSSize(width: finalImage.width, height: finalImage.height)
    }
}
