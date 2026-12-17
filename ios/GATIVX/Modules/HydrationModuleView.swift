import SwiftUI

/// Module 9: Hydration presentation view.
/// Wired directly to `ContentView`'s account-scoped `DailyWaterIntakeStore`
/// and `SupabaseRESTClient` water synchronization.
struct HydrationModuleView: View {
    let context: GATIVXModuleContext

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Today's water log") {
                Text("\((context.waterIntakeMillilitres ?? 0).formatted()) ml")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(context.neon)
                ProgressView(
                    value: min(
                        Double(context.waterIntakeMillilitres ?? 0) / Double(max(context.waterGoalMillilitres, 1)),
                        1
                    )
                )
                .tint(.cyan)
                HStack {
                    Button("−250 ml") { context.onAdjustWaterIntake(-250) }
                        .buttonStyle(.bordered)
                        .disabled((context.waterIntakeMillilitres ?? 0) < 250)
                    Button("+250 ml") { context.onAdjustWaterIntake(250) }
                        .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
                    Button("+500 ml") { context.onAdjustWaterIntake(500) }
                        .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
                }
                Stepper(
                    "Daily target · \(context.waterGoalMillilitres.formatted()) ml",
                    value: Binding(
                        get: { context.waterGoalMillilitres },
                        set: { context.onUpdateWaterGoal($0) }
                    ),
                    in: 500...5_000,
                    step: 250
                )
                Text(
                    context.waterIntakeMillilitres == nil
                        ? "No water logged yet. Add each drink to track today's total."
                        : "\(context.waterIntakeStatus) \(Int((Double(context.waterIntakeMillilitres ?? 0) / Double(max(context.waterGoalMillilitres, 1)) * 100).rounded()))% of your adjustable target."
                )
                .font(.caption).foregroundStyle(.secondary)
            }

            GATIVXModuleSection(title: "Hydration guidance") {
                Text(context.guruDailyPlan.hydration)
                    .font(.subheadline)
                Text("Starting target only, not a medical prescription. Only drinks you log are counted.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
