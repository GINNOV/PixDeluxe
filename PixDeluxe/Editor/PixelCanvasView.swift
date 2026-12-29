//
//  PixelCanvasView.swift
//  PixDeluxe
//

import AppKit
import SwiftUI

struct PixelCanvasView: NSViewRepresentable {
    let canvas: PixelCanvas
    let cgImage: CGImage?
    @ObservedObject var editorState: PixelEditorState
    let onCommitStroke: () -> Void
    let onUpdateCanvas: (PixelCanvas) -> Void

    func makeNSView(context: Context) -> PixelCanvasNSView {
        let view = PixelCanvasNSView()
        configure(view)
        return view
    }

    func updateNSView(_ view: PixelCanvasNSView, context: Context) {
        configure(view)
    }

    private func configure(_ view: PixelCanvasNSView) {
        view.canvas = canvas
        view.renderedImage = cgImage
        view.zoom = editorState.zoom
        view.showGrid = editorState.showGrid
        view.selectedTool = editorState.selectedTool
        view.foregroundColorIndex = editorState.foregroundColorIndex
        view.backgroundColorIndex = editorState.backgroundColorIndex
        view.hoverPoint = editorState.hoverPoint
        view.previewPoints = editorState.previewPoints
        view.previewColorIndex = editorState.previewColorIndex

        view.onHoverChange = { [weak editorState] point in
            Task { @MainActor in
                if editorState?.hoverPoint != point {
                    editorState?.hoverPoint = point
                }
            }
        }
        view.onPreviewChange = { [weak editorState] points, colorIndex in
            Task { @MainActor in
                editorState?.previewPoints = points
                editorState?.previewColorIndex = colorIndex
            }
        }
        view.onPickColor = { [weak editorState] index, isRightClick in
            Task { @MainActor in
                if isRightClick {
                    editorState?.backgroundColorIndex = index
                } else {
                    editorState?.foregroundColorIndex = index
                }
            }
        }
        view.onBeginUndoableEdit = onCommitStroke
        view.onCanvasMutated = onUpdateCanvas

        view.invalidateIntrinsicContentSize()
        view.frame = NSRect(origin: .zero, size: view.intrinsicContentSize)
        view.needsDisplay = true
    }
}

final class PixelCanvasNSView: NSView {
    var canvas: PixelCanvas = .blank()
    var renderedImage: CGImage?
    var zoom: CGFloat = 12
    var showGrid: Bool = true
    var selectedTool: PixelTool = .pencil
    var foregroundColorIndex: UInt8 = 1
    var backgroundColorIndex: UInt8 = 0
    var hoverPoint: PixelPoint?
    var previewPoints: [PixelPoint] = []
    var previewColorIndex: UInt8 = 1

    var onHoverChange: ((PixelPoint?) -> Void)?
    var onPreviewChange: (([PixelPoint], UInt8) -> Void)?
    var onPickColor: ((UInt8, Bool) -> Void)?
    var onBeginUndoableEdit: (() -> Void)?
    var onCanvasMutated: ((PixelCanvas) -> Void)?

    private var trackingArea: NSTrackingArea?
    private var dragStartPoint: PixelPoint?
    private var lastStrokePoint: PixelPoint?
    private var isRightButtonDrag = false
    private var workingCanvas: PixelCanvas?

    override var isFlipped: Bool { true }

    override var intrinsicContentSize: NSSize {
        NSSize(
            width: CGFloat(canvas.width) * zoom,
            height: CGFloat(canvas.height) * zoom
        )
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }

        let canvasRect = NSRect(origin: .zero, size: intrinsicContentSize)
        context.setFillColor(NSColor.black.cgColor)
        context.fill(canvasRect)

        if let image = renderedImage {
            context.saveGState()
            context.interpolationQuality = .none
            // Flip image vertically inside flipped NSView so row 0 draws at the top.
            context.translateBy(x: 0, y: canvasRect.height)
            context.scaleBy(x: 1, y: -1)
            context.draw(image, in: canvasRect)
            context.restoreGState()
        }

