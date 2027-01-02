import Foundation
import HealthKit
import Combine

/// One genuine Apple Health sample (or a HealthKit-deduplicated daily aggregate).
/// No estimated or synthetic health values are created by this type.
struct GATIVXHealthMeasurement {
    let metricKey: String
    let metricType: String
    let numericValue: Double?
    let textValue: String?
    let unit: String
    let measuredAt: Date
    let endedAt: Date?
    let sourceRecordID: String
    let sourceDevice: String
}

private struct GATIVXQuantityMetric {
    let identifier: HKQuantityTypeIdentifier
    let metricKey: String
    let metricType: String
    let unit: HKUnit
    let unitLabel: String
}

enum HealthKitQueryOutcome<Element> {
    case samples([Element])
    case empty
    case error(NSError)
}

struct HealthKitMetricQueryState: Codable {
    let state: String
    let sampleCount: Int
    let errorDomain: String?
    let errorCode: Int?
    let message: String?
    let updatedAt: Date
}

@MainActor
final class HealthKitManager: ObservableObject {
    @Published private(set) var todaySteps: Int?
    @Published private(set) var todayActiveEnergyKcal: Int?
    @Published private(set) var todayHeartPoints: Int?
    @Published private(set) var isAvailable = HKHealthStore.isHealthDataAvailable()
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastRefresh: Date?
    @Published private(set) var statusMessage = "Apple Health is not connected."
    @Published private(set) var metricQueryStates: [String: HealthKitMetricQueryState] = [:]
    @Published private(set) var latestHeartRateBPM: Double?

    var onQueryStates: (([String: HealthKitMetricQueryState]) -> Void)?
    var onDailyTotal: ((Date, Int) -> Void)?
    var onActiveEnergy: ((Date, Int) -> Void)?
    var onMeasurements: (([GATIVXHealthMeasurement]) -> Void)?

    private let store = HKHealthStore()
    private let connectionRequestedKey = "gativx.healthkit.connectionRequested"
    private let connectionRevokedKey = "gativx.healthkit.connectionRevoked"
    private let stepType = HKObjectType.quantityType(forIdentifier: .stepCount)!
    private let energyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!
    private var observers: [HKObserverQuery] = []
    private var refreshAgain = false
    private var isRefreshingMeasurements = false
    private var refreshMeasurementsAgain = false
    private var pendingCompletions: [() -> Void] = []

    private var quantityMetrics: [GATIVXQuantityMetric] {
        [
            .init(identifier: .heartRate, metricKey: "heart_rate", metricType: "heart_rate", unit: HKUnit.count().unitDivided(by: .minute()), unitLabel: "bpm"),
            .init(identifier: .restingHeartRate, metricKey: "resting_heart_rate", metricType: "resting_heart_rate", unit: HKUnit.count().unitDivided(by: .minute()), unitLabel: "bpm"),
            .init(identifier: .basalEnergyBurned, metricKey: "basal_energy", metricType: "basal_energy", unit: HKUnit.kilocalorie(), unitLabel: "kcal"),
            .init(identifier: .heartRateVariabilitySDNN, metricKey: "heart_rate_variability_sdnn", metricType: "heart_rate_variability_sdnn", unit: HKUnit.secondUnit(with: .milli), unitLabel: "ms"),
            .init(identifier: .oxygenSaturation, metricKey: "oxygen_saturation", metricType: "spo2", unit: HKUnit.percent(), unitLabel: "percent"),
            .init(identifier: .bloodPressureSystolic, metricKey: "blood_pressure_systolic", metricType: "bp_systolic", unit: HKUnit.millimeterOfMercury(), unitLabel: "mmHg"),
            .init(identifier: .bloodPressureDiastolic, metricKey: "blood_pressure_diastolic", metricType: "bp_diastolic", unit: HKUnit.millimeterOfMercury(), unitLabel: "mmHg"),
            .init(identifier: .respiratoryRate, metricKey: "respiratory_rate", metricType: "respiratory_rate", unit: HKUnit.count().unitDivided(by: .minute()), unitLabel: "count/min"),
            .init(identifier: .bodyTemperature, metricKey: "body_temperature", metricType: "body_temperature", unit: HKUnit.degreeCelsius(), unitLabel: "°C"),
            .init(identifier: .bodyMass, metricKey: "weight", metricType: "weight", unit: HKUnit.gramUnit(with: .kilo), unitLabel: "kg")
        ]
    }

