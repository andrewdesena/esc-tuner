import Foundation

// MARK: - Profile Export/Import Service

final class ProfileExportImportService {
    static let shared = ProfileExportImportService()
    
    private init() {}
    
    // MARK: - Export
    
    /// Export a profile to JSON data
    func exportProfile(_ profile: Profile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        
        let exportData = ProfileExportData(
            id: profile.id,
            name: profile.name,
            description: profile.description,
            motorSpec: profile.motorSpec,
            vehicleId: profile.vehicleId,
            parameters: profile.parameters,
            createdAt: profile.createdAt,
            updatedAt: profile.updatedAt,
            telemetrySession: profile.telemetrySession
        )
        
        return try encoder.encode(exportData)
    }
    
    /// Export a profile to a file at the specified URL
    func exportProfileToFile(_ profile: Profile, to url: URL) throws {
        let data = try exportProfile(profile)
        try data.write(to: url)
    }
    
    /// Export a profile to a temporary file, returns the file URL
    func exportProfileToTempFile(_ profile: Profile) throws -> URL {
        let tempDir = FileManager.default.temporaryDirectory
        let fileName = "profile_\(profile.id.uuidString.prefix(8)).json"
        let fileURL = tempDir.appendingPathComponent(fileName)
        
        try exportProfileToFile(profile, to: fileURL)
        return fileURL
    }
    
    // MARK: - Import
    
    /// Import a profile from JSON data
    func importProfile(from data: Data) throws -> Profile {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        let exportData = try decoder.decode(ProfileExportData.self, from: data)
        
        return Profile(
            id: exportData.id,
            name: exportData.name,
            description: exportData.description,
            motorSpec: exportData.motorSpec,
            vehicleId: exportData.vehicleId,
            parameters: exportData.parameters,
            createdAt: exportData.createdAt,
            updatedAt: exportData.updatedAt,
            telemetrySession: exportData.telemetrySession
        )
    }
    
    /// Import a profile from a JSON file
    func importProfileFromFile(from url: URL) throws -> Profile {
        let data = try Data(contentsOf: url)
        return try importProfile(from: data)
    }
    
    // MARK: - Validation
    
    /// Validate that data represents a valid profile export
    func validateProfileData(_ data: Data) -> Bool {
        do {
            _ = try JSONDecoder().decode(ProfileExportData.self, from: data)
            return true
        } catch {
            return false
        }
    }
}

// MARK: - Export Data Structure

private struct ProfileExportData: Codable {
    let id: UUID
    let name: String
    let description: String?
    let motorSpec: Profile.MotorSpec?
    let vehicleId: UUID?
    let parameters: [String: String]
    let createdAt: Date
    let updatedAt: Date
    let telemetrySession: TelemetrySession?
}

// MARK: - Profile Extension for JSON

extension Profile {
    /// Convert to JSON string
    func toJSONString() throws -> String {
        let service = ProfileExportImportService.shared
        let data = try service.exportProfile(self)
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}