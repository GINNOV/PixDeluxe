//
//  PixDeluxeDocument.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/6/25.
//

import os
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let amigaIFFImage: UTType = UTType("com.theblifemovement.amiga-iff-image")
        ?? UTType(filenameExtension: "iff")
        ?? .data
}

enum PixDeluxeDocumentError: LocalizedError, Equatable {
    case unreadableImage(String)

    var errorDescription: String? {
        switch self {
        case .unreadableImage(let filename):
            return "Could not decode “\(filename)” as a valid Amiga IFF image."
        }
    }
}

struct PixDeluxeDocument: FileDocument {
    private static let logger = Logger(subsystem: "com.theblifemovement.PixDeluxe", category: "Document")

    var cgImage: CGImage?
    var details: IFFImageDetails?
    var chunkyData: [UInt8]?

    @MainActor
    var image: Image? {
        guard let cgImage = cgImage else { return nil }
        return Image(cgImage, scale: 1.0, label: Text("IFF Image"))
    }

    private let iffWrapper = IFFWrapper()
    private let imageConverter = ImageConverter()

    static var readableContentTypes: [UTType] {
        var types: [UTType] = [.amigaIFFImage]
        if let iffType = UTType(filenameExtension: "iff"), !types.contains(iffType) {
            types.append(iffType)
        }
        if let lbmType = UTType(filenameExtension: "lbm"), !types.contains(lbmType) {
            types.append(lbmType)
        }
        return types
    }

    init() { }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }

        try self.init(data: data, filename: configuration.file.filename ?? "Untitled.iff")
    }

    init(data: Data, filename: String = "Untitled.iff") throws {
        let metadataURL = URL(fileURLWithPath: filename)

        guard let parseResult = iffWrapper.parse(data: data, fileURL: metadataURL) else {
            Self.logger.error("Failed to parse IFF document: \(filename, privacy: .public)")
            throw PixDeluxeDocumentError.unreadableImage(filename)
        }

        self.details = parseResult.details
        self.chunkyData = parseResult.chunkyData
        self.cgImage = parseResult.cgImage
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        throw CocoaError(.featureUnsupported)
    }

    @MainActor
    func generateHexdump() {
        guard let data = chunkyData else {
            Self.logger.notice("Hexdump unavailable for current document.")
            return
        }
        let hexdump = HexdumpGenerator.format(data: data)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(hexdump, forType: .string)
        Self.logger.debug("Copied hexdump (\(data.count) bytes) to clipboard.")
    }

    @MainActor
    func exportToPNG(suggestedFileName: String? = nil) {
        guard let cgImage = cgImage else {
            Self.logger.warning("Cannot export PNG: document has no image.")
            return
        }
        imageConverter.export(
            cgImage: cgImage,
            fileExtension: "png",
            suggestedFileName: suggestedFileName ?? defaultExportBaseName
        )
    }

    @MainActor
    func exportToJPEG(suggestedFileName: String? = nil) {
        guard let cgImage = cgImage else {
            Self.logger.warning("Cannot export JPEG: document has no image.")
            return
        }
        imageConverter.export(
            cgImage: cgImage,
            fileExtension: "jpg",
            suggestedFileName: suggestedFileName ?? defaultExportBaseName
        )
    }

    private var defaultExportBaseName: String? {
        guard let fileName = details?.fileName, !fileName.isEmpty else { return nil }
        let base = (fileName as NSString).deletingPathExtension
        return base.isEmpty ? fileName : base
    }
}
