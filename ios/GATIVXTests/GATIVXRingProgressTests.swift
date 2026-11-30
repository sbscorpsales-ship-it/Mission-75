import XCTest
@testable import GATIVX

final class GATIVXRingProgressTests: XCTestCase {
    func testMissingMeasurementDoesNotInventProgress() {
        XCTAssertEqual(GATIVXRingProgress.fraction(value: nil, goal: 10_000), 0)
    }

    func testMeasuredProgressIsProportional() {
        XCTAssertEqual(GATIVXRingProgress.fraction(value: 250, goal: 500), 0.5, accuracy: 0.0001)
    }

    func testProgressCapsAtOneHundredPercent() {
        XCTAssertEqual(GATIVXRingProgress.fraction(value: 500, goal: 500), 1)
        XCTAssertEqual(GATIVXRingProgress.fraction(value: 750, goal: 500), 1)
    }

    func testNegativeMeasurementsAndInvalidGoalsCannotProduceNegativeProgress() {
        XCTAssertEqual(GATIVXRingProgress.fraction(value: -10, goal: 500), 0)
        XCTAssertEqual(GATIVXRingProgress.fraction(value: 100, goal: 0), 0)
        XCTAssertEqual(GATIVXRingProgress.fraction(value: 100, goal: -1), 0)
    }
}
