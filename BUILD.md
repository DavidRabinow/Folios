# Folios native build

Offline macOS presentation editor (macOS 14+). Preview reference lives in `dist/`.

## Generate and open

```bash
cd /Users/davidrabinow/Projects/Folios
xcodegen generate
open Folios.xcodeproj
```

## Debug build (brief command)

```bash
xcodebuild -project Folios.xcodeproj -scheme Folios -configuration Debug -derivedDataPath .build/xcode build
```

Launch:

```bash
open .build/xcode/Build/Products/Debug/Folios.app
```

## Tests

```bash
xcodebuild -project Folios.xcodeproj -scheme Folios -configuration Debug -derivedDataPath .build/xcode test
```

## Release archive (local)

1. In Xcode: Product → Archive.
2. Set your Team and unique `PRODUCT_BUNDLE_IDENTIFIER` before distribution.
3. Notarization / App Store metadata still need to be supplied by the owner (signing certificate, App Store Connect listing, privacy nutrition labels).

## Signing notes

Debug builds use ad-hoc signing (`CODE_SIGN_IDENTITY = "-"`). Change the Team in the Folios target Signing & Capabilities pane for Developer ID or Mac App Store builds.
