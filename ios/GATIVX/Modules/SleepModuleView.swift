import SwiftUI

/// Module 8: Sleep presentation view.
/// Visual-first wind-down timeline and honest self-reported check-in.
struct SleepModuleView: View {
    let context: GATIVXModuleContext

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Evening wind-down flow") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Evening Wind-Down & Recovery",
                        badge: "SELF-REPORTED CHECK-IN",
                        metricValue: context.sleepRoutineCompleted ? "COMPLETED" : "PENDING",
                        summary: context.guruDailyPlan.recovery,
                        details: [
                            "Stretch and wind-down are self-reported check-ins.",
                            "GATIVX does not claim measured sleep stages or sleep duration without a verified sleep source.",
                            "Recommended habits: reduce screens before bed, keep consistent sleep/wake times, dark room, avoid late heavy meals."
                        ]
                    ),
                    accent: context.neon
                ) {
                    GATIVXFlowTimeline(
                        nodes: [
                            .init(id: "screens", step: "1", title: "Dim Screens", subtitle: "30 min before bedtime", status: context.sleepRoutineCompleted ? .completed : .active),
                            .init(id: "calm", step: "2", title: "Calm Wind-Down", subtitle: "Gentle stretch or breathing", status: context.sleepRoutineCompleted ? .completed : .pending),
                            .init(id: "checkin", step: "3", title: "Honest Check-In", subtitle: context.sleepRoutineCompleted ? "Logged for today" : "Toggle below when complete", status: context.sleepRoutineCompleted ? .completed : .pending)
                        ],
                        accent: context.neon
                    )
                }

                Toggle("Wind-down / sleep routine", isOn: Binding(
                    get: { context.sleepRoutineCompleted },
                    set: {
                        context.sleepRoutineCompleted = $0
                        context.onToggleSleepRoutine($0)
                    }
                ))
                Text("Stretch and wind-down are self-reported check-ins. GATIVX does not claim measured sleep stages or sleep duration without a verified sleep source.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
