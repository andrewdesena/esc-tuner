import Foundation

// MARK: - Local Storage Protocol

/// Abstract interface for local storage (offline-first)
protocol LocalStorageProtocol {
    /// Save a profile locally
    func saveProfile(_ profile: Profile) throws
    
    /// Load a profile by ID
    func loadProfile(id: UUID) throws -> Profile?
    
    /// Load all profiles
    func loadAllProfiles() throws -> [Profile]
    
    /// Delete a profile
    func deleteProfile(id: UUID) throws
    
    /// Save a vehicle locally
    func saveVehicle(_ vehicle: Vehicle) throws
    
    /// Load a vehicle by ID
    func loadVehicle(id: UUID) throws -> Vehicle?
    
    /// Load all vehicles in the garage
    func loadAllVehicles() throws -> [Vehicle]
    
    /// Delete a vehicle
    func deleteVehicle(id: UUID) throws
    
    /// Save parameter catalog (metadata with bounds)
    func saveParameterCatalog(_ catalog: [Parameter]) throws
    
    /// Load parameter catalog
    func loadParameterCatalog() throws -> [Parameter]
}

// MARK: - UserDefaults Implementation

/// UserDefaults-based local storage for offline-first operation
final class UserDefaultsLocalStorage: LocalStorageProtocol {
    private let userDefaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    private let profilesKey = "com.esctuner.profiles"
    private let vehiclesKey = "com.esctuner.vehicles"
    private let parameterCatalogKey = "com.esctuner.parameterCatalog"
    
    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        
        // Configure encoder/decoder for dates
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }
    
    // MARK: - Profile Operations
    
    func saveProfile(_ profile: Profile) throws {
        var profiles = try loadAllProfiles()
        
        // Update or insert
        if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[index] = profile
        } else {
            profiles.append(profile)
        }
        
        let data = try encoder.encode(profiles)
        userDefaults.set(data, forKey: profilesKey)
    }
    
    func loadProfile(id: UUID) throws -> Profile? {
        let profiles = try loadAllProfiles()
        return profiles.first(where: { $0.id == id })
    }
    
    func loadAllProfiles() throws -> [Profile] {
        guard let data = userDefaults.data(forKey: profilesKey) else {
            return []
        }
        return try decoder.decode([Profile].self, from: data)
    }
    
    func deleteProfile(id: UUID) throws {
        var profiles = try loadAllProfiles()
        profiles.removeAll(where: { $0.id == id })
        
        let data = try encoder.encode(profiles)
        userDefaults.set(data, forKey: profilesKey)
    }
    
    // MARK: - Vehicle Operations
    
    func saveVehicle(_ vehicle: Vehicle) throws {
        var vehicles = try loadAllVehicles()
        
        // Update or insert
        if let index = vehicles.firstIndex(where: { $0.id == vehicle.id }) {
            vehicles[index] = vehicle
        } else {
            vehicles.append(vehicle)
        }
        
        let data = try encoder.encode(vehicles)
        userDefaults.set(data, forKey: vehiclesKey)
    }
    
    func loadVehicle(id: UUID) throws -> Vehicle? {
        let vehicles = try loadAllVehicles()
        return vehicles.first(where: { $0.id == id })
    }
    
    func loadAllVehicles() throws -> [Vehicle] {
        guard let data = userDefaults.data(forKey: vehiclesKey) else {
            return []
        }
        return try decoder.decode([Vehicle].self, from: data)
    }
    
    func deleteVehicle(id: UUID) throws {
        var vehicles = try loadAllVehicles()
        vehicles.removeAll(where: { $0.id == id })
        
        let data = try encoder.encode(vehicles)
        userDefaults.set(data, forKey: vehiclesKey)
    }
    
    // MARK: - Parameter Catalog Operations
    
    func saveParameterCatalog(_ catalog: [Parameter]) throws {
        let data = try encoder.encode(catalog)
        userDefaults.set(data, forKey: parameterCatalogKey)
    }
    
    func loadParameterCatalog() throws -> [Parameter] {
        guard let data = userDefaults.data(forKey: parameterCatalogKey) else {
            return []
        }
        return try decoder.decode([Parameter].self, from: data)
    }
}

// MARK: - Repository Pattern

/// High-level repository for managing domain objects
final class ProfileRepository {
    private let storage: LocalStorageProtocol
    
    init(storage: LocalStorageProtocol) {
        self.storage = storage
    }
    
    /// Create a new profile
    func createProfile(
        name: String,
        vehicleId: UUID? = nil,
        parameters: [String: String] = [:]
    ) throws -> Profile {
        var profile = Profile(
            name: name,
            vehicleId: vehicleId,
            parameters: parameters
        )
        
        // Load catalog and validate
        let catalog = try storage.loadParameterCatalog()
        if !catalog.isEmpty {
            let validation = profile.validateParameters(withCatalog: catalog)
            let invalidParams = validation.filter { !$0.value.isValid }
            
            if !invalidParams.isEmpty {
                let errors = invalidParams.map { "\($0.key): \($0.value.errorMessage ?? "unknown error")" }
                throw NSError(
                    domain: "ESCTuner.ProfileRepository",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "Invalid parameters: \(errors.joined(separator: ", "))"]
                )
            }
        }
        
