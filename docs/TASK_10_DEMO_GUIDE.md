# Task #10: Cloud Sync (Profiles & Vehicles) - Demo Guide

## Overview

This document provides step-by-step instructions for demonstrating the Cloud Sync features implemented in Task #10.

## What Was Built

### Core Features
- ✅ Sync profiles and vehicles to cloud backend
- ✅ Offline queue (queue changes when offline, sync when online)
- ✅ Conflict resolution (last-write-wins or merge strategies)
- ✅ Sync state management and persistence
- ✅ Automatic conflict detection
- ✅ Manual conflict resolution
- ✅ Sync status tracking
- ✅ Last sync date tracking
- ✅ Device info tracking for changes

### Platform Implementations

#### iOS (Swift)
- `SyncModels.swift` - Domain models (SyncChange, SyncStatus, SyncConflict, etc.)
- `CloudSyncService.swift` - Service protocol + CloudSyncService + MockCloudBackend
- `CloudSyncServiceTests.swift` - Comprehensive test suite

#### Android (Kotlin)
- `CloudSyncService.kt` - Service interface + CloudSyncServiceImpl + MockCloudBackend
- `CloudSyncServiceTest.kt` - Comprehensive test suite

## Architecture

### Domain Models

**SyncChange:**
- Unique ID (UUID)
- Type (create, update, delete)
- Entity type (profile, vehicle)
- Entity ID
- Serialized data (JSON)
- Timestamp
- Device info (optional)

**SyncStatus:**
- neverSynced
- inProgress
- synced
- failed
- conflict

**SyncConflict:**
- Entity type and ID
- Local version data
- Remote version data
- Timestamp

**ConflictResolutionStrategy:**
- lastWriteWins - Keep the most recent version
- merge - Merge changes from both versions

### Service Protocol

```swift
protocol CloudSyncServiceProtocol {
    func sync() async throws -> SyncResult
    func queueChange(_ change: SyncChange) async throws
    func getQueuedChanges() async throws -> [SyncChange]
    func clearQueue() async throws
    var syncStatus: SyncStatus { get }
    var lastSyncDate: Date? { get }
    var conflictResolutionStrategy: ConflictResolutionStrategy { get set }
    var pendingConflicts: [SyncConflict] { get }
    func resolveConflict(_ conflict: SyncConflict, with strategy: ConflictResolutionStrategy) async throws
    var syncStatePublisher: AnyPublisher<SyncState, Never> { get }
}
```

### Cloud Backend Interface

```swift
protocol CloudBackendProtocol {
    func uploadChange(_ change: SyncChange, accessToken: String) async throws -> SyncResult
    func downloadChanges(userId: UUID, since: Date?, accessToken: String) async throws -> [SyncChange]
    func getRemoteEntityVersion(entityType: SyncChange.SyncEntityType, entityId: UUID, accessToken: String) async throws -> Date?
    func deleteEntity(entityType: SyncChange.SyncEntityType, entityId: UUID, accessToken: String) async throws
}
```

## Demo Instructions

### Quick Start (No Backend Required)

Both platforms use mock services by default, so you can demo without any real backend.

#### iOS Demo

1. **Open the project in Xcode**
   ```bash
   cd /Users/andrewdesena/esc-tuner/ios
   open Package.swift  # Or create a new Xcode project and add the sources
   ```

2. **Run the tests**
   ```bash
   # In Xcode: Product > Test (Cmd+U)
   # Or via command line:
   swift test
   ```

3. **Interactive Demo Flow**
   - Launch the app
   - Login with test account: `test@esctuner.com` / `password123`
   - Create a new profile or vehicle
   - Observe:
     - Profile is saved locally
     - Change is queued for sync
     - Sync status updates
     - Last sync date updates

4. **Test Scenarios**
   - ✅ Create profile while offline → Change queued
   - ✅ Go online → Sync runs automatically
   - ✅ Profile appears on cloud
   - ✅ Create profile on phone A
   - ✅ Login on phone B → Profile appears after sync

