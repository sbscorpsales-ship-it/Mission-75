import SwiftUI

/// Module 6: Health & Vitals presentation view.
/// Visual-first vitals rings and sensor provenance; tap any ring for full explanation.
struct HealthVitalsModuleView: View {
    let context: GATIVXModuleContext

    private var bmiValue: Double? {
        MotionFitnessMetrics.bmi(heightCentimetres: context.profileHeightCm, weightKilograms: context.profileWeightKg)
    }

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Visual health snapshot") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    vitalRingCard(
                        title: "Steps",
                        valueText: context.displayedDailySteps?.formatted() ?? "—",
                        progress: GATIVXRingProgress.fraction(value: context.displayedDailySteps, goal: max(context.dailyStepGoal, 1)),
                        tint: context.neon,
                        badge: "CORE MOTION",
                        summary: "Today's steps from \(context.displayedStepSource).",
                        details: ["Daily target: \(max(context.dailyStepGoal, 1).formatted()) steps.", "Never fabricated when Core Motion is off or unavailable."]
                    )
                    vitalRingCard(
                        title: "Active Min",
                        valueText: context.displayedExerciseMinutes.map { "\($0)m" } ?? "—",
                        progress: GATIVXRingProgress.fraction(value: context.displayedExerciseMinutes, goal: 30),
                        tint: .pink,
                        badge: "CADENCE",
                        summary: "Cadence-detected active minutes from Core Motion.",
                        details: ["Distance: \(context.displayedDailyDistanceKm.map { String(format: "%.2f km", $0) } ?? "Not measured")", "Floors ascended: \(context.liveMotionFloorsAscended.map(String.init) ?? "Not measured")"]
                    )
                    vitalRingCard(
                        title: "Est. Energy",
                        valueText: context.displayedActiveCaloriesKcal.map { "\($0)" } ?? "—",
                        progress: GATIVXRingProgress.fraction(value: context.displayedActiveCaloriesKcal, goal: 250),
                        tint: .orange,
                        badge: "ESTIMATE",
                        summary: "Estimated from measured Core Motion distance and your saved body weight; not a direct sensor reading.",
                        details: ["Requires a valid saved body weight in Profile.", "Heart rate: \(context.todayHeartRateBPM.map { "\($0) bpm" } ?? "Not measured (optional HealthKit only)")."]
                    )
                    vitalRingCard(
                        title: "BMI",
                        valueText: bmiValue.map { String(format: "%.1f", $0) } ?? "—",
                        progress: bmiValue.map { min(max($0 / 35.0, 0), 1) } ?? 0,
                        tint: .cyan,
                        badge: "PROFILE",
                        summary: "Calculated strictly from saved Profile height and weight.",
                        details: ["Height: \(context.profileHeightCm > 0 ? String(format: "%.0f cm", context.profileHeightCm) : "Not set")", "Weight: \(context.profileWeightKg > 0 ? String(format: "%.1f kg", context.profileWeightKg) : "Not set")"]
                    )
                }
            }

            GATIVXModuleSection(title: "Sensor provenance flow") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Measurement Standards",
                        badge: "HARDWARE ONLY",
                        metricValue: "0 Fake Values",
                        summary: "Only readings backed by Core Motion, verified Apple Health records, or saved Profile measurements are shown. Sample vital signs are never fabricated.",
                        details: [
                            "Steps & Floors: iPhone Core Motion pedometer / altimeter.",
                            "Heart rate: Available only when optional HealthKit heart-rate data is synced.",
                            "Unmeasured readings always display '—' or 'Not measured'."
                        ]
                    ),
                    accent: context.neon
                ) {
                    GATIVXFlowTimeline(
                        nodes: [
                            .init(id: "cm", step: "1", title: "Core Motion", subtitle: context.displayedDailySteps != nil ? "Live steps & floors active" : "Opt-in in Profile / Settings", status: context.displayedDailySteps != nil ? .completed : .pending),
                            .init(id: "hr", step: "2", title: "Heart Rate", subtitle: context.todayHeartRateBPM.map { "\($0) bpm synced" } ?? "Not connected (free-sideload)", status: context.todayHeartRateBPM != nil ? .completed : .unavailable),
                            .init(id: "bmi", step: "3", title: "Profile BMI", subtitle: bmiValue.map { String(format: "BMI %.1f", $0) } ?? "Add height & weight", status: bmiValue != nil ? .completed : .pending)
                        ],
                        accent: context.neon
                    )
                }
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }

    private func vitalRingCard(
        title: String,
        valueText: String,
        progress: Double,
        tint: Color,
        badge: String,
        summary: String,
        details: [String]
    ) -> some View {
        GATIVXExplainableVisual(
            explanation: GATIVXVisualExplanation(
                title: title,
                badge: badge,
                metricValue: valueText,
                summary: summary,
                details: details
            ),
            accent: tint
        ) {
            VStack(spacing: 8) {
                GATIVXProgressRing(
                    progress: progress,
                    tint: tint,
                    lineWidth: 8,
                    centerValue: valueText,
                    centerLabel: title.uppercased()
                )
                .frame(width: 78, height: 78)
            }
            .frame(maxWidth: .infinity)
            .padding(10)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
        }
    }
}
