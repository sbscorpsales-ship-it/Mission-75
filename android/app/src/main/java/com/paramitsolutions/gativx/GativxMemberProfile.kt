package com.paramitsolutions.gativx

import java.security.MessageDigest

import java.time.LocalDate
import java.time.Period
import java.time.format.DateTimeParseException

internal data class GativxMemberProfile(
    val displayName: String? = null,
    val gender: String? = null,
    val heightCm: Double? = null,
    val currentWeightKg: Double? = null,
    val targetWeightKg: Double? = null,
    val startingWeightKg: Double? = null,
    val dateOfBirth: String? = null,
    val profileVersion: Long = 0L,
    val primaryWellnessGoal: String? = null,
    val avatarUrl: String? = null
)

/** Validation and wire-value mapping shared by the Android profile UI and Supabase API. */
internal object GativxMemberProfileRules {
    const val CLOUD_WRITE_LOCK_MESSAGE = "Cloud profile editing is unavailable until a verified member profile is loaded"

    fun sanitizeAvatarUrl(value: String?): String? {
        val trimmed = value?.trim()?.takeIf { it.isNotEmpty() && it != "null" } ?: return null
        return trimmed.takeIf { it.startsWith("https://", ignoreCase = true) }
    }
    fun databaseGender(label: String): String = when (label.trim().lowercase()) {
        "female" -> "female"
        "male" -> "male"
        "non-binary", "non_binary" -> "non_binary"
        "self-described", "self_described" -> "self_described"
        else -> "prefer_not_to_say"
    }

    fun displayGender(value: String?): String = when (value?.lowercase()) {
        "female" -> "Female"
        "male" -> "Male"
        "non_binary" -> "Non-binary"
        "self_described" -> "Self-described"
        else -> "Prefer not to say"
    }

    fun ageFromDateOfBirth(value: String, today: LocalDate = LocalDate.now()): Int? = try {
        val birthDate = LocalDate.parse(value)
        if (birthDate.year < 1900 || birthDate.isAfter(today)) null
        else Period.between(birthDate, today).years.takeIf { it in 0..120 }
    } catch (_: DateTimeParseException) {
        null
    }

    fun validationError(profile: GativxMemberProfile): String? {
        if (!profile.dateOfBirth.isNullOrBlank() && ageFromDateOfBirth(profile.dateOfBirth) == null) {
            return "Enter a valid date of birth in YYYY-MM-DD format, not in the future."
        }
        val allowedGenderLabels = setOf(
            "female", "male", "non-binary", "non_binary",
            "self-described", "self_described", "prefer not to say", "prefer_not_to_say"
        )
        if (profile.gender != null && profile.gender.trim().lowercase() !in allowedGenderLabels) {
            return "Choose Female, Male, Non-binary, Self-described or Prefer not to say."
        }
        if ((profile.displayName?.length ?: 0) > 100) return "Profile name must be 100 characters or fewer."
        if ((profile.primaryWellnessGoal?.length ?: 0) > 160) return "Primary wellness goal must be 160 characters or fewer."
        if (profile.heightCm != null && (!profile.heightCm.isFinite() || profile.heightCm !in 80.0..250.0)) {
            return "Height must be between 80 and 250 cm."
        }
        if (profile.currentWeightKg != null && (!profile.currentWeightKg.isFinite() || profile.currentWeightKg !in 25.0..400.0)) {
            return "Current weight must be between 25 and 400 kg."
        }
        if (profile.targetWeightKg != null && (!profile.targetWeightKg.isFinite() || profile.targetWeightKg !in 25.0..300.0)) {
            return "Target weight must be between 25 and 300 kg."
        }
        if (profile.startingWeightKg != null && (!profile.startingWeightKg.isFinite() || profile.startingWeightKg !in 25.0..400.0)) {
            return "Starting weight must be between 25 and 400 kg."
        }
        return null
    }
}


/** Account-scoped private profile-photo preference key. */
internal fun memberProfilePhotoPreferenceKey(userId: String?): String =
    "photo_path_${userId?.takeIf { it.isNotBlank() } ?: "guest"}"

/** Stable, filesystem-safe private photo filename isolated to one member or the guest demo. */
internal fun memberProfilePhotoStorageFileName(userId: String?): String {
    val scope = memberProfilePhotoPreferenceKey(userId)
    val digest = MessageDigest.getInstance("SHA-256").digest(scope.toByteArray(Charsets.UTF_8))
    val suffix = digest.joinToString("") { "%02x".format(it.toInt() and 0xff) }
    return "gativx-member-profile-photo-$suffix"
}

/** Client-side contact validation for account creation. Server-side uniqueness remains mandatory. */
internal object GativxRegistrationRules {
    fun normalizeMobile(input: String): String? {
        val trimmed = input.trim()
        if (trimmed.isEmpty()) return null
        val digits = trimmed.filter(Char::isDigit)
        if (digits.length !in 10..15) return null
        if (trimmed.any { !(it.isDigit() || it == '+' || it.isWhitespace() || it == '-' || it == '(' || it == ')' ) }) return null
        if (trimmed.count { it == '+' } > 1 || ('+' in trimmed && !trimmed.startsWith('+'))) return null
        return when {
            trimmed.startsWith("+") -> "+$digits"
            digits.length == 10 -> "+91$digits"
            else -> "+$digits"
        }
    }

    fun validationError(email: String, mobile: String): String? {
        // Keep validation deterministic in local JVM unit tests; android.util.Patterns is
        // a framework stub in the Gradle local-test runtime and matcher() can return null.
        val normalizedEmail = email.trim()
        val emailPattern = Regex(
            "^[A-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?(?:\\.[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?)+$",
            RegexOption.IGNORE_CASE
        )
        if (normalizedEmail.isEmpty() || !emailPattern.matches(normalizedEmail)) {
            return "Enter a valid email address to create your GATIVX account."
        }
        if (normalizeMobile(mobile) == null) {
            return "Enter a valid mobile number with country code (10–15 digits)."
        }
        return null
    }
}


/** Shared high-contrast GATIVX Android palette; values are opaque ARGB. */
internal object GativxAndroidPalette {
    const val CARD_BACKGROUND_ARGB: Long = 0xFF102544L
    const val INPUT_BACKGROUND_ARGB: Long = 0xFF0A1A36L
    const val PRIMARY_TEXT_ARGB: Long = 0xFFF5F7FAL
    const val SECONDARY_TEXT_ARGB: Long = 0xFFE1E7ECL
    const val INPUT_BORDER_ARGB: Long = 0xFF6B83A8L
    const val BRAND_ORANGE_ARGB: Long = 0xFFF36B16L
    const val BRAND_LIME_ARGB: Long = BRAND_ORANGE_ARGB

    fun contrastRatio(foregroundArgb: Long, backgroundArgb: Long): Double {
        fun channel(value: Long, shift: Int): Double {
            val encoded = ((value shr shift) and 0xFF).toDouble() / 255.0
            return if (encoded <= 0.04045) encoded / 12.92
            else Math.pow((encoded + 0.055) / 1.055, 2.4)
        }
        fun luminance(value: Long): Double =
            0.2126 * channel(value, 16) +
                0.7152 * channel(value, 8) +
                0.0722 * channel(value, 0)

        val first = luminance(foregroundArgb)
        val second = luminance(backgroundArgb)
        val lighter = maxOf(first, second)
        val darker = minOf(first, second)
        return (lighter + 0.05) / (darker + 0.05)
    }
}
