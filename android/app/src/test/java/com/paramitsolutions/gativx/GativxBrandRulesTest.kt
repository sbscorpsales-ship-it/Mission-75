package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class GativxBrandRulesTest {
    @Test
    fun universalAcronymUsesExcellenceAndDarkBlueX() {
        assertEquals(
            "GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE",
            GativxBrand.ACRONYM
        )
        assertEquals(
            GativxBrand.ACRONYM,
            GativxBrand.ACRONYM_PREFIX + GativxBrand.ACRONYM_ACCENT_LETTER + GativxBrand.ACRONYM_SUFFIX
        )
        assertEquals("X", GativxBrand.ACRONYM_ACCENT_LETTER)
        assertFalse(GativxBrand.ACRONYM.endsWith("| EXCEL"))
        assertTrue(GativxBrand.ACRONYM.endsWith("EXCELLENCE"))
        assertEquals("Gati = movement, speed, progress · Param IT Solutions™, Belgaum", GativxBrand.ATTRIBUTION)
    }

    @Test
    fun guruGreetingIsNotRoutedToMetrics() {
        val reply = GativxGuruResponder.reply("Hi Guru", GativxGuruLanguage.ENGLISH, "Health", "Walk daily", null, 0, 2000)
        assertTrue(reply.startsWith("Hello!"))
        assertFalse(reply.contains("steps"))
        assertFalse(reply.contains("2000 ml"))
    }

    @Test
    fun multilingualGuruRespondsInAllFourLanguagesWithoutFabricatingMissingSteps() {
        for (language in GativxGuruLanguage.entries) {
            val hydrationReply = GativxGuruResponder.reply(
                prompt = "water ml",
                language = language,
                why = "Energy for family",
                what = "Walk daily",
                steps = null,
                waterMl = 750,
                waterGoalMl = 2000
            )
            assertTrue(hydrationReply.contains("750 ml"))
            assertTrue(hydrationReply.contains("2000 ml"))

            val missingStepsReply = GativxGuruResponder.reply(
                prompt = "steps",
                language = language,
                why = "",
                what = "",
                steps = null,
                waterMl = 0,
                waterGoalMl = 2000
            )
            assertFalse(missingStepsReply.contains("10000"))
        }
    }
}
