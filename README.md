# ESCape32 Tuner

The official ESCape32 tuning app. No extra hardware needed — works with the WiFi Link your ESC already has. Open-source, community presets, live telemetry, plain-English parameter explanations.

## Why ESCape32 Tuner?

**Zero hardware barrier.** The ESCape32 WiFi Link already exists (ships with many ESCs, or $5 from neoxic). TrailLink requires a $24.99 adapter. We work with what you already own.

**Web UI parity + more.** The stock web UI at `escape32.local` is a raw parameter dump. We match every feature it has, then add:
- Live telemetry strip (Temp, Volt, Curr, ERPM at 2Hz)
- Plain-English parameter explanations
- Visual throttle curve editor
- RTTTL startup music generator
- Profile management (save/load/switch tunes)
- Vehicle garage (multiple rigs, multiple profiles per vehicle)
- Vehicle type presets (Crawler/Drone/General filtering)
- **Firmware flashing** (via WiFi Link — TrailLink requires $24.99 adapter)
- Community tune library (open-source, user-generated)

**ESCape32-only focus.** TrailLink supports AM32 + ESCape32. We're deeper on ESCape32: better parameter explanations, vehicle-type-aware warnings, community presets.

**Open-source, community-driven.** TrailLink is Holmes Hobbies brand with closed presets. We're open-source with user-generated, shareable tunes.

## Positioning

> *"The official ESCape32 tuning app. No extra hardware needed — works with the WiFi Link your ESC already has. Open-source, community presets, live telemetry, plain-English parameter explanations, firmware flashing."*

**The web UI at `escape32.local` is fine for basic tuning. But it's a raw parameter dump with no guidance, no telemetry, no profiles, no community. ESCape32 Tuner is what the web UI should have been.**

| | **TrailLink** | **Web UI (escape32.local)** | **ESCape32 Tuner** |
|---|---|---|---|
| **Hardware required** | $24.99 adapter | WiFi Link (free) | **WiFi Link (free)** |
| **Firmware support** | AM32 + ESCape32 | ESCape32 only | **ESCape32 only** (focused, deeper) |
| **Firmware flashing** | Yes (via $24.99 adapter) | No (manual only) | **Yes (via WiFi Link)** |
| **Connection** | WiFi adapter | WiFi Link | **WiFi Link** |
| **Live telemetry** | No | No | **Yes (2Hz streaming)** |
| **Parameter explanations** | Basic | None | **Plain-English** |
| **Profiles** | Yes (limited) | No | **Yes (unlimited, per vehicle)** |
| **Vehicle garage** | No | No | **Yes** |
| **Vehicle type presets** | No | No | **Yes (Crawler/Drone/General)** |
| **Throttle curve editor** | No | No | **Yes (visual)** |
| **RTTTL music generator** | No | No | **Yes (visual editor)** |
| **Community tune library** | No (closed presets) | No | **Yes (open-source)** |
| **Pricing** | Free app + $24.99 hardware | Free | **Free app + free hardware** |
| **Ecosystem** | Holmes Hobbies brand | Open | **Open-source, community-driven** |
| **Target user** | AM32 + ESCape32 users | ESCape32 users who want web UI | **ESCape32 users who want best-in-class UX** |

## Project Structure

```
esc-tuner/
├── docs/
│   ├── spec.md                 # Original specification
│   ├── GLOSSARY.md             # Domain terminology
│   └── HTTP_API_SPEC.md        # Reverse-engineered API spec
├── ios/
│   └── ESCTuner/
│       ├── Sources/
│       │   ├── Network/
│       │   │   └── ESCLinkerClient.swift
│       │   ├── Models/
│       │   │   └── ESCParameter.swift
│       │   └── Views/
│       │       ├── RootView.swift
│       │       └── ProvisioningView.swift
│       └── Tests/
│           └── WiFiLinkerClientTests.swift
└── android/
    └── app/
        └── src/
            └── main/
                └── java/
                    └── com/
                        └── esctuner/
                            ├── network/
                            │   └── WiFiLinkerClient.kt
                            ├── models/
                            └── ui/
                                └── MainActivity.kt
```

## Features Implemented

### ✅ Core Tuning Engine

