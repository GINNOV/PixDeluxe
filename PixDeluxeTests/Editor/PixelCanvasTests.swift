//
//  PixelCanvasTests.swift
//  PixDeluxeTests
//

import Foundation
import Testing
@testable import PixDeluxe

struct PixelCanvasTests {
    @Test("Blank canvas defaults to 32x32 4-plane 16-color indexed canvas")
    func blankCanvasDefaults() throws {
        let canvas = PixelCanvas.blank()
        #expect(canvas.width == 32)
        #expect(canvas.height == 32)
        #expect(canvas.nPlanes == 4)
        #expect(canvas.colorCount == 16)
        #expect(canvas.palette.count == 16)
        #expect(canvas.pixels.count == 1024)
        #expect(canvas.pixels.allSatisfy { $0 == 0 })
        let image = try #require(canvas.makeCGImage())
        #expect(image.width == 32)
        #expect(image.height == 32)
    }

    @Test("All presets and starter palettes produce exact color counts across 1...8 planes")
    func presetsAndStarterPalettes() {
        for preset in PixelCanvasPreset.allCases {
            #expect(preset.width > 0 && preset.width <= PixelCanvas.maxDimension)
            #expect(preset.height > 0 && preset.height <= PixelCanvas.maxDimension)
        }
        for starter in StarterPalette.allCases {
            for planes in 1...8 {
                let colors = starter.colors(forPlanes: planes)
                #expect(colors.count == (1 << planes))
            }
        }
    }

    @Test("Drawing primitives update expected pixels and clamp bounds")
    func drawingPrimitives() {
        var canvas = PixelCanvas.blank(width: 16, height: 16, nPlanes: 4)

        canvas.setPixel(at: PixelPoint(x: -1, y: 0), colorIndex: 2)
        canvas.setPixel(at: PixelPoint(x: 16, y: 0), colorIndex: 2)
        canvas.setPixel(at: PixelPoint(x: 2, y: 3), colorIndex: 5)
        #expect(canvas.colorIndex(at: PixelPoint(x: 2, y: 3)) == 5)

        // Out-of-range color index clamps to max palette index (15)
        canvas.setPixel(at: PixelPoint(x: 1, y: 1), colorIndex: 99)
        #expect(canvas.colorIndex(at: PixelPoint(x: 1, y: 1)) == 15)

        canvas.drawLine(from: PixelPoint(x: 0, y: 0), to: PixelPoint(x: 5, y: 5), colorIndex: 3)
        for i in 0...5 {
            #expect(canvas.colorIndex(at: PixelPoint(x: i, y: i)) == 3)
        }

        canvas.clear(to: 0)
        canvas.drawRect(from: PixelPoint(x: 2, y: 2), to: PixelPoint(x: 6, y: 6), colorIndex: 7, filled: false)
        #expect(canvas.colorIndex(at: PixelPoint(x: 2, y: 2)) == 7)
        #expect(canvas.colorIndex(at: PixelPoint(x: 6, y: 6)) == 7)
        #expect(canvas.colorIndex(at: PixelPoint(x: 4, y: 4)) == 0)

        // Same-color flood fill is a no-op
        canvas.floodFill(at: PixelPoint(x: 4, y: 4), colorIndex: 0)
        #expect(canvas.colorIndex(at: PixelPoint(x: 4, y: 4)) == 0)

        // Bounded interior flood fill leaves outside pixels untouched
        canvas.floodFill(at: PixelPoint(x: 4, y: 4), colorIndex: 9)
        #expect(canvas.colorIndex(at: PixelPoint(x: 4, y: 4)) == 9)
        #expect(canvas.colorIndex(at: PixelPoint(x: 3, y: 5)) == 9)
        #expect(canvas.colorIndex(at: PixelPoint(x: 0, y: 0)) == 0)

        canvas.clear(to: 0)
        canvas.drawRect(from: PixelPoint(x: 1, y: 1), to: PixelPoint(x: 3, y: 3), colorIndex: 4, filled: true)
        #expect(canvas.colorIndex(at: PixelPoint(x: 2, y: 2)) == 4)

        canvas.flipHorizontal()
        #expect(canvas.colorIndex(at: PixelPoint(x: 13, y: 2)) == 4)
        #expect(canvas.colorIndex(at: PixelPoint(x: 2, y: 2)) == 0)

        canvas.flipVertical()
        #expect(canvas.colorIndex(at: PixelPoint(x: 13, y: 13)) == 4)
        #expect(canvas.colorIndex(at: PixelPoint(x: 13, y: 2)) == 0)
    }

