import Foundation

/// The shared member profile stored in Supabase public.profiles.
/// Optional fields stay optional: an uncollected value is never invented.
struct GATIVXMemberProfile: Decodable, Equatable {
    let id: UUID
    let displayName: String?
    let dateOfBirth: String?
    let gender: String?
    let heightCm: Double?
    let currentWeightKg: Double?
    let targetWeightKg: Double?
    let startingWeightKg: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case dateOfBirth = "date_of_birth"
        case gender
        case heightCm = "height_cm"
        case currentWeightKg = "current_weight_kg"
        case targetWeightKg = "target_weight_kg"
        case startingWeightKg = "starting_weight_kg"
    }

    static func databaseGender(from label: String) -> String {
        switch label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "female": return "female"
        case "male": return "male"
        case "non-binary", "non_binary": return "non_binary"
        case "self-described", "self_described": return "self_described"
        default: return "prefer_not_to_say"
        }
    }

    static func displayGender(from value: String?) -> String? {
        switch value?.lowercased() {
        case "female": return "Female"
        case "male": return "Male"
        case "non_binary": return "Non-binary"
        case "self_described": return "Self-described"
        case "prefer_not_to_say": return "Prefer not to say"
        default: return nil
        }
    }

    /// Format a calendar date as a date-only database value; do not convert local midnight to UTC.
    static func dateOnlyString(from date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func dateOnlyDate(from value: String, calendar: Calendar = .current) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        guard let date = formatter.date(from: value),
              dateOnlyString(from: date, calendar: calendar) == value else { return nil }
        return date
    }

    static func age(from dateOfBirth: String, now: Date = Date(), calendar: Calendar = .current) -> Int? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        guard let birthDate = formatter.date(from: dateOfBirth),
              birthDate <= calendar.startOfDay(for: now),
              let years = calendar.dateComponents([.year], from: birthDate, to: now).year,
              (0...120).contains(years) else { return nil }
        return years
    }
}

/// Account-scoped local cache used while the cloud profile is loading or offline.
/// This prevents one signed-in member's profile fields appearing in another account.
struct GATIVXMemberProfileSnapshot: Codable, Equatable {
    var name: String = ""
    var age: Int = 0
    var dateOfBirth: String? = nil
    var gender: String = "Prefer not to say"
    var heightCm: Double = 0
    var currentWeightKg: Double = 0
    var targetWeightKg: Double = 0
    var startingWeightKg: Double = 0

    static let empty = GATIVXMemberProfileSnapshot()
}

struct GATIVXMemberProfileLocalStore {
    private let defaults: UserDefaults
    private let keyPrefix: String

    init(defaults: UserDefaults = .standard, keyPrefix: String = "gativx.profile.snapshot") {
        self.defaults = defaults
        self.keyPrefix = keyPrefix
    }

    @discardableResult
    func save(_ snapshot: GATIVXMemberProfileSnapshot, scope: String) -> Bool {
        guard !scope.isEmpty,
              let data = try? JSONEncoder().encode(snapshot) else { return false }
        let key = storageKey(scope)
        defaults.set(data, forKey: key)
        guard let saved = defaults.data(forKey: key),
              let verified = try? JSONDecoder().decode(GATIVXMemberProfileSnapshot.self, from: saved) else {
            return false
        }
        return verified == snapshot
    }

    func load(scope: String) -> GATIVXMemberProfileSnapshot? {
        guard !scope.isEmpty,
              let data = defaults.data(forKey: storageKey(scope)) else { return nil }
        return try? JSONDecoder().decode(GATIVXMemberProfileSnapshot.self, from: data)
    }

    private func storageKey(_ scope: String) -> String {
        "\(keyPrefix).\(scope)"
    }
}

/// Selects the member-facing hero artwork without inferring gender from a name.
enum GATIVXHeroBannerVariant: Equatable {
    case male
    case female
    case couple

    static func fromProfileGender(_ value: String?) -> GATIVXHeroBannerVariant {
        switch value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "male": return .male
        case "female": return .female
        default: return .couple
        }
    }
}
