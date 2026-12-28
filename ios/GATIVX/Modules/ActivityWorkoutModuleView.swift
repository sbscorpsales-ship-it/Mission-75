import SwiftUI

/// Module 5: Activity & Workout summary and launch view.
/// Visual-first session distance bar chart and sensor-to-cloud flow; tap any visual for details.
struct ActivityWorkoutModuleView: View {
    let context: GATIVXModuleContext
    let onOpenActivityTab: () -> Void

    private var recentDistanceBars: [GATIVXBarChart.BarItem] {
        let recent = Array(context.visibleActivityHistory.prefix(5).reversed())
        return recent.enumerated().map { index, item in
            let distanceKm = item.gpsDistanceMeters > 0
                ? item.gpsDistanceMeters / 1_000
                : (item.motionDistanceMeters ?? 0) / 1_000
            return GATIVXBarChart.BarItem(
                id: item.id.uuidString,
                label: item.startedAt.formatted(.dateTime.day().month(.abbreviated)),
                value: distanceKm,
                formattedValue: String(format: "%.1fk", distanceKm),
                isHighlighted: index == recent.count - 1
            )
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Recent distance chart") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Recent Saved Workouts",
                        badge: "REAL HARDWARE",
                        metricValue: "\(context.visibleActivityHistory.count) sessions",
                        summary: "Each bar represents a real saved activity session recorded via GPS route or iPhone Core Motion.",
                        details: [
                            context.visibleActivityHistory.first.map {
                                "Latest: \($0.activity) · \($0.durationText) · Steps: \($0.steps?.formatted() ?? "Not recorded")"
                            } ?? "No completed activities saved yet.",
                            "Core Motion distance and GPS route distance are never added together or fabricated."
                        ]
                    ),
                    accent: context.neon
                ) {
                    GATIVXBarChart(
                        items: recentDistanceBars,
                        tint: context.neon,
                        emptyMessage: "No completed workouts yet. Start a real Core Motion & GPS session in Activity."
                    )
                }
            }

            GATIVXModuleSection(title: "Live & saved sessions") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Measurement & Save Pipeline",
                        badge: "INTEGRITY FLOW",
                        metricValue: context.sessionStarted != nil ? "ACTIVE" : "READY",
                        summary: "GATIVX records steps via iPhone Core Motion and routes via GPS separately, verifies atomic local storage first, and syncs idempotently.",
                        details: [
                            "1. Sensors: Core Motion pedometer + GPS LocationManager run independently.",
                            "2. Local verification: Atomic file write + read-back verification before draft cleanup.",
                            "3. Cloud sync: Idempotent session UUID upload when signed in."
                        ]
                    ),
                    accent: context.neon
                ) {
                    GATIVXFlowTimeline(
                        nodes: [
                            .init(
                                id: "sensors",
                                step: "1",
                                title: context.sessionStarted != nil ? (context.isSessionPaused ? "Paused Session" : "Live Recording") : "Ready to Track",
                                subtitle: context.sessionStarted != nil
                                    ? "Steps: \(context.sessionSteps?.formatted() ?? "Waiting") · GPS fixes: \(context.routePointsCount)"
                                    : "Core Motion + GPS independent",
                                status: context.sessionStarted != nil ? .active : .completed
                            ),
                            .init(
                                id: "local",
                                step: "2",
                                title: "Atomic Local Storage",
                                subtitle: "\(context.visibleActivityHistory.count) verified session(s) on iPhone",
                                status: context.visibleActivityHistory.isEmpty ? .pending : .completed
                            ),
                            .init(
                                id: "integrity",
                                step: "3",
                                title: "Zero Manual Overrides",
                                subtitle: "Measured hardware values only",
                                status: .completed
                            )
                        ],
                        accent: context.neon
                    )
                }
                Button("Open Activity Tracker", action: onOpenActivityTab)
                    .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
