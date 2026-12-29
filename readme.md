# PixDeluxe

Native macOS pixel-art editor, viewer, folder browser, metadata & hexdump inspector, batch PNG/JPEG ↔ IFF converter, and built-in Finder Quick Look previewer for Amiga IFF/ILBM/PBM images.

[![Download Latest Release](https://img.shields.io/github/v/release/GINNOV/PixDeluxe?label=Download%20Latest%20Release&style=for-the-badge&color=2ea043)](https://github.com/GINNOV/PixDeluxe/releases/latest) [![Changelog](https://img.shields.io/badge/Changelog-What's%20New-0969da?style=for-the-badge)](CHANGELOG.md) [![ginnov.github.io](https://img.shields.io/badge/Website-ginnov.github.io-6e40c9?style=for-the-badge)](https://ginnov.github.io)

![PixDeluxe displaying an Amiga IFF image](docs/screenshot.png)

## Install

Requires **macOS 14 or later**. Download the latest universal (Apple silicon & Intel) DMG from [Releases](https://github.com/GINNOV/PixDeluxe/releases/latest), drag **PixDeluxe** into **Applications**, and open it once to register the built-in Finder Quick Look previews and thumbnails for `.iff`, `.ilbm`, `.lbm`, and `.pbm` files.

Because the app is not notarized with Apple, macOS may block the first launch — remove quarantine with `xattr -rc "/Applications/PixDeluxe.app"` or drag it onto [Sentinel](https://github.com/alienator88/Sentinel) (**Unquarantine** only, not self-sign). Once installed, updates are built in via **PixDeluxe → Check for Updates…**.

## Want to build or tweak the code yourself?

Give this to your coding agent to get PixDeluxe built and running locally if you want to massage the code yourself:

```text
Clone https://github.com/GINNOV/PixDeluxe and build and test PixDeluxe.xcodeproj on macOS 14+ (SwiftPM dependencies swiftlibIFF and Sparkle resolve automatically). Launch the app and let me know when it's ready to edit.
```

## More in the Amiga Suite

Part of the open-source Amiga tools collection at [ginnov.github.io](https://ginnov.github.io):

| Project | What it does |
| --- | --- |
| [ADFinder](https://github.com/GINNOV/ADFinder) | Finder-style macOS manager for ADF/HDF disks — X-Copy Pro, NDOS trackloaders, DD/HD & RDB partitions, Bootblock Manager & Edit in PixDeluxe |
| [AmigaROMExplorer](https://github.com/GINNOV/AmigaROMExplorer) | macOS Kickstart ROM workbench, custom ROM builder, visual KS 1.3 boot screen editor, split-chip/EPROM prep, Quick Look & MCP server |
| [AuDeluxe](https://github.com/GINNOV/AuDeluxe) | macOS tracker player with ProTracker 2.3D view & Paula scope, IFF 8SVX, ADF audio extractor, WAV export & playable Quick Look |
| [IFFViewer](https://github.com/GINNOV/IFFViewer) | Standalone macOS Finder thumbnails & Spacebar Quick Look previews for Amiga IFF images |
| [AmigaPlayground](https://github.com/GINNOV/AmigaPlayground) | Native macOS 68k assembly IDE with local Apple Silicon MLX AI, `vasm`, ADF export & emulator integration |
| [AmigaLoginScreen](https://github.com/GINNOV/AmigaLoginScreen) | Universal macOS droplet & CLI for classic Kickstart boot screens or pixel art on desktop & macOS 14+ lock screen |
| [send2adf](https://github.com/GINNOV/send2adf) | Lightweight C CLI to package files & folders into bootable 880 KB Amiga ADF disk images |
| [swiftlibIFF](https://github.com/GINNOV/swiftlibIFF) | Memory-safe zero-dependency Swift Package (`CSafeIFF` + `SwiftLibIFF`) for decoding Amiga IFF/ILBM/PBM images |
| [aMiLa](https://github.com/GINNOV/aMiLa) | Amiga 68k AI fine-tuning pipeline, MLX runtime, verified ASM/C dataset corpus & vAmigaWeb MCP server |
| [amiga-tutorials](https://github.com/GINNOV/amiga-tutorials) | Commodore Amiga 68k assembly tutorials, *Total Amiga Assembler* archive & NDK 3.9 starter project |

## Links & Credits

- [More screenshots & info](https://ginnov.github.io/littlethings/amiga/pixdeluxe_learnmore.html) · [ADFinder](https://github.com/GINNOV/ADFinder) · [CHANGELOG.md](CHANGELOG.md) · [Releases](https://github.com/GINNOV/PixDeluxe/releases/latest)
- Powered by [swiftlibIFF](https://github.com/GINNOV/swiftlibIFF) · App icon credit: [Amitopia](https://amitopia.com/new-jpeg-and-iff-datatypes-improves-speed-a-lot/) · [LICENSE](LICENSE)
