package com.paramitsolutions.gativx

import android.location.Location
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import kotlinx.coroutines.delay
import org.json.JSONArray
import org.json.JSONObject
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.geometry.LatLngBounds
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapView
import org.maplibre.android.maps.Style
import org.maplibre.android.style.layers.CircleLayer
import org.maplibre.android.style.layers.LineLayer
import org.maplibre.android.style.layers.Property
import org.maplibre.android.style.layers.PropertyFactory
import org.maplibre.android.style.sources.GeoJsonSource
import org.maplibre.geojson.Feature
import org.maplibre.geojson.FeatureCollection
import org.maplibre.geojson.LineString
import org.maplibre.geojson.Point
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.asin
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

/** Swappable raster tile-provider configuration for MapLibre Native. */
internal data class OsmTileProviderConfig(
    val id: String,
    val label: String,
    val tileUrlTemplate: String,
    val attribution: String,
    val maxZoom: Int = 19
) {
    fun toMapLibreStyleJson(): String {
        val source = JSONObject()
            .put("type", "raster")
            .put("tiles", JSONArray().put(tileUrlTemplate))
            .put("tileSize", 256)
            .put("maxzoom", maxZoom)
            .put("attribution", attribution)
        val layer = JSONObject()
            .put("id", "gativx-osm-raster-layer")
            .put("type", "raster")
            .put("source", "gativx-osm-raster")
        return JSONObject()
            .put("version", 8)
            .put("name", "GATIVX $label")
            .put("sources", JSONObject().put("gativx-osm-raster", source))
            .put("layers", JSONArray().put(layer))
            .toString()
    }
}

internal object OsmTileProviders {
    val OPEN_STREET_MAP = OsmTileProviderConfig(
        id = "osm-standard",
        label = "OSM Street",
        tileUrlTemplate = "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
        attribution = "© OpenStreetMap contributors",
        maxZoom = 19
    )

    val OPEN_TOPO_MAP = OsmTileProviderConfig(
        id = "osm-topo",
        label = "OpenTopoMap",
        tileUrlTemplate = "https://tile.opentopomap.org/{z}/{x}/{y}.png",
        attribution = "© OpenStreetMap contributors · Style © OpenTopoMap (CC-BY-SA)",
        maxZoom = 17
    )

    val AVAILABLE: List<OsmTileProviderConfig> = listOf(OPEN_STREET_MAP, OPEN_TOPO_MAP)
}

/** Pure route segmentation, breakBefore gap handling, and timestamped replay calculations. */
internal object WalkOnOsmRouteRules {
    const val ROUTE_COLOR_HEX = "#F36B16"
    private const val EARTH_RADIUS_METERS = 6_371_000.0

    /** Splits points whenever `breakBefore` is true so GPS gaps are never bridged. */
    fun splitSegments(points: List<WalkOnPoint>): List<List<WalkOnPoint>> {
        if (points.isEmpty()) return emptyList()
        val segments = mutableListOf<MutableList<WalkOnPoint>>()
        for (point in points) {
            if (point.breakBefore || segments.isEmpty()) {
                segments.add(mutableListOf(point))
            } else {
                segments.last().add(point)
            }
        }
        return segments
    }

    /** Haversine distance up to `inclusiveEndIndex`, respecting `breakBefore` gaps. */
    fun distanceMetersUpTo(points: List<WalkOnPoint>, inclusiveEndIndex: Int): Double {
        if (points.size < 2 || inclusiveEndIndex <= 0) return 0.0
        val cappedEnd = inclusiveEndIndex.coerceAtMost(points.lastIndex)
        var total = 0.0
        for (index in 1..cappedEnd) {
            val prev = points[index - 1]
            val curr = points[index]
            if (curr.breakBefore) continue
            total += haversineMeters(prev.latitude, prev.longitude, curr.latitude, curr.longitude)
        }
        return total
    }