    static func observerMetricKey(for identifier: String) -> String? {
        let mappings: [String: String] = [
            HKQuantityTypeIdentifier.stepCount.rawValue: "steps",
            HKQuantityTypeIdentifier.activeEnergyBurned.rawValue: "active_energy",
            HKQuantityTypeIdentifier.heartRate.rawValue: "heart_rate",
            HKQuantityTypeIdentifier.restingHeartRate.rawValue: "resting_heart_rate",
            HKQuantityTypeIdentifier.basalEnergyBurned.rawValue: "basal_energy",
            HKQuantityTypeIdentifier.heartRateVariabilitySDNN.rawValue: "heart_rate_variability_sdnn",
            HKQuantityTypeIdentifier.oxygenSaturation.rawValue: "oxygen_saturation",
            HKQuantityTypeIdentifier.bloodPressureSystolic.rawValue: "blood_pressure_systolic",
            HKQuantityTypeIdentifier.bloodPressureDiastolic.rawValue: "blood_pressure_diastolic",
            HKQuantityTypeIdentifier.respiratoryRate.rawValue: "respiratory_rate",
            HKQuantityTypeIdentifier.bodyTemperature.rawValue: "body_temperature",
            HKQuantityTypeIdentifier.bodyMass.rawValue: "weight",
            HKQuantityTypeIdentifier.appleExerciseTime.rawValue: "exercise_minutes",
            HKQuantityTypeIdentifier.distanceWalkingRunning.rawValue: "walking_running_distance",
            HKCategoryTypeIdentifier.sleepAnalysis.rawValue: "sleep_stage",
            HKObjectType.workoutType().identifier: "walking_workouts"
        ]
        return mappings[identifier]
    }

    static func makeState<Element>(for outcome: HealthKitQueryOutcome<Element>, updatedAt: Date = Date()) -> HealthKitMetricQueryState {
        switch outcome {
        case .samples(let samples):
            return HealthKitMetricQueryState(state: "samples", sampleCount: samples.count, errorDomain: nil, errorCode: nil, message: nil, updatedAt: updatedAt)
        case .empty:
            return HealthKitMetricQueryState(state: "empty", sampleCount: 0, errorDomain: nil, errorCode: nil, message: nil, updatedAt: updatedAt)
        case .error(let error):
            return observerFailureState(metricKey: "", error: error, updatedAt: updatedAt)
        }
    }

    static func observerFailureState(metricKey: String, error: NSError, updatedAt: Date = Date()) -> HealthKitMetricQueryState {
        HealthKitMetricQueryState(state: "error", sampleCount: 0, errorDomain: error.domain, errorCode: error.code, message: error.localizedDescription, updatedAt: updatedAt)
    }

    private func setMetricState(_ state: HealthKitMetricQueryState, for metricKey: String) {
        metricQueryStates[metricKey] = state
        if state.state == "error" {
            if metricKey == "steps" { todaySteps = nil }
            if metricKey == "active_energy" { todayActiveEnergyKcal = nil }
            if metricKey == "heart_rate" { latestHeartRateBPM = nil }
            updateFailureSummary()
        } else if !metricQueryStates.values.contains(where: { $0.state == "error" }),
                  statusMessage.hasPrefix("Apple Health partial failure") {
            statusMessage = "Apple Health query refresh completed without reported errors."
        }
    }

    private func publishQueryStates() {
        onQueryStates?(metricQueryStates)
    }

    private func updateFailureSummary() {
        let failures = metricQueryStates.filter { $0.value.state == "error" }.sorted { $0.key < $1.key }
        guard !failures.isEmpty else { return }
        let details = failures.map { key, state in
            "\(key): \(state.errorDomain ?? "unknown") / \(state.errorCode ?? -1) — \(state.message ?? "Unknown HealthKit error")"
        }.joined(separator: "; ")
        statusMessage = "Apple Health partial failure — \(details)"
    }

    private func recordQueryOutcome<Element>(_ outcome: HealthKitQueryOutcome<Element>, metricKey: String) -> [Element] {
        let state = Self.makeState(for: outcome)
        let values: [Element]
        switch outcome {
        case .samples(let samples):
            values = samples
            print("[HealthKit][\(metricKey)] samples count=\(state.sampleCount)")
            if metricKey == "heart_rate" {
                latestHeartRateBPM = (samples.first as? HKQuantitySample)?.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
            }
        case .empty:
            values = []
            if metricKey == "heart_rate" { latestHeartRateBPM = nil }
            print("[HealthKit][\(metricKey)] empty — query succeeded with 0 samples")
        case .error(let error):
            values = []
            print("[HealthKit][\(metricKey)] error domain=\(error.domain) code=\(error.code) message=\(error.localizedDescription)")
        }
        setMetricState(state, for: metricKey)
        return values
    }

