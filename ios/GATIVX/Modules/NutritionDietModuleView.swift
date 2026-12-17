import SwiftUI

/// Module 7: Nutrition & Diet presentation view.
struct NutritionDietModuleView: View {
    let context: GATIVXModuleContext
    @AppStorage("gativx.module.nutrition.notes") private var foodNotes = ""
    @State private var savedConfirmation = false

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Personal nutrition plan") {
                Text("Preference: \(context.guruProfile.dietPreference == "Not set" ? context.profileFoodPreference : context.guruProfile.dietPreference)")
                    .font(.subheadline.weight(.semibold))
                Text(context.guruDailyPlan.nutrition)
                    .font(.subheadline)
                Text("Protein guidance: " + context.guruDailyPlan.protein)
                    .font(.caption).foregroundStyle(.secondary)
            }

            GATIVXModuleSection(title: "Food journal") {
                Text("Record meals, ingredients and portion notes. GATIVX does not invent calorie or macro counts without a verified food log.")
                    .font(.subheadline).foregroundStyle(.secondary)
                TextEditor(text: $foodNotes).frame(minHeight: 130)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.2)))
                Button("Save food notes") { savedConfirmation = true }
                    .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
                if savedConfirmation {
                    Label("Food notes saved locally on this iPhone.", systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.green)
                        .accessibilityIdentifier("gativx-module-status")
                }
            }

            GATIVXModuleSection(title: "Balanced plate reminder") {
                Label("Include a protein source", systemImage: "leaf")
                Label("Add vegetables or fruit", systemImage: "carrot")
                Label("Choose fibre-rich whole grains", systemImage: "wheat")
                Label("Keep portions and hydration consistent", systemImage: "scale.3d")
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
