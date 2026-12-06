import XCTest
@testable import ESCTuner

/// Tests for the Community Tune Library Upload (Task #12)
///
/// These tests cover:
/// - Upload tunes to the community library
/// - Attribution (shows who shared the tune)
/// - Manage uploaded tunes (view, update, delete)
/// - Validation of tune data before upload
/// - Integration with existing tune library
final class TuneUploadServiceTests: XCTestCase {
    
    var mockTuneLibraryService: MockTuneLibraryService!
    var mockUploadService: MockTuneUploadService!
    var testUserDefaults: UserDefaults!
    var testUserID: UUID!
    var testUserName: String!
    
    override func setUp() async throws {
        // Use a dedicated test UserDefaults suite to avoid polluting real storage
        testUserDefaults = UserDefaults(suiteName: "com.esctuner.test.upload.\(UUID().uuidString)")!
        mockTuneLibraryService = MockTuneLibraryService(userDefaults: testUserDefaults)
        mockUploadService = MockTuneUploadService(
            tuneLibraryService: mockTuneLibraryService,
            userDefaults: testUserDefaults
        )
        testUserID = UUID()
        testUserName = "TestUser123"
    }
    
    override func tearDown() async throws {
        mockTuneLibraryService = nil
        mockUploadService = nil
        testUserDefaults = nil
        testUserID = nil
        testUserName = nil
    }
    
    // MARK: - Upload Tune Tests
    
    func testUploadTuneSuccessfully() async throws {
        let expectation = XCTestExpectation(description: "Upload tune")
        
        let profile = Profile(
            name: "Test Profile",
            description: "Test Description",
            motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
            parameters: ["throt_set": "100", "timing": "25"]
        )
        
        let request = TuneUploadRequest(
            profile: profile,
            title: "Test Tune",
            description: "This is a test tune for uploading",
            vehicleType: "Basher",
            sharedBy: testUserID,
            sharedByName: testUserName
        )
        
        mockUploadService.uploadTune(request: request) { result in
            switch result {
            case .success(let uploadResult):
                XCTAssertFalse(uploadResult.tune.id.uuidString.isEmpty)
                XCTAssertEqual(uploadResult.tune.title, "Test Tune")
                XCTAssertEqual(uploadResult.tune.sharedBy, self.testUserID)
                XCTAssertEqual(uploadResult.tune.sharedByName, self.testUserName)
                XCTAssertEqual(uploadResult.tune.downloadCount, 0)
                expectation.fulfill()
                
            case .failure(let error):
                XCTFail("Upload should succeed, got error: \(error)")
                expectation.fulfill()
            }
        }
        
        await fulfillment(of: [expectation], timeout: 3.0)
    }
    
    func testUploadTuneWithInvalidProfile() async throws {
        let expectation = XCTestExpectation(description: "Upload invalid tune")
        
        // Create profile with missing required fields
        let invalidProfile = Profile(
            name: "", // Empty name should fail validation
            description: "",
            motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
            parameters: [:] // Empty parameters should fail validation
        )
        
        let request = TuneUploadRequest(
            profile: invalidProfile,
            title: "Invalid Tune",
            description: "This tune should fail validation",
            vehicleType: "Basher",
            sharedBy: testUserID,
            sharedByName: testUserName
        )
        
        mockUploadService.uploadTune(request: request) { result in
            switch result {
            case .success:
                XCTFail("Upload should fail for invalid profile")
                expectation.fulfill()
                
            case .failure(let error):
                if case .validationFailed = error {
                    // Expected
                    expectation.fulfill()
                } else {
                    XCTFail("Should throw validationFailed error, got: \(error)")
                    expectation.fulfill()
                }
            }
        }
        
        await fulfillment(of: [expectation], timeout: 3.0)
    }
    
    func testUploadTuneAttribution() async throws {
        let expectation = XCTestExpectation(description: "Check attribution")
        
        let profile = Profile(
            name: "Attribution Test",
            description: "Testing attribution",
            parameters: ["throt_set": "100"]
        )
        
        let request = TuneUploadRequest(
            profile: profile,
            title: "Attribution Test Tune",
            description: "This tune tests attribution",
            vehicleType: "Crawler",
            sharedBy: testUserID,
            sharedByName: "AttributionTester"
        )
        
        mockUploadService.uploadTune(request: request) { result in
            switch result {
            case .success(let uploadResult):
                // Verify attribution is preserved
                XCTAssertEqual(uploadResult.tune.sharedBy, testUserID)
                XCTAssertEqual(uploadResult.tune.sharedByName, "AttributionTester")
                XCTAssertFalse(uploadResult.tune.sharedByName.isEmpty)
                expectation.fulfill()
                
            case .failure(let error):
                XCTFail("Upload should succeed: \(error)")
                expectation.fulfill()
            }
        }
        
        await fulfillment(of: [expectation], timeout: 3.0)
    }
    
