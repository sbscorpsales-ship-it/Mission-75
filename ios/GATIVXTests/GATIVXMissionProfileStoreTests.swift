import XCTest
@testable import GATIVX
final class GATIVXMissionProfileStoreTests: XCTestCase {
    private func makeStore() -> (GATIVXMissionProfileStore, UserDefaults, String) {
        let suite = "GATIVXMissionProfileStoreTests.\\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (GATIVXMissionProfileStore(userDefaults: defaults), defaults, suite)
    }
    func testAllFiveMissionCodenamesAreAvailable() {
        XCTAssertEqual(GATIVXMissionProfile.codenames, ["CHASE 75", "IRON CORE", "BUILD THE FRAME", "FORGE ARMOR", "SECOND WIND"])
    }
    func testUnloggedAndInvalidWeightAlwaysRemainAtZeroPercent() {
        XCTAssertEqual(GATIVXMissionProfile().weightProgressPercent, 0)
        XCTAssertEqual(GATIVXMissionProfile().weightEmptyState, "No log yet")
        XCTAssertEqual(GATIVXMissionProfile(startingWeightKg: 90, targetWeightKg: 75).weightProgressPercent, 0)
        XCTAssertEqual(GATIVXMissionProfile(startingWeightKg: 90, targetWeightKg: 90, latestWeightKg: 80).weightProgressPercent, 0)
    }
    func testMeasuredWeightProgressIsBoundedAndCalculated() {
        XCTAssertEqual(GATIVXMissionProfile(startingWeightKg: 90, targetWeightKg: 75, latestWeightKg: 82.5).weightProgressPercent, 50)
        XCTAssertEqual(GATIVXMissionProfile(startingWeightKg: 90, targetWeightKg: 75, latestWeightKg: 70).weightProgressPercent, 100)
    }
    func testCustomTitleOverridesCodenameForDisplay() {
        XCTAssertEqual(GATIVXMissionProfile(codename: "IRON CORE", customTitle: "My Strength Mission").missionTitle, "My Strength Mission")
        XCTAssertEqual(GATIVXMissionProfile(codename: "IRON CORE").missionTitle, "IRON CORE")
    }
    func testManualWeightAndMissionProfileAreAccountScoped() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        var profile = GATIVXMissionProfile(startingWeightKg: 90, targetWeightKg: 75)
        try store.saveManualWeight(84.5, to: &profile)
        try store.save(profile, for: "account-A")
        var expectedStoredProfile = profile
        expectedStoredProfile.startingWeightKg = nil
        expectedStoredProfile.targetWeightKg = nil
        XCTAssertEqual(try store.load(for: "account-A"), expectedStoredProfile)
        XCTAssertEqual(try store.load(for: "account-B"), GATIVXMissionProfile())
        XCTAssertEqual(try store.load(for: nil), GATIVXMissionProfile())
    }
    func testMissionStoreNeverPersistsProfileOwnedWeightTargets() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = GATIVXMissionProfile(startingWeightKg: 91, targetWeightKg: 75, latestWeightKg: 84)
        try store.save(profile, for: "member")
        let loaded = try store.load(for: "member")
        XCTAssertNil(loaded.startingWeightKg)
        XCTAssertNil(loaded.targetWeightKg)
        XCTAssertEqual(loaded.latestWeightKg, 84)
    }
    func testManualWeightRejectsOutOfRangeAndNonFiniteValues() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        var profile = GATIVXMissionProfile()
        XCTAssertThrowsError(try store.saveManualWeight(0, to: &profile))
        XCTAssertThrowsError(try store.saveManualWeight(.infinity, to: &profile))
    }
    func testHealthKitWeightUpdatesOnlyWithValidMeasuredValue() {
        var profile = GATIVXMissionProfile()
        GATIVXMissionProfileStore().updateHealthKitWeight(83.2, in: &profile)
        XCTAssertEqual(profile.latestWeightKg, 83.2)
        XCTAssertEqual(profile.weightSource, "HealthKit")
        GATIVXMissionProfileStore().updateHealthKitWeight(nil, in: &profile)
        XCTAssertEqual(profile.latestWeightKg, 83.2)
    }
}