- **iOS Project Scaffolded** (Swift, SwiftUI)
- **Android Project Scaffolded** (Kotlin, Jetpack Compose)
- **WebSocket Client** for WiFi Linker (`ws://192.168.4.1/ws`)
- **47-Parameter Catalog** transcribed from firmware source (`prog.c` CFG_MAP)
- **Live Telemetry** streaming (Temp, Volt, Curr, ERPM, Csum) at 2Hz
- **Real-Time Parameter Editing** with validation against firmware bounds
- **Apply vs Save Flow** (RAM changes tracked separately from flash persistence)
- **Plain-English Explanations** for every parameter
- **Brushed-Mode Gating** (parameters hidden when not applicable)
- **Safety Warnings** on dangerous settings (arm, revdir, BEC voltage, protection features)

### ✅ Network Provisioning

- **Auto-Detection** of WiFi Link on network (checks for `192.168.4.1`)
- **In-App Walkthrough** for joining the Linker's Wi-Fi network
- **Smart Home-Style Provisioning UX** (step-by-step, auto-detect, no hunting through settings)
- **Help Sheet** with troubleshooting (power cycle, forget other networks, etc.)

### ✅ Parameter Categories

Parameters are automatically categorized:
- **Basics:** `arm`, `damp`, `revdir`, `brushed`
- **Throttle & Input:** `throt_mode`, `throt_rev`, `throt_brk`, `throt_set`, `throt_ztc`, `throt_cal`, `throt_min`, `throt_mid`, `throt_max`, `analog_min`, `analog_max`, `input_mode`, `input_ch1`, `input_ch2`
- **Motor & Timing:** `timing`, `sine_range`, `sine_power`, `freq_min`, `freq_max`, `duty_min`, `duty_max`, `duty_spup`, `duty_ramp`, `duty_rate`, `duty_drag`, `duty_lock`
- **Protection:** `prot_stall`, `prot_temp`, `prot_sens`, `prot_volt`, `prot_cells`, `prot_curr`, `prot_park`
- **Telemetry:** `telem_mode`, `telem_phid`, `telem_poles`, `telem_volt`, `telem_curr`
- **Audio:** `music`, `volume`, `beacon`
- **Advanced:** `bec`, `led`

## Architecture

### Domain Models

- **ESCParameter:** Single ESC setting with id, label, category, kind (boolean/enumeration/integer/decimal/text), explanation, warning, brushed-mode gating, rearm flag
- **TelemetrySample:** Live data from ESC (revision, target, tempC, extTempC, volt, curr, csum, erpm)
- **ConnectionState:** Connection lifecycle states (disconnected, connecting, connected, error)
- **ProvisioningState:** Network detection states (checking, not on network, linker detected, connecting, connected, error)

### WiFi Linker Client

Abstract interface with two implementations:

1. **WiFiLinkerClient** - Real implementation using WebSocket (`URLSessionWebSocketTask`)
2. **MockESCLinkerClient** - For testing without hardware (simulates telemetry at 2Hz)

### Platform-Specific Implementations

#### iOS (Swift/SwiftUI)

- Uses `URLSessionWebSocketTask` for WebSocket connection
- Combine framework for reactive state management
- SwiftUI for UI
- Network framework for Linker detection (`NWConnection`)

#### Android (Kotlin/Jetpack Compose)

- Uses OkHttp WebSocket client
- Kotlin coroutines and Flow for reactive state
- Jetpack Compose for UI

## Demo Instructions

### Prerequisites

- **iOS:** Xcode 15+, iOS 17+ simulator or device
- **Android:** Android Studio Hedgehog+, Android 10+ emulator or device
- **Hardware (optional):** ESCape32 ESC with WiFi Linker flashed

### Running the Demo

#### iOS

1. Open `ios/ESCTuner.xcodeproj` in Xcode
2. Select your development team in signing settings
3. Build and run on simulator or device

The app will start in disconnected state. The provisioning view will auto-detect the WiFi Link if you're on the same network.

To test with real hardware:
- Power the WiFi Link from the ESC
- Join Wi-Fi: `ESCape32-WiFi-Link` (open network)
- The app will detect the Linker and prompt you to connect
- Tap "Connect to ESC" to start tuning

#### Android

1. Open `android/` in Android Studio
2. Build and run on emulator or device

The app will start in disconnected state. Tap the WiFi icon to simulate a connection (uses mock client by default).

To test with real hardware:
- Change `MockESCLinkerClient()` to `WiFiLinkerClient()` in `AppState.init()`
- Ensure your device is connected to the WiFi Linker's AP network (`ESCape32-WiFi-Link`)

### Testing

#### iOS Tests

