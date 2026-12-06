import Foundation

// MARK: - Vehicle Model

struct Vehicle: Codable, Equatable, Identifiable {
    let id: UUID
    var name: String
    var vehicleType: VehicleType
    var make: String
    var model: String
    var profiles: [Profile]
    var createdAt: Date
    
    enum VehicleType: String, Codable, CaseIterable {
        case crawler = "Crawler"
        case basher = "Basher"
        case drift = "Drift"
        case racer = "Racer"
        case other = "Other"
    }
    
    init(
        id: UUID = UUID(),
        name: String,
        vehicleType: VehicleType,
        make: String = "",
        model: String = "",
        profiles: [Profile] = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.vehicleType = vehicleType
        self.make = make
        self.model = model
        self.profiles = profiles
        self.createdAt = createdAt
    }
    
    var displayName: String {
        if make.isEmpty && model.isEmpty {
            return name
        }
        return "\(name) (\(make) \(model))".trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Profile Repository Protocol

protocol ProfileRepositoryProtocol {
    // Vehicle operations
    func getAllVehicles() async throws -> [Vehicle]
    func getVehicle(id: UUID) async throws -> Vehicle?
    func createVehicle(_ vehicle: Vehicle) async throws
    func updateVehicle(_ vehicle: Vehicle) async throws
    func deleteVehicle(id: UUID) async throws
    
    // Profile operations
    func getProfiles(for vehicleId: UUID) async throws -> [Profile]
    func getProfile(id: UUID) async throws -> Profile?
    func createProfile(_ profile: Profile, for vehicleId: UUID) async throws
    func updateProfile(_ profile: Profile) async throws
    func deleteProfile(id: UUID) async throws
    
    // Profile switching
    func switchProfile(to profileId: UUID, for vehicleId: UUID) async throws
    func getActiveProfile(for vehicleId: UUID) async throws -> Profile?
}

// MARK: - In-Memory Repository Implementation

class InMemoryProfileRepository: ProfileRepositoryProtocol {
    private var vehicles: [Vehicle] = []
    private var activeProfiles: [UUID: UUID] = [:] // vehicleId -> profileId
    
    // Vehicle operations
    func getAllVehicles() async throws -> [Vehicle] {
        return vehicles
    }
    
    func getVehicle(id: UUID) async throws -> Vehicle? {
        return vehicles.first { $0.id == id }
    }
    
    func createVehicle(_ vehicle: Vehicle) async throws {
        vehicles.append(vehicle)
    }
    
    func updateVehicle(_ vehicle: Vehicle) async throws {
        guard let index = vehicles.firstIndex(where: { $0.id == vehicle.id }) else {
            throw NSError(domain: "ProfileRepository", code: -1, 
                        userInfo: [NSLocalizedDescriptionKey: "Vehicle not found"])
        }
        vehicles[index] = vehicle
    }
    
    func deleteVehicle(id: UUID) async throws {
        vehicles.removeAll { $0.id == id }
        activeProfiles.removeValue(forKey: id)
    }
    
    // Profile operations
    func getProfiles(for vehicleId: UUID) async throws -> [Profile] {
        guard let vehicle = vehicles.first(where: { $0.id == vehicleId }) else {
            throw NSError(domain: "ProfileRepository", code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Vehicle not found"])
        }
        return vehicle.profiles
    }
    
    func getProfile(id: UUID) async throws -> Profile? {
        for vehicle in vehicles {
            if let profile = vehicle.profiles.first(where: { $0.id == id }) {
                return profile
            }
        }
        return nil
    }
    
    func createProfile(_ profile: Profile, for vehicleId: UUID) async throws {
        guard var vehicle = vehicles.first(where: { $0.id == vehicleId }) else {
            throw NSError(domain: "ProfileRepository", code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Vehicle not found"])
        }
        
        var profileWithVehicle = profile
        profileWithVehicle.vehicleId = vehicleId
        vehicle.profiles.append(profileWithVehicle)
        
        if let index = vehicles.firstIndex(where: { $0.id == vehicleId }) {
            vehicles[index] = vehicle
        }
    }
    
    func updateProfile(_ profile: Profile) async throws {
        guard let vehicleId = profile.vehicleId,
              var vehicle = vehicles.first(where: { $0.id == vehicleId }),
              let profileIndex = vehicle.profiles.firstIndex(where: { $0.id == profile.id }) else {
            throw NSError(domain: "ProfileRepository", code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Profile not found"])
        }
        
        vehicle.profiles[profileIndex] = profile
        if let index = vehicles.firstIndex(where: { $0.id == vehicleId }) {
            vehicles[index] = vehicle
        }
    }
    
    func deleteProfile(id: UUID) async throws {
        for (index, _) in vehicles.enumerated() {
            if let profileIndex = vehicles[index].profiles.firstIndex(where: { $0.id == id }) {
                vehicles[index].profiles.remove(at: profileIndex)
                if activeProfiles[vehicles[index].id] == id {
                    activeProfiles.removeValue(forKey: vehicles[index].id)
                }
                return
            }
        }
        throw NSError(domain: "ProfileRepository", code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "Profile not found"])
    }
    
    // Profile switching
    func switchProfile(to profileId: UUID, for vehicleId: UUID) async throws {
        guard vehicles.contains(where: { $0.id == vehicleId }) else {
            throw NSError(domain: "ProfileRepository", code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Vehicle not found"])
        }
        
        guard let profile = try await getProfile(id: profileId),
              profile.vehicleId == vehicleId else {
            throw NSError(domain: "ProfileRepository", code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Profile not found for this vehicle"])
        }
        
        activeProfiles[vehicleId] = profileId
    }
    
    func getActiveProfile(for vehicleId: UUID) async throws -> Profile? {
        guard let profileId = activeProfiles[vehicleId] else {
            return nil
        }
        return try await getProfile(id: profileId)
    }
}