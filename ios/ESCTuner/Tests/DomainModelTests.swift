import Foundation
import XCTest
@testable import ESCTuner

// MARK: - Parameter Validation Tests

final class ParameterValidationTests: XCTestCase {
    
    func testNumericParameterValidation() {
        // Test valid numeric value
        let validParam = Parameter(
            id: "test",
            name: "test_numeric",
            value: "50",
            minValue: 0,
            maxValue: 100,
            type: .numeric
        )
        XCTAssertTrue(validParam.validate().isValid)
        
        // Test value below minimum
        let belowMin = Parameter(
            id: "test",
            name: "test_numeric",
            value: "-10",
            minValue: 0,
            maxValue: 100,
            type: .numeric
        )
        XCTAssertFalse(belowMin.validate().isValid)
        XCTAssertEqual(belowMin.validate().errorMessage, "Value -10.0 is below minimum 0.0")
        
        // Test value above maximum
        let aboveMax = Parameter(
            id: "test",
            name: "test_numeric",
            value: "150",
            minValue: 0,
            maxValue: 100,
            type: .numeric
        )
        XCTAssertFalse(aboveMax.validate().isValid)
        XCTAssertTrue(aboveMax.validate().errorMessage?.contains("exceeds maximum") == true)
        
        // Test non-numeric value
        let nonNumeric = Parameter(
            id: "test",
            name: "test_numeric",
            value: "abc",
            minValue: 0,
            maxValue: 100,
            type: .numeric
        )
        XCTAssertFalse(nonNumeric.validate().isValid)
        XCTAssertEqual(nonNumeric.validate().errorMessage, "Value must be numeric")
    }
    
    func testBooleanParameterValidation() {
        // Test valid boolean values
        let trueParam = Parameter(
            id: "test",
            name: "test_bool",
            value: "1",
            type: .boolean
        )
        XCTAssertTrue(trueParam.validate().isValid)
        
        let falseParam = Parameter(
            id: "test",
            name: "test_bool",
            value: "0",
            type: .boolean
        )
        XCTAssertTrue(falseParam.validate().isValid)
        
        // Test invalid boolean value
        let invalidBool = Parameter(
            id: "test",
            name: "test_bool",
            value: "2",
            type: .boolean
        )
        XCTAssertFalse(invalidBool.validate().isValid)
        XCTAssertEqual(invalidBool.validate().errorMessage, "Boolean values must be 0 or 1")
    }
    
    func testEnumParameterValidation() {
        // Test valid enum value
        let validEnum = Parameter(
            id: "test",
            name: "test_enum",
            value: "mode1",
            allowedValues: ["mode1", "mode2", "mode3"],
            type: .enum
        )
        XCTAssertTrue(validEnum.validate().isValid)
        
        // Test invalid enum value
        let invalidEnum = Parameter(
            id: "test",
            name: "test_enum",
            value: "mode4",
            allowedValues: ["mode1", "mode2", "mode3"],
            type: .enum
        )
        XCTAssertFalse(invalidEnum.validate().isValid)
        XCTAssertTrue(invalidEnum.validate().errorMessage?.contains("not in allowed values") == true)
        
        // Test enum without constraints
        let unconstrainedEnum = Parameter(
            id: "test",
            name: "test_enum",
            value: "anything",
            type: .enum
        )
        XCTAssertTrue(unconstrainedEnum.validate().isValid)
    }
    
    func testParameterClamping() {
        let param = Parameter(
            id: "test",
            name: "test_numeric",
            value: "150",
            minValue: 0,
            maxValue: 100,
            type: .numeric
        )
        
        let clamped = param.clamped()
        XCTAssertEqual(clamped.value, "100.0")
        
        let paramBelow = Parameter(
            id: "test",
            name: "test_numeric",
            value: "-10",
            minValue: 0,
            maxValue: 100,
            type: .numeric
        )
        
        let clampedBelow = paramBelow.clamped()
        XCTAssertEqual(clampedBelow.value, "0.0")
    }
}

