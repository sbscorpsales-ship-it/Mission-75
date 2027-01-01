import AVFoundation
import Foundation
import Speech
import SwiftUI

@MainActor
final class GATIVXGuruVoiceCoordinator: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var selectedLanguage: GATIVXGuruLanguage = .marathi
    @Published var messages: [GATIVXGuruConversationMessage] = []
    @Published var draftInput: String = ""
    @Published var isListening = false
    @Published var isSpeaking = false
    @Published var autoSpeakResponses = true
    @Published var voiceStatus = "Tap the mic to speak or type below in English, Hindi, Marathi or Kannada."
    @Published var avatarState: GuruGatiVisualState = .idle

    private let store: GATIVXGuruConversationStore
    private var currentOwnerID: String?
    private let synthesizer = AVSpeechSynthesizer()
    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    init(store: GATIVXGuruConversationStore = GATIVXGuruConversationStore()) {
        self.store = store
        super.init()
        self.synthesizer.delegate = self
    }

    func bindAccountScope(_ ownerID: String?) {
        let normalized = ownerID?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized != currentOwnerID else { return }
        stopListening(submitIfReady: false, context: nil)
        stopSpeaking()
        currentOwnerID = normalized
        let storedLanguage = store.loadLanguage(for: normalized)
        selectedLanguage = GATIVXGuruLanguage.supportedCases.contains(storedLanguage) ? storedLanguage : .marathi
        messages = store.loadMessages(for: normalized)
        draftInput = ""
        voiceStatus = "Private Guru conversation loaded for this member."
        avatarState = .idle
    }

    func setLanguage(_ language: GATIVXGuruLanguage) {
        guard GATIVXGuruLanguage.supportedCases.contains(language) else { return }
        selectedLanguage = language
        store.saveLanguage(language, for: currentOwnerID)
        if isListening {
            stopListening(submitIfReady: false, context: nil)
        }
        if isSpeaking {
            stopSpeaking()
        }
    }

    func submitText(_ text: String, context: GATIVXGuruConversationContext) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if isListening {
            stopListening(submitIfReady: false, context: nil)
        }
        let userMessage = GATIVXGuruConversationMessage(
            role: .member,
            text: trimmed,
            language: selectedLanguage
        )
        avatarState = .thinking
        let previousReplies = messages.filter { $0.role == .guru }.suffix(6).map(\.text)
        let replyText = GATIVXGuruVoiceResponder.reply(
            to: trimmed,
            language: selectedLanguage,
            context: context,
            previousReplies: previousReplies
        )
        let guruMessage = GATIVXGuruConversationMessage(
            role: .guru,
            text: replyText,
            language: selectedLanguage
        )
        messages.append(userMessage)
        messages.append(guruMessage)
        draftInput = ""
        persistMessages()
        if autoSpeakResponses {
            speak(replyText)
        } else {
            avatarState = .coaching
        }
    }

    func clearConversation() {
        stopSpeaking()
        messages = []
        store.clearMessages(for: currentOwnerID)
        voiceStatus = "Cleared this member's Guru conversation."
        avatarState = .idle
    }

    func toggleListening(context: GATIVXGuruConversationContext) {
        if isListening {
            stopListening(submitIfReady: true, context: context)
        } else {
            startListening()
        }
    }

    func toggleSpeakLastReply() {
        if isSpeaking {
            stopSpeaking()
            return
        }
        guard let lastReply = messages.last(where: { $0.role == .guru }) else {
            voiceStatus = "Ask Guru a question first to hear a spoken response."
            return
        }
        speak(lastReply.text, language: lastReply.language)
    }

    func speak(_ text: String, language: GATIVXGuruLanguage? = nil) {
        let cleanText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanText.isEmpty else { return }
        stopSpeaking()
        let activeLanguage = language ?? selectedLanguage
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            // Continue with default synthesizer session if configuration fails on simulator.
        }
        let utterance = AVSpeechUtterance(string: cleanText)
        guard let voice = AVSpeechSynthesisVoice(language: activeLanguage.localeIdentifier) else {
            isSpeaking = false
            avatarState = .idle
            voiceStatus = "A \(activeLanguage.nativeLabel) speech voice is not installed or available on this iPhone. Install an Apple voice for this language in Settings, then try again."
            return
        }
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        isSpeaking = true
        avatarState = .speaking
        voiceStatus = "Speaking in \(activeLanguage.nativeLabel)…"
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        if !isListening {
            avatarState = .idle
        }
    }

    private func startListening() {
        stopSpeaking()
        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard authStatus == .authorized else {
                    self.voiceStatus = "Speech recognition permission is off. Type your message below—text fallback is always ready."
                    self.avatarState = .idle
                    return
                }
                AVAudioApplication.requestRecordPermission { [weak self] granted in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        guard granted else {
                            self.voiceStatus = "Microphone access is off. Type your message below—text fallback is always ready."
                            self.avatarState = .idle
                            return
                        }
                        self.beginAudioRecognition()
                    }
                }
            }
        }
    }

    private func beginAudioRecognition() {
        let locale = Locale(identifier: selectedLanguage.localeIdentifier)
        guard let recognizer = SFSpeechRecognizer(locale: locale),
              recognizer.isAvailable else {
            voiceStatus = "Voice recognition is unavailable right now for \(selectedLanguage.nativeLabel). Type your message below."
            avatarState = .idle
            return
        }

        stopListening(submitIfReady: false, context: nil)

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true

            let inputNode = engine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            guard recordingFormat.sampleRate > 0 else {
                voiceStatus = "Microphone input is unavailable on this device. Use text input below."
                return
            }

            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
            }

            engine.prepare()
            try engine.start()

            self.audioEngine = engine
            self.recognitionRequest = request
            self.isListening = true
            self.avatarState = .listening
            self.voiceStatus = "Listening in \(selectedLanguage.nativeLabel)… tap Stop when finished."

            self.recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let result {
                        self.draftInput = result.bestTranscription.formattedString
                    }
                    if error != nil || (result?.isFinal ?? false) {
                        self.teardownAudioEngine()
                    }
                }
            }
        } catch {
            teardownAudioEngine()
            voiceStatus = "Could not start voice input (\(error.localizedDescription)). Type your message below."
        }
    }

    private func stopListening(submitIfReady: Bool, context: GATIVXGuruConversationContext?) {
        let capturedText = draftInput.trimmingCharacters(in: .whitespacesAndNewlines)
        teardownAudioEngine()
        if submitIfReady, !capturedText.isEmpty, let context {
            submitText(capturedText, context: context)
        } else if !isSpeaking {
            avatarState = .idle
        }
    }

    private func teardownAudioEngine() {
        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        audioEngine = nil
        recognitionRequest = nil
        recognitionTask = nil
        isListening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func persistMessages() {
        do {
            try store.saveMessages(messages, for: currentOwnerID)
        } catch {
            voiceStatus = error.localizedDescription
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isSpeaking = false
            if !self.isListening {
                self.avatarState = .idle
            }
            self.voiceStatus = "Spoken response complete."
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.isSpeaking = false
            if !self.isListening {
                self.avatarState = .idle
            }
        }
    }
}
