import SwiftUI

enum GATIVXModule: String, Identifiable, CaseIterable {
    case journey, workout, health, nutrition, sleep, hydration, media, reports, challenges, settings, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .journey: "My Journey"
        case .workout: "Activity & Workout"
        case .health: "Health & Vitals"
        case .nutrition: "Nutrition & Diet"
        case .sleep: "Sleep"
        case .hydration: "Hydration"
        case .media: "Media / Motivation / Songs"
        case .reports: "Reports & Insights"
        case .challenges: "Challenges & Events"
        case .settings: "Settings"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .journey: "point.topleft.down.to.point.bottomright.curvepath"
        case .workout: "figure.run"
        case .health: "heart.text.square"
        case .nutrition: "carrot"
        case .sleep: "moon.zzz"
        case .hydration: "drop"
        case .media: "play.rectangle"
        case .reports: "chart.xyaxis.line"
        case .challenges: "trophy"
        case .settings: "gearshape"
        case .about: "info.circle"
        }
    }

    var purpose: String {
        switch self {
        case .journey: "See your starting point, milestones and progress toward your personal goal."
        case .workout: "Review measured activity sessions and jump into live Core Motion & GPS tracking."
        case .health: "Inspect health measurements and the sensor or HealthKit source behind each value."
        case .nutrition: "Build a balanced food journal and align daily meals with your Guru plan."
        case .sleep: "Track your self-reported wind-down check-in and build a steady sleep routine."
        case .hydration: "Log daily water intake in your account-scoped store with a clear adjustable target."
        case .media: "Keep motivation, learning and curated instructor sessions together."
        case .reports: "Review trends and distinguish measured sensor values from estimates."
        case .challenges: "Set personal challenges and track your consistency honestly."
        case .settings: "Control app appearance, opt-in Core Motion tracking and privacy preferences."
        case .about: "Product information, principles and Param IT Solutions attribution."
        }
    }
}

enum GATIVXDrawerDestination: Equatable {
    case tab(Int)
    case guru
    case module(GATIVXModule)
}

struct GATIVXModuleItem: Identifiable {
    let id: Int
    let title: String
    let symbol: String
    let accessibilityID: String
    let destination: GATIVXDrawerDestination
}

struct GATIVXModuleContext {
    let isNight: Bool
    let neon: Color
    let greeting: String
    let profileName: String
    let profileHeightCm: Double
    let profileWeightKg: Double
    let profileStartingWeightKg: Double
    let effectiveWeightGoalKg: Double?
    let weightGoalProgress: Double?
    let profileFoodPreference: String
    let guruProfile: GATIVXGuruProfile
    let activeGuruJourney: GATIVXGoalJourney?
    let guruDailyPlan: GATIVXGuruDailyPlan
    let dailyStepGoal: Int
    let displayedDailySteps: Int?
    let displayedDailyDistanceKm: Double?
    let displayedActiveCaloriesKcal: Int?
    let activeCaloriesExplanation: String
    let displayedExerciseMinutes: Int?
    let liveMotionFloorsAscended: Int?
    let todayHeartRateBPM: Int?
    let displayedStepSource: String
    let stepGoalStreak: Int
    let weeklyStepTotal: Int
    let importedArchiveDayCount: Int
    let visibleActivityHistory: [ActivitySessionRecord]
    let sessionStarted: Date?
    let sessionSteps: Int?
    let isSessionPaused: Bool
    let routePointsCount: Int
    let routeDistanceMeters: Double
    let waterIntakeMillilitres: Int?
    @Binding var waterGoalMillilitres: Int
    let waterIntakeStatus: String
    @Binding var sleepRoutineCompleted: Bool
    @Binding var appearanceMode: String
    let motionMonitoringEnabled: Bool
    let onToggleMotionMonitoring: (Bool) -> Void
    let onAdjustWaterIntake: (Int) -> Void
    let onUpdateWaterGoal: (Int) -> Void
    let onToggleSleepRoutine: (Bool) -> Void
    let onOpenTab: (Int) -> Void
    let onOpenGuru: () -> Void
}

