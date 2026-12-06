import Foundation
import Combine

// MARK: - Tune Library Service Protocol

/// Abstract interface for the community tune library backend
/// 
/// For production, this would be implemented with a real backend (e.g., Firebase, Supabase,
/// or a custom API). For MVP/demo purposes, we provide a MockTuneLibraryService that
/// simulates backend behavior with local data.
protocol TuneLibraryServiceProtocol {
    /// Search and filter tunes in the community library
    /// - Parameters:
    ///   - filter: Search text, vehicle type, motor KV range, and sort options
    ///   - completion: Called with array of matching tunes
    func searchTunes(filter: TuneLibraryFilter, completion: @escaping ([CommunityTune]) -> Void)
    
    /// Download a specific tune from the library
    /// - Parameter tuneID: The UUID of the tune to download
    /// - Returns: The downloaded tune with full profile data
    func downloadTune(id: UUID) async throws -> CommunityTune
    
    /// Get statistics about the tune library
    func getLibraryStats(completion: @escaping (TuneLibraryStats?) -> Void)
    
    /// Report a tune as problematic (out of scope for MVP, but interface included)
    func reportTune(id: UUID, reason: String) async throws
}

// MARK: - Mock Tune Library Service (for Demo/MVP)

/// Mock implementation that simulates a community tune library backend
/// 
/// This service uses in-memory data to demonstrate the tune library functionality
/// without requiring a real backend. In production, replace with actual network calls.
final class MockTuneLibraryService: TuneLibraryServiceProtocol, ObservableObject {
    private let searchSubject = CurrentValueSubject<[CommunityTune], Never>([])
    private var allTunes: [CommunityTune] = []
    private let downloadedTuneIDsKey = "com.esctuner.downloadedTunes"
    
