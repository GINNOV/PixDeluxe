//
//  PixelCanvas.swift
//  PixDeluxe
//

import CoreGraphics
import Foundation

struct PixelPoint: Equatable, Hashable, Sendable {
    let x: Int
    let y: Int
}

enum PixelCanvasPreset: String, CaseIterable, Identifiable, Sendable {
    case sprite16 = "16 × 16"
    case icon32 = "32 × 32"
    case tile64 = "64 × 64"
    case sprite128 = "128 × 128"
    case amigaNTSC = "320 × 200 (Amiga NTSC)"
    case amigaPAL = "320 × 256 (Amiga PAL)"
    case amigaHiRes = "640 × 256 (Amiga HiRes)"

    var id: String { rawValue }

    var width: Int {
        switch self {
        case .sprite16: return 16
        case .icon32: return 32
        case .tile64: return 64
        case .sprite128: return 128
        case .amigaNTSC: return 320
        case .amigaPAL: return 320
        case .amigaHiRes: return 640
        }
    }

    var height: Int {
        switch self {
        case .sprite16: return 16
        case .icon32: return 32
        case .tile64: return 64
        case .sprite128: return 128
        case .amigaNTSC: return 200
        case .amigaPAL: return 256
        case .amigaHiRes: return 256
        }
    }
}

enum StarterPalette: String, CaseIterable, Identifiable, Sendable {
    case deluxePaint16 = "Deluxe Paint 16"
    case workbench13 = "Workbench 1.3"
    case deluxePaint32 = "Deluxe Paint 32"
    case grayscale = "Grayscale"

    var id: String { rawValue }

    func colors(forPlanes nPlanes: Int) -> [RGBColor] {
        let clampedPlanes = max(1, min(8, nPlanes))
        let targetCount = 1 << clampedPlanes

        let base: [RGBColor]
        switch self {
        case .workbench13:
            base = [
                RGBColor(r: 0x00, g: 0x55, b: 0xAA), // Amiga Blue
                RGBColor(r: 0xFF, g: 0xFF, b: 0xFF), // White
                RGBColor(r: 0x00, g: 0x00, b: 0x00), // Black
                RGBColor(r: 0xFF, g: 0x88, b: 0x00)  // Amiga Orange
            ]
        case .deluxePaint16:
            base = Self.classicDPaint16
        case .deluxePaint32:
            base = Self.classicDPaint32
        case .grayscale:
            let denominator = max(1, targetCount - 1)
            return (0..<targetCount).map { i in
                let value = UInt8((i * 255) / denominator)
                return RGBColor(r: value, g: value, b: value)
            }
        }

        if base.count >= targetCount {
            return Array(base.prefix(targetCount))
        }

        var result = base
        let remaining = targetCount - base.count
        for i in 0..<remaining {
            let hue = Double(i) / Double(max(1, remaining))
            let band = i % 3
            let saturation = band == 0 ? 0.85 : (band == 1 ? 0.55 : 0.95)
            let brightness = band == 0 ? 0.95 : (band == 1 ? 0.95 : 0.60)
            result.append(Self.rgbFromHSV(h: hue, s: saturation, v: brightness))
        }
        return result
    }

    private static let classicDPaint16: [RGBColor] = [
        RGBColor(r: 0x00, g: 0x00, b: 0x00), // Black
        RGBColor(r: 0xFF, g: 0xFF, b: 0xFF), // White
        RGBColor(r: 0xDD, g: 0x00, b: 0x00), // Red
        RGBColor(r: 0xFF, g: 0x88, b: 0x00), // Orange
        RGBColor(r: 0xFF, g: 0xDD, b: 0x00), // Yellow
        RGBColor(r: 0x88, g: 0xDD, b: 0x00), // Lime
        RGBColor(r: 0x00, g: 0xAA, b: 0x22), // Green
        RGBColor(r: 0x00, g: 0xCC, b: 0xAA), // Teal
        RGBColor(r: 0x00, g: 0x88, b: 0xFF), // Sky Blue
        RGBColor(r: 0x00, g: 0x33, b: 0xAA), // Amiga Blue
        RGBColor(r: 0x66, g: 0x22, b: 0xCC), // Indigo
        RGBColor(r: 0xCC, g: 0x22, b: 0xAA), // Magenta
        RGBColor(r: 0xFF, g: 0x99, b: 0xAA), // Pink
        RGBColor(r: 0x88, g: 0x55, b: 0x22), // Brown
        RGBColor(r: 0x55, g: 0x55, b: 0x55), // Dark Gray
        RGBColor(r: 0xAA, g: 0xAA, b: 0xAA)  // Light Gray
    ]

