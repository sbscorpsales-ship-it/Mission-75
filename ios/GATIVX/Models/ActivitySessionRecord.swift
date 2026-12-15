import Foundation
import CoreLocation

struct ActivitySessionRecord: Codable, Identifiable, Equatable {
    let id: UUID
    /// Authenticated Supabase user who owned this activity when it was recorded.
    /// Nil means the legacy or local-only record has no verified account owner.
    let ownerID: String?
    let activity: String
    let startedAt: Date
    let finishedAt: Date
    let steps: Int?
    let routePoints: [GATIVXRoutePoint]?
    let motionDistanceMeters: Double?

    init(
        id: UUID,
        activity: String,
        startedAt: Date,
        finishedAt: Date,
        steps: Int?,
        routePoints: [GATIVXRoutePoint]?,
        motionDistanceMeters: Double?,
        ownerID: String? = nil
    ) {
        self.id = id
        self.ownerID = ownerID
        self.activity = activity
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.steps = steps
        self.routePoints = routePoints
        self.motionDistanceMeters = motionDistanceMeters
    }

    /// Distance from accepted GPS fixes. Segment breaks and invalid GPS gaps are
    /// excluded so the app never draws or counts a straight line across a dropout.
    var gpsDistanceMeters: Double {
        guard let routePoints, routePoints.count > 1 else { return 0 }
        return zip(routePoints, routePoints.dropFirst()).reduce(0.0) { total, pair in
            let (previous, current) = pair
            guard !current.breakBefore,
                  previous.timestamp >= startedAt, previous.timestamp <= finishedAt,
                  current.timestamp >= startedAt, current.timestamp <= finishedAt,
                  previous.horizontalAccuracy >= 0, previous.horizontalAccuracy <= 50,
                  current.horizontalAccuracy >= 0, current.horizontalAccuracy <= 50,
                  previous.latitude.isFinite, previous.longitude.isFinite,
                  current.latitude.isFinite, current.longitude.isFinite,
                  (-90...90).contains(previous.latitude), (-180...180).contains(previous.longitude),
                  (-90...90).contains(current.latitude), (-180...180).contains(current.longitude) else { return total }
            let interval = current.timestamp.timeIntervalSince(previous.timestamp)
            guard interval > 0, interval <= 30 else { return total }
            let a = CLLocation(latitude: previous.latitude, longitude: previous.longitude)
            let b = CLLocation(latitude: current.latitude, longitude: current.longitude)
            let distance = b.distance(from: a)
            let speed = distance / interval
            // Reject impossible GPS jumps without excluding a genuinely slow stroll.
            guard distance.isFinite, speed.isFinite, speed <= 8 else { return total }
            return total + distance
        }
    }

    enum DistanceSource: String, Codable {
        case gps
        case pedometer
        case strideEstimate
        case unavailable
    }

    struct DistanceResult: Equatable {
        let meters: Double?
        let source: DistanceSource
        var isEstimate: Bool { source == .strideEstimate }
    }

    /// GPS is authoritative when it has a usable route; Core Motion distance is
    /// the next choice. Step/stride distance is an explicitly estimated fallback.
    func distance(heightCm: Double?) -> DistanceResult {
        if gpsDistanceMeters > 0 {
            return DistanceResult(meters: gpsDistanceMeters, source: .gps)
        }
        if let motionDistanceMeters, motionDistanceMeters.isFinite, motionDistanceMeters > 0 {
            return DistanceResult(meters: motionDistanceMeters, source: .pedometer)
        }
        // Height alone is not a calibrated stride measurement. Stride varies
        // by walking speed and gait; do not invent distance from a fixed coefficient.
        // A speed-specific stride estimate can be added only after personal calibration.
        return DistanceResult(meters: nil, source: .unavailable)
    }

    /// Active time is calculated only from GPS intervals that indicate movement.
    /// Pauses, long GPS gaps, segment breaks and stationary intervals are excluded.
    /// Without adequate GPS evidence it returns nil rather than labelling elapsed
    /// wall-clock time as active exercise time.
    var activeDurationSeconds: Int? {
        guard let routePoints, routePoints.count > 1 else { return nil }
        let movingSeconds = zip(routePoints, routePoints.dropFirst()).reduce(0.0) { total, pair in
            let (previous, current) = pair
            guard !current.breakBefore,
                  previous.timestamp >= startedAt, previous.timestamp <= finishedAt,
                  current.timestamp >= startedAt, current.timestamp <= finishedAt,
                  current.horizontalAccuracy >= 0, current.horizontalAccuracy <= 50,
                  previous.horizontalAccuracy >= 0, previous.horizontalAccuracy <= 50,
                  previous.latitude.isFinite, previous.longitude.isFinite,
                  current.latitude.isFinite, current.longitude.isFinite,
                  (-90...90).contains(previous.latitude), (-180...180).contains(previous.longitude),
                  (-90...90).contains(current.latitude), (-180...180).contains(current.longitude) else { return total }
            let interval = current.timestamp.timeIntervalSince(previous.timestamp)
            guard interval > 0, interval <= 30 else { return total }
            let a = CLLocation(latitude: previous.latitude, longitude: previous.longitude)
            let b = CLLocation(latitude: current.latitude, longitude: current.longitude)
            let speed = b.distance(from: a) / interval
            // 0.2 m/s retains very slow walking; higher-speed GPS jumps are rejected.
            guard speed >= 0.2, speed <= 8 else { return total }
            return total + interval
        }
        // No qualifying movement is not a measured zero-minute workout.
        guard movingSeconds > 0 else { return nil }
        return Int(movingSeconds.rounded())
    }

