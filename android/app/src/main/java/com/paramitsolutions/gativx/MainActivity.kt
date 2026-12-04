package com.paramitsolutions.gativx

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.IntentFilter
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.compose.setContent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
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
    var session by remember { mutableStateOf(SessionVault.load(context)) }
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
                    WalkOnStore.markSynced(context, walk.id)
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

    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = Color(GativxAndroidPalette.BRAND_LIME_ARGB),
            onPrimary = Color(0xFF0B1115),
            secondary = Color(GativxAndroidPalette.BRAND_LIME_ARGB),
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
                Text("GATIVX", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontSize = 34.sp, fontWeight = FontWeight.Black)
                Text("MOVE. GROW. EXCEL.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp, fontWeight = FontWeight.Bold)

                Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("EXPLORE GATIVX", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                            Text("EARLY ACCESS", color = Color(0xFFFFC66D), fontWeight = FontWeight.Bold, fontSize = 10.sp)
                        }
                        Text("Your fitness journey, all in one place. Tap any section to explore its current status.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
                        val featureRows = listOf(
                            listOf("Home", "Mission", "Activity"),
                            listOf("Wellness", "Strength", "GURU"),
                            listOf("Community", "Motion 3D", "Rewards"),
                            listOf("Referrals", "Profile", "Settings")
                        )
                        featureRows.forEach { row ->
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                                row.forEach { feature ->
                                    FeatureHubTile(
                                        name = feature,
                                        status = when (feature) {
                                            "Home", "Activity", "Profile" -> "Available"
                                            "Mission" -> "Testing"
                                            else -> "Coming soon"
                                        },
                                        selected = selectedFeature == feature,
                                        modifier = Modifier.weight(1f),
                                        onClick = {
                                            selectedFeature = feature
                                            status = when (feature) {
                                                "Home" -> "Home dashboard: your GATIVX starting point."
                                                "Activity" -> "Activity tracking: WalkOn GPS is available for testing. Health data depends on device permissions."
                                                "Mission" -> "Mission setup is being tested. Full goal planning and milestones are expanding soon."
                                                "Profile" -> "Profile and account access are available in the cloud backup section below."
                                                "Wellness" -> "Wellness journal, food, water and sleep tracking — coming soon."
                                                "Strength" -> "Strength workouts and guided exercise library — expanding soon."
                                                "GURU" -> "GURU personal guidance and daily coaching — under development."
                                                "Community" -> "Friends, groups and community challenges — coming soon."
                                                "Motion 3D" -> "3D route replay and elevation insights — under development."
                                                "Rewards" -> "Achievements, learning rewards and milestones — coming soon."
                                                "Referrals" -> "Invite and referral rewards — coming soon."
                                                else -> "Settings and preferences — expanding soon."
                                            }
                                        }
                                    )
                                }
                            }
                        }
                        Text(
                            when (selectedFeature) {
                                "Home", "Activity", "Profile" -> "SELECTED: $selectedFeature · AVAILABLE FOR TESTING"
                                "Mission" -> "SELECTED: MISSION · TESTING IN PROGRESS"
                                else -> "SELECTED: $selectedFeature · COMING SOON"
                            },
                            color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontSize = 10.sp, fontWeight = FontWeight.Bold
                        )
                    }
                }
                Text("Android Health Connect", color = Color.White, fontSize = 22.sp, fontWeight = FontWeight.Bold)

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

                Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("WalkOn · GPS ROUTE TRACKING", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        val foreignActiveWalk = WalkOnStore.active(context) != null && activeWalk == null
                        if (foreignActiveWalk) {
                            Text("A WalkOn route from another account or an offline session is active. Its route details are hidden here.", color = Color(0xFFFFC66D), fontSize = 12.sp)
                            Button(onClick = { stopWalkOn() }, enabled = !busy && !walkSyncBusy, modifier = Modifier.fillMaxWidth()) {
                                Text("Finish active device route")
                            }
                        } else if (activeWalk != null) {
                            Text("RECORDING · %.2f km · %d GPS points".format(activeWalk!!.distanceMeters / 1000.0, activeWalk!!.points.size), color = Color.White, fontWeight = FontWeight.Bold)
                            Button(onClick = { stopWalkOn() }, enabled = !busy && !walkSyncBusy, modifier = Modifier.fillMaxWidth()) {
                                Text("Finish & save WalkOn")
                            }
                        } else {
                            Text("Record a GPS route while your screen is locked. Precise location and the ongoing notification are required.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                            Button(
                                onClick = { startWalkOn() },
                                enabled = !busy && !walkSyncBusy,
                                modifier = Modifier.fillMaxWidth(),
                                colors = ButtonDefaults.buttonColors(containerColor = Color(GativxAndroidPalette.BRAND_LIME_ARGB), contentColor = Color(0xFF111820))
                            ) { Text("Start WalkOn", fontWeight = FontWeight.Bold) }
                        }
                        val routePreviewPoints = activeWalk?.points?.takeIf { it.isNotEmpty() }
                            ?: latestWalk?.points?.takeIf { it.isNotEmpty() }
                        if (routePreviewPoints != null) {
                            WalkOnRouteMap(routePreviewPoints)
                            Text("LIVE ROUTE MAP · OpenStreetMap tiles · GPS coordinates", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                        }
                        latestWalk?.let { walk ->
                            Text(
                                "Last route · %.2f km · %d seconds · %d measured steps".format(walk.distanceMeters / 1000.0, walk.durationSeconds, walk.sessionSteps),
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
                            Text("$unassignedWalkCount device-only route(s) saved while signed out. Sign in to choose an account before uploading.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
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
                        Text(walkStatus, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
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

                if (session != null) {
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

private fun startWalkOnService(context: Context) {
    val intent = Intent(context, WalkOnLocationService::class.java).setAction(WalkOnLocationService.ACTION_START)
    ContextCompat.startForegroundService(context, intent)
}

@Composable
private fun WalkOnRouteMap(points: List<WalkOnPoint>) {
    val routeJson = remember(points) {
        val segments = JSONArray()
        var segment = JSONArray()
        points.forEachIndexed { index, point ->
            if (index == 0 || point.breakBefore) {
                if (segment.length() > 0) segments.put(segment)
                segment = JSONArray()
            }
            segment.put(JSONArray().put(point.latitude).put(point.longitude))
        }
        if (segment.length() > 0) segments.put(segment)
        segments.toString()
    }
    val html = remember(routeJson) {
        """
        <!doctype html><html><head>
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
        <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css">
        <style>
          html,body,#map{height:100%;width:100%;margin:0;background:#101820}
          .leaflet-container{font:12px sans-serif}
          .map-status{position:absolute;z-index:1000;top:8px;left:8px;right:8px;padding:7px 10px;
            border-radius:8px;background:rgba(10,18,24,.88);color:#fff;font:12px sans-serif}
          .leaflet-control-attribution{font-size:9px}
        </style></head><body>
        <div id="map"><div class="map-status" id="mapStatus">Loading street map…</div></div>
        <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
        <script>
          const routeSegments = $routeJson;
          const all = routeSegments.flat();
          const map = L.map('map',{zoomControl:true,scrollWheelZoom:false}).setView([20.5937,78.9629],5);
          L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',{
            maxZoom:19,attribution:'© OpenStreetMap contributors'
          }).addTo(map);
          const bounds=[];
          routeSegments.forEach(segment=>{
            if(!segment.length)return;
            segment.forEach(p=>bounds.push(p));
            if(segment.length>1)L.polyline(segment,{color:'#ff6a00',weight:5,opacity:.95,lineCap:'round',lineJoin:'round'}).addTo(map);
          });
          if(all.length){
            const first=all[0],last=all[all.length-1];
            L.circleMarker(first,{radius:7,color:'#fff',weight:2,fillColor:'#16a34a',fillOpacity:1}).addTo(map).bindPopup('Start');
            L.circleMarker(last,{radius:7,color:'#fff',weight:2,fillColor:'#ff6a00',fillOpacity:1}).addTo(map).bindPopup('Latest GPS fix');
            if(bounds.length>1)map.fitBounds(bounds,{padding:[28,28],maxZoom:17});else map.setView(first,17);
            document.getElementById('mapStatus').textContent='GPS route loaded · '+all.length+' coordinate points';
          }else document.getElementById('mapStatus').textContent='Waiting for GPS coordinates…';
          setTimeout(()=>{const s=document.getElementById('mapStatus');if(s&&s.textContent.startsWith('Loading'))s.textContent='Map tiles may be unavailable. Check your internet connection.';},9000);
        </script></body></html>
        """.trimIndent()
    }
    AndroidView(
        factory = { context ->
            WebView(context).apply {
                settings.javaScriptEnabled = true
                settings.domStorageEnabled = true
                settings.loadsImagesAutomatically = true
                isVerticalScrollBarEnabled = false
                isHorizontalScrollBarEnabled = false
                webViewClient = WebViewClient()
                setBackgroundColor(android.graphics.Color.rgb(16,24,32))
                tag = ""
            }
        },
        update = { webView ->
            if (webView.tag != routeJson) {
                webView.tag = routeJson
                webView.loadDataWithBaseURL("https://unpkg.com",html,"text/html","UTF-8",null)
            }
        },
        modifier = Modifier.fillMaxWidth().height(240.dp)
    )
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
        profile.displayName?.trim()?.takeIf { it.isNotEmpty() }?.let { body.put("display_name", it) }
        profile.dateOfBirth?.takeIf { it.isNotBlank() }?.let { body.put("date_of_birth", it) }
        profile.heightCm?.let { body.put("height_cm", it) }
        profile.currentWeightKg?.let { body.put("current_weight_kg", it) }
        profile.targetWeightKg?.let { body.put("target_weight_kg", it) }
        profile.startingWeightKg?.let { body.put("starting_weight_kg", it) }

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
        if (walk.points.isEmpty() || walk.finishedAt == null) return@withContext session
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