        if !previewPoints.isEmpty {
            let colorIndex = Int(previewColorIndex)
            let color = colorIndex < canvas.palette.count ? canvas.palette[colorIndex] : RGBColor(r: 255, g: 255, b: 255)
            context.setFillColor(
                red: CGFloat(color.r) / 255.0,
                green: CGFloat(color.g) / 255.0,
                blue: CGFloat(color.b) / 255.0,
                alpha: 1.0
            )
            for point in previewPoints where point.x >= 0 && point.x < canvas.width && point.y >= 0 && point.y < canvas.height {
                context.fill(CGRect(x: CGFloat(point.x) * zoom, y: CGFloat(point.y) * zoom, width: zoom, height: zoom))
            }
        }

        if showGrid && zoom >= 4 {
            context.saveGState()
            context.setStrokeColor(NSColor.white.withAlphaComponent(0.16).cgColor)
            context.setLineWidth(1)
            context.beginPath()
            for x in 0...canvas.width {
                let pos = CGFloat(x) * zoom + 0.5
                context.move(to: CGPoint(x: pos, y: 0))
                context.addLine(to: CGPoint(x: pos, y: canvasRect.height))
            }
            for y in 0...canvas.height {
                let pos = CGFloat(y) * zoom + 0.5
                context.move(to: CGPoint(x: 0, y: pos))
                context.addLine(to: CGPoint(x: canvasRect.width, y: pos))
            }
            context.strokePath()
            context.restoreGState()
        }

