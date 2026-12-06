import XCTest
@testable import TelemetryCore

final class TelemetryClientTests: XCTestCase {
    func testValidBridgePacketAndUnits() {
        let sample = TelemetrySample.parse(#"{"rpm":15000,"current":25.5,"voltage":11.2,"temperature":45,"erpm":105000}"#)!
        XCTAssertEqual(sample.rpm, 15000)
        XCTAssertEqual(sample.current, 25.5)
        XCTAssertEqual(sample.voltage, 11.2)
        XCTAssertEqual(sample.temperature, 45)
        XCTAssertEqual(sample.erpm, 105000)
    }
    func testMalformedAndNonTelemetryRejected() {
        for text in ["OK\n", "", "{", "{}", "[]", #"{"rpm":"no","current":true}"#] {
            XCTAssertNil(TelemetrySample.parse(text), text)
        }
    }
    func testPartialSampleDoesNotInventZero() {
        let sample = TelemetrySample.parse(#"{"voltage":12.4}"#)!
        XCTAssertNil(sample.rpm)
        XCTAssertNil(TelemetryType.current.value(sample))
        XCTAssertEqual(sample.voltage, 12.4)
    }
    func testBoundedHistoryUnderBurst() {
        var history = TelemetryHistory(capacity: 300)
        for n in 0..<100_000 {
            history.append(TelemetrySample(rpm: Double(n), current: nil, voltage: nil, temperature: nil, erpm: nil))
        }
        XCTAssertEqual(history.samples.count, 300)
        XCTAssertEqual(history.samples.first?.rpm, 99700)
        XCTAssertEqual(history.samples.last?.rpm, 99999)
        history.clear()
        XCTAssertTrue(history.samples.isEmpty)
    }
    @MainActor func testDemoPublishesAndStopCancels() async throws {
        let model = TelemetryViewModel()
        model.startDemo()
        try await Task.sleep(nanoseconds: 350_000_000)
        XCTAssertGreaterThanOrEqual(model.samples.count, 3)
        XCTAssertTrue(model.status.contains("DEMO"))
        model.stop()
        let count = model.samples.count
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertEqual(model.samples.count, count)
        XCTAssertFalse(model.isLive)
        XCTAssertFalse(model.isStreaming)
    }
    @MainActor func testRestartDoesNotDuplicateProducer() async throws {
        let model = TelemetryViewModel()
        model.startDemo(); model.startDemo(); model.startDemo()
        try await Task.sleep(nanoseconds: 250_000_000)
        XCTAssertLessThanOrEqual(model.samples.count, 4)
        model.stop()
    }
    @MainActor func testLoopbackStreamAndReconnect() async throws {
        guard let endpoint = ProcessInfo.processInfo.environment["TELEMETRY_TEST_WS"],
              let url = URL(string: endpoint) else { throw XCTSkip("Run verify_telemetry.sh for loopback integration") }
        let model = TelemetryViewModel()
        model.startBridge(url: url)
        try await Task.sleep(nanoseconds: 350_000_000)
        XCTAssertTrue(model.isLive, model.status)
        XCTAssertEqual(model.samples.last?.rpm, 15000)
        XCTAssertEqual(model.samples.last?.current, 25.5)
        // Fixture closes the first connection after 400ms; retry opens a second stream.
        try await Task.sleep(nanoseconds: 600_000_000)
        XCTAssertFalse(model.isLive, model.status)
        try await Task.sleep(nanoseconds: 1_200_000_000)
        XCTAssertTrue(model.isLive, model.status)
        XCTAssertEqual(model.samples.last?.rpm, 16000)
        XCTAssertLessThanOrEqual(model.samples.count, 300)
        model.stop()
    }
    @MainActor func testInvalidEndpointNeverStarts() {
        let model = TelemetryViewModel()
        model.startBridge(url: URL(string: "https://example.com")!)
        XCTAssertFalse(model.isStreaming)
        XCTAssertEqual(model.status, "Invalid WebSocket URL")
    }
    @MainActor func testUnavailableBridgeBackoffAndStop() async throws {
        let model = TelemetryViewModel()
        model.startBridge(url: URL(string: "ws://127.0.0.1:1/ws")!)
        try await Task.sleep(nanoseconds: 350_000_000)
        XCTAssertFalse(model.isLive)
        XCTAssertTrue(model.isStreaming)
        XCTAssertTrue(model.status.contains("retrying"), model.status)
        model.stop()
        try await Task.sleep(nanoseconds: 1_200_000_000)
        XCTAssertFalse(model.isStreaming)
        XCTAssertTrue(model.status.contains("Stopped"))
    }
}
