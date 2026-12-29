//
//  PixelEditorView.swift
//  PixDeluxe
//

import AppKit
import SwiftUI

struct PixelEditorView: View {
    @Binding var document: PixDeluxeDocument
    let fileURL: URL?
    @Binding var showingCanvasSheet: Bool
    @StateObject private var editorState = PixelEditorState()
    @State private var didConfigureInitialZoom = false

    private var canvas: PixelCanvas {
        document.canvas ?? .blank()
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                toolStrip
                Divider()
                canvasWorkspace
                Divider()
                paletteSidebar
            }
            Divider()
            statusBar
        }
        .onAppear {
            if !didConfigureInitialZoom {
                editorState.zoom = PixelEditorState.defaultZoom(for: canvas.width, height: canvas.height)
                editorState.clampColorIndices(for: canvas.colorCount)
                didConfigureInitialZoom = true
            }
        }
        .onChange(of: canvas.colorCount) { _, newCount in
            editorState.clampColorIndices(for: newCount)
        }
        .sheet(isPresented: $showingCanvasSheet) {
            CanvasSetupSheet(
                currentWidth: canvas.width,
                currentHeight: canvas.height,
                currentPlanes: canvas.nPlanes,
                onResize: { width, height, planes, starterPalette in
                    editorState.recordUndoSnapshot(canvas)
                    var updated = canvas
                    updated.resize(width: width, height: height, backgroundIndex: editorState.backgroundColorIndex)
                    updated.changeDepth(nPlanes: planes, starterPalette: starterPalette)
                    document.applyCanvas(updated, fileURL: fileURL)
                    editorState.clampColorIndices(for: updated.colorCount)
                    editorState.zoom = PixelEditorState.defaultZoom(for: updated.width, height: updated.height)
                },
                onNewBlank: { width, height, planes, starterPalette in
                    editorState.recordUndoSnapshot(canvas)
                    let updated = PixelCanvas.blank(
                        width: width,
                        height: height,
                        nPlanes: planes,
                        starterPalette: starterPalette ?? .deluxePaint16
                    )
                    document.applyCanvas(updated, fileURL: fileURL)
                    editorState.clampColorIndices(for: updated.colorCount)
                    editorState.zoom = PixelEditorState.defaultZoom(for: updated.width, height: updated.height)
                }
            )
        }
    }

    private var toolStrip: some View {
        VStack(spacing: 6) {
            ForEach(PixelTool.allCases) { tool in
                Button {
                    editorState.selectedTool = tool
                } label: {
                    Image(systemName: tool.symbolName)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(editorState.selectedTool == tool ? Color.accentColor.opacity(0.22) : Color.clear)
                        )
                        .foregroundStyle(editorState.selectedTool == tool ? Color.accentColor : Color.primary)
                }
                .buttonStyle(.plain)
                .help(tool.helpText)
                .keyboardShortcut(KeyEquivalent(tool.shortcutKey), modifiers: [])
            }

            Divider()
                .padding(.horizontal, 8)
                .padding(.vertical, 2)

            Button {
                performUndo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .disabled(!editorState.canUndo)
            .help("Undo")
            .keyboardShortcut("z", modifiers: .command)

            Button {
                performRedo()
            } label: {
                Image(systemName: "arrow.uturn.forward")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .disabled(!editorState.canRedo)
            .help("Redo")
            .keyboardShortcut("z", modifiers: [.command, .shift])

            Divider()
                .padding(.horizontal, 8)
                .padding(.vertical, 2)

            Button {
                applyTransform { $0.flipHorizontal() }
            } label: {
                Image(systemName: "arrow.left.and.right.righttriangle.left.righttriangle.right")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .help("Flip Horizontal")

            Button {
                applyTransform { $0.flipVertical() }
            } label: {
                Image(systemName: "arrow.up.and.down.righttriangle.up.righttriangle.down")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .help("Flip Vertical")

            Button {
                let bg = editorState.backgroundColorIndex
                applyTransform { $0.clear(to: bg) }
            } label: {
                Image(systemName: "trash")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .help("Clear Canvas")

            Spacer()
        }
        .padding(.vertical, 10)
        .frame(width: 48)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var canvasWorkspace: some View {
        GeometryReader { geometry in
            ScrollView([.horizontal, .vertical]) {
                ZStack {
                    Color.clear
                        .frame(
                            minWidth: geometry.size.width,
                            minHeight: geometry.size.height
                        )
                    PixelCanvasView(
                        canvas: canvas,
                        cgImage: document.cgImage,
                        editorState: editorState,
                        onCommitStroke: {
                            editorState.recordUndoSnapshot(canvas)
                        },
                        onUpdateCanvas: { updated in
                            document.applyCanvas(updated, fileURL: fileURL)
                        }
                    )
                    .frame(
                        width: CGFloat(canvas.width) * editorState.zoom,
                        height: CGFloat(canvas.height) * editorState.zoom
                    )
                    .border(Color.primary.opacity(0.28), width: 1)
                    .padding(24)
                }
            }
            .background(Color(nsColor: .underPageBackgroundColor))
        }
    }

    private var paletteSidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button {
                    editorState.swapColors()
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        swatchColor(for: editorState.backgroundColorIndex)
                            .frame(width: 28, height: 28)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.primary.opacity(0.35), lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .offset(x: 10, y: 10)
                        swatchColor(for: editorState.foregroundColorIndex)
                            .frame(width: 28, height: 28)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.primary.opacity(0.8), lineWidth: 1.5))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .frame(width: 40, height: 40, alignment: .topLeading)
                }
                .buttonStyle(.plain)
                .help("Swap Foreground and Background Colors")

                VStack(alignment: .leading, spacing: 2) {
                    Text("Color #\(editorState.foregroundColorIndex)")
                        .font(.caption.monospacedDigit().weight(.medium))
                    Text(hexString(for: editorState.foregroundColorIndex))
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            ColorPicker(
                "Edit Color",
                selection: foregroundColorBinding,
                supportsOpacity: false
            )
            .font(.caption)

            Divider()

            ScrollView {
                let columns = [GridItem(.adaptive(minimum: 22, maximum: 26), spacing: 4)]
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(0..<canvas.palette.count, id: \.self) { index in
                        let idx = UInt8(index)
                        let isFG = editorState.foregroundColorIndex == idx
                        let isBG = editorState.backgroundColorIndex == idx
                        RoundedRectangle(cornerRadius: 3)
                            .fill(color(from: canvas.palette[index]))
                            .frame(height: 22)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(
                                        isFG ? Color.accentColor : (isBG ? Color.primary.opacity(0.75) : Color.primary.opacity(0.2)),
                                        lineWidth: isFG ? 2.5 : (isBG ? 1.5 : 0.75)
                                    )
                            )
                            .onTapGesture {
                                if NSEvent.modifierFlags.contains(.option) {
                                    editorState.backgroundColorIndex = idx
                                } else {
                                    editorState.foregroundColorIndex = idx
                                }
                            }
                            .contextMenu {
                                Button("Set as Foreground") {
                                    editorState.foregroundColorIndex = idx
                                }
                                Button("Set as Background") {
                                    editorState.backgroundColorIndex = idx
                                }
                            }
                            .help("#\(index) \(hexString(for: idx))")
                    }
                }
                .padding(.vertical, 2)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 196)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var statusBar: some View {
        HStack(spacing: 12) {
            Text("\(canvas.width) × \(canvas.height) · \(canvas.colorCount) colors")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)

            if let hover = editorState.hoverPoint,
               let index = canvas.colorIndex(at: hover) {
                Text("x: \(hover.x), y: \(hover.y) · #\(index)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle(isOn: $editorState.showGrid) {
                Label("Grid", systemImage: "grid")
                    .font(.caption)
            }
            .toggleStyle(.button)
            .controlSize(.small)

            HStack(spacing: 4) {
                Button {
                    editorState.zoomOut()
                } label: {
                    Image(systemName: "minus.magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Zoom Out")

                Text("\(Int(editorState.zoom * 100))%")
                    .font(.caption.monospacedDigit())
                    .frame(width: 46, alignment: .center)

                Button {
                    editorState.zoomIn()
                } label: {
                    Image(systemName: "plus.magnifyingglass")
                }
                .buttonStyle(.borderless)
                .help("Zoom In")

                Button("Reset") {
                    editorState.zoom = PixelEditorState.defaultZoom(for: canvas.width, height: canvas.height)
                }
                .font(.caption)
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var foregroundColorBinding: Binding<Color> {
        Binding(
            get: { swatchColor(for: editorState.foregroundColorIndex) },
            set: { newColor in
                guard let rgb = rgbColor(from: newColor) else { return }
                let idx = Int(editorState.foregroundColorIndex)
                guard idx < canvas.palette.count, canvas.palette[idx] != rgb else { return }
                editorState.recordUndoSnapshot(canvas)
                var updated = canvas
                updated.setPaletteColor(rgb, at: idx)
                document.applyCanvas(updated, fileURL: fileURL)
            }
        )
    }

    private func applyTransform(_ transform: (inout PixelCanvas) -> Void) {
        editorState.recordUndoSnapshot(canvas)
        var updated = canvas
        transform(&updated)
        document.applyCanvas(updated, fileURL: fileURL)
    }

    private func performUndo() {
        guard let previous = editorState.undo(current: canvas) else { return }
        document.applyCanvas(previous, fileURL: fileURL)
        editorState.clampColorIndices(for: previous.colorCount)
    }

    private func performRedo() {
        guard let next = editorState.redo(current: canvas) else { return }
        document.applyCanvas(next, fileURL: fileURL)
        editorState.clampColorIndices(for: next.colorCount)
    }

    private func swatchColor(for index: UInt8) -> Color {
        let idx = Int(index)
        let rgb = idx < canvas.palette.count ? canvas.palette[idx] : RGBColor(r: 0, g: 0, b: 0)
        return color(from: rgb)
    }

    private func color(from rgb: RGBColor) -> Color {
        Color(
            .sRGB,
            red: Double(rgb.r) / 255.0,
            green: Double(rgb.g) / 255.0,
            blue: Double(rgb.b) / 255.0,
            opacity: 1.0
        )
    }

    private func hexString(for index: UInt8) -> String {
        let idx = Int(index)
        let rgb = idx < canvas.palette.count ? canvas.palette[idx] : RGBColor(r: 0, g: 0, b: 0)
        return String(format: "#%02X%02X%02X", rgb.r, rgb.g, rgb.b)
    }

    private func rgbColor(from color: Color) -> RGBColor? {
        guard let nsColor = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        return RGBColor(
            r: UInt8(max(0, min(255, Int((nsColor.redComponent * 255.0).rounded())))),
            g: UInt8(max(0, min(255, Int((nsColor.greenComponent * 255.0).rounded())))),
            b: UInt8(max(0, min(255, Int((nsColor.blueComponent * 255.0).rounded()))))
        )
    }
}

struct CanvasSetupSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedPreset: PixelCanvasPreset?
    @State private var width: Int
    @State private var height: Int
    @State private var nPlanes: Int
    @State private var applyStarterPalette = false
    @State private var starterPalette: StarterPalette = .deluxePaint16

    let onResize: (Int, Int, Int, StarterPalette?) -> Void
    let onNewBlank: (Int, Int, Int, StarterPalette?) -> Void

    init(
        currentWidth: Int,
        currentHeight: Int,
        currentPlanes: Int,
        onResize: @escaping (Int, Int, Int, StarterPalette?) -> Void,
        onNewBlank: @escaping (Int, Int, Int, StarterPalette?) -> Void
    ) {
        self._width = State(initialValue: currentWidth)
        self._height = State(initialValue: currentHeight)
        self._nPlanes = State(initialValue: currentPlanes)
        self._selectedPreset = State(
            initialValue: PixelCanvasPreset.allCases.first { $0.width == currentWidth && $0.height == currentHeight }
        )
        self.onResize = onResize
        self.onNewBlank = onNewBlank
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Canvas Setup")
                .font(.headline)

            Form {
                Picker("Preset", selection: $selectedPreset) {
                    Text("Custom").tag(PixelCanvasPreset?.none)
                    ForEach(PixelCanvasPreset.allCases) { preset in
                        Text(preset.rawValue).tag(PixelCanvasPreset?.some(preset))
                    }
                }
                .onChange(of: selectedPreset) { _, preset in
                    guard let preset else { return }
                    width = preset.width
                    height = preset.height
                }

                HStack {
                    Text("Width")
                    Spacer()
                    TextField("", value: $width, format: .number)
                        .frame(width: 72)
                        .multilineTextAlignment(.trailing)
                    Stepper("", value: $width, in: 1...PixelCanvas.maxDimension)
                        .labelsHidden()
                }

                HStack {
                    Text("Height")
                    Spacer()
                    TextField("", value: $height, format: .number)
                        .frame(width: 72)
                        .multilineTextAlignment(.trailing)
                    Stepper("", value: $height, in: 1...PixelCanvas.maxDimension)
                        .labelsHidden()
                }

                Picker("Colors", selection: $nPlanes) {
                    ForEach(1...8, id: \.self) { planes in
                        Text("\(1 << planes) colors (\(planes) bitplanes)").tag(planes)
                    }
                }

                Toggle("Replace palette with starter preset", isOn: $applyStarterPalette)

                if applyStarterPalette {
                    Picker("Palette", selection: $starterPalette) {
                        ForEach(StarterPalette.allCases) { preset in
                            Text(preset.rawValue).tag(preset)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("New Blank") {
                    let clampedW = max(1, min(PixelCanvas.maxDimension, width))
                    let clampedH = max(1, min(PixelCanvas.maxDimension, height))
                    onNewBlank(clampedW, clampedH, nPlanes, starterPalette)
                    dismiss()
                }

                Button("Resize Current") {
                    let clampedW = max(1, min(PixelCanvas.maxDimension, width))
                    let clampedH = max(1, min(PixelCanvas.maxDimension, height))
                    onResize(clampedW, clampedH, nPlanes, applyStarterPalette ? starterPalette : nil)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 390)
    }
}
