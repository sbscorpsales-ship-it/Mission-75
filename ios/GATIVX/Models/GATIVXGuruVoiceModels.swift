import Foundation

enum GATIVXGuruLanguage: String, CaseIterable, Codable, Identifiable {
    case english = "en-IN"
    case hindi = "hi-IN"
    case marathi = "mr-IN"
    case kannada = "kn-IN"

    static let supportedCases: [GATIVXGuruLanguage] = [.english, .hindi, .marathi, .kannada]

    var id: String { rawValue }

    var localeIdentifier: String { rawValue }

    var nativeLabel: String {
        switch self {
        case .english: "English"
        case .hindi: "हिन्दी"
        case .marathi: "मराठी"
        case .kannada: "ಕನ್ನಡ"
        }
    }

    var shortBadge: String {
        switch self {
        case .english: "EN"
        case .hindi: "HI"
        case .marathi: "MR"
        case .kannada: "KN"
        }
    }

    var voiceButtonTitle: String {
        switch self {
        case .english: "Speak to Guru"
        case .hindi: "गुरु से बोलें"
        case .marathi: "गुरूशी बोला"
        case .kannada: "ಗುರು ಜೊತೆ ಮಾತನಾಡಿ"
        }
    }

    var listeningButtonTitle: String {
        switch self {
        case .english: "Stop listening"
        case .hindi: "सुनना रोकें"
        case .marathi: "ऐकणे थांबवा"
        case .kannada: "ಕೇಳುವುದನ್ನು ನಿಲ್ಲಿಸಿ"
        }
    }

    var inputPlaceholder: String {
        switch self {
        case .english: "Type or speak your question to Guru…"
        case .hindi: "अपना सवाल लिखें या बोलकर पूछें…"
        case .marathi: "तुमचा प्रश्न लिहा किंवा बोलून विचारा…"
        case .kannada: "ನಿಮ್ಮ ಪ್ರಶ್ನೆಯನ್ನು ಟೈಪ್ ಮಾಡಿ ಅಥವಾ ಮಾತನಾಡಿ…"
        }
    }

    var quickPrompts: [String] {
        switch self {
        case .english:
            return ["How are my steps today?", "Check my hydration in ml", "Remind me of my why", "Suggest my next action"]
        case .hindi:
            return ["आज मेरे कदम कितने हुए?", "मेरा पानी का लक्ष्य देखें", "मेरा लक्ष्य और कारण याद दिलाएं", "अगला छोटा कदम बताएं"]
        case .marathi:
            return ["आजची पावले किती झाली?", "माझे पाणी पिण्याचे ध्येय सांगा", "माझे ध्येय आणि कारण आठवा", "पुढची सोपी कृती सांगा"]
        case .kannada:
            return ["ಇಂದಿನ ನನ್ನ ಹೆಜ್ಜೆಗಳು ಎಷ್ಟು?", "ನನ್ನ ನೀರಿನ ಗುರಿ ಪರಿಶೀಲಿಸಿ", "ನನ್ನ ಗುರಿ ಮತ್ತು ಕಾರಣ ನೆನಪಿಸಿ", "ಮುಂದಿನ ಸಣ್ಣ ಹೆಜ್ಜೆ ತಿಳಿಸಿ"]
        }
    }
}

struct GATIVXGuruConversationMessage: Codable, Identifiable, Equatable {
    enum Role: String, Codable {
        case member
        case guru
    }

    let id: UUID
    let role: Role
    let text: String
    let language: GATIVXGuruLanguage
    let createdAt: Date

    init(
        id: UUID = UUID(),
        role: Role,
        text: String,
        language: GATIVXGuruLanguage,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.language = language
        self.createdAt = createdAt
    }
}

struct GATIVXGuruConversationContext {
    let memberName: String
    let profile: GATIVXGuruProfile
    let dailyPlan: GATIVXGuruDailyPlan
    let dailySteps: Int?
    let dailyStepGoal: Int
    let waterIntakeMillilitres: Int?
    let waterGoalMillilitres: Int
    let missionCodename: String
    let measuredWeightKg: Double?
    let missionWeightProgressPercent: Int
    let activeCaloriesKcal: Int?
    let exerciseMinutes: Int?