        try storage.saveProfile(profile)
        return profile
    }
    
    /// Update an existing profile
    func updateProfile(_ profile: Profile) throws {
        var updated = profile
        updated.updatedAt = Date()
        
        // Validate parameters
        let catalog = try storage.loadParameterCatalog()
        if !catalog.isEmpty {
            let validation = updated.validateParameters(withCatalog: catalog)
            let invalidParams = validation.filter { !$0.value.isValid }
            
            if !invalidParams.isEmpty {
                let errors = invalidParams.map { "\($0.key): \($0.value.errorMessage ?? "unknown error")" }
                throw NSError(
                    domain: "ESCTuner.ProfileRepository",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "Invalid parameters: \(errors.joined(separator: ", "))"]
                )
            }
        }
        
        try storage.saveProfile(updated)
    }
    
    /// Load a profile
    func loadProfile(id: UUID) throws -> Profile? {
        return try storage.loadProfile(id: id)
    }
    
    /// Load all profiles for a vehicle
    func loadProfiles(forVehicle vehicleId: UUID) throws -> [Profile] {
        let allProfiles = try storage.loadAllProfiles()
        return allProfiles.filter { $0.vehicleId == vehicleId }
    }
    
    /// Load all profiles
    func loadAllProfiles() throws -> [Profile] {
        return try storage.loadAllProfiles()
    }
    
    /// Delete a profile
    func deleteProfile(id: UUID) throws {
        try storage.deleteProfile(id: id)
    }
    
    /// Merge two profiles
    func mergeProfiles(base: Profile, with other: Profile) throws -> Profile {
        let merged = base.merge(with: other)
        try storage.saveProfile(merged)
        return merged
    }
}

/// Vehicle repository
final class VehicleRepository {
    private let storage: LocalStorageProtocol
    
    init(storage: LocalStorageProtocol) {
        self.storage = storage
    }
    
    func createVehicle(name: String, type: Vehicle.VehicleType) throws -> Vehicle {
        let vehicle = Vehicle(name: name, vehicleType: type)
        try storage.saveVehicle(vehicle)
        return vehicle
    }
    
    func loadAllVehicles() throws -> [Vehicle] {
        return try storage.loadAllVehicles()
    }
    
    func loadVehicle(id: UUID) throws -> Vehicle? {
        return try storage.loadVehicle(id: id)
    }
    
    func deleteVehicle(id: UUID) throws {
        // Also detach all profiles from this vehicle
        let profiles = try storage.loadAllProfiles()
        for var profile in profiles where profile.vehicleId == id {
            profile.vehicleId = nil
            try storage.saveProfile(profile)
        }
        
        try storage.deleteVehicle(id: id)
    }
    
    func attachProfile(_ profileId: UUID, toVehicle vehicleId: UUID) throws {
        guard var vehicle = try storage.loadVehicle(id: vehicleId) else {
            throw NSError(domain: "ESCTuner.VehicleRepository", code: -1, userInfo: [NSLocalizedDescriptionKey: "Vehicle not found"])
        }
        
        if !vehicle.profiles.contains(profileId) {
            vehicle.profiles.append(profileId)
            vehicle.updatedAt = Date()
            try storage.saveVehicle(vehicle)
        }
        
        // Update profile's vehicleId
        if var profile = try storage.loadProfile(id: profileId) {
            profile.vehicleId = vehicleId
            profile.updatedAt = Date()
            try storage.saveProfile(profile)
        }
    }
    
    func detachProfile(_ profileId: UUID, fromVehicle vehicleId: UUID) throws {
        guard var vehicle = try storage.loadVehicle(id: vehicleId) else {
            throw NSError(domain: "ESCTuner.VehicleRepository", code: -1, userInfo: [NSLocalizedDescriptionKey: "Vehicle not found"])
        }
        
        vehicle.profiles.removeAll(where: { $0 == profileId })
        vehicle.updatedAt = Date()
        try storage.saveVehicle(vehicle)
        
        // Update profile's vehicleId
        if var profile = try storage.loadProfile(id: profileId) {
            profile.vehicleId = nil
            profile.updatedAt = Date()
            try storage.saveProfile(profile)
        }
    }
}

/// Parameter catalog repository
final class ParameterCatalogRepository {
    private let storage: LocalStorageProtocol
    
    init(storage: LocalStorageProtocol) {
        self.storage = storage
    }
    
    func saveCatalog(_ catalog: [Parameter]) throws {
        try storage.saveParameterCatalog(catalog)
    }
    
    func loadCatalog() throws -> [Parameter] {
        return try storage.loadParameterCatalog()
    }
    
    /// Get default parameter catalog with common ESC parameters
    func getDefaultCatalog() -> [Parameter] {
        return [
            Parameter(
                id: "arm",
                name: "arm",
                value: "0",
                description: "Arm the ESC (enable motor)",
                category: .basic,
                allowedValues: ["0", "1"],
                type: .boolean
            ),
            Parameter(
                id: "throt_set",
                name: "throt_set",
                value: "0",
                description: "Throttle endpoint calibration",
                category: .basic,
                minValue: -100,
                maxValue: 100,
                type: .numeric
            ),
            Parameter(
                id: "damp",
                name: "damp",
                value: "0",
                description: "Drag brake strength",
                category: .throttle,
                minValue: 0,
                maxValue: 127,
                type: .numeric
            ),
            Parameter(
                id: "timing",
                name: "timing",
                value: "15",
                description: "Motor timing advance (degrees)",
                category: .timing,
                minValue: 0,
                maxValue: 30,
                type: .numeric
            ),
            Parameter(
                id: "throt_mode",
                name: "throt_mode",
                value: "0",
                description: "Throttle curve mode",
                category: .throttle,
                allowedValues: ["0", "1", "2", "3"],
                type: .enum
            ),
            Parameter(
                id: "prot_sens",
                name: "prot_sens",
                value: "0",
                description: "Protection sensitivity",
                category: .protection,
                minValue: 0,
                maxValue: 10,
                type: .numeric
            )
        ]
    }
}