    // MARK: - Get User Tunes Tests
    
    func testGetUserTunes() async throws {
        // First, upload a tune
        let profile = Profile(
            name: "User Tune",
            description: "Test",
            parameters: ["throt_set": "100"]
        )
        
        let request = TuneUploadRequest(
            profile: profile,
            title: "User's Tune",
            description: "Test description",
            vehicleType: "Drift",
            sharedBy: testUserID,
            sharedByName: testUserName
        )
        
        let uploadExpectation = XCTestExpectation(description: "Upload tune")
        mockUploadService.uploadTune(request: request) { _ in
            uploadExpectation.fulfill()
        }
        
        await fulfillment(of: [uploadExpectation], timeout: 3.0)
        
        // Now retrieve user's tunes
        let tunes = try await mockUploadService.getUserTunes(userID: testUserID)
        
        XCTAssertGreaterThan(tunes.count, 0, "Should have at least one uploaded tune")
        XCTAssertTrue(tunes.allSatisfy { $0.sharedBy == testUserID }, "All tunes should be by the test user")
    }
    
    func testGetUserTunesEmpty() async throws {
        // Try to get tunes for a user who hasn't uploaded any
        let randomUserID = UUID()
        let tunes = try await mockUploadService.getUserTunes(userID: randomUserID)
        
        XCTAssertEqual(tunes.count, 0, "Should have no tunes for new user")
    }
    
    // MARK: - Update Tune Tests
    
    func testUpdateTune() async throws {
        // First, upload a tune
        let profile = Profile(
            name: "Original Profile",
            description: "Original",
            parameters: ["throt_set": "100"]
        )
        
        let request = TuneUploadRequest(
            profile: profile,
            title: "Original Title",
            description: "Original description",
            vehicleType: "Race",
            sharedBy: testUserID,
            sharedByName: testUserName
        )
        
        let uploadExpectation = XCTestExpectation(description: "Upload tune")
        var uploadedTune: CommunityTune?
        
        mockUploadService.uploadTune(request: request) { result in
            if case .success(let uploadResult) = result {
                uploadedTune = uploadResult.tune
            }
            uploadExpectation.fulfill()
        }
        
        await fulfillment(of: [uploadExpectation], timeout: 3.0)
        
        guard let tune = uploadedTune else {
            XCTFail("Should have uploaded tune")
            return
        }
        
        // Now update the tune
        let updatedProfile = Profile(
            name: "Updated Profile",
            description: "Updated",
            parameters: ["throt_set": "95", "timing": "30"]
        )
        
        let updateRequest = TuneUploadRequest(
            profile: updatedProfile,
            title: "Updated Title",
            description: "Updated description",
            vehicleType: "Street",
            sharedBy: testUserID,
            sharedByName: testUserName
        )
        
        let updatedTune = try await mockUploadService.updateTune(id: tune.id, request: updateRequest)
        
        XCTAssertEqual(updatedTune.id, tune.id)
        XCTAssertEqual(updatedTune.title, "Updated Title")
        XCTAssertEqual(updatedTune.vehicleType, "Street")
        XCTAssertEqual(updatedTune.profile.parameters["timing"], "30")
        XCTAssertGreaterThan(updatedTune.updatedAt, updatedTune.createdAt)
    }
    
    func testUpdateNonExistentTune() async throws {
        let nonExistentID = UUID()
        
        let profile = Profile(name: "Test", parameters: ["throt_set": "100"])
        let request = TuneUploadRequest(
            profile: profile,
            title: "Test",
            description: "Test",
            vehicleType: "Other",
            sharedBy: testUserID,
            sharedByName: testUserName
        )
        
        do {
            _ = try await mockUploadService.updateTune(id: nonExistentID, request: request)
            XCTFail("Should throw error for non-existent tune")
        } catch let error as TuneUploadError {
            if case .networkError = error {
                // Expected
            } else {
                XCTFail("Should throw networkError, got: \(error)")
            }
        }
    }
    
    // MARK: - Delete Tune Tests
    