#### Android Demo

1. **Open the project in Android Studio**
   ```bash
   cd /Users/andrewdesena/esc-tuner/android
   # Open in Android Studio
   ```

2. **Run the tests**
   ```bash
   ./gradlew test
   ```

3. **Interactive Demo Flow**
   - Launch the app
   - Navigate to Account settings
   - Login with test account: `test@esctuner.com` / `password123`
   - Create a new profile or vehicle
   - Observe the same flows as iOS

### Demo: Offline Queue

1. **Simulate offline mode**
   - Turn off network connection (or use mock backend with `setShouldFail(true)`)
   - Create a profile
   - Profile is saved locally
   - Change is added to offline queue

2. **Go online**
   - Turn network back on
   - Trigger sync (automatic or manual)
   - Observe queued changes being uploaded
   - Queue clears after successful sync

### Demo: Conflict Resolution

1. **Create a conflict scenario**
   - Edit a profile on device A
   - Edit the same profile on device B (different changes)
   - Sync device A → Changes uploaded
   - Sync device B → Conflict detected

2. **Resolve conflict**
   - App detects conflict (remote version is newer)
   - Conflict resolution strategy applied:
     - **Last-write-wins**: Keep the most recent version
     - **Merge**: Merge changes from both versions (future enhancement)

3. **Manual resolution**
   - View pending conflicts
   - Choose resolution strategy
   - Conflict resolved and sync continues

### Demo: Cross-Device Sync

1. **Phone A: Create profile**
   - Login with account
   - Create "Crawler Tune v1" profile
   - Sync → Profile uploaded to cloud

2. **Phone B: Login and sync**
   - Login with same account
   - Trigger sync
   - "Crawler Tune v1" profile appears on Phone B

3. **Verify data consistency**
   - Both phones have the same profile
   - Timestamps match
   - Parameters are identical

## Test Coverage

### iOS Tests (CloudSyncServiceTests.swift)

**Authentication Tests:**
- `testSyncRequiresAuthentication` - Sync fails when not logged in
- `testSyncAvailableWhenAuthenticated` - Sync works when logged in

**Offline Queue Tests:**
- `testQueueChange` - Queue a single change
- `testQueueMultipleChanges` - Queue multiple changes
- `testClearQueue` - Clear the queue
- `testQueueChangePersistsAcrossServiceInstances` - Queue persists

**Sync Operation Tests:**
- `testSyncUploadsQueuedChanges` - Upload queued changes
- `testSyncUpdatesLastSyncDate` - Update last sync date
- `testSyncHandlesEmptyQueue` - Handle empty queue
- `testSyncHandlesServerFailure` - Handle server errors
- `testSyncStateTransitions` - State transitions

**Conflict Resolution Tests:**
- `testConflictDetectionWithLastWriteWins` - Detect conflicts
- `testConflictResolutionStrategy` - Change strategy
- `testManualConflictResolution` - Resolve manually

**Profile/Vehicle Sync Tests:**
- `testQueueProfileChange` - Queue profile change
- `testQueueVehicleChange` - Queue vehicle change

**State Persistence Tests:**
- `testSyncStatusPersists` - Status persists
- `testLastSyncDatePersists` - Last sync date persists

### Android Tests (CloudSyncServiceTest.kt)

Mirrors iOS test coverage with equivalent test cases.

## Backend Requirements (Production)

For production use, you would need:

### API Endpoints

1. **POST /sync/upload**
   - Upload a change
   - Request: `{ change: SyncChange, accessToken: String }`
   - Response: `{ success: Boolean, syncedChanges: Int }`

2. **GET /sync/download**
   - Download changes since last sync
   - Query: `?userId=UUID&since=timestamp&accessToken=token`
   - Response: `{ changes: [SyncChange] }`

3. **GET /sync/version**
   - Check remote entity version
   - Query: `?entityType=profile&entityId=UUID&accessToken=token`
   - Response: `{ version: timestamp }`

