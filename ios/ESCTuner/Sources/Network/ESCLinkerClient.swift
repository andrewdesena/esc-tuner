import Foundation
import Combine

// MARK: - ESCape32 WiFi Linker Client
//
// Wire protocol (verified against firmware source):
//   - Linker: ESP32 AP "ESCape32-WiFi-Link" (open), ws://192.168.4.1/ws,
//     also resolves as escape32.local via mDNS. Pure CLI passthrough:
//     every WebSocket text frame is forwarded verbatim to the ESC's serial
//     CLI (38400 baud, RS485 half-duplex) and the response is sent back.
//   - ESC CLI (src/prog.c execcmd): help / info / show / get <p> /
//     set <p> <v> / save / reset / play <tune> [vol] / throt <-2000..2000> / beep
//   - Responses: "<cmd echo>: <value>\n" lines then "OK\n" or "ERROR\n".
//     `show` emits one "name: value" line per parameter (raw values).
//     `info` emits live telemetry: ESCape32 rev, Temp, Volt, Curr, Csum, ERPM.
//   - set applies to RAM immediately; save persists to flash; reset reloads flash.
//   - The CLI is half-duplex: commands MUST be serialized (stock web UI does
//     the same; concurrent commands would interleave on the single UART).

// MARK: - Live Telemetry

struct TelemetrySample: Equatable {
    var revision: String?      // e.g. "17.3"
    var target: String?        // board target name, e.g. "DINKY32"
    var tempC: Double?         // ESC temperature
    var extTempC: Double?      // external (motor) temperature if present
    var volt: Double?          // pack voltage
    var curr: Double?          // current draw
    var csum: Int?             // consumed mAh
    var erpm: Int?             // electrical RPM
}

// MARK: - Errors

enum ESCError: Error, LocalizedError {
    case notConnected
    case timeout(String)
    case escRejected(String)
    case invalidResponse(String)

    var errorDescription: String? {
        switch self {
        case .notConnected:
            return "Not connected to the WiFi Linker."
        case .timeout(let cmd):
            return "The ESC did not respond to '\(cmd)' in time."
        case .escRejected(let detail):
            return "The ESC rejected the command: \(detail)"
        case .invalidResponse(let detail):
            return "Unexpected response from the ESC: \(detail)"
        }
    }
}

// MARK: - Client Protocol

protocol ESCLinkerClientProtocol: AnyObject {
    var connectionState: AnyPublisher<ConnectionState, Never> { get }
    var telemetry: AnyPublisher<TelemetrySample, Never> { get }

    func connect() async throws
    func disconnect() async
    func showParameters() async throws -> [String: String]
    func getParameter(named name: String) async throws -> String
    func setParameter(named name: String, value: String) async throws -> String
    func saveConfiguration() async throws
    func resetConfiguration() async throws
    func setThrottle(rawValue: Int) async throws
    func playTune(_ rtttl: String, volume: Int?) async throws
}

enum ConnectionState: Equatable {
    case disconnected
    case connecting
    case connected
    case error(String)
}

// MARK: - Real Client (WebSocket)

final class WiFiLinkerClient: NSObject, ESCLinkerClientProtocol {
    // Stock UI uses the raw AP IP; mDNS hostname also works when on the Linker's AP.
    init(url: URL = URL(string: "ws://192.168.4.1/ws")!) {
        self.url = url
        self.session = URLSession(configuration: .default)
        super.init()
    }

    private let url: URL
    private let session: URLSession
    private var task: URLSessionWebSocketTask?

    private let stateSubject = CurrentValueSubject<ConnectionState, Never>(.disconnected)
    private let telemetrySubject = PassthroughSubject<TelemetrySample, Never>()
    var connectionState: AnyPublisher<ConnectionState, Never> { stateSubject.eraseToAnyPublisher() }
    var telemetry: AnyPublisher<TelemetrySample, Never> { telemetrySubject.eraseToAnyPublisher() }