    func testDeleteTune() async throws {
        // First, upload a tune
        let profile = Profile(
            name: "Delete Test",
            description: "To be deleted",
            parameters: ["throt_set": "100"]
        )
        
        let request = TuneUploadRequest(
            profile: profile,
            title: "Delete Me",
            description: "This tune will be deleted",
            vehicleType: "Other",
            sharedBy: testUserID,
            sharedByName: testUserName
        )
        
        let uploadExpectation = XCTestExpectation(description: "Upload tune")
        var uploadedTune: CommunityTune?
        
        mockUploadService.uploadTune(request: request) { result in
            if case .success(let uploadResult) = result {
                uploadedTune = uploadResult.tune
            }
            uploadExpectation.fulfill()
        }
        
        await fulfillment(of: [uploadExpectation], timeout: 3.0)
        
        guard let tune = uploadedTune else {
            XCTFail("Should have uploaded tune")
            return
        }
        
        // Verify tune exists
        var tunes = try await mockUploadService.getUserTunes(userID: testUserID)
        XCTAssertTrue(tunes.contains(where: { $0.id == tune.id }))
        
        // Delete the tune
        try await mockUploadService.deleteTune(id: tune.id)
        
        // Verify tune is deleted
        tunes = try await mockUploadService.getUserTunes(userID: testUserID)
        XCTAssertFalse(tunes.contains(where: { $0.id == tune.id }), "Tune should be deleted")
    }
    
    func testDeleteNonExistentTune() async throws {
        let nonExistentID = UUID()
        
        do {
            try await mockUploadService.deleteTune(id: nonExistentID)
            XCTFail("Should throw error for non-existent tune")
        } catch let error as TuneUploadError {
            if case .networkError = error {
                // Expected
            } else {
                XCTFail("Should throw networkError, got: \(error)")
            }
        }
    }
    
    // MARK: - Validation Tests
    
    func testValidateProfileForUpload() {
        // Valid profile
        let validProfile = Profile(
            name: "Valid Profile",
            description: "Valid description",
            motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
            parameters: ["throt_set": "100"]
        )
        
        let validResult = mockUploadService.validateProfileForUpload(validProfile)
        XCTAssertTrue(validResult.isValid)
        
        // Invalid profile - empty name
        let invalidProfile1 = Profile(
            name: "",
            description: "Description",
            parameters: ["throt_set": "100"]
        )
        
        let result1 = mockUploadService.validateProfileForUpload(invalidProfile1)
        XCTAssertFalse(result1.isValid)
        
        // Invalid profile - empty description
        let invalidProfile2 = Profile(
            name: "Name",
            description: "",
            parameters: ["throt_set": "100"]
        )
        
        let result2 = mockUploadService.validateProfileForUpload(invalidProfile2)
        XCTAssertFalse(result2.isValid)
        
        // Invalid profile - empty parameters
        let invalidProfile3 = Profile(
            name: "Name",
            description: "Description",
            parameters: [:]
        )
        
        let result3 = mockUploadService.validateProfileForUpload(invalidProfile3)
        XCTAssertFalse(result3.isValid)
        
        // Invalid profile - invalid KV
        let invalidProfile4 = Profile(
            name: "Name",
            description: "Description",
            motorSpec: Profile.MotorSpec(kv: 0, poleCount: 14),
            parameters: ["throt_set": "100"]
        )
        
        let result4 = mockUploadService.validateProfileForUpload(invalidProfile4)
        XCTAssertFalse(result4.isValid)
    }
    
    func testValidationErrorMessages() {
        let errors: [TuneUploadError: String] = [
            .networkError("Connection failed"): "Network error: Connection failed",
            .uploadFailed("Timeout"): "Upload failed: Timeout",
            .invalidProfileData: "Profile data is invalid or incomplete",
            .notAuthenticated: "You must be logged in to upload tunes",
            .validationFailed("Invalid data"): "Validation failed: Invalid data",
            .duplicateTune: "A similar tune already exists in the library"
        ]
        
        for (error, expectedMessage) in errors {
            XCTAssertEqual(error.errorDescription, expectedMessage)
        }
    }
}

// MARK: - Tune Upload View Model Tests

final class TuneUploadViewModelTests: XCTestCase {
    
    var viewModel: TuneUploadViewModel!
    var mockUploadService: MockTuneUploadService!
    var mockAuthService: MockAuthenticationService!
    var testUserDefaults: UserDefaults!
    
    override func setUp() async throws {
        testUserDefaults = UserDefaults(suiteName: "com.esctuner.test.upload.\(UUID().uuidString)")!
        let mockTuneLibraryService = MockTuneLibraryService(userDefaults: testUserDefaults)
        mockUploadService = MockTuneUploadService(
            tuneLibraryService: mockTuneLibraryService,
            userDefaults: testUserDefaults
        )
        mockAuthService = MockAuthenticationService()
        viewModel = TuneUploadViewModel(
            tuneUploadService: mockUploadService,
            authService: mockAuthService
        )
    }
    
