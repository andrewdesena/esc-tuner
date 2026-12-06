# ESC Tuner

A mobile app for tuning Escape32 ESCs, filling the UX gap that currently forces users to choose between FuriTech's polished interface and Escape32's superior open-source firmware.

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
│       │   │   └── WiFiLinkerClient.swift
│       │   ├── Models/
│       │   └── Views/
│       │       └── ContentView.swift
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

### ✅ Task #1: Project Foundation & WiFi Linker HTTP Client

- **iOS Project Scaffolded** (Swift, SwiftUI)
- **Android Project Scaffolded** (Kotlin, Jetpack Compose)
- **Abstract WiFi Linker HTTP Client Interface** defined
- **HTTP API Reverse-Engineered** from WiFi Linker web UI source code
- **Connection Support** for WiFi Linker in AP mode
- **Read Raw Parameters** from ESC
- **Write Raw Parameters** to ESC

### HTTP API Endpoints

The WiFi Linker uses a WebSocket-based protocol:

- **Endpoint:** `ws://192.168.4.1/ws`
- **Protocol:** WebSocket with newline-terminated text commands

#### Core Commands

| Command | Description | Example |
|---------|-------------|---------|
| `get <param>` | Get parameter value | `get arm` |
| `set <param> <value>` | Set parameter value | `set arm 1` |
| `show` | List all parameters | `show` |
| `save` | Save to ESC flash | `save` |
| `reset` | Reset to defaults | `reset` |
| `info` | Get firmware info | `info` |

#### Response Format

```
<command> [data]\n
OK\n
```

or

```
<command> [data]\n
ERROR\n
```

### Known Parameters

**Boolean:** `arm`, `damp`, `revdir`, `brushed`, `throt_ztc`, `throt_cal`

**Enum:** `duty_lock`, `throt_mode`, `throt_rev`, `input_mode`, `telem_mode`, `prot_sens`, `bec`

**String:** `music`, `volume`

**Numeric:** `throt_set`, `timing`, `sine_range`, `sine_power`, `freq_min`, `duty_spup`, `duty_ramp`

## Architecture

### Domain Models

- **Parameter:** Single ESC setting with name, value, category
- **Profile:** Saved tune configuration
- **Vehicle:** RC vehicle with attached profiles
- **ConnectionState:** Connection lifecycle states

### WiFi Linker Client

Abstract interface with two implementations:

1. **WiFiLinkerWebSocketClient** - Real implementation using WebSocket
2. **MockWiFiLinkerClient** - For testing without hardware

### Platform-Specific Implementations

#### iOS (Swift/SwiftUI)

- Uses `URLSessionWebSocketTask` for WebSocket connection
- Combine framework for reactive state management
- SwiftUI for UI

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

1. Open Xcode
2. Create a new iOS app project named "ESCTuner"
3. Copy the source files from `ios/ESCTuner/Sources/` into the project
4. Add the test file from `ios/ESCTuner/Tests/` to the test target
5. Build and run

The app will start in disconnected state. Tap "Connect" to simulate a connection (uses mock client by default).

To test with real hardware:
- Change `MockWiFiLinkerClient()` to `WiFiLinkerWebSocketClient()` in `AppState.init()`
- Ensure your device is connected to the WiFi Linker's AP network (`ESCape32-WiFi-Link`)

#### Android

1. Open Android Studio
2. Create a new Android project with Empty Compose Activity template
3. Copy the source files from `android/app/src/main/java/com/esctuner/` into the project
4. Add OkHttp dependency to `build.gradle`:
   ```gradle
   implementation 'com.squareup.okhttp3:okhttp:4.12.0'
   ```
5. Build and run

The app will start in disconnected state. Tap the WiFi icon to simulate a connection (uses mock client by default).

To test with real hardware:
- Change `MockWiFiLinkerClient()` to `WiFiLinkerWebSocketClient()` in `ESCTunerViewModel`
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

#### Android Tests

Run the test suite:
```bash
./gradlew test
```

## Next Steps (Future Tickets)

- **#2:** Guided Setup Wizard for beginners
- **#3:** Throttle Curve Editor with visual feedback
- **#4:** Real-time Telemetry Dashboard
- **#5:** Profile Management (save/load/switch)
- **#6:** Vehicle Garage Management
- **#7:** JSON Export/Import for tunes
- **#8:** Cloud Sync & Account System
- **#9:** Community Tune Library
- **#10:** Firmware Update Alerts

## Technical Notes

### WebSocket Connection

The WiFi Linker firmware runs an ESP32 in AP mode:
- **SSID:** `ESCape32-WiFi-Link`
- **Default IP:** `192.168.4.1`
- **DNS:** Resolves `escape32.org` to `192.168.4.1`

### Parameter Categories

Parameters are automatically categorized based on their names:
- **Basic:** `arm`, `throt_set`
- **Throttle:** `throt_mode`, `throt_rev`, `throt_ztc`, `throt_cal`
- **Protection:** `prot_sens`, `prot_stall`
- **Timing:** `timing`, `sine_range`, `sine_power`, `freq_min`
- **Telemetry:** `telem_mode`
- **Advanced:** Everything else

### Error Handling

- Connection errors are caught and displayed to the user
- Parameter errors (not found, invalid value) throw exceptions
- The app handles disconnection gracefully

## Resources

- **WiFi Linker Firmware:** https://github.com/neoxic/ESCape32-WiFi-Link
- **ESCape32 ESC:** https://github.com/neoxic/ESCape32
- **ESP-IDF Documentation:** https://idf.espressif.com/

## License

This project is for educational and personal use. Respect the licenses of the underlying firmware and hardware.

## Contributing

This is a greenfield project. Contributions welcome! Please follow the existing code style and add tests for new features.