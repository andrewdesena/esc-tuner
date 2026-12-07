import Foundation
import Combine

// MARK: - UserDefaults-based Local Storage

final class UserDefaultsLocalStorage {
    private let userDefaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    private let profilesKey = "com.esctuner.profiles"
    private let vehiclesKey = "com.esctuner.vehicles"
    private let parameterCatalogKey = "com.esctuner.parameterCatalog"
    private let activeProfileKey = "com.esctuner.activeProfiles"
    
    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }
    
    // MARK: - Profile CRUD
    
    func saveProfile(_ profile: Profile) throws {
        var profiles = try loadAllProfiles()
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
        return profiles.first { $0.id == id }
    }
    
    func loadAllProfiles() throws -> [Profile] {
        guard let data = userDefaults.data(forKey: profilesKey) else { return [] }
        return try decoder.decode([Profile].self, from: data)
    }
    
    func loadProfiles(forVehicle vehicleId: UUID) throws -> [Profile] {
        let profiles = try loadAllProfiles()
        return profiles.filter { $0.vehicleId == vehicleId }
    }
    
    func deleteProfile(id: UUID) throws {
        var profiles = try loadAllProfiles()
        profiles.removeAll { $0.id == id }
        let data = try encoder.encode(profiles)
        userDefaults.set(data, forKey: profilesKey)
    }
    
    // MARK: - Vehicle CRUD
    
    func saveVehicle(_ vehicle: Vehicle) throws {
        var vehicles = try loadAllVehicles()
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
        return vehicles.first { $0.id == id }
    }
    
    func loadAllVehicles() throws -> [Vehicle] {
        guard let data = userDefaults.data(forKey: vehiclesKey) else { return [] }
        return try decoder.decode([Vehicle].self, from: data)
    }
    
    func deleteVehicle(id: UUID) throws {
        var vehicles = try loadAllVehicles()
        vehicles.removeAll { $0.id == id }
        let data = try encoder.encode(vehicles)
        userDefaults.set(data, forKey: vehiclesKey)
        
        // Also remove profiles associated with this vehicle
        var profiles = try loadAllProfiles()
        profiles.removeAll { $0.vehicleId == id }
        let profileData = try encoder.encode(profiles)
        userDefaults.set(profileData, forKey: profilesKey)
    }
    
    // MARK: - Active Profile Tracking
    
    func setActiveProfile(_ profileId: UUID?, for vehicleId: UUID) throws {
        var activeMap = try loadActiveProfileMap()
        if let profileId = profileId {
            activeMap[vehicleId.uuidString] = profileId.uuidString
        } else {
            activeMap.removeValue(forKey: vehicleId.uuidString)
        }
        let data = try encoder.encode(activeMap)
        userDefaults.set(data, forKey: activeProfileKey)
    }
    
    func getActiveProfileId(for vehicleId: UUID) throws -> UUID? {
        let activeMap = try loadActiveProfileMap()
        guard let idString = activeMap[vehicleId.uuidString], let id = UUID(uuidString: idString) else {
            return nil
        }
        return id
    }
    
    private func loadActiveProfileMap() throws -> [String: String] {
        guard let data = userDefaults.data(forKey: activeProfileKey) else { return [:] }
        return (try? decoder.decode([String: String].self, from: data)) ?? [:]
    }
    
    // MARK: - Parameter Catalog
    
    func saveParameterCatalog(_ catalog: [Parameter]) throws {
        let data = try encoder.encode(catalog)
        userDefaults.set(data, forKey: parameterCatalogKey)
    }
    
    func loadParameterCatalog() throws -> [Parameter] {
        guard let data = userDefaults.data(forKey: parameterCatalogKey) else { return [] }
        return try decoder.decode([Parameter].self, from: data)
    }
}

// MARK: - Concrete Repository Implementations

final class ProfileRepository: ProfileRepositoryProtocol {
    private let storage: UserDefaultsLocalStorage
    
    init(storage: UserDefaultsLocalStorage) {
        self.storage = storage
    }
    
    // Vehicle CRUD
    func createVehicle(_ vehicle: Vehicle) async throws {
        try storage.saveVehicle(vehicle)
    }
    
    func getAllVehicles() async throws -> [Vehicle] {
        try storage.loadAllVehicles()
    }
    
    func getVehicle(id: UUID) async throws -> Vehicle? {
        try storage.loadVehicle(id: id)
    }
    
    func updateVehicle(_ vehicle: Vehicle) async throws {
        var updated = vehicle
        updated.updatedAt = Date()
        try storage.saveVehicle(updated)
    }
    
    func deleteVehicle(id: UUID) async throws {
        try storage.deleteVehicle(id: id)
    }
    
