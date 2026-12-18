import SwiftUI

/// Module 9: Hydration presentation view.
/// Visual-first hydration ring in ml wired to account-scoped DailyWaterIntakeStore.
struct HydrationModuleView: View {
    let context: GATIVXModuleContext

    private var loggedMl: Int {
        context.waterIntakeMillilitres ?? 0
    }

    private var hydrationFraction: Double {
        Double(loggedMl) / Double(max(context.waterGoalMillilitres, 1))
    }

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Today's water log (ml)") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Daily Hydration Ring (ml)",
                        badge: "ACCOUNT-SCOPED LOG",
                        metricValue: "\(loggedMl.formatted()) / \(context.waterGoalMillilitres.formatted()) ml",
                        summary: context.guruDailyPlan.hydration,
                        details: [
                            "Progress: \(Int((min(hydrationFraction, 1) * 100).rounded()))% of your adjustable \(context.waterGoalMillilitres.formatted()) ml target.",
                            "Only drinks you explicitly log are counted—no auto-filled hydration.",
                            "Starting target only, not a medical prescription."
                        ]
                    ),
                    accent: .cyan
                ) {
                    HStack(spacing: 16) {
                        GATIVXProgressRing(
                            progress: min(hydrationFraction, 1),
                            tint: .cyan,
                            lineWidth: 11,
                            centerValue: "\(loggedMl)",
                            centerLabel: "ML"
                        )
                        .frame(width: 88, height: 88)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(loggedMl.formatted()) ml")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(.cyan)
                            Text("Target · \(context.waterGoalMillilitres.formatted()) ml")
                                .font(.subheadline.weight(.semibold))
                            Text("\(Int((hydrationFraction * 100).rounded()))% logged today")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                }

                HStack {
                    Button("−250 ml") { context.onAdjustWaterIntake(-250) }
                        .buttonStyle(.bordered)
                        .disabled(loggedMl < 250)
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
                        : "\(context.waterIntakeStatus) \(Int((hydrationFraction * 100).rounded()))% of your adjustable target."
                )
                .font(.caption2).foregroundStyle(.secondary)
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
