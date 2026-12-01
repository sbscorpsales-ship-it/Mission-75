import XCTest
@testable import GATIVX

final class MotionFitnessMetricsTests: XCTestCase {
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
}
