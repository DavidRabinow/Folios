# Folios

Folios is a local-first presentation editor. This repository contains:

- `dist/` — approved browser preview (static HTML/JS/CSS)
- `Folios/` — native macOS app (SwiftUI + AppKit canvas)
- `sample/FieldNotes.folios` — five-slide sample deck

Design units are **1280 × 720**. Document format is v1 JSON with the `.folios` extension.

## Preview (browser)

```bash
python3 -m http.server 8080 --directory dist
# open http://localhost:8080
```

## Native macOS app

See [BUILD.md](BUILD.md). Quick start:

```bash
xcodegen generate
open Folios.xcodeproj
```

Or build from the CLI:

```bash
xcodebuild -project Folios.xcodeproj -scheme Folios -configuration Debug -derivedDataPath .build/xcode build
open .build/xcode/Build/Products/Debug/Folios.app
```

## Native brief

Stage goals and verification checklist: [dist/Folios-Cursor-Brief.md](dist/Folios-Cursor-Brief.md).