    override func tearDown() async throws {
        viewModel = nil
        mockUploadService = nil
        mockAuthService = nil
        testUserDefaults = nil
    }
    
    // MARK: - Initial State Tests
    
    func testInitialValidationErrors() {
        // Initially, form should have validation errors (empty fields)
        XCTAssertGreaterThan(viewModel.validationErrors.count, 0)
    }
    
    func testValidInputsClearErrors() async throws {
        // Set valid inputs
        viewModel.title = "Valid Title"
        viewModel.description = "This is a valid description for the tune"
        viewModel.vehicleType = "Basher"
        viewModel.profile = Profile(
            name: "Test",
            description: "Test",
            parameters: ["throt_set": "100"]
        )
        
        // Wait for debounce
        try await Task.sleep(nanoseconds: 500_000_000)
        
        // Validation should pass
        viewModel.validateInputs()
        XCTAssertEqual(viewModel.validationErrors.count, 0)
    }
    
    // MARK: - Upload Tests
    
    func testUploadTuneWhenNotAuthenticated() async throws {
        // Don't log in
        viewModel.title = "Test Tune"
        viewModel.description = "Test description"
        viewModel.profile = Profile(
            name: "Test",
            description: "Test",
            parameters: ["throt_set": "100"]
        )
        
        viewModel.uploadTune()
        
        // Should show error
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("logged in") ?? false)
    }
    
    func testUploadTuneSuccessfully() async throws {
        // Log in
        _ = try await mockAuthService.login(email: "test@esctuner.com", password: "password123")
        
        // Set valid inputs
        viewModel.title = "Successful Tune"
        viewModel.description = "This is a successful test tune"
        viewModel.vehicleType = "Crawler"
        viewModel.profile = Profile(
            name: "Test Profile",
            description: "Test Description",
            parameters: ["throt_set": "100", "timing": "25"]
        )
        
        // Wait for validation
        try await Task.sleep(nanoseconds: 500_000_000)
        
        // Upload
        viewModel.uploadTune()
        
        // Wait for upload to complete
        try await Task.sleep(nanoseconds: 1_500_000_000)
        
        // Should show success
        XCTAssertNotNil(viewModel.successMessage)
        XCTAssertTrue(viewModel.showUploadSuccess)
    }
    
    func testUploadTuneWithValidationErrors() async throws {
        // Log in
        _ = try await mockAuthService.login(email: "test@esctuner.com", password: "password123")
        
        // Set invalid inputs
        viewModel.title = "" // Invalid
        viewModel.description = "Short" // Too short
        viewModel.profile = Profile(name: "", description: "", parameters: [:]) // Invalid
        
        // Wait for validation
        try await Task.sleep(nanoseconds: 500_000_000)
        
        // Try to upload
        viewModel.uploadTune()
        
        // Should show validation error message
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.errorMessage?.contains("validation") ?? false)
    }
    
    // MARK: - Form Management Tests
    
    func testResetForm() {
        viewModel.title = "Test"
        viewModel.description = "Description"
        viewModel.vehicleType = "Basher"
        
        viewModel.resetForm()
        
        XCTAssertEqual(viewModel.title, "")
        XCTAssertEqual(viewModel.description, "")
        XCTAssertEqual(viewModel.vehicleType, "Other")
        XCTAssertEqual(viewModel.validationErrors.count, 0)
    }
    
    func testClearErrors() {
        viewModel.errorMessage = "Test error"
        viewModel.validationErrors = ["Error 1", "Error 2"]
        
        viewModel.clearErrors()
        
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.validationErrors.count, 0)
    }
    
    func testGetAvailableVehicleTypes() {
        let types = viewModel.getAvailableVehicleTypes()
        
        XCTAssertEqual(types.count, 6)
        XCTAssertTrue(types.contains("Crawler"))
        XCTAssertTrue(types.contains("Basher"))
        XCTAssertTrue(types.contains("Drift"))
        XCTAssertTrue(types.contains("Street"))
        XCTAssertTrue(types.contains("Race"))
        XCTAssertTrue(types.contains("Other"))
    }
}

// MARK: - My Uploaded Tunes View Model Tests

final class MyUploadedTunesViewModelTests: XCTestCase {
    
