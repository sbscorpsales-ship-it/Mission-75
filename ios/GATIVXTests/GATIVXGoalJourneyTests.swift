import XCTest
@testable import GATIVX

final class GATIVXGoalJourneyTests: XCTestCase {
    func testJourneyCalculatesElapsedDaysRemainingAndProgress() {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        let now = calendar.date(byAdding: .day, value: 7, to: start)!
        let journey = GATIVXGoalJourney(durationDays: 30, startedAt: start, now: now)

        XCTAssertEqual(journey.elapsedDays, 7)
        XCTAssertEqual(journey.daysRemaining, 23)
        XCTAssertEqual(journey.progress, 7.0 / 30.0, accuracy: 0.0001)
        XCTAssertFalse(journey.isComplete)
        XCTAssertTrue(journey.checkpointMessage.contains("Weekly checkpoint"))
    }

    func testJourneyCompletionNeverExceedsOneHundredPercent() {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        let now = calendar.date(byAdding: .day, value: 40, to: start)!
        let journey = GATIVXGoalJourney(durationDays: 30, startedAt: start, now: now)

        XCTAssertEqual(journey.daysRemaining, 0)
        XCTAssertEqual(journey.progress, 1)
        XCTAssertTrue(journey.isComplete)
        XCTAssertTrue(journey.checkpointMessage.contains("Journey complete"))
    }

    func testGuruGuidesMemberThroughGoalPurposeAndEmotionInOrder() {
        XCTAssertEqual(
            GATIVXGuruCoach.suggestedNextAction(
                goal: "", purpose: "", emotion: "", dailySteps: nil, dailyStepGoal: 10_000
            ),
            "Write one clear outcome you want to achieve."
        )
        XCTAssertEqual(
            GATIVXGuruCoach.suggestedNextAction(
                goal: "Walk daily", purpose: "", emotion: "", dailySteps: nil, dailyStepGoal: 10_000
            ),
            "Write one personal reason this goal matters to you."
        )
        XCTAssertEqual(
            GATIVXGuruCoach.suggestedNextAction(
                goal: "Walk daily", purpose: "Be active with family", emotion: "", dailySteps: nil, dailyStepGoal: 10_000
            ),
            "Name how you want to feel when you reach your goal."
        )
    }

    func testGuruSuggestsSmallActionWhenStepReadingIsUnavailable() {
        let action = GATIVXGuruCoach.suggestedNextAction(
            goal: "Walk daily",
            purpose: "Have energy for my family",
            emotion: "Confident",
            dailySteps: nil,
            dailyStepGoal: 10_000
        )

        XCTAssertTrue(action.contains("5-minute walk"))
        XCTAssertTrue(action.contains("measured step reading"))
    }

    func testGuruAdaptsNextActionToRemainingDailySteps() {
        let common = ["goal": "Walk daily", "purpose": "Be active", "emotion": "Confident"]
        let almostThere = GATIVXGuruCoach.suggestedNextAction(
            goal: common["goal"]!, purpose: common["purpose"]!, emotion: common["emotion"]!,
            dailySteps: 9_700, dailyStepGoal: 10_000
        )
        let halfway = GATIVXGuruCoach.suggestedNextAction(
            goal: common["goal"]!, purpose: common["purpose"]!, emotion: common["emotion"]!,
            dailySteps: 8_500, dailyStepGoal: 10_000
        )
        let reached = GATIVXGuruCoach.suggestedNextAction(
            goal: common["goal"]!, purpose: common["purpose"]!, emotion: common["emotion"]!,
            dailySteps: 10_500, dailyStepGoal: 10_000
        )

        XCTAssertTrue(almostThere.contains("remaining 300 steps"))
        XCTAssertTrue(halfway.contains("10-minute walk"))
        XCTAssertTrue(reached.contains("reached today's step target"))
    }

