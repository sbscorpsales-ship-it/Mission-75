import Foundation
import CryptoKit
import CoreLocation
import Security
import Combine

enum GATIVXPasswordPolicy {
    static func validationError(_ password: String) -> String? {
        if password.count < 12 { return "Use at least 12 characters." }
        let scalars = password.unicodeScalars
        if !scalars.contains(where: { CharacterSet.uppercaseLetters.contains($0) }) {
            return "Add at least one uppercase letter."
        }
        if !scalars.contains(where: { CharacterSet.lowercaseLetters.contains($0) }) {
            return "Add at least one lowercase letter."
        }
        if !scalars.contains(where: { CharacterSet.decimalDigits.contains($0) }) {
            return "Add at least one number."
        }
        let symbols = CharacterSet.symbols.union(.punctuationCharacters)
        if !scalars.contains(where: { symbols.contains($0) }) {
            return "Add at least one symbol."
        }
        return nil
    }
}

enum PendingHealthSyncKind: String, Codable {
    case healthSteps
    case activeEnergy
    case motionSteps
    case waterIntake
}

struct PendingHealthSync: Codable, Identifiable {
    let ownerID: String
    let revisionID: UUID
    let kind: PendingHealthSyncKind
    let localDay: String
    var steps: Int?
    var activeEnergyKcal: Int?
    var distanceMeters: Double?
    var waterIntakeMillilitres: Int? = nil
    let queuedAt: Date
    var id: String {
        if kind == .waterIntake {
            return ownerID + ":" + kind.rawValue + ":" + localDay + ":" + revisionID.uuidString
        }
        return ownerID + ":" + kind.rawValue + ":" + localDay
    }
}


struct PendingActivitySession: Codable, Identifiable, Equatable {
    let ownerID: String
    let revisionID: UUID
    let record: ActivitySessionRecord
    let queuedAt: Date
    var id: String { ownerID + ":" + record.id.uuidString }
}

/// Pure revision-aware reconciliation for completed activity uploads.
/// A crash-recovered session can improve an already-pending payload without
/// allowing an older in-flight acknowledgement to remove the newer revision.
enum ActivitySessionOutboxQueue {
    static func upserting(
        _ record: ActivitySessionRecord,
        ownerID: String,
        into items: [PendingActivitySession],
        revisionID: UUID = UUID(),
        queuedAt: Date = Date()
    ) -> [PendingActivitySession] {
        var updated = items
        if let index = updated.firstIndex(where: { $0.ownerID == ownerID && $0.record.id == record.id }) {
            let existing = updated[index]
            let merged = existing.record.mergingRecovery(record)
            guard merged != existing.record else { return items }
            updated[index] = PendingActivitySession(
                ownerID: existing.ownerID,
                revisionID: revisionID,
                record: merged,
                queuedAt: existing.queuedAt
            )
        } else {
            updated.append(PendingActivitySession(
                ownerID: ownerID,
                revisionID: revisionID,
                record: record,
                queuedAt: queuedAt
            ))
        }
        return updated
    }

    static func acknowledging(
        _ item: PendingActivitySession,
        from items: [PendingActivitySession]
    ) -> [PendingActivitySession] {
        items.filter { !($0.id == item.id && $0.revisionID == item.revisionID) }
    }
}

@MainActor
final class SupabaseRESTClient: ObservableObject {
    @Published private(set) var isSignedIn = false
    @Published private(set) var isRecoveringPassword = false
    @Published private(set) var status = "Sign in with your existing GATIVX web-app account."
    @Published private(set) var pendingHealthSyncCount = 0
    @Published private(set) var isHealthOutboxReadable = true
    @Published private(set) var pendingActivitySyncCount = 0
    @Published private(set) var isActivityOutboxReadable = true
    @Published private(set) var profileSyncStatus = "Sign in to sync your member profile across devices."
    @Published private(set) var bodyMeasurementsSyncStatus = "Sign in to sync body measurements across GATIVX."
    @Published private(set) var activeEnergySyncStatus = "Waiting for measured Apple Health active-energy data."
    @Published private(set) var extendedHealthSyncStatus = "Waiting for supported Apple Health measurements."

    private let baseURL = URL(string: "https://crarbbsvcczwmtvxyrxo.supabase.co")!
    private let recoveryRedirectURL = URL(string: "gativx://auth/callback")!
    private let recoveryVerifierStore = "com.paramitsolutions.gativx.recovery-pkce-verifier"
    // Supabase publishable key is a client-side key. Never place a service-role key in the app.
    private let publishableKey = "sb_publishable_XAGRFtrWrFqJ-SfXh2WbRQ_jCcPnr-6"
    private let sessionStore = "com.paramitsolutions.gativx.session"
    private let healthOutbox = HealthSyncOutboxStore()
    private let activityOutboxKey = "com.paramitsolutions.gativx.activity-sync-outbox.v1"
    private var accessToken: String?
    private var refreshToken: String?
    private var isRetryingHealthOutbox = false
    private var isRetryingActivityOutbox = false
    // Supabase refresh tokens are single-use; concurrent callers must share one refresh.
    // A refresh result must never overwrite a newer member session.
    private var refreshTask: Task<AuthSession, Error>?
    private var refreshTaskOwnerID: String?
    private var sessionGeneration = UUID()

    init() {
        if let saved = readSession() {
            accessToken = saved.accessToken
            refreshToken = saved.refreshToken
            isSignedIn = accessToken != nil
        }
        if let items = loadHealthOutbox() {
            pendingHealthSyncCount = items.filter { $0.ownerID == authenticatedUserID }.count
        }
        if let items = loadActivityOutbox() {
            pendingActivitySyncCount = items.filter { $0.ownerID == authenticatedUserID }.count
        }
    }


    var authenticatedUserID: String? { currentUserClaims?["sub"] as? String }
    var authenticatedUserEmail: String? { currentUserClaims?["email"] as? String }

    static func isCurrentSyncSession(
        expectedOwnerID: String,
        currentOwnerID: String?,
        expectedGeneration: UUID,
        currentGeneration: UUID
    ) -> Bool {
        expectedOwnerID == currentOwnerID && expectedGeneration == currentGeneration
    }

    private func isCurrentSyncSession(_ generation: UUID, ownerID: String) -> Bool {
        isSignedIn && Self.isCurrentSyncSession(
            expectedOwnerID: ownerID,
            currentOwnerID: authenticatedUserID,
            expectedGeneration: generation,
            currentGeneration: sessionGeneration
        )
    }

    /// Supabase's signed access token carries the authenticated member's subject
    /// and email. Decode only the payload for display/ownership; never trust it
    /// as a substitute for server-side authorization.
    private var currentUserClaims: [String: Any]? {
        guard let accessToken else { return nil }
        let parts = accessToken.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 { payload.append("=") }
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json
    }

    private func localDayString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func loadHealthOutbox() -> [PendingHealthSync]? {
        do {
            let items = try healthOutbox.load()
            isHealthOutboxReadable = true
            return items
        } catch {
            // Never interpret unreadable queued sensor records as an empty queue or
            // present the pending count as zero: the real count is unknown.
            isHealthOutboxReadable = false
            status = "Sensor sync paused: the on-device retry queue could not be read. Pending count is unknown; original data was left untouched. Contact support before clearing app data."
            return nil
        }
    }

