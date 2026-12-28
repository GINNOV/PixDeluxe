//
//  ImageBrowserViewModel.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/8/25.
//

import CoreGraphics
import os
import SwiftUI
import UniformTypeIdentifiers

struct BrowserItem: Identifiable, Hashable {
    let id: URL
    let thumbnail: NSImage
    let details: IFFImageDetails

    static func == (lhs: BrowserItem, rhs: BrowserItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

private struct DecodedThumbnail: @unchecked Sendable {
    let url: URL
    let cgImage: CGImage
    let details: IFFImageDetails
}

@MainActor
class ImageBrowserViewModel: ObservableObject {
    nonisolated static let maxThumbnailPixelSize = 360

    nonisolated private static let logger = Logger(subsystem: "com.theblifemovement.PixDeluxe", category: "ImageBrowser")
    nonisolated private static let imageExtensions: Set<String> = ["iff", "lbm"]

    @Published var browserItems: [BrowserItem] = []
    @Published var isLoading: Bool = false
    @Published var statusText: String = "Select a folder to begin browsing."

    private var scanTask: Task<Void, Never>?
    private var activeScanID = UUID()

    deinit {
        scanTask?.cancel()
    }

    func openFolder() {
        let openPanel = NSOpenPanel()
        openPanel.canChooseFiles = false
        openPanel.canChooseDirectories = true
        openPanel.allowsMultipleSelection = false
        openPanel.title = "Select a Folder of IFF Images"

        openPanel.begin { [weak self] response in
            guard let self else { return }
            if response == .OK, let url = openPanel.url {
                self.startScan(in: url)
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
        scanTask = nil
        activeScanID = UUID()
        if isLoading {
            isLoading = false
        }
    }

    func loadFullImage(for item: BrowserItem) async -> NSImage {
        if max(item.details.width, item.details.height) <= Self.maxThumbnailPixelSize {
            return item.thumbnail
        }

        let url = item.id
        let cgImage: CGImage? = await Task.detached(priority: .userInitiated) {
            autoreleasepool {
                do {
                    let data = try Data(contentsOf: url)
                    return IFFWrapper().parse(data: data, fileURL: url)?.cgImage
                } catch {
                    Self.logger.error("Failed to load full image for \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
                    return nil
                }
            }
        }.value

        guard let cgImage else { return item.thumbnail }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    private func startScan(in folderURL: URL) {
        scanTask?.cancel()
        browserItems.removeAll()
        isLoading = true
        statusText = "Scanning for images..."

        let scanID = UUID()
        activeScanID = scanID

        scanTask = Task { [weak self] in
            guard let self else { return }
            await self.findImages(in: folderURL, scanID: scanID)
        }
    }

    private func findImages(in folderURL: URL, scanID: UUID) async {
        let foundURLs = await Task.detached(priority: .userInitiated) {
            Self.enumerateImageURLs(in: folderURL)
        }.value

        guard !Task.isCancelled, activeScanID == scanID else { return }

        guard !foundURLs.isEmpty else {
            statusText = "No IFF or LBM images were found in that folder."
            isLoading = false
            return
        }

        statusText = "Loading \(foundURLs.count) images..."

        let totalCount = foundURLs.count
        let batchSize = 12

        await Task.detached(priority: .userInitiated) { [weak self] in
            let wrapper = IFFWrapper()
            var pendingBatch: [DecodedThumbnail] = []
            pendingBatch.reserveCapacity(batchSize)
            var lastPublishTime = Date()

            for (index, url) in foundURLs.enumerated() {
                if Task.isCancelled {
                    return
                }

                autoreleasepool {
                    do {
                        let data = try Data(contentsOf: url)
                        if let parseResult = wrapper.parse(data: data, fileURL: url) {
                            let thumbCG = Self.makeThumbnail(
                                from: parseResult.cgImage,
                                maxPixelSize: Self.maxThumbnailPixelSize
                            )
                            pendingBatch.append(
                                DecodedThumbnail(
                                    url: url,
                                    cgImage: thumbCG,
                                    details: parseResult.details
                                )
                            )
                        }
                    } catch {
                        Self.logger.error("Could not read image \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
                    }
                }

                let now = Date()
                let isLastItem = index == totalCount - 1
                let shouldFlush = pendingBatch.count >= batchSize
                    || isLastItem
                    || now.timeIntervalSince(lastPublishTime) >= 0.1

                if shouldFlush {
                    let batchToPublish = pendingBatch
                    pendingBatch.removeAll(keepingCapacity: true)
                    lastPublishTime = now
                    let processedCount = index + 1
                    let filename = url.lastPathComponent

                    await MainActor.run { [weak self] in
                        guard let self, !Task.isCancelled, self.activeScanID == scanID else { return }
                        if !batchToPublish.isEmpty {
                            let newItems = batchToPublish.map { decoded in
                                let image = NSImage(
                                    cgImage: decoded.cgImage,
                                    size: NSSize(width: decoded.cgImage.width, height: decoded.cgImage.height)
                                )
                                return BrowserItem(id: decoded.url, thumbnail: image, details: decoded.details)
                            }
                            self.browserItems.append(contentsOf: newItems)
                        }
                        self.statusText = "Processing \(processedCount) of \(totalCount): \(filename)"
                    }
                }
            }
        }.value

        guard !Task.isCancelled, activeScanID == scanID else { return }

        if browserItems.isEmpty {
            statusText = "No readable IFF or LBM images were found in that folder."
        } else {
            statusText = "Finished! Found \(browserItems.count) images."
        }
        isLoading = false
    }

    nonisolated private static func enumerateImageURLs(in folderURL: URL) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: folderURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return []
        }

        var foundURLs: [URL] = []
        while let url = enumerator.nextObject() as? URL {
            if Task.isCancelled {
                return []
            }
            guard imageExtensions.contains(url.pathExtension.lowercased()) else {
                continue
            }
            if let isRegularFile = try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile,
               !isRegularFile {
                continue
            }
            foundURLs.append(url)
        }

        foundURLs.sort { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        return foundURLs
    }

    nonisolated private static func makeThumbnail(from cgImage: CGImage, maxPixelSize: Int) -> CGImage {
        let width = cgImage.width
        let height = cgImage.height
        let longestSide = max(width, height)
        guard longestSide > maxPixelSize, width > 0, height > 0 else {
            return cgImage
        }

        let scale = Double(maxPixelSize) / Double(longestSide)
        let targetWidth = max(1, Int((Double(width) * scale).rounded()))
        let targetHeight = max(1, Int((Double(height) * scale).rounded()))

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: targetWidth,
            height: targetHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return cgImage
        }

        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
        return context.makeImage() ?? cgImage
    }
}