    init(memberName: String, profile: GATIVXGuruProfile, dailyPlan: GATIVXGuruDailyPlan,
         dailySteps: Int?, dailyStepGoal: Int, waterIntakeMillilitres: Int?,
         waterGoalMillilitres: Int, missionCodename: String, measuredWeightKg: Double?,
         missionWeightProgressPercent: Int, activeCaloriesKcal: Int? = nil,
         exerciseMinutes: Int? = nil) {
        self.memberName = memberName
        self.profile = profile
        self.dailyPlan = dailyPlan
        self.dailySteps = dailySteps
        self.dailyStepGoal = dailyStepGoal
        self.waterIntakeMillilitres = waterIntakeMillilitres
        self.waterGoalMillilitres = waterGoalMillilitres
        self.missionCodename = missionCodename
        self.measuredWeightKg = measuredWeightKg
        self.missionWeightProgressPercent = missionWeightProgressPercent
        self.activeCaloriesKcal = activeCaloriesKcal
        self.exerciseMinutes = exerciseMinutes
    }
}

enum GATIVXGuruVoiceResponder {
    static func reply(
        to prompt: String,
        language: GATIVXGuruLanguage,
        context: GATIVXGuruConversationContext,
        previousReplies: [String] = []
    ) -> String {
        let response = baseReply(to: prompt, language: language, context: context)
        guard previousReplies.suffix(6).contains(response) else { return response }
        let alternatives: [String]
        switch language {
        case .english:
            alternatives = [
                "Let's make this practical: choose one small action you can complete today, then tell me what made it easy or difficult.",
                "I hear you. Rather than repeat the same advice, let's check what is getting in your way and adjust the next step.",
                "Your progress is built through repeatable choices. What is one realistic change you are ready to try now?"
            ]
        case .hindi:
            alternatives = [
                "इसे आज के लिए व्यावहारिक बनाते हैं: एक छोटा काम चुनें, फिर बताएं कि उसे करना कितना आसान या कठिन रहा।",
                "मैं आपकी बात समझ रहा हूँ। वही सलाह दोहराने के बजाय बताइए, अभी सबसे बड़ी रुकावट क्या है?",
                "निरंतरता छोटे फैसलों से बनती है। आज आप कौन-सा एक वास्तविक बदलाव आज़माना चाहेंगे?"
            ]
        case .marathi:
            alternatives = [
                "आजसाठी हे सोपे करूया: एक छोटी कृती निवडा आणि ती करताना काय सोपे किंवा कठीण वाटले ते मला सांगा.",
                "तुमचे म्हणणे समजले. तीच सूचना पुन्हा देण्याऐवजी, सध्या तुमच्यासमोरची मुख्य अडचण कोणती आहे?",
                "सातत्य छोट्या निर्णयांतून तयार होते. आज तुम्ही कोणता एक व्यवहार्य बदल करून पाहाल?"
            ]
        case .kannada:
            alternatives = [
                "ಇದನ್ನು ಇಂದಿಗೆ ಸರಳವಾಗಿಸೋಣ: ಒಂದು ಚಿಕ್ಕ ಕೆಲಸವನ್ನು ಆಯ್ಕೆಮಾಡಿ; ಅದನ್ನು ಮಾಡಲು ಏನು ಸುಲಭ ಅಥವಾ ಕಷ್ಟವಾಯಿತು ಎಂದು ಹೇಳಿ.",
                "ನಿಮ್ಮ ಮಾತು ಅರ್ಥವಾಯಿತು. ಅದೇ ಸಲಹೆಯನ್ನು ಪುನರಾವರ್ತಿಸುವ ಬದಲು, ಈಗ ನಿಮ್ಮ ದೊಡ್ಡ ಅಡ್ಡಿ ಯಾವುದು ಎಂದು ಹೇಳಿ.",
                "ನಿರಂತರತೆ ಸಣ್ಣ ನಿರ್ಧಾರಗಳಿಂದ ಬೆಳೆಯುತ್ತದೆ. ಇಂದು ನೀವು ಯಾವ ಒಂದು ಪ್ರಾಯೋಗಿಕ ಬದಲಾವಣೆಯನ್ನು ಪ್ರಯತ್ನಿಸುತ್ತೀರಿ?"
            ]
        }
        return alternatives.first(where: { !previousReplies.suffix(6).contains($0) }) ?? alternatives[0]
    }