        if let hover = hoverPoint, hover.x >= 0, hover.x < canvas.width, hover.y >= 0, hover.y < canvas.height {
            let pixelRect = CGRect(
                x: CGFloat(hover.x) * zoom + 0.5,
                y: CGFloat(hover.y) * zoom + 0.5,
                width: max(1, zoom - 1),
                height: max(1, zoom - 1)
            )
            context.saveGState()
            context.setStrokeColor(NSColor.controlAccentColor.withAlphaComponent(0.95).cgColor)
            context.setLineWidth(zoom >= 6 ? 1.5 : 1)
            context.stroke(pixelRect)
            context.restoreGState()
        }
    }

    override func mouseMoved(with event: NSEvent) {
        onHoverChange?(pixelPoint(from: event))
    }

    override func mouseExited(with event: NSEvent) {
        onHoverChange?(nil)
    }

    override func mouseDown(with event: NSEvent) {
        handlePointerDown(event, isRightClick: event.modifierFlags.contains(.option))
    }

    override func mouseDragged(with event: NSEvent) {
        handlePointerDragged(event)
    }

    override func mouseUp(with event: NSEvent) {
        handlePointerUp(event)
    }

    override func rightMouseDown(with event: NSEvent) {
        handlePointerDown(event, isRightClick: true)
    }

    override func rightMouseDragged(with event: NSEvent) {
        handlePointerDragged(event)
    }

    override func rightMouseUp(with event: NSEvent) {
        handlePointerUp(event)
    }

    private func handlePointerDown(_ event: NSEvent, isRightClick: Bool) {
        guard let point = pixelPoint(from: event) else { return }
        onHoverChange?(point)
        isRightButtonDrag = isRightClick
        let colorIndex = activeColorIndex(isRightClick: isRightClick)

        switch selectedTool {
        case .eyedropper:
            if let sampled = canvas.colorIndex(at: point) {
                onPickColor?(sampled, isRightClick)
            }
        case .fill:
            onBeginUndoableEdit?()
            var updated = canvas
            updated.floodFill(at: point, colorIndex: colorIndex)
            canvas = updated
            renderedImage = updated.makeCGImage()
            needsDisplay = true
            onCanvasMutated?(updated)
        case .pencil, .eraser:
            onBeginUndoableEdit?()
            var updated = canvas
            let strokeColor = selectedTool == .eraser ? backgroundColorIndex : colorIndex
            updated.setPixel(at: point, colorIndex: strokeColor)
            workingCanvas = updated
            lastStrokePoint = point
            canvas = updated
            renderedImage = updated.makeCGImage()
            needsDisplay = true
            onCanvasMutated?(updated)
        case .line, .rectangle, .filledRectangle:
            dragStartPoint = point
            previewPoints = [point]
            previewColorIndex = colorIndex
            needsDisplay = true
            onPreviewChange?([point], colorIndex)
        }
    }

    private func handlePointerDragged(_ event: NSEvent) {
        guard let point = pixelPoint(from: event, clampToBounds: true) else { return }
        onHoverChange?(point)
        let colorIndex = activeColorIndex(isRightClick: isRightButtonDrag)

        switch selectedTool {
        case .pencil, .eraser:
            guard var updated = workingCanvas else { return }
            let strokeColor = selectedTool == .eraser ? backgroundColorIndex : colorIndex
            let start = lastStrokePoint ?? point
            updated.drawLine(from: start, to: point, colorIndex: strokeColor)
            workingCanvas = updated
            lastStrokePoint = point
            canvas = updated
            renderedImage = updated.makeCGImage()
            needsDisplay = true
            onCanvasMutated?(updated)
        case .line:
            guard let start = dragStartPoint else { return }
            let points = canvas.linePoints(from: start, to: point)
            previewPoints = points
            previewColorIndex = colorIndex
            needsDisplay = true
            onPreviewChange?(points, colorIndex)
        case .rectangle, .filledRectangle:
            guard let start = dragStartPoint else { return }
            let points = canvas.rectPoints(from: start, to: point, filled: selectedTool == .filledRectangle)
            previewPoints = points
            previewColorIndex = colorIndex
            needsDisplay = true
            onPreviewChange?(points, colorIndex)
        case .eyedropper:
            if let sampled = canvas.colorIndex(at: point) {
                onPickColor?(sampled, isRightButtonDrag)
            }
        case .fill:
            break
        }
    }

    private func handlePointerUp(_ event: NSEvent) {
        defer {
            dragStartPoint = nil
            lastStrokePoint = nil
            workingCanvas = nil
            isRightButtonDrag = false
        }

        switch selectedTool {
        case .line, .rectangle, .filledRectangle:
            guard let start = dragStartPoint,
                  let end = pixelPoint(from: event, clampToBounds: true) else {
                previewPoints = []
                needsDisplay = true
                onPreviewChange?([], foregroundColorIndex)
                return
            }
            let colorIndex = activeColorIndex(isRightClick: isRightButtonDrag)
            onBeginUndoableEdit?()
            var updated = canvas
            if selectedTool == .line {
                updated.drawLine(from: start, to: end, colorIndex: colorIndex)
            } else {
                updated.drawRect(from: start, to: end, colorIndex: colorIndex, filled: selectedTool == .filledRectangle)
            }
            previewPoints = []
            canvas = updated
            renderedImage = updated.makeCGImage()
            needsDisplay = true
            onPreviewChange?([], colorIndex)
            onCanvasMutated?(updated)
        default:
            break
        }
    }

    private func activeColorIndex(isRightClick: Bool) -> UInt8 {
        isRightClick ? backgroundColorIndex : foregroundColorIndex
    }

    private func pixelPoint(from event: NSEvent, clampToBounds: Bool = false) -> PixelPoint? {
        guard zoom > 0 else { return nil }
        let loc = convert(event.locationInWindow, from: nil)
        var x = Int(floor(loc.x / zoom))
        var y = Int(floor(loc.y / zoom))

        if clampToBounds {
            x = max(0, min(canvas.width - 1, x))
            y = max(0, min(canvas.height - 1, y))
            return PixelPoint(x: x, y: y)
        }

        guard x >= 0, x < canvas.width, y >= 0, y < canvas.height else {
            return nil
        }
        return PixelPoint(x: x, y: y)
    }
}
