package com.paramitsolutions.gativx

import java.time.LocalDate

internal object GativxHydrationRules {
    const val MAX_DAILY_MILLILITRES = Int.MAX_VALUE // Aggregate is not capped by the per-entry 5,000 ml limit.

    fun parseDailyMillilitres(text: String): Int? = parseIntakeMillilitres(text)

    fun parseIntakeMillilitres(text: String): Int? {
        val trimmed = text.trim()
        if (trimmed.isEmpty() || trimmed.length > 4 || trimmed.any { !it.isDigit() }) return null
        return trimmed.toIntOrNull()?.takeIf { it in 1..5_000 }
    }

    fun eventStoragePrefix(ownerId: String, localDay: String): String? =
        storageKey(ownerId, localDay)?.plus(":event:")

    fun eventStorageKey(ownerId: String, localDay: String, operationId: String): String? {
        if (runCatching { java.util.UUID.fromString(operationId) }.isFailure) return null
        return eventStoragePrefix(ownerId, localDay)?.plus(operationId)
    }

    fun storageKey(ownerId: String, localDay: String): String? {
        if (ownerId.isBlank()) return null
        val parsedDay = runCatching { LocalDate.parse(localDay) }.getOrNull() ?: return null
        if (parsedDay.toString() != localDay) return null
        return "daily-water:$ownerId:$localDay"
    }

    fun mayAcknowledge(expectedRevision: String?, currentRevision: String?): Boolean =
        !expectedRevision.isNullOrBlank() && expectedRevision == currentRevision
}
