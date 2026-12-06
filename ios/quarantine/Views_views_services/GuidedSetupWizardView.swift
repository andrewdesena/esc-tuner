import SwiftUI

// MARK: - Guided Setup Wizard View

struct GuidedSetupWizardView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var viewModel: WizardViewModel
    @Environment(\.dismiss) private var dismiss
    
    init(client: WiFiLinkerClientProtocol? = nil) {
        _viewModel = StateObject(wrappedValue: WizardViewModel(client: client ?? MockWiFiLinkerClient()))
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Progress indicator
                WizardProgressBar(currentStep: viewModel.currentStep.rawValue, totalSteps: 5)
                    .padding()
                
                // Step content
                Group {
                    switch viewModel.currentStep {
                    case .vehicleType:
                        VehicleTypeStepView(viewModel: viewModel)
                    case .motorSpec:
                        MotorSpecStepView(viewModel: viewModel)
                    case .preview:
                        PreviewStepView(viewModel: viewModel)
                    case .applying:
                        ApplyingStepView(viewModel: viewModel)
                    case .complete:
                        CompleteStepView(viewModel: viewModel, onDone: {
                            dismiss()
                        })
                    }
                }
                .animation(.easeInOut, value: viewModel.currentStep)
                
                // Navigation buttons
                if viewModel.currentStep != .applying && viewModel.currentStep != .complete {
                    WizardNavigationButtons(viewModel: viewModel)
                }
            }
            .navigationTitle("Guided Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Progress Bar

struct WizardProgressBar: View {
    let currentStep: Int
    let totalSteps: Int
    
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<totalSteps, id: \.self) { step in
                Circle()
                    .fill(step <= currentStep ? Color.blue : Color.gray.opacity(0.3))
                    .frame(width: 10, height: 10)
            }
        }
    }
}

// MARK: - Step 1: Vehicle Type Selection

struct VehicleTypeStepView: View {
    @ObservedObject var viewModel: WizardViewModel
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Choose your vehicle type to get started with a preset tune.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            ForEach(VehicleType.allCases, id: \.self) { type in
                VehicleTypeCard(
                    type: type,
                    isSelected: viewModel.selectedVehicleType == type
                ) {
                    viewModel.selectVehicleType(type)
                }
            }
            
            Spacer()
        }
        .padding()
    }
}

struct VehicleTypeCard: View {
    let type: VehicleType
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack {
                Image(systemName: type.icon)
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : .blue)
                    .frame(width: 40)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(type.rawValue)
                        .font(.headline)
                        .foregroundColor(isSelected ? .white : .primary)
                    
                    Text(type.description)
                        .font(.caption)
                        .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.white)
                }
            }
            .padding()
            .background(isSelected ? Color.blue : Color(.systemGray6))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Step 2: Motor KV Specification

struct MotorSpecStepView: View {
    @ObservedObject var viewModel: WizardViewModel
    @State private var kvInput: String = "2050"
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Enter your motor's KV rating. This helps us optimize the preset for your motor.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            VStack(spacing: 12) {
                Text("Motor KV")
                    .font(.headline)
                
                TextField("KV Rating", text: $kvInput)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 150)
                    .multilineTextAlignment(.center)
                    .onChange(of: kvInput) { newValue in
                        if let kv = Int(newValue) {
                            viewModel.updateMotorKV(kv)
                        }
                    }
                
                Text("Common values: 1750, 2050, 2400, 3000, 3600")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
            
            if let vehicleType = viewModel.selectedVehicleType {
                VStack(spacing: 8) {
                    Text("Selected Vehicle:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text(vehicleType.rawValue)
                        .font(.title3)
                        .fontWeight(.semibold)
                }
            }
            
            Spacer()
        }
        .padding()
        .onAppear {
            kvInput = "\(viewModel.motorKV)"
        }
    }
}

// MARK: - Step 3: Preview Preset

struct PreviewStepView: View {
    @ObservedObject var viewModel: WizardViewModel
    
    var body: some View {
        VStack(spacing: 20) {
            if let preset = viewModel.selectedPreset {
                VStack(spacing: 16) {
                    Text(preset.name)
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text(preset.description)
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    Divider()
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Parameters to be applied:")
                            .font(.headline)
                        
                        ForEach(Array(preset.parameters.keys.sorted()), id: \.self) { paramName in
                            HStack {
                                Text(paramName)
                                    .font(.system(.body, design: .monospaced))
                                    .foregroundColor(.blue)
                                
                                Spacer()
                                
                                Text(preset.parameters[paramName] ?? "")
                                    .font(.system(.body, design: .monospaced))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    
                    Divider()
                    
                    Text("Motor KV: \(viewModel.motorKV)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
            }
            
            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
                    .padding()
            }
            
            Spacer()
        }
        .padding()
    }
}

// MARK: - Step 4: Applying Preset

struct ApplyingStepView: View {
    @ObservedObject var viewModel: WizardViewModel
    
    var body: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
            
            Text("Applying preset to ESC...")
                .font(.title3)
            
            Text("This will update all parameters and save to ESC memory.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
                    .padding()
            }
            
            Spacer()
        }
        .padding()
    }
}

// MARK: - Step 5: Complete

struct CompleteStepView: View {
    @ObservedObject var viewModel: WizardViewModel
    let onDone: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundColor(.green)
            
            Text("Preset Applied Successfully!")
                .font(.title2)
                .fontWeight(.bold)
            
            if let preset = viewModel.appliedPreset {
                Text("\(preset.name) has been applied to your ESC.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            Text("You can now fine-tune individual parameters or drive and test your tune.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button("Done") {
                onDone()
            }
            .buttonStyle(.borderedProminent)
            .padding(.top)
            
            Spacer()
        }
        .padding()
    }
}

// MARK: - Navigation Buttons

struct WizardNavigationButtons: View {
    @ObservedObject var viewModel: WizardViewModel
    
    var body: some View {
        HStack {
            if viewModel.currentStep != .vehicleType {
                Button("Back") {
                    viewModel.goToPreviousStep()
                }
                .buttonStyle(.bordered)
            }
            
            Spacer()
            
            Button(action: {
                handleNext()
            }) {
                Text(nextButtonText)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!viewModel.canProceed())
        }
        .padding()
    }
    
    private var nextButtonText: String {
        switch viewModel.currentStep {
        case .vehicleType:
            return viewModel.selectedVehicleType == nil ? "Select a vehicle type" : "Next"
        case .motorSpec:
            return "Next"
        case .preview:
            return "Apply Preset"
        default:
            return "Next"
        }
    }
    
    private func handleNext() {
        switch viewModel.currentStep {
        case .preview:
            Task {
                await viewModel.applyPreset()
            }
        default:
            viewModel.goToNextStep()
        }
    }
}

#Preview {
    GuidedSetupWizardView()
        .environmentObject(AppState())
}