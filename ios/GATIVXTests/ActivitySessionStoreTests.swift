import XCTest
@testable import GATIVX

final class ActivitySessionStoreTests: XCTestCase {
    private let legacyKey = "gativx.activitySessions.v1"

    private func makeDirectory(_ name: String = UUID().uuidString) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("GATIVXActivityStoreTests-\(name)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "GATIVXActivityStoreTests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }

    private func record(
        id: UUID = UUID(),
        ownerID: String? = "member-A",
        steps: Int? = 120,
        distance: Double? = 150,
        finishedAt: Date = Date(timeIntervalSince1970: 1_800_000_060)
    ) -> ActivitySessionRecord {
        ActivitySessionRecord(
            id: id,
            activity: "Walking",
            startedAt: Date(timeIntervalSince1970: 1_800_000_000),
            finishedAt: finishedAt,
            steps: steps,
            routePoints: nil,
            motionDistanceMeters: distance,
            activeDurationSeconds: 55,
            bodyWeightKgAtSession: 75,
            ownerID: ownerID
        )
    }

    func testSaveAndLoadRoundTripsCompletedActivity() throws {
        let directory = try makeDirectory()
        let (defaults, suite) = makeDefaults()
        defer {
            try? FileManager.default.removeItem(at: directory)
            defaults.removePersistentDomain(forName: suite)
        }
        let store = ActivitySessionStore(directoryOverride: directory)
        let expected = record()

        try store.save([expected])

        XCTAssertEqual(try store.load(), [expected])
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: directory.appendingPathComponent("activity-history.json").path
            )
        )
    }

    func testUpsertReconcilesSameSessionAndOwnerWithoutDuplicating() {
        let sessionID = UUID()
        let original = record(id: sessionID, steps: 120, distance: 150)
        let recovered = record(
            id: sessionID,
            steps: 145,
            distance: 180,
            finishedAt: Date(timeIntervalSince1970: 1_800_000_090)
        )
        let store = ActivitySessionStore()

        let result = store.upserting(recovered, into: [original])

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].id, sessionID)
        XCTAssertEqual(result[0].ownerID, "member-A")
        XCTAssertEqual(result[0].steps, 145)
        XCTAssertEqual(result[0].motionDistanceMeters, 180)
        XCTAssertEqual(result[0].finishedAt, recovered.finishedAt)
    }

    func testSameSessionUUIDForDifferentOwnersRemainsIsolated() {
        let sessionID = UUID()
        let firstOwner = record(id: sessionID, ownerID: "member-A")
        let secondOwner = record(id: sessionID, ownerID: "member-B", steps: 210)
        let store = ActivitySessionStore()

        let result = store.upserting(secondOwner, into: [firstOwner])

        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result.map(\.ownerID), ["member-B", "member-A"])
        XCTAssertEqual(result.first?.steps, 210)
        XCTAssertEqual(result.last?.steps, 120)
    }

    func testVerifiedSaveReadbackRequiresMatchingAccountOwner() {
        let sessionID = UUID()
        let expected = record(id: sessionID, ownerID: "member-A")
        let sameIDDifferentOwner = record(id: sessionID, ownerID: "member-B", steps: 210)
        let store = ActivitySessionStore()

        XCTAssertFalse(store.containsVerifiedRecord(expected, in: [sameIDDifferentOwner]))
        XCTAssertTrue(store.containsVerifiedRecord(expected, in: [sameIDDifferentOwner, expected]))
    }

    func testPersistedReadbackIdentityRejectsSameUUIDWithDifferentOwner() {
        let sessionID = UUID()
        let memberA = record(id: sessionID, ownerID: "member-A")
        let memberB = record(id: sessionID, ownerID: "member-B")

        XCTAssertFalse(ActivitySessionStore.hasMatchingPersistedIdentity([memberA], [memberB]))
        XCTAssertTrue(ActivitySessionStore.hasMatchingPersistedIdentity([memberA], [memberA]))
    }

    func testLegacyMigrationRemovesOldCopyOnlyAfterVerifiedFileWrite() throws {
        let directory = try makeDirectory()
        let (defaults, suite) = makeDefaults()
        defer {
            try? FileManager.default.removeItem(at: directory)
            defaults.removePersistentDomain(forName: suite)
        }
        let expected = record()
        let legacyData = try JSONEncoder().encode([expected])
        defaults.set(legacyData, forKey: legacyKey)
        let store = ActivitySessionStore(userDefaults: defaults, directoryOverride: directory)

        XCTAssertEqual(try store.load(), [expected])
        XCTAssertNil(defaults.data(forKey: legacyKey))
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: directory.appendingPathComponent("activity-history.json").path
            )
        )
    }

    func testFailedLegacyMigrationPreservesOriginalDefaultsPayload() throws {
        let blocker = FileManager.default.temporaryDirectory
            .appendingPathComponent("GATIVXActivityStoreBlocker-\(UUID().uuidString)")
        let sentinel = Data("preserve-this-file".utf8)
        try sentinel.write(to: blocker)
        let (defaults, suite) = makeDefaults()
        defer {
            try? FileManager.default.removeItem(at: blocker)
            defaults.removePersistentDomain(forName: suite)
        }
        let legacyData = try JSONEncoder().encode([record()])
        defaults.set(legacyData, forKey: legacyKey)
        let store = ActivitySessionStore(userDefaults: defaults, directoryOverride: blocker)

        XCTAssertThrowsError(try store.load())
        XCTAssertEqual(defaults.data(forKey: legacyKey), legacyData)
        XCTAssertEqual(try Data(contentsOf: blocker), sentinel)
    }

    func testCorruptHistoryIsNotTreatedAsEmptyOrReplacedByLegacyCopy() throws {
        let directory = try makeDirectory()
        let (defaults, suite) = makeDefaults()
        defer {
            try? FileManager.default.removeItem(at: directory)
            defaults.removePersistentDomain(forName: suite)
        }
        let historyURL = directory.appendingPathComponent("activity-history.json")
        let corruptData = Data("{not-valid-json".utf8)
        let legacyData = try JSONEncoder().encode([record()])
        try corruptData.write(to: historyURL)
        defaults.set(legacyData, forKey: legacyKey)
        let store = ActivitySessionStore(userDefaults: defaults, directoryOverride: directory)

        XCTAssertThrowsError(try store.load())
        XCTAssertEqual(try Data(contentsOf: historyURL), corruptData)
        XCTAssertEqual(defaults.data(forKey: legacyKey), legacyData)
    }
}
