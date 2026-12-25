import SwiftUI

/// Module 4: My Goals & Missions presentation view.
/// Visual-first step/weekly/hydration rings with on-demand explanations,
/// wired to `DailyWaterIntakeStore` and Supabase water synchronization in `ContentView`.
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
    @Binding var missionProfile: GATIVXMissionProfile
    let missionProfileStatus: String
    let onSaveManualMissionWeight: (String) -> Void
    let onRefreshMissionWeight: () -> Void
    @State private var manualWeightDraft = ""
    @State private var startingWeightDraft = ""
    @State private var targetWeightDraft = ""
    @FocusState private var focusedWeightField: WeightInput?
    private enum WeightInput: Hashable { case starting, target, manual }
    let onBeginWalkingMission: () -> Void
    let onAdjustWaterIntake: (Int) -> Void
    let onUpdateWaterGoal: (Int) -> Void
    let onToggleStretch: (Bool) -> Void
    let onToggleSleepRoutine: (Bool) -> Void
    let onOpenGuru: () -> Void
    let onAppearLoad: () -> Void
    let onAccountChanged: (String?) -> Void

    private var weeklyProgress: Double {
        min(Double(weeklyStepTotal) / Double(max(dailyStepGoal * 7, 1)), 1)
    }

    private var hydrationProgress: Double {
        min(Double(waterIntakeMillilitres ?? 0) / Double(max(waterGoalMillilitres, 1)), 1)
    }

    private func commitWeightDraft(_ field: WeightInput) {
        let draft = field == .starting ? startingWeightDraft : targetWeightDraft
        guard let value = Double(draft), value.isFinite, (20...500).contains(value) else {
            if field == .starting {
                startingWeightDraft = missionProfile.startingWeightKg.map { String(format: "%.1f", $0) } ?? ""
            } else {
                targetWeightDraft = missionProfile.targetWeightKg.map { String(format: "%.1f", $0) } ?? ""
            }
            return
        }
        if field == .starting { missionProfile.startingWeightKg = value }
        else { missionProfile.targetWeightKg = value }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Missions").font(.largeTitle.weight(.bold))
                VStack(alignment: .leading, spacing: 10) {
                    Text("YOUR ACTIVE MISSION").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    Picker("Mission codename", selection: $missionProfile.codename) {
                        ForEach(GATIVXMissionProfile.codenames, id: \.self) { Text($0).tag($0) }
                    }.accessibilityIdentifier("gativx-mission-codename-picker")
                    TextField("Custom mission title (optional)", text: $missionProfile.customTitle)
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("gativx-mission-custom-title")
                    HStack(spacing: 12) {
                        GATIVXProgressRing(progress: Double(missionProfile.weightProgressPercent) / 100, tint: neon, lineWidth: 8,
                            centerValue: "\(missionProfile.weightProgressPercent)%", centerLabel: "WEIGHT").frame(width: 76, height: 76)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(missionProfile.latestWeightKg.map { String(format: "%.1f kg", $0) } ?? "No log yet").font(.headline)
                            Text("Measured weight progress").font(.caption).foregroundStyle(.secondary)
                            Button("Refresh from Apple Health", action: onRefreshMissionWeight).font(.caption.weight(.semibold))
                        }
                    }
                    HStack {
                        TextField("Starting kg", text: $startingWeightDraft)
                        .keyboardType(.decimalPad)
                        .focused($focusedWeightField, equals: .starting)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-mission-starting-weight")
                        TextField("Target kg", text: $targetWeightDraft)
                        .keyboardType(.decimalPad)
                        .focused($focusedWeightField, equals: .target)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-mission-target-weight")
                    }
                    HStack {
                        TextField("Manual weight (kg)", text: $manualWeightDraft)
                            .keyboardType(.decimalPad)
                            .focused($focusedWeightField, equals: .manual)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("gativx-mission-manual-weight")
                        Button("Log weight") {
                            guard let value = Double(manualWeightDraft), value.isFinite, (20...500).contains(value) else { return }
                            onSaveManualMissionWeight(String(value))
                            focusedWeightField = nil
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(neon)
                        .disabled(!(Double(manualWeightDraft).map { $0.isFinite && (20...500).contains($0) } ?? false))
                        .accessibilityIdentifier("gativx-mission-log-weight")
                    }
                    if !missionProfileStatus.isEmpty { Text(missionProfileStatus).font(.caption).foregroundStyle(.secondary) }
                }.padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                VStack(alignment: .leading, spacing: 10) {
                    Text("TODAY · CONSISTENCY").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    Text("A little progress, every day.").font(.title2.weight(.bold))
                    Text("Build consistency with small, achievable steps.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button("Begin walking mission", action: onBeginWalkingMission)
                        .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                VStack(alignment: .leading, spacing: 12) {
                    Text("DAILY STEP MISSION").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    GATIVXExplainableVisual(
                        explanation: GATIVXVisualExplanation(
                            title: "Daily & Weekly Step Missions",
                            badge: "CORE MOTION",
                            metricValue: displayedDailySteps.map { "\($0.formatted()) steps" } ?? "Waiting",
                            summary: displayedDailySteps.map { "\($0.formatted()) of \(max(dailyStepGoal, 1).formatted()) steps today." } ?? "Enable Motion & Fitness to begin step tracking.",
                            details: [
                                "Current streak: \(stepGoalStreak) days",
                                "Last 7 days total: \(weeklyStepTotal.formatted()) steps",
                                "Weekly target: \((dailyStepGoal * 7).formatted()) steps"
                            ]
                        ),
                        accent: neon
                    ) {
                        HStack(spacing: 14) {
                            GATIVXProgressRing(
                                progress: stepProgress,
                                tint: neon,
                                lineWidth: 9,
                                centerValue: "\(Int((stepProgress * 100).rounded()))%",
                                centerLabel: "TODAY"
                            )
                            .frame(width: 76, height: 76)
                            GATIVXProgressRing(
                                progress: weeklyProgress,
                                tint: .green,
                                lineWidth: 9,
                                centerValue: "\(stepGoalStreak)d",
                                centerLabel: "STREAK"
                            )
                            .frame(width: 76, height: 76)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(displayedDailySteps.map { "\($0.formatted()) / \(max(dailyStepGoal, 1).formatted())" } ?? "Awaiting sensor")
                                    .font(.subheadline.weight(.bold))
                                Text("7-day · \(weeklyStepTotal.formatted()) steps")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    ProgressView(value: stepProgress).tint(neon)
                    ProgressView(value: weeklyProgress).tint(neon)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                VStack(alignment: .leading, spacing: 12) {
                    Text("WELLNESS CHECKLIST").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 10) {
                        GATIVXExplainableVisual(
                            explanation: GATIVXVisualExplanation(
                                title: "Daily Hydration (ml)",
                                badge: "ACCOUNT-SCOPED LOG",
                                metricValue: "\((waterIntakeMillilitres ?? 0).formatted()) ml",
                                summary: waterIntakeMillilitres == nil
                                    ? "No water logged yet. Add each drink to track today's total."
                                    : "\(waterIntakeStatus) \(Int((Double(waterIntakeMillilitres ?? 0) / Double(max(waterGoalMillilitres, 1)) * 100).rounded()))% of your adjustable target.",
                                details: [
                                    "Daily target: \(waterGoalMillilitres.formatted()) ml",
                                    "Starting target only, not a medical prescription. Only drinks you log are counted."
                                ]
                            ),
                            accent: .cyan
                        ) {
                            HStack(spacing: 14) {
                                GATIVXProgressRing(
                                    progress: hydrationProgress,
                                    tint: .cyan,
                                    lineWidth: 8,
                                    centerValue: "\(waterIntakeMillilitres ?? 0)",
                                    centerLabel: "ML"
                                )
                                .frame(width: 70, height: 70)
                                VStack(alignment: .leading, spacing: 4) {
                                    Label("Water intake", systemImage: "drop.fill")
                                        .font(.subheadline.weight(.semibold))
                                    Text("\((waterIntakeMillilitres ?? 0).formatted()) ml logged")
                                        .font(.headline.monospacedDigit())
                                }
                                Spacer(minLength: 0)
                            }
                        }
                        ProgressView(value: hydrationProgress).tint(.cyan)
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
        .onAppear {
            if manualWeightDraft.isEmpty {
                manualWeightDraft = missionProfile.latestWeightKg.map { String(format: "%.1f", $0) } ?? ""
            }
            startingWeightDraft = missionProfile.startingWeightKg.map { String(format: "%.1f", $0) } ?? ""
            targetWeightDraft = missionProfile.targetWeightKg.map { String(format: "%.1f", $0) } ?? ""
            onAppearLoad()
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focusedWeightField = nil }
                    .accessibilityIdentifier("gativx-mission-keyboard-done")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: focusedWeightField) { oldField, newField in
            if let oldField, oldField != newField, oldField != .manual {
                commitWeightDraft(oldField)
            }
        }
        .onChange(of: missionProfile.startingWeightKg) { _, value in
            if focusedWeightField != .starting {
                startingWeightDraft = value.map { String(format: "%.1f", $0) } ?? ""
            }
        }
        .onChange(of: missionProfile.targetWeightKg) { _, value in
            if focusedWeightField != .target {
                targetWeightDraft = value.map { String(format: "%.1f", $0) } ?? ""
            }
        }
        .onChange(of: missionProfile.latestWeightKg) { _, value in
            if focusedWeightField != .manual {
                manualWeightDraft = value.map { String(format: "%.1f", $0) } ?? ""
            }
        }
        .onChange(of: authenticatedUserID) { _, accountID in
            onAccountChanged(accountID)
        }
        .accessibilityIdentifier("gativx-missions-screen")
    }
}
