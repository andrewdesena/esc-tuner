# ESC Tuner - Initial Spec

## Problem Statement

Users tuning ESCape32 ESCs face a UX gap: FuriTech offers a polished mobile app with visual tuning, real-time telemetry, and guided workflows, but it's closed-source and ecosystem-locked. ESCape32 is superior (open-source, more parameters, better control), but its WiFi Linker web UI is a raw parameter dump with no guidance, no visualizations, and no onboarding. Beginners find it confusing; experienced tuners want faster workflows.

## Solution

Build a native mobile app (iOS Swift + Android Kotlin) that connects to ESCape32 ESCs via the WiFi Linker's HTTP API, offering:
- Guided setup wizard for beginners
- Visual parameter explanations with before/after examples
- Throttle curve editor with drag-and-drop points
- Real-time telemetry dashboard (RPM, current, voltage, temperature)
- Profile save/load with multiple profiles per vehicle
- Offline-first with cloud sync
- Account system for Tune Library and profile sharing
- JSON export/import for sharing tunes
- Community Tune Library for browsing/downloading shared tunes
- Firmware update alerts

## User Stories

1. As a beginner RC enthusiast, I want a guided setup wizard that asks what scale I'm running and what motor KV I have, so that I can get a working tune without understanding every parameter.
2. As a beginner, I want visual explanations of what each parameter does (e.g., "Drag Brake slows the motor when throttle is released"), so that I can learn while tuning.
3. As a beginner, I want preset tunes for different use cases (crawler, basher, drift), so that I can start from a proven baseline.
4. As an experienced tuner, I want a throttle curve editor with visual feedback, so that I can fine-tune motor response quickly.
5. As an experienced tuner, I want to adjust parameters while driving and see real-time telemetry, so that I can iterate on tunes without stopping.
6. As a user, I want to save multiple profiles per vehicle (e.g., "Crawler v1", "Basher Tune"), so that I can switch between different setups.
7. As a user, I want to attach profiles to specific vehicles in my garage, so that I know which tune belongs to which rig.
8. As a user, I want to export/import profiles as JSON files, so that I can share tunes with friends or post them online.
9. As a user, I want to create an account and sync my profiles to the cloud, so that I don't lose them if I change phones.
10. As a user, I want to browse a community Tune Library and download tunes shared by others, so that I can try proven setups.
11. As a user, I want to upload my tunes to the community library, so that others can benefit from my work.
12. As a user, I want the app to work offline, so that I can tune in the garage or on the trail without internet.
13. As a user, I want the app to alert me when new ESCape32 firmware releases are available, so that I can stay up to date.
14. As a user, I want real-time telemetry graphs (RPM, current, voltage) while the motor is running, so that I can see how my tune affects performance.
15. As a user, I want to record a telemetry session and save it with a profile, so that I can compare tunes later.
16. As a user, I want the app to suggest parameter ranges based on my motor KV and vehicle type, so that I don't exceed safe limits.

## Implementation Decisions

### Platform
- **iOS:** Swift, native UI (SwiftUI)
- **Android:** Kotlin, native UI (Jetpack Compose)
- Both platforms built simultaneously, shared architecture but separate implementations

### Connection
- **Primary:** WiFi Linker (ESP32-C3 or ESP32-S2) in AP mode
- **Protocol:** Reverse-engineered HTTP API from the existing web UI
- **Secondary:** Bluetooth (if ESCape32 firmware exposes BLE in the future)

### Architecture
- **Domain Model:** Pure data structures (Profile, Vehicle, Parameter, Telemetry) independent of UI or network
- **WiFi Linker HTTP Client:** Abstract interface, one implementation per platform
- **Sync Service:** Abstract interface for cloud sync, shared test suite
- **Offline-first:** Local storage with eventual sync to cloud

### Data Model
- **Profile:** name, description, motor spec (KV, pole count), vehicle ID, parameter map, telemetry session (optional)
- **Vehicle:** name, type (crawler/basher/drift), make/model, profiles list
- **Parameter:** name, value, min/max bounds, description, category
- **Telemetry Session:** timestamp, duration, RPM samples, current samples, voltage samples, temperature samples

### Account System
- Email/password authentication
- Required for cloud sync and Tune Library access
- Anonymous/local-only mode available (no cloud features)

### Tune Library
- Users can upload/download tunes as JSON
- Search and filter by vehicle type, motor KV, popularity
- Attribution: tunes show who shared them

### Firmware Updates
- App checks GitHub releases API for ESCape32 firmware updates
- Alerts user when new version is available
- Does NOT auto-update (user must manually flash via WiFi Linker)

### Testing Seams
1. **WiFi Linker HTTP Client Interface:** Mock HTTP responses, verify parameter read/write contracts
2. **Domain Model Layer:** Serialization, parameter validation, profile merge logic
3. **Sync Service Interface:** Conflict resolution, offline queue, auth flows
4. **Throttle Curve Editor View Model:** Curve math, boundary conditions, export format

## Testing Decisions

- **Unit tests:** Domain model, parameter validation, curve math
- **Integration tests:** WiFi Linker HTTP client with mock server, sync service with mock backend
- **UI tests:** Throttle curve editor interactions, guided setup wizard flows
- **Test philosophy:** Test external behavior, not implementation details
- **No prior art:** Greenfield project, establish testing patterns as we go

## Out of Scope

- Bluetooth connection (investigate later if firmware supports it)
- Auto-flashing firmware (user must manually flash via WiFi Linker)
- Direct USB connection to ESC (WiFi Linker only)
- AM32 ESC support (ESCape32 only)
- FuriTech ESC support (we're filling the gap for ESCape32)

## Further Notes

- The WiFi Linker serves an HTML5 interface, but we'll bypass it and call the HTTP API directly
- The app must handle ESC disconnect/reconnect gracefully (user might power off the rig mid-tune)
- Telemetry sampling rate depends on ESC firmware; we'll stream whatever the ESP32 provides
- Community Tune Library moderation is out of scope for MVP; users can report bad tunes