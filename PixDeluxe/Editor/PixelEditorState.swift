//
//  PixelEditorState.swift
//  PixDeluxe
//

import CoreGraphics
import Foundation

enum PixelTool: String, CaseIterable, Identifiable, Sendable {
    case pencil = "Pencil"
    case eraser = "Eraser"
    case fill = "Fill"
    case line = "Line"
    case rectangle = "Rectangle"
    case filledRectangle = "Filled Rectangle"
    case eyedropper = "Eyedropper"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .pencil: return "pencil"
        case .eraser: return "eraser"
        case .fill: return "drop.fill"
        case .line: return "line.diagonal"
        case .rectangle: return "rectangle"
        case .filledRectangle: return "rectangle.fill"
        case .eyedropper: return "eyedropper"
        }
    }

    var shortcutKey: Character {
        switch self {
        case .pencil: return "b"
        case .eraser: return "e"
        case .fill: return "g"
        case .line: return "l"
        case .rectangle: return "r"
        case .filledRectangle: return "f"
        case .eyedropper: return "i"
        }
    }

    var helpText: String {
        "\(rawValue) (\(shortcutKey.uppercased()))"
    }
}

@MainActor
final class PixelEditorState: ObservableObject {
    private static let maxUndoDepth = 50

    @Published var selectedTool: PixelTool = .pencil
    @Published var foregroundColorIndex: UInt8 = 1
    @Published var backgroundColorIndex: UInt8 = 0
    @Published var zoom: CGFloat = 12
    @Published var showGrid: Bool = true
    @Published var hoverPoint: PixelPoint?
    @Published var previewPoints: [PixelPoint] = []
    @Published var previewColorIndex: UInt8 = 1
    @Published private(set) var canUndo: Bool = false
    @Published private(set) var canRedo: Bool = false

    private var undoStack: [PixelCanvas] = []
    private var redoStack: [PixelCanvas] = []

    func recordUndoSnapshot(_ canvas: PixelCanvas) {
        if let last = undoStack.last, last == canvas {
            return
        }
        undoStack.append(canvas)
        if undoStack.count > Self.maxUndoDepth {
            undoStack.removeFirst(undoStack.count - Self.maxUndoDepth)
        }
        redoStack.removeAll()
        canUndo = !undoStack.isEmpty
        canRedo = false
    }

    func undo(current: PixelCanvas) -> PixelCanvas? {
        guard let previous = undoStack.popLast() else { return nil }
        redoStack.append(current)
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
        return previous
    }

    func redo(current: PixelCanvas) -> PixelCanvas? {
        guard let next = redoStack.popLast() else { return nil }
        undoStack.append(current)
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
        return next
    }

    func clearHistory() {
        undoStack.removeAll()
        redoStack.removeAll()
        canUndo = false
        canRedo = false
    }

    func swapColors() {
        swap(&foregroundColorIndex, &backgroundColorIndex)
    }

    func clampColorIndices(for colorCount: Int) {
        let maxIndex = UInt8(max(0, min(255, colorCount - 1)))
        if foregroundColorIndex > maxIndex {
            foregroundColorIndex = maxIndex
        }
        if backgroundColorIndex > maxIndex {
            backgroundColorIndex = maxIndex
        }
    }

    static func defaultZoom(for width: Int, height: Int) -> CGFloat {
        let maxSide = max(width, height)
        if maxSide <= 16 { return 16 }
        if maxSide <= 32 { return 12 }
        if maxSide <= 64 { return 8 }
        if maxSide <= 128 { return 4 }
        if maxSide <= 320 { return 2 }
        return 1
    }

    static let zoomLevels: [CGFloat] = [1, 2, 3, 4, 6, 8, 12, 16, 24, 32]

    func zoomIn() {
        if let next = Self.zoomLevels.first(where: { $0 > zoom }) {
            zoom = next
        }
    }

    func zoomOut() {
        if let prev = Self.zoomLevels.last(where: { $0 < zoom }) {
            zoom = prev
        }
    }
}
