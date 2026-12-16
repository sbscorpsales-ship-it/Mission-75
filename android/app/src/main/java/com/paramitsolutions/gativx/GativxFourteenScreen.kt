package com.paramitsolutions.gativx

import android.content.Context
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val GxOrange = Color(0xFFFF7A1A)
private val GxInk = Color(0xFF101A2B)
private val GxCard = Color(0xFF192943)
private val GxMuted = Color(0xFFB8C5D8)

@Composable
internal fun GativxFourteenScreen(
    selectedPage: String, onSelectPage: (String) -> Unit,
    memberName: String, memberMission: String, onMemberMission: (String) -> Unit, profileGender: String, onProfileGender: (String) -> Unit,
    signedIn: Boolean, steps: Long?, activeKcal: Double?,
    hydrationMl: String, hydrationEntryMl: String, hydrationStatus: String,
    onHydrationEntryChange: (String) -> Unit, onSaveHydration: (String) -> Unit, onRetryHydration: () -> Unit,
    healthStatus: String, onConnectHealth: () -> Unit,
    activeWalk: WalkOnSession?, latestWalk: WalkOnSession?, walkStatus: String,
    onStartWalk: () -> Unit, onStopWalk: () -> Unit, onSyncWalks: () -> Unit,
    walkSyncBusy: Boolean, profileStatus: String, onRefreshProfile: () -> Unit,
    onSaveProfile: () -> Unit, profileName: String, onProfileName: (String) -> Unit,
    profileWeight: String, onProfileWeight: (String) -> Unit,
    profileTarget: String, onProfileTarget: (String) -> Unit,
    accountStatus: String, isBusy: Boolean, isRegistering: Boolean, onToggleRegistration: () -> Unit,
    onSignInOut: () -> Unit, onSignIn: (String, String) -> Unit,
    onRegister: (String, String, String, String) -> Unit
) {
    val context = LocalContext.current
    val prefs = remember { context.getSharedPreferences("gativx_screen_logs", Context.MODE_PRIVATE) }
    var meal by remember { mutableStateOf(prefs.getString("meal", "").orEmpty()) }
    var mealKcal by remember { mutableStateOf(prefs.getString("meal_kcal", "").orEmpty()) }
    var sleepHours by remember { mutableStateOf(prefs.getString("sleep_hours", "").orEmpty()) }
    var sleepQuality by remember { mutableStateOf(prefs.getString("sleep_quality", "").orEmpty()) }
    var goal by remember { mutableStateOf(prefs.getString("goal", "").orEmpty()) }
    var goalWhy by remember { mutableStateOf(prefs.getString("goal_why", "").orEmpty()) }
    var guruAction by remember { mutableStateOf(prefs.getString("guru_action", "").orEmpty()) }
    var guruWhy by remember { mutableStateOf(prefs.getString("guru_why", "").orEmpty()) }
    var challenge by remember { mutableStateOf(prefs.getString("challenge", "").orEmpty()) }
    var accentPalette by remember { mutableStateOf(prefs.getString("accent_palette", "orange").orEmpty()) }
    val gxAccent = when (accentPalette) {
        "peach" -> Color(0xFFF58C7A)
        "apricot" -> Color(0xFFF6A04D)
        "deepOrange" -> Color(0xFFE64A19)
        else -> GxOrange
    }
    var localMessage by remember { mutableStateOf("") }
    var loginEmail by remember { mutableStateOf("") }
    var loginMobile by remember { mutableStateOf("") }
    var loginPassword by remember { mutableStateOf("") }
    var confirmPassword by remember { mutableStateOf("") }

    MaterialTheme(colorScheme = darkColorScheme(
        primary = gxAccent, onPrimary = GxInk, secondary = gxAccent,
        background = GxInk, onBackground = Color.White, surface = GxCard,
        onSurface = Color.White, surfaceVariant = Color(0xFF263A58), onSurfaceVariant = GxMuted
    )) {
        Scaffold(
            containerColor = GxInk,
            topBar = {
                Column(Modifier.fillMaxWidth().background(GxInk).padding(horizontal = 16.dp, vertical = 10.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("GATIVX", color = gxAccent, fontSize = 25.sp, fontWeight = FontWeight.Black)
                        Spacer(Modifier.width(10.dp))
                        Text("MOVE · GROW · EXCEL", color = Color.White, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                        Spacer(Modifier.weight(1f))
                        Text(if (signedIn) "● ACCOUNT" else "SIGN IN REQUIRED", color = if (signedIn) Color(0xFF77D99A) else Color(0xFFFFC66D), fontSize = 9.sp)
                    }
                    Text("Hello, ${memberName.ifBlank { "there" }}", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                }
            },
            bottomBar = {
                NavigationBar(containerColor = Color(0xFF0B1423)) {
                    listOf("Home / Dashboard", "Activity & Workouts", "My Goals & Missions", "Guru Mode", "Settings").forEach { page ->
                        NavigationBarItem(
                            selected = selectedPage == page, onClick = { onSelectPage(page) },
                            modifier = Modifier.testTag(if (page == "Activity & Workouts") "gativx-nav-activity" else "gativx-nav-${page.substringBefore(' ').lowercase()}"),
                            icon = { Text(when(page) { "Home / Dashboard" -> "⌂"; "Activity & Workouts" -> "↗"; "My Goals & Missions" -> "◎"; "Guru Mode" -> "✦"; else -> "⚙" }, fontSize = 18.sp) },
                            label = { Text(when(page) { "Home / Dashboard" -> "Home"; "Activity & Workouts" -> "Activity"; "My Goals & Missions" -> "Goals"; else -> page.substringBefore(" ") }, fontSize = 9.sp) },
                            colors = NavigationBarItemDefaults.colors(selectedIconColor = gxAccent, selectedTextColor = gxAccent, indicatorColor = Color(0xFF3A2B20), unselectedIconColor = GxMuted, unselectedTextColor = GxMuted)
                        )
                    }
                }
            }
        ) { padding ->
            LazyColumn(
                modifier = Modifier.fillMaxSize().padding(padding).testTag("gativx-screen-content"),
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                item {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(selectedPage, color = Color.White, fontSize = 23.sp, fontWeight = FontWeight.ExtraBold)
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            listOf("My Journey","Health & Vitals","Nutrition & Diet","Sleep","Hydration","Media & Motivation","Reports & Insights","Community","Challenges & Events").forEach { p ->
                                Surface(color = if (selectedPage == p) Color(0xFF4A301E) else GxCard, shape = RoundedCornerShape(20.dp), modifier = Modifier.clickable { onSelectPage(p) }) {
                                    Text(p, color = if (selectedPage == p) gxAccent else GxMuted, fontSize = 10.sp, modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp))
                                }
                            }
                        }
                    }
                }
                when (selectedPage) {
                    "Home", "Home / Dashboard" -> {
                        item { GxMemberHeroBanner(memberName, memberMission, profileGender) }
                        item { GxPanel("Today's measured activity", "Only readings returned by connected sources are displayed.") {
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                GxMetric("Steps", steps?.toString() ?: "Not available", Modifier.weight(1f))
                                GxMetric("Active energy", activeKcal?.let { "${it.toInt()} kcal" } ?: "Not available", Modifier.weight(1f))
                            }
                            GxAction("Connect / refresh Health Connect", onConnectHealth)
                            GxStatus(healthStatus)
                        } }
                        item { GxPanel("Your journey", "No sample profile values or progress percentages are inserted.") {
                            GxMetric("Current weight", profileWeight.ifBlank { "Not recorded" })
                            GxMetric("Target weight", profileTarget.ifBlank { "Not recorded" })
                            GxAction("Open My Journey") { onSelectPage("My Journey") }
                        } }
                        item { GxPanel("Move today", "Tracking requires the relevant Android permissions and supported device sensors.") {
                            GxMetric("Activity", if (activeWalk != null) "Recording" else "Not recording")
                            GxAction(if (activeWalk != null) "Finish activity" else "Open Activity") { if (activeWalk != null) onStopWalk() else onSelectPage("Activity & Workouts") }
                            GxStatus(walkStatus)
                        } }
                    }
                    "My Journey" -> item { GxPanel("My transformation", "Profile information comes from your GATIVX account.") {
                        GxField("Full name", profileName, onProfileName)
                        GxField("Current weight (kg)", profileWeight, KeyboardType.Decimal, onProfileWeight)
                        GxField("Target weight (kg)", profileTarget, KeyboardType.Decimal, onProfileTarget)
                        GxAction("Refresh profile", onRefreshProfile); GxAction("Save profile", onSaveProfile); GxStatus(profileStatus)
                    } }
                    "My Goals & Missions" -> item { GxPanel("Goals with a purpose", "Goal and reason are saved locally. No progress percentage is fabricated.") {
                        GxField("What is your goal?", memberMission, onMemberMission)
                        GxField("Why does it matter?", goalWhy) { goalWhy=it; prefs.edit().putString("goal_why",it).apply() }
                        GxAction("Save goal") { prefs.edit().putString("goal_why",goalWhy).apply(); localMessage="Goal saved on this device." }; GxStatus(localMessage)
                    } }
                    "Activity", "Activity & Workouts" -> item { GxPanel("Walk · Run · Cycle · Workout", "GPS route and step-only tracking use Android permissions and device sensors.") {
                        GxMetric("Activity", if (activeWalk == null) "Not recording" else activeWalk.activity)
                        GxMetric("Measured steps", activeWalk?.sessionSteps?.toString() ?: "—")
                        GxMetric("Recorded distance", activeWalk?.let { "%.2f km".format(it.distanceMeters/1000.0) } ?: "—")
                        GxAction(if (activeWalk == null) if (signedIn) "Start walk" else "Sign in to start walk" else "Finish and save walk", enabled = signedIn || activeWalk != null) { if (activeWalk == null) onStartWalk() else onStopWalk() }
                        GxAction("Sync saved activities", enabled = signedIn && !walkSyncBusy, onClick = onSyncWalks)
                        latestWalk?.let { GxMetric("Latest saved activity", "${it.activity} · ${it.sessionSteps} steps") }
                        GxStatus(walkStatus)
                    } }
                    "Health", "Health & Vitals" -> item { GxPanel("Health Connect", "No heart rate, oxygen, blood pressure or respiratory readings are invented.") {
                        GxMetric("Steps", steps?.toString() ?: "Not available")
                        GxMetric("Active calories", activeKcal?.let { "${it.toInt()} kcal" } ?: "Not available")
                        GxAction("Connect / refresh Health Connect", onConnectHealth); GxStatus(healthStatus)
                        GxStatus("Heart rate, SpO₂, blood pressure and sleep readings are not in this build’s connected health data. Record body measurements and review their estimates in Profile.")
                    } }
                    "Nutrition", "Nutrition & Diet" -> item { GxPanel("Nutrition log", "Entries are stored locally. A nutrition database is not connected.") {
                        GxField("Meal / food description", meal) { meal=it; prefs.edit().putString("meal",it).apply() }
                        GxField("Calories (optional)", mealKcal, KeyboardType.Number) { mealKcal=it; prefs.edit().putString("meal_kcal",it).apply() }
                        GxAction("Save meal entry") { if (meal.isNotBlank()) { prefs.edit().putString("meal",meal).putString("meal_kcal",mealKcal).apply(); localMessage="Meal entry saved locally." } else localMessage="Enter a meal description first." }; GxStatus(localMessage)
                    } }
                    "Sleep" -> item { GxPanel("Sleep log", "Member-entered sleep. No sleep sensor integration is connected.") {
                        GxField("Duration in hours", sleepHours, KeyboardType.Decimal) { sleepHours=it; prefs.edit().putString("sleep_hours",it).apply() }
                        GxField("How did you sleep?", sleepQuality) { sleepQuality=it; prefs.edit().putString("sleep_quality",it).apply() }
                        GxAction("Save sleep entry") { if ((sleepHours.toDoubleOrNull() ?: 0.0) > 0) { prefs.edit().putString("sleep_hours",sleepHours).putString("sleep_quality",sleepQuality).apply(); localMessage="Sleep entry saved locally." } else localMessage="Enter a valid duration." }; GxStatus(localMessage)
                    } }
                    "Hydration" -> item { GxPanel("Hydration log", "Record each drink separately. GATIVX adds it to your shared account total; pending entries remain queued safely offline.") {
                        GxMetric("Today's shared total", "$hydrationMl ml")
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            GxAction("+250 ml") { onSaveHydration("250") }
                            GxAction("+500 ml") { onSaveHydration("500") }
                        }
                        GxField("Other water intake (1–5,000 ml)", hydrationEntryMl, KeyboardType.Number, onHydrationEntryChange)
                        GxAction("Add water intake") { onSaveHydration(hydrationEntryMl) }
                        GxAction("Refresh shared total / retry pending entries", onRetryHydration)
                        GxStatus(hydrationStatus)
                    } }
                    "Media", "Media & Motivation" -> item { GxPanel("Media & motivation", "Streaming and licensed content are not connected. No fake playlists or audio controls.") {
                        Text("Your saved purpose: ${goalWhy.ifBlank { "Not entered yet" }}", color = Color.White)
                        GxAction("Open Guru Mode") { onSelectPage("Guru Mode") }; GxStatus("Content library integration: not connected.")
                    } }
                    "Guru", "Guru Mode" -> item { GxPanel("GATIVX Guru", "Purpose-led local planner; not a live AI conversation service.") {
                        GxField("Why is this goal important?", guruWhy) { guruWhy=it; prefs.edit().putString("guru_why",it).apply() }
                        GxField("One small next action", guruAction) { guruAction=it; prefs.edit().putString("guru_action",it).apply() }
                        GxAction("Save my next action") { prefs.edit().putString("guru_why",guruWhy).putString("guru_action",guruAction).apply(); localMessage="Guru plan saved locally." }; GxStatus(localMessage)
                    } }
                    "Reports", "Reports & Insights" -> item { GxPanel("Reports & insights", "Only recorded data is shown. Historical charts need connected history.") {
                        GxMetric("Today's steps", steps?.toString() ?: "No measured data")
                        GxMetric("Latest walk", latestWalk?.let { "${it.sessionSteps} steps · %.2f km".format(it.distanceMeters/1000.0) } ?: "No saved walk")
                        GxStatus("Historical nutrition, sleep and hydration analytics are not connected.")
                    } }
                    "Community" -> item { GxPanel("GATIVX Community", "Community feed and groups need a connected community backend.") {
                        GxStatus(if (signedIn) "Signed in. Community service is not connected in this Android build." else "Sign in to use account-based community features.")
                    } }
                    "Challenges", "Challenges & Events" -> item { GxPanel("Challenges & events", "Challenge notes are stored locally. No live event calendar is connected.") {
                        GxField("My challenge", challenge) { challenge=it; prefs.edit().putString("challenge",it).apply() }
                        GxAction("Save challenge note") { prefs.edit().putString("challenge",challenge).apply(); localMessage="Challenge note saved locally." }; GxStatus(localMessage)
                    } }
                    "Settings" -> item { GxPanel("Settings & account", "Manage your GATIVX account and connected data.") {
                        Text("Goal · Action · Transformation · Improvement · Vitality · Excellence", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                        Text("Accent colour", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            listOf("Peach" to "peach", "Apricot" to "apricot", "Orange" to "orange", "Deep Orange" to "deepOrange").forEach { (label, value) ->
                                FilterChip(
                                    selected = accentPalette == value,
                                    onClick = { accentPalette = value; prefs.edit().putString("accent_palette", value).apply() },
                                    label = { Text(label, fontSize = 10.sp) }
                                )
                            }
                        }
                        Text("Accent colours only. Screen layout, typography and Night Mode are unchanged.", color = GxMuted, fontSize = 10.sp)
                        GxStatus(accountStatus)
                        if (signedIn) {
                            Text("Hero banner appearance", color = GxMuted, fontSize = 12.sp)
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                listOf("Male", "Female", "Prefer not to say").forEach { option ->
                                    FilterChip(
                                        selected = profileGender.equals(option, ignoreCase = true),
                                        onClick = { onProfileGender(option) },
                                        label = { Text(option, fontSize = 11.sp) }
                                    )
                                }
                            }
                            Text("Prefer not to say displays the GATIVX couple banner by default.", color = GxMuted, fontSize = 10.sp)
                            GxAction("Save profile & banner preference", enabled = !isBusy, onClick = onSaveProfile)
                            GxAction("Sign out", enabled = !isBusy, onClick = onSignInOut)
                            GxAction("Refresh profile", enabled = !isBusy, onClick = onRefreshProfile)
                            GxStatus(profileStatus)
                        } else {
                            Text(if (isRegistering) "Create your GATIVX account" else "Welcome back", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 18.sp)
                            Text(if (isRegistering) "Enter your email, mobile number and choose a password." else "Sign in with the email address and password used for your GATIVX account.", color = GxMuted, fontSize = 12.sp)
                            GxField("Email address", loginEmail) { loginEmail = it }
                            if (isRegistering) {
                                GxField("Mobile number", loginMobile, KeyboardType.Phone) { loginMobile = it }
                            }
                            OutlinedTextField(
                                value = loginPassword,
                                onValueChange = { loginPassword = it },
                                label = { Text("Password") },
                                modifier = Modifier.fillMaxWidth(),
                                singleLine = true,
                                visualTransformation = androidx.compose.ui.text.input.PasswordVisualTransformation(),
                                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password)
                            )
                            if (isRegistering) {
                                OutlinedTextField(
                                    value = confirmPassword,
                                    onValueChange = { confirmPassword = it },
                                    label = { Text("Confirm password") },
                                    modifier = Modifier.fillMaxWidth(),
                                    singleLine = true,
                                    visualTransformation = androidx.compose.ui.text.input.PasswordVisualTransformation(),
                                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password)
                                )
                                GxAction("Create account", enabled = !isBusy && loginEmail.isNotBlank() && loginMobile.isNotBlank() && loginPassword.isNotBlank() && confirmPassword.isNotBlank()) {
                                    onRegister(loginEmail.trim(), loginMobile.trim(), loginPassword, confirmPassword)
                                }
                            } else {
                                GxAction("Sign in securely", enabled = !isBusy && loginEmail.isNotBlank() && loginPassword.isNotBlank()) {
                                    onSignIn(loginEmail.trim(), loginPassword)
                                }
                            }
                            GxAction(if (isRegistering) "Already have an account? Sign in" else "New to GATIVX? Create account", enabled = !isBusy, onClick = onToggleRegistration)
                            GxAction("Refresh profile", enabled = !isBusy, onClick = onRefreshProfile)
                            GxStatus(profileStatus)
                        }
                        GxStatus("Activity drafts are encrypted locally. Cloud data is account-scoped.")
                    } }
                }
                item { Text("GATIVX · Param IT Solutions", color = GxMuted, fontSize = 10.sp, modifier = Modifier.fillMaxWidth().padding(vertical = 12.dp)) }
            }
        }
    }
}

