package com.paramitsolutions.gativx

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import java.util.UUID

enum class GativxGuruAvatarState {
    IDLE,
    LISTENING,
    THINKING,
    COACHING,
    SPEAKING
}

class GativxGuruVoiceCoordinator(
    private val context: Context,
    private val onStatusChanged: (String) -> Unit,
    private val onAvatarStateChanged: (GativxGuruAvatarState) -> Unit,
    private val onTranscriptReady: (String) -> Unit
) : TextToSpeech.OnInitListener {

    private var currentOwnerId: String? = null
    private var selectedLanguage: GativxGuruLanguage = GativxGuruLanguage.ENGLISH
    private var speechRecognizer: SpeechRecognizer? = null
    private var tts: TextToSpeech? = TextToSpeech(context.applicationContext, this)
    private var isTtsReady = false
    private var activeSessionToken: String? = null

    var isListening: Boolean = false
        private set

    var isSpeaking: Boolean = false
        private set

    override fun onInit(status: Int) {
        isTtsReady = (status == TextToSpeech.SUCCESS)
        if (isTtsReady) {
            tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {
                    isSpeaking = true
                    onAvatarStateChanged(GativxGuruAvatarState.SPEAKING)
                }

                override fun onDone(utteranceId: String?) {
                    isSpeaking = false
                    onAvatarStateChanged(GativxGuruAvatarState.COACHING)
                }

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    isSpeaking = false
                    onAvatarStateChanged(GativxGuruAvatarState.IDLE)
                    onStatusChanged("Voice playback stopped.")
                }
            })
        }
    }

    fun bindAccountScope(ownerId: String?) {
        val normalized = ownerId?.trim()?.takeIf { it.isNotEmpty() }
        if (normalized == currentOwnerId) return
        stopListening()
        stopSpeaking()
        currentOwnerId = normalized
        onAvatarStateChanged(GativxGuruAvatarState.IDLE)
        onStatusChanged("Private Guru conversation loaded for this member.")
    }

    internal fun setLanguage(language: GativxGuruLanguage) {
        selectedLanguage = language
        if (isListening) stopListening()
        if (isSpeaking) stopSpeaking()
    }

    fun startListening() {
        stopListening()
        stopSpeaking()

        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            onStatusChanged("Speech recognition is not available on this device.")
            return
        }

        val token = UUID.randomUUID().toString()
        activeSessionToken = token

        val recognizer = SpeechRecognizer.createSpeechRecognizer(context)
        speechRecognizer = recognizer
        recognizer.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                if (activeSessionToken != token) return
                isListening = true
                onAvatarStateChanged(GativxGuruAvatarState.LISTENING)
                onStatusChanged("Listening in ${selectedLanguage.localeTag}...")
            }

            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}

            override fun onEndOfSpeech() {
                if (activeSessionToken != token) return
                isListening = false
                onAvatarStateChanged(GativxGuruAvatarState.THINKING)
            }

            override fun onError(error: Int) {
                if (activeSessionToken != token) return
                isListening = false
                onAvatarStateChanged(GativxGuruAvatarState.IDLE)
                onStatusChanged(mapSpeechError(error))
            }

            override fun onResults(results: Bundle?) {
                if (activeSessionToken != token) return
                isListening = false
                val spoken = results
                    ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    ?.firstOrNull()
                    ?.trim()
                    .orEmpty()

                val normalized = spoken.trim().replace(Regex("\\s+"), " ")
                val shortFragment = normalized.lowercase(Locale.ROOT) in setOf("he guru", "hey g", "the guru", "a guru") || (normalized.length <= 5 && normalized.lowercase(Locale.ROOT) !in setOf("hi", "hey", "hello"))
                if (isSpeaking) {
                    onStatusChanged("Voice playback is finishing. Tap the mic again when Guru has stopped.")
                    onAvatarStateChanged(GativxGuruAvatarState.COACHING)
                } else if (normalized.isNotEmpty() && !shortFragment) {
                    onTranscriptReady(normalized)
                } else {
                    onAvatarStateChanged(GativxGuruAvatarState.IDLE)
                    onStatusChanged("Didn't catch that. Tap the mic to try again.")
                }
            }

            override fun onPartialResults(partialResults: Bundle?) {}
            override fun onEvent(eventType: Int, params: Bundle?) {}
        })

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, selectedLanguage.localeTag)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
        }
        recognizer.startListening(intent)
    }

    fun stopListening() {
        activeSessionToken = null
        isListening = false
        speechRecognizer?.cancel()
        speechRecognizer?.destroy()
        speechRecognizer = null
    }

    internal fun speak(text: String, language: GativxGuruLanguage = selectedLanguage) {
        val clean = text.trim()
        if (clean.isEmpty() || !isTtsReady) return
        stopSpeaking()

        val locale = Locale.forLanguageTag(language.localeTag)
        val availability = tts?.isLanguageAvailable(locale) ?: TextToSpeech.LANG_NOT_SUPPORTED
        if (availability < TextToSpeech.LANG_AVAILABLE) {
            onStatusChanged("Voice pack for ${language.localeTag} is not installed on this device.")
            return
        }

        tts?.language = locale
        isSpeaking = true
        tts?.speak(clean, TextToSpeech.QUEUE_FLUSH, null, UUID.randomUUID().toString())
    }

    fun stopSpeaking() {
        isSpeaking = false
        tts?.stop()
    }

    fun release() {
        stopListening()
        stopSpeaking()
        tts?.shutdown()
        tts = null
        isTtsReady = false
    }

    private fun mapSpeechError(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_AUDIO -> "Audio recording error."
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Microphone permission is required."
        SpeechRecognizer.ERROR_NETWORK, SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network error during voice capture."
        SpeechRecognizer.ERROR_NO_MATCH -> "No speech recognized. Please try again."
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "Voice recognizer is busy. Try again in a moment."
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech detected."
        else -> "Voice capture stopped (code $error)."
    }
}
