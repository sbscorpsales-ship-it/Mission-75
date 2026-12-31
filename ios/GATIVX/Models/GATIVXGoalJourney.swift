import Foundation

/// A locally persisted, calendar-day goal journey used by GATIVX Guru.
struct GATIVXGoalJourney {
    let durationDays: Int
    let startedAt: Date
    let now: Date

    var elapsedDays: Int {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: startedAt)
        let today = calendar.startOfDay(for: now)
        return max(0, calendar.dateComponents([.day], from: start, to: today).day ?? 0)
    }

    var daysRemaining: Int {
        max(0, max(1, durationDays) - elapsedDays)
    }

    var progress: Double {
        min(Double(elapsedDays) / Double(max(1, durationDays)), 1)
    }

    var isComplete: Bool {
        elapsedDays >= max(1, durationDays)
    }

    var checkpointMessage: String {
        if isComplete {
            return "Journey complete. Reflect on what changed, celebrate consistency, and choose your next cycle."
        }
        if elapsedDays == 0 {
            return "Day 1 starts with one small action. Make it easy enough to repeat tomorrow."
        }
        if elapsedDays.isMultiple(of: 7) {
            return "Weekly checkpoint: notice what is working, remove one obstacle, and keep the next action realistic."
        }
        return "Keep showing up. A small repeatable action is more valuable than an occasional perfect day."
    }
}

/// Deterministic coaching prompts. These guide behavior without pretending to
/// diagnose health or infer emotions the member has not supplied.
enum GATIVXGuruCoach {
    static func suggestedNextAction(
        goal: String,
        purpose: String,
        emotion: String,
        dailySteps: Int?,
        dailyStepGoal: Int
    ) -> String {
        let cleanGoal = goal.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPurpose = purpose.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanEmotion = emotion.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanGoal.isEmpty else {
            return "Write one clear outcome you want to achieve."
        }
        guard !cleanPurpose.isEmpty else {
            return "Write one personal reason this goal matters to you."
        }
        guard !cleanEmotion.isEmpty else {
            return "Name how you want to feel when you reach your goal."
        }

        // Carry the member's own goal, reason and desired emotion into the
        // practical action instead of merely checking that the fields exist.
        let motivation = "Your goal is \(cleanGoal). Your reason is \(cleanPurpose). Keep \(cleanEmotion) in mind. This action moves you toward feeling \(cleanEmotion)."

        guard let dailySteps else {
            return "Take a comfortable 5-minute walk. \(motivation) Then check your measured step reading."
        }

        let remaining = max(0, max(1, dailyStepGoal) - max(0, dailySteps))
        if remaining == 0 {
            return "You have reached today's step target. \(motivation) Take 2 minutes to notice how you feel and choose tomorrow's first 5-minute action."
        }
        if remaining <= 500 {
            return "Take a relaxed 3–5-minute walk to close the remaining \(remaining) steps. \(motivation) Keep a comfortable pace."
        }
        if remaining <= 2_000 {
            return "Take one comfortable 10-minute walk, then check your measured step total again. \(motivation)"
        }
        return "Begin with 10 comfortable minutes. \(motivation) If that feels manageable, add a second short walk later. Consistency matters more than rushing."
    }

    static func purposeAnchor(goal: String, purpose: String, emotion: String) -> String {
        let cleanGoal = goal.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPurpose = purpose.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanEmotion = emotion.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanGoal.isEmpty, !cleanPurpose.isEmpty, !cleanEmotion.isEmpty else {
            return "Complete your goal, purpose and emotion reflections. Guru will use your own words to reconnect you with your reason."
        }
        return "Your goal: \(cleanGoal). Your reason: \(cleanPurpose). Your desired feeling: \(cleanEmotion). Today's small action is one step toward that future."
    }
}


struct GATIVXGuidedResource: Identifiable, Equatable {
    let id: String
    let title: String
    let instructor: String
    let detail: String
    let url: String
}

struct GATIVXGuruDailyPlan: Equatable {
    let nutrition: String
    let protein: String
    let hydration: String
    let movement: String
    let recovery: String
    let safetyNote: String?
    let recommendedResource: GATIVXGuidedResource
}

