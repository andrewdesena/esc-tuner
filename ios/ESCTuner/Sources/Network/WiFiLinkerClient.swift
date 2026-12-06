import Foundation
import Combine

// MARK: - Domain Models

/// Represents a single ESC parameter
struct Parameter: Equatable, Identifiable {
    let id: String
    let name: String
    var value: String
    let description: String?
    let category: ParameterCategory
    let bounds: ParameterBounds?
    let enumValues: [String]
    
    enum ParameterCategory: String, CaseIterable {
        case basic = "Basic"
        case throttle = "Throttle"
        case protection = "Protection"
        case timing = "Timing"
        case telemetry = "Telemetry"
        case advanced = "Advanced"
    }
}

struct ParameterBounds: Equatable {
    let min: String
    let max: String
}

/// Represents a saved tune profile
struct Profile: Equatable, Identifiable, Codable {
    let id: UUID
    var name: String
    var description: String
    var motorSpec: MotorSpec
    var vehicleId: UUID?
    var parameters: [String: String]
    var createdAt: Date
    var updatedAt: Date
    
    struct MotorSpec: Equatable, Codable {
        var kv: Int
        var poleCount: Int
    }
    
    init(
        id: UUID = UUID(),
        name: String,
        description: String = "",
        motorSpec: MotorSpec = MotorSpec(kv: 2050, poleCount: 14),
        vehicleId: UUID? = nil,
        parameters: [String: String] = [:],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.motorSpec = motorSpec
        self.vehicleId = vehicleId
        self.parameters = parameters
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}


/// ESC connection state
enum ConnectionState: Equatable {
    case disconnected
    case connecting
    case connected
    case error(String)
}

// MARK: - WiFi Linker Client Protocol

/// Abstract interface for WiFi Linker HTTP client
protocol WiFiLinkerClientProtocol {
    /// Connect to the WiFi Linker
    func connect() async throws
    
    /// Disconnect from the WiFi Linker
    func disconnect() async
    
    /// Get all parameters
    func getAllParameters() async throws -> [Parameter]
    
    /// Get a specific parameter
    func getParameter(named name: String) async throws -> Parameter
    
    /// Set a parameter value
    func setParameter(named name: String, value: String) async throws
    
    /// Save current configuration to ESC flash
    func saveConfiguration() async throws
    
    /// Reset configuration to defaults
    func resetConfiguration() async throws
    
    /// Get firmware info
    func getFirmwareInfo() async throws -> FirmwareInfo
    
    /// Connection state publisher
    var connectionState: AnyPublisher<ConnectionState, Never> { get }
}

/// Firmware information from the ESC
struct FirmwareInfo: Equatable {
    let version: String
    let target: String
    let bootloader: String?
}

// MARK: - WebSocket Implementation

/// Real WiFi Linker client using WebSocket
final class WiFiLinkerWebSocketClient: NSObject, WebSocketClientProtocol, WiFiLinkerClientProtocol {
    private let url: URL
    private var webSocketTask: URLSessionWebSocketTask?
    private let urlSession: URLSession
    
    private let connectionStateSubject = CurrentValueSubject<ConnectionState, Never>(.disconnected)
    var connectionState: AnyPublisher<ConnectionState, Never> {
        connectionStateSubject.eraseToAnyPublisher()
    }
    
    private var pendingRequests: [String: (Result<String, Error>) -> Void] = [:]
    private let requestQueue = DispatchQueue(label: "com.esctuner.request.queue")
    
    init(url: URL = URL(string: "ws://192.168.4.1/ws")!) {
        self.url = url
        self.urlSession = URLSession(configuration: .default)
        super.init()
    }
    
    func connect() async throws {
        connectionStateSubject.send(.connecting)
        
        webSocketTask = urlSession.webSocketTask(with: url)
        webSocketTask?.resume()
        
        // Start listening for messages
        listenForMessages()
        
        // Wait for connection to establish
        try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
        
        connectionStateSubject.send(.connected)
    }
    