// MARK: - Profile Tests

final class ProfileTests: XCTestCase {
    
    func testProfileCreation() {
        let profile = Profile(
            name: "Test Profile",
            description: "A test profile",
            parameters: ["arm": "1", "damp": "50"]
        )
        
        XCTAssertEqual(profile.name, "Test Profile")
        XCTAssertEqual(profile.description, "A test profile")
        XCTAssertEqual(profile.parameters.count, 2)
        XCTAssertEqual(profile.motorSpec.kv, 2050)
        XCTAssertEqual(profile.motorSpec.poleCount, 14)
    }
    
    func testProfileValidation() {
        let catalog = [
            Parameter(id: "arm", name: "arm", value: "0", allowedValues: ["0", "1"], type: .boolean),
            Parameter(id: "damp", name: "damp", value: "0", minValue: 0, maxValue: 127, type: .numeric)
        ]
        
        // Valid profile
        let validProfile = Profile(
            name: "Valid",
            parameters: ["arm": "1", "damp": "50"]
        )
        let validResults = validProfile.validateParameters(withCatalog: catalog)
        XCTAssertTrue(validResults.allSatisfy { $0.value.isValid })
        
        // Invalid profile - unknown parameter
        let invalidProfile = Profile(
            name: "Invalid",
            parameters: ["unknown_param": "123"]
        )
        let invalidResults = invalidProfile.validateParameters(withCatalog: catalog)
        XCTAssertFalse(invalidResults["unknown_param"]!.isValid)
        
        // Invalid profile - out of bounds
        let outOfBoundsProfile = Profile(
            name: "Out of Bounds",
            parameters: ["damp": "200"]
        )
        let outOfBoundsResults = outOfBoundsProfile.validateParameters(withCatalog: catalog)
        XCTAssertFalse(outOfBoundsResults["damp"]!.isValid)
    }
    
    func testProfileMerge() {
        let profile1 = Profile(
            name: "Profile 1",
            parameters: ["arm": "1", "damp": "50", "timing": "15"]
        )
        
        let profile2 = Profile(
            name: "Profile 2",
            parameters: ["arm": "0", "damp": "75", "throt_set": "10"]
        )
        
        let merged = profile1.merge(with: profile2)
        
        // Should have all unique parameters
        XCTAssertEqual(merged.parameters.count, 4)
        
        // Profile 2 values should override Profile 1 for shared keys
        XCTAssertEqual(merged.parameters["arm"], "0")
        XCTAssertEqual(merged.parameters["damp"], "75")
        
        // Profile 1 unique values should remain
        XCTAssertEqual(merged.parameters["timing"], "15")
        
        // Profile 2 unique values should be added
        XCTAssertEqual(merged.parameters["throt_set"], "10")
    }
}

// MARK: - Local Storage Tests

final class LocalStorageTests: XCTestCase {
    var storage: UserDefaultsLocalStorage!
    var userDefaults: UserDefaults!
    
    override func setUp() {
        super.setUp()
        // Use a unique suite for each test
        userDefaults = UserDefaults(suiteName: "com.esctuner.tests.\(UUID().uuidString)")
        storage = UserDefaultsLocalStorage(userDefaults: userDefaults)
    }
    
    override func tearDown() {
        userDefaults.removePersistentDomain(forName: "com.esctuner.tests.\(UUID().uuidString)")
        super.tearDown()
    }
    
