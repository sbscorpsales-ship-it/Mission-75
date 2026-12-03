package com.paramitsolutions.gativx

internal data class GativxMemberProfile(
    val displayName: String? = null,
    val gender: String? = null,
    val heightCm: Double? = null,
    val currentWeightKg: Double? = null,
    val targetWeightKg: Double? = null,
    val startingWeightKg: Double? = null
)

/** Validation and wire-value mapping shared by the Android profile UI and Supabase API. */
internal object GativxMemberProfileRules {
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

    fun validationError(profile: GativxMemberProfile): String? {
        val allowedGenderLabels = setOf(
            "female", "male", "non-binary", "non_binary",
            "self-described", "self_described", "prefer not to say", "prefer_not_to_say"
        )
        if (profile.gender != null && profile.gender.trim().lowercase() !in allowedGenderLabels) {
            return "Choose Female, Male, Non-binary, Self-described or Prefer not to say."
        }
        if ((profile.displayName?.length ?: 0) > 100) return "Profile name must be 100 characters or fewer."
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


/** Client-side contact validation for account creation. Server-side uniqueness remains mandatory. */
internal object GativxRegistrationRules {
    fun normalizeMobile(input: String): String? {
        val trimmed = input.trim()
        if (trimmed.isEmpty()) return null
        val digits = trimmed.filter(Char::isDigit)
        if (digits.length !in 10..15) return null
        if (trimmed.any { !(it.isDigit() || it == '+' || it.isWhitespace() || it == '-' || it == '(' || it == ')' ) }) return null
        if (trimmed.count { it == '+' } > 1 || ('+' in trimmed && !trimmed.startsWith('+'))) return null
        return (if (trimmed.startsWith('+')) "+" else "") + digits
    }

    fun validationError(email: String, mobile: String): String? {
        if (email.isBlank() || !android.util.Patterns.EMAIL_ADDRESS.matcher(email.trim()).matches()) {
            return "Enter a valid email address to create your GATIVX account."
        }
        if (normalizeMobile(mobile) == null) {
            return "Enter a valid mobile number with country code (10–15 digits)."
        }
        return null
    }
}
