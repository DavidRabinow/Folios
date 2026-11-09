# PresentDeck (Folios) — agent brief

## Mission

Create **PresentDeck**: a **local Google Slides for Mac** — offline presentation editing that opens `.pptx`, edits smoothly, presents, and exports PDF — without requiring the cloud. App Store display name is **PresentDeck** (bundle id remains `app.folios.Folios`).

North star UX: Google Slides (welcome gallery, filmstrip, canvas, Present, Export PDF).  
North star product: private, local-first productivity on macOS.

## Protect the work

- Do **not** delete project sources, `dist/`, `sample/`, or user documents.
- Do **not** discard uncommitted work or rewrite published history unless asked.
- Commit and push meaningful progress so nothing lives only in `/tmp` or DerivedData.

## Current stack

- Native macOS 14+ app via XcodeGen (`project.yml` → `Folios.xcodeproj`)
- Document model: `.folios` JSON v1 (1280×720)
- Import: `.pptx` (OOXML) through `PPTXImporter`
- Preview reference: `dist/`

## Verify

```bash
xcodegen generate
xcodebuild -project Folios.xcodeproj -scheme Folios -configuration Debug -derivedDataPath .build/xcode build
xcodebuild -project Folios.xcodeproj -scheme Folios -configuration Debug -derivedDataPath .build/xcode test
open .build/xcode/Build/Products/Debug/Folios.app
```

See `.cursor/rules/folios-oversight.mdc` for standing rules.
