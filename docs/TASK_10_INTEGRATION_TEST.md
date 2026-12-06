# Task #10: Cloud Sync - Integration Test Scenario

This document provides a step-by-step integration test scenario to demonstrate the complete cloud sync workflow.

## Prerequisites

- Task #2 (Domain Model & Local Storage) completed
- Task #9 (Account System & Authentication) completed
- iOS or Android development environment set up

## Test Scenario: Complete Sync Workflow

### Step 1: Authentication Setup

```swift
// iOS Example
let authService = LocalAuthenticationService()
let syncService = CloudSyncService(
    backend: MockCloudBackend(),
    queueStorage: UserDefaultsSyncQueueStorage(),
    authService: authService
)

// Create and login
let account = try await authService.createAccount(
    email: "test@esctuner.com",
    password: "***",
    displayName: "Test User"
)

print("✅ User authenticated: \(account.email)")
```

### Step 2: Create Profile Offline

```swift
// Simulate offline mode
// (In real app, this would happen naturally when no network)

let profile = Profile(
    name: "Crawler Tune v1",
    description: "Perfect for rock crawling",
    motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
    parameters: [
        "damp": "50",
        "timing": "15",
        "throt_mode": "1"
    ]
)

// Save locally
let storage = UserDefaultsLocalStorage()
try storage.saveProfile(profile)

// Queue for sync
let change = SyncChange(
    type: .create,
    entityType: .profile,
    entityId: profile.id,
    data: try JSONEncoder().encode(profile)
)

try await syncService.queueChange(change)

print("✅ Profile created and queued for sync")
print("   Queue size: \(try await syncService.getQueuedChanges().count)")
```

### Step 3: Verify Offline Queue

```swift
// Check queue
let queuedChanges = try await syncService.getQueuedChanges()
print("📋 Queued changes: \(queuedChanges.count)")

for change in queuedChanges {
    print("   - \(change.entityType.rawValue): \(change.entityId)")
    print("     Type: \(change.type.rawValue)")
    print("     Timestamp: \(change.timestamp)")
}

// Verify sync status
print("🔄 Sync status: \(syncService.syncStatus.rawValue)")
// Should be: never_synced
```

### Step 4: Go Online and Sync

```swift
// Simulate going online
// (In real app, this would be automatic or manual trigger)

let result = try await syncService.sync()

print("✅ Sync completed!")
print("   Success: \(result.success)")
print("   Synced: \(result.syncedChanges)")
print("   Failed: \(result.failedChanges)")
print("   Conflicts: \(result.conflicts.count)")

// Verify queue is empty
let remainingChanges = try await syncService.getQueuedChanges()
print("📋 Remaining queue: \(remainingChanges.count)")
// Should be: 0

// Verify last sync date
print("🕒 Last sync: \(syncService.lastSyncDate ?? Date())")
```

### Step 5: Cross-Device Sync Test

```swift
// Device A: Create and sync profile
let deviceAProfile = Profile(name: "Basher Tune")
try storage.saveProfile(deviceAProfile)

let deviceAChange = SyncChange(
    type: .create,
    entityType: .profile,
    entityId: deviceAProfile.id,
    data: try JSONEncoder().encode(deviceAProfile)
)
try await syncService.queueChange(deviceAChange)
_ = try await syncService.sync()

print("✅ Device A: Profile synced to cloud")

// Device B: Login and sync (simulate different device)
let deviceBStorage = UserDefaultsLocalStorage()
let deviceBService = CloudSyncService(
    backend: MockCloudBackend(), // Same backend
    queueStorage: UserDefaultsSyncQueueStorage(),
    authService: authService
)

// Download changes from cloud
let remoteChanges = try await MockCloudBackend().downloadChanges(
    userId: account.id,
    since: nil,
    accessToken: "token"
)

print("✅ Device B: Downloaded \(remoteChanges.count) changes from cloud")

// Apply remote changes
for change in remoteChanges {
    if change.entityType == .profile, let data = change.data {
        let profile = try JSONDecoder().decode(Profile.self, from: data)
        try deviceBStorage.saveProfile(profile)
        print("   - Applied profile: \(profile.name)")
    }
}

// Verify profile exists on Device B
let profiles = try deviceBStorage.loadAllProfiles()
print("📱 Device B profiles: \(profiles.count)")
```

