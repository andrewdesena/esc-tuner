import Foundation

@main
struct LocalProfileDemo {
    static func main() throws {
        let suite = "com.esctuner.demo.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let storage = UserDefaultsLocalStorage(userDefaults: defaults)
        let repository = ProfileRepository(storage: storage)
        let catalog = [Parameter(id: "example", name: "example", value: "0", minValue: 0, maxValue: 100, type: .numeric)]
        try storage.saveParameterCatalog(catalog)
        let original = try repository.createProfile(name: "Demo v1", parameters: ["example": "50"])
        let reopened = ProfileRepository(storage: UserDefaultsLocalStorage(userDefaults: UserDefaults(suiteName: suite)!))
        var loaded = try reopened.loadProfile(id: original.id)!
        precondition(loaded.parameters["example"] == "50")
        loaded.name = "Demo v2"
        loaded.parameters["example"] = "75"
        try reopened.updateProfile(loaded)
        let final = try repository.loadProfile(id: original.id)!
        precondition(final.name == "Demo v2" && final.parameters["example"] == "75")
        let profiles = try repository.loadAllProfiles()
        precondition(profiles.count == 1)
        let merged = original.merge(with: Profile(name: "Patch", parameters: ["example": "80", "extra": "text"]))
        precondition(merged.id == original.id && merged.parameters["example"] == "80")
        do {
            _ = try repository.createProfile(name: "Invalid", parameters: ["example": "101"])
            fatalError("Invalid value accepted")
        } catch { print("Rejected out-of-bounds value: \(error.localizedDescription)") }
        print("PASS: real UserDefaults create/save/reopen/load/modify/save; one profile; merge and bounds validation")
    }
}
