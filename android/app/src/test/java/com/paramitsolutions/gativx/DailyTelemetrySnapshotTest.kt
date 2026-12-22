package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DailyTelemetrySnapshotTest {
    private fun sample(
        account: String = "account-a",
        member: String? = "member-1",
        device: String = "device-1",
        source: DailyTelemetrySource = DailyTelemetrySource.ANDROID_HEALTH_CONNECT,
        timestamp: String = "2026-12-22T09:00:00Z"
    ) = DailyTelemetrySnapshot(
        accountId = account,
        subAccountOrMemberId = member,
        deviceId = device,
        source = source,
        asOfTimestamp = timestamp,
        connectionState = DailyTelemetryConnectionState.CONNECTED,
        steps = 123,
        activeEnergyKcal = 45.0
    )

    @Test fun deduplicationKeyIncludesAllAttributionDimensions() {
        val base = sample()
        assertNotEquals(base.deduplicationKey, sample(account = "account-b").deduplicationKey)
        assertNotEquals(base.deduplicationKey, sample(member = "member-2").deduplicationKey)
        assertNotEquals(base.deduplicationKey, sample(device = "device-2").deduplicationKey)
        assertNotEquals(base.deduplicationKey, sample(source = DailyTelemetrySource.APPLE_HEALTH_KIT).deduplicationKey)
        assertNotEquals(base.deduplicationKey, sample(timestamp = "2026-12-22T09:00:01Z").deduplicationKey)
    }

    @Test fun exactDuplicatesAreRemovedWithoutCollapsingOtherMembers() {
        val first = sample()
        val second = sample(account = "account-b")
        assertEquals(listOf(first, second), DailyTelemetrySnapshot.deduplicated(listOf(first, first, second)))
    }

    @Test fun missingMetricsStayNull() {
        val value = sample().copy(restingEnergyKcal = null, exerciseMinutes = null)
        assertTrue(value.hasValidMeasuredValues())
        assertEquals(null, value.restingEnergyKcal)
    }

    @Test fun negativeValuesAreRejected() {
        assertFalse(sample().copy(steps = -1).hasValidMeasuredValues())
        assertFalse(sample().copy(activeEnergyKcal = Double.NaN).hasValidMeasuredValues())
    }
}
