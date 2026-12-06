import Foundation
import Combine

// MARK: - Firmware Update Domain Models

/// GitHub Release asset
struct FirmwareAsset: Equatable, Identifiable, Codable {
    let id: Int
    let name: String
    let size: Int
    let downloadCount: Int
    let browserDownloadUrl: String
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case size
        case downloadCount = "download_count"
        case browserDownloadUrl = "browser_download_url"
    }
}

/// GitHub Release
struct GitHubRelease: Equatable, Identifiable, Codable {
    let id: Int
    let tagName: String
    let name: String
    let publishedAt: Date
    let body: String
    let assets: [FirmwareAsset]
    let htmlUrl: String
    
    enum CodingKeys: String, CodingKey {
        case id
        case tagName = "tag_name"
        case name
        case publishedAt = "published_at"
        case body
        case assets
        case htmlUrl = "html_url"
    }
    
    // Custom decoder to handle ISO8601 date format
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        tagName = try container.decode(String.self, forKey: .tagName)
        name = try container.decode(String.self, forKey: .name)
        body = try container.decode(String.self, forKey: .body)
        assets = try container.decode([FirmwareAsset].self, forKey: .assets)
        htmlUrl = try container.decode(String.self, forKey: .htmlUrl)
        
        let dateString = try container.decode(String.self, forKey: .publishedAt)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        publishedAt = formatter.date(from: dateString) ?? Date()
    }
    
    /// Extract version number from tag name (e.g., "rel17" -> 17)
    var versionNumber: Int? {
        // Match patterns like "rel17", "v1.2.3", etc.
        let pattern = #"^(?:rel|v)(\d+)"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
            let range = NSRange(tagName.startIndex..., in: tagName)
            if let match = regex.firstMatch(in: tagName, options: [], range: range),
               let versionRange = Range(match.range(at: 1), in: tagName) {
                return Int(tagName[versionRange])
            }
        }
        return nil
    }
    
    /// Find firmware binary assets (exclude bootloader files)
    var firmwareAssets: [FirmwareAsset] {
        assets.filter { asset in
            !asset.name.contains("BOOT") && asset.name.hasSuffix(".bin")
        }
    }
}

/// Firmware update alert state
enum FirmwareUpdateState: Equatable {
    case idle
    case checking
    case upToDate
    case updateAvailable(GitHubRelease)
    case error(String)
}

// MARK: - Firmware Update Service Protocol

/// Abstract interface for checking firmware updates
protocol FirmwareUpdateServiceProtocol {
    /// Check for new firmware releases
    func checkForUpdates() async throws -> FirmwareUpdateState
    
    /// Get the latest release
    func getLatestRelease() async throws -> GitHubRelease?
    
    /// Compare current version with latest release
    func compareVersions(current: String, latest: String) -> VersionComparison
    
    /// Update state publisher
    var updateState: AnyPublisher<FirmwareUpdateState, Never> { get }
}

/// Version comparison result
enum VersionComparison: Equatable {
    case older
    case same
    case newer
}

// MARK: - GitHub API Implementation

/// Real GitHub API client for checking firmware updates
final class GitHubFirmwareUpdateService: FirmwareUpdateServiceProtocol {
    private let repoOwner = "neoxic"
    private let repoName = "ESCape32"
    private let urlSession: URLSession
    
    private let updateStateSubject = CurrentValueSubject<FirmwareUpdateState, Never>(.idle)
    var updateState: AnyPublisher<FirmwareUpdateState, Never> {
        updateStateSubject.eraseToAnyPublisher()
    }
    
    init(urlSession: URLSession = .shared) {
        self.urlSession = urlSession
    }
    
    func checkForUpdates() async throws -> FirmwareUpdateState {
        updateStateSubject.send(.checking)
        
        do {
            guard let latestRelease = try await getLatestRelease() else {
                let state = FirmwareUpdateState.error("No releases found")
                updateStateSubject.send(state)
                return state
            }
            
            // For demo purposes, we'll simulate that current version is older
            // In real app, you'd get current version from ESC via WiFi Linker
            let currentState: FirmwareUpdateState = .updateAvailable(latestRelease)
            updateStateSubject.send(currentState)
            return currentState
            
        } catch {
            let state = FirmwareUpdateState.error(error.localizedDescription)
            updateStateSubject.send(state)
            return state
        }
    }
    
