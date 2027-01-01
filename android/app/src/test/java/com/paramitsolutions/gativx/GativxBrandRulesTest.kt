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
        val androidStrings = java.io.File("src/main/res/values/strings.xml").readText()
        assertTrue(androidStrings.contains("""<string name="gativx_acronym">GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE</string>"""))
        assertFalse(GativxBrand.ACRONYM.endsWith("| EXCEL"))
        assertTrue(GativxBrand.ACRONYM.endsWith("EXCELLENCE"))
        assertEquals("Gati = movement, speed, progress · Param IT Solutions, Belgaum", GativxBrand.ATTRIBUTION)
        assertEquals(0xFFF36B16.toInt(), GativxBrand.ORANGE_HEX.toInt())
        assertEquals(0xFF0A1A3A.toInt(), GativxBrand.DARK_BLUE_HEX.toInt())
        assertEquals(0xFFFFFFFF.toInt(), GativxBrand.PURE_WHITE_HEX.toInt())
        assertEquals(0xFFC5A16B.toInt(), GativxBrand.CHAMPAGNE_GOLD_HEX.toInt())
        assertEquals(listOf(GativxGuruLanguage.ENGLISH, GativxGuruLanguage.HINDI, GativxGuruLanguage.MARATHI, GativxGuruLanguage.KANNADA), GativxGuruLanguage.supported)
    }

    @Test
    fun allFourGuruLanguagesAreRecognized() {
        assertEquals(GativxGuruLanguage.MARATHI, GativxGuruLanguage.fromTag("mr-IN"))
        assertEquals(GativxGuruLanguage.KANNADA, GativxGuruLanguage.fromTag("kn-IN"))
        assertEquals(GativxGuruLanguage.HINDI, GativxGuruLanguage.fromTag("hi-IN"))
        assertEquals(GativxGuruLanguage.ENGLISH, GativxGuruLanguage.fromTag("en-IN"))
    }

    @Test
    fun guruGreetingIsNotRoutedToMetrics() {
        val reply = GativxGuruResponder.reply("Hi Guru", GativxGuruLanguage.ENGLISH, "Health", "Walk daily", null, 0, 2000)
        assertTrue(reply.startsWith("Hello!"))
        assertFalse(reply.contains("steps"))
        assertFalse(reply.contains("2000 ml"))
    }

    @Test
    fun guruRespondsInAllFourLanguagesWithoutFabricatingMissingSteps() {
        for (language in GativxGuruLanguage.supported) {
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