    /// Serializes CLI commands: one in flight at a time, responses matched in order.
    private let commandQueue = DispatchQueue(label: "com.esctuner.cli")
    private var pending: [(command: String, continuation: CheckedContinuation<String, Error>?)] = []
    private var isReceiving = false

    // MARK: Connection

    func connect() async throws {
        guard stateSubject.value != .connected else { return }
        stateSubject.send(.connecting)

        let task = session.webSocketTask(with: url)
        self.task = task
        task.resume()
        isReceiving = true
        receiveLoop()

        // The Linker accepts the WebSocket upgrade immediately; the ESC link is
        // established on first command. Verify with a lightweight probe.
        do {
            _ = try await withTimeout(seconds: 5) { [self] in
                try await rawCommand("info", timeout: 4)
            }
            stateSubject.send(.connected)
        } catch {
            task.cancel(with: .goingAway, reason: nil)
            self.task = nil
            isReceiving = false
            stateSubject.send(.error(error.localizedDescription))
            throw error
        }
    }

    func disconnect() async {
        isReceiving = false
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        commandQueue.sync {
            for entry in pending {
                entry.continuation?.resume(throwing: ESCError.notConnected)
            }
            pending.removeAll()
        }
        stateSubject.send(.disconnected)
    }

    // MARK: Commands

    func showParameters() async throws -> [String: String] {
        let response = try await rawCommand("show", timeout: 5)
        var result: [String: String] = [:]
        for line in response.split(separator: "\n") {
            // "name: value" — split on first ": " only (values may contain spaces)
            guard let separator = line.firstIndex(of: ":") else { continue }
            let name = String(line[line.startIndex..<separator]).trimmingCharacters(in: .whitespaces)
            var value = String(line[line.index(after: separator)...]).trimmingCharacters(in: .whitespaces)
            if value == "OK" || value == "ERROR" { continue }
            guard !name.isEmpty else { continue }
            result[name] = value
        }
        guard !result.isEmpty else {
            throw ESCError.invalidResponse("no parameters parsed from 'show'")
        }
        return result
    }

    func getParameter(named name: String) async throws -> String {
        let response = try await rawCommand("get \(name)", timeout: 3)
        return try extractValue(from: response, expectedKey: name)
    }

    func setParameter(named name: String, value: String) async throws -> String {
        let response = try await rawCommand("set \(name) \(value)", timeout: 3)
        return try extractValue(from: response, expectedKey: name)
    }

    func saveConfiguration() async throws {
        _ = try await rawCommand("save", timeout: 5)
    }

    func resetConfiguration() async throws {
        _ = try await rawCommand("reset", timeout: 5)
    }

    func setThrottle(rawValue: Int) async throws {
        guard (-2000...2000).contains(rawValue) else {
            throw ESCError.escRejected("throttle must be between -2000 and 2000")
        }
        _ = try await rawCommand("throt \(rawValue)", timeout: 2)
    }

    func playTune(_ rtttl: String, volume: Int?) async throws {
        var cmd = "play \(rtttl.replacingOccurrences(of: " ", with: ""))"
        if let volume { cmd += " \(volume)" }
        _ = try await rawCommand(cmd, timeout: 3)
    }

    // MARK: Internals

    /// Extract "key: value" from a response body, ignoring the trailing OK/ERROR.
    private func extractValue(from response: String, expectedKey: String) throws -> String {
        for line in response.split(separator: "\n") {
            guard let separator = line.firstIndex(of: ":") else { continue }
            let key = String(line[line.startIndex..<separator]).trimmingCharacters(in: .whitespaces)
            guard key == expectedKey else { continue }
            let value = String(line[line.index(after: separator)...]).trimmingCharacters(in: .whitespaces)
            if value == "OK" || value == "ERROR" { continue }
            return value
        }
        throw ESCError.invalidResponse("no '\(expectedKey): ...' line in response")
    }

