package com.paramitsolutions.gativx

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.IntentFilter
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.compose.setContent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Divider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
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
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.core.content.ContextCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.util.Locale
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.BloodPressureRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.OxygenSaturationRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.records.metadata.Device
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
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

private const val SUPABASE_URL = "https://crarbbsvcczwmtvxyrxo.supabase.co"
private const val SUPABASE_PUBLISHABLE_KEY = "sb_publishable_XAGRFtrWrFqJ-SfXh2WbRQ_jCcPnr-6"
private const val HEALTH_CONNECT_PROVIDER = "com.google.android.apps.healthdata"
private const val ACTION_GATIVX_APP_RESUMED = "com.paramitsolutions.gativx.APP_RESUMED"

data class GativxSession(val userId: String, val accessToken: String, val refreshToken: String)
data class DailyHealthSnapshot(val date: String, val steps: Long?, val activeEnergyKcal: Double?, val measuredAt: String)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = android.graphics.Color.rgb(10, 26, 58)
        window.navigationBarColor = android.graphics.Color.rgb(10, 26, 58)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            isAppearanceLightStatusBars = false
            isAppearanceLightNavigationBars = false
        }
        val reduceMotion = Settings.Global.getFloat(contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
        setContent {
            Box(Modifier.fillMaxSize()) {
                GativxAndroidScreen()
                GativxLaunchSplashOverlay(reduceMotion = reduceMotion)
            }
        }
    }

        override fun onResume() {
        super.onResume()
        sendBroadcast(Intent(ACTION_GATIVX_APP_RESUMED).setPackage(packageName))
    }

    override fun onStop() {
        sendBroadcast(Intent(WalkOnLocationService.ACTION_UPDATED).setPackage(packageName))
        super.onStop()
    }
}

private fun isAccidentalGuruFragment(value: String): Boolean {
    val normalized = value.trim().lowercase(Locale.ROOT).replace(Regex("\\s+"), " ")
    return normalized in setOf("he guru", "hey g", "the guru", "a guru") || (normalized.length <= 5 && normalized !in setOf("hi", "hey", "hello"))
}

@Composable
private fun GativxLaunchSplashOverlay(reduceMotion: Boolean) {
    var entered by remember { mutableStateOf(false) }
    var visible by remember { mutableStateOf(true) }
    val duration = if (reduceMotion) 0 else 220
    val alpha by animateFloatAsState(if (visible && (entered || reduceMotion)) 1f else 0f, animationSpec = tween(duration))
    val scale by animateFloatAsState(if (entered || reduceMotion) 1f else 0.985f, animationSpec = tween(duration))
    LaunchedEffect(Unit) {
        entered = true
        delay(if (reduceMotion) 120 else 300)
        visible = false
        if (!reduceMotion) delay(220)
    }
    if (visible || alpha > 0f) {
        Box(
            Modifier.fillMaxSize().graphicsLayer(alpha = alpha, scaleX = scale, scaleY = scale).background(Color(0xFF0A1A3A)),
            contentAlignment = Alignment.Center
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center, modifier = Modifier.padding(horizontal = 24.dp)) {
                Text("GATIVX™", color = Color.White, fontSize = 38.sp, fontWeight = FontWeight.Black)
                Spacer(Modifier.height(16.dp))
                Box(Modifier.size(width = 46.dp, height = 3.dp).background(Color(0xFFC5A16B), RoundedCornerShape(2.dp)))
                Spacer(Modifier.height(18.dp))
                Text("GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE", color = Color.White.copy(alpha = 0.94f), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
            }
            Text("Param IT Solutions, Belgaum", color = Color(0xFFC5A16B), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = 20.dp))
        }
    }
}

