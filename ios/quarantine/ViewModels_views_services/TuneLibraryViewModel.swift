import Foundation
import Combine
import SwiftUI

// MARK: - Tune Library View Model

/// View model for the community tune library UI
@MainActor
class TuneLibraryViewModel: ObservableObject {
    // MARK: - Published Properties
    
    @Published var tunes: [CommunityTune] = []
    @Published var filter = TuneLibraryFilter()
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showFilterSheet = false
    @Published var selectedTune: CommunityTune?
    @Published var downloadProgress: [UUID: Double] = [:] // Track download progress per tune
    @Published var downloadedTunes: Set<UUID> = [] // Track which tunes have been downloaded
    @Published var showDownloadSuccess = false
    @Published var successMessage: String?
    
    // MARK: - Private Properties
    
    private let tuneLibraryService: TuneLibraryServiceProtocol
    private let authService: AuthenticationServiceProtocol
    private let profileStorageService: ProfileStorageService
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    init(
        tuneLibraryService: TuneLibraryServiceProtocol,
        authService: AuthenticationServiceProtocol,
        profileStorageService: ProfileStorageService = .shared
    ) {
        self.tuneLibraryService = tuneLibraryService
        self.authService = authService
        self.profileStorageService = profileStorageService
        
        // Load initial tunes
        loadTunes()
        
        // Observe filter changes and reload
        $filter
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.loadTunes()
            }
            .store(in: &cancellables)
        
        // Observe auth state to check if user can access library
        authService.authState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self = self else { return }
                
                switch state {
                case .unauthenticated:
                    // Clear tunes when user logs out
                    self.tunes = []
                    self.errorMessage = "Sign in to access the community tune library"
                case .authenticated:
                    // Reload tunes when user logs in
                    self.errorMessage = nil
                    self.loadTunes()
                case .authenticating:
                    break
                case .error(let message):
                    self.errorMessage = message
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Public Methods
    
    /// Load tunes from the library with current filter
    func loadTunes() {
        // Check if user is authenticated
        guard authService.isAuthenticated else {
            errorMessage = "Sign in to access the community tune library"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        tuneLibraryService.searchTunes(filter: filter) { [weak self] tunes in
            self?.tunes = tunes
            self?.isLoading = false
            
            if tunes.isEmpty && !(self?.filter.isActive ?? false) {
                self?.errorMessage = "No tunes found in the library"
            }
        }
    }
    
    /// Download a tune and apply it to a vehicle
    func downloadAndApplyTune(_ tune: CommunityTune, toVehicle vehicleID: UUID? = nil) async {
        // Check if user is authenticated
        guard authService.isAuthenticated else {
            errorMessage = "Sign in to download tunes"
            return
        }
        
        // Check if already downloaded
        guard !downloadedTunes.contains(tune.id) else {
            errorMessage = "This tune has already been downloaded"
            return
        }
        
        // Set download progress
        downloadProgress[tune.id] = 0.0
        errorMessage = nil
        
        do {
            // Download the tune
            let downloadedTune = try await tuneLibraryService.downloadTune(id: tune.id)
            
            // Update progress
            downloadProgress[tune.id] = 0.5
            
            // Create a new profile from the downloaded tune
            var newProfile = downloadedTune.profile
            newProfile.id = UUID() // New ID for local profile
            newProfile.createdAt = Date()
            newProfile.updatedAt = Date()
            
            // Attach to vehicle if specified
            if let vehicleID = vehicleID {
                newProfile.vehicleId = vehicleID
            }
            
            // Save to local profile storage
            profileStorageService.saveProfile(newProfile)
            
            // Mark as downloaded
            downloadProgress[tune.id] = 1.0
            downloadedTunes.insert(tune.id)
            
            // Show success message
            successMessage = "Successfully downloaded '\(tune.title)'"
            showDownloadSuccess = true
            
            // Hide success message after 3 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.showDownloadSuccess = false
                self?.successMessage = nil
            }
            
        } catch let error as TuneLibraryError {
            errorMessage = error.errorDescription
            downloadProgress[tune.id] = nil
        } catch {
            errorMessage = "Failed to download tune: \(error.localizedDescription)"
            downloadProgress[tune.id] = nil
        }
    }
    
    /// Apply a downloaded tune to a vehicle via WiFi Linker
    func applyTuneToVehicle(_ tune: CommunityTune, toVehicle vehicleID: UUID) async {
        // This would integrate with WiFiLinkerClient to apply parameters
        // For now, this is a placeholder showing the integration point
        
        guard let profile = tunes.first(where: { $0.id == tune.id })?.profile else {
            errorMessage = "Tune not found"
            return
        }
        
        // In a real implementation, this would:
        // 1. Connect to WiFi Linker
        // 2. Set each parameter from the profile
        // 3. Save configuration to ESC flash
        // 4. Update the vehicle's profile list
        
        // For demo purposes, we'll just show a message
        successMessage = "Tune applied to vehicle (demo mode - no hardware connection)"
        showDownloadSuccess = true
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.showDownloadSuccess = false
            self?.successMessage = nil
        }
    }
    
    /// Clear all filters
    func clearFilters() {
        filter = TuneLibraryFilter()
    }
    
    /// Check if a tune is already downloaded
    func isTuneDownloaded(_ tuneID: UUID) -> Bool {
        return downloadedTunes.contains(tuneID)
    }
    
    /// Get download progress for a tune
    func getDownloadProgress(for tuneID: UUID) -> Double? {
        return downloadProgress[tuneID]
    }
    
    /// Report a tune as problematic
    func reportTune(_ tune: CommunityTune, reason: String) async {
        do {
            try await tuneLibraryService.reportTune(id: tune.id, reason: reason)
            successMessage = "Thank you for your report"
            showDownloadSuccess = true
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.showDownloadSuccess = false
                self?.successMessage = nil
            }
        } catch {
            errorMessage = "Failed to submit report: \(error.localizedDescription)"
        }
    }
}

// MARK: - Tune Library Statistics View Model

/// View model for displaying library statistics
@MainActor
class TuneLibraryStatsViewModel: ObservableObject {
    @Published var stats: TuneLibraryStats?
    @Published var isLoading = false
    
    private let tuneLibraryService: TuneLibraryServiceProtocol
    private var cancellables = Set<AnyCancellable>()
    
    init(tuneLibraryService: TuneLibraryServiceProtocol) {
        self.tuneLibraryService = tuneLibraryService
        loadStats()
    }
    
    func loadStats() {
        isLoading = true
        
        tuneLibraryService.getLibraryStats { [weak self] stats in
            self?.stats = stats
            self?.isLoading = false
        }
    }
}