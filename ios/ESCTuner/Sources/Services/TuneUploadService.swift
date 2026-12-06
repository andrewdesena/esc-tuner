import Foundation
import Combine

// MARK: - Tune Upload Service Protocol

/// Abstract interface for uploading tunes to the community library
/// 
/// For production, this would be implemented with a real backend.
/// For MVP/demo purposes, we extend the MockTuneLibraryService.
protocol TuneUploadServiceProtocol {
    /// Upload a tune to the community library
    /// - Parameters:
    ///   - request: The upload request containing profile and metadata
    ///   - completion: Called with result or error
    func uploadTune(request: TuneUploadRequest, completion: @escaping (Result<TuneUploadResult, TuneUploadError>) -> Void)
    
    /// Get all tunes uploaded by a specific user
    /// - Parameter userID: The user ID to fetch tunes for
    /// - Returns: Array of tunes uploaded by the user
    func getUserTunes(userID: UUID) async throws -> [CommunityTune]
    
    /// Update an existing uploaded tune
    /// - Parameters:
    ///   - tuneID: The ID of the tune to update
    ///   - request: The updated metadata
    /// - Returns: Updated tune
    func updateTune(id: UUID, request: TuneUploadRequest) async throws -> CommunityTune
    
    /// Delete an uploaded tune
    /// - Parameter tuneID: The ID of the tune to delete
    func deleteTune(id: UUID) async throws
    
    /// Validate a profile before upload
    /// - Parameter profile: The profile to validate
    /// - Returns: Validation result
    func validateProfileForUpload(_ profile: Profile) -> ValidationResult
}

// MARK: - Mock Tune Upload Service (extends MockTuneLibraryService)

/// Mock implementation that simulates uploading tunes to the community library
/// 
/// This service works with the existing MockTuneLibraryService to demonstrate
/// the upload functionality without requiring a real backend.
final class MockTuneUploadService: TuneUploadServiceProtocol, ObservableObject {
    private let tuneLibraryService: MockTuneLibraryService
    private let userDefaults: UserDefaults
    
    @Published private(set) var isUploading = false
    @Published private(set) var errorMessage: String?
    
    private let uploadedTunesKey = "com.esctuner.uploadedTunes"
    
    init(tuneLibraryService: MockTuneLibraryService, userDefaults: UserDefaults = .standard) {
        self.tuneLibraryService = tuneLibraryService
        self.userDefaults = userDefaults
    }
    
    // MARK: - Upload Tune
    
    func uploadTune(request: TuneUploadRequest, completion: @escaping (Result<TuneUploadResult, TuneUploadError>) -> Void) {
        isUploading = true
        errorMessage = nil
        
        // Validate the profile
        let validationResult = validateProfileForUpload(request.profile)
        guard validationResult.isValid else {
            isUploading = false
            let error = TuneUploadError.validationFailed(validationResult.errorMessage ?? "Unknown validation error")
            errorMessage = error.errorDescription
            completion(.failure(error))
            return
        }
        
        // Simulate network delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self = self else { return }
            
            // Create the community tune
            let communityTune = CommunityTune(
                profile: request.profile,
                sharedBy: request.sharedBy,
                sharedByName: request.sharedByName,
                title: request.title,
                description: request.description,
                vehicleType: request.vehicleType,
                motorKV: request.profile.motorSpec.kv,
                downloadCount: 0,
                createdAt: Date(),
                updatedAt: Date()
            )
            
            // Add to the tune library
            // Note: In a real implementation, this would be a backend API call
            // For mock, we'll add it to our local storage
            self.saveUploadedTune(communityTune)
            
            let result = TuneUploadResult(tune: communityTune, uploadDate: Date())
            
            self.isUploading = false
            completion(.success(result))
        }
    }
    
    // MARK: - Get User Tunes
    
    func getUserTunes(userID: UUID) async throws -> [CommunityTune] {
        // Simulate network delay
        try await Task.sleep(nanoseconds: 300_000_000) // 0.3 seconds
        
        // Load uploaded tunes and filter by user
        let allUploadedTunes = loadUploadedTunes()
        return allUploadedTunes.filter { $0.sharedBy == userID }
    }
    
    // MARK: - Update Tune
    
    func updateTune(id: UUID, request: TuneUploadRequest) async throws -> CommunityTune {
        // Simulate network delay
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        
        // Validate the profile
        let validationResult = validateProfileForUpload(request.profile)
        guard validationResult.isValid else {
            throw TuneUploadError.validationFailed(validationResult.errorMessage ?? "Unknown validation error")
        }
        
        // Load existing tunes
        var uploadedTunes = loadUploadedTunes()
        
        guard let index = uploadedTunes.firstIndex(where: { $0.id == id }) else {
            throw TuneUploadError.networkError("Tune not found")
        }
        
        // Update the tune
        let updatedTune = CommunityTune(
            id: uploadedTunes[index].id,
            profile: request.profile,
            sharedBy: request.sharedBy,
            sharedByName: request.sharedByName,
            title: request.title,
            description: request.description,
            vehicleType: request.vehicleType,
            motorKV: request.profile.motorSpec.kv,
            downloadCount: uploadedTunes[index].downloadCount,
            createdAt: uploadedTunes[index].createdAt,
            updatedAt: Date()
        )
        
        uploadedTunes[index] = updatedTune
        saveUploadedTunes(uploadedTunes)
        
        return updatedTune
    }
    
    // MARK: - Delete Tune
    
    func deleteTune(id: UUID) async throws {
        // Simulate network delay
        try await Task.sleep(nanoseconds: 300_000_000) // 0.3 seconds
        
        // Load existing tunes
        var uploadedTunes = loadUploadedTunes()
        
        guard let index = uploadedTunes.firstIndex(where: { $0.id == id }) else {
            throw TuneUploadError.networkError("Tune not found")
        }
        
        // Remove the tune
        uploadedTunes.remove(at: index)
        saveUploadedTunes(uploadedTunes)
    }
    
    // MARK: - Validate Profile
    
    func validateProfileForUpload(_ profile: Profile) -> ValidationResult {
        // Check if profile has required fields
        guard !profile.name.isEmpty else {
            return .invalid("Profile must have a name")
        }
        
        guard !profile.description.isEmpty else {
            return .invalid("Profile must have a description")
        }
        
        guard !profile.parameters.isEmpty else {
            return .invalid("Profile must have at least one parameter")
        }
        
        // Validate motor spec
        guard profile.motorSpec.kv > 0 else {
            return .invalid("Motor KV must be greater than 0")
        }
        
        guard profile.motorSpec.poleCount > 0 else {
            return .invalid("Pole count must be greater than 0")
        }
        
        // Validate parameters (basic check)
        for (name, value) in profile.parameters {
            if name.isEmpty {
                return .invalid("Parameter names cannot be empty")
            }
            if value.isEmpty {
                return .invalid("Parameter '\(name)' cannot have an empty value")
            }
        }
        
        return .valid
    }
    
    // MARK: - Storage Helpers
    
    private func loadUploadedTunes() -> [CommunityTune] {
        guard let data = userDefaults.data(forKey: uploadedTunesKey) else {
            return []
        }
        return (try? JSONDecoder().decode([CommunityTune].self, from: data)) ?? []
    }
    
    private func saveUploadedTunes(_ tunes: [CommunityTune]) {
        guard let data = try? JSONEncoder().encode(tunes) else { return }
        userDefaults.set(data, forKey: uploadedTunesKey)
    }
    
    private func saveUploadedTune(_ tune: CommunityTune) {
        var tunes = loadUploadedTunes()
        tunes.append(tune)
        saveUploadedTunes(tunes)
    }
}

