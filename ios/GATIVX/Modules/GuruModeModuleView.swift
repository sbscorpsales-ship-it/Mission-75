import SwiftUI

/// Module 11: Guru Mode presentation view.
/// Account-scoped persistence (`GATIVXGuruProfileStore`, `GATIVXGuruConversationStore`)
/// remains isolated per household member / authenticated account.
struct GuruModeModuleView: View {
    let isNight: Bool
    let pageBackground: Color
    let cardBackground: Color
    let neon: Color
    let greeting: String
    let ownerID: String
    let memberName: String
    let dailySteps: Int?
    let dailyStepGoal: Int
    let waterIntakeMillilitres: Int?
    let waterGoalMillilitres: Int
    let missionCodename: String
    let measuredWeightKg: Double?
    let missionWeightProgressPercent: Int
    let activeCaloriesKcal: Int?
    let exerciseMinutes: Int?
    @Binding var guruProfile: GATIVXGuruProfile
    @FocusState.Binding var isGuruFieldFocused: Bool
    @ObservedObject var voiceCoordinator: GATIVXGuruVoiceCoordinator
    let canImportLegacyGuruProfile: Bool
    let guruProfileStatus: String
    let guruIkigaiStep: Int
    let guruIkigaiTotalSteps: Int
    let currentIkigaiTitle: String
    let currentIkigaiQuestion: String
    @Binding var guruIkigaiDraft: String
    let activeGuruJourney: GATIVXGoalJourney?
    let guruPurposeAnchor: String
    let guruSuggestedNextAction: String
    let guruDailyPlan: GATIVXGuruDailyPlan
    let onImportLegacyGuruProfile: () -> Void
    let onMoveIkigai: (Int) -> Void
    let onSaveFinalIkigaiReflection: () -> Void
    let onResetIkigaiDraft: () -> Void
    let onStartOrRestartJourney: () -> Void
    let onStartWalk: () -> Void

