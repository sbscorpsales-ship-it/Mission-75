# GATIVX implementation tracker

Status date: 2026-12-13. This tracker records observed state, not release claims. PRs #198 (Web), #190 (iOS), and #191 (Android) remain separate and unmerged. STRIDE is outside scope.

| Workstream | Status | Evidence / remaining acceptance |
| --- | --- | --- |
| Web Hub | In progress | The 16-destination Web Hub and existing-account Supabase path pass the Web PR's release and dashboard checks. New owner-approved acronym is being propagated. Need live registered-account tests for profile/goal/activity edits and data persistence after refresh. |
| iOS | In progress | PR #190 has a fresh unsigned IPA candidate. Guru acceptance UI and full iOS workflow are running. Need resulting XCTest reports, HealthKit verification, install/signing and owner iPhone test. |
| Android | In progress / CI failure | PR #191 unit tests passed. Emulator instrumentation process crashed before executing any test (reported 0 tests), so navigation acceptance failed and no fresh APK was produced. Diagnose/retry, then Health Connect and POCO C65 tests. |
| Shared backend and sync | Partial | GATIVX Supabase auth, member-scoped daily records, motion steps and GPS route RPCs exist. Account-wide authoritative profile, goals, nutrition, sleep and hydration contracts, offline conflict handling, and cross-platform change verification remain incomplete. No production migrations were applied. |
| Ikigai and purpose | Partial | GURU can use a saved goal/purpose and provide rule-based next actions. Progressive four-dimension discovery, answer review/approval, resume behavior and resulting 30/90/180/365-day plan are not implemented across platforms. |
| Body composition | Not verified | Do not present BMI/body-fat/lean-mass calculations as complete until validated formulas, sex-specific requirements, history storage and platform tests exist. |
| Activity and workouts | Partial | Native GPS/motion and platform-health pathways exist; web release checks cover GPS session and sync safeguards. Step-only, moving metrics, elevation/calories, offline retry and cross-platform deduplication still need feature evidence. |
| Guru and cloned voice | In progress | Existing local OpenVoice V2/MeloTTS produced a 10.5-second Indian-English clone; voice was generated, not subjectively approved. Local API bridge passed an actual authenticated synthesis run (56.3 seconds to synthesize 7.1 seconds of speech on CPU); it deletes temporary response audio. Hindi/Marathi/Kannada, STT, AI/personality/context/history integration, and actual Web/iOS/Android playback tests remain outstanding. |
| Security | In progress | Local voice endpoints require signed GATIVX access tokens; the service is loopback-only by design. No production deployment, secrets, or account changes. Review CORS/local-origin handling before any app integration. |
| Release | In progress | Fresh unsigned IPA candidate workflow passed for PR #190's current head; Android build/emulator workflow is running. No merge/deployment, signed release or physical-device verification. |

## Voice clone evidence

The separate local Windows project at `H:\GATIVX-Voice\OpenVoice-Voice-Cloner` contains the user's recording, OpenVoice V2 converter checkpoint, MeloTTS Indian-English speaker embedding, cached target embedding and generated WAV. Its app currently binds its Gradio UI to `127.0.0.1:7860`; there was no listener at inspection time. Its local log reports roughly three minutes to generate 10.5 seconds on CPU. The installed MeloTTS build documents English, Spanish, French, Chinese and Japanese; this installation does not establish Hindi, Marathi or Kannada support.

The local bridge source is in `voice-service/`. It does not contain model weights, recordings, tokens or other user secrets. It speaks only English (India) and explicitly declines unsupported languages. It is not yet connected to the app UI or conversational AI. Four bridge unit tests passed; an actual localhost request with a test-signed identity returned a valid 260,652-byte WAV. This was not a real owner login test.

## Acceptance tracker rule

Use these states separately: not started, in progress, implemented, automated tests passed, CI passed, device verified, cross-platform verified, released. A passing build or static check does not advance a feature to device or cross-platform verified.

## Specification note

The owner confirmed the master command expansion: Goal · Action · Transformation · Improvement · Vitality · Excellence. Web, iOS and Android branding updates now follow that decision.

## Multilingual clone investigation

OpenVoice V2 can carry the speaker tone into a language when a suitable language-specific base TTS is supplied; the current installed MeloTTS setup is not that base for Hindi, Marathi or Kannada. The next local candidate is AI4Bharat IndicF5: its official model page documents reference audio plus reference transcript conditioning and includes all three languages. This is a candidate only; speaker similarity, pronunciation, quality and CPU runtime must be tested on the supplied recording before enabling it. The laptop has 11.9 GiB RAM, a 2-core i5-3317U and Intel HD 4000 graphics, so low-latency local multilingual synthesis is a significant risk.