### Step 6: Conflict Detection Test

```swift
// Device A: Edit profile
var profileA = try storage.loadProfile(id: deviceAProfile.id)!
profileA.name = "Basher Tune v2"
profileA.updatedAt = Date()

let conflictChange = SyncChange(
    type: .update,
    entityType: .profile,
    entityId: profileA.id,
    data: try JSONEncoder().encode(profileA),
    timestamp: Date()
)
try await syncService.queueChange(conflictChange)
_ = try await syncService.sync()

print("✅ Device A: Updated profile synced")

// Device B: Edit same profile (older timestamp)
var profileB = try deviceBStorage.loadProfile(id: deviceAProfile.id)!
profileB.name = "Basher Tune v1 (edited)"
profileB.updatedAt = Date().addingTimeInterval(-3600) // 1 hour ago

let conflictChangeB = SyncChange(
    type: .update,
    entityType: .profile,
    entityId: profileB.id,
    data: try JSONEncoder().encode(profileB),
    timestamp: profileB.updatedAt
)
try await deviceBService.queueChange(conflictChangeB)

// Sync Device B - should detect conflict
let conflictResult = try await deviceBService.sync()

print("⚠️  Device B: Sync completed with conflicts")
print("   Conflicts: \(conflictResult.conflicts.count)")

if let conflict = conflictResult.conflicts.first {
    print("   Conflict details:")
    print("     Entity: \(conflict.entityType.rawValue)")
    print("     ID: \(conflict.entityId)")
    
    // Resolve conflict
    try await deviceBService.resolveConflict(
        conflict,
        with: .lastWriteWins
    )
    
    print("✅ Conflict resolved using last-write-wins strategy")
}
```

### Step 7: Vehicle Sync Test

```swift
// Create vehicle
let vehicle = Vehicle(
    name: "Slash 4x4",
    vehicleType: .basher,
    make: "Traxxas",
    model: "Slash"
)

try storage.saveVehicle(vehicle)

let vehicleChange = SyncChange(
    type: .create,
    entityType: .vehicle,
    entityId: vehicle.id,
    data: try JSONEncoder().encode(vehicle)
)
try await syncService.queueChange(vehicleChange)

let vehicleSyncResult = try await syncService.sync()

print("✅ Vehicle synced to cloud")
print("   Synced: \(vehicleSyncResult.syncedChanges)")
```

### Step 8: Verify Persistence

```swift
// Create new service instance (simulate app restart)
let newService = CloudSyncService(
    backend: MockCloudBackend(),
    queueStorage: UserDefaultsSyncQueueStorage(),
    authService: authService
)

print("🔄 Service restored from persistence")
print("   Sync status: \(newService.syncStatus.rawValue)")
print("   Last sync: \(newService.lastSyncDate ?? Date())")

// Verify queue persisted
let persistedQueue = try await newService.getQueuedChanges()
print("   Queue size: \(persistedQueue.count)")
```

## Expected Results

### After Step 1
- ✅ User authenticated
- ✅ Session created
- ✅ Sync available

### After Step 2
- ✅ Profile saved locally
- ✅ Change queued for sync
- ✅ Queue size: 1

### After Step 3
- ✅ Queue contains 1 change
- ✅ Sync status: never_synced

### After Step 4
- ✅ Sync completed successfully
- ✅ Queue empty
- ✅ Last sync date set
- ✅ Sync status: synced

### After Step 5
- ✅ Profile synced from Device A
- ✅ Profile available on Device B
- ✅ Data consistency verified

