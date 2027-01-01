package com.paramitsolutions.gativx

internal object GativxBrand {
    const val ACRONYM_PREFIX = "GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | E"
    const val ACRONYM_ACCENT_LETTER = "X"
    const val ACRONYM_SUFFIX = "CELLENCE"
    const val ACRONYM = "$ACRONYM_PREFIX$ACRONYM_ACCENT_LETTER$ACRONYM_SUFFIX"
    const val ATTRIBUTION = "Gati = movement, speed, progress · Param IT Solutions, Belgaum"
    const val ORANGE_HEX = 0xFFF36B16
    const val DARK_BLUE_HEX = 0xFF0A1A3A
    const val PURE_WHITE_HEX = 0xFFFFFFFF
    const val CHAMPAGNE_GOLD_HEX = 0xFFC5A16B
}

internal enum class GativxGuruLanguage(
    val localeTag: String,
    val nativeLabel: String,
    val shortCode: String,
    val inputHint: String,
    val speakLabel: String
) {
    ENGLISH("en-IN", "English", "EN", "Type or speak to Guru…", "Speak to Guru"),
    HINDI("hi-IN", "हिन्दी", "HI", "अपना सवाल लिखें या बोलें…", "गुरु से बोलें"),
    MARATHI("mr-IN", "मराठी", "MR", "तुमचा प्रश्न लिहा किंवा बोला…", "गुरूशी बोला"),
    KANNADA("kn-IN", "ಕನ್ನಡ", "KN", "ನಿಮ್ಮ ಪ್ರಶ್ನೆಯನ್ನು ಟೈಪ್ ಮಾಡಿ ಅಥವಾ ಮಾತನಾಡಿ…", "ಗುರು ಜೊತೆ ಮಾತನಾಡಿ");

    companion object {
        val supported: List<GativxGuruLanguage> = listOf(ENGLISH, HINDI, MARATHI, KANNADA)

        fun fromTag(tag: String?): GativxGuruLanguage =
            supported.firstOrNull { it.localeTag == tag } ?: MARATHI
    }
}

