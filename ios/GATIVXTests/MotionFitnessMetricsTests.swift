import XCTest
@testable import GATIVX

final class MotionFitnessMetricsTests: XCTestCase {
    func testMeasuredActiveCaloriesTakePrecedenceOverMovementEstimate() {
        XCTAssertEqual(MotionFitnessMetrics.preferredActiveCalories(measuredKcal: 420, estimatedKcal: 263), 420)
        XCTAssertEqual(MotionFitnessMetrics.preferredActiveCalories(measuredKcal: 0, estimatedKcal: 263), 0)
    }

    func testMovementEstimateIsFallbackWhenMeasuredEnergyIsUnavailable() {
        XCTAssertEqual(MotionFitnessMetrics.preferredActiveCalories(measuredKcal: nil, estimatedKcal: 263), 263)
        XCTAssertNil(MotionFitnessMetrics.preferredActiveCalories(measuredKcal: nil, estimatedKcal: nil))
        XCTAssertEqual(
            MotionFitnessMetrics.activeCaloriesSourceDescription(isMeasured: true),
            "Measured Apple Health active energy; otherwise unavailable readings are shown as an estimate."
        )
        XCTAssertTrue(MotionFitnessMetrics.activeCaloriesSourceDescription(isMeasured: false).contains("not a direct sensor measurement"))
    }

    func testActiveCaloriesRequireMeasuredDistanceAndRealMemberWeight() {
        XCTAssertEqual(MotionFitnessMetrics.estimatedActiveCalories(distanceMeters: 5_000, bodyWeightKg: 70), 263)
        XCTAssertNil(MotionFitnessMetrics.estimatedActiveCalories(distanceMeters: 5_000, bodyWeightKg: nil))
        XCTAssertNil(MotionFitnessMetrics.estimatedActiveCalories(distanceMeters: nil, bodyWeightKg: 70))
    }

    func testActiveCaloriesRejectInvalidSensorOrProfileValues() {
        XCTAssertNil(MotionFitnessMetrics.estimatedActiveCalories(distanceMeters: .nan, bodyWeightKg: 70))
        XCTAssertNil(MotionFitnessMetrics.estimatedActiveCalories(distanceMeters: -1, bodyWeightKg: 70))
        XCTAssertNil(MotionFitnessMetrics.estimatedActiveCalories(distanceMeters: 1_000, bodyWeightKg: 0))
    }

    func testCadenceThresholdRecognizesWalkingAndRejectsIdleOrInvalidValues() {
        XCTAssertTrue(MotionFitnessMetrics.isExerciseCadence(0.5))
        XCTAssertTrue(MotionFitnessMetrics.isExerciseCadence(1.2))
        XCTAssertFalse(MotionFitnessMetrics.isExerciseCadence(0.49))
        XCTAssertFalse(MotionFitnessMetrics.isExerciseCadence(nil))
        XCTAssertFalse(MotionFitnessMetrics.isExerciseCadence(.infinity))
    }

    func testBMIRequiresPlausibleHeightAndWeight() {
        XCTAssertEqual(MotionFitnessMetrics.bmi(heightCentimetres: 175, weightKilograms: 70)!, 22.857, accuracy: 0.01)
        XCTAssertNil(MotionFitnessMetrics.bmi(heightCentimetres: nil, weightKilograms: 70))
        XCTAssertNil(MotionFitnessMetrics.bmi(heightCentimetres: 0, weightKilograms: 70))
    }

    func testActiveMinuteStoreCountsUniqueCadenceMinutesPerLocalDay() {
        let suite = "MotionActiveMinuteStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "test")
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(store.record(cadenceStepsPerSecond: 0.7, at: start), 1)
        XCTAssertEqual(store.record(cadenceStepsPerSecond: 0.8, at: start.addingTimeInterval(20)), 1)
        XCTAssertEqual(store.record(cadenceStepsPerSecond: 0.0, at: start.addingTimeInterval(40)), 1)
        XCTAssertEqual(store.record(cadenceStepsPerSecond: 0.6, at: start.addingTimeInterval(70)), 2)
        XCTAssertEqual(store.count(for: start), 2)
    }

    func testDailyMotionDataIsIsolatedByAccount() {
        let suite = "MotionAccountIsolationTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let accountA = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "scoped-motion", accountScope: "account-A")
        let accountB = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "scoped-motion", accountScope: "account-B")
        let today = Date(timeIntervalSince1970: 1_800_000_000)

