package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class WalkOnOsmRulesTest {
    @Test
    fun splitSegmentsRespectsBreakBeforeWithoutBridgingGaps() {
        val p1 = WalkOnPoint(15.8497, 74.4977, 1_000L, 6.0, breakBefore = false)
        val p2 = WalkOnPoint(15.8502, 74.4981, 2_000L, 6.0, breakBefore = false)
        val p3 = WalkOnPoint(15.8520, 74.5005, 35_000L, 8.0, breakBefore = true)
        val p4 = WalkOnPoint(15.8525, 74.5010, 36_000L, 8.0, breakBefore = false)

        val segments = WalkOnOsmRouteRules.splitSegments(listOf(p1, p2, p3, p4))
        assertEquals(2, segments.size)
        assertEquals(listOf(p1, p2), segments[0])
        assertEquals(listOf(p3, p4), segments[1])

        val fullDistance = WalkOnOsmRouteRules.distanceMetersUpTo(listOf(p1, p2, p3, p4), 3)
        val seg1Distance = WalkOnOsmRouteRules.haversineMeters(p1.latitude, p1.longitude, p2.latitude, p2.longitude)
        val seg2Distance = WalkOnOsmRouteRules.haversineMeters(p3.latitude, p3.longitude, p4.latitude, p4.longitude)
        assertEquals(seg1Distance + seg2Distance, fullDistance, 0.01)
    }

    @Test
    fun swappableOsmTileProviderProducesValidStyleJsonAndAttribution() {
        val osmJson = OsmTileProviders.OPEN_STREET_MAP.toMapLibreStyleJson()
        val topoJson = OsmTileProviders.OPEN_TOPO_MAP.toMapLibreStyleJson()
        assertTrue(osmJson.contains("https://tile.openstreetmap.org/{z}/{x}/{y}.png"))
        assertTrue(osmJson.contains("OpenStreetMap contributors"))
        assertTrue(topoJson.contains("https://tile.opentopomap.org/{z}/{x}/{y}.png"))
    }
}
