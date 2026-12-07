# ESCape32 Tuner Glossary

## Core Domain Terms

**Profile** — A saved configuration of ESC parameters for a specific vehicle. A user can have multiple profiles per vehicle (e.g., "Crawler Tune v1", "Basher Tune", "Drift Setup"). Each profile has a name, description, and motor spec.

**Vehicle** — A physical RC car/truck/buggy that the user owns. Stored in the user's "garage." Each vehicle can have multiple profiles attached.

**Garage** — The user's collection of vehicles. Synonym: "my rigs."

**Tune** — The act of adjusting ESC parameters to achieve desired motor behavior. Also used as a noun: "that's a good tune."

**Preset** — A starting-point configuration provided by the app or community. Unlike a profile, a preset is a template, not a saved state. Users can apply a preset and then modify it.

**Parameter** — A single configurable setting in the ESC firmware (e.g., "Drag Brake", "Throttle Response", "Cutoff Voltage").

**Telemetry** — Real-time data streamed from the ESC while running (RPM, current, voltage, temperature, ERPM).

**Tune Library** — The community-curated collection of shared tunes. Users can browse, upload, and download tunes shared by others.

**Account** — Required to sync profiles, access the Tune Library, and use cloud features. Users can also export/import profiles as JSON files without an account.

**WiFi Linker** — The ESP32-based hardware dongle that connects to the ESC and serves a web interface. Our app uses the same HTTP API.

**Firmware Update Alert** — Notification when new ESCape32 firmware releases are available. The app alerts but does not auto-update.

**RTTTL (Ringtone Text Transfer Language)** — A text-based format for defining melodies and tones. ESCape32 supports RTTTL for startup music, beacon tones, and custom alerts.

**Vehicle Type** — The category of vehicle the ESC is tuning for: Crawler, Drone, or General. Vehicle type affects which parameters are shown, what warnings appear, and which presets are recommended. Drone pilots need different settings than crawler enthusiasts (e.g., high timing vs low timing, no stall protection vs stall protection enabled).