    private let userDefaults: UserDefaults
    
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    
    var searchResults: AnyPublisher<[CommunityTune], Never> {
        searchSubject.eraseToAnyPublisher()
    }
    
    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        loadMockTunes()
    }
    
    // MARK: - Search Tunes
    
    func searchTunes(filter: TuneLibraryFilter, completion: @escaping ([CommunityTune]) -> Void) {
        isLoading = true
        errorMessage = nil
        
        // Simulate network delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self = self else { return }
            
            var results = self.allTunes
            
            // Apply text search filter
            if !filter.searchText.isEmpty {
                let searchText = filter.searchText.lowercased()
                results = results.filter { tune in
                    tune.title.lowercased().contains(searchText) ||
                    tune.description.lowercased().contains(searchText) ||
                    tune.sharedByName.lowercased().contains(searchText)
                }
            }
            
            // Apply vehicle type filter
            if let vehicleType = filter.vehicleType {
                results = results.filter { $0.vehicleType == vehicleType }
            }
            
            // Apply motor KV range filter
            if let kvRange = filter.motorKVRange {
                results = results.filter { kvRange.contains($0.motorKV) }
            }
            
            // Apply sorting
            switch filter.sortBy {
            case .popularity:
                results.sort { $0.downloadCount > $1.downloadCount }
            case .newest:
                results.sort { $0.createdAt > $1.createdAt }
            case .oldest:
                results.sort { $0.createdAt < $1.createdAt }
            case .name:
                results.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            }
            
            self.searchSubject.send(results)
            self.isLoading = false
            completion(results)
        }
    }
    
    // MARK: - Download Tune
    
    func downloadTune(id: UUID) async throws -> CommunityTune {
        // Simulate network delay
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        
        guard let tune = allTunes.first(where: { $0.id == id }) else {
            throw TuneLibraryError.tuneNotFound
        }
        
        // Check if already downloaded
        let downloadedIDs = loadDownloadedTuneIDs()
        if downloadedIDs.contains(id) {
            throw TuneLibraryError.alreadyDownloaded
        }
        
        // Increment download count
        if let index = allTunes.firstIndex(where: { $0.id == id }) {
            allTunes[index].downloadCount += 1
        }
        
        // Mark as downloaded
        var updatedIDs = downloadedIDs
        updatedIDs.append(id)
        saveDownloadedTuneIDs(updatedIDs)
        
        return tune
    }
    
    // MARK: - Library Statistics
    
    func getLibraryStats(completion: @escaping (TuneLibraryStats?) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self = self else { return }
            
            let totalTunes = self.allTunes.count
            let totalDownloads = self.allTunes.reduce(0) { $0 + $1.downloadCount }
            let uniqueAuthors = Set(self.allTunes.map { $0.sharedBy }).count
            
            // Find most popular vehicle type
            let vehicleTypeCounts = Dictionary(grouping: self.allTunes, by: { $0.vehicleType })
                .mapValues { tunes in tunes.reduce(0) { $0 + $1.downloadCount } }
            let mostPopularVehicleType = vehicleTypeCounts.max(by: { $0.value < $1.value })?.key
            
            let stats = TuneLibraryStats(
                totalTunes: totalTunes,
                totalDownloads: totalDownloads,
                uniqueAuthors: uniqueAuthors,
                mostPopularVehicleType: mostPopularVehicleType
            )
            
            completion(stats)
        }
    }
    
    // MARK: - Report Tune
    
    func reportTune(id: UUID, reason: String) async throws {
        // In production, this would send a report to the backend
        // For MVP, just simulate success
        try await Task.sleep(nanoseconds: 200_000_000) // 0.2 seconds
        // Simulate successful report submission
    }
    
    // MARK: - Download Tracking
    
    private func loadDownloadedTuneIDs() -> [UUID] {
        guard let data = userDefaults.data(forKey: downloadedTuneIDsKey) else {
            return []
        }
        return (try? JSONDecoder().decode([UUID].self, from: data)) ?? []
    }
    
    private func saveDownloadedTuneIDs(_ ids: [UUID]) {
        guard let data = try? JSONEncoder().encode(ids) else { return }
        userDefaults.set(data, forKey: downloadedTuneIDsKey)
    }
    
    // MARK: - Mock Data
    
    private func loadMockTunes() {
        // Create mock tunes representing different vehicle types and motor KVs
        let crawlerTune = CommunityTune(
            profile: Profile(
                name: "Crawler Precision",
                description: "Slow, controlled crawling tune with precise throttle response",
                motorSpec: Profile.MotorSpec(kv: 1200, poleCount: 14),
                parameters: [
                    "throt_set": "100",
                    "timing": "15",
                    "damp": "1",
                    "throt_mode": "2",
                    "duty_spup": "20",
                    "duty_ramp": "40"
                ]
            ),
            sharedBy: UUID(),
            sharedByName: "TrailMaster42",
            title: "Rock Crawler Precision Tune",
            description: "Perfect for technical rock crawling. Slow, smooth power delivery with excellent control at low speeds.",
            vehicleType: "Crawler",
            motorKV: 1200,
            downloadCount: 156,
            createdAt: Date().addingTimeInterval(-30 * 24 * 60 * 60), // 30 days ago
            updatedAt: Date().addingTimeInterval(-30 * 24 * 60 * 60)
        )
        
        let basherTune = CommunityTune(
            profile: Profile(
                name: "Bash Monster",
                description: "Aggressive basher tune with high response and power",
                motorSpec: Profile.MotorSpec(kv: 2050, poleCount: 14),
                parameters: [
                    "throt_set": "100",
                    "timing": "25",
                    "damp": "0",
                    "throt_mode": "4",
                    "duty_spup": "60",
                    "duty_ramp": "80"
                ]
            ),
            sharedBy: UUID(),
            sharedByName: "BasherKing",
            title: "Aggressive Basher Tune",
            description: "High-response basher tune for maximum acceleration and top speed. Great for dirt bikes and trucks.",
            vehicleType: "Basher",
            motorKV: 2050,
            downloadCount: 289,
            createdAt: Date().addingTimeInterval(-14 * 24 * 60 * 60), // 14 days ago
            updatedAt: Date().addingTimeInterval(-14 * 24 * 60 * 60)
        )
        
        let driftTune = CommunityTune(
            profile: Profile(
                name: "Drift King",
                description: "Smooth drift tune with predictable slide characteristics",
                motorSpec: Profile.MotorSpec(kv: 3300, poleCount: 12),
                parameters: [
                    "throt_set": "85",
                    "timing": "20",
                    "damp": "1",
                    "throt_mode": "3",
                    "duty_spup": "35",
                    "duty_ramp": "55"
                ]
            ),
            sharedBy: UUID(),
            sharedByName: "DriftPro",
            title: "Competition Drift Setup",
            description: "Tournament-ready drift tune with smooth power band and predictable slide behavior.",
            vehicleType: "Drift",
            motorKV: 3300,
            downloadCount: 98,
            createdAt: Date().addingTimeInterval(-7 * 24 * 60 * 60), // 7 days ago
            updatedAt: Date().addingTimeInterval(-7 * 24 * 60 * 60)
        )
        
        let streetTune = CommunityTune(
            profile: Profile(
                name: "Street Racer",
                description: "Balanced street tune for on-road racing",
                motorSpec: Profile.MotorSpec(kv: 2400, poleCount: 14),
                parameters: [
                    "throt_set": "95",
                    "timing": "22",
                    "damp": "0",
                    "throt_mode": "5",
                    "duty_spup": "50",
                    "duty_ramp": "70"
                ]
            ),
            sharedBy: UUID(),
            sharedByName: "StreetRacer",
            title: "On-Road Racing Tune",
            description: "Balanced tune for on-road racing. Good balance between acceleration and top speed.",
            vehicleType: "Street",
            motorKV: 2400,
            downloadCount: 134,
            createdAt: Date().addingTimeInterval(-21 * 24 * 60 * 60), // 21 days ago
            updatedAt: Date().addingTimeInterval(-21 * 24 * 60 * 60)
        )
        
        let raceTune = CommunityTune(
            profile: Profile(
                name: "Race Day",
                description: "High-performance race tune",
                motorSpec: Profile.MotorSpec(kv: 3600, poleCount: 10),
                parameters: [
                    "throt_set": "100",
                    "timing": "30",
                    "damp": "0",
                    "throt_mode": "6",
                    "duty_spup": "70",
                    "duty_ramp": "90"
                ]
            ),
            sharedBy: UUID(),
            sharedByName: "SpeedDemon",
            title: "Competitive Race Tune",
            description: "Maximum performance race tune. Aggressive response and high top-end speed.",
            vehicleType: "Race",
            motorKV: 3600,
            downloadCount: 203,
            createdAt: Date().addingTimeInterval(-10 * 24 * 60 * 60), // 10 days ago
            updatedAt: Date().addingTimeInterval(-10 * 24 * 60 * 60)
        )
        
        allTunes = [crawlerTune, basherTune, driftTune, streetTune, raceTune]
    }
}