/// Conservative, transparent first-pass guidance. Targets are estimates, not
/// diagnoses or medical prescriptions; missing measurements remain explicitly unknown.
enum GATIVXGuruGuidance {
    static let resources: [GATIVXGuidedResource] = [
        GATIVXGuidedResource(
            id: "gativx-guided-yoga",
            title: "Beginner yoga",
            instructor: "Yoga With Adriene",
            detail: "A free, complete-beginner 20-minute practice",
            url: "https://www.youtube.com/watch?v=v7AYKMP6rOE"
        ),
        GATIVXGuidedResource(
            id: "gativx-guided-strength",
            title: "Strength and flexibility",
            instructor: "NHS Fitness Studio",
            detail: "Instructor-led strength and flexibility how-to videos",
            url: "https://www.nhs.uk/live-well/exercise/strength-and-flex-exercise-plan-how-to-videos/"
        ),
        GATIVXGuidedResource(
            id: "gativx-guided-cardio",
            title: "Beginner aerobic workout",
            instructor: "NHS Fitness Studio",
            detail: "A guided aerobic session with safety guidance",
            url: "https://www.nhs.uk/live-well/exercise/aerobic-exercises/aerobics-for-beginners/"
        ),
        GATIVXGuidedResource(
            id: "gativx-guided-tai-chi",
            title: "Tai Chi for beginners",
            instructor: "Dr Paul Lam · Tai Chi Productions",
            detail: "Direct instructor channel with beginner lessons and Tai Chi walking",
            url: "https://www.youtube.com/@drpaullamtaichiproductions"
        ),
        GATIVXGuidedResource(
            id: "gativx-ankle-pain-assessment",
            title: "Ankle pain: understand the cause first",
            instructor: "NHS",
            detail: "Symptom guidance and when to seek medical assessment; not a generic exercise video",
            url: "https://www.nhs.uk/symptoms/foot-pain/ankle-pain/"
        ),
        GATIVXGuidedResource(
            id: "gativx-ankle-sprain-rehab",
            title: "Ankle sprain rehabilitation exercises",
            instructor: "East Kent Hospitals University NHS Foundation Trust",
            detail: "Verified NHS patient leaflet with staged ankle-sprain movement and rehabilitation exercises",
            url: "https://leaflets.ekhuft.nhs.uk/ankle-sprain/html/"
        ),
        GATIVXGuidedResource(
            id: "gativx-ankle-red-flag-care",
            title: "Ankle pain: get medical help",
            instructor: "NHS urgent-care guidance",
            detail: "Use this guidance instead of exercise when warning signs are present",
            url: "https://www.nhs.uk/symptoms/foot-pain/ankle-pain/"
        )
    ]

    /// Keep condition-specific rehabilitation resources out of unrelated members' feeds.
    /// General wellness resources remain available to everyone; ankle-specific guidance
    /// appears only when the member has actually described an ankle concern.
    static func resources(for currentConcern: String) -> [GATIVXGuidedResource] {
        let concern = currentConcern.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let hasAnkleConcern = ["ankle", "sprained ankle", "ankle sprain"].contains { concern.contains($0) }
        let generalResources = Array(resources.prefix(4))
        guard hasAnkleConcern else { return generalResources }
        return generalResources + Array(resources.suffix(3))
    }

