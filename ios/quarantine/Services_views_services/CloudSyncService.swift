import Foundation
import Combine

// MARK: - Cloud Sync Service Protocol

/// Abstract interface for cloud synchronization service
protocol CloudSyncServiceProtocol {
    /// Start syncing all pending changes
    func sync() async throws -> SyncResult
    
    /// Queue a change for syncing (offline queue)
    func queueChange(_ change: SyncChange) async throws
    
    /// Get all queued changes
    func getQueuedChanges() async throws -> [SyncChange]
    
    /// Clear the offline queue
    func clearQueue() async throws
    
    /// Get sync status
    var syncStatus: SyncStatus { get }
    
    /// Get last sync timestamp
    var lastSyncDate: Date? { get }
    
    /// Set conflict resolution strategy
    var conflictResolutionStrategy: ConflictResolutionStrategy { get set }
    
    /// Get pending conflicts
    var pendingConflicts: [SyncConflict] { get }
    
    /// Resolve a conflict manually
    func resolveConflict(_ conflict: SyncConflict, with strategy: ConflictResolutionStrategy) async throws
    
    /// Publish sync state changes
    var syncStatePublisher: AnyPublisher<SyncState, Never> { get }
}

/// Sync state for UI updates
enum SyncState: Equatable {
    case idle
    case syncing(progress: Double)
    case synced(lastSync: Date)
    case failed(error: String)
    case conflictDetected(conflicts: [SyncConflict])
    
    var isSyncing: Bool {
        if case .syncing = self { return true }
        return false
    }
}

// MARK: - Cloud Backend Interface

/// Abstract interface for cloud backend operations
protocol CloudBackendProtocol {
    /// Upload a change to the cloud
    func uploadChange(_ change: SyncChange, accessToken: String) async throws -> SyncResult
    
    /// Download all changes for a user
    func downloadChanges(userId: UUID, since: Date?, accessToken: String) async throws -> [SyncChange]
    
    /// Check if remote entity exists and get its version
    func getRemoteEntityVersion(entityType: SyncChange.SyncEntityType, entityId: UUID, accessToken: String) async throws -> Date?
    
    /// Delete an entity from the cloud
    func deleteEntity(entityType: SyncChange.SyncEntityType, entityId: UUID, accessToken: String) async throws
}

// MARK: - Local Sync Queue Storage

/// Protocol for storing offline queue locally
protocol SyncQueueStorageProtocol {
    func saveChange(_ change: SyncChange) throws
    func getAllChanges() throws -> [SyncChange]
    func removeChange(id: UUID) throws
    func clearAll() throws
    func saveLastSyncDate(_ date: Date) throws
    func getLastSyncDate() throws -> Date?
    func saveSyncStatus(_ status: SyncStatus) throws
    func getSyncStatus() throws -> SyncStatus
}

/// UserDefaults implementation of sync queue storage
final class UserDefaultsSyncQueueStorage: SyncQueueStorageProtocol {
    private let userDefaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    private let queueKey = "com.esctuner.sync.queue"
    private let lastSyncKey = "com.esctuner.sync.lastSync"
    private let statusKey = "com.esctuner.sync.status"
    
    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }
    
    func saveChange(_ change: SyncChange) throws {
        var changes = try getAllChanges()
        changes.append(change)
        try saveQueue(changes)
    }
    
    func getAllChanges() throws -> [SyncChange] {
        guard let data = userDefaults.data(forKey: queueKey) else {
            return []
        }
        return try decoder.decode([SyncChange].self, from: data)
    }
    
    func removeChange(id: UUID) throws {
        var changes = try getAllChanges()
        changes.removeAll { $0.id == id }
        try saveQueue(changes)
    }
    
    func clearAll() throws {
        userDefaults.removeObject(forKey: queueKey)
    }
    
    func saveLastSyncDate(_ date: Date) throws {
        let data = try encoder.encode(date)
        userDefaults.set(data, forKey: lastSyncKey)
    }
    
    func getLastSyncDate() throws -> Date? {
        guard let data = userDefaults.data(forKey: lastSyncKey) else {
            return nil
        }
        return try decoder.decode(Date.self, from: data)
    }
    
    func saveSyncStatus(_ status: SyncStatus) throws {
        let data = try encoder.encode(status)
        userDefaults.set(data, forKey: statusKey)
    }
    
    func getSyncStatus() throws -> SyncStatus {
        guard let data = userDefaults.data(forKey: statusKey) else {
            return .neverSynced
        }
        return try decoder.decode(SyncStatus.self, from: data)
    }
    
    private func saveQueue(_ changes: [SyncChange]) throws {
        let data = try encoder.encode(changes)
        userDefaults.set(data, forKey: queueKey)
    }
}

// MARK: - Mock Cloud Backend for Testing

/// Mock cloud backend that simulates server responses
final class MockCloudBackend: CloudBackendProtocol {
    private var remoteChanges: [UUID: [SyncChange]] = [:] // userId -> changes
    private var remoteEntityVersions: [String: Date] = [:] // "entityType:entityId" -> version
    private var shouldFail = false
    
