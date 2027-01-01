import XCTest
@testable import GATIVX

final class GATIVXGuruVoiceAndIsolationTests: XCTestCase {
    func testGuruGreetingsAreRoutedSeparatelyFromMetricLookupsInAllLanguages() {
        let profile = GATIVXGuruProfile(goal: "Walk daily", purpose: "Health", emotion: "Confident", dietPreference: "Vegetarian", fitnessLevel: "Beginner")
        let plan = GATIVXGuruGuidance.dailyPlan(goal: profile.goal, dietPreference: profile.dietPreference, fitnessLevel: profile.fitnessLevel, weightKilograms: nil, targetWeightKilograms: nil)
        let context = GATIVXGuruConversationContext(memberName: "Asha", profile: profile, dailyPlan: plan, dailySteps: nil, dailyStepGoal: 8_000, waterIntakeMillilitres: nil, waterGoalMillilitres: 2_000, missionCodename: "Mission 75", measuredWeightKg: nil, missionWeightProgressPercent: 0)
        for language in GATIVXGuruLanguage.supportedCases {
            let reply = GATIVXGuruVoiceResponder.reply(to: "Hi Guru", language: language, context: context)
            XCTAssertFalse(reply.contains("steps today"), "Greeting must not fall through to metric response.")
            XCTAssertFalse(reply.contains("2,000 ml"), "Greeting must not fall through to hydration.")
        }
        XCTAssertEqual(GATIVXGuruVoiceResponder.reply(to: "He Guru", language: .english, context: context), "Hello! I'm Guru Gati. What would you like to work on today?")
    }

    func testEnglishAndMarathiGuruRespondWithRealContextAndHonestUnmeasuredState() {
        let profile = GATIVXGuruProfile(
            goal: "Walk 30 minutes daily",
            purpose: "Stay energetic for my family",
            emotion: "Calm and strong",
            dietPreference: "Vegetarian",
            fitnessLevel: "Beginner"
        )
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: profile.goal,
            dietPreference: profile.dietPreference,
            fitnessLevel: profile.fitnessLevel,
            weightKilograms: 72,
            targetWeightKilograms: 68
        )
        let context = GATIVXGuruConversationContext(
            memberName: "Asha",
            profile: profile,
            dailyPlan: plan,
            dailySteps: 4_200,
            dailyStepGoal: 8_000,
            waterIntakeMillilitres: 1_250,
            waterGoalMillilitres: 2_500,
            missionCodename: "Mission 75",
            measuredWeightKg: 72,
            missionWeightProgressPercent: 0
        )

        for language in GATIVXGuruLanguage.supportedCases {
            let stepReply = GATIVXGuruVoiceResponder.reply(
                to: "steps",
                language: language,
                context: context
            )
            XCTAssertFalse(stepReply.isEmpty)
            XCTAssertTrue(stepReply.contains("4,200") || stepReply.contains("4200"),
                          "Step reply in \(language.nativeLabel) should reference real measured steps.")

            let waterReply = GATIVXGuruVoiceResponder.reply(
                to: "water ml",
                language: language,
                context: context
            )
            XCTAssertTrue(waterReply.contains("1250 ml") && waterReply.contains("2500 ml"),
                          "Hydration reply in \(language.nativeLabel) should use real ml values.")
        }