    private func saveHealthOutbox(_ items: [PendingHealthSync]) -> Bool {
        do {
            try healthOutbox.save(items)
            isHealthOutboxReadable = true
            pendingHealthSyncCount = items.filter { $0.ownerID == authenticatedUserID }.count
            return true
        } catch {
            isHealthOutboxReadable = false
            status = "Sensor sync queue could not be saved and verified: " + error.localizedDescription
            return false
        }
    }

    private func enqueueHealthSync(_ item: PendingHealthSync) -> Bool {
        do {
            let items = try healthOutbox.enqueue(item)
            isHealthOutboxReadable = true
            pendingHealthSyncCount = items.filter { $0.ownerID == authenticatedUserID }.count
            return true
        } catch {
            isHealthOutboxReadable = false
            status = "Sensor sync queue could not be safely updated: " + error.localizedDescription
            return false
        }
    }

    private func acknowledgeHealthSync(_ item: PendingHealthSync) -> Bool {
        // An older in-flight request must not remove a newer reading for the
        // same member/day that was queued while the request was awaiting I/O.
        do {
            let remaining = try healthOutbox.acknowledge(item)
            isHealthOutboxReadable = true
            pendingHealthSyncCount = remaining.filter { $0.ownerID == authenticatedUserID }.count
            return true
        } catch {
            isHealthOutboxReadable = false
            status = "Sensor sync acknowledgement could not be verified. Original queue data was preserved."
            return false
        }
    }

    private func loadActivityOutbox() -> [PendingActivitySession]? {
        guard let data = UserDefaults.standard.data(forKey: activityOutboxKey) else {
            isActivityOutboxReadable = true
            return []
        }
        do {
            let items = try JSONDecoder().decode([PendingActivitySession].self, from: data)
            isActivityOutboxReadable = true
            return items
        } catch {
            isActivityOutboxReadable = false
            status = "Activity cloud sync paused: the on-device retry queue could not be read. Original data was preserved; pending count is unknown."
            return nil
        }
    }

    private func saveActivityOutbox(_ items: [PendingActivitySession]) -> Bool {
        do {
            let data = try JSONEncoder().encode(items)
            UserDefaults.standard.set(data, forKey: activityOutboxKey)
            guard let saved = UserDefaults.standard.data(forKey: activityOutboxKey),
                  let verified = try? JSONDecoder().decode([PendingActivitySession].self, from: saved),
                  verified == items else {
                status = "Activity sync queue could not be verified after saving. The activity remains saved locally."
                return false
            }
            pendingActivitySyncCount = items.filter { $0.ownerID == authenticatedUserID }.count
            return true
        } catch {
            status = "Activity sync queue could not be encoded: " + error.localizedDescription
            return false
        }
    }

    /// Persist a completed local activity before attempting any cloud request.
    func enqueueActivitySession(_ record: ActivitySessionRecord) {
        guard let ownerID = authenticatedUserID else {
            status = "Activity saved on this iPhone. Sign in to queue its cloud upload."
            return
        }
        guard record.ownerID == ownerID else {
            status = "Activity remains local because its recording account cannot be verified for this signed-in member."
            return
        }
        guard let items = loadActivityOutbox() else { return }
        let updated = ActivitySessionOutboxQueue.upserting(record, ownerID: ownerID, into: items)
        guard updated != items else { return }
        guard saveActivityOutbox(updated) else { return }
        status = "Activity saved locally and safely queued for cloud sync."
    }

    /// Retry each activity's step and route writes independently. Remove the
    /// queue item only after every deliverable present in the local record is acknowledged.
    func retryPendingActivitySessions() async {
        guard !isRetryingActivityOutbox, isSignedIn, let ownerID = authenticatedUserID else { return }
        let generation = sessionGeneration
        guard let pending = loadActivityOutbox() else { return }
        isRetryingActivityOutbox = true
        defer { isRetryingActivityOutbox = false }
        for item in pending where item.ownerID == ownerID {
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return }
            let record = item.record
            guard record.ownerID == ownerID else { continue }
            guard record.steps != nil || !(record.routePoints?.isEmpty ?? true) else {
                status = "Activity cloud sync paused: a queued session has no verified step count or GPS route. The original record was retained."
                continue
            }
            var allAcknowledged = true
            if let steps = record.steps {
                allAcknowledged = await syncActivitySession(
                    id: record.id, activity: record.activity, startedAt: record.startedAt,
                    finishedAt: record.finishedAt, steps: steps,
                    expectedOwnerID: ownerID, expectedSessionGeneration: generation
                ) && allAcknowledged
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return }
            }
            if let points = record.routePoints, !points.isEmpty {
                allAcknowledged = await syncActivitySessionRoute(
                    id: record.id, startedAt: record.startedAt, finishedAt: record.finishedAt,
                    steps: record.steps, points: points,
                    expectedOwnerID: ownerID, expectedSessionGeneration: generation
                ) && allAcknowledged
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return }
            }
            guard allAcknowledged else { continue }
            guard isCurrentSyncSession(generation, ownerID: ownerID),
                  let current = loadActivityOutbox() else { return }
            _ = saveActivityOutbox(ActivitySessionOutboxQueue.acknowledging(item, from: current))
        }
    }

#if DEBUG
    func simulateInvalidCredentialsForUITest() {
        status = "Sign-in failed: Email or password is incorrect. Check your details or use Forgot password."
    }
