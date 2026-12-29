//
//  DetailToolbar.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/6/25.
//

import SwiftUI

struct DetailToolbar: ToolbarContent {
    @Binding var document: PixDeluxeDocument
    let fileURL: URL?
    @Binding var isEditing: Bool
    @Binding var showingCanvasSheet: Bool
    @State private var showingDetails = false

    var body: some ToolbarContent {
        ToolbarItemGroup {
            Button(action: { NSDocumentController.shared.openDocument(nil) }) {
                Label("Open", systemImage: "folder")
            }
            .help("Open a file")

            Button(action: { ImageBrowserWindowController.shared.show() }) {
                Label("Image Browser", systemImage: "square.grid.2x2")
            }
            .help("Open Image Browser")

            if document.canvas != nil {
                Button(action: { isEditing.toggle() }) {
                    Label(isEditing ? "View" : "Edit", systemImage: isEditing ? "eye" : "pencil.tip.crop.circle")
                }
                .help(isEditing ? "Switch to Viewer" : "Switch to Pixel Editor")
            }

            if isEditing, document.canvas != nil {
                Button(action: { showingCanvasSheet = true }) {
                    Label("Canvas", systemImage: "aspectratio")
                }
                .help("Canvas Size and Colors")
            }

            Button(action: {
                document.exportToPNG(
                    suggestedFileName: fileURL?.deletingPathExtension().lastPathComponent
                )
            }) {
                Label("Export PNG", systemImage: "square.and.arrow.up")
            }
            .help("Export as PNG")
            .disabled(document.image == nil)

            Button(action: { showingDetails.toggle() }) {
                Label("Metadata", systemImage: "list.bullet.rectangle")
            }
            .help("Metadata")
            .disabled(document.details == nil)
            .sheet(isPresented: $showingDetails) {
                if let details = document.details {
                    ImageDetailsView(
                        details: details,
                        fileURL: fileURL,
                        showsCloseButton: true
                    )
                }
            }
        }
    }
}
