import XCTest
@testable import GATIVX

final class GATIVXMemberProfileTests: XCTestCase {
    func testDecodesSharedSupabaseProfileSnakeCaseFields() throws {
        let json = Data(#"{"id":"123e4567-e89b-12d3-a456-426614174000","display_name":"Ranjeet","date_of_birth":"1977-02-24","gender":"male","height_cm":176,"current_weight_kg":84.5,"target_weight_kg":75,"starting_weight_kg":91}"#.utf8)
        let profile = try JSONDecoder().decode(GATIVXMemberProfile.self, from: json)

        XCTAssertEqual(profile.id.uuidString.lowercased(), "123e4567-e89b-12d3-a456-426614174000")
        XCTAssertEqual(profile.displayName, "Ranjeet")
        XCTAssertEqual(profile.dateOfBirth, "1977-02-24")
        XCTAssertEqual(profile.gender, "male")
        XCTAssertEqual(profile.heightCm, 176)
        XCTAssertEqual(profile.currentWeightKg, 84.5)
        XCTAssertEqual(profile.targetWeightKg, 75)
        XCTAssertEqual(profile.startingWeightKg, 91)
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

    func testLegacyLocalProfileSnapshotDecodesWithoutDateOfBirth() throws {
        let json = Data(#"{"name":"Member","age":49,"gender":"Male","heightCm":176,"currentWeightKg":84,"targetWeightKg":75,"startingWeightKg":91}"#.utf8)
        let snapshot = try JSONDecoder().decode(GATIVXMemberProfileSnapshot.self, from: json)
        XCTAssertNil(snapshot.dateOfBirth)
        XCTAssertEqual(snapshot.age, 49)
    }

    func testLocalProfileSnapshotsAreIsolatedByAccount() {
        let suite = "GATIVXMemberProfileLocalStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = GATIVXMemberProfileLocalStore(defaults: defaults, keyPrefix: "profile-test")
        let memberA = GATIVXMemberProfileSnapshot(
            name: "Member A", age: 40, gender: "Female",
            heightCm: 165, currentWeightKg: 70, targetWeightKg: 65, startingWeightKg: 75
        )
        let memberB = GATIVXMemberProfileSnapshot(
            name: "Member B", age: 30, gender: "Male",
            heightCm: 180, currentWeightKg: 82, targetWeightKg: 78, startingWeightKg: 82
        )

        XCTAssertTrue(store.save(memberA, scope: "account-A"))
        XCTAssertTrue(store.save(memberB, scope: "account-B"))
        XCTAssertEqual(store.load(scope: "account-A"), memberA)
        XCTAssertEqual(store.load(scope: "account-B"), memberB)
        XCTAssertNil(store.load(scope: "account-C"))
        XCTAssertNil(store.load(scope: ""))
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