        accountA.saveDailySteps(4_321, at: today)
        XCTAssertEqual(accountA.record(cadenceStepsPerSecond: 0.8, at: today), 1)

        XCTAssertEqual(accountA.dailySteps(at: today), 4_321)
        XCTAssertEqual(accountA.count(for: today), 1)
        XCTAssertNil(accountB.dailySteps(at: today))
        XCTAssertEqual(accountB.count(for: today), 0)
        XCTAssertEqual(accountB.weeklyStepTotal(endingAt: today), 0)
    }

    func testLegacyMotionDataMigratesOnlyToGuestAndPreservesOriginalValues() {
        let suite = "MotionGuestMigrationTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacy = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "legacy-motion")
        let guest = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "legacy-motion", accountScope: "guest")
        let accountA = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "legacy-motion", accountScope: "account-A")
        let today = Date(timeIntervalSince1970: 1_800_000_000)

        legacy.saveDailySteps(3_210, at: today)
        XCTAssertEqual(legacy.record(cadenceStepsPerSecond: 0.7, at: today), 1)

        XCTAssertTrue(guest.migrateLegacyDataToGuestIfNeeded())
        XCTAssertEqual(guest.dailySteps(at: today), 3_210)
        XCTAssertEqual(guest.count(for: today), 1)
        XCTAssertFalse(accountA.migrateLegacyDataToGuestIfNeeded())
        XCTAssertNil(accountA.dailySteps(at: today))
        XCTAssertEqual(accountA.count(for: today), 0)

        // Migration is copy-only: the unscoped source remains recoverable.
        XCTAssertEqual(legacy.dailySteps(at: today), 3_210)
        XCTAssertEqual(legacy.count(for: today), 1)
        XCTAssertTrue(guest.migrateLegacyDataToGuestIfNeeded())
        XCTAssertEqual(guest.dailySteps(at: today), 3_210)
    }

    func testLegacyMotionMigrationDoesNotOverwriteExistingGuestValues() {
        let suite = "MotionGuestMigrationConflictTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacy = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "legacy-motion-conflict")
        let guest = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "legacy-motion-conflict", accountScope: "guest")
        let today = Date(timeIntervalSince1970: 1_800_000_000)

        legacy.saveDailySteps(1_000, at: today)
        guest.saveDailySteps(2_000, at: today)

        XCTAssertTrue(guest.migrateLegacyDataToGuestIfNeeded())
        XCTAssertEqual(guest.dailySteps(at: today), 2_000)
        XCTAssertEqual(legacy.dailySteps(at: today), 1_000)
    }

    func testMissingDailyStepRecordRemainsUnavailableInsteadOfFabricatingZero() {
        let suite = "MotionMissingDailyStepTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "missing")
        let day = Date(timeIntervalSince1970: 1_800_000_000)

        XCTAssertNil(store.dailySteps(at: day))
        XCTAssertEqual(store.weeklyStepTotal(endingAt: day), 0)
        store.saveDailySteps(0, at: day)
        XCTAssertEqual(store.dailySteps(at: day), 0)
    }

    func testDailyStepArchiveCalculatesSevenDayTotalAndConsecutiveGoalStreak() {
        let suite = "MotionDailyStepArchiveTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MotionActiveMinuteStore(defaults: defaults, keyPrefix: "weekly")
        var calendar = Calendar.current
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        for offset in 0..<7 {
            let day = calendar.date(byAdding: .day, value: -offset, to: today)!
            store.saveDailySteps(10_000 + offset, at: day)
        }
        XCTAssertEqual(store.weeklyStepTotal(endingAt: today), 70_021)
        XCTAssertEqual(store.stepGoalStreak(goal: 10_000, endingAt: today), 7)
        store.saveDailySteps(2_000, at: today)
        XCTAssertEqual(store.stepGoalStreak(goal: 10_000, endingAt: today), 6)
    }

    func testDailyWaterIntakeStartsUnloggedAndAccumulatesByLocalDay() {
        let suite = "DailyWaterIntakeTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = DailyWaterIntakeStore(defaults: defaults, keyPrefix: "test-water", accountScope: "member-A")
        let today = Date(timeIntervalSince1970: 1_800_000_000)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!

        XCTAssertNil(store.intakeMillilitres(on: today), "No log must remain distinct from measured zero.")
        XCTAssertEqual(store.adjust(by: 250, on: today), 250)
        XCTAssertEqual(store.adjust(by: 500, on: today), 750)
        XCTAssertEqual(store.intakeMillilitres(on: today), 750)
        XCTAssertNil(store.intakeMillilitres(on: tomorrow), "A new local day must start without yesterday's intake.")
    }

    func testCloudWaterRestoreOnlyFillsMissingMemberDayAndPreservesLocalEdits() {
        let suite = "DailyWaterRestoreTests.\\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let memberA = DailyWaterIntakeStore(defaults: defaults, keyPrefix: "restore-water", accountScope: "account-A")
        let memberB = DailyWaterIntakeStore(defaults: defaults, keyPrefix: "restore-water", accountScope: "account-B")
        let today = Date(timeIntervalSince1970: 1_800_000_000)

        XCTAssertTrue(memberA.restoreIntakeMillilitres(1_000, on: today))
        XCTAssertEqual(memberA.intakeMillilitres(on: today), 1_000)
        XCTAssertFalse(memberA.restoreIntakeMillilitres(1_500, on: today), "A delayed cloud response must not replace an existing local value.")
        XCTAssertNil(memberB.intakeMillilitres(on: today), "Cloud restoration must remain account scoped.")
        XCTAssertFalse(memberB.restoreIntakeMillilitres(-1, on: today))
        XCTAssertFalse(memberB.restoreIntakeMillilitres(20_001, on: today))
        XCTAssertTrue(memberB.restoreIntakeMillilitres(0, on: today), "A real cloud zero remains distinct from no row.")
        XCTAssertEqual(memberB.intakeMillilitres(on: today), 0)
    }

    func testDailyWaterIntakeAllowsCorrectionsWithoutGoingNegative() {
        let suite = "DailyWaterCorrectionTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = DailyWaterIntakeStore(defaults: defaults, keyPrefix: "test-water")
        let today = Date(timeIntervalSince1970: 1_800_000_000)

        XCTAssertNil(store.adjust(by: -250, on: today))
        XCTAssertEqual(store.adjust(by: 500, on: today), 500)
        XCTAssertEqual(store.adjust(by: -250, on: today), 250)
        XCTAssertNil(store.adjust(by: -500, on: today))
        XCTAssertEqual(store.intakeMillilitres(on: today), 250)
    }

    func testDailyWaterIntakeRejectsInvalidPortionsAndUnreasonableTotals() {
        let suite = "DailyWaterLimitsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = DailyWaterIntakeStore(defaults: defaults, keyPrefix: "test-water")
        let today = Date(timeIntervalSince1970: 1_800_000_000)

        XCTAssertNil(store.adjust(by: 0, on: today))
        XCTAssertNil(store.adjust(by: 125, on: today))
        XCTAssertNil(store.adjust(by: 1_050, on: today))
        for _ in 0..<20 {
            let updated = store.adjust(by: 1_000, on: today)
            XCTAssertEqual(updated, store.intakeMillilitres(on: today))
        }
        XCTAssertEqual(store.intakeMillilitres(on: today), 20_000)
        XCTAssertNil(store.adjust(by: 250, on: today), "The safety ceiling must not be exceeded.")
    }

    func testDailyWaterIntakeAndTargetAreIsolatedByMember() {
        let suite = "DailyWaterAccountIsolationTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let memberA = DailyWaterIntakeStore(defaults: defaults, keyPrefix: "test-water", accountScope: "account-A")
        let memberB = DailyWaterIntakeStore(defaults: defaults, keyPrefix: "test-water", accountScope: "account-B")
        let today = Date(timeIntervalSince1970: 1_800_000_000)

        XCTAssertEqual(memberA.adjust(by: 500, on: today), 500)
        XCTAssertEqual(memberA.intakeMillilitres(on: today), 500)
        XCTAssertNil(memberB.intakeMillilitres(on: today))
        XCTAssertEqual(memberA.dailyGoalMillilitres(), 2_000)
        XCTAssertTrue(memberA.saveDailyGoalMillilitres(2_500))
        XCTAssertEqual(memberA.dailyGoalMillilitres(), 2_500)
        XCTAssertEqual(memberB.dailyGoalMillilitres(), 2_000)
        XCTAssertFalse(memberA.saveDailyGoalMillilitres(2_625))
    }

}
