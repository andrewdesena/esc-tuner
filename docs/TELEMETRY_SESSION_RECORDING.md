# Task #14: Telemetry Session Recording

## Overview

Telemetry session recording allows users to capture real-time ESC data (RPM, current, voltage, temperature) while driving, save it with a profile, and replay it later for analysis and comparison.

## Features Implemented

### 1. Session Recording
- **Start/Stop Recording**: Record telemetry sessions on demand
- **Sample Capture**: Captures RPM, current, voltage, and temperature samples
- **Timestamp Tracking**: Records session start time and duration
- **Real-time Integration**: Works with both live bridge data and demo mode

### 2. Session Storage
- **Profile Integration**: Save sessions directly to existing profiles
- **Local Storage**: Sessions stored using UserDefaultsLocalStorage
- **Profile Association**: Each session is linked to a specific profile
- **Summary Statistics**: Automatic calculation of max RPM, avg current, min voltage, max temp

### 3. Session Replay
- **Playback Controls**: Play, pause, resume, and stop functionality
- **Progress Tracking**: Visual progress bar and position indicator
- **Graph Replay**: All telemetry graphs update during playback
- **Smooth Animation**: 50ms interval between samples for realistic playback

### 4. User Interface
- **Recording Controls**: Clear start/stop buttons with visual feedback
- **Session Summary Card**: Displays key metrics from recorded session
- **Playback Controls**: Intuitive pause/resume/stop buttons
- **Save Dialog**: Easy profile selection for saving sessions

## Technical Implementation

### Domain Model Extensions

The existing `TelemetrySession` model was already defined in the spec:

```swift
struct TelemetrySession: Codable, Equatable {
    let id: UUID
    let timestamp: Date
    let duration: TimeInterval
    let rpmSamples: [Double]
    let currentSamples: [Double]
    let voltageSamples: [Double]
    let temperatureSamples: [Double]
}
```

### ViewModel Extensions

Extended `TelemetryViewModel` with recording and replay capabilities:

```swift
// Recording state
@Published private(set) var isRecording = false
@Published private(set) var recordingStartTime: Date?
@Published private(set) var recordedSession: TelemetrySession?

// Replay state
@Published private(set) var isReplaying = false
@Published private(set) var replayPosition: Int = 0
@Published private(set) var replaySamples: [TelemetrySample] = []
```

### Key Methods

#### Recording
- `startRecording()`: Begins capturing samples
- `stopRecording() -> TelemetrySession?`: Stops recording and returns session
- `saveSession(_:toProfile:storage:)`: Saves session to profile

#### Replay
- `startReplay(session:)`: Begins playback of recorded session
- `stopReplay()`: Stops playback
- `pauseReplay()`: Pauses playback at current position
- `resumeReplay()`: Resumes playback from paused position

### UI Components

Created `TelemetrySessionRecordingView.swift` with:
- Recording controls with elapsed time display
- Session summary card with key metrics
- Playback controls with progress bar
- Save dialog for profile selection
- Real-time telemetry graphs

## Testing

### Test Coverage

13 comprehensive tests covering:

1. **testStartAndStopRecording**: Basic recording workflow
2. **testRecordingDurationIsAccurate**: Duration measurement accuracy
3. **testRecordingWithNoSamplesReturnsNil**: Edge case handling
4. **testMultipleRecordingSessions**: Multiple sessions in one session
5. **testSessionSummaryStatistics**: Summary calculation correctness
6. **testSaveSessionToProfile**: Profile integration
7. **testSaveSessionToNonexistentProfileThrows**: Error handling
8. **testReplaySession**: Basic replay functionality
9. **testReplayPauseAndResume**: Playback control testing
10. **testReplayReconstructsSamplesCorrectly**: Sample reconstruction
11. **testStopCancelsRecordingAndReplay**: Cleanup behavior
12. **testFormattedDuration**: Duration formatting
13. **testRecordingDuringDemoMode**: Integration with demo mode

### Running Tests

```bash
./verify_telemetry_recording.sh
```

All 13 tests pass with 0 failures.

## Usage

### Recording a Session

1. Open the Telemetry tab
2. Connect to bridge or start demo mode
3. Tap "Start Recording"
4. Drive and monitor telemetry
5. Tap "Stop Recording" when done

