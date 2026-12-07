import Foundation
import Combine
import SwiftUI

// MARK: - Profile Management State (UI coordination layer)

@MainActor
final class ProfileManagementState: ObservableObject {
    @Published var vehicles: [Vehicle] = []
    @Published var selectedVehicle: Vehicle?
    @Published var profiles: [Profile] = []
    @Published var activeProfile: Profile?
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let repository: ProfileRepositoryProtocol
    private let client: ESCLinkerClientProtocol
    private let exportImportService: ProfileExportImportService
    private var cancellables = Set<AnyCancellable>()
    
    init(
        repository: ProfileRepositoryProtocol,
        client: ESCLinkerClientProtocol,
        exportImportService: ProfileExportImportService = .shared
    ) {
        self.repository = repository
        self.client = client
        self.exportImportService = exportImportService
    }
    
    // MARK: - Vehicle Management
    
    func loadVehicles() async {
        isLoading = true
        do {
            vehicles = try await repository.getAllVehicles()
        } catch {
            errorMessage = "Failed to load vehicles: \(error.localizedDescription)"
        }
        isLoading = false
    }
    
    func createVehicle(name: String, type: VehicleType, make: String? = nil, model: String? = nil) async {
        let vehicle = Vehicle(name: name, vehicleType: type, make: make, model: model)
        do {
            try await repository.createVehicle(vehicle)
            await loadVehicles()
        } catch {
            errorMessage = "Failed to create vehicle: \(error.localizedDescription)"
        }
    }
    
    func selectVehicle(_ vehicle: Vehicle) async {
        selectedVehicle = vehicle
        do {
            profiles = try await repository.getProfiles(for: vehicle.id)
            activeProfile = try await repository.getActiveProfile(for: vehicle.id)
        } catch {
            errorMessage = "Failed to load profiles: \(error.localizedDescription)"
        }
    }
    
    // MARK: - Profile Management
    
    func createProfile(
        name: String,
        description: String? = nil,
        motorSpec: Profile.MotorSpec? = nil,
        parameters: [String: String] = [:]
    ) async {
        guard let vehicle = selectedVehicle else {
            errorMessage = "No vehicle selected"
            return
        }
        
        let profile = Profile(
            name: name,
            description: description,
            motorSpec: motorSpec,
            parameters: parameters
        )
        
        do {
            try await repository.createProfile(profile, for: vehicle.id)
            profiles = try await repository.getProfiles(for: vehicle.id)
        } catch {
            errorMessage = "Failed to create profile: \(error.localizedDescription)"
        }
    }
    
    func switchProfile(to profile: Profile) async {
        guard let vehicle = selectedVehicle else {
            errorMessage = "No vehicle selected"
            return
        }
        
        do {
            try await repository.switchProfile(to: profile.id, for: vehicle.id)
            activeProfile = profile
            
            // Apply all parameters from the profile to the ESC
            for (paramName, value) in profile.parameters {
                do {
                    _ = try await client.setParameter(named: paramName, value: value)
                } catch {
                    errorMessage = "Failed to apply \(paramName): \(error.localizedDescription)"
                    // Continue with other parameters even if one fails
                }
            }
        } catch {
            errorMessage = "Failed to switch profile: \(error.localizedDescription)"
        }
    }
    
    // MARK: - Parameter Capture
    
    /// Capture current parameters from the ESC and return as a dictionary
    func captureCurrentParameters() async -> [String: String] {
        do {
            return try await client.showParameters()
        } catch {
            errorMessage = "Failed to capture parameters: \(error.localizedDescription)"
            return [:]
        }
    }
    
    // MARK: - Export/Import
    
    func exportProfile(_ profile: Profile) throws -> Data {
        return try exportImportService.exportProfile(profile)
    }
    
    func importProfile(from data: Data) throws -> Profile {
        return try exportImportService.importProfile(from: data)
    }
    
    // MARK: - Error Handling
    
    func clearError() {
        errorMessage = nil
    }
}