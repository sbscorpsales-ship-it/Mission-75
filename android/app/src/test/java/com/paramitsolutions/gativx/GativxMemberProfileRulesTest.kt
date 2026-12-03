package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class GativxMemberProfileRulesTest {
    @Test
    fun mapsMemberGenderToSupabaseAllowedValues() {
        assertEquals("female", GativxMemberProfileRules.databaseGender("Female"))
        assertEquals("male", GativxMemberProfileRules.databaseGender("Male"))
        assertEquals("non_binary", GativxMemberProfileRules.databaseGender("Non-binary"))
        assertEquals("self_described", GativxMemberProfileRules.databaseGender("Self-described"))
        assertEquals("prefer_not_to_say", GativxMemberProfileRules.databaseGender("Prefer not to say"))
        assertEquals("Self-described", GativxMemberProfileRules.displayGender("self_described"))
    }

    @Test
    fun allowsUncollectedOptionalMeasurements() {
        assertNull(GativxMemberProfileRules.validationError(GativxMemberProfile()))
    }

    @Test
    fun acceptsDatabaseMeasurementBoundaries() {
        val profile = GativxMemberProfile(
            displayName = "Member",
            gender = "Female",
            heightCm = 80.0,
            currentWeightKg = 25.0,
            targetWeightKg = 25.0,
            startingWeightKg = 25.0
        )
        assertNull(GativxMemberProfileRules.validationError(profile))
        assertNull(
            GativxMemberProfileRules.validationError(
                profile.copy(heightCm = 250.0, currentWeightKg = 400.0, targetWeightKg = 300.0, startingWeightKg = 400.0)
            )
        )
    }

    @Test
    fun rejectsInvalidGenderAndOutOfRangeOrNonFiniteMeasurements() {
        assertEquals(
            "Choose Female, Male, Non-binary, Self-described or Prefer not to say.",
            GativxMemberProfileRules.validationError(GativxMemberProfile(gender = "unknown"))
        )
        assertEquals(
            "Height must be between 80 and 250 cm.",
            GativxMemberProfileRules.validationError(GativxMemberProfile(heightCm = 79.9))
        )
        assertEquals(
            "Current weight must be between 25 and 400 kg.",
            GativxMemberProfileRules.validationError(GativxMemberProfile(currentWeightKg = Double.NaN))
        )
        assertEquals(
            "Target weight must be between 25 and 300 kg.",
            GativxMemberProfileRules.validationError(GativxMemberProfile(targetWeightKg = 301.0))
        )
        assertEquals(
            "Starting weight must be between 25 and 400 kg.",
            GativxMemberProfileRules.validationError(GativxMemberProfile(startingWeightKg = Double.POSITIVE_INFINITY))
        )
    }

    @Test
    fun rejectsOverlongDisplayName() {
        assertEquals(
            "Profile name must be 100 characters or fewer.",
            GativxMemberProfileRules.validationError(GativxMemberProfile(displayName = "x".repeat(101)))
        )
    }

    @Test
    fun requiresValidEmailAndMobileForRegistration() {
        assertEquals(
            "Enter a valid email address to create your GATIVX account.",
            GativxRegistrationRules.validationError("not-an-email", "+919876543210")
        )
        assertEquals(
            "Enter a valid mobile number with country code (10–15 digits).",
            GativxRegistrationRules.validationError("member@example.com", "12345")
        )
        assertNull(GativxRegistrationRules.validationError(" member@example.com ", "+91 98765-43210"))
    }

    @Test
    fun normalizesMobileWithoutChangingItsCountryCode() {
        assertEquals("+919876543210", GativxRegistrationRules.normalizeMobile("+91 98765-43210"))
        assertEquals("9876543210", GativxRegistrationRules.normalizeMobile("98765 43210"))
        assertEquals(null, GativxRegistrationRules.normalizeMobile("+91+9876543210"))
        assertEquals(null, GativxRegistrationRules.normalizeMobile("98765abc"))
    }
}
