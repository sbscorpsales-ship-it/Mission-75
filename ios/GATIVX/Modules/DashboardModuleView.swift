import SwiftUI
import UIKit

/// Module 1: Dashboard (`Home`) presentation view.
/// Receives measured Core Motion, optional HealthKit, and GPS-recorder state
/// from `ContentView` without owning or duplicating hardware/cloud state.
struct DashboardModuleView: View {
    let isNight: Bool
    let pageBackground: Color
    let cardBackground: Color
    let neon: Color
    let brandOrange: Color
    let greeting: String
    let profilePhotoData: Data?
    let profileName: String
    let profileGender: String
    let profileHeightCentimetres: Double
    let profileWeightKilograms: Double
    let effectiveWeightGoalKg: Double?
    let weightGoalProgress: Double?
    let guruGoal: String
    let missionCodename: String
    let missionDisplayTitle: String
    let missionWeightKg: Double?
    let missionWeightProgress: Double
    let guruPurpose: String
    let dailyStepGoal: Int
    let displayedDailySteps: Int?
    let lastStepSync: Date?
    let stepSourceBreakdown: String
    let displayedDailyDistanceKm: Double?
    let displayedActiveCaloriesKcal: Int?
    let displayedExerciseMinutes: Int?
    let todayAverageHeartRateBPM: Int?
    let isAppleHealthConnected: Bool
    let liveMotionFloorsAscended: Int?
    let activeEnergyGoalKcal: Int
    let heartPointsGoal: Int
    let motionMonitoringEnabled: Bool
    let stepProgress: Double
    let sessionStarted: Date?
    let routeHasUnreadableDraft: Bool
    let routeRecoveredStartedAt: Date?
    let visibleActivityHistory: [ActivitySessionRecord]
    let historyStatus: String
    let onOpenMenu: () -> Void
    let onOpenNotifications: () -> Void
    let onOpenProfile: () -> Void
    let onOpenActivity: () -> Void
    let onOpenGuru: () -> Void
    @State private var activeVisualExplanation: GATIVXVisualExplanation?

    var body: some View {
        GeometryReader { geometry in
            homeDashboardContent(width: geometry.size.width, height: geometry.size.height)
        }
        .accessibilityIdentifier("gativx-home-dashboard")
        .sheet(item: $activeVisualExplanation) { explanation in
            GATIVXVisualExplanationSheet(explanation: explanation, accent: neon)
        }
    }