// MARK: - Production Backend Implementation (Template)

/// Template for implementing a real tune library backend
/// 
/// This shows the structure for connecting to a real backend service.
/// Uncomment and implement when a backend is available.
/*
final class ProductionTuneLibraryService: TuneLibraryServiceProtocol {
    private let baseURL: URL
    private let session: URLSession
    private let authService: AuthenticationServiceProtocol
    
    init(baseURL: URL, session: URLSession = .shared, authService: AuthenticationServiceProtocol) {
        self.baseURL = baseURL
        self.session = session
        self.authService = authService
    }
    
    func searchTunes(filter: TuneLibraryFilter, completion: @escaping ([CommunityTune]) -> Void) {
        guard let session = authService.currentSession else {
            completion([])
            return
        }
        
        var components = URLComponents(url: baseURL.appendingPathComponent("/tunes"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "search", value: filter.searchText),
            URLQueryItem(name: "vehicle_type", value: filter.vehicleType),
            URLQueryItem(name: "sort", value: filter.sortBy.rawValue)
        ]
        
        guard let url = components?.url else {
            completion([])
            return
        }
        
        var request = URLRequest(url: url)
        request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        
        session.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                if let error = error {
                    print("Tune library search error: \(error)")
                    completion([])
                    return
                }
                
                guard let data = data else {
                    completion([])
                    return
                }
                
                do {
                    let tunes = try JSONDecoder().decode([CommunityTune].self, from: data)
                    completion(tunes)
                } catch {
                    print("Failed to decode tunes: \(error)")
                    completion([])
                }
            }
        }.resume()
    }
    
    func downloadTune(id: UUID) async throws -> CommunityTune {
        guard let session = authService.currentSession else {
            throw TuneLibraryError.networkError("Not authenticated")
        }
        
        let url = baseURL.appendingPathComponent("/tunes/\(id.uuidString)/download")
        
        var request = URLRequest(url: url)
        request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw TuneLibraryError.downloadFailed("Server returned error")
        }
        
        return try JSONDecoder().decode(CommunityTune.self, from: data)
    }
    
    func getLibraryStats(completion: @escaping (TuneLibraryStats?) -> Void) {
        // Similar implementation to searchTunes
        completion(nil)
    }
    
    func reportTune(id: UUID, reason: String) async throws {
        // POST to /tunes/{id}/report
    }
}
*/