    @Test("Large 320x200 flood fill completes cleanly without stack overflow")
    func largeFloodFill() {
        var canvas = PixelCanvas.blank(width: 320, height: 200, nPlanes: 4)
        canvas.floodFill(at: PixelPoint(x: 160, y: 100), colorIndex: 6)
        #expect(canvas.pixels.allSatisfy { $0 == 6 })
    }

    @Test("Resize preserves overlapping pixels and depth change clamps indices")
    func resizeAndDepthChange() {
        var canvas = PixelCanvas.blank(width: 8, height: 8, nPlanes: 4)
        canvas.setPixel(at: PixelPoint(x: 0, y: 0), colorIndex: 14)
        canvas.setPixel(at: PixelPoint(x: 7, y: 7), colorIndex: 2)

        canvas.resize(width: 16, height: 12, backgroundIndex: 1)
        #expect(canvas.width == 16)
        #expect(canvas.height == 12)
        #expect(canvas.colorIndex(at: PixelPoint(x: 0, y: 0)) == 14)
        #expect(canvas.colorIndex(at: PixelPoint(x: 7, y: 7)) == 2)
        #expect(canvas.colorIndex(at: PixelPoint(x: 15, y: 11)) == 1)

        canvas.resize(width: 4, height: 4)
        #expect(canvas.width == 4)
        #expect(canvas.height == 4)
        #expect(canvas.colorIndex(at: PixelPoint(x: 0, y: 0)) == 14)

        canvas.changeDepth(nPlanes: 2)
        #expect(canvas.nPlanes == 2)
        #expect(canvas.colorCount == 4)
        #expect(canvas.palette.count == 4)
        #expect(canvas.colorIndex(at: PixelPoint(x: 0, y: 0)) == 3)
    }

    @Test("Untitled document boots in editor and round-trips ILBM bit-for-bit")
    func losslessILBMRoundTrip() throws {
        var doc = PixDeluxeDocument()
        #expect(doc.startsInEditor == true)
        var canvas = try #require(doc.canvas)

        canvas.setPaletteColor(RGBColor(r: 0x12, g: 0x34, b: 0x56), at: 5)
        canvas.drawRect(from: PixelPoint(x: 2, y: 2), to: PixelPoint(x: 10, y: 8), colorIndex: 5, filled: true)
        canvas.drawLine(from: PixelPoint(x: 0, y: 0), to: PixelPoint(x: 31, y: 31), colorIndex: 2)
        doc.applyCanvas(canvas)

        let data = try canvas.encodeILBM()
        let reopened = try PixDeluxeDocument(data: data, filename: "sprite.iff")
        #expect(reopened.startsInEditor == false)
        let reopenedCanvas = try #require(reopened.canvas)

        #expect(reopenedCanvas.width == canvas.width)
        #expect(reopenedCanvas.height == canvas.height)
        #expect(reopenedCanvas.nPlanes == canvas.nPlanes)
        #expect(reopenedCanvas.palette == canvas.palette)
        #expect(reopenedCanvas.pixels == canvas.pixels)
        #expect(reopened.details?.width == 32)
        #expect(reopened.details?.height == 32)
        #expect(reopened.details?.depth == 4)

        // Edit reopened document and verify change persists on re-save
        var edited = reopenedCanvas
        edited.setPixel(at: PixelPoint(x: 15, y: 15), colorIndex: 11)
        var mutableReopened = reopened
        mutableReopened.applyCanvas(edited)
        let reSaved = try #require(mutableReopened.canvas).encodeILBM()
        let third = try PixDeluxeDocument(data: reSaved, filename: "sprite.iff")
        #expect(try #require(third.canvas).colorIndex(at: PixelPoint(x: 15, y: 15)) == 11)
    }
}