    /// Send one CLI command and wait for its complete response (OK/ERROR terminated).
    private func rawCommand(_ command: String, timeout: TimeInterval) async throws -> String {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
            commandQueue.async {
                guard self.isReceiving, self.task != nil else {
                    continuation.resume(throwing: ESCError.notConnected)
                    return
                }
                self.pending.append((command, continuation))
                self.flushQueue()
            }
        }
    }

    private func flushQueue() {
        commandQueue.async {
            // Only send the next command when nothing is in flight.
            guard let next = self.pending.first else { return }
            self.pending[0] = (next.command, nil) // mark in-flight
            let message = next.command + "\n"
            self.task?.send(.string(message)) { [weak self] error in
                guard let self, let error else { return }
                self.commandQueue.async {
                    if let pos = self.pending.firstIndex(where: { $0.command == next.command }) {
                        let entry = self.pending.remove(at: pos)
                        entry.continuation?.resume(throwing: error)
                        self.flushQueue()
                    }
                }
            }
        }
    }

    private func receiveLoop() {
        guard isReceiving else { return }
        task?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                if case .string(let text) = message {
                    self.route(text)
                }
                if self.isReceiving {
                    self.receiveLoop()
                }
            case .failure(let error):
                self.isReceiving = false
                self.stateSubject.send(.error(error.localizedDescription))
                self.commandQueue.async {
                    for entry in self.pending {
                        entry.continuation?.resume(throwing: error)
                    }
                    self.pending.removeAll()
                }
            }
        }
    }

    /// Route an incoming frame: CLI responses complete waiters; telemetry updates the stream.
    private func route(_ text: String) {
        // Telemetry frames arrive as multi-line "info" output; publish what we can parse.
        if text.contains("ESCape32 rev") || text.contains("Temp:") {
            let sample = ESCResponseParser.parseTelemetry(text)
            if sample.revision != nil || sample.volt != nil {
                telemetrySubject.send(sample)
            }
        }

        commandQueue.async {
            guard !self.pending.isEmpty else { return }
            // The first queued command with a live continuation is the one being answered.
            if let idx = self.pending.firstIndex(where: { $0.continuation != nil }) {
                let entry = self.pending.remove(at: idx)
                let response = text
                if response.contains("\nERROR") || response.hasSuffix("ERROR\n") || response == "ERROR\n" {
                    entry.continuation?.resume(throwing: ESCError.escRejected(response.trimmingCharacters(in: .whitespacesAndNewlines)))
                } else {
                    entry.continuation?.resume(returning: response)
                }
                self.flushQueue()
            }
        }
    }

    private func withTimeout<T>(seconds: TimeInterval, operation: @escaping () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                throw ESCError.timeout("command")
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }
}

// MARK: - Response Parser

enum ESCResponseParser {
    /// Parse `info` output into a telemetry sample.
    /// Format (from prog.c):
    ///   ESCape32 rev17.3 [TARGET]\nTemp: 32C\nVolt: 11.85V\nCurr: 2.30A\nCsum: 150mAh\nERPM: 15000\n
    static func parseTelemetry(_ text: String) -> TelemetrySample {
        var sample = TelemetrySample()
        for line in text.split(separator: "\n") {
            let line = line.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("ESCape32 rev") {
                // Firmware emits "ESCape32 rev17.3 [TARGET]" — no space between "rev" and the number.
                let rest = line.dropFirst("ESCape32 rev".count).trimmingCharacters(in: .whitespaces)
                if let bracket = rest.firstIndex(of: "[") {
                    sample.revision = String(rest[rest.startIndex..<bracket]).trimmingCharacters(in: .whitespaces)
                    let targetEnd = rest.index(after: bracket)
                    if let close = rest[targetEnd...].firstIndex(of: "]") {
                        sample.target = String(rest[targetEnd..<close])
                    }
                } else {
                    sample.revision = String(rest)
                }
            } else if line.hasPrefix("Temp:") {
                // "Temp: 32C" or "Temp: 32C, ext 45C"
                let body = line.dropFirst("Temp:".count).trimmingCharacters(in: .whitespaces)
                let parts = body.components(separatedBy: ",")
                if let first = parts.first {
                    sample.tempC = Double(first.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "C", with: ""))
                }
                if parts.count > 1 {
                    let ext = parts[1].trimmingCharacters(in: .whitespaces)
                        .replacingOccurrences(of: "ext", with: "")
                        .replacingOccurrences(of: "C", with: "")
                    sample.extTempC = Double(ext.trimmingCharacters(in: .whitespaces))
                }
            } else if line.hasPrefix("Volt:") {
                sample.volt = Double(line.dropFirst("Volt:".count).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "V", with: ""))
            } else if line.hasPrefix("Curr:") {
                sample.curr = Double(line.dropFirst("Curr:".count).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "A", with: ""))
            } else if line.hasPrefix("Csum:") {
                sample.csum = Int(line.dropFirst("Csum:".count).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "mAh", with: ""))
            } else if line.hasPrefix("ERPM:") {
                sample.erpm = Int(line.dropFirst("ERPM:".count).trimmingCharacters(in: .whitespaces))
            }
        }
        return sample
    }
}

