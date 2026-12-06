import XCTest
@testable import TelemetryCore

final class TelemetrySessionRecordingTests: XCTestCase {
    @MainActor func testStartAndStopRecording() async throws {
        let model = TelemetryViewModel()
        model.startDemo()
        
        // Start recording
        model.startRecording()
        XCTAssertTrue(model.isRecording)
        XCTAssertNotNil(model.recordingStartTime)
        
        // Wait for some samples
        try await Task.sleep(nanoseconds: 300_000_000)
        
        // Stop recording
        let session = model.stopRecording()
        XCTAssertNotNil(session)
        XCTAssertFalse(model.isRecording)
        XCTAssertNil(model.recordingStartTime)
        XCTAssertEqual(model.recordedSession?.id, session?.id)
        
        // Verify session has samples
        XCTAssertGreaterThan(session?.rpmSamples.count ?? 0, 0)
        XCTAssertGreaterThan(session?.currentSamples.count ?? 0, 0)
        XCTAssertGreaterThan(session?.voltageSamples.count ?? 0, 0)
        XCTAssertGreaterThan(session?.temperatureSamples.count ?? 0, 0)
        
        model.stop()
    }
    
    @MainActor func testRecordingDurationIsAccurate() async throws {
        let model = TelemetryViewModel()
        model.startDemo()
        
        model.startRecording()
        try await Task.sleep(nanoseconds: 500_000_000)
        let session = model.stopRecording()
        
        XCTAssertNotNil(session)
        // Duration should be at least 400ms (allowing for timing variance)
        XCTAssertGreaterThanOrEqual(session?.duration ?? 0, 0.4)
        XCTAssertLessThan(session?.duration ?? 0, 1.0)
        
        model.stop()
    }
    
    @MainActor func testRecordingWithNoSamplesReturnsNil() {
        let model = TelemetryViewModel()
        
        model.startRecording()
        let session = model.stopRecording()
        
        XCTAssertNil(session)
        XCTAssertFalse(model.isRecording)
    }
    
    @MainActor func testMultipleRecordingSessions() async throws {
        let model = TelemetryViewModel()
        model.startDemo()
        
        // First recording
        model.startRecording()
        try await Task.sleep(nanoseconds: 200_000_000)
        let session1 = model.stopRecording()
        XCTAssertNotNil(session1)
        
        // Second recording
        model.startRecording()
        try await Task.sleep(nanoseconds: 200_000_000)
        let session2 = model.stopRecording()
        XCTAssertNotNil(session2)
        
        // Sessions should be different
        XCTAssertNotEqual(session1?.id, session2?.id)
        XCTAssertNotEqual(session1?.timestamp, session2?.timestamp)
        
        model.stop()
    }
    
    @MainActor func testSessionSummaryStatistics() async throws {
        let model = TelemetryViewModel()
        model.startDemo()
        
        model.startRecording()
        try await Task.sleep(nanoseconds: 500_000_000)
        let session = model.stopRecording()
        
        XCTAssertNotNil(session)
        let summary = session?.summary()
        XCTAssertNotNil(summary)
        XCTAssertGreaterThan(summary?.maxRPM ?? 0, 0)
        XCTAssertGreaterThan(summary?.avgCurrent ?? 0, 0)
        XCTAssertGreaterThan(summary?.minVoltage ?? 0, 0)
        XCTAssertGreaterThan(summary?.maxTemperature ?? 0, 0)
        
        model.stop()
    }
    
    @MainActor func testSaveSessionToProfile() async throws {
        let model = TelemetryViewModel()
        let storage = UserDefaultsLocalStorage(userDefaults: UserDefaults(suiteName: "test.recording")!)
        
        // Create a test profile
        let profile = Profile(
            name: "Test Profile",
            description: "For testing session recording"
        )
        try storage.saveProfile(profile)
        
        // Record a session
        model.startDemo()
        model.startRecording()
        try await Task.sleep(nanoseconds: 300_000_000)
        let session = model.stopRecording()
        XCTAssertNotNil(session)
        
        // Save session to profile
        try model.saveSession(session!, toProfile: profile.id, storage: storage)
        
        // Verify session was saved
        let savedProfile = try storage.loadProfile(id: profile.id)
        XCTAssertNotNil(savedProfile?.telemetrySession)
        XCTAssertEqual(savedProfile?.telemetrySession?.id, session?.id)
        
        model.stop()
        UserDefaults(suiteName: "test.recording")?.removePersistentDomain(forName: "test.recording")
    }
    
    @MainActor func testSaveSessionToNonexistentProfileThrows() async throws {
        let model = TelemetryViewModel()
        let storage = UserDefaultsLocalStorage(userDefaults: UserDefaults(suiteName: "test.recording2")!)
        
        let session = TelemetrySession(
            duration: 1.0,
            rpmSamples: [1000, 2000],
            currentSamples: [10, 20],
            voltageSamples: [12.6, 11.4],
            temperatureSamples: [30, 45]
        )
        
        XCTAssertThrowsError(try model.saveSession(session, toProfile: UUID(), storage: storage))
        
        UserDefaults(suiteName: "test.recording2")?.removePersistentDomain(forName: "test.recording2")
    }
    
