import Foundation

/// Estimates movement-derived fitness metrics from measured Core Motion data.
/// These values are estimates, not Apple Health measurements or medical readings.
enum MotionFitnessMetrics {
    /// Prefer a measured HealthKit active-energy total when available; use the
    /// movement estimate only as an explicitly labelled fallback.
    static func preferredActiveCalories(measuredKcal: Int?, estimatedKcal: Int?) -> Int? {
        if let measuredKcal, measuredKcal >= 0 { return measuredKcal }
        return estimatedKcal
    }

    static func activeCaloriesSourceDescription(isMeasured: Bool) -> String {
        isMeasured
            ? "Measured Apple Health active energy; otherwise unavailable readings are shown as an estimate."
            : "Estimate from Core Motion distance and your saved body weight; not a direct sensor measurement."
    }

    /// Approximate walking energy expenditure: 0.75 kcal per kg per kilometre.
    /// A member's weight is required; no default body weight is invented.
    static func estimatedActiveCalories(distanceMeters: Double?, bodyWeightKg: Double?) -> Int? {
        guard let distanceMeters, let bodyWeightKg,
              distanceMeters.isFinite, bodyWeightKg.isFinite,
              distanceMeters >= 0, (25...350).contains(bodyWeightKg) else { return nil }
        return Int((distanceMeters / 1_000 * bodyWeightKg * 0.75).rounded())
    }

    /// Core Motion reports cadence in steps per second. A threshold of 0.5
    /// corresponds to approximately 30 steps per minute.
    static func isExerciseCadence(_ cadenceStepsPerSecond: Double?, threshold: Double = 0.5) -> Bool {
        guard let cadenceStepsPerSecond, cadenceStepsPerSecond.isFinite else { return false }
        return cadenceStepsPerSecond >= threshold
    }

    static func bmi(heightCentimetres: Double?, weightKilograms: Double?) -> Double? {
        guard let heightCentimetres, let weightKilograms,
              heightCentimetres.isFinite, weightKilograms.isFinite,
              (100...250).contains(heightCentimetres),
              (25...350).contains(weightKilograms) else { return nil }
        let heightMetres = heightCentimetres / 100
        return weightKilograms / (heightMetres * heightMetres)
    }
}

/// Counts unique local-clock minutes in which Core Motion reported a walking
/// cadence. This is a cadence-derived activity estimate, not a HealthKit value.
struct MotionActiveMinuteStore {
    private let defaults: UserDefaults
    private let keyPrefix: String
    private let accountScope: String

    /// The default "legacy" scope preserves the pre-account-scoping keys for
    /// migration and compatibility tests. App code must pass a verified member
    /// ID, "guest", or "unverified-account".
    init(
        defaults: UserDefaults = .standard,
        keyPrefix: String = "gativx.motion.activeMinuteBuckets",
        accountScope: String = "legacy"
    ) {
        self.defaults = defaults
        self.keyPrefix = keyPrefix
        let cleanedScope = accountScope.trimmingCharacters(in: .whitespacesAndNewlines)
        self.accountScope = cleanedScope.isEmpty ? "unverified-account" : cleanedScope
    }

    /// Copies old device-global daily totals into the local guest namespace only.
    /// Original keys are deliberately retained; signed-in accounts never inherit
    /// unowned historical sensor data automatically.
    @discardableResult
    func migrateLegacyDataToGuestIfNeeded() -> Bool {
        guard accountScope == "guest" else { return false }
        let migrationKey = "\(keyPrefix).migration.legacy-to-guest.v1"
        guard !defaults.bool(forKey: migrationKey) else { return true }

        let legacyPrefix = "\(keyPrefix)."
        let legacyKeys = defaults.dictionaryRepresentation().keys.filter { key in
            guard key.hasPrefix(legacyPrefix) else { return false }
            let suffix = String(key.dropFirst(legacyPrefix.count))
            if suffix.hasPrefix("steps.") {
                return Self.isLegacyDayKey(String(suffix.dropFirst("steps.".count)))
            }
            return Self.isLegacyDayKey(suffix)
        }.sorted()

        for legacyKey in legacyKeys {
            let suffix = String(legacyKey.dropFirst(legacyPrefix.count))
            let guestKey = "\(keyPrefix).guest.\(suffix)"
            guard let legacyValue = defaults.object(forKey: legacyKey) else { continue }
            if defaults.object(forKey: guestKey) == nil {
                defaults.set(legacyValue, forKey: guestKey)
                guard let savedValue = defaults.object(forKey: guestKey),
                      String(describing: savedValue) == String(describing: legacyValue) else {
                    return false
                }
            }
        }

        defaults.set(true, forKey: migrationKey)
        return defaults.bool(forKey: migrationKey)
    }

    @discardableResult
    func record(cadenceStepsPerSecond: Double?, at date: Date) -> Int {
        guard MotionFitnessMetrics.isExerciseCadence(cadenceStepsPerSecond) else {
            return count(for: date)
        }
        let key = storageKey(for: date)
        var buckets = Set((defaults.string(forKey: key) ?? "")
            .split(separator: ",")
            .compactMap { Int64($0) })
        buckets.insert(Int64(date.timeIntervalSince1970 / 60))
        let encoded = buckets.sorted().map(String.init).joined(separator: ",")
        defaults.set(encoded, forKey: key)
        return buckets.count
    }

