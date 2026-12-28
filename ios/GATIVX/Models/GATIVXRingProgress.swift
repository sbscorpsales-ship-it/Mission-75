import Foundation

/// Shared, deterministic progress calculation for the three dashboard rings.
/// Missing readings and invalid goals stay at zero; negative and over-goal
/// measurements are clamped so a ring can never render backwards or exceed full.
enum GATIVXRingProgress {
    static func fraction(value: Int?, goal: Int) -> Double {
        guard let value, goal > 0 else { return 0 }
        return min(max(Double(value) / Double(goal), 0), 1)
    }
}