    func setShouldFail(_ shouldFail: Bool) {
        self.shouldFail = shouldFail
    }
    
    func uploadChange(_ change: SyncChange, accessToken: String) async throws -> SyncResult {
        if shouldFail {
            throw CloudSyncError.serverError("Simulated server failure")
        }
        
        // Store the change (in real implementation, this would be a database)
        let userId = extractUserId(from: accessToken)
        if remoteChanges[userId] == nil {
            remoteChanges[userId] = []
        }
        remoteChanges[userId]?.append(change)
        
        // Update entity version
        let key = "\(change.entityType.rawValue):\(change.entityId.uuidString)"
        remoteEntityVersions[key] = change.timestamp
        
        return SyncResult(success: true, syncedChanges: 1)
    }
    
    func downloadChanges(userId: UUID, since: Date?, accessToken: String) async throws -> [SyncChange] {
        if shouldFail {
            throw CloudSyncError.serverError("Simulated server failure")
        }
        
        guard let changes = remoteChanges[userId] else {
            return []
        }
        
        if let since = since {
            return changes.filter { $0.timestamp > since }
        }
        return changes
    }
    
    func getRemoteEntityVersion(entityType: SyncChange.SyncEntityType, entityId: UUID, accessToken: String) async throws -> Date? {
        let key = "\(entityType.rawValue):\(entityId.uuidString)"
        return remoteEntityVersions[key]
    }
    
    func deleteEntity(entityType: SyncChange.SyncEntityType, entityId: UUID, accessToken: String) async throws {
        if shouldFail {
            throw CloudSyncError.serverError("Simulated server failure")
        }
        
        let key = "\(entityType.rawValue):\(entityId.uuidString)"
        remoteEntityVersions.removeValue(forKey: key)
    }
    
    private func extractUserId(from accessToken: String) -> UUID {
        // In real implementation, this would decode JWT or call auth service
        // For mock, we'll use a deterministic UUID based on token
        return UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID()
    }
}

// MARK: - Cloud Sync Service Implementation

/// Implementation of cloud sync service with offline queue
final class CloudSyncService: CloudSyncServiceProtocol {
    private let backend: CloudBackendProtocol
    private let queueStorage: SyncQueueStorageProtocol
    private let authService: AuthenticationServiceProtocol
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    private let syncStateSubject = CurrentValueSubject<SyncState, Never>(.idle)
    var syncStatePublisher: AnyPublisher<SyncState, Never> {
        syncStateSubject.eraseToAnyPublisher()
    }
    
    private var _syncStatus: SyncStatus = .neverSynced
    var syncStatus: SyncStatus {
        get { _syncStatus }
        set {
            _syncStatus = newValue
            try? queueStorage.saveSyncStatus(newValue)
        }
    }
    
    private var _lastSyncDate: Date?
    var lastSyncDate: Date? {
        get { _lastSyncDate }
        set {
            _lastSyncDate = newValue
            if let date = newValue {
                try? queueStorage.saveLastSyncDate(date)
            }
        }
    }
    
    private var _conflictResolutionStrategy: ConflictResolutionStrategy = .lastWriteWins
    var conflictResolutionStrategy: ConflictResolutionStrategy {
        get { _conflictResolutionStrategy }
        set { _conflictResolutionStrategy = newValue }
    }
    
    private var _pendingConflicts: [SyncConflict] = []
    var pendingConflicts: [SyncConflict] {
        _pendingConflicts
    }
    
    init(
        backend: CloudBackendProtocol,
        queueStorage: SyncQueueStorageProtocol,
        authService: AuthenticationServiceProtocol
    ) {
        self.backend = backend
        self.queueStorage = queueStorage
        self.authService = authService
        
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        
        // Restore state from storage
        restoreState()
    }
    
    // MARK: - Sync Operations
    
