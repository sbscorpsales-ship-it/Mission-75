import SwiftUI

/// Module 13: Community presentation view.
struct CommunityModuleView: View {
    let isNight: Bool
    let pageBackground: Color
    let neon: Color

    var body: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 20)
            Image(systemName: "person.2.fill")
                .font(.system(size: 34, weight: .semibold)).foregroundStyle(neon)
            Text("Community")
                .font(.title2.weight(.bold))
            Label("COMING SOON", systemImage: "clock.badge")
                .font(.caption.weight(.heavy)).tracking(1).foregroundStyle(neon)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(neon.opacity(0.12), in: Capsule())
                .accessibilityIdentifier("gativx-community-coming-soon")
            Text("Community is not connected in this build yet. Member posts, profiles and social activity are intentionally unavailable until the service is ready.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .accessibilityIdentifier("gativx-community-unavailable")
            Spacer(minLength: 20)
            GATIVXBrandSignatureView(isNight: isNight)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(pageBackground.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-community-screen")
    }
}