    fun haversineMeters(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double {
        val dLat = Math.toRadians(lat2 - lat1)
        val dLon = Math.toRadians(lon2 - lon1)
        val rLat1 = Math.toRadians(lat1)
        val rLat2 = Math.toRadians(lat2)
        val a = sin(dLat / 2) * sin(dLat / 2) + cos(rLat1) * cos(rLat2) * sin(dLon / 2) * sin(dLon / 2)
        val c = 2 * asin(sqrt(a.coerceIn(0.0, 1.0)))
        return EARTH_RADIUS_METERS * c
    }

    fun formatDuration(seconds: Long): String {
        val clamped = seconds.coerceAtLeast(0L)
        val hrs = clamped / 3600
        val mins = (clamped % 3600) / 60
        val secs = clamped % 60
        return if (hrs > 0) "%d:%02d:%02d".format(Locale.US, hrs, mins, secs)
        else "%02d:%02d".format(Locale.US, mins, secs)
    }

    fun formatTimestamp(timestampMillis: Long): String {
        if (timestampMillis <= 0L) return "—"
        return runCatching {
            DateTimeFormatter.ofPattern("HH:mm:ss", Locale.US)
                .withZone(ZoneId.systemDefault())
                .format(Instant.ofEpochMilli(timestampMillis))
        }.getOrDefault("—")
    }
}

private const val ROUTE_SOURCE_ID = "gativx-walkon-route-source"
private const val ROUTE_LAYER_ID = "gativx-walkon-route-layer"
private const val MARKER_SOURCE_ID = "gativx-walkon-marker-source"
private const val MARKER_LAYER_ID = "gativx-walkon-marker-layer"

@Composable
internal fun WalkOnOsmStreetMapSection(
    points: List<WalkOnPoint>,
    activeWalk: WalkOnSession?,
    latestWalk: WalkOnSession?,
    tileProviders: List<OsmTileProviderConfig> = OsmTileProviders.AVAILABLE
) {
    var selectedProviderId by remember { mutableStateOf(tileProviders.first().id) }
    val provider = tileProviders.firstOrNull { it.id == selectedProviderId } ?: tileProviders.first()

    // Replay state for completed or active GPS walks with 2+ points
    var isReplaying by remember(points.size) { mutableStateOf(false) }
    var replaySpeed by remember { mutableIntStateOf(4) }
    var replayIndex by remember(points.size) { mutableIntStateOf(points.lastIndex.coerceAtLeast(0)) }

    LaunchedEffect(isReplaying, points, replaySpeed) {
        if (!isReplaying || points.size < 2) return@LaunchedEffect
        if (replayIndex >= points.lastIndex) replayIndex = 0
        while (isReplaying && replayIndex < points.lastIndex) {
            val currentTs = points[replayIndex].timestampMillis
            val nextTs = points[replayIndex + 1].timestampMillis
            val realDeltaMs = (nextTs - currentTs).coerceIn(250L, 4_000L)
            delay((realDeltaMs / replaySpeed.coerceAtLeast(1)).coerceIn(80L, 900L))
            replayIndex += 1
        }
        isReplaying = false
    }

    val visiblePoints = remember(points, replayIndex, isReplaying) {
        if (points.isEmpty()) emptyList()
        else points.subList(0, (replayIndex + 1).coerceIn(1, points.size))
    }

    if (points.isNotEmpty()) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    "OPENSTREETMAP STREET ROUTE · #F36B16",
                    color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
                    fontWeight = FontWeight.Bold,
                    fontSize = 11.sp
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    tileProviders.forEach { option ->
                        val selected = option.id == provider.id
                        Text(
                            option.label,
                            color = if (selected) Color(0xFF0B1115) else Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                            fontSize = 9.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .background(if (selected) Color(GativxAndroidPalette.BRAND_ORANGE_ARGB) else Color(0xFF1B2B34))
                                .clickable { selectedProviderId = option.id }
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        )
                    }
                }
            }

            WalkOnMapLibreCanvas(
                fullPoints = points,
                visiblePoints = visiblePoints,
                provider = provider,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(220.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .border(1.dp, Color(0xFF2B4154), RoundedCornerShape(14.dp))
            )

            Text(
                "${provider.attribution} · Swappable tile provider (${provider.id})",
                color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                fontSize = 9.sp
            )

            if (points.size >= 2) {
                val activePoint = points[replayIndex.coerceIn(0, points.lastIndex)]
                val replayMeters = WalkOnOsmRouteRules.distanceMetersUpTo(points, replayIndex)
                val gapCount = points.count { it.breakBefore }
                Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF0D1B2A)), shape = RoundedCornerShape(12.dp)) {
                    Column(Modifier.fillMaxWidth().padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            Text("TIMESTAMPED ROUTE REPLAY", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontWeight = FontWeight.Bold, fontSize = 10.sp)
                            Text(
                                "${WalkOnOsmRouteRules.formatTimestamp(activePoint.timestampMillis)} · %.2f km".format(Locale.US, replayMeters / 1000.0),
                                color = Color.White,
                                fontSize = 11.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                        }
                        Slider(
                            value = replayIndex.toFloat(),
                            onValueChange = { value ->
                                isReplaying = false
                                replayIndex = value.toInt().coerceIn(0, points.lastIndex)
                            },
                            valueRange = 0f..points.lastIndex.toFloat().coerceAtLeast(1f),
                            colors = SliderDefaults.colors(
                                thumbColor = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
                                activeTrackColor = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB)
                            )
                        )
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Button(
                                onClick = {
                                    if (!isReplaying && replayIndex >= points.lastIndex) replayIndex = 0
                                    isReplaying = !isReplaying
                                },
                                colors = ButtonDefaults.buttonColors(
                                    containerColor = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
                                    contentColor = Color(0xFF0B1115)
                                ),
                                modifier = Modifier.weight(1f)
                            ) { Text(if (isReplaying) "Pause replay" else "Replay route", fontSize = 11.sp, fontWeight = FontWeight.Bold) }
                            OutlinedButton(
                                onClick = {
                                    isReplaying = false
                                    replayIndex = points.lastIndex
                                }
                            ) { Text("Full route", color = Color.White, fontSize = 11.sp) }
                            OutlinedButton(
                                onClick = { replaySpeed = when (replaySpeed) { 1 -> 4; 4 -> 10; else -> 1 } }
                            ) { Text("${replaySpeed}x", color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB), fontSize = 11.sp, fontWeight = FontWeight.Bold) }
                        }
                        if (gapCount > 0) {
                            Text(
                                "GPS gap handling active: $gapCount segment break(s) preserved without straight-line bridging.",
                                color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                                fontSize = 10.sp
                            )
                        }
                    }
                }
            }
        }
    }

    // Finish & Save summary card (GPS route OR Step-only non-GPS activity summary)
    if (activeWalk == null && latestWalk != null) {
        val isStepOnly = latestWalk.points.isEmpty()
        Card(
            colors = CardDefaults.cardColors(containerColor = Color(0xFF132238)),
            shape = RoundedCornerShape(12.dp)
        ) {
            Column(Modifier.fillMaxWidth().padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    if (isStepOnly) "FINISH & SAVE SUMMARY · STEP-ONLY ACTIVITY"
                    else "FINISH & SAVE SUMMARY · GPS ROUTE",
                    color = Color(GativxAndroidPalette.BRAND_ORANGE_ARGB),
                    fontWeight = FontWeight.Black,
                    fontSize = 11.sp
                )
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Column(Modifier.weight(1f)) {
                        Text("DURATION", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 9.sp, fontWeight = FontWeight.Bold)
                        Text(WalkOnOsmRouteRules.formatDuration(latestWalk.durationSeconds), color = Color.White, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                    }
                    Column(Modifier.weight(1f)) {
                        Text("STEPS", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 9.sp, fontWeight = FontWeight.Bold)
                        Text("${latestWalk.sessionSteps}", color = Color.White, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                    }
                    Column(Modifier.weight(1f)) {
                        Text(if (isStepOnly) "GPS MODE" else "DISTANCE", color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB), fontSize = 9.sp, fontWeight = FontWeight.Bold)
                        Text(
                            if (isStepOnly) "Step-only" else "%.2f km".format(Locale.US, latestWalk.distanceMeters / 1000.0),
                            color = Color.White,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
                if (isStepOnly) {
                    Text(
                        "Indoor / non-GPS session: distance is not estimated from step count. Hardware steps and duration are preserved.",
                        color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                        fontSize = 10.sp
                    )
                } else {
                    Text(
                        "Recorded ${latestWalk.points.size} GPS fixes (${latestWalk.points.count { it.breakBefore }} break(s)).",
                        color = Color(GativxAndroidPalette.SECONDARY_TEXT_ARGB),
                        fontSize = 10.sp
                    )
                }
                Text(
                    if (latestWalk.synced) "CLOUD BACKUP · COMPLETE" else "SAVED ON DEVICE · BACKUP PENDING",
                    color = if (latestWalk.synced) Color(GativxAndroidPalette.BRAND_LIME_ARGB) else Color(0xFFFFC66D),
                    fontSize = 10.sp,
                    fontWeight = FontWeight.Bold
                )
            }
        }
    }
}

@Composable
private fun WalkOnMapLibreCanvas(
    fullPoints: List<WalkOnPoint>,
    visiblePoints: List<WalkOnPoint>,
    provider: OsmTileProviderConfig,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val mapView = remember(context) {
        MapLibre.getInstance(context.applicationContext)
        MapView(context).apply { onCreate(null) }
    }
    var mapLibreRef by remember { mutableStateOf<MapLibreMap?>(null) }

    DisposableEffect(lifecycleOwner, mapView) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_START -> mapView.onStart()
                Lifecycle.Event.ON_RESUME -> mapView.onResume()
                Lifecycle.Event.ON_PAUSE -> mapView.onPause()
                Lifecycle.Event.ON_STOP -> mapView.onStop()
                Lifecycle.Event.ON_DESTROY -> mapView.onDestroy()
                else -> Unit
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose {
            lifecycleOwner.lifecycle.removeObserver(observer)
            mapView.onPause()
            mapView.onStop()
            mapView.onDestroy()
        }
    }

    LaunchedEffect(mapView, provider.id, fullPoints, visiblePoints) {
        mapView.getMapAsync { map ->
            mapLibreRef = map
            val currentStyle = map.style
            if (currentStyle == null || currentStyle.uri != provider.id) {
                map.setStyle(Style.Builder().fromJson(provider.toMapLibreStyleJson())) { style ->
                    applyRouteGeoJson(style, visiblePoints)
                    fitCameraToRoute(map, fullPoints)
                }
            } else {
                applyRouteGeoJson(currentStyle, visiblePoints)
            }
        }
    }

    Box(modifier = modifier.background(Color(0xFF0D171D))) {
        AndroidView(
            factory = { mapView },
            update = { view ->
                mapLibreRef?.style?.let { style ->
                    applyRouteGeoJson(style, visiblePoints)
                }
            },
            modifier = Modifier.fillMaxSize()
        )
    }
}

