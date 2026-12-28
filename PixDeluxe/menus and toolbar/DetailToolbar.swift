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
    @State private var showingDetails = false
    @Binding var showingAboutSheet: Bool

    var body: some ToolbarContent {
        ToolbarItemGroup {
            Button(action: { NSDocumentController.shared.openDocument(nil) }) {
                Label("Open", systemImage: "folder")
            }
            .help("Open a file")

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

            Button(action: {
                showingAboutSheet.toggle()
            }) {
                Label("About", systemImage: "info.circle")
            }
            .help("About this application")
        }
    }
}
