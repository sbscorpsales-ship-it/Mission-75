import SwiftUI
import MapKit
import CoreMotion
import UniformTypeIdentifiers
import PhotosUI
import UIKit

private enum GATIVXAuthField: Hashable {
    case email
    case password
}

private enum GATIVXProfileSetupField: Hashable {
    case name
    case height
    case weight
    case targetWeight
}

private enum GATIVXProfileMeasurementField: Hashable {
    case height
    case weight
    case targetWeight
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var health = HealthKitManager()
    @StateObject private var cloud = SupabaseRESTClient()
    @StateObject private var routeRecorder = GPSRouteRecorder()
    @StateObject private var guruVoiceCoordinator = GATIVXGuruVoiceCoordinator()
    @State private var routeMapCameraPosition: MapCameraPosition = .automatic
    @State private var showLiveRouteMap = false
    @State private var isGuestDemoMode = false
    @State private var didSaveStartingProfile = false
    @State private var demoSessionID = UUID().uuidString
    @State private var launchSplashVisible = !ProcessInfo.processInfo.arguments.contains("-ui-testing") || ProcessInfo.processInfo.environment["GATIVX_UI_TEST_SHOW_SPLASH"] == "1"
    @AppStorage("gativx.onboarding.completed") private var hasCompletedOnboarding = false
    private var activityStore: ActivitySessionStore {
        guard isGuestDemoMode else { return ActivitySessionStore() }
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("GATIVX-Demo-\(demoSessionID)", isDirectory: true)
        return ActivitySessionStore(directoryOverride: directory)
    }
    private let importedDailyStepsArchiveStore = ImportedDailyStepsArchiveStore()
    private var memberProfilePhotoStore: MemberProfilePhotoStore {
        MemberProfilePhotoStore(scope: isGuestDemoMode ? "demo-\(demoSessionID)" : (cloud.authenticatedUserID ?? "guest"))
    }
    private let guruProfileStore = GATIVXGuruProfileStore()
    private let missionProfileStore = GATIVXMissionProfileStore()
    @State private var missionProfile = GATIVXMissionProfile()
    @State private var manualMissionWeightDraft = ""
    @State private var missionProfileStatus = ""
    @State private var email = ""
    @State private var mobileNumber = ""
    @State private var password = ""
    @State private var recoveryPassword = ""
    @FocusState private var focusedAuthField: GATIVXAuthField?
    @State private var isCreatingAccount = false
    @AppStorage("gativx.motion.dailyTrackingEnabled") private var motionMonitoringEnabled = false
    @AppStorage("gativx.motion.dailyTrackingAccountID") private var motionTrackingAccountID = ""
    @State private var profileName = ""
    @State private var profileAge = 0
    @State private var profileDateOfBirth = ""
    @State private var profileGender = "Prefer not to say"
    @State private var profileHeightCentimetres = 0.0
    @State private var profileWeightKilograms = 0.0
    @State private var profileTargetWeightKilograms = 0.0
    @State private var profileStartingWeightKilograms = 0.0
    @State private var profileSetupCompleted = false
    @State private var profileFoodPreference = "Vegetarian"
    @State private var profileFitnessGoal = "Improve overall fitness"
    @State private var profileVersion = 0
    @State private var profileIsStale = true
    @State private var profileNameDraft = ""
    @State private var profileDOB = Date()
    @State private var profileHeightDraft = ""
    @State private var profileWeightDraft = ""
    @State private var profileTargetDraft = ""
    @FocusState private var focusedProfileSetupField: GATIVXProfileSetupField?
    @State private var pedometer = CMPedometer()
    private var motionDataAccountScope: String {
        if let accountID = cloud.authenticatedUserID?.trimmingCharacters(in: .whitespacesAndNewlines),
           !accountID.isEmpty {
            return accountID
        }
        if isGuestDemoMode { return "demo-\(demoSessionID)" }
        return cloud.isSignedIn ? "unverified-account" : "guest"
    }
    private var motionActiveMinuteStore: MotionActiveMinuteStore {
        MotionActiveMinuteStore(accountScope: motionDataAccountScope)
    }
    @State private var livePedometer = CMPedometer()
    @State private var liveMotionMonitorDay: Date?
    @State private var selectedActivity = "Walking"
    @State private var sessionSteps: Int?
    @State private var sessionMotionDistanceMeters: Double?
    @State private var activityHistory: [ActivitySessionRecord] = []
    @State private var historyStatus = ""
    @State private var isImportingActivityBackup = false
    @State private var pendingBackupImport: LegacyActivityBackupImport?
    @State private var pendingBackupImportName = ""
    @State private var showingBackupImportPreview = false
    @State private var backupImportAlert: String?
    @State private var importedDailyStepsArchive: [String: Int] = [:]
    @State private var importedArchiveStatus = "No legacy activity daily totals imported."
    @State private var sessionStarted: Date?
    @State private var sessionSegmentStarted: Date?
    @State private var accumulatedSessionSteps = 0
    @State private var accumulatedSessionDistanceMeters = 0.0
    @State private var isSessionPaused = false
    @State private var pauseStartedAt: Date?
    @State private var totalPausedDuration: TimeInterval = 0
    @State private var isFinishingSession = false
    @State private var activeSessionID: UUID?
    @State private var sessionStatus = "Start a session to count steps."
    @State private var liveMotionSteps: Int?
    // Core Motion can be requested from the settings toggle, initial view appearance,
    // and scene activation. Keep the pedometer subscription idempotent so lifecycle
    // callbacks cannot repeatedly stop and restart the same sensor stream.
    @State private var liveMotionMonitorRunning = false
    @State private var liveMotionDistanceMeters: Double?
    @State private var liveMotionFloorsAscended: Int?
    @State private var liveMotionCurrentPaceSecondsPerMeter: Double?
    @State private var liveMotionCadenceStepsPerSecond: Double?
    @State private var liveMotionActiveMinutes: Int?
    @State private var waterIntakeMillilitres: Int?
    @State private var waterIntakeStatus = "No water logged yet."
    @State private var waterGoalMillilitres = 2_000
    private var dailyWaterIntakeStore: DailyWaterIntakeStore {
        let accountScope = isGuestDemoMode
            ? "demo-\(demoSessionID)"
            : (cloud.isSignedIn ? (cloud.authenticatedUserID ?? "unverified-account") : "local-guest")
        return DailyWaterIntakeStore(accountScope: accountScope)
    }
    @State private var stretchCompleted = false
    @State private var sleepRoutineCompleted = false
    @State private var sessionFloorsAscended: Int?
    @State private var sessionCurrentPaceSecondsPerMeter: Double?
    @State private var sessionCadenceStepsPerSecond: Double?
    @State private var motionStatus = "Checking iPhone pedometer…"
    @State private var lastMotionCloudSyncAt: Date?
    @State private var lastMotionCloudSteps: Int = -1

    /// Foreground live sensor feed. This is shown separately from HealthKit's
    /// deduplicated all-source daily total; never add the two together.
    private func stopLiveMotionMonitor() {
        liveMotionMonitorRunning = false
        liveMotionMonitorDay = nil
        livePedometer.stopUpdates()
    }

