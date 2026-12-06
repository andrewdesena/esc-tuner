import SwiftUI
import Combine

// MARK: - Profile Management State

@MainActor
class ProfileManagementState: ObservableObject {
    @Published var vehicles: [Vehicle] = []
    @Published var selectedVehicle: Vehicle?
    @Published var profiles: [Profile] = []
    @Published var activeProfile: Profile?
    @Published var isLoading = false
    @Published var error: String?
    
    private let repository: ProfileRepositoryProtocol
    private let client: WiFiLinkerClientProtocol
    private var cancellables = Set<AnyCancellable>()
    
    init(repository: ProfileRepositoryProtocol = InMemoryProfileRepository(),
         client: WiFiLinkerClientProtocol) {
        self.repository = repository
        self.client = client
        
        // Observe connection state to update UI
        client.connectionState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                if case .connected = state {
                    Task {
                        await self?.loadVehicles()
                    }
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Vehicle Operations
    
    func loadVehicles() async {
        isLoading = true
        error = nil
        
        do {
            vehicles = try await repository.getAllVehicles()
        } catch {
            self.error = "Failed to load vehicles: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func createVehicle(name: String, type: Vehicle.VehicleType, make: String = "", model: String = "") async {
        isLoading = true
        error = nil
        
        do {
            let vehicle = Vehicle(name: name, vehicleType: type, make: make, model: model)
            try await repository.createVehicle(vehicle)
            await loadVehicles()
        } catch {
            self.error = "Failed to create vehicle: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func deleteVehicle(_ vehicle: Vehicle) async {
        isLoading = true
        error = nil
        
        do {
            try await repository.deleteVehicle(id: vehicle.id)
            if selectedVehicle?.id == vehicle.id {
                selectedVehicle = nil
                profiles = []
                activeProfile = nil
            }
            await loadVehicles()
        } catch {
            self.error = "Failed to delete vehicle: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func selectVehicle(_ vehicle: Vehicle) async {
        selectedVehicle = vehicle
        isLoading = true
        error = nil
        
        do {
            profiles = try await repository.getProfiles(for: vehicle.id)
            activeProfile = try await repository.getActiveProfile(for: vehicle.id)
        } catch {
            self.error = "Failed to load profiles: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    // MARK: - Profile Operations
    
    func createProfile(name: String, description: String, motorSpec: Profile.MotorSpec, parameters: [String: String] = [:]) async {
        guard let vehicle = selectedVehicle else { return }
        
        isLoading = true
        error = nil
        
        do {
            let profile = Profile(
                name: name,
                description: description,
                motorSpec: motorSpec,
                parameters: parameters
            )
            try await repository.createProfile(profile, for: vehicle.id)
            await selectVehicle(vehicle)
        } catch {
            self.error = "Failed to create profile: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func updateProfile(_ profile: Profile) async {
        guard let vehicle = selectedVehicle else { return }
        
        isLoading = true
        error = nil
        
        do {
            var updatedProfile = profile
            updatedProfile.updatedAt = Date()
            try await repository.updateProfile(updatedProfile)
            await selectVehicle(vehicle)
        } catch {
            self.error = "Failed to update profile: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func deleteProfile(_ profile: Profile) async {
        guard let vehicle = selectedVehicle else { return }
        
        isLoading = true
        error = nil
        
        do {
            try await repository.deleteProfile(id: profile.id)
            if activeProfile?.id == profile.id {
                activeProfile = nil
            }
            await selectVehicle(vehicle)
        } catch {
            self.error = "Failed to delete profile: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    func switchProfile(to profile: Profile) async {
        guard let vehicle = selectedVehicle else { return }
        
        isLoading = true
        error = nil
        
        do {
            // Update repository
            try await repository.switchProfile(to: profile.id, for: vehicle.id)
            activeProfile = profile
            
            // Apply profile parameters to ESC via WebSocket
            if case .connected = client.connectionState.value {
                for (paramName, paramValue) in profile.parameters {
                    try await client.setParameter(named: paramName, value: paramValue)
                }
                
                // Save configuration to ESC
                try await client.saveConfiguration()
            }
        } catch {
            self.error = "Failed to switch profile: \(error.localizedDescription)"
        }
        
        isLoading = false
    }
    
    // MARK: - Parameter Capture
    
    func captureCurrentParameters() async -> [String: String] {
        var parameters: [String: String] = [:]
        
        do {
            let allParams = try await client.getAllParameters()
            for param in allParams {
                parameters[param.name] = param.value
            }
        } catch {
            print("Failed to capture parameters: \(error)")
        }
        
        return parameters
    }
}

// MARK: - Profile Management View

struct ProfileManagementView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var profileState: ProfileManagementState
    
    @State private var showingCreateVehicleSheet = false
    @State private var showingCreateProfileSheet = false
    @State private var vehicleName = ""
    @State private var vehicleType: Vehicle.VehicleType = .crawler
    @State private var vehicleMake = ""
    @State private var vehicleModel = ""
    @State private var profileName = ""
    @State private var profileDescription = ""
    @State private var profileKV = 2050
    @State private var profilePoleCount = 14
    
    init(client: WiFiLinkerClientProtocol) {
        _profileState = StateObject(wrappedValue: ProfileManagementState(client: client))
    }
    
    var body: some View {
        NavigationView {
            Group {
                if profileState.isLoading {
                    ProgressView("Loading...")
                } else if let error = profileState.error {
                    ErrorView(message: error, onRetry: {
                        Task {
                            await profileState.loadVehicles()
                        }
                    })
                } else if profileState.selectedVehicle == nil {
                    VehicleListView(
                        vehicles: profileState.vehicles,
                        onSelectVehicle: { vehicle in
                            Task {
                                await profileState.selectVehicle(vehicle)
                            }
                        },
                        onCreateVehicle: {
                            showingCreateVehicleSheet = true
                        }
                    )
                } else {
                    ProfileListView(
                        vehicle: profileState.selectedVehicle!,
                        profiles: profileState.profiles,
                        activeProfile: profileState.activeProfile,
                        onSelectProfile: { profile in
                            Task {
                                await profileState.switchProfile(to: profile)
                            }
                        },
                        onBack: {
                            profileState.selectedVehicle = nil
                            profileState.profiles = []
                            profileState.activeProfile = nil
                        },
                        onCreateProfile: {
                            showingCreateProfileSheet = true
                        },
                        onDeleteProfile: { profile in
                            Task {
                                await profileState.deleteProfile(profile)
                            }
                        }
                    )
                }
            }
            .navigationTitle(profileState.selectedVehicle == nil ? "My Garage" : profileState.selectedVehicle!.name)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if profileState.selectedVehicle == nil {
                        Button {
                            showingCreateVehicleSheet = true
                        } label: {
                            Image(systemName: "plus")
                        }
                    } else {
                        Button {
                            profileState.selectedVehicle = nil
                            profileState.profiles = []
                            profileState.activeProfile = nil
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                    }
                }
            }
            .sheet(isPresented: $showingCreateVehicleSheet) {
                CreateVehicleSheet(
                    vehicleName: $vehicleName,
                    vehicleType: $vehicleType,
                    vehicleMake: $vehicleMake,
                    vehicleModel: $vehicleModel,
                    onCreate: {
                        Task {
                            await profileState.createVehicle(
                                name: vehicleName,
                                type: vehicleType,
                                make: vehicleMake,
                                model: vehicleModel
                            )
                            showingCreateVehicleSheet = false
                            vehicleName = ""
                            vehicleMake = ""
                            vehicleModel = ""
                        }
                    },
                    onCancel: {
                        showingCreateVehicleSheet = false
                    }
                )
            }
            .sheet(isPresented: $showingCreateProfileSheet) {
                CreateProfileSheet(
                    profileName: $profileName,
                    profileDescription: $profileDescription,
                    profileKV: $profileKV,
                    profilePoleCount: $profilePoleCount,
                    onCreate: {
                        Task {
                            let params = await profileState.captureCurrentParameters()
                            await profileState.createProfile(
                                name: profileName,
                                description: profileDescription,
                                motorSpec: Profile.MotorSpec(kv: profileKV, poleCount: profilePoleCount),
                                parameters: params
                            )
                            showingCreateProfileSheet = false
                            profileName = ""
                            profileDescription = ""
                            profileKV = 2050
                            profilePoleCount = 14
                        }
                    },
                    onCancel: {
                        showingCreateProfileSheet = false
                    }
                )
            }
        }
        .task {
            await profileState.loadVehicles()
        }
    }
}

// MARK: - Vehicle List View

struct VehicleListView: View {
    let vehicles: [Vehicle]
    let onSelectVehicle: (Vehicle) -> Void
    let onCreateVehicle: () -> Void
    
    var body: some View {
        List {
            if vehicles.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "car.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.secondary)
                    
                    Text("No Vehicles")
                        .font(.title2)
                    
                    Text("Create your first vehicle to start managing profiles")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding(.horizontal)
                    
                    Button("Create Vehicle", action: onCreateVehicle)
                        .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            } else {
                ForEach(vehicles) { vehicle in
                    VehicleRow(vehicle: vehicle)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onSelectVehicle(vehicle)
                        }
                }
            }
        }
    }
}

struct VehicleRow: View {
    let vehicle: Vehicle
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(vehicle.name)
                    .font(.headline)
                
                Text(vehicle.vehicleType.rawValue)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if !vehicle.make.isEmpty || !vehicle.model.isEmpty {
                    Text("\(vehicle.make) \(vehicle.model)".trimmingCharacters(in: .whitespaces))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Profile List View

struct ProfileListView: View {
    let vehicle: Vehicle
    let profiles: [Profile]
    let activeProfile: Profile?
    let onSelectProfile: (Profile) -> Void
    let onBack: () -> Void
    let onCreateProfile: () -> Void
    let onDeleteProfile: (Profile) -> Void
    
    var body: some View {
        List {
            if profiles.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 60))
                        .foregroundColor(.secondary)
                    
                    Text("No Profiles")
                        .font(.title2)
                    
                    Text("Create a profile to save your current tune")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding(.horizontal)
                    
                    Button("Create Profile", action: onCreateProfile)
                        .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            } else {
                Section(header: Text("Profiles")) {
                    ForEach(profiles) { profile in
                        ProfileRow(
                            profile: profile,
                            isActive: profile.id == activeProfile?.id,
                            onSelect: { onSelectProfile(profile) },
                            onDelete: { onDeleteProfile(profile) }
                        )
                    }
                }
            }
        }
    }
}

struct ProfileRow: View {
    let profile: Profile
    let isActive: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(profile.name)
                        .font(.headline)
                    
                    if isActive {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                    }
                }
                
                if !profile.description.isEmpty {
                    Text(profile.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Text("KV: \(profile.motorSpec.kv), Poles: \(profile.motorSpec.poleCount)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button(action: onSelect) {
                Image(systemName: "arrow.right.circle")
            }
            .buttonStyle(.borderless)
            
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .foregroundColor(.red)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Create Vehicle Sheet

struct CreateVehicleSheet: View {
    @Binding var vehicleName: String
    @Binding var vehicleType: Vehicle.VehicleType
    @Binding var vehicleMake: String
    @Binding var vehicleModel: String
    let onCreate: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Vehicle Information")) {
                    TextField("Name", text: $vehicleName)
                    
                    Picker("Type", selection: $vehicleType) {
                        ForEach(Vehicle.VehicleType.allCases, id: \.self) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    
                    TextField("Make (optional)", text: $vehicleMake)
                    TextField("Model (optional)", text: $vehicleModel)
                }
            }
            .navigationTitle("New Vehicle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel", action: onCancel)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Create", action: onCreate)
                        .disabled(vehicleName.isEmpty)
                }
            }
        }
    }
}

// MARK: - Create Profile Sheet

struct CreateProfileSheet: View {
    @Binding var profileName: String
    @Binding var profileDescription: String
    @Binding var profileKV: Int
    @Binding var profilePoleCount: Int
    let onCreate: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Profile Information")) {
                    TextField("Name", text: $profileName)
                    
                    TextField("Description (optional)", text: $profileDescription)
                }
                
                Section(header: Text("Motor Specification")) {
                    Stepper("KV: \(profileKV)", value: $profileKV, in: 100...10000, step: 100)
                    Stepper("Pole Count: \(profilePoleCount)", value: $profilePoleCount, in: 2...30, step: 2)
                }
            }
            .navigationTitle("New Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel", action: onCancel)
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Create", action: onCreate)
                        .disabled(profileName.isEmpty)
                }
            }
        }
    }
}

// MARK: - Error View

struct ErrorView: View {
    let message: String
    let onRetry: () -> Void
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 60))
                .foregroundColor(.red)
            
            Text("Error")
                .font(.title2)
            
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            
            Button("Retry", action: onRetry)
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

#Preview {
    ProfileManagementView(client: MockWiFiLinkerClient())
}