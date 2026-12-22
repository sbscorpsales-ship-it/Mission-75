import XCTest
@testable import GATIVX

final class DailyTelemetrySnapshotTests: XCTestCase {
    private func snapshot(
        account: String = "account-a", member: String? = "member-1",
        device: String = "device-1", source: DailyTelemetrySource = .appleHealthKit,
        time: Date = Date(timeIntervalSince1970: 1_800_000_000),
        steps: Int? = 123
    ) -> DailyTelemetrySnapshot {
        DailyTelemetrySnapshot(accountId: account, subAccountOrMemberId: member,
            deviceId: device, source: source, asOfTimestamp: time,
            connectionState: .connected, steps: steps, activeEnergyKcal: 45,
            exerciseMinutes: 10, walkingRunningDistanceKm: 0.8,
            averageHeartRateBpm: 82, restingEnergyKcal: nil)
    }

    func testDeduplicationKeyUsesAccountMemberDeviceSourceAndDayNotExactTimestamp() {
        let base = snapshot()
        XCTAssertEqual(base.deduplicationKey, snapshot(time: Date(timeIntervalSince1970: 1_800_000_100)).deduplicationKey)
        XCTAssertNotEqual(base.deduplicationKey, snapshot(account: "account-b").deduplicationKey)
        XCTAssertNotEqual(base.deduplicationKey, snapshot(member: "member-2").deduplicationKey)
        XCTAssertNotEqual(base.deduplicationKey, snapshot(device: "device-2").deduplicationKey)
        XCTAssertNotEqual(base.deduplicationKey, snapshot(source: .androidHealthConnect).deduplicationKey)
        XCTAssertNotEqual(base.deduplicationKey, snapshot(time: Date(timeIntervalSince1970: 1_800_086_400)).deduplicationKey)
    }

    func testDeduplicationKeepsNewestSampleWithinSameSourceDay() {
        let older = snapshot(time: Date(timeIntervalSince1970: 1_800_000_000), steps: 100)
        let newer = snapshot(time: Date(timeIntervalSince1970: 1_800_000_100), steps: 200)
        XCTAssertEqual(DailyTelemetrySnapshot.deduplicated([older, newer]).map(\.steps), [200])
    }

    func testHigherPrecedenceSourceWinsForSameAttributionAndDay() {
        let android = snapshot(source: .androidHealthConnect, steps: 200)
        let apple = snapshot(source: .appleHealthKit, steps: 100)
        XCTAssertEqual(DailyTelemetrySnapshot.deduplicated([android, apple]).count, 2,
                       "Refresh provenance retains both providers.")
        let reconciled = DailyTelemetrySnapshot.reconciled([android, apple])
        XCTAssertEqual(reconciled.count, 1)
        XCTAssertEqual(reconciled.first?.source, .appleHealthKit)
        XCTAssertEqual(reconciled.first?.steps, 100)
    }

    func testMissingMetricsRemainUnknownAndInvalidValuesAreRejected() {
        let value = snapshot(steps: nil)
        XCTAssertNil(value.steps)
        XCTAssertNil(value.restingEnergyKcal)
        XCTAssertTrue(value.hasValidMeasuredValues)
        XCTAssertFalse(snapshot(steps: -1).hasValidMeasuredValues)
    }

    func testDeviceIdentityIsStableForTheSameInstallation() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        XCTAssertEqual(DailyTelemetryDeviceIdentity.current(defaults: defaults),
                       DailyTelemetryDeviceIdentity.current(defaults: defaults))
    }
}
