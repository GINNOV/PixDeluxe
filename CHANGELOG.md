# Changelog

All notable changes to PixDeluxe are documented here.

## 1.3.1 (Build 116) - 2026-12-29

### Fixed

- Fixed launch and Dock reopen settings being ignored by suppressing SwiftUI's default `DocumentGroup` launch behavior on macOS 15+ (with macOS 14 fallback) and disabling app-centric open-panel override on startup.
- Default launch now opens straight into a new Pixel Editor canvas instead of showing an Open dialog or doing nothing.
- Skipped automatic launch actions when opening a document directly (e.g., from Finder or ADFinder), when documents are already restored, or during automated tests.
- Added unit tests (`LaunchSettingsTests`) covering default resolution, unknown-value fallback, persistence round-trip, launch gating, and Dock reopen handling.

### Changed

- Updated the Settings launch option label from **New Pixel Canvas** to **Open Pixel Editor** (preserving the stored preference value for compatibility) and increased the Settings window height to fit all four options cleanly.

## 1.3 (Build 115) - 2026-12-29

### Added

- Built-in indexed Amiga **Pixel-Art Editor** that opens by default on launch (`New Pixel Canvas`) and **File → New** (`Cmd+N`), with toggleable Edit/View mode for opened `.iff` images.
- Canvas sizing & bitplane presets: pixel-art grids (`16×16`, `32×32`, `64×64`, `128×128`), classic Amiga screens (`320×200` NTSC, `320×256` PAL, `640×256` HiRes), custom `W × H` (`1–1024`), 1–8 bitplanes (`2–256` colors), and starter palettes (**Deluxe Paint 16**, **Workbench 1.3**, **Deluxe Paint 32**, **Grayscale**).
- Core pixel-art tools (**Pencil**, **Eraser**, **Fill**, **Line**, **Rectangle**, **Filled Rectangle**, **Eyedropper**), right-click/Option-click background drawing, Undo/Redo, Flip Horizontal/Vertical, Clear Canvas, live cursor readout, toggleable pixel grid, zoom (`1×–32×`), and direct indexed RGB palette editing.
- Native lossless Amiga ILBM saving via **File → Save (`Cmd+S`)** and **Save As… (`Cmd+Shift+S`)**, backed by shared `ImageConverter.encodeILBM` and bounds-checked palette extraction.
- Unit tests (`PixelCanvasTests`) covering canvas presets, drawing primitives, large flood fills, resizing/depth clamping, and bit-for-bit ILBM round-trips.

### Changed

- Updated the document role to `Editor` so macOS enables creating and saving `.iff` files directly.
- Added **Image Browser**, **Edit/View**, and **Canvas** buttons to the document toolbar (keeping **About** in **PixDeluxe → About PixDeluxe**).

## 1.2 (Build 114) - 2026-12-29

### Added

- Bundled Finder Quick Look Preview (`PixDeluxePreviewExtension`) and Thumbnail (`PixDeluxeThumbnailExtension`) extensions directly inside `PixDeluxe.app`, powered by `swiftlibIFF` 1.0.0.
- Expanded exported Amiga IFF file extensions (`.iff`, `.ilbm`, `.lbm`, `.pbm`) and MIME type (`image/x-ilbm`) for Finder previews and thumbnails.

### Changed

- Removed the redundant `(i)` About button from the document toolbar and wired the custom About dialog to **PixDeluxe → About PixDeluxe**.

## 1.1 (Build 113) - 2026-12-28

### Added

- Migrated IFF/ILBM/PBM decoding to the shared, sanitizer-verified `swiftlibIFF` 1.0.0 SwiftPM package (`CSafeIFF` + `SwiftLibIFF`).
- Restored **Utilities → Generate and Copy Hexdump** (`Cmd+Shift+H`) with decoded chunky pixel output.
- Added save location prompt (`NSSavePanel`) for single-file **Convert to IFF…** and overlap protection for batch conversions.
- Added multi-color PNG/JPEG round-trip pixel assertions, metadata/Hexdump tests, and malformed IFF rejection coverage.

### Changed