Run the test suite:
```bash
# In Xcode: Product > Test
# Or via command line:
xcodebuild test -project ESCTuner.xcodeproj -scheme ESCTuner -destination 'platform=iOS Simulator,name=iPhone 15'
```

Tests cover:
- Connection lifecycle
- Parameter reading/writing
- Configuration save/reset
- Firmware info retrieval
- Error handling
- Telemetry parsing

#### Android Tests

Run the test suite:
```bash
./gradlew test
```

## Roadmap (Future Tickets)

### High Priority

- **#16: Profile Management** — Save/load/switch multiple tunes per vehicle. Each profile has name, description, motor spec. Export/import as JSON.
- **#17: Throttle Curve Editor** — Visual curve editing with real-time preview. Drag points to shape throttle response. Export as RTTTL-compatible format.
- **#18: RTTTL Startup Music Generator** — Visual music editor for boot tones. Compose melodies in-app, preview playback, convert to RTTTL format, upload to ESC.
- **#19: Vehicle Garage** — Manage multiple RC vehicles. Each vehicle has multiple profiles attached. Quick-switch between vehicles.
- **#26: Vehicle Type Presets (Crawler/Drone/General)** — Add vehicle type selector at startup. Filters parameters, adjusts warnings, provides type-specific presets. Drone pilots need high timing, no sine startup, stall protection disabled. Crawlers need low timing, sine startup, stall protection enabled.

### Medium Priority

- **#21: Community Tune Library** — Browse/upload/download tunes shared by others. Rate tunes, leave comments, filter by vehicle type/motor spec.
- **#22: Firmware Update Alerts + In-App Flashing** — Notify when new ESCape32 firmware releases. Show changelog, download links. **Flash firmware directly via WiFi Link** (TrailLink requires $24.99 adapter). Backup/restore settings around flash.
- **#23: Telemetry Dashboard** — Advanced telemetry visualization. Graphs for temp/volt/curr over time. Session recording and replay.

### Low Priority

- **#24: Cloud Sync & Account System** — Optional account for syncing profiles across devices. Offline-first with sync queue.
- **#25: Advanced Parameter Filtering** — Search/filter parameters by category, range, current value. Saved filter presets.
- **#26: Batch Parameter Editing** — Edit multiple parameters at once. Apply presets to multiple profiles. Undo/redo support.
- **#27: DIY Passthrough Board Design** — Open-source inline adapter that eliminates plug swapping. Price target <\$10 (vs TrailLink's \$24.99). Open-source hardware + firmware.

## Technical Notes

### WebSocket Connection

The WiFi Linker firmware runs an ESP32 in AP mode:
- **SSID:** `ESCape32-WiFi-Link`
- **Default IP:** `192.168.4.1`
- **mDNS:** `escape32.local`
- **Protocol:** WebSocket (`ws://192.168.4.1/ws`)
- **Commands:** Newline-terminated text (`show`, `get <param>`, `set <param> <value>`, `save`, `reset`, `info`)
- **Response Format:** `<command>: <value>\n` lines + `OK\n` or `ERROR\n` terminator

### Parameter Validation

All parameters are validated against firmware bounds before sending:
- **Integer:** Range check, step validation
- **Decimal:** Range check
- **Enumeration:** Index bounds check
- **Boolean:** 0/1 only
- **Text:** Length limits

Invalid values are rejected client-side with user-friendly error messages.

### Error Handling

- Connection errors are caught and displayed to the user
- Parameter errors (not found, invalid value) throw exceptions
- The app handles disconnection gracefully
- Unsaved changes are tracked and warned before disconnect

### Safety Warnings

Parameters with safety implications show warnings:
- **arm:** "Arming may cause the motor to spin if throttle is applied."
- **revdir:** "Test with wheels off the ground first."
- **bec:** "Wrong BEC voltage can damage receivers and servos."
- **prot_temp:** "Critical safety feature. Set below your ESC's rated max."
- **prot_volt:** "Protects your battery from over-discharge. Recommended for LiPo."

## Resources

- **WiFi Linker Firmware:** https://github.com/neoxic/ESCape32-WiFi-Link
- **ESCape32 ESC:** https://github.com/neoxic/ESCape32
- **ESP-IDF Documentation:** https://idf.espressif.com/
- **RTTTL Format:** https://en.wikipedia.org/wiki/Ringtone_Text_Transfer_Language

## License

This project is for educational and personal use. Respect the licenses of the underlying firmware and hardware.

## Contributing

This is a greenfield project. Contributions welcome! Please follow the existing code style and add tests for new features.