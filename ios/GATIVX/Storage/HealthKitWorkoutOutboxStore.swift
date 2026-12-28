import Foundation

struct PendingHealthWorkout: Codable, Identifiable, Equatable {
    let id: UUID
    let ownerID: String?
    /// Optional for backward compatibility with outbox entries written before revision tracking.
    let revisionID: UUID?
    let activity: String
    let startedAt: Date
    let finishedAt: Date
    let steps: Int?
    let distanceMeters: Double?

    init(
        id: UUID,
        ownerID: String? = nil,
        revisionID: UUID? = UUID(),
        activity: String,
        startedAt: Date,
        finishedAt: Date,
        steps: Int?,
        distanceMeters: Double?
    ) {
        self.id = id
        self.ownerID = ownerID
        self.revisionID = revisionID
        self.activity = activity
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.steps = steps
        self.distanceMeters = distanceMeters
    }
}

protocol HealthKitWorkoutOutboxPersistence {
    func data(forKey key: String) -> Data?
    func setData(_ data: Data, forKey key: String)
}

private struct UserDefaultsHealthKitWorkoutOutboxPersistence: HealthKitWorkoutOutboxPersistence {
    let defaults: UserDefaults

    func data(forKey key: String) -> Data? {
        defaults.data(forKey: key)
    }

    func setData(_ data: Data, forKey key: String) {
        defaults.set(data, forKey: key)
    }
}

/// Durable, idempotent local queue for workouts awaiting Apple Health export.
struct HealthKitWorkoutOutboxStore {
    private let persistence: HealthKitWorkoutOutboxPersistence
    private let key: String

    init(
        userDefaults: UserDefaults = .standard,
        key: String = "gativx.healthkit.workout-export-outbox.v1"
    ) {
        self.persistence = UserDefaultsHealthKitWorkoutOutboxPersistence(defaults: userDefaults)
        self.key = key
    }

    init(persistence: HealthKitWorkoutOutboxPersistence, key: String = "gativx.healthkit.workout-export-outbox.v1") {
        self.persistence = persistence
        self.key = key
    }

    func load() throws -> [PendingHealthWorkout] {
        guard let data = persistence.data(forKey: key) else { return [] }
        do {
            return try JSONDecoder().decode([PendingHealthWorkout].self, from: data)
        } catch {
            throw NSError(
                domain: "GATIVXHealthKitOutbox",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Apple Health export queue could not be decoded. Original data was preserved."]
            )
        }
    }

    private func save(_ items: [PendingHealthWorkout]) throws {
        let data = try JSONEncoder().encode(items)
        persistence.setData(data, forKey: key)
        guard let saved = persistence.data(forKey: key),
              saved == data,
              let verified = try? JSONDecoder().decode([PendingHealthWorkout].self, from: saved),
              verified == items else {
            throw NSError(
                domain: "GATIVXHealthKitOutbox",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Apple Health export queue could not be read back and verified."]
            )
        }
    }

    @discardableResult
    func enqueue(_ item: PendingHealthWorkout) throws -> [PendingHealthWorkout] {
        var items = try load()
        if let index = items.firstIndex(where: { $0.id == item.id && $0.ownerID == item.ownerID }) {
            let existing = items[index]
            // A recovered copy of the same activity may contain measurements that
            // were unavailable when the first export was queued. Reconcile those
            // values without changing the original workout identity or time window.
            let measuredDistances = [existing.distanceMeters, item.distanceMeters]
                .compactMap { value -> Double? in
                    guard let value, value.isFinite, value >= 0 else { return nil }
                    return value
                }
            let mergedSteps = [existing.steps, item.steps].compactMap { $0 }.max()
            let mergedDistance = measuredDistances.max()
            let measurementsChanged = mergedSteps != existing.steps || mergedDistance != existing.distanceMeters
            items[index] = PendingHealthWorkout(
                id: existing.id,
                ownerID: existing.ownerID,
                revisionID: measurementsChanged ? item.revisionID : existing.revisionID,
                activity: existing.activity,
                startedAt: existing.startedAt,
                finishedAt: existing.finishedAt,
                steps: mergedSteps,
                distanceMeters: mergedDistance
            )
        } else {
            items.append(item)
        }
        try save(items)
        return items
    }

    @discardableResult
    func acknowledge(_ item: PendingHealthWorkout) throws -> [PendingHealthWorkout] {
        let remaining = try load().filter {
            !($0.id == item.id && $0.ownerID == item.ownerID && $0.revisionID == item.revisionID)
        }
        try save(remaining)
        return remaining
    }
}