struct GATIVXModuleHeader: View {
    let module: GATIVXModule
    private let orange = Color(red: 0.96, green: 0.40, blue: 0.08)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: module.symbol).font(.system(size: 25, weight: .bold))
                    .foregroundStyle(orange).frame(width: 54, height: 54)
                    .background(orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 17))
                Spacer()
                Text("GATIVX").font(.caption.weight(.black)).tracking(1.5).foregroundStyle(orange)
            }
            Text(module.title).font(.largeTitle.bold()).foregroundStyle(.primary)
            Text(module.purpose).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22))
    }
}

struct GATIVXModuleSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct GATIVXModuleDestinationView: View {
    let module: GATIVXModule
    let context: GATIVXModuleContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                GATIVXModuleHeader(module: module)
                switch module {
                case .journey:
                    MyJourneyModuleView(context: context) {
                        dismiss()
                        context.onOpenGuru()
                    }
                case .workout:
                    ActivityWorkoutModuleView(context: context) {
                        dismiss()
                        context.onOpenTab(1)
                    }
                case .health:
                    HealthVitalsModuleView(context: context)
                case .nutrition:
                    NutritionDietModuleView(context: context)
                case .sleep:
                    SleepModuleView(context: context)
                case .hydration:
                    HydrationModuleView(context: context)
                case .media:
                    MediaMotivationModuleView(context: context)
                case .reports:
                    ReportsInsightsModuleView(context: context)
                case .challenges:
                    ChallengesEventsModuleView(context: context)
                case .settings:
                    SettingsModuleView(context: context)
                case .about:
                    AboutModuleView(isNight: context.isNight)
                }
            }
            .padding(20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .accessibilityIdentifier("gativx-module-\(module.rawValue)")
    }
}

struct GATIVXModuleDrawer: View {
    @Binding var selectedTab: Int
    @Binding var selectedModule: GATIVXModule?
    @Binding var isPresented: Bool
    let isGuruPresented: Bool

    private let items = [
        GATIVXModuleItem(id: 0, title: "Dashboard", symbol: "house.fill", accessibilityID: "gativx-menu-home", destination: .tab(0)),
        GATIVXModuleItem(id: 1, title: "My Activity", symbol: "figure.walk", accessibilityID: "gativx-menu-activity", destination: .tab(1)),
        GATIVXModuleItem(id: 2, title: "My Journey", symbol: "point.topleft.down.to.point.bottomright.curvepath", accessibilityID: "gativx-menu-my journey", destination: .module(.journey)),
        GATIVXModuleItem(id: 3, title: "My Goals & Missions", symbol: "target", accessibilityID: "gativx-menu-missions", destination: .tab(2)),
        GATIVXModuleItem(id: 4, title: "Activity & Workout", symbol: "figure.run", accessibilityID: "gativx-menu-activity & workout", destination: .module(.workout)),
        GATIVXModuleItem(id: 5, title: "Health & Vitals", symbol: "heart.text.square", accessibilityID: "gativx-menu-health & vitals", destination: .module(.health)),
        GATIVXModuleItem(id: 6, title: "Nutrition & Diet", symbol: "carrot", accessibilityID: "gativx-menu-nutrition & diet", destination: .module(.nutrition)),
        GATIVXModuleItem(id: 7, title: "Sleep", symbol: "moon.zzz", accessibilityID: "gativx-menu-sleep", destination: .module(.sleep)),
        GATIVXModuleItem(id: 8, title: "Hydration", symbol: "drop", accessibilityID: "gativx-menu-hydration", destination: .module(.hydration)),
        GATIVXModuleItem(id: 9, title: "Media / Motivation / Songs", symbol: "play.rectangle", accessibilityID: "gativx-menu-media", destination: .module(.media)),
        GATIVXModuleItem(id: 10, title: "Guru Mode", symbol: "sparkles", accessibilityID: "gativx-menu-guru mode", destination: .guru),
        GATIVXModuleItem(id: 11, title: "Reports & Insights", symbol: "chart.xyaxis.line", accessibilityID: "gativx-menu-reports & insights", destination: .module(.reports)),
        GATIVXModuleItem(id: 12, title: "Community", symbol: "person.2.fill", accessibilityID: "gativx-menu-community", destination: .tab(3)),
        GATIVXModuleItem(id: 13, title: "Challenges & Events", symbol: "trophy", accessibilityID: "gativx-menu-challenges & events", destination: .module(.challenges)),
        GATIVXModuleItem(id: 14, title: "Settings", symbol: "gearshape", accessibilityID: "gativx-menu-settings", destination: .module(.settings)),
        GATIVXModuleItem(id: 15, title: "About", symbol: "info.circle", accessibilityID: "gativx-menu-about", destination: .module(.about))
    ]

