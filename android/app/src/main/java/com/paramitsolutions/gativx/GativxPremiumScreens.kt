package com.paramitsolutions.gativx

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val GativxOrange = androidx.compose.ui.graphics.Color(0xFFFF7A1A)

@Composable
internal fun GativxGuruScreen(
    memberMission: String,
    measuredSteps: Long?,
    activeEnergyKcal: Double?,
    onOpenDiscover: () -> Unit,
    onStartWalk: () -> Unit
) {
    var question by remember { mutableStateOf("") }
    var guidance by remember {
        mutableStateOf("Start with one small action. Your consistency matters more than a perfect day.")
    }
    val mission = memberMission.trim().ifBlank { "Your personal purpose is ready to be written in your Mission." }

    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Card(
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
            shape = RoundedCornerShape(22.dp)
        ) {
            Column(Modifier.fillMaxWidth().padding(18.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                Text("GATIVX GURU", color = GativxOrange, fontSize = 12.sp, fontWeight = FontWeight.Black)
                Text("Your purpose. Your pace.", color = MaterialTheme.colorScheme.onSurface, fontSize = 24.sp, fontWeight = FontWeight.Bold)
                Text(
                    "A calm place to reconnect with your reason, choose a manageable next action and keep moving.",
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    fontSize = 13.sp
                )
                Text("YOUR WHY", color = GativxOrange, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                Text(mission, color = MaterialTheme.colorScheme.onSurface, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            }
        }
        Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface), shape = RoundedCornerShape(20.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                Text("TODAY'S CHECK-IN", color = GativxOrange, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Column(Modifier.weight(1f)) {
                        Text("Measured steps", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 10.sp)
                        Text(measuredSteps?.toString() ?: "—", color = MaterialTheme.colorScheme.onSurface, fontSize = 21.sp, fontWeight = FontWeight.Bold)
                    }
                    Column(Modifier.weight(1f)) {
                        Text("Active energy", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 10.sp)
                        Text(activeEnergyKcal?.let { "${it.toInt()} kcal" } ?: "—", color = MaterialTheme.colorScheme.onSurface, fontSize = 21.sp, fontWeight = FontWeight.Bold)
                    }
                }
                Text("Only readings supplied by the connected health source are shown.", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 10.sp)
            }
        }
        Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface), shape = RoundedCornerShape(20.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("ASK GURU", color = GativxOrange, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                OutlinedTextField(
                    value = question,
                    onValueChange = { question = it },
                    modifier = Modifier.fillMaxWidth(),
                    label = { Text("What would you like help with?") },
                    minLines = 2
                )
                Button(
                    onClick = {
                        val q = question.lowercase()
                        guidance = when {
                            q.contains("tired") || q.contains("motivat") || q.contains("give up") ->
                                "Pause without judging yourself. Remember why this goal matters, then choose just five comfortable minutes of movement or one restorative action."
                            q.contains("food") || q.contains("diet") || q.contains("nutrition") ->
                                "Choose one practical step: plan your next balanced meal, include a protein source and drink water. Keep it sustainable."
                            q.contains("walk") || q.contains("steps") ->
                                "Choose a comfortable route and a pace at which you can still speak. Start gently; let your measured activity guide your progress."
                            q.isBlank() -> "Write one thing that feels difficult today. We can turn it into a smaller next action."
                            else -> "Break the goal into one action you can complete today. Make it specific, realistic and connected to your personal reason."
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(containerColor = GativxOrange, contentColor = androidx.compose.ui.graphics.Color(0xFF1A120C))
                ) { Text("Get a guided next step", fontWeight = FontWeight.Bold) }
                Text(guidance, color = MaterialTheme.colorScheme.onSurface, fontSize = 13.sp)
                Text(
                    "Guided coaching is available in this build. A connected conversational AI service is not yet enabled; this screen does not claim to provide AI-generated medical advice.",
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    fontSize = 10.sp
                )
            }
        }
        Button(onClick = onStartWalk, modifier = Modifier.fillMaxWidth()) { Text("Start WalkOn") }
        Button(
            onClick = onOpenDiscover,
            modifier = Modifier.fillMaxWidth(),
            colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.surfaceVariant, contentColor = MaterialTheme.colorScheme.onSurface)
        ) { Text("Explore YouTube & Music") }
    }
}