    private static func baseReply(
        to prompt: String,
        language: GATIVXGuruLanguage,
        context: GATIVXGuruConversationContext
    ) -> String {
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmedPrompt.lowercased()
        let name = context.memberName.trimmingCharacters(in: .whitespacesAndNewlines)
        let goal = context.profile.goal.trimmingCharacters(in: .whitespacesAndNewlines)
        let purpose = context.profile.purpose.trimmingCharacters(in: .whitespacesAndNewlines)
        let emotion = context.profile.emotion.trimmingCharacters(in: .whitespacesAndNewlines)
        let concern = context.profile.currentConcern.trimmingCharacters(in: .whitespacesAndNewlines)
        let mission = context.missionCodename
        let weightSummary = context.measuredWeightKg.map { String(format: "%.1f kg", $0) } ?? "No log yet"
        let weightProgress = context.measuredWeightKg == nil ? 0 : context.missionWeightProgressPercent
        let asksMission = ["mission", "weight", "body mass", "वजन", "ध्येय", "ತೂಕ", "ಗುರಿ"].contains { lower.contains($0) }
        if asksMission {
            switch language {
            case .english: return "Your active mission is \(mission). Measured weight: \(weightSummary). Weight progress: \(weightProgress)%. No unlogged progress is assumed."
            case .hindi: return "आपका सक्रिय मिशन \(mission) है। दर्ज वजन: \(weightSummary)। वजन की प्रगति: \(weightProgress)%. बिना दर्ज माप के प्रगति नहीं मानी जाती।"
            case .marathi: return "तुमचे सक्रिय मिशन \(mission) आहे. नोंदवलेले वजन: \(weightSummary). वजन प्रगती: \(weightProgress)%. नोंद नसताना प्रगती गृहीत धरली जात नाही."
            case .kannada: return "ನಿಮ್ಮ ಸಕ್ರಿಯ ಮಿಷನ್ \(mission). ದಾಖಲಾದ ತೂಕ: \(weightSummary). ತೂಕದ ಪ್ರಗತಿ: \(weightProgress)%. ದಾಖಲೆಯಿಲ್ಲದ ಪ್ರಗತಿಯನ್ನು ಊಹಿಸಲಾಗುವುದಿಲ್ಲ."
            }
        }

        let greetingTokens: Set<String> = ["hi", "hello", "hey", "hi guru", "hello guru", "hey guru", "he guru", "नमस्ते गुरु", "नमस्कार गुरु", "ನಮಸ್ಕಾರ ಗುರು"]
        let normalizedGreeting = lower.trimmingCharacters(in: CharacterSet(charactersIn: " .,!"))
        if greetingTokens.contains(normalizedGreeting) {
            switch language {
            case .english: return "Hello! I'm Guru Gati. What would you like to work on today?"
            case .hindi: return "नमस्ते! मैं गुरु गति हूँ। आज आप किस विषय पर बात करना चाहेंगे?"
            case .marathi: return "नमस्कार! मी गुरु गती आहे. आज तुम्हाला कशाबद्दल बोलायचे आहे?"
            case .kannada: return "ನಮಸ್ಕಾರ! ನಾನು ಗುರು ಗತಿ. ಇಂದು ನೀವು ಯಾವ ವಿಷಯದ ಬಗ್ಗೆ ಮಾತನಾಡಲು ಬಯಸುತ್ತೀರಿ?"
            }
        }

        let asksHydration = ["water", "hydra", "ml", "drink", "पानी", "पाणी", "ನೀರು", "जल"].contains { lower.contains($0) }
        let asksSteps = ["step", "walk", "move", "progress", "कदम", "चाल", "पावले", "ಹೆಜ್ಜೆ", "ನಡಿಗೆ"].contains { lower.contains($0) }
        let asksWhy = ["why", "purpose", "motivat", "goal", "कारण", "लक्ष्य", "ध्येय", "गुरी", "ಕಾರಣ", "उद्देश"].contains { lower.contains($0) }
        let asksDiet = ["diet", "food", "protein", "eat", "meal", "भोजन", "आहार", "प्रोटीन", "जेवण", "ಆಹಾರ", "ಪ್ರೋಟೀನ್"].contains { lower.contains($0) }
        let asksRecovery = ["sleep", "pain", "sprain", "ankle", "rest", "recover", "नींद", "दर्द", "झोप", "दुख", "ನಿದ್ದೆ", "ನೋವು"].contains { lower.contains($0) }

        if let safetyNote = context.dailyPlan.safetyNote, asksRecovery || !concern.isEmpty && (asksSteps || lower.contains("exercise") || lower.contains("workout")) {
            return localizedSafetyPrefix(language: language, safetyNote: safetyNote)
        }

        let asksCalories = ["active calorie", "active energy", "calorie", "kcal", "कैलोरी", "कॅलरी", "ऊर्जा", "सक्रिय ऊर्जा"].contains { lower.contains($0) }
        if asksCalories {
            guard let kcal = context.activeCaloriesKcal else {
                switch language {
                case .english:
                    return "Apple Health has not supplied a measured active-calorie value for today. A missing sample is unknown, not zero; I will not estimate it."
                case .marathi:
                    return "आज Apple Health कडून सक्रिय कॅलरींचे मोजलेले मूल्य उपलब्ध नाही. मोजमाप नसणे म्हणजे शून्य नव्हे; मी अंदाज लावणार नाही."
                case .hindi, .kannada:
                    return "आज Apple Health से सक्रिय कैलोरी का मापा हुआ मान उपलब्ध नहीं है। माप न होना शून्य नहीं है; मैं अनुमान नहीं लगाऊँगा।"
                }
            }
            let remaining = max(0, 500 - kcal)
            switch language {
            case .english:
                return "Apple Health measured \(kcal) active kcal today against the 500 kcal GATIVX reference target. \(remaining == 0 ? "You reached that reference target." : "\(remaining) kcal remain.") How did your energy feel during today's activity?"
            case .marathi:
                return "Apple Health ने आज \(kcal) सक्रिय kcal मोजल्या आहेत. GATIVX चे संदर्भ उद्दिष्ट 500 kcal आहे. \(remaining == 0 ? "तुम्ही संदर्भ उद्दिष्ट गाठले आहे." : "आणखी \(remaining) kcal बाकी आहेत.") आजच्या हालचालीदरम्यान ऊर्जा कशी वाटली?"
            case .hindi, .kannada:
                return "Apple Health ने आज \(kcal) सक्रिय kcal मापी हैं। GATIVX का संदर्भ लक्ष्य 500 kcal है। \(remaining == 0 ? "आपने यह संदर्भ लक्ष्य पूरा कर लिया है।" : "अभी \(remaining) kcal बाकी हैं।") आज गतिविधि के दौरान आपकी ऊर्जा कैसी रही?"
            }
        }

        let asksExercise = ["exercise minute", "exercise time", "heart point", "वर्कआउट मिनट", "व्यायाम समय", "व्यायाम वेळ", "व्यायाम मिनिट", "व्यायाम मिनिटे", "हार्ट पॉइंट", "हार्ट पॉइंट्स"].contains { lower.contains($0) }
        if asksExercise {
            guard let minutes = context.exerciseMinutes else {
                switch language {
                case .english:
                    return "No measured exercise-minute value is available today. A missing sample is unknown, not zero."
                case .marathi:
                    return "आज व्यायामाच्या मिनिटांचे मोजलेले मूल्य उपलब्ध नाही. मोजमाप नसणे म्हणजे शून्य नव्हे."
                case .hindi, .kannada:
                    return "आज व्यायाम मिनट का कोई मापा हुआ मान उपलब्ध नहीं है। माप न होना शून्य के समान नहीं है।"
                }
            }
            switch language {
            case .english:
                return "Your measured exercise time is \(minutes) minutes. GATIVX counts one Heart Point per verified exercise minute. Would you like a gentle next step or a recovery suggestion?"
            case .marathi:
                return "तुमचा मोजलेला व्यायाम वेळ \(minutes) मिनिटे आहे. GATIVX मध्ये प्रत्येक सत्यापित व्यायाम मिनिटासाठी एक Heart Point मोजला जातो. पुढील हलकी कृती किंवा विश्रांतीचा सल्ला हवा आहे का?"
            case .hindi, .kannada:
                return "आपका मापा हुआ व्यायाम समय \(minutes) मिनट है। GATIVX में हर सत्यापित व्यायाम मिनट पर एक Heart Point मिलता है। क्या आप अगला हल्का कदम चाहेंगे या रिकवरी सुझाव?"
            }
        }

        if asksHydration {
            let logged = context.waterIntakeMillilitres ?? 0
            let target = max(context.waterGoalMillilitres, 1)
            let remaining = max(0, target - logged)
            switch language {
            case .english:
                return "You have logged \(logged) ml out of your \(target) ml daily target today. \(remaining == 0 ? "You reached your hydration target." : "About \(remaining) ml remains.") Only drinks you log are counted."
            case .hindi:
                return "आज आपने अपने \(target) ml लक्ष्य में से \(logged) ml पानी दर्ज किया है। \(remaining == 0 ? "आपका आज का पानी लक्ष्य पूरा हो गया है।" : "लगभग \(remaining) ml शेष है।") केवल आपके द्वारा दर्ज पानी ही गिना जाता है।"
            case .marathi:
                return "आज तुम्ही तुमच्या \(target) ml उद्दिष्टापैकी \(logged) ml पाणी नोंदवले आहे. \(remaining == 0 ? "तुमचे आजचे पाण्याचे ध्येय पूर्ण झाले आहे." : "अजून सुमारे \(remaining) ml बाकी आहे.") फक्त तुम्ही नोंदवलेले पाणीच मोजले जाते."
            case .kannada:
                return "ಇಂದು ನೀವು ನಿಮ್ಮ \(target) ml ಗುರಿಯಲ್ಲಿ \(logged) ml ನೀರು ದಾಖಲಿಸಿದ್ದೀರಿ. \(remaining == 0 ? "ನಿಮ್ಮ ಇಂದಿನ ನೀರಿನ ಗುರಿ ಪೂರ್ಣವಾಗಿದೆ." : "ಸುಮಾರು \(remaining) ml ಬಾಕಿ ಇದೆ.") ನೀವು ದಾಖಲಿಸಿದ ನೀರನ್ನು ಮಾತ್ರ ಲೆಕ್ಕಹಾಕಲಾಗುತ್ತದೆ."
            }
        }

        if asksSteps {
            let goalSteps = max(context.dailyStepGoal, 1)
            switch language {
            case .english:
                if let steps = context.dailySteps {
                    let left = max(0, goalSteps - steps)
                    return "Your iPhone Core Motion reading shows \(steps.formatted()) steps today toward your \(goalSteps.formatted()) step goal. \(left == 0 ? "Great consistency today!" : "\(left.formatted()) steps left—even a 5-minute walk helps.")"
                }
                return "Core Motion has not reported daily steps yet. Enable Motion & Fitness or start a tracked walk in Activity—GATIVX never invents step numbers."
            case .hindi:
                if let steps = context.dailySteps {
                    let left = max(0, goalSteps - steps)
                    return "आपके फ़ोन के सेंसर ने आज \(steps) कदम दर्ज किए हैं (लक्ष्य \(goalSteps) कदम)। \(left == 0 ? "बहुत बढ़िया निरंतरता!" : "\(left) कदम बाकी हैं—सिर्फ 5 मिनट की आरामदायक सैर भी मदद करेगी।")"
                }
                return "अभी सेंसर से आज के कदम प्राप्त नहीं हुए हैं। Motion & Fitness चालू करें या Activity में वॉक शुरू करें—GATIVX नकली आंकड़े नहीं दिखाता।"
            case .marathi:
                if let steps = context.dailySteps {
                    let left = max(0, goalSteps - steps)
                    return "तुमच्या फोनच्या सेन्सरनुसार आज \(steps) पावले नोंदवली गेली आहेत (ध्येय \(goalSteps) पावले). \(left == 0 ? "उत्तम सातत्य!" : "\(left) पावले बाकी आहेत—फक्त ५ मिनिटांची सहज चाल देखील उपयुक्त ठरेल.")"
                }
                return "अद्याप सेन्सरकडून आजची पावले मिळालेली नाहीत. Motion & Fitness सुरू करा किंवा Activity मध्ये वॉक सुरू करा—GATIVX खोटे आकडे दाखवत नाही."
            case .kannada:
                if let steps = context.dailySteps {
                    let left = max(0, goalSteps - steps)
                    return "ನಿಮ್ಮ ಫೋನ್ ಸೆನ್ಸರ್ ಪ್ರಕಾರ ಇಂದು \(steps) ಹೆಜ್ಜೆಗಳು ದಾಖಲಾಗಿವೆ (ಗುರಿ \(goalSteps) ಹೆಜ್ಜೆಗಳು). \(left == 0 ? "ಅದ್ಭುತ ನಿರಂತರತೆ!" : "ಇನ್ನೂ \(left) ಹೆಜ್ಜೆಗಳು ಬಾಕಿ ಇವೆ—5 ನಿಮಿಷಗಳ ಸರಳ ನಡಿಗೆಯೂ ಸಹಾಯ ಮಾಡುತ್ತದೆ.")"
                }
                return "ಇನ್ನೂ ಸೆನ್ಸರ್‌ನಿಂದ ಇಂದಿನ ಹೆಜ್ಜೆಗಳು ಬಂದಿಲ್ಲ. Motion & Fitness ಆನ್ ಮಾಡಿ ಅಥವಾ Activity ನಲ್ಲಿ ನಡಿಗೆ ಪ್ರಾರಂಭಿಸಿ—GATIVX ನಕಲಿ ಅಂಕಿಗಳನ್ನು ತೋರಿಸುವುದಿಲ್ಲ."
            }
        }

        if asksDiet {
            switch language {
            case .english:
                return "Food preference: \(context.profile.dietPreference). \(context.dailyPlan.nutrition) \(context.dailyPlan.protein)"
            case .hindi:
                return "आपकी भोजन पसंद: \(context.profile.dietPreference)। \(context.dailyPlan.nutrition) प्रोटीन मार्गदर्शन: \(context.dailyPlan.protein)"
            case .marathi:
                return "तुमची आहार निवड: \(context.profile.dietPreference). \(context.dailyPlan.nutrition) प्रथिने मार्गदर्शन: \(context.dailyPlan.protein)"
            case .kannada:
                return "ನಿಮ್ಮ ಆಹಾರ ಆದ್ಯತೆ: \(context.profile.dietPreference). \(context.dailyPlan.nutrition) ಪ್ರೋಟೀನ್ ಮಾರ್ಗದರ್ಶನ: \(context.dailyPlan.protein)"
            }
        }

        if asksRecovery {
            switch language {
            case .english:
                return context.dailyPlan.recovery
            case .hindi:
                return "रिकवरी मार्गदर्शन: 7–9 घंटे की नींद को प्राथमिकता दें, कठिन व्यायाम के बीच हल्का दिन रखें, और दर्द या चक्कर आने पर तुरंत रुकें।"
            case .marathi:
                return "विश्रांती मार्गदर्शन: ७–९ तास झोप घ्या, कठीण व्यायामामध्ये हलका दिवस ठेवा, आणि वेदना किंवा चक्कर आल्यास लगेच थांबा."
            case .kannada:
                return "ಚೇತರಿಕೆ ಮಾರ್ಗದರ್ಶನ: 7–9 ಗಂಟೆಗಳ ನಿದ್ದೆಗೆ ಆದ್ಯತೆ ನೀಡಿ, ಕಠಿಣ ವ್ಯಾಯಾಮಗಳ ನಡುವೆ ಹಗುರ ದಿನವಿಡಿ, ಮತ್ತು ನೋವು ಅಥವಾ ತಲೆಸುತ್ತು ಬಂದರೆ ತಕ್ಷಣ ನಿಲ್ಲಿಸಿ."
            }
        }

        let englishNext = GATIVXGuruCoach.suggestedNextAction(
            goal: goal,
            purpose: purpose,
            emotion: emotion,
            dailySteps: context.dailySteps,
            dailyStepGoal: context.dailyStepGoal
        )
        let greetingPrefix = name.isEmpty ? "" : "\(name), "

        if asksWhy {
            switch language {
            case .english:
                return GATIVXGuruCoach.purposeAnchor(goal: goal, purpose: purpose, emotion: emotion)
            case .hindi:
                if goal.isEmpty || purpose.isEmpty {
                    return "\(greetingPrefix)अपना लक्ष्य और उसका कारण ऊपर लिखें ताकि गुरु आपकी अपनी प्रेरणा से आपको जोड़ सके।"
                }
                return "\(greetingPrefix)आपका लक्ष्य है: \(goal)। आपका कारण: \(purpose)। आप जैसा महसूस करना चाहते हैं: \(emotion.isEmpty ? "स्वस्थ और ऊर्जावान" : emotion)। आज एक छोटा कदम इसी ओर ले जाता है।"
            case .marathi:
                if goal.isEmpty || purpose.isEmpty {
                    return "\(greetingPrefix)तुमचे ध्येय आणि त्यामागचे कारण वर लिहा, म्हणजे गुरू तुम्हाला तुमच्या खऱ्या प्रेरणेशी जोडू शकेल."
                }
                return "\(greetingPrefix)तुमचे ध्येय: \(goal). तुमचे कारण: \(purpose). तुम्हाला जसे वाटायचे आहे: \(emotion.isEmpty ? "उत्साही आणि निरोगी" : emotion). आजचे एक छोटे पाऊल तुम्हाला त्या दिशेने नेईल."
            case .kannada:
                if goal.isEmpty || purpose.isEmpty {
                    return "\(greetingPrefix)ನಿಮ್ಮ ಗುರಿ ಮತ್ತು ಅದರ ಕಾರಣವನ್ನು ಮೇಲೆ ಬರೆಯಿರಿ, ಆಗ ಗುರು ನಿಮ್ಮ ಸ್ವಂತ ಪ್ರೇರಣೆಯನ್ನು ನೆನಪಿಸಬಹುದು."
                }
                return "\(greetingPrefix)ನಿಮ್ಮ ಗುರಿ: \(goal). ನಿಮ್ಮ ಕಾರಣ: \(purpose). ನೀವು ಅನುಭವಿಸಲು ಬಯಸುವ ಭಾವನೆ: \(emotion.isEmpty ? "ಉತ್ಸಾಹ ಮತ್ತು ಆರೋಗ್ಯ" : emotion). ಇಂದಿನ ಒಂದು ಸಣ್ಣ ಹೆಜ್ಜೆ ನಿಮ್ಮನ್ನು ಆ ಕಡೆಗೆ ಕರೆದೊಯ್ಯುತ್ತದೆ."
            }
        }

        switch language {
        case .english:
            return "\(greetingPrefix)\(englishNext)"
        case .hindi:
            let stepsNote = context.dailySteps.map { "आज के दर्ज कदम: \($0)।" } ?? "अभी सेंसर कदम दर्ज नहीं हुए हैं।"
            return "\(greetingPrefix)\(stepsNote) आपका अगला छोटा कदम: 5 से 10 मिनट की आरामदायक वॉक या स्ट्रेच करें और अपने लक्ष्य (\(goal.isEmpty ? "नियमित गति" : goal)) से जुड़े रहें।"
        case .marathi:
            let stepsNote = context.dailySteps.map { "आजची नोंदवलेली पावले: \($0)." } ?? "अद्याप सेन्सर पावले नोंदवली गेलेली नाहीत."
            return "\(greetingPrefix)\(stepsNote) तुमचे पुढचे छोटे पाऊल: ५ ते १० मिनिटे सहज चाला किंवा स्ट्रेच करा आणि तुमच्या ध्येयाशी (\(goal.isEmpty ? "नियमित गती" : goal)) जोडून राहा."
        case .kannada:
            let stepsNote = context.dailySteps.map { "ಇಂದಿನ ದಾಖಲಾದ ಹೆಜ್ಜೆಗಳು: \($0)." } ?? "ಇನ್ನೂ ಸೆನ್ಸರ್ ಹೆಜ್ಜೆಗಳು ದಾಖಲಾಗಿಲ್ಲ."
            return "\(greetingPrefix)\(stepsNote) ನಿಮ್ಮ ಮುಂದಿನ ಸಣ್ಣ ಹೆಜ್ಜೆ: 5 ರಿಂದ 10 ನಿಮಿಷಗಳ ಸರಳ ನಡಿಗೆ ಅಥವಾ ಸ್ಟ್ರೆಚ್ ಮಾಡಿ ಮತ್ತು ನಿಮ್ಮ ಗುರಿಯೊಂದಿಗೆ (\(goal.isEmpty ? "ನಿರಂತರ ಗತಿ" : goal)) ಮುಂದುವರಿಯಿರಿ."
        }
    }

