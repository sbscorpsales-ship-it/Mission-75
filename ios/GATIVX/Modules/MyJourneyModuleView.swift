import SwiftUI

/// Module 3: My Journey presentation view.
struct MyJourneyModuleView: View {
    let context: GATIVXModuleContext
    let onOpenGuru: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Personal mission") {
                if let journey = context.activeGuruJourney {
                    let goalLabel = context.guruProfile.journeyGoal.isEmpty ? context.guruProfile.goal : context.guruProfile.journeyGoal
                    Text(goalLabel.isEmpty ? "Active journey" : goalLabel)
                        .font(.title3.bold())
                    HStack {
                        Text("DAY \(min(journey.elapsedDays + 1, journey.durationDays)) OF \(journey.durationDays)")
                            .font(.caption.weight(.heavy)).tracking(0.5)
                        Spacer()
                        Text(journey.isComplete ? "COMPLETE" : "\(journey.daysRemaining) DAYS LEFT")
                            .font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    }
                    ProgressView(value: journey.progress).tint(context.neon)
                    Text(journey.checkpointMessage)
                        .font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Text(context.guruProfile.goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                         ? "No active journey yet"
                         : context.guruProfile.goal)
                        .font(.title3.bold())
                    Text("Start your 30, 90, 180 or 365-day journey in Guru Mode. This view only reflects goals and activities you save.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Button("Open Guru Mode", action: onOpenGuru)
                    .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
            }

            GATIVXModuleSection(title: "Saved progress") {
                Label("\(context.visibleActivityHistory.count) completed activities saved for this account", systemImage: "figure.walk")
                    .font(.subheadline.weight(.semibold))
                if context.profileStartingWeightKg > 0, context.profileWeightKg > 0, let target = context.effectiveWeightGoalKg {
                    Text(String(format: "Starting %.1f kg · Current %.1f kg · Target %.1f kg", context.profileStartingWeightKg, context.profileWeightKg, target))
                        .font(.subheadline).foregroundStyle(.secondary)
                    if let progress = context.weightGoalProgress {
                        ProgressView(value: progress).tint(context.neon)
                        Text("\(Int(progress * 100))% toward your weight target")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Text("Add your starting, current and target weight in Profile to track body-weight milestones.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