@Composable
private fun GativxAndroidScreen() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val healthPermissions = remember {
        setOf(
            HealthPermission.getReadPermission(StepsRecord::class),
            HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class),
            HealthPermission.getReadPermission(ExerciseSessionRecord::class),
            HealthPermission.getReadPermission(WeightRecord::class),
            HealthPermission.getReadPermission(HeartRateRecord::class),
            HealthPermission.getReadPermission(OxygenSaturationRecord::class),
            HealthPermission.getReadPermission(BloodPressureRecord::class),
            HealthPermission.getReadPermission(SleepSessionRecord::class)
        )
    }
    var healthClient by remember { mutableStateOf<HealthConnectClient?>(null) }
    var healthReady by remember { mutableStateOf(false) }
    var steps by remember { mutableStateOf<Long?>(null) }
    var activeEnergy by remember { mutableStateOf<Double?>(null) }
    var exerciseSessions by remember { mutableStateOf<List<ExerciseSessionRecord>>(emptyList()) }
    var heartPoints by remember { mutableStateOf<Long?>(null) }
    var measuredDate by remember { mutableStateOf(LocalDate.now().toString()) }
    var measuredAt by remember { mutableStateOf<String?>(null) }
    var email by remember { mutableStateOf("") }
    var mobileNumber by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var confirmPassword by remember { mutableStateOf("") }
    var isRegistering by remember { mutableStateOf(false) }
    val appearancePreferences = remember { context.getSharedPreferences("gativx_appearance", Context.MODE_PRIVATE) }
    var appearanceMode by remember { mutableStateOf(appearancePreferences.getString("mode", "system") ?: "system") }
    val isNightAppearance = when (appearanceMode) {
        "day" -> false
        "night" -> true
        else -> (context.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK) == android.content.res.Configuration.UI_MODE_NIGHT_YES
    }
    var selectedFeature by remember { mutableStateOf("Home") }
    var showModulesDialog by remember { mutableStateOf(false) }
    var activeExplanation by remember { mutableStateOf<Pair<String, String>?>(null) }
    var session by remember { mutableStateOf<GativxSession?>(null) }
    var sessionLoaded by remember { mutableStateOf(false) }
    val missionPreferences = remember { context.getSharedPreferences("gativx_member_missions", Context.MODE_PRIVATE) }
    val missionScope = session?.userId ?: "guest"
    val missionProfileStore = remember { GativxMissionProfileStore(context) }
    var missionProfile by remember(missionScope) {
        mutableStateOf(session?.userId?.let { missionProfileStore.load(it) })
    }
    val hasWeightProgress = missionProfile?.let {
        it.startingWeightKg != null && it.targetWeightKg != null && it.latestWeightKg != null
    } == true
    val missionProgress = if (hasWeightProgress) missionProfile?.weightProgressPercent ?: 0 else 0
    val missionWeightStatus = missionProfile?.let { profile ->
        when {
            profile.latestWeightKg != null -> "HEALTH CONNECT · ${"%.1f".format(Locale.US, profile.latestWeightKg)} kg measured"
            profile.targetWeightKg != null -> "Target ${"%.1f".format(Locale.US, profile.targetWeightKg)} kg · awaiting Health Connect weight"
            else -> "Set starting and target weight in your shared profile"
        }
    } ?: "Sign in to load your private mission profile"
    var memberMission by remember(missionScope) { mutableStateOf(missionPreferences.getString("mission_$missionScope", "").orEmpty()) }
    val hydrationKey = "water_ml_${missionScope}_${LocalDate.now()}"
    var waterMl by remember(missionScope) { mutableStateOf(0) }
    var hydrationSyncStatus by remember(missionScope) { mutableStateOf("Sign in to sync hydration across devices.") }
    var hydrationSaving by remember(missionScope) { mutableStateOf(false) }
    var waterGoalMl by remember(missionScope) { mutableStateOf(missionPreferences.getInt("water_goal_$missionScope", 2000)) }
    val guruPreferences = remember { context.getSharedPreferences("gativx_guru_plans", Context.MODE_PRIVATE) }
    var guruWhy by remember(missionScope) { mutableStateOf(guruPreferences.getString("why_$missionScope", "").orEmpty()) }
    var guruWhat by remember(missionScope) { mutableStateOf(guruPreferences.getString("what_$missionScope", "").orEmpty()) }
    var guruWhen by remember(missionScope) { mutableStateOf(guruPreferences.getString("when_$missionScope", "").orEmpty()) }
    var guruWhere by remember(missionScope) { mutableStateOf(guruPreferences.getString("where_$missionScope", "").orEmpty()) }
    var guruHow by remember(missionScope) { mutableStateOf(guruPreferences.getString("how_$missionScope", "").orEmpty()) }
    var guruNextAction by remember(missionScope) { mutableStateOf(guruPreferences.getString("next_$missionScope", "").orEmpty()) }
    var guruUrgent by remember(missionScope) { mutableStateOf(guruPreferences.getBoolean("urgent_$missionScope", true)) }
    var guruImportant by remember(missionScope) { mutableStateOf(guruPreferences.getBoolean("important_$missionScope", true)) }
    var guruLanguage by remember(missionScope) { mutableStateOf(GativxGuruLanguage.fromTag(guruPreferences.getString("lang_$missionScope", null))) }
    var guruPromptDraft by remember(missionScope) { mutableStateOf("") }
    var guruChatHistory by remember(missionScope) {
        mutableStateOf(
            guruPreferences.getString("chat_$missionScope", "").orEmpty()
                .split("\n---\n").filter { it.isNotBlank() }
        )
    }
    var guruVoiceStatus by remember(missionScope) { mutableStateOf("Tap Speak to Guru or type below.") }
    var guruAutoSpeak by remember(missionScope) { mutableStateOf(true) }
    var ttsReady by remember { mutableStateOf(false) }
    var ttsSpeaking by remember { mutableStateOf(false) }
    var guruWorksheetExpanded by remember(missionScope) { mutableStateOf(false) }
    var ttsEngine by remember { mutableStateOf<TextToSpeech?>(null) }
    LaunchedEffect(selectedFeature) {
        if (GativxModuleCatalog.resolve(selectedFeature) == GativxModuleId.GURU_MODE && ttsEngine == null) {
            var engine: TextToSpeech? = null
            engine = TextToSpeech(context) { statusCode ->
                ttsReady = (statusCode == TextToSpeech.SUCCESS)
                if (statusCode == TextToSpeech.SUCCESS) engine?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(utteranceId: String?) { ttsSpeaking = true }
                    override fun onDone(utteranceId: String?) { ttsSpeaking = false }
                    @Deprecated("Deprecated in Java") override fun onError(utteranceId: String?) { ttsSpeaking = false }
                })
            }
            ttsEngine = engine
        }
    }
    DisposableEffect(context) {
        onDispose {
            ttsEngine?.stop()
            ttsEngine?.shutdown()
        }
    }
    fun speakGuru(text: String, lang: GativxGuruLanguage) {
        val tts = ttsEngine ?: return
        if (!ttsReady || text.isBlank()) return
        tts.language = Locale.forLanguageTag(lang.localeTag)
        ttsSpeaking = true
        tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "gativx-guru-${System.currentTimeMillis()}")
    }
    fun submitGuruPrompt(text: String) {
        val clean = text.trim().replace(Regex("\\s+"), " ")
        if (clean.isEmpty() || isAccidentalGuruFragment(clean)) {
            guruVoiceStatus = "That sounded like a short microphone fragment. Please try a complete question."
            return
        }
        val reply = GativxGuruResponder.reply(
            prompt = clean,
            language = guruLanguage,
            why = guruWhy,
            what = guruWhat,
            steps = steps,
            waterMl = waterMl,
            waterGoalMl = waterGoalMl
        )
        val updated = (guruChatHistory + listOf("YOU (${guruLanguage.shortCode}): $clean", "GURU (${guruLanguage.shortCode}): $reply")).takeLast(16)
        guruChatHistory = updated
        guruPromptDraft = ""
        guruPreferences.edit().putString("chat_$missionScope", updated.joinToString("\n---\n")).apply()
        if (guruAutoSpeak) speakGuru(reply, guruLanguage)
    }
        val guruMicPermissionLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) {
            guruVoiceStatus = "Microphone permitted. Tap Speak to Guru again."
        } else {
            guruVoiceStatus = "Microphone permission denied. Type your question below."
        }
    }
    val guruVoiceLauncher = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        val spoken = result.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
        if (ttsSpeaking) {
            guruVoiceStatus = "Voice playback is finishing. Tap Speak again when Guru has stopped."
        } else if (!spoken.isNullOrBlank() && !isAccidentalGuruFragment(spoken)) {
            guruVoiceStatus = "Heard: $spoken"
            submitGuruPrompt(spoken)
        } else if (!spoken.isNullOrBlank()) {
            guruVoiceStatus = "Ignored a short microphone fragment. Please speak a complete question."
        } else {
            guruVoiceStatus = "No voice input captured. Type your question below."
        }
    }
    fun launchGuruVoiceWithPermission() {
        val hasMic = ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        if (!hasMic) {
            guruMicPermissionLauncher.launch(Manifest.permission.RECORD_AUDIO)
            return
        }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, guruLanguage.localeTag)
        }
        guruVoiceLauncher.launch(intent)
    }
    var busy by remember { mutableStateOf(false) }
    var status by remember { mutableStateOf("Connect Health Connect to read today's measured activity.") }
    var profileName by remember(session?.userId) { mutableStateOf("") }
    var profileGender by remember(session?.userId) { mutableStateOf("Prefer not to say") }
    var profileDateOfBirth by remember(session?.userId) { mutableStateOf("") }
    var profileHeightCm by remember(session?.userId) { mutableStateOf("") }
    var profileCurrentWeightKg by remember(session?.userId) { mutableStateOf("") }
    var profileTargetWeightKg by remember(session?.userId) { mutableStateOf("") }
    var profileStartingWeightKg by remember(session?.userId) { mutableStateOf("") }
    var profilePrimaryWellnessGoal by remember(session?.userId) { mutableStateOf("Improve overall fitness") }
    var profileAvatarUrl by remember(session?.userId) { mutableStateOf("") }
    var profileVersion by remember(session?.userId) { mutableStateOf(0L) }
    var profileIsStale by remember(session?.userId) { mutableStateOf(true) }
    var profileSyncStatus by remember(session?.userId) { mutableStateOf("Sign in to load your shared member profile.") }
    val androidDeviceId = remember { PerSourceTelemetryLedger.deviceId(context) }
    var perSourceMetrics by remember(session?.userId) { mutableStateOf<List<PerSourceDailyMetric>>(emptyList()) }
    var watchSyncStatus by remember { mutableStateOf(PerSourceTelemetryLedger.watchSyncStatusText(emptyList(), healthReady = false)) }
    val verifiedProfileCache = remember { context.getSharedPreferences("gativx_verified_profile_cache", Context.MODE_PRIVATE) }
    val profilePhotoPreferences = remember { context.getSharedPreferences("gativx_member_profile_photo", Context.MODE_PRIVATE) }
    var profilePhotoPath by remember(missionScope) { mutableStateOf(profilePhotoPreferences.getString(memberProfilePhotoPreferenceKey(session?.userId), null)) }
    var profilePhotoBitmap by remember { mutableStateOf<Bitmap?>(null) }
    var remoteAvatarBitmap by remember(session?.userId) { mutableStateOf<Bitmap?>(null) }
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
    LaunchedEffect(profileAvatarUrl, session?.userId) {
        val cleanUrl = GativxMemberProfileRules.sanitizeAvatarUrl(profileAvatarUrl)
        val expectedUser = session?.userId
        remoteAvatarBitmap = if (cleanUrl == null || expectedUser == null) {
            null
        } else {
            withContext(Dispatchers.IO) {
                runCatching {
                    val conn = (URL(cleanUrl).openConnection() as HttpURLConnection).apply {
                        connectTimeout = 6_000
                        readTimeout = 6_000
                    }
                    conn.inputStream.use { BitmapFactory.decodeStream(it) }
                }.getOrNull()
            }?.takeIf { session?.userId == expectedUser }
        }
    }
    var activeWalk by remember { mutableStateOf<WalkOnSession?>(null) }
    var hasForeignActiveWalk by remember { mutableStateOf(false) }
    var latestWalk by remember { mutableStateOf<WalkOnSession?>(null) }
    var pendingWalkCount by remember { mutableStateOf(0) }
    var unassignedWalkCount by remember { mutableStateOf(0) }
    var walkStatus by remember { mutableStateOf("WalkOn is ready. Start a walk when you are outdoors.") }
    var walkSyncBusy by remember { mutableStateOf(false) }
    var walkRevision by remember { mutableStateOf(0) }

    LaunchedEffect(Unit) {
        session = withContext(Dispatchers.IO) { SessionVault.load(context) }
        sessionLoaded = true
    }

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
                "Starting WalkOn GPS and hardware step tracking…"
            } else {
                "Starting WalkOn hardware step-only tracking. GPS permission was not granted."
            }
        } else {
            walkStatus = "Grant precise location for GPS tracking or Activity Recognition for hardware step-only tracking."
        }
    }

    fun startWalkOn() {
        val existingWalk = WalkOnStore.active(context)
        if (existingWalk != null && existingWalk.ownerUserId != session?.userId) {
            walkStatus = "A WalkOn activity belongs to another account or was recorded offline. Finish or explicitly assign it before starting another activity."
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
            walkStatus = "Starting WalkOn GPS and measured hardware step tracking…"
        } else {
            locationPermissionLauncher.launch(requested.toTypedArray())
        }
    }

    fun stopWalkOn() {
        context.startService(
            Intent(context, WalkOnLocationService::class.java).setAction(WalkOnLocationService.ACTION_STOP)
        )
        walkStatus = "Finishing and saving your WalkOn activity…"
    }

    fun syncWalkOnRoutes() {
        val currentSession = session ?: run {
            walkStatus = "Sign in to back up saved WalkOn activities."
            return
        }
        val pending = WalkOnStore.pendingFor(context, currentSession.userId)
        if (pending.isEmpty()) {
            walkStatus = if (WalkOnStore.unassigned(context).isNotEmpty()) {
                "Some activities were recorded while signed out. Assign them to this account explicitly before upload."
            } else {
                "All saved WalkOn activities for this account are already backed up."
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
                walkStatus = "WalkOn activity backup complete. Your GPS routes and step-only activities are in your GATIVX account."
                WalkOnStore.setStatus(context, walkStatus)
            } catch (error: Exception) {
                session = SessionVault.load(context) ?: currentSession
                walkStatus = error.message ?: "WalkOn cloud backup failed. Your encrypted local activity remains saved."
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

    LaunchedEffect(walkRevision, session?.userId, sessionLoaded) {
        if (!sessionLoaded) return@LaunchedEffect
        val userId = session?.userId
        val result = withContext(Dispatchers.IO) {
            val storedActive = WalkOnStore.active(context)
            val resolvedActive = storedActive?.takeIf { it.ownerUserId == userId }
            val resolvedForeign = storedActive != null && storedActive.ownerUserId != userId
            val resolvedLatest = if (userId != null) {
                WalkOnStore.completedFor(context, userId).firstOrNull()
            } else {
                WalkOnStore.unassigned(context).firstOrNull()
            }
            val resolvedPending = userId?.let { WalkOnStore.pendingFor(context, it).size } ?: 0
            val resolvedUnassigned = WalkOnStore.unassigned(context).size
            val resolvedStatus = WalkOnStore.status(context)
            listOf(resolvedActive, resolvedForeign, resolvedLatest, resolvedPending, resolvedUnassigned, resolvedStatus)
        }
        activeWalk = result[0] as? WalkOnSession
        hasForeignActiveWalk = result[1] as Boolean
        latestWalk = result[2] as? WalkOnSession
        pendingWalkCount = result[3] as Int
        unassignedWalkCount = result[4] as Int
        walkStatus = result[5] as String
    }

    fun saveVerifiedProfileCache(userId: String, profile: GativxMemberProfile) {
        val json = JSONObject()
            .put("display_name", profile.displayName ?: JSONObject.NULL)
            .put("avatar_url", profile.avatarUrl ?: JSONObject.NULL)
            .put("gender", profile.gender ?: JSONObject.NULL)
            .put("date_of_birth", profile.dateOfBirth ?: JSONObject.NULL)
            .put("height_cm", profile.heightCm ?: JSONObject.NULL)
            .put("current_weight_kg", profile.currentWeightKg ?: JSONObject.NULL)
            .put("target_weight_kg", profile.targetWeightKg ?: JSONObject.NULL)
            .put("starting_weight_kg", profile.startingWeightKg ?: JSONObject.NULL)
            .put("profile_version", profile.profileVersion)
            .put("primary_wellness_goal", profile.primaryWellnessGoal ?: JSONObject.NULL)
        verifiedProfileCache.edit().putString("profile_$userId", json.toString()).apply()
    }

    fun applyCachedVerifiedProfileReadOnly(userId: String): Boolean {
        val raw = verifiedProfileCache.getString("profile_$userId", null) ?: return false
        return runCatching {
            val row = JSONObject(raw)
            fun optText(k: String): String = row.optString(k).takeIf { it.isNotBlank() && it != "null" }.orEmpty()
            fun optNum(k: String): String = if (row.has(k) && !row.isNull(k)) row.optDouble(k).takeIf { it.isFinite() }?.toString().orEmpty() else ""
            profileName = optText("display_name")
            profileAvatarUrl = GativxMemberProfileRules.sanitizeAvatarUrl(optText("avatar_url")).orEmpty()
            profileGender = GativxMemberProfileRules.displayGender(optText("gender").ifEmpty { null })
            profileDateOfBirth = optText("date_of_birth")
            profileHeightCm = optNum("height_cm")
            profileCurrentWeightKg = optNum("current_weight_kg")
            profileTargetWeightKg = optNum("target_weight_kg")
            profileStartingWeightKg = optNum("starting_weight_kg")
            profilePrimaryWellnessGoal = optText("primary_wellness_goal").ifEmpty { "Improve overall fitness" }
            profileVersion = row.optLong("profile_version", 0L)
            profileIsStale = true
            true
        }.getOrDefault(false)
    }

    suspend fun refreshMemberProfile(userId: String) {
        val currentSession = session ?: return
        if (currentSession.userId != userId) return
        profileSyncStatus = "Loading authoritative cloud profile…"
        profileIsStale = true
        try {
            val (activeSession, remote) = SupabaseApi.fetchMemberProfile(context, currentSession)
            if (session?.userId != userId) return
            SessionVault.save(context, activeSession)
            session = activeSession
            if (remote == null) {
                if (!applyCachedVerifiedProfileReadOnly(userId)) {
                    profileName = ""
                    profileAvatarUrl = ""
                    profileGender = "Prefer not to say"
                    profileDateOfBirth = ""
                    profileHeightCm = ""
                    profileCurrentWeightKg = ""
                    profileTargetWeightKg = ""
                    profileStartingWeightKg = ""
                    profilePrimaryWellnessGoal = "Improve overall fitness"
                    profileVersion = 0L
                }
                profileIsStale = true
                missionProfile = missionProfileStore.load(userId)
                profileSyncStatus = "No cloud profile row found. ${GativxMemberProfileRules.CLOUD_WRITE_LOCK_MESSAGE}."
            } else if (remote.profileVersion <= 0) {
                profileName = remote.displayName.orEmpty()
                profileAvatarUrl = GativxMemberProfileRules.sanitizeAvatarUrl(remote.avatarUrl).orEmpty()
                profileGender = GativxMemberProfileRules.displayGender(remote.gender)
                profileDateOfBirth = remote.dateOfBirth.orEmpty()
                profileHeightCm = remote.heightCm?.toString().orEmpty()
                profileCurrentWeightKg = remote.currentWeightKg?.toString().orEmpty()
                profileTargetWeightKg = remote.targetWeightKg?.toString().orEmpty()
                profileStartingWeightKg = remote.startingWeightKg?.toString().orEmpty()
                profilePrimaryWellnessGoal = remote.primaryWellnessGoal ?: "Improve overall fitness"
                profileVersion = 0L
                profileIsStale = true
                saveVerifiedProfileCache(userId, remote)
                missionProfile = missionProfileStore.load(userId).copy(
                    startingWeightKg = remote.startingWeightKg,
                    targetWeightKg = remote.targetWeightKg
                )
                profileSyncStatus = "${GativxMemberProfileRules.CLOUD_WRITE_LOCK_MESSAGE}. Canonical profile loaded read-only."
            } else {
                profileName = remote.displayName.orEmpty()
                profileAvatarUrl = GativxMemberProfileRules.sanitizeAvatarUrl(remote.avatarUrl).orEmpty()
                profileGender = GativxMemberProfileRules.displayGender(remote.gender)
                profileDateOfBirth = remote.dateOfBirth.orEmpty()
                profileHeightCm = remote.heightCm?.toString().orEmpty()
                profileCurrentWeightKg = remote.currentWeightKg?.toString().orEmpty()
                profileTargetWeightKg = remote.targetWeightKg?.toString().orEmpty()
                profileStartingWeightKg = remote.startingWeightKg?.toString().orEmpty()
                profilePrimaryWellnessGoal = remote.primaryWellnessGoal ?: "Improve overall fitness"
                profileVersion = remote.profileVersion
                profileIsStale = false
                saveVerifiedProfileCache(userId, remote)
                missionProfile = missionProfileStore.load(userId).copy(
                    startingWeightKg = remote.startingWeightKg,
                    targetWeightKg = remote.targetWeightKg
                )
                profileSyncStatus = "Verified cloud profile · version ${remote.profileVersion}. ${GativxMemberProfileRules.CLOUD_WRITE_LOCK_MESSAGE}."
            }
        } catch (error: Exception) {
            // Preserve the last successfully hydrated profile on transient/offline errors.
            // Mark it stale so edits and profile-dependent analysis remain paused.
            if (session?.userId == userId) {
                applyCachedVerifiedProfileReadOnly(userId)
                profileIsStale = true
                profileSyncStatus = "Profile refresh unavailable; last verified profile is retained read-only. ${error.message ?: "Retry when connected."}"
            }
        }
    }

    fun saveMemberProfile() {
        // Explicit profile write lock: Android must not issue unverified cloud profile RPC writes
        // until the backend RPC contract is approved and verified.
        val currentSession = session ?: run {
            profileSyncStatus = "Sign in to load your shared member profile."
            return
        }
        if (currentSession.userId.isNotBlank()) {
            profileSyncStatus = GativxMemberProfileRules.CLOUD_WRITE_LOCK_MESSAGE
        }
    }

    LaunchedEffect(session?.userId, LocalDate.now()) {
        val activeSession = session
        if (activeSession == null) {
            waterMl = 0
            hydrationSyncStatus = "Sign in to sync hydration across devices."
            return@LaunchedEffect
        }
        hydrationSyncStatus = "Loading shared hydration total…"
        try {
            val result = SupabaseApi.fetchWaterIntake(context, activeSession, LocalDate.now().toString())
            session = result.first
            waterMl = result.second
            hydrationSyncStatus = "Synced with your GATIVX account."
        } catch (error: Exception) {
            hydrationSyncStatus = "Hydration sync unavailable: ${error.message ?: "check connection"}"
        }
    }

    fun addSharedWater(amountMl: Int) {
        val activeSession = session
        if (activeSession == null) {
            hydrationSyncStatus = "Sign in before logging water. Nothing was saved locally."
            return
        }
        if (hydrationSaving) return
        hydrationSaving = true
        hydrationSyncStatus = "Saving hydration entry…"
        scope.launch {
            try {
                val result = SupabaseApi.addWaterIntake(context, activeSession, LocalDate.now().toString(), amountMl)
                session = result.first
                waterMl = result.second
                hydrationSyncStatus = "Synced with your GATIVX account."
            } catch (error: Exception) {
                hydrationSyncStatus = "Not synced: ${error.message ?: "try again"}"
            } finally {
                hydrationSaving = false
            }
        }
    }

    LaunchedEffect(session?.userId) {
        val userId = session?.userId
        profileName = ""
        profileAvatarUrl = ""
        profileGender = "Prefer not to say"
        profileDateOfBirth = ""
        profileHeightCm = ""
        profileCurrentWeightKg = ""
        profileTargetWeightKg = ""
        profileStartingWeightKg = ""
        profilePrimaryWellnessGoal = "Improve overall fitness"
        profileVersion = 0L
        profileIsStale = true
        perSourceMetrics = emptyList()
        missionProfile = missionProfileStore.load(userId ?: "guest")
        if (userId == null) {
            profileSyncStatus = "Sign in to load your shared member profile."
            return@LaunchedEffect
        }
        applyCachedVerifiedProfileReadOnly(userId)
        perSourceMetrics = PerSourceTelemetryLedger.loadForUser(context, userId)
        refreshMemberProfile(userId)
        runCatching {
            val activeSession = session ?: return@runCatching
            val (refreshed, remoteMetrics) = SupabaseApi.fetchRemotePerSourceMetrics(context, activeSession, androidDeviceId)
            if (session?.userId == userId) {
                SessionVault.save(context, refreshed)
                session = refreshed
                perSourceMetrics = PerSourceTelemetryLedger.saveForUser(context, userId, remoteMetrics)
            }
        }
        if (WalkOnStore.pendingFor(context, userId).isNotEmpty()) {
            syncWalkOnRoutes()
        }
    }

    suspend fun refreshHealthData() {
        val client = healthClient ?: return
        val granted = client.permissionController.getGrantedPermissions()
        val canReadSteps = HealthPermission.getReadPermission(StepsRecord::class) in granted
        val canReadEnergy = HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class) in granted
        val canReadExercise = HealthPermission.getReadPermission(ExerciseSessionRecord::class) in granted
        val canReadWeight = HealthPermission.getReadPermission(WeightRecord::class) in granted
        val canReadHeartRate = HealthPermission.getReadPermission(HeartRateRecord::class) in granted
        val canReadOxygen = HealthPermission.getReadPermission(OxygenSaturationRecord::class) in granted
        val canReadBloodPressure = HealthPermission.getReadPermission(BloodPressureRecord::class) in granted
        val canReadSleep = HealthPermission.getReadPermission(SleepSessionRecord::class) in granted
        if (!canReadSteps && !canReadEnergy && !canReadExercise && !canReadWeight &&
            !canReadHeartRate && !canReadOxygen && !canReadBloodPressure && !canReadSleep) {
            healthReady = false
            watchSyncStatus = PerSourceTelemetryLedger.watchSyncStatusText(emptyList(), healthReady = false)
            status = "Permission needed. Grant at least one requested Health Connect data permission to continue."
            session?.let { current ->
                runCatching {
                    val refreshed = SupabaseApi.reportHealthSourceStatus(
                        context, current, androidDeviceId, "permission_needed",
                        "No requested Health Connect read permission is currently granted."
                    )
                    SessionVault.save(context, refreshed); session = refreshed
                }
            }
            return
        }
        val zone = ZoneId.systemDefault()
        val today = LocalDate.now(zone)
        val start = today.atStartOfDay(zone).toInstant()
        val end = today.plusDays(1).atStartOfDay(zone).toInstant()
        var stepOriginPackage: String? = null
        var watchDetected = false
        steps = if (canReadSteps) {
            val response = client.aggregate(
                AggregateRequest(metrics = setOf(StepsRecord.COUNT_TOTAL), timeRangeFilter = TimeRangeFilter.between(start, end))
            )
            runCatching {
                val records = client.readRecords(
                    ReadRecordsRequest(StepsRecord::class, timeRangeFilter = TimeRangeFilter.between(start, end))
                ).records
                stepOriginPackage = records.lastOrNull()?.metadata?.dataOrigin?.packageName
                watchDetected = records.any { record ->
                    PerSourceTelemetryLedger.isWatchOrigin(
                        packageName = record.metadata.dataOrigin.packageName,
                        hasWearableDeviceType = record.metadata.device?.type == Device.TYPE_WATCH
                    )
                }
            }
            response[StepsRecord.COUNT_TOTAL]
        } else null
        activeEnergy = if (canReadEnergy) {
            val response = client.aggregate(
                AggregateRequest(metrics = setOf(ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL), timeRangeFilter = TimeRangeFilter.between(start, end))
            )
            runCatching {
                val records = client.readRecords(
                    ReadRecordsRequest(ActiveCaloriesBurnedRecord::class, timeRangeFilter = TimeRangeFilter.between(start, end))
                ).records
                if (stepOriginPackage == null) {
                    stepOriginPackage = records.lastOrNull()?.metadata?.dataOrigin?.packageName
                }
                if (!watchDetected) {
                    watchDetected = records.any { record ->
                        PerSourceTelemetryLedger.isWatchOrigin(
                            packageName = record.metadata.dataOrigin.packageName,
                            hasWearableDeviceType = record.metadata.device?.type == Device.TYPE_WATCH
                        )
                    }
                }
            }
            response[ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL]?.inKilocalories
        } else null
        exerciseSessions = if (canReadExercise) {
            client.readRecords(
                ReadRecordsRequest(ExerciseSessionRecord::class, timeRangeFilter = TimeRangeFilter.between(start, end))
            ).records
        } else emptyList()
        heartPoints = HealthRingMetrics.heartPoints(
            exerciseSessions.map { ExerciseInterval(it.startTime, it.endTime) }
        )

        // Read the same normalized vital metrics used by iOS HealthKit.
        val telemetryBatch = JSONArray()
        fun sourceDevice(metadata: androidx.health.connect.client.records.metadata.Metadata): String {
            val device = metadata.device
            return listOfNotNull(
                device?.manufacturer?.takeIf { it.isNotBlank() },
                device?.model?.takeIf { it.isNotBlank() },
                device?.type?.let { "type=$it" },
                metadata.dataOrigin.packageName.takeIf { it.isNotBlank() }
            ).joinToString(" ").ifBlank { androidDeviceId }
        }
        fun addTelemetry(
            metric: String, value: Any, unit: String, recordedAt: Instant, endedAt: Instant,
            recordId: String, device: String
        ) {
            telemetryBatch.put(JSONObject()
                .put("member_id", JSONObject.NULL) // Never guess a family member; supply only a verified family_members.id.
                .put("source_device", device)
                .put("source_platform", "android_health_connect")
                .put("metric_type", metric)
                .put("value", value)
                .put("unit", unit)
                .put("recorded_at", recordedAt.toString())
                .put("ended_at", endedAt.toString())
                .put("source_record_id", recordId))
        }
        if (canReadWeight) {
            val weightStart = Instant.now().minusSeconds(30L * 24 * 60 * 60)
            client.readRecords(
                ReadRecordsRequest(
                    WeightRecord::class,
                    timeRangeFilter = TimeRangeFilter.between(weightStart, Instant.now())
                )
            ).records.forEach { record ->
                val weightKg = record.weight.inKilograms
                if (weightKg.isFinite() && weightKg in 20.0..500.0) {
                    addTelemetry(
                        "weight", weightKg, "kg", record.time, record.time,
                        record.metadata.id, sourceDevice(record.metadata)
                    )
                }
            }
        }
        if (canReadHeartRate) {
            client.readRecords(ReadRecordsRequest(HeartRateRecord::class, timeRangeFilter = TimeRangeFilter.between(start, end)))
                .records.forEach { record ->
                    val device = sourceDevice(record.metadata)
                    record.samples.forEach { sample ->
                        addTelemetry("heart_rate", sample.beatsPerMinute, "bpm", sample.time, sample.time,
                            "${record.metadata.id}:${sample.time}", device)
                    }
                }
        }
        if (canReadOxygen) {
            client.readRecords(ReadRecordsRequest(OxygenSaturationRecord::class, timeRangeFilter = TimeRangeFilter.between(start, end)))
                .records.forEach { record ->
                    addTelemetry("spo2", record.percentage.value, "percent", record.time, record.time,
                        record.metadata.id, sourceDevice(record.metadata))
                }
        }
        if (canReadBloodPressure) {
            client.readRecords(ReadRecordsRequest(BloodPressureRecord::class, timeRangeFilter = TimeRangeFilter.between(start, end)))
                .records.forEach { record ->
                    val device = sourceDevice(record.metadata)
                    addTelemetry("bp_systolic", record.systolic.inMillimetersOfMercury, "mmHg",
                        record.time, record.time, "${record.metadata.id}:systolic", device)
                    addTelemetry("bp_diastolic", record.diastolic.inMillimetersOfMercury, "mmHg",
                        record.time, record.time, "${record.metadata.id}:diastolic", device)
                }
        }
        if (canReadSleep) {
            client.readRecords(ReadRecordsRequest(SleepSessionRecord::class, timeRangeFilter = TimeRangeFilter.between(start, end)))
                .records.forEach { record ->
                    val device = sourceDevice(record.metadata)
                    record.stages.forEach { stage ->
                        val stageName = when (stage.stage) {
                            SleepSessionRecord.STAGE_TYPE_AWAKE -> "awake"
                            SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED -> "awake_in_bed"
                            SleepSessionRecord.STAGE_TYPE_SLEEPING -> "asleep_unspecified"
                            SleepSessionRecord.STAGE_TYPE_OUT_OF_BED -> "out_of_bed"
                            SleepSessionRecord.STAGE_TYPE_LIGHT -> "core"
                            SleepSessionRecord.STAGE_TYPE_DEEP -> "deep"
                            SleepSessionRecord.STAGE_TYPE_REM -> "rem"
                            else -> "unknown"
                        }
                        addTelemetry("sleep_stage", stageName, "stage", stage.startTime, stage.endTime,
                            "${record.metadata.id}:${stage.startTime}:${stage.stage}", device)
                    }
                }
        }
        measuredDate = today.toString()
        val syncNow = Instant.now().toString()
        measuredAt = syncNow
        healthReady = true
        val activeMemberId = session?.userId
        val localMetric = PerSourceDailyMetric(
            userId = activeMemberId ?: "local",
            localDate = measuredDate,
            sourcePlatform = DailyTelemetrySource.ANDROID_HEALTH_CONNECT.wireValue,
            deviceId = androidDeviceId,
            steps = steps,
            activeKcal = activeEnergy,
            syncedAt = syncNow,
            originApp = stepOriginPackage ?: "health_connect",
            watchCompanionDetected = watchDetected
        )
        val todaySnapshotMetrics = if (activeMemberId != null) {
            val saved = PerSourceTelemetryLedger.saveForUser(context, activeMemberId, listOf(localMetric))
            perSourceMetrics = saved
            saved.filter { it.localDate == measuredDate }
        } else {
            perSourceMetrics = PerSourceTelemetryLedger.upsert(perSourceMetrics, listOf(localMetric))
            perSourceMetrics.filter { it.localDate == measuredDate }
        }
        watchSyncStatus = PerSourceTelemetryLedger.watchSyncStatusText(todaySnapshotMetrics, healthReady = true)
        if (canReadWeight && activeMemberId != null) {
            missionProfileStore.readLatestHealthConnectWeight(activeMemberId, client)
            if (session?.userId == activeMemberId) {
                missionProfile = missionProfileStore.load(activeMemberId)
            }
        }
        status = when {
            steps == null && activeEnergy == null && heartPoints == null && telemetryBatch.length() == 0 ->
                "Health Connect is connected, but it has no measured values for the permitted data types today."
            !canReadSteps || !canReadEnergy || !canReadExercise || !canReadWeight ||
                !canReadHeartRate || !canReadOxygen || !canReadBloodPressure || !canReadSleep ->
                "Partial Health Connect access. Available measured values were refreshed; ungranted metrics remain unknown."
            else -> "Measured Health Connect data refreshed. No estimates have been added."
        }

        // A successful device read should not require a second manual button press
        // to reach the signed-in member's private GATIVX account.
        val currentSession = session
        if (currentSession != null) {
            val snapshot = DailyHealthSnapshot(
                measuredDate,
                steps,
                activeEnergy,
                measuredAt ?: Instant.now().toString()
            )
            try {
                var refreshedSession = SupabaseApi.syncDaily(context, currentSession, snapshot)
                if (exerciseSessions.isNotEmpty()) {
                    refreshedSession = SupabaseApi.syncExerciseSessions(context, refreshedSession, exerciseSessions, androidDeviceId)
                }
                if (telemetryBatch.length() > 0) {
                    refreshedSession = SupabaseApi.syncTelemetryMeasurements(context, refreshedSession, telemetryBatch)
                }
                val vitalPermissionMissing = !canReadHeartRate || !canReadOxygen || !canReadBloodPressure || !canReadSleep
                refreshedSession = SupabaseApi.reportHealthSourceStatus(
                    context, refreshedSession, androidDeviceId,
                    if (vitalPermissionMissing) "permission_needed" else if (telemetryBatch.length() == 0) "no_data" else "ready",
                    if (vitalPermissionMissing) "One or more requested vital/sleep permissions are not granted." else null
                )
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
        val sdkStatus = withContext(Dispatchers.IO) {
            HealthConnectClient.getSdkStatus(context, HEALTH_CONNECT_PROVIDER)
        }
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
                scope.launch {
                    session?.let { current ->
                        runCatching {
                            val refreshed = SupabaseApi.reportHealthSourceStatus(
                                context, current, androidDeviceId, "unavailable", "Health Connect SDK is unavailable on this device."
                            )
                            SessionVault.save(context, refreshed); session = refreshed
                        }
                    }
                }
            }
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> {
                status = "Please update Health Connect from Google Play, then retry."
                healthReady = false
                scope.launch {
                    session?.let { current ->
                        runCatching {
                            val refreshed = SupabaseApi.reportHealthSourceStatus(
                                context, current, androidDeviceId, "unavailable", "Health Connect provider update is required on this device."
                            )
                            SessionVault.save(context, refreshed); session = refreshed
                        }
                    }
                }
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

    fun requestPasswordReset() {
        val cleanEmail = email.trim()
        if (cleanEmail.isBlank()) {
            status = "Enter your registered email address first."
            return
        }
        scope.launch {
            busy = true
            try {
                SupabaseApi.sendPasswordReset(cleanEmail)
                status = "If this email belongs to a GATIVX account, a reset link has been sent. Open the latest email link and complete the new-password form on the GATIVX Web Hub."
            } catch (error: Exception) {
                status = error.message ?: "Password recovery could not be requested. Please try again."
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
        colorScheme = if (isNightAppearance) darkColorScheme(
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
        ) else lightColorScheme(
            primary = Color(0xFFE85B16),
            onPrimary = Color.White,
            secondary = Color(0xFFB64A12),
            background = Color(0xFFF7F7F5),
            surface = Color.White,
            onSurface = Color(0xFF17212B),
            onBackground = Color(0xFF17212B),
            surfaceVariant = Color(0xFFECEFF1),
            onSurfaceVariant = Color(0xFF53616D),
            outline = Color(0xFFB8C0C7),
            error = Color(0xFFB3261E)
        )
    ){
        Surface(Modifier.fillMaxSize(), color = if (isNightAppearance) Color(0xFF0B1115) else Color(0xFFF7F7F5)) {
            Column(
                modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                val activeModuleId = GativxModuleCatalog.resolve(selectedFeature)
                val isHomeModule = activeModuleId == GativxModuleId.DASHBOARD
                val isActivityWorkoutModule = activeModuleId == GativxModuleId.ACTIVITY_WORKOUT
                val isGuruModule = activeModuleId == GativxModuleId.GURU_MODE
                val isMissionModule = activeModuleId == GativxModuleId.MY_GOALS_MISSIONS
                val showCloudAuthCard = activeModuleId == GativxModuleId.SETTINGS
                val completedWalksForUser = session?.userId?.let { WalkOnStore.completedFor(context, it) } ?: emptyList()

                if (isHomeModule) {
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
                                    .clickable { if (selectedFeature == "Profile") profilePhotoPicker.launch("image/*") else selectedFeature = "Profile" },
                                contentAlignment = Alignment.Center
                            ) {
                                val photo = profilePhotoBitmap ?: remoteAvatarBitmap
                                if (photo != null) {
                                    Image(
                                        bitmap = photo.asImageBitmap(),
                                        contentDescription = "Member profile photo",
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize().clip(CircleShape)
                                    )
                                } else {
                                    Text(
                                        profileName.trim().firstOrNull()?.uppercase() ?: "+",
                                        color = Color.White,
                                        fontSize = 26.sp,
                                        fontWeight = FontWeight.Black
                                    )
                                }
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                Text("GATIVX™", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontSize = 25.sp, fontWeight = FontWeight.Black)
                                GativxAcronymText(isNight = true, fontSizeSp = 7f)
                                Text("${profileName.trim().takeIf { it.isNotEmpty() } ?: "Welcome back"} 👋", color = Color.White, fontSize = 17.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                                Text("Every step moves you closer to your purpose.", color = Color(0xFFD5E0E3), fontSize = 10.sp)
                                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                                    Text(
                                        if (profilePhotoBitmap != null) "PREVIEW PHOTO · PROFILE TO CHANGE" else "OPEN PROFILE PHOTO",
                                        color = Color(GativxAndroidPalette.BRAND_LIME_ARGB),
                                        fontSize = 8.sp,
                                        fontWeight = FontWeight.Bold,
                                        modifier = Modifier.clickable { selectedFeature = "Profile" }
                                    )
                                    Text("MODULES (16) ▾", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontSize = 9.sp, fontWeight = FontWeight.Black, modifier = Modifier.clickable { showModulesDialog = true })
                                }
                            }
                        }
                    }
                } else {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Text(selectedFeature.uppercase(), color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontWeight = FontWeight.Black, fontSize = 12.sp)
                        Text("MODULES (16) ▾", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontSize = 10.sp, fontWeight = FontWeight.Black, modifier = Modifier.clickable { showModulesDialog = true })
                    }
                }

                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                    listOf("Home", "Activity", "Mission", "Community", "Profile").forEach { feature ->
                        val tabModuleId = GativxModuleCatalog.resolve(feature)
                        val isSelectedTab = if (feature == "Profile") selectedFeature == "Profile" else activeModuleId == tabModuleId
                        Button(
                            onClick = { selectedFeature = feature },
                            modifier = Modifier.weight(1f),
                            contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 2.dp, vertical = 10.dp),
                            colors = ButtonDefaults.buttonColors(
                                containerColor = if (isSelectedTab) Color(GativxAndroidPalette.BRAND_ORANGE_ARGB) else Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB),
                                contentColor = if (isSelectedTab) Color(0xFF0B1115) else Color(GativxAndroidPalette.PRIMARY_TEXT_ARGB)
                            )
                        ) { Text(if (feature == "Community") "Community · Soon" else feature, fontSize = 9.sp, fontWeight = FontWeight.Bold, maxLines = 1) }
                    }
                }
                when {
                    isGuruModule -> Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text("GATI GURU · TALKING COACH", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Black, fontSize = 18.sp)
                            Text("Voice input, spoken replies, and text fallback in English or मराठी. Data is isolated per member.", color = Color.White, fontSize = 12.sp)
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                GativxGuruLanguage.supported.forEach { lang ->
                                    Button(
                                        onClick = {
                                            guruLanguage = lang
                                            guruPreferences.edit().putString("lang_$missionScope", lang.localeTag).apply()
                                        },
                                        modifier = Modifier.weight(1f),
                                        contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 2.dp, vertical = 6.dp),
                                        colors = ButtonDefaults.buttonColors(
                                            containerColor = if (guruLanguage == lang) Color(GativxAndroidPalette.BRAND_ORANGE_ARGB) else Color(0xFF34434B),
                                            contentColor = if (guruLanguage == lang) Color(0xFF101820) else Color.White
                                        )
                                    ) { Text(lang.nativeLabel, fontSize = 10.sp, fontWeight = FontWeight.Bold, maxLines = 1) }
                                }
                            }
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Button(
                                    onClick = {
                                        if (ttsSpeaking) {
                                            guruVoiceStatus = "Wait until Guru finishes speaking before using the microphone."
                                            return@Button
                                        }
                                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                                            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, guruLanguage.localeTag)
                                            putExtra(RecognizerIntent.EXTRA_PROMPT, guruLanguage.speakLabel)
                                        }
                                        runCatching { guruVoiceLauncher.launch(intent) }.onFailure {
                                            guruVoiceStatus = "Speech recognizer unavailable on this device. Type below."
                                        }
                                    },
                                    modifier = Modifier.weight(1f),
                                    colors = ButtonDefaults.buttonColors(containerColor = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), contentColor = Color(0xFF101820))
                                ) { Text(if (ttsSpeaking) "Guru speaking…" else guruLanguage.speakLabel, fontSize = 11.sp, fontWeight = FontWeight.Bold) }
                                OutlinedButton(
                                    onClick = {
                                        val lastReply = guruChatHistory.lastOrNull { it.startsWith("GURU") }
                                        if (lastReply != null) speakGuru(lastReply.substringAfter(": "), guruLanguage)
                                        else ttsEngine?.stop()
                                    },
                                    modifier = Modifier.weight(1f)
                                ) { Text("Speak reply", color = Color.White, fontSize = 11.sp) }
                            }
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                                OutlinedTextField(
                                    value = guruPromptDraft,
                                    onValueChange = { guruPromptDraft = it },
                                    label = { Text(guruLanguage.inputHint) },
                                    singleLine = true,
                                    modifier = Modifier.weight(1f),
                                    colors = gativxOutlinedTextFieldColors()
                                )
                                Button(
                                    onClick = { submitGuruPrompt(guruPromptDraft) },
                                    enabled = guruPromptDraft.isNotBlank()
                                ) { Text("Ask") }
                            }
                            if (guruChatHistory.isNotEmpty()) {
                                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                    guruChatHistory.takeLast(4).forEach { msg ->
                                        Text(msg, color = Color.White, fontSize = 11.sp, modifier = Modifier.fillMaxWidth().background(Color(0xFF1B2830), RoundedCornerShape(10.dp)).padding(8.dp))
                                    }
                                    TextButtonCompat(text = "Clear member Guru chat", enabled = true, onClick = {
                                        guruChatHistory = emptyList()
                                        guruPreferences.edit().remove("chat_$missionScope").apply()
                                    })
                                }
                            }
                            Text(guruVoiceStatus, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                            Divider(color = Color(0xFF34434B))
                            TextButtonCompat(text = if (guruWorksheetExpanded) "Hide coaching worksheet" else "Open coaching worksheet (WHY / WHAT / WHEN / WHERE / HOW)", enabled = true, onClick = { guruWorksheetExpanded = !guruWorksheetExpanded })
                            if (guruWorksheetExpanded) {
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
                            }
                            Text("Your Guru notes and chats are isolated per signed-in member on this device.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                        }
                    }
                    selectedFeature == "Community" -> Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("COMMUNITY · COMING SOON", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontWeight = FontWeight.Black, fontSize = 16.sp)
                            Text("Community will be enabled when live backend wiring is ready. No posts, profiles or member data are shown yet.", color = Color.White, fontSize = 13.sp)
                        }
                    }
                    isMissionModule -> Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            Text("MY MISSION & HYDRATION", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 18.sp)
                            Text("YOUR PURPOSE. YOUR PACE.", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                                Box(modifier = Modifier.clickable {
                                    activeExplanation = "Hydration Progress (ml)" to "Logged $waterMl ml of your $waterGoalMl ml daily target for this member. Only drinks you explicitly log are counted."
                                }) {
                                    GativxProgressRing(
                                        progress = (waterMl.toFloat() / waterGoalMl.coerceAtLeast(1)).coerceIn(0f, 1f),
                                        color = Color(0xFF38BDF8),
                                        centerText = "$waterMl ml"
                                    )
                                }
                                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Text("WATER INTAKE · $waterMl / $waterGoalMl ml", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                                    Text("Tap ring for details", color = Color(0xFF38BDF8), fontSize = 10.sp)
                                    Text(hydrationSyncStatus, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                        Button(onClick = { addSharedWater(250) }, enabled = !hydrationSaving && session != null) {
                                            Text("+250 ml", fontSize = 10.sp)
                                        }
                                        Button(onClick = { addSharedWater(500) }, enabled = !hydrationSaving && session != null) {
                                            Text("+500 ml", fontSize = 10.sp)
                                        }
                                    }
                                }
                            }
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
                    selectedFeature == "Profile" -> Text("Member profile · Edit strictly in Profile · ${GativxMemberProfileRules.CLOUD_WRITE_LOCK_MESSAGE}.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                    isActivityWorkoutModule -> Text("Activity & Workout · WalkOn GPS routes (MapLibre + OpenStreetMap) & hardware step activities.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                    isHomeModule -> Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Image(
                            painter = painterResource(id = R.drawable.gativx_logo),
                            contentDescription = "Approved GATIVX master logo",
                            modifier = Modifier.size(88.dp),
                            contentScale = ContentScale.Fit
                        )
                        GativxAcronymText(isNight = isNightAppearance, fontSizeSp = 8f)
                    }
                    activeModuleId == GativxModuleId.SETTINGS -> Text("Appearance, Health Connect permissions, and Email/Password (Non-OTP) cloud settings.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                    activeModuleId != null -> GativxDedicatedModuleSection(
                        moduleId = activeModuleId,
                        isNightAppearance = isNightAppearance,
                        healthReady = healthReady,
                        steps = steps,
                        activeEnergy = activeEnergy,
                        measuredDate = measuredDate,
                        perSourceMetrics = perSourceMetrics,
                        watchSyncStatus = watchSyncStatus,
                        missionProfile = missionProfile,
                        memberMission = memberMission,
                        waterMl = waterMl,
                        waterGoalMl = waterGoalMl,
                        hydrationSyncStatus = hydrationSyncStatus,
                        hydrationSaving = hydrationSaving,
                        isSignedIn = session != null,
                        latestWalk = latestWalk,
                        completedWalks = completedWalksForUser,
                        onAddWater = { addSharedWater(it) },
                        onConnectHealthConnect = { connectHealthConnect() },
                        onOpenModule = { selectedFeature = it },
                        onStartWalkOn = { selectedFeature = GativxModuleId.ACTIVITY_WORKOUT.title; startWalkOn() },
                        onRequestExplanation = { activeExplanation = it },
                        acronymContent = { GativxAcronymText(isNight = isNightAppearance, fontSizeSp = 8f) }
                    )
                    else -> Text("Module route '$selectedFeature' is not registered. Choose a module from MODULES (16).", color = Color(0xFFFFB74D), fontSize = 12.sp)
                }
                if (isHomeModule) Text("YOUR DAILY MOVEMENT", color = Color.White, fontSize = 22.sp, fontWeight = FontWeight.Bold)
                if (isHomeModule) {
                    Card(modifier = Modifier.fillMaxWidth().clickable { selectedFeature = "Mission" }, colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                        Row(Modifier.fillMaxWidth().padding(14.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            GativxProgressRing(progress = missionProgress / 100f, color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), centerText = if (hasWeightProgress) "$missionProgress%" else "—")
                            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text("ACTIVE MISSION · ${missionProfile?.missionTitle ?: GativxMissionProfile.DEFAULT_CODENAME}", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontWeight = FontWeight.Bold)
                                Text(missionWeightStatus, color = Color.White, fontSize = 12.sp)
                                Text("Open Missions", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                            }
                        }
                    }
                }
                if (isHomeModule) {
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

                if (isHomeModule) {
                Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("TODAY'S MEASURED ACTIVITY", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        Text(measuredDate, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                            Box(modifier = Modifier.clickable {
                                activeExplanation = "Today's Steps (Health Connect)" to (steps?.let { "$it measured steps aggregated from Health Connect on device $androidDeviceId for $measuredDate. GATIVX never sums cross-device raw totals or fabricates missing steps." } ?: "Health Connect has not reported steps yet. Connect Health Connect or start a WalkOn session.")
                            }) {
                                GativxProgressRing(
                                    progress = ((steps ?: 0L).toFloat() / 10_000f).coerceIn(0f, 1f),
                                    color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
                                    centerText = if (!healthReady && status.startsWith("Connect Health Connect")) "Syncing" else steps?.toString() ?: "No data"
                                )
                            }
                            MetricTile("STEPS", if (!healthReady && status.startsWith("Connect Health Connect")) "Syncing Health Connect..." else steps?.toString() ?: "No data", Modifier.weight(1f))
                            Box(modifier = Modifier.clickable {
                                activeExplanation = "Today's Active Calories" to (activeEnergy?.let { "${it.toInt()} measured active kcal from Health Connect. No resting calories or estimates are substituted." } ?: "No measured active-energy sample is available today.")
                            }) {
                                GativxProgressRing(
                                    progress = ((activeEnergy ?: 0.0).toFloat() / 500f).coerceIn(0f, 1f),
                                    color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
                                    centerText = activeEnergy?.toInt()?.toString() ?: "No data"
                                )
                            }
                            MetricTile("ACTIVE ENERGY", if (!healthReady && status.startsWith("Connect Health Connect")) "Syncing Health Connect..." else activeEnergy?.let { "${it.toInt()} kcal" } ?: "No data", Modifier.weight(1f))
                        }
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                            Box(modifier = Modifier.clickable {
                                activeExplanation = "Today's Heart Points" to (heartPoints?.let { "$it points from verified Health Connect exercise-session minutes. GATIVX counts one point per measured exercise minute; overlapping sessions are counted once." } ?: "No verified Health Connect exercise session is available today.")
                            }) {
                                GativxProgressRing(
                                    progress = ((heartPoints ?: 0L).toFloat() / 30f).coerceIn(0f, 1f),
                                    color = Color(0xFFC5A16B),
                                    centerText = heartPoints?.toString() ?: "No data"
                                )
                            }
                            MetricTile("HEART POINTS", heartPoints?.toString() ?: "No data", Modifier.weight(1f))
                            MetricTile("EXERCISE TIME", heartPoints?.let { "$it min" } ?: "No data", Modifier.weight(1f))
                        }
                        val todaySources = perSourceMetrics.filter { it.localDate == measuredDate }
                        Row(
                            modifier = Modifier.fillMaxWidth()
                                .background(Color(0xFF0D1B2A), RoundedCornerShape(10.dp))
                                .padding(horizontal = 10.dp, vertical = 7.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                if (healthReady) "SOURCE BADGE · Health Connect · $androidDeviceId"
                                else "SOURCE BADGE · Awaiting Health Connect · $androidDeviceId",
                                color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Bold
                            )
                        }
                        if (todaySources.isNotEmpty()) {
                            todaySources.forEach { src ->
                                Text(
                                    "• ${src.sourceBadgeLabel()} -> ${src.steps ?: "—"} steps · ${src.activeKcal?.toInt() ?: "—"} kcal",
                                    color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                                    fontSize = 10.sp
                                )
                            }
                        }
                        Text(watchSyncStatus, color = Color(0xFFFFC66D), fontSize = 10.sp, fontWeight = FontWeight.SemiBold)
                        Text("Tap progress ring for source explanation", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontSize = 10.sp)
                        Button(
                            onClick = { connectHealthConnect() },
                            enabled = !busy,
                            modifier = Modifier.fillMaxWidth(),
                            colors = ButtonDefaults.buttonColors(containerColor = Color(GativxAndroidPalette.BRAND_LIME_ARGB), contentColor = Color(0xFF111820))
                        ) { Text("Connect / refresh Health Connect", fontWeight = FontWeight.Bold) }
                        Text(
                            if (healthReady) "SOURCE: HEALTH CONNECT · DEVICE $androidDeviceId" else "SOURCE: NOT CONNECTED",
                            color = if (healthReady) Color(GativxAndroidPalette.BRAND_LIME_ARGB) else Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
                }


                if (isActivityWorkoutModule) {
                Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("WalkOn · GPS + STEP ACTIVITY TRACKING", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        val foreignActiveWalk = hasForeignActiveWalk && activeWalk == null
                        if (foreignActiveWalk) {
                            Text("A WalkOn route from another account or an offline session is active. Its route details are hidden here.", color = Color(0xFFFFC66D), fontSize = 12.sp)
                            Button(onClick = { stopWalkOn() }, enabled = !busy && !walkSyncBusy, modifier = Modifier.fillMaxWidth()) {
                                Text("Finish active device route")
                            }
                        } else if (activeWalk != null) {
                            Text("ACTIVE WALK · %.2f km · %d GPS points · %d measured steps".format(activeWalk!!.distanceMeters / 1000.0, activeWalk!!.points.size, activeWalk!!.sessionSteps), color = Color.White, fontWeight = FontWeight.Bold)
                            OutlinedButton(
                                onClick = { startWalkOn() },
                                enabled = !busy && !walkSyncBusy,
                                modifier = Modifier.fillMaxWidth()
                            ) {
                                Text("Resume GPS tracking")
                            }
                            Button(onClick = { stopWalkOn() }, enabled = !busy && !walkSyncBusy, modifier = Modifier.fillMaxWidth()) {
                                Text("Finish & save WalkOn")
                            }
                        } else {
                            Text("Record a GPS route or a hardware step-only activity while your screen is locked. Precise location is used for route points; Activity Recognition enables measured steps.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                            Button(
                                onClick = { startWalkOn() },
                                enabled = !busy && !walkSyncBusy,
                                modifier = Modifier.fillMaxWidth(),
                                colors = ButtonDefaults.buttonColors(containerColor = Color(GativxAndroidPalette.BRAND_LIME_ARGB), contentColor = Color(0xFF111820))
                            ) { Text("Start WalkOn", fontWeight = FontWeight.Bold) }
                        }
                        val routePreviewPoints = activeWalk?.points?.takeIf { it.isNotEmpty() }
                            ?: latestWalk?.points?.takeIf { it.isNotEmpty() }
                            ?: emptyList()
                        WalkOnOsmStreetMapSection(
                            points = routePreviewPoints,
                            activeWalk = activeWalk,
                            latestWalk = latestWalk
                        )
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


                if (showCloudAuthCard) {
                Card(colors = CardDefaults.cardColors(containerColor = if (isNightAppearance) Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB) else Color.White)) {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        if (session == null || selectedFeature == "Settings") {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                Image(
                                    painter = painterResource(id = R.drawable.gativx_logo),
                                    contentDescription = "GATIVX approved brand logo",
                                    modifier = Modifier.size(76.dp),
                                    contentScale = ContentScale.Fit
                                )
                                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                    Text("GATIVX", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontSize = 23.sp, fontWeight = FontWeight.Black)
                                    GativxAcronymText(isNight = isNightAppearance, fontSizeSp = 7f)
                                    Text(GativxBrand.ATTRIBUTION, color = if (isNightAppearance) Color(0xFFD5E0E3) else Color(0xFF53616D), fontSize = 9.sp, fontWeight = FontWeight.SemiBold)
                                }
                            }
                            Text("APPEARANCE", color = if (isNightAppearance) Color.White else Color(0xFF17212B), fontWeight = FontWeight.Bold, fontSize = 11.sp)
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                listOf("system" to "Auto", "day" to "Day", "night" to "Night").forEach { (mode, label) ->
                                    Button(
                                        onClick = {
                                            appearanceMode = mode
                                            appearancePreferences.edit().putString("mode", mode).apply()
                                        },
                                        modifier = Modifier.weight(1f),
                                        colors = ButtonDefaults.buttonColors(
                                            containerColor = if (appearanceMode == mode) Color(GativxAndroidPalette.BRAND_ORANGE_ARGB) else if (isNightAppearance) Color(0xFF34434B) else Color(0xFFE7EBEF),
                                            contentColor = if (appearanceMode == mode) Color(0xFF101820) else if (isNightAppearance) Color.White else Color(0xFF17212B)
                                        )
                                    ) { Text(label, fontSize = 10.sp, fontWeight = FontWeight.Bold) }
                                }
                            }
                        }
                        Text("PRIVATE CLOUD BACKUP · Email/Password (Non-OTP)", color = if (isNightAppearance) Color.White else Color(0xFF17212B), fontWeight = FontWeight.Bold, fontSize = 11.sp)
                        if (session == null) {
                            Text(
                                if (isRegistering) "Create your free GATIVX account (Email/Password (Non-OTP)) to back up walks and measured telemetry privately."
                                else "Sign in with Email/Password (Non-OTP) to access your private GATIVX cloud backup.",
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
                                    text = "Forgot password?",
                                    enabled = !busy,
                                    onClick = { requestPasswordReset() }
                                )
                                TextButtonCompat(
                                    text = "New to GATIVX? Create a free account",
                                    enabled = !busy,
                                    onClick = { isRegistering = true; password = ""; confirmPassword = "" }
                                )
                            }
                        } else {
                            Text("Signed in · ${session?.userId?.take(8)}…", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB))
                            Text("Auth: Email/Password (Non-OTP) · Device: $androidDeviceId", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 9.sp, fontWeight = FontWeight.Bold)
                            Text(if (profileIsStale) "PROFILE READ-ONLY / UNVERIFIED · ${GativxMemberProfileRules.CLOUD_WRITE_LOCK_MESSAGE}" else "VERIFIED CLOUD PROFILE · VERSION $profileVersion", color = if (profileIsStale) Color(0xFFFFB74D) else Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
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
                                    enabled = !busy && !walkSyncBusy && activeWalk == null
                                ) { Text("Sign out") }
                            }
                        }
                    }
                }
                } else if (isHomeModule && session != null) {
                    Text(
                        "Account connected · Email/Password (Non-OTP) · Device $androidDeviceId",
                        color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                        fontSize = 10.sp
                    )
                }

                if (session != null && selectedFeature == "Profile") {
                    Card(colors = CardDefaults.cardColors(containerColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB))) {
                        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text("SHARED MEMBER PROFILE · Email/Password (Non-OTP)", color = Color(GativxAndroidPalette.BRAND_LIME_ARGB), fontWeight = FontWeight.Bold, fontSize = 10.sp)
                            Text(
                                GativxMemberProfileRules.CLOUD_WRITE_LOCK_MESSAGE,
                                color = Color(0xFFFFB74D),
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Bold
                            )
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                Box(
                                    modifier = Modifier.size(54.dp).clip(CircleShape)
                                        .background(Color(0xFF263B43))
                                        .border(2.dp, Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), CircleShape)
                                        .clickable { profilePhotoPicker.launch("image/*") },
                                    contentAlignment = Alignment.Center
                                ) {
                                    val avatar = profilePhotoBitmap ?: remoteAvatarBitmap
                                    if (avatar != null) {
                                        Image(bitmap = avatar.asImageBitmap(), contentDescription = "Member avatar", contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize().clip(CircleShape))
                                    } else {
                                        Text(profileName.trim().firstOrNull()?.uppercase() ?: "+", color = Color.White, fontWeight = FontWeight.Black, fontSize = 20.sp)
                                    }
                                }
                                Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Text(profileName.trim().ifEmpty { "Canonical display name unavailable" }, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                                    Text(
                                        when {
                                            profilePhotoBitmap != null -> "Local image is a transient upload preview only."
                                            profileAvatarUrl.isNotBlank() -> "Avatar hydrated from canonical profile URL."
                                            else -> "Tap avatar for transient local upload preview."
                                        },
                                        color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                                        fontSize = 10.sp
                                    )
                                }
                            }
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileName, onValueChange = { profileName = it }, label = { Text("Full name") }, singleLine = true, enabled = !profileIsStale, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profilePrimaryWellnessGoal, onValueChange = { profilePrimaryWellnessGoal = it }, label = { Text("Primary wellness goal") }, singleLine = true, enabled = !profileIsStale, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileGender, onValueChange = { profileGender = it }, label = { Text("Gender: Female, Male, Non-binary, Self-described or Prefer not to say") }, singleLine = true, enabled = !profileIsStale, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileDateOfBirth,
                                onValueChange = { profileDateOfBirth = it },
                                label = { Text("Date of birth (YYYY-MM-DD)") },
                                singleLine = true,
                                enabled = !profileIsStale,
                                modifier = Modifier.fillMaxWidth()
                            )
                            GativxMemberProfileRules.ageFromDateOfBirth(profileDateOfBirth)?.let { age ->
                                Text("Age: $age years", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 12.sp)
                            }
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileHeightCm, onValueChange = { profileHeightCm = it }, label = { Text("Height (cm)") }, singleLine = true, enabled = !profileIsStale, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileCurrentWeightKg, onValueChange = { profileCurrentWeightKg = it }, label = { Text("Current weight (kg)") }, singleLine = true, enabled = !profileIsStale, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileTargetWeightKg, onValueChange = { profileTargetWeightKg = it }, label = { Text("Target weight (kg)") }, singleLine = true, enabled = !profileIsStale, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(
                                colors = gativxOutlinedTextFieldColors(),
                                value = profileStartingWeightKg, onValueChange = { profileStartingWeightKg = it }, label = { Text("Starting weight (kg)") }, singleLine = true, enabled = !profileIsStale, modifier = Modifier.fillMaxWidth())
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                Button(onClick = { session?.userId?.let { userId -> scope.launch { refreshMemberProfile(userId) } } }, enabled = !busy) {
                                    Text("Refresh profile")
                                }
                                Button(onClick = { saveMemberProfile() }, enabled = false) {
                                    Text("Save locked")
                                }
                            }
                            Text(profileSyncStatus, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 11.sp)
                            Text("Profile editing is scoped exclusively to Profile. Cloud profile save remains locked until the backend RPC contract is verified.", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp)
                        }
                    }
                }

                Column(Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 20.dp), horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    GativxAcronymText(isNight = isNightAppearance, fontSizeSp = 8f)
                    Text(GativxBrand.ATTRIBUTION, color = if (isNightAppearance) Color.White else Color(0xFF17212B), fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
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
        activeExplanation?.let { (title, detail) ->
            AlertDialog(
                onDismissRequest = { activeExplanation = null },
                confirmButton = { Button(onClick = { activeExplanation = null }) { Text("Done") } },
                title = { Text(title) },
                text = { Text(detail) }
            )
        }
        if (showModulesDialog) {
            AlertDialog(
                onDismissRequest = { showModulesDialog = false },
                confirmButton = { Button(onClick = { showModulesDialog = false }) { Text("Close") } },
                title = { Text("GATIVX 16 Modules") },
                text = {
                    Column(modifier = Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        GativxModuleCatalog.ALL_MODULES.forEach { moduleName ->
                            Text(
                                "• $moduleName",
                                fontSize = 13.sp,
                                fontWeight = FontWeight.SemiBold,
                                modifier = Modifier.fillMaxWidth().clickable {
                                    selectedFeature = moduleName
                                    showModulesDialog = false
                                }.padding(vertical = 5.dp)
                            )
                        }
                        Spacer(Modifier.height(6.dp))
                        GativxAcronymText(isNight = isNightAppearance, fontSizeSp = 7f)
                        Text(GativxBrand.ATTRIBUTION, fontSize = 10.sp, fontWeight = FontWeight.SemiBold)
                    }
                }
            )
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
private fun GativxAcronymText(isNight: Boolean, fontSizeSp: Float = 8f) {
    val text = buildAnnotatedString {
        withStyle(SpanStyle(color = if (isNight) Color(0xFF1E293B) else Color(0xFF17212B), fontSize = fontSizeSp.sp, fontWeight = FontWeight.ExtraBold)) {
            append(GativxBrand.ACRONYM_PREFIX)
        }
        withStyle(SpanStyle(color = Color(GativxBrand.DARK_BLUE_HEX), fontSize = (fontSizeSp + 1f).sp, fontWeight = FontWeight.Black)) {
            append(GativxBrand.ACRONYM_ACCENT_LETTER)
        }
        withStyle(SpanStyle(color = if (isNight) Color(0xFF1E293B) else Color(0xFF17212B), fontSize = fontSizeSp.sp, fontWeight = FontWeight.ExtraBold)) {
            append(GativxBrand.ACRONYM_SUFFIX)
        }
    }
    Box(
        modifier = Modifier
            .background(
                color = if (isNight) Color.White.copy(alpha = 0.92f) else Color.Transparent,
                shape = RoundedCornerShape(999.dp)
            )
            .padding(horizontal = if (isNight) 8.dp else 0.dp, vertical = if (isNight) 2.dp else 0.dp)
    ) {
        Text(text = text, maxLines = 1)
    }
}

@Composable
private fun GativxProgressRing(progress: Float, color: Color, centerText: String) {
    Box(modifier = Modifier.size(64.dp), contentAlignment = Alignment.Center) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            val stroke = 7.dp.toPx()
            drawArc(
                color = color.copy(alpha = 0.2f),
                startAngle = 0f,
                sweepAngle = 360f,
                useCenter = false,
                style = Stroke(width = stroke, cap = StrokeCap.Round)
            )
            drawArc(
                color = color,
                startAngle = -90f,
                sweepAngle = 360f * progress.coerceIn(0f, 1f),
                useCenter = false,
                style = Stroke(width = stroke, cap = StrokeCap.Round)
            )
        }
        Text(centerText, color = Color.White, fontSize = 11.sp, fontWeight = FontWeight.Bold, maxLines = 1)
    }
}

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

    suspend fun sendPasswordReset(email: String) = withContext(Dispatchers.IO) {
        val response = request("POST", "/auth/v1/recover", null,
            JSONObject().put("email", email).toString())
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Password recovery could not be requested."))
        }
    }

    suspend fun signOut(session: GativxSession) = withContext(Dispatchers.IO) {
        val response = request("POST", "/auth/v1/logout?scope=local", session.accessToken, "")
        if (response.first !in 200..299 && response.first != 401) {
            throw IllegalStateException(parseError(response.second, "Could not revoke the server session."))
        }
    }

    suspend fun fetchMemberProfile(context: Context, session: GativxSession): Pair<GativxSession, GativxMemberProfile?> = withContext(Dispatchers.IO) {
        val fullSelect = "display_name,avatar_url,date_of_birth,gender,height_cm,current_weight_kg,target_weight_kg,starting_weight_kg,profile_version,primary_wellness_goal"
        val fallbackSelect = "display_name,date_of_birth,gender,height_cm,current_weight_kg,target_weight_kg,starting_weight_kg"
        var activeSession = session
        var path = "/rest/v1/profiles?select=$fullSelect&id=eq.${session.userId}"
        var response = request("GET", path, activeSession.accessToken, "")
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("GET", path, activeSession.accessToken, "")
        }
        if (response.first == 400) {
            // Gracefully hydrate canonical fields if unapproved optional columns (e.g., avatar_url / profile_version) are not yet on live DB.
            path = "/rest/v1/profiles?select=$fallbackSelect&id=eq.${session.userId}"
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
                startingWeightKg = optionalNumber("starting_weight_kg"),
                profileVersion = profileRow.optLong("profile_version", 0L),
                primaryWellnessGoal = optionalText("primary_wellness_goal"),
                avatarUrl = GativxMemberProfileRules.sanitizeAvatarUrl(optionalText("avatar_url"))
            )
        }
        activeSession to profile
    }

    suspend fun saveMemberProfile(
        context: Context,
        session: GativxSession,
        profile: GativxMemberProfile,
        expectedProfileVersion: Long
    ): Pair<GativxSession, Long> = withContext(Dispatchers.IO) {
        // Cloud profile writes remain blocked on Android until the backend RPC contract is verified.
        throw IllegalStateException(GativxMemberProfileRules.CLOUD_WRITE_LOCK_MESSAGE)
    }

    suspend fun fetchRemotePerSourceMetrics(
        context: Context,
        session: GativxSession,
        currentDeviceId: String
    ): Pair<GativxSession, List<PerSourceDailyMetric>> = withContext(Dispatchers.IO) {
        var activeSession = session
        val dailyPath = "/rest/v1/daily_logs?select=log_date,steps,steps_source,steps_updated_at,active_energy_kcal,active_energy_source,active_energy_updated_at&user_id=eq.${session.userId}&order=log_date.desc&limit=30"
        var dailyResp = request("GET", dailyPath, activeSession.accessToken, "")
        if (dailyResp.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            dailyResp = request("GET", dailyPath, activeSession.accessToken, "")
        }
        val metrics = mutableListOf<PerSourceDailyMetric>()
        if (dailyResp.first in 200..299) {
            val rows = JSONArray(dailyResp.second)
            for (i in 0 until rows.length()) {
                val r = rows.optJSONObject(i) ?: continue
                val date = r.optString("log_date").takeIf { it.isNotBlank() } ?: continue
                val stepsVal = if (r.isNull("steps")) null else r.optLong("steps", -1L).takeIf { it >= 0L }
                val stepsSrc = r.optString("steps_source").takeIf { it.isNotBlank() && it != "null" }
                val energyVal = if (r.isNull("active_energy_kcal")) null else r.optDouble("active_energy_kcal", Double.NaN).takeIf { it.isFinite() && it >= 0.0 }
                val energySrc = r.optString("active_energy_source").takeIf { it.isNotBlank() && it != "null" }
                val syncedAt = r.optString("steps_updated_at").takeIf { it.isNotBlank() && it != "null" }
                    ?: r.optString("active_energy_updated_at").takeIf { it.isNotBlank() && it != "null" }
                    ?: "${date}T00:00:00Z"
                val canonicalSource = when ((stepsSrc ?: energySrc)?.lowercase()) {
                    "apple_health", "apple_healthkit" -> "apple_healthkit"
                    "health_connect", "android_health_connect" -> "android_health_connect"
                    else -> stepsSrc ?: energySrc ?: continue
                }
                val deviceLabel = if (canonicalSource == "android_health_connect") currentDeviceId else "cloud-$canonicalSource"
                if (stepsVal != null || energyVal != null) {
                    metrics.add(
                        PerSourceDailyMetric(
                            userId = session.userId,
                            localDate = date,
                            sourcePlatform = canonicalSource,
                            deviceId = deviceLabel,
                            steps = stepsVal,
                            activeKcal = energyVal,
                            syncedAt = syncedAt
                        )
                    )
                }
            }
        }
        val motionPath = "/rest/v1/motion_daily_steps?select=log_date,steps,source,measured_at&user_id=eq.${session.userId}&order=log_date.desc&limit=30"
        val motionResp = request("GET", motionPath, activeSession.accessToken, "")
        if (motionResp.first in 200..299) {
            val rows = JSONArray(motionResp.second)
            for (i in 0 until rows.length()) {
                val r = rows.optJSONObject(i) ?: continue
                val date = r.optString("log_date").takeIf { it.isNotBlank() } ?: continue
                val stepsVal = if (r.isNull("steps")) null else r.optLong("steps", -1L).takeIf { it >= 0L } ?: continue
                val syncedAt = r.optString("measured_at").takeIf { it.isNotBlank() && it != "null" } ?: "${date}T00:00:00Z"
                metrics.add(
                    PerSourceDailyMetric(
                        userId = session.userId,
                        localDate = date,
                        sourcePlatform = "core_motion",
                        deviceId = "iphone-core-motion",
                        steps = stepsVal,
                        activeKcal = null,
                        syncedAt = syncedAt
                    )
                )
            }
        }
        activeSession to metrics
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

    suspend fun fetchWaterIntake(
        context: Context,
        session: GativxSession,
        logDate: String
    ): Pair<GativxSession, Int> = withContext(Dispatchers.IO) {
        var activeSession = session
        val path = "/rest/v1/daily_logs?select=water_ml&user_id=eq.${session.userId}&log_date=eq.$logDate"
        var response = request("GET", path, activeSession.accessToken, "")
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("GET", path, activeSession.accessToken, "")
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Could not load shared hydration total."))
        }
        val rows = JSONArray(response.second)
        val total = if (rows.length() > 0) rows.optJSONObject(0)?.optInt("water_ml", 0) ?: 0 else 0
        activeSession to total.coerceAtLeast(0)
    }

    suspend fun addWaterIntake(
        context: Context,
        session: GativxSession,
        logDate: String,
        amountMl: Int
    ): Pair<GativxSession, Int> = withContext(Dispatchers.IO) {
        require(amountMl in 1..5000) { "Water amount must be between 1 and 5000 ml." }
        var activeSession = session
        val operationId = java.util.UUID.randomUUID().toString()
        val body = JSONObject()
            .put("p_operation_id", operationId)
            .put("p_log_date", logDate)
            .put("p_amount_ml", amountMl)
            .toString()
        var response = request("POST", "/rest/v1/rpc/add_water_intake", activeSession.accessToken, body)
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("POST", "/rest/v1/rpc/add_water_intake", activeSession.accessToken, body)
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Could not save shared hydration entry."))
        }
        val rows = JSONArray(response.second)
        val total = rows.optJSONObject(0)?.optInt("water_ml", -1) ?: -1
        if (total < 0) throw IllegalStateException("Hydration RPC returned no verified total.")
        activeSession to total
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

    suspend fun syncTelemetryMeasurements(
        context: Context,
        session: GativxSession,
        samples: JSONArray
    ): GativxSession = withContext(Dispatchers.IO) {
        if (samples.length() == 0) return@withContext session
        var activeSession = session
        val body = JSONObject().put("p_samples", samples).toString()
        var response = request("POST", "/rest/v1/rpc/sync_telemetry_measurements", activeSession.accessToken, body)
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("POST", "/rest/v1/rpc/sync_telemetry_measurements", activeSession.accessToken, body)
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Normalized health telemetry sync failed."))
        }
        activeSession
    }

    suspend fun reportHealthSourceStatus(
        context: Context,
        session: GativxSession,
        sourceDevice: String,
        sourceStatus: String,
        detail: String?
    ): GativxSession = withContext(Dispatchers.IO) {
        var activeSession = session
        val body = JSONObject()
            .put("p_source_platform", "android_health_connect")
            .put("p_source_device", sourceDevice)
            .put("p_status", sourceStatus)
            .put("p_member_id", JSONObject.NULL)
            .put("p_detail", detail ?: JSONObject.NULL)
            .toString()
        var response = request("POST", "/rest/v1/rpc/report_health_source_status", activeSession.accessToken, body)
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request("POST", "/rest/v1/rpc/report_health_source_status", activeSession.accessToken, body)
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Health Connect status could not be reported."))
        }
        activeSession
    }

    suspend fun syncExerciseSessions(
        context: Context,
        session: GativxSession,
        sessions: List<ExerciseSessionRecord>,
        sourceDevice: String
    ): GativxSession = withContext(Dispatchers.IO) {
        if (sessions.isEmpty()) return@withContext session
        var activeSession = session
        val rows = JSONArray()
        sessions.forEach { record ->
            val seconds = java.time.Duration.between(record.startTime, record.endTime).seconds
            if (seconds <= 0L) return@forEach
            rows.put(JSONObject()
                .put("user_id", session.userId)
                .put("metric_key", "exercise_minutes")
                .put("numeric_value", seconds / 60.0)
                .put("text_value", JSONObject.NULL)
                .put("unit", "min")
                .put("measured_at", record.startTime.toString())
                .put("ended_at", record.endTime.toString())
                .put("source", "health_connect")
                .put("source_device", sourceDevice)
                .put("source_record_id", record.metadata.id)
                // The shared table's normalized columns are required as well as
                // the legacy fields above. Without these, the insert fails and
                // prevents the following telemetry batch from being uploaded.
                .put("source_platform", "android_health_connect")
                .put("metric_type", "exercise_minutes")
                .put("value", seconds / 60.0)
                .put("recorded_at", record.startTime.toString()))
        }
        if (rows.length() == 0) return@withContext activeSession
        var response = request(
            "POST",
            "/rest/v1/health_measurements?on_conflict=user_id,source,source_record_id",
            activeSession.accessToken,
            rows.toString(),
            true
        )
        if (response.first == 401) {
            activeSession = refresh(activeSession)
            SessionVault.save(context, activeSession)
            response = request(
                "POST",
                "/rest/v1/health_measurements?on_conflict=user_id,source,source_record_id",
                activeSession.accessToken,
                rows.toString(),
                true
            )
        }
        if (response.first !in 200..299) {
            throw IllegalStateException(parseError(response.second, "Exercise-minute sync failed."))
        }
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