    var viewModel: MyUploadedTunesViewModel!
    var mockUploadService: MockTuneUploadService!
    var mockAuthService: MockAuthenticationService!
    var testUserDefaults: UserDefaults!
    var testUserID: UUID!
    
    override func setUp() async throws {
        testUserDefaults = UserDefaults(suiteName: "com.esctuner.test.upload.\(UUID().uuidString)")!
        let mockTuneLibraryService = MockTuneLibraryService(userDefaults: testUserDefaults)
        mockUploadService = MockTuneUploadService(
            tuneLibraryService: mockTuneLibraryService,
            userDefaults: testUserDefaults
        )
        mockAuthService = MockAuthenticationService()
        viewModel = MyUploadedTunesViewModel(
            tuneUploadService: mockUploadService,
            authService: mockAuthService
        )
        testUserID = UUID()
    }
    
    override func tearDown() async throws {
        viewModel = nil
        mockUploadService = nil
        mockAuthService = nil
        testUserDefaults = nil
        testUserID = nil
    }
    
    // MARK: - Initial State Tests
    
    func testInitialLoadWhenNotAuthenticated() async throws {
        // Don't log in
        try await Task.sleep(nanoseconds: 500_000_000)
        
        // Should show error
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.uploadedTunes.count, 0)
    }
    
    // MARK: - Load Tunes Tests
    
    func testLoadUserTunesAfterLogin() async throws {
        // Log in
        _ = try await mockAuthService.login(email: "test@esctuner.com", password: "password123")
        
        // Wait for tunes to load
        try await Task.sleep(nanoseconds: 1_000_000_000)
        
        // Should not have error (user is authenticated)
        // Note: May be empty if user hasn't uploaded any tunes
        XCTAssertNil(viewModel.errorMessage)
    }
    
    // MARK: - Statistics Tests
    
    func testGetTotalDownloads() {
        // Initially should be 0
        XCTAssertEqual(viewModel.getTotalDownloads(), 0)
    }
    
    func testGetMostPopularTune() {
        // Initially should be nil
        XCTAssertNil(viewModel.getMostPopularTune())
    }
}

// MARK: - Tune Upload Models Tests

final class TuneUploadModelsTests: XCTestCase {
    
    func testTuneUploadRequestInitialization() {
        let profile = Profile(
            name: "Test",
            description: "Test",
            parameters: ["throt_set": "100"]
        )
        
        let request = TuneUploadRequest(
            profile: profile,
            title: "Test Tune",
            description: "Test Description",
            vehicleType: "Basher",
            sharedBy: UUID(),
            sharedByName: "TestUser"
        )
        
        XCTAssertEqual(request.title, "Test Tune")
        XCTAssertEqual(request.description, "Test Description")
        XCTAssertEqual(request.vehicleType, "Basher")
        XCTAssertEqual(request.sharedByName, "TestUser")
        XCTAssertEqual(request.profile.name, "Test")
    }
    
    func testTuneUploadResultInitialization() {
        let profile = Profile(name: "Test", parameters: ["throt_set": "100"])
        let tune = CommunityTune(
            profile: profile,
            sharedBy: UUID(),
            sharedByName: "TestUser",
            title: "Test",
            description: "Test",
            vehicleType: "Other",
            motorKV: 2050
        )
        
        let result = TuneUploadResult(tune: tune, uploadDate: Date())
        
        XCTAssertEqual(result.tune.id, tune.id)
        XCTAssertLessThan(result.uploadDate.timeIntervalSinceNow, 0)
    }
    
    func testUserUploadedTunesInfoInitialization() {
        let tunes = [
            CommunityTune(
                profile: Profile(name: "Test 1", parameters: ["throt_set": "100"]),
                sharedBy: UUID(),
                sharedByName: "User1",
                title: "Tune 1",
                description: "Desc 1",
                vehicleType: "Basher",
                motorKV: 2050,
                downloadCount: 10
            ),
            CommunityTune(
                profile: Profile(name: "Test 2", parameters: ["throt_set": "95"]),
                sharedBy: UUID(),
                sharedByName: "User1",
                title: "Tune 2",
                description: "Desc 2",
                vehicleType: "Crawler",
                motorKV: 1200,
                downloadCount: 20
            )
        ]
        
        let info = UserUploadedTunesInfo(
            tunes: tunes,
            totalUploads: 2,
            totalDownloads: 30,
            lastUploadDate: Date()
        )
        
        XCTAssertEqual(info.tunes.count, 2)
        XCTAssertEqual(info.totalUploads, 2)
        XCTAssertEqual(info.totalDownloads, 30)
        XCTAssertNotNil(info.lastUploadDate)
    }
}