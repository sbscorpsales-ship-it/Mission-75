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
    /// Moving time is stored only when the app observed every pause/resume segment.
    /// Nil on legacy or crash-recovered records means only elapsed time is known.
    let activeDurationSeconds: Int?
    /// Snapshot of the member weight used for a walking-calorie estimate.
    /// Nil means no valid weight was saved at the time of the activity.
    let bodyWeightKgAtSession: Double?

    init(
        id: UUID,
        activity: String,
        startedAt: Date,
        finishedAt: Date,
        steps: Int?,
        routePoints: [GATIVXRoutePoint]?,
        motionDistanceMeters: Double?,
        activeDurationSeconds: Int? = nil,
        bodyWeightKgAtSession: Double? = nil,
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
        self.activeDurationSeconds = activeDurationSeconds
        self.bodyWeightKgAtSession = bodyWeightKgAtSession
    }

    var gpsDistanceMeters: Double {
        guard let routePoints, routePoints.count > 1 else { return 0 }

        return zip(routePoints, routePoints.dropFirst()).reduce(0.0) { total, pair in
            guard !pair.1.breakBefore else { return total }

            let previous = CLLocation(latitude: pair.0.latitude, longitude: pair.0.longitude)
            let current = CLLocation(latitude: pair.1.latitude, longitude: pair.1.longitude)
            return total + current.distance(from: previous)
        }
    }

    /// Preferred calorie distance is a measured Core Motion pedometer distance;
    /// GPS route distance is a separate fallback, never added to the pedometer value.
    var calorieEstimateDistanceMeters: Double? {
        if let motionDistanceMeters,
           motionDistanceMeters.isFinite,
           motionDistanceMeters > 0 {
            return motionDistanceMeters
        }
        return gpsDistanceMeters.isFinite && gpsDistanceMeters > 0 ? gpsDistanceMeters : nil
    }

    var calorieEstimateDistanceSource: String? {
        if let motionDistanceMeters,
           motionDistanceMeters.isFinite,
           motionDistanceMeters > 0 {
            return "Core Motion distance"
        }
        return gpsDistanceMeters.isFinite && gpsDistanceMeters > 0 ? "GPS route distance" : nil
    }

    var estimatedActiveCaloriesKcal: Int? {
        guard activity.caseInsensitiveCompare("Walking") == .orderedSame,
              let distance = calorieEstimateDistanceMeters,
              let bodyWeightKgAtSession else { return nil }
        return MotionFitnessMetrics.estimatedActiveCalories(
            distanceMeters: distance,
            bodyWeightKg: bodyWeightKgAtSession
        )
    }

    var estimatedActiveCaloriesStatus: String {
        guard activity.caseInsensitiveCompare("Walking") == .orderedSame else {
            return "GATIVX calorie estimate currently supports walking only."
        }
        guard let bodyWeightKgAtSession,
              bodyWeightKgAtSession.isFinite,
              (25...350).contains(bodyWeightKgAtSession) else {
            return "No valid weight was saved for this estimate."
        }
        guard let source = calorieEstimateDistanceSource else {
            return "No measured distance was saved for this estimate."
        }
        return "Estimate from \(source); not a direct sensor reading."
    }

    var durationReportLabel: String {
        activeDurationSeconds == nil ? "Elapsed time" : "Moving time"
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
        let useIncomingRoute = incoming.gpsDistanceMeters > gpsDistanceMeters ||
            (incoming.gpsDistanceMeters == gpsDistanceMeters && incomingPoints.count > existingPoints.count)
        let mergedSteps = [steps, incoming.steps].compactMap { $0 }.max()
        let mergedMotionDistance = [motionDistanceMeters, incoming.motionDistanceMeters].compactMap { $0 }.max()

        return ActivitySessionRecord(
            id: id,
            activity: activity,
            startedAt: startedAt,
            finishedAt: max(finishedAt, incoming.finishedAt),
            steps: mergedSteps,
            routePoints: useIncomingRoute ? incoming.routePoints : routePoints,
            motionDistanceMeters: mergedMotionDistance,
            activeDurationSeconds: [activeDurationSeconds, incoming.activeDurationSeconds].compactMap { $0 }.max(),
            bodyWeightKgAtSession: bodyWeightKgAtSession ?? incoming.bodyWeightKgAtSession,
            ownerID: ownerID
        )
    }

    var durationText: String {
        let elapsed = Int(finishedAt.timeIntervalSince(startedAt))
        let seconds = max(0, activeDurationSeconds ?? elapsed)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

/// Controls access to a recoverable local activity draft. A nil owner is a
/// guest/local-only record and is never implicitly assigned to a signed-in user.
enum GATIVXAccountBinding {
    /// Nil is a deliberate guest/local-only binding. It must never match a
    /// signed-in account, including when that account ID is temporarily unknown.
    static func matches(
        storedAccountID: String?,
        currentAccountID: String?,
        isSignedIn: Bool
    ) -> Bool {
        guard isSignedIn else { return storedAccountID == nil }
        guard let storedAccountID = storedAccountID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !storedAccountID.isEmpty,
              let currentAccountID = currentAccountID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !currentAccountID.isEmpty else {
            return false
        }
        return storedAccountID == currentAccountID
    }
}

enum ActivitySessionOwnership {
    static func canAccessDraft(
        ownerID: String?,
        isSignedIn: Bool,
        authenticatedUserID: String?
    ) -> Bool {
        GATIVXAccountBinding.matches(
            storedAccountID: ownerID,
            currentAccountID: authenticatedUserID,
            isSignedIn: isSignedIn
        )
    }
}