    static func dailyPlan(
        goal: String,
        currentConcern: String = "",
        dietPreference: String,
        fitnessLevel: String,
        weightKilograms: Double?,
        targetWeightKilograms: Double?
    ) -> GATIVXGuruDailyPlan {
        let text = goal.lowercased()
        let concern = currentConcern.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let combinedConcern = concern
        let strengthFocused = ["muscle", "strength", "build", "gain", "tone"].contains { text.contains($0) }
        let fatLossFocused = ["weight loss", "lose", "fat loss", "reduce weight"].contains { text.contains($0) }
        let mentionsAnkle = ["ankle", "sprained ankle", "ankle sprain"].contains { combinedConcern.contains($0) }
        let confirmedSprain = combinedConcern.contains("clinician confirmed ankle sprain") ||
            combinedConcern.contains("diagnosed ankle sprain") ||
            (combinedConcern.contains("sprain") && combinedConcern.contains("fracture ruled out"))
        let urgentAnkleWarningTerms = [
            "cannot walk", "can't walk", "unable to walk", "cannot bear weight", "can't bear weight",
            "cannot put weight", "severe pain", "very severe pain", "deformity", "odd angle",
            "bone sticking out", "open wound", "numb", "blue toes", "white toes", "heard a snap",
            "heard a pop", "popping sound", "fever", "hot red swollen", "large swelling",
            "large bruising", "worsening swelling", "shivering"
        ]
        let ankleWarning = mentionsAnkle && urgentAnkleWarningTerms.contains { combinedConcern.contains($0) }

        let proteinBasis: Double? = {
            guard let weight = weightKilograms, (30...250).contains(weight) else { return nil }
            if fatLossFocused, let target = targetWeightKilograms, (30...250).contains(target) {
                return target
            }
            return weight
        }()
        let protein = proteinBasis.map { basis in
            let lower = Int((basis * (strengthFocused ? 1.2 : 1.0)).rounded())
            let upper = Int((basis * (strengthFocused ? 1.6 : 1.2)).rounded())
            return "Estimated planning range: \(lower)–\(upper) g/day, based on \(Int(basis.rounded())) kg. Confirm suitability if you have kidney disease or a prescribed protein restriction."
        } ?? "Add a current weight in Profile before Guru estimates a daily protein range."

        let nutrition: String
        switch dietPreference {
        case "Vegetarian":
            nutrition = "Build meals around dal, beans, curd, paneer, tofu, soy and sprouts. Include vegetables, fruit and whole grains; spread protein across meals."
        case "Vegan":
            nutrition = "Build meals around dal, beans, chickpeas, tofu, tempeh, soy and nuts. Include varied vegetables, fruit and whole grains; plan reliable B12 sources."
        case "Eggetarian":
            nutrition = "Combine eggs, curd or paneer with dal, beans, soy, vegetables, fruit and whole grains. Spread protein across meals."
        case "Non-vegetarian":
            nutrition = "Combine eggs, fish or lean poultry with dal, beans, curd, vegetables, fruit and whole grains. Prefer minimally processed options."
        default:
            nutrition = "Choose a protein-rich food at each meal, plenty of vegetables and fruit, and mostly minimally processed whole grains. Set your food preference to receive more relevant meal ideas."
        }

        let hydration: String
        if let weight = weightKilograms, (30...250).contains(weight) {
            let estimate = Int((weight * 30).rounded(to: 250))
            hydration = "A rough starting fluid estimate is about \(estimate) ml/day. Increase appropriately for heat and exercise; follow clinician advice if you have a fluid restriction."
        } else {
            hydration = "Drink regularly through the day and around activity. Add your current weight in Profile for a rough starting estimate; follow any clinician-set fluid limit."
        }

        let movement: String
        if ankleWarning {
            movement = "Do not start an ankle exercise video. Pause training and seek urgent medical assessment because you reported a warning sign."
        } else if mentionsAnkle && !confirmedSprain {
            movement = "Do not guess which ankle exercise is right. First clarify how the pain started, where it is, how long it has lasted, and whether a clinician has diagnosed a sprain."
        } else if confirmedSprain {
            movement = "Use ankle-sprain rehabilitation only if a clinician has ruled out fracture and advised that gentle rehabilitation is appropriate. Stop if pain or swelling worsens."
        } else if strengthFocused {
            movement = fitnessLevel == "Beginner"
                ? "Start with 15–20 minutes of comfortable, simple strength movements. Begin with 2 non-consecutive strength days each week and build gradually."
                : "Plan a balanced strength session today if recovered. Train major muscle groups across 2–3 non-consecutive days weekly, increasing load gradually."
        } else if fatLossFocused {
            movement = "Combine comfortable walking or low-impact cardio with strength work on 2–3 non-consecutive days weekly. Start at a level you can repeat."
        } else {
            movement = "Choose a comfortable walk, mobility practice or enjoyable low-impact activity today. Build duration and intensity gradually."
        }

        let recovery = "Prioritise 7–9 hours of sleep, an easier day between demanding strength sessions, and stop if you feel pain, dizziness or unwell."

        let resource: GATIVXGuidedResource
        let safetyNote: String?
        if ankleWarning {
            resource = resources[6]
            safetyNote = "You mentioned a possible warning sign. Do not exercise the ankle or rely on a video. Seek urgent medical help. Severe pain, deformity, inability to walk, numb or discoloured toes, or a snap/pop after injury can need urgent assessment."
        } else if mentionsAnkle && !confirmedSprain {
            resource = resources[4]
            safetyNote = "Ankle pain can have different causes, including sprain, tendon injury or fracture. This symptom alone is not enough to safely choose a rehab video. Please clarify the cause or get assessed before exercising."
        } else if confirmedSprain {
            resource = resources[5]
            safetyNote = "This video is specifically about ankle-sprain rehabilitation, not every type of ankle pain. Use it only after fracture has been ruled out and a clinician has advised that rehabilitation is suitable."
        } else if ["recovery", "mobility", "balance", "tai chi", "joint", "gentle"].contains(where: { text.contains($0) }) {
            resource = resources[3]
            safetyNote = nil
        } else if strengthFocused {
            resource = resources[1]
            safetyNote = nil
        } else if fatLossFocused {
            resource = resources[2]
            safetyNote = nil
        } else {
            resource = resources[0]
            safetyNote = nil
        }

        return GATIVXGuruDailyPlan(
            nutrition: nutrition,
            protein: protein,
            hydration: hydration,
            movement: movement,
            recovery: recovery,
            safetyNote: safetyNote,
            recommendedResource: resource
        )
    }
}

private extension Double {
    func rounded(to increment: Double) -> Double {
        (self / increment).rounded() * increment
    }
}