    private func startLiveMotionMonitor() {
        guard !liveMotionMonitorRunning else { return }
        guard motionMonitoringEnabled else {
            stopLiveMotionMonitor()
            motionStatus = "Daily iPhone step tracking is off. Enable Motion & Fitness in Profile to show live steps."
            return
        }
        guard motionTrackingMatchesCurrentContext else {
            motionMonitoringEnabled = false
            motionTrackingAccountID = ""
            stopLiveMotionMonitor()
            liveMotionSteps = nil
            liveMotionDistanceMeters = nil
            motionStatus = "Daily iPhone step tracking was paused because the GATIVX account changed. Enable it again for this account."
            return
        }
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
        let calendar = Calendar.current
        let now = Date()
        let start = calendar.startOfDay(for: now)
        liveMotionMonitorDay = start
        liveMotionActiveMinutes = motionActiveMinuteStore.count(for: now)
        liveMotionMonitorRunning = true
        livePedometer.startUpdates(from: start) { data, error in
            DispatchQueue.main.async {
                guard self.liveMotionMonitorDay == start else { return }
                guard self.motionMonitoringEnabled, self.motionTrackingMatchesCurrentContext else {
                    self.stopLiveMotionMonitor()
                    return
                }
                if let error {
                    self.motionStatus = "iPhone pedometer error: " + error.localizedDescription
                    self.stopLiveMotionMonitor()
                    return
                }
                guard let data else {
                    self.motionStatus = "Waiting for the iPhone pedometer to return today's steps."
                    return
                }
                let now = Date()
                // Core Motion updates are cumulative from the requested start date.
                // If this monitor crosses local midnight, discard its previous-day
                // snapshot and restart from the new day's boundary before saving or
                // syncing anything under today's date.
                guard calendar.isDate(now, inSameDayAs: start) else {
                    self.liveMotionSteps = nil
                    self.liveMotionDistanceMeters = nil
                    self.liveMotionActiveMinutes = self.motionActiveMinuteStore.count(for: now)
                    self.stopLiveMotionMonitor()
                    self.startLiveMotionMonitor()
                    return
                }
                let steps = data.numberOfSteps.intValue
                let distance = data.distance?.doubleValue
                self.liveMotionSteps = steps
                self.liveMotionDistanceMeters = distance
                self.motionActiveMinuteStore.saveDailySteps(steps, at: now)
                self.liveMotionFloorsAscended = data.floorsAscended?.intValue
                self.liveMotionCurrentPaceSecondsPerMeter = data.currentPace?.doubleValue
                self.liveMotionCadenceStepsPerSecond = data.currentCadence?.doubleValue
                self.liveMotionActiveMinutes = self.motionActiveMinuteStore.record(
                    cadenceStepsPerSecond: data.currentCadence?.doubleValue,
                    at: now
                )
                self.motionStatus = "iPhone pedometer · updated " + now.formatted(date: .omitted, time: .shortened)
                let enoughTime = self.lastMotionCloudSyncAt.map { now.timeIntervalSince($0) >= 60 } ?? true
                let meaningfulChange = self.lastMotionCloudSteps < 0 || steps - self.lastMotionCloudSteps >= 100
                if self.cloud.isSignedIn,
                   let ownerID = self.cloud.authenticatedUserID,
                   self.motionTrackingAccountID == ownerID,
                   (enoughTime || meaningfulChange) {
                    Task {
                        guard self.cloud.authenticatedUserID == ownerID,
                              self.motionTrackingMatchesCurrentContext else { return }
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
    private func updateMotionMonitoringPreference(_ enabled: Bool) {
        if enabled {
            if cloud.isSignedIn {
                guard let accountID = cloud.authenticatedUserID else {
                    motionMonitoringEnabled = false
                    motionTrackingAccountID = ""
                    motionStatus = "Motion tracking was not enabled because the signed-in account could not be verified."
                    return
                }
                motionTrackingAccountID = accountID
            } else {
                motionTrackingAccountID = ""
            }
            motionMonitoringEnabled = true
            startLiveMotionMonitor()
        } else {
            motionMonitoringEnabled = false
            motionTrackingAccountID = ""
            stopLiveMotionMonitor()
            liveMotionSteps = nil
            liveMotionDistanceMeters = nil
            motionStatus = "Daily iPhone step tracking is off. Your saved activities are unchanged."
        }
    }

    private var motionTrackingMatchesCurrentContext: Bool {
        GATIVXAccountBinding.matches(
            storedAccountID: motionTrackingAccountID.isEmpty ? nil : motionTrackingAccountID,
            currentAccountID: cloud.authenticatedUserID,
            isSignedIn: cloud.isSignedIn || cloud.authenticatedUserID != nil
        )
    }

    /// Never leave a previous member's live sensor snapshot visible after an
    /// authentication transition. Persisted history is read from the new scope.
    private func resetLiveMotionSnapshotForAccountChange() {
        stopLiveMotionMonitor()
        liveMotionSteps = nil
        liveMotionDistanceMeters = nil
        liveMotionFloorsAscended = nil
        liveMotionCurrentPaceSecondsPerMeter = nil
        liveMotionCadenceStepsPerSecond = nil
        liveMotionActiveMinutes = nil
        lastMotionCloudSyncAt = nil
        lastMotionCloudSteps = -1
        motionStatus = "Daily iPhone step tracking is off. Enable Motion & Fitness for this account to show live steps."
    }

    private var canAccessCurrentRouteDraft: Bool {
        guard routeRecorder.activitySessionID != nil else { return true }
        if isGuestDemoMode { return routeRecorder.activityOwnerID == demoSessionID }
        return ActivitySessionOwnership.canAccessDraft(
            ownerID: routeRecorder.activityOwnerID,
            isSignedIn: cloud.isSignedIn,
            authenticatedUserID: cloud.authenticatedUserID
        )
    }

    private var visibleActivityHistory: [ActivitySessionRecord] {
        if cloud.isSignedIn {
            guard let ownerID = cloud.authenticatedUserID else { return [] }
            return activityHistory.filter { $0.ownerID == ownerID }
        }
        // Guest/local-only activities are visible only while no cloud account is active.
        if isGuestDemoMode {
            return activityHistory.filter { $0.ownerID == demoSessionID }
        }
        return activityHistory.filter { $0.ownerID == nil }
    }

    /// The idle Activity screen shows the latest saved record instead of leaving
    /// the previous session's live step count beside a misleading "Not started" state.
    private var mostRecentSavedActivity: ActivitySessionRecord? {
        visibleActivityHistory.max { $0.finishedAt < $1.finishedAt }
    }

    private func loadActivityHistory() {
        do {
            activityHistory = try activityStore.load()
            let visibleCount = visibleActivityHistory.count
            historyStatus = visibleCount == 0
                ? "No completed activities saved for this account yet."
                : "Loaded \(visibleCount) account-matched activities from this iPhone."
        } catch {
            historyStatus = "Saved activity history could not be read. Existing data has been left untouched."
        }
    }

    private func beginGuestDemo() {
        guard !cloud.isSignedIn else { return }
        clearMemberProfileState(status: "Guest demo profile is temporary and will not be persisted.")
        demoSessionID = UUID().uuidString
        isGuestDemoMode = true
        didSaveStartingProfile = false
        localModeEntered = false
        profileSetupCompleted = false
        profileFoodPreference = "Vegetarian"
        profileFitnessGoal = "Improve overall fitness"
        profileNameDraft = ""
        profileHeightDraft = ""
        profileWeightDraft = ""
        profileTargetDraft = ""
        profileDOB = Date()
        profileHeightInput = ""
        profileWeightInput = ""
        profileTargetWeightInput = ""
        selectedTab = 0
        activityHistory = []
        loadGuruProfile(for: demoSessionID)
        loadMissionProfile(for: demoSessionID)
        loadMemberProfilePhoto()
        loadActivityHistory()
    }

    private func endGuestDemo() {
        guard isGuestDemoMode else { return }
        stopLiveMotionMonitor()
        if routeRecorder.activityOwnerID == demoSessionID { routeRecorder.clearDraft() }
        isGuestDemoMode = false
        clearMemberProfileState(status: "Reloading the authoritative cloud profile…")
        if let accountID = cloud.authenticatedUserID { refreshMemberProfileFromCloud(for: accountID) }
        localModeEntered = false
        selectedTab = 0
        profileHeightInput = formattedProfileMeasurement(profileHeightCentimetres)
        profileWeightInput = formattedProfileMeasurement(profileWeightKilograms)
        profileTargetWeightInput = formattedProfileMeasurement(profileTargetWeightKilograms)
        loadGuruProfile(for: cloud.authenticatedUserID)
        loadMissionProfile(for: cloud.authenticatedUserID)
        loadMemberProfilePhoto()
        loadActivityHistory()
    }

    private func loadMemberProfilePhoto() {
        profilePhotoData = nil
        do {
            profilePhotoData = try memberProfilePhotoStore.load()
            if profilePhotoData != nil {
                profilePhotoStatus = "Member photo saved for this account on this iPhone only."
            } else {
                profilePhotoStatus = "No profile photo saved for this account on this iPhone."
            }
        } catch {
            // Keep an unreadable original file in place for recovery.
            profilePhotoStatus = "Saved member photo could not be read. The original file was preserved."
        }
    }

    @MainActor
    private func saveMemberProfilePhoto(_ item: PhotosPickerItem) async {
        do {
            guard let sourceData = try await item.loadTransferable(type: Data.self),
                  let sourceImage = UIImage(data: sourceData) else {
                profilePhotoStatus = "The selected photo could not be opened. Your current photo was not changed."
                return
            }

            let longestSide = max(sourceImage.size.width, sourceImage.size.height)
            guard longestSide > 0 else {
                profilePhotoStatus = "The selected photo has invalid dimensions. Your current photo was not changed."
                return
            }
            let scale = min(1, 512 / longestSide)
            let targetSize = CGSize(
                width: max(1, (sourceImage.size.width * scale).rounded(.down)),
                height: max(1, (sourceImage.size.height * scale).rounded(.down))
            )
            let renderer = UIGraphicsImageRenderer(size: targetSize)
            let resizedImage = renderer.image { _ in
                sourceImage.draw(in: CGRect(origin: .zero, size: targetSize))
            }
            guard let jpegData = resizedImage.jpegData(compressionQuality: 0.82) else {
                profilePhotoStatus = "The selected photo could not be prepared. Your current photo was not changed."
                return
            }

            try memberProfilePhotoStore.save(jpegData)
            profilePhotoData = jpegData
            profilePhotoStatus = "Member photo saved and verified on this iPhone. It is not uploaded."
        } catch {
            profilePhotoStatus = "Member photo was not changed: " + error.localizedDescription
        }
    }

    private func removeMemberProfilePhoto() {
        do {
            try memberProfilePhotoStore.delete()
            profilePhotoData = nil
            selectedProfilePhoto = nil
            profilePhotoStatus = "Member photo removed from this iPhone."
        } catch {
            profilePhotoStatus = "Member photo could not be removed: " + error.localizedDescription
        }
    }

    private func handleActivityBackupSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            backupImportAlert = "Could not open the selected backup: " + error.localizedDescription
        case .success(let urls):
            guard let url = urls.first else { return }
            let hasSecurityScope = url.startAccessingSecurityScopedResource()
            defer {
                if hasSecurityScope { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let backup = try LegacyActivityBackupImporter().decode(data)
                pendingBackupImport = backup
                pendingBackupImportName = url.lastPathComponent
                showingBackupImportPreview = true
            } catch {
                backupImportAlert = "The selected file was not imported: " + error.localizedDescription
            }
        }
    }

    private func commitActivityBackupImport(assignToCurrentAccount: Bool) {
        guard let pendingBackupImport else { return }

        let ownerID: String?
        if assignToCurrentAccount {
            guard cloud.isSignedIn, let authenticatedUserID = cloud.authenticatedUserID else {
                backupImportAlert = "Sign in to the intended GATIVX account before choosing account sync. No data was changed."
                return
            }
            ownerID = authenticatedUserID
        } else {
            ownerID = nil
        }

        let importer = LegacyActivityBackupImporter()
        let importedRecords = importer.assigningOwnerID(ownerID, to: pendingBackupImport.activities)
        do {
            let archiveResult: ImportedDailyStepsArchiveStore.MergeResult?
            if pendingBackupImport.dailyStepsByDay.isEmpty {
                archiveResult = nil
            } else {
                archiveResult = try importedDailyStepsArchiveStore.merge(pendingBackupImport.dailyStepsByDay)
                importedDailyStepsArchive = try importedDailyStepsArchiveStore.load()
                importedArchiveStatus = "\(importedDailyStepsArchive.count) historical day(s) archived locally; separate from Apple Health."
            }

            let existing = try activityStore.load()
            let existingIDs = Set(existing.map(\.id))
            let merged = importer.merging(importedRecords, into: existing)
            let newIDs = Set(importedRecords.map(\.id)).subtracting(existingIDs)

            try activityStore.save(merged)
            let verified = try activityStore.load()
            let verifiedIDs = Set(verified.map(\.id))
            guard newIDs.isSubset(of: verifiedIDs) else {
                throw NSError(
                    domain: "GATIVXLegacyBackupImport",
                    code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "The imported activity history did not pass read-back verification."]
                )
            }

            activityHistory = verified
            historyStatus = "Saved activity history verified · \(visibleActivityHistory.count) activities visible for this account"
            if assignToCurrentAccount {
                syncSavedActivitySessions()
            }

            let destination = assignToCurrentAccount
                ? "this iPhone, linked to your signed-in GATIVX account"
                : "this iPhone only"
            let duplicateCount = importedRecords.count - newIDs.count
            let visibilityNote = (!assignToCurrentAccount && cloud.isSignedIn)
                ? " Local-only imports remain separate from the signed-in account and are hidden until you switch to guest mode."
                : ""
            let dailySummary: String
            if let archiveResult {
                dailySummary = " \(archiveResult.addedDays) historical daily total(s) archived on this iPhone; \(archiveResult.preservedExistingDays) existing date(s) kept unchanged. These totals are not merged into Apple Health or cloud step totals."
            } else {
                dailySummary = " No historical daily totals were present in this backup."
            }
            backupImportAlert = "Import verified: \(newIDs.count) new activity session(s) saved to \(destination); \(duplicateCount) duplicate session(s) were left unchanged." + dailySummary + visibilityNote
        } catch {
            backupImportAlert = "Import could not be fully verified: " + error.localizedDescription + ". Any daily totals already archived remain safe; re-import the same backup to retry without duplicating sessions. Keep the original backup."
        }
        self.pendingBackupImport = nil
    }

    private func loadLegacyActivityDailyStepsArchive() {
        // Imported history can contain many dates. Never decode and validate the
        // archive synchronously while SwiftUI is presenting the Profile tab.
        let store = importedDailyStepsArchiveStore
        DispatchQueue.global(qos: .utility).async {
            let result = Result { try store.load() }
            DispatchQueue.main.async {
                switch result {
                case .success(let archive):
                    importedDailyStepsArchive = archive
                    importedArchiveStatus = archive.isEmpty
                        ? "No legacy activity daily totals imported."
                        : "\(archive.count) historical day(s) archived locally; separate from Apple Health."
                case .failure:
                    // An unreadable archive is never treated as an empty archive;
                    // the store leaves the original file untouched.
                    importedArchiveStatus = "Imported daily-step archive could not be read. Original data was preserved."
                }
            }
        }
    }

    private func syncCurrentMotionSnapshotToCloud() {
        guard cloud.isSignedIn,
              let ownerID = cloud.authenticatedUserID,
              motionTrackingMatchesCurrentContext,
              motionTrackingAccountID == ownerID,
              let steps = liveMotionSteps else { return }
        let snapshotDate = Date()
        let distance = liveMotionDistanceMeters
        Task {
            guard cloud.authenticatedUserID == ownerID,
                  motionTrackingMatchesCurrentContext else { return }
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
        guard cloud.isSignedIn, let ownerID = cloud.authenticatedUserID else { return }

        let history: [ActivitySessionRecord]
        do {
            history = try activityStore.load()
        } catch {
            // Corrupt local history must never masquerade as an empty history.
            historyStatus = "Cloud sync paused: saved activity history could not be read. Existing data was not changed."
            return
        }

        // Only backfill records explicitly bound to this authenticated account.
        // Legacy and guest records remain local until their ownership can be verified.
        // Metadata-only imported sessions have no deliverable step or route payload:
        // keep them in account-linked local history instead of creating a stuck cloud retry.
        let accountRecords = history.filter { $0.ownerID == ownerID }
        for record in accountRecords where record.hasCloudSyncPayload {
            cloud.enqueueActivitySession(record)
        }
        let localOnlyCount = accountRecords.filter { !$0.hasCloudSyncPayload }.count
        if localOnlyCount > 0 {
            historyStatus = "Account-linked history saved on this iPhone; \(localOnlyCount) session(s) have no measured steps or GPS route and were not queued for cloud sync."
        }
        Task { await cloud.retryPendingActivitySessions() }
    }
    private func startActivitySession() {
        guard sessionStarted == nil,
              !isFinishingSession,
              routeRecorder.recoveredStartedAt == nil,
              !routeRecorder.hasUnreadableDraft else { return }
        let start = Date()
        sessionStarted = start
        sessionSegmentStarted = start
        accumulatedSessionSteps = 0
        accumulatedSessionDistanceMeters = 0
        isSessionPaused = false
        pauseStartedAt = nil
        totalPausedDuration = 0
        activeSessionID = UUID()
        sessionSteps = nil
        sessionMotionDistanceMeters = nil
        sessionFloorsAscended = nil
        sessionCurrentPaceSecondsPerMeter = nil
        sessionCadenceStepsPerSecond = nil
        // GPS recording is independent of the motion sensor. A device without
        // CMPedometer must still be able to record and save a complete route.
        guard cloud.isSignedIn || isGuestDemoMode || localModeEntered else {
            sessionStatus = "Sign in to your GATIVX account before starting an activity."
            return
        }
        routeRecorder.start(activity: selectedActivity, ownerID: isGuestDemoMode ? demoSessionID : cloud.authenticatedUserID)
        activeSessionID = routeRecorder.activitySessionID
        // GPS distance is recorded independently; Core Motion supplies steps.
        // Never add GPS-derived estimates to the pedometer's measured step count.
        let gpsStartStatus = "0 GPS fixes · 0.00 km · waiting for first accurate GPS fix"
        guard CMPedometer.isStepCountingAvailable() else {
            sessionStatus = "Recording GPS route for " + selectedActivity.lowercased() + " · step counter unavailable · " + gpsStartStatus
            return
        }
        // Keep the count unknown until Core Motion returns a measured value.
        // Starting a session must never manufacture a zero-step activity record.
        sessionStatus = "Starting iPhone pedometer for " + selectedActivity.lowercased() + " · " + gpsStartStatus
        pedometer.startUpdates(from: start) { data, error in
            DispatchQueue.main.async {
                if let error { self.sessionStatus = "GPS is recording · \(self.routeRecorder.points.count) GPS fixes · " + String(format: "%.2f km", self.routeRecorder.routeDistanceMeters / 1000) + " · motion step count unavailable: " + error.localizedDescription; return }
                if let segmentSteps = data?.numberOfSteps.intValue {
                    self.sessionSteps = self.accumulatedSessionSteps + segmentSteps
                }
                if let segmentDistance = data?.distance?.doubleValue {
                    self.sessionMotionDistanceMeters = self.accumulatedSessionDistanceMeters + segmentDistance
                }
                self.sessionFloorsAscended = data?.floorsAscended?.intValue
                self.sessionCurrentPaceSecondsPerMeter = data?.currentPace?.doubleValue
                self.sessionCadenceStepsPerSecond = data?.currentCadence?.doubleValue
                let gpsSummary = "\(self.routeRecorder.points.count) GPS fixes · " + String(format: "%.2f km", self.routeRecorder.routeDistanceMeters / 1000)
                self.sessionStatus = "iPhone pedometer active · measured Core Motion steps kept separate · " + gpsSummary
                _ = self.motionActiveMinuteStore.record(cadenceStepsPerSecond: data?.currentCadence?.doubleValue, at: Date())
                self.liveMotionActiveMinutes = self.motionActiveMinuteStore.count(for: Date())
            }
        }
    }
    private var activeSessionElapsedSeconds: TimeInterval {
        guard let sessionStarted else { return 0 }
        let end = isSessionPaused ? (pauseStartedAt ?? Date()) : Date()
        return max(0, end.timeIntervalSince(sessionStarted) - totalPausedDuration)
    }

    private func formattedSessionElapsed(at date: Date) -> String {
        guard let sessionStarted else { return "00:00:00" }
        let end = isSessionPaused ? (pauseStartedAt ?? date) : date
        let seconds = Int(max(0, end.timeIntervalSince(sessionStarted) - totalPausedDuration))
        return String(format: "%02d:%02d:%02d", seconds / 3_600, (seconds / 60) % 60, seconds % 60)
    }

    private func pauseActivitySession() {
        guard let segmentStart = sessionSegmentStarted,
              sessionStarted != nil,
              !isSessionPaused,
              !isFinishingSession else { return }
        isFinishingSession = true
        let pausedAt = Date()
        pedometer.stopUpdates()
        routeRecorder.stop()

        let completePause: (CMPedometerData?) -> Void = { data in
            DispatchQueue.main.async {
                if let measuredSteps = data?.numberOfSteps.intValue {
                    self.accumulatedSessionSteps += measuredSteps
                    self.sessionSteps = self.accumulatedSessionSteps
                } else if let lastReading = self.sessionSteps {
                    self.accumulatedSessionSteps = lastReading
                }
                if let measuredDistance = data?.distance?.doubleValue {
                    self.accumulatedSessionDistanceMeters += measuredDistance
                    self.sessionMotionDistanceMeters = self.accumulatedSessionDistanceMeters
                } else if let lastDistance = self.sessionMotionDistanceMeters {
                    self.accumulatedSessionDistanceMeters = lastDistance
                }
                self.sessionSegmentStarted = nil
                self.isSessionPaused = true
                self.pauseStartedAt = pausedAt
                self.isFinishingSession = false
                self.sessionStatus = "Activity paused. Your steps and GPS route are retained on this iPhone."
            }
        }

        if CMPedometer.isStepCountingAvailable(), pausedAt > segmentStart {
            pedometer.queryPedometerData(from: segmentStart, to: pausedAt) { data, _ in
                completePause(data)
            }
        } else {
            completePause(nil)
        }
    }

    private func resumeActivitySession() {
        guard sessionStarted != nil, isSessionPaused, !isFinishingSession else { return }
        let resumedAt = Date()
        if let pauseStartedAt {
            totalPausedDuration += max(0, resumedAt.timeIntervalSince(pauseStartedAt))
        }
        pauseStartedAt = nil
        isSessionPaused = false
        sessionSegmentStarted = resumedAt
        routeRecorder.resumeRecovered()
        guard CMPedometer.isStepCountingAvailable() else {
            sessionStatus = "GPS recording resumed. The iPhone pedometer is unavailable; existing measured steps are preserved."
            return
        }
        pedometer.startUpdates(from: resumedAt) { data, error in
            DispatchQueue.main.async {
                if let error {
                    self.sessionStatus = "GPS resumed; this segment's step reading is unavailable: " + error.localizedDescription
                    return
                }
                if let segmentSteps = data?.numberOfSteps.intValue {
                    self.sessionSteps = self.accumulatedSessionSteps + segmentSteps
                }
                if let segmentDistance = data?.distance?.doubleValue {
                    self.sessionMotionDistanceMeters = self.accumulatedSessionDistanceMeters + segmentDistance
                }
                self.sessionFloorsAscended = data?.floorsAscended?.intValue
                self.sessionCurrentPaceSecondsPerMeter = data?.currentPace?.doubleValue
                self.sessionCadenceStepsPerSecond = data?.currentCadence?.doubleValue
                _ = self.motionActiveMinuteStore.record(cadenceStepsPerSecond: data?.currentCadence?.doubleValue, at: Date())
                self.liveMotionActiveMinutes = self.motionActiveMinuteStore.count(for: Date())
            }
        }
        sessionStatus = "Activity resumed. GPS and iPhone pedometer are recording."
    }

    private func finishActivitySession() {
        guard !isFinishingSession, let start = sessionStarted else { return }
        let isRecoveredSession = routeRecorder.recoveredStartedAt != nil
        let recoveredFinishAt = isRecoveredSession ? routeRecorder.recoveredFinishAt : nil
        guard !isRecoveredSession || recoveredFinishAt != nil else {
            // A recovered session with no GPS timestamp has no trustworthy end
            // time. Resume recording instead of inventing a duration at relaunch.
            routeRecorder.resumeRecovered()
            sessionStatus = "Recovered activity has no recorded GPS finish time yet. " + routeRecorder.status + " Keep the session open and finish after a location fix is recorded."
            return
        }
        isFinishingSession = true
        let recordID = routeRecorder.activitySessionID ?? activeSessionID ?? UUID()
        activeSessionID = recordID
        sessionStatus = "Finishing activity and saving your route…"
        let activity = selectedActivity
        pedometer.stopUpdates()
        routeRecorder.stop()
        let routePoints = routeRecorder.points
        let finishedAt = isRecoveredSession
            ? (routeRecorder.recoveredFinishAt ?? recoveredFinishAt ?? start)
            : Date()
        // Keep route persistence independent of the optional pedometer result.
        let saveRecord: (Int?, Double?) -> Void = { queriedSteps, queriedDistance in
            DispatchQueue.main.async {
                guard self.isFinishingSession, self.sessionStarted == start else { return }
                let finalSteps = queriedSteps.map { self.accumulatedSessionSteps + $0 }
                    ?? (isRecoveredSession && self.accumulatedSessionSteps == 0 ? nil : self.sessionSteps)
                guard finalSteps != nil || !routePoints.isEmpty else {
                    // Do not discard an activity just because both sensors failed
                    // to return data. Keep the active session identity and durable
                    // route draft so the member can retry or recover it.
                    self.sessionSteps = nil
                    // Keep the original session ID and draft, and resume GPS so
                    // the member can continue recording after a sensor/permission failure.
                    self.routeRecorder.resumeRecovered()
                    self.sessionStatus = "No verified step count or GPS points were received. Nothing was saved or counted. Your session remains available. " + self.routeRecorder.status + " Check Motion & Location permissions, then retry Finish & Save."
                    self.isFinishingSession = false
                    return
                }
                let finalDistance = queriedDistance.map { self.accumulatedSessionDistanceMeters + $0 }
                    ?? (self.accumulatedSessionDistanceMeters > 0 ? self.accumulatedSessionDistanceMeters : self.sessionMotionDistanceMeters)
                let reportMovingDuration: Int? = isRecoveredSession
                    ? nil
                    : Int(max(0, self.activeSessionElapsedSeconds).rounded())
                let reportBodyWeight: Double? = (!isRecoveredSession && (25...350).contains(self.profileWeightKilograms))
                    ? self.profileWeightKilograms
                    : nil
                let record = ActivitySessionRecord(
                    id: recordID,
                    activity: activity,
                    startedAt: start,
                    finishedAt: finishedAt,
                    steps: finalSteps,
                    routePoints: routePoints,
                    motionDistanceMeters: finalDistance,
                    activeDurationSeconds: reportMovingDuration,
                    bodyWeightKgAtSession: reportBodyWeight,
                    ownerID: self.routeRecorder.activityOwnerID
                )
                var history: [ActivitySessionRecord]
                do {
                    history = try self.activityStore.load()
                } catch {
                    // Never replace an unreadable history with an empty array.
                    self.sessionStatus = "Could not read existing activity history. Your current route draft is preserved; no saved history was replaced. You can retry saving."
                    self.isFinishingSession = false
                    return
                }
                // Reconcile a crash-recovered copy with the already-written session.
                // Do not clear the GPS draft until this merged record is verified on disk.
                history = self.activityStore.upserting(record, into: history)
                do {
                    // Atomic file replacement plus a read-back check protects the route draft.
                    try self.activityStore.save(history)
                    let persistedHistory = try self.activityStore.load()
                    guard self.activityStore.containsVerifiedRecord(record, in: persistedHistory) else {
                        throw NSError(domain: "GATIVXActivityStorage", code: 1, userInfo: [NSLocalizedDescriptionKey: "The saved activity could not be read back and verified. Your GPS draft remains preserved."])
                    }
                    self.activityHistory = persistedHistory
                    self.historyStatus = "Saved on this iPhone · \(self.visibleActivityHistory.count) activities for this account"
                    self.sessionSteps = finalSteps
                    let stepSummary = finalSteps.map { $0.formatted() + " steps" } ?? "step count unavailable"
                    let routeSummary = routePoints.isEmpty ? "GPS route unavailable (0 points)" : "GPS route saved · " + String(format: "%.2f km", record.gpsDistanceMeters / 1000)
                    self.sessionStatus = activity + " saved · " + stepSummary + " · " + routeSummary
                    self.sessionStarted = nil
                    self.sessionSegmentStarted = nil
                    self.activeSessionID = nil
                    self.accumulatedSessionSteps = 0
                    self.accumulatedSessionDistanceMeters = 0
                    self.isSessionPaused = false
                    self.pauseStartedAt = nil
                    self.totalPausedDuration = 0
                    self.isFinishingSession = false
                    self.syncSavedActivitySessions()
                    if self.health.isAvailable {
                        self.health.saveActivityWorkout(
                            id: record.id,
                            ownerID: record.ownerID,
                            activity: record.activity,
                            startedAt: record.startedAt,
                            finishedAt: record.finishedAt,
                            steps: record.steps,
                            distanceMeters: record.gpsDistanceMeters > 0 ? record.gpsDistanceMeters : record.motionDistanceMeters
                        ) { result in
                            switch result {
                            case .success:
                                self.sessionStatus = activity + " saved on this iPhone and exported to Apple Health · " + stepSummary + " · " + routeSummary
                                self.health.refreshOnForeground()
                            case .failure(let error):
                                self.sessionStatus = activity + " saved on this iPhone; optional Apple Health export needs attention: " + error.localizedDescription
                            }
                        }
                    }
                    // The HealthKit method durably enqueues and reads back its outbox
                    // synchronously before starting asynchronous export. Keep the GPS
                    // draft until that enqueue attempt has happened: a crash after the
                    // history write can then recover and retry the same session UUID.
                    self.routeRecorder.clearDraft()
                } catch {
                    self.sessionStatus = "Could not save this activity on this iPhone: " + error.localizedDescription + ". Your GPS draft remains preserved; tap Finish & save activity to retry."
                    self.sessionStarted = start
                    self.isFinishingSession = false
                }
            }
        }
        // Query only the currently active sensor segment. Paused segments have
        // already been queried and accumulated, so their steps are never counted twice.
        if let segmentStart = sessionSegmentStarted,
           CMPedometer.isStepCountingAvailable(),
           finishedAt > segmentStart {
            pedometer.queryPedometerData(from: segmentStart, to: finishedAt) { data, _ in
                saveRecord(data?.numberOfSteps.intValue, data?.distance?.doubleValue)
            }
        } else {
            saveRecord(nil, nil)
        }
    }

    /// Core Motion is the primary live daily step source. HealthKit is the
    /// measured fallback when Core Motion has no current reading; totals are never added.
    private var displayedDailySteps: Int? { liveMotionSteps ?? health.todaySteps }

    private var displayedDailyDistanceKm: Double? {
        if let distanceKm = health.todayWalkingRunningDistanceKm { return distanceKm }
        if let liveMotionDistanceMeters { return liveMotionDistanceMeters / 1_000 }
        return nil
    }

    /// The Active Calories ring represents Apple's measured all-source active-energy
    /// aggregate only. A Core Motion estimate must never be presented as an Apple Health
    /// measurement or silently substituted when HealthKit has no readable value.
    private var displayedActiveCaloriesKcal: Int? {
        health.todayActiveEnergyKcal
    }

    private var dailySummaryEstimatedActiveCaloriesKcal: Int? {
        MotionFitnessMetrics.estimatedActiveCalories(
            distanceMeters: liveMotionDistanceMeters,
            bodyWeightKg: profileWeightKilograms
        )
    }

    private var displayedExerciseMinutes: Int? { health.todayExerciseMinutes ?? liveMotionActiveMinutes }

    private var displayedStepSource: String {
        if liveMotionSteps != nil { return "iPhone Core Motion · live daily steps" }
        if health.todaySteps != nil { return "Apple Health · aggregated fallback" }
        return motionStatus
    }

    private var recommendedNormalBMIMaintenanceWeightKg: Double? {
        guard (100...250).contains(profileHeightCentimetres) else { return nil }
        let heightMetres = profileHeightCentimetres / 100
        return 22 * heightMetres * heightMetres
    }

    private var effectiveWeightGoalKg: Double? {
        if profileTargetWeightKilograms > 0 { return profileTargetWeightKilograms }
        guard let bmiTarget = recommendedNormalBMIMaintenanceWeightKg else { return nil }
        if let bmi = MotionFitnessMetrics.bmi(heightCentimetres: profileHeightCentimetres, weightKilograms: profileWeightKilograms),
           (18.5...24.9).contains(bmi) {
            return profileWeightKilograms
        }
        return bmiTarget
    }

    private var weightGoalProgress: Double? {
        guard profileStartingWeightKilograms > 0,
              profileWeightKilograms > 0,
              let target = effectiveWeightGoalKg else { return nil }
        let start = profileStartingWeightKilograms
        if abs(start - target) < 0.1 {
            return abs(profileWeightKilograms - target) <= 1 ? 1 : 0
        }
        let raw = start > target
            ? (start - profileWeightKilograms) / (start - target)
            : (profileWeightKilograms - start) / (target - start)
        return min(max(raw, 0), 1)
    }

    private var stepProgress: Double {
        GATIVXRingProgress.fraction(value: displayedDailySteps, goal: dailyStepGoal)
    }

    @AppStorage("gativx.appearance") private var appearanceMode = "system"
    @AppStorage("gativx.localModeEntered") private var localModeEntered = false
    @AppStorage("gativx.activeEnergyGoalKcal") private var activeEnergyGoalKcal = 500
    @AppStorage("gativx.heartPointsGoal") private var heartPointsGoal = 30
    @AppStorage("gativx.dailyStepGoal") private var dailyStepGoal = 10_000
    @State private var selectedTab = 0
    @State private var isGuruPresented = false
    @State private var isModuleMenuPresented = false
    @State private var selectedGATIVXModule: GATIVXModule?
    @State private var previousTabBeforeProfile = 0
    @State private var selectedProfilePhoto: PhotosPickerItem?
    @State private var profilePhotoData: Data?
    @State private var profilePhotoStatus = "No member photo selected."
    @State private var profileLocalSaveStatus = "Profile measurements save automatically on this iPhone."
    @FocusState private var focusedProfileMeasurement: GATIVXProfileMeasurementField?
    @State private var profileHeightInput = ""
    @State private var profileWeightInput = ""
    @State private var profileTargetWeightInput = ""
    @State private var bodyWaistInput = ""
    @State private var bodyWeightInput = ""
    @State private var bodyNeckInput = ""
    @State private var bodyHipInput = ""
    @State private var bodyMeasurementDate = Date()
    @State private var bodyMeasurements: [GATIVXBodyMeasurement] = []
    @State private var isSavingBodyMeasurement = false
    @FocusState private var isGuruFieldFocused: Bool
    @State private var isNotificationsPresented = false
    @State private var guruProfile = GATIVXGuruProfile()
    @State private var guruIkigaiStep = 0
    @State private var guruIkigaiDraft = ""
    @State private var canImportLegacyGuruProfile = false
    @State private var guruProfileStatus = ""

    private var guruIkigaiPrompts: [(key: String, title: String, question: String)] {
        [
            ("healthVision", "Health Ikigai", "What does being healthy let you do in the life you want?"),
            ("sportsJoy", "Sports Ikigai", "Which movement or sport do you genuinely enjoy?"),
            ("love", "What you love", "What activities or moments make you feel most alive?"),
            ("strengths", "What you are good at", "Which strengths could help you keep moving toward your goal?"),
            ("needs", "What the world needs", "Who or what would benefit from the healthier, stronger you?"),
            ("contribution", "How you can contribute", "What meaningful contribution could grow from your interests and strengths?")
        ]
    }

    private var currentGuruIkigaiPrompt: (key: String, title: String, question: String) {
        guruIkigaiPrompts[min(guruIkigaiStep, guruIkigaiPrompts.count - 1)]
    }

    private func moveGuruIkigai(by offset: Int) {
        if !guruIkigaiDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guruProfile.ikigaiAnswers[currentGuruIkigaiPrompt.key] = guruIkigaiDraft
        }
        guruIkigaiStep = min(max(guruIkigaiStep + offset, 0), guruIkigaiPrompts.count - 1)
        guruIkigaiDraft = guruProfile.ikigaiAnswers[currentGuruIkigaiPrompt.key] ?? ""
    }

    private func resetGuruIkigaiDraft(for profile: GATIVXGuruProfile) {
        guruIkigaiStep = guruIkigaiPrompts.firstIndex {
            (profile.ikigaiAnswers[$0.key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        } ?? guruIkigaiPrompts.count - 1
        guruIkigaiDraft = profile.ikigaiAnswers[guruIkigaiPrompts[guruIkigaiStep].key] ?? ""
    }

    private func loadMissionProfile(for accountID: String?) {
        let scope = isGuestDemoMode ? Optional(demoSessionID) : accountID
        guard !cloud.isSignedIn || scope != nil else { missionProfile = GATIVXMissionProfile(); return }
        do {
            missionProfile = try missionProfileStore.load(for: scope)
            manualMissionWeightDraft = missionProfile.latestWeightKg.map { String(format: "%.1f", $0) } ?? ""
            missionProfileStatus = ""
            if let measured = health.latestWeightKg { missionProfileStore.updateHealthKitWeight(measured, in: &missionProfile) }
        } catch {
            missionProfile = GATIVXMissionProfile()
            missionProfileStatus = "Mission profile could not be loaded safely. Existing data was preserved."
        }
    }

    private func saveMissionProfile() {
        guard !cloud.isSignedIn || cloud.authenticatedUserID != nil || isGuestDemoMode else {
            missionProfileStatus = "Mission profile was not saved because the signed-in account could not be verified."; return
        }
        do { try missionProfileStore.save(missionProfile, for: isGuestDemoMode ? demoSessionID : cloud.authenticatedUserID); missionProfileStatus = "" }
        catch { missionProfileStatus = error.localizedDescription }
    }

    private func saveManualMissionWeight(_ draft: String) {
        guard let value = Double(draft) else { missionProfileStatus = "Enter a valid weight in kilograms."; return }
        do { try missionProfileStore.saveManualWeight(value, to: &missionProfile); saveMissionProfile() }
        catch { missionProfileStatus = error.localizedDescription }
    }

    private func loadGuruProfile(for accountID: String?) {
        guard !cloud.isSignedIn || accountID != nil else {
            guruProfile = GATIVXGuruProfile()
            resetGuruIkigaiDraft(for: guruProfile)
            canImportLegacyGuruProfile = false
            guruProfileStatus = "GATIVX could not verify this account's identity. Guru data remains hidden until the account can be verified."
            return
        }
        do {
            let profile = try guruProfileStore.load(for: isGuestDemoMode ? Optional(demoSessionID) : accountID)
            guruProfile = profile
            resetGuruIkigaiDraft(for: profile)
            canImportLegacyGuruProfile = accountID != nil && profile.isEmpty && guruProfileStore.legacyProfile() != nil
            guruProfileStatus = ""
        } catch {
            guruProfile = GATIVXGuruProfile()
            resetGuruIkigaiDraft(for: guruProfile)
            canImportLegacyGuruProfile = false
            guruProfileStatus = "Guru answers could not be loaded safely. The original on-device data was preserved."
        }
    }

    private func saveGuruProfile(_ profile: GATIVXGuruProfile) {
        guard !cloud.isSignedIn || cloud.authenticatedUserID != nil else {
            guruProfileStatus = "Guru data was not saved because the signed-in account identity could not be verified."
            return
        }
        do {
            try guruProfileStore.save(profile, for: isGuestDemoMode ? Optional(demoSessionID) : cloud.authenticatedUserID)
            if !profile.isEmpty { canImportLegacyGuruProfile = false }
            guruProfileStatus = ""
        } catch {
            guruProfileStatus = "Guru answers could not be saved safely: " + error.localizedDescription
        }
    }

    private func importLegacyGuruProfile() {
        guard cloud.isSignedIn, let accountID = cloud.authenticatedUserID else { return }
        do {
            guard let imported = try guruProfileStore.importLegacyProfile(for: accountID) else {
                canImportLegacyGuruProfile = false
                guruProfileStatus = "No unassigned previous Guru answers are available to import."
                return
            }
            guruProfile = imported
            resetGuruIkigaiDraft(for: imported)
            canImportLegacyGuruProfile = false
            guruProfileStatus = "Previous Guru answers were imported into this account on this iPhone."
        } catch {
            guruProfileStatus = "Previous Guru answers could not be imported safely: " + error.localizedDescription
        }
    }

    private var activeGuruJourney: GATIVXGoalJourney? {
        guard guruProfile.journeyStartedAt > 0 else { return nil }
        return GATIVXGoalJourney(
            durationDays: guruProfile.activeJourneyDurationDays > 0 ? guruProfile.activeJourneyDurationDays : guruProfile.journeyDurationDays,
            startedAt: Date(timeIntervalSince1970: guruProfile.journeyStartedAt),
            now: Date()
        )
    }

    private var guruSuggestedNextAction: String {
        GATIVXGuruCoach.suggestedNextAction(
            goal: guruProfile.goal,
            purpose: guruProfile.purpose,
            emotion: guruProfile.emotion,
            dailySteps: displayedDailySteps,
            dailyStepGoal: dailyStepGoal
        )
    }

    private var guruDailyPlan: GATIVXGuruDailyPlan {
        GATIVXGuruGuidance.dailyPlan(
            goal: guruProfile.goal,
            currentConcern: guruProfile.currentConcern,
            dietPreference: guruProfile.dietPreference,
            fitnessLevel: guruProfile.fitnessLevel,
            weightKilograms: profileWeightKilograms > 0 ? profileWeightKilograms : nil,
            targetWeightKilograms: profileTargetWeightKilograms > 0 ? profileTargetWeightKilograms : nil
        )
    }

    private var guruPurposeAnchor: String {
        GATIVXGuruCoach.purposeAnchor(goal: guruProfile.goal, purpose: guruProfile.purpose, emotion: guruProfile.emotion)
    }

    private var dashboardColorScheme: ColorScheme? {
        switch appearanceMode {
        case "day": return .light
        case "night": return .dark
        default: return nil
        }
    }

    private let neon = Color(red: 0.953, green: 0.420, blue: 0.086)
    private let brandOrange = Color(red: 0.953, green: 0.420, blue: 0.086) // #F36B16
    private var pageBackground: Color { Color(uiColor: .systemGroupedBackground) }
    private var cardBackground: Color { Color(uiColor: .secondarySystemGroupedBackground) }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        return hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening")
    }

    private var brandSignature: some View {
        GATIVXBrandSignatureView(isNight: dashboardIsNight)
    }

    private var moduleContext: GATIVXModuleContext {
        GATIVXModuleContext(
            isNight: dashboardIsNight,
            neon: neon,
            greeting: greeting,
            profileName: profileName,
            profileHeightCm: profileHeightCentimetres,
            profileWeightKg: profileWeightKilograms,
            profileStartingWeightKg: profileStartingWeightKilograms,
            effectiveWeightGoalKg: effectiveWeightGoalKg,
            weightGoalProgress: weightGoalProgress,
            profileFoodPreference: profileFoodPreference,
            guruProfile: guruProfile,
            activeGuruJourney: activeGuruJourney,
            guruDailyPlan: guruDailyPlan,
            dailyStepGoal: dailyStepGoal,
            displayedDailySteps: displayedDailySteps,
            displayedDailyDistanceKm: displayedDailyDistanceKm,
            displayedActiveCaloriesKcal: displayedActiveCaloriesKcal,
            displayedExerciseMinutes: displayedExerciseMinutes,
            liveMotionFloorsAscended: liveMotionFloorsAscended,
            todayHeartRateBPM: health.todayAverageHeartRateBPM,
            displayedStepSource: displayedStepSource,
            stepGoalStreak: motionActiveMinuteStore.stepGoalStreak(goal: dailyStepGoal, endingAt: Date()),
            weeklyStepTotal: motionActiveMinuteStore.weeklyStepTotal(endingAt: Date()),
            importedArchiveDayCount: importedDailyStepsArchive.count,
            visibleActivityHistory: visibleActivityHistory,
            sessionStarted: sessionStarted,
            sessionSteps: sessionSteps,
            isSessionPaused: isSessionPaused,
            routePointsCount: routeRecorder.points.count,
            routeDistanceMeters: routeRecorder.routeDistanceMeters,
            waterIntakeMillilitres: waterIntakeMillilitres,
            waterGoalMillilitres: $waterGoalMillilitres,
            waterIntakeStatus: waterIntakeStatus,
            sleepRoutineCompleted: $sleepRoutineCompleted,
            appearanceMode: $appearanceMode,
            motionMonitoringEnabled: motionMonitoringEnabled,
            onToggleMotionMonitoring: { updateMotionMonitoringPreference($0) },
            onAdjustWaterIntake: { adjustWaterIntake(by: $0) },
            onUpdateWaterGoal: { newValue in
                guard dailyWaterIntakeStore.saveDailyGoalMillilitres(newValue) else {
                    waterIntakeStatus = "Target was not saved. Existing target was kept."
                    return
                }
                waterGoalMillilitres = newValue
            },
            onToggleSleepRoutine: { saveDailyWellness("sleep", completed: $0) },
            onOpenTab: { selectedTab = $0 },
            onOpenGuru: {
                isGuruFieldFocused = false
                isGuruPresented = true
            }
        )
    }

    private var homeDashboard: some View {
        DashboardModuleView(
            isNight: dashboardIsNight,
            pageBackground: pageBackground,
            cardBackground: cardBackground,
            neon: neon,
            brandOrange: brandOrange,
            greeting: greeting,
            profilePhotoData: profilePhotoData,
            profileName: profileName,
            profileGender: profileGender,
            profileHeightCentimetres: profileHeightCentimetres,
            profileWeightKilograms: profileWeightKilograms,
            effectiveWeightGoalKg: effectiveWeightGoalKg,
            weightGoalProgress: weightGoalProgress,
            guruGoal: guruProfile.goal,
            missionCodename: missionProfile.codename,
            missionDisplayTitle: missionProfile.missionTitle,
            missionWeightKg: missionProfile.latestWeightKg,
            missionWeightProgress: Double(missionProfile.weightProgressPercent) / 100,
            guruPurpose: guruProfile.purpose,
            dailyStepGoal: dailyStepGoal,
            displayedDailySteps: displayedDailySteps,
            lastStepSync: health.lastStepSync,
            stepSourceBreakdown: health.stepSourceBreakdown,
            displayedDailyDistanceKm: displayedDailyDistanceKm,
            displayedActiveCaloriesKcal: displayedActiveCaloriesKcal,
            displayedExerciseMinutes: displayedExerciseMinutes,
            todayAverageHeartRateBPM: health.todayAverageHeartRateBPM,
            isAppleHealthConnected: health.isActiveForCurrentAccount,
            liveMotionFloorsAscended: liveMotionFloorsAscended,
            activeEnergyGoalKcal: activeEnergyGoalKcal,
            heartPointsGoal: heartPointsGoal,
            motionMonitoringEnabled: motionMonitoringEnabled,
            stepProgress: stepProgress,
            sessionStarted: sessionStarted,
            routeHasUnreadableDraft: routeRecorder.hasUnreadableDraft,
            routeRecoveredStartedAt: routeRecorder.recoveredStartedAt,
            visibleActivityHistory: visibleActivityHistory,
            historyStatus: historyStatus,
            onOpenMenu: {
                withAnimation(.easeInOut(duration: 0.22)) { isModuleMenuPresented = true }
            },
            onOpenNotifications: { isNotificationsPresented = true },
            onOpenProfile: { selectedTab = 4 },
            onOpenActivity: { selectedTab = 1 },
            onOpenGuru: {
                isGuruFieldFocused = false
                isGuruPresented = true
            }
        )
    }

    private var currentSessionDistanceForCalories: Double? {
        if let distance = sessionMotionDistanceMeters,
           distance.isFinite,
           distance > 0 {
            return distance
        }
        let gpsDistance = routeRecorder.routeDistanceMeters
        return gpsDistance.isFinite && gpsDistance > 0 ? gpsDistance : nil
    }

    private var currentSessionDistanceSource: String? {
        if let distance = sessionMotionDistanceMeters,
           distance.isFinite,
           distance > 0 {
            return "iPhone pedometer distance"
        }
        return routeRecorder.routeDistanceMeters.isFinite && routeRecorder.routeDistanceMeters > 0
            ? "GPS route distance"
            : nil
    }

    private var currentSessionEstimatedActiveCalories: Int? {
        guard selectedActivity == "Walking" else { return nil }
        return MotionFitnessMetrics.estimatedActiveCalories(
            distanceMeters: currentSessionDistanceForCalories,
            bodyWeightKg: profileWeightKilograms
        )
    }

    private var currentSessionCaloriesValue: String {
        guard sessionStarted != nil || routeRecorder.recoveredStartedAt != nil else { return "Not started" }
        guard selectedActivity == "Walking" else { return "Walking only" }
        guard (25...350).contains(profileWeightKilograms) else { return "Add weight" }
        return currentSessionEstimatedActiveCalories.map { "\($0) kcal" } ?? "Waiting"
    }

    private var currentSessionCaloriesDetail: String {
        guard sessionStarted != nil || routeRecorder.recoveredStartedAt != nil else {
            return "Start a walk; a valid saved body weight is required."
        }
        guard selectedActivity == "Walking" else {
            return "GATIVX calorie estimate currently supports walking only."
        }
        guard (25...350).contains(profileWeightKilograms) else {
            return "Add a valid body weight in Profile to calculate this estimate."
        }
        guard let source = currentSessionDistanceSource else {
            return "Waiting for a measured distance. No calories are being invented."
        }
        return "Estimate from \(source); not a direct sensor reading."
    }

    private var dashboardIsNight: Bool {
        appearanceMode == "night" ||
        (appearanceMode == "system" && colorScheme == .dark)
    }

    private var activityScreen: some View {
        MyActivityModuleView(
            isNight: dashboardIsNight,
            pageBackground: pageBackground,
            cardBackground: cardBackground,
            neon: neon,
            isCloudSignedIn: cloud.isSignedIn,
            canAccessCurrentRouteDraft: canAccessCurrentRouteDraft,
            routeRecorder: routeRecorder,
            selectedActivity: $selectedActivity,
            routeMapCameraPosition: $routeMapCameraPosition,
            showLiveRouteMap: $showLiveRouteMap,
            isImportingActivityBackup: $isImportingActivityBackup,
            showingBackupImportPreview: $showingBackupImportPreview,
            backupImportAlert: $backupImportAlert,
            pendingBackupImportName: pendingBackupImportName,
            pendingBackupActivityCount: pendingBackupImport?.activities.count ?? 0,
            pendingBackupDailyCount: pendingBackupImport?.dailyStepsByDay.count ?? 0,
            sessionStarted: sessionStarted,
            sessionSteps: sessionSteps,
            sessionMotionDistanceMeters: sessionMotionDistanceMeters,
            isSessionPaused: isSessionPaused,
            isFinishingSession: isFinishingSession,
            currentSessionCaloriesValue: currentSessionCaloriesValue,
            currentSessionCaloriesDetail: currentSessionCaloriesDetail,
            isAppleHealthConnected: health.isActiveForCurrentAccount,
            activeCaloriesKcal: health.todayActiveEnergyKcal,
            averageHeartRateBPM: health.todayAverageHeartRateBPM,
            heartPoints: displayedExerciseMinutes,
            visibleActivityHistory: visibleActivityHistory,
            mostRecentSavedActivity: mostRecentSavedActivity,
            historyStatus: historyStatus,
            formattedSessionElapsed: { formattedSessionElapsed(at: $0) },
            onStartSession: { startActivitySession() },
            onPauseSession: { pauseActivitySession() },
            onResumeSession: { resumeActivitySession() },
            onFinishSession: { finishActivitySession() },
            onResumeRecoveredSession: { recoveredStart in
                selectedActivity = routeRecorder.recoveredActivity ?? "Walking"
                sessionStarted = recoveredStart
                sessionSegmentStarted = recoveredStart
                accumulatedSessionSteps = 0
                accumulatedSessionDistanceMeters = 0
                isSessionPaused = false
                pauseStartedAt = nil
                totalPausedDuration = 0
                sessionSteps = nil
                routeRecorder.resumeRecovered()
                activeSessionID = routeRecorder.activitySessionID
                pedometer.startUpdates(from: recoveredStart) { data, error in
                    DispatchQueue.main.async {
                        if let error {
                            self.sessionStatus = "Recovered GPS route is retained. Pedometer issue: \(error.localizedDescription)"
                        } else {
                            if let steps = data?.numberOfSteps.intValue {
                                self.sessionSteps = self.accumulatedSessionSteps + steps
                            }
                            if let distance = data?.distance?.doubleValue {
                                self.sessionMotionDistanceMeters = self.accumulatedSessionDistanceMeters + distance
                            }
                            self.sessionFloorsAscended = data?.floorsAscended?.intValue
                            self.sessionCurrentPaceSecondsPerMeter = data?.currentPace?.doubleValue
                            self.sessionCadenceStepsPerSecond = data?.currentCadence?.doubleValue
                            _ = self.motionActiveMinuteStore.record(cadenceStepsPerSecond: data?.currentCadence?.doubleValue, at: Date())
                            self.liveMotionActiveMinutes = self.motionActiveMinuteStore.count(for: Date())
                        }
                    }
                }
                sessionStatus = routeRecorder.status
            },
            onSaveRecoveredRoute: { recoveredStart in
                selectedActivity = routeRecorder.recoveredActivity ?? "Walking"
                sessionStarted = recoveredStart
                activeSessionID = routeRecorder.activitySessionID
                sessionSteps = nil
                finishActivitySession()
            },
            onHandleBackupSelection: handleActivityBackupSelection,
            onCommitBackupImport: { commitActivityBackupImport(assignToCurrentAccount: $0) },
            onClearPendingBackupImport: { pendingBackupImport = nil }
        )
    }

    private var missionsScreen: some View {
        MyGoalsMissionsModuleView(
            isNight: dashboardIsNight,
            pageBackground: pageBackground,
            cardBackground: cardBackground,
            neon: neon,
            stepProgress: stepProgress,
            displayedDailySteps: displayedDailySteps,
            dailyStepGoal: dailyStepGoal,
            stepGoalStreak: motionActiveMinuteStore.stepGoalStreak(goal: dailyStepGoal, endingAt: Date()),
            weeklyStepTotal: motionActiveMinuteStore.weeklyStepTotal(endingAt: Date()),
            waterIntakeMillilitres: waterIntakeMillilitres,
            waterGoalMillilitres: $waterGoalMillilitres,
            waterIntakeStatus: waterIntakeStatus,
            stretchCompleted: $stretchCompleted,
            sleepRoutineCompleted: $sleepRoutineCompleted,
            authenticatedUserID: cloud.authenticatedUserID,
            missionProfile: $missionProfile,
            missionProfileStatus: missionProfileStatus,
            onSaveManualMissionWeight: { saveManualMissionWeight($0) },
            onRefreshMissionWeight: { health.refreshLatestWeight() },
            onBeginWalkingMission: { selectedTab = 1 },
            onAdjustWaterIntake: { adjustWaterIntake(by: $0) },
            onUpdateWaterGoal: { newValue in
                guard dailyWaterIntakeStore.saveDailyGoalMillilitres(newValue) else {
                    waterIntakeStatus = "Target was not saved. Existing target was kept."
                    return
                }
                waterGoalMillilitres = newValue
            },
            onToggleStretch: { saveDailyWellness("stretch", completed: $0) },
            onToggleSleepRoutine: { saveDailyWellness("sleep", completed: $0) },
            onOpenGuru: { isGuruPresented = true },
            onAppearLoad: { loadDailyWellnessChecklist() },
            onAccountChanged: { accountID in
                bodyMeasurements = []
                bodyWeightInput = ""
                bodyWaistInput = ""
                bodyNeckInput = ""
                bodyHipInput = ""
                bodyMeasurementDate = Date()
                loadDailyWellnessChecklist()
                if let accountID { refreshMemberProfileFromCloud(for: accountID) }
            }
        )
    }

    private var dailyWellnessDateKey: String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }

    private func loadDailyWellnessChecklist() {
        let defaults = UserDefaults.standard
        // The legacy boolean hydration flag is deliberately not converted into a water volume.
        let localWaterTotal = dailyWaterIntakeStore.intakeMillilitres(on: Date())
        waterIntakeMillilitres = localWaterTotal
        waterGoalMillilitres = dailyWaterIntakeStore.dailyGoalMillilitres()
        waterIntakeStatus = localWaterTotal == nil ? "No water logged yet." : "Saved locally for today."
        if localWaterTotal == nil, cloud.isSignedIn, let ownerID = cloud.authenticatedUserID {
            let restoreDate = Date()
            Task {
                let remoteWaterTotal = await cloud.fetchDailyWaterIntake(date: restoreDate)
                await MainActor.run {
                    guard cloud.authenticatedUserID == ownerID,
                          let remoteWaterTotal,
                          dailyWaterIntakeStore.restoreIntakeMillilitres(remoteWaterTotal, on: restoreDate) else { return }
                    waterIntakeMillilitres = remoteWaterTotal
                    waterIntakeStatus = "Restored from your GATIVX account."
                }
            }
        }
        stretchCompleted = defaults.bool(forKey: "gativx.wellness.\(dailyWellnessDateKey).stretch")
        sleepRoutineCompleted = defaults.bool(forKey: "gativx.wellness.\(dailyWellnessDateKey).sleep")
    }

    private func saveDailyWellness(_ item: String, completed: Bool) {
        UserDefaults.standard.set(completed, forKey: "gativx.wellness.\(dailyWellnessDateKey).\(item)")
    }

    private func adjustWaterIntake(by amount: Int) {
        guard !cloud.isSignedIn || cloud.authenticatedUserID != nil else {
            waterIntakeStatus = "Waiting for GATIVX account verification. No water total was changed."
            return
        }
        // The shared atomic RPC accepts additive intake events only. Do not
        // let a signed-in device silently change its local total without a
        // corresponding server event when correcting an earlier entry.
        guard !cloud.isSignedIn || amount > 0 else {
            waterIntakeStatus = "To correct a synced water entry, use the device that recorded it. Correction sync is being added."
            return
        }
        guard let updated = dailyWaterIntakeStore.adjust(by: amount, on: Date()) else {
            waterIntakeStatus = "Water total was not changed. Check the entry and try again."
            return
        }
        waterIntakeMillilitres = updated
        waterIntakeStatus = "Saved locally for today."
        if cloud.isSignedIn {
            let eventDate = Date()
            Task {
                let synced = await cloud.addWaterIntakeEvent(date: eventDate, millilitres: amount)
                await MainActor.run {
                    guard cloud.authenticatedUserID != nil else { return }
                    waterIntakeStatus = synced
                        ? "Saved on this iPhone and synced to your GATIVX account."
                        : "Saved locally. Cloud confirmation failed; cross-device sync is pending."
                }
            }
        }
    }

    private var guruScreen: some View {
        GuruModeModuleView(
            isNight: dashboardIsNight,
            pageBackground: pageBackground,
            cardBackground: cardBackground,
            neon: neon,
            greeting: greeting,
            ownerID: isGuestDemoMode ? demoSessionID : (cloud.authenticatedUserID ?? "unverified"),
            memberName: profileName,
            dailySteps: displayedDailySteps,
            dailyStepGoal: dailyStepGoal,
            waterIntakeMillilitres: waterIntakeMillilitres,
            waterGoalMillilitres: waterGoalMillilitres,
            missionCodename: missionProfile.codename,
            measuredWeightKg: missionProfile.latestWeightKg,
            missionWeightProgressPercent: missionProfile.weightProgressPercent,
            activeCaloriesKcal: displayedActiveCaloriesKcal,
            exerciseMinutes: displayedExerciseMinutes,
            guruProfile: $guruProfile,
            isGuruFieldFocused: $isGuruFieldFocused,
            voiceCoordinator: guruVoiceCoordinator,
            canImportLegacyGuruProfile: canImportLegacyGuruProfile,
            guruProfileStatus: guruProfileStatus,
            guruIkigaiStep: guruIkigaiStep,
            guruIkigaiTotalSteps: guruIkigaiPrompts.count,
            currentIkigaiTitle: currentGuruIkigaiPrompt.title,
            currentIkigaiQuestion: currentGuruIkigaiPrompt.question,
            guruIkigaiDraft: $guruIkigaiDraft,
            activeGuruJourney: activeGuruJourney,
            guruPurposeAnchor: guruPurposeAnchor,
            guruSuggestedNextAction: guruSuggestedNextAction,
            guruDailyPlan: guruDailyPlan,
            onImportLegacyGuruProfile: { importLegacyGuruProfile() },
            onMoveIkigai: { moveGuruIkigai(by: $0) },
            onSaveFinalIkigaiReflection: {
                if !guruIkigaiDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    guruProfile.ikigaiAnswers[currentGuruIkigaiPrompt.key] = guruIkigaiDraft
                }
            },
            onResetIkigaiDraft: { resetGuruIkigaiDraft(for: guruProfile) },
            onStartOrRestartJourney: {
                guruProfile.journeyGoal = guruProfile.goal.trimmingCharacters(in: .whitespacesAndNewlines)
                guruProfile.activeJourneyDurationDays = guruProfile.journeyDurationDays
                guruProfile.journeyStartedAt = Date().timeIntervalSince1970
            },
            onStartWalk: {
                isGuruFieldFocused = false
                isGuruPresented = false
                selectedTab = 1
            }
        )
    }

    private var communityScreen: some View {
        CommunityModuleView(isNight: dashboardIsNight, pageBackground: pageBackground, neon: neon)
    }

    private var currentMemberProfileSnapshot: GATIVXMemberProfileSnapshot {
        GATIVXMemberProfileSnapshot(
            name: profileName,
            age: profileAge,
            dateOfBirth: profileDateOfBirth.isEmpty ? nil : profileDateOfBirth,
            gender: profileGender,
            heightCm: profileHeightCentimetres,
            currentWeightKg: profileWeightKilograms,
            targetWeightKg: profileTargetWeightKilograms,
            startingWeightKg: profileStartingWeightKilograms,
            primaryWellnessGoal: profileFitnessGoal
        )
    }

    private func applyMemberProfileSnapshot(_ snapshot: GATIVXMemberProfileSnapshot) {
        profileName = snapshot.name
        profileAge = snapshot.age
        profileDateOfBirth = snapshot.dateOfBirth ?? ""
        profileGender = snapshot.gender
        profileHeightCentimetres = snapshot.heightCm
        profileWeightKilograms = snapshot.currentWeightKg
        profileTargetWeightKilograms = snapshot.targetWeightKg
        profileStartingWeightKilograms = snapshot.startingWeightKg
        profileFitnessGoal = snapshot.primaryWellnessGoal
    }

    private func formattedProfileMeasurement(_ value: Double) -> String {
        value > 0 ? String(format: "%.1f", value) : ""
    }

    private func syncProfileMeasurementInputs() {
        if focusedProfileMeasurement != .height {
            profileHeightInput = formattedProfileMeasurement(profileHeightCentimetres)
        }
        if focusedProfileMeasurement != .weight {
            profileWeightInput = formattedProfileMeasurement(profileWeightKilograms)
        }
        if focusedProfileMeasurement != .targetWeight {
            profileTargetWeightInput = formattedProfileMeasurement(profileTargetWeightKilograms)
        }
    }

    private func commitProfileMeasurement(_ field: GATIVXProfileMeasurementField) {
        let raw: String
        switch field {
        case .height: raw = profileHeightInput
        case .weight: raw = profileWeightInput
        case .targetWeight: raw = profileTargetWeightInput
        }
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let value: Double
        if cleaned.isEmpty {
            value = 0
        } else if let parsed = Double(cleaned), parsed.isFinite, parsed > 0 {
            value = parsed
        } else {
            syncProfileMeasurementInputs()
            return
        }
        switch field {
        case .height: profileHeightCentimetres = value
        case .weight: profileWeightKilograms = value
        case .targetWeight: profileTargetWeightKilograms = value
        }
    }

    private func purgeLegacyPersistentProfileCopies() {
        let defaults = UserDefaults.standard
        let fixedKeys = [
            "gativx.profile.name", "gativx.profile.age", "gativx.profile.dateOfBirth",
            "gativx.profile.gender", "gativx.profile.heightCentimetres",
            "gativx.profile.weightKilograms", "gativx.profile.targetWeightKilograms",
            "gativx.profile.startingWeightKilograms", "gativx.profile.storageScope",
            "gativx.profile.setupCompleted", "gativx.profile.foodPreference",
            "gativx.profile.fitnessGoal"
        ]
        fixedKeys.forEach { defaults.removeObject(forKey: $0) }
        defaults.dictionaryRepresentation().keys
            .filter { $0.hasPrefix("gativx.profile.snapshot.") }
            .forEach { defaults.removeObject(forKey: $0) }
    }

    private func clearMemberProfileState(status: String) {
        applyMemberProfileSnapshot(.empty)
        profileVersion = 0
        profileIsStale = true
        profileSetupCompleted = false
        profileHeightInput = ""
        profileWeightInput = ""
        profileTargetWeightInput = ""
        profileLocalSaveStatus = status
        bodyMeasurements = []
        missionProfile.startingWeightKg = nil
        missionProfile.targetWeightKg = nil
    }

    private func refreshMemberProfileFromCloud(for accountID: String) {
        Task {
            guard cloud.isSignedIn, cloud.authenticatedUserID == accountID else { return }
            let remoteMeasurements = await cloud.fetchBodyMeasurements()
            guard cloud.isSignedIn, cloud.authenticatedUserID == accountID else { return }
            if let remoteMeasurements { bodyMeasurements = remoteMeasurements }
            guard let remote = await cloud.fetchMemberProfile(),
                  cloud.isSignedIn, cloud.authenticatedUserID == accountID else {
                guard cloud.authenticatedUserID == accountID else { return }
                if cloud.profileSyncStatus.localizedCaseInsensitiveContains("No cloud profile exists yet") {
                    applyMemberProfileSnapshot(.empty)
                    profileVersion = 0
                    profileIsStale = false
                    profileSetupCompleted = false
                    profileLocalSaveStatus = "New cloud profile. Save once to create version 1."
                } else {
                    clearMemberProfileState(status: "Profile is offline or unavailable. Profile-based health analysis is paused until the cloud profile is verified.")
                }
                return
            }
            guard let version = remote.profileVersion, version > 0 else {
                clearMemberProfileState(status: "Profile version is unavailable. Apply the approved profile-version migration before editing or analysing.")
                return
            }
            let snapshot = GATIVXMemberProfileSnapshot(
                name: remote.displayName ?? "",
                age: remote.dateOfBirth.flatMap { GATIVXMemberProfile.age(from: $0) } ?? 0,
                dateOfBirth: remote.dateOfBirth,
                gender: GATIVXMemberProfile.displayGender(from: remote.gender) ?? "Prefer not to say",
                heightCm: remote.heightCm ?? 0,
                currentWeightKg: remote.currentWeightKg ?? 0,
                targetWeightKg: remote.targetWeightKg ?? 0,
                startingWeightKg: remote.startingWeightKg ?? 0,
                primaryWellnessGoal: remote.primaryWellnessGoal ?? "Improve overall fitness"
            )
            applyMemberProfileSnapshot(snapshot)
            missionProfile.startingWeightKg = remote.startingWeightKg
            missionProfile.targetWeightKg = remote.targetWeightKg
            profileVersion = version
            profileIsStale = false
            profileSetupCompleted = !snapshot.name.isEmpty
            syncProfileMeasurementInputs()
            profileLocalSaveStatus = "Verified cloud profile · version \(version)."
        }
    }

    private func bodyMetrics(for record: GATIVXBodyMeasurement) -> GATIVXBodyCompositionMetrics {
        GATIVXBodyCompositionMetrics.calculate(
            heightCm: profileHeightCentimetres > 0 ? profileHeightCentimetres : nil,
            weightKg: record.weightKg,
            waistCm: record.waistCm,
            neckCm: record.neckCm,
            hipCm: record.hipCm,
            sex: GATIVXMemberProfile.databaseGender(from: profileGender)
        )
    }

    private func bodyMeasurementSummary(
        _ record: GATIVXBodyMeasurement, metrics: GATIVXBodyCompositionMetrics
    ) -> String {
        var parts: [String] = []
        if let weight = record.weightKg { parts.append(String(format: "%.1f kg", weight)) }
        if let bmi = metrics.bmi { parts.append(String(format: "BMI %.1f", bmi)) }
        if let bodyFat = metrics.bodyFatPercent { parts.append(String(format: "%.1f%% fat", bodyFat)) }
        if let fat = metrics.fatMassKg { parts.append(String(format: "%.1f kg fat mass", fat)) }
        if let lean = metrics.leanMassKg { parts.append(String(format: "%.1f kg lean", lean)) }
        if let ratio = metrics.waistToHeightRatio { parts.append(String(format: "WHtR %.2f", ratio)) }
        if let ratio = metrics.waistToHipRatio { parts.append(String(format: "WHR %.2f", ratio)) }
        return parts.isEmpty ? "Estimates unavailable — add required measurements and profile height/sex." : parts.joined(separator: " · ")
    }

    private func saveBodyMeasurementToCloud() {
        guard !isGuestDemoMode, let accountID = cloud.authenticatedUserID else { return }
        func number(_ text: String) -> Double? {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : Double(trimmed)
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = Calendar.current.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        let measuredOn = formatter.string(from: bodyMeasurementDate)
        let weight = number(bodyWeightInput)
        let waist = number(bodyWaistInput), neck = number(bodyNeckInput), hip = number(bodyHipInput)
        guard [weight, waist, neck, hip].contains(where: { $0 != nil }) else { return }
        isSavingBodyMeasurement = true
        Task {
            let saved = await cloud.saveBodyMeasurement(
                measuredOn: measuredOn, weightKg: weight, waistCm: waist, neckCm: neck, hipCm: hip
            )
            guard cloud.authenticatedUserID == accountID else { isSavingBodyMeasurement = false; return }
            if saved, let records = await cloud.fetchBodyMeasurements(), cloud.authenticatedUserID == accountID {
                bodyMeasurements = records
            }
            isSavingBodyMeasurement = false
        }
    }

    private func saveMemberProfileToCloud() {
        guard !isGuestDemoMode, cloud.isSignedIn, let accountID = cloud.authenticatedUserID else { return }
        guard !profileIsStale else {
            profileLocalSaveStatus = "Refresh the authoritative cloud profile before editing. Offline changes are not treated as saved."
            return
        }
        let snapshot = currentMemberProfileSnapshot
        if let dateOfBirth = snapshot.dateOfBirth, !dateOfBirth.isEmpty,
           GATIVXMemberProfile.age(from: dateOfBirth) == nil {
            profileLocalSaveStatus = "Enter a valid date of birth in YYYY-MM-DD format, not in the future."
            return
        }
        let expectedVersion = profileVersion
        Task {
            let saved = await cloud.saveMemberProfile(
                displayName: snapshot.name, dateOfBirth: snapshot.dateOfBirth, gender: snapshot.gender,
                heightCm: snapshot.heightCm > 0 ? snapshot.heightCm : nil,
                currentWeightKg: snapshot.currentWeightKg > 0 ? snapshot.currentWeightKg : nil,
                targetWeightKg: snapshot.targetWeightKg > 0 ? snapshot.targetWeightKg : nil,
                startingWeightKg: snapshot.startingWeightKg > 0 ? snapshot.startingWeightKg : nil,
                primaryWellnessGoal: snapshot.primaryWellnessGoal,
                expectedProfileVersion: expectedVersion
            )
            guard cloud.authenticatedUserID == accountID else { return }
            if saved { refreshMemberProfileFromCloud(for: accountID) }
            else {
                clearMemberProfileState(status: cloud.profileSyncStatus)
            }
        }
    }

    private var profileScreen: some View {
        Form {
            Section("Member account") {
                if isGuestDemoMode {
                    Label("Guest tester session", systemImage: "person.crop.circle.badge.questionmark")
                        .accessibilityIdentifier("gativx-guest-tester-active")
                    Text("You are exploring GATIVX as a brand-new member. No email, phone number or cloud account is used. Your demo profile and activity are kept separate from your real account.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Exit guest tester and restore my profile", role: .destructive) {
                        endGuestDemo()
                    }
                    .accessibilityIdentifier("gativx-guest-tester-exit")
                } else if cloud.isSignedIn {
                    Label("Signed in to GATIVX", systemImage: "checkmark.icloud")
                    Text("LOGIN ID")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(cloud.authenticatedUserEmail ?? "Signed-in member")
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("gativx-member-login-id")
                } else {
                    Label("Local-only access", systemImage: "iphone")
                        .accessibilityIdentifier("gativx-member-login-id")
                    Text("Sign in from the welcome screen or choose account sync when ready. Your local activity history remains on this iPhone.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Body measurements & weight goal") {
                TextField("Height (cm) — add measurement", text: $profileHeightInput)
                    .keyboardType(.decimalPad)
                    .focused($focusedProfileMeasurement, equals: .height)
                    .onChange(of: profileHeightInput) { _, text in
                        if let value = Double(text), value.isFinite, value > 0 {
                            profileHeightCentimetres = value
                        }
                    }
                    .accessibilityIdentifier("gativx-profile-height")
                    .disabled(profileIsStale)
                TextField("Current weight (kg) — add measurement", text: $profileWeightInput)
                    .keyboardType(.decimalPad)
                    .focused($focusedProfileMeasurement, equals: .weight)
                    .onChange(of: profileWeightInput) { _, text in
                        if let value = Double(text), value.isFinite, value > 0 {
                            profileWeightKilograms = value
                        }
                    }
                    .accessibilityIdentifier("gativx-profile-weight")
                    .disabled(profileIsStale)
                    .onChange(of: profileWeightKilograms) { _, value in
                        if profileStartingWeightKilograms <= 0, value > 0 {
                            profileStartingWeightKilograms = value
                        }
                    }
                TextField("Target weight (kg, optional — not set)", text: $profileTargetWeightInput)
                    .keyboardType(.decimalPad)
                    .focused($focusedProfileMeasurement, equals: .targetWeight)
                    .onChange(of: profileTargetWeightInput) { _, text in
                        if let value = Double(text), value.isFinite, value > 0 {
                            profileTargetWeightKilograms = value
                        }
                    }
                    .accessibilityIdentifier("gativx-profile-target-weight")
                    .disabled(profileIsStale)
                Text("Profile edits remain in memory until you explicitly save and verify them with your GATIVX account. Target weight is separate from current weight.")
                    .font(.caption2).foregroundStyle(.secondary)
                DatePicker("Measurement date", selection: $bodyMeasurementDate, in: ...Date(), displayedComponents: .date)
                    .accessibilityIdentifier("gativx-body-measurement-date")
                TextField("Weight on this date (kg)", text: $bodyWeightInput).keyboardType(.decimalPad)
                    .accessibilityIdentifier("gativx-body-weight")
                TextField("Waist at navel (cm)", text: $bodyWaistInput).keyboardType(.decimalPad)
                    .accessibilityIdentifier("gativx-body-waist")
                TextField("Neck circumference (cm)", text: $bodyNeckInput).keyboardType(.decimalPad)
                    .accessibilityIdentifier("gativx-body-neck")
                TextField("Hip circumference (cm, female method)", text: $bodyHipInput).keyboardType(.decimalPad)
                    .accessibilityIdentifier("gativx-body-hip")
                Button(isSavingBodyMeasurement ? "Saving measurement…" : "Save body measurements to GATIVX") {
                    saveBodyMeasurementToCloud()
                }
                .disabled(!cloud.isSignedIn || isSavingBodyMeasurement)
                .accessibilityIdentifier("gativx-body-measurement-save")
                Text(cloud.bodyMeasurementsSyncStatus).font(.caption).foregroundStyle(.secondary)
                ForEach(bodyMeasurements.prefix(12)) { measurement in
                    let metrics = bodyMetrics(for: measurement)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(measurement.measuredOn).font(.subheadline.weight(.semibold))
                        Text(bodyMeasurementSummary(measurement, metrics: metrics))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("gativx-body-measurement-\(measurement.measuredOn)")
                }
                Text("Body-fat values use the US Navy circumference estimate and are not clinical measurements. Results remain blank until the selected formula’s sex-specific measurements are available.")
                    .font(.caption2).foregroundStyle(.secondary)
                if let bmi = MotionFitnessMetrics.bmi(heightCentimetres: profileHeightCentimetres, weightKilograms: profileWeightKilograms) {
                    Text("BMI · " + String(format: "%.1f", bmi)).font(.headline)
                    if let target = effectiveWeightGoalKg {
                        let direction = abs(profileWeightKilograms - target) < 0.5
                            ? "Maintain"
                            : (profileWeightKilograms > target ? "Weight-loss" : "Weight-gain")
                        Text("\(direction) goal · target \(String(format: "%.1f", target)) kg")
                            .font(.caption).foregroundStyle(.secondary)
                        if let progress = weightGoalProgress {
                            ProgressView(value: progress).tint(neon)
                            Text("\(Int(progress * 100))% toward weight goal")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    Text("Calories are estimates from measured Core Motion distance and your saved weight. They are not direct sensor readings.")
                        .font(.caption2).foregroundStyle(.secondary)
                } else {
                    Text("Enter valid height and weight for BMI and movement-based calorie estimates.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Member profile") {
                TextField("Full name", text: $profileName)
                    .textContentType(.name)
                    .accessibilityIdentifier("gativx-profile-name")
                    .disabled(profileIsStale)
                TextField("Date of birth (YYYY-MM-DD)", text: $profileDateOfBirth)
                    .keyboardType(.numbersAndPunctuation)
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("gativx-profile-date-of-birth")
                    .disabled(profileIsStale)
                    .onChange(of: profileDateOfBirth) { _, value in
                        if let age = GATIVXMemberProfile.age(from: value) {
                            profileAge = age
                        }
                    }
                if !profileDateOfBirth.isEmpty, let age = GATIVXMemberProfile.age(from: profileDateOfBirth) {
                    Text("Age: \(age) years")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("gativx-profile-age")
                } else {
                    Text("Enter a valid date of birth to calculate your age.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Menu {
                    ForEach(["Female", "Male", "Non-binary", "Self-described", "Prefer not to say"], id: \.self) { gender in
                        Button(gender) { profileGender = gender }
                    }
                } label: {
                    HStack {
                        Text("Gender")
                        Spacer()
                        Text(profileGender).foregroundStyle(.secondary)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Gender")
                .accessibilityValue(profileGender)
                .accessibilityIdentifier("gativx-profile-gender")
                .disabled(profileIsStale)
                Text("Prefer not to share your gender? GATIVX will show the couple hero banner by default.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    Group {
                        if let data = profilePhotoData, let image = UIImage(data: data) {
                            Image(uiImage: image).resizable().scaledToFill()
                        } else {
                            Image(systemName: "person.crop.circle.fill")
                                .resizable().scaledToFit().padding(7)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 62, height: 62)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(neon.opacity(0.7), lineWidth: 1.5))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(profilePhotoData == nil ? "Add your member photo" : "Member photo saved")
                            .font(.subheadline.weight(.semibold))
                        Text("Saved on this iPhone.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                PhotosPicker(
                    selection: $selectedProfilePhoto,
                    matching: .images,
                    photoLibrary: .shared()
                ) {
                    Label(profilePhotoData == nil ? "Choose member photo" : "Change member photo", systemImage: "photo")
                }
                .onChange(of: selectedProfilePhoto) { _, item in
                    guard let item else { return }
                    Task { await saveMemberProfilePhoto(item) }
                }
                if profilePhotoData != nil {
                    Button("Remove member photo", role: .destructive) {
                        removeMemberProfilePhoto()
                    }
                }
                Text(profilePhotoStatus).font(.caption).foregroundStyle(.secondary)
            }
            if !isGuestDemoMode {
            Section("Cloud profile sync") {
                if profileIsStale {
                    Label("Profile is stale or not verified. Profile-based health analysis is paused.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.orange)
                        .accessibilityIdentifier("gativx-profile-stale-banner")
                } else {
                    Label(profileVersion > 0 ? "Verified cloud profile · version \(profileVersion)" : "New cloud profile · not yet saved", systemImage: "checkmark.icloud")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text(profileLocalSaveStatus).font(.caption).foregroundStyle(.secondary)
                Text(cloud.isSignedIn ? cloud.profileSyncStatus : "Sign in to sync your member profile across devices.")
                Button("Refresh authoritative profile") {
                    if let accountID = cloud.authenticatedUserID { refreshMemberProfileFromCloud(for: accountID) }
                }.disabled(!cloud.isSignedIn)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button {
                    saveMemberProfileToCloud()
                } label: {
                    Label("Save & sync member profile", systemImage: "icloud.and.arrow.up")
                }
                .disabled(!cloud.isSignedIn || profileIsStale)
                Text("Date of birth, name, gender, height and weight goals sync to your shared GATIVX account. Age is calculated from date of birth. Member photo remains on this iPhone only.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            }
            Section("Appearance") {
                Picker("Theme", selection: $appearanceMode) {
                    Text("Automatic").tag("system")
                    Text("Day").tag("day")
                    Text("Night").tag("night")
                }.pickerStyle(.segmented)
                Text("Automatic follows your iPhone appearance setting.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Motion & Fitness") {
                Toggle("Daily iPhone step tracking", isOn: $motionMonitoringEnabled)
                    .onChange(of: motionMonitoringEnabled) { _, enabled in
                        updateMotionMonitoringPreference(enabled)
                    }
                Text(motionStatus).font(.caption).foregroundStyle(.secondary)
                Text("GATIVX requests Motion & Fitness access only when you enable daily step tracking or start a walk.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Section("Location") {
                Text("GATIVX requests location when you start a walk. While Using is enough for an open-app route; Always is optional for supported background GPS while your screen is locked.")
                    .font(.caption).foregroundStyle(.secondary)
                Text(routeRecorder.status).font(.caption2).foregroundStyle(.secondary)
            }
            if health.isAvailable {
            Section("Optional Apple Health") {
                Label(health.isActiveForCurrentAccount ? "HealthKit request completed for this account" : "Not connected for this account", systemImage: "heart.text.square")
                Text(health.authorizationSummary).font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("gativx-healthkit-authorization-summary")
                Text(health.statusMessage).font(.caption).foregroundStyle(.secondary)
                Text(cloud.extendedHealthSyncStatus).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("gativx-extended-health-sync-status")
                Text(health.activeEnergyReadStatus).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("gativx-active-energy-read-status")
                Text(cloud.activeEnergySyncStatus).font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("gativx-active-energy-sync-status")
                if !health.isWorkoutOutboxReadable {
                    Text("Apple Health workout export queue unreadable. Pending export count is unknown; local activity history remains saved.")
                        .font(.caption).foregroundStyle(.red)
                } else if health.pendingWorkoutExportCount > 0 {
                    Text("\(health.pendingWorkoutExportCount) workout export(s) waiting for this account's Apple Health retry.")
                        .font(.caption).foregroundStyle(.orange)
                    Button("Retry Apple Health exports") { health.retryPendingWorkoutExports() }
                }
                if !health.isActiveForCurrentAccount {
                    Button("Connect Apple Health for this account") {
                        health.requestReadAccessAndStart(
                            for: cloud.isSignedIn ? cloud.authenticatedUserID : nil,
                            isSignedIn: cloud.isSignedIn
                        )
                    }.disabled(!health.isAvailable || health.isRefreshing || (cloud.isSignedIn && cloud.authenticatedUserID == nil))
                }
            }
            }
            Section("Account") {
                if !cloud.isSignedIn {
                    if isCreatingAccount {
                        TextField("Mobile number (+91 98765 43210)", text: $mobileNumber)
                            .textContentType(.telephoneNumber).keyboardType(.phonePad)
                            .accessibilityIdentifier("gativx-mobile-field")
                    }
                    TextField("Email", text: $email).textInputAutocapitalization(.never).keyboardType(.emailAddress)
                    SecureField("Password", text: $password)
                    Button(isCreatingAccount ? "Create account & sync" : "Sign in and sync") {
                        Task {
                            let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
                            if isCreatingAccount {
                                await cloud.signUp(email: cleanEmail, password: password, mobileNumber: normalizedMobileNumber ?? "")
                            } else {
                                await cloud.signIn(email: cleanEmail, password: password)
                            }
                            if isCreatingAccount && cloud.status.localizedCaseInsensitiveContains("check your email") {
                                isCreatingAccount = false
                            }
                        }
                    }
                    .disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (isCreatingAccount ? (GATIVXPasswordPolicy.validationError(password) != nil || normalizedMobileNumber == nil) : password.isEmpty))
                    Button(isCreatingAccount ? "Already registered? Sign in" : "New to GATIVX? Create account") {
                        isCreatingAccount.toggle()
                        password = ""
                    }
                    .font(.caption.weight(.semibold))
                } else {
                    Label("Cloud account connected", systemImage: "checkmark.icloud")
                    Button("Sign out", role: .destructive) { cloud.signOut() }
                }
                Text("Your activities and profile stay saved on this iPhone. Sign in to back them up and sync them with your existing GATIVX account. If sync is pending, your local records remain available.")
                    .font(.caption).foregroundStyle(.secondary)
                Text(cloud.status).font(.caption).foregroundStyle(.secondary)
                if !cloud.isHealthOutboxReadable {
                    Text("Sensor sync queue unreadable. Pending count is unknown; original on-device data has been preserved.").font(.caption).foregroundStyle(.red)
                } else if cloud.pendingHealthSyncCount > 0 {
                    Text("\(cloud.pendingHealthSyncCount) sensor update(s) queued for retry.").font(.caption).foregroundStyle(.orange)
                }
            }
            Section("About GATIVX") {
                GATIVXAcronymText(
                    fontSize: 8,
                    weight: .heavy,
                    tracking: 0.2,
                    minimumScaleFactor: 0.65,
                    baseColor: .primary,
                    onDarkSurface: dashboardIsNight
                )
                .accessibilityIdentifier("gativx-profile-about-acronym")
                Text("From Goals to Xcellence")
                Text("Fitness guidance, not medical diagnosis or treatment.").font(.caption).foregroundStyle(.secondary)
                brandSignature
            }
        }
        .onAppear {
            syncProfileMeasurementInputs()
            if let accountID = cloud.authenticatedUserID {
                refreshMemberProfileFromCloud(for: accountID)
            }
        }
        .onChange(of: currentMemberProfileSnapshot) { _, _ in
            // Edits remain ephemeral until the explicit version-checked save.
            syncProfileMeasurementInputs()
        }
        .onChange(of: focusedProfileMeasurement) { oldField, newField in
            if let oldField, oldField != newField {
                commitProfileMeasurement(oldField)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    focusedProfileMeasurement = nil
                    selectedTab = previousTabBeforeProfile
                } label: {
                    Label("Back", systemImage: "chevron.left")
                }
                .accessibilityIdentifier("gativx-profile-back")
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focusedProfileMeasurement = nil }
                    .accessibilityIdentifier("gativx-profile-keyboard-done")
            }
        }
        .accessibilityIdentifier("gativx-profile-screen")
    }

    private func progressMeterCard(title: String, value: Int?, goal: Int, unit: String, symbol: String, tint: Color, explanation: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: symbol).foregroundStyle(tint)
                Text(title).font(.subheadline.weight(.bold))
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                ZStack {
                    Circle().stroke(tint.opacity(0.16), lineWidth: 7)
                    Circle().trim(from: 0, to: GATIVXRingProgress.fraction(value: value, goal: goal))
                        .stroke(tint, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
                    Image(systemName: symbol).font(.system(size: 18, weight: .bold)).foregroundStyle(tint)
                }
                .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(value.map(String.init) ?? "—")
                            .font(.system(size: 23, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                        Text(unit)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    Text("Goal: \(goal) \(unit)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(value == nil ? "No current estimate" : String(format: "%.1f%% of goal", GATIVXRingProgress.fraction(value: value, goal: goal) * 100))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text(explanation).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) progress")
        .accessibilityValue(value.map { "\($0) of \(goal) \(unit)" } ?? "No current estimate")
        .accessibilityIdentifier(title == "Active Calories" ? "gativx-ring-active-calories" : "gativx-ring-heart-points")
    }

    private var wellnessMeters: some View {
        HStack(alignment: .top, spacing: 10) {
            let hasVerifiedCalorieProfile = !profileIsStale && profileHeightCentimetres > 0 && profileWeightKilograms > 0 && !profileDateOfBirth.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            progressMeterCard(title: "Active Calories", value: (hasVerifiedCalorieProfile ? displayedActiveCaloriesKcal : nil),
                goal: (hasVerifiedCalorieProfile ? max(activeEnergyGoalKcal, 1) : 0), unit: "kcal", symbol: "flame.fill", tint: .orange,
                explanation: health.todayActiveEnergyKcal == nil
                    ? "No measured Apple Health active-energy total is available. GATIVX will not substitute an estimate."
                    : "Measured active energy from Apple Health's all-source daily total.")
            progressMeterCard(title: "Heart Points", value: displayedExerciseMinutes,
                goal: max(heartPointsGoal, 1), unit: "pts", symbol: "heart.fill", tint: .pink,
                explanation: "Cadence-detected active minutes from Core Motion. One GATIVX point per qualifying minute.")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-wellness-rings")
    }

    private var onboardingScreen: some View {
        ZStack {
            GATIVXMountainBackdrop(isNight: dashboardIsNight).ignoresSafeArea()
            LinearGradient(
                colors: [dashboardIsNight ? Color.black.opacity(0.22) : Color.white.opacity(0.18), dashboardIsNight ? Color(red: 0.08, green: 0.10, blue: 0.16).opacity(0.82) : Color(red: 1.0, green: 0.91, blue: 0.80).opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
            ).ignoresSafeArea()
            let foreground = dashboardIsNight ? Color.white : Color(red: 0.10, green: 0.14, blue: 0.20)
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Image("GATIVXLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .accessibilityLabel("GATIVX original logo")
                        .accessibilityIdentifier("gativx-onboarding-logo")
                    VStack(alignment: .leading, spacing: 4) {
                        Text("GATIVX")
                            .font(.system(size: 30, weight: .black, design: .rounded))
                            .italic()
                        GATIVXAcronymText(
                            fontSize: 7,
                            weight: .heavy,
                            tracking: 0.15,
                            minimumScaleFactor: 0.6,
                            baseColor: Color(red: 0.72, green: 0.36, blue: 0.02),
                            onDarkSurface: dashboardIsNight
                        )
                        .accessibilityIdentifier("gativx-onboarding-acronym")
                        Text("Param IT Solutions™, Belgaum")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(foreground.opacity(0.9))
                            .accessibilityIdentifier("gativx-onboarding-brand")
                    }
                }
                Spacer(minLength: 16)
                Text("Move with Purpose")
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundStyle(foreground)
                    .accessibilityIdentifier("gativx-onboarding-heading")
                Text("Set a mission that matters to you. Take action at your own pace. Track your progress, improve your habits and build vitality.")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(foreground.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 20)
                VStack(alignment: .leading, spacing: 12) {
                    Label("Your mission. Your pace.", systemImage: "scope")
                    Label("Track the progress that matters.", systemImage: "chart.line.uptrend.xyaxis")
                    Label("Build habits that last.", systemImage: "flame")
                }
                .font(.headline)
                .foregroundStyle(.white)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background((dashboardIsNight ? Color.black : Color.white).opacity(0.22), in: RoundedRectangle(cornerRadius: 20))
                Spacer(minLength: 18)
                Button {
                    hasCompletedOnboarding = true
                } label: {
                    HStack {
                        Spacer()
                        Text("Get Started").font(.headline.weight(.bold))
                        Image(systemName: "arrow.right").font(.headline.weight(.bold))
                        Spacer()
                    }
                    .padding(17)
                    .foregroundStyle(.black)
                    .background(Color(red: 1.0, green: 0.72, blue: 0.08), in: Capsule())
                }
                .accessibilityIdentifier("gativx-onboarding-get-started")
                Button("Already a member? Sign in") {
                    hasCompletedOnboarding = true
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("gativx-onboarding-sign-in")
            }
            .padding(.horizontal, 24)
            .padding(.top, 30)
            .padding(.bottom, 28)
        }
        .preferredColorScheme(dashboardColorScheme)
    }

    private var welcomeScreen: some View {
        ZStack {
            GATIVXMountainBackdrop(isNight: appearanceMode == "night").ignoresSafeArea()
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .center, spacing: 12) {
                        Image("GATIVXLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 88, height: 88)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .shadow(color: Color(red: 1.0, green: 0.42, blue: 0.04).opacity(0.32), radius: 18, y: 8)
                            .accessibilityLabel("GATIVX original logo")
                            .accessibilityIdentifier("gativx-welcome-logo")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("GATIVX").font(.system(size: 30, weight: .black, design: .rounded))
                                .accessibilityIdentifier("gativx-welcome-heading")
                                .id("gativx-welcome-top")
                            GATIVXAcronymText(
                                fontSize: 7.2,
                                weight: .heavy,
                                tracking: 0.15,
                                minimumScaleFactor: 0.62,
                                baseColor: Color(red: 1.0, green: 0.61, blue: 0.08),
                                onDarkSurface: true
                            )
                            .accessibilityIdentifier("gativx-welcome-acronym")
                            Text("Param IT Solutions™, Belgaum")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.88))
                                .accessibilityIdentifier("gativx-welcome-brand")
                        }
                    }.padding(.top, 42)
                    HStack(spacing: 14) {
                        Image(systemName: "figure.walk.motion")
                            .font(.system(size: 54, weight: .bold))
                            .foregroundStyle(Color(red: 1.0, green: 0.48, blue: 0.02))
                            .frame(width: 86, height: 86)
                            .background(Color(red: 0.04, green: 0.10, blue: 0.22), in: RoundedRectangle(cornerRadius: 22))
                            .accessibilityLabel("GATIVX walking figure")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("MOVE WITH PURPOSE").font(.caption.weight(.heavy)).tracking(1.1)
                                .foregroundStyle(Color(red: 1.0, green: 0.48, blue: 0.02))
                            Text("Your journey starts here").font(.headline.bold())
                        }
                    }
                    Spacer(minLength: 12)
                    Text("Move with purpose. Build a stronger you.").font(.system(size: 32, weight: .bold, design: .rounded))
                    Text("Track movement, understand your progress and build healthier habits with a community that keeps you moving.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text("Sign in or create a free account to continue. Your activities and health data remain private to your GATIVX account.")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("gativx-account-required-note")
                    Text("Authentication: Email/Password (Non-OTP)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 12) {
                        Text(isCreatingAccount ? "CREATE YOUR GATIVX ACCOUNT" : "WELCOME BACK TO GATIVX")
                            .font(.caption.weight(.heavy)).tracking(1)
                        if isCreatingAccount {
                            TextField("Mobile number (+91 98765 43210)", text: $mobileNumber)
                                .textContentType(.telephoneNumber)
                                .keyboardType(.phonePad)
                                .accessibilityIdentifier("gativx-mobile-field")
                                .padding(14).background(cardBackground, in: RoundedRectangle(cornerRadius: 13))
                        }
                        TextField("Email address", text: $email).textContentType(.emailAddress)
                            .focused($focusedAuthField, equals: .email)
                            // XCTest's hasKeyboardFocus predicate is not reliable for this
                            // SwiftUI TextField on the iOS 26 simulator. Keep its focus state
                            // observable through the identifier without changing VoiceOver text.
                            .accessibilityIdentifier(
                                focusedAuthField == .email
                                    ? "gativx-email-field-focused"
                                    : "gativx-email-field"
                            )
                            .textInputAutocapitalization(.never).keyboardType(.emailAddress).autocorrectionDisabled()
                            .padding(14).background(cardBackground, in: RoundedRectangle(cornerRadius: 13))
                        SecureField(isCreatingAccount ? "Create password (12+ characters)" : "Password", text: $password)
                            .focused($focusedAuthField, equals: .password)
                            .textContentType(isCreatingAccount ? .newPassword : .password)
                            .textInputAutocapitalization(.never)
                            .accessibilityIdentifier("gativx-password-field")
                            .padding(14).background(cardBackground, in: RoundedRectangle(cornerRadius: 13))
                        Button {
                            focusedAuthField = nil
                            let creatingAccount = isCreatingAccount
                            Task {
                                let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
                                if creatingAccount {
                                    await cloud.signUp(email: cleanEmail, password: password, mobileNumber: normalizedMobileNumber ?? "")
                                } else {
#if DEBUG
                                    if ProcessInfo.processInfo.arguments.contains("GATIVX_UI_TEST_INVALID_CREDENTIALS") {
                                        cloud.simulateInvalidCredentialsForUITest()
                                    } else {
                                        await cloud.signIn(email: cleanEmail, password: password)
                                    }
#else
                                    await cloud.signIn(email: cleanEmail, password: password)
#endif
                                }
                                if cloud.isSignedIn {
                                    localModeEntered = true
                                } else if creatingAccount && cloud.status.localizedCaseInsensitiveContains("check your email") {
                                    isCreatingAccount = false
                                } else if !creatingAccount {
                                    focusedAuthField = nil
                                    withAnimation(.easeOut(duration: 0.25)) {
                                        proxy.scrollTo("gativx-welcome-top", anchor: .top)
                                    }
                                }
                            }
                        } label: {
                            HStack {
                                Spacer()
                                Text(isCreatingAccount ? "Create account & continue" : "Sign in & sync").fontWeight(.bold)
                                Spacer()
                            }
                            .padding(15).foregroundStyle(.black).background(Color(red: 1.0, green: 0.48, blue: 0.02), in: Capsule())
                        }
                        .accessibilityIdentifier("gativx-auth-submit")
                        .disabled(
                            email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                            (isCreatingAccount ? (GATIVXPasswordPolicy.validationError(password) != nil || normalizedMobileNumber == nil) : password.isEmpty)
                        )
                        HStack {
                            Text(isCreatingAccount ? "Already have an account?" : "New to GATIVX?")
                                .font(.subheadline).foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            Button(isCreatingAccount ? "Sign in" : "Create account") {
                                isCreatingAccount.toggle()
                                password = ""
                                focusedAuthField = nil
                                withAnimation(.easeOut(duration: 0.25)) {
                                    proxy.scrollTo("gativx-welcome-top", anchor: .top)
                                }
                            }
                            .font(.subheadline.weight(.semibold))
                            .accessibilityIdentifier("gativx-auth-mode-toggle")
                        }
                        if !isCreatingAccount {
                            Button("Forgot password?") {
                                Task { await cloud.sendPasswordReset(email: email.trimmingCharacters(in: .whitespacesAndNewlines)) }
                            }
                            .font(.subheadline.weight(.semibold))
                            .accessibilityIdentifier("gativx-forgot-password")
                            .disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        } else {
                            Text("Use at least 12 characters, including uppercase, lowercase, a number and a symbol. Email verification may be required.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        if cloud.isRecoveringPassword {
                            SecureField("New password (12+ characters)", text: $recoveryPassword)
                                .textContentType(.newPassword)
                                .textInputAutocapitalization(.never)
                                .accessibilityIdentifier("gativx-recovery-password-field")
                                .padding(14).background(cardBackground, in: RoundedRectangle(cornerRadius: 13))
                            Button {
                                Task {
                                    await cloud.updateRecoveredPassword(recoveryPassword)
                                    if !cloud.isRecoveringPassword { recoveryPassword = ""; password = "" }
                                }
                            } label: {
                                HStack { Spacer(); Text("Update password & return to sign in").fontWeight(.bold); Spacer() }
                                    .padding(14).foregroundStyle(.black).background(Color(red: 1.0, green: 0.48, blue: 0.02), in: Capsule())
                            }
                            .accessibilityIdentifier("gativx-recovery-submit")
                            .disabled(GATIVXPasswordPolicy.validationError(recoveryPassword) != nil)
                        }
                        Text(cloud.status).font(.caption).foregroundStyle(.secondary)
                    }.padding(17).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
                    #if DEBUG
                    Button { beginGuestDemo() } label: {
                        HStack { Spacer(); Text("Continue without account (debug)").fontWeight(.semibold); Spacer() }
                            .padding(12).background(cardBackground.opacity(0.55), in: Capsule())
                    }.accessibilityIdentifier("gativx-continue-guest")
                    #endif
                    if health.isAvailable {
                        Button {
                            health.requestReadAccessAndStart(
                                for: cloud.isSignedIn ? cloud.authenticatedUserID : nil,
                                isSignedIn: cloud.isSignedIn
                            )
                        } label: {
                            Label("Connect Apple Health", systemImage: "heart.text.square")
                                .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(12)
                        }.buttonStyle(.bordered).tint(Color(red: 1.0, green: 0.48, blue: 0.02))
                            .accessibilityIdentifier("gativx-connect-apple-health")
                        Text("If you connect before signing in, HealthKit stays local. Connect again after sign-in to link it to your GATIVX account.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    Button { updateMotionMonitoringPreference(true) } label: {
                        Label("Enable Motion & Fitness", systemImage: "figure.walk")
                            .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(12)
                    }
                    .buttonStyle(.bordered).tint(neon)
                    .accessibilityIdentifier("gativx-enable-motion-tracking")
                    Text("Apple Health and Motion & Fitness are separate permissions. Connect Apple Health for combined available sources and enable iPhone step tracking as a live fallback. You control both permissions; you can also change them later in Profile.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Spacer(minLength: 24)
                }.padding(.horizontal, 22)
            }
            .scrollDismissesKeyboard(.interactively)
            }
        }.preferredColorScheme(dashboardColorScheme)
    }

    private var normalizedMobileNumber: String? {
        let raw = mobileNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = raw.filter(\.isNumber)
        guard (10...15).contains(digits.count) else { return nil }
        if raw.hasPrefix("+") { return "+" + digits }
        if digits.count == 10 { return "+91" + digits }
        return "+" + digits
    }

    private var memberProfileSetupScreen: some View {
        ZStack {
            GATIVXMountainBackdrop(isNight: appearanceMode == "night").ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: "figure.walk")
                            .font(.system(size: 38, weight: .bold))
                            .foregroundStyle(Color(red: 1.0, green: 0.48, blue: 0.02))
                            .frame(width: 64, height: 64)
                            .background(Color(red: 0.05, green: 0.12, blue: 0.25), in: RoundedRectangle(cornerRadius: 18))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("YOUR GATIVX PROFILE").font(.caption.weight(.heavy)).tracking(1.2)
                                .foregroundStyle(Color(red: 1.0, green: 0.48, blue: 0.02))
                            Text("Let’s personalise your journey").font(.title2.bold())
                            Text("Your details stay with your member profile and can be updated later.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Group {
                        profileSetupField("Full name", text: $profileNameDraft, hint: "Enter your name", focusField: .name, accessibilityID: "gativx-profile-setup-name")
                        DatePicker("Date of birth", selection: $profileDOB, in: ...Date(), displayedComponents: .date).accessibilityIdentifier("gativx-profile-setup-dob")
                            .datePickerStyle(.compact).padding(13).background(cardBackground, in: RoundedRectangle(cornerRadius: 13))
                        Picker("Gender", selection: $profileGender) {
                            Text("Prefer not to say").tag("Prefer not to say")
                            Text("Female").tag("Female")
                            Text("Male").tag("Male")
                            Text("Non-binary").tag("Non-binary")
                        }.padding(10).background(cardBackground, in: RoundedRectangle(cornerRadius: 13)).accessibilityIdentifier("gativx-profile-setup-gender")
                        profileSetupField("Height (cm)", text: $profileHeightDraft, hint: "e.g. 176", numeric: true, focusField: .height, accessibilityID: "gativx-profile-setup-height")
                        profileSetupField("Current weight (kg)", text: $profileWeightDraft, hint: "e.g. 84", numeric: true, focusField: .weight, accessibilityID: "gativx-profile-setup-weight")
                        profileSetupField("Target weight (kg) — optional", text: $profileTargetDraft, hint: "e.g. 75", numeric: true, focusField: .targetWeight, accessibilityID: "gativx-profile-setup-target")
                        Picker("Fitness goal", selection: $profileFitnessGoal) {
                            ForEach(["Improve overall fitness", "Weight management", "Build strength", "Improve endurance", "Stay active and healthy"], id: \.self) { Text($0).tag($0) }
                        }.padding(10).background(cardBackground, in: RoundedRectangle(cornerRadius: 13)).accessibilityIdentifier("gativx-profile-setup-goal")
                        Picker("Food preference", selection: $profileFoodPreference) {
                            ForEach(["Vegetarian", "Vegan", "Eggetarian", "Non-vegetarian", "Other"], id: \.self) { Text($0).tag($0) }
                        }.padding(10).background(cardBackground, in: RoundedRectangle(cornerRadius: 13)).accessibilityIdentifier("gativx-profile-setup-food")
                    }
                    Button {
                        let cleanName = profileNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleanName.isEmpty,
                              let height = Double(profileHeightDraft), (80...250).contains(height),
                              let weight = Double(profileWeightDraft), (25...350).contains(weight) else { return }
                        profileName = cleanName
                        profileDateOfBirth = GATIVXMemberProfile.dateOnlyString(from: profileDOB)
                        profileAge = Calendar.current.dateComponents([.year], from: profileDOB, to: Date()).year ?? 0
                        profileHeightCentimetres = height
                        profileWeightKilograms = weight
                        profileStartingWeightKilograms = weight
                        if let target = Double(profileTargetDraft), (25...350).contains(target) {
                            profileTargetWeightKilograms = target
                        }
                        if cloud.isSignedIn && !isGuestDemoMode {
                            saveMemberProfileToCloud()
                        }
                        profileSetupCompleted = true
                        didSaveStartingProfile = true
                    } label: {
                        HStack { Spacer(); Text("Save profile & continue").fontWeight(.bold); Spacer() }
                            .padding(16).foregroundStyle(.white)
                            .background(Color(red: 1.0, green: 0.38, blue: 0.02), in: Capsule())
                    }
                    .disabled(profileNameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              (Double(profileHeightDraft).map { !(80...250).contains($0) } ?? true) ||
                              (Double(profileWeightDraft).map { !(25...350).contains($0) } ?? true))
                    .accessibilityIdentifier("gativx-profile-setup-save")
                    Text("You can edit these details any time in Profile. Your target is a personal goal, not a medical recommendation.")
                        .font(.caption2).foregroundStyle(.secondary)
                }.padding(22)
            }.scrollDismissesKeyboard(.interactively)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Button("Next") { advanceProfileSetupFocus() }
                    .accessibilityIdentifier("gativx-profile-setup-keyboard-next")
                Spacer()
                Button("Done") { focusedProfileSetupField = nil }
                    .accessibilityIdentifier("gativx-profile-setup-keyboard-done")
            }
        }
        .preferredColorScheme(dashboardColorScheme)
            .onAppear {
                if profileNameDraft.isEmpty { profileNameDraft = profileName }
                if profileHeightDraft.isEmpty && profileHeightCentimetres > 0 { profileHeightDraft = String(format: "%.0f", profileHeightCentimetres) }
                if profileWeightDraft.isEmpty && profileWeightKilograms > 0 { profileWeightDraft = String(format: "%.1f", profileWeightKilograms) }
                if profileTargetDraft.isEmpty && profileTargetWeightKilograms > 0 { profileTargetDraft = String(format: "%.1f", profileTargetWeightKilograms) }
            }
    }

    private func advanceProfileSetupFocus() {
        switch focusedProfileSetupField {
        case .name: focusedProfileSetupField = .height
        case .height: focusedProfileSetupField = .weight
        case .weight: focusedProfileSetupField = .targetWeight
        case .targetWeight, .none: focusedProfileSetupField = nil
        }
    }

    private func profileSetupField(
        _ title: String,
        text: Binding<String>,
        hint: String,
        numeric: Bool = false,
        focusField: GATIVXProfileSetupField,
        accessibilityID: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            TextField(hint, text: text)
                // Let SwiftUI's TextField own its native first-responder
                // transition. A competing tap recognizer can consume the tap
                // before the next numeric field receives keyboard focus.
                .focused($focusedProfileSetupField, equals: focusField)
                .keyboardType(numeric ? .decimalPad : .default)
                .textInputAutocapitalization(numeric ? .never : .words)
                .submitLabel(.next)
                .onSubmit { advanceProfileSetupFocus() }
                // Keep the TextField's native hit testing and first-responder
                // transition intact; the shared FocusState is the sole owner.
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
                // Put the identifier on the actual editable control, not its
                // decorative VStack, so XCTest and VoiceOver address the field
                // that owns the live @State binding.
                .accessibilityIdentifier(accessibilityID)
                .padding(14).background(cardBackground, in: RoundedRectangle(cornerRadius: 13))
        }
    }

    private var needsMemberProfileSetup: Bool {
        // The persisted profile fields are the source of truth for whether the
        // required setup is complete. The completion flag can lag a SwiftUI
        // The explicit cloud save and verified refresh are the source of truth; relying on local state alone can
        // leave a guest stuck on the setup screen even after valid fields save.
        let hasName = !profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasMeasurements = profileHeightCentimetres > 0 && profileWeightKilograms > 0
        return !hasName || !hasMeasurements
    }

    private var canEnterDashboard: Bool {
        #if DEBUG
        return !cloud.isRecoveringPassword && (cloud.isSignedIn || localModeEntered || isGuestDemoMode)
        #else
        return cloud.isSignedIn && !cloud.isRecoveringPassword
        #endif
    }

    var body: some View {
        // Keep the root container stable while switching between welcome and dashboard.
        // Registration/sign-in is the first-run entry point.
        ZStack {
        Group {
        if canEnterDashboard && needsMemberProfileSetup && !didSaveStartingProfile && !localModeEntered && !isGuestDemoMode {
            memberProfileSetupScreen
        } else if canEnterDashboard {
        TabView(selection: $selectedTab) {
            NavigationStack { homeDashboard.navigationTitle("").toolbar(.hidden, for: .navigationBar) }
                .tabItem { Label("Home", systemImage: "house.fill").accessibilityLabel("Home").accessibilityIdentifier("gativx-tab-home") }.tag(0)
            NavigationStack { activityScreen.navigationTitle("").toolbar(.hidden, for: .navigationBar) }
                .tabItem { Label("Activity", systemImage: "figure.walk").accessibilityLabel("Activity").accessibilityIdentifier("gativx-tab-activity") }.tag(1)
            NavigationStack {
                missionsScreen
                    .navigationTitle("")
                    .toolbar(.hidden, for: .navigationBar)
            }
                .tabItem { Label("Mission", systemImage: "target").accessibilityLabel("Mission").accessibilityIdentifier("gativx-tab-mission") }.tag(2)
            NavigationStack { communityScreen.navigationTitle("Community") }
                .tabItem { Label("Community", systemImage: "person.2.fill").accessibilityLabel("Community").accessibilityIdentifier("gativx-tab-community") }.tag(3)
            NavigationStack { profileScreen.navigationTitle("Profile") }
                .tabItem { Label("Profile", systemImage: "person.crop.circle").accessibilityLabel("Profile").accessibilityIdentifier("gativx-tab-profile") }.tag(4)
        }
        .toolbarBackground(pageBackground, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarColorScheme(dashboardIsNight ? .dark : .light, for: .tabBar)
        .onChange(of: selectedTab) { _, newTab in
            isGuruFieldFocused = false
            if newTab != 4 { previousTabBeforeProfile = newTab }
        }
        .onReceive(NotificationCenter.default.publisher(for: .gativxOpenGuru)) { _ in
            isGuruPresented = true
        }
        .onChange(of: cloud.authenticatedUserID) { _, _ in
            loadMemberProfilePhoto()
        }
        .sheet(isPresented: $isNotificationsPresented) {
            NavigationStack {
                VStack(spacing: 12) {
                    Image(systemName: "bell.badge")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(neon)
                    Text("Today's movement summary")
                        .font(.title2.weight(.bold))
                        .accessibilityIdentifier("gativx-daily-summary")
                    HStack(spacing: 18) {
                        VStack {
                            Text(displayedDailySteps?.formatted() ?? "—").font(.title3.bold())
                            Text("Steps").font(.caption).foregroundStyle(.secondary)
                        }
                        VStack {
                            Text(displayedDailyDistanceKm.map { String(format: "%.2f", $0) } ?? "—").font(.title3.bold())
                            Text("km").font(.caption).foregroundStyle(.secondary)
                        }
                        VStack {
                            Text(dailySummaryEstimatedActiveCaloriesKcal.map(String.init) ?? "—").font(.title3.bold())
                            Text("Est. kcal").font(.caption).foregroundStyle(.secondary)
                        }
                        VStack {
                            Text(displayedActiveCaloriesKcal.map(String.init) ?? "—").font(.title3.bold())
                            Text("Apple Health kcal").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text("Steps and distance use iPhone Core Motion. Active calories are measured by Apple Health; no estimated-calorie fallback is substituted.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(28)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(pageBackground.ignoresSafeArea())
                .navigationTitle("Daily summary")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { isNotificationsPresented = false }
                    }
                }
            }
        }
        .sheet(item: $selectedGATIVXModule) { module in
            NavigationStack {
                GATIVXModuleDestinationView(module: module, context: moduleContext)
                    .navigationTitle(module.title)
                    .navigationBarTitleDisplayMode(.inline)
            }
            .preferredColorScheme(dashboardColorScheme)
        }
        .fullScreenCover(isPresented: $isGuruPresented) {
            NavigationStack {
                guruScreen
                    .navigationTitle("GATIVX GURU")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { isGuruPresented = false }
                                .accessibilityIdentifier("gativx-guru-dismiss")
                        }
                    }
            }
            .preferredColorScheme(dashboardColorScheme)
        }
        .tint(neon)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preferredColorScheme(dashboardColorScheme)
        .onAppear {
            purgeLegacyPersistentProfileCopies()
            _ = motionActiveMinuteStore.migrateLegacyDataToGuestIfNeeded()
            if let accountID = cloud.authenticatedUserID {
                refreshMemberProfileFromCloud(for: accountID)
            }
            loadGuruProfile(for: isGuestDemoMode ? Optional(demoSessionID) : cloud.authenticatedUserID)
            loadMissionProfile(for: isGuestDemoMode ? Optional(demoSessionID) : cloud.authenticatedUserID)
            // Migrate existing journeys once, preserving the duration they were already using.
            if guruProfile.journeyStartedAt > 0 && guruProfile.activeJourneyDurationDays <= 0 {
                guruProfile.activeJourneyDurationDays = guruProfile.journeyDurationDays
            }
            health.onDailyTotal = { day, total in
                guard cloud.isSignedIn,
                      let ownerID = cloud.authenticatedUserID,
                      health.isActiveForCurrentAccount else { return }
                Task {
                    guard cloud.isSignedIn,
                          cloud.authenticatedUserID == ownerID,
                          health.isActiveForCurrentAccount else { return }
                    await cloud.syncSteps(date: day, steps: total)
                }
            }
            health.onMeasuredSamples = { samples in
                guard cloud.isSignedIn,
                      let ownerID = cloud.authenticatedUserID,
                      health.isActiveForCurrentAccount else { return }
                Task {
                    guard cloud.isSignedIn,
                          cloud.authenticatedUserID == ownerID,
                          health.isActiveForCurrentAccount else { return }
                    _ = await cloud.syncHealthKitMeasurements(samples, expectedOwnerID: ownerID)
                }
            }
            health.onActiveEnergy = { day, total in
                guard cloud.isSignedIn,
                      let ownerID = cloud.authenticatedUserID,
                      health.isActiveForCurrentAccount else { return }
                Task {
                    guard cloud.isSignedIn,
                          cloud.authenticatedUserID == ownerID,
                          health.isActiveForCurrentAccount else { return }
                    await cloud.syncActiveEnergy(date: day, kilocalories: total)
                }
            }
            health.resumeIfPreviouslyConnected(
                for: cloud.isSignedIn ? cloud.authenticatedUserID : nil,
                isSignedIn: cloud.isSignedIn
            )
            health.retryPendingWorkoutExports()
            health.refreshOnForeground()
            if motionMonitoringEnabled { startLiveMotionMonitor() }
            loadMemberProfilePhoto()
            loadActivityHistory()
            if cloud.isSignedIn {
                Task {
                    await cloud.retryPendingHealthSyncs()
                    await cloud.retryPendingActivitySessions()
                }
                syncSavedActivitySessions()
            }
            if let recoveredStart = routeRecorder.recoveredStartedAt {
                selectedActivity = routeRecorder.recoveredActivity ?? "Walking"
                sessionStatus = "Unfinished activity recovered from \(recoveredStart.formatted(date: .abbreviated, time: .shortened))."
            }
        }
        .onChange(of: cloud.authenticatedUserID) { _, accountID in
            resetLiveMotionSnapshotForAccountChange()
            _ = motionActiveMinuteStore.migrateLegacyDataToGuestIfNeeded()
            purgeLegacyPersistentProfileCopies()
            clearMemberProfileState(status: accountID == nil ? "Sign in to load your shared profile." : "Loading the new account profile…")
            if let accountID { refreshMemberProfileFromCloud(for: accountID) }
            // A GPS draft belongs to the account that started it. Pause location
            // collection before another account can enter the activity screen.
            if routeRecorder.activitySessionID != nil && routeRecorder.activityOwnerID != accountID {
                routeRecorder.pauseForAccountChange()
                pedometer.stopUpdates()
                sessionStarted = nil
                activeSessionID = nil
                sessionSteps = nil
                sessionMotionDistanceMeters = nil
                isFinishingSession = false
                sessionStatus = "Unfinished activity paused because the account changed. Sign in to the original account to resume or save it."
            } else if let recoveredStart = routeRecorder.recoveredStartedAt,
                      routeRecorder.activityOwnerID == accountID {
                sessionStatus = "Unfinished activity recovered from \(recoveredStart.formatted(date: .abbreviated, time: .shortened))."
            }
            health.resumeIfPreviouslyConnected(for: accountID, isSignedIn: accountID != nil)
            if motionMonitoringEnabled && !motionTrackingMatchesCurrentContext {
                updateMotionMonitoringPreference(false)
            }
            // Load a distinct local Guru profile and voice/chat scope whenever the signed-in member changes.
            loadGuruProfile(for: accountID)
            loadMissionProfile(for: accountID)
            guruVoiceCoordinator.bindAccountScope(accountID)
        }
        .onChange(of: guruProfile) { _, profile in
            saveGuruProfile(profile)
        }
        .onChange(of: missionProfile) { _, _ in saveMissionProfile() }
        .onChange(of: health.latestWeightKg) { _, kilograms in
            guard let kilograms, kilograms.isFinite, kilograms > 0 else { return }
            missionProfileStore.updateHealthKitWeight(kilograms, in: &missionProfile)
        }
        .onChange(of: cloud.isSignedIn) { _, signedIn in
            resetLiveMotionSnapshotForAccountChange()
            _ = motionActiveMinuteStore.migrateLegacyDataToGuestIfNeeded()
            localModeEntered = signedIn && !cloud.isRecoveringPassword
            health.resumeIfPreviouslyConnected(
                for: signedIn ? cloud.authenticatedUserID : nil,
                isSignedIn: signedIn
            )
            if motionMonitoringEnabled && !motionTrackingMatchesCurrentContext {
                updateMotionMonitoringPreference(false)
            }
            if signedIn {
                Task {
                    await cloud.retryPendingHealthSyncs()
                    await cloud.retryPendingActivitySessions()
                }
                if health.isActiveForCurrentAccount {
                    health.retryPendingWorkoutExports()
                    health.refreshRecentDays()
                    health.refreshTodayEnergy()
                }
                syncCurrentMotionSnapshotToCloud()
                syncSavedActivitySessions()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                health.retryPendingWorkoutExports()
                health.refreshOnForeground()
                if motionMonitoringEnabled { startLiveMotionMonitor() }
                if cloud.isSignedIn {
                    Task {
                    await cloud.retryPendingHealthSyncs()
                    await cloud.retryPendingActivitySessions()
                }
                    syncCurrentMotionSnapshotToCloud()
                    syncSavedActivitySessions()
                }
            } else if sessionStarted == nil && !routeRecorder.isRecording {
                stopLiveMotionMonitor()
            }
        }
        } else if !hasCompletedOnboarding &&
                    ProcessInfo.processInfo.environment["GATIVX_UI_TEST_SKIP_ONBOARDING"] != "1" {
            onboardingScreen
        } else {
            welcomeScreen
        }
        }
        if isModuleMenuPresented {
            GATIVXModuleDrawer(
                selectedTab: $selectedTab,
                selectedModule: $selectedGATIVXModule,
                isPresented: $isModuleMenuPresented,
                isGuruPresented: isGuruPresented
            )
                .transition(.move(edge: .leading))
                .zIndex(20)
        }
        if launchSplashVisible {
            GATIVXLaunchSplashView()
                .transition(.opacity)
                .zIndex(10)
                .accessibilityIdentifier("gativx-launch-splash")
        }
        }
        .onOpenURL { url in
            Task { await cloud.handleRecoveryURL(url) }
        }
        .task {
            guard launchSplashVisible else { return }
            if ProcessInfo.processInfo.environment["GATIVX_UI_TEST_SHOW_SPLASH"] == "1" {
                try? await Task.sleep(nanoseconds: 120_000_000_000)
                return
            }
            // Authentication and session restoration continue behind this short overlay.
            try? await Task.sleep(nanoseconds: 250_000_000)
            if reduceMotion { launchSplashVisible = false }
            else { withAnimation(.easeOut(duration: 0.32)) { launchSplashVisible = false } }
        }
        // Make the conditional welcome/dashboard root occupy the complete iPhone
        // window. Applying this outside the branch prevents SwiftUI from sizing
        // the first-run screen to its content and leaving letterboxed black areas.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(pageBackground.ignoresSafeArea())
        .onAppear {
            // Reset persisted local-only entry once at the stable root for UI tests.
            // Keeping this outside the conditional dashboard branch prevents the reset
            // from immediately undoing the explicit entry action being tested.
            if ProcessInfo.processInfo.environment["GATIVX_UI_TEST_RESET_LOCAL_MODE"] == "1" {
                localModeEntered = false
            }
            if ProcessInfo.processInfo.environment["GATIVX_UI_TEST_RESET_ONBOARDING"] == "1" {
                hasCompletedOnboarding = false
            }
        }
    }
}

private struct GATIVXSplashEnergyTrails: View {
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack {
                // Upper-left energy sweep.
                ForEach(0..<3, id: \.self) { index in
                    Path { path in
                        path.move(to: CGPoint(x: -w * 0.16, y: h * (0.19 + Double(index) * 0.025)))
                        path.addCurve(
                            to: CGPoint(x: w * 0.68, y: -h * 0.025),
                            control1: CGPoint(x: w * 0.05, y: h * (0.015 + Double(index) * 0.02)),
                            control2: CGPoint(x: w * 0.27, y: h * 0.005)
                        )
                    }
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.0), Color.yellow.opacity(0.95), .white.opacity(0.95), Color.orange.opacity(0.0)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: index == 1 ? 2.2 : 1.1, lineCap: .round)
                    )
                    .shadow(color: .yellow.opacity(0.85), radius: 7)
                }

                // Lower-right energy sweep.
                ForEach(0..<3, id: \.self) { index in
                    Path { path in
                        path.move(to: CGPoint(x: w * 1.16, y: h * (0.77 + Double(index) * 0.025)))
                        path.addCurve(
                            to: CGPoint(x: w * 0.30, y: h * 1.025),
                            control1: CGPoint(x: w * 0.91, y: h * 0.99),
                            control2: CGPoint(x: w * 0.64, y: h * 1.005)
                        )
                    }
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.0), Color.yellow.opacity(0.95), .white.opacity(0.95), Color.orange.opacity(0.0)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: index == 1 ? 2.2 : 1.1, lineCap: .round)
                    )
                    .shadow(color: .yellow.opacity(0.85), radius: 7)
                }
            }
            .frame(width: w, height: h)
            .allowsHitTesting(false)
        }
        .accessibilityHidden(true)
    }
}

private struct GATIVXLaunchSplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasEntered = false
    private let midnightNavy = Color(red: 10.0 / 255.0, green: 26.0 / 255.0, blue: 58.0 / 255.0)
    private let champagneGold = Color(red: 197.0 / 255.0, green: 161.0 / 255.0, blue: 107.0 / 255.0)

    var body: some View {
        ZStack {
            midnightNavy.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer(minLength: 24)
                VStack(spacing: 18) {
                    Image("GATIVXLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 270, maxHeight: 190)
                        .accessibilityLabel("Approved GATIVX logo")
                        .accessibilityIdentifier("gativx-splash-approved-logo")
                    Capsule().fill(champagneGold).frame(width: 46, height: 3)
                    Text(GATIVXBrand.acronym)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.94))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .accessibilityIdentifier("gativx-splash-acronym")
                    ProgressView().tint(champagneGold).scaleEffect(1.05).padding(.top, 8)
                    Text("Loading GATIVX…")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                        .accessibilityIdentifier("gativx-splash-loading-status")
                }
                .frame(maxWidth: 340)
                .padding(.horizontal, 24)
                Spacer(minLength: 24)
                Text("Param IT Solutions, Belgaum")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .tracking(0.25)
                    .foregroundStyle(champagneGold)
                    .padding(.bottom, 10)
                    .accessibilityIdentifier("gativx-splash-attribution")
            }
            .padding(.horizontal, 18)
            .padding(.top, 22)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(reduceMotion || hasEntered ? 1 : 0)
            .scaleEffect(reduceMotion || hasEntered ? 1 : 0.985)
            .onAppear {
                guard !reduceMotion else { hasEntered = true; return }
                withAnimation(.easeOut(duration: 0.42)) { hasEntered = true }
            }
        }
        .accessibilityElement(children: .contain)
    }
}


