import Foundation

// MARK: - Local Profile Storage

/// Service for managing local profile storage
class ProfileStorageService {
    
    static let shared = ProfileStorageService()
    
    private let userDefaults = UserDefaults.standard
    private let profilesKey = "com.esctuner.profiles"
    
    private init() {}
    
    // MARK: - CRUD Operations
    
    /// Get all stored profiles
    func getAllProfiles() -> [Profile] {
        guard let data = userDefaults.data(forKey: profilesKey) else {
            return []
        }
        
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        do {
            return try decoder.decode([Profile].self, from: data)
        } catch {
            print("Failed to decode profiles: \(error)")
            return []
        }
    }
    
    /// Save a profile
    func saveProfile(_ profile: Profile) {
        var profiles = getAllProfiles()
        
        // Update existing or add new
        if let index = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[index] = profile
        } else {
            profiles.append(profile)
        }
        
        saveProfiles(profiles)
    }
    
    /// Delete a profile
    func deleteProfile(id: UUID) {
        var profiles = getAllProfiles()
        profiles.removeAll { $0.id == id }
        saveProfiles(profiles)
    }
    
    /// Get profile by ID
    func getProfile(id: UUID) -> Profile? {
        return getAllProfiles().first { $0.id == id }
    }
    
    /// Clear all profiles
    func clearAllProfiles() {
        userDefaults.removeObject(forKey: profilesKey)
    }
    
    // MARK: - Private Methods
    
    private func saveProfiles(_ profiles: [Profile]) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        
        do {
            let data = try encoder.encode(profiles)
            userDefaults.set(data, forKey: profilesKey)
        } catch {
            print("Failed to encode profiles: \(error)")
        }
    }
}

// MARK: - AppState Extensions for Profile Management

extension AppState {
    /// Add an imported profile to local storage
    func addImportedProfile(_ profile: Profile) {
        // Create a copy with new ID to avoid conflicts
        let newProfile = profile.withNewID()
        ProfileStorageService.shared.saveProfile(newProfile)
        
        // Update published property
        objectWillChange.send()
        
        print("Imported profile: \(newProfile.name)")
    }
    
    /// Save a profile
    func saveProfile(_ profile: Profile) {
        ProfileStorageService.shared.saveProfile(profile)
        selectedProfile = profile
    }
    
    /// Load profiles from storage
    func loadProfiles() {
        let profiles = ProfileStorageService.shared.getAllProfiles()
        // Note: We'd need to add a @Published var profiles to AppState
        print("Loaded \(profiles.count) profiles from storage")
    }
}