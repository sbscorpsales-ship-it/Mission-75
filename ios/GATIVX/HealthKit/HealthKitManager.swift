import Foundation
import HealthKit
import Security
import Combine

struct HealthKitMeasurementSample: Codable {
    let metricKey: String
    let numericValue: Double?
    let textValue: String?
    let unit: String
    let measuredAt: Date
    let endedAt: Date
    let source: String
    let sourceDevice: String
    let sourceRecordID: String

    enum CodingKeys: String, CodingKey {
        case metricKey = "metric_key"
        case numericValue = "numeric_value"
        case textValue = "text_value"
        case unit
        case measuredAt = "measured_at"
        case endedAt = "ended_at"
        case source
        case sourceDevice = "source_device"
        case sourceRecordID = "source_record_id"
    }
}


/// Apple Health integration. HealthKit provides the all-source daily aggregate;
/// Core Motion remains a separate iPhone-only live reading.
@MainActor
final class HealthKitManager: ObservableObject {
    @Published private(set) var todaySteps: Int?
    @Published private(set) var lastStepSync: Date?
    @Published private(set) var stepSourceBreakdown = "Not queried"
    @Published private(set) var watchCompanionSyncStatus = "Watch / companion app: Apple Health is not connected yet."
    @Published private(set) var todayActiveEnergyKcal: Int?
    @Published private(set) var activeEnergyReadStatus = "No current-day active-energy query has run."
    @Published private(set) var todayWalkingRunningDistanceKm: Double?
    @Published private(set) var todayExerciseMinutes: Int?
    @Published private(set) var todayAverageHeartRateBPM: Int?
    @Published private(set) var latestWeightKg: Double?
    @Published private(set) var isAvailable = HKHealthStore.isHealthDataAvailable()

    /// Reads the entitlement embedded in the running code signature, not just the source .entitlements file.
    private var hasHealthKitEntitlement: Bool {
        guard let task = SecTaskCreateFromSelf(kCFAllocatorDefault) else { return false }
        let value = SecTaskCopyValueForEntitlement(
            task, "com.apple.developer.healthkit" as CFString, nil
        )
        return (value as? NSNumber)?.boolValue == true
    }
    @Published private(set) var isRefreshing = false
    private var accountGeneration = UUID()
    @Published private(set) var hasRequestedAccess = UserDefaults.standard.bool(forKey: "gativx.healthkit.connectionRequested")
    @Published private(set) var isActiveForCurrentAccount = false
    @Published private(set) var lastRefresh: Date?
    @Published private(set) var statusMessage = "Apple Health is not connected."
    var onDailyTotal: ((Date, Int) -> Void)?
    var onActiveEnergy: ((Date, Int) -> Void)?
    var onMeasuredSamples: (([HealthKitMeasurementSample]) -> Void)?
    var onSourceStatus: ((String, String?) -> Void)?

    private let store = HKHealthStore()
    private let connectionRequestedKey = "gativx.healthkit.connectionRequested"
    private let connectionAccountKey = "gativx.healthkit.connectionAccountID"

    var connectedAccountID: String? {
        UserDefaults.standard.string(forKey: connectionAccountKey)
    }

    /// HealthKit intentionally hides read authorization decisions. Report the
    /// real workout-write authorization separately; a completed request is not
    /// proof that read access was granted.
    var authorizationSummary: String {
        guard isAvailable else { return "Apple Health is unavailable on this iPhone." }
        guard isActiveForCurrentAccount else { return "Apple Health has not been connected for this GATIVX account." }
        let writeStatus: String
        switch store.authorizationStatus(for: HKObjectType.workoutType()) {
        case .sharingAuthorized: writeStatus = "Workout write access: allowed."
        case .sharingDenied: writeStatus = "Workout write access: denied."
        case .notDetermined: writeStatus = "Workout write access: not determined."
        @unknown default: writeStatus = "Workout write access: unknown."
        }
        return "HealthKit request completed for this account. \(writeStatus) iOS does not reveal per-type read permission; a blank reading can mean no samples or read access not granted."
    }

    func isConnected(to accountID: String?, isSignedIn: Bool) -> Bool {
        hasRequestedAccess && GATIVXAccountBinding.matches(
            storedAccountID: connectedAccountID,
            currentAccountID: accountID,
            isSignedIn: isSignedIn
        )
    }

    static func isCurrentAuthorizationRequest(requestGeneration: UUID, currentGeneration: UUID) -> Bool {
        requestGeneration == currentGeneration
    }
    private let stepType = HKObjectType.quantityType(forIdentifier: .stepCount)!
    private let energyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!
    private let distanceType = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!
    private let exerciseType = HKObjectType.quantityType(forIdentifier: .appleExerciseTime)!
    private let heartRateType = HKObjectType.quantityType(forIdentifier: .heartRate)!
    private let bodyMassType = HKObjectType.quantityType(forIdentifier: .bodyMass)!
    private var observers: [HKObserverQuery] = []
    private var refreshAgain = false
    private var pendingCompletions: [() -> Void] = []

    private let workoutOutbox = HealthKitWorkoutOutboxStore()
    @Published private(set) var pendingWorkoutExportCount = 0
    @Published private(set) var isWorkoutOutboxReadable = true
    private var isRetryingWorkoutOutbox = false

