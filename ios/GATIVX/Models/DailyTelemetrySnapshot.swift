import Foundation

/// One measured daily telemetry record. Missing measurements remain nil; this
/// type deliberately has no default or estimated metric values.
enum DailyTelemetrySource: String, Codable, Equatable {
    case appleHealthKit = "apple_healthkit"
    case androidHealthConnect = "android_health_connect"
}

enum DailyTelemetryConnectionState: String, Codable, Equatable {
    case connected
    case denied
    case unavailable
    case sharedDeviceWarning = "shared_device_warning"
}

struct DailyTelemetrySnapshot: Codable, Equatable, Identifiable {
    let accountId: String
    let subAccountOrMemberId: String?
    let deviceId: String
    let source: DailyTelemetrySource
    let asOfTimestamp: Date
    let connectionState: DailyTelemetryConnectionState
    let steps: Int?
    let activeEnergyKcal: Double?
    let exerciseMinutes: Double?
    let walkingRunningDistanceKm: Double?
    let averageHeartRateBpm: Double?
    let restingEnergyKcal: Double?

    var deduplicationKey: String {
        [
            accountId,
            subAccountOrMemberId ?? "",
            deviceId,
            source.rawValue,
            ISO8601DateFormatter().string(from: asOfTimestamp)
        ].joined(separator: "|")
    }

    var id: String { deduplicationKey }

    /// Reject invalid values rather than silently clamping or estimating them.
    var hasValidMeasuredValues: Bool {
        [activeEnergyKcal, exerciseMinutes, walkingRunningDistanceKm,
         averageHeartRateBpm, restingEnergyKcal]
            .compactMap { $0 }
            .allSatisfy { $0.isFinite && $0 >= 0 }
        && (steps.map { $0 >= 0 } ?? true)
    }

    static func deduplicated(_ snapshots: [DailyTelemetrySnapshot]) -> [DailyTelemetrySnapshot] {
        var seen = Set<String>()
        return snapshots.filter { seen.insert($0.deduplicationKey).inserted }
    }
}

/// Stable installation-scoped identifier. This is not an Apple hardware UDID.
enum DailyTelemetryDeviceIdentity {
    private static let key = "gativx.telemetry.installation-id.v1"

    static func current(defaults: UserDefaults = .standard) -> String {
        if let existing = defaults.string(forKey: key), !existing.isEmpty {
            return existing
        }
        let created = UUID().uuidString.lowercased()
        defaults.set(created, forKey: key)
        return created
    }
}