    func testPurposeAnchorUsesOnlyMemberProvidedContext() {
        let anchor = GATIVXGuruCoach.purposeAnchor(
            goal: "Walk every day",
            purpose: "Keep up with my family",
            emotion: "Energetic"
        )

        XCTAssertTrue(anchor.contains("Walk every day"))
        XCTAssertTrue(anchor.contains("Keep up with my family"))
        XCTAssertTrue(anchor.contains("Energetic"))
    }
    func testGuruConnectsGoalPurposeAndEmotionToPracticalNextAction() {
        let action = GATIVXGuruCoach.suggestedNextAction(
            goal: "Walk daily",
            purpose: "Be active with my family",
            emotion: "Confident and energetic",
            dailySteps: 8_000,
            dailyStepGoal: 10_000
        )

        XCTAssertTrue(action.contains("Walk daily"))
        XCTAssertTrue(action.contains("Be active with my family"))
        XCTAssertTrue(action.contains("Confident and energetic"))
        XCTAssertTrue(action.contains("moves you toward feeling Confident and energetic"))
        XCTAssertTrue(action.contains("10-minute walk"))
    }

    func testGuruBuildsPurposeAwareNutritionHydrationMovementAndRecoveryPlan() {
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: "Lose fat and build muscle",
            dietPreference: "Vegetarian",
            fitnessLevel: "Beginner",
            weightKilograms: 80,
            targetWeightKilograms: 75
        )
        XCTAssertTrue(plan.nutrition.contains("paneer"))
        XCTAssertTrue(plan.protein.contains("90–120 g/day"))
        XCTAssertTrue(plan.protein.contains("kidney disease"))
        XCTAssertTrue(plan.hydration.contains("2500 ml/day"))
        XCTAssertTrue(plan.movement.contains("2 non-consecutive strength days"))
        XCTAssertTrue(plan.recovery.contains("7–9 hours"))
        XCTAssertEqual(plan.recommendedResource.id, "gativx-guided-strength")
    }

    func testGuruSelectsTaiChiForRecoveryAndDirectInstructorLinks() {
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: "Improve mobility and recovery",
            dietPreference: "Not set",
            fitnessLevel: "Beginner",
            weightKilograms: nil,
            targetWeightKilograms: nil
        )
        XCTAssertEqual(plan.recommendedResource.id, "gativx-guided-tai-chi")
        XCTAssertEqual(plan.recommendedResource.url, "https://www.youtube.com/@drpaullamtaichiproductions")
        XCTAssertFalse(GATIVXGuruGuidance.resources.contains { $0.url.contains("results?search_query=") })
        XCTAssertTrue(GATIVXGuruGuidance.resources.contains { $0.url == "https://www.youtube.com/watch?v=v7AYKMP6rOE" })
    }

    func testGuruShowsAnkleResourcesOnlyWhenMemberReportsAnkleConcern() {
        let lowerBackResources = GATIVXGuruGuidance.resources(for: "Lower back discomfort")
        XCTAssertEqual(lowerBackResources.count, 4)
        XCTAssertFalse(lowerBackResources.contains { $0.id.contains("ankle") })

        let ankleResources = GATIVXGuruGuidance.resources(for: "My ankle hurts")
        XCTAssertTrue(ankleResources.contains { $0.id == "gativx-ankle-pain-assessment" })
        XCTAssertTrue(ankleResources.contains { $0.id == "gativx-ankle-red-flag-care" })
    }

    func testGuruRoutesConfirmedAnkleSprainToSpecificRehabilitationVideo() {
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: "Recover and return to walking",
            currentConcern: "Clinician confirmed ankle sprain; fracture ruled out",
            dietPreference: "Not set",
            fitnessLevel: "Returning",
            weightKilograms: nil,
            targetWeightKilograms: nil
        )
        XCTAssertEqual(plan.recommendedResource.id, "gativx-ankle-sprain-rehab")
        XCTAssertEqual(plan.recommendedResource.url, "https://www.youtube.com/watch?v=377TGNXS4sI")
        XCTAssertTrue(plan.movement.contains("ankle-sprain rehabilitation"))
        XCTAssertTrue(plan.safetyNote?.contains("fracture has been ruled out") == true)
    }

    func testGuruDoesNotGuessExerciseVideoForUnspecifiedAnklePain() {
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: "Get better",
            currentConcern: "My ankle hurts",
            dietPreference: "Not set",
            fitnessLevel: "Beginner",
            weightKilograms: nil,
            targetWeightKilograms: nil
        )
        XCTAssertEqual(plan.recommendedResource.id, "gativx-ankle-pain-assessment")
        XCTAssertEqual(plan.recommendedResource.url, "https://www.nhs.uk/symptoms/foot-pain/ankle-pain/")
        XCTAssertTrue(plan.movement.contains("First clarify"))
        XCTAssertNotEqual(plan.recommendedResource.id, "gativx-ankle-sprain-rehab")
    }

    func testGuruDoesNotTreatSelfReportedAnkleSprainAsConfirmedDiagnosis() {
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: "Recover from ankle injury",
            currentConcern: "I think I have an ankle sprain",
            dietPreference: "Not set",
            fitnessLevel: "Beginner",
            weightKilograms: nil,
            targetWeightKilograms: nil
        )
        XCTAssertEqual(plan.recommendedResource.id, "gativx-ankle-pain-assessment")
        XCTAssertTrue(plan.safetyNote?.contains("not enough to safely choose a rehab video") == true)
    }

    func testGuruBlocksAnkleExerciseWhenWarningSignsAreReported() {
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: "Return to running",
            currentConcern: "Ankle pain, severe swelling and cannot bear weight",
            dietPreference: "Not set",
            fitnessLevel: "Regular",
            weightKilograms: nil,
            targetWeightKilograms: nil
        )
        XCTAssertEqual(plan.recommendedResource.id, "gativx-ankle-red-flag-care")
        XCTAssertTrue(plan.safetyNote?.contains("urgent medical help") == true)
        XCTAssertTrue(plan.movement.contains("Do not start"))
    }

    func testGuruDoesNotInventProteinTargetWithoutMeasuredWeight() {
        let plan = GATIVXGuruGuidance.dailyPlan(
            goal: "Build muscle",
            dietPreference: "Vegan",
            fitnessLevel: "Beginner",
            weightKilograms: nil,
            targetWeightKilograms: nil
        )
        XCTAssertTrue(plan.protein.contains("Add a current weight"))
        XCTAssertTrue(plan.nutrition.contains("tofu"))
    }

    func testAllSupportedJourneyDurationsCalculateProgressAndCompletion() {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))

        for duration in [30, 90, 180, 365] {
            let elapsed = duration / 2
            let halfwayDate = calendar.date(byAdding: .day, value: elapsed, to: start)!
            let halfway = GATIVXGoalJourney(
                durationDays: duration,
                startedAt: start,
                now: halfwayDate
            )

            XCTAssertEqual(halfway.elapsedDays, elapsed, "\(duration)-day journey elapsed days")
            XCTAssertEqual(halfway.daysRemaining, duration - elapsed, "\(duration)-day journey remaining days")
            XCTAssertEqual(
                halfway.progress,
                Double(elapsed) / Double(duration),
                accuracy: 0.0001,
                "\(duration)-day journey progress"
            )
            XCTAssertFalse(halfway.isComplete, "\(duration)-day journey should still be active")

            let completionDate = calendar.date(byAdding: .day, value: duration, to: start)!
            let completed = GATIVXGoalJourney(
                durationDays: duration,
                startedAt: start,
                now: completionDate
            )
            XCTAssertEqual(completed.daysRemaining, 0, "\(duration)-day journey remaining at completion")
            XCTAssertEqual(completed.progress, 1, "\(duration)-day journey progress at completion")
            XCTAssertTrue(completed.isComplete, "\(duration)-day journey completion")
        }
    }


    func testGuruPurposeAnchorKeepsMemberFieldsInNaturalSeparateStatements() {
        let anchor = GATIVXGuruCoach.purposeAnchor(
            goal: "To Achieve Fitness",
            purpose: "Fitter the Better",
            emotion: "More Confident"
        )

        XCTAssertTrue(anchor.contains("Your goal: To Achieve Fitness."))
        XCTAssertTrue(anchor.contains("Your reason: Fitter the Better."))
        XCTAssertTrue(anchor.contains("Your desired feeling: More Confident."))
        XCTAssertFalse(anchor.contains("working toward To Achieve Fitness"))
        XCTAssertFalse(anchor.contains("Keep More Confident in view"))
    }

    func testGuruNextActionAvoidsBrokenGoalPurposeConcatenation() {
        let action = GATIVXGuruCoach.suggestedNextAction(
            goal: "To Achieve Fitness",
            purpose: "Fitter the Better",
            emotion: "More Confident",
            dailySteps: nil,
            dailyStepGoal: 10_000
        )

        XCTAssertTrue(action.contains("Your goal is To Achieve Fitness."))
        XCTAssertTrue(action.contains("Your reason is Fitter the Better."))
        XCTAssertTrue(action.contains("Keep More Confident in mind."))
        XCTAssertFalse(action.contains("It supports To Achieve Fitness"))
    }

}
