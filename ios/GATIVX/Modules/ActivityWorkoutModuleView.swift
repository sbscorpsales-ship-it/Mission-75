import SwiftUI

/// Module 5: Activity & Workout summary and launch view.
/// Live recording remains anchored in `MyActivityModuleView` and `ContentView`'s
/// Core Motion + GPSRouteRecorder + ActivitySessionStore safeguards.
struct ActivityWorkoutModuleView: View {
    let context: GATIVXModuleContext
    let onOpenActivityTab: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Live & saved sessions") {
                if context.sessionStarted != nil {
                    Label(
                        context.isSessionPaused ? "Activity paused in tracker" : "Live activity recording in progress",
                        systemImage: context.isSessionPaused ? "pause.circle.fill" : "record.circle.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(context.isSessionPaused ? .orange : .green)
                    Text("Core Motion steps: \(context.sessionSteps?.formatted() ?? "Waiting") · GPS fixes: \(context.routePointsCount) (\(String(format: "%.2f km", context.routeDistanceMeters / 1000)))")
                        .font(.subheadline).foregroundStyle(.secondary)
                } else if let latest = context.visibleActivityHistory.first {
                    Text("Latest saved: \(latest.activity)")
                        .font(.headline)
                    Text("\(latest.startedAt.formatted(date: .abbreviated, time: .shortened)) · \(latest.durationText)")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text("Steps: \(latest.steps?.formatted() ?? "Not recorded") · Core Motion distance: \(latest.motionDistanceMeters.map { String(format: "%.2f km", $0 / 1000) } ?? "Not recorded") · GPS route: \(latest.routePoints?.isEmpty == false ? String(format: "%.2f km", latest.gpsDistanceMeters / 1000) : "Not recorded")")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("No completed activities saved yet. Start a live Core Motion & GPS session from Activity.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Button("Open Activity Tracker", action: onOpenActivityTab)
                    .buttonStyle(.borderedProminent).tint(context.neon).foregroundStyle(.black)
            }

            GATIVXModuleSection(title: "Measurement integrity") {
                Text("GATIVX records steps via iPhone Core Motion and routes via GPS separately. Duration and distance are never invented or manually overridden here.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