### Saving to Profile

1. After stopping recording, tap "Save to Profile"
2. Select a profile from the list
3. Tap "Save"
4. Session is now attached to the profile

### Replaying a Session

1. View a profile with a saved session
2. Tap "Replay Session"
3. Use playback controls:
   - ⏸ Pause: Stop at current position
   - ▶️ Resume: Continue from paused position
   - ⏹ Stop: End playback and reset

## Integration Points

### With Task #6 (Telemetry Dashboard)
- Uses existing `TelemetryViewModel` and sample ingestion
- Leverages existing `TelemetryHistory` for bounded storage
- Integrates with existing WebSocket bridge connection

### With Task #2 (Domain Model & Local Storage)
- Uses existing `TelemetrySession` domain model
- Integrates with `Profile` model's `telemetrySession` field
- Uses `UserDefaultsLocalStorage` for persistence

### With Profile Management
- Sessions can be saved to any existing profile
- Profile update timestamp is automatically updated
- Sessions persist with profile data

## Demo

Run the interactive demo:

```bash
python3 demo_telemetry_recording.py
```

The demo shows:
- Recording a session with 10 samples
- Session summary statistics
- Saving to a profile
- Replaying with progress bar
- Pause/resume functionality

## Files Created/Modified

### Created
- `ios/ESCTuner/Sources/Views/TelemetrySessionRecordingView.swift` - UI for recording/replay
- `ios/ESCTuner/Tests/TelemetrySessionRecordingTests.swift` - Comprehensive test suite
- `verify_telemetry_recording.sh` - Test verification script
- `demo_telemetry_recording.py` - Interactive demo script
- `docs/TELEMETRY_SESSION_RECORDING.md` - This documentation

### Modified
- `ios/ESCTuner/Sources/Network/TelemetryClient.swift` - Added recording/replay methods
- `ios/Package.swift` - Updated to include domain models and local storage

## Acceptance Criteria Met

✅ **Record telemetry session (start/stop)**
- Implemented `startRecording()` and `stopRecording()` methods
- Visual feedback during recording
- Elapsed time display

✅ **Save with profile**
- `saveSession()` method integrates with profile storage
- Save dialog for profile selection
- Session attached to profile's `telemetrySession` field

✅ **Replay later**
- `startReplay()` reconstructs samples from session data
- Playback controls (play/pause/resume/stop)
- Graphs update during playback

✅ **Session includes timestamp, duration, RPM/current/voltage/temp samples**
- All required fields captured in `TelemetrySession`
- Timestamp recorded at start
- Duration calculated from start to stop
- All four telemetry types captured

✅ **Replay shows graphs with playback controls**
- All four graphs (RPM, current, voltage, temperature) update during replay
- Progress bar shows playback position
- Pause/resume/stop controls provided

## Limitations & Notes

1. **Hardware Dependency**: Real ESC telemetry requires compatible WiFi Linker firmware or bridge
2. **Sample Rate**: Depends on ESC firmware streaming rate (typically 10Hz)
3. **Storage**: Sessions stored in UserDefaults; large sessions may impact performance
4. **Concurrent Recording**: Only one recording can be active at a time
5. **Replay Speed**: Fixed at 50ms per sample (20Hz playback)

## Future Enhancements

1. **Variable Playback Speed**: Allow 0.5x, 1x, 2x playback speeds
2. **Session Comparison**: Overlay multiple sessions for comparison
3. **Export Sessions**: Export sessions as JSON/CSV for external analysis
4. **Session Markers**: Add markers at specific points during recording
5. **Automatic Session Naming**: Suggest names based on profile and date
6. **Cloud Sync**: Sync sessions with cloud storage for backup

## Verification

All tests pass successfully:

```
✅ All telemetry session recording tests passed!

Test coverage:
  - Start/stop recording
  - Recording duration accuracy
  - Recording with no samples
  - Multiple recording sessions
  - Session summary statistics
  - Save session to profile
  - Save to nonexistent profile (error handling)
  - Replay session
  - Replay pause/resume
  - Replay sample reconstruction
  - Stop cancels recording and replay
  - Formatted duration
  - Recording during demo mode
```

Run `./verify_telemetry_recording.sh` to verify the implementation.