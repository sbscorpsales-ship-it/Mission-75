import SwiftUI

/// Module 12: Reports & Insights presentation view.
struct ReportsInsightsModuleView: View {
    let context: GATIVXModuleContext

    private var totalSavedSteps: Int {
        context.visibleActivityHistory.compactMap(\.steps).reduce(0, +)
    }

    private var totalSavedCoreMotionKm: Double {
        context.visibleActivityHistory.compactMap(\.motionDistanceMeters).reduce(0, +) / 1_000
    }

    private var totalSavedGpsKm: Double {
        context.visibleActivityHistory.map(\.gpsDistanceMeters).reduce(0, +) / 1_000
    }

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "7-day Core Motion summary") {
                insightRow("Last 7 days steps", value: context.weeklyStepTotal.formatted())
                insightRow("Step goal streak", value: "\(context.stepGoalStreak) days")
                insightRow("Saved activity sessions", value: "\(context.visibleActivityHistory.count)")
                insightRow("Saved session steps", value: context.visibleActivityHistory.isEmpty ? "Not recorded" : totalSavedSteps.formatted())
                insightRow("Saved Core Motion distance", value: context.visibleActivityHistory.isEmpty ? "Not recorded" : String(format: "%.2f km", totalSavedCoreMotionKm))
                insightRow("Saved GPS route distance", value: context.visibleActivityHistory.isEmpty ? "Not recorded" : String(format: "%.2f km", totalSavedGpsKm))
                if context.importedArchiveDayCount > 0 {
                    insightRow("Archived historical days", value: "\(context.importedArchiveDayCount) days (separate from Apple Health)")
                }
            }

            GATIVXModuleSection(title: "Insights integrity") {
                Text("Reports are calculated strictly from recorded account-scoped sessions and Core Motion readings—never from sample values.")
                    .font(.subheadline).foregroundStyle(.secondary)
                ForEach([
                    "Steps — iPhone Core Motion or optional Apple Health, source-labelled",
                    "Distance — Core Motion and GPS route distances reported separately",
                    "Calories — distance/weight-based calorie estimate, never a direct sensor claim",
                    "Active time — cadence-based active minutes from Core Motion"
                ], id: \.self) {
                    Text("• " + $0).font(.subheadline)
                }
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }

    private func insightRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title).font(.subheadline)
            Spacer()
            Text(value).font(.subheadline.weight(.bold).monospacedDigit())
        }
    }
}
