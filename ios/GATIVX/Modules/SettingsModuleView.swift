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

            GATIVXModuleSection(title: "Account and privacy") {
                Text("Account security, password recovery, and profile storage remain managed through your authenticated GATIVX account.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            GATIVXBrandSignatureView(isNight: context.isNight)
        }
    }
}