@Composable
private fun GxMemberHeroBanner(memberName: String, mission: String, gender: String) {
    val variant = GativxMemberProfileRules.heroBannerVariant(gender)
    val figure = when (variant) {
        "male" -> "🏃‍♂️"
        "female" -> "🏃‍♀️"
        else -> "🧑‍🤝‍🧑"
    }
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(
                Brush.linearGradient(listOf(MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.primary.copy(alpha = 0.78f), Color(0xFF101A2B))),
                RoundedCornerShape(22.dp)
            )
            .padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(7.dp)
    ) {
        Text("GX  |  GATIVX™", color = Color.White, fontSize = 17.sp, fontWeight = FontWeight.Black)
        Text(if (memberName.isBlank()) "YOUR PERSONAL MISSION" else "$memberName’s Mission", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Bold)
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                Text(mission.ifBlank { "Set your personal mission in Guru" }, color = Color(0xFF101A2B), fontSize = 25.sp, fontWeight = FontWeight.Black, lineHeight = 29.sp)
                Text("My journey to a fitter, stronger & healthier me", color = Color.White, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
            }
            Text(figure, fontSize = 52.sp)
        }
        Text("A Product of Param IT Solutions™, Belgaum", color = Color.White, fontSize = 8.sp, fontWeight = FontWeight.SemiBold)
    }
}

