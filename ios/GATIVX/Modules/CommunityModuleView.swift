import SwiftUI

/// Module 13: Community presentation view.
struct CommunityModuleView: View {
    let pageBackground: Color
    let neon: Color

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "person.2.fill")
                .font(.system(size: 34, weight: .semibold)).foregroundStyle(neon)
            Text("Community")
                .font(.title2.weight(.bold))
            Text("Community services are not connected in this iOS build. No posts or member data are shown.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .accessibilityIdentifier("gativx-community-unavailable")
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(pageBackground.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-community-screen")
    }
}
