import SwiftUI

/// Module 14: Challenges & Events presentation view.
struct ChallengesEventsModuleView: View {
    let context: GATIVXModuleContext
    @AppStorage("gativx.module.challenge.name") private var challengeName = "Walk consistently"
    @AppStorage("gativx.module.challenge.days") private var challengeDays = 7
    @State private var savedConfirmation = false

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Personal consistency challenge") {
                TextField("Challenge name", text: $challengeName).textFieldStyle(.roundedBorder)
                Stepper("Duration: \(challengeDays) days", value: $challengeDays, in: 1...90)
                Text("Current measured step streak: \(context.stepGoalStreak) of \(challengeDays) days")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button("Save challenge locally") { savedConfirmation = true }
                    .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
                if savedConfirmation {
                    Label("Personal challenge saved on this iPhone; community events are not connected.", systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.green)
                        .accessibilityIdentifier("gativx-module-status")
                }
            }

            GATIVXModuleSection(title: "Challenge principles") {
                Text("Set a realistic personal target and review measured progress honestly without fabricated leaderboards or group feeds.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