@Composable private fun GxPanel(title: String, subtitle: String, content: @Composable ColumnScope.() -> Unit) {
    Card(colors = CardDefaults.cardColors(containerColor = GxCard), shape = RoundedCornerShape(18.dp)) {
        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(title, color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold, fontSize = 16.sp)
            Text(subtitle, color = GxMuted, fontSize = 11.sp)
            content()
        }
    }
}
@Composable private fun GxMetric(label: String, value: String, modifier: Modifier = Modifier) {
    Column(modifier.background(Color(0xFF102039), RoundedCornerShape(12.dp)).padding(12.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
        Text(label, color = GxMuted, fontSize = 10.sp); Text(value, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
    }
}
@Composable private fun GxAction(label: String, onClick: () -> Unit) {
    Button(onClick = onClick, modifier = Modifier.fillMaxWidth(), colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.primary, contentColor = GxInk)) { Text(label, fontWeight = FontWeight.Bold) }
}
@Composable private fun GxAction(label: String, enabled: Boolean, onClick: () -> Unit) {
    Button(onClick = onClick, enabled = enabled, modifier = Modifier.fillMaxWidth(), colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.primary, contentColor = GxInk)) { Text(label, fontWeight = FontWeight.Bold) }
}
@Composable private fun GxStatus(message: String) { Text(message, color = GxMuted, fontSize = 11.sp) }
@Composable private fun GxField(label: String, value: String, onValue: (String) -> Unit) {
    GxField(label, value, KeyboardType.Text, onValue)
}
@Composable private fun GxField(label: String, value: String, type: KeyboardType, onValue: (String) -> Unit) {
    OutlinedTextField(value=value, onValueChange=onValue, label={ Text(label) }, modifier=Modifier.fillMaxWidth(), keyboardOptions=KeyboardOptions(keyboardType=type), singleLine=false)
}
