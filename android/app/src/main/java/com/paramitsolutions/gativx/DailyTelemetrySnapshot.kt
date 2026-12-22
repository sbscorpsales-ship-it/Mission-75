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