    private static let classicDPaint32: [RGBColor] = classicDPaint16 + [
        RGBColor(r: 0x22, g: 0x22, b: 0x33),
        RGBColor(r: 0x44, g: 0x00, b: 0x00),
        RGBColor(r: 0x88, g: 0x11, b: 0x11),
        RGBColor(r: 0xFF, g: 0x55, b: 0x44),
        RGBColor(r: 0x44, g: 0x22, b: 0x00),
        RGBColor(r: 0xCC, g: 0x88, b: 0x55),
        RGBColor(r: 0xFF, g: 0xCC, b: 0x99),
        RGBColor(r: 0x22, g: 0x44, b: 0x11),
        RGBColor(r: 0x44, g: 0x88, b: 0x22),
        RGBColor(r: 0x88, g: 0xFF, b: 0xAA),
        RGBColor(r: 0x00, g: 0x44, b: 0x55),
        RGBColor(r: 0x44, g: 0xDD, b: 0xFF),
        RGBColor(r: 0x11, g: 0x11, b: 0x66),
        RGBColor(r: 0x66, g: 0x88, b: 0xFF),
        RGBColor(r: 0x44, g: 0x11, b: 0x55),
        RGBColor(r: 0xDD, g: 0x88, b: 0xFF)
    ]

    private static func rgbFromHSV(h: Double, s: Double, v: Double) -> RGBColor {
        let sector = h * 6.0
        let i = Int(floor(sector)) % 6
        let f = sector - floor(sector)
        let p = v * (1.0 - s)
        let q = v * (1.0 - f * s)
        let t = v * (1.0 - (1.0 - f) * s)
        let (r, g, b): (Double, Double, Double)
        switch i {
        case 0: (r, g, b) = (v, t, p)
        case 1: (r, g, b) = (q, v, p)
        case 2: (r, g, b) = (p, v, t)
        case 3: (r, g, b) = (p, q, v)
        case 4: (r, g, b) = (t, p, v)
        default: (r, g, b) = (v, p, q)
        }
        return RGBColor(
            r: UInt8(max(0, min(255, Int((r * 255.0).rounded())))),
            g: UInt8(max(0, min(255, Int((g * 255.0).rounded())))),
            b: UInt8(max(0, min(255, Int((b * 255.0).rounded()))))
        )
    }
}

struct PixelCanvas: Equatable, Sendable {
    static let maxDimension = 1024

    var width: Int
    var height: Int
    var nPlanes: Int
    var palette: [RGBColor]
    var pixels: [UInt8]

    var colorCount: Int { 1 << nPlanes }

    init(width: Int, height: Int, nPlanes: Int, palette: [RGBColor], pixels: [UInt8]) {
        let clampedPlanes = max(1, min(8, nPlanes))
        let clampedWidth = max(1, min(Self.maxDimension, width))
        let clampedHeight = max(1, min(Self.maxDimension, height))
        let expectedColors = 1 << clampedPlanes
        let expectedPixels = clampedWidth * clampedHeight

        var normalizedPalette = Array(palette.prefix(expectedColors))
        if normalizedPalette.count < expectedColors {
            normalizedPalette.append(contentsOf: repeatElement(RGBColor(r: 0, g: 0, b: 0), count: expectedColors - normalizedPalette.count))
        }

        let maxIndex = UInt8(expectedColors - 1)
        var normalizedPixels: [UInt8]
        if pixels.count == expectedPixels {
            normalizedPixels = pixels.map { min($0, maxIndex) }
        } else {
            normalizedPixels = [UInt8](repeating: 0, count: expectedPixels)
            let count = min(pixels.count, expectedPixels)
            for i in 0..<count {
                normalizedPixels[i] = min(pixels[i], maxIndex)
            }
        }

        self.width = clampedWidth
        self.height = clampedHeight
        self.nPlanes = clampedPlanes
        self.palette = normalizedPalette
        self.pixels = normalizedPixels
    }