    private static func localizedSafetyPrefix(language: GATIVXGuruLanguage, safetyNote: String) -> String {
        switch language {
        case .english:
            return safetyNote
        case .hindi:
            return "सुरक्षा सूचना: किसी भी दर्द या चोट के संकेत में व्यायाम वीडियो न चलाएं और चिकित्सीय सलाह लें। (\(safetyNote))"
        case .marathi:
            return "सुरक्षा सूचना: वेदना किंवा दुखापतीची लक्षणे असल्यास व्यायाम करू नका आणि डॉक्टरांचा सल्ला घ्या. (\(safetyNote))"
        case .kannada:
            return "ಸುರಕ್ಷತಾ ಸೂಚನೆ: ನೋವು ಅಥವಾ ಗಾಯದ ಲಕ್ಷಣಗಳಿದ್ದರೆ ವ್ಯಾಯಾಮ ಮಾಡಬೇಡಿ ಮತ್ತು ವೈದ್ಯಕೀಯ ಸಲಹೆ ಪಡೆಯಿರಿ. (\(safetyNote))"
        }
    }
}

/// Strictly isolates Guru conversations and preferred language per household
/// member / authenticated account on this iPhone.
struct GATIVXGuruConversationStore {
    private let userDefaults: UserDefaults
    private let messagesPrefix = "com.paramitsolutions.gativx.guru-conversation.v1"
    private let languagePrefix = "com.paramitsolutions.gativx.guru-language.v1"

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func loadMessages(for accountID: String?) -> [GATIVXGuruConversationMessage] {
        let key = storageKey(prefix: messagesPrefix, accountID: accountID)
        guard let data = userDefaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([GATIVXGuruConversationMessage].self, from: data) else {
            return []
        }
        return decoded
    }

