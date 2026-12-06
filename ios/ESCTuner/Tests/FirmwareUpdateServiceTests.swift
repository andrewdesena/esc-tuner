import XCTest
@testable import ESCTuner

final class FirmwareUpdateServiceTests: XCTestCase {
    var sut: MockFirmwareUpdateService!
    var cancellables: Set<AnyCancellable>!
    
    override func setUp() {
        super.setUp()
        sut = MockFirmwareUpdateService()
        cancellables = []
    }
    
    override func tearDown() {
        sut = nil
        cancellables = nil
        super.tearDown()
    }
    
    // MARK: - Version Parsing Tests
    
    func testVersionNumberExtraction() {
        // Test "rel" prefix pattern
        let release1 = createMockRelease(tagName: "rel17")
        XCTAssertEqual(release1.versionNumber, 17)
        
        // Test "v" prefix pattern
        let release2 = createMockRelease(tagName: "v1.2.3")
        XCTAssertEqual(release2.versionNumber, 1)
        
        // Test no prefix
        let release3 = createMockRelease(tagName: "16.1")
        XCTAssertEqual(release3.versionNumber, 16)
        
        // Test invalid format
        let release4 = createMockRelease(tagName: "invalid")
        XCTAssertNil(release4.versionNumber)
    }
    
    func testFirmwareAssetFiltering() {
        let release = createMockRelease(tagName: "rel17")
        
        // Should include .bin files that don't contain "BOOT"
        XCTAssertTrue(release.firmwareAssets.contains { $0.name == "AIRBOT1-rev17.3.bin" })
        XCTAssertTrue(release.firmwareAssets.contains { $0.name == "AIRBOT2-rev17.3.bin" })
        
        // Should exclude BOOT files
        XCTAssertFalse(release.firmwareAssets.contains { $0.name == "BOOT1_PA2-rev4.bin" })
        XCTAssertFalse(release.firmwareAssets.contains { $0.name == "BOOT2_PA2-rev4.bin" })
        
        // Should exclude non-.bin files
        XCTAssertFalse(release.firmwareAssets.contains { $0.name == "README.txt" })
    }
    
    // MARK: - Version Comparison Tests
    
    func testVersionComparison() {
        XCTAssertEqual(sut.compareVersions(current: "16.1", latest: "17.3"), .older)
        XCTAssertEqual(sut.compareVersions(current: "17.3", latest: "17.3"), .same)
        XCTAssertEqual(sut.compareVersions(current: "18.0", latest: "17.3"), .newer)
        
        // Test with complex version strings
        XCTAssertEqual(sut.compareVersions(current: "ESCape32 v16.1", latest: "rel17"), .older)
        XCTAssertEqual(sut.compareVersions(current: "rel17", latest: "v18"), .older)
    }
    
    // MARK: - State Management Tests
    
    func testUpdateStateTransitions() async throws {
        // Initial state should be idle
        XCTAssertEqual(sut.updateState.value, .idle)
        
        // After check, should transition to checking then to result
        let expectation = XCTestExpectation(description: "Update check completes")
        
        sut.updateState
            .sink { state in
                switch state {
                case .checking:
                    break // Intermediate state
                case .updateAvailable:
                    expectation.fulfill()
                case .error:
                    expectation.fulfill()
                default:
                    break
                }
            }
            .store(in: &cancellables)
        
        _ = try await sut.checkForUpdates()
        
        await fulfillment(of: [expectation], timeout: 1.0)
    }
    
    func testUpdateAvailableState() async throws {
        let mockRelease = createMockRelease(tagName: "rel17")
        sut.mockReleases = [mockRelease]
        
        let result = try await sut.checkForUpdates()
        
        if case .updateAvailable(let release) = result {
            XCTAssertEqual(release.tagName, "rel17")
            XCTAssertGreaterThan(release.firmwareAssets.count, 0)
        } else {
            XCTFail("Expected updateAvailable state")
        }
    }
    
    func testUpToDateState() async throws {
        sut.mockReleases = [] // No releases
        
        let result = try await sut.checkForUpdates()
        
        XCTAssertEqual(result, .upToDate)
    }
    
    func testErrorState() async throws {
        sut.shouldThrowError = true
        
        do {
            _ = try await sut.checkForUpdates()
            XCTFail("Should have thrown error")
        } catch {
            // Expected
        }
        
        // Check that state is error
        let result = try? await sut.checkForUpdates()
        if case .error = result {
            // Expected
        } else {
            XCTFail("Expected error state")
        }
    }
    
    // MARK: - Helper Methods
    
    private func createMockRelease(tagName: String) -> GitHubRelease {
        let asset1 = FirmwareAsset(
            id: 1,
            name: "AIRBOT1-rev17.3.bin",
            size: 32420,
            downloadCount: 24,
            browserDownloadUrl: "https://example.com/AIRBOT1-rev17.3.bin"
        )
        
        let asset2 = FirmwareAsset(
            id: 2,
            name: "BOOT1_PA2-rev4.bin",
            size: 1760,
            downloadCount: 18,
            browserDownloadUrl: "https://example.com/BOOT1_PA2-rev4.bin"
        )
        
        return GitHubRelease(
            id: 1,
            tagName: tagName,
            name: "Release 17",
            publishedAt: Date(),
            body: "Firmware update release 17",
            assets: [asset1, asset2],
            htmlUrl: "https://github.com/neoxic/ESCape32/releases/tag/\(tagName)"
        )
    }
}

// MARK: - Integration Test with Real API (Optional)

final class GitHubFirmwareUpdateIntegrationTests: XCTestCase {
    var sut: GitHubFirmwareUpdateService!
    
    override func setUp() {
        super.setUp()
        sut = GitHubFirmwareUpdateService()
    }
    
    override func tearDown() {
        sut = nil
        super.tearDown()
    }
    
    func testRealApiCall() async throws {
        // This test makes a real API call - may be skipped in CI
        try XCTSkipIf(ProcessInfo.processInfo.environment["CI"] == "true", "Skipping integration test in CI")
        
        let release = try await sut.getLatestRelease()
        
        XCTAssertNotNil(release)
        XCTAssertNotNil(release?.tagName)
        XCTAssertGreaterThan(release?.assets.count ?? 0, 0)
        
        print("Latest release: \(release?.tagName ?? "unknown")")
        print("Published: \(release?.publishedAt ?? Date())")
    }
}