    static func blank(
        width: Int = 32,
        height: Int = 32,
        nPlanes: Int = 4,
        starterPalette: StarterPalette = .deluxePaint16
    ) -> PixelCanvas {
        let clampedPlanes = max(1, min(8, nPlanes))
        let clampedWidth = max(1, min(maxDimension, width))
        let clampedHeight = max(1, min(maxDimension, height))
        return PixelCanvas(
            width: clampedWidth,
            height: clampedHeight,
            nPlanes: clampedPlanes,
            palette: starterPalette.colors(forPlanes: clampedPlanes),
            pixels: [UInt8](repeating: 0, count: clampedWidth * clampedHeight)
        )
    }

    func colorIndex(at point: PixelPoint) -> UInt8? {
        guard point.x >= 0, point.x < width, point.y >= 0, point.y < height else {
            return nil
        }
        return pixels[point.y * width + point.x]
    }

    mutating func setPixel(at point: PixelPoint, colorIndex: UInt8) {
        guard point.x >= 0, point.x < width, point.y >= 0, point.y < height else {
            return
        }
        let maxIndex = UInt8(colorCount - 1)
        pixels[point.y * width + point.x] = min(colorIndex, maxIndex)
    }

    func linePoints(from start: PixelPoint, to end: PixelPoint) -> [PixelPoint] {
        var points = [PixelPoint]()
        var x0 = start.x
        var y0 = start.y
        let x1 = end.x
        let y1 = end.y

        let dx = abs(x1 - x0)
        let dy = -abs(y1 - y0)
        let sx = x0 < x1 ? 1 : -1
        let sy = y0 < y1 ? 1 : -1
        var err = dx + dy

        while true {
            points.append(PixelPoint(x: x0, y: y0))
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy {
                err += dy
                x0 += sx
            }
            if e2 <= dx {
                err += dx
                y0 += sy
            }
        }
        return points
    }

    mutating func drawLine(from start: PixelPoint, to end: PixelPoint, colorIndex: UInt8) {
        for point in linePoints(from: start, to: end) {
            setPixel(at: point, colorIndex: colorIndex)
        }
    }

    func rectPoints(from start: PixelPoint, to end: PixelPoint, filled: Bool) -> [PixelPoint] {
        let minX = min(start.x, end.x)
        let maxX = max(start.x, end.x)
        let minY = min(start.y, end.y)
        let maxY = max(start.y, end.y)

        var points = [PixelPoint]()
        if filled {
            for y in minY...maxY {
                for x in minX...maxX {
                    points.append(PixelPoint(x: x, y: y))
                }
            }
        } else {
            for x in minX...maxX {
                points.append(PixelPoint(x: x, y: minY))
                if maxY != minY {
                    points.append(PixelPoint(x: x, y: maxY))
                }
            }
            if maxY - minY > 1 {
                for y in (minY + 1)..<maxY {
                    points.append(PixelPoint(x: minX, y: y))
                    if maxX != minX {
                        points.append(PixelPoint(x: maxX, y: y))
                    }
                }
            }
        }
        return points
    }

    mutating func drawRect(from start: PixelPoint, to end: PixelPoint, colorIndex: UInt8, filled: Bool) {
        for point in rectPoints(from: start, to: end, filled: filled) {
            setPixel(at: point, colorIndex: colorIndex)
        }
    }

    mutating func floodFill(at start: PixelPoint, colorIndex: UInt8) {
        guard let target = self.colorIndex(at: start) else { return }
        let replacement = min(colorIndex, UInt8(colorCount - 1))
        guard target != replacement else { return }

        var stack = [Int]()
        stack.reserveCapacity(min(width * height, 4096))
        stack.append(start.y * width + start.x)

        while let idx = stack.popLast() {
            if pixels[idx] != target { continue }
            pixels[idx] = replacement

            let x = idx % width
            let y = idx / width
            if x > 0 && pixels[idx - 1] == target {
                stack.append(idx - 1)
            }
            if x + 1 < width && pixels[idx + 1] == target {
                stack.append(idx + 1)
            }
            if y > 0 && pixels[idx - width] == target {
                stack.append(idx - width)
            }
            if y + 1 < height && pixels[idx + width] == target {
                stack.append(idx + width)
            }
        }
    }

