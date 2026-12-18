import SwiftUI

/// Module 10: Media / Motivation / Songs presentation view.
/// Visual-first movement pathway flow; tap visual for guidance details.
struct MediaMotivationModuleView: View {
    let context: GATIVXModuleContext

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Guided movement pathway") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Curated Guided Movement",
                        badge: "INSTRUCTOR LINKS",
                        metricValue: context.guruDailyPlan.recommendedResource.title,
                        summary: "Guru selects a direct instructor destination matched to your goal and safety notes—no generic search pages.",
                        details: [
                            "Instructor: \(context.guruDailyPlan.recommendedResource.instructor)",
                            "Detail: \(context.guruDailyPlan.recommendedResource.detail)",
                            "Curated audio & movement playlists remain opt-in external links."
                        ]
                    ),
                    accent: context.neon
                ) {
                    GATIVXFlowTimeline(
                        nodes: [
                            .init(id: "intent", step: "1", title: "Daily Intention", subtitle: "Choose one meaningful action", status: .completed),
                            .init(id: "lesson", step: "2", title: context.guruDailyPlan.recommendedResource.title, subtitle: context.guruDailyPlan.recommendedResource.instructor, status: .active),
                            .init(id: "move", step: "3", title: "Move at Your Pace", subtitle: "Stop if pain or dizziness occurs", status: .pending)
                        ],
                        accent: context.neon
                    )
                }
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
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