    func disconnect() async {
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        connectionStateSubject.send(.disconnected)
        
        // Clear pending requests
        requestQueue.sync {
            for (_, completion) in pendingRequests {
                completion(.failure(NSError(domain: "ESCTuner", code: -1, userInfo: [NSLocalizedDescriptionKey: "Disconnected"])))
            }
            pendingRequests.removeAll()
        }
    }
    
    func getAllParameters() async throws -> [Parameter] {
        let response = try await sendCommand("show")
        
        // Parse response: multiple lines of "param_name: value" followed by "show\nOK\n"
        let lines = response.components(separatedBy: "\n").filter { !$0.isEmpty }
        
        var parameters: [Parameter] = []
        for line in lines {
            if line == "show" || line == "OK" || line == "ERROR" {
                continue
            }
            
            let parts = line.components(separatedBy: ": ")
            guard parts.count >= 2 else { continue }
            
            let name = parts[0]
            let value = parts[1]
            
            let param = Parameter(
                id: name,
                name: name,
                value: value,
                description: ParameterMetadata.getDescription(for: name),
                category: categorizeParameter(name),
                bounds: ParameterMetadata.getBounds(for: name),
                enumValues: ParameterMetadata.getEnumValues(for: name)
            )
            parameters.append(param)
        }
        
        return parameters
    }
    
