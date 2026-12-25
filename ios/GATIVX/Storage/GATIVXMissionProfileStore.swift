import Foundation
struct GATIVXMissionProfile: Codable, Equatable {
    static let codenames = ["CHASE 75", "IRON CORE", "BUILD THE FRAME", "FORGE ARMOR", "SECOND WIND"]
    var codename: String = "CHASE 75"
    var customTitle: String = ""
    var startingWeightKg: Double?
    var targetWeightKg: Double?
    var latestWeightKg: Double?
    var weightSource: String = ""
    var missionTitle: String {
        let custom = customTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? codename : custom
    }
    var weightProgressPercent: Int {
        guard let start = startingWeightKg, let target = targetWeightKg, let latest = latestWeightKg,
              start.isFinite, target.isFinite, latest.isFinite, start > 0, target > 0, latest > 0, start != target else { return 0 }
        let raw = (start - latest) / (start - target) * 100
        guard raw.isFinite else { return 0 }
        return Int(min(100, max(0, raw)).rounded())
    }
    var weightEmptyState: String { latestWeightKg == nil ? "No log yet" : "" }
}
struct GATIVXMissionProfileStore {
    private let defaults: UserDefaults
    private let keyPrefix = "com.paramitsolutions.gativx.mission-profile.v1"
    init(userDefaults: UserDefaults = .standard) { self.defaults = userDefaults }
    func load(for accountID: String?) throws -> GATIVXMissionProfile {
        guard let data = defaults.data(forKey: storageKey(for: accountID)) else { return GATIVXMissionProfile() }
        do {
            var profile = try JSONDecoder().decode(GATIVXMissionProfile.self, from: data)
            // Legacy mission snapshots may contain profile-owned weight targets. Purge them.
            if profile.startingWeightKg != nil || profile.targetWeightKg != nil {
                profile.startingWeightKg = nil
                profile.targetWeightKg = nil
                try save(profile, for: accountID)
            }
            return profile
        } catch {
            throw NSError(domain: "GATIVXMissionProfileStore", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "The saved mission profile could not be decoded or migrated safely. Original data was preserved."])
        }
    }
    func save(_ profile: GATIVXMissionProfile, for accountID: String?) throws {
        guard GATIVXMissionProfile.codenames.contains(profile.codename) else {
            throw NSError(domain: "GATIVXMissionProfileStore", code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Choose a supported GATIVX mission codename."])
        }
        // Starting/target weights are authoritative in public.profiles, never this local store.
        var storedProfile = profile
        storedProfile.startingWeightKg = nil
        storedProfile.targetWeightKg = nil
        let key = storageKey(for: accountID), data = try JSONEncoder().encode(storedProfile)
        defaults.set(data, forKey: key)
        guard defaults.data(forKey: key) == data,
              let verified = try? JSONDecoder().decode(GATIVXMissionProfile.self, from: data), verified == storedProfile else {
            throw NSError(domain: "GATIVXMissionProfileStore", code: 3,
                userInfo: [NSLocalizedDescriptionKey: "The mission profile could not be read back and verified."])
        }
    }
    func saveManualWeight(_ kilograms: Double, to profile: inout GATIVXMissionProfile) throws {
        guard kilograms.isFinite, (20...500).contains(kilograms) else {
            throw NSError(domain: "GATIVXMissionProfileStore", code: 4,
                userInfo: [NSLocalizedDescriptionKey: "Enter a valid measured weight in kilograms."])
        }
        profile.latestWeightKg = kilograms
        profile.weightSource = "manual"
    }
    func updateHealthKitWeight(_ kilograms: Double?, in profile: inout GATIVXMissionProfile) {
        guard let kilograms, kilograms.isFinite, (20...500).contains(kilograms) else { return }
        profile.latestWeightKg = kilograms
        profile.weightSource = "HealthKit"
    }
    private func storageKey(for accountID: String?) -> String {
        guard let accountID = accountID?.trimmingCharacters(in: .whitespacesAndNewlines), !accountID.isEmpty else { return keyPrefix + ".device" }
        let encoded = Data(accountID.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        return keyPrefix + ".account." + encoded
    }
}
