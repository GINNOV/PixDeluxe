//
//  ContentView.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/1/25.
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Binding var document: PixDeluxeDocument
    let fileURL: URL?
    @State private var isEditing: Bool
    @State private var showingCanvasSheet = false

    init(document: Binding<PixDeluxeDocument>, fileURL: URL? = nil) {
        self._document = document
        self.fileURL = fileURL
        self._isEditing = State(initialValue: document.wrappedValue.startsInEditor)
    }

    var body: some View {
        Group {
            if isEditing, document.canvas != nil {
                PixelEditorView(
                    document: $document,
                    fileURL: fileURL,
                    showingCanvasSheet: $showingCanvasSheet
                )
            } else {
                VStack {
                    if let image = document.image {
                        image
                            .resizable()
                            .interpolation(.none)
                            .aspectRatio(contentMode: .fit)
                            .padding()
                    } else {
                        Text("Open an IFF file to begin.")
                            .font(.title)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .frame(minWidth: isEditing ? 680 : 320, minHeight: isEditing ? 440 : 240)
        .navigationTitle(fileURL?.lastPathComponent ?? document.details?.fileName ?? "PixDeluxe")
        .toolbar {
            DetailToolbar(
                document: $document,
                fileURL: fileURL,
                isEditing: $isEditing,
                showingCanvasSheet: $showingCanvasSheet
            )
        }
        .focusedSceneValue(\.document, $document)
        .focusedSceneValue(\.documentURL, fileURL)
    }
}