    func count(for date: Date) -> Int {
        let encoded = defaults.string(forKey: storageKey(for: date)) ?? ""
        return Set(encoded.split(separator: ",").compactMap { Int64($0) }).count
    }

    func saveDailySteps(_ steps: Int, at date: Date) {
        defaults.set(max(0, steps), forKey: dailyStepsKey(for: date))
    }

    func dailySteps(at date: Date) -> Int? {
        guard defaults.object(forKey: dailyStepsKey(for: date)) != nil else { return nil }
        return defaults.integer(forKey: dailyStepsKey(for: date))
    }

    func weeklyStepTotal(endingAt date: Date) -> Int {
        let calendar = Calendar.current
        return (0..<7).reduce(0) { total, offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: date)) else {
                return total
            }
            return total + (dailySteps(at: day) ?? 0)
        }
    }

    /// Counts consecutive completed step-goal days. If today's goal is not yet
    /// complete, the streak is measured back from yesterday.
    func stepGoalStreak(goal: Int, endingAt date: Date) -> Int {
        guard goal > 0 else { return 0 }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let firstOffset = (dailySteps(at: today) ?? 0) >= goal ? 0 : 1
        var streak = 0
        for offset in firstOffset..<(firstOffset + 366) {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let steps = dailySteps(at: day), steps >= goal else { break }
            streak += 1
        }
        return streak
    }

    private var scopedKeyPrefix: String {
        accountScope == "legacy" ? keyPrefix : "\(keyPrefix).\(accountScope)"
    }

    private func dailyStepsKey(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(scopedKeyPrefix).steps.\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }

    private func storageKey(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(scopedKeyPrefix).\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }

    private static func isLegacyDayKey(_ value: String) -> Bool {
        let components = value.split(separator: "-", omittingEmptySubsequences: false)
        return components.count == 3 && components.allSatisfy { Int($0) != nil }
    }
}
/// Stores explicitly logged water intake and its adjustable target by member and
/// the iPhone's local calendar day. An absent value means "not logged", not zero consumption.
struct DailyWaterIntakeStore {
    private let defaults: UserDefaults
    private let keyPrefix: String
    private let accountScope: String

    init(
        defaults: UserDefaults = .standard,
        keyPrefix: String = "gativx.wellness.water",
        accountScope: String = "local-guest"
    ) {
        self.defaults = defaults
        self.keyPrefix = keyPrefix
        self.accountScope = accountScope
    }

    func intakeMillilitres(on date: Date) -> Int? {
        let key = storageKey(for: date)
        guard defaults.object(forKey: key) != nil else { return nil }
        let value = defaults.integer(forKey: key)
        return (0...20_000).contains(value) ? value : nil
    }

    func dailyGoalMillilitres(defaultValue: Int = 2_000) -> Int {
        let key = goalKey
        guard defaults.object(forKey: key) != nil else { return defaultValue }
        let value = defaults.integer(forKey: key)
        guard (500...5_000).contains(value), value.isMultiple(of: 250) else {
            return defaultValue
        }
        return value
    }

    @discardableResult
    func saveDailyGoalMillilitres(_ value: Int) -> Bool {
        guard (500...5_000).contains(value), value.isMultiple(of: 250) else { return false }
        defaults.set(value, forKey: goalKey)
        return defaults.integer(forKey: goalKey) == value
    }

    @discardableResult
    func restoreIntakeMillilitres(_ value: Int, on date: Date) -> Bool {
        guard (0...20_000).contains(value) else { return false }
        let key = storageKey(for: date)
        // A delayed cloud response must never overwrite a locally recorded total.
        guard defaults.object(forKey: key) == nil else { return false }
        defaults.set(value, forKey: key)
        return defaults.integer(forKey: key) == value
    }

    /// Adds or corrects a logged amount in 50 ml increments. Invalid changes and
    /// totals outside 0...20,000 ml are rejected without replacing the saved value.
    @discardableResult
    func adjust(by millilitres: Int, on date: Date) -> Int? {
        guard (-1_000...1_000).contains(millilitres),
              millilitres != 0,
              millilitres.isMultiple(of: 50) else { return nil }

        let key = storageKey(for: date)
        let current: Int
        if defaults.object(forKey: key) == nil {
            current = 0
        } else {
            let stored = defaults.integer(forKey: key)
            guard (0...20_000).contains(stored) else { return nil }
            current = stored
        }

        let updated = current + millilitres
        guard (0...20_000).contains(updated) else { return nil }
        defaults.set(updated, forKey: key)
        guard defaults.integer(forKey: key) == updated else { return nil }
        return updated
    }

    private var goalKey: String {
        "\(keyPrefix).\(accountScope).goal"
    }

    private func storageKey(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(keyPrefix).\(accountScope).\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }
}
