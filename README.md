# Folios

**Local Google Slides for Mac.** Offline presentation editor — open `.pptx`, edit on a real canvas, present, export PDF. Decks stay on your machine.

## What’s in this repo

| Path | Purpose |
|------|---------|
| `Folios/` | Native macOS app (SwiftUI + AppKit) |
| `FoliosTests/` | Import + document tests |
| `dist/` | Approved browser preview + build brief |
| `sample/FieldNotes.folios` | Bundled sample deck |
| `project.yml` | XcodeGen project definition |
| `AGENTS.md` | Instructions for AI agents working on Folios |

## Run

```bash
xcodegen generate
open Folios.xcodeproj
```

Or:

```bash
xcodebuild -project Folios.xcodeproj -scheme Folios -configuration Debug -derivedDataPath .build/xcode build
open .build/xcode/Build/Products/Debug/Folios.app
```

Details: [BUILD.md](BUILD.md).

## Formats

- **Open:** `.pptx` (PowerPoint / Google Slides export)
- **Edit/save:** `.folios` (Folios JSON, 1280×720)
- **Export:** PDF (one 16:9 page per slide)

## Browser preview

```bash
python3 -m http.server 8080 --directory dist
# http://localhost:8080
```
