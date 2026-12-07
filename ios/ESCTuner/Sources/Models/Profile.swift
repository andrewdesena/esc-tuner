import Foundation

// MARK: - Domain Models for Profile Management

/// A saved configuration of ESC parameters for a specific vehicle.
struct Profile: Equatable, Identifiable, Codable {
    var id: UUID
    var name: String
    var description: String?
    var motorSpec: MotorSpec?
    var vehicleId: UUID?
    var parameters: [String: String] // param name -> wire value
    var createdAt: Date
    var updatedAt: Date
    var telemetrySession: TelemetrySession?
    
    struct MotorSpec: Equatable, Codable {
        let kv: Int
        let poleCount: Int
    }
    
    init(
        id: UUID = UUID(),
        name: String,
        description: String? = nil,
        motorSpec: MotorSpec? = nil,
        vehicleId: UUID? = nil,
        parameters: [String: String] = [:],
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        telemetrySession: TelemetrySession? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.motorSpec = motorSpec
        self.vehicleId = vehicleId
        self.parameters = parameters
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.telemetrySession = telemetrySession
    }
    
    /// Create a copy with a new ID (for duplicating profiles)
    func withNewID() -> Profile {
        var copy = self
        copy.id = UUID()
        copy.createdAt = Date()
        copy.updatedAt = Date()
        return copy
    }
    
    /// Merge two profiles, with the other profile's values taking precedence
    func merge(with other: Profile) -> Profile {
        var merged = self
        merged.parameters = self.parameters.merging(other.parameters) { _, new in new }
        merged.updatedAt = Date()
        return merged
    }
    
    /// Validate parameters against the catalog
    func validateParameters(withCatalog catalog: [Parameter]) -> [String: ValidationResult] {
        var results: [String: ValidationResult] = [:]
        
        for (paramName, value) in parameters {
            guard let catalogParam = catalog.first(where: { $0.id == paramName }) else {
                results[paramName] = ValidationResult(isValid: false, errorMessage: "Unknown parameter: \(paramName)")
                continue
            }
            
            // Validate using catalog metadata
            switch catalogParam.type {
            case .boolean:
                results[paramName] = (value == "0" || value == "1") 
                    ? ValidationResult(isValid: true)
                    : ValidationResult(isValid: false, errorMessage: "Boolean values must be 0 or 1")
            case .numeric:
                guard let numValue = Double(value) else {
                    results[paramName] = ValidationResult(isValid: false, errorMessage: "Value must be numeric")
                    continue
                }
                if let min = catalogParam.minValue, numValue < min {
                    results[paramName] = ValidationResult(isValid: false, errorMessage: "Value \(numValue) is below minimum \(min)")
                } else if let max = catalogParam.maxValue, numValue > max {
                    results[paramName] = ValidationResult(isValid: false, errorMessage: "Value \(numValue) exceeds maximum \(max)")
                } else {
                    results[paramName] = ValidationResult(isValid: true)
                }
            case .enumeration:
                if let allowed = catalogParam.allowedValues, !allowed.contains(value) {
                    results[paramName] = ValidationResult(isValid: false, errorMessage: "Value '\(value)' not in allowed values")
                } else {
                    results[paramName] = ValidationResult(isValid: true)
                }
            }
        }
        
        return results
    }
    
}

/// A physical RC vehicle that profiles can be attached to.
struct Vehicle: Equatable, Identifiable, Codable {
    let id: UUID
    var name: String
    var vehicleType: VehicleType
    var make: String?
    var model: String?
    var profileIds: [UUID] // profiles attached to this vehicle
    var createdAt: Date
    var updatedAt: Date
    
    init(
        id: UUID = UUID(),
        name: String,
        vehicleType: VehicleType,
        make: String? = nil,
        model: String? = nil,
        profileIds: [UUID] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.vehicleType = vehicleType
        self.make = make
        self.model = model
        self.profileIds = profileIds
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

enum VehicleType: String, Codable, CaseIterable {
    case crawler
    case basher
    case drift
    case racer
    case other
}

/// Metadata about an ESC parameter from the catalog.
struct Parameter: Equatable, Identifiable, Codable {
    let id: String
    let name: String
    var value: String?
    let minValue: Double?
    let maxValue: Double?
    let allowedValues: [String]?
    let type: ParameterType
    let description: String?
    
    enum ParameterType: String, Codable {
        case numeric
        case boolean
        case enumeration
    }
    
    init(
        id: String,
        name: String,
        type: ParameterType = .numeric,
        value: String? = nil,
        minValue: Double? = nil,
        maxValue: Double? = nil,
        allowedValues: [String]? = nil,
        description: String? = nil
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.value = value
        self.minValue = minValue
        self.maxValue = maxValue
        self.allowedValues = allowedValues
        self.description = description
    }
    
    /// Validate the current value
    func validate() -> ValidationResult {
        guard let value = value else {
            return ValidationResult(isValid: false, errorMessage: "No value set")
        }
        
        switch type {
        case .boolean:
            return (value == "0" || value == "1")
                ? ValidationResult(isValid: true)
                : ValidationResult(isValid: false, errorMessage: "Boolean values must be 0 or 1")
        case .numeric:
            guard let numValue = Double(value) else {
                return ValidationResult(isValid: false, errorMessage: "Value must be numeric")
            }
            if let min = minValue, numValue < min {
                return ValidationResult(isValid: false, errorMessage: "Value \(numValue) is below minimum \(min)")
            }
            if let max = maxValue, numValue > max {
                return ValidationResult(isValid: false, errorMessage: "Value \(numValue) exceeds maximum \(max)")
            }
            return ValidationResult(isValid: true)
        case .enumeration:
            if let allowed = allowedValues, !allowed.contains(value) {
                return ValidationResult(isValid: false, errorMessage: "Value '\(value)' not in allowed values")
            }
            return ValidationResult(isValid: true)
        }
    }
    
    /// Clamp value to valid range
    func clamped() -> Parameter {
        guard let numValue = Double(value ?? "0") else { return self }
        
        var clampedValue = numValue
        if let min = minValue, numValue < min {
            clampedValue = min
        }
        if let max = maxValue, numValue > max {
            clampedValue = max
        }
        
        var copy = self
        copy.value = String(clampedValue)
        return copy
    }
}

/// Result of parameter validation
struct ValidationResult: Equatable {
    let isValid: Bool
    let errorMessage: String?
    
    init(isValid: Bool, errorMessage: String? = nil) {
        self.isValid = isValid
        self.errorMessage = errorMessage
    }
}

/// Telemetry session data (optional attachment to profiles)
struct TelemetrySession: Equatable, Codable {
    let duration: Double // seconds
    let rpmSamples: [Int]
    let currentSamples: [Double]
    let voltageSamples: [Double]
    let temperatureSamples: [Double]
    
    init(
        duration: Double,
        rpmSamples: [Int] = [],
        currentSamples: [Double] = [],
        voltageSamples: [Double] = [],
        temperatureSamples: [Double] = []
    ) {
        self.duration = duration
        self.rpmSamples = rpmSamples
        self.currentSamples = currentSamples
        self.voltageSamples = voltageSamples
        self.temperatureSamples = temperatureSamples
    }
}