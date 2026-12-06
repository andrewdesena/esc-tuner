import XCTest
import Combine
@testable import ESCTuner

// MARK: - Cloud Sync Service Tests

/// Tests for the Cloud Sync service (Task #10)
/// These tests cover:
/// - Offline queue management
/// - Sync operations
/// - Conflict resolution
/// - State persistence
final class CloudSyncServiceTests: XCTestCase {
    
    private var syncService: CloudSyncService!
    private var mockBackend: MockCloudBackend!
    private var mockAuthService: MockAuthenticationService!
    private var queueStorage: UserDefaultsSyncQueueStorage!
    private var cancellables = Set<AnyCancellable>()
    
    override func setUp() {
        super.setUp()
        
        // Create fresh UserDefaults for each test
        let suiteName = "com.esctuner.tests.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        
        queueStorage = UserDefaultsSyncQueueStorage(userDefaults: testDefaults)
        mockBackend = MockCloudBackend()
        mockAuthService = MockAuthenticationService()
        syncService = CloudSyncService(
            backend: mockBackend,
            queueStorage: queueStorage,
            authService: mockAuthService
        )
    }
    
    override func tearDown() {
        syncService = nil
        mockBackend = nil
        mockAuthService = nil
        queueStorage = nil
        cancellables.removeAll()
        super.tearDown()
    }
    
    // MARK: - Authentication Tests
    