    private func loadPendingWorkouts() -> [PendingHealthWorkout]? {
        do {
            let items = try workoutOutbox.load()
            isWorkoutOutboxReadable = true
            pendingWorkoutExportCount = isActiveForCurrentAccount
                ? items.filter { $0.ownerID == connectedAccountID }.count
                : 0
            return items
        } catch {
            isWorkoutOutboxReadable = false
            statusMessage = "Apple Health export queue could not be read. Pending exports are unknown; original data was preserved."
            return nil
        }
    }

    /// Return the canonical persisted revision. A retry request may be merged into
    /// an existing queue item, in which case its original revision ID must be used
    /// for acknowledgement rather than the newly-created request's revision.
    private func enqueueWorkout(_ item: PendingHealthWorkout) -> PendingHealthWorkout? {
        do {
            let items = try workoutOutbox.enqueue(item)
            isWorkoutOutboxReadable = true
            pendingWorkoutExportCount = isActiveForCurrentAccount
                ? items.filter { $0.ownerID == connectedAccountID }.count
                : 0
            return items.first { $0.id == item.id && $0.ownerID == item.ownerID }
        } catch {
            isWorkoutOutboxReadable = false
            statusMessage = "Apple Health export could not be queued safely: \(error.localizedDescription)"
            return nil
        }
    }

    @discardableResult
    private func acknowledgeWorkout(_ item: PendingHealthWorkout) -> Bool {
        do {
            let remaining = try workoutOutbox.acknowledge(item)
            isWorkoutOutboxReadable = true
            pendingWorkoutExportCount = isActiveForCurrentAccount
                ? remaining.filter { $0.ownerID == connectedAccountID }.count
                : 0
            return true
        } catch {
            isWorkoutOutboxReadable = false
            statusMessage = "Apple Health export acknowledgement could not be verified. Original queue data was preserved."
            return false
        }
    }

    func retryPendingWorkoutExports() {
        guard isActiveForCurrentAccount, !isRetryingWorkoutOutbox, isAvailable else { return }
        guard let allItems = loadPendingWorkouts() else { return }
        let items = allItems.filter { $0.ownerID == connectedAccountID }
        guard !items.isEmpty else { return }
        isRetryingWorkoutOutbox = true
        retryNextWorkout(items, index: 0)
    }