    func sync() async throws -> SyncResult {
        guard authService.isAuthenticated else {
            throw CloudSyncError.notAuthenticated
        }
        
        syncStatus = .inProgress
        syncStateSubject.send(.syncing(progress: 0.0))
        
        do {
            // Get queued changes
            let queuedChanges = try queueStorage.getAllChanges()
            
            guard !queuedChanges.isEmpty else {
                syncStatus = .synced
                lastSyncDate = Date()
                syncStateSubject.send(.synced(lastSync: Date()))
                return SyncResult(success: true, syncedChanges: 0)
            }
            
            var syncedCount = 0
            var failedCount = 0
            var conflicts: [SyncConflict] = []
            
            // Upload each change
            for (index, change) in queuedChanges.enumerated() {
                do {
                    // Check for conflicts
                    let remoteVersion = try await backend.getRemoteEntityVersion(
                        entityType: change.entityType,
                        entityId: change.entityId,
                        accessToken: authService.currentSession?.accessToken ?? ""
                    )
                    
                    if let remoteVersion = remoteVersion, remoteVersion > change.timestamp {
                        // Conflict detected
                        let conflict = SyncConflict(
                            entityType: change.entityType,
                            entityId: change.entityId,
                            localVersion: change.data,
                            remoteVersion: nil, // Would fetch in real implementation
                            timestamp: Date()
                        )
                        conflicts.append(conflict)
                        
                        // Apply conflict resolution strategy
                        let resolved = try await resolveConflictAutomatically(conflict)
                        if resolved {
                            syncedCount += 1
                        } else {
                            failedCount += 1
                        }
                    } else {
                        // No conflict, upload
                        _ = try await backend.uploadChange(change, accessToken: authService.currentSession?.accessToken ?? "")
                        syncedCount += 1
                        
                        // Remove from queue after successful upload
                        try queueStorage.removeChange(id: change.id)
                    }
                    
                    // Update progress
                    let progress = Double(index + 1) / Double(queuedChanges.count)
                    syncStateSubject.send(.syncing(progress: progress))
                    
                } catch {
                    failedCount += 1
                    // Keep in queue for retry
                }
            }
            
            // Download remote changes
            let remoteChanges = try await backend.downloadChanges(
                userId: authService.currentSession?.userId ?? UUID(),
                since: lastSyncDate,
                accessToken: authService.currentSession?.accessToken ?? ""
            )
            
            // Apply remote changes to local storage
            try await applyRemoteChanges(remoteChanges)
            
            syncStatus = conflicts.isEmpty ? .synced : .conflict
            lastSyncDate = Date()
            
            if conflicts.isEmpty {
                syncStateSubject.send(.synced(lastSync: Date()))
            } else {
                _pendingConflicts = conflicts
                syncStateSubject.send(.conflictDetected(conflicts: conflicts))
            }
            
            return SyncResult(
                success: failedCount == 0,
                syncedChanges: syncedCount,
                failedChanges: failedCount,
                conflicts: conflicts
            )
            
        } catch {
            syncStatus = .failed
            syncStateSubject.send(.failed(error: error.localizedDescription))
            throw error
        }
    }
    
    func queueChange(_ change: SyncChange) async throws {
        try queueStorage.saveChange(change)
    }
    
    func getQueuedChanges() async throws -> [SyncChange] {
        return try queueStorage.getAllChanges()
    }
    
    func clearQueue() async throws {
        try queueStorage.clearAll()
    }
    
    func resolveConflict(_ conflict: SyncConflict, with strategy: ConflictResolutionStrategy) async throws {
        switch strategy {
        case .lastWriteWins:
            // Use local version (already in queue)
            try queueStorage.removeChange(id: conflict.entityId)
            
        case .merge:
            // Merge local and remote versions
            // In real implementation, this would merge profiles/vehicles
            // For now, just keep local version
            break
        }
        
        // Remove from pending conflicts
        _pendingConflicts.removeAll { $0.entityId == conflict.entityId }
        
        if _pendingConflicts.isEmpty {
            syncStatus = .synced
        }
    }
    
    // MARK: - Private Helpers
    
    private func resolveConflictAutomatically(_ conflict: SyncConflict) async throws -> Bool {
        switch conflictResolutionStrategy {
        case .lastWriteWins:
            // Keep local version (it's in the queue)
            return true
            
        case .merge:
            // Would implement merge logic here
            return true
        }
    }
    
    private func applyRemoteChanges(_ changes: [SyncChange]) async throws {
        // In real implementation, this would apply changes to local storage
        // For now, we'll just log them
        for change in changes {
            switch change.entityType {
            case .profile:
                // Would decode and save profile
                break
            case .vehicle:
                // Would decode and save vehicle
                break
            }
        }
    }
    
    private func restoreState() {
        do {
            _syncStatus = try queueStorage.getSyncStatus()
            _lastSyncDate = try queueStorage.getLastSyncDate()
        } catch {
            // If restoration fails, use defaults
            _syncStatus = .neverSynced
            _lastSyncDate = nil
        }
    }
}

// MARK: - Convenience Extensions

extension CloudSyncServiceProtocol {
    /// Create a sync change for a profile
    func queueProfileChange(_ profile: Profile, type: SyncChangeType) async throws {
        let data = try? encoder.encode(profile)
        let change = SyncChange(
            type: type,
            entityType: .profile,
            entityId: profile.id,
            data: data
        )
        try await queueChange(change)
    }
    
    /// Create a sync change for a vehicle
    func queueVehicleChange(_ vehicle: Vehicle, type: SyncChangeType) async throws {
        let data = try? encoder.encode(vehicle)
        let change = SyncChange(
            type: type,
            entityType: .vehicle,
            entityId: vehicle.id,
            data: data
        )
        try await queueChange(change)
    }
    
    /// Check if sync is available (user authenticated)
    var isSyncAvailable: Bool {
        return authService.isAuthenticated
    }
}