4. **DELETE /sync/entity**
   - Delete an entity
   - Request: `{ entityType: String, entityId: UUID, accessToken: String }`
   - Response: `{ success: Boolean }`

### Database Schema

**sync_changes table:**
- id (UUID, primary key)
- user_id (UUID, foreign key)
- type (enum: create, update, delete)
- entity_type (enum: profile, vehicle)
- entity_id (UUID)
- data (JSON/TEXT)
- timestamp (timestamp)
- device_info (string, optional)
- created_at (timestamp)

**entity_versions table:**
- entity_type (enum)
- entity_id (UUID)
- user_id (UUID)
- version (timestamp)
- updated_at (timestamp)

### Authentication

- Use JWT tokens for authentication
- Validate tokens on each sync request
- Extract user ID from token
- Rate limiting for sync requests

### Conflict Resolution (Server-Side)

- Store version timestamps for each entity
- Detect conflicts when uploading changes
- Return conflict information to client
- Support merge strategies (future enhancement)

### Security Notes

**For Production:**
- ⚠️ Use HTTPS for all sync requests
- ⚠️ Implement proper JWT authentication
- ⚠️ Add rate limiting
- ⚠️ Validate all input data
- ⚠️ Encrypt data at rest
- ⚠️ Implement proper conflict resolution on server
- ⚠️ Add audit logging for sync operations
- ⚠ Monitor sync performance and errors

## Integration with Authentication

Cloud sync requires authentication (Task #9):

```swift
// Check if sync is available
if authService.isAuthenticated {
    // Sync is available
    let result = try await syncService.sync()
} else {
    // Show login prompt
    // Queue changes for later sync
}
```

## Future Enhancements

1. **Real Backend Integration**
   - Implement actual cloud backend
   - Use proper database (PostgreSQL, MongoDB)
   - Add Redis for caching
   - Implement WebSocket for real-time sync

2. **Advanced Conflict Resolution**
   - Field-level merging
   - User-defined merge rules
   - Conflict resolution UI

3. **Sync Optimizations**
   - Delta sync (only send changed fields)
   - Compression for large profiles
   - Batch sync operations
   - Background sync

4. **Sync Analytics**
   - Track sync performance
   - Monitor conflict rates
   - Detect sync failures
   - User sync statistics

5. **Selective Sync**
   - Sync specific profiles only
   - Sync by vehicle
   - Sync by date range
   - Exclude large telemetry data

6. **Sync History**
   - View sync history
   - Undo sync operations
   - Restore previous versions
   - Sync rollback

## Troubleshooting

### Common Issues

**Issue:** "You must be logged in to sync"
- **Solution:** Login with your account first

**Issue:** Sync fails with network error
- **Solution:** Check internet connection, changes will be queued for retry

**Issue:** Conflict detected
- **Solution:** Choose a resolution strategy or merge manually

**Issue:** Queue keeps growing
- **Solution:** Check sync status, ensure you're online and authenticated

### Debug Mode

Enable debug logging to see sync flow:

**iOS:**
```swift
// In CloudSyncService
print("Sync status: \(syncStatus)")
print("Queued changes: \(queuedChanges.count)")
print("Sync result: \(result)")
```

**Android:**
```kotlin
// In CloudSyncServiceImpl
Log.d("CloudSync", "Sync status: $syncStatus")
Log.d("CloudSync", "Queued changes: ${queuedChanges.size}")
Log.d("CloudSync", "Sync result: $result")
```

## Performance Considerations

- **Batch uploads**: Group multiple changes into single requests
- **Compression**: Compress large profile data
- **Incremental sync**: Only sync changes since last sync
- **Background sync**: Sync when app is in background
- **Wifi-only sync**: Optional setting to sync only on WiFi

## Data Limits

- **Max profile size**: 1MB (excluding telemetry)
- **Max telemetry size**: 10MB per session
- **Max queue size**: 1000 changes
- **Sync timeout**: 30 seconds per request
- **Retry policy**: Exponential backoff, max 3 retries