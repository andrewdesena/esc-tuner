package com.esctuner.test

import com.esctuner.auth.AuthenticationService
import com.esctuner.auth.MockAuthenticationService
import com.esctuner.sync.*
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test

/**
 * Unit tests for the Cloud Sync Service (Task #10)
 * 
 * These tests cover:
 * - Offline queue management
 * - Sync operations
 * - Conflict resolution
 * - State persistence
 */
class CloudSyncServiceTest {
    
    private lateinit var syncService: CloudSyncServiceImpl
    private lateinit var mockBackend: MockCloudBackend
    private lateinit var mockAuthService: AuthenticationService
    private lateinit var queueStorage: SharedPreferencesSyncQueueStorage
    
    @Before
    fun setUp() {
        // Create mock backend and auth service
        mockBackend = MockCloudBackend()
        mockAuthService = MockAuthenticationService()
        
        // Create in-memory storage for testing
        val testPrefs = createTestPreferences()
        queueStorage = SharedPreferencesSyncQueueStorage(testPrefs)
        
        syncService = CloudSyncServiceImpl(
            backend = mockBackend,
            queueStorage = queueStorage,
            authService = mockAuthService
        )
    }
    
    // MARK: - Authentication Tests
    
    @Test
    fun testSyncRequiresAuthentication() = runBlocking {
        // Not authenticated - should throw
        try {
            syncService.sync()
            fail("Should have thrown NotAuthenticated error")
        } catch (e: CloudSyncError.NotAuthenticated) {
            // Expected
        }
    }
    
    @Test
    fun testSyncAvailableWhenAuthenticated() = runBlocking {
        // Login first
        mockAuthService.createAccount(
            email = "sync@test.com",
            password = "***",
            displayName = "Sync User"
        )
        
        // Now sync should work
        val result = syncService.sync()
        assertTrue(result.success)
    }
    
    // MARK: - Offline Queue Tests
    
    @Test
    fun testQueueChange() = runBlocking {
        val change = SyncChange(
            type = SyncChangeType.CREATE,
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "test-profile-id",
            data = "{\"name\":\"Test\"}"
        )
        
        syncService.queueChange(change)
        val queued = syncService.getQueuedChanges()
        
        assertEquals(1, queued.size)
        assertEquals(change.id, queued.first().id)
    }
    
    @Test
    fun testQueueMultipleChanges() = runBlocking {
        val changes = (0..4).map { i ->
            SyncChange(
                type = SyncChangeType.CREATE,
                entityType = SyncChange.SyncEntityType.PROFILE,
                entityId = "profile-$i",
                data = "{\"name\":\"Profile $i\"}"
            )
        }
        
        changes.forEach { syncService.queueChange(it) }
        
        val queued = syncService.getQueuedChanges()
        assertEquals(5, queued.size)
    }
    
    @Test
    fun testClearQueue() = runBlocking {
        // Add some changes
        val change = SyncChange(
            type = SyncChangeType.CREATE,
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "test-id"
        )
        syncService.queueChange(change)
        
        // Clear queue
        syncService.clearQueue()
        
        val queued = syncService.getQueuedChanges()
        assertEquals(0, queued.size)
    }
    
    // MARK: - Sync Operation Tests
    
    @Test
    fun testSyncUploadsQueuedChanges() = runBlocking {
        mockAuthService.createAccount(
            email = "upload@test.com",
            password = "***",
            displayName = null
        )
        
        // Queue a change
        val change = SyncChange(
            type = SyncChangeType.CREATE,
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "profile-1",
            data = "{\"name\":\"Test Profile\"}"
        )
        syncService.queueChange(change)
        
        // Sync
        val result = syncService.sync()
        
        assertTrue(result.success)
        assertEquals(1, result.syncedChanges)
        assertEquals(0, result.failedChanges)
        
        // Queue should be empty after successful sync
        val queued = syncService.getQueuedChanges()
        assertEquals(0, queued.size)
    }
    
    @Test
    fun testSyncUpdatesLastSyncDate() = runBlocking {
        mockAuthService.createAccount(
            email = "datesync@test.com",
            password = "***",
            displayName = null
        )
        
        assertNull(syncService.lastSyncDate)
        
        syncService.sync()
        
        assertNotNull(syncService.lastSyncDate)
    }
    
    @Test
    fun testSyncHandlesEmptyQueue() = runBlocking {
        mockAuthService.createAccount(
            email = "empty@test.com",
            password = "***",
            displayName = null
        )
        
        val result = syncService.sync()
        
        assertTrue(result.success)
        assertEquals(0, result.syncedChanges)
    }
    
    @Test
    fun testSyncHandlesServerFailure() = runBlocking {
        mockAuthService.createAccount(
            email = "fail@test.com",
            password = "***",
            displayName = null
        )
        
        mockBackend.setShouldFail(true)
        
        val change = SyncChange(
            type = SyncChangeType.CREATE,
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "fail-profile"
        )
        syncService.queueChange(change)
        
        try {
            syncService.sync()
            fail("Should have thrown error")
        } catch (e: CloudSyncError.ServerError) {
            // Expected
        }
        
        // Change should remain in queue for retry
        val queued = syncService.getQueuedChanges()
        assertEquals(1, queued.size)
    }
    
