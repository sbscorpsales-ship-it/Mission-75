from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
manifest = (ROOT / "android/app/src/main/AndroidManifest.xml").read_text()
service = (ROOT / "android/app/src/main/java/com/paramitsolutions/gativx/WalkOnLocationService.kt").read_text()
store = (ROOT / "android/app/src/main/java/com/paramitsolutions/gativx/WalkOnStore.kt").read_text()
activity = (ROOT / "android/app/src/main/java/com/paramitsolutions/gativx/MainActivity.kt").read_text()

checks = {
    "Android Health Connect preserves existing non-Health-Connect step values": (
        "remoteHasSteps = remote != null && !remote.isNull(\"steps\")" in activity
        and "remoteStepsSource != \"health_connect\"" in activity
        and "remoteStepsAt.isAfter(localMeasuredAt)" in activity
    ),
    "Android Health Connect preserves legacy and other-source active energy": (
        "remoteHasEnergy = remote != null && !remote.isNull(\"active_energy_kcal\")" in activity
        and "remoteEnergySource != \"health_connect\"" in activity
        and "remoteEnergyAt.isAfter(localMeasuredAt)" in activity
    ),
    "location foreground-service permissions": (
        'android.permission.FOREGROUND_SERVICE_LOCATION' in manifest
        and 'android:foregroundServiceType="location"' in manifest
        and 'android.permission.ACCESS_FINE_LOCATION' in manifest
    ),
    "screen-locked foreground tracking lifecycle": (
        "startForeground(" in service
        and "START_STICKY" in service
        and "requestLocationUpdates" in service
        and "ACTION_STOP" in service
    ),
    "dashboard refreshes from scoped service broadcasts": (
        "ACTION_UPDATED" in service
        and "broadcastUpdate()" in service
        and "ContextCompat.registerReceiver" in activity
    ),
    "GPS accuracy and jump filters": (
        "MAX_ACCURACY_METERS = 50f" in service
        and "MAX_JUMP_METERS = 150f" in service
        and "MAX_SPEED_METERS_PER_SECOND = 8.0" in service
        and "MAX_GAP_SECONDS = 30.0" in service
    ),
    "route distance never bridges a broken segment": (
        "if (!breakBefore) distanceMeters += delta.toDouble()" in service
        and "if (points[index].breakBefore) continue" in activity
    ),
    "GPS jump becomes a new segment anchor, not a permanent tracking stop": (
        "Keep this fix as a new segment anchor" in service
        and "segmentBreak = true\n                return" not in service
    ),
    "encrypted local route storage": (
        'Cipher.getInstance("AES/GCM/NoPadding")' in store
        and 'KeyStore.getInstance(KEYSTORE)' in store
    ),
    "completed GPS history is synchronously committed and read back before active draft deletion": (
        "val committed = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()" in store
        and ".commit()" in store
        and "committed && readEncrypted(context, key) == plain" in store
        and "if (!writeEncrypted(context, COMPLETED_KEY, encodedHistory))" in store
        and store.index("if (!writeEncrypted(context, COMPLETED_KEY, encodedHistory))") < store.index("clearActive(context)", store.index("fun finishActive"))
    ),
    "route-save verification failure is not mislabeled as an empty GPS recording": (
        "points.isNotEmpty() -> \"WalkOn could not verify the completed route history write" in service
        and "Your active GPS draft has been retained" in service
    ),
    "GPS recording starts only after the initial encrypted draft is verified": (
        "val initialDraftSaved = WalkOnStore.saveActive(" in service
        and "if (!initialDraftSaved)" in service
        and "GPS was not started, so no route can be lost" in service
    ),
    "ongoing GPS draft writes detect failed encrypted persistence": (
        ".onSuccess { saved ->" in service
        and "if (saved) lastPersistedPointCount = points.size" in service
        and "encrypted draft storage could not be verified" in service
    ),
    "route history is isolated by account": (
        "ownerUserId" in store
        and "pendingFor(context, currentSession.userId)" in activity
        and "require(walk.ownerUserId == session.userId)" in activity
        and "assignUnowned(context, userId)" in activity
    ),
    "cloud route sync preserves unknown steps": (
        "/rest/v1/rpc/sync_walk_session_route" in activity
        and '.put("p_steps", walk.sessionSteps.takeIf { it > 0 }?.let { it } ?: JSONObject.NULL)' in activity
    ),
    "route sync keeps retryable local history": (
        "WalkOnStore.markSynced(context, walk.id)" in activity
        and "WalkOnStore.pendingFor" in activity
    ),
    "corrupt or undecryptable route data is never deleted": (
        ".edit().remove(key).apply()" not in store
        and "getExistingKey()" in store
        and "encrypted original was preserved" in store
    ),
    "corrupt route history blocks destructive rewrites and preserves active drafts": (
        "readSessions(context, COMPLETED_KEY) ?: run" in store
        and "Your active route draft is preserved" in store
        and "mapNotNull" not in store.split("private fun readSessions", 1)[1].split("private fun writeEncrypted", 1)[0]
    ),
    "rotated Supabase tokens are saved before retry": activity.count("SessionVault.save(context, activeSession)") >= 3,
    "Android registration requires and stores a mobile number": "mobileDigits.length !in 10..15" in activity and "SupabaseApi.signUp(cleanEmail, password, normalizedMobile)" in activity and '.put("mobile_number", mobileNumber)' in activity,
    "Android dashboard is account-gated until a Supabase session exists": 'mutableStateOf(if (session == null) "Profile" else "Home")' in activity and "if (session != null) {" in activity and 'selectedFeature = "Home"' in activity,
}


