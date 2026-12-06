import Foundation
import Combine

/// JSON bridge contract, NOT the stock Linker wire protocol. Units: RPM, A, V, °C.
struct TelemetrySample: Codable, Equatable, Identifiable {
    var timestamp: Date = Date()
    let rpm: Double?
    let current: Double?
    let voltage: Double?
    let temperature: Double?
    let erpm: Double?
    var id: Date { timestamp }

    static func parse(_ text: String, at date: Date = Date()) -> TelemetrySample? {
        guard let data = text.data(using: .utf8),
              let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        func number(_ key: String) -> Double? {
            guard let n = fields[key] as? NSNumber,
                  CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite else { return nil }
            return n.doubleValue
        }
        let sample = TelemetrySample(timestamp: date, rpm: number("rpm"), current: number("current"),
            voltage: number("voltage"), temperature: number("temperature"), erpm: number("erpm"))
        return [sample.rpm, sample.current, sample.voltage, sample.temperature, sample.erpm].contains { $0 != nil } ? sample : nil
    }
}

import CoreFoundation

enum TelemetryType: String, CaseIterable, Identifiable {
    case rpm = "RPM", current = "Current (A)", voltage = "Voltage (V)", temperature = "Temperature (°C)"
    var id: String { rawValue }
    func value(_ sample: TelemetrySample) -> Double? {
        switch self {
        case .rpm: return sample.rpm
        case .current: return sample.current
        case .voltage: return sample.voltage
        case .temperature: return sample.temperature
        }
    }
}

/// Bounded rolling history; snapshot publication is capped at 10 Hz.
struct TelemetryHistory {
    private(set) var samples: [TelemetrySample] = []
    let capacity: Int
    init(capacity: Int = 300) { precondition(capacity > 0); self.capacity = capacity }
    mutating func append(_ sample: TelemetrySample) {
        samples.append(sample)
        if samples.count > capacity { samples.removeFirst(samples.count - capacity) }
    }
    mutating func clear() { samples.removeAll(keepingCapacity: true) }
}

/// One owned task per visible dashboard. Stop cancels connect/read/backoff/demo work.
@MainActor
final class TelemetryViewModel: ObservableObject {
    @Published private(set) var samples: [TelemetrySample] = []
    @Published private(set) var status = "Stopped"
    @Published private(set) var isStreaming = false
    @Published private(set) var isLive = false
    private var worker: Task<Void, Never>?
    private var socket: URLSessionWebSocketTask?
    private var history = TelemetryHistory()
    private var generation = UUID()

    func startDemo() {
        stop()
        isStreaming = true
        status = "DEMO — simulated data"
        let token = generation
        worker = Task { [weak self] in
            var tick = 0.0
            while !Task.isCancelled {
                guard let self, self.generation == token else { return }
                let load = (sin(tick / 15) + 1) / 2
                self.ingest(TelemetrySample(rpm: load * 18000, current: load * 28,
                    voltage: 12.6 - load * 1.2, temperature: 30 + load * 15, erpm: load * 126000))
                self.isLive = true
                tick += 1
                do { try await Task.sleep(nanoseconds: 100_000_000) } catch { return }
            }
        }
    }

    /// Opt-in compatible JSON telemetry bridge; never sends ESC configuration commands.
    func startBridge(url: URL) {
        stop()
        guard ["ws", "wss"].contains(url.scheme?.lowercased() ?? "") else { status = "Invalid WebSocket URL"; return }
        isStreaming = true
        let token = generation
        worker = Task { [weak self] in
            var retry: UInt64 = 1
            while !Task.isCancelled {
                guard let self, self.generation == token else { return }
                self.status = "Connecting to JSON telemetry bridge…"
                let ws = URLSession.shared.webSocketTask(with: url)
                self.socket = ws
                ws.resume()
                var lastValid = Date()
                var lastPublish = Date.distantPast
                do {
                    // A silent/non-telemetry socket is stale after three seconds.
                    while !Task.isCancelled {
                        let text = try await Self.receive(ws)
                        guard self.generation == token else { return }
                        guard let sample = TelemetrySample.parse(text) else {
                            if Date().timeIntervalSince(lastValid) > 3 { throw URLError(.cannotParseResponse) }
                            continue
                        }
                        lastValid = Date()
                        self.history.append(sample)
                        if Date().timeIntervalSince(lastPublish) >= 0.1 {
                            self.samples = self.history.samples
                            lastPublish = Date()
                        }
                        self.isLive = true
                        self.status = "LIVE — JSON bridge"
                        retry = 1
                    }
                } catch {
                    guard !Task.isCancelled, self.generation == token else { return }
                    self.isLive = false
                    self.status = "Disconnected / stale — retrying in \(retry)s"
                }
                ws.cancel(with: .goingAway, reason: nil)
                // Never draw an interpolated line across a disconnected interval.
                self.history.clear()
                do { try await Task.sleep(nanoseconds: retry * 1_000_000_000) } catch { return }
                retry = min(retry * 2, 16)
            }
        }
    }

    private static func receive(_ ws: URLSessionWebSocketTask) async throws -> String {
        // URLSession receive is cancellable by cancelling the socket. Watchdog bounds silence.
        let watchdog = Task {
            try await Task.sleep(nanoseconds: 3_000_000_000)
            ws.cancel(with: .goingAway, reason: nil)
        }
        defer { watchdog.cancel() }
        let message = try await ws.receive()
        switch message {
        case .string(let text): return text
        case .data(let data): return String(data: data, encoding: .utf8) ?? ""
        @unknown default: return ""
        }
    }

    private func ingest(_ sample: TelemetrySample) { history.append(sample); samples = history.samples }
    func stop() {
        generation = UUID()
        worker?.cancel(); worker = nil
        socket?.cancel(with: .goingAway, reason: nil); socket = nil
        isStreaming = false; isLive = false; status = "Stopped — previous values are stale"
        history.clear()
    }
}
