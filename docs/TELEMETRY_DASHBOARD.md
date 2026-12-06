# Telemetry dashboard — implementation and limits

## Status

The dashboard and JSON telemetry bridge transport are implemented. **Task #6 is not fully complete:** the stock WiFi Linker does not provide the telemetry stream required by the hardware demo. No real ESC or phone performance measurement was available.

The upstream firmware inspected was `neoxic/ESCape32-WiFi-Link` commit `40af21ccfafd9cb8d1c9b951d57b54f3e36bd21f`. Its [`main/main.c` WebSocket handler](https://github.com/neoxic/ESCape32-WiFi-Link/blob/40af21ccfafd9cb8d1c9b951d57b54f3e36bd21f/main/main.c#L218-L357) handles CLI passthrough and firmware updates, not autonomous telemetry push. Local API docs also define no telemetry subscription or payload. `telem_mode` is a configuration parameter, not a subscription command. This implementation never changes it, arms the ESC, or drives the motor.

## Implemented

- iOS: `TelemetryClient.swift` owns a single cancellable stream task; `TelemetryDashboardView.swift` renders RPM/current/voltage/temperature in Swift Charts. `MainTabView.swift` preserves the existing `ContentView` alongside the dashboard.
- Android: `TelemetryClient.kt` uses OkHttp/coroutines/immutable StateFlow snapshots; `TelemetryDashboardScreen.kt` renders the four metrics using MPAndroidChart through Compose AndroidView.
- Explicit **Demo** mode with synthetic samples, always labelled DEMO.
- Opt-in **Bridge** mode with a user-entered WebSocket URL. This requires an external, compatible telemetry producer; it is not claimed to work against stock Linker firmware.
- At most 300 retained samples and 10 Hz UI publication. Android also conflates incoming messages to bound queue growth. Missing metrics remain unavailable, not fabricated zeros.
- Three-second silence/malformed-stream timeout; automatic reconnect with 1/2/4/8/16-second capped backoff. Only valid telemetry marks a stream LIVE. Last history remains visibly stale during failure; a new connection starts fresh history to avoid lines across outages.
- Stop/navigation/background cancellation, generation guards against obsolete callbacks, no repeated producers after restart.

## JSON bridge contract

One JSON object per text WebSocket message (UTF-8 binary is also accepted):

```json
{"rpm":15000,"current":25.5,"voltage":11.2,"temperature":45,"erpm":105000}
```

Units are mechanical RPM, amps, volts, Celsius; optional ERPM is electrical RPM. Fields are optional, but at least one finite numeric field is required. Unknown keys, null/string/boolean values and malformed messages do not generate fake values. Samples use local receipt timestamps. There is no guessed pole-count conversion. This is an **app-side bridge contract**, not reverse-engineered ESC firmware output.

## Verification (executed)

From the repository root:

```bash
bash verify_telemetry.sh
```

Requires Xcode/Swift and Python `websockets` (`python3 -m pip install websockets` if absent). The script executes XCTest via `ios/Package.swift`, starts a real local WebSocket fixture, forces disconnect/reconnect, and typechecks telemetry SwiftUI/Charts against the iOS simulator SDK. The fixture is explicitly synthetic, not ESC output.

Observed: **9 XCTest cases passed, 0 failed; fixture accepted 2 socket connections; iOS telemetry UI typecheck passed**. Tests cover units, malformed/partial packets, a 100,000-sample burst bounded to 300 entries, demo publication/cancellation, duplicate-start prevention, invalid URLs, connection-failure backoff, and actual WebSocket reception/reconnection.

Android tests were written but not run: this checkout has no Gradle project/wrapper, and the host has no Java runtime. The existing iOS scaffold has no Xcode app project; the package verifies only the telemetry slice, not unrelated source files. Real-device frame time / no-lag acceptance remains unverified.

## App integration and demo

The concurrent scaffolds do not yet have complete buildable application projects. No nonexistent `.xcodeproj` or Gradle wrapper is implied.

1. In a configured iOS app target (iOS 17+), include the telemetry files, use `MainTabView()` as the root (or push `TelemetryDashboardView()` from existing navigation), open Telemetry, then tap **Demo**.
2. In a configured Android Compose app, route to `TelemetryDashboardScreen()`. Required dependencies include OkHttp, coroutines, Compose Material3, lifecycle-runtime-compose, and `com.github.PhilJay:MPAndroidChart:v3.1.0` (JitPack repository). Tests need JUnit 4, kotlinx-coroutines-test and a functional JVM `org.json` implementation rather than Android's stub. Add INTERNET permission and a local-network cleartext policy for `ws://` as appropriate.
3. Tap Demo; all four charts and values update. Tap Stop or background the screen; status becomes stale and updates cease. Restart Demo to verify no duplicate streams.
4. For bridge testing, supply a reachable compatible JSON WebSocket producer, tap Bridge/Connect bridge, disconnect it and restore it to see stale/retry/LIVE transitions. iOS needs local-network permission/ATS configuration for device access to a local cleartext bridge.
5. **Connect ESC, spin motor, see hardware telemetry** remains blocked until an actual telemetry-capable bridge/firmware path and payload capture are supplied. Verify with wheels off the ground / propeller removed and normal external throttle controls; this screen never issues motor commands.
