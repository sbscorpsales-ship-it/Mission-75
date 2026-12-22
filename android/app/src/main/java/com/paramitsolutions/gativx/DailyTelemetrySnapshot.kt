package com.paramitsolutions.gativx

import java.time.Instant
import java.time.ZoneOffset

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

    val deduplicationKey: String
        get() = listOf(accountId, subAccountOrMemberId.orEmpty(), deviceId,
            source.wireValue, dayKey).joinToString("|")

    fun hasValidMeasuredValues(): Boolean =
        (steps == null || steps >= 0) &&
        listOfNotNull(activeEnergyKcal, exerciseMinutes, walkingRunningDistanceKm,
            averageHeartRateBpm, restingEnergyKcal).all { it.isFinite() && it >= 0.0 }

    companion object {
        /** One record per attribution/source/day; newest valid refresh wins. */
        fun deduplicated(values: List<DailyTelemetrySnapshot>): List<DailyTelemetrySnapshot> {
            val winners = linkedMapOf<String, DailyTelemetrySnapshot>()
            values.filter { it.hasValidMeasuredValues() }.forEach { candidate ->
                val current = winners[candidate.deduplicationKey]
                if (current == null ||
                    candidate.source.precedence > current.source.precedence ||
                    (candidate.source.precedence == current.source.precedence &&
                        Instant.parse(candidate.asOfTimestamp).isAfter(Instant.parse(current.asOfTimestamp)))) {
                    winners[candidate.deduplicationKey] = candidate
                }
            }
            return winners.values.sortedBy { it.deduplicationKey }
        }
    }
}
