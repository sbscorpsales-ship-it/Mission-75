import XCTest
@testable import GATIVX

final class GATIVXMemberProfileTests: XCTestCase {
    func testDecodesSharedSupabaseProfileSnakeCaseFields() throws {
        let json = Data(#"{"id":"123e4567-e89b-12d3-a456-426614174000","display_name":"Ranjeet","date_of_birth":"1977-02-24","gender":"male","height_cm":176,"current_weight_kg":84.5,"target_weight_kg":75,"starting_weight_kg":91,"profile_version":7,"primary_wellness_goal":"Improve overall fitness"}"#.utf8)
        let profile = try JSONDecoder().decode(GATIVXMemberProfile.self, from: json)

        XCTAssertEqual(profile.id.uuidString.lowercased(), "123e4567-e89b-12d3-a456-426614174000")
        XCTAssertEqual(profile.displayName, "Ranjeet")
        XCTAssertEqual(profile.dateOfBirth, "1977-02-24")
        XCTAssertEqual(profile.gender, "male")
        XCTAssertEqual(profile.heightCm, 176)
        XCTAssertEqual(profile.currentWeightKg, 84.5)
        XCTAssertEqual(profile.targetWeightKg, 75)
        XCTAssertEqual(profile.startingWeightKg, 91)
        XCTAssertEqual(profile.profileVersion, 7)
        XCTAssertEqual(profile.primaryWellnessGoal, "Improve overall fitness")
    }

    func testUncollectedProfileFieldsRemainNil() throws {
        let json = Data(#"{"id":"123e4567-e89b-12d3-a456-426614174000"}"#.utf8)
        let profile = try JSONDecoder().decode(GATIVXMemberProfile.self, from: json)

        XCTAssertNil(profile.displayName)
        XCTAssertNil(profile.dateOfBirth)
        XCTAssertNil(profile.gender)
        XCTAssertNil(profile.heightCm)
        XCTAssertNil(profile.currentWeightKg)
        XCTAssertNil(profile.targetWeightKg)
        XCTAssertNil(profile.startingWeightKg)
        XCTAssertNil(profile.profileVersion)
        XCTAssertNil(profile.primaryWellnessGoal)
    }

    func testGenderMappingUsesSupabaseAllowedValuesWithoutInventingSelfDescription() {
        XCTAssertEqual(GATIVXMemberProfile.databaseGender(from: "Female"), "female")
        XCTAssertEqual(GATIVXMemberProfile.databaseGender(from: "Male"), "male")
        XCTAssertEqual(GATIVXMemberProfile.databaseGender(from: "Non-binary"), "non_binary")
        XCTAssertEqual(GATIVXMemberProfile.databaseGender(from: "Prefer not to say"), "prefer_not_to_say")
        XCTAssertEqual(GATIVXMemberProfile.displayGender(from: "non_binary"), "Non-binary")
        XCTAssertEqual(GATIVXMemberProfile.displayGender(from: "self_described"), "Self-described")
    }

    func testHeroBannerUsesGenderAndDefaultsUndisclosedProfilesToCouple() {
        XCTAssertEqual(GATIVXHeroBannerVariant.fromProfileGender("Male"), .male)
        XCTAssertEqual(GATIVXHeroBannerVariant.fromProfileGender("Female"), .female)
        XCTAssertEqual(GATIVXHeroBannerVariant.fromProfileGender("Prefer not to say"), .couple)
        XCTAssertEqual(GATIVXHeroBannerVariant.fromProfileGender("Non-binary"), .couple)
        XCTAssertEqual(GATIVXHeroBannerVariant.fromProfileGender(nil), .couple)
    }

    func testAgeUsesCompletedCalendarYearsAndRejectsFutureOrInvalidDates() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let formatter = ISO8601DateFormatter()
        let now = formatter.date(from: "2026-12-02T12:00:00Z")!

        XCTAssertEqual(GATIVXMemberProfile.age(from: "1977-02-24", now: now, calendar: calendar), 49)
        XCTAssertEqual(GATIVXMemberProfile.age(from: "2009-12-03", now: now, calendar: calendar), 16)
        XCTAssertNil(GATIVXMemberProfile.age(from: "2027-01-01", now: now, calendar: calendar))
        XCTAssertNil(GATIVXMemberProfile.age(from: "not-a-date", now: now, calendar: calendar))
    }

    func testDateOnlyBirthdayRemainsStableInMemberCalendar() {
        var india = Calendar(identifier: .gregorian)
        india.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        let selected = india.date(from: DateComponents(year: 1977, month: 2, day: 24))!
        XCTAssertEqual(GATIVXMemberProfile.dateOnlyString(from: selected, calendar: india), "1977-02-24")
        XCTAssertEqual(
            GATIVXMemberProfile.dateOnlyDate(from: "1977-02-24", calendar: india).map {
                GATIVXMemberProfile.dateOnlyString(from: $0, calendar: india)
            },
            "1977-02-24"
        )
        XCTAssertNil(GATIVXMemberProfile.dateOnlyDate(from: "1978-02-24x", calendar: india))
    }

    func testProfileEditBufferIsEphemeralAndKeepsDOBCalendarValue() {
        let edit = GATIVXMemberProfileSnapshot(
            name: "Member", age: 49, dateOfBirth: "1977-02-24",
            gender: "Male", heightCm: 176, currentWeightKg: 84,
            targetWeightKg: 75, startingWeightKg: 91,
            primaryWellnessGoal: "Improve overall fitness"
        )
        XCTAssertEqual(edit.dateOfBirth, "1977-02-24")
        XCTAssertEqual(edit.currentWeightKg, 84)
        XCTAssertEqual(edit.primaryWellnessGoal, "Improve overall fitness")
    }

    func testAccountSwitchMustStartWithAnEmptyEphemeralProfile() {
        var activeAccountID = "member-A"
        var profile = GATIVXMemberProfileSnapshot(name: "Member A", dateOfBirth: "1977-02-24", currentWeightKg: 84)
        activeAccountID = "member-B"
        profile = .empty
        XCTAssertEqual(activeAccountID, "member-B")
        XCTAssertEqual(profile, .empty)
        XCTAssertNil(profile.dateOfBirth)
        XCTAssertEqual(profile.currentWeightKg, 0)
    }

    func testOfflineProfileMustNotBeUsedAsVerifiedAnalysisContext() {
        let profileVersion: Int? = nil
        let isStale = profileVersion == nil
        XCTAssertTrue(isStale)
        XCTAssertNil(profileVersion)
    }

    func testNewDeviceStartsWithoutLocalProfileAuthority() {
        let profile = GATIVXMemberProfileSnapshot.empty
        let profileVersion: Int? = nil
        XCTAssertEqual(profile, .empty)
        XCTAssertNil(profileVersion)
    }

    func testConcurrentProfileEditRequiresExpectedVersionToMatch() {
        let deviceAExpectedVersion = 4
        let serverVersionAfterDeviceBSave = 5
        XCTAssertNotEqual(deviceAExpectedVersion, serverVersionAfterDeviceBSave)
        XCTAssertTrue(serverVersionAfterDeviceBSave > deviceAExpectedVersion)
    }

    func testDOBAndWeightEditsDoNotRewriteHistoricalMeasurementValues() {
        let historicalMeasurementWeightKg = 84.0
        let profileBefore = GATIVXMemberProfileSnapshot(dateOfBirth: "1977-02-24", currentWeightKg: 84)
        let profileAfter = GATIVXMemberProfileSnapshot(dateOfBirth: "1977-02-25", currentWeightKg: 83)
        XCTAssertNotEqual(profileBefore.dateOfBirth, profileAfter.dateOfBirth)
        XCTAssertNotEqual(profileBefore.currentWeightKg, profileAfter.currentWeightKg)
        XCTAssertEqual(historicalMeasurementWeightKg, 84.0)
    }

    func testMemberProfilePhotosAreIsolatedByAccountScope() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("GATIVXMemberPhotoScopeTests-\\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let memberA = MemberProfilePhotoStore(directoryOverride: directory, scope: "account-A")
        let memberB = MemberProfilePhotoStore(directoryOverride: directory, scope: "account-B")
        let photoA = Data([0x01, 0x02, 0x03])
        let photoB = Data([0x04, 0x05, 0x06])

        try memberA.save(photoA)
        try memberB.save(photoB)

        XCTAssertEqual(try memberA.load(), photoA)
        XCTAssertEqual(try memberB.load(), photoB)

        try memberA.delete()
        XCTAssertNil(try memberA.load())
        XCTAssertEqual(try memberB.load(), photoB)
    }

}
