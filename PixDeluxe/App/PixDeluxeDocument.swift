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
    var canvas: PixelCanvas?
    var startsInEditor: Bool = false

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

    static var writableContentTypes: [UTType] {
        [.amigaIFFImage]
    }

    init() {
        let defaultCanvas = PixelCanvas.blank(
            width: 32,
            height: 32,
            nPlanes: 4,
            starterPalette: .deluxePaint16
        )
        self.canvas = defaultCanvas
        self.cgImage = defaultCanvas.makeCGImage()
        self.chunkyData = defaultCanvas.pixels
        self.details = defaultCanvas.makeDetails(fileName: "Untitled.iff", filePath: "")
        self.startsInEditor = true
    }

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
        self.startsInEditor = false

        if !parseResult.isHAM,
           let chunky = parseResult.chunkyData,
           let palette = parseResult.palette,
           (1...8).contains(parseResult.details.depth),
           chunky.count == parseResult.details.width * parseResult.details.height,
           parseResult.details.width <= PixelCanvas.maxDimension,
           parseResult.details.height <= PixelCanvas.maxDimension {
            self.canvas = PixelCanvas(
                width: parseResult.details.width,
                height: parseResult.details.height,
                nPlanes: parseResult.details.depth,
                palette: palette,
                pixels: chunky
            )
        }
    }

    mutating func applyCanvas(_ updated: PixelCanvas, fileURL: URL? = nil) {
        self.canvas = updated
        self.cgImage = updated.makeCGImage()
        self.chunkyData = updated.pixels
        let fileName = fileURL?.lastPathComponent ?? details?.fileName ?? "Untitled.iff"
        let filePath = fileURL?.path ?? details?.filePath ?? ""
        self.details = updated.makeDetails(fileName: fileName, filePath: filePath)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard let canvas = canvas else {
            throw CocoaError(.featureUnsupported)
        }
        let data = try canvas.encodeILBM()
        return FileWrapper(regularFileWithContents: data)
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
