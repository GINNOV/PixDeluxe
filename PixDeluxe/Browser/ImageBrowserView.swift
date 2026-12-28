//
//  ImageBrowserView.swift
//  PixDeluxe
//
//  Created by Mario Esposito on 7/8/25.
//

import SwiftUI

/// The main view for the image browser feature.
struct ImageBrowserView: View {
    @StateObject private var viewModel = ImageBrowserViewModel()
    @State private var selectedImage: NSImage?
    @State private var isViewerPresented = false
    @State private var fullImageTask: Task<Void, Never>?

    let columns = [
        GridItem(.adaptive(minimum: 150))
    ]

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                if viewModel.isLoading && viewModel.browserItems.isEmpty {
                    VStack {
                        ProgressView()
                        Text(viewModel.statusText)
                            .padding(.top)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.browserItems.isEmpty {
                    Text(viewModel.statusText)
                        .font(.title)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 20) {
                            ForEach(viewModel.browserItems) { item in
                                ThumbnailView(item: item, onImageTap: {
                                    presentViewer(for: item)
                                })
                            }
                        }
                        .padding()
                    }

                    if viewModel.isLoading {
                        Divider()
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text(viewModel.statusText)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                    }
                }
            }
            .navigationTitle("Image Browser")
            .toolbar {
                ToolbarItem {
                    Button(action: {
                        viewModel.openFolder()
                    }) {
                        Label("Open Folder", systemImage: "folder.badge.plus")
                    }
                    .help("Select a folder to browse")
                }
            }

            if isViewerPresented, let image = selectedImage {
                ImageViewer(image: image, isPresented: $isViewerPresented)
                    .transition(.opacity)
            }
        }
        .onAppear {
            if viewModel.browserItems.isEmpty && !viewModel.isLoading {
                viewModel.openFolder()
            }
        }
        .onDisappear {
            fullImageTask?.cancel()
            fullImageTask = nil
            viewModel.cancelScan()
        }
        .onChange(of: isViewerPresented) { _, presented in
            if !presented {
                fullImageTask?.cancel()
                fullImageTask = nil
            }
        }
    }

    private func presentViewer(for item: BrowserItem) {
        fullImageTask?.cancel()
        selectedImage = item.thumbnail
        isViewerPresented = true

        fullImageTask = Task {
            let fullImage = await viewModel.loadFullImage(for: item)
            guard !Task.isCancelled, isViewerPresented else { return }
            selectedImage = fullImage
        }
    }
}
