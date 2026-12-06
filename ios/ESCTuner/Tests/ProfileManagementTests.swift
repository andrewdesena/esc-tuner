import XCTest
@testable import ESCTuner

class ProfileManagementTests: XCTestCase {
    var repository: ProfileRepositoryProtocol!
    var client: MockWiFiLinkerClient!
    var profileState: ProfileManagementState!
    
    override func setUp() async throws {
        try await super.setUp()
        repository = InMemoryProfileRepository()
        client = MockWiFiLinkerClient()
        profileState = ProfileManagementState(repository: repository, client: client)
    }
    
    override func tearDown() async throws {
        repository = nil
        client = nil
        profileState = nil
        try await super.tearDown()
    }
    
    // MARK: - Vehicle CRUD Tests
    
    func testCreateVehicle() async throws {
        let vehicle = Vehicle(
            name: "Test Crawler",
            vehicleType: .crawler,
            make: "Axial",
            model: "SCX10"
        )
        
        try await repository.createVehicle(vehicle)
        let vehicles = try await repository.getAllVehicles()
        
        XCTAssertEqual(vehicles.count, 1)
        XCTAssertEqual(vehicles[0].name, "Test Crawler")
        XCTAssertEqual(vehicles[0].vehicleType, .crawler)
        XCTAssertEqual(vehicles[0].make, "Axial")
        XCTAssertEqual(vehicles[0].model, "SCX10")
    }
    
    func testGetAllVehicles() async throws {
        let vehicle1 = Vehicle(name: "Vehicle 1", vehicleType: .basher)
        let vehicle2 = Vehicle(name: "Vehicle 2", vehicleType: .drift)
        
        try await repository.createVehicle(vehicle1)
        try await repository.createVehicle(vehicle2)
        
        let vehicles = try await repository.getAllVehicles()
        XCTAssertEqual(vehicles.count, 2)
    }
    
    func testGetVehicleById() async throws {
        let vehicle = Vehicle(name: "Test Vehicle", vehicleType: .racer)
        try await repository.createVehicle(vehicle)
        
        let retrieved = try await repository.getVehicle(id: vehicle.id)
        XCTAssertNotNil(retrieved)
        XCTAssertEqual(retrieved?.id, vehicle.id)
        XCTAssertEqual(retrieved?.name, "Test Vehicle")
    }
    
    func testUpdateVehicle() async throws {
        var vehicle = Vehicle(name: "Original Name", vehicleType: .crawler)
        try await repository.createVehicle(vehicle)
        
        vehicle.name = "Updated Name"
        try await repository.updateVehicle(vehicle)
        
        let updated = try await repository.getVehicle(id: vehicle.id)
        XCTAssertEqual(updated?.name, "Updated Name")
    }
    
    func testDeleteVehicle() async throws {
        let vehicle = Vehicle(name: "To Delete", vehicleType: .other)
        try await repository.createVehicle(vehicle)
        
        try await repository.deleteVehicle(id: vehicle.id)
        let vehicles = try await repository.getAllVehicles()
        XCTAssertEqual(vehicles.count, 0)
    }
    
    // MARK: - Profile CRUD Tests
    
    func testCreateProfile() async throws {
        let vehicle = Vehicle(name: "Test Vehicle", vehicleType: .crawler)
        try await repository.createVehicle(vehicle)
        
        let profile = Profile(
            name: "Crawler Tune",
            description: "Low speed crawling tune",
            motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
            parameters: ["throt_mode": "2", "timing": "15"]
        )
        
        try await repository.createProfile(profile, for: vehicle.id)
        let profiles = try await repository.getProfiles(for: vehicle.id)
        
        XCTAssertEqual(profiles.count, 1)
        XCTAssertEqual(profiles[0].name, "Crawler Tune")
        XCTAssertEqual(profiles[0].description, "Low speed crawling tune")
        XCTAssertEqual(profiles[0].vehicleId, vehicle.id)
    }
    
