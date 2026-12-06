# Task #11 Integration Guide: Community Tune Library

## Overview

This document shows how the Community Tune Library (Task #11) integrates with the existing ESC Tuner codebase, particularly the authentication system from Task #9.

## Integration Points

### 1. Authentication System (Task #9)

The tune library requires authentication to access community features:

```swift
// In TuneLibraryViewModel.swift
init(
    tuneLibraryService: TuneLibraryServiceProtocol,
    authService: AuthenticationServiceProtocol,  // ← From Task #9
    profileStorageService: ProfileStorageService = .shared
) {
    // Observe auth state changes
    authService.authState
        .receive(on: DispatchQueue.main)
        .sink { [weak self] state in
            switch state {
            case .unauthenticated:
                self?.tunes = []
                self?.errorMessage = "Sign in to access the community tune library"
            case .authenticated:
                self?.errorMessage = nil
                self?.loadTunes()
            // ...
            }
        }
}
```

**Key Integration Points:**
- Uses `AuthenticationServiceProtocol` from Task #9
- Checks `authService.isAuthenticated` before allowing downloads
- Observes `authState` publisher to react to login/logout
- Uses session tokens for backend API calls (when implemented)

### 2. Profile Management System

Downloaded tunes create new profiles in local storage:

```swift
// In TuneLibraryViewModel.swift
func downloadAndApplyTune(_ tune: CommunityTune, toVehicle vehicleID: UUID? = nil) async {
    // Create a new profile from the downloaded tune
    var newProfile = tune.profile
    newProfile.id = UUID() // New ID for local profile
    newProfile.createdAt = Date()
    newProfile.updatedAt = Date()
    
    // Attach to vehicle if specified
    if let vehicleID = vehicleID {
        newProfile.vehicleId = vehicleID
    }
    
    // Save to local profile storage
    profileStorageService.saveProfile(newProfile)  // ← Existing ProfileStorageService
}
```

**Key Integration Points:**
- Uses existing `ProfileStorageService` for local persistence
- Creates new `Profile` objects from downloaded tunes
- Profiles can be attached to vehicles using existing vehicle system
- Export/import functionality works with downloaded tunes

### 3. WiFi Linker Client (Hardware Integration)

The apply-to-vehicle functionality integrates with WiFi Linker:

```swift
// In TuneLibraryViewModel.swift
func applyTuneToVehicle(_ tune: CommunityTune, toVehicle vehicleID: UUID) async {
    // Integration point with WiFiLinkerClient
    // In production, this would:
    // 1. Connect to WiFi Linker
    // 2. Set each parameter from the profile
    // 3. Save configuration to ESC flash
    
    guard let profile = tunes.first(where: { $0.id == tune.id })?.profile else {
        errorMessage = "Tune not found"
        return
    }
    
    // Example implementation (when hardware is available):
    /*
    for (paramName, value) in profile.parameters {
        try await wifiLinkerClient.setParameter(named: paramName, value: value)
    }
    try await wifiLinkerClient.saveConfiguration()
    */
}
```

**Key Integration Points:**
- Ready to integrate with `WiFiLinkerClientProtocol`
- Parameter application follows same pattern as WizardViewModel
- Uses existing `setParameter` and `saveConfiguration` methods

### 4. Main Tab View Integration

Add the tune library to the main navigation:

```swift
// In MainTabView.swift (example integration)
import SwiftUI

struct MainTabView: View {
    @StateObject private var authService: AuthenticationServiceProtocol
    @StateObject private var tuneLibraryService: TuneLibraryServiceProtocol
    
    var body: some View {
        TabView {
            // Existing tabs...
            
            // Add Tune Library tab
            NavigationStack {
                CommunityTuneLibraryView(
                    tuneLibraryService: tuneLibraryService,
                    authService: authService
                )
            }
            .tabItem { 
                Label("Tunes", systemImage: "music.note.list") 
            }
        }
    }
}
```

## Data Flow Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    User Interface                        │
│  CommunityTuneLibraryView → TuneDetailView              │
└────────────────────┬────────────────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────────────────┐
│              TuneLibraryViewModel                       │
│  - Manages UI state                                     │
│  - Coordinates service calls                            │
│  - Handles authentication checks                        │
└────────────────────┬────────────────────────────────────┘
                     │
        ┌────────────┴────────────┐
        │                         │
        ▼                         ▼
┌──────────────────┐    ┌──────────────────┐
│ TuneLibrary      │    │ Authentication   │
│ Service          │    │ Service          │
│ (Task #11)       │    │ (Task #9)        │
└──────────────────┘    └──────────────────┘
        │
        ▼
┌──────────────────┐
│ Profile Storage  │
│ Service          │
│ (Existing)       │
└──────────────────┘
```

## Service Protocol Integration

The `TuneLibraryServiceProtocol` follows the same pattern as other services:

```swift
// Abstract interface (for testing and abstraction)
protocol TuneLibraryServiceProtocol {
    func searchTunes(filter: TuneLibraryFilter, completion: @escaping ([CommunityTune]) -> Void)
    func downloadTune(id: UUID) async throws -> CommunityTune
    func getLibraryStats(completion: @escaping (TuneLibraryStats?) -> Void)
    func reportTune(id: UUID, reason: String) async throws
}

// Mock implementation (for demo/MVP)
final class MockTuneLibraryService: TuneLibraryServiceProtocol {
    // In-memory data, simulated delays
}

// Production implementation (for real backend)
/*
final class ProductionTuneLibraryService: TuneLibraryServiceProtocol {
    // REST API calls, authentication tokens
}
*/
```

## Authentication Flow Integration

```swift
// Example: Checking authentication before download
func downloadTune(_ tune: CommunityTune) async {
    // Step 1: Check authentication (from Task #9)
    guard authService.isAuthenticated else {
        errorMessage = "Sign in to download tunes"
        return
    }
    
    // Step 2: Get session token (from Task #9)
    guard let session = authService.currentSession else {
        errorMessage = "Session expired"
        return
    }
    
    // Step 3: Use token in API call (production)
    // request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
    
    // Step 4: Download tune
    let downloadedTune = try await tuneLibraryService.downloadTune(id: tune.id)
    
    // Step 5: Save to profile storage
    profileStorageService.saveProfile(downloadedTune.profile)
}
```

## Testing Integration

Tests use mock services to verify integration:

```swift
final class TuneLibraryViewModelTests: XCTestCase {
    var viewModel: TuneLibraryViewModel!
    var mockService: MockTuneLibraryService!
    var mockAuthService: MockAuthenticationService!  // ← From Task #9
    
    override func setUp() async throws {
        mockService = MockTuneLibraryService()
        mockAuthService = MockAuthenticationService()  // ← Pre-populated test account
        viewModel = TuneLibraryViewModel(
            tuneLibraryService: mockService,
            authService: mockAuthService
        )
    }
    
    func testDownloadRequiresAuthentication() async throws {
        // Not authenticated - should fail
        await viewModel.downloadAndApplyTune(someTune)
        XCTAssertNotNil(viewModel.errorMessage)
        
        // Authenticate (using Task #9 mock)
        _ = try await mockAuthService.login(
            email: "test@esctuner.com",
            password: "password123"
        )
        
        // Now should work
        await viewModel.downloadAndApplyTune(someTune)
        XCTAssertNil(viewModel.errorMessage)
    }
}
```

## Profile Export/Import Integration

Downloaded tunes can be exported using existing infrastructure:

```swift
// Using existing ProfileExportImportService
let exportedData = try ProfileExportImportService.shared.exportProfile(downloadedTune.profile)

// Share via UIActivityViewController (iOS)
let tempFile = try ProfileExportImportService.shared.exportProfileToTempFile(downloadedTune.profile)
// Present share sheet with tempFile
```

## Vehicle Integration

Downloaded tunes can be attached to vehicles:

```swift
// Get vehicle from garage
let vehicle = garage.vehicles.first { $0.id == selectedVehicleID }

// Attach downloaded tune to vehicle
var profile = downloadedTune.profile
profile.vehicleId = selectedVehicleID
profileStorageService.saveProfile(profile)

// Update vehicle's profile list
vehicle.profiles.append(profile.id)
```

## UI Navigation Integration

### Adding to Account View

The tune library is already accessible from AccountView:

```swift
// In AuthenticationViews.swift (already implemented)
Section(header: Text("Cloud Features")) {
    NavigationLink(destination: TuneLibraryView()) {  // ← Replace with CommunityTuneLibraryView
        Label {
            VStack(alignment: .leading) {
                Text("Tune Library")
                Text("Browse community tunes")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        } icon: {
            Image(systemName: "music.note.list")
                .foregroundColor(.purple)
        }
    }
}
```

**Update Required:**
Replace the placeholder `TuneLibraryView()` with the actual `CommunityTuneLibraryView`:

```swift
NavigationLink(destination: CommunityTuneLibraryView(
    tuneLibraryService: MockTuneLibraryService(),
    authService: authService
)) {
    // ... label content
}
```

## Dependency Injection

All services use dependency injection for testability:

```swift
// In app entry point or dependency container
class AppDependencies {
    let authService: AuthenticationServiceProtocol
    let tuneLibraryService: TuneLibraryServiceProtocol
    let profileStorageService: ProfileStorageService
    let wifiLinkerClient: WiFiLinkerClientProtocol
    
    init() {
        // Development/Mock
        authService = MockAuthenticationService()
        tuneLibraryService = MockTuneLibraryService()
        
        // Production (commented out)
        // authService = ProductionAuthenticationService()
        // tuneLibraryService = ProductionTuneLibraryService(baseURL: ...)
        
        profileStorageService = .shared
        wifiLinkerClient = MockWiFiLinkerClient()
    }
}

// Usage in views
struct ContentView: View {
    @StateObject private var dependencies = AppDependencies()
    
    var body: some View {
        CommunityTuneLibraryView(
            tuneLibraryService: dependencies.tuneLibraryService,
            authService: dependencies.authService
        )
    }
}
```

## Error Handling Integration

Errors from tune library integrate with existing error handling:

```swift
// Tune library errors
enum TuneLibraryError: Error, LocalizedError {
    case networkError(String)
    case downloadFailed(String)
    case tuneNotFound
    case alreadyDownloaded
    case invalidTuneData
}

// Display in UI
if let error = viewModel.errorMessage {
    Text(error)
        .foregroundColor(.red)
        .padding()
}

// Or use alerts
.alert(isPresented: $showError) {
    Alert(
        title: Text("Error"),
        message: Text(viewModel.errorMessage ?? ""),
        dismissButton: .default(Text("OK"))
    )
}
```

## State Management Integration

The tune library follows the same state management patterns:

```swift
@MainActor
class TuneLibraryViewModel: ObservableObject {
    @Published var tunes: [CommunityTune] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    // Observe external state (authentication)
    private var cancellables = Set<AnyCancellable>()
    
    init(authService: AuthenticationServiceProtocol) {
        authService.authState
            .sink { [weak self] state in
                // React to auth changes
            }
            .store(in: &cancellables)
    }
}
```

## Performance Considerations

### Debouncing Search
```swift
$filter
    .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
    .sink { [weak self] _ in
        self?.loadTunes()
    }
    .store(in: &cancellables)
```

### Caching
```swift
// Cache results locally
private var cachedTunes: [CommunityTune] = []
private var lastFilter: TuneLibraryFilter?

func loadTunes() {
    if let lastFilter = lastFilter, filter == lastFilter {
        tunes = cachedTunes  // Use cache
        return
    }
    // Fetch from service
}
```

## Security Integration

### Authentication Tokens
```swift
// Use tokens from authentication service
guard let session = authService.currentSession else {
    throw TuneLibraryError.networkError("Not authenticated")
}

// Include in API requests
request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
```

### Session Validation
```swift
// Check session validity
guard let session = authService.currentSession, !session.isExpired else {
    // Refresh or re-authenticate
    try await authService.refreshSession()
    return
}
```

## Migration Path to Production

### Step 1: Replace Mock Service
```swift
// Before (Mock)
tuneLibraryService = MockTuneLibraryService()

// After (Production)
tuneLibraryService = ProductionTuneLibraryService(
    baseURL: URL(string: "https://api.esctuner.com")!,
    authService: authService
)
```

### Step 2: Enable Hardware Integration
```swift
// Uncomment and implement applyTuneToVehicle
func applyTuneToVehicle(_ tune: CommunityTune, toVehicle vehicleID: UUID) async {
    try await wifiLinkerClient.connect()
    
    for (paramName, value) in tune.profile.parameters {
        try await wifiLinkerClient.setParameter(named: paramName, value: value)
    }
    
    try await wifiLinkerClient.saveConfiguration()
}
```

### Step 3: Add Upload Functionality
```swift
// Implement upload to community
func uploadTune(_ profile: Profile, metadata: TuneMetadata) async throws {
    let endpoint = baseURL.appendingPathComponent("/tunes")
    // POST to backend
}
```

## Summary

The Community Tune Library integrates seamlessly with:
- ✅ Authentication system (Task #9) - requires login
- ✅ Profile management - creates local profiles
- ✅ WiFi Linker client - ready for hardware integration
- ✅ Existing UI patterns - follows established conventions
- ✅ Testing infrastructure - uses mock services
- ✅ Error handling - integrates with existing patterns

All integration points are ready for production use once the backend is available.