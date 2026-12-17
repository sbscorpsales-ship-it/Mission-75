import SwiftUI

/// Module 8: Sleep presentation view.
/// Remains an honest self-reported check-in rather than a claimed measured sleep duration.
struct SleepModuleView: View {
    let context: GATIVXModuleContext

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Evening wind-down check-in") {
                Toggle("Wind-down / sleep routine", isOn: Binding(
                    get: { context.sleepRoutineCompleted },
                    set: {
                        context.sleepRoutineCompleted = $0
                        context.onToggleSleepRoutine($0)
                    }
                ))
                Text("Stretch and wind-down are self-reported check-ins. GATIVX does not claim measured sleep stages or sleep duration without a verified sleep source.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            GATIVXModuleSection(title: "Recovery guidance") {
                Text(context.guruDailyPlan.recovery)
                    .font(.subheadline)
                ForEach(["Reduce screen use before bed", "Keep a consistent sleep and wake time", "Make the room dark and comfortable", "Avoid late heavy meals"], id: \.self) {
                    Text("• " + $0).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