    // Profile CRUD
    func createProfile(_ profile: Profile, for vehicleId: UUID) async throws {
        // Verify vehicle exists
        guard let vehicle = try storage.loadVehicle(id: vehicleId) else {
            throw ProfileError.vehicleNotFound(vehicleId)
        }
        
        var profileWithVehicle = profile
        profileWithVehicle.vehicleId = vehicleId
        try storage.saveProfile(profileWithVehicle)
        
        // Attach profile to vehicle
        var updatedVehicle = vehicle
        updatedVehicle.profileIds.append(profile.id)
        updatedVehicle.updatedAt = Date()
        try storage.saveVehicle(updatedVehicle)
    }
    
    func getProfiles(for vehicleId: UUID) async throws -> [Profile] {
        try storage.loadProfiles(forVehicle: vehicleId)
    }
    
    func getProfile(id: UUID) async throws -> Profile? {
        try storage.loadProfile(id: id)
    }
    
    func updateProfile(_ profile: Profile) async throws {
        guard try storage.loadProfile(id: profile.id) != nil else {
            throw ProfileError.profileNotFound(profile.id)
        }
        var updated = profile
        updated.updatedAt = Date()
        try storage.saveProfile(updated)
    }
    
    func deleteProfile(id: UUID) async throws {
        guard let profile = try storage.loadProfile(id: id) else { return }
        try storage.deleteProfile(id: id)
        
        // Remove from vehicle's profile list
        if let vehicleId = profile.vehicleId, var vehicle = try storage.loadVehicle(id: vehicleId) {
            vehicle.profileIds.removeAll { $0 == id }
            vehicle.updatedAt = Date()
            try storage.saveVehicle(vehicle)
        }
    }
    
    // Profile Switching
    func switchProfile(to profileId: UUID, for vehicleId: UUID) async throws {
        guard let profile = try storage.loadProfile(id: profileId) else {
            throw ProfileError.profileNotFound(profileId)
        }
        guard profile.vehicleId == vehicleId else {
            throw ProfileError.profileNotAttachedToVehicle(profileId, vehicleId)
        }
        try storage.setActiveProfile(profileId, for: vehicleId)
    }
    
    func getActiveProfile(for vehicleId: UUID) async throws -> Profile? {
        guard let profileId = try storage.getActiveProfileId(for: vehicleId) else { return nil }
        return try storage.loadProfile(id: profileId)
    }
}

final class VehicleRepository {
    private let storage: UserDefaultsLocalStorage
    
    init(storage: UserDefaultsLocalStorage) {
        self.storage = storage
    }
    
    func createVehicle(name: String, type: VehicleType) throws -> Vehicle {
        let vehicle = Vehicle(name: name, vehicleType: type)
        try storage.saveVehicle(vehicle)
        return vehicle
    }
    
    func loadVehicle(id: UUID) throws -> Vehicle? {
        try storage.loadVehicle(id: id)
    }
    
    func attachProfile(_ profileId: UUID, toVehicle vehicleId: UUID) throws {
        guard var vehicle = try storage.loadVehicle(id: vehicleId) else {
            throw ProfileError.vehicleNotFound(vehicleId)
        }
        
        guard var profile = try storage.loadProfile(id: profileId) else {
            throw ProfileError.profileNotFound(profileId)
        }
        
        vehicle.profileIds.append(profileId)
        vehicle.updatedAt = Date()
        try storage.saveVehicle(vehicle)
        
        profile.vehicleId = vehicleId
        profile.updatedAt = Date()
        try storage.saveProfile(profile)
    }
    
    func detachProfile(_ profileId: UUID, fromVehicle vehicleId: UUID) throws {
        guard var vehicle = try storage.loadVehicle(id: vehicleId) else {
            throw ProfileError.vehicleNotFound(vehicleId)
        }
        
        vehicle.profileIds.removeAll { $0 == profileId }
        vehicle.updatedAt = Date()
        try storage.saveVehicle(vehicle)
        
        if var profile = try storage.loadProfile(id: profileId) {
            profile.vehicleId = nil
            profile.updatedAt = Date()
            try storage.saveProfile(profile)
        }
    }
}

final class ParameterCatalogRepository {
    private let storage: UserDefaultsLocalStorage
    
    init(storage: UserDefaultsLocalStorage) {
        self.storage = storage
    }
    
    func getDefaultCatalog() -> [Parameter] {
        // Convert ESCParameterCatalog to Parameter models
        return ESCParameterCatalog.all.map { escParam in
            var type: Parameter.ParameterType = .numeric
            var minValue: Double? = nil
            var maxValue: Double? = nil
            var allowedValues: [String]? = nil
            
            switch escParam.kind {
            case .boolean:
                type = .boolean
                allowedValues = ["0", "1"]
            case .enumeration(let options):
                type = .enumeration
                allowedValues = Array(0..<options.count).map { String($0) }
            case .integer(let min, let max, _, _):
                type = .numeric
                minValue = Double(min)
                maxValue = Double(max)
            case .decimal(let min, let max, _, _):
                type = .numeric
                minValue = min
                maxValue = max
            case .text(let maxLength):
                type = .numeric // treat text as unconstrained for now
            }
            
            return Parameter(
                id: escParam.id,
                name: escParam.label,
                type: type,
                minValue: minValue,
                maxValue: maxValue,
                allowedValues: allowedValues,
                description: escParam.explanation
            )
        }
    }
    
