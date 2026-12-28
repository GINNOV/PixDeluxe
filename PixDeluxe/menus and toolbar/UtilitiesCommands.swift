//
//  UtilitiesCommands.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/6/25.
//

import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class ConversionCoordinator: ObservableObject {
    static let shared = ConversionCoordinator()

    @Published private(set) var isConverting = false
    private var conversionTask: Task<Void, Never>?

    private init() {}

    func beginIFFConversion() {
        guard !isConverting else { return }

        isConverting = true
        var launchedAsyncTask = false
        defer {
            if !launchedAsyncTask {
                isConverting = false
            }
        }

        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [.png, .jpeg]
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = false
        openPanel.allowsMultipleSelection = true

        guard openPanel.runModal() == .OK, !openPanel.urls.isEmpty else {
            return
        }

        let inputURLs = openPanel.urls
        if inputURLs.count == 1, let inputURL = inputURLs.first {
            guard let outputURL = saveOutputURL(for: inputURL) else {
                return
            }

            let colorDepthDialog = ColorDepthDialog()
            guard let nPlanes = colorDepthDialog.runModal() else {
                return
            }

            let progressDialog = BatchConversionProgressDialog(totalCount: 1) { [weak self] in
                self?.conversionTask?.cancel()
            }
            progressDialog.show()
            progressDialog.update(
                BatchConversionProgressPresentation(
                    completedCount: 0,
                    totalCount: 1,
                    currentFilename: inputURL.lastPathComponent
                )
            )

            launchedAsyncTask = true
            conversionTask = Task { [weak self] in
                defer {
                    self?.isConverting = false
                    self?.conversionTask = nil
                }

                let converter = ImageConverter()
                do {
                    try await converter.convert(url: inputURL, nPlanes: nPlanes, outputURL: outputURL)
                    progressDialog.update(
                        BatchConversionProgressPresentation(
                            completedCount: 1,
                            totalCount: 1,
                            currentFilename: inputURL.lastPathComponent
                        )
                    )
                    progressDialog.close()
                    self?.openConvertedDocument(at: outputURL)
                } catch is CancellationError {
                    progressDialog.close()
                } catch {
                    progressDialog.close()
                    let alert = NSAlert(error: error)
                    alert.messageText = "Conversion Failed"
                    alert.runModal()
                }
            }
            return
        }

        guard let outputDirectory = chooseOutputDirectory() else {
            return
        }

        let colorDepthDialog = ColorDepthDialog()
        guard let nPlanes = colorDepthDialog.runModal() else {
            return
        }

        let converter = BatchImageConverter()
        let progressDialog = BatchConversionProgressDialog(totalCount: inputURLs.count) { [weak self] in
            self?.conversionTask?.cancel()
        }

        progressDialog.show()
        launchedAsyncTask = true
        conversionTask = Task { [weak self] in
            defer {
                self?.isConverting = false
                self?.conversionTask = nil
            }

            let result = await converter.convert(
                inputURLs: inputURLs,
                outputDirectory: outputDirectory,
                nPlanes: nPlanes
            ) { progress in
                progressDialog.update(
                    BatchConversionProgressPresentation(
                        completedCount: progress.completedCount,
                        totalCount: progress.totalCount,
                        currentFilename: progress.currentInputURL.lastPathComponent
                    )
                )
            }

            progressDialog.showSummary(
                BatchConversionSummaryPresentation(
                    successfulURLs: result.successes.map(\.outputURL),
                    failures: result.failures.map {
                        BatchConversionFailurePresentation(
                            filename: $0.inputURL.lastPathComponent,
                            reason: $0.message
                        )
                    },
                    outputDirectory: outputDirectory,
                    wasCancelled: result.wasCancelled
                )
            )
        }
    }

    private func saveOutputURL(for inputURL: URL) -> URL? {
        let savePanel = NSSavePanel()
        savePanel.title = "Save IFF Image"
        savePanel.allowedContentTypes = [.amigaIFFImage]
        savePanel.canCreateDirectories = true
        let baseName = inputURL.deletingPathExtension().lastPathComponent
        savePanel.nameFieldStringValue = "\(baseName.isEmpty ? "Untitled" : baseName).iff"

        guard savePanel.runModal() == .OK else {
            return nil
        }
        return savePanel.url
    }

    private func chooseOutputDirectory() -> URL? {
        let panel = NSOpenPanel()
        panel.title = "Choose an Output Folder"
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK else {
            return nil
        }
        return panel.url
    }

    private func openConvertedDocument(at url: URL) {
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error {
                let alert = NSAlert(error: error)
                alert.messageText = "Couldn’t Open Converted Image"
                alert.runModal()
            }
        }
    }
}

struct UtilitiesCommands: Commands {
    @FocusedBinding(\.document) var document: PixDeluxeDocument?
    @FocusedValue(\.documentURL) var documentURL: URL?
    @ObservedObject private var conversionCoordinator = ConversionCoordinator.shared

    var body: some Commands {
        CommandMenu("Utilities") {
            Button("Generate and Copy Hexdump") {
                document?.generateHexdump()
            }
            .disabled(document?.chunkyData == nil)
            .keyboardShortcut("h", modifiers: [.command, .shift])

            Button("Convert to IFF...") {
                conversionCoordinator.beginIFFConversion()
            }
            .disabled(conversionCoordinator.isConverting)

            Divider()

            Button("Export as PNG...") {
                document?.exportToPNG(
                    suggestedFileName: documentURL?.deletingPathExtension().lastPathComponent
                )
            }
            .disabled(document?.image == nil)

            Button("Export as JPG...") {
                document?.exportToJPEG(
                    suggestedFileName: documentURL?.deletingPathExtension().lastPathComponent
                )
            }
            .disabled(document?.image == nil)
        }
    }
}
