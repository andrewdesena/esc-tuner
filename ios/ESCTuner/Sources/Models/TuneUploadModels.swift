import Foundation

// MARK: - Upload Models

/// Metadata for uploading a tune to the community library
struct TuneUploadRequest {
    let profile: Profile
    let title: String
    let description: String
    let vehicleType: String
    let sharedBy: UUID // User ID
    let sharedByName: String // Display name
    
    init(
        profile: Profile,
        title: String,
        description: String,
        vehicleType: String,
        sharedBy: UUID,
        sharedByName: String
    ) {
        self.profile = profile
        self.title = title
        self.description = description
        self.vehicleType = vehicleType
        self.sharedBy = sharedBy
        self.sharedByName = sharedByName
    }
}

/// Result of uploading a tune
struct TuneUploadResult {
    let tune: CommunityTune
    let uploadDate: Date
}

/// Error types for upload operations
enum TuneUploadError: Error, LocalizedError {
    case networkError(String)
    case uploadFailed(String)
    case invalidProfileData
    case notAuthenticated
    case validationFailed(String)
    case duplicateTune
    
    var errorDescription: String? {
        switch self {
        case .networkError(let message):
            return "Network error: \(message)"
        case .uploadFailed(let message):
            return "Upload failed: \(message)"
        case .invalidProfileData:
            return "Profile data is invalid or incomplete"
        case .notAuthenticated:
            return "You must be logged in to upload tunes"
        case .validationFailed(let message):
            return "Validation failed: \(message)"
        case .duplicateTune:
            return "A similar tune already exists in the library"
        }
    }
}

// MARK: - User Uploaded Tune Management

/// Information about tunes uploaded by the current user
struct UserUploadedTunesInfo {
    let tunes: [CommunityTune]
    let totalUploads: Int
    let totalDownloads: Int
    let lastUploadDate: Date?
}