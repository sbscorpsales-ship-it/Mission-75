package com.paramitsolutions.gativx

import java.time.Duration
import java.time.Instant

data class ExerciseInterval(val start: Instant, val end: Instant)

internal object HealthRingMetrics {
    /**
     * GATIVX Heart Points are one point per verified exercise minute.
     * Merge overlapping intervals first so mirrored phone/watch sessions
     * cannot award the same minute twice.
     */
    fun heartPoints(intervals: List<ExerciseInterval>): Long? {
        val valid = intervals
            .filter { it.end.isAfter(it.start) }
            .sortedBy { it.start }
        if (valid.isEmpty()) return null

        var currentStart = valid.first().start
        var currentEnd = valid.first().end
        var totalSeconds = 0L
        for (interval in valid.drop(1)) {
            if (!interval.start.isAfter(currentEnd)) {
                if (interval.end.isAfter(currentEnd)) currentEnd = interval.end
            } else {
                totalSeconds += Duration.between(currentStart, currentEnd).seconds
                currentStart = interval.start
                currentEnd = interval.end
            }
        }
        totalSeconds += Duration.between(currentStart, currentEnd).seconds
        return totalSeconds.coerceAtLeast(0L) / 60L
    }
}
