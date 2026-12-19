import SwiftUI

/// Module 14: Challenges & Events presentation view.
/// Visual-first consistency streak ring; tap for full explanation.
struct ChallengesEventsModuleView: View {
    let context: GATIVXModuleContext
    @AppStorage("gativx.module.challenge.name") private var challengeName = "Walk consistently"
    @AppStorage("gativx.module.challenge.days") private var challengeDays = 7
    @State private var savedConfirmation = false

    private var streakFraction: Double {
        Double(context.stepGoalStreak) / Double(max(challengeDays, 1))
    }

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Personal consistency challenge") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: challengeName.isEmpty ? "Personal Challenge" : challengeName,
                        badge: "CONSISTENCY STREAK",
                        metricValue: "\(context.stepGoalStreak) / \(challengeDays) days",
                        summary: "Set a realistic personal target and review measured progress honestly without fabricated leaderboards or group feeds.",
                        details: [
                            "Measured step streak: \(context.stepGoalStreak) day(s) meeting your \(max(context.dailyStepGoal, 1).formatted())-step goal.",
                            "Community events and leaderboards are not connected in this build."
                        ]
                    ),
                    accent: context.neon
                ) {
                    HStack(spacing: 16) {
                        GATIVXProgressRing(
                            progress: min(streakFraction, 1),
                            tint: context.neon,
                            lineWidth: 9,
                            centerValue: "\(context.stepGoalStreak)",
                            centerLabel: "OF \(challengeDays)D"
                        )
                        .frame(width: 78, height: 78)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(challengeName.isEmpty ? "Personal Challenge" : challengeName)
                                .font(.headline)
                            Text("Measured streak: \(context.stepGoalStreak) of \(challengeDays) days")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                }

                TextField("Challenge name", text: $challengeName).textFieldStyle(.roundedBorder)
                Stepper("Duration: \(challengeDays) days", value: $challengeDays, in: 1...90)
                Button("Save challenge locally") { savedConfirmation = true }
                    .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
                if savedConfirmation {
                    Label("Personal challenge saved on this iPhone; community events are not connected.", systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.green)
                        .accessibilityIdentifier("gativx-module-status")
                }
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