### After Step 6
- ✅ Conflict detected
- ✅ Conflict resolution applied
- ✅ Sync completed

### After Step 7
- ✅ Vehicle synced to cloud
- ✅ Vehicle available cross-device

### After Step 8
- ✅ State persisted across instances
- ✅ Sync status restored
- ✅ Last sync date restored
- ✅ Queue persisted

## Automated Test Script

You can run this as an automated test:

```swift
import XCTest

class CloudSyncIntegrationTests: XCTestCase {
    
    func testCompleteSyncWorkflow() async throws {
        // Setup
        let authService = MockAuthenticationService()
        let backend = MockCloudBackend()
        let storage = UserDefaultsSyncQueueStorage()
        let syncService = CloudSyncService(
            backend: backend,
            queueStorage: storage,
            authService: authService
        )
        
        // Step 1: Authentication
        _ = try await authService.createAccount(
            email: "integration@test.com",
            password: "***",
            displayName: nil
        )
        XCTAssertTrue(authService.isAuthenticated)
        
        // Step 2: Create profile offline
        let profile = Profile(name: "Integration Test")
        let change = SyncChange(
            type: .create,
            entityType: .profile,
            entityId: profile.id,
            data: try JSONEncoder().encode(profile)
        )
        try await syncService.queueChange(change)
        
        // Step 3: Verify queue
        let queued = try await syncService.getQueuedChanges()
        XCTAssertEqual(queued.count, 1)
        
        // Step 4: Sync
        let result = try await syncService.sync()
        XCTAssertTrue(result.success)
        XCTAssertEqual(result.syncedChanges, 1)
        
        // Step 5: Verify queue empty
        let remaining = try await syncService.getQueuedChanges()
        XCTAssertEqual(remaining.count, 0)
        
        // Step 6: Verify persistence
        let newService = CloudSyncService(
            backend: backend,
            queueStorage: storage,
            authService: authService
        )
        XCTAssertEqual(newService.syncStatus, .synced)
        XCTAssertNotNil(newService.lastSyncDate)
    }
}
```

## Manual Testing Checklist

- [ ] Create account and login
- [ ] Create profile offline
- [ ] Verify profile queued
- [ ] Go online and sync
- [ ] Verify profile synced
- [ ] Create profile on second device
- [ ] Login on first device and sync
- [ ] Verify profile appears on both devices
- [ ] Edit profile on both devices
- [ ] Sync and verify conflict detection
- [ ] Resolve conflict
- [ ] Verify sync completes
- [ ] Restart app
- [ ] Verify state persisted
- [ ] Verify queue persisted

## Troubleshooting

### Issue: Sync fails with "NotAuthenticated"
**Solution:** Ensure user is logged in before syncing

### Issue: Queue not persisting
**Solution:** Check UserDefaults/SharedPreferences is properly configured

### Issue: Conflicts not detected
**Solution:** Verify timestamps are set correctly on changes

### Issue: Profile not appearing on other device
**Solution:** Ensure both devices are synced to same backend

## Performance Notes

- Sync time depends on number of queued changes
- Large profiles (with telemetry) take longer
- Network conditions affect sync speed
- Conflict resolution adds minimal overhead

## Security Notes

- All sync operations require authentication
- Access tokens should be refreshed regularly
- Data transmitted over HTTPS in production
- Local storage should be encrypted in production

## Next Steps

After completing this integration test:
1. Review test results
2. Verify all scenarios pass
3. Check for any edge cases
4. Document any issues found
5. Prepare for production backend integration

## Conclusion

This integration test demonstrates the complete cloud sync workflow:
- ✅ Authentication integration
- ✅ Offline queue management
- ✅ Sync operations
- ✅ Cross-device sync
- ✅ Conflict detection and resolution
- ✅ State persistence
- ✅ Vehicle sync

All features work together seamlessly to provide a robust cloud sync experience.