    func testProfileSaveAndLoad() throws {
        let profile = Profile(
            name: "Test Profile",
            description: "Testing save/load",
            parameters: ["arm": "1", "damp": "50"]
        )
        
        try storage.saveProfile(profile)
        
        let loaded = try storage.loadProfile(id: profile.id)
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.name, "Test Profile")
        XCTAssertEqual(loaded?.parameters["arm"], "1")
        XCTAssertEqual(loaded?.parameters["damp"], "50")
    }
    
    func testProfileUpdate() throws {
        let profile = Profile(
            name: "Original Name",
            parameters: ["arm": "1"]
        )
        
        try storage.saveProfile(profile)
        
        var updated = profile
        updated.name = "Updated Name"
        updated.parameters["damp"] = "75"
        
        try storage.saveProfile(updated)
        
        let loaded = try storage.loadProfile(id: profile.id)
        XCTAssertEqual(loaded?.name, "Updated Name")
        XCTAssertEqual(loaded?.parameters["damp"], "75")
        
        // Should only have one profile (updated, not duplicated)
        let allProfiles = try storage.loadAllProfiles()
        XCTAssertEqual(allProfiles.count, 1)
    }
    
    func testProfileDeletion() throws {
        let profile = Profile(name: "To Delete")
        try storage.saveProfile(profile)
        
        var profiles = try storage.loadAllProfiles()
        XCTAssertEqual(profiles.count, 1)
        
        try storage.deleteProfile(id: profile.id)
        
        profiles = try storage.loadAllProfiles()
        XCTAssertEqual(profiles.count, 0)
    }
    
    func testMultipleProfiles() throws {
        let profile1 = Profile(name: "Profile 1")
        let profile2 = Profile(name: "Profile 2")
        let profile3 = Profile(name: "Profile 3")
        
        try storage.saveProfile(profile1)
        try storage.saveProfile(profile2)
        try storage.saveProfile(profile3)
        
        let profiles = try storage.loadAllProfiles()
        XCTAssertEqual(profiles.count, 3)
        
        // Verify all profiles are present
        let names = profiles.map { $0.name }
        XCTAssertTrue(names.contains("Profile 1"))
        XCTAssertTrue(names.contains("Profile 2"))
        XCTAssertTrue(names.contains("Profile 3"))
    }
    
    func testVehicleSaveAndLoad() throws {
        let vehicle = Vehicle(
            name: "Test Truck",
            vehicleType: .crawler,
            make: "Axial",
            model: "SCX10"
        )
        
        try storage.saveVehicle(vehicle)
        
        let loaded = try storage.loadVehicle(id: vehicle.id)
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.name, "Test Truck")
        XCTAssertEqual(loaded?.vehicleType, .crawler)
        XCTAssertEqual(loaded?.make, "Axial")
    }
    
    func testParameterCatalog() throws {
        let catalog = [
            Parameter(id: "test1", name: "param1", value: "10", minValue: 0, maxValue: 100, type: .numeric),
            Parameter(id: "test2", name: "param2", value: "0", allowedValues: ["0", "1"], type: .boolean)
        ]
        
        try storage.saveParameterCatalog(catalog)
        
        let loaded = try storage.loadParameterCatalog()
        XCTAssertEqual(loaded.count, 2)
        XCTAssertEqual(loaded[0].name, "param1")
        XCTAssertEqual(loaded[0].minValue, 0)
        XCTAssertEqual(loaded[0].maxValue, 100)
        XCTAssertEqual(loaded[1].name, "param2")
        XCTAssertEqual(loaded[1].allowedValues, ["0", "1"])
    }
    
    func testSerializationWithTelemetry() throws {
        let telemetry = TelemetrySession(
            duration: 60.0,
            rpmSamples: [1000, 2000, 3000],
            currentSamples: [10.5, 15.2, 20.1],
            voltageSamples: [11.1, 10.8, 10.5],
            temperatureSamples: [45.0, 50.0, 55.0]
        )
        
        let profile = Profile(
            name: "Profile with Telemetry",
            telemetrySession: telemetry
        )
        
        try storage.saveProfile(profile)
        
        let loaded = try storage.loadProfile(id: profile.id)
        XCTAssertNotNil(loaded?.telemetrySession)
        XCTAssertEqual(loaded?.telemetrySession?.duration, 60.0)
        XCTAssertEqual(loaded?.telemetrySession?.rpmSamples.count, 3)
        XCTAssertEqual(loaded?.telemetrySession?.rpmSamples[0], 1000)
    }
}

