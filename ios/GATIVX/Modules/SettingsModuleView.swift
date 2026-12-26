import SwiftUI

/// Module 15: Settings presentation view.
/// Wired directly to `ContentView`'s app-wide `appearanceMode` and opt-in Core Motion tracking.
struct SettingsModuleView: View {
    let context: GATIVXModuleContext

    var body: some View {
        VStack(spacing: 14) {
            GATIVXModuleSection(title: "Appearance") {
                Picker("Appearance", selection: context.$appearanceMode) {
                    Text("System").tag("system")
                    Text("Day").tag("day")
                    Text("Night").tag("night")
                }
                .pickerStyle(.segmented)
                Text("Applies immediately across GATIVX Day and Night modes.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            GATIVXModuleSection(title: "Motion & Fitness") {
                Toggle("Enable daily iPhone step tracking", isOn: Binding(
                    get: { context.motionMonitoringEnabled },
                    set: { context.onToggleMotionMonitoring($0) }
                ))
                Text("Opt-in only. Core Motion totals are isolated per authenticated account.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            GATIVXModuleSection(title: "Privacy & isolation flow") {
                GATIVXExplainableVisual(
                    explanation: GATIVXVisualExplanation(
                        title: "Account & Household Data Isolation",
                        badge: "PRIVACY FLOW",
                        metricValue: "Account-Scoped",
                        summary: "Each authenticated GATIVX member owns separate local activity history, Guru answers, Guru voice chat, hydration logs, and motion scopes.",
                        details: [
                            "Opt-in hardware permissions: Motion & Fitness, Location (when starting a walk), Microphone/Speech (when tapping Speak to Guru).",
                            "No Contacts access and no hidden background tracking without consent."
                        ]
                    ),
                    accent: context.neon
                ) {
                    GATIVXFlowTimeline(
                        nodes: [
                            .init(id: "auth", step: "1", title: "Authenticated Account", subtitle: "Separate member scope on device", status: .completed),
                            .init(id: "sensor", step: "2", title: "Opt-In Sensors", subtitle: context.motionMonitoringEnabled ? "Core Motion enabled" : "Core Motion off until opted in", status: context.motionMonitoringEnabled ? .completed : .active),
                            .init(id: "sync", step: "3", title: "Encrypted Cloud Backup", subtitle: "Idempotent user-scoped sync", status: .completed)
                        ],
                        accent: context.neon
                    )
                }
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
