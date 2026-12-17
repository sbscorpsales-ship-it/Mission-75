import SwiftUI

/// Module 16: About GATIVX presentation view.
struct AboutModuleView: View {
    let isNight: Bool
    private let orange = Color(red: 0.96, green: 0.40, blue: 0.08)

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "GATIVX") {
                GATIVXAcronymText(
                    fontSize: 10,
                    weight: .heavy,
                    tracking: 0.2,
                    minimumScaleFactor: 0.6,
                    baseColor: orange,
                    onDarkSurface: isNight
                )
                .accessibilityIdentifier("gativx-about-module-acronym")
                Text("Move with Purpose. Build consistency through movement, insight and sustainable habits.")
                    .font(.subheadline)
                Text("A Product of Param IT Solutions, Belgaum™")
                    .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }

            GATIVXModuleSection(title: "Product principles") {
                Label("Account-owned data", systemImage: "person.crop.circle.badge.checkmark")
                Label("Transparent measurement sources", systemImage: "checkmark.seal")
                Label("No fabricated health values", systemImage: "hand.raised")
            }
            GATIVXBrandSignatureView(isNight: isNight)
        }
    }
}
