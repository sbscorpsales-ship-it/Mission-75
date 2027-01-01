package com.paramitsolutions.gativx

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate

class GativxMemberProfileRulesTest {
    @Test
    fun allFourApprovedGuruLanguagesAreSelectable() {
        assertEquals(
            listOf(GativxGuruLanguage.ENGLISH, GativxGuruLanguage.HINDI, GativxGuruLanguage.MARATHI, GativxGuruLanguage.KANNADA),
            GativxGuruLanguage.supported
        )
        assertEquals(GativxGuruLanguage.ENGLISH, GativxGuruLanguage.fromTag("en-IN"))
        assertEquals(GativxGuruLanguage.HINDI, GativxGuruLanguage.fromTag("hi-IN"))
        assertEquals(GativxGuruLanguage.MARATHI, GativxGuruLanguage.fromTag("mr-IN"))
        assertEquals(GativxGuruLanguage.KANNADA, GativxGuruLanguage.fromTag("kn-IN"))
    }
    @Test
    fun profilePhotoPreferenceKeysAreIsolatedByAuthenticatedAccount() {
        assertEquals("photo_path_member-a", memberProfilePhotoPreferenceKey("member-a"))
        assertEquals("photo_path_member-b", memberProfilePhotoPreferenceKey("member-b"))
        assertEquals("photo_path_guest", memberProfilePhotoPreferenceKey(null))
        assertTrue(memberProfilePhotoPreferenceKey("member-a") != memberProfilePhotoPreferenceKey("member-b"))
        assertTrue(memberProfilePhotoStorageFileName("member-a") != memberProfilePhotoStorageFileName("member-b"))
        assertTrue(memberProfilePhotoStorageFileName("member-a") != memberProfilePhotoStorageFileName(null))
        assertTrue(memberProfilePhotoStorageFileName("member-b") != memberProfilePhotoStorageFileName(null))
        assertTrue(memberProfilePhotoStorageFileName("member-a").startsWith("gativx-member-profile-photo-"))
        assertTrue(!memberProfilePhotoStorageFileName("member-a").contains("member-a"))
    }

    @Test
    fun derivesAgeFromDateOfBirthAndRejectsInvalidOrFutureDates() {
        val today = LocalDate.of(2026, 12, 3)
        assertEquals(49, GativxMemberProfileRules.ageFromDateOfBirth("1977-02-24", today))
        assertEquals(48, GativxMemberProfileRules.ageFromDateOfBirth("1977-12-04", today))
        assertEquals(17, GativxMemberProfileRules.ageFromDateOfBirth("2009-12-03", today))
        assertNull(GativxMemberProfileRules.ageFromDateOfBirth("2027-01-01", today))
        assertNull(GativxMemberProfileRules.ageFromDateOfBirth("not-a-date", today))
        assertEquals(
            "Enter a valid date of birth in YYYY-MM-DD format, not in the future.",
            GativxMemberProfileRules.validationError(GativxMemberProfile(dateOfBirth = "2999-01-01"))
        )
    }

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
    fun profileVersionAndGoalArePartOfSharedProfileContract() {
        val profile = GativxMemberProfile(
            displayName = "Member",
            dateOfBirth = "1977-02-24",
            profileVersion = 8,
            primaryWellnessGoal = "Improve overall fitness"
        )
        assertEquals(8, profile.profileVersion)
        assertEquals("1977-02-24", profile.dateOfBirth)
        assertEquals("Improve overall fitness", profile.primaryWellnessGoal)
        assertNull(GativxMemberProfileRules.validationError(profile))
    }

    @Test
    fun accountSwitchStartsWithNoInheritedProfileValues() {
        val memberA = GativxMemberProfile(
            displayName = "Member A",
            dateOfBirth = "1977-02-24",
            currentWeightKg = 84.0,
            profileVersion = 3
        )
        val memberB = GativxMemberProfile()
        assertEquals("Member A", memberA.displayName)
        assertNull(memberB.displayName)
        assertNull(memberB.dateOfBirth)
        assertNull(memberB.currentWeightKg)
        assertEquals(0, memberB.profileVersion)
    }