    func saveMessages(_ messages: [GATIVXGuruConversationMessage], for accountID: String?) throws {
        let trimmed = Array(messages.suffix(40))
        let key = storageKey(prefix: messagesPrefix, accountID: accountID)
        let data = try JSONEncoder().encode(trimmed)
        userDefaults.set(data, forKey: key)
        guard let saved = userDefaults.data(forKey: key), saved == data else {
            throw NSError(
                domain: "GATIVXGuruConversationStore",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Guru conversation could not be verified on this device."]
            )
        }
    }

    func clearMessages(for accountID: String?) {
        let key = storageKey(prefix: messagesPrefix, accountID: accountID)
        userDefaults.removeObject(forKey: key)
    }

    func loadLanguage(for accountID: String?) -> GATIVXGuruLanguage {
        let key = storageKey(prefix: languagePrefix, accountID: accountID)
        guard let raw = userDefaults.string(forKey: key),
              let language = GATIVXGuruLanguage(rawValue: raw) else {
            return .marathi
        }
        return language
    }

    func saveLanguage(_ language: GATIVXGuruLanguage, for accountID: String?) {
        let key = storageKey(prefix: languagePrefix, accountID: accountID)
        userDefaults.set(language.rawValue, forKey: key)
    }

    private func storageKey(prefix: String, accountID: String?) -> String {
        guard let accountID = accountID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !accountID.isEmpty else {
            return "\(prefix).device"
        }
        let encoded = Data(accountID.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "\(prefix).account.\(encoded)"
    }
}
