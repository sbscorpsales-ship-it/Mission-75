package com.paramitsolutions.gativx

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.IntentFilter
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.content.pm.PackageManager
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
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.material3.Switch
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.graphics.asImageBitmap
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
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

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
    var selectedFeature by remember { mutableStateOf("Home") }
    var discoverReturnFeature by remember { mutableStateOf("Home") }
    val appearancePreferences = remember(context) { context.getSharedPreferences("gativx_appearance", Context.MODE_PRIVATE) }
    var isDayMode by remember { mutableStateOf(appearancePreferences.getBoolean("day_mode", false)) }
    var session by remember { mutableStateOf(SessionVault.load(context)) }
    val profilePhotoPreferences = remember(context) { context.getSharedPreferences("gativx_member_photos", Context.MODE_PRIVATE) }
    val profilePhotoScope = session?.userId ?: "guest"
    var profilePhotoUri by remember(profilePhotoScope) {
        mutableStateOf(profilePhotoPreferences.getString("photo_$profilePhotoScope", null))
    }
    val profilePhotoPicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            runCatching {
                context.contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
            }
            profilePhotoPreferences.edit().putString("photo_$profilePhotoScope", uri.toString()).apply()
            profilePhotoUri = uri.toString()
        }
    }
    val profilePhotoBitmap = remember(profilePhotoUri) {
        profilePhotoUri?.let { raw ->
            runCatching {
                context.contentResolver.openInputStream(Uri.parse(raw))?.use { BitmapFactory.decodeStream(it) }
            }.getOrNull()
        }
    }
    val missionPreferences = remember { context.getSharedPreferences("gativx_member_missions", Context.MODE_PRIVATE) }
    val missionScope = session?.userId ?: "guest"
    var memberMission by remember(missionScope) { mutableStateOf(missionPreferences.getString("mission_$missionScope", "").orEmpty()) }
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
    var activeWalk by remember { mutableStateOf(WalkOnStore.active(context)?.takeIf { it.ownerUserId == session?.userId }) }
    var latestWalk by remember { mutableStateOf(session?.userId?.let { WalkOnStore.completedFor(context, it).firstOrNull() } ?: if (session == null) WalkOnStore.unassigned(context).firstOrNull() else null) }
    var walkStatus by remember { mutableStateOf(WalkOnStore.status(context)) }
    var walkSyncBusy by remember { mutableStateOf(false) }
    var walkRevision by remember { mutableStateOf(0) }

    val locationPermissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestMultiplePermissions()
    ) { result ->
        if (result[Manifest.permission.ACCESS_FINE_LOCATION] == true) {
            startWalkOnService(context)
            walkStatus = "Starting WalkOn GPS tracking…"
        } else {
            walkStatus = "Precise location permission is required for reliable WalkOn route recording."
        }
    }

    fun startWalkOn() {
        val existingWalk = WalkOnStore.active(context)
        if (existingWalk != null && existingWalk.ownerUserId != session?.userId) {
            walkStatus = "A WalkOn route belongs to another account or was recorded offline. Finish or explicitly assign it before starting a new route."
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
            walkStatus = "Starting WalkOn GPS and measured step tracking…"
        } else {
            locationPermissionLauncher.launch(requested.toTypedArray())
        }
    }

    fun stopWalkOn() {
        context.startService(
            Intent(context, WalkOnLocationService::class.java).setAction(WalkOnLocationService.ACTION_STOP)
        )
        walkStatus = "Finishing and saving your WalkOn route…"
    }

    fun syncWalkOnRoutes() {
        val currentSession = session ?: run {
            walkStatus = "Sign in to back up saved WalkOn routes."
            return
        }
        val pending = WalkOnStore.pendingFor(context, currentSession.userId)
        if (pending.isEmpty()) {
            walkStatus = if (WalkOnStore.unassigned(context).isNotEmpty()) {
                "Some routes were recorded while signed out. Assign them to this account explicitly before upload."
            } else {
                "All saved WalkOn routes for this account are already backed up."
            }
            return
        }
        scope.launch {
            walkSyncBusy = true
            try {
                var activeSession = currentSession
                for (walk in pending) {
                    activeSession = SupabaseApi.syncWalkSessionRoute(context, activeSession, walk)
                    SessionVault.save(context, activeSession)
                    check(WalkOnStore.markSynced(context, walk.id)) {
                        "Route reached the cloud, but local sync status could not be verified. Your saved route is retained for a safe retry."
                    }
                }
                session = activeSession
                walkStatus = "WalkOn route backup complete. Your GPS history is in your GATIVX account."
                WalkOnStore.setStatus(context, walkStatus)
            } catch (error: Exception) {
                session = SessionVault.load(context) ?: currentSession
                walkStatus = error.message ?: "WalkOn cloud backup failed. Your encrypted local route remains saved."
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
        } catch (error: Exception) {
            if (session?.userId == userId) {
                profileSyncStatus = error.message ?: "Could not load the shared member profile. Retry when connected."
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

    LaunchedEffect(session?.userId) {
        val userId = session?.userId
        if (userId == null) {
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

    val pageBackground = if (isDayMode) Color(0xFFFFF8F2) else Color(0xFF0B1115)
    val cardBackground = if (isDayMode) Color(0xFFFFFFFF) else Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB)
    val primaryText = if (isDayMode) Color(0xFF17232A) else Color(GativxAndroidPalette.PRIMARY_TEXT_ARGB)
    val secondaryText = if (isDayMode) Color(0xFF52616B) else Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB)
    val inputBorder = if (isDayMode) Color(0xFF6B7A83) else Color(GativxAndroidPalette.INPUT_BORDER_ARGB)
    val brandOrange = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB)

    MaterialTheme(
        colorScheme = if (isDayMode) lightColorScheme(
            primary = brandOrange, onPrimary = Color(0xFF1A120C),
            secondary = brandOrange, onSecondary = primaryText,
            background = pageBackground, onBackground = primaryText,
            surface = cardBackground, onSurface = primaryText,
            surfaceVariant = Color(0xFFF1EAE3), onSurfaceVariant = secondaryText,
            outline = inputBorder, error = Color(0xFFB3261E)
        ) else darkColorScheme(
            primary = brandOrange, onPrimary = Color(0xFF1A120C),
            secondary = brandOrange, onSecondary = Color(0xFF101820),
            background = pageBackground, onBackground = primaryText,
            surface = cardBackground, onSurface = primaryText,
            surfaceVariant = Color(0xFF24323B), onSurfaceVariant = secondaryText,
            outline = inputBorder, outlineVariant = Color(0xFF60717F),
            error = Color(0xFFFF6B6B)
        )
    ) {
        Surface(Modifier.fillMaxSize(), color = pageBackground) {
            Column(Modifier.fillMaxSize()) {
            Column(
                modifier = Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(20.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                Row(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = androidx.compose.ui.Alignment.CenterVertically
                ) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text("GATIVX™", color = brandOrange, fontSize = 29.sp, fontWeight = FontWeight.Black)
                        Text("GOAL | ACTION | TRACK | IMPROVE | VITALITY | eXCEL", color = secondaryText, fontSize = 7.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                        Text("Param IT Solutions™, Belgaum", color = primaryText, fontSize = 10.sp, fontWeight = FontWeight.SemiBold)
                    }
                    Text("🔔", modifier = Modifier.clickable { status = "Your GATIVX daily summary is shown below." }.padding(5.dp), fontSize = 21.sp)
                    androidx.compose.foundation.layout.Box(
                        Modifier.size(44.dp).clip(CircleShape)
                            .border(2.dp, brandOrange, CircleShape)
                            .clickable { profilePhotoPicker.launch(arrayOf("image/*")) },
                        contentAlignment = androidx.compose.ui.Alignment.Center
                    ) {
                        if (profilePhotoBitmap != null) {
                            Image(
                                bitmap = profilePhotoBitmap.asImageBitmap(),
                                contentDescription = "Your profile photo. Tap to change.",
                                modifier = Modifier.fillMaxSize().clip(CircleShape),
                                contentScale = ContentScale.Crop
                            )
                        } else {
                            Text(
                                profileName.trim().split(" ").filter { it.isNotBlank() }.take(2).mapNotNull { it.firstOrNull()?.uppercaseChar() }.joinToString("").ifBlank { "＋" },
                                color = primaryText,
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                    }
                }

                if (selectedFeature == "Home") {
                    Card(
                        colors = CardDefaults.cardColors(containerColor = Color(0xFFFF4B08)),
                        shape = RoundedCornerShape(20.dp)
                    ) {
                        Column(
                            Modifier.fillMaxWidth().background(
                                androidx.compose.ui.graphics.Brush.linearGradient(
                                    listOf(Color(0xFFFF3D08), Color(0xFFFF7900), Color(0xFFFFB000))
                                )
                            ).padding(17.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
                                Text("◎", color = Color(0xFFFFFF00), fontSize = 28.sp, fontWeight = FontWeight.Black)
                                Text("MY MISSION", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Black)
                                Spacer(Modifier.weight(1f))
                                Text("🏃", fontSize = 38.sp)
                            }
                            Text(
                                if (profileTargetWeightKg.isNotBlank()) "${profileTargetWeightKg} KG" else "MOVE WITH PURPOSE",
                                color = Color(0xFF101820),
                                fontSize = 34.sp,
                                fontWeight = FontWeight.Black
                            )
                            Text(
                                if (memberMission.isNotBlank()) memberMission else "My Journey to a Fitter, Stronger & Healthier Me",
                                color = Color.White,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Bold
                            )
                            Text("BE ACTIVE  ·  STAY HEALTHY  ·  BUILD HABITS  ·  TRACK PROGRESS  ·  ACHIEVE YOUR GOAL",
                                color = Color(0xFF20130A), fontSize = 8.sp, fontWeight = FontWeight.Black)
                        }
                    }
                }

                when (selectedFeature) {
                    "Mission" -> Card(colors = CardDefaults.cardColors(containerColor = cardBackground)) {
                        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            Text("MY MISSION", color = primaryText, fontWeight = FontWeight.Bold, fontSize = 18.sp)
                            Text("YOUR PURPOSE. YOUR PACE.", color = brandOrange, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                            Text("Your mission is personal. Write it in your own words; fitness measurements and targets stay separate.", color = secondaryText, fontSize = 13.sp)
                            OutlinedTextField(
                                value = memberMission,
                                onValueChange = { value -> memberMission = value; missionPreferences.edit().putString("mission_$missionScope", value).apply() },
                                label = { Text("What is your mission?") },
                                placeholder = { Text("e.g. Build confidence, improve fitness, learn a skill…") },
                                singleLine = false,
                                minLines = 3,
                                modifier = Modifier.fillMaxWidth(),
                                colors = gativxOutlinedTextFieldColors(isDayMode)
                            )
                            Text(if (profileTargetWeightKg.isNotBlank()) "MEASURABLE TARGET · ${profileTargetWeightKg} kg" else "Measurable targets are optional and remain separate from your mission.", color = secondaryText, fontSize = 12.sp)
                        }
                    }
                    "Profile" -> Text("Your shared profile, connected devices and preferences.", color = secondaryText, fontSize = 12.sp)
                    "Activity" -> Text("Your GPS walks, workouts and route history.", color = secondaryText, fontSize = 12.sp)
                    "Community" -> Text("Move together. Share progress. Support one another.", color = secondaryText, fontSize = 12.sp)
                    "Guru" -> Text("Your personal purpose-led guide and next action.", color = secondaryText, fontSize = 12.sp)
                    "Discover" -> Text("YouTube channels, learning and music shortcuts.", color = secondaryText, fontSize = 12.sp)
                    "Progress" -> Text("Measured trends, milestones and meaningful improvements.", color = secondaryText, fontSize = 12.sp)
                    else -> Text("MOVE. GROW. EXCEL.", color = secondaryText, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                }
                if (selectedFeature == "Home") Text("YOUR DAILY MOVEMENT", color = primaryText, fontSize = 22.sp, fontWeight = FontWeight.Bold)

                if (selectedFeature == "Home") {
                Card(colors = CardDefaults.cardColors(containerColor = cardBackground)) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("TODAY'S MEASURED ACTIVITY", color = brandOrange, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        Text(measuredDate, color = secondaryText, fontSize = 12.sp)
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            MetricTile("STEPS", steps?.toString() ?: "—", Modifier.weight(1f))
                            MetricTile("ACTIVE ENERGY", activeEnergy?.let { "${it.toInt()} kcal" } ?: "—", Modifier.weight(1f))
                        }
                        Button(
                            onClick = { connectHealthConnect() },
                            enabled = !busy,
                            modifier = Modifier.fillMaxWidth(),
                            colors = ButtonDefaults.buttonColors(containerColor = brandOrange, contentColor = Color(0xFF111820))
                        ) { Text("Connect / refresh Health Connect", fontWeight = FontWeight.Bold) }
                        Text(
                            if (healthReady) "SOURCE: HEALTH CONNECT · AGGREGATED" else "SOURCE: NOT CONNECTED",
                            color = if (healthReady) brandOrange else secondaryText,
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
                }

                if (selectedFeature == "Home") {
                    Card(colors = CardDefaults.cardColors(containerColor = cardBackground)) {
                        Column(Modifier.fillMaxWidth().padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("YOUR GATIVX", color = brandOrange, fontWeight = FontWeight.Bold, fontSize = 11.sp)
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Button(onClick = { selectedFeature = "Guru" }, modifier = Modifier.weight(1f)) { Text("Guru") }
                                Button(onClick = { selectedFeature = "Community" }, modifier = Modifier.weight(1f)) { Text("Community") }
                            }
                            Button(onClick = { discoverReturnFeature = "Home"; selectedFeature = "Discover" }, modifier = Modifier.fillMaxWidth(),
                                colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.surfaceVariant, contentColor = MaterialTheme.colorScheme.onSurface)
                            ) { Text("Discover · YouTube & Music") }
                            Button(onClick = { selectedFeature = "Progress" }, modifier = Modifier.fillMaxWidth(),
                                colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.surfaceVariant, contentColor = MaterialTheme.colorScheme.onSurface)
                            ) { Text("Progress & Insights") }
                        }
                    }
                }

                if (selectedFeature == "Guru") {
                    GativxGuruScreen(
                        memberMission = memberMission,
                        measuredSteps = steps,
                        activeEnergyKcal = activeEnergy,
                        onOpenDiscover = { discoverReturnFeature = "Guru"; selectedFeature = "Discover" },
                        onStartWalk = { selectedFeature = "Activity"; startWalkOn() }
                    )
                }
                if (selectedFeature == "Community") GativxCommunityScreen()
                if (selectedFeature == "Discover") GativxDiscoverScreen(onBack = { selectedFeature = discoverReturnFeature })
                if (selectedFeature == "Progress") {
                    GativxProgressScreen(
                        measuredSteps = steps,
                        activeEnergyKcal = activeEnergy,
                        currentWeightKg = profileCurrentWeightKg,
                        targetWeightKg = profileTargetWeightKg,
                        onOpenMission = { selectedFeature = "Mission" },
                        onOpenActivity = { selectedFeature = "Activity" }
                    )
                }

                if (selectedFeature == "Activity") {
                Card(colors = CardDefaults.cardColors(containerColor = cardBackground)) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("WalkOn · GPS ROUTE TRACKING", color = brandOrange, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        val foreignActiveWalk = WalkOnStore.active(context) != null && activeWalk == null
                        if (foreignActiveWalk) {
                            Text("A WalkOn route from another account or an offline session is active. Its route details are hidden here.", color = Color(0xFFFFC66D), fontSize = 12.sp)
                            Button(onClick = { stopWalkOn() }, enabled = !busy && !walkSyncBusy, modifier = Modifier.fillMaxWidth()) {
                                Text("Finish active device route")
                            }
                        } else if (activeWalk != null) {
                            Text("RECORDING · %.2f km · %d GPS points".format(activeWalk!!.distanceMeters / 1000.0, activeWalk!!.points.size), color = primaryText, fontWeight = FontWeight.Bold)
                            Button(onClick = { stopWalkOn() }, enabled = !busy && !walkSyncBusy, modifier = Modifier.fillMaxWidth()) {
                                Text("Finish & save WalkOn")
                            }
                        } else {
                            Text("Record a GPS route while your screen is locked. Precise location and the ongoing notification are required.", color = secondaryText, fontSize = 12.sp)
                            Button(
                                onClick = { startWalkOn() },
                                enabled = !busy && !walkSyncBusy,
                                modifier = Modifier.fillMaxWidth(),
                                colors = ButtonDefaults.buttonColors(containerColor = brandOrange, contentColor = Color(0xFF111820))
                            ) { Text("Start WalkOn", fontWeight = FontWeight.Bold) }
                        }
                        val routePreviewPoints = activeWalk?.points?.takeIf { it.size > 1 }
                            ?: latestWalk?.points?.takeIf { it.size > 1 }
                        if (routePreviewPoints != null) {
                            WalkOnRoutePreview(routePreviewPoints)
                            Text("GPS route trace preview · not a street map", color = secondaryText, fontSize = 10.sp)
                        }
                        latestWalk?.let { walk ->
                            Text(
                                "Last route · %.2f km · %d seconds · %d measured steps".format(walk.distanceMeters / 1000.0, walk.durationSeconds, walk.sessionSteps),
                                color = primaryText,
                                fontSize = 12.sp
                            )
                            Text(
                                if (walk.synced) "CLOUD BACKUP · COMPLETE" else "SAVED ON DEVICE · BACKUP PENDING",
                                color = if (walk.synced) brandOrange else Color(0xFFFFC66D),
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
                                        WalkOnStore.assignUnowned(context, userId)
                                        WalkOnStore.setStatus(context, "Device-only routes assigned to this account by your request.")
                                        walkStatus = WalkOnStore.status(context)
                                        syncWalkOnRoutes()
                                    }
                                },
                                enabled = !busy && !walkSyncBusy && activeWalk == null && !foreignActiveWalk,
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Text("Assign offline routes to this account ($unassignedWalkCount)")
                            }
                        } else if (session == null && unassignedWalkCount > 0) {
                            Text("$unassignedWalkCount device-only route(s) saved while signed out. Sign in to choose an account before uploading.", color = secondaryText, fontSize = 11.sp)
                        }
                        if (pendingWalkCount > 0) {
                            Button(
                                onClick = { syncWalkOnRoutes() },
                                enabled = session != null && !busy && !walkSyncBusy && activeWalk == null && !foreignActiveWalk,
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Text(if (walkSyncBusy) "Backing up routes…" else "Sync saved routes ($pendingWalkCount)")
                            }
                        }
                        Text(walkStatus, color = secondaryText, fontSize = 11.sp)
                    }
                }
                }


                if (selectedFeature == "Profile" || session == null) {
                Card(colors = CardDefaults.cardColors(containerColor = cardBackground)) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text("PRIVATE CLOUD BACKUP", color = primaryText, fontWeight = FontWeight.Bold)
                        if (session == null) {
                            Text(
                                if (isRegistering) "Create your free GATIVX account to keep your walks and measured activity backed up privately."
                                else "Sign in to access your private GATIVX cloud backup, or create a free account to get started.",
                                color = secondaryText,
                                fontSize = 12.sp
                            )
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = email, onValueChange = { email = it }, label = { Text("Email") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            if (isRegistering) {
                                OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = mobileNumber, onValueChange = { mobileNumber = it }, label = { Text("Mobile number (include country code)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            }
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = password, onValueChange = { password = it }, label = { Text(if (isRegistering) "Create password (8+ characters)" else "Password") }, visualTransformation = PasswordVisualTransformation(), singleLine = true, modifier = Modifier.fillMaxWidth())
                            if (isRegistering) {
                                OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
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
                            Text("Signed in · ${session?.userId?.take(8)}…", color = brandOrange)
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
                }

                if (session != null && selectedFeature == "Profile") {
                    Card(colors = CardDefaults.cardColors(containerColor = cardBackground)) {
                        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text("SHARED MEMBER PROFILE", color = brandOrange, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                            Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                androidx.compose.foundation.layout.Box(
                                    Modifier.size(68.dp).clip(CircleShape).border(2.dp, brandOrange, CircleShape)
                                        .clickable { profilePhotoPicker.launch(arrayOf("image/*")) },
                                    contentAlignment = androidx.compose.ui.Alignment.Center
                                ) {
                                    if (profilePhotoBitmap != null) {
                                        Image(profilePhotoBitmap.asImageBitmap(), contentDescription = "Member profile photo",
                                            modifier = Modifier.fillMaxSize().clip(CircleShape), contentScale = ContentScale.Crop)
                                    } else {
                                        Text("＋", color = primaryText, fontSize = 25.sp, fontWeight = FontWeight.Bold)
                                    }
                                }
                                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Text(if (profilePhotoUri == null) "Add your profile photo" else "Profile photo selected", color = primaryText, fontWeight = FontWeight.SemiBold)
                                    Text("Your photo is stored on this device for this member account.", color = secondaryText, fontSize = 10.sp)
                                    TextButton(onClick = { profilePhotoPicker.launch(arrayOf("image/*")) }) { Text("Choose / change photo") }
                                }
                            }
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = profileName, onValueChange = { profileName = it }, label = { Text("Full name") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = profileGender, onValueChange = { profileGender = it }, label = { Text("Gender: Female, Male, Non-binary, Self-described or Prefer not to say") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = profileDateOfBirth,
                                onValueChange = { profileDateOfBirth = it },
                                label = { Text("Date of birth (YYYY-MM-DD)") },
                                singleLine = true,
                                modifier = Modifier.fillMaxWidth()
                            )
                            GativxMemberProfileRules.ageFromDateOfBirth(profileDateOfBirth)?.let { age ->
                                Text("Age: $age years", color = secondaryText, fontSize = 12.sp)
                            }
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = profileHeightCm, onValueChange = { profileHeightCm = it }, label = { Text("Height (cm)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = profileCurrentWeightKg, onValueChange = { profileCurrentWeightKg = it }, label = { Text("Current weight (kg)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = profileTargetWeightKg, onValueChange = { profileTargetWeightKg = it }, label = { Text("Target weight (kg)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(isDayMode),
                                value = profileStartingWeightKg, onValueChange = { profileStartingWeightKg = it }, label = { Text("Starting weight (kg)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                Button(onClick = { session?.userId?.let { userId -> scope.launch { refreshMemberProfile(userId) } } }, enabled = !busy) {
                                    Text("Refresh profile")
                                }
                                Button(onClick = { saveMemberProfile() }, enabled = !busy) {
                                    Text(if (busy) "Saving…" else "Save & sync")
                                }
                            }
                            Text(profileSyncStatus, color = secondaryText, fontSize = 11.sp)
                            Text("Date of birth and profile measurements are shared through your GATIVX account. Health readings remain sourced from Health Connect.", color = secondaryText, fontSize = 10.sp)
                        }
                    }
                    Card(colors = CardDefaults.cardColors(containerColor = cardBackground)) {
                        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("APPEARANCE", color = brandOrange, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
                                Column(Modifier.weight(1f)) {
                                    Text(if (isDayMode) "Day mode" else "Night mode", color = primaryText, fontWeight = FontWeight.SemiBold)
                                    Text("Switch between warm ivory and midnight navy.", color = secondaryText, fontSize = 11.sp)
                                }
                                Switch(checked = isDayMode, onCheckedChange = {
                                    isDayMode = it
                                    appearancePreferences.edit().putBoolean("day_mode", it).apply()
                                })
                            }
                        }
                    }
                }

                Column(Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 20.dp), horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("GOAL | ACTION | TRACK | IMPROVE | VITALITY | eXCEL", color = secondaryText, fontSize = 8.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                    Text("Param IT Solutions™, Belgaum", color = primaryText, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                }

                if (selectedFeature == "Home" || selectedFeature == "Profile") {
                Card(colors = CardDefaults.cardColors(containerColor = cardBackground)) {
                    Column(Modifier.padding(16.dp)) {
                        Text("STATUS", color = brandOrange, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        Spacer(Modifier.height(8.dp))
                        Text(status, color = primaryText, fontSize = 14.sp)
                        Text("GATIVX reads aggregated Health Connect totals to reduce duplicate-source counting. It does not estimate missing steps or calories.", color = secondaryText, fontSize = 11.sp)
                        Text("Your session is encrypted with Android Keystore and can be revoked when you sign out.", color = secondaryText, fontSize = 11.sp)
                    }
                }
                }
            }
            Row(
                Modifier.fillMaxWidth().background(cardBackground).padding(horizontal = 3.dp, vertical = 7.dp),
                horizontalArrangement = Arrangement.SpaceEvenly
            ) {
                listOf(
                    "Home" to "⌂",
                    "Activity" to "↗",
                    "Community" to "♧",
                    "Guru" to "✦",
                    "Mission" to "◎",
                    "Profile" to "♙"
                ).forEach { (destination, symbol) ->
                    Column(
                        Modifier.weight(1f).clickable { selectedFeature = destination }.padding(vertical = 3.dp),
                        horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(2.dp)
                    ) {
                        Text(symbol, color = if (selectedFeature == destination) brandOrange else secondaryText, fontSize = 18.sp)
                        Text(destination, color = if (selectedFeature == destination) brandOrange else secondaryText, fontSize = 8.sp, fontWeight = if (selectedFeature == destination) FontWeight.Bold else FontWeight.Medium, maxLines = 1)
                    }
                }
            }
        }
    }
}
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
        if (points.size < 2) return@Canvas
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
        for (index in 1 until points.size) {
            if (points[index].breakBefore) continue
            drawLine(
                color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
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
            Text(name, color = MaterialTheme.colorScheme.onSurface, fontSize = 11.sp, fontWeight = FontWeight.Bold, modifier = Modifier.fillMaxWidth())
            Text(
                status.uppercase(),
                color = if (active) Color(GativxAndroidPalette.BRAND_ORANGE_ARGB) else Color(0xFFFFC66D),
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
        Text(text, color = MaterialTheme.colorScheme.primary, fontSize = 12.sp)
    }
}

@Composable
private fun gativxOutlinedTextFieldColors(dayMode: Boolean = false) = OutlinedTextFieldDefaults.colors(
    focusedTextColor = if (dayMode) Color(0xFF17232A) else Color(GativxAndroidPalette.PRIMARY_TEXT_ARGB),
    unfocusedTextColor = if (dayMode) Color(0xFF17232A) else Color(GativxAndroidPalette.PRIMARY_TEXT_ARGB),
    disabledTextColor = Color(0xFFB7C1CB),
    focusedContainerColor = if (dayMode) Color(0xFFF3F5F7) else Color(GativxAndroidPalette.INPUT_BACKGROUND_ARGB),
    unfocusedContainerColor = if (dayMode) Color(0xFFF3F5F7) else Color(GativxAndroidPalette.INPUT_BACKGROUND_ARGB),
    disabledContainerColor = if (dayMode) Color(0xFFF3F5F7) else Color(GativxAndroidPalette.INPUT_BACKGROUND_ARGB),
    cursorColor = Color(0xFFFF7A1A),
    focusedBorderColor = Color(0xFFFF7A1A),
    unfocusedBorderColor = if (dayMode) Color(0xFF6B7A83) else Color(GativxAndroidPalette.INPUT_BORDER_ARGB),
    disabledBorderColor = Color(0xFF60717F),
    errorBorderColor = Color(0xFFFF6B6B),
    focusedLabelColor = Color(0xFFFF7A1A),
    unfocusedLabelColor = if (dayMode) Color(0xFF52616B) else Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
    disabledLabelColor = Color(0xFFB7C1CB),
    errorLabelColor = Color(0xFFFF8A8A),
    focusedPlaceholderColor = Color(0xFFB7C1CB),
    unfocusedPlaceholderColor = Color(0xFFB7C1CB)
)

@Composable
private fun MetricTile(label: String, value: String, modifier: Modifier = Modifier) {
    Card(modifier = modifier, colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant)) {
        Column(Modifier.padding(12.dp)) {
            Text(label, color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 10.sp, fontWeight = FontWeight.Bold)
            Text(value, color = MaterialTheme.colorScheme.onSurface, fontSize = 20.sp, fontWeight = FontWeight.Bold)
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

    suspend fun syncWalkSessionRoute(context: Context, session: GativxSession, walk: WalkOnSession): GativxSession = withContext(Dispatchers.IO) {
        require(walk.ownerUserId == session.userId) { "This WalkOn route belongs to a different account." }
        require(walk.points.size >= 2) { "This WalkOn route has fewer than two reliable GPS points. It was not uploaded or marked as backed up." }
        require(walk.finishedAt != null) { "This WalkOn route is not finished yet. Finish and save it before cloud backup." }
        val cloudPoints = if (walk.points.size > 20_000) {
            (0 until 20_000).map { index -> walk.points[index * (walk.points.size - 1) / 19_999] }
        } else walk.points
        val route = JSONArray()
        cloudPoints.forEach { point ->
            route.put(
                JSONObject()
                    .put("latitude", point.latitude)
                    .put("longitude", point.longitude)
                    .put("timestamp", point.timestampMillis)
                    .put("accuracy", point.accuracyMeters)
                    .put("breakBefore", point.breakBefore)
            )
        }
        val body = JSONObject()
            .put("p_session_id", walk.id)
            .put("p_started_at", walk.startedAt)
            .put("p_finished_at", walk.finishedAt)
            .put("p_duration_seconds", walk.durationSeconds.coerceIn(0, 86_400))
            .put("p_distance_m", walk.distanceMeters.coerceAtLeast(0.0))
            .put("p_steps", walk.sessionSteps.takeIf { it > 0 }?.let { it } ?: JSONObject.NULL)
            .put("p_route_points", route)
        var activeSession = session
        var response = request("POST", "/rest/v1/rpc/sync_walk_session_route", activeSession.accessToken, body.toString())
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("POST", "/rest/v1/rpc/sync_walk_session_route", activeSession.accessToken, body.toString())
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "WalkOn route cloud sync failed."))
        }
        activeSession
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