    private func homeDashboardContent(width: CGFloat, height: CGFloat) -> some View {
        let horizontalInset = min(max(width * 0.035, 12), 18)
        let contentWidth = max(width - horizontalInset * 2, 0)
        let titleWidth = max(contentWidth - 34 - 34 - 32 - 36 - 24 - 40, 72)
        let heroHeight = min(max(width * 0.40, 148), 166)
        let spacing: CGFloat = height < 780 ? 12 : 15

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: spacing) {
                dashboardHeader(width: width, titleWidth: titleWidth, heroHeight: heroHeight)
                memberMissionBanner
                dailyStepCounterCard(width: width)
                wellnessMeters
                heartRateTelemetryCard
                todayMissionCard
                todayActivityCard
                activityTrackerCard
                guruEntryCard
                myJourneyCard
                guidedWellnessCard
                GATIVXBrandSignatureView(isNight: isNight)
            }
            .padding(.horizontal, horizontalInset)
            .padding(.top, 10)
            .padding(.bottom, 24)
            .frame(width: width, alignment: .leading)
        }
        .safeAreaPadding(.bottom, 112)
        .background(pageBackground.ignoresSafeArea())
        .accessibilityIdentifier("gativx-home-dashboard")
        .sheet(item: $activeVisualExplanation) { explanation in
            GATIVXVisualExplanationSheet(explanation: explanation, accent: neon)
        }
    }

    private func dashboardHeader(width: CGFloat, titleWidth: CGFloat, heroHeight: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            GATIVXMountainBackdrop(isNight: isNight)
                .frame(maxWidth: .infinity)
                .frame(height: heroHeight)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    Button(action: onOpenMenu) {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open GATIVX menu")
                    .accessibilityIdentifier("gativx-header-menu")
                    Image("GATIVXLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .accessibilityLabel("Approved GATIVX master logo")
                    VStack(alignment: .leading, spacing: 1) {
                        Text("GATIVX™")
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .tracking(-0.7)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                        Text("YOUR GOAL. YOUR PURPOSE. YOUR GATI.")
                            .font(.system(size: 6.5, weight: .heavy))
                            .tracking(0.45)
                            .lineLimit(1)
                            .minimumScaleFactor(0.45)
                    }
                    .frame(width: titleWidth, alignment: .leading)
                    .clipped()
                    Button(action: onOpenNotifications) {
                        Image(systemName: "chart.bar")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Daily summary")
                    .accessibilityIdentifier("gativx-header-daily-summary")
                    Button(action: onOpenProfile) {
                        Group {
                            if let data = profilePhotoData, let image = UIImage(data: data) {
                                Image(uiImage: image).resizable().scaledToFill()
                            } else {
                                Image(systemName: "person.crop.circle.fill").resizable().scaledToFit().padding(3)
                            }
                        }
                        .frame(width: 32, height: 32)
                        .foregroundStyle(.white)
                        .clipShape(Circle())
                        .padding(2)
                        .overlay(Circle().stroke(neon, lineWidth: 1.8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open member profile")
                    .accessibilityIdentifier("gativx-header-profile")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 5) {
                    Text(greeting + " 👋")
                        .font(.system(size: min(max(width * 0.055, 20), 23), weight: .bold, design: .rounded))
                    Text("Every step moves you closer to your purpose.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .foregroundStyle(.white)
            .padding(13)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-dashboard-header")
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var memberMissionBanner: some View {
        let mission = guruGoal.trimmingCharacters(in: .whitespacesAndNewlines)
        let member = profileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let variant = GATIVXHeroBannerVariant.fromProfileGender(profileGender)
        let heroSymbol: String = {
            switch variant {
            case .male: return "figure.hiking"
            case .female: return "figure.run"
            case .couple: return "figure.2.walk"
            }
        }()
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Text("GX")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                Text("GATIVX™")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .tracking(1)
            }
            .foregroundStyle(.white)
            Text(member.isEmpty ? "YOUR PERSONAL MISSION" : "\(member)’s Mission")
                .font(.caption.weight(.heavy))
                .tracking(0.8)
                .foregroundStyle(.white.opacity(0.96))
            Text(mission.isEmpty ? missionCodename : mission)
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("gativx-member-mission-title")
            if missionDisplayTitle != missionCodename {
                Text(missionDisplayTitle).font(.subheadline.weight(.bold)).foregroundStyle(.white.opacity(0.95))
            }
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(.white.opacity(0.25), lineWidth: 5)
                    Circle().trim(from: 0, to: min(max(missionWeightProgress, 0), 1))
                        .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                    Text("\(Int((missionWeightProgress * 100).rounded()))%").font(.system(size: 11, weight: .black, design: .rounded)).foregroundStyle(.white)
                }.frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(missionWeightKg.map { String(format: "%.1f kg", $0) } ?? "No log yet").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                    Text(missionWeightKg == nil ? "Add a measured weight to begin" : "Measured weight progress").font(.caption2).foregroundStyle(.white.opacity(0.9))
                }
            }
            Text("My journey to a fitter, stronger & healthier me")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.94))
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 148, alignment: .leading)
        .background(Color(red: 0.039, green: 0.102, blue: 0.227), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(red: 0.773, green: 0.631, blue: 0.420).opacity(0.85), lineWidth: 1))
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: heroSymbol)
                .font(.system(size: 70, weight: .black))
                .foregroundStyle(.white.opacity(0.22))
                .padding(14)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-member-mission-banner")
    }

    private var stepRing: some View {
        ZStack {
            Circle().stroke(neon.opacity(0.15), lineWidth: 15)
            Circle().trim(from: 0, to: stepProgress).stroke(neon, style: StrokeStyle(lineWidth: 15, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: neon.opacity(0.35), radius: 9)
            VStack(spacing: 5) {
                Image(systemName: "figure.walk").font(.title2).foregroundStyle(neon)
                Text(displayedDailySteps?.formatted() ?? "—").font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.7).lineLimit(1)
                Text("OF \(max(dailyStepGoal, 1).formatted()) STEPS").font(.caption2.weight(.bold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
                Text(displayedDailySteps.map { String(format: "%.1f%% complete", GATIVXRingProgress.fraction(value: $0, goal: dailyStepGoal) * 100) } ?? (motionMonitoringEnabled ? "Waiting for iPhone pedometer" : "Enable Motion & Fitness in Profile")).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Today's steps")
        .accessibilityValue(displayedDailySteps.map { "\($0) of \(max(dailyStepGoal, 1))" } ?? "No reading")
        .accessibilityIdentifier("gativx-ring-steps")
        .onTapGesture {
            activeVisualExplanation = GATIVXVisualExplanation(
                title: "Today's Steps Ring",
                badge: "CORE MOTION",
                metricValue: displayedDailySteps.map { "\($0.formatted()) / \(max(dailyStepGoal, 1).formatted())" } ?? "Not measured",
                summary: "Tracks today's measured step progress against your daily target using iPhone Core Motion (or optional Apple Health when enabled).",
                details: [
                    "Ring fill: \(displayedDailySteps.map { String(format: "%.1f%%", GATIVXRingProgress.fraction(value: $0, goal: dailyStepGoal) * 100) } ?? "0.0%") of your \(max(dailyStepGoal, 1).formatted())-step goal.",
                    "Source: \(motionMonitoringEnabled ? "iPhone Core Motion live pedometer" : "Opt-in Core Motion is off; enable in Profile or Settings").",
                    "GATIVX never fabricates steps or overrides measured hardware readings."
                ]
            )
        }
    }

    private var dailyStepDetails: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("TODAY'S STEPS").font(.caption.weight(.heavy)).tracking(0.9).foregroundStyle(.secondary)
            Text("Daily movement").font(.title3.weight(.bold))
            Text(max(dailyStepGoal, 1).formatted() + " step goal")
                .font(.subheadline.weight(.semibold))
            Text(lastStepSync.map { "Last synced " + $0.formatted(date: .omitted, time: .shortened) } ?? "Apple Health step sync pending")
                .font(.caption2).foregroundStyle(.secondary)
            Text("Sources (raw, not additive): " + stepSourceBreakdown)
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text(displayedDailySteps.map {
                $0 >= dailyStepGoal
                    ? "Goal achieved. Brilliant work!"
                    : "\((max(dailyStepGoal - $0, 0)).formatted()) steps to go"
            } ?? "Enable iPhone Motion & Fitness step tracking in Profile.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func dailyStepCounterLayout(width: CGFloat, ringDiameter: CGFloat) -> some View {
        if width < 430 {
            VStack(spacing: 12) {
                stepRing.frame(width: ringDiameter, height: ringDiameter)
                dailyStepDetails
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 14) {
                stepRing.frame(width: ringDiameter, height: ringDiameter)
                dailyStepDetails
            }
        }
    }

    private func dailyStepCounterCard(width: CGFloat) -> some View {
        let ringDiameter = min(max(width * 0.30, 112), 126)
        return dailyStepCounterLayout(width: width, ringDiameter: ringDiameter)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 23, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 23).stroke(neon.opacity(0.5), lineWidth: 1))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("gativx-daily-step-counter")
    }

    private func progressMeterCard(title: String, value: Int?, goal: Int, unit: String, symbol: String, tint: Color, explanation: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: symbol).foregroundStyle(tint)
                Text(title).font(.subheadline.weight(.bold))
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                ZStack {
                    Circle().stroke(tint.opacity(0.16), lineWidth: 7)
                    Circle().trim(from: 0, to: GATIVXRingProgress.fraction(value: value, goal: goal))
                        .stroke(tint, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
                    Image(systemName: symbol).font(.system(size: 18, weight: .bold)).foregroundStyle(tint)
                }
                .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(value.map(String.init) ?? "—")
                            .font(.system(size: 23, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                        Text(unit)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    Text("Goal: \(goal) \(unit)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(value == nil ? "No current estimate" : String(format: "%.1f%% of goal", GATIVXRingProgress.fraction(value: value, goal: goal) * 100))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(tint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("Tap ring for details")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(tint)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            activeVisualExplanation = GATIVXVisualExplanation(
                title: title,
                badge: title == "Active Calories" ? "ESTIMATE" : "CORE MOTION",
                metricValue: value.map { "\($0) \(unit)" } ?? "Not measured",
                summary: explanation,
                details: [
                    "Target: \(goal) \(unit)",
                    "Progress: \(value.map { String(format: "%.1f%% of goal", GATIVXRingProgress.fraction(value: $0, goal: goal) * 100) } ?? "Waiting for sensor readings")",
                    "Tap any ring or metric visual across GATIVX to inspect its exact sensor source."
                ]
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) progress")
        .accessibilityValue(value.map { "\($0) of \(goal) \(unit)" } ?? "No current estimate")
        .accessibilityIdentifier(title == "Active Calories" ? "gativx-ring-active-calories" : "gativx-ring-heart-points")
    }

    private var heartRateTelemetryCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "heart.fill")
                .font(.title2)
                .foregroundStyle(brandOrange)
            VStack(alignment: .leading, spacing: 3) {
                Text("Average heart rate").font(.subheadline.weight(.bold))
                Text(todayAverageHeartRateBPM.map { "\($0) bpm" } ?? (isAppleHealthConnected ? "No measured reading yet" : "Connect Apple Health to view"))
                    .font(.headline.monospacedDigit())
                Text(todayAverageHeartRateBPM == nil
                     ? (isAppleHealthConnected ? "Connected · no readable sample today" : "Apple Health not connected")
                     : "Measured Apple Health daily average")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityIdentifier("gativx-heart-rate-telemetry")
    }

    private var wellnessMeters: some View {
        HStack(alignment: .top, spacing: 10) {
            progressMeterCard(
                title: "Active Calories",
                value: displayedActiveCaloriesKcal,
                goal: max(activeEnergyGoalKcal, 1),
                unit: "kcal",
                symbol: "flame.fill",
                tint: brandOrange,
                explanation: displayedActiveCaloriesKcal == nil
                    ? (isAppleHealthConnected ? "Connected · no readable active-energy sample today." : "Apple Health is not connected. Connect it to read measured active calories.")
                    : "Measured Apple Health active energy; zero is shown only when HealthKit returns a measured zero."
            )
            progressMeterCard(
                title: "Heart Points",
                value: displayedExerciseMinutes,
                goal: max(heartPointsGoal, 1),
                unit: "pts",
                symbol: "heart.fill",
                tint: Color(red: 0.773, green: 0.631, blue: 0.420),
                explanation: displayedExerciseMinutes == nil
                    ? (isAppleHealthConnected ? "Connected · no exercise-time or qualifying cadence reading yet." : "Apple Health is not connected; no qualifying movement minutes have been measured.")
                    : "Measured exercise time or qualifying cadence-detected active minutes. One GATIVX point per qualifying minute."
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-wellness-rings")
    }

    private var todayMissionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("TODAY'S MISSION", systemImage: "flag.checkered")
                    .font(.caption.weight(.heavy)).tracking(0.8)
                Spacer()
                Text("01 / DAILY").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            Text("Move with purpose.").font(.title2.weight(.bold))
            Text("Reach your daily movement goal one step at a time. Consistency matters more than perfection.")
                .font(.subheadline).foregroundStyle(.secondary)
            ProgressView(value: stepProgress).tint(neon)
            HStack {
                Text(displayedDailySteps.map { "\($0.formatted()) steps completed" } ?? "Waiting for step data")
                Spacer()
                Text("\(Int(stepProgress * 100))%").fontWeight(.bold)
            }
            .font(.caption.weight(.semibold))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gativx-todays-mission")
    }

    private var todayActivityCard: some View {
        let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("TODAY'S ACTIVITY").font(.caption.weight(.heavy)).tracking(0.9).foregroundStyle(.secondary)
                Spacer()
                Text("Today").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            LazyVGrid(columns: columns, spacing: 10) {
                wellnessSnapshotCard(
                    "Distance",
                    value: displayedDailyDistanceKm.map { String(format: "%.2f", $0) } ?? "—",
                    unit: "km", symbol: "figure.walk", tint: .green
                )
                wellnessSnapshotCard(
                    "Active time",
                    value: displayedExerciseMinutes.map(String.init) ?? "—",
                    unit: "min", symbol: "stopwatch.fill", tint: .orange
                )
                wellnessSnapshotCard(
                    "Calories",
                    value: displayedActiveCaloriesKcal.map(String.init) ?? (profileWeightKilograms > 0 ? "—" : "Add weight"),
                    unit: "kcal", symbol: "flame.fill", tint: .pink
                )
                wellnessSnapshotCard(
                    "Floors ascended",
                    value: liveMotionFloorsAscended.map(String.init) ?? "—",
                    unit: "floors", symbol: "stairs", tint: .red
                )
            }
            if let bmi = MotionFitnessMetrics.bmi(heightCentimetres: profileHeightCentimetres, weightKilograms: profileWeightKilograms) {
                HStack {
                    Text("BMI · " + String(format: "%.1f", bmi))
                        .font(.caption.weight(.semibold))
                    Spacer()
                    if let target = effectiveWeightGoalKg {
                        Text("Target · " + String(format: "%.1f kg", target))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let progress = weightGoalProgress {
                    ProgressView(value: progress).tint(neon)
                    Text("\(Int(progress * 100))% toward your weight goal")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            Text("Steps, distance, floors and cadence use iPhone Core Motion. Calories are estimated from measured distance and your saved weight.")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    private var activityTrackerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("ACTIVITY TRACKER", systemImage: "figure.walk")
                .font(.caption.weight(.heavy)).tracking(0.9).foregroundStyle(.secondary)
            Text(routeHasUnreadableDraft
                 ? "Your previous route needs recovery."
                 : "Ready for your next walk?")
                .font(.headline)
            Button(action: onOpenActivity) {
                HStack(spacing: 10) {
                    Image(systemName: "figure.walk").font(.headline.weight(.black))
                    Text(sessionStarted != nil
                         ? "CONTINUE WALK"
                         : routeHasUnreadableDraft
                            ? "RECOVERY NEEDED"
                            : routeRecoveredStartedAt != nil
                                ? "RECOVER WALK"
                                : "START WALK")
                        .font(.headline.weight(.black)).tracking(0.6)
                    Spacer()
                    Image(systemName: "arrow.right").font(.headline.weight(.bold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(neon, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            Text("Track steps, active time and your GPS route.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(16)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var guruEntryCard: some View {
        Button(action: onOpenGuru) {
            HStack(alignment: .top, spacing: 13) {
                Image(systemName: "sparkles").font(.system(size: 27, weight: .bold)).foregroundStyle(neon).frame(width: 38)
                VStack(alignment: .leading, spacing: 5) {
                    Label("Guru", systemImage: "leaf.fill").font(.caption.weight(.heavy)).foregroundStyle(neon)
                    Text("GATI GURU").font(.caption2.weight(.heavy)).tracking(1).foregroundStyle(.secondary)
                    Text("Reconnect with your why.").font(.headline)
                    Text(guruPurpose.isEmpty
                         ? "Your purpose, your emotion and one small next action."
                         : guruPurpose)
                        .font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("gativx-guru-entry")
    }

    private var myJourneyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("MY JOURNEY", systemImage: "chart.xyaxis.line")
                    .font(.caption.weight(.heavy)).tracking(0.8)
                Spacer()
                Button("View all", action: onOpenActivity).font(.caption.weight(.bold))
            }
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(visibleActivityHistory.count)")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                Text("activities saved")
                    .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
            if let latest = visibleActivityHistory.first {
                HStack {
                    Image(systemName: "figure.walk.circle.fill").font(.title2).foregroundStyle(neon)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(latest.activity).font(.subheadline.weight(.bold))
                        Text(latest.startedAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(latest.durationText).font(.caption.weight(.semibold))
                }
                .padding(11).background(pageBackground, in: RoundedRectangle(cornerRadius: 14))
            } else {
                Text("Your completed walks will appear here after you save your first activity.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Text(historyStatus).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(16)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var guidedWellnessCard: some View {
        Button(action: onOpenGuru) {
            HStack(spacing: 13) {
                Image(systemName: "figure.mind.and.body").font(.system(size: 25, weight: .semibold)).foregroundStyle(neon).frame(width: 38)
                VStack(alignment: .leading, spacing: 4) {
                    Text("GUIDED WELLNESS").font(.caption.weight(.heavy)).tracking(0.9).foregroundStyle(.secondary)
                    Text("Move forward, together.").font(.headline)
                    Text("Explore yoga, gym workouts, Zumba and Tai Chi walking with GATIVX Guru.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func wellnessSnapshotCard(_ title: String, value: String, unit: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 11) {
            Image(systemName: symbol).font(.system(size: 19, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 32, height: 38).background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.62)
                        .layoutPriority(1)
                    Text(unit)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .frame(minWidth: 0, alignment: .leading)
            Spacer(minLength: 0)
        }
        .padding(10).frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(value) \(unit)")
        .accessibilityIdentifier("gativx-metric-\(title == "Distance" ? "distance" : title == "Active time" ? "active-time" : title == "Calories" ? "calories" : "floors-ascended")")
    }
}
