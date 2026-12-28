import SwiftUI

/// Module 7: Nutrition & Diet presentation view.
/// Visual-first balanced plate rings and food journal; tap visuals for full Guru diet details.
struct NutritionDietModuleView: View {
    let context: GATIVXModuleContext
    @AppStorage("gativx.module.nutrition.notes") private var foodNotes = ""
    @State private var savedConfirmation = false

    private var activePreference: String {
        context.guruProfile.dietPreference == "Not set"
            ? context.profileFoodPreference
            : context.guruProfile.dietPreference
    }

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Balanced plate visual") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Personal Nutrition Plan (\(activePreference))",
                        badge: "GURU NUTRITION",
                        metricValue: activePreference,
                        summary: context.guruDailyPlan.nutrition,
                        details: [
                            "Protein guidance: \(context.guruDailyPlan.protein)",
                            "GATIVX does not invent calorie or macro counts without a verified food log.",
                            "Update your food preference anytime in Guru Mode or Profile."
                        ]
                    ),
                    accent: context.neon
                ) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().stroke(Color.green.opacity(0.25), lineWidth: 11)
                            Circle().trim(from: 0, to: 0.35)
                                .stroke(Color.green, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Circle().trim(from: 0.38, to: 0.68)
                                .stroke(context.neon, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Circle().trim(from: 0.71, to: 0.97)
                                .stroke(Color.cyan, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Text(activePreference.prefix(3).uppercased())
                                .font(.caption.weight(.black))
                        }
                        .frame(width: 78, height: 78)

                        VStack(alignment: .leading, spacing: 5) {
                            Label("Veg & Fruit · 35%", systemImage: "carrot")
                                .font(.caption.weight(.semibold)).foregroundStyle(.green)
                            Label("Protein · 30%", systemImage: "leaf")
                                .font(.caption.weight(.semibold)).foregroundStyle(context.neon)
                            Label("Whole Grains & Water", systemImage: "drop")
                                .font(.caption.weight(.semibold)).foregroundStyle(.cyan)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }

            GATIVXModuleSection(title: "Food journal") {
                Text("Record meals, ingredients and portion notes. GATIVX does not invent calorie or macro counts without a verified food log.")
                    .font(.caption).foregroundStyle(.secondary)
                TextEditor(text: $foodNotes).frame(minHeight: 120)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.2)))
                Button("Save food notes") { savedConfirmation = true }
                    .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
                if savedConfirmation {
                    Label("Food notes saved locally on this iPhone.", systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.green)
                        .accessibilityIdentifier("gativx-module-status")
                }
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
