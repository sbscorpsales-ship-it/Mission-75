package com.paramitsolutions.gativx

enum class DailyTelemetrySource(val wireValue: String) {
    APPLE_HEALTH_KIT("apple_healthkit"),
    ANDROID_HEALTH_CONNECT("android_health_connect")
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
    val deduplicationKey: String
        get() = listOf(
            accountId,
            subAccountOrMemberId.orEmpty(),
            deviceId,
            source.wireValue,
            asOfTimestamp
        ).joinToString("|")

    fun hasValidMeasuredValues(): Boolean =
        (steps == null || steps >= 0) &&
        listOfNotNull(activeEnergyKcal, exerciseMinutes, walkingRunningDistanceKm,
            averageHeartRateBpm, restingEnergyKcal).all { it.isFinite() && it >= 0.0 }

    companion object {
        fun deduplicated(values: List<DailyTelemetrySnapshot>): List<DailyTelemetrySnapshot> {
            val seen = HashSet<String>()
            return values.filter { seen.add(it.deduplicationKey) }
        }
    }
}
