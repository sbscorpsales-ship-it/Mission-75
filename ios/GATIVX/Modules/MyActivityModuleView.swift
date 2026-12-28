import SwiftUI
import MapKit
import UniformTypeIdentifiers

/// Module 2: My Activity presentation view.
/// All CMPedometer, GPSRouteRecorder, ActivitySessionStore, and SupabaseRESTClient
/// state transitions remain owned by `ContentView`.
struct MyActivityModuleView: View {
    let isNight: Bool
    let pageBackground: Color
    let cardBackground: Color
    let neon: Color
    let isCloudSignedIn: Bool
    let canAccessCurrentRouteDraft: Bool
    @ObservedObject var routeRecorder: GPSRouteRecorder
    @Binding var selectedActivity: String
    @Binding var routeMapCameraPosition: MapCameraPosition
    @Binding var showLiveRouteMap: Bool
    @Binding var isImportingActivityBackup: Bool
    @Binding var showingBackupImportPreview: Bool
    @Binding var backupImportAlert: String?
    let pendingBackupImportName: String
    let pendingBackupActivityCount: Int
    let pendingBackupDailyCount: Int
    let sessionStarted: Date?
    let sessionSteps: Int?
    let sessionMotionDistanceMeters: Double?
    let isSessionPaused: Bool
    let isFinishingSession: Bool
    let currentSessionCaloriesValue: String
    let currentSessionCaloriesDetail: String
    let isAppleHealthConnected: Bool
    let activeCaloriesKcal: Int?
    let averageHeartRateBPM: Int?
    let heartPoints: Int?
    let visibleActivityHistory: [ActivitySessionRecord]
    let mostRecentSavedActivity: ActivitySessionRecord?
    let historyStatus: String
    let formattedSessionElapsed: (Date) -> String
    let onStartSession: () -> Void
    let onPauseSession: () -> Void
    let onResumeSession: () -> Void
    let onFinishSession: () -> Void
    let onResumeRecoveredSession: (Date) -> Void
    let onSaveRecoveredRoute: (Date) -> Void
    let onHandleBackupSelection: (Result<[URL], Error>) -> Void
    let onCommitBackupImport: (Bool) -> Void
    let onClearPendingBackupImport: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Activity").font(.largeTitle.weight(.bold))
                Text("Record your movement. Your route and activity are saved locally before any cloud or Apple Health export.")
                    .font(.subheadline).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 10) {
                    Text("APPLE HEALTH TELEMETRY").font(.caption.weight(.heavy)).tracking(0.8).foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        activityReportMetric(
                            title: "Active calories",
                            value: activeCaloriesKcal.map { "\($0) kcal" } ?? (isAppleHealthConnected ? "No reading" : "Not connected"),
                            detail: activeCaloriesKcal == nil
                                ? (isAppleHealthConnected ? "Connected · no readable measured value today" : "Connect Apple Health to read measured energy")
                                : "Measured Apple Health daily total",
                            identifier: "gativx-activity-health-active-calories"
                        )
                        activityReportMetric(
                            title: "Heart rate",
                            value: averageHeartRateBPM.map { "\($0) bpm" } ?? (isAppleHealthConnected ? "No reading" : "Not connected"),
                            detail: averageHeartRateBPM == nil
                                ? (isAppleHealthConnected ? "Connected · no readable sample today" : "Connect Apple Health to read heart rate")
                                : "Measured daily average from Apple Health",
                            identifier: "gativx-activity-health-heart-rate"
                        )
                        activityReportMetric(
                            title: "Heart points",
                            value: heartPoints.map { "\($0) pts" } ?? (isAppleHealthConnected ? "No reading" : "Not connected"),
                            detail: heartPoints == nil
                                ? (isAppleHealthConnected ? "No measured exercise or qualifying cadence minutes yet" : "Connect Apple Health or enable measured movement tracking")
                                : "Exercise minutes / qualifying cadence minutes",
                            identifier: "gativx-activity-health-heart-points"
                        )
                    }
                }
                .padding(14).background(cardBackground, in: RoundedRectangle(cornerRadius: 18))
                .accessibilityIdentifier("gativx-activity-health-telemetry")
                if canAccessCurrentRouteDraft {
                    VStack(alignment: .leading, spacing: 13) {
                        Text("ACTIVITY TRACKER").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        Picker("Activity", selection: $selectedActivity) {
                            ForEach(["Walking", "Running", "Hiking", "Other"], id: \.self) { Text($0) }
                        }.pickerStyle(.segmented)
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                            spacing: 10
                        ) {
                            activityReportMetric(
                                title: "Session steps",
                                value: sessionStarted != nil
                                    ? (sessionSteps?.formatted() ?? "Waiting")
                                    : (routeRecorder.recoveredStartedAt != nil
                                        ? "Resume to restore"
                                        : (mostRecentSavedActivity?.steps?.formatted() ?? "Not started")),
                                detail: sessionStarted != nil
                                    ? "iPhone Core Motion · measured"
                                    : (routeRecorder.recoveredStartedAt != nil
                                        ? "Resume the recovered session for live readings"
                                        : (mostRecentSavedActivity == nil
                                            ? "Start a walk to collect measured steps"
                                            : "Last saved activity · measured steps")),
                                identifier: "gativx-session-report-steps"
                            )
                            activityReportMetric(
                                title: "iPhone distance",
                                value: sessionStarted != nil
                                    ? (sessionMotionDistanceMeters.map { reportDistanceValue($0) } ?? "Waiting")
                                    : (mostRecentSavedActivity?.motionDistanceMeters.map { reportDistanceValue($0) } ?? "Not started"),
                                detail: sessionStarted != nil
                                    ? "Core Motion pedometer distance · separate from GPS"
                                    : (mostRecentSavedActivity == nil
                                        ? "Core Motion pedometer distance · separate from GPS"
                                        : "Last saved activity · Core Motion distance"),
                                identifier: "gativx-session-report-motion-distance"
                            )
                            activityReportMetric(
                                title: "GPS route distance",
                                value: sessionStarted != nil || routeRecorder.recoveredStartedAt != nil
                                    ? (routeRecorder.points.isEmpty ? "Waiting" : reportDistanceValue(routeRecorder.routeDistanceMeters))
                                    : (mostRecentSavedActivity.map { reportDistanceValue($0.gpsDistanceMeters) } ?? "Not started"),
                                detail: sessionStarted != nil || routeRecorder.recoveredStartedAt != nil
                                    ? "\(routeRecorder.points.count) GPS fixes · route measurement only"
                                    : (mostRecentSavedActivity.map { "Last saved activity · \($0.routePoints?.count ?? 0) GPS fixes" } ?? "GPS route measurement only"),
                                identifier: "gativx-session-report-gps-distance"
                            )
                            if sessionStarted == nil {
                                activityReportMetric(
                                    title: "Moving time",
                                    value: routeRecorder.recoveredStartedAt != nil
                                        ? "Unavailable"
                                        : (mostRecentSavedActivity?.durationText ?? "Not started"),
                                    detail: routeRecorder.recoveredStartedAt != nil
                                        ? "Recovered session · earlier pause time is unknown"
                                        : (mostRecentSavedActivity.map { "Last saved activity · \($0.durationReportLabel.lowercased())" }
                                            ?? "Timer begins when you start a session"),
                                    identifier: "gativx-session-report-moving-time"
                                )
                            } else {
                                TimelineView(.periodic(from: .now, by: 1)) { context in
                                    activityReportMetric(
                                        title: "Moving time",
                                        value: formattedSessionElapsed(context.date),
                                        detail: isSessionPaused
                                            ? "Paused · timer held"
                                            : "Active time · recorded pauses excluded",
                                        identifier: "gativx-session-report-moving-time"
                                    )
                                }
                            }
                            activityReportMetric(
                                title: "Estimated active calories",
                                value: sessionStarted != nil
                                    ? currentSessionCaloriesValue
                                    : (routeRecorder.recoveredStartedAt != nil
                                        ? "Unavailable"
                                        : (mostRecentSavedActivity?.estimatedActiveCaloriesKcal.map { "\($0) kcal" } ?? "Not started")),
                                detail: sessionStarted != nil
                                    ? currentSessionCaloriesDetail
                                    : (routeRecorder.recoveredStartedAt != nil
                                        ? "Resume the recovered activity to restore live measurements"
                                        : (mostRecentSavedActivity?.estimatedActiveCaloriesStatus
                                            ?? "Start a walk; a valid saved body weight is required.")),
                                identifier: "gativx-session-report-calories"
                            )
                        }
                        Text("Core Motion and GPS distances are reported separately. They are never added together.")
                            .font(.caption2).foregroundStyle(.secondary)
                        if showLiveRouteMap || routeRecorder.isRecording || !routeRecorder.points.isEmpty {
                            liveRouteMap
                        } else {
                            Button {
                                showLiveRouteMap = true
                            } label: {
                                Label("Show live GPS map", systemImage: "map")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                            }
                            .buttonStyle(.bordered)
                            .tint(neon)
                            .accessibilityIdentifier("gativx-show-live-route-map")
                        }
                        Text(routeRecorder.hasUnreadableDraft
                             ? "Your previous route needs attention. Your saved data is preserved."
                             : (routeRecorder.isRecording ? "Recording your route…" : (sessionStarted != nil ? "Activity in progress" : "Ready when you are")))
                            .font(.caption).foregroundStyle(.secondary)
                        if routeRecorder.isRecording {
                            Label("Live route recording", systemImage: "record.circle.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.green)
                        }
                        if sessionStarted != nil && routeRecorder.authorization == .authorizedWhenInUse {
                            Button("Allow route tracking while your screen is locked") {
                                routeRecorder.requestBackgroundLocationAccess()
                            }
                            .font(.caption)
                        }
                        if sessionStarted == nil {
                            if routeRecorder.hasUnreadableDraft {
                                Text("The original GPS draft is preserved. New walks are disabled until this draft can be recovered.")
                                    .font(.caption).foregroundStyle(.orange)
                            } else if let recoveredStart = routeRecorder.recoveredStartedAt {
                                Text("Recovered activity from \(recoveredStart.formatted(date: .abbreviated, time: .shortened)).")
                                    .font(.caption).foregroundStyle(.orange)
                                Button("Resume recovered activity") {
                                    onResumeRecoveredSession(recoveredStart)
                                }.buttonStyle(.bordered)
                                Button("Save recovered route now") {
                                    onSaveRecoveredRoute(recoveredStart)
                                }.buttonStyle(.bordered)
                            } else {
                                Button(action: onStartSession) {
                                    Label("Start \(selectedActivity == "Walking" ? "Walk" : selectedActivity)", systemImage: "figure.walk")
                                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                                }.buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                            }
                        } else {
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                Label(formattedSessionElapsed(context.date), systemImage: "timer")
                                    .font(.title3.weight(.bold).monospacedDigit())
                                    .accessibilityIdentifier("gativx-session-timer")
                            }
                            if isSessionPaused {
                                Button(action: onResumeSession) {
                                    Label("Resume", systemImage: "play.fill")
                                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                                }
                                .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                                .disabled(isFinishingSession)
                                .accessibilityIdentifier("gativx-session-resume")
                            } else {
                                Button(action: onPauseSession) {
                                    Label("Pause", systemImage: "pause.fill")
                                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                                }
                                .buttonStyle(.bordered)
                                .disabled(isFinishingSession)
                                .accessibilityIdentifier("gativx-session-pause")
                            }
                            Button(isFinishingSession ? "Saving activity…" : "Finish & save activity", role: .destructive) {
                                onFinishSession()
                            }
                            .buttonStyle(.borderedProminent).disabled(isFinishingSession)
                            .accessibilityIdentifier("gativx-session-finish")
                        }
                    }.padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("ACTIVITY PAUSED FOR ANOTHER ACCOUNT", systemImage: "lock.fill")
                            .font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                        Text("This unfinished activity belongs to a different GATIVX account.")
                            .font(.headline)
                        Text("Sign in to the account that started it to resume or save it. The original route remains on this iPhone and is hidden from the current account.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                }
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Activity Sensor & Save Flow",
                        badge: "REAL-TIME SAFEGUARD",
                        metricValue: sessionStarted != nil ? (isSessionPaused ? "PAUSED" : "RECORDING") : "READY",
                        summary: "Core Motion steps and GPS routes are recorded independently, written atomically with read-back verification before draft cleanup, and synced per account.",
                        details: [
                            "GPS accuracy <= 50 m filter and > 30 s gap segmentation prevent route corruption.",
                            "Pauses stop segment tracking and query exact segment deltas without double-counting.",
                            "Atomic local storage succeeds before any optional cloud or Apple Health export."
                        ]
                    ),
                    accent: neon
                ) {
                    GATIVXFlowTimeline(
                        nodes: [
                            .init(id: "start", step: "1", title: "Start Sensors", subtitle: "Core Motion + GPS separate", status: sessionStarted != nil ? .completed : .active),
                            .init(id: "pause", step: "2", title: isSessionPaused ? "Session Paused" : "Track & Pause", subtitle: "Exact segment boundaries kept", status: isSessionPaused ? .active : (sessionStarted != nil ? .completed : .pending)),
                            .init(id: "save", step: "3", title: "Atomic Local Save", subtitle: "\(visibleActivityHistory.count) verified session(s)", status: visibleActivityHistory.isEmpty ? .pending : .completed)
                        ],
                        accent: neon
                    )
                }
                .padding(16)
                .background(cardBackground, in: RoundedRectangle(cornerRadius: 20))
                HStack {
                    Text("RECENT ACTIVITIES").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        isImportingActivityBackup = true
                    } label: {
                        Label("Import backup", systemImage: "square.and.arrow.down")
                            .font(.caption.weight(.semibold))
                    }
                }
                if visibleActivityHistory.isEmpty {
                    Text(historyStatus.isEmpty ? "No completed activities saved yet." : historyStatus).foregroundStyle(.secondary)
                } else {
                    ForEach(visibleActivityHistory.prefix(20)) { item in
                        VStack(alignment: .leading, spacing: 11) {
                            HStack {
                                Text(item.activity).font(.headline)
                                Spacer()
                                Text(item.startedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            LazyVGrid(
                                columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)],
                                spacing: 9
                            ) {
                                activityReportMetric(
                                    title: "Steps",
                                    value: item.steps.map { $0.formatted() } ?? "Not recorded",
                                    detail: item.steps == nil ? "No measured step count saved" : "Core Motion · measured",
                                    identifier: "gativx-history-\(item.id.uuidString)-steps"
                                )
                                activityReportMetric(
                                    title: "iPhone distance",
                                    value: reportDistanceValue(item.motionDistanceMeters),
                                    detail: item.motionDistanceMeters == nil
                                        ? "No pedometer distance saved"
                                        : "Core Motion · separate from GPS",
                                    identifier: "gativx-history-\(item.id.uuidString)-motion-distance"
                                )
                                activityReportMetric(
                                    title: "GPS route distance",
                                    value: (item.routePoints?.count ?? 0) > 1
                                        ? reportDistanceValue(item.gpsDistanceMeters)
                                        : "Not recorded",
                                    detail: "\(item.routePoints?.count ?? 0) GPS fixes · route only",
                                    identifier: "gativx-history-\(item.id.uuidString)-gps-distance"
                                )
                                activityReportMetric(
                                    title: item.durationReportLabel,
                                    value: item.durationText,
                                    detail: item.activeDurationSeconds == nil
                                        ? "Elapsed time · pause history is unavailable"
                                        : "Moving time · recorded pauses excluded",
                                    identifier: "gativx-history-\(item.id.uuidString)-duration"
                                )
                                activityReportMetric(
                                    title: "Estimated active calories",
                                    value: item.estimatedActiveCaloriesKcal.map { "\($0) kcal" } ?? "Unavailable",
                                    detail: item.estimatedActiveCaloriesStatus,
                                    identifier: "gativx-history-\(item.id.uuidString)-calories"
                                )
                            }
                            Text("Distances use separate sensor sources; GATIVX does not combine GPS and pedometer distance.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
                GATIVXBrandSignatureView(isNight: isNight)
            }.padding(16)
        }
        .background(pageBackground.ignoresSafeArea())
        .accessibilityIdentifier("gativx-activity-screen")
        .fileImporter(
            isPresented: $isImportingActivityBackup,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false,
            onCompletion: onHandleBackupSelection
        )
        .confirmationDialog(
            "Import \(pendingBackupImportName)?",
            isPresented: $showingBackupImportPreview,
            titleVisibility: .visible
        ) {
            Button("Import to this iPhone") {
                onCommitBackupImport(false)
            }
            if isCloudSignedIn {
                Button("Import & sync to this account") {
                    onCommitBackupImport(true)
                }
            }
            Button("Cancel", role: .cancel) {
                onClearPendingBackupImport()
            }
        } message: {
            Text("Found \(pendingBackupActivityCount) activity session(s) and \(pendingBackupDailyCount) historical daily total(s). Daily totals are archived separately on this iPhone and are not merged into Apple Health. Existing session IDs and archived dates are preserved. Choose account sync only if this backup belongs to the account currently signed in.")
        }
        .alert("legacy activity backup", isPresented: Binding(
            get: { backupImportAlert != nil },
            set: { if !$0 { backupImportAlert = nil } }
        )) {
            Button("OK", role: .cancel) { backupImportAlert = nil }
        } message: {
            Text(backupImportAlert ?? "")
        }
    }

    private var routeCoordinateSegments: [[CLLocationCoordinate2D]] {
        var segments: [[CLLocationCoordinate2D]] = []
        var current: [CLLocationCoordinate2D] = []
        for point in routeRecorder.points {
            if point.breakBefore && !current.isEmpty { segments.append(current); current = [] }
            current.append(CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude))
        }
        if !current.isEmpty { segments.append(current) }
        return segments
    }

    private var routeMapRegion: MKCoordinateRegion {
        let points = routeRecorder.points
        guard !points.isEmpty else {
            return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 20.5937, longitude: 78.9629), span: MKCoordinateSpan(latitudeDelta: 18, longitudeDelta: 18))
        }
        let lats = points.map(\.latitude); let lons = points.map(\.longitude)
        let minLat = lats.min() ?? 0; let maxLat = lats.max() ?? 0
        let minLon = lons.min() ?? 0; let maxLon = lons.max() ?? 0
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.8, 0.002), longitudeDelta: max((maxLon - minLon) * 1.8, 0.002))
        )
    }

    private var liveRouteMap: some View {
        ZStack(alignment: .topLeading) {
            Map(position: $routeMapCameraPosition) {
                ForEach(Array(routeCoordinateSegments.enumerated()), id: \.offset) { _, segment in
                    if segment.count > 1 { MapPolyline(coordinates: segment).stroke(neon, lineWidth: 5) }
                }
                if let first = routeRecorder.points.first {
                    Annotation("Start", coordinate: CLLocationCoordinate2D(latitude: first.latitude, longitude: first.longitude)) {
                        Image(systemName: "flag.fill").font(.caption).foregroundStyle(.white).padding(7).background(Color.green, in: Circle())
                    }
                }
                if let last = routeRecorder.points.last {
                    Annotation("You", coordinate: CLLocationCoordinate2D(latitude: last.latitude, longitude: last.longitude)) {
                        Circle().fill(neon).frame(width: 16, height: 16).overlay(Circle().stroke(.black, lineWidth: 2))
                    }
                }
            }
            .mapControls { MapCompass() }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .onAppear {
                if !routeRecorder.points.isEmpty {
                    routeMapCameraPosition = .region(routeMapRegion)
                }
            }
            .onChange(of: routeRecorder.points.count) { _, newCount in
                guard newCount > 0 else { return }
                routeMapCameraPosition = .region(routeMapRegion)
            }
            if routeRecorder.points.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "location.slash").font(.title2)
                    Text(routeRecorder.isRecording ? "Waiting for GPS signal…" : "Your walking route will appear here").font(.caption.weight(.semibold))
                    Text("Allow Location access and move outdoors for a clear GPS fix.").font(.caption2)
                }.padding(12).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Label("\(routeRecorder.points.count) GPS fixes · " + String(format: "%.2f km", routeRecorder.routeDistanceMeters / 1000) + (routeRecorder.isRecording && routeRecorder.points.isEmpty ? " · waiting for first accurate fix" : ""), systemImage: "location.fill")
                .font(.caption.weight(.bold)).padding(9).background(.regularMaterial, in: Capsule()).padding(10)
        }.frame(height: 250).accessibilityLabel("Live GPS route map")
    }

    private func reportDistanceValue(_ distanceMeters: Double?) -> String {
        guard let distanceMeters, distanceMeters.isFinite, distanceMeters >= 0 else {
            return "Not recorded"
        }
        return String(format: "%.2f km", distanceMeters / 1_000)
    }

    private func activityReportMetric(
        title: String,
        value: String,
        detail: String,
        identifier: String
    ) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 6) {
                Text(title.uppercased())
                    .font(.caption2.weight(.heavy))
                    .tracking(0.7)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
            .padding(12)
            .background(Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(title): \(value). \(detail)")
            .accessibilityIdentifier(identifier)
        )
    }
}
