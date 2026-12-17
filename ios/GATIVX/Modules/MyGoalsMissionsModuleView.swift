import SwiftUI

/// Module 4: My Goals & Missions presentation view.
/// Water intake persistence (`DailyWaterIntakeStore`) and cloud synchronization
/// remain owned by `ContentView`.
struct MyGoalsMissionsModuleView: View {
    let isNight: Bool
    let pageBackground: Color
    let cardBackground: Color
    let neon: Color
    let stepProgress: Double
    let displayedDailySteps: Int?
    let dailyStepGoal: Int
    let stepGoalStreak: Int
    let weeklyStepTotal: Int
    let waterIntakeMillilitres: Int?
    @Binding var waterGoalMillilitres: Int
    let waterIntakeStatus: String
    @Binding var stretchCompleted: Bool
    @Binding var sleepRoutineCompleted: Bool
    let authenticatedUserID: String?
    let onBeginWalkingMission: () -> Void
    let onAdjustWaterIntake: (Int) -> Void
    let onUpdateWaterGoal: (Int) -> Void
    let onToggleStretch: (Bool) -> Void
    let onToggleSleepRoutine: (Bool) -> Void
    let onOpenGuru: () -> Void
    let onAppearLoad: () -> Void
    let onAccountChanged: (String?) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Missions").font(.largeTitle.weight(.bold))
                VStack(alignment: .leading, spacing: 10) {
                    Text("TODAY · CONSISTENCY").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    Text("A little progress, every day.").font(.title2.weight(.bold))
                    Text("Build consistency with small, achievable steps.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button("Begin walking mission", action: onBeginWalkingMission)
                        .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                VStack(alignment: .leading, spacing: 10) {
                    Text("DAILY STEP MISSION").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    ProgressView(value: stepProgress).tint(neon)
                    Text(displayedDailySteps.map { "\($0.formatted()) of \(max(dailyStepGoal, 1).formatted()) steps" } ?? "Enable Motion & Fitness to begin step tracking.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Current streak · \(stepGoalStreak) days")
                        .font(.headline)
                    Text("Last 7 days · \(weeklyStepTotal.formatted()) steps")
                        .font(.subheadline).foregroundStyle(.secondary)
                    ProgressView(value: min(Double(weeklyStepTotal) / Double(max(dailyStepGoal * 7, 1)), 1))
                        .tint(neon)
                    Text("Weekly target · \((dailyStepGoal * 7).formatted()) steps")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                VStack(alignment: .leading, spacing: 12) {
                    Text("WELLNESS CHECKLIST").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Water intake", systemImage: "drop.fill")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("\((waterIntakeMillilitres ?? 0).formatted()) ml logged")
                                .font(.headline.monospacedDigit())
                        }
                        ProgressView(
                            value: min(
                                Double(waterIntakeMillilitres ?? 0) / Double(max(waterGoalMillilitres, 1)),
                                1
                            )
                        )
                        .tint(.cyan)
                        HStack {
                            Button("−250 ml") { onAdjustWaterIntake(-250) }
                                .buttonStyle(.bordered)
                                .disabled((waterIntakeMillilitres ?? 0) < 250)
                            Spacer()
                            Button("+250 ml") { onAdjustWaterIntake(250) }
                                .buttonStyle(.borderedProminent)
                                .tint(neon)
                        }
                        Stepper(
                            "Daily target · \(waterGoalMillilitres.formatted()) ml",
                            value: Binding(
                                get: { waterGoalMillilitres },
                                set: { onUpdateWaterGoal($0) }
                            ),
                            in: 500...5_000,
                            step: 250
                        )
                        Text(
                            waterIntakeMillilitres == nil
                                ? "No water logged yet. Add each drink to track today's total."
                                : "\(waterIntakeStatus) \(Int((Double(waterIntakeMillilitres ?? 0) / Double(max(waterGoalMillilitres, 1)) * 100).rounded()))% of your adjustable target."
                        )
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        Text("Starting target only, not a medical prescription. Only drinks you log are counted.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("gativx-water-intake")
                    Toggle("Stretch or mobility", isOn: Binding(
                        get: { stretchCompleted },
                        set: { stretchCompleted = $0; onToggleStretch($0) }
                    ))
                    Toggle("Wind-down / sleep routine", isOn: Binding(
                        get: { sleepRoutineCompleted },
                        set: { sleepRoutineCompleted = $0; onToggleSleepRoutine($0) }
                    ))
                    Text("Stretch and wind-down are self-reported check-ins.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                Button("Open GATIVX Guru", action: onOpenGuru).buttonStyle(.bordered)
                GATIVXBrandSignatureView(isNight: isNight)
            }.padding(16)
        }
        .background(pageBackground.ignoresSafeArea())
        .onAppear(perform: onAppearLoad)
        .onChange(of: authenticatedUserID) { _, accountID in
            onAccountChanged(accountID)
        }
        .accessibilityIdentifier("gativx-missions-screen")
    }
}
