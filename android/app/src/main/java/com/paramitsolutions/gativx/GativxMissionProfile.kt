package com.paramitsolutions.gativx

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.Instant
import java.time.temporal.ChronoUnit

/**
 * Account-isolated mission and weight data for Android.
 *
 * Every preference key includes the authenticated account scope. Callers must pass
 * a stable member/account identifier; guest scopes should be unique per installation/session.
 */
internal data class GativxMissionProfile(
    val accountScopeId: String,
    val codename: String,
    val customTitle: String,
    val startingWeightKg: Double?,
    val targetWeightKg: Double?,
    val latestWeightKg: Double?,
    val latestWeightSource: String?
) {
    val missionTitle: String
        get() = customTitle.trim().takeIf { it.isNotEmpty() }
            ?: codename.takeIf { it in CODENAMES }
            ?: DEFAULT_CODENAME

    val weightProgressPercent: Int
        get() = progressPercent(startingWeightKg, targetWeightKg, latestWeightKg)

    val weightEmptyState: String
        get() = if (latestWeightKg == null) "No log yet" else ""

    companion object {
        const val DEFAULT_CODENAME = "CHASE 75"
        val CODENAMES = listOf(
            "CHASE 75",
            "IRON CORE",
            "BUILD THE FRAME",
            "FORGE ARMOR",
            "SECOND WIND"
        )

        fun progressPercent(startKg: Double?, targetKg: Double?, currentKg: Double?): Int {
            if (startKg == null || targetKg == null || currentKg == null) return 0
            if (!startKg.isFinite() || !targetKg.isFinite() || !currentKg.isFinite()) return 0
            if (startKg <= 0.0 || targetKg <= 0.0 || currentKg <= 0.0 || startKg == targetKg) return 0
            return (((startKg - currentKg) / (startKg - targetKg)) * 100.0)
                .toInt()
                .coerceIn(0, 100)
        }
    }
}

internal class GativxMissionProfileStore(context: Context) {
    private val preferences = context.applicationContext
        .getSharedPreferences("gativx_member_missions", Context.MODE_PRIVATE)

    private fun key(accountScopeId: String, field: String): String {
        require(accountScopeId.isNotBlank()) { "accountScopeId must not be blank" }
        return "$field:$accountScopeId"
    }

    fun load(accountScopeId: String): GativxMissionProfile = GativxMissionProfile(
        accountScopeId = accountScopeId,
        codename = preferences.getString(key(accountScopeId, "codename"), GativxMissionProfile.DEFAULT_CODENAME)
            ?: GativxMissionProfile.DEFAULT_CODENAME,
        customTitle = preferences.getString(key(accountScopeId, "custom_title"), "").orEmpty(),
        startingWeightKg = preferences.getString(key(accountScopeId, "starting_weight_kg"), null)?.toDoubleOrNull(),
        targetWeightKg = preferences.getString(key(accountScopeId, "target_weight_kg"), null)?.toDoubleOrNull(),
        latestWeightKg = preferences.getString(key(accountScopeId, "latest_weight_kg"), null)?.toDoubleOrNull(),
        latestWeightSource = preferences.getString(key(accountScopeId, "latest_weight_source"), null)
    )

    fun saveMission(accountScopeId: String, codename: String, customTitle: String = "") {
        require(codename in GativxMissionProfile.CODENAMES) { "Unknown mission codename" }
        preferences.edit()
            .putString(key(accountScopeId, "codename"), codename)
            .putString(key(accountScopeId, "custom_title"), customTitle.trim())
            .apply()
    }

    fun saveWeightTargets(accountScopeId: String, startingKg: Double?, targetKg: Double?) {
        require(startingKg == null || (startingKg.isFinite() && startingKg in 20.0..500.0))
        require(targetKg == null || (targetKg.isFinite() && targetKg in 20.0..500.0))
        preferences.edit()
            .putString(key(accountScopeId, "starting_weight_kg"), startingKg?.toString())
            .putString(key(accountScopeId, "target_weight_kg"), targetKg?.toString())
            .apply()
    }

    fun saveManualWeight(accountScopeId: String, weightKg: Double, measuredAt: Instant = Instant.now()) {
        require(weightKg.isFinite() && weightKg in 20.0..500.0)
        preferences.edit()
            .putString(key(accountScopeId, "latest_weight_kg"), weightKg.toString())
            .putString(key(accountScopeId, "latest_weight_source"), "Manual log")
            .putString(key(accountScopeId, "latest_weight_at"), measuredAt.toString())
            .apply()
    }

    suspend fun readLatestHealthConnectWeight(
        accountScopeId: String,
        client: HealthConnectClient,
        now: Instant = Instant.now()
    ): Double? {
        val permission = HealthPermission.getReadPermission(WeightRecord::class)
        if (permission !in client.permissionController.getGrantedPermissions()) return null
        val records = client.readRecords(
            ReadRecordsRequest(
                recordType = WeightRecord::class,
                timeRangeFilter = TimeRangeFilter.between(now.minus(365, ChronoUnit.DAYS), now)
            )
        ).records
        val latest = records.maxByOrNull { it.time } ?: return null
        val kg = latest.weight.inKilograms
        if (!kg.isFinite() || kg !in 20.0..500.0) return null
        preferences.edit()
            .putString(key(accountScopeId, "latest_weight_kg"), kg.toString())
            .putString(key(accountScopeId, "latest_weight_source"), "Health Connect")
            .putString(key(accountScopeId, "latest_weight_at"), latest.time.toString())
            .apply()
        return kg
    }
}