    var activeDurationText: String {
        guard let seconds = activeDurationSeconds else { return "—" }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// Canonical MET-based estimate from the shared GATIVX activity engine.
    /// Requires measured moving time and a usable distance; never substitutes
    /// elapsed wall-clock time or emits a zero when the inputs are unavailable.
    func activityCalculation(
        weightKg: Double,
        heightCm: Double?,
        ageYears: Double? = nil,
        heartRateBpm: Double? = nil
    ) -> GATIVXActivityCalculationResult {
        guard activity.caseInsensitiveCompare("Walking") == .orderedSame,
              let movingSeconds = activeDurationSeconds,
              movingSeconds > 0,
              let meters = distance(heightCm: heightCm).meters,
              meters.isFinite, meters > 0 else {
            return GATIVXActivityCalculationEngine.estimate(
                weightKg: weightKg,
                movingMinutes: 0,
                speedKmh: nil,
                activityType: activity
            )
        }

        let movingMinutes = Double(movingSeconds) / 60.0
        let speedKmh = (meters / 1_000.0) / (movingMinutes / 60.0)
        return GATIVXActivityCalculationEngine.estimate(
            weightKg: weightKg,
            movingMinutes: movingMinutes,
            speedKmh: speedKmh,
            grade: 0,
            heartRateBpm: heartRateBpm,
            ageYears: ageYears,
            activityType: activity
        )
    }

    /// Estimated active calories only. Measured HealthKit energy must remain a
    /// separate authoritative value and must never be added to this estimate.
    func estimatedCaloriesKcal(weightKg: Double, heightCm: Double?) -> Double? {
        activityCalculation(weightKg: weightKg, heightCm: heightCm).activeCaloriesKcal
    }

    func estimatedActivityPoints(
        weightKg: Double,
        heightCm: Double?,
        ageYears: Double? = nil,
        heartRateBpm: Double? = nil
    ) -> Int? {
        let result = activityCalculation(
            weightKg: weightKg,
            heightCm: heightCm,
            ageYears: ageYears,
            heartRateBpm: heartRateBpm
        )
        return result.status == .estimated ? result.activityPoints : nil
    }

    /// A session can be uploaded to the activity cloud only when it contains
    /// a measured step count or a GPS route. Metadata-only legacy imports stay local.
    var hasCloudSyncPayload: Bool {
        steps != nil || !(routePoints?.isEmpty ?? true)
    }

    /// Merge a recovered copy of the same session without losing better local data.
    /// The existing record remains authoritative for identity, original start and owner.
    func mergingRecovery(_ incoming: ActivitySessionRecord) -> ActivitySessionRecord {
        let existingPoints = routePoints ?? []
        let incomingPoints = incoming.routePoints ?? []
        let mergedFinishedAt = max(finishedAt, incoming.finishedAt)

        // A recovered draft can carry a later resumed start timestamp even though
        // its route includes valid points from the original session start. Compare
        // both routes against the canonical session window, not the draft's
        // temporary startedAt, or the first recovered leg is incorrectly discarded.
        let incomingForComparison = ActivitySessionRecord(
            id: incoming.id,
            activity: incoming.activity,
            startedAt: startedAt,
            finishedAt: mergedFinishedAt,
            steps: incoming.steps,
            routePoints: incoming.routePoints,
            motionDistanceMeters: incoming.motionDistanceMeters,
            ownerID: incoming.ownerID
        )
        let incomingDistance = incomingForComparison.gpsDistanceMeters
        let useIncomingRoute = incomingDistance > gpsDistanceMeters ||
            (incomingDistance == gpsDistanceMeters && incomingPoints.count > existingPoints.count)
        let mergedSteps = [steps, incoming.steps].compactMap { $0 }.max()
        let mergedMotionDistance = [motionDistanceMeters, incoming.motionDistanceMeters].compactMap { $0 }.max()

        return ActivitySessionRecord(
            id: id,
            activity: activity,
            startedAt: startedAt,
            finishedAt: mergedFinishedAt,
            steps: mergedSteps,
            routePoints: useIncomingRoute ? incoming.routePoints : routePoints,
            motionDistanceMeters: mergedMotionDistance,
            ownerID: ownerID
        )
    }

    /// Elapsed session time retained for backward compatibility with existing history.
    var durationText: String {
        let seconds = max(0, Int(finishedAt.timeIntervalSince(startedAt)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
