import Foundation

// MARK: - JSON Export/Import Service

/// Service for exporting and importing profiles as JSON files
class ProfileExportImportService {
    
    static let shared = ProfileExportImportService()
    
    private init() {}
    
    // MARK: - Export
    
    /// Export a profile to JSON data
    func exportProfile(_ profile: Profile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        
        do {
            return try encoder.encode(profile)
        } catch {
            throw ProfileExportError.encodingFailed(error)
        }
    }
    
    /// Export a profile to a JSON file
    func exportProfileToFile(_ profile: Profile, to url: URL) throws {
        let data = try exportProfile(profile)
        
        do {
            try data.write(to: url)
        } catch {
            throw ProfileExportError.fileWriteFailed(error)
        }
    }
    
    /// Export a profile to a temporary file for sharing
    func exportProfileToTempFile(_ profile: Profile) throws -> URL {
        let data = try exportProfile(profile)
        let tempDir = FileManager.default.temporaryDirectory
        let fileName = "ESCTuner_Profile_\(profile.id.uuidString.prefix(8)).json"
        let fileURL = tempDir.appendingPathComponent(fileName)
        
        do {
            try data.write(to: fileURL)
            return fileURL
        } catch {
            throw ProfileExportError.fileWriteFailed(error)
        }
    }
    
    // MARK: - Import
    
    /// Import a profile from JSON data
    func importProfile(from data: Data) throws -> Profile {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        do {
            return try decoder.decode(Profile.self, from: data)
        } catch {
            throw ProfileExportError.decodingFailed(error)
        }
    }
    
    /// Import a profile from a JSON file
    func importProfileFromFile(from url: URL) throws -> Profile {
        let data: Data
        
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ProfileExportError.fileReadFailed(error)
        }
        
        return try importProfile(from: data)
    }
    
    /// Validate that data contains a valid profile
    func validateProfileData(_ data: Data) -> Bool {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        do {
            _ = try decoder.decode(Profile.self, from: data)
            return true
        } catch {
            return false
        }
    }
}

// MARK: - Error Types

enum ProfileExportError: LocalizedError {
    case encodingFailed(Error)
    case decodingFailed(Error)
    case fileWriteFailed(Error)
    case fileReadFailed(Error)
    
    var errorDescription: String? {
        switch self {
        case .encodingFailed(let error):
            return "Failed to encode profile: \(error.localizedDescription)"
        case .decodingFailed(let error):
            return "Failed to decode profile: \(error.localizedDescription)"
        case .fileWriteFailed(let error):
            return "Failed to write file: \(error.localizedDescription)"
        case .fileReadFailed(let error):
            return "Failed to read file: \(error.localizedDescription)"
        }
    }
}

// MARK: - Profile Extensions for Export/Import

extension Profile {
    /// Create a copy of this profile with a new ID (for importing duplicates)
    func withNewID() -> Profile {
        return Profile(
            id: UUID(),
            name: name,
            description: description,
            motorSpec: motorSpec,
            vehicleId: vehicleId,
            parameters: parameters,
            createdAt: createdAt,
            updatedAt: Date()
        )
    }
    
    /// Export this profile as a JSON string (for display/debugging)
    func toJSONString() throws -> String {
        let data = try ProfileExportImportService.shared.exportProfile(self)
        guard let string = String(data: data, encoding: .utf8) else {
            throw ProfileExportError.encodingFailed(NSError(domain: "ESCTuner", code: -1))
        }
        return string
    }
}