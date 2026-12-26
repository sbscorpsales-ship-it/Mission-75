package com.paramitsolutions.gativx

import android.content.Context
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.time.Instant
import java.time.ZoneOffset
import java.util.UUID

enum class DailyTelemetrySource(val wireValue: String, val precedence: Int) {
    APPLE_HEALTH_KIT("apple_healthkit", 20),
    ANDROID_HEALTH_CONNECT("android_health_connect", 10)
}

enum class DailyTelemetryConnectionState(val wireValue: String) {
    CONNECTED("connected"),
    DENIED("denied"),
    UNAVAILABLE("unavailable"),
    SHARED_DEVICE_WARNING("shared_device_warning")
}

/**
 * Canonical per-source daily telemetry contract shared across Android, iOS, and Web Hub:
 * `(user_id, local_date, source_platform, device_id, steps, active_kcal, synced_at)`.
 * Records from different platforms/devices stay separate and are never summed into one raw total.
 */
internal data class PerSourceDailyMetric(
    val userId: String,
    val localDate: String,
    val sourcePlatform: String,
    val deviceId: String,
    val steps: Long? = null,
    val activeKcal: Double? = null,
    val syncedAt: String,
    val originApp: String? = null,
    val watchCompanionDetected: Boolean = false
) {
    val conflictKey: String
        get() = listOf(userId, localDate, sourcePlatform, deviceId).joinToString("|")

    fun hasValidMeasuredValues(): Boolean =
        userId.isNotBlank() &&
            localDate.isNotBlank() &&
            sourcePlatform.isNotBlank() &&
            deviceId.isNotBlank() &&
            (steps == null || steps >= 0L) &&
            (activeKcal == null || (activeKcal.isFinite() && activeKcal >= 0.0))

    fun sourceBadgeLabel(): String {
        val platformLabel = when (sourcePlatform.lowercase()) {
            "android_health_connect", "health_connect" -> "Health Connect"
            "apple_healthkit", "apple_health" -> "Apple HealthKit"
            "core_motion" -> "iPhone CoreMotion"
            else -> sourcePlatform
        }
        val originLabel = originApp?.takeIf { it.isNotBlank() }?.let { " · $it" }.orEmpty()
        return "$platformLabel · ${deviceId.take(12)}$originLabel"
    }

    fun toJson(): JSONObject = JSONObject()
        .put("user_id", userId)
        .put("local_date", localDate)
        .put("source_platform", sourcePlatform)
        .put("device_id", deviceId)
        .put("steps", steps ?: JSONObject.NULL)
        .put("active_kcal", activeKcal ?: JSONObject.NULL)
        .put("synced_at", syncedAt)
        .put("origin_app", originApp ?: JSONObject.NULL)
        .put("watch_companion_detected", watchCompanionDetected)

    companion object {
        fun fromJson(obj: JSONObject): PerSourceDailyMetric? {
            val userId = obj.optString("user_id").trim()
            val localDate = obj.optString("local_date").trim()
            val sourcePlatform = obj.optString("source_platform").trim()
            val deviceId = obj.optString("device_id").trim()
            val syncedAt = obj.optString("synced_at").trim()
            if (userId.isEmpty() || localDate.isEmpty() || sourcePlatform.isEmpty() || deviceId.isEmpty() || syncedAt.isEmpty()) {
                return null
            }
            val steps = if (obj.isNull("steps")) null else obj.optLong("steps", -1L).takeIf { it >= 0L }
            val activeKcal = if (obj.isNull("active_kcal")) null else obj.optDouble("active_kcal", Double.NaN).takeIf { it.isFinite() && it >= 0.0 }
            val originApp = obj.optString("origin_app").takeIf { it.isNotBlank() && it != "null" }
            val watchDetected = obj.optBoolean("watch_companion_detected", false)
            return PerSourceDailyMetric(
                userId = userId,
                localDate = localDate,
                sourcePlatform = sourcePlatform,
                deviceId = deviceId,
                steps = steps,
                activeKcal = activeKcal,
                syncedAt = syncedAt,
                originApp = originApp,
                watchCompanionDetected = watchDetected
            )
        }
    }
}

internal object PerSourceTelemetryLedger {
    private const val PREFS = "gativx_per_source_telemetry"
    private const val DEVICE_ID_KEY = "gativx_installation_device_id"
    private val KNOWN_WATCH_PACKAGES = listOf(
        "wear", "watch", "samsung", "shealth", "galaxy", "garmin", "fitbit", "zepp", "xiaomi", "amazfit", "polar", "coros", "suunto", "oneplus", "fossil"
    )

    fun deviceId(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val existing = prefs.getString(DEVICE_ID_KEY, null)?.takeIf { it.isNotBlank() }
        if (existing != null) return existing
        val modelPrefix = Build.MODEL.orEmpty().lowercase().replace(Regex("[^a-z0-9]+"), "-").trim('-').take(12).ifEmpty { "android" }
        val generated = "$modelPrefix-${UUID.randomUUID().toString().take(8)}"
        prefs.edit().putString(DEVICE_ID_KEY, generated).apply()
        return generated
    }

    fun isWatchOrigin(packageName: String?, hasWearableDeviceType: Boolean = false): Boolean {
        if (hasWearableDeviceType) return true
        val lower = packageName?.lowercase().orEmpty()
        return KNOWN_WATCH_PACKAGES.any { it in lower }
    }