    func getParameter(named name: String) async throws -> Parameter {
        let response = try await sendCommand("get \(name)")
        
        // Response: "get param_name: value\nOK\n"
        let lines = response.components(separatedBy: "\n").filter { !$0.isEmpty }
        guard let dataLine = lines.first(where: { $0.starts(with: "get \(name):") }) else {
            throw NSError(domain: "ESCTuner", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response for parameter: \(name)"])
        }
        
        let parts = dataLine.components(separatedBy: ": ")
        guard parts.count >= 2 else {
            throw NSError(domain: "ESCTuner", code: -1, userInfo: [NSLocalizedDescriptionKey: "Could not parse parameter value"])
        }
        
        return Parameter(
            id: name,
            name: parts[0],
            value: parts[1],
            description: ParameterMetadata.getDescription(for: name),
            category: categorizeParameter(name),
            bounds: ParameterMetadata.getBounds(for: name),
            enumValues: ParameterMetadata.getEnumValues(for: name)
        )
    }
    
    func setParameter(named name: String, value: String) async throws {
        _ = try await sendCommand("set \(name) \(value)")
    }
    
    func saveConfiguration() async throws {
        _ = try await sendCommand("save")
    }
    
    func resetConfiguration() async throws {
        _ = try await sendCommand("reset")
    }
    
    func getFirmwareInfo() async throws -> FirmwareInfo {
        let response = try await sendCommand("info")
        
        let lines = response.components(separatedBy: "\n").filter { !$0.isEmpty }
        
        var version = "Unknown"
        var target = "Unknown"
        var bootloader: String? = nil
        
        for line in lines {
            if line.lowercased().contains("escapes") || line.lowercased().contains("v") {
                version = line
            } else if line.lowercased().contains("target:") {
                target = line.replacingOccurrences(of: "Target: ", with: "")
            }
        }
        
        return FirmwareInfo(version: version, target: target, bootloader: bootloader)
    }
    
    // MARK: - Private Methods
    
    private func sendCommand(_ command: String) async throws -> String {
        return try await withCheckedThrowingContinuation { continuation in
            let requestId = UUID().uuidString
            
            requestQueue.sync {
                pendingRequests[requestId] = { result in
                    switch result {
                    case .success(let response):
                        continuation.resume(returning: response)
                    case .failure(let error):
                        continuation.resume(throwing: error)
                    }
                }
            }
            
            let message = command + "\n"
            
            webSocketTask?.send(.string(message)) { [weak self] error in
                if let error = error {
                    self?.requestQueue.sync {
                        self?.pendingRequests.removeValue(forKey: requestId)
                    }
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    
    private func listenForMessages() {
        webSocketTask?.receive { [weak self] result in
            guard let self = self else { return }
            
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    self.handleMessage(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        self.handleMessage(text)
                    }
                @unknown default:
                    break
                }
                
                // Continue listening
                self.listenForMessages()
                
            case .failure(let error):
                self.connectionStateSubject.send(.error(error.localizedDescription))
            }
        }
    }
    
    private func handleMessage(_ message: String) {
        // Simple heuristic: complete the first pending request
        requestQueue.sync {
            if let (requestId, completion) = pendingRequests.first {
                pendingRequests.removeValue(forKey: requestId)
                completion(.success(message))
            }
        }
    }
    
    private func categorizeParameter(_ name: String) -> Parameter.ParameterCategory {
        switch name {
        case "arm", "throt_set":
            return .basic
        case "throt_mode", "throt_rev", "throt_ztc", "throt_cal":
            return .throttle
        case "prot_sens", "prot_stall":
            return .protection
        case "timing", "sine_range", "sine_power", "freq_min":
            return .timing
        case "telem_mode":
            return .telemetry
        default:
            return .advanced
        }
    }
}

// MARK: - WebSocket Client Protocol (for abstraction)

protocol WebSocketClientProtocol {
    func connect() async throws
    func disconnect() async
}

// MARK: - Parameter Metadata Helper

/// Shared helper for parameter descriptions, bounds, and enum values
struct ParameterMetadata {
    static func getDescription(for name: String) -> String? {
        switch name {
        case "arm":
            return "Arms or disarms the ESC. When armed, the ESC will respond to throttle input."
        case "throt_set":
            return "Sets the throttle endpoint value. Controls maximum throttle output."
        case "damp":
            return "Enables damping mode to smooth out motor operation and reduce oscillation."
        case "revdir":
            return "Reverses the motor direction. Useful for reverse-oriented vehicles."
        case "brushed":
            return "Enables brushed motor mode instead of brushless."
        case "throt_mode":
            return "Selects throttle response curve mode (0-7). Different modes provide different acceleration characteristics."
        case "throt_rev":
            return "Controls throttle reverse percentage (100%, 75%, 50%, 25%)."
        case "throt_ztc":
            return "Zero throttle cutoff. Prevents motor from spinning at zero throttle."
        case "throt_cal":
            return "Throttle calibration mode. Use to calibrate throttle endpoints."
        case "input_mode":
            return "Selects input source: RX, iBUS, SBUS, CRSF, EXBUS, or HoTT."
        case "telem_mode":
            return "Selects telemetry protocol: KISS, KISS auto, iBUS, S.Port, CRSF, MSB, or HoTT."
        case "prot_sens":
            return "Sets protection sensitivity. Higher values trigger protection sooner."
        case "bec":
            return "Sets BEC voltage output: 5.5V, 6.5V, 7.4V, 8.4V, or 12V."
        case "timing":
            return "Motor timing advance. Higher values increase top-end power but may reduce efficiency."
        case "sine_range":
            return "Sine wave commutation range. Affects smoothness of motor operation."
        case "sine_power":
            return "Sine wave power level. Controls strength of sine wave commutation."
        case "freq_min":
            return "Minimum commutation frequency. Lower values allow slower motor speeds."
        case "duty_spup":
            return "Duty cycle for startup. Controls initial power delivery when spinning up."
        case "duty_ramp":
            return "Duty cycle ramp rate. Controls how quickly power increases during acceleration."
        case "music":
            return "RTTTL music string for audio feedback."
        case "volume":
            return "Volume level for audio feedback (0-100)."
        default:
            return nil
        }
    }
    
    static func getBounds(for name: String) -> ParameterBounds? {
        switch name {
        case "throt_set":
            return ParameterBounds(min: "0", max: "100")
        case "timing":
            return ParameterBounds(min: "0", max: "127")
        case "sine_range":
            return ParameterBounds(min: "0", max: "127")
        case "sine_power":
            return ParameterBounds(min: "0", max: "127")
        case "freq_min":
            return ParameterBounds(min: "1000", max: "32000")
        case "duty_spup":
            return ParameterBounds(min: "0", max: "100")
        case "duty_ramp":
            return ParameterBounds(min: "0", max: "100")
        case "volume":
            return ParameterBounds(min: "0", max: "100")
        default:
            return nil
        }
    }
    
    static func getEnumValues(for name: String) -> [String] {
        switch name {
        case "arm", "damp", "revdir", "brushed", "throt_ztc", "throt_cal":
            return ["0", "1"]
        case "throt_mode":
            return ["0", "1", "2", "3", "4", "5", "6", "7"]
        case "throt_rev":
            return ["0", "1", "2", "3"] // 100%, 75%, 50%, 25%
        case "input_mode":
            return ["0", "1", "2", "3", "4", "5", "6", "7"] // RX, iBUS, SBUS, CRSF, EXBUS, HoTT
        case "telem_mode":
            return ["0", "1", "2", "3", "4", "5", "6"] // KISS, KISS auto, iBUS, S.Port, CRSF, MSB, HoTT
        case "bec":
            return ["0", "1", "2", "3", "4"] // 5.5V, 6.5V, 7.4V, 8.4V, 12V
        case "duty_lock":
            return ["0", "1", "2", "3"]
        default:
            return []
        }
    }
}

// MARK: - Mock Client for Testing

/// Mock client for testing without hardware
final class MockWiFiLinkerClient: WiFiLinkerClientProtocol {
    private let connectionStateSubject = CurrentValueSubject<ConnectionState, Never>(.disconnected)
    var connectionState: AnyPublisher<ConnectionState, Never> {
        connectionStateSubject.eraseToAnyPublisher()
    }
    
    private var mockParameters: [String: String] = [
        "arm": "0",
        "throt_set": "0",
        "damp": "0",
        "revdir": "0",
        "brushed": "0",
        "throt_mode": "0",
        "input_mode": "0",
        "telem_mode": "0",
        "bec": "0"
    ]
    
    func connect() async throws {
        connectionStateSubject.send(.connecting)
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        connectionStateSubject.send(.connected)
    }
    
    func disconnect() async {
        connectionStateSubject.send(.disconnected)
    }
    
    func getAllParameters() async throws -> [Parameter] {
        return mockParameters.map { name, value in
            Parameter(
                id: name,
                name: name,
                value: value,
                description: ParameterMetadata.getDescription(for: name),
                category: Parameter.ParameterCategory.advanced,
                bounds: ParameterMetadata.getBounds(for: name),
                enumValues: ParameterMetadata.getEnumValues(for: name)
            )
        }
    }
    
    func getParameter(named name: String) async throws -> Parameter {
        guard let value = mockParameters[name] else {
            throw NSError(domain: "ESCTuner", code: -1, userInfo: [NSLocalizedDescriptionKey: "Parameter not found: \(name)"])
        }
        
        return Parameter(
            id: name,
            name: name,
            value: value,
            description: ParameterMetadata.getDescription(for: name),
            category: Parameter.ParameterCategory.advanced,
            bounds: ParameterMetadata.getBounds(for: name),
            enumValues: ParameterMetadata.getEnumValues(for: name)
        )
    }
    
    func setParameter(named name: String, value: String) async throws {
        mockParameters[name] = value
    }
    
    func saveConfiguration() async throws {
        // Simulate save
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
    }
    
    func resetConfiguration() async throws {
        mockParameters = [
            "arm": "0",
            "throt_set": "0"
        ]
    }
    
    func getFirmwareInfo() async throws -> FirmwareInfo {
        return FirmwareInfo(
            version: "ESCape32 v16.1 (Mock)",
            target: "STM32F072",
            bootloader: "v1.10"
        )
    }
}