// MARK: - Repository Tests

final class RepositoryTests: XCTestCase {
    var storage: UserDefaultsLocalStorage!
    var profileRepo: ProfileRepository!
    var vehicleRepo: VehicleRepository!
    var catalogRepo: ParameterCatalogRepository!
    var userDefaults: UserDefaults!
    
    override func setUp() {
        super.setUp()
        userDefaults = UserDefaults(suiteName: "com.esctuner.repo.tests.\(UUID().uuidString)")
        storage = UserDefaultsLocalStorage(userDefaults: userDefaults)
        profileRepo = ProfileRepository(storage: storage)
        vehicleRepo = VehicleRepository(storage: storage)
        catalogRepo = ParameterCatalogRepository(storage: storage)
    }
    
    override func tearDown() {
        userDefaults.removePersistentDomain(forName: "com.esctuner.repo.tests.\(UUID().uuidString)")
        super.tearDown()
    }
    
    func testCreateProfileWithValidation() throws {
        // Save catalog first
        let catalog = catalogRepo.getDefaultCatalog()
        try catalogRepo.saveCatalog(catalog)
        
        // Create valid profile
        let profile = try profileRepo.createProfile(
            name: "Valid Profile",
            parameters: ["arm": "1", "damp": "50"]
        )
        
        XCTAssertNotNil(profile)
        XCTAssertEqual(profile.name, "Valid Profile")
        
        // Verify it was saved
        let loaded = try profileRepo.loadProfile(id: profile.id)
        XCTAssertNotNil(loaded)
    }
    
    func testCreateProfileWithInvalidParameters() throws {
        // Save catalog first
        let catalog = catalogRepo.getDefaultCatalog()
        try catalogRepo.saveCatalog(catalog)
        
        // Try to create profile with invalid parameter
        XCTAssertThrowsError(try profileRepo.createProfile(
            name: "Invalid Profile",
            parameters: ["damp": "200"] // Out of bounds
        ))
    }
    
    func testMergeProfiles() throws {
        let profile1 = Profile(
            name: "Profile 1",
            parameters: ["arm": "1", "damp": "50"]
        )
        
        let profile2 = Profile(
            name: "Profile 2",
            parameters: ["arm": "0", "damp": "75", "timing": "20"]
        )
        
        try storage.saveProfile(profile1)
        try storage.saveProfile(profile2)
        
        let merged = try profileRepo.mergeProfiles(base: profile1, with: profile2)
        
        XCTAssertEqual(merged.parameters["arm"], "0")
        XCTAssertEqual(merged.parameters["damp"], "75")
        XCTAssertEqual(merged.parameters["timing"], "20")
    }
    
    func testVehicleAndProfileAssociation() throws {
        let vehicle = try vehicleRepo.createVehicle(name: "Test Vehicle", type: .basher)
        let profile = try profileRepo.createProfile(name: "Test Profile")
        
        // Attach profile to vehicle
        try vehicleRepo.attachProfile(profile.id, toVehicle: vehicle.id)
        
        // Verify vehicle has profile
        let loadedVehicle = try vehicleRepo.loadVehicle(id: vehicle.id)
        XCTAssertTrue(loadedVehicle?.profiles.contains(profile.id) == true)
        
        // Verify profile has vehicleId
        let loadedProfile = try profileRepo.loadProfile(id: profile.id)
        XCTAssertEqual(loadedProfile?.vehicleId, vehicle.id)
        
        // Load profiles for vehicle
        let vehicleProfiles = try profileRepo.loadProfiles(forVehicle: vehicle.id)
        XCTAssertEqual(vehicleProfiles.count, 1)
        
        // Detach profile
        try vehicleRepo.detachProfile(profile.id, fromVehicle: vehicle.id)
        
        let detachedProfile = try profileRepo.loadProfile(id: profile.id)
        XCTAssertNil(detachedProfile?.vehicleId)
    }
}