    mutating func clear(to colorIndex: UInt8 = 0) {
        let clamped = min(colorIndex, UInt8(colorCount - 1))
        pixels = [UInt8](repeating: clamped, count: width * height)
    }

    mutating func flipHorizontal() {
        for y in 0..<height {
            let rowStart = y * width
            var left = 0
            var right = width - 1
            while left < right {
                pixels.swapAt(rowStart + left, rowStart + right)
                left += 1
                right -= 1
            }
        }
    }

    mutating func flipVertical() {
        var top = 0
        var bottom = height - 1
        while top < bottom {
            let topStart = top * width
            let bottomStart = bottom * width
            for x in 0..<width {
                pixels.swapAt(topStart + x, bottomStart + x)
            }
            top += 1
            bottom -= 1
        }
    }

    mutating func resize(width newWidth: Int, height newHeight: Int, backgroundIndex: UInt8 = 0) {
        let clampedWidth = max(1, min(Self.maxDimension, newWidth))
        let clampedHeight = max(1, min(Self.maxDimension, newHeight))
        let bg = min(backgroundIndex, UInt8(colorCount - 1))
        var newPixels = [UInt8](repeating: bg, count: clampedWidth * clampedHeight)

        let copyWidth = min(width, clampedWidth)
        let copyHeight = min(height, clampedHeight)
        for y in 0..<copyHeight {
            let srcStart = y * width
            let dstStart = y * clampedWidth
            newPixels[dstStart..<(dstStart + copyWidth)] = pixels[srcStart..<(srcStart + copyWidth)]
        }

        width = clampedWidth
        height = clampedHeight
        pixels = newPixels
    }

    mutating func changeDepth(nPlanes newPlanes: Int, starterPalette: StarterPalette? = nil) {
        let clampedPlanes = max(1, min(8, newPlanes))
        let targetColors = 1 << clampedPlanes
        let maxIndex = UInt8(targetColors - 1)

        if let starterPalette {
            palette = starterPalette.colors(forPlanes: clampedPlanes)
        } else if palette.count < targetColors {
            palette.append(contentsOf: repeatElement(RGBColor(r: 0, g: 0, b: 0), count: targetColors - palette.count))
        } else if palette.count > targetColors {
            palette = Array(palette.prefix(targetColors))
        }

        nPlanes = clampedPlanes
        for i in pixels.indices where pixels[i] > maxIndex {
            pixels[i] = maxIndex
        }
    }

    mutating func setPaletteColor(_ color: RGBColor, at index: Int) {
        guard index >= 0, index < palette.count else { return }
        palette[index] = color
    }

    func makeCGImage() -> CGImage? {
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var rgba = [UInt8](repeating: 255, count: bytesPerRow * height)

        for i in 0..<(width * height) {
            let colorIndex = Int(pixels[i])
            let color = colorIndex < palette.count ? palette[colorIndex] : RGBColor(r: 0, g: 0, b: 0)
            let offset = i * 4
            rgba[offset] = color.r
            rgba[offset + 1] = color.g
            rgba[offset + 2] = color.b
            rgba[offset + 3] = 255
        }

        let data = Data(rgba)
        guard let provider = CGDataProvider(data: data as CFData),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }

        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    func makeDetails(fileName: String, filePath: String) -> IFFImageDetails {
        IFFImageDetails(
            fileName: fileName,
            filePath: filePath,
            width: width,
            height: height,
            depth: nPlanes,
            colors: colorCount,
            compression: "None",
            masking: "None",
            aspectRatio: "1:1",
            pageDimensions: "\(min(width, Int(Int16.max)))x\(min(height, Int(Int16.max)))",
            viewportMode: nil,
            formType: "ILBM",
            hasCMAP: true
        )
    }

    func encodeILBM() throws -> Data {
        try ImageConverter.encodeILBM(
            indexedPixels: pixels,
            palette: palette,
            width: width,
            height: height,
            nPlanes: nPlanes
        )
    }
}
