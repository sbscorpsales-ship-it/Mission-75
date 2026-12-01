import XCTest
@testable import GATIVX

final class HealthKitWorkoutOutboxStoreTests: XCTestCase {
    func testEnqueueIsIdempotentByStableWorkoutID() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let workout = makeWorkout()

        XCTAssertEqual(try store.enqueue(workout).count, 1)
        XCTAssertEqual(try store.enqueue(workout).count, 1)
        XCTAssertEqual(try store.load().map(\.id), [workout.id])
    }

    func testIdempotentRetryUsesCanonicalRevisionForAcknowledgement() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let workoutID = UUID()
        let firstRequest = makeWorkout(id: workoutID, steps: 321, distanceMeters: 845)
        let firstPersisted = try XCTUnwrap(store.enqueue(firstRequest).first)

        // saveActivityWorkout creates a fresh request revision on each retry.
        // The store correctly keeps the existing revision when measurements do
        // not change, so the caller must acknowledge the canonical returned item.
        let retryRequest = makeWorkout(id: workoutID, steps: 321, distanceMeters: 845)
        let canonicalRetry = try XCTUnwrap(store.enqueue(retryRequest).first)

        XCTAssertEqual(canonicalRetry.revisionID, firstPersisted.revisionID,
                       "An unchanged retry must retain the persisted idempotency revision.")
        XCTAssertTrue(try store.acknowledge(canonicalRetry).isEmpty,
                      "Acknowledging the canonical persisted revision must drain the queue.")
        XCTAssertTrue(try store.load().isEmpty)
    }

    func testStaleAcknowledgementCannotRemoveRicherRecoveredWorkout() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let workoutID = UUID()
        let original = makeWorkout(id: workoutID, steps: nil, distanceMeters: nil)
        let originalQueued = try XCTUnwrap(store.enqueue(original).first)
        let recovered = makeWorkout(id: workoutID, steps: 250, distanceMeters: 1_200)
        let updated = try XCTUnwrap(store.enqueue(recovered).first)

        XCTAssertNotEqual(originalQueued.revisionID, updated.revisionID,
                          "A richer recovered measurement must create a new outbox revision.")
        let afterStaleAcknowledgement = try store.acknowledge(originalQueued)
        XCTAssertEqual(afterStaleAcknowledgement.count, 1,
                       "The old in-flight export must not delete the newer recovered revision.")
        XCTAssertEqual(afterStaleAcknowledgement.first?.revisionID, updated.revisionID)
        XCTAssertEqual(afterStaleAcknowledgement.first?.steps, 250)
        XCTAssertEqual(afterStaleAcknowledgement.first?.distanceMeters, 1_200)
    }

    func testLegacyOutboxWithoutRevisionIDRemainsReadable() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let workout = makeWorkout()
        let encoded = try JSONEncoder().encode(workout)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "revisionID")
        let legacyData = try JSONSerialization.data(withJSONObject: [object])
        defaults.set(legacyData, forKey: "gativx.healthkit.workout-export-outbox.v1")

        let restored = try XCTUnwrap(store.load().first)
        XCTAssertNil(restored.revisionID,
                     "Existing persisted workout exports without a revision must remain recoverable.")
    }

    func testEnqueueMergesRicherMeasurementsForTheSameWorkoutID() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }

        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let workoutID = UUID()
        let original = PendingHealthWorkout(
            id: workoutID,
            activity: "Walking",
            startedAt: start,
            finishedAt: start.addingTimeInterval(600),
            steps: nil,
            distanceMeters: 100
        )
        let recovered = PendingHealthWorkout(
            id: workoutID,
            activity: "Running",
            startedAt: start.addingTimeInterval(10),
            finishedAt: start.addingTimeInterval(900),
            steps: 250,
            distanceMeters: 240
        )

        _ = try store.enqueue(original)
        let reconciled = try store.enqueue(recovered)
        XCTAssertEqual(reconciled.count, 1, "Recovery must not create a duplicate HealthKit export")
        XCTAssertEqual(reconciled[0].id, workoutID)
        XCTAssertEqual(reconciled[0].activity, "Walking")
        XCTAssertEqual(reconciled[0].startedAt, start)
        XCTAssertEqual(reconciled[0].finishedAt, start.addingTimeInterval(600))
        XCTAssertEqual(reconciled[0].steps, 250)
        XCTAssertEqual(reconciled[0].distanceMeters, 240)

        let staleRetry = PendingHealthWorkout(
            id: workoutID,
            activity: "Walking",
            startedAt: start,
            finishedAt: start.addingTimeInterval(600),
            steps: 180,
            distanceMeters: 200
        )
        let retried = try store.enqueue(staleRetry)
        XCTAssertEqual(retried.count, 1)
        XCTAssertEqual(retried[0].steps, 250, "A stale retry must not overwrite a richer measured step count")
        XCTAssertEqual(retried[0].distanceMeters, 240, "A stale retry must not overwrite a longer measured distance")
    }

    func testSameWorkoutUUIDRemainsIsolatedAcrossAccounts() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let workoutID = UUID()
        let accountA = makeWorkout(id: workoutID, ownerID: "account-A")
        let accountB = makeWorkout(id: workoutID, ownerID: "account-B")

        _ = try store.enqueue(accountA)
        let queued = try store.enqueue(accountB)
        XCTAssertEqual(queued.count, 2)
        XCTAssertEqual(Set(queued.compactMap(\.ownerID)), Set(["account-A", "account-B"]))

        let remaining = try store.acknowledge(accountA)
        XCTAssertEqual(remaining.count, 1)
        XCTAssertEqual(remaining.first?.ownerID, "account-B")
    }

    func testAcknowledgeRemovesOnlyTheConfirmedWorkout() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = makeWorkout()
        let second = makeWorkout()
        _ = try store.enqueue(first)
        _ = try store.enqueue(second)

        let remaining = try store.acknowledge(first)

        XCTAssertEqual(remaining.map(\.id), [second.id])
        XCTAssertEqual(try store.load().map(\.id), [second.id])
    }

    func testCorruptOutboxIsPreservedAndCannotBeReplacedByEnqueue() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let key = "gativx.healthkit.workout-export-outbox.v1"
        let corrupt = Data("preserve-original-healthkit-queue".utf8)
        defaults.set(corrupt, forKey: key)

        XCTAssertThrowsError(try store.load())
        XCTAssertThrowsError(try store.enqueue(makeWorkout()))
        XCTAssertThrowsError(try store.acknowledge(makeWorkout()))
        XCTAssertEqual(defaults.data(forKey: key), corrupt)
    }

    func testOutboxRoundTripPreservesUnavailableStepsAndMeasuredDistance() throws {
        let (store, defaults, suite) = makeStore()
        defer { defaults.removePersistentDomain(forName: suite) }
        let workout = makeWorkout(steps: nil, distanceMeters: 842.5)

        _ = try store.enqueue(workout)
        let restored = try XCTUnwrap(store.load().first)

        XCTAssertEqual(restored.id, workout.id)
        XCTAssertNil(restored.steps)
        XCTAssertEqual(try XCTUnwrap(restored.distanceMeters), 842.5, accuracy: 0.001)
        XCTAssertEqual(restored.activity, "Walking")
    }

    func testAcknowledgeReportsVerificationFailureAndRetainsPendingWorkoutWhenQueueWriteCannotBeReadBack() throws {
        let persistence = RejectNextWritePersistence()
        let store = HealthKitWorkoutOutboxStore(persistence: persistence)
        let workout = makeWorkout()
        _ = try store.enqueue(workout)

        persistence.rejectNextWrite = true
        XCTAssertThrowsError(try store.acknowledge(workout)) { error in
            XCTAssertTrue(error.localizedDescription.contains("read back and verified"))
        }
        XCTAssertEqual(try store.load().map(\.id), [workout.id])
    }

    private func makeStore() -> (HealthKitWorkoutOutboxStore, UserDefaults, String) {
        let suite = "GATIVXHealthKitOutboxTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (HealthKitWorkoutOutboxStore(userDefaults: defaults), defaults, suite)
    }

    private final class RejectNextWritePersistence: HealthKitWorkoutOutboxPersistence {
        private var values: [String: Data] = [:]
        var rejectNextWrite = false

        func data(forKey key: String) -> Data? {
            values[key]
        }

        func setData(_ data: Data, forKey key: String) {
            if rejectNextWrite {
                rejectNextWrite = false
                return
            }
            values[key] = data
        }
    }

    private func makeWorkout(
        id: UUID = UUID(),
        ownerID: String? = nil,
        steps: Int? = 123,
        distanceMeters: Double? = 900
    ) -> PendingHealthWorkout {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        return PendingHealthWorkout(
            id: id,
            ownerID: ownerID,
            activity: "Walking",
            startedAt: start,
            finishedAt: start.addingTimeInterval(600),
            steps: steps,
            distanceMeters: distanceMeters
        )
    }
}