    @MainActor func testReplaySession() async throws {
        let model = TelemetryViewModel()
        
        // Create a test session
        let session = TelemetrySession(
            duration: 0.5,
            rpmSamples: [1000, 2000, 3000, 4000, 5000],
            currentSamples: [10, 15, 20, 25, 30],
            voltageSamples: [12.6, 12.4, 12.2, 12.0, 11.8],
            temperatureSamples: [30, 35, 40, 45, 50]
        )
        
        // Start replay
        model.startReplay(session: session)
        XCTAssertTrue(model.isReplaying)
        XCTAssertEqual(model.replayPosition, 0)
        
        // Wait for replay to progress
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertGreaterThan(model.replayPosition, 0)
        XCTAssertGreaterThan(model.samples.count, 0)
        
        // Wait for replay to complete
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertFalse(model.isReplaying)
        
        model.stop()
    }
    
    @MainActor func testReplayPauseAndResume() async throws {
        let model = TelemetryViewModel()
        
        let session = TelemetrySession(
            duration: 1.0,
            rpmSamples: Array(1...20).map { Double($0 * 100) },
            currentSamples: Array(1...20).map { Double($0) },
            voltageSamples: Array(1...20).map { 12.6 - Double($0) * 0.04 },
            temperatureSamples: Array(1...20).map { 30 + Double($0) }
        )
        
        model.startReplay(session: session)
        try await Task.sleep(nanoseconds: 200_000_000)
        
        // Pause
        model.pauseReplay()
        let pausedPosition = model.replayPosition
        XCTAssertFalse(model.isReplaying)
        
        // Wait a bit - position shouldn't change
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(model.replayPosition, pausedPosition)
        
        // Resume
        model.resumeReplay()
        XCTAssertTrue(model.isReplaying)
        
        // Position should advance again
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertGreaterThan(model.replayPosition, pausedPosition)
        
        model.stop()
    }
    
    @MainActor func testReplayReconstructsSamplesCorrectly() async throws {
        let model = TelemetryViewModel()
        
        let session = TelemetrySession(
            duration: 0.3,
            rpmSamples: [1000, 2000, 3000],
            currentSamples: [10, 20, 30],
            voltageSamples: [12.6, 12.4, 12.2],
            temperatureSamples: [30, 35, 40]
        )
        
        model.startReplay(session: session)
        try await Task.sleep(nanoseconds: 400_000_000)
        
        // Verify samples were reconstructed
        XCTAssertGreaterThan(model.replaySamples.count, 0)
        
        // Check that sample values match session data
        if model.replaySamples.count >= 3 {
            XCTAssertEqual(model.replaySamples[0].rpm, 1000)
            XCTAssertEqual(model.replaySamples[1].rpm, 2000)
            XCTAssertEqual(model.replaySamples[2].rpm, 3000)
        }
        
        model.stop()
    }
    
    @MainActor func testStopCancelsRecordingAndReplay() async throws {
        let model = TelemetryViewModel()
        model.startDemo()
        
        // Start recording
        model.startRecording()
        try await Task.sleep(nanoseconds: 200_000_000)
        
        // Stop should cancel recording
        model.stop()
        XCTAssertFalse(model.isRecording)
        XCTAssertNil(model.recordingStartTime)
        
        // Start replay
        let session = TelemetrySession(
            duration: 1.0,
            rpmSamples: Array(1...10).map { Double($0 * 100) },
            currentSamples: Array(1...10).map { Double($0) },
            voltageSamples: Array(1...10).map { 12.6 - Double($0) * 0.1 },
            temperatureSamples: Array(1...10).map { 30 + Double($0) }
        )
        model.startReplay(session: session)
        XCTAssertTrue(model.isReplaying)
        
        // Stop should cancel replay
        model.stop()
        XCTAssertFalse(model.isReplaying)
        XCTAssertEqual(model.replayPosition, 0)
    }
    
    @MainActor func testFormattedDuration() {
        let model = TelemetryViewModel()
        
        XCTAssertEqual(model.formattedDuration(65), "1:05")
        XCTAssertEqual(model.formattedDuration(125), "2:05")
        XCTAssertEqual(model.formattedDuration(5), "0:05")
        XCTAssertEqual(model.formattedDuration(0), "0:00")
    }
    
    @MainActor func testRecordingDuringDemoMode() async throws {
        let model = TelemetryViewModel()
        
        // Start demo
        model.startDemo()
        try await Task.sleep(nanoseconds: 200_000_000)
        
        // Start recording during demo
        model.startRecording()
        XCTAssertTrue(model.isRecording)
        XCTAssertTrue(model.isStreaming)
        
        // Wait and stop
        try await Task.sleep(nanoseconds: 300_000_000)
        let session = model.stopRecording()
        
        XCTAssertNotNil(session)
        XCTAssertGreaterThan(session?.rpmSamples.count ?? 0, 0)
        
        model.stop()
    }
}