    func testGetProfilesForVehicle() async throws {
        let vehicle = Vehicle(name: "Test Vehicle", vehicleType: .basher)
        try await repository.createVehicle(vehicle)
        
        let profile1 = Profile(name: "Profile 1", parameters: [:])
        let profile2 = Profile(name: "Profile 2", parameters: [:])
        
        try await repository.createProfile(profile1, for: vehicle.id)
        try await repository.createProfile(profile2, for: vehicle.id)
        
        let profiles = try await repository.getProfiles(for: vehicle.id)
        XCTAssertEqual(profiles.count, 2)
    }
    
    func testUpdateProfile() async throws {
        let vehicle = Vehicle(name: "Test Vehicle", vehicleType: .drift)
        try await repository.createVehicle(vehicle)
        
        var profile = Profile(name: "Original", parameters: ["throt_mode": "0"])
        try await repository.createProfile(profile, for: vehicle.id)
        
        profile.name = "Updated"
        profile.parameters["throt_mode"] = "3"
        try await repository.updateProfile(profile)
        
        let updated = try await repository.getProfile(id: profile.id)
        XCTAssertEqual(updated?.name, "Updated")
        XCTAssertEqual(updated?.parameters["throt_mode"], "3")
    }
    
    func testDeleteProfile() async throws {
        let vehicle = Vehicle(name: "Test Vehicle", vehicleType: .racer)
        try await repository.createVehicle(vehicle)
        
        let profile = Profile(name: "To Delete", parameters: [:])
        try await repository.createProfile(profile, for: vehicle.id)
        
        try await repository.deleteProfile(id: profile.id)
        let profiles = try await repository.getProfiles(for: vehicle.id)
        XCTAssertEqual(profiles.count, 0)
    }
    
    // MARK: - Profile Switching Tests
    
    func testSwitchProfile() async throws {
        let vehicle = Vehicle(name: "Test Vehicle", vehicleType: .crawler)
        try await repository.createVehicle(vehicle)
        
        let profile1 = Profile(name: "Profile 1", parameters: ["arm": "0"])
        let profile2 = Profile(name: "Profile 2", parameters: ["arm": "1"])
        
        try await repository.createProfile(profile1, for: vehicle.id)
        try await repository.createProfile(profile2, for: vehicle.id)
        
        try await repository.switchProfile(to: profile1.id, for: vehicle.id)
        var active = try await repository.getActiveProfile(for: vehicle.id)
        XCTAssertEqual(active?.id, profile1.id)
        
        try await repository.switchProfile(to: profile2.id, for: vehicle.id)
        active = try await repository.getActiveProfile(for: vehicle.id)
        XCTAssertEqual(active?.id, profile2.id)
    }
    
    func testGetActiveProfile() async throws {
        let vehicle = Vehicle(name: "Test Vehicle", vehicleType: .basher)
        try await repository.createVehicle(vehicle)
        
        let profile = Profile(name: "Active Profile", parameters: [:])
        try await repository.createProfile(profile, for: vehicle.id)
        
        // Initially no active profile
        var active = try await repository.getActiveProfile(for: vehicle.id)
        XCTAssertNil(active)
        
        // Switch to profile
        try await repository.switchProfile(to: profile.id, for: vehicle.id)
        active = try await repository.getActiveProfile(for: vehicle.id)
        XCTAssertEqual(active?.id, profile.id)
    }
    
    // MARK: - Profile Management State Tests
    
    func testProfileManagementStateCreateVehicle() async throws {
        await profileState.createVehicle(
            name: "State Test Vehicle",
            type: .crawler,
            make: "Test",
            model: "Maker"
        )
        
        let vehicles = profileState.vehicles
        XCTAssertEqual(vehicles.count, 1)
        XCTAssertEqual(vehicles[0].name, "State Test Vehicle")
    }
    
