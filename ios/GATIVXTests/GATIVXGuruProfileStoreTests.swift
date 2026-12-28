import XCTest
@testable import GATIVX

final class GATIVXGuruProfileStoreTests: XCTestCase {
    private func makeStore() -> (GATIVXGuruProfileStore, UserDefaults, String) {
        let suite = "GATIVXGuruProfileStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (GATIVXGuruProfileStore(userDefaults: defaults), defaults, suite)
    }

    func testPreviouslySavedGuruProfileDecodesWithNewPreferencesDefaulted() throws {
        let legacyJSON = """
        {
          "goal": "Build strength",
          "purpose": "Stay active",
          "emotion": "Confident",
          "nextAction": "Walk ten minutes",
          "journeyDurationDays": 90,
          "activeJourneyDurationDays": 30,
          "journeyStartedAt": 1800000000,
          "journeyGoal": "Build strength"
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(GATIVXGuruProfile.self, from: legacyJSON)
        XCTAssertEqual(decoded.goal, "Build strength")
        XCTAssertEqual(decoded.dietPreference, "Not set")
        XCTAssertEqual(decoded.fitnessLevel, "Beginner")
        XCTAssertEqual(decoded.currentConcern, "")
        XCTAssertTrue(decoded.ikigaiAnswers.isEmpty)
    }

    func testIkigaiReflectionsRoundTripWithTheChosenAccountOnly() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        let profile = GATIVXGuruProfile(
            goal: "Walk with my family",
            ikigaiAnswers: [
                "healthVision": "Have energy for family hikes",
                "sportsJoy": "I enjoy walking outdoors",
                "love": "Time outside with my family"
            ]
        )
        try store.save(profile, for: "account-A")

        XCTAssertEqual(try store.load(for: "account-A"), profile)
        XCTAssertEqual(try store.load(for: "account-B"), GATIVXGuruProfile())
    }

    func testGuruProfilesAreIsolatedByAuthenticatedAccount() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        let first = GATIVXGuruProfile(
            goal: "Build strength",
            purpose: "Stay active with my family",
            emotion: "Confident",
            nextAction: "Walk for ten minutes",
            journeyDurationDays: 90,
            activeJourneyDurationDays: 90,
            journeyStartedAt: 1_800_000_000,
            journeyGoal: "Build strength",
            dietPreference: "Vegetarian",
            fitnessLevel: "Returning",
            currentConcern: "Recovering from ankle sprain"
        )
        let second = GATIVXGuruProfile(goal: "Improve mobility", purpose: "Move comfortably")

        try store.save(first, for: "account-A")
        try store.save(second, for: "account-B")

        XCTAssertEqual(try store.load(for: "account-A"), first)
        XCTAssertEqual(try store.load(for: "account-A").currentConcern, "Recovering from ankle sprain")
        XCTAssertEqual(try store.load(for: "account-B"), second)
        XCTAssertEqual(try store.load(for: nil), GATIVXGuruProfile())
    }

    func testLegacyUnownedGuruAnswersAreNotAutomaticallyAssignedToAnAccount() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("Old guest goal", forKey: "gativx.guru.goal")
        defaults.set("Old guest purpose", forKey: "gativx.guru.purpose")
        defaults.set("Move every day", forKey: "gativx.guru.nextAction")

        XCTAssertEqual(try store.load(for: "new-account"), GATIVXGuruProfile())
        XCTAssertEqual(store.legacyProfile()?.goal, "Old guest goal")
        XCTAssertEqual(store.legacyProfile()?.purpose, "Old guest purpose")
    }

    func testLegacyGuruAnswersMoveOnlyAfterExplicitImportAndOnlyToChosenAccount() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("Old guest goal", forKey: "gativx.guru.goal")
        defaults.set("My family", forKey: "gativx.guru.purpose")
        defaults.set("Feel confident", forKey: "gativx.guru.emotion")
        defaults.set("Ten-minute walk", forKey: "gativx.guru.nextAction")
        defaults.set(180, forKey: "gativx.journey.durationDays")
        defaults.set(90, forKey: "gativx.journey.activeDurationDays")
        defaults.set(1_800_000_000.0, forKey: "gativx.journey.startedAt")
        defaults.set("Old guest goal", forKey: "gativx.journey.goal")

        let imported = try store.importLegacyProfile(for: "account-A")

        XCTAssertEqual(imported?.goal, "Old guest goal")
        XCTAssertEqual(imported?.purpose, "My family")
        XCTAssertEqual(imported?.journeyDurationDays, 180)
        XCTAssertEqual(try store.load(for: "account-A"), imported)
        XCTAssertEqual(try store.load(for: "account-B"), GATIVXGuruProfile())
        XCTAssertNil(store.legacyProfile(), "Legacy unowned values should be cleared only after the scoped copy is verified.")
    }

    func testExistingAccountProfileIsNeverOverwrittenByLegacyImport() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        let existing = GATIVXGuruProfile(goal: "Account-owned goal", purpose: "Private account purpose")
        try store.save(existing, for: "account-A")
        defaults.set("Unowned legacy goal", forKey: "gativx.guru.goal")

        XCTAssertNil(try store.importLegacyProfile(for: "account-A"))
        XCTAssertEqual(try store.load(for: "account-A"), existing)
        XCTAssertEqual(store.legacyProfile()?.goal, "Unowned legacy goal")
    }

    func testDeviceOnlyGuruProfileDoesNotLeakIntoAnAccount() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        let deviceProfile = GATIVXGuruProfile(goal: "Local test goal", purpose: "Device-only")
        try store.save(deviceProfile, for: nil)

        XCTAssertEqual(try store.load(for: nil), deviceProfile)
        XCTAssertEqual(try store.load(for: "account-A"), GATIVXGuruProfile())
    }
}