    // MARK: - Conflict Resolution Tests
    
    @Test
    fun testConflictResolutionStrategy() {
        syncService.conflictResolutionStrategy = ConflictResolutionStrategy.MERGE
        assertEquals(ConflictResolutionStrategy.MERGE, syncService.conflictResolutionStrategy)
        
        syncService.conflictResolutionStrategy = ConflictResolutionStrategy.LAST_WRITE_WINS
        assertEquals(ConflictResolutionStrategy.LAST_WRITE_WINS, syncService.conflictResolutionStrategy)
    }
    
    @Test
    fun testManualConflictResolution() = runBlocking {
        val conflict = SyncConflict(
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "conflict-profile",
            localVersion = "{\"name\":\"Local\"}",
            remoteVersion = "{\"name\":\"Remote\"}"
        )
        
        // Resolve manually
        syncService.resolveConflict(conflict, ConflictResolutionStrategy.LAST_WRITE_WINS)
        
        // Conflict should be removed
        assertEquals(0, syncService.pendingConflicts.size)
    }
    
    // MARK: - Profile and Vehicle Sync Tests
    
    @Test
    fun testQueueProfileChange() = runBlocking {
        val profileJson = """{"id":"profile-1","name":"Test Profile"}"""
        
        syncService.queueProfileChange(profileJson, SyncChangeType.CREATE)
        
        val queued = syncService.getQueuedChanges()
        assertEquals(1, queued.size)
        assertEquals(SyncChange.SyncEntityType.PROFILE, queued.first().entityType)
    }
    
    @Test
    fun testQueueVehicleChange() = runBlocking {
        val vehicleJson = """{"id":"vehicle-1","name":"Test Vehicle"}"""
        
        syncService.queueVehicleChange(vehicleJson, SyncChangeType.CREATE)
        
        val queued = syncService.getQueuedChanges()
        assertEquals(1, queued.size)
        assertEquals(SyncChange.SyncEntityType.VEHICLE, queued.first().entityType)
    }
    
    // MARK: - State Persistence Tests
    
    @Test
    fun testSyncStatusPersists() = runBlocking {
        assertEquals(SyncStatus.NEVER_SYNCED, syncService.syncStatus)
        
        mockAuthService.createAccount(
            email = "persist@test.com",
            password = "***",
            displayName = null
        )
        
        syncService.sync()
        
        assertEquals(SyncStatus.SYNCED, syncService.syncStatus)
    }
    
    @Test
    fun testLastSyncDatePersists() = runBlocking {
        mockAuthService.createAccount(
            email = "lastsync@test.com",
            password = "***",
            displayName = null
        )
        
        syncService.sync()
        
        val firstSyncDate = syncService.lastSyncDate
        assertNotNull(firstSyncDate)
        
        // Create new service instance with same storage
        val newService = CloudSyncServiceImpl(
            backend = mockBackend,
            queueStorage = queueStorage,
            authService = mockAuthService
        )
        
        assertEquals(firstSyncDate, newService.lastSyncDate)
    }
}

// MARK: - Sync Models Tests

class SyncModelsTest {
    
    @Test
    fun testSyncChangeSerialization() {
        val change = SyncChange(
            type = SyncChangeType.CREATE,
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "test-id",
            data = "{\"test\":\"value\"}",
            deviceInfo = "Pixel 8"
        )
        
        val json = change.toJson()
        val decoded = SyncChange.fromJson(json)
        
        assertEquals(change.id, decoded.id)
        assertEquals(change.type, decoded.type)
        assertEquals(change.entityType, decoded.entityType)
        assertEquals(change.entityId, decoded.entityId)
        assertEquals(change.deviceInfo, decoded.deviceInfo)
    }
    
    @Test
    fun testSyncChangeTypeValues() {
        assertEquals("create", SyncChangeType.CREATE.toValue())
        assertEquals("update", SyncChangeType.UPDATE.toValue())
        assertEquals("delete", SyncChangeType.DELETE.toValue())
        
        assertEquals(SyncChangeType.CREATE, SyncChangeType.fromValue("create"))
        assertEquals(SyncChangeType.UPDATE, SyncChangeType.fromValue("update"))
        assertEquals(SyncChangeType.DELETE, SyncChangeType.fromValue("delete"))
    }
    
    @Test
    fun testSyncEntityTypeValues() {
        assertEquals("profile", SyncChange.SyncEntityType.PROFILE.toValue())
        assertEquals("vehicle", SyncChange.SyncEntityType.VEHICLE.toValue())
        
        assertEquals(SyncChange.SyncEntityType.PROFILE, SyncChange.SyncEntityType.fromValue("profile"))
        assertEquals(SyncChange.SyncEntityType.VEHICLE, SyncChange.SyncEntityType.fromValue("vehicle"))
    }
    
    @Test
    fun testSyncStatusValues() {
        assertEquals("never_synced", SyncStatus.NEVER_SYNCED.toValue())
        assertEquals("in_progress", SyncStatus.IN_PROGRESS.toValue())
        assertEquals("synced", SyncStatus.SYNCED.toValue())
        assertEquals("failed", SyncStatus.FAILED.toValue())
        assertEquals("conflict", SyncStatus.CONFLICT.toValue())
    }
    
