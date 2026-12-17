import SwiftUI

/// Module 10: Media / Motivation / Songs presentation view.
struct MediaMotivationModuleView: View {
    let context: GATIVXModuleContext

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Recommended for your goal") {
                Link(destination: URL(string: context.guruDailyPlan.recommendedResource.url)!) {
                    Label(context.guruDailyPlan.recommendedResource.title, systemImage: "play.rectangle.fill")
                        .font(.subheadline.weight(.semibold))
                }
                Text(context.guruDailyPlan.recommendedResource.instructor + " · " + context.guruDailyPlan.recommendedResource.detail)
                    .font(.caption).foregroundStyle(.secondary)
            }

            GATIVXModuleSection(title: "Curated movement & motivation") {
                ForEach(GATIVXGuruGuidance.resources(for: context.guruProfile.currentConcern)) { resource in
                    Link(destination: URL(string: resource.url)!) {
                        VStack(alignment: .leading, spacing: 3) {
                            Label(resource.title, systemImage: "play.rectangle.fill")
                                .font(.subheadline.weight(.semibold))
                            Text(resource.instructor + " · " + resource.detail)
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            GATIVXModuleSection(title: "Motivation & songs") {
                Label("Daily intention — choose one meaningful action", systemImage: "sun.max")
                Label("Movement playlists — curated audio links remain opt-in external destinations", systemImage: "music.note")
                    .font(.subheadline)
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
