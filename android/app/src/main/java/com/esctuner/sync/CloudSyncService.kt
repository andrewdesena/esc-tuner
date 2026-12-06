package com.esctuner.sync

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

// MARK: - Cloud Sync Domain Models

/**
 * A change operation that can be synced to the cloud
 */
enum class SyncChangeType {
    CREATE,
    UPDATE,
    DELETE;
    
    fun toValue(): String = when (this) {
        CREATE -> "create"
        UPDATE -> "update"
        DELETE -> "delete"
    }
    
    companion object {
        fun fromValue(value: String): SyncChangeType = when (value) {
            "create" -> CREATE
            "update" -> UPDATE
            "delete" -> DELETE
            else -> throw IllegalArgumentException("Unknown sync change type: $value")
        }
    }
}

/**
 * A change to be synced (profile or vehicle)
 */
data class SyncChange(
    val id: String = UUID.randomUUID().toString(),
    val type: SyncChangeType,
    val entityType: SyncEntityType,
    val entityId: String,
    val data: String? = null, // Serialized entity as JSON string (null for delete)
    val timestamp: Long = System.currentTimeMillis(),
    val deviceInfo: String? = null
) {
    enum class SyncEntityType {
        PROFILE,
        VEHICLE;
        
        fun toValue(): String = when (this) {
            PROFILE -> "profile"
            VEHICLE -> "vehicle"
        }
        
        companion object {
            fun fromValue(value: String): SyncEntityType = when (value) {
                "profile" -> PROFILE
                "vehicle" -> VEHICLE
                else -> throw IllegalArgumentException("Unknown sync entity type: $value")
            }
        }
    }
    
    fun toJson(): JSONObject {
        return JSONObject().apply {
            put("id", id)
            put("type", type.toValue())
            put("entityType", entityType.toValue())
            put("entityId", entityId)
            put("timestamp", timestamp)
            if (data != null) put("data", data)
            if (deviceInfo != null) put("deviceInfo", deviceInfo)
        }
    }
    
    companion object {
        fun fromJson(json: JSONObject): SyncChange {
            return SyncChange(
                id = json.getString("id"),
                type = SyncChangeType.fromValue(json.getString("type")),
                entityType = SyncEntityType.fromValue(json.getString("entityType")),
                entityId = json.getString("entityId"),
                data = if (json.has("data")) json.getString("data") else null,
                timestamp = json.optLong("timestamp", System.currentTimeMillis()),
                deviceInfo = if (json.has("deviceInfo")) json.getString("deviceInfo") else null
            )
        }
    }
}

/**
 * Sync status for tracking synchronization state
 */
enum class SyncStatus {
    NEVER_SYNCED,
    IN_PROGRESS,
    SYNCED,
    FAILED,
    CONFLICT;
    
    fun toValue(): String = when (this) {
        NEVER_SYNCED -> "never_synced"
        IN_PROGRESS -> "in_progress"
        SYNCED -> "synced"
        FAILED -> "failed"
        CONFLICT -> "conflict"
    }
    
    companion object {
        fun fromValue(value: String): SyncStatus = when (value) {
            "never_synced" -> NEVER_SYNCED
            "in_progress" -> IN_PROGRESS
            "synced" -> SYNCED
            "failed" -> FAILED
            "conflict" -> CONFLICT
            else -> NEVER_SYNCED
        }
    }
}

/**
 * Conflict resolution strategy
 */
enum class ConflictResolutionStrategy {
    LAST_WRITE_WINS,
    MERGE;
    
    fun toValue(): String = when (this) {
        LAST_WRITE_WINS -> "last_write_wins"
        MERGE -> "merge"
    }
    
    companion object {
        fun fromValue(value: String): ConflictResolutionStrategy = when (value) {
            "last_write_wins" -> LAST_WRITE_WINS
            "merge" -> MERGE
            else -> LAST_WRITE_WINS
        }
    }
}

/**
 * Conflict information when sync detects a conflict
 */
