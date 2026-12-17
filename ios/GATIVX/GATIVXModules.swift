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
        case .media: "Media & Motivation"
        case .reports: "Reports & Insights"
        case .challenges: "Challenges & Events"
        case .settings: "Settings"
        case .about: "About GATIVX"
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
        case .journey: "See your starting point, milestones and progress towards Mission 75."
        case .workout: "Plan a session, record its type and review your movement history."
        case .health: "Understand health measurements and the source behind each value."
        case .nutrition: "Build a balanced vegetarian food log and daily nutrition routine."
        case .sleep: "Record sleep and wake times and build a consistent sleep routine."
        case .hydration: "Track daily water intake with a clear daily target."
        case .media: "Keep motivation, learning and movement inspiration together."
        case .reports: "Review trends and distinguish measured values from estimates."
        case .challenges: "Set personal challenges and track your commitment."
        case .settings: "Control app appearance, reminders and privacy preferences."
        case .about: "Product information, principles and Param IT Solutions attribution."
        }
    }
}

struct GATIVXModuleDestinationView: View {
    let module: GATIVXModule
    @AppStorage("gativx.module.hydration.ml") private var waterML = 0
    @AppStorage("gativx.module.nutrition.notes") private var foodNotes = ""
    @AppStorage("gativx.module.sleep.hours") private var sleepHours = 0.0
    @AppStorage("gativx.module.workout.minutes") private var workoutMinutes = 0
    @AppStorage("gativx.module.workout.type") private var workoutType = "Walking"
    @AppStorage("gativx.module.challenge.name") private var challengeName = "Walk consistently"
    @AppStorage("gativx.module.challenge.days") private var challengeDays = 7
    @AppStorage("gativx.module.settings.reminders") private var remindersEnabled = true
    @AppStorage("gativx.module.settings.appearance") private var appearance = "System"
    @State private var status = ""

