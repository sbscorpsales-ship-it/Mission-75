package com.paramitsolutions.gativx

import java.time.Instant
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class HealthRingMetricsTest {
    @Test
    fun overlappingWatchAndPhoneSessionsAreCountedOnce() {
        val intervals = listOf(
            ExerciseInterval(Instant.parse("2026-12-27T08:00:00Z"), Instant.parse("2026-12-27T08:20:00Z")),
            ExerciseInterval(Instant.parse("2026-12-27T08:10:00Z"), Instant.parse("2026-12-27T08:30:00Z"))
        )
        assertEquals(30L, HealthRingMetrics.heartPoints(intervals))
    }

    @Test
    fun disjointSessionsAreAdded() {
        val intervals = listOf(
            ExerciseInterval(Instant.parse("2026-12-27T08:00:00Z"), Instant.parse("2026-12-27T08:10:00Z")),
            ExerciseInterval(Instant.parse("2026-12-27T09:00:00Z"), Instant.parse("2026-12-27T09:15:00Z"))
        )
        assertEquals(25L, HealthRingMetrics.heartPoints(intervals))
    }

    @Test
    fun emptyOrInvalidIntervalsRemainUnavailable() {
        assertNull(HealthRingMetrics.heartPoints(emptyList()))
        assertNull(HealthRingMetrics.heartPoints(listOf(
            ExerciseInterval(Instant.parse("2026-12-27T09:00:00Z"), Instant.parse("2026-12-27T09:00:00Z"))
        )))
    }
}