data class SyncConflict(
    val entityType: SyncChange.SyncEntityType,
    val entityId: String,
    val localVersion: String? = null,
    val remoteVersion: String? = null,
    val timestamp: Long = System.currentTimeMillis()
)

/**
 * Result of a sync operation
 */
data class SyncResult(
    val success: Boolean,
    val syncedChanges: Int = 0,
    val failedChanges: Int = 0,
    val conflicts: List<SyncConflict> = emptyList(),
    val error: String? = null
)

/**
 * Sync state for UI updates
 */
sealed class SyncState {
    object Idle : SyncState()
    data class Syncing(val progress: Double) : SyncState()
    data class Synced(val lastSync: Long) : SyncState()
    data class Failed(val error: String) : SyncState()
    data class ConflictDetected(val conflicts: List<SyncConflict>) : SyncState()
    
    val isSyncing: Boolean
        get() = this is Syncing
}

// MARK: - Cloud Sync Errors

sealed class CloudSyncError(message: String) : Exception(message) {
    class NotAuthenticated : CloudSyncError("You must be logged in to sync")
    class NetworkUnavailable : CloudSyncError("Network unavailable. Changes will be queued.")
    class ServerError(message: String) : CloudSyncError("Server error: $message")
    class ConflictDetected(val conflict: SyncConflict) : CloudSyncError("Sync conflict detected for ${conflict.entityType} ${conflict.entityId}")
    class SerializationFailed : CloudSyncError("Failed to serialize data for sync")
    class DeserializationFailed : CloudSyncError("Failed to deserialize data from sync")
    class UnknownError(message: String) : CloudSyncError("Unknown error: $message")
}

// MARK: - Cloud Backend Interface

/**
 * Abstract interface for cloud backend operations
 */
interface CloudBackend {
    /**
     * Upload a change to the cloud
     */
    suspend fun uploadChange(change: SyncChange, accessToken: String): SyncResult
    
    /**
     * Download all changes for a user
     */
    suspend fun downloadChanges(userId: String, since: Long?, accessToken: String): List<SyncChange>
    
    /**
     * Check if remote entity exists and get its version
     */
    suspend fun getRemoteEntityVersion(entityType: SyncChange.SyncEntityType, entityId: String, accessToken: String): Long?
    
    /**
     * Delete an entity from the cloud
     */
    suspend fun deleteEntity(entityType: SyncChange.SyncEntityType, entityId: String, accessToken: String)
}

/**
 * Mock cloud backend that simulates server responses
 */
class MockCloudBackend : CloudBackend {
    private val remoteChanges = mutableMapOf<String, MutableList<SyncChange>>() // userId -> changes
    private val remoteEntityVersions = mutableMapOf<String, Long>() // "entityType:entityId" -> version
    private var shouldFail = false
    
    fun setShouldFail(shouldFail: Boolean) {
        this.shouldFail = shouldFail
    }
    
    override suspend fun uploadChange(change: SyncChange, accessToken: String): SyncResult {
        if (shouldFail) {
            throw CloudSyncError.ServerError("Simulated server failure")
        }
        
        // Store the change (in real implementation, this would be a database)
        val userId = extractUserIdFrom(accessToken)
        if (!remoteChanges.containsKey(userId)) {
            remoteChanges[userId] = mutableListOf()
        }
        remoteChanges[userId]?.add(change)
        
        // Update entity version
        val key = "${change.entityType.toValue()}:${change.entityId}"
        remoteEntityVersions[key] = change.timestamp
        
        return SyncResult(success = true, syncedChanges = 1)
    }
    
    override suspend fun downloadChanges(userId: String, since: Long?, accessToken: String): List<SyncChange> {
        if (shouldFail) {
            throw CloudSyncError.ServerError("Simulated server failure")
        }
        
        val changes = remoteChanges[userId] ?: return emptyList()
        
        return if (since != null) {
            changes.filter { it.timestamp > since }
        } else {
            changes.toList()
        }
    }
    