    private let orange = Color(red: 0.96, green: 0.40, blue: 0.08)
    private let ink = Color(red: 0.07, green: 0.11, blue: 0.20)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                switch module {
                case .journey: journeyContent
                case .workout: workoutContent
                case .health: healthContent
                case .nutrition: nutritionContent
                case .sleep: sleepContent
                case .hydration: hydrationContent
                case .media: mediaContent
                case .reports: reportsContent
                case .challenges: challengesContent
                case .settings: settingsContent
                case .about: aboutContent
                }
                if !status.isEmpty {
                    Label(status, systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.green)
                        .accessibilityIdentifier("gativx-module-status")
                }
            }
            .padding(20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .accessibilityIdentifier("gativx-module-\(module.rawValue)")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: module.symbol).font(.system(size: 25, weight: .bold))
                    .foregroundStyle(orange).frame(width: 54, height: 54)
                    .background(orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 17))
                Spacer()
                Text("GATIVX").font(.caption.weight(.black)).tracking(1.5).foregroundStyle(orange)
            }
            Text(module.title).font(.largeTitle.bold()).foregroundStyle(ink)
            Text(module.purpose).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    private func metric(_ name: String, _ value: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold())
            Text(detail).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 13))
    }

    private var journeyContent: some View {
        VStack(spacing: 14) {
            section("Mission 75") {
                HStack(alignment: .firstTextBaseline) {
                    Text("Your journey is personal").font(.title3.bold())
                    Spacer()
                    Image(systemName: "flag.checkered").foregroundStyle(orange)
                }
                Text("Use your profile's current weight and target weight to understand progress. This screen does not invent a starting measurement.")
                    .font(.subheadline).foregroundStyle(.secondary)
                Label("Milestone review", systemImage: "calendar").font(.subheadline.weight(.semibold))
                Label("Habit consistency", systemImage: "repeat").font(.subheadline.weight(.semibold))
                Label("Next review: update your measurements in Profile", systemImage: "arrow.right.circle")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            section("Journey checkpoints") {
                ForEach(["Starting assessment", "Build a repeatable routine", "Review weekly progress", "Celebrate sustainable milestones"], id: \.self) { item in
                    Label(item, systemImage: "circle.dashed").font(.subheadline)
                }
            }
        }
    }

    private var workoutContent: some View {
        VStack(spacing: 14) {
            section("Record a workout") {
                Picker("Activity", selection: $workoutType) {
                    ForEach(["Walking", "Running", "Cycling", "Strength training", "Yoga", "Other"], id: \.self) { Text($0) }
                }
                Stepper("Duration: \(workoutMinutes) min", value: $workoutMinutes, in: 0...600, step: 5)
                Button("Save local workout") { status = "Workout entry saved on this device. Cloud workout history is not yet connected to this module." }
                    .buttonStyle(.borderedProminent).tint(orange)
            }
            section("Workout guidance") {
                Text("Warm up, choose a manageable intensity, and cool down. This planner entry is separate from verified Apple Health or GPS workout records.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private var healthContent: some View {
        VStack(spacing: 14) {
            section("Connected health data") {
                Label("Apple Health permissions and imported measurements are managed by the Health integration.", systemImage: "heart.fill")
                Text("Only show a value when its source, date and permission status are verified. No sample vital signs are displayed as if they were yours.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            section("Measurement guide") {
                ForEach(["Resting heart rate — requires a resting measurement", "Blood pressure — requires a supported recorded reading", "Weight — update in Profile", "Activity energy — label estimates separately from measured data"], id: \.self) { line in
                    Text("• " + line).font(.subheadline)
                }
            }
        }
    }

    private var nutritionContent: some View {
        VStack(spacing: 14) {
            section("Food journal") {
                Text("Record meals, ingredients and portion notes. This journal does not calculate nutrients without a verified food database.")
                    .font(.subheadline).foregroundStyle(.secondary)
                TextEditor(text: $foodNotes).frame(minHeight: 130)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.2)))
                Button("Save food notes") { status = "Food notes saved locally on this device." }
                    .buttonStyle(.borderedProminent).tint(orange)
            }
            section("Balanced plate reminder") {
                Label("Include a protein source", systemImage: "leaf")
                Label("Add vegetables or fruit", systemImage: "carrot")
                Label("Choose fibre-rich whole grains", systemImage: "wheat")
                Label("Keep portions and hydration consistent", systemImage: "scale.3d")
            }
        }
    }

    private var sleepContent: some View {
        VStack(spacing: 14) {
            section("Sleep journal") {
                Text("Hours slept last night").font(.subheadline).foregroundStyle(.secondary)
                Stepper(value: $sleepHours, in: 0...24, step: 0.5) {
                    Text(String(format: "%.1f hours", sleepHours)).font(.title2.bold())
                }
                Button("Save sleep note") { status = "Sleep duration saved locally. Apple Health sleep-stage sync is not connected here yet." }
                    .buttonStyle(.borderedProminent).tint(orange)
            }
            section("Wind-down routine") {
                ForEach(["Reduce screen use before bed", "Keep a consistent sleep and wake time", "Make the room dark and comfortable", "Avoid late heavy meals"], id: \.self) { Text("• " + $0).font(.subheadline) }
            }
        }
    }

    private var hydrationContent: some View {
        VStack(spacing: 14) {
            section("Today's water log") {
                Text("\(waterML.formatted()) ml").font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(orange)
                HStack {
                    ForEach([250, 500], id: \.self) { amount in
                        Button("+\(amount) ml") { waterML = min(20_000, waterML + amount); status = "Water entry saved locally." }
                            .buttonStyle(.borderedProminent).tint(orange)
                    }
                }
                Button("Undo last 250 ml") { waterML = max(0, waterML - 250); status = "Local total adjusted." }
                    .buttonStyle(.bordered)
                Text("This page's local journal is not yet connected to the shared Web Hub water total. It must not be treated as a synced record.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var mediaContent: some View {
        VStack(spacing: 14) {
            section("Motivation library") {
                Label("Daily intention — choose one meaningful action", systemImage: "sun.max")
                Label("Learning — short lessons on habits and consistency", systemImage: "book")
                Label("Movement — safe warm-up and technique resources", systemImage: "figure.walk")
                Text("External audio/video channels and YouTube links can be added after approved source links are configured.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var reportsContent: some View {
        VStack(spacing: 14) {
            section("Insights integrity") {
                Text("Reports should be calculated from dated, account-owned records—not sample values.")
                    .font(.subheadline).foregroundStyle(.secondary)
                ForEach(["Steps — Apple Health or Core Motion, source-labelled", "Distance — verified route or health record", "Active energy — measured or clearly marked estimate", "Sleep and hydration — show only synced records"], id: \.self) { Text("• " + $0).font(.subheadline) }
            }
            section("Report availability") {
                Text("Trend charts are withheld until this module is connected to the canonical account history. This avoids presenting incomplete data as a report.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var challengesContent: some View {
        VStack(spacing: 14) {
            section("Create a personal challenge") {
                TextField("Challenge name", text: $challengeName).textFieldStyle(.roundedBorder)
                Stepper("Duration: \(challengeDays) days", value: $challengeDays, in: 1...90)
                Button("Save challenge locally") { status = "Personal challenge saved on this device; community publishing is not connected." }
                    .buttonStyle(.borderedProminent).tint(orange)
            }
            section("Challenge principles") {
                Text("Set a realistic target, track completion honestly, and review progress without comparing unverified totals.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private var settingsContent: some View {
        VStack(spacing: 14) {
            section("Appearance") {
                Picker("Appearance", selection: $appearance) {
                    ForEach(["System", "Day", "Night"], id: \.self) { Text($0) }
                }.pickerStyle(.segmented)
                Text("This preference is stored for this module. It is not yet wired to the app-wide appearance setting.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            section("Reminders") {
                Toggle("Enable reminder preference", isOn: $remindersEnabled)
                Text("Notification scheduling and permission status are not configured by this preference alone.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            section("Account and privacy") {
                Text("Account security, new-device verification and account deletion must be handled by the authenticated account service—not local toggles.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private var aboutContent: some View {
        VStack(spacing: 14) {
            section("GATIVX") {
                Text("GOAL • ACTIVITY • TRACKING • INSIGHT • VITALITY • XCELLENCE")
                    .font(.headline).foregroundStyle(orange)
                Text("Move with Purpose. Build consistency through movement, insight and sustainable habits.")
                    .font(.subheadline)
                Text("A Product of Param IT Solutions, Belgaum™")
                    .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }
            section("Product principles") {
                Label("Account-owned data", systemImage: "person.crop.circle.badge.checkmark")
                Label("Transparent measurement sources", systemImage: "checkmark.seal")
                Label("No fabricated health values", systemImage: "hand.raised")
            }
        }
    }
}
