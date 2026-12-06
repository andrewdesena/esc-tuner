# Task #6 — Telemetry dashboard

Status: **Partial; hardware acceptance blocked**, not production-verified.

Built native iOS Swift Charts and Android MPAndroidChart dashboards for RPM, current, voltage and temperature, bounded rolling histories, explicit synthetic demo, compatible JSON WebSocket bridge reception, stale-state feedback, timeout/backoff reconnect and lifecycle cleanup. No invented ESC commands are sent.

Verified with `bash verify_telemetry.sh`: 9 Swift XCTest cases passed, zero failures; real loopback WebSocket fixture accepted two connections across a forced disconnect/reconnect; telemetry SwiftUI/Charts files typechecked against the iOS simulator SDK. No phone rendering benchmark or hardware test was performed. Android tests exist but cannot run without the missing Gradle scaffold and Java runtime.

Upstream Linker commit `40af21ccfafd9cb8d1c9b951d57b54f3e36bd21f` exposes CLI passthrough and flashing at `/ws`, not an autonomous telemetry subscription. The supplied API docs likewise have no telemetry payload. Bridge JSON is explicitly our integration contract, not claimed ESC output. Actual ESC streaming therefore requires a supported telemetry bridge/firmware extension and capture.

Created/updated:
- `ios/ESCTuner/Sources/Network/TelemetryClient.swift`
- `ios/ESCTuner/Sources/Views/TelemetryDashboardView.swift`
- `ios/ESCTuner/Sources/Views/MainTabView.swift`
- `ios/ESCTuner/Tests/TelemetryClientTests.swift`
- `ios/Package.swift`
- `android/app/src/main/java/com/esctuner/network/TelemetryClient.kt`
- `android/app/src/main/java/com/esctuner/ui/TelemetryDashboardScreen.kt`
- `android/app/src/test/java/com/esctuner/network/TelemetryClientTests.kt`
- `scripts/verify_telemetry.py`
- `verify_telemetry.sh`
- `docs/TELEMETRY_DASHBOARD.md`
- this summary

Demo: integrate the supplied screens into configured native app targets, open Telemetry and tap Demo. Or run the verification script immediately for executable streaming/reconnect coverage. See `docs/TELEMETRY_DASHBOARD.md` for Android dependencies, permissions, integration seams, JSON contract, and hardware blockers. Existing `ContentView` and `MainActivity` were not overwritten because sibling tasks were concurrently editing them.
