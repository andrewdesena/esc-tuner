import Foundation

// MARK: - Profile Repository Protocol

protocol ProfileRepositoryProtocol {
    // Vehicle CRUD
    func createVehicle(_ vehicle: Vehicle) async throws
    func getAllVehicles() async throws -> [Vehicle]
    func getVehicle(id: UUID) async throws -> Vehicle?
    func updateVehicle(_ vehicle: Vehicle) async throws
    func deleteVehicle(id: UUID) async throws
    
    // Profile CRUD
    func createProfile(_ profile: Profile, for vehicleId: UUID) async throws
    func getProfiles(for vehicleId: UUID) async throws -> [Profile]
    func getProfile(id: UUID) async throws -> Profile?
    func updateProfile(_ profile: Profile) async throws
    func deleteProfile(id: UUID) async throws
    
    // Profile switching
    func switchProfile(to profileId: UUID, for vehicleId: UUID) async throws
    func getActiveProfile(for vehicleId: UUID) async throws -> Profile?
}

// MARK: - In-Memory Profile Repository

final class InMemoryProfileRepository: ProfileRepositoryProtocol {
    private var vehicles: [UUID: Vehicle] = [:]
    private var profiles: [UUID: Profile] = [:]
    private var activeProfileByVehicle: [UUID: UUID] = [:] // vehicleId -> profileId
    
    private let lock = NSLock()
    
    // MARK: Vehicle CRUD
    
    func createVehicle(_ vehicle: Vehicle) async throws {
        lock.lock()
        defer { lock.unlock() }
        vehicles[vehicle.id] = vehicle
    }
    
    func getAllVehicles() async throws -> [Vehicle] {
        lock.lock()
        defer { lock.unlock() }
        return Array(vehicles.values)
    }
    
    func getVehicle(id: UUID) async throws -> Vehicle? {
        lock.lock()
        defer { lock.unlock() }
        return vehicles[id]
    }
    
    func updateVehicle(_ vehicle: Vehicle) async throws {
        lock.lock()
        defer { lock.unlock() }
        var updated = vehicle
        updated.updatedAt = Date()
        vehicles[vehicle.id] = updated
    }
    
    func deleteVehicle(id: UUID) async throws {
        lock.lock()
        defer { lock.unlock() }
        vehicles.removeValue(forKey: id)
        // Clean up active profile reference
        activeProfileByVehicle.removeValue(forKey: id)
        // Remove vehicle reference from profiles
        for key in profiles.keys {
            if profiles[key]?.vehicleId == id {
                profiles[key]?.vehicleId = nil
            }
        }
    }
    
    // MARK: Profile CRUD
    
    func createProfile(_ profile: Profile, for vehicleId: UUID) async throws {
        lock.lock()
        defer { lock.unlock() }
        
        // Verify vehicle exists
        guard vehicles[vehicleId] != nil else {
            throw ProfileError.vehicleNotFound(vehicleId)
        }
        
        var profileWithVehicle = profile
        profileWithVehicle.vehicleId = vehicleId
        profiles[profile.id] = profileWithVehicle
        
        // Attach profile to vehicle
        vehicles[vehicleId]?.profileIds.append(profile.id)
    }
    
    func getProfiles(for vehicleId: UUID) async throws -> [Profile] {
        lock.lock()
        defer { lock.unlock() }
        return profiles.values.filter { $0.vehicleId == vehicleId }
    }
    
    func getProfile(id: UUID) async throws -> Profile? {
        lock.lock()
        defer { lock.unlock() }
        return profiles[id]
    }
    
    func updateProfile(_ profile: Profile) async throws {
        lock.lock()
        defer { lock.unlock() }
        
        guard profiles[profile.id] != nil else {
            throw ProfileError.profileNotFound(profile.id)
        }
        
        var updated = profile
        updated.updatedAt = Date()
        profiles[profile.id] = updated
        
        // Update vehicle's profile list if vehicleId changed
        if let vehicleId = updated.vehicleId, vehicles[vehicleId] != nil {
            let contains = vehicles[vehicleId]?.profileIds.contains(profile.id) ?? false
            if !contains {
                vehicles[vehicleId]?.profileIds.append(profile.id)
            }
        }
    }
    
    func deleteProfile(id: UUID) async throws {
        lock.lock()
        defer { lock.unlock() }
        
        guard let profile = profiles[id] else { return }
        
        // Remove from active profiles
        if let vehicleId = profile.vehicleId, activeProfileByVehicle[vehicleId] == id {
            activeProfileByVehicle.removeValue(forKey: vehicleId)
        }
        
        // Remove profile
        profiles.removeValue(forKey: id)
        
        // Remove from vehicle's profile list
        if let vehicleId = profile.vehicleId, vehicles[vehicleId] != nil {
            vehicles[vehicleId]?.profileIds.removeAll { $0 == id }
        }
    }
    
    // MARK: Profile Switching
    
    func switchProfile(to profileId: UUID, for vehicleId: UUID) async throws {
        lock.lock()
        defer { lock.unlock() }
        
        // Verify profile exists and belongs to vehicle
        guard let profile = profiles[profileId], profile.vehicleId == vehicleId else {
            throw ProfileError.profileNotFound(profileId)
        }
        
        activeProfileByVehicle[vehicleId] = profileId
    }
    
    func getActiveProfile(for vehicleId: UUID) async throws -> Profile? {
        lock.lock()
        defer { lock.unlock() }
        guard let profileId = activeProfileByVehicle[vehicleId] else { return nil }
        return profiles[profileId]
    }
}

// MARK: - Errors

enum ProfileError: Error, LocalizedError {
    case vehicleNotFound(UUID)
    case profileNotFound(UUID)
    case profileNotAttachedToVehicle(UUID, UUID)
    
    var errorDescription: String? {
        switch self {
        case .vehicleNotFound(let id):
            return "Vehicle with ID \(id) not found"
        case .profileNotFound(let id):
            return "Profile with ID \(id) not found"
        case .profileNotAttachedToVehicle(let profileId, let vehicleId):
            return "Profile \(profileId) is not attached to vehicle \(vehicleId)"
        }
    }
}