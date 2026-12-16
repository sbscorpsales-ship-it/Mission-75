package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.util.UUID

class GativxHydrationRulesTest {
    @Test fun acceptsOnlyIndividualBoundedWaterIntakes() {
        assertEquals(250, GativxHydrationRules.parseIntakeMillilitres("250"))
        assertEquals(5000, GativxHydrationRules.parseIntakeMillilitres(" 5000 "))
        listOf("", "0", "-1", "1.5", "5001", "99999", "water").forEach {
            assertNull("Should reject $it", GativxHydrationRules.parseIntakeMillilitres(it))
        }
    }

    @Test fun waterStorageIsScopedByMemberAndLocalDay() {
        assertEquals("daily-water:member-a:2026-12-13", GativxHydrationRules.storageKey("member-a", "2026-12-13"))
        assertEquals("daily-water:member-b:2026-12-13", GativxHydrationRules.storageKey("member-b", "2026-12-13"))
        assertEquals("daily-water:member-a:2026-12-14", GativxHydrationRules.storageKey("member-a", "2026-12-14"))
        assertNull(GativxHydrationRules.storageKey("", "2026-12-13"))
        assertNull(GativxHydrationRules.storageKey("member-a", "13-12-2026"))
        assertNull(GativxHydrationRules.storageKey("member-a", "2026-99-99"))
    }

    @Test fun eachIntakeHasAStableAccountAndDayScopedOperationKey() {
        val id = UUID.fromString("3f2f7b2a-6f67-4d42-9b1e-7b8bfb70d6e1").toString()
        val expected = "daily-water:member-a:2026-12-13:event:$id"
        assertEquals(expected, GativxHydrationRules.eventStorageKey("member-a", "2026-12-13", id))
        assertEquals(expected, GativxHydrationRules.eventStorageKey("member-a", "2026-12-13", id))
        assertNull(GativxHydrationRules.eventStorageKey("member-a", "2026-12-13", "invalid"))
    }

    @Test fun eventQueuesAreIsolatedByMemberAndLocalDay() {
        val id = UUID.fromString("3f2f7b2a-6f67-4d42-9b1e-7b8bfb70d6e1").toString()
        val a = GativxHydrationRules.eventStorageKey("member-a", "2026-12-13", id)
        assertEquals(false, a == GativxHydrationRules.eventStorageKey("member-b", "2026-12-13", id))
        assertEquals(false, a == GativxHydrationRules.eventStorageKey("member-a", "2026-12-14", id))
    }
}