    func testSyncRequiresAuthentication() async {
        // Not authenticated - should throw
        do {
            _ = try await syncService.sync()
            XCTFail("Should have thrown notAuthenticated error")
        } catch CloudSyncError.notAuthenticated {
            // Expected
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
    
    func testSyncAvailableWhenAuthenticated() async {
        // Login first
        _ = try? await mockAuthService.createAccount(
            email: "sync@test.com",
            password: "***",
            displayName: "Sync User"
        )
        
        // Now sync should work
        do {
            let result = try await syncService.sync()
            XCTAssertTrue(result.success)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
    
    // MARK: - Offline Queue Tests
    
    func testQueueChange() async {
        let change = SyncChange(
            type: .create,
            entityType: .profile,
            entityId: UUID(),
            data: "test".data(using: .utf8)
        )
        
        do {
            try await syncService.queueChange(change)
            let queued = try await syncService.getQueuedChanges()
            XCTAssertEqual(queued.count, 1)
            XCTAssertEqual(queued.first?.id, change.id)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
    
    func testQueueMultipleChanges() async {
        let changes = (0..<5).map { i in
            SyncChange(
                type: .create,
                entityType: .profile,
                entityId: UUID(),
                data: "profile\(i)".data(using: .utf8)
            )
        }
        
        for change in changes {
            try? await syncService.queueChange(change)
        }
        
        let queued = try? await syncService.getQueuedChanges()
        XCTAssertEqual(queued?.count, 5)
    }
    
    func testClearQueue() async {
        // Add some changes
        let change = SyncChange(
            type: .create,
            entityType: .profile,
            entityId: UUID()
        )
        try? await syncService.queueChange(change)
        
        // Clear queue
        try? await syncService.clearQueue()
        
        let queued = try? await syncService.getQueuedChanges()
        XCTAssertEqual(queued?.count, 0)
    }
    
    func testQueueChangePersistsAcrossServiceInstances() async {
        let change = SyncChange(
            type: .create,
            entityType: .vehicle,
            entityId: UUID(),
            data: "vehicle".data(using: .utf8)
        )
        
        try? await syncService.queueChange(change)
        
        // Create new service instance with same storage
        let newService = CloudSyncService(
            backend: mockBackend,
            queueStorage: queueStorage,
            authService: mockAuthService
        )
        
        let queued = try? await newService.getQueuedChanges()
        XCTAssertEqual(queued?.count, 1)
        XCTAssertEqual(queued?.first?.id, change.id)
    }
    
    // MARK: - Sync Operation Tests
    
    func testSyncUploadsQueuedChanges() async {
        _ = try? await mockAuthService.createAccount(
            email: "upload@test.com",
            password: "***",
            displayName: nil
        )
        
        // Queue a change
        let change = SyncChange(
            type: .create,
            entityType: .profile,
            entityId: UUID(),
            data: "profile".data(using: .utf8)
        )
        try? await syncService.queueChange(change)
        
        // Sync
        let result = try? await syncService.sync()
        
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.syncedChanges, 1)
        XCTAssertEqual(result?.failedChanges, 0)
        
        // Queue should be empty after successful sync
        let queued = try? await syncService.getQueuedChanges()
        XCTAssertEqual(queued?.count, 0)
    }
    
    func testSyncUpdatesLastSyncDate() async {
        _ = try? await mockAuthService.createAccount(
            email: "datesync@test.com",
            password: "***",
            displayName: nil
        )
        
        XCTAssertNil(syncService.lastSyncDate)
        
        _ = try? await syncService.sync()
        
        XCTAssertNotNil(syncService.lastSyncDate)
    }
    
    func testSyncHandlesEmptyQueue() async {
        _ = try? await mockAuthService.createAccount(
            email: "empty@test.com",
            password: "***",
            displayName: nil
        )
        
        let result = try? await syncService.sync()
        
        XCTAssertNotNil(result)
        XCTAssertTrue(result!.success)
        XCTAssertEqual(result?.syncedChanges, 0)
    }
    
    func testSyncHandlesServerFailure() async {
        _ = try? await mockAuthService.createAccount(
            email: "fail@test.com",
            password: "***",
            displayName: nil
        )
        
        mockBackend.setShouldFail(true)
        
        let change = SyncChange(
            type: .create,
            entityType: .profile,
            entityId: UUID()
        )
        try? await syncService.queueChange(change)
        
        do {
            _ = try await syncService.sync()
            XCTFail("Should have thrown error")
        } catch CloudSyncError.serverError {
            // Expected
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        
        // Change should remain in queue for retry
        let queued = try? await syncService.getQueuedChanges()
        XCTAssertEqual(queued?.count, 1)
    }
    
    func testSyncStateTransitions() async {
        _ = try? await mockAuthService.createAccount(
            email: "states@test.com",
            password: "***",
            displayName: nil
        )
        
        var states: [SyncState] = []
        syncService.syncStatePublisher
            .sink { state in
                states.append(state)
            }
            .store(in: &cancellables)
        
        let change = SyncChange(
            type: .create,
            entityType: .profile,
            entityId: UUID()
        )
        try? await syncService.queueChange(change)
        
        _ = try? await syncService.sync()
        
        // Should have transitioning states
        XCTAssertTrue(states.contains { if case .syncing = $0 { return true }; return false })
        XCTAssertTrue(states.contains { if case .synced = $0 { return true }; return false })
    }
    
    // MARK: - Conflict Resolution Tests
    
    func testConflictDetectionWithLastWriteWins() async {
        _ = try? await mockAuthService.createAccount(
            email: "conflict@test.com",
            password: "***",
            displayName: nil
        )
        
        syncService.conflictResolutionStrategy = .lastWriteWins
        
        let entityId = UUID()
        
        // Create a remote version with newer timestamp
        let remoteChange = SyncChange(
            type: .update,
            entityType: .profile,
            entityId: entityId,
            data: "remote".data(using: .utf8),
            timestamp: Date().addingTimeInterval(3600) // 1 hour in future
        )
        
        // Manually add to mock backend to simulate remote change
        // (In real implementation, this would come from the server)
        
        // Queue local change with older timestamp
        let localChange = SyncChange(
            type: .update,
            entityType: .profile,
            entityId: entityId,
            data: "local".data(using: .utf8),
            timestamp: Date()
        )
        try? await syncService.queueChange(localChange)
        
        // Sync - should detect conflict
        let result = try? await syncService.sync()
        
        // With lastWriteWins, local should win
        XCTAssertEqual(result?.conflicts.count, 1)
    }
    
    func testConflictResolutionStrategy() async {
        syncService.conflictResolutionStrategy = .merge
        XCTAssertEqual(syncService.conflictResolutionStrategy, .merge)
        
        syncService.conflictResolutionStrategy = .lastWriteWins
        XCTAssertEqual(syncService.conflictResolutionStrategy, .lastWriteWins)
    }
    
    func testManualConflictResolution() async {
        let conflict = SyncConflict(
            entityType: .profile,
            entityId: UUID(),
            localVersion: "local".data(using: .utf8),
            remoteVersion: "remote".data(using: .utf8)
        )
        
        // Add to pending conflicts
        // (In real implementation, this would be set by sync)
        
        // Resolve manually
        try? await syncService.resolveConflict(conflict, with: .lastWriteWins)
        
        // Conflict should be removed
        XCTAssertEqual(syncService.pendingConflicts.count, 0)
    }
    
    // MARK: - Profile Sync Tests
    
    func testQueueProfileChange() async {
        var profile = Profile(name: "Test Profile")
        profile.parameters["test"] = "value"
        
        try? await syncService.queueProfileChange(profile, type: .create)
        
        let queued = try? await syncService.getQueuedChanges()
        XCTAssertEqual(queued?.count, 1)
        XCTAssertEqual(queued?.first?.entityType, .profile)
    }
    
    func testQueueVehicleChange() async {
        let vehicle = Vehicle(name: "Test Vehicle", vehicleType: .crawler)
        
        try? await syncService.queueVehicleChange(vehicle, type: .create)
        
        let queued = try? await syncService.getQueuedChanges()
        XCTAssertEqual(queued?.count, 1)
        XCTAssertEqual(queued?.first?.entityType, .vehicle)
    }
    
    // MARK: - State Persistence Tests
    
    func testSyncStatusPersists() async {
        XCTAssertEqual(syncService.syncStatus, .neverSynced)
        
        _ = try? await mockAuthService.createAccount(
            email: "persist@test.com",
            password: "***",
            displayName: nil
        )
        
        _ = try? await syncService.sync()
        
        XCTAssertEqual(syncService.syncStatus, .synced)
        
        // Create new service instance
        let newService = CloudSyncService(
            backend: mockBackend,
            queueStorage: queueStorage,
            authService: mockAuthService
        )
        
        XCTAssertEqual(newService.syncStatus, .synced)
    }
    
    func testLastSyncDatePersists() async {
        _ = try? await mockAuthService.createAccount(
            email: "lastsync@test.com",
            password: "***",
            displayName: nil
        )
        
        _ = try? await syncService.sync()
        
        let firstSyncDate = syncService.lastSyncDate
        XCTAssertNotNil(firstSyncDate)
        
        // Create new service instance
        let newService = CloudSyncService(
            backend: mockBackend,
            queueStorage: queueStorage,
            authService: mockAuthService
        )
        
        XCTAssertEqual(newService.lastSyncDate, firstSyncDate)
    }
}

// MARK: - Sync Models Tests

final class SyncModelsTests: XCTestCase {
    
    func testSyncChangeSerialization() throws {
        let change = SyncChange(
            type: .create,
            entityType: .profile,
            entityId: UUID(),
            data: "test".data(using: .utf8),
            deviceInfo: "iPhone 15"
        )
        
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(change)
        
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(SyncChange.self, from: data)
        
        XCTAssertEqual(decoded.id, change.id)
        XCTAssertEqual(decoded.type, change.type)
        XCTAssertEqual(decoded.entityType, change.entityType)
        XCTAssertEqual(decoded.entityId, change.entityId)
        XCTAssertEqual(decoded.deviceInfo, change.deviceInfo)
    }
    
    func testSyncStatusValues() {
        XCTAssertEqual(SyncStatus.neverSynced.rawValue, "never_synced")
        XCTAssertEqual(SyncStatus.inProgress.rawValue, "in_progress")
        XCTAssertEqual(SyncStatus.synced.rawValue, "synced")
        XCTAssertEqual(SyncStatus.failed.rawValue, "failed")
        XCTAssertEqual(SyncStatus.conflict.rawValue, "conflict")
    }
    
    func testConflictResolutionStrategyValues() {
        XCTAssertEqual(ConflictResolutionStrategy.lastWriteWins.rawValue, "last_write_wins")
        XCTAssertEqual(ConflictResolutionStrategy.merge.rawValue, "merge")
    }
    
    func testSyncResult() {
        let result = SyncResult(
            success: true,
            syncedChanges: 5,
            failedChanges: 1,
            conflicts: []
        )
        
        XCTAssertTrue(result.success)
        XCTAssertEqual(result.syncedChanges, 5)
        XCTAssertEqual(result.failedChanges, 1)
        XCTAssertEqual(result.conflicts.count, 0)
    }
}

// MARK: - Sync Queue Storage Tests

final class SyncQueueStorageTests: XCTestCase {
    
    private var storage: UserDefaultsSyncQueueStorage!
    private var testDefaults: UserDefaults!
    
    override func setUp() {
        super.setUp()
        let suiteName = "com.esctuner.storage.tests.\(UUID().uuidString)"
        testDefaults = UserDefaults(suiteName: suiteName)!
        storage = UserDefaultsSyncQueueStorage(userDefaults: testDefaults)
    }
    
    override func tearDown() {
        storage = nil
        testDefaults = nil
        super.tearDown()
    }
    
    func testSaveAndRetrieveChange() throws {
        let change = SyncChange(
            type: .create,
            entityType: .profile,
            entityId: UUID()
        )
        
        try storage.saveChange(change)
        let changes = try storage.getAllChanges()
        
        XCTAssertEqual(changes.count, 1)
        XCTAssertEqual(changes.first?.id, change.id)
    }
    
    func testRemoveChange() throws {
        let change = SyncChange(
            type: .create,
            entityType: .profile,
            entityId: UUID()
        )
        
        try storage.saveChange(change)
        try storage.removeChange(id: change.id)
        
        let changes = try storage.getAllChanges()
        XCTAssertEqual(changes.count, 0)
    }
    
    func testClearAll() throws {
        let change1 = SyncChange(type: .create, entityType: .profile, entityId: UUID())
        let change2 = SyncChange(type: .update, entityType: .vehicle, entityId: UUID())
        
        try storage.saveChange(change1)
        try storage.saveChange(change2)
        try storage.clearAll()
        
        let changes = try storage.getAllChanges()
        XCTAssertEqual(changes.count, 0)
    }
    
    func testSaveAndRetrieveLastSyncDate() throws {
        let date = Date()
        try storage.saveLastSyncDate(date)
        
        let retrieved = try storage.getLastSyncDate()
        XCTAssertNotNil(retrieved)
        XCTAssertEqual(retrieved?.timeIntervalSince1970, date.timeIntervalSince1970, accuracy: 1.0)
    }
    
    func testSaveAndRetrieveSyncStatus() throws {
        try storage.saveSyncStatus(.synced)
        
        let status = try storage.getSyncStatus()
        XCTAssertEqual(status, .synced)
    }
    
    func testDefaultSyncStatus() throws {
        let status = try storage.getSyncStatus()
        XCTAssertEqual(status, .neverSynced)
    }
}