    private var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = [stepType, energyType]
        for metric in quantityMetrics {
            if let type = HKObjectType.quantityType(forIdentifier: metric.identifier) { types.insert(type) }
        }
        if let type = HKObjectType.quantityType(forIdentifier: .appleExerciseTime) { types.insert(type) }
        if let type = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) { types.insert(type) }
        if let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(type) }
        types.insert(HKObjectType.workoutType())
        return types
    }

    func resumeIfPreviouslyConnected() {
        guard isAvailable else { statusMessage = "Apple Health is unavailable on this iPhone."; return }
        guard !UserDefaults.standard.bool(forKey: connectionRevokedKey) else {
            statusMessage = "Apple Health is disconnected in GATIVX. Tap Connect Apple Health to reconnect."
            return
        }
        // HealthKit read queries do not prompt for permission. Run them on every
        // launch and report visible samples/errors; the OS does not expose per-type
        // read authorization. The explicit Connect action remains the only prompt.
        startObserving()
        refreshRecentDays()
        refreshRecentActiveEnergy()
        refreshRecentMeasurements()
    }

    func requestReadAccessAndStart() {
        guard isAvailable else { statusMessage = "Apple Health is unavailable on this iPhone."; return }
        store.requestAuthorization(toShare: [], read: readTypes) { [weak self] _, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.statusMessage = "Health permission request failed: \(error.localizedDescription)"
                    return
                }
                // HealthKit intentionally does not reveal whether read access was denied.
                UserDefaults.standard.set(true, forKey: self.connectionRequestedKey)
                UserDefaults.standard.set(false, forKey: self.connectionRevokedKey)
                self.statusMessage = "Apple Health access was requested for fitness and wellness readings. Apple does not disclose individual read-permission decisions."
                self.startObserving()
                self.refreshRecentDays()
                self.refreshRecentActiveEnergy()
                self.refreshRecentMeasurements()
            }
        }
    }

    func refreshRecentDays(days: Int = 30, onComplete: (() -> Void)? = nil) {
        guard isAvailable, !UserDefaults.standard.bool(forKey: connectionRevokedKey) else {
            onComplete?()
            return
        }
        if let onComplete { pendingCompletions.append(onComplete) }
        guard !isRefreshing else { refreshAgain = true; return }

        isRefreshing = true
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let safeDays = max(1, min(days, 365))
        guard let start = calendar.date(byAdding: .day, value: -(safeDays - 1), to: today) else {
            finishStepRefresh()
            statusMessage = "Could not calculate the Apple Health import date range."
            return
        }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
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
                defer { self.finishStepRefresh(days: safeDays) }
                if let error {
                    let queryError = error as NSError
                    self.todaySteps = nil
                    self.setMetricState(.init(state: "error", sampleCount: 0, errorDomain: queryError.domain, errorCode: queryError.code, message: queryError.localizedDescription, updatedAt: Date()), for: "steps")
                    self.statusMessage = "Apple Health steps query failed: \(error.localizedDescription)"
                    self.publishQueryStates()
                    return
                }
                guard let collection else {
                    self.todaySteps = nil
                    self.setMetricState(.init(state: "error", sampleCount: 0, errorDomain: "GATIVX.HealthKit.steps", errorCode: -1, message: "HealthKit returned no statistics collection without an error.", updatedAt: Date()), for: "steps")
                    self.lastRefresh = Date()
                    self.statusMessage = "Apple Health steps query failed: no statistics collection returned."
                    self.publishQueryStates()
                    return
                }
                self.todaySteps = nil
                var importedDays = 0
                collection.enumerateStatistics(from: start, to: Date()) { statistics, _ in
                    guard let quantity = statistics.sumQuantity() else { return }
                    let total = max(0, Int(quantity.doubleValue(for: .count()).rounded()))
                    importedDays += 1
                    if calendar.isDate(statistics.startDate, inSameDayAs: today) { self.todaySteps = total }
                    self.onDailyTotal?(statistics.startDate, total)
                }
                self.setMetricState(.init(state: importedDays == 0 ? "empty" : "samples", sampleCount: importedDays, errorDomain: nil, errorCode: nil, message: nil, updatedAt: Date()), for: "steps")
                self.lastRefresh = Date()
                self.statusMessage = importedDays == 0
                    ? "Apple Health steps query succeeded: 0 samples."
                    : "Imported measured Apple Health steps for \(importedDays) day(s)."
                self.publishQueryStates()
            }
        }
        store.execute(query)
    }

    private func finishStepRefresh(days: Int = 30) {
        isRefreshing = false
        let completions = pendingCompletions
        pendingCompletions.removeAll()
        completions.forEach { $0() }
        if refreshAgain {
            refreshAgain = false
            refreshRecentDays(days: days)
        }
    }

    func refreshRecentActiveEnergy(days: Int = 30, onComplete: (() -> Void)? = nil) {
        guard isAvailable, !UserDefaults.standard.bool(forKey: connectionRevokedKey) else {
            onComplete?()
            return
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let safeDays = max(1, min(days, 365))
        guard let start = calendar.date(byAdding: .day, value: -(safeDays - 1), to: today) else {
            statusMessage = "Could not calculate the Apple Health active-energy date range."
            onComplete?()
            return
        }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let query = HKStatisticsCollectionQuery(
            quantityType: energyType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum,
            anchorDate: today,
            intervalComponents: DateComponents(day: 1)
        )
        query.initialResultsHandler = { [weak self] _, collection, error in
            Task { @MainActor in
                guard let self else { onComplete?(); return }
                defer { onComplete?() }
                if let error {
                    let queryError = error as NSError
                    self.todayActiveEnergyKcal = nil
                    self.setMetricState(.init(state: "error", sampleCount: 0, errorDomain: queryError.domain, errorCode: queryError.code, message: queryError.localizedDescription, updatedAt: Date()), for: "active_energy")
                    self.statusMessage = "Apple Health Active Energy query failed: \(error.localizedDescription)"
                    self.publishQueryStates()
                    return
                }
                guard let collection else {
                    self.todayActiveEnergyKcal = nil
                    self.setMetricState(.init(state: "error", sampleCount: 0, errorDomain: "GATIVX.HealthKit.active_energy", errorCode: -1, message: "HealthKit returned no statistics collection without an error.", updatedAt: Date()), for: "active_energy")
                    self.statusMessage = "Apple Health Active Energy query failed: no statistics collection returned."
                    self.publishQueryStates()
                    return
                }
                self.todayActiveEnergyKcal = nil
                var importedDays = 0
                collection.enumerateStatistics(from: start, to: Date()) { statistics, _ in
                    guard let quantity = statistics.sumQuantity() else { return }
                    let kcal = max(0, Int(quantity.doubleValue(for: .kilocalorie()).rounded()))
                    importedDays += 1
                    if calendar.isDate(statistics.startDate, inSameDayAs: today) { self.todayActiveEnergyKcal = kcal }
                    self.onActiveEnergy?(statistics.startDate, kcal)
                }
                self.setMetricState(.init(state: importedDays == 0 ? "empty" : "samples", sampleCount: importedDays, errorDomain: nil, errorCode: nil, message: nil, updatedAt: Date()), for: "active_energy")
                self.lastRefresh = Date()
                self.statusMessage = importedDays == 0
                    ? "Apple Health Active Energy query succeeded: 0 samples."
                    : "Imported measured Apple Health active energy for \(importedDays) day(s)."
                self.publishQueryStates()
            }
        }
        store.execute(query)
    }

    /// Read supported fitness and wellness samples. HealthKit's cumulative
    /// statistics are used for distance and exercise time to avoid adding
    /// overlapping source-device samples together.
    func refreshRecentMeasurements(days: Int = 90) {
        guard isAvailable, !UserDefaults.standard.bool(forKey: connectionRevokedKey) else { return }
        guard !isRefreshingMeasurements else { refreshMeasurementsAgain = true; return }
        isRefreshingMeasurements = true
        let safeDays = max(1, min(days, 365))
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let start = calendar.date(byAdding: .day, value: -(safeDays - 1), to: today) else { return }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)

        Task { @MainActor in
            defer {
                self.isRefreshingMeasurements = false
                if self.refreshMeasurementsAgain {
                    self.refreshMeasurementsAgain = false
                    self.refreshRecentMeasurements(days: safeDays)
                }
            }
            var results: [GATIVXHealthMeasurement] = []
            var measuredHeartPointsToday: Int?
            for metric in quantityMetrics {
                guard let type = HKObjectType.quantityType(forIdentifier: metric.identifier) else { continue }
                let outcome = await queryQuantitySamples(type: type, predicate: predicate, limit: HKObjectQueryNoLimit)
                let samples = recordQueryOutcome(outcome, metricKey: metric.metricKey)
                results.append(contentsOf: samples.map { sample in
                    GATIVXHealthMeasurement(
                        metricKey: metric.metricKey,
                        metricType: metric.metricType,
                        numericValue: sample.quantity.doubleValue(for: metric.unit),
                        textValue: nil,
                        unit: metric.unitLabel,
                        measuredAt: sample.startDate,
                        endedAt: sample.endDate,
                        sourceRecordID: sample.uuid.uuidString,
                        sourceDevice: sample.sourceRevision.source.name
                    )
                })
            }

            if let exercise = HKObjectType.quantityType(forIdentifier: .appleExerciseTime) {
                let exerciseOutcome = await queryDailyAggregates(
                    type: exercise, metricKey: "exercise_minutes", metricType: "exercise_minutes",
                    unit: .minute(), unitLabel: "min", start: start, end: Date(), anchor: today
                )
                let exerciseRecords = recordQueryOutcome(exerciseOutcome, metricKey: "exercise_minutes")
                results.append(contentsOf: exerciseRecords)
                // Exercise Time remains a separate measured duration, never a
                // substitute for HR intensity or a Heart Points score.
                measuredHeartPointsToday = await calculateHeartPointsForWalkingWorkouts(from: start, to: Date())
                if let points = measuredHeartPointsToday {
                    let dayStart = calendar.startOfDay(for: Date())
                    results.append(GATIVXHealthMeasurement(
                        metricKey: "heart_points", metricType: "heart_points",
                        numericValue: Double(points), textValue: nil, unit: "pts",
                        measuredAt: dayStart, endedAt: Date(),
                        sourceRecordID: "gativx-hr-heart-points-\(localDayKey(dayStart))",
                        sourceDevice: "GATIVX HR-qualified walking-workout calculation"
                    ))
                }
            }
            if let distance = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) {
                let distanceOutcome = await queryDailyAggregates(
                    type: distance, metricKey: "walking_running_distance", metricType: "walking_running_distance",
                    unit: HKUnit.meterUnit(with: .kilo), unitLabel: "km", start: start, end: Date(), anchor: today
                )
                results.append(contentsOf: recordQueryOutcome(distanceOutcome, metricKey: "walking_running_distance"))
            }
            if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
                let outcome = await queryCategorySamples(type: sleep, predicate: predicate, limit: 2000)
                let samples = recordQueryOutcome(outcome, metricKey: "sleep_stage")
                for sample in samples {
                    let stage: String
                    switch sample.value {
                    case 1: stage = "asleep_unspecified"
                    case 2: stage = "awake"
                    case 3: stage = "core"
                    case 4: stage = "deep"
                    case 5: stage = "rem"
                    default: continue // in-bed is not counted as sleep
                    }
                    results.append(GATIVXHealthMeasurement(
                        metricKey: "sleep_stage", metricType: "sleep_stage",
                        numericValue: nil, textValue: stage, unit: "stage",
                        measuredAt: sample.startDate, endedAt: sample.endDate,
                        sourceRecordID: sample.uuid.uuidString,
                        sourceDevice: sample.sourceRevision.source.name
                    ))
                }
            }
            self.todayHeartPoints = measuredHeartPointsToday
            self.publishQueryStates()
            if !results.isEmpty { self.onMeasurements?(results) }
            self.lastRefresh = Date()
            let failures = self.metricQueryStates.filter { $0.value.state == "error" }.sorted { $0.key < $1.key }
            if !failures.isEmpty {
                self.updateFailureSummary()
                self.statusMessage += results.isEmpty ? " No successful samples were returned." : " Partial data: \(results.count) genuine measurement(s) were returned."
            } else {
                self.statusMessage = results.isEmpty
                    ? "No supported fitness or wellness samples are visible in the selected period. Apple does not disclose individual read-permission decisions."
                    : "Read \(results.count) genuine Apple Health fitness and wellness measurement(s) across the supported categories."
            }
        }
    }

    private func localDayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    /// Heart Points are GPS-independent and count each local minute at most once.
    /// A walking workout qualifies only when at least 70% of its minutes have HR samples.
    private func calculateHeartPointsForWalkingWorkouts(from start: Date, to end: Date) async -> Int {
        guard let restingType = HKObjectType.quantityType(forIdentifier: .restingHeartRate),
              let heartRateType = HKObjectType.quantityType(forIdentifier: .heartRate),
              let birth = try? store.dateOfBirthComponents(),
              let birthDate = Calendar.current.date(from: birth),
              let age = Calendar.current.dateComponents([.year], from: birthDate, to: Date()).year,
              age > 0 else { return 0 }
        let baselineStart = Calendar.current.date(byAdding: .day, value: -90, to: end) ?? start
        let baselinePredicate = HKQuery.predicateForSamples(withStart: baselineStart, end: end, options: .strictStartDate)
        let restingOutcome = await queryQuantitySamples(type: restingType, predicate: baselinePredicate, limit: HKObjectQueryNoLimit)
        let restingSamples = recordQueryOutcome(restingOutcome, metricKey: "resting_heart_rate_baseline")
        guard let resting = restingSamples.first?.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute())), resting > 0 else { return 0 }

        // HRmax is an age-based estimate; the reserve threshold is explicitly
        // an estimate, not a clinical assessment.
        let estimatedMaximum = 208.0 - (0.7 * Double(age))
        let threshold = resting + 0.40 * (estimatedMaximum - resting)
        let periodPredicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let workoutOutcome = await queryWalkingWorkouts(predicate: periodPredicate)
        let workouts = recordQueryOutcome(workoutOutcome, metricKey: "walking_workouts")
        let heartRateOutcome = await queryQuantitySamples(type: heartRateType, predicate: periodPredicate, limit: HKObjectQueryNoLimit)
        let heartRateSamples = recordQueryOutcome(heartRateOutcome, metricKey: "heart_rate_for_heart_points")
        let stepOutcome = await queryQuantitySamples(type: stepType, predicate: periodPredicate, limit: HKObjectQueryNoLimit)
        let stepSamples = recordQueryOutcome(stepOutcome, metricKey: "step_cadence_for_heart_points")

        let minuteFormatter = DateFormatter()
        minuteFormatter.locale = Locale(identifier: "en_US_POSIX")
        minuteFormatter.timeZone = TimeZone.current
        minuteFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        let minuteKey: (Date) -> String = { minuteFormatter.string(from: $0) }
        var heartRateByMinute: [String: [Double]] = [:]
        for sample in heartRateSamples {
            let bpm = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
            guard bpm.isFinite, bpm > 0 else { continue }
            let minute = Date(timeIntervalSince1970: floor(sample.startDate.timeIntervalSince1970 / 60.0) * 60.0)
            heartRateByMinute[minuteKey(minute), default: []].append(bpm)
        }
        let averageHR: (String) -> Double? = { key in
            guard let values = heartRateByMinute[key], !values.isEmpty else { return nil }
            return values.reduce(0, +) / Double(values.count)
        }
        let minuteKeysForInterval: (Date, Date) -> Set<String> = { intervalStart, intervalEnd in
            guard intervalEnd > intervalStart else { return [] }
            var keys = Set<String>()
            var cursor = floor(intervalStart.timeIntervalSince1970 / 60.0) * 60.0
            while cursor < intervalEnd.timeIntervalSince1970 {
                keys.insert(minuteKey(Date(timeIntervalSince1970: cursor)))
                cursor += 60.0
            }
            return keys
        }

        var qualifyingMinutes = Set<String>()

        // Apple Health walking workouts are used when present. Indoor and
        // outdoor workouts qualify equally; no GPS or route is consulted.
        for workout in workouts where workout.workoutActivityType == .walking {
            let workoutMinutes = minuteKeysForInterval(workout.startDate, workout.endDate)
            guard !workoutMinutes.isEmpty else { continue }
            let covered = workoutMinutes.filter { heartRateByMinute[$0] != nil }.count
            guard Double(covered) / Double(workoutMinutes.count) >= 0.70 else { continue }
            for key in workoutMinutes {
                if let bpm = averageHR(key), bpm >= threshold { qualifyingMinutes.insert(key) }
            }
        }

        // A normal walk may have no explicit HKWorkout. Detect walking from
        // measured step cadence (>=80 steps/min) and still require HR coverage
        // and the same intensity threshold. Step count alone never earns points.
        var stepsBySourceAndMinute: [String: [String: Double]] = [:]
        for sample in stepSamples {
            let count = sample.quantity.doubleValue(for: .count())
            guard count.isFinite, count > 0 else { continue }
            let duration = sample.endDate.timeIntervalSince(sample.startDate)
            let source = sample.sourceRevision.source.bundleIdentifier
            if duration <= 0 {
                let minute = Date(timeIntervalSince1970: floor(sample.startDate.timeIntervalSince1970 / 60.0) * 60.0)
                stepsBySourceAndMinute[source, default: [:]][minuteKey(minute), default: 0] += count
                continue
            }
            var cursor = floor(sample.startDate.timeIntervalSince1970 / 60.0) * 60.0
            while cursor < sample.endDate.timeIntervalSince1970 {
                let minuteStart = max(sample.startDate.timeIntervalSince1970, cursor)
                let minuteEnd = min(sample.endDate.timeIntervalSince1970, cursor + 60.0)
                let overlap = max(0, minuteEnd - minuteStart)
                if overlap > 0 {
                    let minute = Date(timeIntervalSince1970: cursor)
                    stepsBySourceAndMinute[source, default: [:]][minuteKey(minute), default: 0] += count * overlap / duration
                }
                cursor += 60.0
            }
        }
        var cadenceByMinute: [String: Double] = [:]
        for sourceBuckets in stepsBySourceAndMinute.values {
            for (key, steps) in sourceBuckets {
                // Choose the strongest single source for the minute; never add
                // overlapping phone/watch step totals together.
                cadenceByMinute[key] = max(cadenceByMinute[key] ?? 0, steps)
            }
        }
        let walkingCadenceMinutes = Set(cadenceByMinute.filter { $0.value >= 80.0 }.map(\.key))
        if !walkingCadenceMinutes.isEmpty {
            let covered = walkingCadenceMinutes.filter { heartRateByMinute[$0] != nil }.count
            if Double(covered) / Double(walkingCadenceMinutes.count) >= 0.70 {
                for key in walkingCadenceMinutes {
                    if let bpm = averageHR(key), bpm >= threshold { qualifyingMinutes.insert(key) }
                }
            }
        }
        return qualifyingMinutes.count
    }

    private func queryWalkingWorkouts(predicate: NSPredicate) async -> HealthKitQueryOutcome<HKWorkout> {
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: predicate,
                                      limit: HKObjectQueryNoLimit,
                                      sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, samples, error in
                if let error { continuation.resume(returning: .error(error as NSError)); return }
                let values = samples as? [HKWorkout] ?? []
                continuation.resume(returning: values.isEmpty ? .empty : .samples(values))
            }
            store.execute(query)
        }
    }

    private func queryQuantitySamples(type: HKQuantityType, predicate: NSPredicate, limit: Int) async -> HealthKitQueryOutcome<HKQuantitySample> {
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: limit,
                                      sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, samples, error in
                if let error { continuation.resume(returning: .error(error as NSError)); return }
                let values = samples as? [HKQuantitySample] ?? []
                continuation.resume(returning: values.isEmpty ? .empty : .samples(values))
            }
            store.execute(query)
        }
    }

    private func queryCategorySamples(type: HKCategoryType, predicate: NSPredicate, limit: Int) async -> HealthKitQueryOutcome<HKCategorySample> {
        await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: limit,
                                      sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, samples, error in
                if let error { continuation.resume(returning: .error(error as NSError)); return }
                let values = samples as? [HKCategorySample] ?? []
                continuation.resume(returning: values.isEmpty ? .empty : .samples(values))
            }
            store.execute(query)
        }
    }

    private func queryDailyAggregates(type: HKQuantityType, metricKey: String, metricType: String,
                                      unit: HKUnit, unitLabel: String, start: Date, end: Date,
                                      anchor: Date) async -> HealthKitQueryOutcome<GATIVXHealthMeasurement> {
        await withCheckedContinuation { continuation in
            let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
            let query = HKStatisticsCollectionQuery(quantityType: type, quantitySamplePredicate: predicate,
                                                    options: .cumulativeSum, anchorDate: anchor,
                                                    intervalComponents: DateComponents(day: 1))
            query.initialResultsHandler = { _, collection, error in
                if let error { continuation.resume(returning: .error(error as NSError)); return }
                guard let collection else {
                    continuation.resume(returning: .error(NSError(domain: "GATIVX.HealthKit.\(metricKey)", code: -1, userInfo: [NSLocalizedDescriptionKey: "HealthKit returned no statistics collection without an error."])))
                    return
                }
                var records: [GATIVXHealthMeasurement] = []
                collection.enumerateStatistics(from: start, to: end) { statistics, _ in
                    guard let quantity = statistics.sumQuantity() else { return }
                    let day = Calendar.current.startOfDay(for: statistics.startDate)
                    let formatter = DateFormatter()
                    formatter.locale = Locale(identifier: "en_US_POSIX")
                    formatter.timeZone = TimeZone.current
                    formatter.dateFormat = "yyyy-MM-dd"
                    let dayKey = formatter.string(from: day)
                    records.append(GATIVXHealthMeasurement(
                        metricKey: metricKey, metricType: metricType,
                        numericValue: quantity.doubleValue(for: unit), textValue: nil,
                        unit: unitLabel, measuredAt: day, endedAt: min(statistics.endDate, end),
                        sourceRecordID: "gativx-daily-\(metricKey)-\(dayKey)",
                        sourceDevice: "Apple Health · deduplicated daily aggregate"
                    ))
                }
                continuation.resume(returning: records.isEmpty ? .empty : .samples(records))
            }
            store.execute(query)
        }
    }

    func startObserving() {
        guard observers.isEmpty, isAvailable else { return }
        // Observe the daily totals and representative vital/sleep sources.
        var observed: [HKSampleType] = [stepType, energyType]
        observed.append(contentsOf: quantityMetrics.compactMap { HKObjectType.quantityType(forIdentifier: $0.identifier) })
        observed.append(HKObjectType.workoutType())
        if let type = HKObjectType.quantityType(forIdentifier: .appleExerciseTime) { observed.append(type) }
        if let type = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) { observed.append(type) }
        if let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { observed.append(type) }
        for observedType in observed {
            let query = HKObserverQuery(sampleType: observedType, predicate: nil) { [weak self] _, completion, error in
                guard let self else { completion(); return }
                if let error {
                    let queryError = error as NSError
                    Task { @MainActor in
                        let metricKey = Self.observerMetricKey(for: observedType.identifier) ?? "observer_\(observedType.identifier)"
                        self.setMetricState(Self.observerFailureState(metricKey: metricKey, error: queryError), for: metricKey)
                        self.publishQueryStates()
                        print("[HealthKit][\(metricKey)] error domain=\(queryError.domain) code=\(queryError.code) message=\(queryError.localizedDescription)")
                        completion()
                    }
                    return
                }
                Task { @MainActor in
                    if observedType.identifier == HKQuantityTypeIdentifier.stepCount.rawValue {
                        self.refreshRecentDays(onComplete: completion)
                    } else if observedType.identifier == HKQuantityTypeIdentifier.activeEnergyBurned.rawValue {
                        self.refreshRecentActiveEnergy(onComplete: completion)
                    } else {
                        self.refreshRecentMeasurements()
                        completion()
                    }
                }
            }
            observers.append(query)
            store.execute(query)
            store.enableBackgroundDelivery(for: observedType, frequency: .immediate) { [weak self] success, error in
                Task { @MainActor in
                    if let error { self?.statusMessage = "Apple Health background refresh unavailable: \(error.localizedDescription)" }
                    else if success { self?.statusMessage = "Apple Health background updates enabled where supported. iOS may batch step updates to at most hourly; other HealthKit categories may be batched by iOS. Opening GATIVX refreshes the readings." }
                }
            }
        }
    }

    func refreshOnForeground() {
        refreshRecentDays()
        refreshRecentActiveEnergy()
        refreshRecentMeasurements()
    }

    func disconnect() {
        UserDefaults.standard.removeObject(forKey: connectionRequestedKey)
        UserDefaults.standard.set(true, forKey: connectionRevokedKey)
        observers.forEach { store.stop($0) }
        observers.removeAll()
        for type in readTypes { store.disableBackgroundDelivery(for: type) { _, _ in } }
        todaySteps = nil
        todayActiveEnergyKcal = nil
        todayHeartPoints = nil
        latestHeartRateBPM = nil
        metricQueryStates = [:]
        onQueryStates?(metricQueryStates)
        lastRefresh = nil
        statusMessage = "Apple Health disconnected in GATIVX."
    }
}
