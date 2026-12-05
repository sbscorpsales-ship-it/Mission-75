package com.paramitsolutions.gativx

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WalkOnStoreFinishRulesTest {
    @Test
    fun rejectsSessionWhenNeitherGpsPointsNorMeasuredStepsExist() {
        assertFalse(WalkOnStore.canFinish(pointsCount = 0, sessionSteps = 0))
    }

    @Test
    fun acceptsMeasuredStepOnlySessionWhenGpsIsUnavailable() {
        assertTrue(WalkOnStore.canFinish(pointsCount = 0, sessionSteps = 245))
    }

    @Test
    fun acceptsGpsRouteEvenWhenStepCounterIsUnavailable() {
        assertTrue(WalkOnStore.canFinish(pointsCount = 2, sessionSteps = 0))
    }

    @Test
    fun acceptsCombinedGpsAndStepMeasurements() {
        assertTrue(WalkOnStore.canFinish(pointsCount = 2, sessionSteps = 245))
    }
}