@Composable
internal fun GativxCommunityScreen() {
    val context = LocalContext.current
    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface), shape = RoundedCornerShape(22.dp)) {
            Column(Modifier.fillMaxWidth().padding(18.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                Text("GATIVX COMMUNITY", color = GativxOrange, fontSize = 12.sp, fontWeight = FontWeight.Black)
                Text("Move together. Grow together.", color = MaterialTheme.colorScheme.onSurface, fontSize = 23.sp, fontWeight = FontWeight.Bold)
                Text(
                    "A supportive space for shared goals, walking challenges, learning and encouragement.",
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    fontSize = 13.sp
                )
                Button(
                    onClick = {
                        val share = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, "Join me on GATIVX™ — Goal | Action | Track | Improve | Vitality | eXCEL. Let's move with purpose.")
                        }
                        context.startActivity(Intent.createChooser(share, "Invite to GATIVX Community"))
                    },
                    modifier = Modifier.fillMaxWidth(),
                    colors = ButtonDefaults.buttonColors(containerColor = GativxOrange, contentColor = androidx.compose.ui.graphics.Color(0xFF1A120C))
                ) { Text("Invite a friend", fontWeight = FontWeight.Bold) }
            }
        }
        Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface), shape = RoundedCornerShape(20.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                Text("COMMUNITY FEATURES", color = GativxOrange, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                listOf(
                    "Member feed and achievements",
                    "Walking groups and team challenges",
                    "Encouragement, comments and reactions",
                    "Community leaderboards"
                ).forEach { item ->
                    Text("•  $item", color = MaterialTheme.colorScheme.onSurface, fontSize = 13.sp)
                }
                Spacer(Modifier.height(2.dp))
                Text(
                    "Live posts, groups and leaderboards are not connected in this build. No sample members, fake posts or invented activity are displayed. These features require secure account-scoped community services and moderation.",
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    fontSize = 10.sp
                )
            }
        }
    }
}

@Composable
internal fun GativxDiscoverScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    var language by remember { mutableStateOf("English") }
    val languages = listOf("English", "Hindi", "Kannada", "Marathi", "Telugu", "Tamil")
    val topics = listOf(
        "Walking motivation and self-control",
        "NLP and communication skills",
        "Mindfulness and meditation",
        "Yoga and mobility",
        "Strength training and workouts",
        "Vegetarian nutrition and healthy cooking"
    )
    fun openExternal(url: String) {
        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
    }
    fun youtubeSearch(query: String) {
        openExternal("https://www.youtube.com/results?search_query=" + Uri.encode(query))
    }

    Column(verticalArrangement = Arrangement.spacedBy(13.dp)) {
        Button(onClick = onBack, colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.surfaceVariant, contentColor = MaterialTheme.colorScheme.onSurface)) {
            Text("Back")
        }
        Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface), shape = RoundedCornerShape(22.dp)) {
            Column(Modifier.fillMaxWidth().padding(17.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                Text("DISCOVER", color = GativxOrange, fontSize = 12.sp, fontWeight = FontWeight.Black)
                Text("Learn. Listen. Recharge.", color = MaterialTheme.colorScheme.onSurface, fontSize = 23.sp, fontWeight = FontWeight.Bold)
                Text("A separate media space for learning, movement, focus and recovery. Media activity never counts as fitness activity.", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 12.sp)
            }
        }
        Text("Choose your language", color = MaterialTheme.colorScheme.onSurface, fontWeight = FontWeight.Bold)
        languages.chunked(3).forEach { group ->
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                group.forEach { item ->
                    FilterChip(
                        selected = language == item,
                        onClick = { language = item },
                        label = { Text(item, fontSize = 11.sp) }
                    )
                }
            }
        }
        Text("YOUTUBE CHANNEL DISCOVERY", color = GativxOrange, fontSize = 11.sp, fontWeight = FontWeight.Bold)
        topics.forEach { topic ->
            Card(
                modifier = Modifier.fillMaxWidth().clickable { youtubeSearch("$topic $language") },
                colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
                shape = RoundedCornerShape(15.dp)
            ) {
                Column(Modifier.fillMaxWidth().padding(14.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text(topic, color = MaterialTheme.colorScheme.onSurface, fontWeight = FontWeight.SemiBold, fontSize = 13.sp)
                    Text("Find relevant channels on YouTube · $language", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 10.sp)
                }
            }
        }
        Text("MUSIC & AUDIO", color = GativxOrange, fontSize = 11.sp, fontWeight = FontWeight.Bold)
        listOf(
            "Workout music" to "https://music.youtube.com/search?q=workout%20music",
            "Focus music" to "https://music.youtube.com/search?q=focus%20music",
            "Relaxation and sleep" to "https://music.youtube.com/search?q=relaxation%20sleep%20music",
            "Guided meditation" to "https://www.youtube.com/results?search_query=" + Uri.encode("guided meditation $language")
        ).forEach { (label, url) ->
            Button(
                onClick = { openExternal(url) },
                modifier = Modifier.fillMaxWidth(),
                colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.surfaceVariant, contentColor = MaterialTheme.colorScheme.onSurface)
            ) { Text(label) }
        }
        Text(
            "These are external YouTube discovery and YouTube Music shortcuts, not an editorially verified channel catalogue. Members can return to GATIVX using normal app navigation.",
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            fontSize = 10.sp
        )
    }
}