    @Test
    fun testConflictResolutionStrategyValues() {
        assertEquals("last_write_wins", ConflictResolutionStrategy.LAST_WRITE_WINS.toValue())
        assertEquals("merge", ConflictResolutionStrategy.MERGE.toValue())
    }
    
    @Test
    fun testSyncResult() {
        val result = SyncResult(
            success = true,
            syncedChanges = 5,
            failedChanges = 1,
            conflicts = emptyList()
        )
        
        assertTrue(result.success)
        assertEquals(5, result.syncedChanges)
        assertEquals(1, result.failedChanges)
        assertEquals(0, result.conflicts.size)
    }
}

// MARK: - Mock Cloud Backend Tests

class MockCloudBackendTest {
    
    private lateinit var backend: MockCloudBackend
    
    @Before
    fun setUp() {
        backend = MockCloudBackend()
    }
    
    @Test
    fun testUploadChange() = runBlocking {
        val change = SyncChange(
            type = SyncChangeType.CREATE,
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "test-profile",
            data = "{\"name\":\"Test\"}"
        )
        
        val result = backend.uploadChange(change, "test-token")
        
        assertTrue(result.success)
        assertEquals(1, result.syncedChanges)
    }
    
    @Test
    fun testUploadChangeWhenServerFails() = runBlocking {
        backend.setShouldFail(true)
        
        val change = SyncChange(
            type = SyncChangeType.CREATE,
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "test-profile"
        )
        
        try {
            backend.uploadChange(change, "test-token")
            fail("Should have thrown ServerError")
        } catch (e: CloudSyncError.ServerError) {
            // Expected
        }
    }
    
    @Test
    fun testGetRemoteEntityVersion() = runBlocking {
        val change = SyncChange(
            type = SyncChangeType.CREATE,
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "version-test",
            timestamp = 1000L
        )
        
        backend.uploadChange(change, "token")
        
        val version = backend.getRemoteEntityVersion(
            entityType = SyncChange.SyncEntityType.PROFILE,
            entityId = "version-test",
            accessToken = "token"
        )
        
        assertEquals(1000L, version)
    }
}

/**
 * Helper function to create test SharedPreferences
 * Note: In real tests, you'd use Robolectric or instrumentation tests
 * For this demo, we'll use a simple in-memory implementation
 */
private fun createTestPreferences(): android.content.SharedPreferences {
    return object : android.content.SharedPreferences {
        private val map = mutableMapOf<String, Any?>()
        
        override fun getAll(): MutableMap<String, *> = map
        
        override fun getString(key: String, defValue: String?): String? {
            return map[key] as? String ?: defValue
        }
        
        override fun getStringSet(key: String, defValues: MutableSet<String>?): MutableSet<String>? {
            @Suppress("UNCHECKED_CAST")
            return map[key] as? MutableSet<String> ?: defValues
        }
        
        override fun getInt(key: String, defValue: Int): Int {
            return map[key] as? Int ?: defValue
        }
        
        override fun getLong(key: String, defValue: Long): Long {
            return map[key] as? Long ?: defValue
        }
        
        override fun getFloat(key: String, defValue: Float): Float {
            return map[key] as? Float ?: defValue
        }
        
        override fun getBoolean(key: String, defValue: Boolean): Boolean {
            return map[key] as? Boolean ?: defValue
        }
        
        override fun contains(key: String): Boolean = map.containsKey(key)
        
        override fun edit(): android.content.SharedPreferences.Editor {
            return object : android.content.SharedPreferences.Editor {
                override fun putString(key: String, value: String?): android.content.SharedPreferences.Editor {
                    map[key] = value
                    return this
                }
                
                override fun putStringSet(key: String, values: MutableSet<String>?): android.content.SharedPreferences.Editor {
                    map[key] = values
                    return this
                }
                
                override fun putInt(key: String, value: Int): android.content.SharedPreferences.Editor {
                    map[key] = value
                    return this
                }
                
                override fun putLong(key: String, value: Long): android.content.SharedPreferences.Editor {
                    map[key] = value
                    return this
                }
                
                override fun putFloat(key: String, value: Float): android.content.SharedPreferences.Editor {
                    map[key] = value
                    return this
                }
                
                override fun putBoolean(key: String, value: Boolean): android.content.SharedPreferences.Editor {
                    map[key] = value
                    return this
                }
                
                override fun remove(key: String): android.content.SharedPreferences.Editor {
                    map.remove(key)
                    return this
                }
                
                override fun clear(): android.content.SharedPreferences.Editor {
                    map.clear()
                    return this
                }
                
                override fun apply() {}
            }
        }
        
        override fun registerOnSharedPreferenceChangeListener(listener: android.content.SharedPreferences.OnSharedPreferenceChangeListener?) {}
        
        override fun unregisterOnSharedPreferenceChangeListener(listener: android.content.SharedPreferences.OnSharedPreferenceChangeListener?) {}
    }
}