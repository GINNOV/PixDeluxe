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
    @State private var showingAboutSheet = false

    init(document: Binding<PixDeluxeDocument>, fileURL: URL? = nil) {
        self._document = document
        self.fileURL = fileURL
    }

    var body: some View {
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
        .navigationTitle(fileURL?.lastPathComponent ?? document.details?.fileName ?? "PixDeluxe")
        .toolbar {
            DetailToolbar(
                document: $document,
                fileURL: fileURL,
                showingAboutSheet: $showingAboutSheet
            )
        }
        .focusedSceneValue(\.document, $document)
        .focusedSceneValue(\.documentURL, fileURL)
        .sheet(isPresented: $showingAboutSheet) {
            AboutView()
        }
    }
}