    func testProfileManagementStateSelectVehicle() async throws {
        let vehicle = Vehicle(name: "Select Test", vehicleType: .drift)
        try await repository.createVehicle(vehicle)
        
        await profileState.loadVehicles()
        await profileState.selectVehicle(vehicle)
        
        XCTAssertEqual(profileState.selectedVehicle?.id, vehicle.id)
    }
    
    func testProfileManagementStateCreateProfile() async throws {
        await profileState.createVehicle(name: "Profile Test", type: .racer)
        
        guard let vehicle = profileState.vehicles.first else {
            XCTFail("Vehicle should exist")
            return
        }
        
        await profileState.selectVehicle(vehicle)
        
        await profileState.createProfile(
            name: "Test Profile",
            description: "Description",
            motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
            parameters: ["arm": "0"]
        )
        
        XCTAssertEqual(profileState.profiles.count, 1)
        XCTAssertEqual(profileState.profiles[0].name, "Test Profile")
    }
    
    func testProfileManagementStateSwitchProfile() async throws {
        // Connect client first
        try await client.connect()
        
        await profileState.createVehicle(name: "Switch Test", type: .crawler)
        
        guard let vehicle = profileState.vehicles.first else {
            XCTFail("Vehicle should exist")
            return
        }
        
        await profileState.selectVehicle(vehicle)
        
        let profile1 = Profile(name: "Profile 1", parameters: ["arm": "0"])
        let profile2 = Profile(name: "Profile 2", parameters: ["arm": "1"])
        
        try await repository.createProfile(profile1, for: vehicle.id)
        try await repository.createProfile(profile2, for: vehicle.id)
        
        await profileState.selectVehicle(vehicle)
        
        await profileState.switchProfile(to: profile1)
        XCTAssertEqual(profileState.activeProfile?.id, profile1.id)
        
        // Verify parameters were applied to client
        let param = try await client.getParameter(named: "arm")
        XCTAssertEqual(param.value, "0")
        
        await profileState.switchProfile(to: profile2)
        XCTAssertEqual(profileState.activeProfile?.id, profile2.id)
        
        let param2 = try await client.getParameter(named: "arm")
        XCTAssertEqual(param2.value, "1")
    }
    
    func testCaptureCurrentParameters() async throws {
        try await client.connect()
        
        let params = await profileState.captureCurrentParameters()
        
        XCTAssertGreaterThan(params.count, 0)
        XCTAssertNotNil(params["arm"])
        XCTAssertNotNil(params["throt_set"])
    }
    
    // MARK: - Integration Tests
    
    func testFullWorkflow() async throws {
        // Connect to client
        try await client.connect()
        
        // Create vehicle
        await profileState.createVehicle(
            name: "Workflow Test",
            type: .basher,
            make: "Traxxas",
            model: "Slash"
        )
        
        guard let vehicle = profileState.vehicles.first else {
            XCTFail("Vehicle should exist")
            return
        }
        
        await profileState.selectVehicle(vehicle)
        
        // Create first profile
        await profileState.createProfile(
            name: "Bash Tune",
            description: "High power bash tune",
            motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
            parameters: ["throt_mode": "3", "timing": "25"]
        )
        
        XCTAssertEqual(profileState.profiles.count, 1)
        
        // Create second profile
        await profileState.createProfile(
            name: "Conservative Tune",
            description: "Safe tuning for new battery",
            motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
            parameters: ["throt_mode": "1", "timing": "15"]
        )
        
        XCTAssertEqual(profileState.profiles.count, 2)
        
        // Switch between profiles
        guard let profile1 = profileState.profiles.first,
              let profile2 = profileState.profiles.last else {
            XCTFail("Should have two profiles")
            return
        }
        
        await profileState.switchProfile(to: profile1)
        XCTAssertEqual(profileState.activeProfile?.name, "Bash Tune")
        
        await profileState.switchProfile(to: profile2)
        XCTAssertEqual(profileState.activeProfile?.name, "Conservative Tune")
        
        // Verify parameters were applied
        let armParam = try await client.getParameter(named: "arm")
        XCTAssertNotNil(armParam)
    }
}