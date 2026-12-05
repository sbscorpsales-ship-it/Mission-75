package com.paramitsolutions.gativx

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal data class WalkOnPoint(
    val latitude: Double,
    val longitude: Double,
    val timestampMillis: Long,
    val accuracyMeters: Double,
    val breakBefore: Boolean
)

internal data class WalkOnSession(
    val id: String,
    val activity: String,
    val startedAt: String,
    val finishedAt: String?,
    val durationSeconds: Long,
    val distanceMeters: Double,
    val points: List<WalkOnPoint>,
    val sessionSteps: Long = 0,
    val stepCounterLastValue: Float? = null,
    val synced: Boolean = false,
    val ownerUserId: String? = null
)

/** Encrypted local storage for sensitive GPS route drafts and completed walks. */
internal object WalkOnStore {
    private const val PREFS = "gativx_walkon_secure"
    private const val ACTIVE_KEY = "active_route"
    private const val COMPLETED_KEY = "completed_routes"
    private const val STATUS_KEY = "status"
    private const val KEY_ALIAS = "gativx_walkon_route_key_v1"
    private const val KEYSTORE = "AndroidKeyStore"

    fun active(context: Context): WalkOnSession? =
        readSession(context, ACTIVE_KEY)

    fun completed(context: Context): List<WalkOnSession> =
        readSessions(context, COMPLETED_KEY) ?: emptyList()

    fun pending(context: Context): List<WalkOnSession> =
        completed(context).filter { !it.synced }

    fun pendingFor(context: Context, userId: String): List<WalkOnSession> =
        completed(context).filter { !it.synced && it.ownerUserId == userId }

    /// A completed walk is valid when at least one real activity measurement exists.
    /// GPS can be unavailable while the hardware step counter still records the walk.
    fun canFinish(pointsCount: Int, sessionSteps: Long): Boolean =
        pointsCount > 0 || sessionSteps > 0

    fun canPersistCompletedRoute(pointsCount: Int): Boolean = pointsCount > 0

    fun unassigned(context: Context): List<WalkOnSession> =
        completed(context).filter { !it.synced && it.ownerUserId == null }

    fun completedFor(context: Context, userId: String): List<WalkOnSession> =
        completed(context).filter { it.ownerUserId == userId }

    fun assignUnowned(context: Context, userId: String): Boolean {
        val existing = readSessions(context, COMPLETED_KEY) ?: run {
            setStatus(context, "Saved route history could not be read. The encrypted original is preserved; no routes were replaced.")
            return false
        }
        val history = existing.map {
            if (it.ownerUserId == null && !it.synced) it.copy(ownerUserId = userId) else it
        }
        if (!writeEncrypted(context, COMPLETED_KEY, encodeSessions(history))) {
            setStatus(context, "Offline routes could not be assigned and verified. They remain device-only; no cloud upload was started.")
            return false
        }
        val verified = readSessions(context, COMPLETED_KEY)
        if (verified != history) {
            setStatus(context, "Offline route ownership could not be verified after saving. Routes remain local and were not uploaded.")
            return false
        }
        setStatus(context, "Offline routes were assigned to this account and verified on this device.")
        return true
    }

    fun status(context: Context): String =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(STATUS_KEY, "WalkOn is ready. Start a walk when you are outdoors.") ?: "WalkOn is ready."

    fun setStatus(context: Context, value: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(STATUS_KEY, value.take(240))
            .apply()
    }

    fun saveActive(context: Context, session: WalkOnSession): Boolean =
        writeEncrypted(context, ACTIVE_KEY, encodeSession(session))

    fun clearActive(context: Context) {
        // Commit synchronously so a completed route is not orphaned by an
        // asynchronous draft deletion racing application termination.
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .remove(ACTIVE_KEY)
            .commit()
    }

