import XCTest
@testable import ESCTuner

/// Tests for the Community Tune Library (Task #11)
///
/// These tests cover:
/// - Browse tunes in the community library
/// - Search and filter by vehicle type, motor KV, popularity
/// - Download tune implementation
/// - Apply downloaded tune to vehicle
/// - Attribution (show who shared the tune)
/// - Library statistics
final class TuneLibraryServiceTests: XCTestCase {
    
    var mockService: MockTuneLibraryService!
    var testUserDefaults: UserDefaults!
    
    override func setUp() async throws {
        // Use a dedicated test UserDefaults suite to avoid polluting real storage
        testUserDefaults = UserDefaults(suiteName: "com.esctuner.test.\(UUID().uuidString)")!
        mockService = MockTuneLibraryService(userDefaults: testUserDefaults)
    }
    
    override func tearDown() async throws {
        mockService = nil
        testUserDefaults = nil
    }
    
    // MARK: - Browse Tunes Tests
    
    func testBrowseTunesWithoutFilter() async throws {
        let expectation = XCTestExpectation(description: "Browse tunes")
        
        mockService.searchTunes(filter: TuneLibraryFilter()) { tunes in
            XCTAssertGreaterThan(tunes.count, 0, "Should have tunes in the library")
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    func testBrowseTunesReturnsCorrectStructure() async throws {
        let expectation = XCTestExpectation(description: "Browse tunes")
        
        mockService.searchTunes(filter: TuneLibraryFilter()) { tunes in
            guard let firstTune = tunes.first else {
                XCTFail("Should have at least one tune")
                expectation.fulfill()
                return
            }
            
            // Verify tune structure
            XCTAssertFalse(firstTune.id.uuidString.isEmpty)
            XCTAssertFalse(firstTune.title.isEmpty)
            XCTAssertFalse(firstTune.description.isEmpty)
            XCTAssertFalse(firstTune.vehicleType.isEmpty)
            XCTAssertGreaterThan(firstTune.motorKV, 0)
            XCTAssertFalse(firstTune.sharedByName.isEmpty)
            XCTAssertGreaterThanOrEqual(firstTune.downloadCount, 0)
            
            // Verify profile structure
            XCTAssertFalse(firstTune.profile.id.uuidString.isEmpty)
            XCTAssertFalse(firstTune.profile.name.isEmpty)
            XCTAssertGreaterThan(firstTune.profile.parameters.count, 0)
            
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    // MARK: - Search Tests
    
    func testSearchTunesByText() async throws {
        var filter = TuneLibraryFilter()
        filter.searchText = "Crawler"
        
        let expectation = XCTestExpectation(description: "Search by text")
        
        mockService.searchTunes(filter: filter) { tunes in
            for tune in tunes {
                let matchesText = tune.title.lowercased().contains("crawler") ||
                                tune.description.lowercased().contains("crawler") ||
                                tune.sharedByName.lowercased().contains("crawler")
                XCTAssertTrue(matchesText, "Tune should match search text")
            }
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    func testSearchTunesByVehicleType() async throws {
        var filter = TuneLibraryFilter()
        filter.vehicleType = "Basher"
        
        let expectation = XCTestExpectation(description: "Search by vehicle type")
        
        mockService.searchTunes(filter: filter) { tunes in
            for tune in tunes {
                XCTAssertEqual(tune.vehicleType, "Basher", "All tunes should be Bashers")
            }
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    func testSearchTunesByMotorKVRange() async throws {
        var filter = TuneLibraryFilter()
        filter.motorKVRange = 1000...2000
        
        let expectation = XCTestExpectation(description: "Search by KV range")
        
        mockService.searchTunes(filter: filter) { tunes in
            for tune in tunes {
                XCTAssertTrue((1000...2000).contains(tune.motorKV), "Tune KV should be in range")
            }
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    func testSearchTunesWithCombinedFilters() async throws {
        var filter = TuneLibraryFilter()
        filter.searchText = "Precision"
        filter.vehicleType = "Crawler"
        
        let expectation = XCTestExpectation(description: "Search with combined filters")
        
        mockService.searchTunes(filter: filter) { tunes in
            for tune in tunes {
                let matchesText = tune.title.lowercased().contains("precision") ||
                                tune.description.lowercased().contains("precision")
                XCTAssertTrue(matchesText, "Tune should match search text")
                XCTAssertEqual(tune.vehicleType, "Crawler", "Tune should be a Crawler")
            }
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    // MARK: - Sort Tests
    
    func testSortTunesByPopularity() async throws {
        var filter = TuneLibraryFilter()
        filter.sortBy = .popularity
        
        let expectation = XCTestExpectation(description: "Sort by popularity")
        
        mockService.searchTunes(filter: filter) { tunes in
            guard tunes.count > 1 else {
                expectation.fulfill()
                return
            }
            
            // Verify descending order by download count
            for i in 0..<(tunes.count - 1) {
                XCTAssertGreaterThanOrEqual(tunes[i].downloadCount, tunes[i + 1].downloadCount,
                                          "Tunes should be sorted by popularity (descending)")
            }
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    func testSortTunesByNewest() async throws {
        var filter = TuneLibraryFilter()
        filter.sortBy = .newest
        
        let expectation = XCTestExpectation(description: "Sort by newest")
        
        mockService.searchTunes(filter: filter) { tunes in
            guard tunes.count > 1 else {
                expectation.fulfill()
                return
            }
            
            // Verify descending order by creation date
            for i in 0..<(tunes.count - 1) {
                XCTAssertGreaterThanOrEqual(tunes[i].createdAt, tunes[i + 1].createdAt,
                                          "Tunes should be sorted by newest first")
            }
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    func testSortTunesByName() async throws {
        var filter = TuneLibraryFilter()
        filter.sortBy = .name
        
        let expectation = XCTestExpectation(description: "Sort by name")
        
        mockService.searchTunes(filter: filter) { tunes in
            guard tunes.count > 1 else {
                expectation.fulfill()
                return
            }
            
            // Verify ascending order by name
            for i in 0..<(tunes.count - 1) {
                let comparison = tunes[i].title.localizedCaseInsensitiveCompare(tunes[i + 1].title)
                XCTAssertNotEqual(comparison, .orderedDescending,
                                "Tunes should be sorted by name (A-Z)")
            }
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    // MARK: - Download Tests
    
    func testDownloadTune() async throws {
        // First, get a tune to download
        let expectation = XCTestExpectation(description: "Get tune for download")
        var tuneToDownload: CommunityTune?
        
        mockService.searchTunes(filter: TuneLibraryFilter()) { tunes in
            tuneToDownload = tunes.first
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
        
        guard let tune = tuneToDownload else {
            XCTFail("Should have a tune to download")
            return
        }
        
        // Download the tune
        let downloadedTune = try await mockService.downloadTune(id: tune.id)
        
        // Verify download
        XCTAssertEqual(downloadedTune.id, tune.id)
        XCTAssertEqual(downloadedTune.title, tune.title)
        XCTAssertEqual(downloadedTune.downloadCount, tune.downloadCount + 1,
                      "Download count should increment")
    }
    
    func testDownloadTuneNotFound() async throws {
        let nonExistentID = UUID()
        
        do {
            _ = try await mockService.downloadTune(id: nonExistentID)
            XCTFail("Should throw tuneNotFound error")
        } catch let error as TuneLibraryError {
            if case .tuneNotFound = error {
                // Expected
            } else {
                XCTFail("Should throw tuneNotFound error, got: \(error)")
            }
        }
    }
    
    func testDownloadTuneAlreadyDownloaded() async throws {
        // Get a tune
        let expectation = XCTestExpectation(description: "Get tune")
        var tune: CommunityTune?
        
        mockService.searchTunes(filter: TuneLibraryFilter()) { tunes in
            tune = tunes.first
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
        
        guard let testTune = tune else {
            XCTFail("Should have a tune")
            return
        }
        
        // Download once
        _ = try await mockService.downloadTune(id: testTune.id)
        
        // Try to download again
        do {
            _ = try await mockService.downloadTune(id: testTune.id)
            XCTFail("Should throw alreadyDownloaded error")
        } catch let error as TuneLibraryError {
            if case .alreadyDownloaded = error {
                // Expected
            } else {
                XCTFail("Should throw alreadyDownloaded error, got: \(error)")
            }
        }
    }
    
    // MARK: - Statistics Tests
    
    func testGetLibraryStats() async throws {
        let expectation = XCTestExpectation(description: "Get stats")
        
        mockService.getLibraryStats { stats in
            guard let stats = stats else {
                XCTFail("Should have stats")
                expectation.fulfill()
                return
            }
            
            XCTAssertGreaterThan(stats.totalTunes, 0)
            XCTAssertGreaterThan(stats.totalDownloads, 0)
            XCTAssertGreaterThan(stats.uniqueAuthors, 0)
            
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    // MARK: - Report Tune Tests
    
    func testReportTune() async throws {
        // Get a tune
        let expectation = XCTestExpectation(description: "Get tune")
        var tune: CommunityTune?
        
        mockService.searchTunes(filter: TuneLibraryFilter()) { tunes in
            tune = tunes.first
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
        
        guard let testTune = tune else {
            XCTFail("Should have a tune")
            return
        }
        
        // Report the tune (should not throw)
        try await mockService.reportTune(id: testTune.id, reason: "Test report")
        // If we get here, the test passes
    }
    
    // MARK: - Filter Model Tests
    
    func testTuneLibraryFilterIsActive() {
        var filter = TuneLibraryFilter()
        XCTAssertFalse(filter.isActive, "Empty filter should not be active")
        
        filter.searchText = "test"
        XCTAssertTrue(filter.isActive, "Filter with search text should be active")
        
        filter = TuneLibraryFilter()
        filter.vehicleType = "Crawler"
        XCTAssertTrue(filter.isActive, "Filter with vehicle type should be active")
        
        filter = TuneLibraryFilter()
        filter.motorKVRange = 1000...2000
        XCTAssertTrue(filter.isActive, "Filter with KV range should be active")
    }
    
    func testTuneLibraryFilterActiveCount() {
        var filter = TuneLibraryFilter()
        XCTAssertEqual(filter.activeFilterCount, 0)
        
        filter.searchText = "test"
        XCTAssertEqual(filter.activeFilterCount, 1)
        
        filter.vehicleType = "Crawler"
        XCTAssertEqual(filter.activeFilterCount, 2)
        
        filter.motorKVRange = 1000...2000
        XCTAssertEqual(filter.activeFilterCount, 3)
    }
    
    // MARK: - Attribution Tests
    
    func testTuneAttribution() async throws {
        let expectation = XCTestExpectation(description: "Check attribution")
        
        mockService.searchTunes(filter: TuneLibraryFilter()) { tunes in
            for tune in tunes {
                XCTAssertFalse(tune.sharedByName.isEmpty, "Tune should have attribution")
                XCTAssertFalse(tune.sharedBy.uuidString.isEmpty, "Tune should have author ID")
            }
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    // MARK: - Error Message Tests
    
    func testTuneLibraryErrorMessages() {
        let errors: [TuneLibraryError: String] = [
            .networkError("Connection failed"): "Network error: Connection failed",
            .downloadFailed("Timeout"): "Download failed: Timeout",
            .tuneNotFound: "Tune not found in library",
            .alreadyDownloaded: "This tune is already in your profile library",
            .invalidTuneData: "Tune data is invalid or corrupted"
        ]
        
        for (error, expectedMessage) in errors {
            XCTAssertEqual(error.errorDescription, expectedMessage)
        }
    }
}

// MARK: - Tune Library View Model Tests

final class TuneLibraryViewModelTests: XCTestCase {
    
    var viewModel: TuneLibraryViewModel!
    var mockService: MockTuneLibraryService!
    var mockAuthService: MockAuthenticationService!
    var testUserDefaults: UserDefaults!
    
    override func setUp() async throws {
        testUserDefaults = UserDefaults(suiteName: "com.esctuner.test.\(UUID().uuidString)")!
        mockService = MockTuneLibraryService(userDefaults: testUserDefaults)
        mockAuthService = MockAuthenticationService()
        viewModel = TuneLibraryViewModel(
            tuneLibraryService: mockService,
            authService: mockAuthService
        )
    }
    
    override func tearDown() async throws {
        viewModel = nil
        mockService = nil
        mockAuthService = nil
        testUserDefaults = nil
    }
    
    // MARK: - Initial State Tests
    
    func testInitialLoadTunes() async throws {
        let expectation = XCTestExpectation(description: "Load tunes")
        
        // Log in first
        _ = try await mockAuthService.login(email: "test@esctuner.com", password: "password123")
        
        // Wait for tunes to load
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertGreaterThan(self.viewModel.tunes.count, 0, "Should load tunes after login")
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    func testNotAuthenticatedError() async throws {
        // Don't log in
        let expectation = XCTestExpectation(description: "Check error message")
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertNotNil(self.viewModel.errorMessage, "Should show error when not authenticated")
            expectation.fulfill()
        }
        
        await fulfillment(of: [expectation], timeout: 2.0)
    }
    
    // MARK: - Download Tests
    
    func testDownloadAndApplyTune() async throws {
        // Log in
        _ = try await mockAuthService.login(email: "test@esctuner.com", password: "password123")
        
        // Wait for tunes to load
        try await Task.sleep(nanoseconds: 500_000_000)
        
        guard let tune = viewModel.tunes.first else {
            XCTFail("Should have tunes to download")
            return
        }
        
        // Download the tune
        await viewModel.downloadAndApplyTune(tune)
        
        // Verify download
        XCTAssertTrue(viewModel.isTuneDownloaded(tune.id), "Tune should be marked as downloaded")
        XCTAssertNotNil(viewModel.successMessage, "Should show success message")
    }
    
    func testDownloadTuneWhenNotAuthenticated() async throws {
        // Don't log in
        guard let tune = viewModel.tunes.first else {
            XCTFail("Should have tunes (even if not authenticated)")
            return
        }
        
        await viewModel.downloadAndApplyTune(tune)
        
        // Should show error
        XCTAssertNotNil(viewModel.errorMessage, "Should show error when not authenticated")
        XCTAssertFalse(viewModel.isTuneDownloaded(tune.id), "Tune should not be downloaded")
    }
    
    // MARK: - Filter Tests
    
    func testClearFilters() async throws {
        viewModel.filter.searchText = "test"
        viewModel.filter.vehicleType = "Crawler"
        
        viewModel.clearFilters()
        
        XCTAssertFalse(viewModel.filter.isActive, "Filter should be cleared")
        XCTAssertEqual(viewModel.filter.activeFilterCount, 0)
    }
    
    // MARK: - Download Progress Tests
    
    func testDownloadProgressTracking() async throws {
        _ = try await mockAuthService.login(email: "test@esctuner.com", password: "password123")
        
        try await Task.sleep(nanoseconds: 500_000_000)
        
        guard let tune = viewModel.tunes.first else {
            XCTFail("Should have tunes")
            return
        }
        
        // Check initial progress
        XCTAssertNil(viewModel.getDownloadProgress(for: tune.id), "Should have no progress initially")
        
        // Start download (don't wait for completion)
        Task {
            await viewModel.downloadAndApplyTune(tune)
        }
        
        // Progress should be tracked
        // Note: In a real implementation, we'd observe the progress updates
        // For this test, we just verify the method exists and doesn't crash
    }
    
    // MARK: - Report Tune Tests
    
    func testReportTune() async throws {
        _ = try await mockAuthService.login(email: "test@esctuner.com", password: "password123")
        
        try await Task.sleep(nanoseconds: 500_000_000)
        
        guard let tune = viewModel.tunes.first else {
            XCTFail("Should have tunes")
            return
        }
        
        await viewModel.reportTune(tune, reason: "Test report")
        
        // Should show success message
        XCTAssertNotNil(viewModel.successMessage)
    }
}

// MARK: - Community Tune Model Tests

final class CommunityTuneModelTests: XCTestCase {
    
    func testCommunityTuneInitialization() {
        let profile = Profile(
            name: "Test Profile",
            description: "Test Description",
            motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
            parameters: ["throt_set": "100"]
        )
        
        let tune = CommunityTune(
            profile: profile,
            sharedBy: UUID(),
            sharedByName: "TestUser",
            title: "Test Tune",
            description: "Test Description",
            vehicleType: "Basher",
            motorKV: 2050,
            downloadCount: 10
        )
        
        XCTAssertEqual(tune.title, "Test Tune")
        XCTAssertEqual(tune.description, "Test Description")
        XCTAssertEqual(tune.vehicleType, "Basher")
        XCTAssertEqual(tune.motorKV, 2050)
        XCTAssertEqual(tune.downloadCount, 10)
        XCTAssertEqual(tune.sharedByName, "TestUser")
        XCTAssertEqual(tune.profile.name, "Test Profile")
    }
    
    func testCommunityTuneCodable() throws {
        let profile = Profile(
            name: "Test Profile",
            parameters: ["throt_set": "100"]
        )
        
        let tune = CommunityTune(
            profile: profile,
            sharedBy: UUID(),
            sharedByName: "TestUser",
            title: "Test Tune",
            description: "Test Description",
            vehicleType: "Basher",
            motorKV: 2050
        )
        
        // Encode
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(tune)
        
        // Decode
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decodedTune = try decoder.decode(CommunityTune.self, from: data)
        
        XCTAssertEqual(decodedTune.id, tune.id)
        XCTAssertEqual(decodedTune.title, tune.title)
        XCTAssertEqual(decodedTune.motorKV, tune.motorKV)
    }
    
    func testCommunityTuneEquatable() {
        let profile = Profile(name: "Test")
        let userID = UUID()
        
        let tune1 = CommunityTune(
            profile: profile,
            sharedBy: userID,
            sharedByName: "User1",
            title: "Tune1",
            description: "Desc1",
            vehicleType: "Basher",
            motorKV: 2050
        )
        
        let tune2 = CommunityTune(
            profile: profile,
            sharedBy: userID,
            sharedByName: "User1",
            title: "Tune1",
            description: "Desc1",
            vehicleType: "Basher",
            motorKV: 2050
        )
        
        XCTAssertEqual(tune1, tune2, "Identical tunes should be equal")
    }
}

// MARK: - Tune Library Stats Tests

final class TuneLibraryStatsTests: XCTestCase {
    
    func testTuneLibraryStatsInitialization() {
        let stats = TuneLibraryStats(
            totalTunes: 10,
            totalDownloads: 100,
            uniqueAuthors: 5,
            mostPopularVehicleType: "Basher"
        )
        
        XCTAssertEqual(stats.totalTunes, 10)
        XCTAssertEqual(stats.totalDownloads, 100)
        XCTAssertEqual(stats.uniqueAuthors, 5)
        XCTAssertEqual(stats.mostPopularVehicleType, "Basher")
    }
}