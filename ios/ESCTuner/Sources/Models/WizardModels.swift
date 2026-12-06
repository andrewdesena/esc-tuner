import Foundation

// MARK: - Vehicle Types for Wizard

/// Vehicle type selection for guided setup
enum VehicleType: String, CaseIterable, Codable {
    case crawler = "Crawler"
    case basher = "Basher"
    case drift = "Drift"
    
    var description: String {
        switch self {
        case .crawler:
            return "Slow, precise control for rock crawling and technical terrain"
        case .basher:
            return "Balanced power for jumps, bumps, and general off-road use"
        case .drift:
            return "Smooth, predictable throttle for drifting and controlled slides"
        }
    }
    
    var icon: String {
        switch self {
        case .crawler:
            return "mountain.2"
        case .basher:
            return "figure.run"
        case .drift:
            return "car.side"
        }
    }
}

// MARK: - Preset Tunes

/// Preset parameter configurations for different vehicle types
struct PresetTune {
    let vehicleType: VehicleType
    let name: String
    let description: String
    let parameters: [String: String]
    
    /// Crawler preset: slow, precise, low power
    static let crawler = PresetTune(
        vehicleType: .crawler,
        name: "Crawler Preset",
        description: "Slow speed, high torque, smooth throttle response for technical crawling",
        parameters: [
            "throt_mode": "0",           // Standard throttle mode
            "throt_set": "35",           // Low throttle set (35%)
            "throt_rev": "0",            // No reverse override
            "throt_ztc": "1",            // Zero throttle cutoff enabled
            "timing": "15",              // Low timing for torque
            "duty_spup": "8",            // Slow startup
            "duty_ramp": "12",           // Gentle acceleration ramp
            "damp": "1",                 // Damping enabled for smooth control
            "prot_sens": "3",            // Medium protection sensitivity
            "sine_range": "50",          // Medium sine range
            "sine_power": "60"           // Medium sine power
        ]
    )
    
    /// Basher preset: balanced power and response
    static let basher = PresetTune(
        vehicleType: .basher,
        name: "Basher Preset",
        description: "Balanced power and response for jumps, bumps, and general off-road driving",
        parameters: [
            "throt_mode": "2",           // Enhanced throttle mode
            "throt_set": "65",           // Higher throttle set (65%)
            "throt_rev": "1",            // 75% reverse
            "throt_ztc": "0",            // Zero throttle cutoff disabled
            "timing": "25",              // Medium timing for power
            "duty_spup": "15",           // Medium startup
            "duty_ramp": "20",           // Medium acceleration ramp
            "damp": "0",                 // Damping disabled for responsiveness
            "prot_sens": "2",            // Low-medium protection
            "sine_range": "70",          // Higher sine range
            "sine_power": "75"           // Higher sine power
        ]
    )
    
    /// Drift preset: smooth, predictable throttle
    static let drift = PresetTune(
        vehicleType: .drift,
        name: "Drift Preset",
        description: "Smooth throttle response and predictable power for drifting",
        parameters: [
            "throt_mode": "1",           // Smooth throttle mode
            "throt_set": "50",           // Medium throttle set (50%)
            "throt_rev": "0",            // No reverse override
            "throt_ztc": "1",            // Zero throttle cutoff enabled
            "timing": "20",              // Medium-low timing
            "duty_spup": "10",           // Slow-medium startup
            "duty_ramp": "15",           // Smooth acceleration ramp
            "damp": "1",                 // Damping enabled for smooth control
            "prot_sens": "2",            // Low-medium protection
            "sine_range": "60",          // Medium-high sine range
            "sine_power": "65"           // Medium sine power
        ]
    )
    
    /// Get preset for a specific vehicle type
    static func preset(for vehicleType: VehicleType) -> PresetTune {
        switch vehicleType {
        case .crawler:
            return .crawler
        case .basher:
            return .basher
        case .drift:
            return .drift
        }
    }
    
    /// All presets
    static var all: [PresetTune] {
        return [.crawler, .basher, .drift]
    }
}

// MARK: - Wizard State

/// State management for the guided setup wizard
class WizardState: ObservableObject {
    @Published var currentStep: WizardStep = .vehicleType
    @Published var selectedVehicleType: VehicleType?
    @Published var motorKV: Int = 2050
    @Published var selectedPreset: PresetTune?
    @Published var isApplyingPreset = false
    @Published var appliedPreset: PresetTune?
    @Published var error: String?
    
    enum WizardStep: Int, CaseIterable {
        case vehicleType = 0
        case motorSpec = 1
        case preview = 2
        case applying = 3
        case complete = 4
        
        var title: String {
            switch self {
            case .vehicleType:
                return "What type of vehicle are you tuning?"
            case .motorSpec:
                return "What's your motor KV rating?"
            case .preview:
                return "Review Your Preset"
            case .applying:
                return "Applying Preset..."
            case .complete:
                return "Setup Complete!"
            }
        }
        
        var nextStep: WizardStep? {
            switch self {
            case .vehicleType:
                return .motorSpec
            case .motorSpec:
                return .preview
            case .preview:
                return .applying
            case .applying:
                return .complete
            case .complete:
                return nil
            }
        }
        
        var previousStep: WizardStep? {
            switch self {
            case .vehicleType:
                return nil
            case .motorSpec:
                return .vehicleType
            case .preview:
                return .motorSpec
            case .applying:
                return .preview
            case .complete:
                return .applying
            }
        }
    }
    
    func advanceStep() {
        if let next = currentStep.nextStep {
            currentStep = next
        }
    }
    
    func goBack() {
        if let previous = currentStep.previousStep {
            currentStep = previous
        }
    }
    
    func selectVehicleType(_ type: VehicleType) {
        selectedVehicleType = type
        selectedPreset = PresetTune.preset(for: type)
    }
    
    func updateMotorKV(_ kv: Int) {
        motorKV = max(100, min(5000, kv)) // Clamp to reasonable range
    }
    
    func applyPreset(using client: WiFiLinkerClientProtocol) async {
        guard let preset = selectedPreset else {
            error = "No preset selected"
            return
        }
        
        isApplyingPreset = true
        error = nil
        
        do {
            // Apply each parameter
            for (name, value) in preset.parameters {
                try await client.setParameter(named: name, value: value)
            }
            
            // Save configuration
            try await client.saveConfiguration()
            
            appliedPreset = preset
            advanceStep()
        } catch {
            self.error = "Failed to apply preset: \(error.localizedDescription)"
        }
        
        isApplyingPreset = false
    }
    
    func reset() {
        currentStep = .vehicleType
        selectedVehicleType = nil
        motorKV = 2050
        selectedPreset = nil
        isApplyingPreset = false
        appliedPreset = nil
        error = nil
    }
}