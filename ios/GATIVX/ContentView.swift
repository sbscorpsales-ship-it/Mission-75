import SwiftUI
import CoreMotion
import CoreLocation

private struct ActivitySessionRecord: Codable, Identifiable { let id: UUID; let activity: String; let startedAt: Date; let finishedAt: Date; let steps: Int?; let routePoints: [GATIVXRoutePoint]?; let motionDistanceMeters: Double?; var gpsDistanceMeters: Double { guard let routePoints, routePoints.count > 1 else { return 0 }; return zip(routePoints, routePoints.dropFirst()).reduce(0.0) { total, pair in guard !pair.1.breakBefore else { return total }; let a = CLLocation(latitude: pair.0.latitude, longitude: pair.0.longitude); let b = CLLocation(latitude: pair.1.latitude, longitude: pair.1.longitude); return total + b.distance(from: a) } }; var durationText: String { let seconds = max(0, Int(finishedAt.timeIntervalSince(startedAt))); return String(format: "%d:%02d", seconds / 60, seconds % 60) } }

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var health = HealthKitManager()
    @StateObject private var cloud = SupabaseRESTClient()
    @StateObject private var routeRecorder = GPSRouteRecorder()
    @State private var email = ""
    @State private var password = ""
    @State private var pedometer = CMPedometer()
    @State private var livePedometer = CMPedometer()
    @State private var selectedActivity = "Walking"
    @State private var sessionSteps: Int?
    @State private var sessionMotionDistanceMeters: Double?
    @State private var activityHistory: [ActivitySessionRecord] = []
    @State private var historyStatus = ""
    @State private var sessionStarted: Date?
    @State private var isFinishingSession = false
    @State private var activeSessionID: UUID?
    @State private var sessionStatus = "Start a session to count steps."
    @State private var liveMotionSteps: Int?
    @State private var liveMotionDistanceMeters: Double?
    @State private var motionStatus = "Checking iPhone pedometer…"
    @State private var lastMotionCloudSyncAt: Date?
    @State private var lastMotionCloudSteps: Int = -1

    /// Foreground live sensor feed. This is shown separately from HealthKit's
    /// deduplicated all-source daily total; never add the two together.
    private func startLiveMotionMonitor() {
        guard CMPedometer.isStepCountingAvailable() else {
            motionStatus = "This iPhone does not report step counting through Core Motion."
            return
        }
        switch CMPedometer.authorizationStatus() {
        case .denied:
            motionStatus = "Motion & Fitness access is denied. Enable it for GATIVX in iPhone Settings."
        case .restricted:
            motionStatus = "Motion & Fitness access is restricted on this iPhone."
        default:
            motionStatus = "Requesting iPhone pedometer readings…"
        }
        let start = Calendar.current.startOfDay(for: Date())
        livePedometer.stopUpdates()
        livePedometer.startUpdates(from: start) { data, error in
            DispatchQueue.main.async {
                if let error {
                    self.motionStatus = "iPhone pedometer error: " + error.localizedDescription
                    return
                }
                guard let data else {
                    self.motionStatus = "Waiting for the iPhone pedometer to return today's steps."
                    return
                }
                let steps = data.numberOfSteps.intValue
                let distance = data.distance?.doubleValue
                self.liveMotionSteps = steps
                self.liveMotionDistanceMeters = distance
                self.motionStatus = "iPhone pedometer · updated " + Date().formatted(date: .omitted, time: .shortened)
                let now = Date()
                let enoughTime = self.lastMotionCloudSyncAt.map { now.timeIntervalSince($0) >= 60 } ?? true
                let meaningfulChange = self.lastMotionCloudSteps < 0 || steps - self.lastMotionCloudSteps >= 100
                if self.cloud.isSignedIn && (enoughTime || meaningfulChange) {
                    Task {
                        let synced = await self.cloud.syncMotionDailySteps(date: now, steps: steps, distanceMeters: distance)
                        if synced {
                            self.lastMotionCloudSyncAt = now
                            self.lastMotionCloudSteps = steps
                        } else {
                            // Leave the last-success markers unchanged so the next
                            // sensor update retries instead of treating a failed
                            // upload as completed.
                            self.lastMotionCloudSyncAt = nil
                            self.lastMotionCloudSteps = -1
                        }
                    }
                }
            }
        }
    }
    private func loadActivityHistory() {
        let key = "gativx.activitySessions.v1"
        guard let data = UserDefaults.standard.data(forKey: key) else { historyStatus = "No completed activities saved yet."; return }
        do { activityHistory = try JSONDecoder().decode([ActivitySessionRecord].self, from: data); historyStatus = "Loaded saved activities from this iPhone." }
        catch { historyStatus = "Saved activity history could not be read. Existing data has been left untouched." }
    }

    private func syncCurrentMotionSnapshotToCloud() {
        guard cloud.isSignedIn, let steps = liveMotionSteps else { return }
        let snapshotDate = Date()
        let distance = liveMotionDistanceMeters
        Task {
            let synced = await cloud.syncMotionDailySteps(
                date: snapshotDate,
                steps: steps,
                distanceMeters: distance
            )
            if synced {
                lastMotionCloudSyncAt = snapshotDate
                lastMotionCloudSteps = steps
            } else {
                lastMotionCloudSyncAt = nil
                lastMotionCloudSteps = -1
            }
        }
    }

    private func syncSavedActivitySessions() {
        guard cloud.isSignedIn else { return }
        let history = (try? JSONDecoder().decode([ActivitySessionRecord].self, from: UserDefaults.standard.data(forKey: "gativx.activitySessions.v1") ?? Data())) ?? []
        Task {
            for record in history {
                // Step data and GPS route are independent deliverables.
                // Missing pedometer data must never prevent route upload.
                if let steps = record.steps {
                    await cloud.syncActivitySession(
                        id: record.id,
                        activity: record.activity,
                        startedAt: record.startedAt,
                        finishedAt: record.finishedAt,
                        steps: steps
                    )
                }
                if let points = record.routePoints, !points.isEmpty {
                    await cloud.syncActivitySessionRoute(
                        id: record.id,
                        startedAt: record.startedAt,
                        finishedAt: record.finishedAt,
                        steps: record.steps,
                        points: points
                    )
                }
            }
        }
    }
    private func startActivitySession() {
        guard sessionStarted == nil, !isFinishingSession else { return }
        let start = Date()
        sessionStarted = start
        activeSessionID = UUID()
        sessionSteps = nil
        sessionMotionDistanceMeters = nil
        // GPS recording is independent of the motion sensor. A device without
        // CMPedometer must still be able to record and save a complete route.
        routeRecorder.start(activity: selectedActivity)
        guard CMPedometer.isStepCountingAvailable() else {
            sessionStatus = "Recording GPS route for " + selectedActivity.lowercased() + " · step counter unavailable."
            return
        }
        sessionSteps = 0
        sessionStatus = "Counting steps and recording GPS for " + selectedActivity.lowercased() + "…"
        pedometer.startUpdates(from: start) { data, error in
            DispatchQueue.main.async {
                if let error { self.sessionStatus = "GPS is recording; motion step count unavailable: " + error.localizedDescription; return }
                self.sessionSteps = data?.numberOfSteps.intValue
                self.sessionMotionDistanceMeters = data?.distance?.doubleValue
            }
        }
    }
    private func finishActivitySession() {
        guard !isFinishingSession, let start = sessionStarted else { return }
        isFinishingSession = true
        let recordID = activeSessionID ?? UUID()
        activeSessionID = recordID
        sessionStatus = "Finishing activity and saving your route…"
        let finishedAt = Date()
        let activity = selectedActivity
        pedometer.stopUpdates()
        routeRecorder.stop()
        let routePoints = routeRecorder.points
        // Keep route persistence independent of the optional pedometer result.
        let saveRecord: (Int?, Double?) -> Void = { queriedSteps, queriedDistance in
            DispatchQueue.main.async {
                guard self.isFinishingSession, self.sessionStarted == start else { return }
                let finalSteps = queriedSteps ?? self.sessionSteps
                guard finalSteps != nil || !routePoints.isEmpty else {
                    self.routeRecorder.clearDraft()
                    self.sessionSteps = nil
                    self.sessionStatus = "No step count or GPS route points were recorded."
                    self.sessionStarted = nil
                    self.activeSessionID = nil
                    self.isFinishingSession = false
                    return
                }
                let finalDistance = queriedDistance ?? self.sessionMotionDistanceMeters
                let record = ActivitySessionRecord(id: recordID, activity: activity, startedAt: start, finishedAt: finishedAt, steps: finalSteps, routePoints: routePoints, motionDistanceMeters: finalDistance)
                let storageKey = "gativx.activitySessions.v1"
                let existingData = UserDefaults.standard.data(forKey: storageKey)
                var history: [ActivitySessionRecord]
                do {
                    history = try existingData.map { try JSONDecoder().decode([ActivitySessionRecord].self, from: $0) } ?? []
                } catch {
                    // Never replace an unreadable history with an empty array.
                    self.sessionStatus = "Could not read existing activity history. Your current route draft is preserved; no saved history was replaced. You can retry saving."
                    self.isFinishingSession = false
                    return
                }
                if !history.contains(where: { $0.id == recordID }) {
                    history.insert(record, at: 0)
                }
                do {
                    let encodedHistory = try JSONEncoder().encode(history)
                    UserDefaults.standard.set(encodedHistory, forKey: storageKey)
                    self.activityHistory = history
                    self.historyStatus = "Saved on this iPhone · \(history.count) activities"
                    guard UserDefaults.standard.data(forKey: storageKey) != nil else {
                        throw NSError(domain: "GATIVXActivityStorage", code: 1, userInfo: [NSLocalizedDescriptionKey: "Local activity history could not be verified after saving."])
                    }
                    // Clear the durable GPS draft only after the completed session
                    // has been encoded and stored successfully.
                    self.routeRecorder.clearDraft()
                    self.sessionSteps = finalSteps
                    let stepSummary = finalSteps.map { $0.formatted() + " steps" } ?? "step count unavailable"
                    let routeSummary = routePoints.isEmpty ? "GPS route unavailable (0 points)" : "GPS route saved · " + String(format: "%.2f km", record.gpsDistanceMeters / 1000)
                    self.sessionStatus = activity + " saved · " + stepSummary + " · " + routeSummary
                    self.sessionStarted = nil
                    self.activeSessionID = nil
                    self.isFinishingSession = false
                    self.syncSavedActivitySessions()
                } catch {
                    self.sessionStatus = "Could not save this activity on this iPhone: " + error.localizedDescription + ". Your GPS draft remains preserved; tap Finish & save activity to retry."
                    self.sessionStarted = start
                    self.isFinishingSession = false
                }
            }
        }
        // Query the complete interval after stopping live updates so the final
        // motion samples are included even if the last callback was delayed.
        if CMPedometer.isStepCountingAvailable() {
            pedometer.queryPedometerData(from: start, to: finishedAt) { data, _ in
                saveRecord(data?.numberOfSteps.intValue, data?.distance?.doubleValue)
            }
        } else {
            saveRecord(nil, nil)
        }
    }

    /// Prefer HealthKit's all-source aggregate as the only displayed daily total.
    /// CoreMotion remains a separate iPhone-only live preview and is never
    /// presented as a substitute for the member's complete daily total.
    private var displayedDailySteps: Int? { health.todaySteps }

    private var displayedStepSource: String {
        if health.todaySteps != nil { return "Apple Health · combined available sources" }
        return "Apple Health daily total unavailable · iPhone motion is shown separately below"
    }

    private var stepProgress: Double {
        guard let steps = displayedDailySteps else { return 0 }
        return min(Double(steps) / 10_000, 1)
    }

    private var activeEnergyDescription: String {
        let measuredValue = health.todayActiveEnergyKcal.map { "\($0) kcal" } ?? "—"
        return "Active energy: \(measuredValue) · Apple Health measured active calories, not total calories."
    }

    private var heartPointsDescription: String {
        let measuredValue = health.todayHeartPoints.map { "\($0) points" } ?? "—"
        return "Heart Points: \(measuredValue) · walking workouts or cadence-detected walking, gated by HR intensity and 70% HR coverage; GPS is not required."
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                Text("GATIVX").font(.system(size: 34, weight: .black, design: .rounded))
                Text("From Goals to Xcellence").font(.subheadline).foregroundStyle(.secondary)

                VStack(spacing: 8) {
                    Text("TODAY'S STEPS").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    Text(displayedDailySteps?.formatted() ?? "—")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                    Text(displayedStepSource + (displayedDailySteps == nil ? "" : " · Goal: 10,000"))
                        .font(.subheadline).foregroundStyle(.secondary)
                    ProgressView(value: stepProgress).tint(.yellow)
                    Text(activeEnergyDescription)
                        .font(.caption).foregroundStyle(.secondary)
                    Text(heartPointsDescription)
                        .font(.caption).foregroundStyle(.secondary)
                    Text("The daily total comes only from Apple Health. The iPhone motion reading below is a separate live preview and is not substituted for the all-source daily total.")
                        .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    HStack {
                        Label("Live iPhone motion", systemImage: "figure.walk")
                        Spacer()
                        Text(liveMotionSteps?.formatted() ?? "Waiting…")
                            .monospacedDigit().fontWeight(.semibold)
                    }
                    .font(.caption)
                    Text(motionStatus).font(.caption2).foregroundStyle(.secondary)
                    if let meters = liveMotionDistanceMeters {
                        Text("Today's iPhone motion distance · \(String(format: "%.2f", meters / 1000)) km")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .padding().frame(maxWidth: .infinity)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))

                VStack(alignment: .leading, spacing: 12) {
                    Text("LIVE ACTIVITY SESSION").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    Picker("Activity", selection: $selectedActivity) {
                        ForEach(["Walking", "Running", "Hiking", "Other"], id: \.self) { Text($0) }
                    }.pickerStyle(.segmented)
                    HStack(alignment: .firstTextBaseline) {
                        Text(sessionSteps?.formatted() ?? "—").font(.system(size: 34, weight: .bold, design: .rounded))
                        Text("steps this session").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Text(sessionStatus).font(.caption).foregroundStyle(.secondary)
                    Text("This session · GPS distance · " + String(format: "%.2f", routeRecorder.routeDistanceMeters / 1000) + " km · " + routeRecorder.points.count.formatted() + " GPS points").font(.caption2).foregroundStyle(.secondary)
                    if routeRecorder.authorization == .authorizedWhenInUse {
                        Button("Enable background GPS (Always location)") {
                            routeRecorder.requestBackgroundLocationAccess()
                        }
                        .font(.caption)
                    }
                    if sessionStarted == nil {
                        if let recoveredStart = routeRecorder.recoveredStartedAt {
                            Text("An unfinished activity from \\(recoveredStart.formatted(date: .abbreviated, time: .shortened)) was recovered. Its GPS points are stored on this iPhone.")
                                .font(.caption).foregroundStyle(.orange)
                            Button("Resume recovered activity") {
                                selectedActivity = routeRecorder.recoveredActivity ?? "Walking"
                                sessionStarted = recoveredStart
                                sessionSteps = nil
                                routeRecorder.resumeRecovered()
                                pedometer.startUpdates(from: recoveredStart) { data, error in
                                    DispatchQueue.main.async {
                                        if error == nil { self.sessionSteps = data?.numberOfSteps.intValue }
                                    }
                                }
                                sessionStatus = "Recovered activity resumed. Finish to save the route."
                            }.buttonStyle(.borderedProminent).tint(.orange)
                            Button(isFinishingSession ? "Saving recovered route…" : "Save recovered route now") {
                                selectedActivity = routeRecorder.recoveredActivity ?? "Walking"
                                sessionStarted = recoveredStart
                                sessionSteps = nil
                                finishActivitySession()
                            }.buttonStyle(.bordered).disabled(isFinishingSession)
                        }
                        Button(selectedActivity == "Walking" ? "Start WalkOn" : "Start activity") { startActivitySession() }.buttonStyle(.borderedProminent).tint(.green)
                    } else {
                        Button(isFinishingSession ? "Saving activity…" : "Finish & save activity", role: .destructive) { finishActivitySession() }.buttonStyle(.bordered).disabled(isFinishingSession)
                    }
                    Text("Session steps use iPhone motion data. GPS route is recorded separately while an activity is active. Allow location access for route tracking.")
                        .font(.caption2).foregroundStyle(.secondary)
                }.padding().frame(maxWidth: .infinity, alignment: .leading)
                 .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))

                VStack(alignment: .leading, spacing: 10) {
                    Text("RECENT ACTIVITIES").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    if activityHistory.isEmpty {
                        Text(historyStatus.isEmpty ? "Completed walks will appear here with steps, GPS distance and duration." : historyStatus).font(.caption).foregroundStyle(.secondary)
                    } else {
                        ForEach(activityHistory.prefix(10)) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack { Text(item.activity).fontWeight(.semibold); Spacer(); Text(item.startedAt.formatted(date: .abbreviated, time: .shortened)).font(.caption2).foregroundStyle(.secondary) }
                                HStack(spacing: 12) {
                                    Label(item.steps.map { $0.formatted() } ?? "—", systemImage: "figure.walk")
                                    Label(String(format: "%.2f km", item.gpsDistanceMeters / 1000), systemImage: "location")
                                    Label(item.durationText, systemImage: "clock")
                                }.font(.caption).foregroundStyle(.secondary)
                                Text("GPS points: \((item.routePoints ?? []).count)" + (item.motionDistanceMeters.map { " · Motion: " + String(format: "%.2f km", $0 / 1000) } ?? "")).font(.caption2).foregroundStyle(.secondary)
                            }.padding(.vertical, 6)
                            Divider()
                        }
                    }
                }.padding().frame(maxWidth: .infinity, alignment: .leading).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))

                Button("Connect Apple Health") {
                    health.requestReadAccessAndStart()
                }
                .buttonStyle(.borderedProminent)
                .tint(.black)
                .foregroundStyle(.yellow)

                Button("Refresh Apple Health now") {
                    health.refreshRecentDays()
                    health.refreshRecentActiveEnergy()
                    health.refreshRecentMeasurements()
                }
                .buttonStyle(.bordered)
                .disabled(!health.isAvailable || health.isRefreshing)

                Text(health.statusMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("apple-health-status")

                VStack(alignment: .leading, spacing: 4) {
                    Text("HEALTHKIT QUERY RESULTS").font(.caption.weight(.bold))
                    if let bpm = health.latestHeartRateBPM {
                        Text("Latest measured heart rate: \(Int(bpm.rounded())) bpm").font(.caption2)
                    }
                    ForEach(health.metricQueryStates.keys.sorted(), id: \.self) { metric in
                        if let result = health.metricQueryStates[metric] {
                            Text("\(metric): \(result.state)" + (result.state == "samples" ? " (\(result.sampleCount))" : "") + (result.state == "error" ? " · \(result.errorDomain ?? "unknown") / \(result.errorCode ?? -1): \(result.message ?? "Unknown error")" : ""))
                                .font(.caption2)
                                .foregroundStyle(result.state == "error" ? .orange : .secondary)
                                .accessibilityIdentifier("healthkit-query-\(metric)")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if !cloud.isSignedIn {
                    VStack(spacing: 10) {
                        Text("Sign in with your existing GATIVX account")
                            .font(.headline)
                        TextField("Email", text: $email)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            .textFieldStyle(.roundedBorder)
                        SecureField("Password", text: $password)
                            .textFieldStyle(.roundedBorder)
                        Button("Sign in and sync") {
                            Task { await cloud.signIn(email: email, password: password) }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)
                        Text(cloud.status)
                            .font(.caption)
                            .foregroundStyle(cloud.status.lowercased().contains("failed") || cloud.status.lowercased().contains("pending") ? .orange : .secondary)
                            .multilineTextAlignment(.center)
                    }
                } else {
                    Label("Cloud account connected", systemImage: "checkmark.icloud")
                        .foregroundStyle(.green)
                    Button("Sign out", role: .destructive) { cloud.signOut() }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(health.statusMessage)
                    Text(cloud.status)
                    if cloud.pendingHealthSyncCount > 0 {
                        Text("\(cloud.pendingHealthSyncCount) measured sensor update(s) safely queued for cloud retry.")
                            .foregroundStyle(.orange)
                    }
                    if let last = health.lastRefresh {
                        Text("Last Health refresh: \(last.formatted(date: .omitted, time: .shortened))")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

                Spacer()
                Text("Fitness guidance, not medical diagnosis or treatment.")
                    .font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding()
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                health.onDailyTotal = { day, total in
                    guard cloud.isSignedIn else { return }
                    Task { await cloud.syncSteps(date: day, steps: total) }
                }
                health.onActiveEnergy = { day, total in
                    guard cloud.isSignedIn else { return }
                    Task { await cloud.syncActiveEnergy(date: day, kilocalories: total) }
                }
                health.onMeasurements = { measurements in
                    guard cloud.isSignedIn else { return }
                    Task { await cloud.syncHealthMeasurements(measurements) }
                }
                health.onQueryStates = { states in
                    guard cloud.isSignedIn else { return }
                    Task { await cloud.syncHealthQueryStates(states) }
                }
                health.resumeIfPreviouslyConnected()
                health.refreshOnForeground()
                startLiveMotionMonitor()
                loadActivityHistory()
                // A Keychain-restored session is already signed in before onChange fires.
                if cloud.isSignedIn {
                    Task { await cloud.retryPendingHealthSyncs() }
                    syncSavedActivitySessions()
                }
                if let recoveredStart = routeRecorder.recoveredStartedAt {
                    selectedActivity = routeRecorder.recoveredActivity ?? "Walking"
                    sessionStatus = "Unfinished activity recovered from \\(recoveredStart.formatted(date: .abbreviated, time: .shortened))."
                }
            }
            .onChange(of: cloud.isSignedIn) { _, signedIn in
                if signedIn {
                    health.onDailyTotal = { day, total in
                        Task { await cloud.syncSteps(date: day, steps: total) }
                    }
                    health.onActiveEnergy = { day, total in
                        Task { await cloud.syncActiveEnergy(date: day, kilocalories: total) }
                    }
                    health.onMeasurements = { measurements in
                        Task { await cloud.syncHealthMeasurements(measurements) }
                    }
                    health.onQueryStates = { states in
                        Task { await cloud.syncHealthQueryStates(states) }
                    }
                    Task { await cloud.syncHealthQueryStates(health.metricQueryStates) }
                    Task { await cloud.retryPendingHealthSyncs() }
                    health.refreshRecentDays()
                    health.refreshRecentActiveEnergy()
                    health.refreshRecentMeasurements()
                    syncCurrentMotionSnapshotToCloud()
                    syncSavedActivitySessions()
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    health.refreshOnForeground()
                    startLiveMotionMonitor()
                    if cloud.isSignedIn {
                        Task { await cloud.retryPendingHealthSyncs() }
                        syncCurrentMotionSnapshotToCloud()
                        syncSavedActivitySessions()
                    }
                } else if sessionStarted == nil && !routeRecorder.isRecording {
                    // Keep the session pedometer alive while an explicitly started
                    // activity is running in the background/with the screen locked.
                    livePedometer.stopUpdates()
                }
            }
        }
    }
}
