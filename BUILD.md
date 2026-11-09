# PresentDeck (Folios) native build

Offline macOS presentation editor (macOS 14+). Preview reference lives in `dist/`.

**Version:** 0.3.0 (build 7)

## Generate and open

```bash
cd /Users/davidrabinow/Projects/UPRSXxXCEL/Research/scalar-invariants-of-tensors/monte-carlo-stock-sim/selfdual-5form-invariants/Folios
xcodegen generate
open Folios.xcodeproj
```

## Debug build

```bash
xcodegen generate
xcodebuild -project Folios.xcodeproj -scheme PresentDeck -configuration Debug -derivedDataPath .build/xcode build
open .build/xcode/Build/Products/Debug/PresentDeck.app
```

## Tests

```bash
xcodebuild -project Folios.xcodeproj -scheme PresentDeck -configuration Debug -derivedDataPath .build/xcode test
```

## Release / Mac App Store

### What you must supply (cannot be done without your Apple account)

1. **Apple Developer Program** membership ($99/yr)
2. **Team ID** in Xcode → Folios target → Signing & Capabilities → Team
3. Unique **Bundle ID** (e.g. `com.yourname.Folios`) registered in [App Store Connect](https://appstoreconnect.apple.com)
4. App Store Connect listing: screenshots, description, privacy nutrition labels, age rating
5. Mac App Store distribution certificate + provisioning (Xcode Automatic Signing usually handles this once Team is set)

### Archive locally (after Team is set)

```bash
xcodegen generate
# In project.yml / Xcode: set DEVELOPMENT_TEAM and a non-adhoc CODE_SIGN_IDENTITY
xcodebuild -project Folios.xcodeproj -scheme PresentDeck -configuration Release \
  -derivedDataPath .build/xcode \
  -archivePath .build/PresentDeck.xcarchive \
  archive
```

Then in Xcode: **Window → Organizer → Distribute App → App Store Connect**.

### Signing notes

Debug builds use ad-hoc signing (`CODE_SIGN_IDENTITY = "-"`).  
App Store / notarized builds require your Development Team in the Folios target.