- Reworked Image Browser scanning and thumbnail generation off the main thread with cancellation, batched updates, and downsampled thumbnails.
- Replaced per-pixel `NSColor` allocations and `pow` math in `ImageConverter` with value-type RGB quantization and ImageIO off-main-thread loading.
- Updated Export to default to the opened document's filename and present alerts on write failures.
- Tightened sandbox entitlements (removed unused Pictures and Downloads permissions) and removed legacy arm64-only `libCILBM.a` and unused C/Swift decoder code.
- Hardened Sparkle signing (`--ed-key-file -` via stdin), live `canCheckForUpdates` menu state, and universal DMG packaging.

### Fixed

- Fixed per-scanline HAM hold reset, premultiplied transparent RGB zeroing, CMAP-less grayscale decoding, and odd-width PBM row padding via `swiftlibIFF` 1.0.0.
- Fixed byte-swapped `pageDimensions` and verbatim `CAMG` `viewportMode` metadata reporting.
- Fixed Swift undefined-behavior dangling pointers and empty-image edge cases in `ImageConverter.quantize`.
- Fixed Image Browser launch/dock reopen when zero or multiple documents are open, real document file URL propagation for **Copy File Path**, Batch Conversion dialog Auto Layout & scrollable summaries, Image Details sheet close action, distinct toolbar icons, and `AboutView` links/typos.

## 1.0 (Build 112) - 2026-07-29

### Changed

- Completed Sparkle's sandboxed installer configuration so future
  EdDSA-signed updates can be installed from inside PixDeluxe.
- Embedded the Sparkle public key used to sign build 112 and added packaging
  checks that prevent publishing with a mismatched signing key.
- Added the missing **Check for Updates** command to the application menu.
- Enabled outbound network access required for Sparkle to retrieve appcasts and
  update archives from inside the sandbox.
- Documented Sentinel as a free first-install workaround for Macs that
  quarantine the unnotarized app.
- Build 112 is a one-time manual update; automatic updates resume after it is
  installed.

## 1.0 (Build 111) - 2026-07-28

### Added

- Batch PNG and JPEG conversion to Amiga IFF/ILBM.
- Shared 1–8 bitplane selection for a conversion batch.
- Progress reporting with current filename, completed count, and cancellation.
- Collision-safe output naming that preserves existing files.
- Per-file success and failure summaries.
- Automated coverage for PNG/JPEG conversion, bitplane boundaries, batch conversion, collisions, partial failures, and cancellation.

### Changed
- Lowered the minimum supported operating system to macOS Sonoma 14.0. ([user request](https://www.reddit.com/r/amiga/comments/1lvmi77/comment/ozill9p/?%24deep_link=true&context=1&correlation_id=7f87aa1c-523e-4bc6-b1ce-c3ef50cba189&ref=email_comment_reply&ref_campaign=email_comment_reply&ref_source=email&target_user=Improvement-Classic&%243p=e_as&_branch_match_id=1597521971339714550&utm_medium=Email+Amazon+SES&_branch_referrer=H4sIAAAAAAAAA32Q3W7CMAyFn6bcFdYGKCChaWKatKeI3NQt1vInJ23ZLvbscze4nZTIzsn5bCfXnGM6bTaMXUd5DTGuLfmPjYrPRb1V8Ywa0krSwDSQB6tHtufrQhXqpajfZM3zvL7zJjgRWDY4GkCiKA59TpJWdnLUNJJFunVoxxtq6nvdcpgTsp4IZwngO22Cn5AzLpXCF1l7jEsvJe129bZDjHoZs1CvmUcs6r0AGW9ZhOr3xIwWMgWvqROx6Q8NQGXKXa2w3LZmX7aVwdIo7HdPpoXqcBSOsRczOiCr74Nrxmg%2F%2F%2B60AReBBv%2BvKYWRDT4sImbgAbMe5Y2ivrvIYcIFKy8WUiKz%2BhYOmckPj884X64cHP4AobePyp8BAAA%3D))
- Restored Sparkle through Swift Package Manager.
- Made palette sampling deterministic.
- Made temporary conversion paths unique.

### Fixed

- Corrected generated ILBM BODY data to use scanline-interleaved bitplanes.
- Corrected ILBM row padding to use the required 16-bit alignment.
- Ensured generated IFF files can be opened by PixDeluxe after conversion.
