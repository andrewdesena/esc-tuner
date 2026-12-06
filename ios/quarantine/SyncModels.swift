import Foundation

// MARK: - Cloud Sync Domain Models

/// A change operation that can be synced to the cloud
enum SyncChangeType: String, Codable {
    case create = "create"
    case update = "update"
    case delete = "delete"
}

/// A change to be synced (profile or vehicle)
struct SyncChange: Codable, Equatable {
    let id: UUID
    let type: SyncChangeType
    let entityType: SyncEntityType
    let entityId: UUID
    let data: Data? // Serialized entity (nil for delete)
    let timestamp: Date
    let deviceInfo: String?
    
    enum SyncEntityType: String, Codable {
        case profile = "profile"
        case vehicle = "vehicle"
    }
    
    init(
        id: UUID = UUID(),
        type: SyncChangeType,
        entityType: SyncEntityType,
        entityId: UUID,
        data: Data? = nil,
        timestamp: Date = Date(),
        deviceInfo: String? = nil
    ) {
        self.id = id
        self.type = type
        self.entityType = entityType
        self.entityId = entityId
        self.data = data
        self.timestamp = timestamp
        self.deviceInfo = deviceInfo
    }
}

/// Sync status for tracking synchronization state
enum SyncStatus: String, Codable {
    case neverSynced = "never_synced"
    case inProgress = "in_progress"
    case synced = "synced"
    case failed = "failed"
    case conflict = "conflict"
}

/// Conflict resolution strategy
enum ConflictResolutionStrategy: String, Codable {
    case lastWriteWins = "last_write_wins"
    case merge = "merge"
}

/// Conflict information when sync detects a conflict
struct SyncConflict: Equatable {
    let entityType: SyncChange.SyncEntityType
    let entityId: UUID
    let localVersion: Data?
    let remoteVersion: Data?
    let timestamp: Date
    
    init(
        entityType: SyncChange.SyncEntityType,
        entityId: UUID,
        localVersion: Data? = nil,
        remoteVersion: Data? = nil,
        timestamp: Date = Date()
    ) {
        self.entityType = entityType
        self.entityId = entityId
        self.localVersion = localVersion
        self.remoteVersion = remoteVersion
        self.timestamp = timestamp
    }
}

/// Result of a sync operation
struct SyncResult {
    let success: Bool
    let syncedChanges: Int
    let failedChanges: Int
    let conflicts: [SyncConflict]
    let error: String?
    
    init(
        success: Bool,
        syncedChanges: Int = 0,
        failedChanges: Int = 0,
        conflicts: [SyncConflict] = [],
        error: String? = nil
    ) {
        self.success = success
        self.syncedChanges = syncedChanges
        self.failedChanges = failedChanges
        self.conflicts = conflicts
        self.error = error
    }
}

// MARK: - Cloud Sync Errors

enum CloudSyncError: Error, LocalizedError {
    case notAuthenticated
    case networkUnavailable
    case serverError(String)
    case conflictDetected(SyncConflict)
    case serializationFailed
    case deserializationFailed
    case unknownError(String)
    
    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "You must be logged in to sync"
        case .networkUnavailable:
            return "Network unavailable. Changes will be queued."
        case .serverError(let message):
            return "Server error: \(message)"
        case .conflictDetected(let conflict):
            return "Sync conflict detected for \(conflict.entityType.rawValue) \(conflict.entityId)"
        case .serializationFailed:
            return "Failed to serialize data for sync"
        case .deserializationFailed:
            return "Failed to deserialize data from sync"
        case .unknownError(let message):
            return "Unknown error: \(message)"
        }
    }
}