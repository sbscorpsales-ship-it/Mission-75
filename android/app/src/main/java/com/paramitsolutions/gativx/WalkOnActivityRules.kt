package com.paramitsolutions.gativx

/**
 * Pure rules shared by encrypted WalkOn persistence and its regression tests.
 * A step-only activity is never a GPS route and is keyed by its original session ID.
 */
internal object WalkOnActivityRules {
    fun isStepOnly(pointsCount: Int, measuredSteps: Long): Boolean =
        pointsCount == 0 && measuredSteps > 0

    fun canRecordStepOnly(stepSensorAvailable: Boolean, activityPermissionGranted: Boolean): Boolean =
        stepSensorAvailable && activityPermissionGranted

    fun <T> upsertBySessionId(
        existing: List<T>,
        record: T,
        sessionId: (T) -> String
    ): List<T> = listOf(record) + existing.filterNot { sessionId(it) == sessionId(record) }

    fun <T> writeAndVerify(
        expected: List<T>,
        write: (List<T>) -> Boolean,
        read: () -> List<T>?
    ): Boolean = write(expected) && read() == expected

    fun <T> ownedBy(
        records: List<T>,
        userId: String,
        ownerId: (T) -> String?
    ): List<T> = records.filter { ownerId(it) == userId }
}
