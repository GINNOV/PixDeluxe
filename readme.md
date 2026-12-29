# PixDeluxe

Native macOS viewer, folder browser, metadata inspector, and batch PNG/JPEG converter for Amiga IFF/ILBM/PBM images.

[![Download Latest Release](https://img.shields.io/github/v/release/GINNOV/PixDeluxe?label=Download%20Latest%20Release&style=for-the-badge&color=2ea043)](https://github.com/GINNOV/PixDeluxe/releases/latest) [![Changelog](https://img.shields.io/badge/Changelog-What's%20New-0969da?style=for-the-badge)](CHANGELOG.md)

![PixDeluxe displaying an Amiga IFF image](docs/screenshot.png)

## Install

Requires **macOS 14 or later**. Download the latest universal (Apple silicon & Intel) DMG from [Releases](https://github.com/GINNOV/PixDeluxe/releases/latest) and drag **PixDeluxe** into **Applications**.

Because the app is not notarized with Apple, macOS may block the first launch — remove quarantine with `xattr -rc "/Applications/PixDeluxe.app"` or drag it onto [Sentinel](https://github.com/alienator88/Sentinel) (**Unquarantine** only, not self-sign). Once installed, updates are built in via **PixDeluxe → Check for Updates…**.

## Want to build or tweak the code yourself?

Give this to your coding agent to get PixDeluxe built and running locally if you want to massage the code yourself:

```text
Clone https://github.com/GINNOV/PixDeluxe and build and test PixDeluxe.xcodeproj on macOS 14+ (SwiftPM dependencies swiftlibIFF and Sparkle resolve automatically). Launch the app and let me know when it's ready to edit.
```

## Links & Credits

- [More screenshots & info](https://ginnov.github.io/littlethings/amiga/pixdeluxe_learnmore.html) · [ADFinder](https://github.com/GINNOV/ADFinder) · [CHANGELOG.md](CHANGELOG.md) · [Releases](https://github.com/GINNOV/PixDeluxe/releases/latest)
- Powered by [swiftlibIFF](https://github.com/GINNOV/swiftlibIFF) · App icon credit: [Amitopia](https://amitopia.com/new-jpeg-and-iff-datatypes-improves-speed-a-lot/) · [LICENSE](LICENSE)
