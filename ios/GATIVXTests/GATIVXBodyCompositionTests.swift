import XCTest
@testable import GATIVX

final class GATIVXBodyCompositionTests: XCTestCase {
    func testMaleUsNavyEstimateAndBodyMassSplit() {
        let value = GATIVXBodyCompositionMetrics.calculate(
            heightCm: 180, weightKg: 80, waistCm: 90, neckCm: 40, hipCm: nil, sex: "male"
        )
        XCTAssertEqual(value.bmi ?? 0, 24.691358, accuracy: 0.00001)
        XCTAssertEqual(value.bodyFatPercent ?? 0, 18.462079, accuracy: 0.00001)
        XCTAssertEqual((value.fatMassKg ?? 0) + (value.leanMassKg ?? 0), 80, accuracy: 0.000001)
        XCTAssertEqual(value.method, "US Navy circumference estimate")
    }

    func testFemaleFormulaAndRatios() {
        let value = GATIVXBodyCompositionMetrics.calculate(
            heightCm: 165, weightKg: 65, waistCm: 75, neckCm: 32, hipCm: 100, sex: "female"
        )
        XCTAssertEqual(value.bodyFatPercent ?? 0, 30.236806, accuracy: 0.00001)
        XCTAssertEqual(value.waistToHeightRatio ?? 0, 75.0 / 165, accuracy: 0.000001)
        XCTAssertEqual(value.waistToHipRatio ?? 0, 0.75, accuracy: 0.000001)
    }

    func testMissingSexOrFemaleHipDoesNotInventBodyFat() {
        XCTAssertNil(GATIVXBodyCompositionMetrics.calculate(
            heightCm: 180, weightKg: 80, waistCm: 90, neckCm: 40, hipCm: nil, sex: nil
        ).bodyFatPercent)
        XCTAssertNil(GATIVXBodyCompositionMetrics.calculate(
            heightCm: 165, weightKg: 65, waistCm: 75, neckCm: 32, hipCm: nil, sex: "female"
        ).bodyFatPercent)
    }

    func testImplausibleInputsAreRejected() {
        let value = GATIVXBodyCompositionMetrics.calculate(
            heightCm: .nan, weightKg: 0, waistCm: 20, neckCm: 30, hipCm: 10, sex: "male"
        )
        XCTAssertNil(value.bmi)
        XCTAssertNil(value.bodyFatPercent)
        XCTAssertNil(value.waistToHeightRatio)
        XCTAssertNil(value.waistToHipRatio)
    }
}
