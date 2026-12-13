from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]

def read_utf8(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")

manifest = read_utf8("android/app/src/main/AndroidManifest.xml")
service = read_utf8("android/app/src/main/java/com/paramitsolutions/gativx/WalkOnLocationService.kt")
store = read_utf8("android/app/src/main/java/com/paramitsolutions/gativx/WalkOnStore.kt")
activity = read_utf8("android/app/src/main/java/com/paramitsolutions/gativx/MainActivity.kt")
screen = read_utf8("android/app/src/main/java/com/paramitsolutions/gativx/GativxFourteenScreen.kt")
profile = read_utf8("android/app/src/main/java/com/paramitsolutions/gativx/GativxMemberProfile.kt")
activity_migration = read_utf8("supabase/migrations/20261206030000_activity_session_duration.sql")
base_activity_migration = read_utf8("supabase/migrations/20261130120000_reconcile_native_activity_session_rpcs.sql")

checks = {
    "public Android activity copy uses only the GATIVX product name": (
        all(not re.search(r'"[^"\n]*WalkOn[^"\n]*"', source) for source in (activity, store, service))
    ),
    "member profile photo picker uses the GetContent string MIME contract": (
        "rememberLauncherForActivityResult(ActivityResultContracts.GetContent())" in activity
        and 'profilePhotoPicker.launch("image/*")' in activity
        and 'profilePhotoPicker.launch(arrayOf("image/*"))' not in activity
    ),
    "member profile photo is copied into app-private storage and survives temporary picker grants": (
        "copyProfilePhotoIntoPrivateStorage(context, selectedUri, photoOwnerId)" in activity
        and "putString(memberProfilePhotoPreferenceKey(photoOwnerId), savedPath)" in activity
        and "memberProfilePhotoStorageFileName(userId)" in activity
        and "memberProfilePhotoStorageFileName(userId: String?)" in profile
        and "BitmapFactory.decodeFile(savedPath)" in activity
        and "temporary.renameTo(destination)" in activity
        and "temporary.length() !in 1..8_388_608L" in activity
    ),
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
        and ('android:foregroundServiceType="location"' in manifest
             or 'android:foregroundServiceType="location|health"' in manifest)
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
    "route geometry uses satellite GPS only, not network-provider fixes": (
        "listOf(LocationManager.GPS_PROVIDER)" in service
        and "LocationManager.NETWORK_PROVIDER" not in service
        and "val providers = if (hasPreciseLocationPermission)" in service
    ),
    "first accepted GPS fix is persisted immediately before batching later fixes": (
        "if (points.size == 1 || points.size - lastPersistedPointCount >= 5) persistDraft()" in service
    ),
    "WalkOn route preview shows one accepted fix instead of hiding until two points": (
        "activeWalk?.points?.takeIf { it.isNotEmpty() }" in activity
        and "if (points.isEmpty()) return@Canvas" in activity
        and "if (points.size == 1)" in activity
        and "Show the first reliable fix immediately" in activity
    ),
    "retained active WalkOn drafts expose a resume action": (
        'Text(if (session != null) "Resume GPS tracking" else "Sign in to resume GPS tracking")' in activity
        and "enabled = session != null && !busy && !walkSyncBusy" in activity
        and "onClick = { startWalkOn() }" in activity
        and 'Text("Finish & save activity")' in activity
    ),
    "new WalkOn activities require an authenticated member": (
        "val currentSession = session ?: run {" in activity
        and "Sign in to your GATIVX account before starting an activity." in activity
        and 'GxAction(if (activeWalk == null) if (signedIn) "Start walk" else "Sign in to start walk" else "Finish and save walk"' in screen
        and "enabled = signedIn || activeWalk != null" in screen
        and 'GxAction("Sync saved activities", enabled = signedIn && !walkSyncBusy' in screen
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
    "completed activity history is verified before active draft deletion": (
        "WalkOnActivityRules.writeAndVerify(" in store
        and "write = { records -> writeEncrypted(context, historyKey, encodeSessions(records)) }" in store
        and "read = { readSessions(context, historyKey) }" in store
        and "val committed = preferences.edit().remove(ACTIVE_KEY).commit()" in store
        and "return committed && !preferences.contains(ACTIVE_KEY)" in store
        and store.index("WalkOnActivityRules.writeAndVerify(") < store.index("clearActive(context)", store.index("fun finishActive"))
    ),
    "route-save verification failure is not mislabeled as an empty GPS recording": (
        "points.isNotEmpty() -> \"Could not verify the completed GPS route history write" in service
        and "Your active GPS draft has been retained" in service
    ),
    "step-only activities use separate encrypted history and never create GPS points": (
        "STEP_ACTIVITIES_KEY" in store
        and "points = points.toList()" in store
        and "distanceMeters = if (points.isEmpty()) 0.0 else distanceMeters.coerceAtLeast(0.0)" in store
        and "finished.points.isEmpty()" in store
        and "Step-only activity saved and verified on this device." in store
        and "private fun persistDraft(): Boolean" in service
        and "if (!persistDraft())" in service
        and "Your encrypted draft and measured hardware steps are retained" in service
    ),
    "GPS recording starts only after the initial encrypted draft is verified": (
        "val initialDraftSaved = WalkOnStore.saveActive(" in service
        and "if (!initialDraftSaved)" in service
        and "GPS was not started, so no route can be lost" in service
    ),
    "ongoing activity draft writes detect failed encrypted persistence": (
        "private fun persistDraft(): Boolean" in service
        and "if (saved) {" in service
        and "lastPersistedPointCount = points.size" in service
        and "The latest encrypted activity draft could not be verified" in service
        and "if (!persistDraft())" in service
    ),
    "route history is isolated by account": (
        "ownerUserId" in store
        and "pendingFor(context, currentSession.userId)" in activity
        and "require(walk.ownerUserId == session.userId)" in activity
        and "assignUnowned(context, userId)" in activity
    ),
    "cloud activity sync uses the reconciled step and route RPC contracts": (
        'postActivityRpc(context, session, "sync_activity_session_steps", body)' in activity
        and 'postActivityRpc(context, withSteps, "sync_activity_session_route", routeBody)' in activity
        and '.put("p_duration_seconds", walk.durationSeconds.coerceIn(0, 86_400).toInt())' in activity
        and '.put("p_steps", walk.sessionSteps.coerceIn(0, Int.MAX_VALUE.toLong()).toInt())' in activity
    ),
    "route sync keeps retryable local history": (
        "WalkOnStore.markSynced(context, walk.id)" in activity
        and "WalkOnStore.pendingFor" in activity
    ),
    "route sync must stop and retain retryable state when local acknowledgement fails": (
        "check(WalkOnStore.markSynced(context, walk.id))" in activity
        and "Activity reached the cloud, but local sync status could not be verified" in activity
        and activity.index("SupabaseApi.syncWalkSessionRoute(context, activeSession, walk)")
            < activity.index("check(WalkOnStore.markSynced(context, walk.id))")
        and 'walkStatus = "Activity backup complete.' in activity
    ),
    "corrupt or undecryptable route data is never deleted": (
        ".edit().remove(key).apply()" not in store
        and "getExistingKey()" in store
        and "encrypted original was preserved" in store
    ),
    "corrupt route history blocks destructive rewrites and preserves active drafts": (
        "readSessions(context, historyKey) ?: run" in store
        and "Your active encrypted draft is preserved" in store
        and "mapNotNull" not in store.split("private fun readSessions", 1)[1].split("private fun writeEncrypted", 1)[0]
    ),
    "activity history limit never silently deletes older saved activities": (
        "if (existing.none { it.id == finished.id } && updated.size > 100)" in store
        and "Your 100 saved activity slots are full. Existing history and the active walk were preserved." in store
        and "encodeSessions(records)" in store
        and "encodeSessions(history.take(100))" not in store
    ),
    "Android shared profile reads are filtered to the authenticated Supabase user": (
        "/rest/v1/profiles?select=" in activity
        and "&id=eq.${session.userId}" in activity
        and all(field in activity for field in ("display_name", "date_of_birth", "gender", "height_cm", "current_weight_kg", "target_weight_kg", "starting_weight_kg"))
        and "request(\"GET\", path, activeSession.accessToken, \"\")" in activity
    ),
    "Android member profile captures DOB, derives age and saves DOB to the shared profile": (
        "profileDateOfBirth" in activity
        and "ageFromDateOfBirth(profileDateOfBirth)" in activity
        and 'body.put("date_of_birth", profile.dateOfBirth?.takeIf { it.isNotBlank() } ?: JSONObject.NULL)' in activity
    ),
    "Android shared profile writes use the authenticated user ID and RLS-safe merge upsert": (
        '.put("id", session.userId)' in activity
        and '"/rest/v1/profiles?on_conflict=id"' in activity
        and "resolution=merge-duplicates,return=minimal" in activity
    ),
    "Android profile sync refreshes expired sessions and persists rotated tokens": (
        "suspend fun fetchMemberProfile" in activity
        and "suspend fun saveMemberProfile" in activity
        and "activeSession = refresh(activeSession)" in activity
        and "SessionVault.save(context, activeSession)" in activity
    ),
    "Android member profile state is reset when the authenticated account signs out": (
        "LaunchedEffect(session?.userId)" in activity
        and 'profileName = ""' in activity
        and 'profileSyncStatus = "Sign in to load your shared member profile."' in activity
    ),
    "rotated Supabase tokens are saved before retry": activity.count("SessionVault.save(context, activeSession)") >= 3,
}


checks.update({
    "invalid or unfinished GPS routes cannot be silently treated as cloud-synced": (
        'require(walk.points.size >= 2)' in activity
        and 'require(walk.finishedAt != null)' in activity
    ),
    "a route is only marked synced after local encrypted state is written and read back": (
        "fun markSynced(context: Context, id: String): Boolean" in store
        and "return false" in store
        and "readSessions(context, key)?.any { it.id == id && it.synced } == true" in store
        and "check(WalkOnStore.markSynced(context, walk.id))" in activity
    ),
    "offline route ownership assignment requires encrypted write and read-back verification before cloud sync": (
        "fun assignUnowned(context: Context, userId: String): Boolean" in store
        and "val assignedSteps = steps.map" in store
        and "writeEncrypted(context, STEP_ACTIVITIES_KEY, encodeSessions(assignedSteps))" in store
        and "readSessions(context, STEP_ACTIVITIES_KEY) != assignedSteps" in store
        and "if (WalkOnStore.assignUnowned(context, userId))" in activity
        and "Device-only routes assigned to this account by your request." not in activity
    ),
    "nullable profile fields can be explicitly cleared on the server": (
        'body.put("display_name", profile.displayName?.trim()?.takeIf { it.isNotEmpty() } ?: JSONObject.NULL)' in activity
        and 'body.put("date_of_birth", profile.dateOfBirth?.takeIf { it.isNotBlank() } ?: JSONObject.NULL)' in activity
        and 'body.put("height_cm", profile.heightCm ?: JSONObject.NULL)' in activity
        and 'body.put("current_weight_kg", profile.currentWeightKg ?: JSONObject.NULL)' in activity
        and 'body.put("starting_weight_kg", profile.startingWeightKg ?: JSONObject.NULL)' in activity
    ),
})

checks.update({
    "step-only activity migration stores elapsed duration with authenticated owner-scoped idempotency": (
        "duration_seconds integer not null default 0" in activity_migration
        and "p_duration_seconds integer" in activity_migration
        and "v_user_id uuid := auth.uid()" in activity_migration
        and "on conflict (user_id, session_id) do update" in activity_migration
        and "android_hardware_step_counter" in activity_migration
    ),
    "existing iOS five-argument activity RPC remains backward compatible": (
        "p_session_id uuid" in activity_migration
        and "p_steps integer" in activity_migration
        and "'core_motion'" in activity_migration
        and "sync_activity_session_steps(uuid, text, timestamptz, timestamptz, integer)" in activity_migration
    ),
    "Android GPS route RPC uses the migration's authenticated activity-session contract": (
        "sync_activity_session_route" in base_activity_migration
        and "p_route_points jsonb" in base_activity_migration
        and "where user_id = v_user_id and session_id = p_session_id" in base_activity_migration
    ),
})

failed = [name for name, passed in checks.items() if not passed]
for name, passed in checks.items():
    print(("PASS" if passed else "FAIL") + ": " + name)
if failed:
    raise SystemExit("WalkOn safeguards missing: " + ", ".join(failed))
