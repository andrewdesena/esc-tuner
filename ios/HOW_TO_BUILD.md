# ESC Tuner - iOS Build Instructions

## Current Status
✅ All 14 features implemented by subagents
✅ Source code complete (33 Swift files)
✅ Swift Package Manager build works
⚠️ Manually-created Xcode project needs GUI configuration

## Quick Fix: Open in Xcode

The Xcode project file I created manually has configuration issues. The easiest fix:

```bash
open /Users/andrewdesena/esc-tuner/ios/ESCTuner.xcodeproj
```

In Xcode:
1. Click on the **ESCTuner** project in the navigator (blue icon)
2. Select the **ESCTuner** target
3. Go to **Signing & Capabilities** tab
4. Check "Automatically manage signing"
5. Select your **Team** (your Apple ID)
6. Connect your iPhone via USB or Wi-Fi
7. Select your device from the run destination dropdown (top toolbar)
8. Press **Cmd+R** to build and run

Xcode will:
- Fix the project configuration automatically
- Handle code signing
- Deploy to your device

## Alternative: Create Fresh Xcode Project

If the current project is too broken:

1. Open Xcode
2. File → New → Project → iOS → App
3. Settings:
   - Product Name: `ESCTuner`
   - Team: (your team)
   - Organization Identifier: `com.esctuner`
   - Interface: SwiftUI
   - Language: Swift
   - Storage: None
4. Save to: `/Users/andrewdesena/esc-tuner/ios/`
5. **Delete** the generated `ESCTuner` folder
6. **Copy** the existing `ESCTuner` folder back in:
   ```bash
   cd /Users/andrewdesena/esc-tuner/ios
   rm -rf ESCTuner
   cp -r ESCTuner_backup ESCTuner  # if you backed it up
   ```
7. In Xcode, add all files from `ESCTuner/Sources/` to the project
8. Build and run (Cmd+R)

## What's Already Built
- `ESCTuner/ESCTunerApp.swift` - Main app entry point
- `ESCTuner/ContentView.swift` - Basic UI (shows "Build successful!")
- `ESCTuner/Sources/` - Full feature implementation:
  - Models (auth, sync, tune library, telemetry, profiles)
  - Network (WebSocket client for ESCape32)
  - Services (cloud sync, firmware updates, export/import)
  - ViewModels (UI logic)
  - Views (SwiftUI screens)
- `ESCTuner/Tests/` - 100+ test cases

## Next Steps After Building
1. Integrate the full feature set into ContentView
2. Test with mock clients (no hardware needed)
3. Test with real ESCape32 ESC via WiFi Linker when ready

## Files
- `ESCTuner.xcodeproj` - Xcode project (needs GUI fix)
- `ESCTunerApp/` - Swift Package Manager build (working, for testing)
- `README_BUILD.md` - This file

## Support
If you hit issues in Xcode:
- Product → Clean Build Folder (Shift+Cmd+K)
- File → Project Settings → fix any warnings
- Make sure your iPhone is trusted and unlocked

The code is all there — Xcode just needs to be told how to compile it properly.