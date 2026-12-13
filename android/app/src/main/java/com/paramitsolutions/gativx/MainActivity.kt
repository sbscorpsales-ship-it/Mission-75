package com.paramitsolutions.gativx

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.IntentFilter
import android.content.Intent
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.compose.setContent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Divider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.time.TimeRangeFilter
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID

private const val SUPABASE_URL = "https://crarbbsvcczwmtvxyrxo.supabase.co"
private const val SUPABASE_PUBLISHABLE_KEY = "sb_publishable_XAGRFtrWrFqJ-SfXh2WbRQ_jCcPnr-6"
private const val HEALTH_CONNECT_PROVIDER = "com.google.android.apps.healthdata"
private const val ACTION_GATIVX_APP_RESUMED = "com.paramitsolutions.gativx.APP_RESUMED"

data class GativxSession(val userId: String, val accessToken: String, val refreshToken: String)
data class DailyHealthSnapshot(val date: String, val steps: Long?, val activeEnergyKcal: Double?, val measuredAt: String)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { GativxAndroidScreen() }
    }

    override fun onResume() {
        super.onResume()
        sendBroadcast(Intent(ACTION_GATIVX_APP_RESUMED).setPackage(packageName))
    }
}

@Composable
private fun GativxAndroidScreen() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val healthPermissions = remember {
        setOf(
            HealthPermission.getReadPermission(StepsRecord::class),
            HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class)
        )
    }
    var healthClient by remember { mutableStateOf<HealthConnectClient?>(null) }
    var healthReady by remember { mutableStateOf(false) }
    var steps by remember { mutableStateOf<Long?>(null) }
    var activeEnergy by remember { mutableStateOf<Double?>(null) }
    var measuredDate by remember { mutableStateOf(LocalDate.now().toString()) }
    var measuredAt by remember { mutableStateOf<String?>(null) }
    var email by remember { mutableStateOf("") }
    var mobileNumber by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var confirmPassword by remember { mutableStateOf("") }
    var isRegistering by remember { mutableStateOf(false) }
    var selectedFeature by remember { mutableStateOf("Home / Dashboard") }
    var session by remember { mutableStateOf(SessionVault.load(context)) }
    val missionPreferences = remember { context.getSharedPreferences("gativx_member_missions", Context.MODE_PRIVATE) }
    val missionScope = session?.userId ?: "guest"
    val hydrationPreferences = remember { context.getSharedPreferences("gativx_daily_hydration", Context.MODE_PRIVATE) }
    val hydrationDay = LocalDate.now().toString()
    fun hydrationStorageKey(ownerId: String, day: String) = GativxHydrationRules.storageKey(ownerId, day)!!
    fun persistHydrationRecord(key: String, value: String, pendingRevision: String?): Boolean {
        val pendingKey = "$key:pending"
        val editor = hydrationPreferences.edit().putString(key, value)
        if (pendingRevision == null) editor.remove(pendingKey) else editor.putString(pendingKey, pendingRevision)
        return editor.commit() &&
            hydrationPreferences.getString(key, null) == value &&
            hydrationPreferences.getString(pendingKey, null) == pendingRevision
    }
    var hydrationMl by remember(missionScope, hydrationDay) {
        mutableStateOf(hydrationPreferences.getString(hydrationStorageKey(session?.userId ?: "device-only", hydrationDay), "").orEmpty())
    }
    var hydrationSyncStatus by remember(missionScope) {
        mutableStateOf(if (session == null) "Sign in to sync water intake across GATIVX." else "Loading today's water total…")
    }
    var hydrationRefreshInProgress by remember { mutableStateOf(false) }
    var memberMission by remember(missionScope) { mutableStateOf(missionPreferences.getString("mission_$missionScope", "").orEmpty()) }
    val guruPreferences = remember { context.getSharedPreferences("gativx_guru_plans", Context.MODE_PRIVATE) }
    var guruWhy by remember(missionScope) { mutableStateOf(guruPreferences.getString("why_$missionScope", "").orEmpty()) }
    var guruWhat by remember(missionScope) { mutableStateOf(guruPreferences.getString("what_$missionScope", "").orEmpty()) }
    var guruWhen by remember(missionScope) { mutableStateOf(guruPreferences.getString("when_$missionScope", "").orEmpty()) }
    var guruWhere by remember(missionScope) { mutableStateOf(guruPreferences.getString("where_$missionScope", "").orEmpty()) }
    var guruHow by remember(missionScope) { mutableStateOf(guruPreferences.getString("how_$missionScope", "").orEmpty()) }
    var guruNextAction by remember(missionScope) { mutableStateOf(guruPreferences.getString("next_$missionScope", "").orEmpty()) }
    var guruUrgent by remember(missionScope) { mutableStateOf(guruPreferences.getBoolean("urgent_$missionScope", true)) }
    var guruImportant by remember(missionScope) { mutableStateOf(guruPreferences.getBoolean("important_$missionScope", true)) }
    var busy by remember { mutableStateOf(false) }
    var status by remember { mutableStateOf("Connect Health Connect to read today's measured activity.") }
    var profileName by remember { mutableStateOf("") }
    var profileGender by remember { mutableStateOf("Prefer not to say") }
    var profileDateOfBirth by remember { mutableStateOf("") }
    var profileHeightCm by remember { mutableStateOf("") }
    var profileCurrentWeightKg by remember { mutableStateOf("") }
    var profileTargetWeightKg by remember { mutableStateOf("") }
    var profileStartingWeightKg by remember { mutableStateOf("") }
    var profileSyncStatus by remember { mutableStateOf("Sign in to load your shared member profile.") }
    var bodyMeasurementDate by remember { mutableStateOf(LocalDate.now().toString()) }
    var bodyWeightKg by remember { mutableStateOf("") }
    var bodyWaistCm by remember { mutableStateOf("") }
    var bodyNeckCm by remember { mutableStateOf("") }
    var bodyHipCm by remember { mutableStateOf("") }
    var bodyMeasurements by remember { mutableStateOf<List<GativxBodyMeasurement>>(emptyList()) }
    var bodyMeasurementStatus by remember { mutableStateOf("Sign in to load body measurements.") }
    val profilePhotoPreferences = remember { context.getSharedPreferences("gativx_member_profile_photo", Context.MODE_PRIVATE) }
    var profilePhotoPath by remember(missionScope) { mutableStateOf(profilePhotoPreferences.getString(memberProfilePhotoPreferenceKey(session?.userId), null)) }
    var profilePhotoBitmap by remember { mutableStateOf<Bitmap?>(null) }
    val profilePhotoScope = rememberCoroutineScope()
    val profilePhotoPicker = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { selectedUri ->
        if (selectedUri != null) {
            val photoOwnerId = session?.userId
            profilePhotoScope.launch {
                val savedPath = withContext(Dispatchers.IO) {
                    copyProfilePhotoIntoPrivateStorage(context, selectedUri, photoOwnerId)
                }
                if (savedPath != null) {
                    profilePhotoPreferences.edit()
                        .putString(memberProfilePhotoPreferenceKey(photoOwnerId), savedPath)
                        .apply()
                    // Do not let a picker result from a previous account overwrite the
                    // currently displayed account's photo after a rapid account switch.
                    if (session?.userId == photoOwnerId) profilePhotoPath = savedPath
                }
            }
        }
    }
    LaunchedEffect(profilePhotoPath) {
        profilePhotoBitmap = withContext(Dispatchers.IO) {
            profilePhotoPath?.let { savedPath ->
                runCatching { BitmapFactory.decodeFile(savedPath) }.getOrNull()
            }
        }
    }
    var activeWalk by remember { mutableStateOf(WalkOnStore.active(context)?.takeIf { it.ownerUserId == session?.userId }) }
    var latestWalk by remember { mutableStateOf(session?.userId?.let { WalkOnStore.completedFor(context, it).firstOrNull() } ?: if (session == null) WalkOnStore.unassigned(context).firstOrNull() else null) }
    var walkStatus by remember { mutableStateOf(WalkOnStore.status(context)) }
    var walkSyncBusy by remember { mutableStateOf(false) }
    var walkRevision by remember { mutableStateOf(0) }

    val locationPermissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestMultiplePermissions()
    ) { result ->
        val locationGranted = result[Manifest.permission.ACCESS_FINE_LOCATION] == true ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val activityGranted = Build.VERSION.SDK_INT < 29 ||
            result[Manifest.permission.ACTIVITY_RECOGNITION] == true ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.ACTIVITY_RECOGNITION) == PackageManager.PERMISSION_GRANTED
        if (locationGranted || activityGranted) {
            startWalkOnService(context)
            walkStatus = if (locationGranted) {
                "Starting GPS and hardware step tracking…"
            } else {
                "Starting hardware step-only tracking. GPS permission was not granted."
            }
        } else {
            walkStatus = "Grant precise location for GPS tracking or Activity Recognition for hardware step-only tracking."
        }
    }

    fun startWalkOn() {
        val currentSession = session ?: run {
            walkStatus = "Sign in to your GATIVX account before starting an activity."
            status = "Sign in to GATIVX before recording an activity."
            return
        }
        val existingWalk = WalkOnStore.active(context)
        if (existingWalk != null && existingWalk.ownerUserId != currentSession.userId) {
            walkStatus = "An activity belongs to another account or was recorded offline. Finish it or explicitly assign it before starting another activity."
            return
        }
        val requested = buildList {
            if (ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
                add(Manifest.permission.ACCESS_FINE_LOCATION)
                add(Manifest.permission.ACCESS_COARSE_LOCATION)
            }
            if (Build.VERSION.SDK_INT >= 29 &&
                ContextCompat.checkSelfPermission(context, Manifest.permission.ACTIVITY_RECOGNITION) != PackageManager.PERMISSION_GRANTED) {
                add(Manifest.permission.ACTIVITY_RECOGNITION)
            }
            if (Build.VERSION.SDK_INT >= 33 &&
                ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                add(Manifest.permission.POST_NOTIFICATIONS)
            }
        }
        if (requested.isEmpty()) {
            startWalkOnService(context)
            walkStatus = "Starting GPS and measured hardware step tracking…"
        } else {
            locationPermissionLauncher.launch(requested.toTypedArray())
        }
    }

    fun stopWalkOn() {
        context.startService(
            Intent(context, WalkOnLocationService::class.java).setAction(WalkOnLocationService.ACTION_STOP)
        )
        walkStatus = "Finishing and saving your activity…"
    }

    fun syncWalkOnRoutes() {
        val currentSession = session ?: run {
            walkStatus = "Sign in to back up saved activities."
            return
        }
        val pending = WalkOnStore.pendingFor(context, currentSession.userId)
        if (pending.isEmpty()) {
            walkStatus = if (WalkOnStore.unassigned(context).isNotEmpty()) {
                "Some activities were recorded while signed out. Assign them to this account explicitly before upload."
            } else {
                "All saved activities for this account are already backed up."
            }
            return
        }
        scope.launch {
            walkSyncBusy = true
            try {
                var activeSession = currentSession
                for (walk in pending) {
                    activeSession = if (walk.points.isEmpty()) SupabaseApi.syncWalkSessionSteps(context, activeSession, walk)
                    else SupabaseApi.syncWalkSessionRoute(context, activeSession, walk)
                    SessionVault.save(context, activeSession)
                    check(WalkOnStore.markSynced(context, walk.id)) {
                        "Activity reached the cloud, but local sync status could not be verified. Your saved activity is retained for a safe retry."
                    }
                }
                session = activeSession
                walkStatus = "Activity backup complete. Your GPS routes and step-only activities are in your GATIVX account."
                WalkOnStore.setStatus(context, walkStatus)
            } catch (error: Exception) {
                session = SessionVault.load(context) ?: currentSession
                walkStatus = error.message ?: "Cloud backup failed. Your encrypted local activity remains saved."
                WalkOnStore.setStatus(context, walkStatus)
            } finally {
                latestWalk = WalkOnStore.completedFor(context, currentSession.userId).firstOrNull()
                walkSyncBusy = false
            }
        }
    }

    DisposableEffect(context) {
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(receiverContext: Context?, intent: Intent?) {
                walkRevision += 1
            }
        }
        ContextCompat.registerReceiver(
            context,
            receiver,
            IntentFilter(WalkOnLocationService.ACTION_UPDATED),
            ContextCompat.RECEIVER_NOT_EXPORTED
        )
        onDispose { runCatching { context.unregisterReceiver(receiver) } }
    }

    LaunchedEffect(walkRevision, session?.userId) {
        val storedActive = WalkOnStore.active(context)
        activeWalk = storedActive?.takeIf { it.ownerUserId == session?.userId }
        latestWalk = if (session != null) {
            WalkOnStore.completedFor(context, session!!.userId).firstOrNull()
        } else {
            WalkOnStore.unassigned(context).firstOrNull()
        }
        walkStatus = WalkOnStore.status(context)
    }

    suspend fun refreshMemberProfile(userId: String) {
        val currentSession = session ?: return
        if (currentSession.userId != userId) return
        profileSyncStatus = "Loading your shared GATIVX profile…"
        try {
            val (activeSession, remote) = SupabaseApi.fetchMemberProfile(context, currentSession)
            if (session?.userId != userId) return
            SessionVault.save(context, activeSession)
            session = activeSession
            if (remote == null) {
                profileName = ""
                profileGender = "Prefer not to say"
                profileDateOfBirth = ""
                profileHeightCm = ""
                profileCurrentWeightKg = ""
                profileTargetWeightKg = ""
                profileStartingWeightKg = ""
                profileSyncStatus = "No shared profile found yet. Enter your details and save them to this account."
            } else {
                profileName = remote.displayName.orEmpty()
                profileGender = GativxMemberProfileRules.displayGender(remote.gender)
                profileDateOfBirth = remote.dateOfBirth.orEmpty()
                profileHeightCm = remote.heightCm?.toString().orEmpty()
                profileCurrentWeightKg = remote.currentWeightKg?.toString().orEmpty()
                profileTargetWeightKg = remote.targetWeightKg?.toString().orEmpty()
                profileStartingWeightKg = remote.startingWeightKg?.toString().orEmpty()
                profileSyncStatus = "Shared member profile loaded from your GATIVX account."
            }
            try {
                val (measurementSession, records) = SupabaseApi.fetchBodyMeasurements(context, activeSession)
                if (session?.userId != userId) return
                SessionVault.save(context, measurementSession)
                session = measurementSession
                bodyMeasurements = records
                bodyMeasurementStatus = if (records.isEmpty()) "No body measurements recorded yet." else "History loaded from your GATIVX account."
            } catch (measurementError: Exception) {
                if (session?.userId == userId) {
                    bodyMeasurements = emptyList()
                    bodyMeasurementStatus = measurementError.message ?: "Body measurement history is unavailable."
                }
            }
        } catch (error: Exception) {
            if (session?.userId == userId) {
                profileSyncStatus = error.message ?: "Could not load the shared member profile. Retry when connected."
            }
        }
    }

    suspend fun refreshDailyHydration(userId: String) {
        if (hydrationRefreshInProgress) return
        val currentSession = session?.takeIf { it.userId == userId } ?: return
        hydrationRefreshInProgress = true
        val day = LocalDate.now().toString()
        val key = hydrationStorageKey(userId, day)
        val pendingKey = "$key:pending"
        val localValue = hydrationPreferences.getString(key, null)
        val pendingRevision = hydrationPreferences.getString(pendingKey, null)
        try {
            val (activeSession, remoteValue) = SupabaseApi.fetchDailyWaterIntake(context, currentSession, day)
            if (session?.userId != userId) return
            SessionVault.save(context, activeSession)
            session = activeSession
            if (pendingRevision != null && localValue != null) {
                val localTotal = GativxHydrationRules.parseDailyMillilitres(localValue)
                    ?: throw IllegalStateException("The queued water total is invalid and was preserved for review.")
                val syncedSession = SupabaseApi.syncDailyWaterIntake(context, activeSession, day, localTotal)
                if (session?.userId != userId) return
                SessionVault.save(context, syncedSession)
                session = syncedSession
                val currentValue = hydrationPreferences.getString(key, null)
                val currentRevision = hydrationPreferences.getString(pendingKey, null)
                if (GativxHydrationRules.mayAcknowledge(pendingRevision, currentRevision) && currentValue == localValue &&
                    !persistHydrationRecord(key, localTotal.toString(), pendingRevision = null)) {
                    throw IllegalStateException("The cloud value was saved, but the local retry queue could not be verified.")
                }
                if (currentValue == localValue && GativxHydrationRules.mayAcknowledge(pendingRevision, currentRevision)) {
                    hydrationMl = localTotal.toString()
                    hydrationSyncStatus = "Queued water total synced to your GATIVX account."
                } else {
                    hydrationSyncStatus = "An earlier total synced; your newer water total remains queued."
                }
            } else if (remoteValue != null) {
                if (hydrationPreferences.getString(key, null) == localValue &&
                    hydrationPreferences.getString(pendingKey, null) == null) {
                    persistHydrationRecord(key, remoteValue.toString(), pendingRevision = null)
                    hydrationMl = remoteValue.toString()
                    hydrationSyncStatus = "Today's water total loaded from your GATIVX account."
                } else {
                    hydrationSyncStatus = "A newer water total is saved on this phone and is waiting to sync."
                }
            } else if (localValue != null) {
                val localTotal = GativxHydrationRules.parseDailyMillilitres(localValue)
                    ?: throw IllegalStateException("The saved water total is invalid and was preserved for review.")
                if (hydrationPreferences.getString(key, null) != localValue ||
                    hydrationPreferences.getString(pendingKey, null) != null) {
                    hydrationSyncStatus = "A newer water total is saved on this phone and is waiting to sync."
                    return
                }
                val revision = UUID.randomUUID().toString()
                if (!persistHydrationRecord(key, localValue, pendingRevision = revision)) {
                    throw IllegalStateException("The local retry copy could not be verified; no cloud write was attempted.")
                }
                val syncedSession = SupabaseApi.syncDailyWaterIntake(context, activeSession, day, localTotal)
                if (session?.userId != userId) return
                SessionVault.save(context, syncedSession)
                session = syncedSession
                if (!GativxHydrationRules.mayAcknowledge(revision, hydrationPreferences.getString(pendingKey, null)) ||
                    hydrationPreferences.getString(key, null) != localValue) {
                    hydrationSyncStatus = "An earlier total synced; your newer water total remains queued."
                    return
                }
                if (!persistHydrationRecord(key, localTotal.toString(), pendingRevision = null)) {
                    throw IllegalStateException("The cloud value was saved, but the local retry queue could not be verified.")
                }
                hydrationMl = localTotal.toString()
                hydrationSyncStatus = "Saved water total synced to your GATIVX account."
            } else {
                hydrationMl = ""
                hydrationSyncStatus = "No water total has been recorded today."
            }
        } catch (error: Exception) {
            if (session?.userId == userId) {
                hydrationMl = localValue.orEmpty()
                hydrationSyncStatus = if (localValue != null) {
                    "Water total is saved on this phone; cloud sync is pending. Tap Save & sync to retry."
                } else {
                    error.message ?: "Could not load water intake. Retry when connected."
                }
            }
        } finally {
            hydrationRefreshInProgress = false
        }
    }

    fun saveDailyHydration(text: String) {
        val total = GativxHydrationRules.parseDailyMillilitres(text)
        if (total == null) {
            hydrationSyncStatus = "Enter a whole-number total between 0 and 20,000 ml."
            return
        }
        val day = LocalDate.now().toString()
        val currentSession = session
        val ownerId = currentSession?.userId ?: "device-only"
        val key = hydrationStorageKey(ownerId, day)
        val pendingKey = "$key:pending"
        val revision = if (currentSession != null) UUID.randomUUID().toString() else null
        if (!persistHydrationRecord(key, total.toString(), pendingRevision = revision)) {
            hydrationSyncStatus = "The water total could not be saved and verified on this device; no cloud write was sent."
            return
        }
        hydrationMl = total.toString()
        if (currentSession == null) {
            hydrationSyncStatus = "Saved on this device. Sign in to sync it across GATIVX."
            return
        }
        hydrationSyncStatus = "Saved locally; syncing to your GATIVX account…"
        scope.launch {
            try {
                val activeSession = SupabaseApi.syncDailyWaterIntake(context, currentSession, day, total)
                if (session?.userId != currentSession.userId) return@launch
                SessionVault.save(context, activeSession)
                session = activeSession
                val currentRevision = hydrationPreferences.getString(pendingKey, null)
                val currentValue = hydrationPreferences.getString(key, null)
                if (!GativxHydrationRules.mayAcknowledge(revision, currentRevision) || currentValue != total.toString()) {
                    hydrationSyncStatus = "An earlier total synced; your newer water total remains queued."
                    return@launch
                }
                if (!persistHydrationRecord(key, total.toString(), pendingRevision = null)) {
                    hydrationSyncStatus = "The cloud total was saved, but local sync status could not be verified. A safe retry remains queued."
                    return@launch
                }
                hydrationSyncStatus = "Water total saved and synced with your GATIVX account."
            } catch (_: Exception) {
                if (session?.userId == currentSession.userId) {
                    hydrationSyncStatus = "Water total is saved on this phone; cloud sync is pending. Tap Save & sync to retry."
                }
            }
        }
    }

    DisposableEffect(session?.userId) {
        val ownerId = session?.userId
        val connectivity = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        var observedOffline = connectivity?.activeNetwork == null
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onLost(network: Network) {
                observedOffline = true
            }

            override fun onAvailable(network: Network) {
                if (observedOffline && ownerId != null) {
                    observedOffline = false
                    scope.launch {
                        if (session?.userId == ownerId) refreshDailyHydration(ownerId)
                    }
                }
            }
        }
        if (connectivity != null && ownerId != null) {
            runCatching {
                connectivity.registerNetworkCallback(
                    NetworkRequest.Builder().addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET).build(),
                    callback
                )
            }
        }
        onDispose {
            if (connectivity != null && ownerId != null) {
                runCatching { connectivity.unregisterNetworkCallback(callback) }
            }
        }
    }

    fun saveMemberProfile() {
        val currentSession = session ?: run {
            profileSyncStatus = "Sign in before saving your shared member profile."
            return
        }
        fun parseOptionalNumber(value: String, label: String): Double? {
            if (value.isBlank()) return null
            val parsed = value.trim().toDoubleOrNull()
            if (parsed == null) profileSyncStatus = "Enter a valid numeric value for $label."
            return parsed
        }
        val height = parseOptionalNumber(profileHeightCm, "height") ?: if (profileHeightCm.isBlank()) null else return
        val currentWeight = parseOptionalNumber(profileCurrentWeightKg, "current weight") ?: if (profileCurrentWeightKg.isBlank()) null else return
        val targetWeight = parseOptionalNumber(profileTargetWeightKg, "target weight") ?: if (profileTargetWeightKg.isBlank()) null else return
        val startingWeight = parseOptionalNumber(profileStartingWeightKg, "starting weight") ?: if (profileStartingWeightKg.isBlank()) null else return
        val profile = GativxMemberProfile(
            displayName = profileName.trim().takeIf { it.isNotEmpty() },
            gender = profileGender,
            dateOfBirth = profileDateOfBirth.trim().takeIf { it.isNotEmpty() },
            heightCm = height,
            currentWeightKg = currentWeight,
            targetWeightKg = targetWeight,
            startingWeightKg = startingWeight
        )
        GativxMemberProfileRules.validationError(profile)?.let {
            profileSyncStatus = it
            return
        }
        scope.launch {
            busy = true
            profileSyncStatus = "Saving your profile to the shared GATIVX account…"
            try {
                val activeSession = SupabaseApi.saveMemberProfile(context, currentSession, profile)
                if (session?.userId != currentSession.userId) return@launch
                SessionVault.save(context, activeSession)
                session = activeSession
                profileSyncStatus = "Member profile saved. Your other GATIVX devices can now load these details."
            } catch (error: Exception) {
                if (session?.userId == currentSession.userId) {
                    profileSyncStatus = error.message ?: "Profile sync failed. Your entered details remain on this screen."
                }
            } finally {
                busy = false
            }
        }
    }

    fun saveBodyMeasurement() {
        val currentSession = session ?: run { bodyMeasurementStatus = "Sign in before saving body measurements."; return }
        fun parseOptional(value: String, label: String): Double? {
            if (value.isBlank()) return null
            return value.trim().toDoubleOrNull()?.takeIf { it.isFinite() } ?: run {
                bodyMeasurementStatus = "Enter a valid number for $label."
                return null
            }
        }
        val weight = parseOptional(bodyWeightKg, "weight") ?: if (bodyWeightKg.isBlank()) null else return
        val waist = parseOptional(bodyWaistCm, "waist") ?: if (bodyWaistCm.isBlank()) null else return
        val neck = parseOptional(bodyNeckCm, "neck") ?: if (bodyNeckCm.isBlank()) null else return
        val hip = parseOptional(bodyHipCm, "hip") ?: if (bodyHipCm.isBlank()) null else return
        if (listOf(weight, waist, neck, hip).all { it == null }) {
            bodyMeasurementStatus = "Enter at least one measurement."
            return
        }
        val record = GativxBodyMeasurement("", bodyMeasurementDate, weight, waist, neck, hip)
        scope.launch {
            busy = true
            bodyMeasurementStatus = "Saving body measurements to your shared GATIVX account…"
            try {
                var activeSession = SupabaseApi.saveBodyMeasurement(context, currentSession, record)
                SessionVault.save(context, activeSession)
                if (session?.userId != currentSession.userId) return@launch
                session = activeSession
                val refreshed = SupabaseApi.fetchBodyMeasurements(context, activeSession)
                activeSession = refreshed.first
                SessionVault.save(context, activeSession)
                session = activeSession
                bodyMeasurements = refreshed.second
                bodyMeasurementStatus = "Saved and synced with your GATIVX account."
            } catch (error: Exception) {
                if (session?.userId == currentSession.userId) bodyMeasurementStatus = error.message ?: "Body measurement sync failed. Retry when online."
            } finally {
                busy = false
            }
        }
    }

    LaunchedEffect(session?.userId) {
        val userId = session?.userId
        bodyMeasurements = emptyList()
        bodyWeightKg = ""
        bodyWaistCm = ""
        bodyNeckCm = ""
        bodyHipCm = ""
        bodyMeasurementDate = LocalDate.now().toString()
        bodyMeasurementStatus = if (userId == null) "Sign in to load body measurements." else "Loading body measurements…"
        if (userId == null) {
            hydrationMl = hydrationPreferences.getString(hydrationStorageKey("device-only", LocalDate.now().toString()), "").orEmpty()
            hydrationSyncStatus = "Sign in to sync water intake across GATIVX."
            profileName = ""
            profileGender = "Prefer not to say"
            profileDateOfBirth = ""
            profileHeightCm = ""
            profileCurrentWeightKg = ""
            profileTargetWeightKg = ""
            profileStartingWeightKg = ""
            profileSyncStatus = "Sign in to load your shared member profile."
            return@LaunchedEffect
        }
        hydrationSyncStatus = "Loading today's water total…"
        refreshDailyHydration(userId)
        refreshMemberProfile(userId)
        if (WalkOnStore.pendingFor(context, userId).isNotEmpty()) {
            syncWalkOnRoutes()
        }
    }

    suspend fun refreshHealthData() {
        val client = healthClient ?: return
        val granted = client.permissionController.getGrantedPermissions()
        val canReadSteps = HealthPermission.getReadPermission(StepsRecord::class) in granted
        val canReadEnergy = HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class) in granted
        if (!canReadSteps && !canReadEnergy) {
            healthReady = false
            status = "No Health Connect read permission is enabled. Grant Steps or Active Calories to continue."
            return
        }
        val zone = ZoneId.systemDefault()
        val today = LocalDate.now(zone)
        val start = today.atStartOfDay(zone).toInstant()
        val end = today.plusDays(1).atStartOfDay(zone).toInstant()
        steps = if (canReadSteps) {
            val response = client.aggregate(
                AggregateRequest(metrics = setOf(StepsRecord.COUNT_TOTAL), timeRangeFilter = TimeRangeFilter.between(start, end))
            )
            response[StepsRecord.COUNT_TOTAL]
        } else null
        activeEnergy = if (canReadEnergy) {
            val response = client.aggregate(
                AggregateRequest(metrics = setOf(ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL), timeRangeFilter = TimeRangeFilter.between(start, end))
            )
            response[ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL]?.inKilocalories
        } else null
        measuredDate = today.toString()
        measuredAt = Instant.now().toString()
        healthReady = true
        status = when {
            steps == null && activeEnergy == null -> "Health Connect is connected, but it has no measured values for the permitted data types today."
            !canReadSteps || !canReadEnergy -> "Partial Health Connect access. Available measured values were refreshed; denied metrics remain unknown."
            else -> "Measured Health Connect data refreshed. No estimates have been added."
        }

        // A successful device read should not require a second manual button press
        // to reach the signed-in member's private GATIVX account.
        val currentSession = session
        if (currentSession != null && (steps != null || activeEnergy != null)) {
            val snapshot = DailyHealthSnapshot(
                measuredDate,
                steps,
                activeEnergy,
                measuredAt ?: Instant.now().toString()
            )
            try {
                val refreshedSession = SupabaseApi.syncDaily(context, currentSession, snapshot)
                SessionVault.save(context, refreshedSession)
                session = refreshedSession
                status += " Cloud backup complete for $measuredDate."
            } catch (error: Exception) {
                session = SessionVault.load(context) ?: currentSession
                status += " Cloud sync pending: ${error.message ?: "your measured data remains on this device"}."
            }
        }
    }

    // Reconnect silently on launch when the member previously granted Health Connect access.
    // No permission dialog is ever started from this automatic path.
    LaunchedEffect(Unit) {
        val sdkStatus = HealthConnectClient.getSdkStatus(context, HEALTH_CONNECT_PROVIDER)
        if (sdkStatus == HealthConnectClient.SDK_AVAILABLE) {
            try {
                val client = HealthConnectClient.getOrCreate(context)
                val granted = client.permissionController.getGrantedPermissions()
                if (healthPermissions.any { it in granted }) {
                    healthClient = client
                    refreshHealthData()
                }
            } catch (error: Exception) {
                status = error.message ?: "Could not reconnect to Health Connect."
            }
        }
    }

    // Refresh measured aggregates whenever the app returns to the foreground.
    // This never launches a permission prompt: it only reads permissions already granted.
    DisposableEffect(context, healthClient) {
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(receiverContext: Context?, intent: Intent?) {
                if (healthClient != null) {
                    scope.launch {
                        try { refreshHealthData() }
                        catch (error: Exception) {
                            status = error.message ?: "Could not refresh Health Connect data."
                        }
                    }
                }
            }
        }
        ContextCompat.registerReceiver(context, receiver, IntentFilter(ACTION_GATIVX_APP_RESUMED), ContextCompat.RECEIVER_NOT_EXPORTED)
        onDispose { runCatching { context.unregisterReceiver(receiver) } }
    }
    val permissionLauncher = rememberLauncherForActivityResult(
        contract = PermissionController.createRequestPermissionResultContract()
    ) { granted ->
        if (granted.any { it in healthPermissions }) {
            scope.launch {
                busy = true
                try { refreshHealthData() }
                catch (error: Exception) { status = error.message ?: "Could not read Health Connect data." }
                finally { busy = false }
            }
        } else {
            healthReady = false
            status = "Health Connect read access was denied. You can review permissions and try again."
        }
    }

    fun connectHealthConnect() {
        val sdkStatus = HealthConnectClient.getSdkStatus(context, HEALTH_CONNECT_PROVIDER)
        when (sdkStatus) {
            HealthConnectClient.SDK_UNAVAILABLE -> {
                status = "Health Connect is unavailable on this device. Install or enable Health Connect, then retry."
                healthReady = false
            }
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> {
                status = "Please update Health Connect from Google Play, then retry."
                healthReady = false
            }
            else -> try {
                val client = HealthConnectClient.getOrCreate(context)
                healthClient = client
                scope.launch {
                    busy = true
                    try {
                        val granted = client.permissionController.getGrantedPermissions()
                        val missingPermissions = healthPermissions - granted
                        if (missingPermissions.isEmpty()) refreshHealthData()
                        else permissionLauncher.launch(missingPermissions)
                    } catch (error: Exception) {
                        status = error.message ?: "Could not connect to Health Connect."
                    } finally { busy = false }
                }
            } catch (error: Exception) {
                status = error.message ?: "Could not open Health Connect."
                healthReady = false
            }
        }
    }

    fun register() {
        val cleanEmail = email.trim()
        val cleanMobile = GativxRegistrationRules.normalizeMobile(mobileNumber)
        val contactError = GativxRegistrationRules.validationError(cleanEmail, mobileNumber)
        if (contactError != null || cleanMobile == null) {
            status = contactError ?: "Enter a valid mobile number."
            return
        }
        if (password.length < 8) {
            status = "Choose a password with at least 8 characters."
            return
        }
        if (password != confirmPassword) {
            status = "Your passwords do not match. Please check and try again."
            return
        }
        scope.launch {
            busy = true
            try {
                val createdSession = SupabaseApi.signUp(cleanEmail, password, cleanMobile)
                password = ""
                confirmPassword = ""
                if (createdSession != null) {
                    SessionVault.save(context, createdSession)
                    session = createdSession
                    isRegistering = false
                    status = "Welcome to GATIVX! Your account is created and you are signed in securely."
                } else {
                    isRegistering = false
                    status = "Account request received. Check your email and confirm your address, then return here and sign in."
                }
            } catch (error: Exception) {
                status = error.message ?: "Could not create your GATIVX account. Please try again."
            } finally { busy = false }
        }
    }

    fun signIn() {
        if (email.isBlank() || password.isBlank()) {
            status = "Enter your email and password to sign in."
            return
        }
        scope.launch {
            busy = true
            try {
                val signedIn = SupabaseApi.signIn(email.trim(), password)
                SessionVault.save(context, signedIn)
                session = signedIn
                password = ""
                status = "Signed in securely. Your session is encrypted on this device."
            } catch (error: Exception) {
                status = error.message ?: "Sign-in failed. Check your details and try again."
            } finally { busy = false }
        }
    }

    fun syncToCloud() {
        val currentSession = session
        if (currentSession == null) {
            status = "Sign in before syncing your health readings."
            return
        }
        if (!healthReady || (steps == null && activeEnergy == null)) {
            status = "Refresh measured Health Connect data before syncing. Unknown values will remain empty."
            return
        }
        val snapshot = DailyHealthSnapshot(measuredDate, steps, activeEnergy, measuredAt ?: Instant.now().toString())
        scope.launch {
            busy = true
            try {
                val refreshedSession = SupabaseApi.syncDaily(context, currentSession, snapshot)
                SessionVault.save(context, refreshedSession)
                session = refreshedSession
                status = "Cloud backup complete for $measuredDate. Measured values only."
            } catch (error: Exception) {
                session = SessionVault.load(context) ?: currentSession
                status = error.message ?: "Cloud sync failed. Your Health Connect data remains on this device."
            } finally { busy = false }
        }
    }

    GativxFourteenScreen(
        selectedPage = selectedFeature,
        onSelectPage = { selectedFeature = it },
        memberName = profileName,
        memberMission = memberMission,
        onMemberMission = { value -> memberMission = value; missionPreferences.edit().putString("mission_$missionScope", value).apply() },
        profileGender = profileGender,
        onProfileGender = { profileGender = it },
        signedIn = session != null,
        steps = steps,
        activeKcal = activeEnergy,
        hydrationMl = hydrationMl,
        hydrationStatus = hydrationSyncStatus,
        onHydrationChange = { hydrationMl = it },
        onSaveHydration = { saveDailyHydration(it) },
        healthStatus = status,
        onConnectHealth = { connectHealthConnect() },
        activeWalk = activeWalk,
        latestWalk = latestWalk,
        walkStatus = walkStatus,
        onStartWalk = { startWalkOn() },
        onStopWalk = { stopWalkOn() },
        onSyncWalks = { syncWalkOnRoutes() },
        walkSyncBusy = walkSyncBusy,
        profileStatus = profileSyncStatus,
        onRefreshProfile = { session?.userId?.let { id -> scope.launch { refreshMemberProfile(id) } } },
        onSaveProfile = { saveMemberProfile() },
        profileName = profileName,
        onProfileName = { profileName = it },
        profileWeight = profileCurrentWeightKg,
        onProfileWeight = { profileCurrentWeightKg = it },
        profileTarget = profileTargetWeightKg,
        onProfileTarget = { profileTargetWeightKg = it },
        accountStatus = if (session != null) "Signed in · account session active" else "Not signed in · sign in or create your GATIVX account",
        isBusy = busy,
        isRegistering = isRegistering,
        onToggleRegistration = { isRegistering = !isRegistering; password = ""; confirmPassword = ""; status = if (isRegistering) "Enter your details to create your account." else "Sign in with your existing account." },
        onSignInOut = {
            val activeSession = session
            if (activeSession != null) {
                scope.launch {
                    busy = true
                    try { SupabaseApi.signOut(activeSession) }
                    catch (_: Exception) { status = "Signed out locally; server revocation could not be confirmed." }
                    finally { SessionVault.clear(context); session = null; busy = false }
                }
            } else {
                status = "Sign-in is available in the account access panel below."
            }
        },
        onRegister = { registerEmail, registerMobile, registerPassword, registerConfirmation ->
            email = registerEmail
            mobileNumber = registerMobile
            password = registerPassword
            confirmPassword = registerConfirmation
            register()
        },
        onSignIn = { loginEmail, loginPassword ->
            if (loginEmail.isBlank() || loginPassword.isBlank()) {
                status = "Enter your email and password."
            } else {
                scope.launch {
                    busy = true
                    try {
                        val signedIn = SupabaseApi.signIn(loginEmail, loginPassword)
                        SessionVault.save(context, signedIn)
                        session = signedIn
                        status = "Signed in securely."
                        password = ""
                    } catch (error: Exception) {
                        status = error.message ?: "Sign-in failed. Check your credentials."
                    } finally { busy = false }
                }
            }
        }
    )
    return

    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
            onPrimary = Color(0xFF0B1115),
            secondary = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
            onSecondary = Color(GativxAndroidPalette.INPUT_BACKGROUND_ARGB),
            background = Color(0xFF0B1115),
            onBackground = Color(GativxAndroidPalette.PRIMARY_TEXT_ARGB),
            surface = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB),
            onSurface = Color(GativxAndroidPalette.PRIMARY_TEXT_ARGB),
            surfaceVariant = Color(0xFF24323B),
            onSurfaceVariant = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
            outline = Color(GativxAndroidPalette.INPUT_BORDER_ARGB),
            outlineVariant = Color(0xFF60717F),
            error = Color(0xFFFF6B6B)
        )
    ) {
        Surface(Modifier.fillMaxSize(), color = Color(0xFF0B1115)) {
            Column(
                modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                if (selectedFeature == "Home") {
                    Card(
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(22.dp),
                        colors = CardDefaults.cardColors(containerColor = Color(0xFF17252D))
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(16.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(14.dp)
                        ) {
                            Box(
                                modifier = Modifier.size(68.dp).clip(CircleShape)
                                    .background(Color(0xFF263B43))
                                    .border(2.dp, Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), CircleShape)
                                    .clickable { profilePhotoPicker.launch("image/*") },
                                contentAlignment = Alignment.Center
                            ) {
                                val photo = profilePhotoBitmap
                                if (photo != null) {
                                    Image(
                                        bitmap = photo.asImageBitmap(),
                                        contentDescription = "Member profile photo",
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize().clip(CircleShape)
                                    )
                                } else {
                                    Text(
                                        profileName.trim().firstOrNull()?.uppercase() ?: "＋",
                                        color = Color.White,
                                        fontSize = 26.sp,
                                        fontWeight = FontWeight.Black
                                    )
                                }
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                Text("GATIVX™", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontSize = 25.sp, fontWeight = FontWeight.Black)
                                Text("YOUR GOAL. YOUR PURPOSE. YOUR GATI.", color = Color.White, fontSize = 8.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1)
                                Text("${profileName.trim().takeIf { it.isNotEmpty() } ?: "Welcome back"} 👋", color = Color.White, fontSize = 17.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                                Text("Every step moves you closer to your purpose.", color = Color(0xFFD5E0E3), fontSize = 10.sp)
                                Text("TAP PHOTO TO ADD OR CHANGE", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontSize = 8.sp, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }

                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf("Home", "Activity", "Mission", "Guru", "Profile").forEach { feature ->
                        Button(
                            onClick = { selectedFeature = feature },
                            modifier = Modifier.weight(1f),
                            contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 4.dp, vertical = 10.dp),
                            colors = ButtonDefaults.buttonColors(
                                containerColor = if (selectedFeature == feature) Color(GativxAndroidPalette.BRAND_ORANGE_ARGB) else Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB),
                                contentColor = if (selectedFeature == feature) Color(0xFF0B1115) else Color(GativxAndroidPalette.PRIMARY_TEXT_ARGB)
                            )
                        ) { Text(feature, fontSize = 10.sp, fontWeight = FontWeight.Bold) }
                    }
                }
                when (selectedFeature) {
                    "Guru" -> Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text("GATI GURU", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Black, fontSize = 19.sp)
                            Text("Connect your goal to its purpose, then turn it into one practical next action.", color = Color.White, fontSize = 12.sp)
                            OutlinedTextField(value = guruWhy, onValueChange = { guruWhy = it; guruPreferences.edit().putString("why_$missionScope", it).apply() }, label = { Text("WHY does this matter to you?") }, minLines = 2, modifier = Modifier.fillMaxWidth(), colors = gativxOutlinedTextFieldColors())
                            OutlinedTextField(value = guruWhat, onValueChange = { guruWhat = it; guruPreferences.edit().putString("what_$missionScope", it).apply() }, label = { Text("WHAT outcome do you want?") }, minLines = 2, modifier = Modifier.fillMaxWidth(), colors = gativxOutlinedTextFieldColors())
                            OutlinedTextField(value = guruWhen, onValueChange = { guruWhen = it; guruPreferences.edit().putString("when_$missionScope", it).apply() }, label = { Text("WHEN will you take action?") }, singleLine = true, modifier = Modifier.fillMaxWidth(), colors = gativxOutlinedTextFieldColors())
                            OutlinedTextField(value = guruWhere, onValueChange = { guruWhere = it; guruPreferences.edit().putString("where_$missionScope", it).apply() }, label = { Text("WHERE will it happen?") }, singleLine = true, modifier = Modifier.fillMaxWidth(), colors = gativxOutlinedTextFieldColors())
                            OutlinedTextField(value = guruHow, onValueChange = { guruHow = it; guruPreferences.edit().putString("how_$missionScope", it).apply() }, label = { Text("HOW will you begin?") }, minLines = 2, modifier = Modifier.fillMaxWidth(), colors = gativxOutlinedTextFieldColors())
                            Divider(color = Color(0xFF34434B))
                            Text("PRIORITISE YOUR ACTION", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Button(onClick = { guruUrgent = !guruUrgent; guruPreferences.edit().putBoolean("urgent_$missionScope", guruUrgent).apply() }, modifier = Modifier.weight(1f), colors = ButtonDefaults.buttonColors(containerColor = if (guruUrgent) Color(GativxAndroidPalette.BRAND_ORANGE_ARGB) else Color(0xFF34434B))) { Text(if (guruUrgent) "URGENT" else "NOT URGENT", fontSize = 10.sp) }
                                Button(onClick = { guruImportant = !guruImportant; guruPreferences.edit().putBoolean("important_$missionScope", guruImportant).apply() }, modifier = Modifier.weight(1f), colors = ButtonDefaults.buttonColors(containerColor = if (guruImportant) Color(GativxAndroidPalette.BRAND_LIME_ARGB) else Color(0xFF34434B), contentColor = if (guruImportant) Color(0xFF101820) else Color.White)) { Text(if (guruImportant) "IMPORTANT" else "NOT IMPORTANT", fontSize = 10.sp) }
                            }
                            val priorityAdvice = when {
                                guruUrgent && guruImportant -> "DO FIRST · Give this your next focused block."
                                guruImportant && !guruUrgent -> "SCHEDULE · Protect time for this before it becomes urgent."
                                guruUrgent && !guruImportant -> "SIMPLIFY · Handle briefly or seek help; protect your priorities."
                                else -> "LATER · Defer or remove if it does not support your purpose."
                            }
                            Text(priorityAdvice, color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 11.sp)
                            OutlinedTextField(value = guruNextAction, onValueChange = { guruNextAction = it; guruPreferences.edit().putString("next_$missionScope", it).apply() }, label = { Text("ONE SMALL NEXT ACTION") }, minLines = 2, modifier = Modifier.fillMaxWidth(), colors = gativxOutlinedTextFieldColors())
                            Text("Your Guru planning notes are saved on this device for this signed-in profile. This is a guided planner, not an AI conversation yet.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                        }
                    }
                    "Mission" -> Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            Text("MY MISSION", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 18.sp)
                            Text("YOUR PURPOSE. YOUR PACE.", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                            Text("Your mission is personal. Write it in your own words; fitness measurements and targets stay separate.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 13.sp)
                            OutlinedTextField(
                                value = memberMission,
                                onValueChange = { value -> memberMission = value; missionPreferences.edit().putString("mission_$missionScope", value).apply() },
                                label = { Text("What is your mission?") },
                                placeholder = { Text("e.g. Build confidence, improve fitness, learn a skill…") },
                                singleLine = false,
                                minLines = 3,
                                modifier = Modifier.fillMaxWidth(),
                                colors = gativxOutlinedTextFieldColors()
                            )
                            Text(if (profileTargetWeightKg.isNotBlank()) "MEASURABLE TARGET · ${profileTargetWeightKg} kg" else "Measurable targets are optional and remain separate from your mission.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                        }
                    }
                    "Profile" -> Text("Your shared profile and account details are below.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                    "Activity" -> Text("Your GPS walks and route history.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                    else -> Text("MOVE. GROW. EXCEL.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
                if (selectedFeature == "Home") Text("YOUR DAILY MOVEMENT", color = Color.White, fontSize = 22.sp, fontWeight = FontWeight.Bold)
                if (selectedFeature == "Home") {
                    Card(
                        modifier = Modifier.fillMaxWidth().clickable { selectedFeature = "Guru" },
                        shape = RoundedCornerShape(16.dp),
                        colors = CardDefaults.cardColors(containerColor = Color(0xFF29241D))
                    ) {
                        Row(Modifier.fillMaxWidth().padding(14.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text("GATI GURU", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontWeight = FontWeight.Black, fontSize = 13.sp)
                                Text("Reconnect with your WHY. Choose one next action.", color = Color.White, fontSize = 11.sp)
                            }
                            Text("OPEN  →", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 10.sp)
                        }
                    }
                }

                if (selectedFeature == "Home") {
                Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("TODAY'S MEASURED ACTIVITY", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        Text(measuredDate, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            MetricTile("STEPS", steps?.toString() ?: "—", Modifier.weight(1f))
                            MetricTile("ACTIVE ENERGY", activeEnergy?.let { "${it.toInt()} kcal" } ?: "—", Modifier.weight(1f))
                        }
                        Button(
                            onClick = { connectHealthConnect() },
                            enabled = !busy,
                            modifier = Modifier.fillMaxWidth(),
                            colors = ButtonDefaults.buttonColors(containerColor = Color(GativxAndroidPalette.BRAND_LIME_ARGB), contentColor = Color(0xFF111820))
                        ) { Text("Connect / refresh Health Connect", fontWeight = FontWeight.Bold) }
                        Text(
                            if (healthReady) "SOURCE: HEALTH CONNECT · AGGREGATED" else "SOURCE: NOT CONNECTED",
                            color = if (healthReady) Color(GativxAndroidPalette.BRAND_LIME_ARGB) else Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
                }


                if (selectedFeature == "Activity") {
                Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("GPS + STEP ACTIVITY TRACKING", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        val foreignActiveWalk = WalkOnStore.active(context) != null && activeWalk == null
                        if (foreignActiveWalk) {
                            Text("An activity from another account or an offline session is active. Its route details are hidden here.", color = Color(0xFFFFC66D), fontSize = 12.sp)
                            Button(onClick = { stopWalkOn() }, enabled = !busy && !walkSyncBusy, modifier = Modifier.fillMaxWidth()) {
                                Text("Finish active device route")
                            }
                        } else if (activeWalk != null) {
                            Text("ACTIVE WALK · %.2f km · %d GPS points · %d measured steps".format(activeWalk!!.distanceMeters / 1000.0, activeWalk!!.points.size, activeWalk!!.sessionSteps), color = Color.White, fontWeight = FontWeight.Bold)
                            OutlinedButton(
                                onClick = { startWalkOn() },
                                enabled = session != null && !busy && !walkSyncBusy,
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Text(if (session != null) "Resume GPS tracking" else "Sign in to resume GPS tracking")
                            }
                            Button(onClick = { stopWalkOn() }, enabled = !busy && !walkSyncBusy, modifier = Modifier.fillMaxWidth()) {
                                Text("Finish & save activity")
                            }
                        } else {
                            Text("Record a GPS route or a hardware step-only activity while your screen is locked. Precise location is used for route points; Activity Recognition enables measured steps.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                            Button(
                                onClick = { startWalkOn() },
                                enabled = session != null && !busy && !walkSyncBusy,
                                modifier = Modifier.fillMaxWidth(),
                                colors = ButtonDefaults.buttonColors(containerColor = Color(GativxAndroidPalette.BRAND_LIME_ARGB), contentColor = Color(0xFF111820))
                            ) { Text(if (session != null) "Start activity" else "Sign in to start an activity", fontWeight = FontWeight.Bold) }
                        }
                        val routePreviewPoints = activeWalk?.points?.takeIf { it.isNotEmpty() }
                            ?: latestWalk?.points?.takeIf { it.isNotEmpty() }
                        if (routePreviewPoints != null) {
                            WalkOnRoutePreview(routePreviewPoints)
                            Text("GPS route trace preview · not a street map", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                        }
                        latestWalk?.let { walk ->
                            Text(
                                (if (walk.points.isEmpty()) "Last step activity" else "Last GPS route") + " · %.2f km · %d seconds · %d measured steps".format(walk.distanceMeters / 1000.0, walk.durationSeconds, walk.sessionSteps),
                                color = Color.White,
                                fontSize = 12.sp
                            )
                            Text(
                                if (walk.synced) "CLOUD BACKUP · COMPLETE" else "SAVED ON DEVICE · BACKUP PENDING",
                                color = if (walk.synced) Color(GativxAndroidPalette.BRAND_LIME_ARGB) else Color(0xFFFFC66D),
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                        val pendingWalkCount = session?.userId?.let { WalkOnStore.pendingFor(context, it).size } ?: 0
                        val unassignedWalkCount = WalkOnStore.unassigned(context).size
                        if (session != null && unassignedWalkCount > 0) {
                            Button(
                                onClick = {
                                    val userId = session?.userId
                                    if (userId != null) {
                                        if (WalkOnStore.assignUnowned(context, userId)) {
                                            walkStatus = WalkOnStore.status(context)
                                            syncWalkOnRoutes()
                                        } else {
                                            walkStatus = WalkOnStore.status(context)
                                        }
                                    }
                                },
                                enabled = !busy && !walkSyncBusy && activeWalk == null && !foreignActiveWalk,
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Text("Assign offline activities to this account ($unassignedWalkCount)")
                            }
                        } else if (session == null && unassignedWalkCount > 0) {
                            Text("$unassignedWalkCount device-only activity/activities saved while signed out. Sign in to choose an account before uploading.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
                        }
                        if (pendingWalkCount > 0) {
                            Button(
                                onClick = { syncWalkOnRoutes() },
                                enabled = session != null && !busy && !walkSyncBusy && activeWalk == null && !foreignActiveWalk,
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Text(if (walkSyncBusy) "Backing up activities…" else "Sync saved activities ($pendingWalkCount)")
                            }
                        }
                        Text(walkStatus, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
                    }
                }
                }


                Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text("PRIVATE CLOUD BACKUP", color = Color.White, fontWeight = FontWeight.Bold)
                        if (session == null) {
                            Text(
                                if (isRegistering) "Create your free GATIVX account to keep your walks and measured activity backed up privately."
                                else "Sign in to access your private GATIVX cloud backup, or create a free account to get started.",
                                color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                                fontSize = 12.sp
                            )
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = email, onValueChange = { email = it }, label = { Text("Email") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            if (isRegistering) {
                                OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = mobileNumber, onValueChange = { mobileNumber = it }, label = { Text("Mobile number (include country code)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            }
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = password, onValueChange = { password = it }, label = { Text(if (isRegistering) "Create password (8+ characters)" else "Password") }, visualTransformation = PasswordVisualTransformation(), singleLine = true, modifier = Modifier.fillMaxWidth())
                            if (isRegistering) {
                                OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = confirmPassword, onValueChange = { confirmPassword = it }, label = { Text("Confirm password") }, visualTransformation = PasswordVisualTransformation(), singleLine = true, modifier = Modifier.fillMaxWidth())
                                Button(onClick = { register() }, enabled = !busy, modifier = Modifier.fillMaxWidth()) {
                                    Text(if (busy) "Creating account…" else "Create GATIVX Account")
                                }
                                TextButtonCompat(
                                    text = "Already have an account? Sign in",
                                    enabled = !busy,
                                    onClick = { isRegistering = false; password = ""; confirmPassword = "" }
                                )
                            } else {
                                Button(onClick = { signIn() }, enabled = !busy, modifier = Modifier.fillMaxWidth()) { Text(if (busy) "Signing in…" else "Sign in to GATIVX") }
                                TextButtonCompat(
                                    text = "New to GATIVX? Create a free account",
                                    enabled = !busy,
                                    onClick = { isRegistering = true; password = ""; confirmPassword = "" }
                                )
                            }
                        } else {
                            Text("Signed in · ${session?.userId?.take(8)}…", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB))
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                Button(onClick = { syncToCloud() }, enabled = !busy && healthReady) { Text("Sync measured data") }
                                Button(
                                    onClick = {
                                        val activeSession = session
                                        scope.launch {
                                            busy = true
                                            try {
                                                if (activeSession != null) SupabaseApi.signOut(activeSession)
                                                status = "Signed out. Health readings remain on this device."
                                            } catch (_: Exception) {
                                                status = "Signed out on this device. Server revocation could not be confirmed."
                                            } finally {
                                                SessionVault.clear(context)
                                                session = null
                                                busy = false
                                            }
                                        }
                                    },
                                    enabled = !busy && !walkSyncBusy && WalkOnStore.active(context) == null
                                ) { Text("Sign out") }
                            }
                        }
                    }
                }

                if (session != null && selectedFeature == "Profile") {
                    Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text("SHARED MEMBER PROFILE", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileName, onValueChange = { profileName = it }, label = { Text("Full name") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileGender, onValueChange = { profileGender = it }, label = { Text("Gender: Female, Male, Non-binary, Self-described or Prefer not to say") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileDateOfBirth,
                                onValueChange = { profileDateOfBirth = it },
                                label = { Text("Date of birth (YYYY-MM-DD)") },
                                singleLine = true,
                                modifier = Modifier.fillMaxWidth()
                            )
                            GativxMemberProfileRules.ageFromDateOfBirth(profileDateOfBirth)?.let { age ->
                                Text("Age: $age years", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                            }
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileHeightCm, onValueChange = { profileHeightCm = it }, label = { Text("Height (cm)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileCurrentWeightKg, onValueChange = { profileCurrentWeightKg = it }, label = { Text("Current weight (kg)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            Text("BODY MEASUREMENTS & HISTORY", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = bodyMeasurementDate, onValueChange = { bodyMeasurementDate = it }, label = { Text("Measurement date (YYYY-MM-DD)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = bodyWeightKg, onValueChange = { bodyWeightKg = it }, label = { Text("Weight on this date (kg)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = bodyWaistCm, onValueChange = { bodyWaistCm = it }, label = { Text("Waist at navel (cm)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = bodyNeckCm, onValueChange = { bodyNeckCm = it }, label = { Text("Neck (cm)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = bodyHipCm, onValueChange = { bodyHipCm = it }, label = { Text("Hip (cm; female formula)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            Button(onClick = { saveBodyMeasurement() }, enabled = !busy && session != null, modifier = Modifier.fillMaxWidth()) {
                                Text(if (busy) "Saving…" else "Save body measurements")
                            }
                            Text(bodyMeasurementStatus, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
                            bodyMeasurements.take(12).forEach { record ->
                                val metrics = GativxBodyComposition.calculate(
                                    profileHeightCm.toDoubleOrNull(), record.weightKg, record.waistCm,
                                    record.neckCm, record.hipCm, profileGender
                                )
                                val values = listOfNotNull(
                                    metrics.bmi?.let { "BMI %.1f".format(it) },
                                    metrics.bodyFatPercent?.let { "%.1f%% fat".format(it) },
                                    metrics.fatMassKg?.let { "%.1f kg fat mass".format(it) },
                                    metrics.leanMassKg?.let { "%.1f kg lean".format(it) },
                                    metrics.waistToHeightRatio?.let { "WHtR %.2f".format(it) },
                                    metrics.waistToHipRatio?.let { "WHR %.2f".format(it) }
                                )
                                Text("${record.measuredOn} · ${values.ifEmpty { listOf("Estimates unavailable; add profile height/sex and required measurements") }.joinToString(" · ")}", color = Color.White, fontSize = 11.sp)
                            }
                            Text("Body-fat values use the US Navy circumference estimate and are not clinical measurements.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileTargetWeightKg, onValueChange = { profileTargetWeightKg = it }, label = { Text("Target weight (kg)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileStartingWeightKg, onValueChange = { profileStartingWeightKg = it }, label = { Text("Starting weight (kg)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                Button(onClick = { session?.userId?.let { userId -> scope.launch { refreshMemberProfile(userId) } } }, enabled = !busy) {
                                    Text("Refresh profile")
                                }
                                Button(onClick = { saveMemberProfile() }, enabled = !busy) {
                                    Text(if (busy) "Saving…" else "Save & sync")
                                }
                            }
                            Text(profileSyncStatus, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
                            Text("Date of birth and profile measurements are shared through your GATIVX account. Health readings remain sourced from Health Connect.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                        }
                    }
                }

                Column(Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 20.dp), horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("GOAL | ACTION | TRANSFORMATION | IMPROVEMENT | VITALITY | EXCELLENCE", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 7.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                    Text("Param IT Solutions™, Belgaum", color = Color.White, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                }

                Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                    Column(Modifier.padding(16.dp)) {
                        Text("STATUS", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        Spacer(Modifier.height(8.dp))
                        Text(status, color = Color.White, fontSize = 14.sp)
                        Text("GATIVX reads aggregated Health Connect totals to reduce duplicate-source counting. It does not estimate missing steps or calories.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
                        Text("Your session is encrypted with Android Keystore and can be revoked when you sign out.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
                    }
                }
            }
        }
    }
}

private fun copyProfilePhotoIntoPrivateStorage(context: Context, source: Uri, userId: String?): String? {
    val scopedName = memberProfilePhotoStorageFileName(userId)
    val destination = File(context.filesDir, scopedName)
    val temporary = File(context.filesDir, "$scopedName.tmp")
    return runCatching {
        context.contentResolver.openInputStream(source)?.use { input ->
            temporary.outputStream().use { output -> input.copyTo(output) }
        } ?: return null
        if (!temporary.isFile || temporary.length() !in 1..8_388_608L) {
            temporary.delete()
            return null
        }
        if (!temporary.renameTo(destination)) {
            temporary.delete()
            return null
        }
        destination.absolutePath
    }.getOrNull()
}

private fun startWalkOnService(context: Context) {
    val intent = Intent(context, WalkOnLocationService::class.java).setAction(WalkOnLocationService.ACTION_START)
    ContextCompat.startForegroundService(context, intent)
}

@Composable
private fun WalkOnRoutePreview(points: List<WalkOnPoint>) {
    Canvas(
        modifier = Modifier
            .fillMaxWidth()
            .height(132.dp)
            .background(Color(0xFF0D171D), RoundedCornerShape(12.dp))
    ) {
        if (points.isEmpty()) return@Canvas
        val minLatitude = points.minOf { it.latitude }
        val maxLatitude = points.maxOf { it.latitude }
        val minLongitude = points.minOf { it.longitude }
        val maxLongitude = points.maxOf { it.longitude }
        val latitudeRange = (maxLatitude - minLatitude).coerceAtLeast(0.000001)
        val longitudeRange = (maxLongitude - minLongitude).coerceAtLeast(0.000001)
        val inset = 12.dp.toPx()
        val drawWidth = (size.width - inset * 2).coerceAtLeast(1f)
        val drawHeight = (size.height - inset * 2).coerceAtLeast(1f)
        fun position(point: WalkOnPoint): Offset = Offset(
            inset + ((point.longitude - minLongitude) / longitudeRange).toFloat() * drawWidth,
            inset + ((maxLatitude - point.latitude) / latitudeRange).toFloat() * drawHeight
        )
        if (points.size == 1) {
            // Show the first reliable fix immediately; do not hide the map
            // until a second point arrives.
            drawCircle(
                color = Color(GativxAndroidPalette.BRAND_LIME_ARGB),
                radius = 6.dp.toPx(),
                center = position(points.first())
            )
        }
        for (index in 1 until points.size) {
            if (points[index].breakBefore) continue
            drawLine(
                color = Color(GativxAndroidPalette.BRAND_LIME_ARGB),
                start = position(points[index - 1]),
                end = position(points[index]),
                strokeWidth = 4.dp.toPx(),
                cap = StrokeCap.Round
            )
        }
    }
}

@Composable
private fun FeatureHubTile(
    name: String,
    status: String,
    selected: Boolean,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    val active = status == "Available"
    Card(
        modifier = modifier.clickable(onClick = onClick),
        colors = CardDefaults.cardColors(
            containerColor = if (selected) Color(0xFF344329) else Color(0xFF0D171D)
        ),
        shape = RoundedCornerShape(12.dp)
    ) {
        Column(
            Modifier.fillMaxWidth().padding(vertical = 12.dp, horizontal = 5.dp),
            verticalArrangement = Arrangement.spacedBy(5.dp)
        ) {
            Text(name, color = Color.White, fontSize = 11.sp, fontWeight = FontWeight.Bold, modifier = Modifier.fillMaxWidth())
            Text(
                status.uppercase(),
                color = if (active) Color(GativxAndroidPalette.BRAND_LIME_ARGB) else Color(0xFFFFC66D),
                fontSize = 8.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
}

@Composable
private fun TextButtonCompat(text: String, enabled: Boolean, onClick: () -> Unit) {
    TextButton(onClick = onClick, enabled = enabled, modifier = Modifier.fillMaxWidth()) {
        Text(text, color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontSize = 12.sp)
    }
}

@Composable
private fun gativxOutlinedTextFieldColors() = OutlinedTextFieldDefaults.colors(
    focusedTextColor = Color(GativxAndroidPalette.PRIMARY_TEXT_ARGB),
    unfocusedTextColor = Color(GativxAndroidPalette.PRIMARY_TEXT_ARGB),
    disabledTextColor = Color(0xFFB7C1CB),
    focusedContainerColor = Color(GativxAndroidPalette.INPUT_BACKGROUND_ARGB),
    unfocusedContainerColor = Color(GativxAndroidPalette.INPUT_BACKGROUND_ARGB),
    disabledContainerColor = Color(GativxAndroidPalette.INPUT_BACKGROUND_ARGB),
    cursorColor = Color(GativxAndroidPalette.BRAND_LIME_ARGB),
    focusedBorderColor = Color(GativxAndroidPalette.BRAND_LIME_ARGB),
    unfocusedBorderColor = Color(GativxAndroidPalette.INPUT_BORDER_ARGB),
    disabledBorderColor = Color(0xFF60717F),
    errorBorderColor = Color(0xFFFF6B6B),
    focusedLabelColor = Color(GativxAndroidPalette.BRAND_LIME_ARGB),
    unfocusedLabelColor = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
    disabledLabelColor = Color(0xFFB7C1CB),
    errorLabelColor = Color(0xFFFF8A8A),
    focusedPlaceholderColor = Color(0xFFB7C1CB),
    unfocusedPlaceholderColor = Color(0xFFB7C1CB)
)

@Composable
private fun MetricTile(label: String, value: String, modifier: Modifier = Modifier) {
    Card(modifier = modifier, colors = CardDefaults.cardColors(containerColor = Color(0xFF0D171D))) {
        Column(Modifier.padding(12.dp)) {
            Text(label, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp, fontWeight = FontWeight.Bold)
            Text(value, color = Color.White, fontSize = 20.sp, fontWeight = FontWeight.Bold)
        }
    }
}

internal object SupabaseApi {
    private const val TIMEOUT_MS = 15_000

    suspend fun signUp(email: String, password: String, mobileNumber: String): GativxSession? = withContext(Dispatchers.IO) {
        val metadata = JSONObject().put("mobile_number", mobileNumber)
        val response = request("POST", "/auth/v1/signup", null,
            JSONObject().put("email", email).put("password", password).put("data", metadata).toString())
        if (response.first !in 200..299) throw IllegalStateException(parseError(response.second, "Account creation failed."))
        val json = JSONObject(response.second)
        val user = json.optJSONObject("user") ?: json
        val accessToken = json.optString("access_token")
        val refreshToken = json.optString("refresh_token")
        if (accessToken.isNotBlank() && refreshToken.isNotBlank() && user.has("id")) {
            GativxSession(user.getString("id"), accessToken, refreshToken)
        } else {
            null
        }
    }

    suspend fun signIn(email: String, password: String): GativxSession = withContext(Dispatchers.IO) {
        val response = request("POST", "/auth/v1/token?grant_type=password", null,
            JSONObject().put("email", email).put("password", password).toString())
        if (response.first !in 200..299) throw IllegalStateException(parseError(response.second, "Sign-in failed."))
        val json = JSONObject(response.second)
        GativxSession(json.getJSONObject("user").getString("id"), json.getString("access_token"), json.getString("refresh_token"))
    }

    suspend fun signOut(session: GativxSession) = withContext(Dispatchers.IO) {
        val response = request("POST", "/auth/v1/logout?scope=local", session.accessToken, "")
        if (response.first !in 200..299 && response.first != 401) {
            throw IllegalStateException(parseError(response.second, "Could not revoke the server session."))
        }
    }

    suspend fun fetchDailyWaterIntake(
        context: Context,
        session: GativxSession,
        localDay: String
    ): Pair<GativxSession, Int?> = withContext(Dispatchers.IO) {
        require(GativxHydrationRules.storageKey(session.userId, localDay) != null) { "Choose a valid local calendar date." }
        var activeSession = session
        val path = "/rest/v1/daily_logs?select=water_ml&user_id=eq.${session.userId}&log_date=eq.$localDay&limit=1"
        var response = request("GET", path, activeSession.accessToken, "")
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            response = request("GET", path, activeSession.accessToken, "")
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Could not load today's water total."))
        }
        val row = JSONArray(response.second).optJSONObject(0)
        val raw = row?.takeUnless { it.isNull("water_ml") }?.opt("water_ml")
        val total = when (raw) {
            is Number -> raw.toInt().takeIf { it in 0..GativxHydrationRules.MAX_DAILY_MILLILITRES }
            else -> null
        }
        activeSession to total
    }

    suspend fun syncDailyWaterIntake(
        context: Context,
        session: GativxSession,
        localDay: String,
        millilitres: Int
    ): GativxSession = withContext(Dispatchers.IO) {
        require(GativxHydrationRules.storageKey(session.userId, localDay) != null) { "Choose a valid local calendar date." }
        require(millilitres in 0..GativxHydrationRules.MAX_DAILY_MILLILITRES) { "Water intake must be between 0 and 20,000 ml." }
        val body = JSONObject()
            .put("user_id", session.userId)
            .put("log_date", localDay)
            .put("water_ml", millilitres)
            .put("updated_at", Instant.now().toString())
        var activeSession = session
        var response = request("POST", "/rest/v1/daily_logs?on_conflict=user_id,log_date", activeSession.accessToken, body.toString(), true)
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            response = request("POST", "/rest/v1/daily_logs?on_conflict=user_id,log_date", activeSession.accessToken, body.toString(), true)
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Water total could not be synced; its local retry copy was preserved."))
        }
        activeSession
    }

    suspend fun fetchMemberProfile(context: Context, session: GativxSession): Pair<GativxSession, GativxMemberProfile?> = withContext(Dispatchers.IO) {
        val path = "/rest/v1/profiles?select=display_name,date_of_birth,gender,height_cm,current_weight_kg,target_weight_kg,starting_weight_kg&id=eq.${session.userId}"
        var activeSession = session
        var response = request("GET", path, activeSession.accessToken, "")
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("GET", path, activeSession.accessToken, "")
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Could not load your shared member profile."))
        }
        val row = JSONArray(response.second).optJSONObject(0)
        val profile = row?.let { profileRow ->
            fun optionalText(key: String): String? = profileRow.optString(key).takeIf { value -> value.isNotBlank() && value != "null" }
            fun optionalNumber(key: String): Double? {
                if (!profileRow.has(key) || profileRow.isNull(key)) return null
                return profileRow.optDouble(key).takeIf { value -> value.isFinite() }
            }
            GativxMemberProfile(
                displayName = optionalText("display_name"),
                dateOfBirth = optionalText("date_of_birth"),
                gender = optionalText("gender"),
                heightCm = optionalNumber("height_cm"),
                currentWeightKg = optionalNumber("current_weight_kg"),
                targetWeightKg = optionalNumber("target_weight_kg"),
                startingWeightKg = optionalNumber("starting_weight_kg")
            )
        }
        activeSession to profile
    }

    suspend fun fetchBodyMeasurements(context: Context, session: GativxSession): Pair<GativxSession, List<GativxBodyMeasurement>> = withContext(Dispatchers.IO) {
        val path = "/rest/v1/body_measurements?select=id,measured_on,weight_kg,waist_cm,neck_cm,hip_cm&user_id=eq.${session.userId}&order=measured_on.desc&limit=365"
        var activeSession = session
        var response = request("GET", path, activeSession.accessToken, "")
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("GET", path, activeSession.accessToken, "")
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Could not load your body measurement history."))
        }
        val rows = JSONArray(response.second)
        val records = (0 until rows.length()).mapNotNull { index ->
            val row = rows.optJSONObject(index) ?: return@mapNotNull null
            fun optionalNumber(key: String): Double? = if (row.isNull(key)) null else row.optDouble(key).takeIf { it.isFinite() }
            val date = row.optString("measured_on").takeIf { it.matches(Regex("\\d{4}-\\d{2}-\\d{2}")) } ?: return@mapNotNull null
            GativxBodyMeasurement(row.optString("id"), date, optionalNumber("weight_kg"), optionalNumber("waist_cm"), optionalNumber("neck_cm"), optionalNumber("hip_cm"))
        }
        activeSession to records
    }

    suspend fun saveBodyMeasurement(context: Context, session: GativxSession, record: GativxBodyMeasurement): GativxSession = withContext(Dispatchers.IO) {
        require(record.measuredOn.matches(Regex("\\d{4}-\\d{2}-\\d{2}")) && record.measuredOn <= LocalDate.now().toString()) { "Choose a valid measurement date that is today or earlier." }
        fun valid(value: Double?, low: Double, high: Double) = value == null || (value.isFinite() && value in low..high)
        require(listOf(record.weightKg, record.waistCm, record.neckCm, record.hipCm).any { it != null }) { "Enter at least one body measurement." }
        require(valid(record.weightKg,25.0,400.0) && valid(record.waistCm,30.0,250.0) && valid(record.neckCm,20.0,100.0) && valid(record.hipCm,40.0,250.0)) { "Check measurement values and accepted ranges." }
        val body = JSONObject().put("user_id", session.userId).put("measured_on", record.measuredOn).put("source", "manual")
        record.weightKg?.let { body.put("weight_kg", it) }
        record.waistCm?.let { body.put("waist_cm", it) }
        record.neckCm?.let { body.put("neck_cm", it) }
        record.hipCm?.let { body.put("hip_cm", it) }
        var activeSession = session
        var response = request("POST", "/rest/v1/body_measurements", activeSession.accessToken, body.toString())
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("POST", "/rest/v1/body_measurements", activeSession.accessToken, body.toString())
        }
        if (response.first !in 200..299) {
            val fallback = if (response.second.contains("duplicate", true) || response.second.contains("unique", true)) "A measurement already exists for that date. Choose another date." else "Could not save your body measurements."
            throw IllegalStateException(parseError(response.second, fallback))
        }
        activeSession
    }

    suspend fun saveMemberProfile(
        context: Context,
        session: GativxSession,
        profile: GativxMemberProfile
    ): GativxSession = withContext(Dispatchers.IO) {
        GativxMemberProfileRules.validationError(profile)?.let { throw IllegalArgumentException(it) }
        val body = JSONObject()
            .put("id", session.userId)
            .put("gender", GativxMemberProfileRules.databaseGender(profile.gender ?: "Prefer not to say"))
            .put("updated_at", Instant.now().toString())
        // Nullable profile fields are sent explicitly as JSON null when cleared;
        // otherwise an old value silently reappears on the next profile reload.
        body.put("display_name", profile.displayName?.trim()?.takeIf { it.isNotEmpty() } ?: JSONObject.NULL)
        body.put("date_of_birth", profile.dateOfBirth?.takeIf { it.isNotBlank() } ?: JSONObject.NULL)
        body.put("height_cm", profile.heightCm ?: JSONObject.NULL)
        body.put("current_weight_kg", profile.currentWeightKg ?: JSONObject.NULL)
        // target_weight_kg is NOT NULL in the live schema; preserve its existing value when blank.
        profile.targetWeightKg?.let { body.put("target_weight_kg", it) }
        body.put("starting_weight_kg", profile.startingWeightKg ?: JSONObject.NULL)

        var activeSession = session
        var response = request("POST", "/rest/v1/profiles?on_conflict=id", activeSession.accessToken, body.toString(), true)
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("POST", "/rest/v1/profiles?on_conflict=id", activeSession.accessToken, body.toString(), true)
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Could not save your shared member profile."))
        }
        activeSession
    }

    private suspend fun postActivityRpc(
        context: Context,
        session: GativxSession,
        functionName: String,
        body: JSONObject
    ): GativxSession = withContext(Dispatchers.IO) {
        var activeSession = session
        var response = request("POST", "/rest/v1/rpc/$functionName", activeSession.accessToken, body.toString())
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("POST", "/rest/v1/rpc/$functionName", activeSession.accessToken, body.toString())
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "$functionName cloud sync failed."))
        }
        activeSession
    }

    suspend fun syncWalkSessionSteps(context: Context, session: GativxSession, walk: WalkOnSession): GativxSession {
        require(walk.ownerUserId == session.userId) { "This step activity belongs to a different account." }
        require(walk.points.isEmpty() && walk.sessionSteps > 0) { "Only a measured step-only activity can use this sync operation." }
        require(walk.finishedAt != null) { "This step activity is not finished yet." }
        val body = JSONObject()
            .put("p_session_id", walk.id)
            .put("p_activity", walk.activity)
            .put("p_started_at", walk.startedAt)
            .put("p_finished_at", walk.finishedAt)
            .put("p_duration_seconds", walk.durationSeconds.coerceIn(0, 86_400).toInt())
            .put("p_steps", walk.sessionSteps.coerceIn(0, Int.MAX_VALUE.toLong()).toInt())
        return postActivityRpc(context, session, "sync_activity_session_steps", body)
    }

    suspend fun syncWalkSessionRoute(context: Context, session: GativxSession, walk: WalkOnSession): GativxSession {
        require(walk.ownerUserId == session.userId) { "This GPS route belongs to a different account." }
        require(walk.points.size >= 2) { "This GPS route has fewer than two reliable GPS points." }
        require(walk.finishedAt != null) { "This GPS route is not finished yet." }
        val cloudPoints = if (walk.points.size > 20_000) {
            (0 until 20_000).map { index -> walk.points[index * (walk.points.size - 1) / 19_999] }
        } else walk.points
        val route = JSONArray()
        cloudPoints.forEach { point ->
            route.put(JSONObject()
                .put("latitude", point.latitude)
                .put("longitude", point.longitude)
                .put("timestamp", point.timestampMillis)
                .put("accuracy", point.accuracyMeters)
                .put("breakBefore", point.breakBefore))
        }
        val stepsBody = JSONObject()
            .put("p_session_id", walk.id)
            .put("p_activity", walk.activity)
            .put("p_started_at", walk.startedAt)
            .put("p_finished_at", walk.finishedAt)
            .put("p_duration_seconds", walk.durationSeconds.coerceIn(0, 86_400).toInt())
            .put("p_steps", walk.sessionSteps.coerceIn(0, Int.MAX_VALUE.toLong()).toInt())
        val withSteps = postActivityRpc(context, session, "sync_activity_session_steps", stepsBody)
        val routeBody = JSONObject().put("p_session_id", walk.id).put("p_route_points", route)
        return postActivityRpc(context, withSteps, "sync_activity_session_route", routeBody)
    }

    suspend fun syncDaily(context: Context, session: GativxSession, snapshot: DailyHealthSnapshot): GativxSession = withContext(Dispatchers.IO) {
        var activeSession = session
        val lookupPath = "/rest/v1/daily_logs?select=steps,steps_source,steps_updated_at,active_energy_kcal,active_energy_source,active_energy_updated_at&user_id=eq.${session.userId}&log_date=eq.${snapshot.date}"
        var lookup = request("GET", lookupPath, activeSession.accessToken, "")
        if (lookup.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            lookup = request("GET", lookupPath, activeSession.accessToken, "")
        }
        if (lookup.first !in 200..299) throw IllegalStateException(parseError(lookup.second, "Could not compare existing daily measurements."))
        val remote = JSONArray(lookup.second).optJSONObject(0)
        val localMeasuredAt = parseTimestamp(snapshot.measuredAt)
        val remoteStepsSource = remote?.optString("steps_source")?.takeIf { it.isNotBlank() }
        val remoteStepsAt = parseTimestamp(remote?.optString("steps_updated_at"))
        val remoteHasSteps = remote != null && !remote.isNull("steps")
        // Health Connect may refresh only its own previous value or an empty field.
        // Preserve manual, Apple Health, GPS/legacy and unknown-provenance values.
        val preserveRemoteSteps = remoteHasSteps && remoteStepsSource != "health_connect" ||
            (remoteStepsSource == "health_connect" && remoteStepsAt.isAfter(localMeasuredAt))
        val remoteEnergySource = remote?.optString("active_energy_source")?.takeIf { it.isNotBlank() }
        val remoteEnergyAt = parseTimestamp(remote?.optString("active_energy_updated_at"))
        val remoteHasEnergy = remote != null && !remote.isNull("active_energy_kcal")
        // Keep energy from another source (including legacy rows) intact.
        val preserveRemoteEnergy = remoteHasEnergy && remoteEnergySource != "health_connect" ||
            (remoteEnergySource == "health_connect" && remoteEnergyAt.isAfter(localMeasuredAt))

        val row = JSONObject().put("user_id", session.userId).put("log_date", snapshot.date)
        if (snapshot.steps != null && !preserveRemoteSteps) {
            row.put("steps", snapshot.steps)
                .put("steps_source", "health_connect")
                .put("steps_updated_at", snapshot.measuredAt)
        }
        if (snapshot.activeEnergyKcal != null && !preserveRemoteEnergy) {
            row.put("active_energy_kcal", snapshot.activeEnergyKcal.toInt())
                .put("active_energy_source", "health_connect")
                .put("active_energy_updated_at", snapshot.measuredAt)
        }
        if (row.length() <= 2) return@withContext activeSession

        val payload = JSONArray().put(row).toString()
        var response = request("POST", "/rest/v1/daily_logs?on_conflict=user_id,log_date", activeSession.accessToken, payload, true)
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("POST", "/rest/v1/daily_logs?on_conflict=user_id,log_date", activeSession.accessToken, payload, true)
        }
        if (response.first !in 200..299) throw IllegalStateException(parseError(response.second, "Cloud sync failed."))
        activeSession
    }

    private fun parseTimestamp(value: String?): Instant = try {
        if (value.isNullOrBlank()) Instant.MIN else Instant.parse(value)
    } catch (_: Exception) {
        Instant.MIN
    }

    private suspend fun refresh(session: GativxSession): GativxSession = withContext(Dispatchers.IO) {
        val response = request("POST", "/auth/v1/token?grant_type=refresh_token", null,
            JSONObject().put("refresh_token", session.refreshToken).toString())
        if (response.first !in 200..299) throw IllegalStateException(parseError(response.second, "Your session expired. Sign in again."))
        val json = JSONObject(response.second)
        GativxSession(json.getJSONObject("user").getString("id"), json.getString("access_token"), json.getString("refresh_token"))
    }

    private fun request(method: String, path: String, bearer: String?, body: String, preferMerge: Boolean = false): Pair<Int, String> {
        val connection = (URL(SUPABASE_URL + path).openConnection() as HttpURLConnection).apply {
            requestMethod = method
            connectTimeout = TIMEOUT_MS
            readTimeout = TIMEOUT_MS
            doOutput = body.isNotEmpty()
            setRequestProperty("apikey", SUPABASE_PUBLISHABLE_KEY)
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("Accept", "application/json")
            if (bearer != null) setRequestProperty("Authorization", "Bearer $bearer")
            if (preferMerge) setRequestProperty("Prefer", "resolution=merge-duplicates,return=minimal")
        }
        return try {
            if (body.isNotEmpty()) connection.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            val code = connection.responseCode
            val stream = if (code in 200..299) connection.inputStream else connection.errorStream
            val response = stream?.bufferedReader()?.use { it.readText() } ?: ""
            code to response
        } finally { connection.disconnect() }
    }

    private fun parseError(body: String, fallback: String): String = try {
        val json = JSONObject(body)
        json.optString("msg").ifBlank {
            json.optString("message").ifBlank { json.optString("error_description").ifBlank { fallback } }
        }
    } catch (_: Exception) { fallback }
}
