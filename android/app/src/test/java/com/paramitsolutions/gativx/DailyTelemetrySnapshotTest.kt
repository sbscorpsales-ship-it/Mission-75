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
}