// MARK: - Mock Client (hardware-free testing)

final class MockESCLinkerClient: ESCLinkerClientProtocol {
    private let stateSubject = CurrentValueSubject<ConnectionState, Never>(.disconnected)
    private let telemetrySubject = PassthroughSubject<TelemetrySample, Never>()
    var connectionState: AnyPublisher<ConnectionState, Never> { stateSubject.eraseToAnyPublisher() }
    var telemetry: AnyPublisher<TelemetrySample, Never> { telemetrySubject.eraseToAnyPublisher() }

    private var values: [String: String] = Dictionary(uniqueKeysWithValues: ESCParameterCatalog.all.map { ($0.id, "0") })
    private var telemetryTask: Task<Void, Never>?
    private var tick = 0

    init() {
        // Sensible mock defaults matching a typical brushed-less build.
        values["arm"] = "0"
        values["throt_mode"] = "1"
        values["throt_set"] = "100"
        values["input_mode"] = "0"
        values["telem_mode"] = "0"
        values["timing"] = "10"
        values["bec"] = "1"
        values["volume"] = "25"
        values["prot_temp"] = "110"
    }

    func connect() async throws {
        stateSubject.send(.connecting)
        try await Task.sleep(nanoseconds: 400_000_000)
        stateSubject.send(.connected)
        startTelemetry()
    }

    func disconnect() async {
        telemetryTask?.cancel()
        telemetryTask = nil
        stateSubject.send(.disconnected)
    }

    private func startTelemetry() {
        telemetryTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.tick += 1
                let sample = TelemetrySample(
                    revision: "17.3",
                    target: "MOCK",
                    tempC: Double(30 + (self.tick % 10)),
                    extTempC: nil,
                    volt: 11.8 + Double(self.tick % 5) * 0.1,
                    curr: Double(self.tick % 30) * 0.5,
                    csum: self.tick * 3,
                    erpm: 12000 + (self.tick % 100) * 50
                )
                self.telemetrySubject.send(sample)
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    func showParameters() async throws -> [String: String] { values }

    func getParameter(named name: String) async throws -> String {
        guard let value = values[name] else { throw ESCError.escRejected("unknown parameter '\(name)'") }
        return value
    }

    func setParameter(named name: String, value: String) async throws -> String {
        guard ESCParameterCatalog.parameter(named: name) != nil else {
            throw ESCError.escRejected("unknown parameter '\(name)'")
        }
        values[name] = value
        return value
    }

    func saveConfiguration() async throws {}
    func resetConfiguration() async throws { values["arm"] = "0" }

    func setThrottle(rawValue: Int) async throws {
        guard (-2000...2000).contains(rawValue) else { throw ESCError.escRejected("throttle out of range") }
    }

    func playTune(_ rtttl: String, volume: Int?) async throws {}
}