// MARK: - Production Backend Implementation (Template)

/// Template for implementing a real tune upload backend
/// 
/// This shows the structure for connecting to a real backend service.
/// Uncomment and implement when a backend is available.
/*
final class ProductionTuneUploadService: TuneUploadServiceProtocol {
    private let baseURL: URL
    private let session: URLSession
    private let authService: AuthenticationServiceProtocol
    
    init(baseURL: URL, session: URLSession = .shared, authService: AuthenticationServiceProtocol) {
        self.baseURL = baseURL
        self.session = session
        self.authService = authService
    }
    
    func uploadTune(request: TuneUploadRequest, completion: @escaping (Result<TuneUploadResult, TuneUploadError>) -> Void) {
        guard let session = authService.currentSession else {
            completion(.failure(.notAuthenticated))
            return
        }
        
        // Encode the request
        guard let requestData = try? JSONEncoder().encode(request) else {
            completion(.failure(.invalidProfileData))
            return
        }
        
        var urlRequest = URLRequest(url: baseURL.appendingPathComponent("/tunes/upload"))
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = requestData
        
        session.dataTask(with: urlRequest) { data, response, error in
            DispatchQueue.main.async {
                if let error = error {
                    completion(.failure(.networkError(error.localizedDescription)))
                    return
                }
                
                guard let data = data else {
                    completion(.failure(.uploadFailed("No data received")))
                    return
                }
                
                do {
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .iso8601
                    let tune = try decoder.decode(CommunityTune.self, from: data)
                    let result = TuneUploadResult(tune: tune, uploadDate: Date())
                    completion(.success(result))
                } catch {
                    completion(.failure(.uploadFailed("Failed to decode response: \(error)")))
                }
            }
        }.resume()
    }
    
    func getUserTunes(userID: UUID) async throws -> [CommunityTune] {
        guard let session = authService.currentSession else {
            throw TuneUploadError.notAuthenticated
        }
        
        let url = baseURL.appendingPathComponent("/users/\(userID.uuidString)/tunes")
        
        var urlRequest = URLRequest(url: url)
        urlRequest.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        
        let (data, response) = try await session.data(for: urlRequest)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw TuneUploadError.networkError("Server returned error")
        }
        
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([CommunityTune].self, from: data)
    }
    
    func updateTune(id: UUID, request: TuneUploadRequest) async throws -> CommunityTune {
        guard let session = authService.currentSession else {
            throw TuneUploadError.notAuthenticated
        }
        
        let url = baseURL.appendingPathComponent("/tunes/\(id.uuidString)")
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "PUT"
        urlRequest.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(request)
        
        let (data, response) = try await session.data(for: urlRequest)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw TuneUploadError.uploadFailed("Server returned error")
        }
        
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(CommunityTune.self, from: data)
    }
    
    func deleteTune(id: UUID) async throws {
        guard let session = authService.currentSession else {
            throw TuneUploadError.notAuthenticated
        }
        
        let url = baseURL.appendingPathComponent("/tunes/\(id.uuidString)")
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "DELETE"
        urlRequest.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        
        let (_, response) = try await session.data(for: urlRequest)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw TuneUploadError.uploadFailed("Server returned error")
        }
    }
    
    func validateProfileForUpload(_ profile: Profile) -> ValidationResult {
        // In production, this might validate against backend rules
        // For now, use the same validation as mock
        return MockTuneUploadService.validateProfileForUpload(profile)
    }
}
*/