import Foundation

/// One measured daily telemetry record. Missing measurements remain nil.
enum DailyTelemetrySource: String, Codable, Equatable {
    case appleHealthKit = "apple_healthkit"
    case androidHealthConnect = "android_health_connect"

    /// Deterministic source precedence when two providers report the same member/day.
    var precedence: Int {
        switch self {
        case .appleHealthKit: return 20
        case .androidHealthConnect: return 10
        }
    }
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

    /// UTC calendar day, deliberately independent of sample refresh time.
    var dayKey: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let parts = calendar.dateComponents([.year, .month, .day], from: asOfTimestamp)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    /// Refresh provenance key: one provider's refreshes for one attribution/day.
    var refreshProvenanceKey: String {
        [accountId, subAccountOrMemberId ?? "", deviceId, source.rawValue, dayKey]
            .joined(separator: "|")
    }

    /// Cross-source reconciliation key: intentionally excludes provider.
    var reconciliationKey: String {
        [accountId, subAccountOrMemberId ?? "", deviceId, dayKey].joined(separator: "|")
    }

    var deduplicationKey: String { refreshProvenanceKey }
    var id: String { refreshProvenanceKey }

    var hasValidMeasuredValues: Bool {
        [activeEnergyKcal, exerciseMinutes, walkingRunningDistanceKm,
         averageHeartRateBpm, restingEnergyKcal]
            .compactMap { $0 }
            .allSatisfy { $0.isFinite && $0 >= 0 }
        && (steps.map { $0 >= 0 } ?? true)
    }

    /// Collapse repeated refreshes from the same provider without losing provenance.
    static func deduplicated(_ snapshots: [DailyTelemetrySnapshot]) -> [DailyTelemetrySnapshot] {
        var winners: [String: DailyTelemetrySnapshot] = [:]
        for candidate in snapshots where candidate.hasValidMeasuredValues {
            if let current = winners[candidate.refreshProvenanceKey],
               current.asOfTimestamp >= candidate.asOfTimestamp { continue }
            winners[candidate.refreshProvenanceKey] = candidate
        }
        return winners.values.sorted { $0.refreshProvenanceKey < $1.refreshProvenanceKey }
    }

    /// Reconcile provider snapshots for one account/member/device/day.
    /// Source precedence selects the provider first; freshness breaks same-source ties.
    static func reconciled(_ snapshots: [DailyTelemetrySnapshot]) -> [DailyTelemetrySnapshot] {
        let refreshed = deduplicated(snapshots)
        var winners: [String: DailyTelemetrySnapshot] = [:]
        for candidate in refreshed {
            if let current = winners[candidate.reconciliationKey] {
                if candidate.source.precedence < current.source.precedence { continue }
                if candidate.source.precedence == current.source.precedence &&
                    candidate.asOfTimestamp <= current.asOfTimestamp { continue }
            }
            winners[candidate.reconciliationKey] = candidate
        }
        return winners.values.sorted { $0.reconciliationKey < $1.reconciliationKey }
    }
}

enum DailyTelemetryDeviceIdentity {
    private static let key = "gativx.telemetry.installation-id.v1"

    static func current(defaults: UserDefaults = .standard) -> String {
        if let existing = defaults.string(forKey: key), !existing.isEmpty { return existing }
        let created = UUID().uuidString.lowercased()
        defaults.set(created, forKey: key)
        return created
    }
}
