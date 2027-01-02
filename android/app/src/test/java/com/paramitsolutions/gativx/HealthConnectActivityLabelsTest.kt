package com.paramitsolutions.gativx

import androidx.health.connect.client.records.ExerciseSessionRecord
import org.junit.Assert.assertEquals
import org.junit.Test

class HealthConnectActivityLabelsTest {
    @Test fun commonSportsKeepTheirHealthConnectType() {
        assertEquals("Walking", HealthConnectActivityLabels.label(ExerciseSessionRecord.EXERCISE_TYPE_WALKING))
        assertEquals("Running", HealthConnectActivityLabels.label(ExerciseSessionRecord.EXERCISE_TYPE_RUNNING))
        assertEquals("Cycling", HealthConnectActivityLabels.label(ExerciseSessionRecord.EXERCISE_TYPE_BIKING))
        assertEquals("Pool Swimming", HealthConnectActivityLabels.label(ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL))
        assertEquals("Strength Training", HealthConnectActivityLabels.label(ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING))
    }

    @Test fun additionalSportsKeepTheirSpecificLabels() {
        assertEquals("Boxing", HealthConnectActivityLabels.label(ExerciseSessionRecord.EXERCISE_TYPE_BOXING))
        assertEquals("Hiking", HealthConnectActivityLabels.label(ExerciseSessionRecord.EXERCISE_TYPE_HIKING))
        assertEquals("Badminton", HealthConnectActivityLabels.label(ExerciseSessionRecord.EXERCISE_TYPE_BADMINTON))
        assertEquals("Football", HealthConnectActivityLabels.label(ExerciseSessionRecord.EXERCISE_TYPE_SOCCER))
    }

    @Test fun unknownFutureTypesStayGeneric() {
        assertEquals("Other Workout", HealthConnectActivityLabels.label(Int.MAX_VALUE))
    }
}