    override suspend fun getRemoteEntityVersion(entityType: SyncChange.SyncEntityType, entityId: String, accessToken: String): Long? {
        val key = "${entityType.toValue()}:${entityId}"
        return remoteEntityVersions[key]
    }
    
    override suspend fun deleteEntity(entityType: SyncChange.SyncEntityType, entityId: String, accessToken: String) {
        if (shouldFail) {
            throw CloudSyncError.ServerError("Simulated server failure")
        }
        
        val key = "${entityType.toValue()}:${entityId}"
        remoteEntityVersions.remove(key)
    }
    
    private fun extractUserIdFrom(accessToken: String): String {
        // In real implementation, this would decode JWT or call auth service
        // For mock, we'll use a deterministic UUID based on token
        return "00000000-0000-0000-0000-000000000001"
    }
}

// MARK: - Sync Queue Storage Interface

/**
 * Protocol for storing offline queue locally
 */
interface SyncQueueStorage {
    fun saveChange(change: SyncChange)
    fun getAllChanges(): List<SyncChange>
    fun removeChange(id: String)
    fun clearAll()
    fun saveLastSyncDate(date: Long)
    fun getLastSyncDate(): Long?
    fun saveSyncStatus(status: SyncStatus)
    fun getSyncStatus(): SyncStatus
}

/**
 * SharedPreferences implementation of sync queue storage
 */
class SharedPreferencesSyncQueueStorage(
    private val prefs: android.content.SharedPreferences
) : SyncQueueStorage {
    
    companion object {
        private const val KEY_QUEUE = "sync_queue"
        private const val KEY_LAST_SYNC = "sync_last_sync"
        private const val KEY_STATUS = "sync_status"
    }
    
    override fun saveChange(change: SyncChange) {
        val changes = getAllChanges().toMutableList()
        changes.add(change)
        saveQueue(changes)
    }
    
    override fun getAllChanges(): List<SyncChange> {
        val jsonString = prefs.getString(KEY_QUEUE, "[]") ?: "[]"
        
        return try {
            val jsonArray = JSONArray(jsonString)
            (0 until jsonArray.length()).map { i ->
                SyncChange.fromJson(jsonArray.getJSONObject(i))
            }
        } catch (e: Exception) {
            emptyList()
        }
    }
    
    override fun removeChange(id: String) {
        val changes = getAllChanges().toMutableList()
        changes.removeAll { it.id == id }
        saveQueue(changes)
    }
    
    override fun clearAll() {
        prefs.edit().remove(KEY_QUEUE).apply()
    }
    
    override fun saveLastSyncDate(date: Long) {
        prefs.edit().putLong(KEY_LAST_SYNC, date).apply()
    }
    
    override fun getLastSyncDate(): Long? {
        val value = prefs.getLong(KEY_LAST_SYNC, 0)
        return if (value > 0) value else null
    }
    
    override fun saveSyncStatus(status: SyncStatus) {
        prefs.edit().putString(KEY_STATUS, status.toValue()).apply()
    }
    
    override fun getSyncStatus(): SyncStatus {
        val value = prefs.getString(KEY_STATUS, "never_synced") ?: "never_synced"
        return SyncStatus.fromValue(value)
    }
    
    private fun saveQueue(changes: List<SyncChange>) {
        val jsonArray = JSONArray()
        changes.forEach { change ->
            jsonArray.put(change.toJson())
        }
        prefs.edit().putString(KEY_QUEUE, jsonArray.toString()).apply()
    }
}

// MARK: - Cloud Sync Service Interface

/**
 * Abstract interface for cloud synchronization service
 */
interface CloudSyncService {
    /**
     * Start syncing all pending changes
     */
    suspend fun sync(): SyncResult
    
    /**
     * Queue a change for syncing (offline queue)
     */
    suspend fun queueChange(change: SyncChange)
    
    /**
     * Queue a profile change
     */
    suspend fun queueProfileChange(profileJson: String, type: SyncChangeType)
    
    /**
     * Queue a vehicle change
     */
    suspend fun queueVehicleChange(vehicleJson: String, type: SyncChangeType)
    
