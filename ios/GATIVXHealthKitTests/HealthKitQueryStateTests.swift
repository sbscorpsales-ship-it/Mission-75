import XCTest
import HealthKit
@testable import GATIVX

final class HealthKitQueryStateTests: XCTestCase {
    func testSuccessfulEmptyQueryIsNotAnError() {
        let outcome: HealthKitQueryOutcome<[Int]> = .empty
        let state = HealthKitMetricQueryState.makeState(for: outcome)

        XCTAssertEqual(state.state, "empty")
        XCTAssertEqual(state.sampleCount, 0)
        XCTAssertNil(state.errorDomain)
        XCTAssertNil(state.errorCode)
        XCTAssertNil(state.message)
    }

    func testFailedQueryPreservesErrorMetadataAndIsNotEmpty() {
        let expected = NSError(domain: "HKErrorDomain", code: 5,
                               userInfo: [NSLocalizedDescriptionKey: "Health data unavailable"])
        let outcome: HealthKitQueryOutcome<[Int]> = .error(expected)
        let state = HealthKitMetricQueryState.state(for: outcome)

        XCTAssertEqual(state.state, "error")
        XCTAssertNotEqual(state.state, "empty")
        XCTAssertEqual(state.sampleCount, 0)
        XCTAssertEqual(state.errorDomain, "HKErrorDomain")
        XCTAssertEqual(state.errorCode, 5)
        XCTAssertEqual(state.message, "Health data unavailable")
    }

    @MainActor
    func testObserverFailureMapsToAffectedMetricAndPreservesError() {
        let error = NSError(domain: "HKObserverErrorDomain", code: 11,
                            userInfo: [NSLocalizedDescriptionKey: "Observer delivery failed"])
        let metric = HealthKitManager.observerMetricKey(for: HKQuantityTypeIdentifier.heartRate.rawValue)
        XCTAssertEqual(metric, "heart_rate")

        let state = HealthKitManager.observerFailureState(metricKey: metric!, error: error)
        XCTAssertEqual(state.state, "error")
        XCTAssertEqual(state.errorDomain, "HKObserverErrorDomain")
        XCTAssertEqual(state.errorCode, 11)
        XCTAssertEqual(state.message, "Observer delivery failed")
    }

    @MainActor
    func testObserverMapsStepsAndActiveEnergyIndependently() {
        XCTAssertEqual(HealthKitManager.observerMetricKey(for: HKQuantityTypeIdentifier.stepCount.rawValue), "steps")
        XCTAssertEqual(HealthKitManager.observerMetricKey(for: HKQuantityTypeIdentifier.activeEnergyBurned.rawValue), "active_energy")
    }
}