    func saveCatalog(_ catalog: [Parameter]) throws {
        try storage.saveParameterCatalog(catalog)
    }
    
    func loadCatalog() throws -> [Parameter] {
        try storage.loadParameterCatalog()
    }
    
    func createProfile(name: String, parameters: [String: String]) throws -> Profile {
        let catalog = try loadCatalog()
        
        // Validate parameters against catalog
        for (paramName, value) in parameters {
            guard let catalogParam = catalog.first(where: { $0.id == paramName }) else {
                throw ProfileError.profileNotFound(UUID()) // Parameter not in catalog
            }
            
            // Create a test parameter with the value to validate
            let testParam = Parameter(
                id: catalogParam.id,
                name: catalogParam.name,
                type: catalogParam.type,
                value: value,
                minValue: catalogParam.minValue,
                maxValue: catalogParam.maxValue,
                allowedValues: catalogParam.allowedValues
            )
            
            let result = testParam.validate()
            if !result.isValid {
                // For now, just log and continue - in production you'd throw
                print("Warning: \(paramName) validation failed: \(result.errorMessage ?? "unknown")")
            }
        }
        
        let profile = Profile(name: name, parameters: parameters)
        try storage.saveProfile(profile)
        return profile
    }
    
    func loadProfile(id: UUID) throws -> Profile? {
        try storage.loadProfile(id: id)
    }
    
    func loadProfiles(forVehicle vehicleId: UUID) throws -> [Profile] {
        try storage.loadProfiles(forVehicle: vehicleId)
    }
    
    func mergeProfiles(base: Profile, with other: Profile) throws -> Profile {
        let merged = base.merge(with: other)
        try storage.saveProfile(merged)
        return merged
    }
}

// MARK: - Mock Client for Tests

final class MockWiFiLinkerClient: ESCLinkerClientProtocol {
    private let stateSubject = CurrentValueSubject<ConnectionState, Never>(.disconnected)
    private let telemetrySubject = PassthroughSubject<TelemetrySample, Never>()
    var connectionState: AnyPublisher<ConnectionState, Never> { stateSubject.eraseToAnyPublisher() }
    var telemetry: AnyPublisher<TelemetrySample, Never> { telemetrySubject.eraseToAnyPublisher() }
    
    private var values: [String: String] = Dictionary(uniqueKeysWithValues: ESCParameterCatalog.all.map { ($0.id, "0") })
    
    init() {
        values["arm"] = "0"
        values["throt_mode"] = "1"
        values["throt_set"] = "100"
        values["input_mode"] = "0"
        values["telem_mode"] = "0"
        values["timing"] = "10"
        values["bec"] = "1"
        values["volume"] = "25"
        values["prot_temp"] = "110"
    }
    
    func connect() async throws {
        stateSubject.send(.connecting)
        try await Task.sleep(nanoseconds: 100_000_000)
        stateSubject.send(.connected)
    }
    
    func disconnect() async {
        stateSubject.send(.disconnected)
    }
    
    func showParameters() async throws -> [String: String] {
        return values
    }
    
    func getParameter(named name: String) async throws -> String {
        guard let value = values[name] else {
            throw ESCError.escRejected("unknown parameter '\(name)'")
        }
        return value
    }
    
    func setParameter(named name: String, value: String) async throws -> String {
        guard ESCParameterCatalog.parameter(named: name) != nil else {
            throw ESCError.escRejected("unknown parameter '\(name)'")
        }
        values[name] = value
        return value
    }
    
    func saveConfiguration() async throws {}
    
    func resetConfiguration() async throws {
        values["arm"] = "0"
    }
    
    func setThrottle(rawValue: Int) async throws {
        guard (-2000...2000).contains(rawValue) else {
            throw ESCError.escRejected("throttle out of range")
        }
    }
    
    func playTune(_ rtttl: String, volume: Int?) async throws {}
    
    // Additional methods for tests
    func getAllParameters() async throws -> [Parameter] {
        return ESCParameterCatalog.all.map { escParam in
            Parameter(
                id: escParam.id,
                name: escParam.label,
                type: .numeric,
                value: values[escParam.id] ?? "0",
                description: escParam.explanation
            )
        }
    }
    
    struct FirmwareInfo {
        let version: String
        let target: String
        let bootloader: String
    }
    
    func getFirmwareInfo() async throws -> FirmwareInfo {
        return FirmwareInfo(version: "ESCape32 v16.1 (Mock)", target: "STM32F072", bootloader: "v1.10")
    }
}