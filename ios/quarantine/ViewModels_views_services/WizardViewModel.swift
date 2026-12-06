import Foundation
import Combine

// MARK: - Wizard ViewModel

@MainActor
class WizardViewModel: ObservableObject {
    @Published var currentStep: WizardStep = .vehicleType
    @Published var selectedVehicleType: VehicleType?
    @Published var motorKV: Int = 2050
    @Published var selectedPreset: PresetTune?
    @Published var isApplyingPreset = false
    @Published var appliedPreset: PresetTune?
    @Published var errorMessage: String?
    @Published var wizardComplete = false
    
    private let client: WiFiLinkerClientProtocol
    
    enum WizardStep: Int, CaseIterable {
        case vehicleType
        case motorSpec
        case preview
        case applying
        case complete
        
        var title: String {
            switch self {
            case .vehicleType: return "Vehicle Type"
            case .motorSpec: return "Motor Specification"
            case .preview: return "Preview Preset"
            case .applying: return "Applying Preset"
            case .complete: return "Complete"
            }
        }
    }
    
    init(client: WiFiLinkerClientProtocol) {
        self.client = client
    }
    
    // MARK: - Navigation
    
    func selectVehicleType(_ type: VehicleType) {
        selectedVehicleType = type
        selectedPreset = PresetTune.preset(for: type)
        errorMessage = nil
    }
    
    func updateMotorKV(_ kv: Int) {
        motorKV = max(1000, min(5000, kv))
    }
    
    func goToNextStep() {
        guard let nextStep = WizardStep(rawValue: currentStep.rawValue + 1) else { return }
        currentStep = nextStep
    }
    
    func goToPreviousStep() {
        guard let prevStep = WizardStep(rawValue: currentStep.rawValue - 1) else { return }
        currentStep = prevStep
    }
    
    func canProceed() -> Bool {
        switch currentStep {
        case .vehicleType:
            return selectedVehicleType != nil
        case .motorSpec:
            return motorKV >= 1000 && motorKV <= 5000
        case .preview:
            return selectedPreset != nil
        case .applying, .complete:
            return false
        }
    }
    
    // MARK: - Preset Application
    
    func applyPreset() async {
        guard let preset = selectedPreset else {
            errorMessage = "No preset selected"
            return
        }
        
        currentStep = .applying
        isApplyingPreset = true
        errorMessage = nil
        
        do {
            // Apply each parameter from the preset
            for (paramName, value) in preset.parameters {
                try await client.setParameter(named: paramName, value: value)
            }
            
            // Save configuration to ESC flash
            try await client.saveConfiguration()
            
            appliedPreset = preset
            wizardComplete = true
            currentStep = .complete
        } catch {
            errorMessage = "Failed to apply preset: \(error.localizedDescription)"
            currentStep = .preview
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
        errorMessage = nil
        wizardComplete = false
    }
}