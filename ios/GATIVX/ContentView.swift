import SwiftUI
import AVFoundation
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
    @StateObject private var health = HealthKitManager()
    @StateObject private var cloud = SupabaseRESTClient()
    @StateObject private var routeRecorder = GPSRouteRecorder()
    @State private var routeMapCameraPosition: MapCameraPosition = .automatic
    @State private var showLiveRouteMap = false
    @State private var isGuestDemoMode = false
    @State private var didSaveStartingProfile = false
    @State private var demoSessionID = UUID().uuidString
    private let demoProfileBackupKey = "gativx.demo.profile-backup.v1"
    private let demoProfileKeys = [
        "gativx.profile.name", "gativx.profile.age", "gativx.profile.dateOfBirth",
        "gativx.profile.gender", "gativx.profile.heightCentimetres",
        "gativx.profile.weightKilograms", "gativx.profile.targetWeightKilograms",
        "gativx.profile.startingWeightKilograms", "gativx.profile.setupCompleted",
        "gativx.profile.foodPreference", "gativx.profile.fitnessGoal"
    ]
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
    private let memberProfileLocalStore = GATIVXMemberProfileLocalStore()
    private let guruProfileStore = GATIVXGuruProfileStore()
    @State private var email = ""
    @State private var mobileNumber = ""
    @State private var password = ""
    @FocusState private var focusedAuthField: GATIVXAuthField?
    @State private var isCreatingAccount = false
    @AppStorage("gativx.motion.dailyTrackingEnabled") private var motionMonitoringEnabled = false
    @AppStorage("gativx.motion.dailyTrackingAccountID") private var motionTrackingAccountID = ""
    @AppStorage("gativx.profile.name") private var profileName = ""
    @AppStorage("gativx.profile.age") private var profileAge = 0
    @AppStorage("gativx.profile.dateOfBirth") private var profileDateOfBirth = ""
    @AppStorage("gativx.profile.gender") private var profileGender = "Prefer not to say"
    @AppStorage("gativx.profile.heightCentimetres") private var profileHeightCentimetres = 0.0
    @AppStorage("gativx.profile.weightKilograms") private var profileWeightKilograms = 0.0
    @AppStorage("gativx.profile.targetWeightKilograms") private var profileTargetWeightKilograms = 0.0
    @AppStorage("gativx.profile.startingWeightKilograms") private var profileStartingWeightKilograms = 0.0
    @AppStorage("gativx.profile.storageScope") private var profileStorageScope = "legacy"
    @AppStorage("gativx.profile.setupCompleted") private var profileSetupCompleted = false
    @AppStorage("gativx.profile.foodPreference") private var profileFoodPreference = "Vegetarian"
    @AppStorage("gativx.profile.fitnessGoal") private var profileFitnessGoal = "Improve overall fitness"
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

    /// Restore member profile fields if the app was closed during a guest demo.
    private func restoreProfileAfterInterruptedDemoIfNeeded() {
        let defaults = UserDefaults.standard
        guard let encoded = defaults.string(forKey: demoProfileBackupKey),
              let data = encoded.data(using: .utf8),
              let values = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        for key in demoProfileKeys {
            if let value = values[key] { defaults.set(value, forKey: key) }
            else { defaults.removeObject(forKey: key) }
        }
        defaults.removeObject(forKey: demoProfileBackupKey)
    }

    private func beginGuestDemo() {
        guard !cloud.isSignedIn else { return }
        let defaults = UserDefaults.standard
        let existing = defaults.dictionaryRepresentation().filter { demoProfileKeys.contains($0.key) }
        if let data = try? JSONSerialization.data(withJSONObject: existing, options: [.fragmentsAllowed]),
           let encoded = String(data: data, encoding: .utf8) {
            defaults.set(encoded, forKey: demoProfileBackupKey)
        }
        for key in demoProfileKeys { defaults.removeObject(forKey: key) }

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
        loadMemberProfilePhoto()
        loadActivityHistory()
    }

    private func endGuestDemo() {
        guard isGuestDemoMode else { return }
        stopLiveMotionMonitor()
        if routeRecorder.activityOwnerID == demoSessionID { routeRecorder.clearDraft() }
        isGuestDemoMode = false
        restoreProfileAfterInterruptedDemoIfNeeded()
        localModeEntered = false
        selectedTab = 0
        profileHeightInput = formattedProfileMeasurement(profileHeightCentimetres)
        profileWeightInput = formattedProfileMeasurement(profileWeightKilograms)
        profileTargetWeightInput = formattedProfileMeasurement(profileTargetWeightKilograms)
        loadGuruProfile(for: cloud.authenticatedUserID)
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

    /// Core Motion is the primary source in the free-sideload build.
    private var displayedDailySteps: Int? { liveMotionSteps ?? health.todaySteps }

    private var displayedDailyDistanceKm: Double? {
        if let liveMotionDistanceMeters { return liveMotionDistanceMeters / 1_000 }
        return health.todayWalkingRunningDistanceKm
    }

    private var displayedActiveCaloriesKcal: Int? {
        MotionFitnessMetrics.estimatedActiveCalories(
            distanceMeters: liveMotionDistanceMeters,
            bodyWeightKg: profileWeightKilograms
        ) ?? health.todayActiveEnergyKcal
    }

    private var displayedExerciseMinutes: Int? { liveMotionActiveMinutes ?? health.todayExerciseMinutes }

    private var displayedStepSource: String {
        if liveMotionSteps != nil { return "iPhone Core Motion · today's cumulative steps" }
        if health.todaySteps != nil { return "Optional Apple Health source" }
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
    @State private var guruSpeechSynthesizer = AVSpeechSynthesizer()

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
    private let brandOrange = Color(red: 1.0, green: 0.48, blue: 0.02)
    private var pageBackground: Color { Color(uiColor: .systemGroupedBackground) }
    private var cardBackground: Color { Color(uiColor: .secondarySystemGroupedBackground) }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        return hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening")
    }

    private func metricCard(_ title: String, value: String, unit: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: symbol).font(.title3.weight(.semibold)).foregroundStyle(neon)
            Text(title.uppercased()).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.title2.weight(.bold).monospacedDigit())
                Text(unit).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var stepRing: some View {
        ZStack {
            Circle().stroke(neon.opacity(0.15), lineWidth: 15)
            Circle().trim(from: 0, to: stepProgress).stroke(neon, style: StrokeStyle(lineWidth: 15, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: neon.opacity(0.35), radius: 9)
            VStack(spacing: 5) {
                Image(systemName: "figure.walk").font(.title2).foregroundStyle(neon)
                Text(displayedDailySteps?.formatted() ?? "—").font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.7).lineLimit(1)
                Text("OF \(max(dailyStepGoal, 1).formatted()) STEPS").font(.caption2.weight(.bold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
                Text(displayedDailySteps.map { String(format: "%.1f%% complete", GATIVXRingProgress.fraction(value: $0, goal: dailyStepGoal) * 100) } ?? (motionMonitoringEnabled ? "Waiting for iPhone pedometer" : "Enable Motion & Fitness in Profile")).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Today's steps")
        .accessibilityValue(displayedDailySteps.map { "\($0) of \(max(dailyStepGoal, 1))" } ?? "No reading")
        .accessibilityIdentifier("gativx-ring-steps")
    }

    private var dashboardIsNight: Bool {
        appearanceMode == "night" ||
        (appearanceMode == "system" && colorScheme == .dark)
    }

    private var memberMissionBanner: some View {
        let mission = guruProfile.goal.trimmingCharacters(in: .whitespacesAndNewlines)
        let member = profileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let variant = GATIVXHeroBannerVariant.fromProfileGender(profileGender)
        let heroSymbol: String = {
            switch variant {
            case .male: return "figure.hiking"
            case .female: return "figure.run"
            case .couple: return "figure.2.walk"
            }
        }()
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Text("GX")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                Text("GATIVX™")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .tracking(1)
            }
            .foregroundStyle(.white)
            Text(member.isEmpty ? "YOUR PERSONAL MISSION" : "\(member)’s Mission")
                .font(.caption.weight(.heavy))
                .tracking(0.8)
                .foregroundStyle(.white.opacity(0.96))
            Text(mission.isEmpty ? "Set your personal mission in Guru" : mission)
                .font(.system(size: 27, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("gativx-member-mission-title")
            Text("My journey to a fitter, stronger & healthier me")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.94))
            Text("A Product of Param IT Solutions™, Belgaum")
                .font(.system(size: 8, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .padding(.top, 5)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 190, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color(red: 0.92, green: 0.16, blue: 0.02), brandOrange, Color(red: 1.0, green: 0.70, blue: 0.04), Color(red: 0.03, green: 0.10, blue: 0.22)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: heroSymbol)
                .font(.system(size: 70, weight: .black))
                .foregroundStyle(.white.opacity(0.22))
                .padding(14)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-member-mission-banner")
    }

    private var brandSignature: some View {
        VStack(spacing: 5) {
            Text("GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | XCELLENCE")
                .font(.system(size: 8, weight: .heavy, design: .rounded))
                .tracking(0.25)
                .minimumScaleFactor(0.65)
                .lineLimit(1)
            Text("Param IT Solutions™, Belgaum")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(dashboardIsNight ? Color.white.opacity(0.88) : Color.primary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("gativx-brand-signature")
    }

    private var homeDashboard: some View {
        GeometryReader { geometry in
            homeDashboardContent(width: geometry.size.width, height: geometry.size.height)
        }
        .accessibilityIdentifier("gativx-home-dashboard")
    }

    private func homeDashboardContent(width: CGFloat, height: CGFloat) -> some View {
        let horizontalInset = min(max(width * 0.035, 12), 18)
        let contentWidth = max(width - horizontalInset * 2, 0)
        let titleWidth = max(contentWidth - 34 - 34 - 32 - 36 - 24 - 40, 72)
        let heroHeight = min(max(width * 0.49, 178), 204)
        let spacing: CGFloat = height < 780 ? 12 : 15

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: spacing) {
                dashboardHeader(width: width, titleWidth: titleWidth, heroHeight: heroHeight)
                memberMissionBanner
                dailyStepCounterCard(width: width)
                wellnessMeters
                todayMissionCard
                todayActivityCard
                activityTrackerCard
                guruEntryCard
                myJourneyCard
                guidedWellnessCard
                brandSignature
            }
            .padding(.horizontal, horizontalInset)
            .padding(.top, 10)
            .padding(.bottom, 112)
            .frame(width: width, alignment: .leading)
        }
        
        .background(pageBackground.ignoresSafeArea())
        .accessibilityIdentifier("gativx-home-dashboard")
    }

    private func dashboardHeader(width: CGFloat, titleWidth: CGFloat, heroHeight: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            GATIVXMountainBackdrop(isNight: dashboardIsNight)
                .frame(maxWidth: .infinity)
                .frame(height: heroHeight)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            VStack(alignment: .leading, spacing: 17) {
                HStack(alignment: .center, spacing: 8) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) { isModuleMenuPresented = true }
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open GATIVX menu")
                    .accessibilityIdentifier("gativx-header-menu")
                    ZStack {
                        RoundedRectangle(cornerRadius: 10).fill(neon).frame(width: 34, height: 34)
                        Image(systemName: "figure.run").font(.system(size: 19, weight: .black)).foregroundStyle(.black)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text("GATIVX")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .tracking(-0.7)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                        Text("YOUR GOAL. YOUR PURPOSE. YOUR GATI.")
                            .font(.system(size: 6.5, weight: .heavy))
                            .tracking(0.45)
                            .lineLimit(1)
                            .minimumScaleFactor(0.45)
                    }
                    .frame(width: titleWidth, alignment: .leading)
                    .clipped()
                    Button { isNotificationsPresented = true } label: {
                        Image(systemName: "bell.badge")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Daily summary")
                    .accessibilityIdentifier("gativx-header-notifications")
                    Button { selectedTab = 4 } label: {
                        Group {
                            if let data = profilePhotoData, let image = UIImage(data: data) {
                                Image(uiImage: image).resizable().scaledToFill()
                            } else {
                                Image(systemName: "person.crop.circle.fill").resizable().scaledToFit().padding(3)
                            }
                        }
                        .frame(width: 32, height: 32)
                        .foregroundStyle(.white)
                        .clipShape(Circle())
                        .padding(2)
                        .overlay(Circle().stroke(neon, lineWidth: 1.8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open member profile")
                    .accessibilityIdentifier("gativx-header-profile")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 5) {
                    Text(greeting + " 👋")
                        .font(.system(size: min(max(width * 0.062, 22), 26), weight: .bold, design: .rounded))
                    Text("Every step moves you closer to your purpose.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.9))

                }
            }
            .foregroundStyle(.white)
            .padding(17)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-dashboard-header")
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dailyStepDetails: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("TODAY'S STEPS").font(.caption.weight(.heavy)).tracking(0.9).foregroundStyle(.secondary)
            Text("Daily movement").font(.title3.weight(.bold))
            Text(max(dailyStepGoal, 1).formatted() + " step goal")
                .font(.subheadline.weight(.semibold))
            Text(displayedDailySteps.map {
                $0 >= dailyStepGoal
                    ? "Goal achieved. Brilliant work!"
                    : "\((max(dailyStepGoal - $0, 0)).formatted()) steps to go"
            } ?? "Enable iPhone Motion & Fitness step tracking in Profile.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func dailyStepCounterLayout(width: CGFloat, ringDiameter: CGFloat) -> some View {
        if width < 430 {
            VStack(spacing: 12) {
                stepRing.frame(width: ringDiameter, height: ringDiameter)
                dailyStepDetails
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 14) {
                stepRing.frame(width: ringDiameter, height: ringDiameter)
                dailyStepDetails
            }
        }
    }

    private func dailyStepCounterCard(width: CGFloat) -> some View {
        let ringDiameter = min(max(width * 0.34, 128), 148)
        return dailyStepCounterLayout(width: width, ringDiameter: ringDiameter)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 23, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 23).stroke(neon.opacity(0.5), lineWidth: 1))
            // Keep the card as a container so the combined Steps-ring accessibility
            // element remains independently discoverable by VoiceOver and XCTest.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("gativx-daily-step-counter")
    }

    private var todayMissionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("TODAY'S MISSION", systemImage: "flag.checkered")
                    .font(.caption.weight(.heavy)).tracking(0.8)
                Spacer()
                Text("01 / DAILY").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            Text("Move with purpose.").font(.title2.weight(.bold))
            Text("Reach your daily movement goal one step at a time. Consistency matters more than perfection.")
                .font(.subheadline).foregroundStyle(.secondary)
            ProgressView(value: stepProgress).tint(neon)
            HStack {
                Text(displayedDailySteps.map { "\($0.formatted()) steps completed" } ?? "Waiting for step data")
                Spacer()
                Text("\(Int(stepProgress * 100))%").fontWeight(.bold)
            }
            .font(.caption.weight(.semibold))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-todays-mission")
    }

    private var todayActivityCard: some View {
        let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("TODAY'S ACTIVITY").font(.caption.weight(.heavy)).tracking(0.9).foregroundStyle(.secondary)
                Spacer()
                Text("Today").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: columns, spacing: 10) {
                wellnessSnapshotCard(
                    "Distance",
                    value: displayedDailyDistanceKm.map { String(format: "%.2f", $0) } ?? "—",
                    unit: "km", symbol: "figure.walk", tint: .green
                )
                wellnessSnapshotCard(
                    "Active time",
                    value: displayedExerciseMinutes.map(String.init) ?? "—",
                    unit: "min", symbol: "stopwatch.fill", tint: .orange
                )
                wellnessSnapshotCard(
                    "Calories",
                    value: displayedActiveCaloriesKcal.map(String.init) ?? (profileWeightKilograms > 0 ? "—" : "Add weight"),
                    unit: "kcal", symbol: "flame.fill", tint: .pink
                )
                wellnessSnapshotCard(
                    "Floors ascended",
                    value: liveMotionFloorsAscended.map(String.init) ?? "—",
                    unit: "floors", symbol: "stairs", tint: .red
                )
            }
            if let bmi = MotionFitnessMetrics.bmi(heightCentimetres: profileHeightCentimetres, weightKilograms: profileWeightKilograms) {
                HStack {
                    Text("BMI · " + String(format: "%.1f", bmi))
                        .font(.caption.weight(.semibold))
                    Spacer()
                    if let target = effectiveWeightGoalKg {
                        Text("Target · " + String(format: "%.1f kg", target))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let progress = weightGoalProgress {
                    ProgressView(value: progress).tint(neon)
                    Text("\(Int(progress * 100))% toward your weight goal")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            Text("Steps, distance, floors and cadence use iPhone Core Motion. Calories are estimated from measured distance and your saved weight.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    private var activityTrackerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("ACTIVITY TRACKER", systemImage: "figure.walk")
                .font(.caption.weight(.heavy)).tracking(0.9).foregroundStyle(.secondary)
            Text(routeRecorder.hasUnreadableDraft
                 ? "Your previous route needs recovery."
                 : "Ready for your next walk?")
                .font(.headline)
            Button {
                // Home is navigation only. GPS and pedometer recording begin
                // only after the member explicitly starts an activity on Activity.
                selectedTab = 1
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "figure.walk").font(.headline.weight(.black))
                    Text(sessionStarted != nil
                         ? "CONTINUE WALK"
                         : routeRecorder.hasUnreadableDraft
                            ? "RECOVERY NEEDED"
                            : routeRecorder.recoveredStartedAt != nil
                                ? "RECOVER WALK"
                                : "START WALK")
                        .font(.headline.weight(.black)).tracking(0.6)
                    Spacer()
                    Image(systemName: "arrow.right").font(.headline.weight(.bold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(neon, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            Text("Track steps, active time and your GPS route.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(16)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var guruEntryCard: some View {
        Button {
            isGuruFieldFocused = false
            isGuruPresented = true
        } label: {
            HStack(alignment: .top, spacing: 13) {
                Image(systemName: "sparkles").font(.system(size: 27, weight: .bold)).foregroundStyle(neon).frame(width: 38)
                VStack(alignment: .leading, spacing: 5) {
                    Label("Guru", systemImage: "leaf.fill").font(.caption.weight(.heavy)).foregroundStyle(neon)
                    Text("GATI GURU").font(.caption2.weight(.heavy)).tracking(1).foregroundStyle(.secondary)
                    Text("Reconnect with your why.").font(.headline)
                    Text(guruProfile.purpose.isEmpty
                         ? "Your purpose, your emotion and one small next action."
                         : guruProfile.purpose)
                        .font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("gativx-guru-entry")
    }

    private var myJourneyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("MY JOURNEY", systemImage: "chart.xyaxis.line")
                    .font(.caption.weight(.heavy)).tracking(0.8)
                Spacer()
                Button("View all") { selectedTab = 1 }.font(.caption.weight(.bold))
            }
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(visibleActivityHistory.count)")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                Text("activities saved")
                    .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
            if let latest = visibleActivityHistory.first {
                HStack {
                    Image(systemName: "figure.walk.circle.fill").font(.title2).foregroundStyle(neon)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(latest.activity).font(.subheadline.weight(.bold))
                        Text(latest.startedAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(latest.durationText).font(.caption.weight(.semibold))
                }
                .padding(11).background(pageBackground, in: RoundedRectangle(cornerRadius: 14))
            } else {
                Text("Your completed walks will appear here after you save your first activity.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Text(historyStatus).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(16)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var guidedWellnessCard: some View {
        Button { isGuruPresented = true } label: {
            HStack(spacing: 13) {
                Image(systemName: "figure.mind.and.body").font(.system(size: 25, weight: .semibold)).foregroundStyle(neon).frame(width: 38)
                VStack(alignment: .leading, spacing: 4) {
                    Text("GUIDED WELLNESS").font(.caption.weight(.heavy)).tracking(0.9).foregroundStyle(.secondary)
                    Text("Move forward, together.").font(.headline)
                    Text("Explore yoga, gym workouts, Zumba and Tai Chi walking with GATIVX Guru.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func wellnessSnapshotCard(_ title: String, value: String, unit: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 11) {
            Image(systemName: symbol).font(.system(size: 19, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 32, height: 38).background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.62)
                        .layoutPriority(1)
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .frame(minWidth: 0, alignment: .leading)
            Spacer(minLength: 0)
        }
        .padding(10).frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(value) \(unit)")
        .accessibilityIdentifier("gativx-metric-\(title == "Distance" ? "distance" : title == "Active time" ? "active-time" : title == "Calories" ? "calories" : "floors-ascended")")
    }

    private func compactMetric(_ title: String, value: String, unit: String, icon: String, tint: Color) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 19, weight: .semibold)).foregroundStyle(tint)
            Text(value + (unit.isEmpty ? "" : " " + unit))
                .font(.system(size: 15, weight: .bold, design: .rounded)).minimumScaleFactor(0.65).lineLimit(1)
            Text(title).font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 75)
        .padding(.vertical, 8)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.35), lineWidth: 0.7))
    }

    private func dashboardFeature(icon: String, title: String, headline: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 27, weight: .semibold)).foregroundStyle(neon).frame(width: 42)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(headline).font(.subheadline.weight(.semibold))
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 2)
                Image(systemName: "chevron.right.circle.fill").font(.title2).foregroundStyle(neon)
            }
            .padding(15).frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 21))
            .overlay(RoundedRectangle(cornerRadius: 21).stroke(neon.opacity(0.20), lineWidth: 1))
        }
        .buttonStyle(.plain)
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
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2), span: MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.8, 0.002), longitudeDelta: max((maxLon - minLon) * 1.8, 0.002)))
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

    private func reportDistanceValue(_ distanceMeters: Double?) -> String {
        guard let distanceMeters, distanceMeters.isFinite, distanceMeters >= 0 else {
            return "Not recorded"
        }
        return String(format: "%.2f km", distanceMeters / 1_000)
    }

    // Explicit type erasure keeps the Activity screen's nested LazyVGrid generic
    // metadata bounded. The previous deeply nested result-builder type was present
    // in the device crash stack during Swift runtime type demangling.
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

    private var activityScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Activity").font(.largeTitle.weight(.bold))
                Text("Record your movement. Your route and activity are saved locally before any cloud or Apple Health export.")
                    .font(.subheadline).foregroundStyle(.secondary)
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
                                        value: formattedSessionElapsed(at: context.date),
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
                        if routeRecorder.isRecording { Label("Live route recording", systemImage: "record.circle.fill").font(.caption.weight(.semibold)).foregroundStyle(.green) }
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
                                }.buttonStyle(.bordered)
                                Button("Save recovered route now") {
                                    selectedActivity = routeRecorder.recoveredActivity ?? "Walking"
                                    sessionStarted = recoveredStart
                                    activeSessionID = routeRecorder.activitySessionID
                                    sessionSteps = nil
                                    finishActivitySession()
                                }.buttonStyle(.bordered)
                            } else {
                                Button { startActivitySession() } label: {
                                    Label("Start \(selectedActivity == "Walking" ? "Walk" : selectedActivity)", systemImage: "figure.walk")
                                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                                }.buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                            }
                        } else {
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                Label(formattedSessionElapsed(at: context.date), systemImage: "timer")
                                    .font(.title3.weight(.bold).monospacedDigit())
                                    .accessibilityIdentifier("gativx-session-timer")
                            }
                            if isSessionPaused {
                                Button {
                                    resumeActivitySession()
                                } label: {
                                    Label("Resume", systemImage: "play.fill")
                                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                                }
                                .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                                .disabled(isFinishingSession)
                                .accessibilityIdentifier("gativx-session-resume")
                            } else {
                                Button {
                                    pauseActivitySession()
                                } label: {
                                    Label("Pause", systemImage: "pause.fill")
                                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                                }
                                .buttonStyle(.bordered)
                                .disabled(isFinishingSession)
                                .accessibilityIdentifier("gativx-session-pause")
                            }
                            Button(isFinishingSession ? "Saving activity…" : "Finish & save activity", role: .destructive) {
                                finishActivitySession()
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
                brandSignature
            }.padding(16)
        }
        .background(pageBackground.ignoresSafeArea())
        .accessibilityIdentifier("gativx-activity-screen")
        .fileImporter(
            isPresented: $isImportingActivityBackup,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false,
            onCompletion: handleActivityBackupSelection
        )
        .confirmationDialog(
            "Import \(pendingBackupImportName)?",
            isPresented: $showingBackupImportPreview,
            titleVisibility: .visible
        ) {
            Button("Import to this iPhone") {
                commitActivityBackupImport(assignToCurrentAccount: false)
            }
            if cloud.isSignedIn {
                Button("Import & sync to this account") {
                    commitActivityBackupImport(assignToCurrentAccount: true)
                }
            }
            Button("Cancel", role: .cancel) {
                pendingBackupImport = nil
            }
        } message: {
            Text("Found \(pendingBackupImport?.activities.count ?? 0) activity session(s) and \(pendingBackupImport?.dailyStepsByDay.count ?? 0) historical daily total(s). Daily totals are archived separately on this iPhone and are not merged into Apple Health. Existing session IDs and archived dates are preserved. Choose account sync only if this backup belongs to the account currently signed in.")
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

    private var missionsScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Missions").font(.largeTitle.weight(.bold))
                VStack(alignment: .leading, spacing: 10) {
                    Text("TODAY · CONSISTENCY").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    Text("A little progress, every day.").font(.title2.weight(.bold))
                    Text("Build consistency with small, achievable steps.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button("Begin walking mission") { selectedTab = 1 }.buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                VStack(alignment: .leading, spacing: 10) {
                    Text("DAILY STEP MISSION").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    ProgressView(value: stepProgress).tint(neon)
                    Text(displayedDailySteps.map { "\($0.formatted()) of \(max(dailyStepGoal, 1).formatted()) steps" } ?? "Enable Motion & Fitness to begin step tracking.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Current streak · \(motionActiveMinuteStore.stepGoalStreak(goal: dailyStepGoal, endingAt: Date())) days")
                        .font(.headline)
                    Text("Last 7 days · \(motionActiveMinuteStore.weeklyStepTotal(endingAt: Date()).formatted()) steps")
                        .font(.subheadline).foregroundStyle(.secondary)
                    ProgressView(value: min(Double(motionActiveMinuteStore.weeklyStepTotal(endingAt: Date())) / Double(max(dailyStepGoal * 7, 1)), 1))
                        .tint(neon)
                    Text("Weekly target · \((dailyStepGoal * 7).formatted()) steps")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                VStack(alignment: .leading, spacing: 12) {
                    Text("WELLNESS CHECKLIST").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Water intake", systemImage: "drop.fill")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("\((waterIntakeMillilitres ?? 0).formatted()) ml logged")
                                .font(.headline.monospacedDigit())
                        }
                        ProgressView(
                            value: min(
                                Double(waterIntakeMillilitres ?? 0) / Double(max(waterGoalMillilitres, 1)),
                                1
                            )
                        )
                        .tint(.cyan)
                        HStack {
                            Button("−250 ml") { adjustWaterIntake(by: -250) }
                                .buttonStyle(.bordered)
                                .disabled((waterIntakeMillilitres ?? 0) < 250)
                            Spacer()
                            Button("+250 ml") { adjustWaterIntake(by: 250) }
                                .buttonStyle(.borderedProminent)
                                .tint(neon)
                        }
                        Stepper(
                            "Daily target · \(waterGoalMillilitres.formatted()) ml",
                            value: Binding(
                                get: { waterGoalMillilitres },
                                set: { newValue in
                                    guard dailyWaterIntakeStore.saveDailyGoalMillilitres(newValue) else {
                                        waterIntakeStatus = "Target was not saved. Existing target was kept."
                                        return
                                    }
                                    waterGoalMillilitres = newValue
                                }
                            ),
                            in: 500...5_000,
                            step: 250
                        )
                        Text(
                            waterIntakeMillilitres == nil
                                ? "No water logged yet. Add each drink to track today's total."
                                : "\(waterIntakeStatus) \(Int((Double(waterIntakeMillilitres ?? 0) / Double(max(waterGoalMillilitres, 1)) * 100).rounded()))% of your adjustable target."
                        )
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        Text("Starting target only, not a medical prescription. Only drinks you log are counted.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("gativx-water-intake")
                    Toggle("Stretch or mobility", isOn: Binding(
                        get: { stretchCompleted },
                        set: { stretchCompleted = $0; saveDailyWellness("stretch", completed: $0) }
                    ))
                    Toggle("Wind-down / sleep routine", isOn: Binding(
                        get: { sleepRoutineCompleted },
                        set: { sleepRoutineCompleted = $0; saveDailyWellness("sleep", completed: $0) }
                    ))
                    Text("Stretch and wind-down are self-reported check-ins.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                Button("Open GATIVX Guru") { isGuruPresented = true }.buttonStyle(.bordered)
                brandSignature
            }.padding(16)
        }
        .background(pageBackground.ignoresSafeArea())
        .onAppear { loadDailyWellnessChecklist() }
        .onChange(of: cloud.authenticatedUserID) { _, accountID in
            bodyMeasurements = []
            bodyWeightInput = ""
            bodyWaistInput = ""
            bodyNeckInput = ""
            bodyHipInput = ""
            bodyMeasurementDate = Date()
            loadDailyWellnessChecklist()
            if let accountID { refreshMemberProfileFromCloud(for: accountID) }
        }
        .accessibilityIdentifier("gativx-missions-screen")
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
        guard let updated = dailyWaterIntakeStore.adjust(by: amount, on: Date()) else {
            waterIntakeStatus = "Water total was not changed. Check the entry and try again."
            return
        }
        waterIntakeMillilitres = updated
        waterIntakeStatus = "Saved locally for today."
        if cloud.isSignedIn {
            Task {
                let synced = await cloud.syncDailyWaterIntake(date: Date(), millilitres: updated)
                await MainActor.run {
                    guard waterIntakeMillilitres == updated else { return }
                    waterIntakeStatus = synced
                        ? "Saved on this iPhone and synced to your GATIVX account."
                        : "Saved locally. Cloud sync is pending; your local total is preserved."
                }
            }
        }
    }

    private func planRow(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.weight(.heavy)).foregroundStyle(.secondary)
            Text(text).font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 3)
    }

    private func speakGuruGuidance() {
        let message = [
            guruSuggestedNextAction,
            guruDailyPlan.movement,
            guruDailyPlan.recovery
        ].joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }
        guruSpeechSynthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: message)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-IN")
            ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        guruSpeechSynthesizer.speak(utterance)
    }

    private func stopGuruSpeech() {
        guruSpeechSynthesizer.stopSpeaking(at: .immediate)
    }

    private var guruScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 16) {
                    GuruGatiAvatar(state: .idle)
                        .scaleEffect(0.78)
                        .frame(width: 128, height: 128)
                        .accessibilityIdentifier("gativx-guru-avatar")
                    VStack(alignment: .leading, spacing: 8) {
                        Label("GATIVX GURU", systemImage: "leaf.fill")
                            .font(.caption.weight(.black)).foregroundStyle(neon)
                        Text("GURU GATI")
                            .font(.caption2.weight(.heavy)).tracking(1.1).foregroundStyle(.secondary)
                        Text("Reconnect with your why.")
                            .font(.title2.weight(.bold))
                            .accessibilityIdentifier("gativx-guru-heading")
                        Text("Your personal guide to meaningful progress.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text(greeting)
                            .font(.caption.weight(.semibold)).foregroundStyle(neon)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                if canImportLegacyGuruProfile {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Previous Guru answers were saved on this iPhone before an account owner was recorded. To protect privacy, GATIVX has not attached them to this account automatically.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Import previous answers to this account") {
                            importLegacyGuruProfile()
                        }
                        .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                    }
                    .padding(16).background(cardBackground, in: RoundedRectangle(cornerRadius: 18))
                }
                if !guruProfileStatus.isEmpty {
                    Text(guruProfileStatus).font(.caption).foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 12) {
                    GuruGoalEditor(
                        savedGoal: $guruProfile.goal,
                        isFocused: $isGuruFieldFocused,
                        ownerID: isGuestDemoMode ? demoSessionID : (cloud.authenticatedUserID ?? "unverified")
                    )
                    Text("YOUR PURPOSE").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    TextField("Why does this matter to you?", text: $guruProfile.purpose, axis: .vertical)
                        .lineLimit(2...4).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-purpose")
                    Text("THE EMOTION BEHIND IT").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    TextField("How will achieving it make you feel?", text: $guruProfile.emotion, axis: .vertical)
                        .lineLimit(2...3).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-emotion")
                    Text("CURRENT PAIN OR RECOVERY NEED (OPTIONAL)").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    TextField("e.g. ankle pain after a sprain; knee stiffness; lower-back discomfort", text: $guruProfile.currentConcern, axis: .vertical)
                        .lineLimit(2...4).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-current-concern")
                    Text("Share relevant injury or recovery details so suggestions can stay appropriately cautious.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Picker("Food preference", selection: $guruProfile.dietPreference) {
                        Text("Not set").tag("Not set")
                        Text("Vegetarian").tag("Vegetarian")
                        Text("Eggetarian").tag("Eggetarian")
                        Text("Vegan").tag("Vegan")
                        Text("Non-vegetarian").tag("Non-vegetarian")
                    }
                    .accessibilityIdentifier("gativx-guru-diet-preference")
                    Picker("Current fitness level", selection: $guruProfile.fitnessLevel) {
                        Text("Beginner").tag("Beginner")
                        Text("Returning").tag("Returning")
                        Text("Regular").tag("Regular")
                    }
                    .accessibilityIdentifier("gativx-guru-fitness-level")
                    Text("Guru uses these preferences to tailor suggestions. You can change them any time.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Guru will suggest one manageable next action below. You can accept it or write your own version there.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Your answers are saved separately for each GATIVX account on this iPhone.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("IKIGAI · A GUIDED REFLECTION", systemImage: "sparkles")
                            .font(.headline).foregroundStyle(neon)
                            .accessibilityIdentifier("gativx-guru-ikigai-heading")
                        Spacer()
                        Text("\(guruIkigaiStep + 1) / \(guruIkigaiPrompts.count)")
                            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    Text(currentGuruIkigaiPrompt.title.uppercased())
                        .font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    Text(currentGuruIkigaiPrompt.question)
                        .font(.body.weight(.medium))
                    TextField("Write a thought in your own words", text: $guruIkigaiDraft, axis: .vertical)
                        .lineLimit(2...5)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-ikigai-answer")
                    HStack {
                        if guruIkigaiStep > 0 {
                            Button("Previous") { moveGuruIkigai(by: -1) }
                                .accessibilityIdentifier("gativx-guru-ikigai-previous")
                        }
                        Spacer()
                        Button(guruIkigaiStep == guruIkigaiPrompts.count - 1 ? "Save reflection" : "Continue") {
                            if guruIkigaiStep == guruIkigaiPrompts.count - 1 {
                                if !guruIkigaiDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    guruProfile.ikigaiAnswers[currentGuruIkigaiPrompt.key] = guruIkigaiDraft
                                }
                            } else {
                                moveGuruIkigai(by: 1)
                            }
                        }
                        .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                        .accessibilityIdentifier("gativx-guru-ikigai-continue")
                    }
                    Text("Take one question at a time. Your reflections are saved privately with this account on this iPhone.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                .onAppear {
                    resetGuruIkigaiDraft(for: guruProfile)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Label("YOUR GOAL JOURNEY", systemImage: "calendar.badge.clock")
                        .font(.headline).foregroundStyle(neon)
                    Text("Choose a pace you can sustain and build momentum one day at a time.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Picker("Journey duration", selection: $guruProfile.journeyDurationDays) {
                        Text("30 days").tag(30)
                        Text("90 days").tag(90)
                        Text("180 days").tag(180)
                        Text("365 days").tag(365)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("gativx-journey-duration")
                    if let journey = activeGuruJourney {
                        Text(guruProfile.journeyGoal.isEmpty ? guruProfile.goal : guruProfile.journeyGoal)
                            .font(.headline)
                        HStack {
                            Text("DAY \(min(journey.elapsedDays + 1, journey.durationDays)) OF \(journey.durationDays)")
                                .font(.caption.weight(.heavy)).tracking(0.5)
                            Spacer()
                            Text(journey.isComplete ? "COMPLETE" : "\(journey.daysRemaining) DAYS LEFT")
                                .font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        }
                        ProgressView(value: journey.progress).tint(neon)
                            .accessibilityIdentifier("gativx-journey-progress")
                        Text(journey.checkpointMessage)
                            .font(.subheadline).foregroundStyle(.secondary)
                        if journey.isComplete {
                            Button("Start another cycle") {
                                guruProfile.journeyGoal = guruProfile.goal.trimmingCharacters(in: .whitespacesAndNewlines)
                                guruProfile.activeJourneyDurationDays = guruProfile.journeyDurationDays
                                guruProfile.journeyStartedAt = Date().timeIntervalSince1970
                            }
                            .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                        }
                    } else {
                        Text("Start with your current goal: \(guruProfile.goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "add a goal above" : guruProfile.goal)")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Button("Start my \(guruProfile.journeyDurationDays)-day journey") {
                            guruProfile.journeyGoal = guruProfile.goal.trimmingCharacters(in: .whitespacesAndNewlines)
                            guruProfile.activeJourneyDurationDays = guruProfile.journeyDurationDays
                            guruProfile.journeyStartedAt = Date().timeIntervalSince1970
                        }
                        .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                        .disabled(guruProfile.goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("gativx-start-journey")
                    }
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                VStack(alignment: .leading, spacing: 10) {
                    Label("WHEN YOUR GATI SLOWS", systemImage: "heart.text.square.fill")
                        .font(.headline).foregroundStyle(neon)
                    Text(guruPurposeAnchor).font(.body.weight(.medium))
                    Text("ONE PRACTICAL NEXT ACTION").font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    Text(guruSuggestedNextAction).font(.subheadline.weight(.semibold))
                    HStack(spacing: 12) {
                        Button {
                            speakGuruGuidance()
                        } label: {
                            Label("Speak my guidance", systemImage: "speaker.wave.2.fill")
                        }
                        .accessibilityIdentifier("gativx-guru-speak-guidance")
                        Button {
                            stopGuruSpeech()
                        } label: {
                            Label("Stop voice", systemImage: "stop.fill")
                        }
                        .accessibilityIdentifier("gativx-guru-stop-voice")
                    }
                    Text("English spoken guidance uses your iPhone's installed voice. Your full guidance remains available as text.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Button("Use Guru's suggestion") {
                        guruProfile.nextAction = guruSuggestedNextAction
                    }
                    .buttonStyle(.bordered)
                    Text("MY NEXT ACTION").font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    TextField("Write the one action you choose to take", text: $guruProfile.nextAction, axis: .vertical)
                        .lineLimit(2...3)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-next-action")
                    Button {
                        isGuruFieldFocused = false
                        isGuruPresented = false
                        selectedTab = 1
                    } label: {
                        Label("Start a walk", systemImage: "figure.walk")
                            .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .accessibilityIdentifier("gativx-guru-start-walk")
                    .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                VStack(alignment: .leading, spacing: 12) {
                    Label("TODAY'S PERSONAL PLAN", systemImage: "target")
                        .font(.headline).foregroundStyle(neon)
                    Text("Built from your stated goal, food preference, fitness level and saved body measurements. Estimates are starting points, not medical prescriptions.")
                        .font(.caption).foregroundStyle(.secondary)
                    planRow("NUTRITION", text: guruDailyPlan.nutrition)
                    planRow("PROTEIN", text: guruDailyPlan.protein)
                    planRow("HYDRATION", text: guruDailyPlan.hydration)
                    planRow("MOVEMENT", text: guruDailyPlan.movement)
                    planRow("RECOVERY", text: guruDailyPlan.recovery)
                    if let safetyNote = guruDailyPlan.safetyNote {
                        Text(safetyNote).font(.caption.weight(.semibold)).foregroundStyle(.orange)
                            .accessibilityIdentifier("gativx-guru-safety-note")
                    }
                    Link(destination: URL(string: guruDailyPlan.recommendedResource.url)!) {
                        Label("Guru recommends: " + guruDailyPlan.recommendedResource.title,
                              systemImage: "play.rectangle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityIdentifier("gativx-guru-recommended-resource")
                    Text(guruDailyPlan.recommendedResource.instructor + " · " + guruDailyPlan.recommendedResource.detail)
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Stop if you feel pain, dizziness or unwell. If you have a medical condition, injury, or prescribed diet/fluid limit, confirm the plan with your healthcare professional.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                VStack(alignment: .leading, spacing: 12) {
                    Label("GUIDED MOVEMENT · CURATED INSTRUCTORS", systemImage: "figure.mind.and.body")
                        .font(.headline).foregroundStyle(neon)
                    Text("Guru selects a starting point for your goal. These open directly to the instructor or lesson—no YouTube search required.")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(GATIVXGuruGuidance.resources(for: guruProfile.currentConcern)) { resource in
                        Link(destination: URL(string: resource.url)!) {
                            VStack(alignment: .leading, spacing: 3) {
                                Label(resource.title, systemImage: "play.rectangle.fill")
                                    .font(.subheadline.weight(.semibold))
                                Text(resource.instructor + " · " + resource.detail)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityIdentifier(resource.id)
                    }
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                brandSignature
                    .padding(16).background(cardBackground, in: RoundedRectangle(cornerRadius: 18))
            }
            .padding(16)
        }
        .background(pageBackground.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .accessibilityIdentifier("gativx-guru-screen")
        .onDisappear {
            stopGuruSpeech()
        }
    }

    private var communityScreen: some View {
        VStack(spacing: 14) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 34, weight: .semibold)).foregroundStyle(neon)
            Text("Community")
                .font(.title2.weight(.bold))
            Text("Community services are not connected in this iOS build. No posts or member data are shown.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .accessibilityIdentifier("gativx-community-unavailable")
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(pageBackground.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-community-screen")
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
            startingWeightKg: profileStartingWeightKilograms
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
    }

    private func saveMemberProfileLocally(_ snapshot: GATIVXMemberProfileSnapshot) {
        let scope: String
        if let accountID = cloud.authenticatedUserID, !accountID.isEmpty {
            scope = accountID
        } else if cloud.isSignedIn {
            profileLocalSaveStatus = "Profile was not saved because the signed-in account could not be verified."
            return
        } else {
            scope = "guest"
        }

        profileLocalSaveStatus = memberProfileLocalStore.save(snapshot, scope: scope)
            ? "Saved on this iPhone."
            : "Profile could not be verified in local storage. Please try again."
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

    /// Keep the local profile cache isolated by Supabase account. The old
    /// unscoped values are preserved under the guest scope on first migration.
    private func bindMemberProfileStorage(to accountID: String?) {
        let nextScope = accountID ?? "guest"
        guard profileStorageScope != nextScope else { return }
        let previousScope = profileStorageScope == "legacy" ? "guest" : profileStorageScope
        _ = memberProfileLocalStore.save(currentMemberProfileSnapshot, scope: previousScope)
        applyMemberProfileSnapshot(
            memberProfileLocalStore.load(scope: nextScope) ?? .empty
        )
        profileStorageScope = nextScope
    }

    private func refreshMemberProfileFromCloud(for accountID: String) {
        Task {
            guard cloud.isSignedIn, cloud.authenticatedUserID == accountID else { return }
            if let remoteMeasurements = await cloud.fetchBodyMeasurements(),
               cloud.isSignedIn, cloud.authenticatedUserID == accountID {
                bodyMeasurements = remoteMeasurements
            }
            guard let remote = await cloud.fetchMemberProfile(),
                  cloud.isSignedIn, cloud.authenticatedUserID == accountID else { return }
            var snapshot = memberProfileLocalStore.load(scope: accountID) ?? currentMemberProfileSnapshot
            if let name = remote.displayName { snapshot.name = name }
            if let gender = GATIVXMemberProfile.displayGender(from: remote.gender) {
                snapshot.gender = gender
            }
            if let height = remote.heightCm { snapshot.heightCm = height }
            if let weight = remote.currentWeightKg { snapshot.currentWeightKg = weight }
            if let target = remote.targetWeightKg { snapshot.targetWeightKg = target }
            if let starting = remote.startingWeightKg { snapshot.startingWeightKg = starting }
            if let dateOfBirth = remote.dateOfBirth,
               let age = GATIVXMemberProfile.age(from: dateOfBirth) {
                snapshot.dateOfBirth = dateOfBirth
                snapshot.age = age
            }
            applyMemberProfileSnapshot(snapshot)
            _ = memberProfileLocalStore.save(snapshot, scope: accountID)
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
        let snapshot = currentMemberProfileSnapshot
        if let dateOfBirth = snapshot.dateOfBirth,
           !dateOfBirth.isEmpty,
           GATIVXMemberProfile.age(from: dateOfBirth) == nil {
            profileLocalSaveStatus = "Enter a valid date of birth in YYYY-MM-DD format, not in the future."
            return
        }
        saveMemberProfileLocally(snapshot)
        Task {
            let saved = await cloud.saveMemberProfile(
                displayName: snapshot.name,
                dateOfBirth: snapshot.dateOfBirth,
                gender: snapshot.gender,
                heightCm: snapshot.heightCm > 0 ? snapshot.heightCm : nil,
                currentWeightKg: snapshot.currentWeightKg > 0 ? snapshot.currentWeightKg : nil,
                targetWeightKg: snapshot.targetWeightKg > 0 ? snapshot.targetWeightKg : nil,
                startingWeightKg: snapshot.startingWeightKg > 0 ? snapshot.startingWeightKg : nil
            )
            guard cloud.authenticatedUserID == accountID else { return }
            if saved {
                _ = memberProfileLocalStore.save(snapshot, scope: accountID)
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
                TextField("Current weight (kg) — add measurement", text: $profileWeightInput)
                    .keyboardType(.decimalPad)
                    .focused($focusedProfileMeasurement, equals: .weight)
                    .onChange(of: profileWeightInput) { _, text in
                        if let value = Double(text), value.isFinite, value > 0 {
                            profileWeightKilograms = value
                        }
                    }
                    .accessibilityIdentifier("gativx-profile-weight")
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
                Text("Current measurements save automatically on this iPhone. Target weight is separate from current weight.")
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
                TextField("Date of birth (YYYY-MM-DD)", text: $profileDateOfBirth)
                    .keyboardType(.numbersAndPunctuation)
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("gativx-profile-date-of-birth")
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
                Picker("Gender", selection: $profileGender) {
                    Text("Female").tag("Female")
                    Text("Male").tag("Male")
                    Text("Non-binary").tag("Non-binary")
                    Text("Self-described").tag("Self-described")
                    Text("Prefer not to say").tag("Prefer not to say")
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Gender")
                .accessibilityValue(profileGender)
                .accessibilityIdentifier("gativx-profile-gender")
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
                Text(cloud.isSignedIn
                     ? cloud.profileSyncStatus
                     : "Sign in to sync your member profile across devices.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button {
                    saveMemberProfileToCloud()
                } label: {
                    Label("Save & sync member profile", systemImage: "icloud.and.arrow.up")
                }
                .disabled(!cloud.isSignedIn)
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
                Label(health.isActiveForCurrentAccount ? "Connected for this account" : "Not connected for this account", systemImage: "heart.text.square")
                Text(health.statusMessage).font(.caption).foregroundStyle(.secondary)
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
                    .disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (isCreatingAccount ? (password.count < 8 || normalizedMobileNumber == nil) : password.isEmpty))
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
                Text("Goal · Activity · Tracking · Insight · Values · Transform")
                    .font(.caption.weight(.semibold))
                Text("From Goals to Transform")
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
        .onChange(of: currentMemberProfileSnapshot) { _, snapshot in
            // Save every edit to the current account's local cache immediately.
            // Do not depend on the optional cloud-sync button for local durability.
            saveMemberProfileLocally(snapshot)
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
            progressMeterCard(title: "Active Calories", value: displayedActiveCaloriesKcal,
                goal: max(activeEnergyGoalKcal, 1), unit: "kcal", symbol: "flame.fill", tint: .orange,
                explanation: "Estimate from Core Motion distance and your saved body weight; not a direct sensor measurement.")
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
                        Text("GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | XCELLENCE")
                            .font(.system(size: 7, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(Color(red: 1.0, green: 0.76, blue: 0.12))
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
                            Text("GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | XCELLENCE")
                                .font(.system(size: 7.2, weight: .heavy, design: .rounded))
                                .tracking(0.15)
                                .lineLimit(1)
                                .minimumScaleFactor(0.62)
                                .foregroundStyle(Color(red: 1.0, green: 0.61, blue: 0.08))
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
                        SecureField(isCreatingAccount ? "Create password (8+ characters)" : "Password", text: $password)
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
                            (isCreatingAccount ? (password.count < 8 || normalizedMobileNumber == nil) : password.isEmpty)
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
                            Text("Use at least 8 characters. Email verification may be required.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        Text(cloud.status).font(.caption).foregroundStyle(.secondary)
                    }.padding(17).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
                    #if DEBUG
                    Button { localModeEntered = true } label: {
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
                        profileDateOfBirth = ISO8601DateFormatter().string(from: profileDOB)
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
        // @AppStorage refresh after the Save action; relying on it alone can
        // leave a guest stuck on the setup screen even after valid fields save.
        let hasName = !profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasMeasurements = profileHeightCentimetres > 0 && profileWeightKilograms > 0
        return !hasName || !hasMeasurements
    }

    private var canEnterDashboard: Bool {
        #if DEBUG
        return cloud.isSignedIn || localModeEntered
        #else
        return cloud.isSignedIn
        #endif
    }

    var body: some View {
        // Keep the root container stable while switching between welcome and dashboard.
        // Registration/sign-in is the first-run entry point.
        ZStack {
        Group {
        if canEnterDashboard && needsMemberProfileSetup && !didSaveStartingProfile && !localModeEntered {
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
                .tabItem { Label("Missions", systemImage: "target").accessibilityLabel("Missions").accessibilityIdentifier("gativx-tab-missions") }.tag(2)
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
                            Text(displayedActiveCaloriesKcal.map(String.init) ?? "—").font(.title3.bold())
                            Text("Est. kcal").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text("Today's summary uses iPhone Core Motion. Estimated calories require a saved body weight.")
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
                GATIVXModuleDestinationView(module: module)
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
            restoreProfileAfterInterruptedDemoIfNeeded()
            _ = motionActiveMinuteStore.migrateLegacyDataToGuestIfNeeded()
            bindMemberProfileStorage(to: cloud.authenticatedUserID)
            if let accountID = cloud.authenticatedUserID {
                refreshMemberProfileFromCloud(for: accountID)
            }
            loadGuruProfile(for: isGuestDemoMode ? Optional(demoSessionID) : cloud.authenticatedUserID)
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
            bindMemberProfileStorage(to: accountID)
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
            // Load a distinct local Guru profile whenever the signed-in member changes.
            loadGuruProfile(for: accountID)
        }
        .onChange(of: guruProfile) { _, profile in
            saveGuruProfile(profile)
        }
        .onChange(of: cloud.isSignedIn) { _, signedIn in
            resetLiveMotionSnapshotForAccountChange()
            _ = motionActiveMinuteStore.migrateLegacyDataToGuestIfNeeded()
            localModeEntered = signedIn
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
            GATIVXModuleDrawer(selectedTab: $selectedTab, selectedModule: $selectedGATIVXModule, isPresented: $isModuleMenuPresented)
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
        .task {
            guard launchSplashVisible else { return }
            let splashDelay: UInt64 = ProcessInfo.processInfo.environment["GATIVX_UI_TEST_SHOW_SPLASH"] == "1" ? 120_000_000_000 : 1_350_000_000
            try? await Task.sleep(nanoseconds: splashDelay)
            withAnimation(.easeOut(duration: 0.35)) { launchSplashVisible = false }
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
    @AppStorage("gativx.appearance") private var appearanceMode = "system"
    @Environment(\.colorScheme) private var systemColorScheme
    @State private var logoRevealed = false

    private var isNight: Bool {
        switch appearanceMode {
        case "day": return false
        case "night": return true
        default: return systemColorScheme == .dark
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                (isNight ? Color(red: 0.025, green: 0.055, blue: 0.12) : Color(red: 0.985, green: 0.985, blue: 0.975))
                    .ignoresSafeArea()

                Circle()
                    .fill(Color(red: 1.0, green: 0.43, blue: 0.04).opacity(isNight ? 0.22 : 0.12))
                    .frame(width: geometry.size.width * 1.05, height: geometry.size.width * 1.05)
                    .blur(radius: isNight ? 54 : 72)
                    .offset(y: -geometry.size.height * 0.04)

                GATIVXSplashEnergyTrails()
                    .opacity(isNight ? 0.9 : 0.42)
                    .ignoresSafeArea()

                VStack(spacing: 26) {
                    Image("GATIVXLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(
                            width: min(geometry.size.width * 0.88, 420),
                            height: min(geometry.size.width * 0.88, 420)
                        )
                        .accessibilityLabel("Approved GATIVX master logo")
                        .accessibilityIdentifier("gativx-splash-approved-logo")
                        .scaleEffect(logoRevealed ? 1 : 0.72)
                        .opacity(logoRevealed ? 1 : 0.25)
                        .shadow(color: Color(red: 1.0, green: 0.42, blue: 0.04).opacity(isNight ? 0.28 : 0.12), radius: 22, x: 0, y: 10)

                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(Color(red: 1.0, green: 0.43, blue: 0.04))
                            .scaleEffect(1.12)
                        Text("Loading GATIVX…")
                            .accessibilityIdentifier("gativx-splash-loading-status")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .tracking(0.4)
                            .foregroundStyle(isNight ? Color.white.opacity(0.94) : Color(red: 0.10, green: 0.14, blue: 0.20))
                    }
                    .padding(.top, 8)

                    Text("GOAL  |  ACTION  |  TRACK  |  IMPROVE  |  VITALITY  |  eXCEL")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.35)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(isNight ? Color.white.opacity(0.72) : Color(red: 0.18, green: 0.23, blue: 0.30))
                        .padding(.horizontal, 18)
                        .accessibilityIdentifier("gativx-splash-acronym")

                    Text("A Product of Param IT Solutions, Belgaum™")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(isNight ? Color.white.opacity(0.78) : Color(red: 0.22, green: 0.27, blue: 0.34))
                        .padding(.horizontal, 18)
                        .accessibilityIdentifier("gativx-splash-attribution")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .onAppear {
                withAnimation(.spring(response: 1.15, dampingFraction: 0.78)) {
                    logoRevealed = true
                }
            }
        }
        .accessibilityElement(children: .contain)
        .preferredColorScheme(isNight ? .dark : .light)
    }
}

private struct GATIVXModuleItem: Identifiable {
    let id: Int
    let title: String
    let symbol: String
    let module: GATIVXModule?
}

private struct GATIVXModuleDrawer: View {
    @Binding var selectedTab: Int
    @Binding var selectedModule: GATIVXModule?
    @Binding var isPresented: Bool

    private let items = [
        GATIVXModuleItem(id: 0, title: "Dashboard", symbol: "house.fill", module: nil),
        GATIVXModuleItem(id: 1, title: "My Activity", symbol: "figure.walk", module: nil),
        GATIVXModuleItem(id: 2, title: "My Journey", symbol: "point.topleft.down.to.point.bottomright.curvepath", module: .journey),
        GATIVXModuleItem(id: 3, title: "My Goals & Missions", symbol: "target", module: nil),
        GATIVXModuleItem(id: 4, title: "Activity & Workout", symbol: "figure.run", module: .workout),
        GATIVXModuleItem(id: 5, title: "Health & Vitals", symbol: "heart.text.square", module: .health),
        GATIVXModuleItem(id: 6, title: "Nutrition & Diet", symbol: "carrot", module: .nutrition),
        GATIVXModuleItem(id: 7, title: "Sleep", symbol: "moon.zzz", module: .sleep),
        GATIVXModuleItem(id: 8, title: "Hydration", symbol: "drop", module: .hydration),
        GATIVXModuleItem(id: 9, title: "Media & Motivation", symbol: "play.rectangle", module: .media),
        GATIVXModuleItem(id: 10, title: "Guru Mode", symbol: "sparkles", module: nil),
        GATIVXModuleItem(id: 11, title: "Reports & Insights", symbol: "chart.xyaxis.line", module: .reports),
        GATIVXModuleItem(id: 12, title: "Community", symbol: "person.2.fill", module: nil),
        GATIVXModuleItem(id: 13, title: "Challenges & Events", symbol: "trophy", module: .challenges),
        GATIVXModuleItem(id: 14, title: "Settings", symbol: "gearshape", module: .settings),
        GATIVXModuleItem(id: 15, title: "About", symbol: "info.circle", module: .about)
    ]

    private let orange = Color(red: 0.953, green: 0.420, blue: 0.086)
    private let navy = Color(red: 0.04, green: 0.10, blue: 0.23)

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Color.black.opacity(0.48)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close() }

                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 12) {
                        Image("GATIVXLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("GATIVX").font(.title3.weight(.black))
                            Text("Move with Purpose")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.72))
                        }
                        Spacer(minLength: 4)
                        Button(action: close) {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(.white.opacity(0.12), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close GATIVX menu")
                        .accessibilityIdentifier("gativx-menu-close")
                    }

                    Rectangle().fill(.white.opacity(0.16)).frame(height: 1)

                    Text("YOUR MODULES")
                        .font(.caption.weight(.heavy))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.62))

                    ScrollView { VStack(alignment: .leading, spacing: 8) {
                    ForEach(items) { item in
                        Button {
                            withAnimation(.easeInOut(duration: 0.22)) {
                                if let module = item.module {
                                    selectedModule = module
                                } else if item.id == 10 {
                                    selectedTab = 0
                                    NotificationCenter.default.post(name: .gativxOpenGuru, object: nil)
                                } else {
                                    selectedTab = item.id == 3 ? 2 : item.id == 12 ? 3 : item.id == 14 ? 4 : item.id
                                }
                                isPresented = false
                            }
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: item.symbol)
                                    .font(.system(size: 17, weight: .semibold))
                                    .frame(width: 24)
                                Text(item.title).font(.body.weight(.semibold))
                                Spacer()
                                if selectedTab == item.id {
                                    Circle().fill(orange).frame(width: 7, height: 7)
                                }
                            }
                            .foregroundStyle(selectedTab == item.id ? .white : .white.opacity(0.78))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 13)
                            .background(
                                selectedTab == item.id ? orange.opacity(0.24) : .white.opacity(0.055),
                                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(selectedTab == item.id ? orange.opacity(0.7) : .white.opacity(0.08), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(item.id == 1 ? "gativx-menu-activity" : "gativx-menu-\(item.title.lowercased().replacingOccurrences(of: " & ", with: "-").replacingOccurrences(of: " ", with: "-"))")
                    }
                    }

                    Spacer(minLength: 12)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | XCELLENCE")
                            .font(.system(size: 8, weight: .heavy, design: .rounded))
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                            .foregroundStyle(.white.opacity(0.9))
                        Text("Param IT Solutions™, Belgaum")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                    .padding(.top, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.16)).frame(height: 1) }
                }
                }
                .padding(.horizontal, 20)
                .padding(.top, 30)
                .padding(.bottom, 26)
                .frame(width: min(geometry.size.width * 0.82, 320))
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .background(navy)
                .overlay(alignment: .trailing) { Rectangle().fill(orange).frame(width: 2) }
                .shadow(color: .black.opacity(0.3), radius: 22, x: 8)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("gativx-module-drawer")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }

    private func close() {
        withAnimation(.easeInOut(duration: 0.22)) { isPresented = false }
    }
}
