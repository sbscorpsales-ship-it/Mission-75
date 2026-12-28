import SwiftUI

/// Module 12: Reports & Insights presentation view.
/// Visual-first bar chart & measurement integrity flow from real recorded history.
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

    private var sessionBars: [GATIVXBarChart.BarItem] {
        let recent = Array(context.visibleActivityHistory.prefix(5).reversed())
        return recent.enumerated().map { index, item in
            let steps = Double(item.steps ?? 0)
            return GATIVXBarChart.BarItem(
                id: item.id.uuidString,
                label: item.startedAt.formatted(.dateTime.day().month(.abbreviated)),
                value: steps,
                formattedValue: item.steps.map { $0 >= 1_000 ? String(format: "%.1fk", Double($0) / 1_000) : "\($0)" } ?? "GPS",
                isHighlighted: index == recent.count - 1
            )
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "7-day Core Motion & session bars") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "7-Day Core Motion & Session Summary",
                        badge: "REAL HISTORY ONLY",
                        metricValue: "\(context.weeklyStepTotal.formatted()) steps",
                        summary: "Reports are calculated strictly from recorded account-scoped sessions and Core Motion readings—never from sample values.",
                        details: [
                            "Step goal streak: \(context.stepGoalStreak) days",
                            "Saved activity sessions: \(context.visibleActivityHistory.count)",
                            "Saved session steps: \(context.visibleActivityHistory.isEmpty ? "Not recorded" : totalSavedSteps.formatted())",
                            "Saved Core Motion distance: \(context.visibleActivityHistory.isEmpty ? "Not recorded" : String(format: "%.2f km", totalSavedCoreMotionKm))",
                            "Saved GPS route distance: \(context.visibleActivityHistory.isEmpty ? "Not recorded" : String(format: "%.2f km", totalSavedGpsKm))"
                        ] + (context.importedArchiveDayCount > 0 ? ["Archived historical days: \(context.importedArchiveDayCount) days (separate from Apple Health)"] : [])
                    ),
                    accent: context.neon
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 16) {
                            GATIVXProgressRing(
                                progress: min(Double(context.weeklyStepTotal) / Double(max(context.dailyStepGoal * 7, 1)), 1),
                                tint: context.neon,
                                lineWidth: 8,
                                centerValue: "\(context.stepGoalStreak)d",
                                centerLabel: "STREAK"
                            )
                            .frame(width: 72, height: 72)

                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(context.weeklyStepTotal.formatted()) weekly steps")
                                    .font(.headline)
                                Text("\(context.visibleActivityHistory.count) saved sessions · \(String(format: "%.2f km", totalSavedGpsKm)) GPS")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        GATIVXBarChart(
                            items: sessionBars,
                            tint: context.neon,
                            emptyMessage: "No completed sessions recorded yet. Save an activity to populate real bars."
                        )
                    }
                }
            }

            GATIVXModuleSection(title: "Insights integrity flow") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Measurement Integrity Standards",
                        badge: "SOURCE AUDIT",
                        metricValue: "100% Real Data",
                        summary: "Every metric retains its true sensor provenance and is never mixed or invented.",
                        details: [
                            "Steps — iPhone Core Motion or optional Apple Health, source-labelled",
                            "Distance — Core Motion and GPS route distances reported separately",
                            "Calories — distance/weight-based calorie estimate, never a direct sensor claim",
                            "Active time — cadence-based active minutes from Core Motion"
                        ]
                    ),
                    accent: context.neon
                ) {
                    GATIVXFlowTimeline(
                        nodes: [
                            .init(id: "hw", step: "1", title: "Hardware Sensors", subtitle: "Core Motion + GPS kept separate", status: .completed),
                            .init(id: "disk", step: "2", title: "Verified Local Store", subtitle: "Atomic write + read-back check", status: .completed),
                            .init(id: "cloud", step: "3", title: "Account-Scoped Sync", subtitle: "Idempotent upload per member", status: .active)
                        ],
                        accent: context.neon
                    )
                }
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