    private let orange = Color(red: 0.953, green: 0.420, blue: 0.086)
    private let navy = Color(red: 0.04, green: 0.10, blue: 0.23)

    private func isItemActive(_ item: GATIVXModuleItem) -> Bool {
        if let activeModule = selectedModule {
            return item.destination == .module(activeModule)
        }
        if isGuruPresented {
            return item.destination == .guru
        }
        return item.destination == .tab(selectedTab)
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Color.black.opacity(0.48)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close() }

                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 12) {
                        Image("GATIVXLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("GATIVX").font(.title3.weight(.black))
                            Text("Move with Purpose")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.72))
                        }
                        Spacer(minLength: 4)
                        Button(action: close) {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(.white.opacity(0.12), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close GATIVX menu")
                        .accessibilityIdentifier("gativx-menu-close")
                    }

                    Rectangle().fill(.white.opacity(0.16)).frame(height: 1)

                    Text("YOUR MODULES")
                        .font(.caption.weight(.heavy))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.62))

                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(items) { item in
                                let active = isItemActive(item)
                                Button {
                                    withAnimation(.easeInOut(duration: 0.22)) {
                                        switch item.destination {
                                        case .tab(let tab):
                                            selectedModule = nil
                                            selectedTab = tab
                                        case .guru:
                                            selectedModule = nil
                                            selectedTab = 0
                                            NotificationCenter.default.post(name: .gativxOpenGuru, object: nil)
                                        case .module(let module):
                                            selectedModule = module
                                        }
                                        isPresented = false
                                    }
                                } label: {
                                    HStack(spacing: 14) {
                                        Image(systemName: item.symbol)
                                            .font(.system(size: 17, weight: .semibold))
                                            .frame(width: 24)
                                        Text(item.title).font(.body.weight(.semibold))
                                        Spacer()
                                        if active {
                                            Circle().fill(orange).frame(width: 7, height: 7)
                                        }
                                    }
                                    .foregroundStyle(active ? .white : .white.opacity(0.78))
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 13)
                                    .background(
                                        active ? orange.opacity(0.24) : .white.opacity(0.055),
                                        in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .stroke(active ? orange.opacity(0.7) : .white.opacity(0.08), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier(item.accessibilityID)
                            }
                        }
                    }

                    Spacer(minLength: 12)
                    VStack(alignment: .leading, spacing: 6) {
                        GATIVXAcronymText(
                            fontSize: 8,
                            weight: .heavy,
                            tracking: 0.2,
                            minimumScaleFactor: 0.65,
                            baseColor: .white.opacity(0.9),
                            onDarkSurface: true
                        )
                        .accessibilityIdentifier("gativx-drawer-acronym")
                        Text("Param IT Solutions™, Belgaum")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                    .padding(.top, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.16)).frame(height: 1) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 30)
                .padding(.bottom, 26)
                .frame(width: min(geometry.size.width * 0.82, 320))
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .background(navy)
                .overlay(alignment: .trailing) { Rectangle().fill(orange).frame(width: 2) }
                .shadow(color: .black.opacity(0.3), radius: 22, x: 8)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("gativx-module-drawer")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }

    private func close() {
        withAnimation(.easeInOut(duration: 0.22)) { isPresented = false }
    }
}
