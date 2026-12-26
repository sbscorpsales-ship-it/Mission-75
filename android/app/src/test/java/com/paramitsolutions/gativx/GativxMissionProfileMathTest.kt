package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Test

class GativxMissionProfileMathTest {
    @Test fun emptyWeightIsZeroPercentAndNoLogYet() {
        val profile = GativxMissionProfile("member-a", GativxMissionProfile.DEFAULT_CODENAME, "", 90.0, 75.0, null, null)
        assertEquals(0, profile.weightProgressPercent)
        assertEquals("No log yet", profile.weightEmptyState)
    }

    @Test fun measuredWeightProgressUsesStartingTargetAndLatestValues() {
        assertEquals(50, GativxMissionProfile.progressPercent(90.0, 70.0, 80.0))
        assertEquals(100, GativxMissionProfile.progressPercent(90.0, 70.0, 70.0))
        assertEquals(0, GativxMissionProfile.progressPercent(90.0, 70.0, 95.0))
    }

    @Test fun invalidOrIncompleteValuesNeverCreateProgress() {
        assertEquals(0, GativxMissionProfile.progressPercent(null, 70.0, 80.0))
        assertEquals(0, GativxMissionProfile.progressPercent(90.0, 90.0, 80.0))
        assertEquals(0, GativxMissionProfile.progressPercent(Double.NaN, 70.0, 80.0))
    }

    @Test fun approvedMissionCodenamesArePresent() {
        assertEquals(
            listOf("MISSION 75", "IRON CORE", "BUILD THE FRAME", "FORGE ARMOR", "SECOND WIND"),
            GativxMissionProfile.CODENAMES
        )
    }
}
