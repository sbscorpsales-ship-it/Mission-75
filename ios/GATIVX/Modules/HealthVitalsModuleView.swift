import SwiftUI

/// Module 6: Health & Vitals presentation view.
/// Displays only verified Core Motion, optional HealthKit, and Profile-derived metrics.
struct HealthVitalsModuleView: View {
    let context: GATIVXModuleContext

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Today's measured & estimated readings") {
                vitalRow("Steps", value: context.displayedDailySteps?.formatted() ?? "Not measured", detail: context.displayedStepSource)
                vitalRow("Distance", value: context.displayedDailyDistanceKm.map { String(format: "%.2f km", $0) } ?? "Not measured", detail: "iPhone Core Motion / optional HealthKit")
                vitalRow("Cadence-based active minutes", value: context.displayedExerciseMinutes.map { "\($0) min" } ?? "Not measured", detail: "Cadence-detected active minutes from Core Motion")
                vitalRow("Distance/weight calorie estimate", value: context.displayedActiveCaloriesKcal.map { "\($0) kcal" } ?? "Unavailable", detail: "Estimated from measured distance and saved body weight; not a direct sensor reading")
                vitalRow("Floors ascended", value: context.liveMotionFloorsAscended.map(String.init) ?? "Not measured", detail: "iPhone Core Motion altimeter")
                vitalRow("Heart rate", value: context.todayHeartRateBPM.map { "\($0) bpm" } ?? "Not measured", detail: "Available only when optional HealthKit heart-rate data is synced")
                if let bmi = MotionFitnessMetrics.bmi(heightCentimetres: context.profileHeightCm, weightKilograms: context.profileWeightKg) {
                    vitalRow("BMI", value: String(format: "%.1f", bmi), detail: "Calculated from saved Profile height and weight")
                } else {
                    vitalRow("BMI", value: "Unavailable", detail: "Add height and weight in Profile")
                }
            }

            GATIVXModuleSection(title: "Measurement standards") {
                Text("Only readings backed by Core Motion, verified Apple Health records, or saved Profile measurements are shown. Sample vital signs are never fabricated.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }

    private func vitalRow(_ label: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label).font(.subheadline.weight(.semibold))
                Spacer()
                Text(value).font(.subheadline.weight(.bold).monospacedDigit())
            }
            Text(detail).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
