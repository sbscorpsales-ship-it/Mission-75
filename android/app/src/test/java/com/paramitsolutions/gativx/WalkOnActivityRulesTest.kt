package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WalkOnActivityRulesTest {
    private data class Record(
        val id: String,
        val owner: String?,
        val steps: Long,
        val startedAt: String,
        val finishedAt: String,
        val durationSeconds: Long
    )

    @Test
    fun stepOnlySessionIsNotClassifiedAsGpsRoute() {
        assertTrue(WalkOnActivityRules.isStepOnly(pointsCount = 0, measuredSteps = 245))
        assertFalse(WalkOnActivityRules.isStepOnly(pointsCount = 0, measuredSteps = 0))
        assertFalse(WalkOnActivityRules.isStepOnly(pointsCount = 2, measuredSteps = 245))
    }

    @Test
    fun stepOnlyRecordingRequiresTheRealHardwareSensorAndPermission() {
        assertTrue(WalkOnActivityRules.canRecordStepOnly(true, true))
        assertFalse(WalkOnActivityRules.canRecordStepOnly(false, true))
        assertFalse(WalkOnActivityRules.canRecordStepOnly(true, false))
    }

    @Test
    fun duplicateFinishUpsertsTheSameSessionInsteadOfCreatingAnotherRecord() {
        val original = Record("stable-session", "member-a", 120, "start", "finish-1", 60)
        val retry = original.copy(steps = 245, finishedAt = "finish-2", durationSeconds = 90)
        val once = WalkOnActivityRules.upsertBySessionId(listOf(original), retry) { it.id }
        val twice = WalkOnActivityRules.upsertBySessionId(once, retry) { it.id }

        assertEquals(1, twice.size)
        assertEquals(retry, twice.single())
    }

    @Test
    fun failedStorageWriteDoesNotPassTheVerificationGate() {
        val expected = listOf(Record("s1", "member-a", 50, "start", "finish", 30))
        var persisted = emptyList<Record>()
        val saved = WalkOnActivityRules.writeAndVerify(
            expected,
            write = { false },
            read = { persisted }
        )

        assertFalse(saved)
        assertTrue(persisted.isEmpty())
    }

    @Test
    fun accountSwitchCannotExposeAnotherMembersPendingActivity() {
        val records = listOf(
            Record("a", "member-a", 100, "s", "f", 60),
            Record("b", "member-b", 200, "s", "f", 90),
            Record("local", null, 50, "s", "f", 20)
        )

        assertEquals(listOf("a"), WalkOnActivityRules.ownedBy(records, "member-a") { it.owner }.map { it.id })
        assertEquals(listOf("b"), WalkOnActivityRules.ownedBy(records, "member-b") { it.owner }.map { it.id })
    }

    @Test
    fun recoveredSessionRetainsStableIdentityAndMeasuredMetadata() {
        val recovered = Record("same-session-id", "member-a", 345, "2026-12-06T01:00:00Z", "2026-12-06T01:08:00Z", 480)
        val persisted = WalkOnActivityRules.upsertBySessionId(emptyList(), recovered) { it.id }

        assertEquals("same-session-id", persisted.single().id)
        assertEquals(345L, persisted.single().steps)
        assertEquals(480L, persisted.single().durationSeconds)
        assertEquals("2026-12-06T01:00:00Z", persisted.single().startedAt)
    }

    @Test
    fun retryAfterSuccessfulCloudUpsertRemainsIdempotent() {
        val record = Record("stable-session", "member-a", 500, "start", "finish", 300)
        val first = WalkOnActivityRules.upsertBySessionId(emptyList(), record) { it.id }
        val retry = WalkOnActivityRules.upsertBySessionId(first, record) { it.id }

        assertEquals(1, retry.size)
        assertEquals(record, retry.single())
    }
}
