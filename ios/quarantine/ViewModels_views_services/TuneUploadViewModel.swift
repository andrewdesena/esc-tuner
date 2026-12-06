import Foundation
import Combine
import SwiftUI

// MARK: - Tune Upload View Model

/// View model for uploading tunes to the community library
@MainActor
class TuneUploadViewModel: ObservableObject {
    // MARK: - Published Properties
    
    @Published var profile: Profile
    @Published var title: String = ""
    @Published var description: String = ""
    @Published var vehicleType: String = "Other"
    @Published var isUploading = false
    @Published var errorMessage: String?
    @Published var successMessage: String?
    @Published var showUploadSuccess = false
    @Published var validationErrors: [String] = []
    
    // MARK: - Private Properties
    
    private let tuneUploadService: TuneUploadServiceProtocol
    private let authService: AuthenticationServiceProtocol
    private let profileStorageService: ProfileStorageService
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    init(
        tuneUploadService: TuneUploadServiceProtocol,
        authService: AuthenticationServiceProtocol,
        profileStorageService: ProfileStorageService = .shared,
        profile: Profile? = nil
    ) {
        self.tuneUploadService = tuneUploadService
        self.authService = authService
        self.profileStorageService = profileStorageService
        self.profile = profile ?? Profile(name: "", description: "")
        
        // Initialize title and description from profile if available
        if let profile = profile {
            self.title = profile.name
            self.description = profile.description
        }
        
        // Validate inputs on change
        $title
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.validateInputs()
            }
            .store(in: &cancellables)
        
        $description
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.validateInputs()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Public Methods
    
    /// Upload the tune to the community library
    func uploadTune() {
        // Check if user is authenticated
        guard authService.isAuthenticated else {
            errorMessage = "You must be logged in to upload tunes"
            return
        }
        
        // Validate inputs
        validateInputs()
        guard validationErrors.isEmpty else {
            errorMessage = "Please fix validation errors before uploading"
            return
        }
        
        // Get current user info
        guard let userID = authService.currentUser?.id else {
            errorMessage = "User information not available"
            return
        }
        
        guard let userName = authService.currentUser?.displayName else {
            errorMessage = "User display name not available"
            return
        }
        
        // Update profile with current values
        var profileToUpdate = profile
        profileToUpdate.name = title
        profileToUpdate.description = description
        
        // Create upload request
        let request = TuneUploadRequest(
            profile: profileToUpdate,
            title: title,
            description: description,
            vehicleType: vehicleType,
            sharedBy: userID,
            sharedByName: userName
        )
        
        // Start upload
        isUploading = true
        errorMessage = nil
        
        tuneUploadService.uploadTune(request: request) { [weak self] result in
            self?.isUploading = false
            
            switch result {
            case .success(let uploadResult):
                self?.successMessage = "Successfully uploaded '\(self?.title ?? "tune")' to the community library!"
                self?.showUploadSuccess = true
                
                // Hide success message after 3 seconds
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                    self?.showUploadSuccess = false
                    self?.successMessage = nil
                }
                
            case .failure(let error):
                self?.errorMessage = error.errorDescription
            }
        }
    }
    
    /// Validate all inputs
    func validateInputs() {
        validationErrors = []
        
        // Validate title
        if title.isEmpty {
            validationErrors.append("Title is required")
        } else if title.count < 3 {
            validationErrors.append("Title must be at least 3 characters")
        } else if title.count > 100 {
            validationErrors.append("Title must be less than 100 characters")
        }
        
        // Validate description
        if description.isEmpty {
            validationErrors.append("Description is required")
        } else if description.count < 10 {
            validationErrors.append("Description must be at least 10 characters")
        } else if description.count > 1000 {
            validationErrors.append("Description must be less than 1000 characters")
        }
        
        // Validate vehicle type
        let validVehicleTypes = ["Crawler", "Basher", "Drift", "Street", "Race", "Other"]
        if !validVehicleTypes.contains(vehicleType) {
            validationErrors.append("Invalid vehicle type")
        }
        
        // Validate profile
        let profileValidation = tuneUploadService.validateProfileForUpload(profile)
        if !profileValidation.isValid {
            if let error = profileValidation.errorMessage {
                validationErrors.append(error)
            }
        }
    }
    
    /// Clear all error messages
    func clearErrors() {
        errorMessage = nil
        validationErrors = []
    }
    
    /// Reset the form
    func resetForm() {
        profile = Profile(name: "", description: "")
        title = ""
        description = ""
        vehicleType = "Other"
        clearErrors()
    }
    
    /// Load a profile from storage for uploading
    func loadProfile(id: UUID) {
        guard let loadedProfile = profileStorageService.loadProfile(id: id) else {
            errorMessage = "Profile not found"
            return
        }
        
        profile = loadedProfile
        title = loadedProfile.name
        description = loadedProfile.description
        clearErrors()
    }
    
    /// Get available vehicle types
    func getAvailableVehicleTypes() -> [String] {
        return ["Crawler", "Basher", "Drift", "Street", "Race", "Other"]
    }
}