        let unmeasuredContext = GATIVXGuruConversationContext(
            memberName: "Asha",
            profile: profile,
            dailyPlan: plan,
            dailySteps: nil,
            dailyStepGoal: 8_000,
            waterIntakeMillilitres: nil,
            waterGoalMillilitres: 2_000,
            missionCodename: "Mission 75",
            measuredWeightKg: nil,
            missionWeightProgressPercent: 0
        )
        for language in GATIVXGuruLanguage.supportedCases {
            let missingStepsReply = GATIVXGuruVoiceResponder.reply(
                to: "steps",
                language: language,
                context: unmeasuredContext
            )
            XCTAssertFalse(missingStepsReply.contains("4,200"))
            XCTAssertFalse(missingStepsReply.contains("4200"))
        }
    }

    func testRepeatedGuruPromptReceivesNonRepeatingReplyInAllLanguages() {
        let profile = GATIVXGuruProfile(
            goal: "Walk 30 minutes daily", purpose: "Stay energetic for my family",
            emotion: "Calm and strong", dietPreference: "Vegetarian", fitnessLevel: "Beginner"
        )
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: profile.goal, dietPreference: profile.dietPreference,
            fitnessLevel: profile.fitnessLevel, weightKilograms: 84, targetWeightKilograms: 75
        )
        let context = GATIVXGuruConversationContext(
            memberName: "Ranjeet", profile: profile, dailyPlan: plan,
            dailySteps: 3_800, dailyStepGoal: 8_000,
            waterIntakeMillilitres: 1_000, waterGoalMillilitres: 2_000,
            missionCodename: "Mission 75", measuredWeightKg: 84, missionWeightProgressPercent: 20
        )
        for language in GATIVXGuruLanguage.supportedCases {
            let first = GATIVXGuruVoiceResponder.reply(to: "What should I do next?", language: language, context: context)
            let second = GATIVXGuruVoiceResponder.reply(
                to: "What should I do next?", language: language, context: context,
                previousReplies: [first]
            )
            XCTAssertFalse(first.isEmpty)
            XCTAssertFalse(second.isEmpty)
            XCTAssertNotEqual(first, second, "Guru must not repeat an identical reply in \(language.nativeLabel).")
        }
    }

    @MainActor
    func testHouseholdMembersKeepIsolatedEnglishAndMarathiGuruConversations() throws {
        let suiteName = "GATIVXGuruVoiceIsolationTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = GATIVXGuruConversationStore(userDefaults: defaults)
        let memberA = "household-member-a"
        let memberB = "household-member-b"

        store.saveLanguage(.english, for: memberA)
        store.saveLanguage(.marathi, for: memberB)

        let messageA = GATIVXGuruConversationMessage(role: .member, text: "My steps", language: .english)
        let messageB = GATIVXGuruConversationMessage(role: .member, text: "माझी पावले", language: .marathi)
        try store.saveMessages([messageA], for: memberA)
        try store.saveMessages([messageB], for: memberB)

        XCTAssertEqual(store.loadLanguage(for: memberA), .english)
        XCTAssertEqual(store.loadLanguage(for: memberB), .marathi)
        XCTAssertEqual(store.loadLanguage(for: nil), .marathi)

        XCTAssertEqual(store.loadMessages(for: memberA).map(\.text), ["My steps"])
        XCTAssertEqual(store.loadMessages(for: memberB).map(\.text), ["माझी पावले"])
        XCTAssertTrue(store.loadMessages(for: nil).isEmpty)
    }
    @MainActor
    func testAllFourGuruLanguagesRemainSelectableAndPersisted() throws {
        let suiteName = "GATIVXGuruLegacyLanguageTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = GATIVXGuruConversationStore(userDefaults: defaults)
        store.saveLanguage(.hindi, for: "legacy-member")
        let coordinator = GATIVXGuruVoiceCoordinator(store: store)
        coordinator.bindAccountScope("legacy-member")
        XCTAssertEqual(coordinator.selectedLanguage, .hindi)
        XCTAssertEqual(GATIVXGuruLanguage.supportedCases, [.english, .hindi, .marathi, .kannada])
    }


    func testGuruUsesMeasuredActiveCaloriesAndExerciseMinutesInEnglishAndMarathi() {
        let profile = GATIVXGuruProfile(
            goal: "Build daily fitness", purpose: "Stay energetic",
            emotion: "Confident", dietPreference: "Vegetarian", fitnessLevel: "Beginner"
        )
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: profile.goal, dietPreference: profile.dietPreference,
            fitnessLevel: profile.fitnessLevel, weightKilograms: nil, targetWeightKilograms: nil
        )
        let context = GATIVXGuruConversationContext(
            memberName: "Asha", profile: profile, dailyPlan: plan,
            dailySteps: 4_200, dailyStepGoal: 8_000,
            waterIntakeMillilitres: 1_000, waterGoalMillilitres: 2_000,
            missionCodename: "Mission 75", measuredWeightKg: nil,
            missionWeightProgressPercent: 0, activeCaloriesKcal: 425, exerciseMinutes: 23
        )
        let englishCalories = GATIVXGuruVoiceResponder.reply(to: "active calories", language: .english, context: context)
        let marathiCalories = GATIVXGuruVoiceResponder.reply(to: "कॅलरी", language: .marathi, context: context)
        let englishExercise = GATIVXGuruVoiceResponder.reply(to: "exercise minutes", language: .english, context: context)
        let marathiExercise = GATIVXGuruVoiceResponder.reply(to: "व्यायाम वेळ", language: .marathi, context: context)
        XCTAssertTrue(englishCalories.contains("425"))
        XCTAssertTrue(marathiCalories.contains("425"))
        XCTAssertTrue(englishExercise.contains("23"))
        XCTAssertTrue(marathiExercise.contains("23"))
    }


}
