import SwiftUI

/// Module 3: My Journey presentation view.
/// Visual-first journey progress ring and milestone flow timeline; tap any visual for details.
struct MyJourneyModuleView: View {
    let context: GATIVXModuleContext
    let onOpenGuru: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Personal mission") {
                if let journey = context.activeGuruJourney {
                    let goalLabel = context.guruProfile.journeyGoal.isEmpty ? context.guruProfile.goal : context.guruProfile.journeyGoal
                    let currentDay = min(journey.elapsedDays + 1, journey.durationDays)
                    GATIVXExplainableVisual(
                        explanation: GATIVXVisualExplanation(
                            title: "Journey Milestone Ring",
                            badge: "GOAL TIMELINE",
                            metricValue: "DAY \(currentDay) OF \(journey.durationDays)",
                            summary: journey.checkpointMessage,
                            details: [
                                "Goal: \(goalLabel.isEmpty ? "Active journey" : goalLabel)",
                                "Elapsed days: \(journey.elapsedDays) · Days left: \(journey.daysRemaining)",
                                "Progress: \(Int((journey.progress * 100).rounded()))% completed."
                            ]
                        ),
                        accent: context.neon
                    ) {
                        HStack(spacing: 16) {
                            GATIVXProgressRing(
                                progress: journey.progress,
                                tint: context.neon,
                                lineWidth: 10,
                                centerValue: "\(Int((journey.progress * 100).rounded()))%",
                                centerLabel: "DAY \(currentDay)"
                            )
                            .frame(width: 82, height: 82)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(goalLabel.isEmpty ? "Active journey" : goalLabel)
                                    .font(.title3.bold())
                                Text("DAY \(currentDay) OF \(journey.durationDays)")
                                    .font(.caption.weight(.heavy)).tracking(0.5)
                                Text(journey.isComplete ? "COMPLETE" : "\(journey.daysRemaining) DAYS LEFT")
                                    .font(.caption.weight(.bold)).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    GATIVXExplainableVisual(
                        explanation: GATIVXVisualExplanation(
                            title: "Transformation Flow",
                            badge: "TIMELINE",
                            metricValue: "\(journey.durationDays) days",
                            summary: "Your journey flows through daily repeatable actions, weekly reflection checkpoints, and full-cycle completion.",
                            details: [
                                "Day 1: Establish one small repeatable action.",
                                "Weekly checkpoints: Remove obstacles and review real activity totals.",
                                "Target day \(journey.durationDays): Celebrate consistency and start your next cycle."
                            ]
                        ),
                        accent: context.neon
                    ) {
                        GATIVXFlowTimeline(
                            nodes: [
                                .init(id: "start", step: "1", title: "Day 1 Started", subtitle: goalLabel.isEmpty ? "Mission locked" : goalLabel, status: .completed),
                                .init(id: "current", step: "2", title: "Day \(currentDay) Active", subtitle: journey.isComplete ? "Cycle reached" : "\(journey.daysRemaining) days remaining", status: journey.isComplete ? .completed : .active),
                                .init(id: "finish", step: "3", title: "Day \(journey.durationDays) Target", subtitle: "Sustainable habit milestone", status: journey.isComplete ? .completed : .pending)
                            ],
                            accent: context.neon
                        )
                    }
                } else {
                    GATIVXExplainableVisual(
                        explanation: GATIVXVisualExplanation(
                            title: "Start Your Goal Journey",
                            badge: "JOURNEY FLOW",
                            metricValue: "30 / 90 / 180 / 365 d",
                            summary: "Start your 30, 90, 180 or 365-day journey in Guru Mode. This view only reflects goals and activities you save.",
                            details: [
                                "Define your goal, personal purpose (Why), and desired feeling.",
                                "Pick a sustainable pace (30, 90, 180, or 365 days).",
                                "All journey records remain isolated to your authenticated GATIVX account."
                            ]
                        ),
                        accent: context.neon
                    ) {
                        GATIVXFlowTimeline(
                            nodes: [
                                .init(id: "goal", step: "1", title: "Set Goal & Why", subtitle: context.guruProfile.goal.isEmpty ? "Add in Guru Mode" : context.guruProfile.goal, status: context.guruProfile.goal.isEmpty ? .pending : .completed),
                                .init(id: "pace", step: "2", title: "Choose 30–365 Day Pace", subtitle: "Select cycle in Guru Mode", status: .active),
                                .init(id: "track", step: "3", title: "Track Real Progress", subtitle: "Core Motion & GPS sessions", status: .pending)
                            ],
                            accent: context.neon
                        )
                    }
                }
                Button("Open Guru Mode", action: onOpenGuru)
                    .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
            }

            GATIVXModuleSection(title: "Saved progress") {
                if context.profileStartingWeightKg > 0, context.profileWeightKg > 0, let target = context.effectiveWeightGoalKg, let progress = context.weightGoalProgress {
                    GATIVXExplainableVisual(
                        explanation: GATIVXVisualExplanation(
                            title: "Body Weight Milestone Ring",
                            badge: "PROFILE MEASUREMENTS",
                            metricValue: String(format: "%.1f kg", context.profileWeightKg),
                            summary: String(format: "Starting %.1f kg · Current %.1f kg · Target %.1f kg", context.profileStartingWeightKg, context.profileWeightKg, target),
                            details: [
                                "\(Int((progress * 100).rounded()))% toward your saved weight target.",
                                "Calculated strictly from your saved Profile measurements—never estimated.",
                                "\(context.visibleActivityHistory.count) completed activities saved for this account."
                            ]
                        ),
                        accent: context.neon
                    ) {
                        HStack(spacing: 16) {
                            GATIVXProgressRing(
                                progress: progress,
                                tint: .green,
                                lineWidth: 9,
                                centerValue: "\(Int((progress * 100).rounded()))%",
                                centerLabel: "GOAL"
                            )
                            .frame(width: 74, height: 74)
                            VStack(alignment: .leading, spacing: 4) {
                                Label("\(context.visibleActivityHistory.count) saved activities", systemImage: "figure.walk")
                                    .font(.subheadline.weight(.semibold))
                                Text(String(format: "%.1f → %.1f kg (Target %.1f kg)", context.profileStartingWeightKg, context.profileWeightKg, target))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                } else {
                    Label("\(context.visibleActivityHistory.count) completed activities saved for this account", systemImage: "figure.walk")
                        .font(.subheadline.weight(.semibold))
                    Text("Add your starting, current and target weight in Profile to unlock your visual weight-milestone ring.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
