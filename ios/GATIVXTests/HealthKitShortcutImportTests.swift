import XCTest
@testable import GATIVX

@MainActor
final class HealthKitShortcutImportTests: XCTestCase {
    func testImportsTodayAppleHealthValuesFromShortcutURL() {
        clearShortcutSnapshot()
        var components = URLComponents()
        components.scheme = "gativx"
        components.host = "health-import"
        components.queryItems = [
            URLQueryItem(name: "date", value: DateFormatter.shortcutToday),
            URLQueryItem(name: "steps", value: "2670"),
            URLQueryItem(name: "active_energy", value: "312"),
            URLQueryItem(name: "distance_km", value: "2.45"),
            URLQueryItem(name: "exercise_minutes", value: "24"),
            URLQueryItem(name: "resting_energy", value: "1450"),
            URLQueryItem(name: "resting_hr", value: "62"),
            URLQueryItem(name: "average_hr", value: "91")
        ]
        let manager = HealthKitManager()
        XCTAssertTrue(manager.importShortcutSnapshot(from: components.url!))
        XCTAssertEqual(manager.todaySteps, 2670)
        XCTAssertEqual(manager.todayActiveEnergyKcal, 312)
        XCTAssertEqual(manager.todayWalkingRunningDistanceKm ?? 0, 2.45, accuracy: 0.001)
        XCTAssertEqual(manager.todayExerciseMinutes, 24)
        XCTAssertEqual(manager.todayRestingEnergyKcal, 1450)
        XCTAssertEqual(manager.todayRestingHeartRateBPM, 62)
        XCTAssertEqual(manager.todayAverageHeartRateBPM, 91)
        XCTAssertNotNil(manager.shortcutImportedAt)
    }

    private func clearShortcutSnapshot() {
        [
            "gativx.shortcut.snapshotDate", "gativx.shortcut.steps",
            "gativx.shortcut.activeEnergyKcal", "gativx.shortcut.distanceKm",
            "gativx.shortcut.exerciseMinutes", "gativx.shortcut.restingEnergyKcal",
            "gativx.shortcut.standHours", "gativx.shortcut.restingHeartRateBPM",
            "gativx.shortcut.averageHeartRateBPM", "gativx.shortcut.importedAt"
        ].forEach { UserDefaults.standard.removeObject(forKey: $0) }
    }

    func testRejectsPreviousDayShortcutSnapshot() {
        clearShortcutSnapshot()
        var components = URLComponents()
        components.scheme = "gativx"
        components.host = "health-import"
        components.queryItems = [
            URLQueryItem(name: "date", value: "2000-01-01"),
            URLQueryItem(name: "steps", value: "1000")
        ]
        let manager = HealthKitManager()
        XCTAssertFalse(manager.importShortcutSnapshot(from: components.url!))
        XCTAssertNil(manager.todaySteps)
    }
}

private extension DateFormatter {
    static var shortcutToday: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}