@Composable
internal fun GativxProgressScreen(
    measuredSteps: Long?,
    activeEnergyKcal: Double?,
    currentWeightKg: String,
    targetWeightKg: String,
    onOpenMission: () -> Unit,
    onOpenActivity: () -> Unit
) {
    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface), shape = RoundedCornerShape(22.dp)) {
            Column(Modifier.fillMaxWidth().padding(18.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("PROGRESS & INSIGHTS", color = GativxOrange, fontSize = 12.sp, fontWeight = FontWeight.Black)
                Text("See what is changing.", color = MaterialTheme.colorScheme.onSurface, fontSize = 23.sp, fontWeight = FontWeight.Bold)
                Text("Only saved measurements are shown. Trends appear when enough dated records exist.", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 12.sp)
            }
        }
        Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface), shape = RoundedCornerShape(20.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("TODAY'S MEASURED ACTIVITY", color = GativxOrange, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Column(Modifier.weight(1f)) {
                        Text("Steps", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 11.sp)
                        Text(measuredSteps?.toString() ?: "—", color = MaterialTheme.colorScheme.onSurface, fontSize = 23.sp, fontWeight = FontWeight.Bold)
                    }
                    Column(Modifier.weight(1f)) {
                        Text("Active energy", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 11.sp)
                        Text(activeEnergyKcal?.let { "${it.toInt()} kcal" } ?: "—", color = MaterialTheme.colorScheme.onSurface, fontSize = 23.sp, fontWeight = FontWeight.Bold)
                    }
                }
                Text("Source: connected Health Connect readings. Missing values remain unavailable.", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 10.sp)
            }
        }
        Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface), shape = RoundedCornerShape(20.dp)) {
            Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                Text("WEIGHT GOAL", color = GativxOrange, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Column {
                        Text("Current", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 10.sp)
                        Text(currentWeightKg.takeIf { it.isNotBlank() }?.let { "$it kg" } ?: "Not set", color = MaterialTheme.colorScheme.onSurface, fontWeight = FontWeight.Bold)
                    }
                    Column {
                        Text("Target", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 10.sp)
                        Text(targetWeightKg.takeIf { it.isNotBlank() }?.let { "$it kg" } ?: "Not set", color = MaterialTheme.colorScheme.onSurface, fontWeight = FontWeight.Bold)
                    }
                }
                Text("No percentage or trend is inferred from a single reading.", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 10.sp)
            }
        }
        Button(onClick = onOpenMission, modifier = Modifier.fillMaxWidth()) { Text("Review my Mission") }
        Button(
            onClick = onOpenActivity,
            modifier = Modifier.fillMaxWidth(),
            colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.surfaceVariant, contentColor = MaterialTheme.colorScheme.onSurface)
        ) { Text("View Activity history") }
    }
}
