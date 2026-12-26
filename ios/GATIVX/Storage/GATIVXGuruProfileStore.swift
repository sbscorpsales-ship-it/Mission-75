import Foundation

/// Private, on-device Guru answers scoped to the authenticated GATIVX account.
/// Legacy unowned answers are never assigned to the first account automatically.
struct GATIVXGuruProfile: Codable, Equatable {
    var goal: String = ""
    var purpose: String = ""
    var emotion: String = ""
    var nextAction: String = ""
    var journeyDurationDays: Int = 90
    var activeJourneyDurationDays: Int = 0
    var journeyStartedAt: Double = 0
    var journeyGoal: String = ""
    var dietPreference: String = "Not set"
    var fitnessLevel: String = "Beginner"
    var currentConcern: String = ""
    var ikigaiAnswers: [String: String] = [:]

    init(
        goal: String = "",
        purpose: String = "",
        emotion: String = "",
        nextAction: String = "",
        journeyDurationDays: Int = 90,
        activeJourneyDurationDays: Int = 0,
        journeyStartedAt: Double = 0,
        journeyGoal: String = "",
        dietPreference: String = "Not set",
        fitnessLevel: String = "Beginner",
        currentConcern: String = "",
        ikigaiAnswers: [String: String] = [:]
    ) {
        self.goal = goal
        self.purpose = purpose
        self.emotion = emotion
        self.nextAction = nextAction
        self.journeyDurationDays = journeyDurationDays
        self.activeJourneyDurationDays = activeJourneyDurationDays
        self.journeyStartedAt = journeyStartedAt
        self.journeyGoal = journeyGoal
        self.dietPreference = dietPreference
        self.fitnessLevel = fitnessLevel
        self.currentConcern = currentConcern
        self.ikigaiAnswers = ikigaiAnswers
    }

    private enum CodingKeys: String, CodingKey {
        case goal, purpose, emotion, nextAction, journeyDurationDays
        case activeJourneyDurationDays, journeyStartedAt, journeyGoal
        case dietPreference, fitnessLevel, currentConcern, ikigaiAnswers
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        goal = try values.decodeIfPresent(String.self, forKey: .goal) ?? ""
        purpose = try values.decodeIfPresent(String.self, forKey: .purpose) ?? ""
        emotion = try values.decodeIfPresent(String.self, forKey: .emotion) ?? ""
        nextAction = try values.decodeIfPresent(String.self, forKey: .nextAction) ?? ""
        journeyDurationDays = try values.decodeIfPresent(Int.self, forKey: .journeyDurationDays) ?? 90
        activeJourneyDurationDays = try values.decodeIfPresent(Int.self, forKey: .activeJourneyDurationDays) ?? 0
        journeyStartedAt = try values.decodeIfPresent(Double.self, forKey: .journeyStartedAt) ?? 0
        journeyGoal = try values.decodeIfPresent(String.self, forKey: .journeyGoal) ?? ""
        dietPreference = try values.decodeIfPresent(String.self, forKey: .dietPreference) ?? "Not set"
        fitnessLevel = try values.decodeIfPresent(String.self, forKey: .fitnessLevel) ?? "Beginner"
        currentConcern = try values.decodeIfPresent(String.self, forKey: .currentConcern) ?? ""
        ikigaiAnswers = try values.decodeIfPresent([String: String].self, forKey: .ikigaiAnswers) ?? [:]
    }

    var isEmpty: Bool {
        goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        purpose.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        emotion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        nextAction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        journeyDurationDays == 90 &&
        activeJourneyDurationDays == 0 &&
        journeyStartedAt == 0 &&
        journeyGoal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        dietPreference == "Not set" &&
        fitnessLevel == "Beginner" &&
        currentConcern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        ikigaiAnswers.values.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

struct GATIVXGuruProfileStore {
    private let userDefaults: UserDefaults
    private let keyPrefix = "com.paramitsolutions.gativx.guru-profile.v1"
    private let deviceKey = "com.paramitsolutions.gativx.guru-profile.v1.device"
    private let legacyKeys = [
        "gativx.guru.goal",
        "gativx.guru.purpose",
        "gativx.guru.emotion",
        "gativx.guru.nextAction",
        "gativx.journey.durationDays",
        "gativx.journey.activeDurationDays",
        "gativx.journey.startedAt",
        "gativx.journey.goal"
    ]

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func load(for accountID: String?) throws -> GATIVXGuruProfile {
        let key = storageKey(for: accountID)
        guard let data = userDefaults.data(forKey: key) else { return GATIVXGuruProfile() }
        do {
            return try JSONDecoder().decode(GATIVXGuruProfile.self, from: data)
        } catch {
            throw NSError(
                domain: "GATIVXGuruProfileStore",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "The saved Guru profile could not be decoded. Original data was preserved."]
            )
        }
    }

    func save(_ profile: GATIVXGuruProfile, for accountID: String?) throws {
        let key = storageKey(for: accountID)
        let data = try JSONEncoder().encode(profile)
        userDefaults.set(data, forKey: key)
        guard let saved = userDefaults.data(forKey: key),
              saved == data,
              let verified = try? JSONDecoder().decode(GATIVXGuruProfile.self, from: saved),
              verified == profile else {
            throw NSError(
                domain: "GATIVXGuruProfileStore",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "The Guru profile could not be read back and verified."]
            )
        }
    }

    /// Returns the old unowned profile only for an explicit import prompt.
    /// It is deliberately not used by load(for:), even when an account has no profile.
    func legacyProfile() -> GATIVXGuruProfile? {
        guard legacyKeys.contains(where: { userDefaults.object(forKey: $0) != nil }) else { return nil }
        let profile = GATIVXGuruProfile(
            goal: userDefaults.string(forKey: "gativx.guru.goal") ?? "",
            purpose: userDefaults.string(forKey: "gativx.guru.purpose") ?? "",
            emotion: userDefaults.string(forKey: "gativx.guru.emotion") ?? "",
            nextAction: userDefaults.string(forKey: "gativx.guru.nextAction") ?? "",
            journeyDurationDays: userDefaults.object(forKey: "gativx.journey.durationDays") == nil
                ? 90 : userDefaults.integer(forKey: "gativx.journey.durationDays"),
            activeJourneyDurationDays: userDefaults.integer(forKey: "gativx.journey.activeDurationDays"),
            journeyStartedAt: userDefaults.double(forKey: "gativx.journey.startedAt"),
            journeyGoal: userDefaults.string(forKey: "gativx.journey.goal") ?? ""
        )
        return profile.isEmpty ? nil : profile
    }

    /// Move the legacy unowned profile to one account only after the member taps Import.
    /// The legacy keys are cleared only after the account-scoped copy is verified.
    func importLegacyProfile(for accountID: String) throws -> GATIVXGuruProfile? {
        guard try load(for: accountID).isEmpty,
              let legacy = legacyProfile() else { return nil }
        try save(legacy, for: accountID)
        for key in legacyKeys {
            userDefaults.removeObject(forKey: key)
        }
        return legacy
    }

    private func storageKey(for accountID: String?) -> String {
        guard let accountID = accountID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !accountID.isEmpty else {
            return deviceKey
        }
        let encoded = Data(accountID.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "\(keyPrefix).account.\(encoded)"
    }
}