    fun finishActive(
        context: Context,
        finishedAt: String,
        durationSeconds: Long,
        distanceMeters: Double,
        points: List<WalkOnPoint>
    ): WalkOnSession? {
        val current = active(context) ?: return null
        val finished = current.copy(
            finishedAt = finishedAt,
            durationSeconds = durationSeconds.coerceIn(0, 86_400),
            distanceMeters = distanceMeters.coerceAtLeast(0.0),
            points = points.toList(),
            synced = false
        )
        // A GPS route must retain its active encrypted draft when no GPS fix was accepted.
        // Step counts remain in that draft; do not relabel a route-less session as a saved route.
        if (finished.points.isEmpty()) {
            setStatus(context, "No GPS route points were recorded. Your active walk draft and measured steps are retained; retry or recover the walk before saving.")
            return null
        }
        if (!canFinish(finished.points.size, finished.sessionSteps)) {
            setStatus(context, "No verified GPS points or measured steps were recorded. Your active walk draft is retained; check permissions and retry.")
            return null
        }
        val history = readSessions(context, COMPLETED_KEY)?.filterNot { it.id == finished.id }
            ?.toMutableList() ?: run {
                setStatus(context, "Saved route history could not be read. Your active route draft is preserved; no history was replaced.")
                return null
            }
        if (history.size >= 100) {
            setStatus(context, "Your 100 saved-route slots are full. Existing history was preserved and this active walk remains available; sync or export older routes before saving another.")
            return null
        }
        history.add(0, finished)
        // Never silently truncate older member routes to make room for a new one.
        val encodedHistory = encodeSessions(history)
        if (!writeEncrypted(context, COMPLETED_KEY, encodedHistory)) {
            setStatus(context, "WalkOn could not verify the completed route history write. Your active GPS draft is preserved; do not clear app data.")
            return null
        }
        setStatus(context, "WalkOn route saved and verified on this device. Cloud backup is pending.")
        clearActive(context)
        return finished
    }

    fun markSynced(context: Context, id: String): Boolean {
        val history = readSessions(context, COMPLETED_KEY) ?: run {
            setStatus(context, "Saved route history could not be read. The encrypted original is preserved; sync status was not changed.")
            return false
        }
        if (history.none { it.id == id }) {
            setStatus(context, "The uploaded WalkOn route is missing from local history. Its sync state was not changed.")
            return false
        }
        val updated = history.map { if (it.id == id) it.copy(synced = true) else it }
        if (!writeEncrypted(context, COMPLETED_KEY, encodeSessions(updated))) {
            setStatus(context, "Cloud upload succeeded, but local backup status could not be saved. Retry safely; the route remains available.")
            return false
        }
        val verified = readSessions(context, COMPLETED_KEY)?.any { it.id == id && it.synced } == true
        if (!verified) {
            setStatus(context, "Cloud upload succeeded, but local sync status verification failed. The route remains available for a safe retry.")
            return false
        }
        return true
    }

    private fun readSession(context: Context, key: String): WalkOnSession? {
        val raw = readEncrypted(context, key) ?: return null
        return try { decodeSession(JSONObject(raw)) } catch (_: Exception) {
            setStatus(context, "A saved WalkOn route could not be decoded. Its encrypted original was preserved for recovery.")
            null
        }
    }

