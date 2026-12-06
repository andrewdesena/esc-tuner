import Foundation

// MARK: - Community Tune Library Models

/// A tune shared by a community member
struct CommunityTune: Codable, Equatable, Identifiable {
    let id: UUID
    let profile: Profile // The actual tune parameters
    let sharedBy: UUID // User ID of who shared it
    let sharedByName: String // Display name for attribution
    let title: String
    let description: String
    let vehicleType: String // "Crawler", "Basher", "Drift", etc.
    let motorKV: Int // Motor KV rating
    let downloadCount: Int // Popularity metric
    let createdAt: Date
    let updatedAt: Date
    
    init(
        id: UUID = UUID(),
        profile: Profile,
        sharedBy: UUID,
        sharedByName: String,
        title: String,
        description: String,
        vehicleType: String,
        motorKV: Int,
        downloadCount: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.profile = profile
        self.sharedBy = sharedBy
        self.sharedByName = sharedByName
        self.title = title
        self.description = description
        self.vehicleType = vehicleType
        self.motorKV = motorKV
        self.downloadCount = downloadCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// Search and filter options for the tune library
struct TuneLibraryFilter: Equatable {
    var searchText: String = ""
    var vehicleType: String? // nil = all types
    var motorKVRange: ClosedRange<Int>? // nil = all KV values
    var sortBy: TuneSortOption = .popularity
    
    enum TuneSortOption: String, CaseIterable {
        case popularity = "Most Downloaded"
        case newest = "Newest First"
        case oldest = "Oldest First"
        case name = "Name (A-Z)"
    }
    
    var isActive: Bool {
        return !searchText.isEmpty || vehicleType != nil || motorKVRange != nil
    }
    
    var activeFilterCount: Int {
        var count = 0
        if !searchText.isEmpty { count += 1 }
        if vehicleType != nil { count += 1 }
        if motorKVRange != nil { count += 1 }
        return count
    }
}

/// Result of downloading a tune
struct DownloadedTune {
    let tune: CommunityTune
    let profile: Profile
    let downloadTime: Date
}

/// Error types for tune library operations
enum TuneLibraryError: Error, LocalizedError {
    case networkError(String)
    case downloadFailed(String)
    case tuneNotFound
    case alreadyDownloaded
    case invalidTuneData
    
    var errorDescription: String? {
        switch self {
        case .networkError(let message):
            return "Network error: \(message)"
        case .downloadFailed(let message):
            return "Download failed: \(message)"
        case .tuneNotFound:
            return "Tune not found in library"
        case .alreadyDownloaded:
            return "This tune is already in your profile library"
        case .invalidTuneData:
            return "Tune data is invalid or corrupted"
        }
    }
}

// MARK: - Tune Library Statistics

/// Statistics about the community tune library
struct TuneLibraryStats {
    let totalTunes: Int
    let totalDownloads: Int
    let uniqueAuthors: Int
    let mostPopularVehicleType: String?
}