    private var conversationContext: GATIVXGuruConversationContext {
        GATIVXGuruConversationContext(
            memberName: memberName,
            profile: guruProfile,
            dailyPlan: guruDailyPlan,
            dailySteps: dailySteps,
            dailyStepGoal: dailyStepGoal,
            waterIntakeMillilitres: waterIntakeMillilitres,
            waterGoalMillilitres: waterGoalMillilitres,
            missionCodename: missionCodename,
            measuredWeightKg: measuredWeightKg,
            missionWeightProgressPercent: missionWeightProgressPercent,
            activeCaloriesKcal: activeCaloriesKcal,
            exerciseMinutes: exerciseMinutes
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 16) {
                    GuruGatiAvatar(state: voiceCoordinator.avatarState)
                        .scaleEffect(0.78)
                        .frame(width: 128, height: 128)
                        .accessibilityIdentifier("gativx-guru-avatar")
                    VStack(alignment: .leading, spacing: 8) {
                        Label("GATIVX GURU", systemImage: "leaf.fill")
                            .font(.caption.weight(.black)).foregroundStyle(neon)
                        Text("GURU GATI")
                            .font(.caption2.weight(.heavy)).tracking(1.1).foregroundStyle(.secondary)
                        Text("Reconnect with your why.")
                            .font(.title2.weight(.bold))
                            .accessibilityIdentifier("gativx-guru-heading")
                        Text("Your personal guide to meaningful progress.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text(greeting)
                            .font(.caption.weight(.semibold)).foregroundStyle(neon)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                talkingGuruCard

                if canImportLegacyGuruProfile {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Previous Guru answers were saved on this iPhone before an account owner was recorded. To protect privacy, GATIVX has not attached them to this account automatically.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Import previous answers to this account", action: onImportLegacyGuruProfile)
                            .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                    }
                    .padding(16).background(cardBackground, in: RoundedRectangle(cornerRadius: 18))
                }
                if !guruProfileStatus.isEmpty {
                    Text(guruProfileStatus).font(.caption).foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 12) {
                    GuruGoalEditor(
                        savedGoal: $guruProfile.goal,
                        isFocused: $isGuruFieldFocused,
                        ownerID: ownerID
                    )
                    Text("YOUR PURPOSE").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    TextField("Why does this matter to you?", text: $guruProfile.purpose, axis: .vertical)
                        .lineLimit(2...4).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-purpose")
                    Text("THE EMOTION BEHIND IT").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    TextField("How will achieving it make you feel?", text: $guruProfile.emotion, axis: .vertical)
                        .lineLimit(2...3).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-emotion")
                    Text("CURRENT PAIN OR RECOVERY NEED (OPTIONAL)").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    TextField("e.g. ankle pain after a sprain; knee stiffness; lower-back discomfort", text: $guruProfile.currentConcern, axis: .vertical)
                        .lineLimit(2...4).textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-current-concern")
                    Text("Share relevant injury or recovery details so suggestions can stay appropriately cautious.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Picker("Food preference", selection: $guruProfile.dietPreference) {
                        Text("Not set").tag("Not set")
                        Text("Vegetarian").tag("Vegetarian")
                        Text("Eggetarian").tag("Eggetarian")
                        Text("Vegan").tag("Vegan")
                        Text("Non-vegetarian").tag("Non-vegetarian")
                    }
                    .accessibilityIdentifier("gativx-guru-diet-preference")
                    Picker("Current fitness level", selection: $guruProfile.fitnessLevel) {
                        Text("Beginner").tag("Beginner")
                        Text("Returning").tag("Returning")
                        Text("Regular").tag("Regular")
                    }
                    .accessibilityIdentifier("gativx-guru-fitness-level")
                    Text("Guru uses these preferences to tailor suggestions. You can change them any time.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Guru will suggest one manageable next action below. You can accept it or write your own version there.")
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Your answers are saved separately for each GATIVX account on this iPhone.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label("IKIGAI · A GUIDED REFLECTION", systemImage: "sparkles")
                            .font(.headline).foregroundStyle(neon)
                            .accessibilityIdentifier("gativx-guru-ikigai-heading")
                        Spacer()
                        Text("\(guruIkigaiStep + 1) / \(guruIkigaiTotalSteps)")
                            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    Text(currentIkigaiTitle.uppercased())
                        .font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    Text(currentIkigaiQuestion)
                        .font(.body.weight(.medium))
                    TextField("Write a thought in your own words", text: $guruIkigaiDraft, axis: .vertical)
                        .lineLimit(2...5)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-ikigai-answer")
                    HStack {
                        if guruIkigaiStep > 0 {
                            Button("Previous") { onMoveIkigai(-1) }
                                .accessibilityIdentifier("gativx-guru-ikigai-previous")
                        }
                        Spacer()
                        Button(guruIkigaiStep == guruIkigaiTotalSteps - 1 ? "Save reflection" : "Continue") {
                            if guruIkigaiStep == guruIkigaiTotalSteps - 1 {
                                onSaveFinalIkigaiReflection()
                            } else {
                                onMoveIkigai(1)
                            }
                        }
                        .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                        .accessibilityIdentifier("gativx-guru-ikigai-continue")
                    }
                    Text("Take one question at a time. Your reflections are saved privately with this account on this iPhone.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                .onAppear(perform: onResetIkigaiDraft)

                VStack(alignment: .leading, spacing: 12) {
                    Label("YOUR GOAL JOURNEY", systemImage: "calendar.badge.clock")
                        .font(.headline).foregroundStyle(neon)
                    Text("Choose a pace you can sustain and build momentum one day at a time.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Picker("Journey duration", selection: $guruProfile.journeyDurationDays) {
                        Text("30 days").tag(30)
                        Text("90 days").tag(90)
                        Text("180 days").tag(180)
                        Text("365 days").tag(365)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("gativx-journey-duration")
                    if let journey = activeGuruJourney {
                        let currentDay = min(journey.elapsedDays + 1, journey.durationDays)
                        GATIVXExplainableVisual(
                            explanation: GATIVXVisualExplanation(
                                title: "Your \(journey.durationDays)-day journey",
                                badge: "GOAL TIMELINE",
                                metricValue: "DAY \(currentDay) OF \(journey.durationDays)",
                                summary: journey.checkpointMessage,
                                details: [
                                    "Goal: \(guruProfile.journeyGoal.isEmpty ? guruProfile.goal : guruProfile.journeyGoal)",
                                    "Elapsed days: \(journey.elapsedDays) · Remaining: \(journey.daysRemaining)",
                                    "Changing the duration picker later prepares your next cycle without overwriting your active journey."
                                ]
                            ),
                            accent: neon
                        ) {
                            HStack(spacing: 14) {
                                GATIVXProgressRing(
                                    progress: journey.progress,
                                    tint: neon,
                                    lineWidth: 9,
                                    centerValue: "\(Int((journey.progress * 100).rounded()))%",
                                    centerLabel: "DAY \(currentDay)"
                                )
                                .frame(width: 72, height: 72)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(guruProfile.journeyGoal.isEmpty ? guruProfile.goal : guruProfile.journeyGoal)
                                        .font(.headline)
                                    HStack {
                                        Text("DAY \(currentDay) OF \(journey.durationDays)")
                                            .font(.caption.weight(.heavy)).tracking(0.5)
                                        Spacer()
                                        Text(journey.isComplete ? "COMPLETE" : "\(journey.daysRemaining) DAYS LEFT")
                                            .font(.caption.weight(.bold)).foregroundStyle(.secondary)
                                    }
                                    ProgressView(value: journey.progress).tint(neon)
                                        .accessibilityIdentifier("gativx-journey-progress")
                                }
                            }
                        }
                        Text(journey.checkpointMessage)
                            .font(.subheadline).foregroundStyle(.secondary)
                        if journey.isComplete {
                            Button("Start another cycle", action: onStartOrRestartJourney)
                                .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                        }
                    } else {
                        Text("Start with your current goal: \(guruProfile.goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "add a goal above" : guruProfile.goal)")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Button("Start my \(guruProfile.journeyDurationDays)-day journey", action: onStartOrRestartJourney)
                            .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                            .disabled(guruProfile.goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .accessibilityIdentifier("gativx-start-journey")
                    }
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                VStack(alignment: .leading, spacing: 10) {
                    Label("WHEN YOUR GATI SLOWS", systemImage: "heart.text.square.fill")
                        .font(.headline).foregroundStyle(neon)
                    Text(guruPurposeAnchor).font(.body.weight(.medium))
                    Text("ONE PRACTICAL NEXT ACTION").font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    Text(guruSuggestedNextAction).font(.subheadline.weight(.semibold))
                    Button("Use Guru's suggestion") {
                        guruProfile.nextAction = guruSuggestedNextAction
                    }
                    .buttonStyle(.bordered)
                    Text("MY NEXT ACTION").font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    TextField("Write the one action you choose to take", text: $guruProfile.nextAction, axis: .vertical)
                        .lineLimit(2...3)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("gativx-guru-next-action")
                    Button(action: onStartWalk) {
                        Label("Start a walk", systemImage: "figure.walk")
                            .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .accessibilityIdentifier("gativx-guru-start-walk")
                    .buttonStyle(.borderedProminent).tint(neon).foregroundStyle(.black)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                VStack(alignment: .leading, spacing: 12) {
                    Label("TODAY'S PERSONAL PLAN", systemImage: "target")
                        .font(.headline).foregroundStyle(neon)
                    Text("Built from your stated goal, food preference, fitness level and saved body measurements. Estimates are starting points, not medical prescriptions.")
                        .font(.caption).foregroundStyle(.secondary)
                    planRow("NUTRITION", text: guruDailyPlan.nutrition)
                    planRow("PROTEIN", text: guruDailyPlan.protein)
                    planRow("HYDRATION", text: guruDailyPlan.hydration)
                    planRow("MOVEMENT", text: guruDailyPlan.movement)
                    planRow("RECOVERY", text: guruDailyPlan.recovery)
                    if let safetyNote = guruDailyPlan.safetyNote {
                        Text(safetyNote).font(.caption.weight(.semibold)).foregroundStyle(.orange)
                            .accessibilityIdentifier("gativx-guru-safety-note")
                    }
                    Link(destination: URL(string: guruDailyPlan.recommendedResource.url)!) {
                        Label("Guru recommends: " + guruDailyPlan.recommendedResource.title,
                              systemImage: "play.rectangle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityIdentifier("gativx-guru-recommended-resource")
                    Text(guruDailyPlan.recommendedResource.instructor + " · " + guruDailyPlan.recommendedResource.detail)
                        .font(.caption2).foregroundStyle(.secondary)
                    Text("Stop if you feel pain, dizziness or unwell. If you have a medical condition, injury, or prescribed diet/fluid limit, confirm the plan with your healthcare professional.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))

                VStack(alignment: .leading, spacing: 12) {
                    Label("GUIDED MOVEMENT · CURATED INSTRUCTORS", systemImage: "figure.mind.and.body")
                        .font(.headline).foregroundStyle(neon)
                    Text("Guru selects a starting point for your goal. These open directly to the instructor or lesson—no YouTube search required.")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(GATIVXGuruGuidance.resources(for: guruProfile.currentConcern)) { resource in
                        Link(destination: URL(string: resource.url)!) {
                            VStack(alignment: .leading, spacing: 3) {
                                Label(resource.title, systemImage: "play.rectangle.fill")
                                    .font(.subheadline.weight(.semibold))
                                Text(resource.instructor + " · " + resource.detail)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityIdentifier(resource.id)
                    }
                }
                .padding(18).background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
                GATIVXBrandSignatureView(isNight: isNight)
                    .padding(16).background(cardBackground, in: RoundedRectangle(cornerRadius: 18))
            }
            .padding(16)
        }
        .background(pageBackground.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            voiceCoordinator.bindAccountScope(ownerID)
        }
        .onChange(of: ownerID) { _, newOwner in
            voiceCoordinator.bindAccountScope(newOwner)
        }
        .accessibilityIdentifier("gativx-guru-screen")
    }

    private var talkingGuruCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("TALKING GURU", systemImage: "waveform.and.mic")
                    .font(.headline).foregroundStyle(neon)
                Spacer()
                Text("ISOLATED MEMBER DATA")
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(neon.opacity(0.16), in: Capsule())
                    .foregroundStyle(neon)
            }

            Picker("Language", selection: Binding(
                get: { voiceCoordinator.selectedLanguage },
                set: { voiceCoordinator.setLanguage($0) }
            )) {
                ForEach(GATIVXGuruLanguage.supportedCases) { language in
                    Text(language.nativeLabel).tag(language)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("gativx-guru-language-picker")

            HStack(spacing: 10) {
                Button {
                    voiceCoordinator.toggleListening(context: conversationContext)
                } label: {
                    Label(
                        voiceCoordinator.isListening
                            ? voiceCoordinator.selectedLanguage.listeningButtonTitle
                            : voiceCoordinator.selectedLanguage.voiceButtonTitle,
                        systemImage: voiceCoordinator.isListening ? "stop.circle.fill" : "mic.fill"
                    )
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(voiceCoordinator.isListening ? .red : neon)
                .foregroundStyle(voiceCoordinator.isListening ? .white : .black)
                .accessibilityIdentifier("gativx-guru-voice-button")

                Button {
                    voiceCoordinator.toggleSpeakLastReply()
                } label: {
                    Label(
                        voiceCoordinator.isSpeaking ? "Stop" : "Speak",
                        systemImage: voiceCoordinator.isSpeaking ? "speaker.slash.fill" : "speaker.wave.2.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("gativx-guru-speak-button")
            }

            Toggle("Speak Guru replies aloud automatically", isOn: $voiceCoordinator.autoSpeakResponses)
                .font(.caption.weight(.semibold))

            HStack(spacing: 8) {
                TextField(voiceCoordinator.selectedLanguage.inputPlaceholder, text: $voiceCoordinator.draftInput)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.send)
                    .onSubmit {
                        voiceCoordinator.submitText(voiceCoordinator.draftInput, context: conversationContext)
                    }
                    .accessibilityIdentifier("gativx-guru-chat-input")
                Button("Send") {
                    voiceCoordinator.submitText(voiceCoordinator.draftInput, context: conversationContext)
                }
                .buttonStyle(.borderedProminent)
                .tint(neon)
                .foregroundStyle(.black)
                .disabled(voiceCoordinator.draftInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("gativx-guru-chat-send")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(voiceCoordinator.selectedLanguage.quickPrompts, id: \.self) { prompt in
                        Button(prompt) {
                            voiceCoordinator.submitText(prompt, context: conversationContext)
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(neon.opacity(0.14), in: Capsule())
                        .foregroundStyle(.primary)
                    }
                }
            }

            if !voiceCoordinator.messages.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(voiceCoordinator.messages.suffix(4)) { message in
                        HStack {
                            if message.role == .member { Spacer(minLength: 24) }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(message.role == .member ? "YOU · \(message.language.shortBadge)" : "GURU · \(message.language.shortBadge)")
                                    .font(.system(size: 9, weight: .black))
                                    .foregroundStyle(.secondary)
                                Text(message.text)
                                    .font(.subheadline)
                            }
                            .padding(10)
                            .background(
                                message.role == .member ? neon.opacity(0.18) : Color.secondary.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            if message.role == .guru { Spacer(minLength: 24) }
                        }
                    }
                    Button("Clear member chat", role: .destructive) {
                        voiceCoordinator.clearConversation()
                    }
                    .font(.caption.weight(.semibold))
                }
            }

            Text(voiceCoordinator.voiceStatus + " Household member chats, goals, and language preferences remain strictly isolated per account.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .background(cardBackground, in: RoundedRectangle(cornerRadius: 22))
        .accessibilityIdentifier("gativx-guru-talking-card")
    }

    private func planRow(_ title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.weight(.heavy)).foregroundStyle(.secondary)
            Text(text).font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 3)
    }
}