// MARK: - My Uploaded Tunes View Model

/// View model for managing tunes uploaded by the current user
@MainActor
class MyUploadedTunesViewModel: ObservableObject {
    // MARK: - Published Properties
    
    @Published var uploadedTunes: [CommunityTune] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var selectedTune: CommunityTune?
    @Published var showDeleteConfirmation = false
    @Published var tuneToDelete: CommunityTune?
    
    // MARK: - Private Properties
    
    private let tuneUploadService: TuneUploadServiceProtocol
    private let authService: AuthenticationServiceProtocol
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    init(
        tuneUploadService: TuneUploadServiceProtocol,
        authService: AuthenticationServiceProtocol
    ) {
        self.tuneUploadService = tuneUploadService
        self.authService = authService
        
        // Load tunes when authentication state changes
        authService.authState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self = self else { return }
                
                switch state {
                case .authenticated:
                    self.loadUserTunes()
                case .unauthenticated:
                    self.uploadedTunes = []
                    self.errorMessage = "Sign in to view your uploaded tunes"
                default:
                    break
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Public Methods
    
    /// Load all tunes uploaded by the current user
    func loadUserTunes() {
        guard authService.isAuthenticated,
              let userID = authService.currentUser?.id else {
            errorMessage = "You must be logged in to view your uploaded tunes"
            return
        }
        
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                let tunes = try await tuneUploadService.getUserTunes(userID: userID)
                self.uploadedTunes = tunes
                self.isLoading = false
            } catch {
                self.errorMessage = "Failed to load your tunes: \(error.localizedDescription)"
                self.isLoading = false
            }
        }
    }
    
    /// Delete a tune
    func deleteTune(_ tune: CommunityTune) {
        tuneToDelete = tune
        showDeleteConfirmation = true
    }
    
    /// Confirm and execute tune deletion
    func confirmDeleteTune() {
        guard let tune = tuneToDelete else { return }
        
        Task {
            do {
                try await tuneUploadService.deleteTune(id: tune.id)
                
                // Remove from local list
                uploadedTunes.removeAll { $0.id == tune.id }
                
                // Show success message
                errorMessage = nil
                showDeleteConfirmation = false
                tuneToDelete = nil
                
                // Reload tunes to ensure consistency
                loadUserTunes()
                
            } catch {
                errorMessage = "Failed to delete tune: \(error.localizedDescription)"
                showDeleteConfirmation = false
                tuneToDelete = nil
            }
        }
    }
    
    /// Cancel tune deletion
    func cancelDeleteTune() {
        showDeleteConfirmation = false
        tuneToDelete = nil
    }
    
    /// Get total downloads across all user's tunes
    func getTotalDownloads() -> Int {
        return uploadedTunes.reduce(0) { $0 + $1.downloadCount }
    }
    
    /// Get the most downloaded tune
    func getMostPopularTune() -> CommunityTune? {
        return uploadedTunes.max(by: { $0.downloadCount < $1.downloadCount })
    }
}