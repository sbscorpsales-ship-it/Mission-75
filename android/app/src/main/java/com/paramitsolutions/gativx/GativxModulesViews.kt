package com.paramitsolutions.gativx

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.util.Locale

/** Canonical 16-module Apple Health-style directory for GATIVX™. */
internal enum class GativxModuleId(val title: String, val navTab: String?) {
    DASHBOARD("Dashboard", "Home"),
    MY_ACTIVITY("My Activity", "Activity"),
    MY_JOURNEY("My Journey", null),
    MY_GOALS_MISSIONS("My Goals & Missions", "Mission"),
    ACTIVITY_WORKOUT("Activity & Workout", null),
    HEALTH_VITALS("Health & Vitals", null),
    NUTRITION_DIET("Nutrition & Diet", null),
    SLEEP("Sleep", null),
    HYDRATION("Hydration", null),
    MEDIA_MOTIVATION("Media / Motivation / Songs", null),
    GURU_MODE("Guru Mode", null),
    REPORTS_INSIGHTS("Reports & Insights", null),
    COMMUNITY("Community", "Community"),
    CHALLENGES_EVENTS("Challenges & Events", null),
    SETTINGS("Settings", null),
    ABOUT("About", null)
}

internal object GativxModuleCatalog {
    val ALL_MODULES: List<String> = GativxModuleId.entries.map { it.title }

    /**
     * Strict 1:1 resolution from a module title or primary tab alias to its unique `GativxModuleId`.
     * Returns `null` only for the separate `Profile` account screen — never falls back to Home or Settings.
     */
    fun resolve(routeKey: String): GativxModuleId? = when (routeKey) {
        "Dashboard", "Home" -> GativxModuleId.DASHBOARD
        "My Activity", "Activity" -> GativxModuleId.MY_ACTIVITY
        "My Journey" -> GativxModuleId.MY_JOURNEY
        "My Goals & Missions", "Mission" -> GativxModuleId.MY_GOALS_MISSIONS
        "Activity & Workout" -> GativxModuleId.ACTIVITY_WORKOUT
        "Health & Vitals" -> GativxModuleId.HEALTH_VITALS
        "Nutrition & Diet" -> GativxModuleId.NUTRITION_DIET
        "Sleep" -> GativxModuleId.SLEEP
        "Hydration" -> GativxModuleId.HYDRATION
        "Media / Motivation / Songs" -> GativxModuleId.MEDIA_MOTIVATION
        "Guru Mode", "Guru" -> GativxModuleId.GURU_MODE
        "Reports & Insights" -> GativxModuleId.REPORTS_INSIGHTS
        "Community" -> GativxModuleId.COMMUNITY
        "Challenges & Events" -> GativxModuleId.CHALLENGES_EVENTS
        "Settings" -> GativxModuleId.SETTINGS
        "About" -> GativxModuleId.ABOUT
        "Profile" -> null
        else -> null
    }
}

@Composable
internal fun ModuleVisualRing(
    progress: Float,
    color: Color,
    centerLabel: String,
    modifier: Modifier = Modifier
) {
    Box(modifier = modifier.size(72.dp), contentAlignment = Alignment.Center) {
        Canvas(Modifier.size(72.dp)) {
            val stroke = 8.dp.toPx()
            drawArc(
                color = Color(0xFF1F3347),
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
        Text(centerLabel, color = Color.White, fontSize = 10.sp, fontWeight = FontWeight.Bold, maxLines = 1)
    }
}

@Composable
private fun ModuleBarRow(label: String, valueLabel: String, fraction: Float, barColor: Color) {
    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(label, color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 10.sp, fontWeight = FontWeight.Bold)
            Text(valueLabel, color = Color.White, fontSize = 10.sp, fontWeight = FontWeight.SemiBold)
        }
        Box(
            Modifier.fillMaxWidth().height(8.dp).clip(RoundedCornerShape(4.dp)).background(Color(0xFF1B2C3E))
        ) {
            Box(
                Modifier.fillMaxWidth(fraction.coerceIn(0.02f, 1f)).height(8.dp).clip(RoundedCornerShape(4.dp)).background(barColor)
            )
        }
    }
}

