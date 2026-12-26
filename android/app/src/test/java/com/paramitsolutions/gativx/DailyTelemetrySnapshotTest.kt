package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DailyTelemetrySnapshotTest {
    private fun sample(
        account: String = "account-a", member: String? = "member-1",
        device: String = "device-1",
        source: DailyTelemetrySource = DailyTelemetrySource.ANDROID_HEALTH_CONNECT,
        timestamp: String = "2026-12-22T09:00:00Z",
        steps: Long? = 123
    ) = DailyTelemetrySnapshot(account, member, device, source, timestamp,
        DailyTelemetryConnectionState.CONNECTED, steps, 45.0)

    @Test fun keyUsesAttributionSourceAndUtcDayNotExactTimestamp() {
        val base = sample()
        assertEquals(base.deduplicationKey, sample(timestamp = "2026-12-22T19:30:00Z").deduplicationKey)
        assertNotEquals(base.deduplicationKey, sample(account = "account-b").deduplicationKey)
        assertNotEquals(base.deduplicationKey, sample(member = "member-2").deduplicationKey)
        assertNotEquals(base.deduplicationKey, sample(device = "device-2").deduplicationKey)
        assertNotEquals(base.deduplicationKey, sample(source = DailyTelemetrySource.APPLE_HEALTH_KIT).deduplicationKey)
        assertNotEquals(base.deduplicationKey, sample(timestamp = "2026-12-23T00:00:00Z").deduplicationKey)
    }

    @Test fun higherPrecedenceSourceWinsAfterRefreshProvenanceIsRetained() {
        val android = sample(source = DailyTelemetrySource.ANDROID_HEALTH_CONNECT, steps = 200)
        val apple = sample(source = DailyTelemetrySource.APPLE_HEALTH_KIT, steps = 100)
        assertEquals(2, DailyTelemetrySnapshot.deduplicated(listOf(android, apple)).size)
        val reconciled = DailyTelemetrySnapshot.reconciled(listOf(android, apple))
        assertEquals(1, reconciled.size)
        assertEquals(DailyTelemetrySource.APPLE_HEALTH_KIT, reconciled.single().source)
        assertEquals(100L, reconciled.single().steps)
    }

    @Test fun newestValidRefreshWinsWithinSamePartition() {
        val older = sample(timestamp = "2026-12-22T09:00:00Z", steps = 100)
        val newer = sample(timestamp = "2026-12-22T10:00:00Z", steps = 200)
        assertEquals(listOf(200L), DailyTelemetrySnapshot.deduplicated(listOf(older, newer)).map { it.steps })
    }

    @Test fun missingMetricsStayNullAndInvalidValuesAreRejected() {
        val value = sample(steps = null).copy(activeEnergyKcal = null)
        assertTrue(value.hasValidMeasuredValues())
        assertEquals(null, value.steps)
        assertFalse(sample(steps = -1).hasValidMeasuredValues())
        assertFalse(sample().copy(activeEnergyKcal = Double.NaN).hasValidMeasuredValues())
    }

    @Test fun perSourceDailyMetricsUpsertIdempotentlyWithoutSummingAcrossDevices() {
        val phoneOlder = PerSourceDailyMetric(
            userId = "user-1",
            localDate = "2026-12-26",
            sourcePlatform = "android_health_connect",
            deviceId = "pixel-123",
            steps = 3100,
            activeKcal = 120.0,
            syncedAt = "2026-12-26T08:00:00Z",
            originApp = "com.google.android.apps.fitness"
        )
        val phoneNewer = phoneOlder.copy(steps = 4200, syncedAt = "2026-12-26T10:00:00Z")
        val iphoneAppleHealth = PerSourceDailyMetric(
            userId = "user-1",
            localDate = "2026-12-26",
            sourcePlatform = "apple_healthkit",
            deviceId = "iphone-11-pro-max",
            steps = 5100,
            activeKcal = 180.0,
            syncedAt = "2026-12-26T10:05:00Z"
        )
        val merged = PerSourceTelemetryLedger.upsert(listOf(phoneOlder), listOf(phoneNewer, iphoneAppleHealth))
        assertEquals(2, merged.size)
        assertEquals(4200L, merged.first { it.sourcePlatform == "android_health_connect" }.steps)
        assertEquals(5100L, merged.first { it.sourcePlatform == "apple_healthkit" }.steps)
    }

    @Test fun watchSyncStatusSurfacesExplicitStateWhenWatchMissingOrPresent() {
        val phoneOnly = PerSourceDailyMetric(
            userId = "user-1",
            localDate = "2026-12-26",
            sourcePlatform = "android_health_connect",
            deviceId = "pixel-123",
            steps = 2500,
            syncedAt = "2026-12-26T09:00:00Z",
            originApp = "com.android.phone",
            watchCompanionDetected = false
        )
        assertTrue(PerSourceTelemetryLedger.watchSyncStatusText(listOf(phoneOnly), healthReady = true).contains("has not yet landed"))
        val withWatch = phoneOnly.copy(originApp = "com.sec.android.app.shealth", watchCompanionDetected = true)
        assertTrue(PerSourceTelemetryLedger.watchSyncStatusText(listOf(withWatch), healthReady = true).contains("Watch / companion app synced"))
    }
}