checks.update({
    "Design C bottom navigation is exactly Home, Activity, Missions, Community, Profile": (
        'listOf("Home", "Activity", "Missions", "Community", "Profile")' in activity
    ),
    "Guru is contextual and not a bottom navigation destination": (
        'listOf("Home", "Activity", "Missions", "Community", "Profile")' in activity
        and 'listOf("Home", "Mission", "Activity", "Guru", "Profile")' not in activity
        and 'Button(onClick = { selectedFeature = "Guru" }' in activity
    ),
    "Purpose and Ikigai reflections have four prompts and a saved purpose statement": (
        "private fun GativxPurposeScreen(onBack:" in activity
        and "What do I love?" in activity
        and "What am I good at?" in activity
        and "What does the world need that I care about?" in activity
        and "What gives me energy, and what can I be paid for?" in activity
        and 'putString("purpose", purpose)' in activity
    ),
    "Explore and Listen supports all six approved languages and YouTube discovery": (
        "private fun GativxExploreListenScreen(onBack:" in activity
        and all(f'"{language}"' in activity for language in ("Hindi", "Kannada", "Marathi", "English", "Telugu", "Tamil"))
        and "youtube.com/results?search_query=" in activity
        and "YouTube · first-class discovery" in activity
    ),
    "Explore and Listen includes music, podcasts and guided audio entry points": (
        '"Walking music"' in activity
        and '"Personal-growth podcasts"' in activity
        and '"Guided meditation and breathing"' in activity
        and "Listening time never contributes to activity metrics" in activity
    ),
    "Community destination does not fabricate feed members or posts": (
        "private fun GativxCommunityScreen()" in activity
        and "no sample members or fabricated posts are shown" in activity
        and "Intent.ACTION_SEND" in activity
    ),
    "Android auth fields explicitly separate typed text, field surface, labels and focus border": (
        "OutlinedTextFieldDefaults.colors(" in activity
        and "focusedTextColor = Color.White" in activity
        and "unfocusedTextColor = Color.White" in activity
        and "focusedContainerColor = Color(0xFF17232A)" in activity
        and "unfocusedContainerColor = Color(0xFF17232A)" in activity
        and "focusedBorderColor = Color(0xFFD8FF3E)" in activity
        and "unfocusedBorderColor = Color(0xFF9DAEB6)" in activity
        and activity.count("colors = authFieldColors") >= 3
    ),
    "Android readable dark theme is applied to the app": (
        "darkColorScheme(" in activity
        and "onSurfaceVariant = Color(0xFFB8C5CC)" in activity
    ),
    "Supabase email rate-limit errors receive a dedicated explanation": (
        '"over_email_send_rate_limit"' in activity
        and "temporarily rate-limited" in activity
    ),
})

finish_active = store.split("fun finishActive", 1)[1].split("fun markSynced", 1)[0]
assign_unowned = store.split("fun assignUnowned", 1)[1].split("fun status", 1)[0]
mark_synced = store.split("fun markSynced", 1)[1].split("private fun readSession", 1)[0]

checks.update({
    "Android saves measured step-only activities when GPS has no route points": (
        "!WalkOnSessionRules.hasPersistableActivity(finished.points.size, finished.sessionSteps)" in finish_active
        and "internal object WalkOnSessionRules" in (ROOT / "android/app/src/main/java/com/paramitsolutions/gativx/WalkOnSessionRules.kt").read_text()
        and "Measured walking steps saved and verified on this device." in finish_active
        and "return finished" in finish_active
    ),
    "Android preserves the active draft when neither GPS points nor measured steps exist": (
        "your active draft is preserved" in finish_active
        and finish_active.index("return null", finish_active.index("if (!WalkOnSessionRules.hasPersistableActivity"))
        < finish_active.index("clearActive(context)")
    ),
    "Android verifies local account-ownership writes before continuing": (
        "if (!writeEncrypted(context, COMPLETED_KEY, encodeSessions(history)))" in assign_unowned
        and "ownership could not be verified" in assign_unowned
    ),
    "Android verifies local sync markers and retains retry visibility on failure": (
        "if (!writeEncrypted(context, COMPLETED_KEY" in mark_synced
        and "remains queued for a safe retry" in mark_synced
    ),
})

failed = [name for name, passed in checks.items() if not passed]
for name, passed in checks.items():
    print(("PASS" if passed else "FAIL") + ": " + name)
if failed:
    raise SystemExit("WalkOn safeguards missing: " + ", ".join(failed))