    fun watchSyncStatusText(metricsForDay: List<PerSourceDailyMetric>, healthReady: Boolean): String {
        if (!healthReady) {
            return "Watch / companion app: Health Connect is not connected yet. Connect Health Connect and sync your watch companion app."
        }
        val watchSources = metricsForDay.filter { it.watchCompanionDetected }
        if (watchSources.isNotEmpty()) {
            val labels = watchSources.mapNotNull { it.originApp ?: it.sourcePlatform }.distinct().joinToString(", ")
            return "Watch / companion app synced via Health Connect ($labels)."
        }
        return "Watch / companion app: watch data has not yet landed in Health Connect today. Sync your watch companion app to write samples to Health Connect."
    }

    /** Idempotent per-(user_id, local_date, source_platform, device_id) upsert keeping newest valid synced_at. */
    fun upsert(existing: List<PerSourceDailyMetric>, incoming: List<PerSourceDailyMetric>): List<PerSourceDailyMetric> {
        val winners = linkedMapOf<String, PerSourceDailyMetric>()
        (existing + incoming).filter { it.hasValidMeasuredValues() }.forEach { candidate ->
            val current = winners[candidate.conflictKey]
            val candidateTime = runCatching { Instant.parse(candidate.syncedAt) }.getOrDefault(Instant.EPOCH)
            val currentTime = current?.let { runCatching { Instant.parse(it.syncedAt) }.getOrDefault(Instant.EPOCH) }
            if (current == null || !candidateTime.isBefore(currentTime)) {
                winners[candidate.conflictKey] = candidate
            }
        }
        return winners.values.sortedWith(compareByDescending<PerSourceDailyMetric> { it.localDate }.thenBy { it.sourcePlatform }.thenBy { it.deviceId })
    }

    fun loadForUser(context: Context, userId: String): List<PerSourceDailyMetric> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("ledger_$userId", null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { idx -> PerSourceDailyMetric.fromJson(arr.getJSONObject(idx)) }
        }.getOrDefault(emptyList())
    }

    fun saveForUser(context: Context, userId: String, records: List<PerSourceDailyMetric>): List<PerSourceDailyMetric> {
        val merged = upsert(loadForUser(context, userId), records).filter { it.userId == userId }.take(120)
        val arr = JSONArray()
        merged.forEach { arr.put(it.toJson()) }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("ledger_$userId", arr.toString()).apply()
        return merged
    }
}

/** Canonical measured daily snapshot. Null means unknown/not authorised, never zero. */
data class DailyTelemetrySnapshot(
    val accountId: String,
    val subAccountOrMemberId: String?,
    val deviceId: String,
    val source: DailyTelemetrySource,
    val asOfTimestamp: String,
    val connectionState: DailyTelemetryConnectionState,
    val steps: Long? = null,
    val activeEnergyKcal: Double? = null,
    val exerciseMinutes: Double? = null,
    val walkingRunningDistanceKm: Double? = null,
    val averageHeartRateBpm: Double? = null,
    val restingEnergyKcal: Double? = null
) {
    val dayKey: String
        get() = Instant.parse(asOfTimestamp).atZone(ZoneOffset.UTC).toLocalDate().toString()

    /** Provider-specific refresh provenance identity. */
    val refreshProvenanceKey: String
        get() = listOf(accountId, subAccountOrMemberId.orEmpty(), deviceId,
            source.wireValue, dayKey).joinToString("|")

    /** Cross-provider identity used only for reconciliation. */
    val reconciliationKey: String
        get() = listOf(accountId, subAccountOrMemberId.orEmpty(), deviceId, dayKey).joinToString("|")

    val deduplicationKey: String get() = refreshProvenanceKey

    fun hasValidMeasuredValues(): Boolean =
        (steps == null || steps >= 0) &&
        listOfNotNull(activeEnergyKcal, exerciseMinutes, walkingRunningDistanceKm,
            averageHeartRateBpm, restingEnergyKcal).all { it.isFinite() && it >= 0.0 }

    companion object {
        /** Preserve provider provenance while collapsing repeated same-provider refreshes. */
        fun deduplicated(values: List<DailyTelemetrySnapshot>): List<DailyTelemetrySnapshot> {
            val winners = linkedMapOf<String, DailyTelemetrySnapshot>()
            values.filter { it.hasValidMeasuredValues() }.forEach { candidate ->
                val current = winners[candidate.refreshProvenanceKey]
                if (current == null ||
                    Instant.parse(candidate.asOfTimestamp).isAfter(Instant.parse(current.asOfTimestamp))) {
                    winners[candidate.refreshProvenanceKey] = candidate
                }
            }
            return winners.values.sortedBy { it.refreshProvenanceKey }
        }

        /** Provider precedence reconciles sources only after refresh provenance is retained. */
        fun reconciled(values: List<DailyTelemetrySnapshot>): List<DailyTelemetrySnapshot> {
            val winners = linkedMapOf<String, DailyTelemetrySnapshot>()
            deduplicated(values).forEach { candidate ->
                val current = winners[candidate.reconciliationKey]
                if (current == null ||
                    candidate.source.precedence > current.source.precedence ||
                    (candidate.source.precedence == current.source.precedence &&
                        Instant.parse(candidate.asOfTimestamp).isAfter(Instant.parse(current.asOfTimestamp)))) {
                    winners[candidate.reconciliationKey] = candidate
                }
            }
            return winners.values.sortedBy { it.reconciliationKey }
        }
    }
}