    func getLatestRelease() async throws -> GitHubRelease? {
        let urlString = "https://api.github.com/repos/\(repoOwner)/\(repoName)/releases"
        guard let url = URL(string: urlString) else {
            throw NSError(domain: "ESCTuner", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"])
        }
        
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github.v3+json", forHTTPHeaderField: "Accept")
        request.setValue("ESC-Tuner/1.0", forHTTPHeaderField: "User-Agent")
        
        let (data, response) = try await urlSession.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw NSError(domain: "ESCTuner", code: -1, userInfo: [NSLocalizedDescriptionKey: "GitHub API request failed"])
        }
        
        let decoder = JSONDecoder()
        let releases = try decoder.decode([GitHubRelease].self, from: data)
        
        // Return the first release (most recent)
        return releases.first
    }
    
    func compareVersions(current: String, latest: String) -> VersionComparison {
        // Extract version numbers from strings
        func extractVersion(_ string: String) -> Int? {
            let pattern = #"(\d+)"#
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(string.startIndex..., in: string)
                if let match = regex.firstMatch(in: string, options: [], range: range),
                   let versionRange = Range(match.range(at: 1), in: string) {
                    return Int(string[versionRange])
                }
            }
            return nil
        }
        
        guard let currentVersion = extractVersion(current),
              let latestVersion = extractVersion(latest) else {
            return .same // Can't compare, assume same
        }
        
        if currentVersion < latestVersion {
            return .older
        } else if currentVersion > latestVersion {
            return .newer
        } else {
            return .same
        }
    }
}

// MARK: - Mock Service for Testing

/// Mock firmware update service for testing without network
final class MockFirmwareUpdateService: FirmwareUpdateServiceProtocol {
    private let updateStateSubject = CurrentValueSubject<FirmwareUpdateState, Never>(.idle)
    var updateState: AnyPublisher<FirmwareUpdateState, Never> {
        updateStateSubject.eraseToAnyPublisher()
    }
    
    var mockReleases: [GitHubRelease] = []
    var shouldThrowError = false
    
    func checkForUpdates() async throws -> FirmwareUpdateState {
        updateStateSubject.send(.checking)
        
        if shouldThrowError {
            let state = FirmwareUpdateState.error("Mock network error")
            updateStateSubject.send(state)
            return state
        }
        
        guard let latestRelease = mockReleases.first else {
            let state = FirmwareUpdateState.upToDate
            updateStateSubject.send(state)
            return state
        }
        
        let state = FirmwareUpdateState.updateAvailable(latestRelease)
        updateStateSubject.send(state)
        return state
    }
    
    func getLatestRelease() async throws -> GitHubRelease? {
        if shouldThrowError {
            throw NSError(domain: "ESCTuner", code: -1, userInfo: [NSLocalizedDescriptionKey: "Mock error"])
        }
        return mockReleases.first
    }
    
    func compareVersions(current: String, latest: String) -> VersionComparison {
        // Simple mock implementation
        if current == latest {
            return .same
        }
        return current < latest ? .older : .newer
    }
}

// MARK: - Firmware Update View Model

/// View model for firmware update UI
final class FirmwareUpdateViewModel: ObservableObject {
    @Published var updateState: FirmwareUpdateState = .idle
    @Published var showUpdateAlert = false
    
    private let firmwareService: FirmwareUpdateServiceProtocol
    private var cancellables = Set<AnyCancellable>()
    
    init(firmwareService: FirmwareUpdateServiceProtocol = GitHubFirmwareUpdateService()) {
        self.firmwareService = firmwareService
        
        // Subscribe to update state changes
        firmwareService.updateState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.updateState = state
                self?.showUpdateAlert = self?.shouldShowAlert(for: state) ?? false
            }
            .store(in: &cancellables)
    }
    
    func checkForUpdates() {
        Task {
            do {
                let state = try await firmwareService.checkForUpdates()
                await MainActor.run {
                    self.updateState = state
                    self.showUpdateAlert = self.shouldShowAlert(for: state)
                }
            } catch {
                await MainActor.run {
                    self.updateState = .error(error.localizedDescription)
                    self.showUpdateAlert = false
                }
            }
        }
    }
    
    private func shouldShowAlert(for state: FirmwareUpdateState) -> Bool {
        switch state {
        case .updateAvailable:
            return true
        case .error:
            return true
        default:
            return false
        }
    }
    
    var currentRelease: GitHubRelease? {
        switch updateState {
        case .updateAvailable(let release):
            return release
        default:
            return nil
        }
    }
    
    var errorMessage: String? {
        switch updateState {
        case .error(let message):
            return message
        default:
            return nil
        }
    }
}
