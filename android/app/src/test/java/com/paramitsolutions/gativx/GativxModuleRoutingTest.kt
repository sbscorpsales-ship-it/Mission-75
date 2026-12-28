package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class GativxModuleRoutingTest {
    @Test
    fun allSixteenModulesResolveOneToOneWithoutFallback() {
        assertEquals(16, GativxModuleCatalog.ALL_MODULES.size)
        val resolvedIds = GativxModuleCatalog.ALL_MODULES.map { title ->
            val id = GativxModuleCatalog.resolve(title)
            assertNotNull("Module '$title' must resolve to a dedicated GativxModuleId", id)
            id!!
        }
        assertEquals(
            "Every one of the 16 modules must map to a distinct enum target with no duplicate fallback",
            16,
            resolvedIds.toSet().size
        )
        assertNull("Profile tab stays separate from the 16 modules", GativxModuleCatalog.resolve("Profile"))
        assertNull("Unknown module keys must never fall back to Home/Dashboard or Settings", GativxModuleCatalog.resolve("UnknownModule"))
    }

    @Test
    fun canonicalPrimaryTabAliasesMapToExpectedModules() {
        assertEquals(GativxModuleId.DASHBOARD, GativxModuleCatalog.resolve("Home"))
        assertEquals(GativxModuleId.MY_ACTIVITY, GativxModuleCatalog.resolve("Activity"))
        assertEquals(GativxModuleId.MY_GOALS_MISSIONS, GativxModuleCatalog.resolve("Mission"))
        assertEquals(GativxModuleId.COMMUNITY, GativxModuleCatalog.resolve("Community"))
        assertEquals(GativxModuleId.GURU_MODE, GativxModuleCatalog.resolve("Guru"))
        assertTrue(GativxBrand.ACRONYM == "GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE")
    }
}