@Composable
internal fun GativxDedicatedModuleSection(
    moduleId: GativxModuleId,
    isNightAppearance: Boolean,
    healthReady: Boolean,
    steps: Long?,
    activeEnergy: Double?,
    measuredDate: String,
    perSourceMetrics: List<PerSourceDailyMetric>,
    watchSyncStatus: String,
    missionProfile: GativxMissionProfile?,
    memberMission: String,
    waterMl: Int,
    waterGoalMl: Int,
    hydrationSyncStatus: String,
    hydrationSaving: Boolean,
    isSignedIn: Boolean,
    latestWalk: WalkOnSession?,
    completedWalks: List<WalkOnSession>,
    onAddWater: (Int) -> Unit,
    onConnectHealthConnect: () -> Unit,
    onOpenModule: (String) -> Unit,
    onStartWalkOn: () -> Unit,
    onRequestExplanation: (Pair<String, String>) -> Unit,
    acronymContent: @Composable () -> Unit
) {
    val cardColor = Color(GativxAndroidPalette.CARD_BACKGROUND_ARGB)
    val accentOrange = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB)
    val secondaryText = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB)
    val completedWalkCount = completedWalks.size

    when (moduleId) {
        GativxModuleId.MY_ACTIVITY -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("MY ACTIVITY", color = accentOrange, fontWeight = FontWeight.Black, fontSize = 18.sp)
                Text("Measured movement summary & session history ($measuredDate).", color = secondaryText, fontSize = 12.sp)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(modifier = Modifier.clickable {
                        onRequestExplanation(
                            "My Activity Ring" to "Steps (${steps ?: "no reading"}) from Health Connect only. Cross-device totals are never summed."
                        )
                    }) {
                        ModuleVisualRing(
                            progress = ((steps ?: 0L).toFloat() / 10_000f).coerceIn(0f, 1f),
                            color = accentOrange,
                            centerLabel = steps?.toString() ?: "—"
                        )
                    }
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        ModuleBarRow("STEPS", steps?.toString() ?: "No data", ((steps ?: 0L).toFloat() / 10_000f), accentOrange)
                        ModuleBarRow("ACTIVE KCAL", activeEnergy?.let { "${it.toInt()} kcal" } ?: "No data", ((activeEnergy ?: 0.0).toFloat() / 500f), Color(0xFF38BDF8))
                    }
                }
                if (completedWalks.isEmpty()) {
                    Text("No completed WalkOn sessions recorded on this account yet.", color = secondaryText, fontSize = 11.sp)
                } else {
                    Text("RECENT SESSIONS (${completedWalks.size})", color = accentOrange, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                    completedWalks.take(5).forEach { walk ->
                        val mode = if (walk.points.isEmpty()) "Step-only" else "GPS (${walk.points.size} pts)"
                        Text(
                            "• ${walk.activity} · $mode · ${WalkOnOsmRouteRules.formatDuration(walk.durationSeconds)} · ${walk.sessionSteps} steps",
                            color = Color.White,
                            fontSize = 11.sp
                        )
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(
                        onClick = { onOpenModule(GativxModuleId.ACTIVITY_WORKOUT.title) },
                        colors = ButtonDefaults.buttonColors(containerColor = accentOrange, contentColor = Color(0xFF0B1115))
                    ) { Text("Open MapLibre Workout", fontSize = 11.sp, fontWeight = FontWeight.Bold) }
                    OutlinedButton(onClick = onConnectHealthConnect) { Text("Refresh", color = Color.White, fontSize = 11.sp) }
                }
            }
        }

        GativxModuleId.MY_JOURNEY -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("MY JOURNEY", color = accentOrange, fontWeight = FontWeight.Black, fontSize = 18.sp)
                Text("Timeline & milestone roadmap for ${missionProfile?.missionTitle ?: GativxMissionProfile.DEFAULT_CODENAME}.", color = secondaryText, fontSize = 12.sp)
                // Visual journey flow timeline
                val stepsMilestones = listOf(
                    "Start" to (memberMission.isNotBlank() || missionProfile?.startingWeightKg != null),
                    "Sessions" to (completedWalkCount > 0),
                    "Hydration" to (waterMl > 0),
                    "MISSION 75" to (completedWalkCount >= 5)
                )
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                    stepsMilestones.forEach { (label, reached) ->
                        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Box(
                                Modifier.size(22.dp).clip(CircleShape)
                                    .background(if (reached) accentOrange else Color(0xFF1B2C3E))
                                    .border(2.dp, if (reached) Color.White else Color(0xFF475569), CircleShape)
                            )
                            Text(label, color = if (reached) Color.White else secondaryText, fontSize = 9.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }
                Text(
                    if (memberMission.isNotBlank()) "Your WHY: $memberMission" else "No personal mission statement written yet. Add yours in My Goals & Missions.",
                    color = Color.White,
                    fontSize = 12.sp
                )
                Text(
                    "Verified activity sessions on this account: $completedWalkCount",
                    color = secondaryText,
                    fontSize = 11.sp
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(onClick = { onOpenModule(GativxModuleId.MY_GOALS_MISSIONS.title) }) { Text("Edit Mission", fontSize = 11.sp) }
                    OutlinedButton(onClick = { onOpenModule(GativxModuleId.MY_ACTIVITY.title) }) { Text("View Activity", color = Color.White, fontSize = 11.sp) }
                }
            }
        }

        GativxModuleId.HEALTH_VITALS -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("HEALTH & VITALS", color = accentOrange, fontWeight = FontWeight.Black, fontSize = 18.sp)
                Text("Measured Health Connect readings & per-device provenance ($measuredDate).", color = secondaryText, fontSize = 12.sp)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Column(Modifier.weight(1f).background(Color(0xFF0D1B2A), RoundedCornerShape(10.dp)).padding(10.dp)) {
                        Text("STEPS", color = secondaryText, fontSize = 9.sp, fontWeight = FontWeight.Bold)
                        Text(steps?.toString() ?: "No data", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold)
                    }
                    Column(Modifier.weight(1f).background(Color(0xFF0D1B2A), RoundedCornerShape(10.dp)).padding(10.dp)) {
                        Text("ACTIVE ENERGY", color = secondaryText, fontSize = 9.sp, fontWeight = FontWeight.Bold)
                        Text(activeEnergy?.let { "${it.toInt()} kcal" } ?: "No data", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold)
                    }
                    Column(Modifier.weight(1f).background(Color(0xFF0D1B2A), RoundedCornerShape(10.dp)).padding(10.dp)) {
                        Text("WEIGHT", color = secondaryText, fontSize = 9.sp, fontWeight = FontWeight.Bold)
                        Text(missionProfile?.latestWeightKg?.let { "%.1f kg".format(Locale.US, it) } ?: "No data", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold)
                    }
                }
                Text(watchSyncStatus, color = Color(0xFFFFC66D), fontSize = 11.sp)
                Text(
                    "Heart Rate / SpO2 / Blood Pressure: not yet wired into this Health Connect scope (never fabricated).",
                    color = secondaryText,
                    fontSize = 11.sp
                )
                if (perSourceMetrics.isNotEmpty()) {
                    Text("PER-SOURCE TELEMETRY LEDGER (SEPARATE SOURCES):", color = accentOrange, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                    perSourceMetrics.take(6).forEach { metric ->
                        Text(
                            "• ${metric.localDate} · ${metric.sourceBadgeLabel()} · ${metric.steps ?: "—"} steps · ${metric.activeKcal?.toInt() ?: "—"} kcal",
                            color = Color.White,
                            fontSize = 11.sp
                        )
                    }
                }
                Button(onClick = onConnectHealthConnect) { Text(if (healthReady) "Refresh Health Connect" else "Connect Health Connect") }
            }
        }

        GativxModuleId.NUTRITION_DIET -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("NUTRITION & DIET", color = accentOrange, fontWeight = FontWeight.Black, fontSize = 18.sp)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(modifier = Modifier.clickable {
                        onRequestExplanation("Nutrition Contract" to "Meal diary, calories, carbs, protein, and fats require an approved nutrition sync schema. GATIVX never shows dummy macros.")
                    }) {
                        ModuleVisualRing(progress = 0f, color = Color(0xFF475569), centerLabel = "No data")
                    }
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        ModuleBarRow("PROTEIN", "Unavailable", 0f, Color(0xFF22C55E))
                        ModuleBarRow("CARBS", "Unavailable", 0f, Color(0xFFF59E0B))
                        ModuleBarRow("FATS", "Unavailable", 0f, Color(0xFFEF4444))
                    }
                }
                Text(
                    "Nutrition & meal macro diary entries are unavailable in the current Android contract until verified nutrition sync is wired.",
                    color = Color.White,
                    fontSize = 12.sp
                )
                Button(onClick = { onOpenModule(GativxModuleId.HYDRATION.title) }) { Text("Open Hydration (ml)") }
            }
        }

        GativxModuleId.SLEEP -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("SLEEP", color = accentOrange, fontWeight = FontWeight.Black, fontSize = 18.sp)
                // Sleep stage visual timeline (honest empty state)
                Row(Modifier.fillMaxWidth().height(18.dp).clip(RoundedCornerShape(6.dp)).background(Color(0xFF1B2C3E))) {
                    Box(Modifier.weight(1f).height(18.dp).background(Color(0xFF1E3A5F).copy(alpha = 0.55f)))
                    Box(Modifier.weight(1f).height(18.dp).background(Color(0xFF312E81).copy(alpha = 0.55f)))
                    Box(Modifier.weight(1f).height(18.dp).background(Color(0xFF0F766E).copy(alpha = 0.55f)))
                    Box(Modifier.weight(1f).height(18.dp).background(Color(0xFF334155).copy(alpha = 0.55f)))
                }
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("Deep: —", color = secondaryText, fontSize = 10.sp)
                    Text("Core: —", color = secondaryText, fontSize = 10.sp)
                    Text("REM: —", color = secondaryText, fontSize = 10.sp)
                    Text("Awake: —", color = secondaryText, fontSize = 10.sp)
                }
                Text(
                    "No measured Health Connect sleep sessions are available in the current read scope. Deep, light, and REM stages are never fabricated.",
                    color = Color.White,
                    fontSize = 12.sp
                )
                Text(watchSyncStatus, color = secondaryText, fontSize = 11.sp)
            }
        }

        GativxModuleId.HYDRATION -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("HYDRATION (ML)", color = Color(0xFF38BDF8), fontWeight = FontWeight.Black, fontSize = 18.sp)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(modifier = Modifier.clickable {
                        onRequestExplanation("Hydration Progress (ml)" to "Logged $waterMl ml of your $waterGoalMl ml daily target using idempotent add_water_intake persistence. Only explicit entries are counted.")
                    }) {
                        ModuleVisualRing(
                            progress = (waterMl.toFloat() / waterGoalMl.coerceAtLeast(1)).coerceIn(0f, 1f),
                            color = Color(0xFF38BDF8),
                            centerLabel = "$waterMl ml"
                        )
                    }
                    Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Text("WATER INTAKE · $waterMl / $waterGoalMl ml", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                        Text(hydrationSyncStatus, color = secondaryText, fontSize = 11.sp)
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Button(onClick = { onAddWater(250) }, enabled = !hydrationSaving && isSignedIn) { Text("+250 ml") }
                            Button(onClick = { onAddWater(500) }, enabled = !hydrationSaving && isSignedIn) { Text("+500 ml") }
                        }
                    }
                }
                Text("Hydration entries use idempotent add_water_intake cloud persistence in millilitres (ml).", color = secondaryText, fontSize = 10.sp)
            }
        }

        GativxModuleId.MEDIA_MOTIVATION -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("MEDIA / MOTIVATION / SONGS", color = accentOrange, fontWeight = FontWeight.Black, fontSize = 18.sp)
                Row(
                    Modifier.fillMaxWidth().background(Color(0xFF0D1B2A), RoundedCornerShape(12.dp)).padding(14.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Text("AUDIO STREAM · NOT CONNECTED", color = Color(0xFFFFC66D), fontSize = 10.sp, fontWeight = FontWeight.Bold)
                        Text("Curated playlists require media service integration.", color = Color.White, fontSize = 12.sp)
                    }
                    Text("♪", color = accentOrange, fontSize = 24.sp, fontWeight = FontWeight.Black)
                }
                Text("Spoken coaching cues in English, हिन्दी, मराठी, and ಕನ್ನಡ are available live inside Guru Mode.", color = secondaryText, fontSize = 11.sp)
                Button(onClick = { onOpenModule(GativxModuleId.GURU_MODE.title) }) { Text("Open Talking Guru Mode") }
            }
        }

        GativxModuleId.REPORTS_INSIGHTS -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("REPORTS & INSIGHTS", color = accentOrange, fontWeight = FontWeight.Black, fontSize = 18.sp)
                Text("Visual breakdown derived strictly from measured per-source records ($measuredDate):", color = secondaryText, fontSize = 12.sp)
                ModuleBarRow("STEPS (TODAY)", steps?.toString() ?: "No data", ((steps ?: 0L).toFloat() / 10_000f), accentOrange)
                ModuleBarRow("ACTIVE ENERGY", activeEnergy?.let { "${it.toInt()} kcal" } ?: "No data", ((activeEnergy ?: 0.0).toFloat() / 500f), Color(0xFFF59E0B))
                ModuleBarRow("HYDRATION", "$waterMl ml", (waterMl.toFloat() / waterGoalMl.coerceAtLeast(1)), Color(0xFF38BDF8))
                ModuleBarRow("SESSIONS", "$completedWalkCount saved", (completedWalkCount.toFloat() / 10f), Color(0xFF22C55E))
                Text("Cross-device totals are kept separated by source/device and never summed raw.", color = secondaryText, fontSize = 10.sp)
                OutlinedButton(
                    onClick = {
                        onRequestExplanation(
                            "Per-Source Reporting Policy" to "GATIVX records daily telemetry per (user_id, local_date, source_platform, device_id) so Android Health Connect, iPhone Apple HealthKit, and watch sources never overwrite or sum into inflated totals."
                        )
                    }
                ) { Text("Inspect deduplication contract", color = Color.White, fontSize = 11.sp) }
            }
        }

        GativxModuleId.CHALLENGES_EVENTS -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("CHALLENGES & EVENTS", color = accentOrange, fontWeight = FontWeight.Black, fontSize = 18.sp)
                Text("MISSION 75 · Personal Milestone Progress", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                ModuleBarRow("COMPLETED SESSIONS", "$completedWalkCount / 75", (completedWalkCount.toFloat() / 75f), accentOrange)
                Text(
                    "Live community challenges are paused until backend challenge services are enabled. Local milestone progress counts verified WalkOn sessions only.",
                    color = secondaryText,
                    fontSize = 12.sp
                )
            }
        }

        GativxModuleId.ABOUT -> Card(colors = CardDefaults.cardColors(containerColor = cardColor), shape = RoundedCornerShape(16.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("ABOUT GATIVX™", color = accentOrange, fontWeight = FontWeight.Black, fontSize = 20.sp)
                acronymContent()
                Text(GativxBrand.ATTRIBUTION, color = Color(0xFFC5A16B), fontWeight = FontWeight.SemiBold, fontSize = 12.sp)
                Text("• 100% real hardware/sensor telemetry only (Health Connect & Core Location/Step Counter). Zero fabricated metrics.", color = secondaryText, fontSize = 11.sp)
                Text("• Map rendering powered by MapLibre Native & OpenStreetMap (© OpenStreetMap contributors).", color = secondaryText, fontSize = 11.sp)
                Text("• Authentication: Email/Password (Non-OTP) via encrypted Android Keystore session vault.", color = secondaryText, fontSize = 11.sp)
                Text("• ${GativxMemberProfileRules.PROFILE_VERSION_REQUIRED_MESSAGE}.", color = Color(0xFFFFB74D), fontSize = 11.sp)
            }
        }

        else -> Unit
    }
}