internal object GativxGuruResponder {
    fun reply(
        prompt: String,
        language: GativxGuruLanguage,
        why: String,
        what: String,
        steps: Long?,
        waterMl: Int,
        waterGoalMl: Int,
        missionTitle: String = GativxMissionProfile.DEFAULT_CODENAME,
        measuredWeightKg: Double? = null,
        weightProgressPercent: Int = 0,
        weightEmptyState: String = "No log yet"
    ): String {
        val lower = prompt.trim().lowercase()
        val asksMission = listOf("mission", "progress", "weight", "75", "मिशन", "प्रगति", "वजन", "ध्येय", "ಮಿಷನ್", "ತೂಕ").any { lower.contains(it) }
        if (asksMission) {
            val weightSummary = measuredWeightKg?.let { "%.1f kg measured; progress $weightProgressPercent%".format(it) } ?: "$weightProgressPercent% · $weightEmptyState"
            return when (language) {
                GativxGuruLanguage.ENGLISH -> "Your active mission is $missionTitle. Weight status: $weightSummary. Progress uses measured records or manual logs only."
                GativxGuruLanguage.HINDI -> "आपका सक्रिय मिशन $missionTitle है। वजन की स्थिति: $weightSummary। प्रगति केवल माप या मैन्युअल लॉग पर आधारित है।"
                GativxGuruLanguage.MARATHI -> "तुमचे सक्रिय मिशन $missionTitle आहे. वजन स्थिती: $weightSummary. प्रगती फक्त मोजमाप किंवा मॅन्युअल नोंदीवर आधारित आहे."
                GativxGuruLanguage.KANNADA -> "ನಿಮ್ಮ ಸಕ್ರಿಯ ಮಿಷನ್ $missionTitle. ತೂಕದ ಸ್ಥಿತಿ: $weightSummary. ಪ್ರಗತಿ ಅಳತೆ ಅಥವಾ ಕೈಯಾರೆ ದಾಖಲಿಸಿದ ಮಾಹಿತಿಯ ಮೇರೆಗೆ ಮಾತ್ರ."
            }
        }
        val greeting = lower.trimEnd('.', '!', ',', ' ').replace(Regex("\\s+"), " ")
        if (greeting in setOf("hi", "hello", "hey", "hi guru", "hello guru", "hey guru", "he guru", "नमस्ते गुरु", "नमस्कार गुरु", "ನಮಸ್ಕಾರ ಗುರು")) {
            return when (language) {
                GativxGuruLanguage.ENGLISH -> "Hello! I'm Guru Gati. What would you like to work on today?"
                GativxGuruLanguage.HINDI -> "नमस्ते! मैं गुरु गति हूँ। आज आप किस विषय पर बात करना चाहेंगे?"
                GativxGuruLanguage.MARATHI -> "नमस्कार! मी गुरु गती आहे. आज तुम्हाला कशाबद्दल बोलायचे आहे?"
                GativxGuruLanguage.KANNADA -> "ನಮಸ್ಕಾರ! ನಾನು ಗುರು ಗತಿ. ಇಂದು ನೀವು ಯಾವ ವಿಷಯದ ಬಗ್ಗೆ ಮಾತನಾಡಲು ಬಯಸುತ್ತೀರಿ?"
            }
        }
        val asksWater = listOf("water", "hydra", "ml", "drink", "पानी", "पाणी", "ನೀರು").any { lower.contains(it) }
        val asksSteps = listOf("step", "walk", "move", "कदम", "पावले", "ಹೆಜ್ಜೆ").any { lower.contains(it) }
        val asksWhy = listOf("why", "goal", "purpose", "लक्ष्य", "ध्येय", "ಕಾರಣ", "ಗುರಿ").any { lower.contains(it) }

        if (asksWater) {
            val remaining = (waterGoalMl - waterMl).coerceAtLeast(0)
            return when (language) {
                GativxGuruLanguage.ENGLISH ->
                    "You have logged $waterMl ml out of your $waterGoalMl ml daily target. ${if (remaining == 0) "Target reached." else "$remaining ml remaining."} Only logged drinks are counted."
                GativxGuruLanguage.HINDI ->
                    "आज आपने अपने $waterGoalMl ml लक्ष्य में से $waterMl ml पानी दर्ज किया है। ${if (remaining == 0) "लक्ष्य पूरा हुआ।" else "$remaining ml शेष है।"}"
                GativxGuruLanguage.MARATHI ->
                    "आज तुम्ही तुमच्या $waterGoalMl ml उद्दिष्टापैकी $waterMl ml पाणी नोंदवले आहे. ${if (remaining == 0) "ध्येय पूर्ण झाले." else "$remaining ml बाकी आहे."}"
                GativxGuruLanguage.KANNADA ->
                    "ಇಂದು ನೀವು ನಿಮ್ಮ $waterGoalMl ml ಗುರಿಯಲ್ಲಿ $waterMl ml ನೀರು ದಾಖಲಿಸಿದ್ದೀರಿ. ${if (remaining == 0) "ಗುರಿ ಪೂರ್ಣವಾಗಿದೆ." else "$remaining ml ಬಾಕಿ ಇದೆ."}"
            }
        }

        if (asksSteps) {
            return when (language) {
                GativxGuruLanguage.ENGLISH ->
                    steps?.let { "Health Connect shows $it measured steps today. Take a comfortable 5-minute walk to keep momentum." }
                        ?: "No measured Health Connect steps recorded yet today. Connect Health Connect or start a WalkOn session."
                GativxGuruLanguage.HINDI ->
                    steps?.let { "Health Connect के अनुसार आज आपके $it कदम दर्ज हैं। गति बनाए रखने के लिए 5 मिनट की सहज सैर करें।" }
                        ?: "अभी Health Connect से कदम दर्ज नहीं हुए हैं। Health Connect जोड़ें या WalkOn शुरू करें।"
                GativxGuruLanguage.MARATHI ->
                    steps?.let { "Health Connect नुसार आज तुमची $it पावले नोंदवली गेली आहेत. सातत्यासाठी ५ मिनिटे सहज चाला." }
                        ?: "अद्याप Health Connect मधून पावले मिळालेली नाहीत. Health Connect जोडा किंवा WalkOn सुरू करा."
                GativxGuruLanguage.KANNADA ->
                    steps?.let { "Health Connect ಪ್ರಕಾರ ಇಂದು ನಿಮ್ಮ $it ಹೆಜ್ಜೆಗಳು ದಾಖಲಾಗಿವೆ. ಮುಂದುವರಿಯಲು 5 ನಿಮಿಷಗಳ ಸರಳ ನಡಿಗೆ ಮಾಡಿ." }
                        ?: "ಇನ್ನೂ Health Connect ಹೆಜ್ಜೆಗಳು ಬಂದಿಲ್ಲ. Health Connect ಸಂಪರ್ಕಿಸಿ ಅಥವಾ WalkOn ಪ್ರಾರಂಭಿಸಿ."
            }
        }

        if (asksWhy || why.isNotBlank() || what.isNotBlank()) {
            val cleanWhy = why.trim()
            val cleanWhat = what.trim()
            return when (language) {
                GativxGuruLanguage.ENGLISH ->
                    if (cleanWhy.isEmpty() && cleanWhat.isEmpty())
                        "Write your WHY and WHAT above so Guru can anchor your next step in your own words."
                    else
                        "Remember why you started: ${cleanWhy.ifEmpty { cleanWhat }}. Choose one manageable 5-minute action today."
                GativxGuruLanguage.HINDI ->
                    if (cleanWhy.isEmpty() && cleanWhat.isEmpty())
                        "ऊपर अपना उद्देश्य (WHY) लिखें ताकि गुरु आपको आपकी प्रेरणा से जोड़ सके।"
                    else
                        "याद रखें आपने क्यों शुरू किया: ${cleanWhy.ifEmpty { cleanWhat }}। आज एक छोटा कदम चुनें।"
                GativxGuruLanguage.MARATHI ->
                    if (cleanWhy.isEmpty() && cleanWhat.isEmpty())
                        "वर तुमचे कारण (WHY) लिहा जेणेकरून गुरू तुम्हाला तुमच्या प्रेरणेशी जोडू शकेल."
                    else
                        "तुम्ही का सुरुवात केली हे लक्षात ठेवा: ${cleanWhy.ifEmpty { cleanWhat }}. आज एक छोटे पाऊल निवडा."
                GativxGuruLanguage.KANNADA ->
                    if (cleanWhy.isEmpty() && cleanWhat.isEmpty())
                        "ಮೇಲೆ ನಿಮ್ಮ ಕಾರಣ (WHY) ಬರೆಯಿರಿ, ಗುರು ನಿಮ್ಮ ಪ್ರೇರಣೆಯನ್ನು ನೆನಪಿಸಬಹುದು."
                    else
                        "ನೀವು ಏಕೆ ಪ್ರಾರಂಭಿಸಿದಿರಿ ಎಂಬುದನ್ನು ನೆನಪಿಡಿ: ${cleanWhy.ifEmpty { cleanWhat }}. ಇಂದು ಒಂದು ಸಣ್ಣ ಹೆಜ್ಜೆ ತೆಗೆದುಕೊಳ್ಳಿ."
            }
        }

        return when (language) {
            GativxGuruLanguage.ENGLISH -> "Take one small, repeatable step today. Consistency builds vitality and excellence."
            GativxGuruLanguage.HINDI -> "आज एक छोटा, दोहराया जा सकने वाला कदम उठाएं। निरंतरता ही स्वास्थ्य और उत्कृष्टता बनाती है।"
            GativxGuruLanguage.MARATHI -> "आज एक छोटे, सातत्यपूर्ण पाऊल उचला. नियमितपणामुळेच आरोग्य आणि उत्कृष्टता घडते."
            GativxGuruLanguage.KANNADA -> "ಇಂದು ಒಂದು ಸಣ್ಣ, ನಿರಂತರ ಹೆಜ್ಜೆ ಇಡಿ. ನಿರಂತರತೆಯೇ ಆರೋಗ್ಯ ಮತ್ತು ಶ್ರೇಷ್ಠತೆಯನ್ನು ನಿರ್ಮಿಸುತ್ತದೆ."
        }
    }
}
