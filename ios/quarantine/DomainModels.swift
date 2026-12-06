import Foundation

// MARK: - Parameter Domain Model

/// A single configurable ESC parameter with validation bounds
struct Parameter: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    var value: String
    let description: String?
    let category: ParameterCategory
    let minValue: Double?
    let maxValue: Double?
    let allowedValues: [String]?
    let type: ParameterType
    
    enum ParameterCategory: String, Codable, CaseIterable {
        case basic = "Basic"
        case throttle = "Throttle"
        case protection = "Protection"
        case timing = "Timing"
        case telemetry = "Telemetry"
        case advanced = "Advanced"
    }
    
    enum ParameterType: String, Codable {
        case numeric
        case boolean
        case `enum`
        case string
    }
    
    init(
        id: String,
        name: String,
        value: String,
        description: String? = nil,
        category: ParameterCategory = .advanced,
        minValue: Double? = nil,
        maxValue: Double? = nil,
        allowedValues: [String]? = nil,
        type: ParameterType = .string
    ) {
        self.id = id
        self.name = name
        self.value = value
        self.description = description
        self.category = category
        self.minValue = minValue
        self.maxValue = maxValue
        self.allowedValues = allowedValues
        self.type = type
    }
    
    func validate() -> ValidationResult {
        switch type {
        case .numeric:
            guard let numValue = Double(value) else {
                return .invalid("Value must be numeric")
            }
            if let min = minValue, numValue < min {
                return .invalid("Value \(numValue) is below minimum \(min)")
            }
            if let max = maxValue, numValue > max {
                return .invalid("Value \(numValue) exceeds maximum \(max)")
            }
            return .valid
        case .boolean:
            if value != "0" && value != "1" {
                return .invalid("Boolean values must be 0 or 1")
            }
            return .valid
        case .`enum`:
            guard let allowed = allowedValues else {
                return .valid
            }
            if !allowed.contains(value) {
                return .invalid("Value '\(value)' not in allowed values")
            }
            return .valid
        case .string:
            return .valid
        }
    }
    
    /// Clamp numeric value to bounds
    func clamped() -> Parameter {
        guard type == .numeric, let numValue = Double(value) else {
            return self
        }
        
        var clampedValue = numValue
        
        if let min = minValue {
            clampedValue = max(min, clampedValue)
        }
        
        if let max = maxValue {
            clampedValue = min(max, clampedValue)
        }
        
        var copy = self
        copy.value = String(clampedValue)
        return copy
    }
}

enum ValidationResult {
    case valid
    case invalid(String)
    
    var isValid: Bool {
        if case .valid = self { return true }
        return false
    }
    
    var errorMessage: String? {
        if case .invalid(let message) = self {
            return message
        }
        return nil
    }
}

// MARK: - Vehicle Domain Model

/// A physical RC vehicle in the user's garage
struct Vehicle: Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    var vehicleType: VehicleType
    var make: String?
    var model: String?
    var profiles: [UUID] // List of profile IDs attached to this vehicle
    var createdAt: Date
    var updatedAt: Date
    
    enum VehicleType: String, Codable, CaseIterable {
        case crawler = "Crawler"
        case basher = "Basher"
        case drift = "Drift"
        case street = "Street"
        case race = "Race"
        case other = "Other"
    }
    
    init(
        id: UUID = UUID(),
        name: String,
        vehicleType: VehicleType,
        make: String? = nil,
        model: String? = nil,
        profiles: [UUID] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.vehicleType = vehicleType
        self.make = make
        self.model = model
        self.profiles = profiles
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Profile Domain Model

/// A saved tune configuration for a vehicle
struct Profile: Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    var description: String
    var motorSpec: MotorSpec
    var vehicleId: UUID?
    var parameters: [String: String] // Parameter name -> value
    var telemetrySession: TelemetrySession?
    var createdAt: Date
    var updatedAt: Date
    
    struct MotorSpec: Codable, Equatable {
        var kv: Int
        var poleCount: Int
        
        init(kv: Int = 2050, poleCount: Int = 14) {
            self.kv = kv
            self.poleCount = poleCount
        }
    }
    
    init(
        id: UUID = UUID(),
        name: String,
        description: String = "",
        motorSpec: MotorSpec = MotorSpec(),
        vehicleId: UUID? = nil,
        parameters: [String: String] = [:],
        telemetrySession: TelemetrySession? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.motorSpec = motorSpec
        self.vehicleId = vehicleId
        self.parameters = parameters
        self.telemetrySession = telemetrySession
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
    
    /// Validate all parameters in this profile
    func validateParameters(withCatalog catalog: [Parameter]) -> [String: ValidationResult] {
        var results: [String: ValidationResult] = [:]
        
        for (name, value) in parameters {
            guard let param = catalog.first(where: { $0.name == name }) else {
                results[name] = .invalid("Unknown parameter: \(name)")
                continue
            }
            
            var paramCopy = param
            paramCopy.value = value
            results[name] = paramCopy.validate()
        }
        
        return results
    }
    
    /// Merge parameters from another profile (takes values from 'other' if they exist)
    func merge(with other: Profile) -> Profile {
        var merged = self
        for (name, value) in other.parameters {
            merged.parameters[name] = value
        }
        merged.updatedAt = Date()
        return merged
    }
}

// MARK: - Telemetry Domain Model

/// A recorded telemetry session
struct TelemetrySession: Codable, Equatable {
    let id: UUID
    let timestamp: Date
    let duration: TimeInterval
    let rpmSamples: [Double]
    let currentSamples: [Double]
    let voltageSamples: [Double]
    let temperatureSamples: [Double]
    
    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        duration: TimeInterval,
        rpmSamples: [Double] = [],
        currentSamples: [Double] = [],
        voltageSamples: [Double] = [],
        temperatureSamples: [Double] = []
    ) {
        self.id = id
        self.timestamp = timestamp
        self.duration = duration
        self.rpmSamples = rpmSamples
        self.currentSamples = currentSamples
        self.voltageSamples = voltageSamples
        self.temperatureSamples = temperatureSamples
    }
    
    /// Get summary statistics
    func summary() -> TelemetrySummary {
        return TelemetrySummary(
            maxRPM: rpmSamples.max() ?? 0,
            avgCurrent: currentSamples.isEmpty ? 0 : currentSamples.reduce(0, +) / Double(currentSamples.count),
            minVoltage: voltageSamples.min() ?? 0,
            maxTemperature: temperatureSamples.max() ?? 0
        )
    }
}

struct TelemetrySummary: Codable, Equatable {
    let maxRPM: Double
    let avgCurrent: Double
    let minVoltage: Double
    let maxTemperature: Double
}