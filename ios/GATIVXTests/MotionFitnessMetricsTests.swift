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
}