    /**
     * Get all queued changes
     */
    suspend fun getQueuedChanges(): List<SyncChange>
    
    /**
     * Clear the offline queue
     */
    suspend fun clearQueue()
    
    /**
     * Get sync status
     */
    val syncStatus: SyncStatus
    
    /**
     * Get last sync timestamp
     */
    val lastSyncDate: Long?
    
    /**
     * Set conflict resolution strategy
     */
    var conflictResolutionStrategy: ConflictResolutionStrategy
    
    /**
     * Get pending conflicts
     */
    val pendingConflicts: List<SyncConflict>
    
    /**
     * Resolve a conflict manually
     */
    suspend fun resolveConflict(conflict: SyncConflict, strategy: ConflictResolutionStrategy)
    
    /**
     * Publish sync state changes
     */
    val syncState: StateFlow<SyncState>
}

// MARK: - Cloud Sync Service Implementation

/**
 * Implementation of cloud sync service with offline queue
 */
class CloudSyncServiceImpl(
    private val backend: CloudBackend,
    private val queueStorage: SyncQueueStorage,
    private val authService: com.esctuner.auth.AuthenticationService
) : CloudSyncService {
    
    private val _syncState = MutableStateFlow<SyncState>(SyncState.Idle)
    override val syncState: StateFlow<SyncState> = _syncState.asStateFlow()
    
    override var syncStatus: SyncStatus = SyncStatus.NEVER_SYNCED
        private set
    
    override var lastSyncDate: Long? = null
        private set
    
    override var conflictResolutionStrategy: ConflictResolutionStrategy = ConflictResolutionStrategy.LAST_WRITE_WINS
    
    private val _pendingConflicts = mutableListOf<SyncConflict>()
    override val pendingConflicts: List<SyncConflict> = _pendingConflicts
    
    init {
        // Restore state from storage
        restoreState()
    }
    
    override suspend fun sync(): SyncResult {
        if (!authService.isAuthenticated) {
            throw CloudSyncError.NotAuthenticated()
        }
        
        syncStatus = SyncStatus.IN_PROGRESS
        _syncState.value = SyncState.Syncing(0.0)
        
        return try {
            // Get queued changes
            val queuedChanges = queueStorage.getAllChanges()
            
            if (queuedChanges.isEmpty()) {
                syncStatus = SyncStatus.SYNCED
                lastSyncDate = System.currentTimeMillis()
                queueStorage.saveLastSyncDate(lastSyncDate!!)
                _syncState.value = SyncState.Synced(lastSyncDate!!)
                return SyncResult(success = true, syncedChanges = 0)
            }
            
            var syncedCount = 0
            var failedCount = 0
            val conflicts = mutableListOf<SyncConflict>()
            
            // Upload each change
            queuedChanges.forEachIndexed { index, change ->
                try {
                    // Check for conflicts
                    val remoteVersion = backend.getRemoteEntityVersion(
                        entityType = change.entityType,
                        entityId = change.entityId,
                        accessToken = authService.currentSession?.accessToken ?: ""
                    )
                    
                    if (remoteVersion != null && remoteVersion > change.timestamp) {
                        // Conflict detected
                        val conflict = SyncConflict(
                            entityType = change.entityType,
                            entityId = change.entityId,
                            localVersion = change.data,
                            remoteVersion = null, // Would fetch in real implementation
                            timestamp = System.currentTimeMillis()
                        )
                        conflicts.add(conflict)
                        
                        // Apply conflict resolution strategy
                        val resolved = resolveConflictAutomatically(conflict)
                        if (resolved) {
                            syncedCount++
                        } else {
                            failedCount++
                        }
                    } else {
                        // No conflict, upload
                        backend.uploadChange(change, accessToken = authService.currentSession?.accessToken ?: "")
                        syncedCount++
                        
                        // Remove from queue after successful upload
                        queueStorage.removeChange(change.id)
                    }
                    
                    // Update progress
                    val progress = (index + 1).toDouble() / queuedChanges.size
                    _syncState.value = SyncState.Syncing(progress)
                    
                } catch (e: Exception) {
                    failedCount++
                    // Keep in queue for retry
                }
            }
            
            // Download remote changes
            val remoteChanges = backend.downloadChanges(
                userId = authService.currentSession?.userId ?: "",
                since = lastSyncDate,
                accessToken = authService.currentSession?.accessToken ?: ""
            )
            
            // Apply remote changes to local storage
            applyRemoteChanges(remoteChanges)
            
            syncStatus = if (conflicts.isEmpty()) SyncStatus.SYNCED else SyncStatus.CONFLICT
            lastSyncDate = System.currentTimeMillis()
            queueStorage.saveLastSyncDate(lastSyncDate!!)
            
            if (conflicts.isEmpty()) {
                _syncState.value = SyncState.Synced(lastSyncDate!!)
            } else {
                _pendingConflicts.addAll(conflicts)
                _syncState.value = SyncState.ConflictDetected(conflicts)
            }
            
            SyncResult(
                success = failedCount == 0,
                syncedChanges = syncedCount,
                failedChanges = failedCount,
                conflicts = conflicts
            )
            
        } catch (e: Exception) {
            syncStatus = SyncStatus.FAILED
            _syncState.value = SyncState.Failed(e.message ?: "Unknown error")
            throw e
        }
    }
    
    override suspend fun queueChange(change: SyncChange) {
        queueStorage.saveChange(change)
    }
    
    override suspend fun queueProfileChange(profileJson: String, type: SyncChangeType) {
        val profile = JSONObject(profileJson)
        val change = SyncChange(
            type = type,
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = profile.getString("id"),
            data = profileJson
        )
        queueChange(change)
    }
    
    override suspend fun queueVehicleChange(vehicleJson: String, type: SyncChangeType) {
        val vehicle = JSONObject(vehicleJson)
        val change = SyncChange(
            type = type,
            entityType = SyncChange.SyncEntityType.VEHICLE,
            entityId = vehicle.getString("id"),
            data = vehicleJson
        )
        queueChange(change)
    }
    
    override suspend fun getQueuedChanges(): List<SyncChange> {
        return queueStorage.getAllChanges()
    }
    
    override suspend fun clearQueue() {
        queueStorage.clearAll()
    }
    
    override suspend fun resolveConflict(conflict: SyncConflict, strategy: ConflictResolutionStrategy) {
        when (strategy) {
            ConflictResolutionStrategy.LAST_WRITE_WINS -> {
                // Use local version (already in queue)
                queueStorage.removeChange(conflict.entityId)
            }
            ConflictResolutionStrategy.MERGE -> {
                // Merge local and remote versions
                // In real implementation, this would merge profiles/vehicles
                // For now, just keep local version
            }
        }
        
        // Remove from pending conflicts
        _pendingConflicts.removeAll { it.entityId == conflict.entityId }
        
        if (_pendingConflicts.isEmpty()) {
            syncStatus = SyncStatus.SYNCED
        }
    }
    
    private suspend fun resolveConflictAutomatically(conflict: SyncConflict): Boolean {
        return when (conflictResolutionStrategy) {
            ConflictResolutionStrategy.LAST_WRITE_WINS -> {
                // Keep local version (it's in the queue)
                true
            }
            ConflictResolutionStrategy.MERGE -> {
                // Would implement merge logic here
                true
            }
        }
    }
    
    private suspend fun applyRemoteChanges(changes: List<SyncChange>) {
        // In real implementation, this would apply changes to local storage
        // For now, we'll just log them
        changes.forEach { change ->
            when (change.entityType) {
                SyncChange.SyncEntityType.PROFILE -> {
                    // Would decode and save profile
                }
                SyncChange.SyncEntityType.VEHICLE -> {
                    // Would decode and save vehicle
                }
            }
        }
    }
    
    private fun restoreState() {
        syncStatus = queueStorage.getSyncStatus()
        lastSyncDate = queueStorage.getLastSyncDate()
    }
}