package com.paramitsolutions.gativx

import java.time.LocalDate

internal object GativxHydrationRules {
    const val MAX_DAILY_MILLILITRES = 20_000

    fun parseDailyMillilitres(text: String): Int? {
        val trimmed = text.trim()
        if (trimmed.isEmpty() || trimmed.length > 5 || trimmed.any { !it.isDigit() }) return null
        return trimmed.toIntOrNull()?.takeIf { it in 0..MAX_DAILY_MILLILITRES }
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
