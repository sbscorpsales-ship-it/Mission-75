package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class GativxHydrationRulesTest {
    @Test fun acceptsOnlyBoundedWholeMillilitreTotals() {
        assertEquals(0, GativxHydrationRules.parseDailyMillilitres("0"))
        assertEquals(1750, GativxHydrationRules.parseDailyMillilitres(" 1750 "))
        assertEquals(20_000, GativxHydrationRules.parseDailyMillilitres("20000"))
        listOf("", "-1", "1.5", "20001", "999999", "water").forEach {
            assertNull("Should reject $it", GativxHydrationRules.parseDailyMillilitres(it))
        }
    }

    @Test fun waterStorageIsScopedByMemberAndLocalDay() {
        val memberA = GativxHydrationRules.storageKey("member-a", "2026-12-13")
        val memberB = GativxHydrationRules.storageKey("member-b", "2026-12-13")
        val nextDay = GativxHydrationRules.storageKey("member-a", "2026-12-14")
        assertEquals("daily-water:member-a:2026-12-13", memberA)
        assertEquals("daily-water:member-b:2026-12-13", memberB)
        assertEquals("daily-water:member-a:2026-12-14", nextDay)
        assertNull(GativxHydrationRules.storageKey("", "2026-12-13"))
        assertNull(GativxHydrationRules.storageKey("member-a", "13-12-2026"))
        assertNull(GativxHydrationRules.storageKey("member-a", "2026-99-99"))
    }

    @Test fun olderUploadCannotAcknowledgeANewerOfflineEdit() {
        assertEquals(true, GativxHydrationRules.mayAcknowledge("revision-a", "revision-a"))
        assertEquals(false, GativxHydrationRules.mayAcknowledge("revision-a", "revision-b"))
        assertEquals(false, GativxHydrationRules.mayAcknowledge(null, "revision-b"))
    }
}