    private func retryNextWorkout(_ items: [PendingHealthWorkout], index: Int) {
        guard index < items.count else {
            isRetryingWorkoutOutbox = false
            return
        }
        let item = items[index]
        saveActivityWorkout(id: item.id, ownerID: item.ownerID, activity: item.activity, startedAt: item.startedAt,
                            finishedAt: item.finishedAt, steps: item.steps,
                            distanceMeters: item.distanceMeters) { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                switch result {
                case .success:
                    self.statusMessage = "Apple Health confirmed a queued GATIVX workout export."
                case .failure(let error):
                    // Keep the item queued for retry and surface the actual HealthKit
                    // failure instead of silently discarding it during background retry.
                    self.statusMessage = "Apple Health export remains pending: " + error.localizedDescription
                }
                self.retryNextWorkout(items, index: index + 1)
            }
        }
    }

    func resumeIfPreviouslyConnected(for accountID: String?, isSignedIn: Bool) {
        guard isConnected(to: accountID, isSignedIn: isSignedIn) else {
            if !isAvailable {
                onSourceStatus?("unavailable", "HealthKit is unavailable on this device.")
            } else if !hasHealthKitEntitlement {
                onSourceStatus?("unavailable", "HealthKit entitlement inactive on this build: com.apple.developer.healthkit is absent from the running code signature.")
            } else if isSignedIn {
                onSourceStatus?("permission_needed", "Apple Health has not been connected for this GATIVX account.")
            }
            pauseForAccountChange()
            return
        }
        guard isAvailable else {
            isActiveForCurrentAccount = false
            statusMessage = "Apple Health is unavailable on this iPhone."
            onSourceStatus?("unavailable", "HealthKit is unavailable on this device.")
            return
        }
        guard hasHealthKitEntitlement else {
            isActiveForCurrentAccount = false
            statusMessage = "HealthKit entitlement is inactive on this build."
            onSourceStatus?("unavailable", "HealthKit entitlement inactive on this build: com.apple.developer.healthkit is absent from the running code signature.")
            return
        }
        isActiveForCurrentAccount = true
        _ = loadPendingWorkouts()
        startObserving()
        refreshTodaySteps()
        refreshTodayEnergy()
        refreshTodayMetrics()
        refreshLatestWeight()
        refreshExtendedMeasurements()
        retryPendingWorkoutExports()
    }

    func requestReadAccessAndStart(for accountID: String?, isSignedIn: Bool) {
        guard !isSignedIn || accountID != nil else {
            statusMessage = "The signed-in GATIVX account could not be verified. Sign in again before connecting Apple Health."
            onSourceStatus?("permission_needed", "The current signed-in account could not be verified for HealthKit.")
            return
        }
        guard isAvailable else {
            statusMessage = "Apple Health is unavailable on this iPhone."
            onSourceStatus?("unavailable", "HealthKit is unavailable on this device.")
            return
        }
        guard hasHealthKitEntitlement else {
            statusMessage = "HealthKit entitlement is inactive on this build. Install a correctly signed TestFlight or developer build."
            onSourceStatus?("unavailable", "HealthKit entitlement inactive on this build: com.apple.developer.healthkit is absent from the running code signature.")
            return
        }
        onSourceStatus?("permission_needed", "Waiting for the member to complete HealthKit authorization on this signed build.")
        let requestedAccountID = isSignedIn ? accountID : nil
        if connectedAccountID != requestedAccountID {
            pauseForAccountChange()
        }
        // A permission sheet can remain open while the member signs out or switches
        // accounts. Only the account context that initiated this request may activate
        // HealthKit when iOS returns its authorization callback.
        let requestGeneration = accountGeneration
        // Ask for workout and measured-distance write access when the member connects,
        // rather than surprising them with a second permission sheet only after a walk.
        // HealthKit does not disclose whether read or write access was individually denied.
        let workoutType = HKObjectType.workoutType()
        let shareTypes: Set<HKSampleType> = [workoutType, distanceType]
        let extendedReadTypes = Set<HKObjectType>([
            HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .oxygenSaturation) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .respiratoryRate) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .bodyTemperature) as HKObjectType?,
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis) as HKObjectType?
        ].compactMap { $0 })
        let readTypes = Set<HKObjectType>([
            stepType, energyType, distanceType, exerciseType, heartRateType, bodyMassType, workoutType
        ]).union(extendedReadTypes)
        store.requestAuthorization(toShare: shareTypes, read: readTypes) { [weak self] _, error in
            Task { @MainActor in
                guard let self else { return }
                guard Self.isCurrentAuthorizationRequest(
                    requestGeneration: requestGeneration,
                    currentGeneration: self.accountGeneration
                ) else { return }
                if let error {
                    self.statusMessage = "Health permission request failed: \(error.localizedDescription)"
                    self.onSourceStatus?("permission_needed", "HealthKit authorization did not complete. Check the app's Health permissions and verify that this build is signed with the HealthKit entitlement. \(error.localizedDescription)")
                    return
                }
                UserDefaults.standard.set(true, forKey: self.connectionRequestedKey)
                if isSignedIn, let accountID {
                    UserDefaults.standard.set(accountID, forKey: self.connectionAccountKey)
                } else {
                    UserDefaults.standard.removeObject(forKey: self.connectionAccountKey)
                }
                self.hasRequestedAccess = true
                self.isActiveForCurrentAccount = true
                _ = self.loadPendingWorkouts()
                self.statusMessage = "Apple Health is connected for this GATIVX account. Checking measured health data…"
                self.startObserving()
                self.refreshTodaySteps()
                self.refreshTodayEnergy()
                self.refreshTodayMetrics()
                self.refreshLatestWeight()
                self.refreshExtendedMeasurements()
                self.retryPendingWorkoutExports()
            }
        }
    }


    /// Import measured Apple Health samples for account-scoped sync. Empty and
    /// unavailable types are omitted; no health values are inferred or fabricated.
    func refreshExtendedMeasurements(days: Int = 30) {
        guard isAvailable else {
            onSourceStatus?("unavailable", "HealthKit is unavailable on this device.")
            return
        }
        guard hasHealthKitEntitlement else {
            onSourceStatus?("unavailable", "HealthKit entitlement inactive on this build: com.apple.developer.healthkit is absent from the running code signature.")
            return
        }
        guard isActiveForCurrentAccount else {
            onSourceStatus?("permission_needed", "Connect HealthKit to the currently signed-in GATIVX account.")
            return
        }
        let generation = accountGeneration
        let start = Calendar.current.date(byAdding: .day, value: -max(1, min(days, 365)), to: Date()) ?? Date()
        Task { @MainActor in
            var records: [HealthKitMeasurementSample] = []
            let quantitySpecs: [(HKQuantityTypeIdentifier, String, HKUnit, String)] = [
                (.heartRate, "heart_rate", HKUnit.count().unitDivided(by: .minute()), "count/min"),
                (.appleExerciseTime, "exercise_minutes", .minute(), "min"),
                (.distanceWalkingRunning, "walking_running_distance", .meter(), "m"),
                (.bodyMass, "weight", .gramUnit(with: .kilo), "kg"),
                (.bloodPressureSystolic, "blood_pressure_systolic", .millimeterOfMercury(), "mmHg"),
                (.bloodPressureDiastolic, "blood_pressure_diastolic", .millimeterOfMercury(), "mmHg"),
                (.oxygenSaturation, "oxygen_saturation", .percent(), "percent"),
                (.heartRateVariabilitySDNN, "heart_rate_variability_sdnn", .secondUnit(with: .milli), "ms"),
                (.respiratoryRate, "respiratory_rate", HKUnit.count().unitDivided(by: .minute()), "count/min"),
                (.bodyTemperature, "body_temperature", .degreeCelsius(), "degC")
            ]
            let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
            for (identifier, key, unit, unitLabel) in quantitySpecs {
                guard self.isActiveForCurrentAccount, self.accountGeneration == generation,
                      let type = HKObjectType.quantityType(forIdentifier: identifier) else { return }
                let samples = await self.fetchSamples(type: type, predicate: predicate)
                guard self.isActiveForCurrentAccount, self.accountGeneration == generation else { return }
                for sample in samples {
                    guard let quantity = sample as? HKQuantitySample else { continue }
                    var value = quantity.quantity.doubleValue(for: unit)
                    if identifier == .oxygenSaturation { value *= 100 }
                    guard value.isFinite else { continue }
                    let sourceDevice = [
                        sample.device?.manufacturer, sample.device?.model, sample.device?.name,
                        sample.sourceRevision.source.name
                    ].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
                    records.append(HealthKitMeasurementSample(
                        metricKey: key, numericValue: value, textValue: nil,
                        unit: unitLabel,
                        measuredAt: sample.startDate, endedAt: sample.endDate,
                        source: sample.sourceRevision.source.name,
                        sourceDevice: sourceDevice.isEmpty ? "Apple Health device" : sourceDevice,
                        sourceRecordID: sample.uuid.uuidString
                    ))
                }
            }
            if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
                let sleepSamples = await self.fetchSamples(type: sleepType, predicate: predicate)
                guard self.isActiveForCurrentAccount, self.accountGeneration == generation else { return }
                for sample in sleepSamples {
                    guard let sleep = sample as? HKCategorySample else { continue }
                    let stage: String
                    switch sleep.value {
                    case HKCategoryValueSleepAnalysis.inBed.rawValue: stage = "in_bed"
                    case HKCategoryValueSleepAnalysis.awake.rawValue: stage = "awake"
                    case HKCategoryValueSleepAnalysis.asleepCore.rawValue: stage = "core"
                    case HKCategoryValueSleepAnalysis.asleepDeep.rawValue: stage = "deep"
                    case HKCategoryValueSleepAnalysis.asleepREM.rawValue: stage = "rem"
                    case HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue: stage = "asleep_unspecified"
                    default: stage = "unknown_\(sleep.value)"
                    }
                    let sourceDevice = [
                        sleep.device?.manufacturer, sleep.device?.model, sleep.device?.name,
                        sleep.sourceRevision.source.name
                    ].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
                    records.append(HealthKitMeasurementSample(
                        metricKey: "sleep_stage", numericValue: nil, textValue: stage, unit: "stage",
                        measuredAt: sample.startDate, endedAt: sample.endDate,
                        source: sample.sourceRevision.source.name,
                        sourceDevice: sourceDevice.isEmpty ? "Apple Health device" : sourceDevice,
                        sourceRecordID: sample.uuid.uuidString
                    ))
                }
            }
            guard self.isActiveForCurrentAccount, self.accountGeneration == generation else { return }
            self.onMeasuredSamples?(records)
            self.onSourceStatus?(
                records.isEmpty ? "no_data" : "ready",
                records.isEmpty
                    ? "HealthKit is available and connected, but no samples were returned. iOS does not disclose per-type read denial."
                    : "Measured HealthKit samples were read for sync."
            )
        }
    }

    private func fetchSamples(type: HKSampleType, predicate: NSPredicate) async -> [HKSample] {
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                continuation.resume(returning: samples ?? [])
            }
            store.execute(query)
        }
    }

    /// Read today's authoritative, HealthKit-deduplicated aggregate directly.
    /// The local calendar boundary follows the iPhone's current timezone.
    func refreshTodaySteps(onComplete: (() -> Void)? = nil) {
        guard isActiveForCurrentAccount, isAvailable else { onComplete?(); return }
        let generation = accountGeneration
        let now = Date()
        let start = Calendar.current.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)
        let query = HKStatisticsQuery(quantityType: stepType, quantitySamplePredicate: predicate, options: .cumulativeSum) { [weak self] _, statistics, error in
            Task { @MainActor in
                guard let self, self.isActiveForCurrentAccount, self.accountGeneration == generation else { onComplete?(); return }
                if let error {
                    self.statusMessage = "Apple Health step read failed: " + error.localizedDescription
                    onComplete?()
                    return
                }
                self.todaySteps = statistics?.sumQuantity().map { max(0, Int($0.doubleValue(for: .count()).rounded())) }
                if let measuredSteps = self.todaySteps {
                    // Reuse the account-checked, durable cloud sync callback used by historical imports.
                    // The callback captures and rechecks the signed-in account before uploading.
                    self.onDailyTotal?(start, measuredSteps)
                }
                self.lastStepSync = Date()
                self.lastRefresh = self.lastStepSync
                self.statusMessage = self.todaySteps.map { "Today's Apple Health all-source step total: \($0.formatted())" } ?? "No measured Apple Health steps are available today. No zero has been assumed."
                self.refreshStepSourceDiagnostics(start: start, end: now, generation: generation)
                onComplete?()
            }
        }
        store.execute(query)
    }

    /// Diagnostic-only raw sample sums by source. These may overlap and are NOT
    /// added together; today's ring always uses the deduplicated HKStatisticsQuery.
    private func refreshStepSourceDiagnostics(start: Date, end: Date, generation: UUID) {
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let query = HKSampleQuery(sampleType: stepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { [weak self] _, samples, error in
            Task { @MainActor in
                guard let self, self.isActiveForCurrentAccount, self.accountGeneration == generation else { return }
                guard error == nil, let samples = samples as? [HKQuantitySample] else { self.stepSourceBreakdown = "Source detail unavailable"; return }
                let grouped = Dictionary(grouping: samples, by: { $0.sourceRevision.source.name })
                let watchNames = samples.compactMap { sample -> String? in
                    let product = sample.sourceRevision.productType ?? ""
                    let name = sample.sourceRevision.source.name
                    let lower = (name + " " + product).lowercased()
                    let isWatch = product.hasPrefix("Watch") || ["watch", "garmin", "fitbit", "polar", "wear", "samsung", "whoop"].contains { lower.contains($0) }
                    return isWatch ? name : nil
                }
                let uniqueWatchNames = Array(Set(watchNames)).sorted()
                self.watchCompanionSyncStatus = uniqueWatchNames.isEmpty
                    ? "Watch / companion app: watch data has not yet landed in HealthKit today."
                    : "Watch / companion app synced via Apple HealthKit (\(uniqueWatchNames.joined(separator: ", ")))."
                let sourceText = grouped.keys.sorted().map { name in
                    let raw = grouped[name, default: []].reduce(0) { $0 + $1.quantity.doubleValue(for: .count()) }
                    return "\(name): \(Int(raw.rounded()).formatted()) raw sample steps"
                }.joined(separator: " · ")
                self.stepSourceBreakdown = (sourceText.isEmpty ? "No source samples returned" : sourceText) + " · " + self.watchCompanionSyncStatus
            }
        }
        store.execute(query)
    }

    /// Import measured daily aggregates for the requested local-calendar window.
    /// Empty days are skipped rather than uploaded as fabricated zero values.
    func refreshRecentDays(days: Int = 30, onComplete: (() -> Void)? = nil) {
        guard isActiveForCurrentAccount, isAvailable else {
            onComplete?()
            return
        }
        let generation = accountGeneration
        if let onComplete { pendingCompletions.append(onComplete) }
        guard !isRefreshing else { refreshAgain = true; return }

        isRefreshing = true
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let safeDays = max(1, min(days, 365))
        guard let start = calendar.date(byAdding: .day, value: -(safeDays - 1), to: today) else {
            isRefreshing = false
            let completions = pendingCompletions
            pendingCompletions.removeAll()
            completions.forEach { $0() }
            statusMessage = "Could not calculate the Apple Health import date range."
            return
        }
        let end = Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let query = HKStatisticsCollectionQuery(
            quantityType: stepType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum,
            anchorDate: today,
            intervalComponents: DateComponents(day: 1)
        )
        query.initialResultsHandler = { [weak self] _, collection, error in
            Task { @MainActor in
                guard let self else { onComplete?(); return }
                guard self.isActiveForCurrentAccount, self.accountGeneration == generation else { return }
                defer {
                    // Account changes invalidate and complete the previous query
                    // queue. Only the still-current generation may finish this
                    // refresh or start a queued follow-up.
                    if self.accountGeneration == generation {
                        self.isRefreshing = false
                        let completions = self.pendingCompletions
                        self.pendingCompletions.removeAll()
                        completions.forEach { $0() }
                        if self.refreshAgain {
                            self.refreshAgain = false
                            self.refreshRecentDays(days: safeDays)
                        }
                    }
                }
                if let error {
                    self.statusMessage = "Apple Health read failed: \(error.localizedDescription)"
                    return
                }
                guard let collection else {
                    self.todaySteps = nil
                    self.lastRefresh = Date()
                    self.statusMessage = "Apple Health returned no daily statistics. No zero has been assumed."
                    return
                }

                self.todaySteps = nil
                var importedDays = 0
                collection.enumerateStatistics(from: start, to: end) { statistics, _ in
                    guard let quantity = statistics.sumQuantity() else { return }
                    let total = max(0, Int(quantity.doubleValue(for: .count()).rounded()))
                    importedDays += 1
                    if calendar.isDate(statistics.startDate, inSameDayAs: today) {
                        self.todaySteps = total
                    }
                    self.onDailyTotal?(statistics.startDate, total)
                }
                if self.todaySteps == nil {
                    self.lastRefresh = Date()
                    self.statusMessage = importedDays == 0
                        ? "No step samples returned for the requested period. No zero has been assumed."
                        : "Historical Apple Health totals imported; no measured steps are available today."
                } else {
                    self.lastRefresh = Date()
                    self.statusMessage = "Imported measured Apple Health steps for \(importedDays) day(s), including today's total."
                }
            }
        }
        store.execute(query)
    }

    func refreshTodayEnergy(onComplete: (() -> Void)? = nil) {
        guard isActiveForCurrentAccount, isAvailable else {
            todayActiveEnergyKcal = nil
            activeEnergyReadStatus = isAvailable
                ? "Apple Health is not connected for this GATIVX account."
                : "Apple Health is unavailable on this iPhone."
            onComplete?()
            return
        }
        let generation = accountGeneration
        let now = Date()
        let start = Calendar.current.startOfDay(for: now)
        // Clear prior data so a failed or denied query cannot display a stale value.
        todayActiveEnergyKcal = nil
        activeEnergyReadStatus = "Reading measured Apple Health active energy…"
        let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)
        let query = HKStatisticsQuery(quantityType: energyType, quantitySamplePredicate: predicate, options: .cumulativeSum) { [weak self] _, statistics, error in
            Task { @MainActor in
                guard let self else { onComplete?(); return }
                guard self.isActiveForCurrentAccount, self.accountGeneration == generation else { onComplete?(); return }
                if let error {
                    self.todayActiveEnergyKcal = nil
                    self.activeEnergyReadStatus = Self.isHealthKitAuthorizationDenied(error)
                        ? "Permission denied: Apple Health active-energy read access was denied."
                        : "Query error: Apple Health active-energy read failed: " + error.localizedDescription
                    self.statusMessage = self.activeEnergyReadStatus
                    NSLog("GATIVX HealthKit activeEnergyBurned query failed: %@", error.localizedDescription)
                    onComplete?()
                    return
                }
                guard let quantity = statistics?.sumQuantity() else {
                    self.todayActiveEnergyKcal = nil
                    self.activeEnergyReadStatus = "No measured active-energy samples were returned today. This is not a measured zero."
                    self.lastRefresh = Date()
                    onComplete?()
                    return
                }
                let rawKcal = quantity.doubleValue(for: .kilocalorie())
                guard rawKcal.isFinite, rawKcal >= 0 else {
                    self.todayActiveEnergyKcal = nil
                    self.activeEnergyReadStatus = "Apple Health returned an invalid active-energy value; it was not displayed."
                    NSLog("GATIVX HealthKit activeEnergyBurned returned invalid kcal: %f", rawKcal)
                    onComplete?()
                    return
                }
                let total = Int(rawKcal.rounded())
                self.todayActiveEnergyKcal = total
                self.activeEnergyReadStatus = total == 0
                    ? "Apple Health returned a measured zero active-energy total today."
                    : "Apple Health measured today's active energy: \(total.formatted()) kcal."
                self.lastRefresh = Date()
                self.onActiveEnergy?(start, total)
                onComplete?()
            }
        }
        store.execute(query)
    }

    private static func isHealthKitAuthorizationDenied(_ error: Error) -> Bool {
        let value = error as NSError
        return value.domain == HKErrorDomain && value.code == HKError.Code.errorAuthorizationDenied.rawValue
    }

    /// Read measured daily distance, exercise minutes and average heart rate.
    /// Missing HealthKit samples remain nil; the dashboard must not invent values.
    func refreshTodayMetrics(onComplete: (() -> Void)? = nil) {
        guard isActiveForCurrentAccount, isAvailable else {
            onComplete?()
            return
        }
        let generation = accountGeneration
        // Clear prior readings before querying. A failed or denied read must not
        // leave yesterday's successful value looking like a current measurement.
        todayWalkingRunningDistanceKm = nil
        todayExerciseMinutes = nil
        todayAverageHeartRateBPM = nil
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let group = DispatchGroup()

        group.enter()
        let distanceQuery = HKStatisticsQuery(quantityType: distanceType, quantitySamplePredicate: predicate, options: .cumulativeSum) { [weak self] _, statistics, error in
            Task { @MainActor in
                guard let self, self.isActiveForCurrentAccount, self.accountGeneration == generation else {
                    group.leave()
                    return
                }
                if error == nil {
                    self.todayWalkingRunningDistanceKm = statistics?.sumQuantity().map { $0.doubleValue(for: .meter()) / 1000 }
                }
                group.leave()
            }
        }
        store.execute(distanceQuery)

        group.enter()
        let exerciseQuery = HKStatisticsQuery(quantityType: exerciseType, quantitySamplePredicate: predicate, options: .cumulativeSum) { [weak self] _, statistics, error in
            Task { @MainActor in
                guard let self, self.isActiveForCurrentAccount, self.accountGeneration == generation else {
                    group.leave()
                    return
                }
                if error == nil {
                    self.todayExerciseMinutes = statistics?.sumQuantity().map { Int($0.doubleValue(for: .minute()).rounded()) }
                }
                group.leave()
            }
        }
        store.execute(exerciseQuery)

        group.enter()
        let heartRateQuery = HKStatisticsQuery(quantityType: heartRateType, quantitySamplePredicate: predicate, options: .discreteAverage) { [weak self] _, statistics, error in
            Task { @MainActor in
                guard let self, self.isActiveForCurrentAccount, self.accountGeneration == generation else {
                    group.leave()
                    return
                }
                if error == nil {
                    self.todayAverageHeartRateBPM = statistics?.averageQuantity().map {
                        Int($0.doubleValue(for: HKUnit.count().unitDivided(by: .minute())).rounded())
                    }
                }
                group.leave()
            }
        }
        store.execute(heartRateQuery)

        group.notify(queue: .main) { onComplete?() }
    }

    /// Read the newest measured body-mass sample. Missing values remain nil.
    func refreshLatestWeight(onComplete: (() -> Void)? = nil) {
        guard isActiveForCurrentAccount, isAvailable else { onComplete?(); return }
        let generation = accountGeneration
        latestWeightKg = nil
        let query = HKSampleQuery(sampleType: bodyMassType, predicate: nil, limit: 1,
            sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { [weak self] _, samples, error in
            Task { @MainActor in
                guard let self, self.isActiveForCurrentAccount, self.accountGeneration == generation else { onComplete?(); return }
                if error == nil, let sample = samples?.first as? HKQuantitySample {
                    let kilograms = sample.quantity.doubleValue(for: .gramUnit(with: .kilo))
                    self.latestWeightKg = kilograms.isFinite && kilograms > 0 ? kilograms : nil
                }
                onComplete?()
            }
        }
        store.execute(query)
    }

    func startObserving() {
        guard observers.isEmpty, isAvailable else { return }
        // Observe every quantity shown on the dashboard so each metric can
        // refresh independently when HealthKit reports a change.
        for type in [stepType, energyType, distanceType, exerciseType, heartRateType, bodyMassType] {
            let observedType = type
            let query = HKObserverQuery(sampleType: observedType, predicate: nil) { [weak self] _, completion, error in
                guard let self else { completion(); return }
                guard error == nil else { completion(); return }
                Task { @MainActor in
                    switch observedType.identifier {
                    case HKQuantityTypeIdentifier.stepCount.rawValue:
                        self.refreshTodaySteps(onComplete: completion)
                    case HKQuantityTypeIdentifier.activeEnergyBurned.rawValue:
                        self.refreshTodayEnergy(onComplete: completion)
                    case HKQuantityTypeIdentifier.bodyMass.rawValue:
                        self.refreshLatestWeight(onComplete: completion)
                    default:
                        self.refreshTodayMetrics(onComplete: completion)
                    }
                }
            }
            observers.append(query)
            store.execute(query)
            store.enableBackgroundDelivery(for: observedType, frequency: .immediate) { [weak self] success, error in
                Task { @MainActor in
                    if let error { self?.statusMessage = "Apple Health background refresh unavailable: \(error.localizedDescription)" }
                    else if success { self?.statusMessage = "Apple Health background updates enabled where supported. iOS may batch step updates to at most hourly; opening GATIVX refreshes the totals." }
                }
            }
        }
    }

    func refreshOnForeground() {
        guard isActiveForCurrentAccount else { return }
        refreshTodaySteps()
        refreshTodayEnergy()
        refreshTodayMetrics()
        refreshLatestWeight()
        refreshExtendedMeasurements()
    }

    /// Export one completed activity to Apple Health. The GATIVX local record is saved first,
    /// so HealthKit permission or signing failures never discard the member's activity.
    func saveActivityWorkout(
        id: UUID,
        ownerID: String?,
        activity: String,
        startedAt: Date,
        finishedAt: Date,
        steps: Int?,
        distanceMeters: Double?,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        let requested = PendingHealthWorkout(id: id, ownerID: ownerID, activity: activity, startedAt: startedAt,
                                               finishedAt: finishedAt, steps: steps, distanceMeters: distanceMeters)
        guard let pending = enqueueWorkout(requested) else {
            completion(.failure(NSError(domain: "GATIVXHealthKit", code: 3,
                userInfo: [NSLocalizedDescriptionKey: "The Apple Health export could not be safely queued. The local activity remains saved."])))
            return
        }
        guard isActiveForCurrentAccount, ownerID == connectedAccountID else {
            let message = "Connect Apple Health for the GATIVX account that recorded this activity. The export remains queued."
            statusMessage = message
            completion(.failure(NSError(domain: "GATIVXHealthKit", code: 9,
                userInfo: [NSLocalizedDescriptionKey: message])))
            return
        }
        guard isAvailable else {
            completion(.failure(NSError(domain: "GATIVXHealthKit", code: 1, userInfo: [NSLocalizedDescriptionKey: "Apple Health is unavailable on this iPhone."])))
            return
        }
        let workoutType = HKObjectType.workoutType()
        // The builder writes the workout plus its measured distance sample.
        let shareTypes: Set<HKSampleType> = [workoutType, distanceType]
        // Request workout read access as well as write access so the stable
        // sync identifier can be checked before attempting an export retry.
        let extendedReadTypes = Set<HKObjectType>([
            HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .oxygenSaturation) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .respiratoryRate) as HKObjectType?,
            HKObjectType.quantityType(forIdentifier: .bodyTemperature) as HKObjectType?,
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis) as HKObjectType?
        ].compactMap { $0 })
        let readTypes = Set<HKObjectType>([
            stepType, energyType, distanceType, exerciseType, heartRateType, bodyMassType, workoutType
        ]).union(extendedReadTypes)
        store.requestAuthorization(toShare: shareTypes, read: readTypes) { [weak self] _, error in
            guard let self else { return }
            if let error { DispatchQueue.main.async { completion(.failure(error)) }; return }
            let syncID = ownerID.map { "gativx.activity.\($0).\(id.uuidString)" } ?? "gativx.activity.\(id.uuidString)"
            let syncPredicate = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [syncID])
            let existing = HKSampleQuery(sampleType: workoutType, predicate: syncPredicate, limit: 1, sortDescriptors: nil) { [weak self] _, samples, queryError in
                guard let self else { return }
                if let queryError { DispatchQueue.main.async { completion(.failure(queryError)) }; return }
                if samples?.isEmpty == false {
                    DispatchQueue.main.async {
                        if self.acknowledgeWorkout(pending) {
                            completion(.success(()))
                        } else {
                            completion(.failure(NSError(
                                domain: "GATIVXHealthKit",
                                code: 7,
                                userInfo: [NSLocalizedDescriptionKey: "The workout already exists in Apple Health, but its export queue could not be safely acknowledged. It will be reconciled again on retry."]
                            )))
                        }
                    }
                    return
                }

                let type: HKWorkoutActivityType
                switch activity.lowercased() {
                case "running": type = .running
                case "hiking": type = .hiking
                case "walking": type = .walking
                default: type = .other
                }
                let safeEnd = max(finishedAt, startedAt.addingTimeInterval(1))
                var metadata: [String: Any] = [
                    HKMetadataKeySyncIdentifier: syncID,
                    HKMetadataKeySyncVersion: 1
                ]
                // Preserve unavailable measurements as unavailable. Never export a
                // synthetic zero step count when the pedometer did not provide one.
                if let steps {
                    metadata["com.paramitsolutions.gativx.measuredSteps"] = steps
                }
                let totalDistance: HKQuantity?
                if let distanceMeters, distanceMeters > 0 {
                    metadata["com.paramitsolutions.gativx.measuredDistanceMeters"] = distanceMeters
                    totalDistance = HKQuantity(unit: .meter(), doubleValue: distanceMeters)
                } else {
                    totalDistance = nil
                }
                let configuration = HKWorkoutConfiguration()
                configuration.activityType = type
                configuration.locationType = .unknown
                let builder = HKWorkoutBuilder(
                    healthStore: self.store,
                    configuration: configuration,
                    device: .local()
                )

                builder.beginCollection(withStart: startedAt) { began, beginError in
                    guard began else {
                        DispatchQueue.main.async {
                            completion(.failure(beginError ?? NSError(
                                domain: "GATIVXHealthKit",
                                code: 4,
                                userInfo: [NSLocalizedDescriptionKey: "Apple Health could not begin the workout export."]
                            )))
                        }
                        return
                    }

                    builder.addMetadata(metadata) { metadataSaved, metadataError in
                        guard metadataSaved else {
                            DispatchQueue.main.async {
                                completion(.failure(metadataError ?? NSError(
                                    domain: "GATIVXHealthKit",
                                    code: 5,
                                    userInfo: [NSLocalizedDescriptionKey: "Apple Health could not save workout metadata."]
                                )))
                            }
                            return
                        }

                        let finishCollection = {
                            builder.endCollection(withEnd: safeEnd) { ended, endError in
                                guard ended else {
                                    DispatchQueue.main.async {
                                        completion(.failure(endError ?? NSError(
                                            domain: "GATIVXHealthKit",
                                            code: 6,
                                            userInfo: [NSLocalizedDescriptionKey: "Apple Health could not finish collecting the workout."]
                                        )))
                                    }
                                    return
                                }

                                builder.finishWorkout { workout, finishError in
                                    DispatchQueue.main.async {
                                        if let finishError {
                                            completion(.failure(finishError))
                                        } else if workout != nil {
                                            if self.acknowledgeWorkout(pending) {
                                                completion(.success(()))
                                            } else {
                                                completion(.failure(NSError(
                                                    domain: "GATIVXHealthKit",
                                                    code: 8,
                                                    userInfo: [NSLocalizedDescriptionKey: "Apple Health saved the workout, but the export queue could not be safely acknowledged. The workout will be reconciled again on retry."]
                                                )))
                                            }
                                        } else {
                                            completion(.failure(NSError(
                                                domain: "GATIVXHealthKit",
                                                code: 2,
                                                userInfo: [NSLocalizedDescriptionKey: "Apple Health did not confirm saving this workout."]
                                            )))
                                        }
                                    }
                                }
                            }
                        }

                        guard let totalDistance else {
                            finishCollection()
                            return
                        }

                        let distanceSample = HKQuantitySample(
                            type: self.distanceType,
                            quantity: totalDistance,
                            start: startedAt,
                            end: safeEnd
                        )
                        builder.add([distanceSample]) { distanceSaved, distanceError in
                            guard distanceSaved else {
                                DispatchQueue.main.async {
                                    completion(.failure(distanceError ?? NSError(
                                        domain: "GATIVXHealthKit",
                                        code: 7,
                                        userInfo: [NSLocalizedDescriptionKey: "Apple Health could not save the measured workout distance."]
                                    )))
                                }
                                return
                            }
                            finishCollection()
                        }
                    }
                }
            }
            self.store.execute(existing)
        }
    }

    private func invalidateActiveQueries() {
        accountGeneration = UUID()
        isRefreshing = false
        refreshAgain = false
        let completions = pendingCompletions
        pendingCompletions.removeAll()
        completions.forEach { $0() }
    }

    func pauseForAccountChange() {
        isActiveForCurrentAccount = false
        observers.forEach { store.stop($0) }
        observers.removeAll()
        invalidateActiveQueries()
        for type in [stepType, energyType, distanceType, exerciseType, heartRateType, bodyMassType] {
            store.disableBackgroundDelivery(for: type) { _, _ in }
        }
        todaySteps = nil
        todayActiveEnergyKcal = nil
        todayWalkingRunningDistanceKm = nil
        todayExerciseMinutes = nil
        todayAverageHeartRateBPM = nil
        latestWeightKg = nil
        lastRefresh = nil
        lastStepSync = nil
        stepSourceBreakdown = "Not queried"
        pendingWorkoutExportCount = 0
        statusMessage = hasRequestedAccess
            ? "Apple Health is connected to a different GATIVX account. Connect it for this account to resume syncing."
            : "Apple Health is not connected."
    }

    func disconnect() {
        UserDefaults.standard.removeObject(forKey: connectionRequestedKey)
        UserDefaults.standard.removeObject(forKey: connectionAccountKey)
        hasRequestedAccess = false
        isActiveForCurrentAccount = false
        pendingWorkoutExportCount = 0
        observers.forEach { store.stop($0) }
        observers.removeAll()
        invalidateActiveQueries()
        // Stop background delivery for every quantity registered by startObserving().
        // Disabling only steps and energy leaves three HealthKit delivery registrations
        // active after the member disconnects GATIVX.
        for type in [stepType, energyType, distanceType, exerciseType, heartRateType, bodyMassType] {
            store.disableBackgroundDelivery(for: type) { _, _ in }
        }
        todaySteps = nil
        todayActiveEnergyKcal = nil
        todayWalkingRunningDistanceKm = nil
        todayExerciseMinutes = nil
        todayAverageHeartRateBPM = nil
        latestWeightKg = nil
        lastRefresh = nil
        lastStepSync = nil
        stepSourceBreakdown = "Not queried"
        statusMessage = "Apple Health disconnected in GATIVX."
    }
}