    private fun readSessions(context: Context, key: String): List<WalkOnSession>? {
        val preferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!preferences.contains(key)) return emptyList()
        val raw = readEncrypted(context, key) ?: return null
        return try {
            val array = JSONArray(raw)
            (0 until array.length()).map { index -> decodeSession(array.getJSONObject(index)) }
        } catch (_: Exception) {
            setStatus(context, "Saved WalkOn history could not be decoded. The encrypted original was preserved; no partial history was loaded.")
            null
        }
    }

    private fun writeEncrypted(context: Context, key: String, plain: String): Boolean {
        return try {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, getOrCreateKey())
            val encrypted = cipher.doFinal(plain.toByteArray(Charsets.UTF_8))
            val packed = Base64.encodeToString(cipher.iv, Base64.NO_WRAP) + ":" +
                Base64.encodeToString(encrypted, Base64.NO_WRAP)
            val committed = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString(key, packed)
                .commit()
            committed && readEncrypted(context, key) == plain
        } catch (error: Exception) {
            setStatus(context, "Encrypted WalkOn data could not be saved and verified: " + (error.message ?: "storage error") + ". The active route draft has been retained.")
            false
        }
    }

    private fun readEncrypted(context: Context, key: String): String? {
        val packed = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(key, null) ?: return null
        return try {
            val pieces = packed.split(":", limit = 2)
            require(pieces.size == 2)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(
                Cipher.DECRYPT_MODE,
                getExistingKey(),
                GCMParameterSpec(128, Base64.decode(pieces[0], Base64.NO_WRAP))
            )
            String(cipher.doFinal(Base64.decode(pieces[1], Base64.NO_WRAP)), Charsets.UTF_8)
        } catch (_: Exception) {
            setStatus(context, "Encrypted WalkOn data could not be opened. The original encrypted data was preserved; do not clear app data.")
            null
        }
    }

    private fun getExistingKey(): SecretKey {
        val keyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        return keyStore.getKey(KEY_ALIAS, null) as? SecretKey
            ?: throw IllegalStateException("The original WalkOn encryption key is unavailable.")
    }

    private fun getOrCreateKey(): SecretKey {
        val keyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (keyStore.getKey(KEY_ALIAS, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(KEY_ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build()
        )
        return generator.generateKey()
    }

    private fun encodePoint(point: WalkOnPoint) = JSONObject()
        .put("latitude", point.latitude)
        .put("longitude", point.longitude)
        .put("timestampMillis", point.timestampMillis)
        .put("accuracyMeters", point.accuracyMeters)
        .put("breakBefore", point.breakBefore)

    private fun decodePoint(json: JSONObject) = WalkOnPoint(
        latitude = json.getDouble("latitude"),
        longitude = json.getDouble("longitude"),
        timestampMillis = json.getLong("timestampMillis"),
        accuracyMeters = json.optDouble("accuracyMeters", 999.0),
        breakBefore = json.optBoolean("breakBefore", false)
    )

    private fun encodeSession(session: WalkOnSession): String = JSONObject()
        .put("id", session.id)
        .put("activity", session.activity)
        .put("startedAt", session.startedAt)
        .put("finishedAt", session.finishedAt ?: JSONObject.NULL)
        .put("durationSeconds", session.durationSeconds)
        .put("distanceMeters", session.distanceMeters)
        .put("sessionSteps", session.sessionSteps)
        .put("stepCounterLastValue", session.stepCounterLastValue?.toDouble() ?: JSONObject.NULL)
        .put("synced", session.synced)
        .put("ownerUserId", session.ownerUserId ?: JSONObject.NULL)
        .put("points", JSONArray().also { array -> session.points.forEach { array.put(encodePoint(it)) } })
        .toString()

    private fun decodeSession(json: JSONObject): WalkOnSession {
        val pointsJson = json.optJSONArray("points") ?: JSONArray()
        val points = (0 until pointsJson.length()).mapNotNull { index ->
            try { decodePoint(pointsJson.getJSONObject(index)) } catch (_: Exception) { null }
        }
        return WalkOnSession(
            id = json.getString("id"),
            activity = json.optString("activity", "Walking"),
            startedAt = json.getString("startedAt"),
            finishedAt = json.optString("finishedAt").takeIf { it.isNotBlank() && it != "null" },
            durationSeconds = json.optLong("durationSeconds", 0),
            distanceMeters = json.optDouble("distanceMeters", 0.0),
            points = points,
            sessionSteps = json.optLong("sessionSteps", 0).coerceAtLeast(0),
            stepCounterLastValue = if (json.isNull("stepCounterLastValue")) null else json.optDouble("stepCounterLastValue").toFloat(),
            synced = json.optBoolean("synced", false),
            ownerUserId = json.optString("ownerUserId").takeIf { it.isNotBlank() && it != "null" }
        )
    }

    private fun encodeSessions(sessions: List<WalkOnSession>): String =
        JSONArray().also { array -> sessions.forEach { array.put(JSONObject(encodeSession(it))) } }.toString()
}