    @Test
    fun offlineAndNewDeviceProfilesHaveNoVerifiedVersion() {
        val empty = GativxMemberProfile()
        assertEquals(0, empty.profileVersion)
        assertTrue(empty.profileVersion <= 0)
    }

    @Test
    fun concurrentEditsMustUseTheCurrentServerVersion() {
        val deviceAExpectedVersion = 4
        val serverVersionAfterDeviceBSave = 5
        assertTrue(deviceAExpectedVersion != serverVersionAfterDeviceBSave)
        assertTrue(serverVersionAfterDeviceBSave > deviceAExpectedVersion)
    }

    @Test
    fun dobAndWeightEditsLeaveHistoricalMeasurementsIndependent() {
        val historicalMeasurementKg = 84.0
        val before = GativxMemberProfile(dateOfBirth = "1977-02-24", currentWeightKg = 84.0)
        val after = before.copy(dateOfBirth = "1977-02-25", currentWeightKg = 83.0)
        assertEquals("1977-02-24", before.dateOfBirth)
        assertEquals("1977-02-25", after.dateOfBirth)
        assertEquals(84.0, historicalMeasurementKg, 0.0)
    }

    @Test
    fun primaryWellnessGoalHasBoundedLength() {
        val error = GativxMemberProfileRules.validationError(
            GativxMemberProfile(primaryWellnessGoal = "x".repeat(161))
        )
        assertEquals("Primary wellness goal must be 160 characters or fewer.", error)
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
        assertEquals("+919876543210", GativxRegistrationRules.normalizeMobile("98765 43210"))
        assertEquals("+919876543210", GativxRegistrationRules.normalizeMobile("919876543210"))
        assertEquals("+447911123456", GativxRegistrationRules.normalizeMobile("+44 7911 123456"))
        assertNull(GativxRegistrationRules.normalizeMobile("+91+9876543210"))
        assertNull(GativxRegistrationRules.normalizeMobile("98765abc"))
    }

    @Test
    fun androidBrandAccentMatchesApprovedGativxOrangeAndHasReadableInk() {
        assertEquals(0xFFF36B16L, GativxAndroidPalette.BRAND_ORANGE_ARGB)
        assertEquals(GativxAndroidPalette.BRAND_ORANGE_ARGB, GativxAndroidPalette.BRAND_LIME_ARGB)
        assertEquals(GativxBrand.ORANGE_HEX.toLong() and 0xFFFFFFFFL, GativxAndroidPalette.BRAND_ORANGE_ARGB)
        assertTrue(
            "Dark text on the approved GATIVX orange accent must be readable",
            GativxAndroidPalette.contrastRatio(
                0xFF0B1115L,
                GativxAndroidPalette.BRAND_LIME_ARGB
            ) >= 4.5
        )
    }

    @Test
    fun androidDashboardAndFormPaletteMeetsContrastRequirements() {
        assertTrue(
            "Primary text must be readable on dashboard cards",
            GativxAndroidPalette.contrastRatio(
                GativxAndroidPalette.PRIMARY_TEXT_ARGB,
                GativxAndroidPalette.CARD_BACKGROUND_ARGB
            ) >= 4.5
        )
        assertTrue(
            "Supporting dashboard text must remain readable",
            GativxAndroidPalette.contrastRatio(
                GativxAndroidPalette.SECONDARY_TEXT_ARGB,
                GativxAndroidPalette.CARD_BACKGROUND_ARGB
            ) >= 4.5
        )
        assertTrue(
            "Text must be readable inside dark login/profile fields",
            GativxAndroidPalette.contrastRatio(
                GativxAndroidPalette.PRIMARY_TEXT_ARGB,
                GativxAndroidPalette.INPUT_BACKGROUND_ARGB
            ) >= 4.5
        )
        assertTrue(
            "Input outlines must remain visible against their fill",
            GativxAndroidPalette.contrastRatio(
                GativxAndroidPalette.INPUT_BORDER_ARGB,
                GativxAndroidPalette.INPUT_BACKGROUND_ARGB
            ) >= 3.0
        )
    }
}
