import XCTest
@testable import GATIVX

final class DailyTelemetrySnapshotTests: XCTestCase {
    private func snapshot(
        account: String = "account-a",
        member: String? = "member-1",
        device: String = "device-1",
        source: DailyTelemetrySource = .appleHealthKit,
        time: Date = Date(timeIntervalSince1970: 1_800_000_000)
    ) -> DailyTelemetrySnapshot {
        DailyTelemetrySnapshot(
            accountId: account,
            subAccountOrMemberId: member,
            deviceId: device,
            source: source,
            asOfTimestamp: time,
            connectionState: .connected,
            steps: 123,
            activeEnergyKcal: 45,
            exerciseMinutes: 10,
            walkingRunningDistanceKm: 0.8,
            averageHeartRateBpm: 82,
            restingEnergyKcal: nil
        )
    }

    func testDeduplicationKeyIncludesEveryAttributionDimension() {
        let base = snapshot()
        XCTAssertNotEqual(base.deduplicationKey, snapshot(account: "account-b").deduplicationKey)
        XCTAssertNotEqual(base.deduplicationKey, snapshot(member: "member-2").deduplicationKey)
        XCTAssertNotEqual(base.deduplicationKey, snapshot(device: "device-2").deduplicationKey)
        XCTAssertNotEqual(base.deduplicationKey, snapshot(source: .androidHealthConnect).deduplicationKey)
        XCTAssertNotEqual(base.deduplicationKey, snapshot(time: Date(timeIntervalSince1970: 1_800_000_001)).deduplicationKey)
    }

    func testDeduplicationRemovesOnlyExactIdentityDuplicates() {
        let first = snapshot()
        let second = snapshot(account: "account-b")
        XCTAssertEqual(DailyTelemetrySnapshot.deduplicated([first, first, second]), [first, second])
    }

    func testMissingMetricsRemainUnknownAndAreNotFabricated() {
        let value = snapshot()
        XCTAssertNil(value.restingEnergyKcal)
        XCTAssertTrue(value.hasValidMeasuredValues)
    }

    func testNegativeOrNonFiniteMeasurementsAreRejected() {
        let negative = DailyTelemetrySnapshot(
            accountId: "a", subAccountOrMemberId: nil, deviceId: "d",
            source: .appleHealthKit, asOfTimestamp: Date(), connectionState: .connected,
            steps: -1, activeEnergyKcal: nil, exerciseMinutes: nil,
            walkingRunningDistanceKm: nil, averageHeartRateBpm: nil, restingEnergyKcal: nil
        )
        XCTAssertFalse(negative.hasValidMeasuredValues)
    }

    func testDeviceIdentityIsStableForTheSameInstallation() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let first = DailyTelemetryDeviceIdentity.current(defaults: defaults)
        let second = DailyTelemetryDeviceIdentity.current(defaults: defaults)
        XCTAssertEqual(first, second)
    }
}