#endif

    func signIn(email: String, password: String) async {
        status = "Signing in to your existing GATIVX account… Your on-device records remain available."
        do {
            var request = URLRequest(url: baseURL.appendingPathComponent("auth/v1/token").appending(queryItems: [URLQueryItem(name: "grant_type", value: "password")]))
            request.timeoutInterval = 20
            request.httpMethod = "POST"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["email": email, "password": password])
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw Self.serverError(data)
            }
            let session = try JSONDecoder().decode(AuthSession.self, from: data)
            sessionGeneration = UUID()
            refreshTask = nil
            refreshTaskOwnerID = nil
            accessToken = session.accessToken
            refreshToken = session.refreshToken
            saveSession(session)
            isSignedIn = true
            pendingHealthSyncCount = (loadHealthOutbox() ?? []).filter { $0.ownerID == authenticatedUserID }.count
            status = "Signed in. Your existing account is connected. Device records remain saved locally while cloud backup runs."
            Task {
                await self.retryPendingHealthSyncs()
                await self.retryPendingActivitySessions()
            }
        } catch {
            let message = error.localizedDescription
            if message.contains("invalid_credentials") {
                status = "Sign-in failed: Email or password is incorrect. Check your details or use Forgot password."
            } else {
                status = "Sign-in failed: \(message)"
            }
        }
    }

    /// Create a new GATIVX account through Supabase Auth. If email confirmation
    /// is enabled, Supabase returns a user without a session; the member must
    /// verify the email and then sign in normally.
    func signUp(email: String, password: String, mobileNumber: String) async {
        if let validationError = GATIVXPasswordPolicy.validationError(password) {
            status = "Account creation failed: " + validationError
            return
        }
        do {
            var request = URLRequest(url: baseURL.appendingPathComponent("auth/v1/signup"))
            request.httpMethod = "POST"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: [
                "email": email,
                "password": password,
                "data": ["mobile_number": mobileNumber]
            ])
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw Self.serverError(data)
            }
            if let session = try? JSONDecoder().decode(AuthSession.self, from: data) {
                sessionGeneration = UUID()
                refreshTask = nil
                refreshTaskOwnerID = nil
                accessToken = session.accessToken
                refreshToken = session.refreshToken
                saveSession(session)
                isSignedIn = true
                if let items = loadHealthOutbox() {
                    pendingHealthSyncCount = items.filter { $0.ownerID == authenticatedUserID }.count
                }
                status = "Account created and signed in."
                await retryPendingHealthSyncs()
                await retryPendingActivitySessions()
            } else {
                status = "Account request accepted. Check your email to verify the account, then sign in."
            }
        } catch {
            status = "Account creation failed: \(error.localizedDescription)"
        }
    }

    /// Request a recovery email that returns to this app through its registered URL scheme.
    func sendPasswordReset(email: String) async {
        status = "Requesting a secure password-reset email for your existing account…"
        do {
            let verifier = try Self.makeRecoveryCodeVerifier()
            let challenge = Self.recoveryCodeChallenge(verifier)
            guard saveRecoveryVerifier(verifier) else {
                throw ClientError.server("Could not securely store the recovery verifier. Please try again.")
            }
            var endpoint = URLComponents(url: baseURL.appendingPathComponent("auth/v1/recover"), resolvingAgainstBaseURL: false)
            endpoint?.queryItems = [
                URLQueryItem(name: "redirect_to", value: recoveryRedirectURL.absoluteString),
                URLQueryItem(name: "code_challenge", value: challenge),
                URLQueryItem(name: "code_challenge_method", value: "s256")
            ]
            guard let recoveryEndpoint = endpoint?.url else { throw ClientError.invalidResponse }
            var request = URLRequest(url: recoveryEndpoint)
            request.timeoutInterval = 20
            request.httpMethod = "POST"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["email": email])
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw Self.serverError(data)
            }
            status = "Password-reset email requested. Open its link on this iPhone to choose a new password. Your saved device records are unchanged."
        } catch {
            clearRecoveryVerifier()
            status = "Password recovery could not be requested: \(error.localizedDescription)"
        }
    }

    /// Accept a Supabase recovery callback. Supabase's implicit flow returns
    /// access_token and refresh_token in the URL fragment; token_hash callbacks
    /// are also supported through the GoTrue verify endpoint.
    func handleRecoveryURL(_ url: URL) async {
        guard url.scheme == "gativx", url.host == "auth", url.path == "/callback" else { return }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            status = "The password-reset link is invalid. Request a new email and try again."
            return
        }
        var values: [String: String] = [:]
        for item in components.queryItems ?? [] { values[item.name] = item.value }
        if let fragment = components.fragment,
           let fragmentComponents = URLComponents(string: "?" + fragment) {
            for item in fragmentComponents.queryItems ?? [] { values[item.name] = item.value }
        }
        if let linkError = values["error_description"] ?? values["error"] {
            clearRecoveryVerifier()
            status = "Password recovery link error: " + linkError
            return
        }
        let hasPKCEVerifier = readRecoveryVerifier() != nil
        guard values["type"] == "recovery" || (values["code"] != nil && hasPKCEVerifier) else {
            status = "This link is not a valid password-recovery link. Request a new reset email."
            return
        }

        if let access = values["access_token"], let refresh = values["refresh_token"] {
            let session = AuthSession(accessToken: access, refreshToken: refresh)
            clearRecoveryVerifier()
            sessionGeneration = UUID()
            refreshTask = nil
            refreshTaskOwnerID = nil
            accessToken = session.accessToken
            refreshToken = session.refreshToken
            saveSession(session)
            isRecoveringPassword = true
            isSignedIn = true
            status = "Recovery link verified. Enter a new password below."
            return
        }

        if let tokenHash = values["token_hash"] {
            do {
                var request = URLRequest(url: baseURL.appendingPathComponent("auth/v1/verify"))
                request.timeoutInterval = 20
                request.httpMethod = "POST"
                request.setValue(publishableKey, forHTTPHeaderField: "apikey")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: [
                    "token_hash": tokenHash,
                    "type": "recovery"
                ])
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw Self.serverError(data)
                }
                let session = try JSONDecoder().decode(AuthSession.self, from: data)
                clearRecoveryVerifier()
                sessionGeneration = UUID()
                refreshTask = nil
                refreshTaskOwnerID = nil
                accessToken = session.accessToken
                refreshToken = session.refreshToken
                saveSession(session)
                isRecoveringPassword = true
                isSignedIn = true
                status = "Recovery link verified. Enter a new password below."
            } catch {
                status = "Could not verify the password-reset link: \(error.localizedDescription). Request a new reset email if the link has expired."
            }
            return
        }

        if let code = values["code"], let verifier = readRecoveryVerifier() {
            do {
                let endpoint = baseURL.appendingPathComponent("auth/v1/token")
                    .appending(queryItems: [URLQueryItem(name: "grant_type", value: "pkce")])
                var request = URLRequest(url: endpoint)
                request.timeoutInterval = 20
                request.httpMethod = "POST"
                request.setValue(publishableKey, forHTTPHeaderField: "apikey")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: [
                    "auth_code": code,
                    "code_verifier": verifier
                ])
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw Self.serverError(data)
                }
                let session = try JSONDecoder().decode(AuthSession.self, from: data)
                clearRecoveryVerifier()
                sessionGeneration = UUID()
                refreshTask = nil
                refreshTaskOwnerID = nil
                accessToken = session.accessToken
                refreshToken = session.refreshToken
                saveSession(session)
                isRecoveringPassword = true
                isSignedIn = true
                status = "Recovery link verified. Enter a new password below."
            } catch {
                clearRecoveryVerifier()
                status = "Could not exchange the password-reset link: \(error.localizedDescription). Request a new recovery email if the link has expired."
            }
            return
        }

        status = "The password-reset link is incomplete or expired."
    }

    /// Update the password using the short-lived recovery session, then clear
    /// that session and return the member to the normal sign-in screen.
    func updateRecoveredPassword(_ password: String) async {
        guard isRecoveringPassword, let token = accessToken else {
            status = "Open a valid password-reset email before choosing a new password."
            return
        }
        if let validationError = GATIVXPasswordPolicy.validationError(password) {
            status = "Password not accepted: " + validationError
            return
        }
        do {
            var request = URLRequest(url: baseURL.appendingPathComponent("auth/v1/user"))
            request.timeoutInterval = 20
            request.httpMethod = "PUT"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["password": password])
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw Self.serverError(data)
            }
            clearSession()
            clearRecoveryVerifier()
            isRecoveringPassword = false
            status = "Password updated successfully. Sign in with your new password."
        } catch {
            status = "Password update failed: \(error.localizedDescription)"
        }
    }

    /// Fetch the authenticated member's shared profile. The server's RLS policy
    /// still determines ownership; the decoded JWT subject is only a request filter.
    func fetchMemberProfile(retryAfterRefresh: Bool = true) async -> GATIVXMemberProfile? {
        guard let ownerID = authenticatedUserID else {
            profileSyncStatus = "Sign in to load your shared member profile."
            return nil
        }
        let generation = sessionGeneration
        do {
            guard let token = accessToken else { throw ClientError.notSignedIn }
            var components = URLComponents(url: baseURL.appendingPathComponent("rest/v1/profiles"), resolvingAgainstBaseURL: false)!
            components.queryItems = [
                URLQueryItem(name: "id", value: "eq.\(ownerID)"),
                URLQueryItem(name: "select", value: "id,display_name,date_of_birth,gender,height_cm,current_weight_kg,target_weight_kg,starting_weight_kg,profile_version,primary_wellness_goal")
            ]
            guard let url = components.url else { throw ClientError.invalidResponse }
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.httpMethod = "GET"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
            if http.statusCode == 401 && retryAfterRefresh {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return nil }
                try await refreshSession()
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return nil }
                return await fetchMemberProfile(retryAfterRefresh: false)
            }
            guard (200..<300).contains(http.statusCode) else { throw Self.serverError(data) }
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return nil }
            let profiles = try JSONDecoder().decode([GATIVXMemberProfile].self, from: data)
            guard let profile = profiles.first else {
                profileSyncStatus = "No cloud profile exists yet. Your account remains signed in; save your profile to create it."
                return nil
            }
            profileSyncStatus = "Shared member profile loaded from your GATIVX account."
            return profile
        } catch {
            if isCurrentSyncSession(generation, ownerID: ownerID) {
                profileSyncStatus = "Profile download pending: " + error.localizedDescription
            }
            return nil
        }
    }

    func fetchBodyMeasurements(retryAfterRefresh: Bool = true) async -> [GATIVXBodyMeasurement]? {
        guard let ownerID = authenticatedUserID else {
            bodyMeasurementsSyncStatus = "Sign in to load shared body measurements."
            return nil
        }
        let generation = sessionGeneration
        do {
            guard let token = accessToken else { throw ClientError.notSignedIn }
            var components = URLComponents(url: baseURL.appendingPathComponent("rest/v1/body_measurements"), resolvingAgainstBaseURL: false)!
            components.queryItems = [
                URLQueryItem(name: "user_id", value: "eq.\(ownerID)"),
                URLQueryItem(name: "select", value: "id,measured_on,weight_kg,waist_cm,neck_cm,hip_cm"),
                URLQueryItem(name: "order", value: "measured_on.desc"),
                URLQueryItem(name: "limit", value: "365")
            ]
            guard let url = components.url else { throw ClientError.invalidResponse }
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.httpMethod = "GET"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
            if http.statusCode == 401 && retryAfterRefresh {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return nil }
                try await refreshSession()
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return nil }
                return await fetchBodyMeasurements(retryAfterRefresh: false)
            }
            guard (200..<300).contains(http.statusCode) else { throw Self.serverError(data) }
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return nil }
            let records = try JSONDecoder().decode([GATIVXBodyMeasurement].self, from: data)
            bodyMeasurementsSyncStatus = records.isEmpty ? "No shared body measurements are recorded yet." : "Body measurement history loaded from your GATIVX account."
            return records
        } catch {
            if isCurrentSyncSession(generation, ownerID: ownerID) {
                bodyMeasurementsSyncStatus = "Body measurement history unavailable: " + error.localizedDescription
            }
            return nil
        }
    }

    @discardableResult
    func saveBodyMeasurement(
        measuredOn: String, weightKg: Double?, waistCm: Double?, neckCm: Double?, hipCm: Double?,
        retryAfterRefresh: Bool = true
    ) async -> Bool {
        guard let ownerID = authenticatedUserID else {
            bodyMeasurementsSyncStatus = "Sign in before saving body measurements."
            return false
        }
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        dateFormatter.dateFormat = "yyyy-MM-dd"
        dateFormatter.isLenient = false
        guard let day = dateFormatter.date(from: measuredOn), dateFormatter.string(from: day) == measuredOn,
              measuredOn <= dateFormatter.string(from: Date()) else {
            bodyMeasurementsSyncStatus = "Choose a valid measurement date that is today or earlier."
            return false
        }
        func valid(_ value: Double?, _ range: ClosedRange<Double>) -> Bool {
            guard let value else { return true }
            return value.isFinite && range.contains(value)
        }
        guard [weightKg, waistCm, neckCm, hipCm].contains(where: { $0 != nil }),
              valid(weightKg, 25...400), valid(waistCm, 30...250),
              valid(neckCm, 20...100), valid(hipCm, 40...250) else {
            bodyMeasurementsSyncStatus = "Enter at least one valid measurement; check the accepted ranges."
            return false
        }
        let generation = sessionGeneration
        do {
            guard let token = accessToken else { throw ClientError.notSignedIn }
            var payload: [String: Any] = ["user_id": ownerID, "measured_on": measuredOn, "source": "manual"]
            if let weightKg { payload["weight_kg"] = weightKg }
            if let waistCm { payload["waist_cm"] = waistCm }
            if let neckCm { payload["neck_cm"] = neckCm }
            if let hipCm { payload["hip_cm"] = hipCm }
            var request = URLRequest(url: baseURL.appendingPathComponent("rest/v1/body_measurements"))
            request.timeoutInterval = 20
            request.httpMethod = "POST"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
            if http.statusCode == 401 && retryAfterRefresh {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                try await refreshSession()
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                return await saveBodyMeasurement(measuredOn: measuredOn, weightKg: weightKg, waistCm: waistCm, neckCm: neckCm, hipCm: hipCm, retryAfterRefresh: false)
            }
            guard (200..<300).contains(http.statusCode) else { throw Self.serverError(data) }
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
            bodyMeasurementsSyncStatus = "Measurement saved to your GATIVX account."
            return true
        } catch {
            if isCurrentSyncSession(generation, ownerID: ownerID) {
                let detail = error.localizedDescription
                bodyMeasurementsSyncStatus = detail.localizedCaseInsensitiveContains("duplicate") || detail.localizedCaseInsensitiveContains("unique")
                    ? "A measurement already exists for that date. Use a different date."
                    : "Measurement sync failed; your entered values remain available to retry. " + detail
            }
            return false
        }
    }

    /// Save only against the profile version the user actually edited.
    /// The database trigger increments profile_version and writes the append-only audit row.
    @discardableResult
    func saveMemberProfile(
        displayName: String,
        dateOfBirth: String?,
        gender: String,
        heightCm: Double?,
        currentWeightKg: Double?,
        targetWeightKg: Double?,
        startingWeightKg: Double?,
        primaryWellnessGoal: String,
        expectedProfileVersion: Int,
        retryAfterRefresh: Bool = true
    ) async -> Bool {
        guard let ownerID = authenticatedUserID else {
            profileSyncStatus = "Sign in before saving your member profile to the cloud."
            return false
        }
        guard expectedProfileVersion >= 0 else {
            profileSyncStatus = "Profile version is invalid. Refresh your profile before editing."
            return false
        }
        let generation = sessionGeneration
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count <= 100 else {
            profileSyncStatus = "Profile name must be 100 characters or fewer."
            return false
        }
        if let dateOfBirth, !dateOfBirth.isEmpty,
           GATIVXMemberProfile.age(from: dateOfBirth) == nil {
            profileSyncStatus = "Enter a valid date of birth in YYYY-MM-DD format, not in the future."
            return false
        }
        if let heightCm, (!heightCm.isFinite || !(80...250).contains(heightCm)) {
            profileSyncStatus = "Height must be between 80 and 250 cm."
            return false
        }
        if let currentWeightKg, (!currentWeightKg.isFinite || !(25...400).contains(currentWeightKg)) {
            profileSyncStatus = "Current weight must be between 25 and 400 kg."
            return false
        }
        if let targetWeightKg, (!targetWeightKg.isFinite || !(25...300).contains(targetWeightKg)) {
            profileSyncStatus = "Target weight must be between 25 and 300 kg."
            return false
        }
        if let startingWeightKg, (!startingWeightKg.isFinite || !(25...400).contains(startingWeightKg)) {
            profileSyncStatus = "Starting weight must be between 25 and 400 kg."
            return false
        }

        func jsonValue(_ value: Any?) -> Any { value ?? NSNull() }
        var payload: [String: Any] = [
            "id": ownerID,
            "display_name": jsonValue(name.isEmpty ? nil : name),
            "date_of_birth": jsonValue(dateOfBirth?.isEmpty == false ? dateOfBirth : nil),
            "gender": GATIVXMemberProfile.databaseGender(from: gender),
            "height_cm": jsonValue(heightCm),
            "current_weight_kg": jsonValue(currentWeightKg),
            "starting_weight_kg": jsonValue(startingWeightKg),
            "primary_wellness_goal": primaryWellnessGoal,
            "updated_at": ISO8601DateFormatter().string(from: Date())
        ]
        if let targetWeightKg { payload["target_weight_kg"] = targetWeightKg }

        do {
            guard let token = accessToken else { throw ClientError.notSignedIn }
            let url = baseURL.appendingPathComponent("rest/v1/rpc/gativx_save_member_profile")
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.httpMethod = "POST"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("return=representation", forHTTPHeaderField: "Prefer")
            let rpcPayload: [String: Any] = [
                "p_expected_profile_version": expectedProfileVersion,
                "p_profile": payload
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: rpcPayload)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
            if http.statusCode == 401 && retryAfterRefresh {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                try await refreshSession()
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                return await saveMemberProfile(
                    displayName: displayName, dateOfBirth: dateOfBirth, gender: gender, heightCm: heightCm,
                    currentWeightKg: currentWeightKg, targetWeightKg: targetWeightKg,
                    startingWeightKg: startingWeightKg, primaryWellnessGoal: primaryWellnessGoal,
                    expectedProfileVersion: expectedProfileVersion, retryAfterRefresh: false
                )
            }
            guard (200..<300).contains(http.statusCode) else { throw Self.serverError(data) }
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
            let updated = try JSONDecoder().decode([GATIVXMemberProfile].self, from: data)
            guard let profile = updated.first, profile.profileVersion != nil else {
                profileSyncStatus = "Profile changed on another device or the version migration is not available. Refresh before editing."
                return false
            }
            profileSyncStatus = "Member profile saved at version \(profile.profileVersion!)."
            return true
        } catch {
            if isCurrentSyncSession(generation, ownerID: ownerID) {
                profileSyncStatus = "Profile sync failed or is stale: " + error.localizedDescription
            }
            return false
        }
    }

    func syncSteps(
        date: Date,
        steps: Int,
        pendingItem: PendingHealthSync? = nil,
        expectedOwnerID: String? = nil,
        expectedSessionGeneration: UUID? = nil
    ) async {
        guard steps >= 0 else { return }
        guard let ownerID = authenticatedUserID else {
            status = "Step sync pending until a valid account session is available."
            return
        }
        guard expectedOwnerID == nil || expectedOwnerID == ownerID else { return }
        let generation = expectedSessionGeneration ?? sessionGeneration
        guard isCurrentSyncSession(generation, ownerID: ownerID) else { return }
        let item = pendingItem ?? PendingHealthSync(
            ownerID: ownerID, revisionID: UUID(), kind: .healthSteps,
            localDay: localDayString(date), steps: steps, activeEnergyKcal: nil,
            distanceMeters: nil, queuedAt: Date()
        )
        guard item.ownerID == ownerID else { return }
        if pendingItem == nil && !enqueueHealthSync(item) {
            status = "Step sync paused: the on-device retry queue could not be verified, so no network request was sent."
            return
        }
        do {
            try await performStepSync(
                date: date, steps: steps, retryAfterRefresh: true,
                expectedOwnerID: ownerID, expectedSessionGeneration: generation
            )
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return }
            guard acknowledgeHealthSync(item) else {
                status = "Apple Health steps reached the server, but local queue acknowledgement could not be verified. A safe retry remains possible."
                return
            }
            status = "Apple Health steps synced to your GATIVX account."
        } catch {
            status = "Step sync pending: \(error.localizedDescription). Open the app later to retry."
        }
    }

    @discardableResult
    func syncActiveEnergy(
        date: Date,
        kilocalories: Int,
        retryAfterRefresh: Bool = true,
        pendingItem: PendingHealthSync? = nil,
        expectedOwnerID: String? = nil,
        expectedSessionGeneration: UUID? = nil
    ) async -> Bool {
        guard kilocalories >= 0 else {
            activeEnergySyncStatus = "Active-energy sync skipped: invalid negative value."
            return false
        }
        guard let ownerID = authenticatedUserID else {
            activeEnergySyncStatus = "Active-energy sync pending until a valid account session is available."
            status = activeEnergySyncStatus
            return false
        }
        guard expectedOwnerID == nil || expectedOwnerID == ownerID else { return false }
        let generation = expectedSessionGeneration ?? sessionGeneration
        guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
        let item = pendingItem ?? PendingHealthSync(
            ownerID: ownerID, revisionID: UUID(), kind: .activeEnergy,
            localDay: localDayString(date), steps: nil, activeEnergyKcal: kilocalories,
            distanceMeters: nil, queuedAt: Date()
        )
        guard item.ownerID == ownerID else { return false }
        if pendingItem == nil && !enqueueHealthSync(item) {
            activeEnergySyncStatus = "Active-energy sync paused: retry queue could not be verified; no network request was sent."
            status = activeEnergySyncStatus
            return false
        }
        activeEnergySyncStatus = "Sending measured Apple Health active energy to the account..."
        do {
            guard let token = accessToken else { throw ClientError.notSignedIn }
            var request = URLRequest(url: baseURL.appendingPathComponent("rest/v1/rpc/sync_healthkit_daily_energy"))
            request.httpMethod = "POST"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let day = DateFormatter()
            day.locale = Locale(identifier: "en_US_POSIX")
            day.timeZone = TimeZone.current
            day.dateFormat = "yyyy-MM-dd"
            request.httpBody = try JSONSerialization.data(withJSONObject: [
                "p_log_date": day.string(from: date),
                "p_active_energy_kcal": kilocalories,
                "p_updated_at": ISO8601DateFormatter().string(from: Date())
            ])
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
            if http.statusCode == 401 && retryAfterRefresh {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                try await refreshSession()
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                return await syncActiveEnergy(
                    date: date, kilocalories: kilocalories, retryAfterRefresh: false,
                    pendingItem: item, expectedOwnerID: ownerID, expectedSessionGeneration: generation
                )
            }
            guard (200..<300).contains(http.statusCode) else { throw Self.serverError(data) }
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
            guard acknowledgeHealthSync(item) else {
                activeEnergySyncStatus = "Server accepted active calories; local acknowledgement is pending a safe retry."
                status = activeEnergySyncStatus
                return false
            }
            activeEnergySyncStatus = "Apple Health active energy synced: \(kilocalories.formatted()) kcal."
            status = activeEnergySyncStatus
            return true
        } catch {
            activeEnergySyncStatus = "Active-energy sync pending: " + error.localizedDescription + ". The original value remains queued for retry."
            status = activeEnergySyncStatus
            return false
        }
    }


    @discardableResult
    func syncHealthKitMeasurements(
        _ samples: [HealthKitMeasurementSample],
        expectedOwnerID: String,
        expectedSessionGeneration: UUID? = nil,
        retryAfterRefresh: Bool = true
    ) async -> Bool {
        guard !samples.isEmpty else {
            extendedHealthSyncStatus = "No measured Apple Health samples were returned for this period."
            return true
        }
        guard let ownerID = authenticatedUserID, ownerID == expectedOwnerID else { return false }
        let generation = expectedSessionGeneration ?? sessionGeneration
        guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.keyEncodingStrategy = .convertToSnakeCase
            for batchStart in stride(from: 0, to: samples.count, by: 500) {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                let batchEnd = min(batchStart + 500, samples.count)
                let batch = Array(samples[batchStart..<batchEnd])
                let sampleData = try encoder.encode(batch)
                let sampleJSON = try JSONSerialization.jsonObject(with: sampleData)
                let body = try JSONSerialization.data(withJSONObject: ["p_samples": sampleJSON])
                guard let token = accessToken else { throw ClientError.notSignedIn }
                var request = URLRequest(url: baseURL.appendingPathComponent("rest/v1/rpc/sync_healthkit_measurements"))
                request.httpMethod = "POST"
                request.setValue(publishableKey, forHTTPHeaderField: "apikey")
                request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = body
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
                if http.statusCode == 401 && retryAfterRefresh {
                    guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                    try await refreshSession()
                    guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                    return await syncHealthKitMeasurements(
                        samples, expectedOwnerID: ownerID, expectedSessionGeneration: generation, retryAfterRefresh: false
                    )
                }
                guard (200..<300).contains(http.statusCode) else { throw Self.serverError(data) }
            }
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
            extendedHealthSyncStatus = "Synced \\(samples.count.formatted()) measured Apple Health records to this account."
            return true
        } catch {
            extendedHealthSyncStatus = "Apple Health measurement sync pending: \\(error.localizedDescription). It will retry on the next refresh."
            return false
        }
    }

    /// Read the authenticated member's water total for one local calendar day.
    /// A nil result means no shared value exists; it never implies zero intake.
    func fetchDailyWaterIntake(date: Date, retryAfterRefresh: Bool = true) async -> Int? {
        guard isSignedIn, let ownerID = authenticatedUserID,
              let token = accessToken else { return nil }
        let generation = sessionGeneration
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        do {
            var components = URLComponents(url: baseURL.appendingPathComponent("rest/v1/daily_logs"), resolvingAgainstBaseURL: false)!
            components.queryItems = [
                URLQueryItem(name: "select", value: "water_ml"),
                URLQueryItem(name: "user_id", value: "eq.\(ownerID)"),
                URLQueryItem(name: "log_date", value: "eq.\(formatter.string(from: date))"),
                URLQueryItem(name: "limit", value: "1")
            ]
            guard let url = components.url else { return nil }
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.httpMethod = "GET"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            if http.statusCode == 401 && retryAfterRefresh {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return nil }
                try await refreshSession()
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return nil }
                return await fetchDailyWaterIntake(date: date, retryAfterRefresh: false)
            }
            guard (200..<300).contains(http.statusCode),
                  isCurrentSyncSession(generation, ownerID: ownerID),
                  let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
                  let rawValue = rows.first?["water_ml"],
                  !(rawValue is NSNull),
                  let value = rawValue as? Int,
                  (0...20_000).contains(value) else { return nil }
            return value
        } catch {
            return nil
        }
    }

    /// Persist one uniquely identified water event before sending it to the
    /// server. A lost response leaves the exact operation ID in the durable
    /// health outbox, so a later retry cannot double-increment the total.
    @discardableResult
    func addWaterIntakeEvent(date: Date, millilitres: Int) async -> Bool {
        guard (1...5_000).contains(millilitres),
              isSignedIn, let ownerID = authenticatedUserID else { return false }
        let item = PendingHealthSync(
            ownerID: ownerID,
            revisionID: UUID(),
            kind: .waterIntake,
            localDay: localDayString(date),
            steps: nil,
            activeEnergyKcal: nil,
            distanceMeters: nil,
            waterIntakeMillilitres: millilitres,
            queuedAt: Date()
        )
        guard enqueueHealthSync(item) else {
            status = "Water saved locally, but its cloud retry record could not be verified. Do not repeat the drink entry; contact support."
            return false
        }
        return await syncWaterIntakeEvent(item: item, expectedOwnerID: ownerID, expectedSessionGeneration: sessionGeneration)
    }

    private func syncWaterIntakeEvent(
        item: PendingHealthSync,
        expectedOwnerID: String,
        expectedSessionGeneration: UUID
    ) async -> Bool {
        guard item.kind == .waterIntake,
              let millilitres = item.waterIntakeMillilitres,
              (1...5_000).contains(millilitres),
              item.ownerID == expectedOwnerID,
              isCurrentSyncSession(expectedSessionGeneration, ownerID: expectedOwnerID),
              let token = accessToken else { return false }
        let payload: [String: Any] = [
            "p_operation_id": item.revisionID.uuidString.lowercased(),
            "p_log_date": item.localDay,
            "p_amount_ml": millilitres
        ]
        do {
            var request = URLRequest(url: baseURL.appendingPathComponent("rest/v1/rpc/add_water_intake"))
            request.httpMethod = "POST"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            if http.statusCode == 401 {
                guard isCurrentSyncSession(expectedSessionGeneration, ownerID: expectedOwnerID) else { return false }
                try await refreshSession()
                guard isCurrentSyncSession(expectedSessionGeneration, ownerID: expectedOwnerID),
                      let refreshedToken = accessToken else { return false }
                var retry = request
                retry.setValue("Bearer " + refreshedToken, forHTTPHeaderField: "Authorization")
                let (_, retryResponse) = try await URLSession.shared.data(for: retry)
                guard let retryHTTP = retryResponse as? HTTPURLResponse,
                      (200..<300).contains(retryHTTP.statusCode),
                      isCurrentSyncSession(expectedSessionGeneration, ownerID: expectedOwnerID) else { return false }
            } else {
                guard (200..<300).contains(http.statusCode),
                      isCurrentSyncSession(expectedSessionGeneration, ownerID: expectedOwnerID) else { return false }
            }
            guard acknowledgeHealthSync(item) else {
                status = "Water reached the server, but local acknowledgement could not be verified. The same operation remains queued for safe retry."
                return false
            }
            status = "Water intake synced to your GATIVX account."
            return true
        } catch {
            status = "Water sync pending: " + error.localizedDescription + ". The original event ID is retained for retry."
            return false
        }
    }

    /// Store the iPhone-only CoreMotion total separately from Apple's
    /// aggregated HealthKit total. These two sources must never overwrite or
    /// be added together in daily_logs.
    @discardableResult
    func syncMotionDailySteps(
        date: Date,
        steps: Int,
        distanceMeters: Double?,
        retryAfterRefresh: Bool = true,
        pendingItem: PendingHealthSync? = nil,
        expectedOwnerID: String? = nil,
        expectedSessionGeneration: UUID? = nil
    ) async -> Bool {
        guard steps >= 0 else { return false }
        guard let ownerID = authenticatedUserID else {
            status = "Motion sync pending until a valid account session is available."
            return false
        }
        guard expectedOwnerID == nil || expectedOwnerID == ownerID else { return false }
        let generation = expectedSessionGeneration ?? sessionGeneration
        guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
        let item = pendingItem ?? PendingHealthSync(
            ownerID: ownerID, revisionID: UUID(), kind: .motionSteps,
            localDay: localDayString(date), steps: steps, activeEnergyKcal: nil,
            distanceMeters: distanceMeters, queuedAt: Date()
        )
        guard item.ownerID == ownerID else { return false }
        if pendingItem == nil && !enqueueHealthSync(item) {
            status = "Motion sync paused: the on-device retry queue could not be verified, so no network request was sent."
            return false
        }
        do {
            guard let token = accessToken else { throw ClientError.notSignedIn }
            var request = URLRequest(url: baseURL.appendingPathComponent("rest/v1/rpc/sync_motion_daily_steps"))
            request.httpMethod = "POST"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let day = DateFormatter()
            day.locale = Locale(identifier: "en_US_POSIX")
            day.timeZone = TimeZone.current
            day.dateFormat = "yyyy-MM-dd"
            let updated = ISO8601DateFormatter().string(from: Date())
            var body: [String: Any] = [
                "p_log_date": day.string(from: date),
                "p_steps": steps,
                "p_updated_at": updated
            ]
            if let distanceMeters, distanceMeters.isFinite, distanceMeters >= 0 {
                body["p_distance_m"] = distanceMeters
            }
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
            if http.statusCode == 401 && retryAfterRefresh {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                try await refreshSession()
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                return await syncMotionDailySteps(
                    date: date, steps: steps, distanceMeters: distanceMeters,
                    retryAfterRefresh: false, pendingItem: item,
                    expectedOwnerID: ownerID, expectedSessionGeneration: generation
                )
            }
            guard (200..<300).contains(http.statusCode) else { throw Self.serverError(data) }
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
            guard acknowledgeHealthSync(item) else {
                status = "iPhone motion steps reached the server, but local queue acknowledgement could not be verified. A safe retry remains possible."
                return false
            }
            status = "iPhone motion steps synced separately from Apple Health."
            return true
        } catch {
            status = "Motion sync pending: " + error.localizedDescription
            return false
        }
    }

    /// Drain the durable sensor outbox for the currently authenticated member.
    /// Each item retains its original revision through network/token retries; the
    /// store only acknowledges that exact revision after a successful server write.
    func retryPendingHealthSyncs() async {
        guard !isRetryingHealthOutbox, isSignedIn, let ownerID = authenticatedUserID else { return }
        let generation = sessionGeneration
        guard let pending = loadHealthOutbox() else { return }

        isRetryingHealthOutbox = true
        defer { isRetryingHealthOutbox = false }

        for item in pending where item.ownerID == ownerID {
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return }
            guard let date = HealthSyncOutboxStore.dateForLocalDay(item.localDay) else {
                status = "Sensor sync paused: a queued local date is invalid. The original queue item was retained for recovery."
                continue
            }

            switch item.kind {
            case .healthSteps:
                guard let steps = item.steps, steps >= 0 else {
                    status = "Apple Health step sync paused: the queued measured value is unavailable. The original queue item was retained."
                    continue
                }
                await syncSteps(
                    date: date, steps: steps, pendingItem: item,
                    expectedOwnerID: ownerID, expectedSessionGeneration: generation
                )

            case .activeEnergy:
                guard let kilocalories = item.activeEnergyKcal, kilocalories >= 0 else {
                    status = "Active-energy sync paused: the queued measured value is unavailable. The original queue item was retained."
                    continue
                }
                await syncActiveEnergy(
                    date: date, kilocalories: kilocalories, retryAfterRefresh: true,
                    pendingItem: item, expectedOwnerID: ownerID, expectedSessionGeneration: generation
                )

            case .motionSteps:
                guard let steps = item.steps, steps >= 0 else {
                    status = "iPhone motion sync paused: the queued measured value is unavailable. The original queue item was retained."
                    continue
                }
                _ = await syncMotionDailySteps(
                    date: date, steps: steps, distanceMeters: item.distanceMeters,
                    retryAfterRefresh: true, pendingItem: item,
                    expectedOwnerID: ownerID, expectedSessionGeneration: generation
                )

            case .waterIntake:
                _ = await syncWaterIntakeEvent(
                    item: item,
                    expectedOwnerID: ownerID,
                    expectedSessionGeneration: generation
                )
            }
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return }
        }
    }

    private func performStepSync(
        date: Date,
        steps: Int,
        retryAfterRefresh: Bool,
        expectedOwnerID: String,
        expectedSessionGeneration: UUID
    ) async throws {
        guard isCurrentSyncSession(expectedSessionGeneration, ownerID: expectedOwnerID),
              let token = accessToken else { throw ClientError.notSignedIn }
        var request = URLRequest(url: baseURL.appendingPathComponent("rest/v1/rpc/sync_healthkit_daily_steps"))
        request.httpMethod = "POST"
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "p_log_date": formatter.string(from: date),
            "p_steps": steps,
            "p_updated_at": ISO8601DateFormatter().string(from: Date())
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
        if http.statusCode == 401, retryAfterRefresh {
            guard isCurrentSyncSession(expectedSessionGeneration, ownerID: expectedOwnerID) else {
                throw ClientError.notSignedIn
            }
            try await refreshSession()
            guard isCurrentSyncSession(expectedSessionGeneration, ownerID: expectedOwnerID) else {
                throw ClientError.notSignedIn
            }
            try await performStepSync(
                date: date, steps: steps, retryAfterRefresh: false,
                expectedOwnerID: expectedOwnerID, expectedSessionGeneration: expectedSessionGeneration
            )
            return
        }
        guard (200..<300).contains(http.statusCode) else { throw Self.serverError(data) }
    }

    func syncActivitySession(
        id: UUID,
        activity: String,
        startedAt: Date,
        finishedAt: Date,
        steps: Int,
        retryAfterRefresh: Bool = true,
        expectedOwnerID: String? = nil,
        expectedSessionGeneration: UUID? = nil
    ) async -> Bool {
        guard steps >= 0, finishedAt >= startedAt,
              let ownerID = authenticatedUserID,
              expectedOwnerID == nil || expectedOwnerID == ownerID else { return false }
        let generation = expectedSessionGeneration ?? sessionGeneration
        guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
        do {
            guard let token = accessToken else { throw ClientError.notSignedIn }
            var request = URLRequest(url: baseURL.appendingPathComponent("rest/v1/rpc/sync_activity_session_steps"))
            request.httpMethod = "POST"
            request.setValue(publishableKey, forHTTPHeaderField: "apikey")
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            request.httpBody = try JSONSerialization.data(withJSONObject: [
                "p_session_id": id.uuidString,
                "p_activity": activity,
                "p_started_at": formatter.string(from: startedAt),
                "p_finished_at": formatter.string(from: finishedAt),
                "p_steps": steps
            ])
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }
            if http.statusCode == 401 && retryAfterRefresh {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                try await refreshSession()
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                return await syncActivitySession(
                    id: id, activity: activity, startedAt: startedAt, finishedAt: finishedAt,
                    steps: steps, retryAfterRefresh: false,
                    expectedOwnerID: ownerID, expectedSessionGeneration: generation
                )
            }
            guard (200..<300).contains(http.statusCode),
                  isCurrentSyncSession(generation, ownerID: ownerID) else {
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    throw Self.serverError(data)
                }
                return false
            }
            status = "Activity session synced to your GATIVX account."
            return true
        } catch {
            status = "Activity saved on this iPhone; cloud sync pending: " + error.localizedDescription
            return false
        }
    }

    func syncActivitySessionRoute(
        id: UUID,
        startedAt: Date,
        finishedAt: Date,
        steps: Int?,
        points: [GATIVXRoutePoint],
        retryAfterRefresh: Bool = true,
        expectedOwnerID: String? = nil,
        expectedSessionGeneration: UUID? = nil
    ) async -> Bool {
        guard !points.isEmpty,
              let ownerID = authenticatedUserID,
              expectedOwnerID == nil || expectedOwnerID == ownerID else { return false }
        let generation = expectedSessionGeneration ?? sessionGeneration
        guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
        guard steps == nil || (steps! >= 0 && steps! <= 200_000) else {
            status = "GPS route saved on this iPhone; cloud sync is pending because the session step count is invalid."
            return false
        }
        let cloudPoints: [GATIVXRoutePoint]
        if points.count > 20_000 {
            cloudPoints = (0..<20_000).map { index in
                points[index * (points.count - 1) / 19_999]
            }
        } else {
            cloudPoints = points
        }
        do {
            guard let token = accessToken else { throw ClientError.notSignedIn }
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let coordinates = cloudPoints.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
            var distanceMeters = 0.0
            if coordinates.count > 1 {
                for index in 1..<coordinates.count {
                    if cloudPoints[index].breakBefore { continue }
                    distanceMeters += coordinates[index - 1].distance(from: coordinates[index])
                }
            }
            var walkRequest = URLRequest(url: baseURL.appendingPathComponent("rest/v1/rpc/sync_walk_session_route"))
            walkRequest.httpMethod = "POST"
            walkRequest.setValue(publishableKey, forHTTPHeaderField: "apikey")
            walkRequest.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            walkRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
            walkRequest.httpBody = try JSONSerialization.data(withJSONObject: [
                "p_session_id": id.uuidString,
                "p_started_at": formatter.string(from: startedAt),
                "p_finished_at": formatter.string(from: finishedAt),
                "p_duration_seconds": max(0, min(86400, Int(finishedAt.timeIntervalSince(startedAt)))),
                "p_distance_m": distanceMeters,
                "p_steps": steps.map { $0 as Any } ?? NSNull(),
                "p_route_points": cloudPoints.map { $0.cloudValue }
            ])
            let (walkData, walkResponse) = try await URLSession.shared.data(for: walkRequest)
            guard let walkHTTP = walkResponse as? HTTPURLResponse else { throw ClientError.invalidResponse }
            if walkHTTP.statusCode == 401 && retryAfterRefresh {
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                try await refreshSession()
                guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
                return await syncActivitySessionRoute(
                    id: id, startedAt: startedAt, finishedAt: finishedAt, steps: steps, points: points,
                    retryAfterRefresh: false, expectedOwnerID: ownerID, expectedSessionGeneration: generation
                )
            }
            guard (200..<300).contains(walkHTTP.statusCode) else { throw Self.serverError(walkData) }
            guard isCurrentSyncSession(generation, ownerID: ownerID) else { return false }
            status = "GPS route synced to GATIVX walking history."
            return true
        } catch {
            status = "GPS route saved on this iPhone; cloud sync pending: " + error.localizedDescription
            return false
        }
    }

    private func refreshSession() async throws {
        let requestGeneration = sessionGeneration
        guard let ownerID = authenticatedUserID, let currentRefreshToken = refreshToken else {
            throw ClientError.notSignedIn
        }

        if let refreshTask, refreshTaskOwnerID == ownerID {
            _ = try await refreshTask.value
            guard isCurrentSyncSession(requestGeneration, ownerID: ownerID) else {
                throw ClientError.notSignedIn
            }
            return
        }

        var request = URLRequest(url: baseURL.appendingPathComponent("auth/v1/token").appending(queryItems: [URLQueryItem(name: "grant_type", value: "refresh_token")]))
        request.httpMethod = "POST"
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["refresh_token": currentRefreshToken])

        // The shared task owns token installation. Waiters only await its result;
        // they never write an older refresh response over a newer rotated token.
        let task = Task<AuthSession, Error> { [weak self] in
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw Self.serverError(data)
            }
            let session = try JSONDecoder().decode(AuthSession.self, from: data)
            guard let self, self.isCurrentSyncSession(requestGeneration, ownerID: ownerID) else {
                throw ClientError.notSignedIn
            }
            self.accessToken = session.accessToken
            self.refreshToken = session.refreshToken
            self.saveSession(session)
            if self.refreshTaskOwnerID == ownerID {
                self.refreshTask = nil
                self.refreshTaskOwnerID = nil
            }
            return session
        }
        refreshTask = task
        refreshTaskOwnerID = ownerID

        do {
            _ = try await task.value
            guard isCurrentSyncSession(requestGeneration, ownerID: ownerID) else {
                throw ClientError.notSignedIn
            }
        } catch {
            if refreshTaskOwnerID == ownerID {
                refreshTask = nil
                refreshTaskOwnerID = nil
            }
            throw error
        }
    }

    func signOut() {
        clearSession()
        status = "Signed out."
    }

    private static func makeRecoveryCodeVerifier() throws -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            throw ClientError.server("Could not securely prepare the recovery link. Please try again.")
        }
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func recoveryCodeChallenge(_ verifier: String) -> String {
        Data(SHA256.hash(data: Data(verifier.utf8))).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private func saveRecoveryVerifier(_ verifier: String) -> Bool {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: recoveryVerifierStore]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = Data(verifier.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    private func readRecoveryVerifier() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: recoveryVerifierStore, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func clearRecoveryVerifier() {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: recoveryVerifierStore]
        SecItemDelete(query as CFDictionary)
    }

    private func saveSession(_ session: AuthSession) {
        let data = try? JSONEncoder().encode(session)
        guard let data else { return }
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sessionStore]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    private func readSession() -> AuthSession? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sessionStore, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(AuthSession.self, from: data)
    }

    private func clearSession() {
        clearRecoveryVerifier()
        isRecoveringPassword = false
        sessionGeneration = UUID()
        refreshTask = nil
        refreshTaskOwnerID = nil
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: sessionStore]
        SecItemDelete(query as CFDictionary)
        accessToken = nil
        refreshToken = nil
        isSignedIn = false
        pendingHealthSyncCount = 0
        pendingActivitySyncCount = 0
    }

    private static func serverError(_ data: Data) -> Error {
        let rawBody = String(data: data, encoding: .utf8) ?? ""
        #if DEBUG
        if !rawBody.isEmpty {
            let trimmed = String(rawBody.prefix(240)).replacingOccurrences(of: "\n", with: " ")
            print("[GATIVX][DEBUG] Supabase error payload: \(trimmed)")
        }
        #endif
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let code = (json?["code"] as? String) ?? (json?["error_code"] as? String) ?? (json?["error"] as? String)
        let msg = ((json?["message"] as? String) ?? (json?["msg"] as? String) ?? rawBody).lowercased()

        if code == "42703" || msg.contains("42703") || msg.contains("column") && msg.contains("does not exist") {
            return ClientError.server("Profile sync is temporarily unavailable while the cloud schema updates.")
        }
        if code == "invalid_credentials" || msg.contains("invalid_credentials") || msg.contains("invalid login credentials") {
            return ClientError.server("invalid_credentials")
        }
        if msg.contains("password") || (code?.lowercased().contains("password") == true) {
            let detail = (json?["message"] as? String) ?? (json?["msg"] as? String)
            return ClientError.server(detail ?? "The password update was rejected. Check the password requirements and try again.")
        }
        if code == "42501" || msg.contains("row-level security") || msg.contains("permission denied") {
            return ClientError.server("You do not have permission to complete this cloud action.")
        }
        return ClientError.server("Unable to complete the cloud request right now. Please try again.")
    }

    private enum ClientError: LocalizedError {
        case notSignedIn, invalidResponse, server(String)
        var errorDescription: String? {
            switch self {
            case .notSignedIn: return "Please sign in first."
            case .invalidResponse: return "The server returned an invalid response."
            case .server(let message): return message
            }
        }
    }
}

private struct AuthSession: Codable {
    let accessToken: String
    let refreshToken: String
    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
    }
}

