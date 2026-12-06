import XCTest
@testable import ESCTuner

final class ProfileExportImportTests: XCTestCase {
    
    var service: ProfileExportImportService!
    var testProfile: Profile!
    
    override func setUp() async throws {
        service = ProfileExportImportService.shared
        testProfile = Profile(
            name: "Test Profile",
            description: "A test profile for unit testing",
            motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
            vehicleId: nil,
            parameters: [
                "arm": "0",
                "throt_set": "1500",
                "timing": "25",
                "damp": "1"
            ]
        )
    }
    
    override func tearDown() async throws {
        service = nil
        testProfile = nil
    }
    
    // MARK: - Export Tests
    
    func testExportProfileToJSON() throws {
        let data = try service.exportProfile(testProfile)
        
        XCTAssertFalse(data.isEmpty)
        
        // Verify it's valid JSON
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        XCTAssertNotNil(json)
        XCTAssertEqual(json?["name"] as? String, "Test Profile")
    }
    
    func testExportProfileToFile() throws {
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("test_profile_\(UUID().uuidString).json")
        
        try service.exportProfileToFile(testProfile, to: fileURL)
        
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
        
        // Clean up
        try FileManager.default.removeItem(at: fileURL)
    }
    
    func testExportProfileToTempFile() throws {
        let fileURL = try service.exportProfileToTempFile(testProfile)
        
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
        XCTAssertTrue(fileURL.pathExtension == "json")
        
        // Clean up
        try FileManager.default.removeItem(at: fileURL)
    }
    
    // MARK: - Import Tests
    
    func testImportProfileFromJSON() throws {
        let data = try service.exportProfile(testProfile)
        let importedProfile = try service.importProfile(from: data)
        
        XCTAssertEqual(importedProfile.name, testProfile.name)
        XCTAssertEqual(importedProfile.description, testProfile.description)
        XCTAssertEqual(importedProfile.motorSpec.kv, testProfile.motorSpec.kv)
        XCTAssertEqual(importedProfile.motorSpec.poleCount, testProfile.motorSpec.poleCount)
        XCTAssertEqual(importedProfile.parameters.count, testProfile.parameters.count)
        
        // Verify all parameters match
        for (key, value) in testProfile.parameters {
            XCTAssertEqual(importedProfile.parameters[key], value)
        }
    }
    
    func testImportProfileFromFile() throws {
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent("test_profile_\(UUID().uuidString).json")
        
        try service.exportProfileToFile(testProfile, to: fileURL)
        let importedProfile = try service.importProfileFromFile(from: fileURL)
        
        XCTAssertEqual(importedProfile.name, testProfile.name)
        XCTAssertEqual(importedProfile.parameters.count, testProfile.parameters.count)
        
        // Clean up
        try FileManager.default.removeItem(at: fileURL)
    }
    
    func testImportInvalidData() throws {
        let invalidData = "not json".data(using: .utf8)!
        
        do {
            _ = try service.importProfile(from: invalidData)
            XCTFail("Should have thrown an error")
        } catch {
            // Expected
        }
    }
    
    func testImportNonexistentFile() throws {
        let nonexistentURL = URL(fileURLWithPath: "/tmp/nonexistent_profile.json")
        
        do {
            _ = try service.importProfileFromFile(from: nonexistentURL)
            XCTFail("Should have thrown an error")
        } catch {
            // Expected
        }
    }
    
    // MARK: - Validation Tests
    
    func testValidateProfileData() throws {
        let validData = try service.exportProfile(testProfile)
        XCTAssertTrue(service.validateProfileData(validData))
        
        let invalidData = "invalid".data(using: .utf8)!
        XCTAssertFalse(service.validateProfileData(invalidData))
    }
    
    // MARK: - Round-Trip Tests
    
    func testExportImportRoundTrip() throws {
        let exportedData = try service.exportProfile(testProfile)
        let importedProfile = try service.importProfile(from: exportedData)
        
        // Verify all fields match
        XCTAssertEqual(importedProfile.id, testProfile.id)
        XCTAssertEqual(importedProfile.name, testProfile.name)
        XCTAssertEqual(importedProfile.description, testProfile.description)
        XCTAssertEqual(importedProfile.motorSpec.kv, testProfile.motorSpec.kv)
        XCTAssertEqual(importedProfile.motorSpec.poleCount, testProfile.motorSpec.poleCount)
        XCTAssertEqual(importedProfile.vehicleId, testProfile.vehicleId)
        XCTAssertEqual(importedProfile.parameters, testProfile.parameters)
    }
    
    func testExportImportWithVehicleID() throws {
        let vehicleID = UUID()
        let profileWithVehicle = Profile(
            name: "Profile with Vehicle",
            description: "Test",
            motorSpec: Profile.MotorSpec(kv: 1700, poleCount: 12),
            vehicleId: vehicleID,
            parameters: ["arm": "1"]
        )
        
        let exportedData = try service.exportProfile(profileWithVehicle)
        let importedProfile = try service.importProfile(from: exportedData)
        
        XCTAssertEqual(importedProfile.vehicleId, vehicleID)
    }
    
    // MARK: - Profile Extension Tests
    
    func testProfileWithNewID() {
        let newProfile = testProfile.withNewID()
        
        XCTAssertNotEqual(newProfile.id, testProfile.id)
        XCTAssertEqual(newProfile.name, testProfile.name)
        XCTAssertEqual(newProfile.parameters, testProfile.parameters)
    }
    
    func testProfileToJSONString() throws {
        let jsonString = try testProfile.toJSONString()
        
        XCTAssertFalse(jsonString.isEmpty)
        
        // Verify it's valid JSON
        let data = jsonString.data(using: .utf8)!
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        XCTAssertNotNil(json)
    }
}