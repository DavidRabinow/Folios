# Folios native build brief for Cursor

Build Folios as an offline native macOS presentation editor. Use the approved Folios browser preview in this repository as the visual and behavioral reference. Preserve Google Slides' desktop editing workflow closely. Match its menu ordering, compact contextual formatting toolbar, numbered slide filmstrip, rulers, selection affordances, guide feedback, central canvas and speaker notes. Keep the original Folios icon, the five-slide Field Notes deck and local file actions.

## Build the native app after the preview review

Inspect the preview and any review notes first. Keep changes in stages and produce a working build at the end of each stage. Use SwiftUI and AppKit, targeting macOS 14+. Create Folios.xcodeproj with a shared Folios scheme, app target and test target. Build a true document-based Mac app with an AppKit canvas and an in-place text editor where it improves input and rendering fidelity. Support Apple Silicon and Intel Macs on the target OS. The app must work offline.

## Core editor

- Match the approved preview first. Implement File, Edit, View, Insert, Format, Slide, Arrange, Tools and Help. Use native menus, standard Mac shortcuts, accessible labels, dark and light chrome, and controls that adapt to what is selected.
- Implement blank, title, title-and-body and two-column layouts, thumbnail reordering, slide duplication, speaker notes, page zoom, snapping, multi-select, nudge, resize, rotation, align and layer controls. Undo an entire gesture in one action. Commands must reach the focused deck in multi-window mode.
- Support text boxes, pasted text and images, Finder drag and drop, shapes, and lines. Make font family, size, bold, italic, underline, strikethrough, color, alignment, line spacing, bullets and numbered lists available in the toolbar. Native text editing should preserve selection, wrapping and clipboard behavior. Extend the document version if introducing per-range formatting. Maintain compatibility with existing decks.
- Import the preview's v1 .folios JSON, using 1280 × 720 coordinates. Preserve images and notes. Decode the bundled Field Notes vector artwork from a trusted asset or convert it to a bundled raster asset. Validate imported formats. Integrate native Open, Save, Save As and safe autosave. Package images with the deck.
- Reuse layout and rendering across thumbnails, editing, full-screen presentation and PDF. Make PDF export a direct native export with one full-bleed 16:9 page per slide, embedded or faithful text, and no editor chrome. Preserve selected slide across entering and exiting presentation.

## Build, release preparation and verification

Create the app icon asset catalog from dist/icon.svg. Set bundle name, versions, document type, exported file type and a configurable bundle identifier. Keep signing configurable. Document local launch, distribution build and release archive steps. Document what signing, notarization or App Store metadata still needs to be supplied by the owner. Keep the first build local.

Run `xcodebuild -project Folios.xcodeproj -scheme Folios -configuration Debug -derivedDataPath .build/xcode build`. Fix build errors. Confirm the built path and give the command to launch or install the app. Run tests for v1 document import and round-trip, embedded assets and zoom transforms. Smoke-test editing and dragging at a nondefault zoom, undo/redo, saving/reopening, presenting from the selected slide and inspecting the exported PDF. Report actual results and any remaining manual checks.