private fun applyRouteGeoJson(style: Style, points: List<WalkOnPoint>) {
    val segments = WalkOnOsmRouteRules.splitSegments(points)
    val lineFeatures = segments.filter { it.size >= 2 }.map { segment ->
        val coords = segment.map { Point.fromLngLat(it.longitude, it.latitude) }
        Feature.fromGeometry(LineString.fromLngLats(coords))
    }
    val markerFeatures = buildList {
        points.firstOrNull()?.let { add(Feature.fromGeometry(Point.fromLngLat(it.longitude, it.latitude))) }
        if (points.size > 1) {
            points.last().let { add(Feature.fromGeometry(Point.fromLngLat(it.longitude, it.latitude))) }
        }
    }

    val routeCollection = FeatureCollection.fromFeatures(lineFeatures)
    val markerCollection = FeatureCollection.fromFeatures(markerFeatures)

    val existingRouteSource = style.getSourceAs<GeoJsonSource>(ROUTE_SOURCE_ID)
    if (existingRouteSource == null) {
        style.addSource(GeoJsonSource(ROUTE_SOURCE_ID, routeCollection))
        style.addLayer(
            LineLayer(ROUTE_LAYER_ID, ROUTE_SOURCE_ID).withProperties(
                PropertyFactory.lineColor(WalkOnOsmRouteRules.ROUTE_COLOR_HEX),
                PropertyFactory.lineWidth(5f),
                PropertyFactory.lineCap(Property.LINE_CAP_ROUND),
                PropertyFactory.lineJoin(Property.LINE_JOIN_ROUND)
            )
        )
    } else {
        existingRouteSource.setGeoJson(routeCollection)
    }

    val existingMarkerSource = style.getSourceAs<GeoJsonSource>(MARKER_SOURCE_ID)
    if (existingMarkerSource == null) {
        style.addSource(GeoJsonSource(MARKER_SOURCE_ID, markerCollection))
        style.addLayer(
            CircleLayer(MARKER_LAYER_ID, MARKER_SOURCE_ID).withProperties(
                PropertyFactory.circleColor(WalkOnOsmRouteRules.ROUTE_COLOR_HEX),
                PropertyFactory.circleRadius(6f),
                PropertyFactory.circleStrokeColor("#FFFFFF"),
                PropertyFactory.circleStrokeWidth(2f)
            )
        )
    } else {
        existingMarkerSource.setGeoJson(markerCollection)
    }
}

private fun fitCameraToRoute(map: MapLibreMap, points: List<WalkOnPoint>) {
    if (points.isEmpty()) return
    val minLat = points.minOf { it.latitude }
    val maxLat = points.maxOf { it.latitude }
    val minLon = points.minOf { it.longitude }
    val maxLon = points.maxOf { it.longitude }
    if (points.size == 1 || ((maxLat - minLat) < 0.0001 && (maxLon - minLon) < 0.0001)) {
        val target = LatLng(points.first().latitude, points.first().longitude)
        map.moveCamera(CameraUpdateFactory.newLatLngZoom(target, 16.0))
    } else {
        val bounds = LatLngBounds.Builder()
            .includes(points.map { LatLng(it.latitude, it.longitude) })
            .build()
        map.moveCamera(CameraUpdateFactory.newLatLngBounds(bounds, 72))
    }
}
