# GATIVX implementation tracker

Status date: 2026-12-13. This tracker records observed state, not release claims. PRs #198 (Web), #190 (iOS), and #191 (Android) remain separate and unmerged. STRIDE is outside scope.

| Workstream | Status | Evidence / remaining acceptance |
| --- | --- | --- |
| Web Hub | In progress | The 16-destination Web Hub and existing-account Supabase path pass the Web PR's release and dashboard checks. New owner-approved acronym is being propagated. Need live registered-account tests for profile/goal/activity edits and data persistence after refresh. |
| iOS | In progress | PR #190 has a fresh unsigned IPA candidate. Guru acceptance UI and full iOS workflow are running. Need resulting XCTest reports, HealthKit verification, install/signing and owner iPhone test. |
| Android | In progress / CI failure | PR #191 unit tests passed. Emulator instrumentation process crashed before executing any test (reported 0 tests), so navigation acceptance failed and no fresh APK was produced. Diagnose/retry, then Health Connect and POCO C65 tests. |
| Shared backend and sync | Partial | GATIVX Supabase auth, member-scoped daily records, motion steps and GPS route RPCs exist. Account-wide authoritative profile, goals, nutrition, sleep and hydration contracts, offline conflict handling, and cross-platform change verification remain incomplete. No production migrations were applied. |
| Ikigai and purpose | Partial | GURU can use a saved goal/purpose and provide rule-based next actions. Progressive four-dimension discovery, answer review/approval, resume behavior and resulting 30/90/180/365-day plan are not implemented across platforms. |
| Body composition | In progress | Web PR adds a member-scoped historical `body_measurements` contract, manual measurement form/history, BMI, waist ratios and sex-specific US Navy estimates with explicit missing-input handling. Local calculation and Web structural checks pass. Migration is not applied to Supabase; actual authenticated account save/read remains pending migration and live-account verification. iOS/Android UI and shared-record parity remain pending. |
| Activity and workouts | Partial | Native GPS/motion and platform-health pathways exist; web release checks cover GPS session and sync safeguards. Step-only, moving metrics, elevation/calories, offline retry and cross-platform deduplication still need feature evidence. |
| Guru and cloned voice | In progress | Existing local OpenVoice V2/MeloTTS produced a 10.5-second Indian-English clone; voice was generated, not subjectively approved. Local bridge passed authenticated TTS synthesis (56.3 seconds for 7.1 seconds of speech) and authenticated local Whisper STT (English tested on the supplied recording; recording temp removed). IndicF5 dependencies are installed in a separate local environment, but its model is gated; no model access token is configured. Hindi/Marathi/Kannada STT quality, their TTS voice similarity, AI/personality/context/history integration, and actual Web/iOS/Android playback tests remain outstanding. |
| Security | In progress | Local voice endpoints require signed GATIVX access tokens; the service is loopback-only by design. No production deployment, secrets, or account changes. Review CORS/local-origin handling before any app integration. |
| Release | In progress | Fresh unsigned IPA candidate workflow passed for PR #190's current head; Android build/emulator workflow is running. No merge/deployment, signed release or physical-device verification. |

## Voice clone evidence

The separate local Windows project at `H:\GATIVX-Voice\OpenVoice-Voice-Cloner` contains the user's recording, OpenVoice V2 converter checkpoint, MeloTTS Indian-English speaker embedding, cached target embedding and generated WAV. Its app currently binds its Gradio UI to `127.0.0.1:7860`; there was no listener at inspection time. Its local log reports roughly three minutes to generate 10.5 seconds on CPU. The installed MeloTTS build documents English, Spanish, French, Chinese and Japanese; this installation does not establish Hindi, Marathi or Kannada support.

The local bridge source is in `voice-service/`. It does not contain model weights, recordings, tokens or other user secrets. It speaks only English (India) and explicitly declines unsupported cloned TTS languages. Authenticated English speech-to-text was tested locally against the supplied recording and the temporary audio was deleted. It is not yet connected to the app UI or conversational AI. Five bridge unit tests passed; the live localhost requests used a test-signed identity, not a real owner login.

## Acceptance tracker rule

Use these states separately: not started, in progress, implemented, automated tests passed, CI passed, device verified, cross-platform verified, released. A passing build or static check does not advance a feature to device or cross-platform verified.

## Specification note

The owner confirmed the master command expansion: Goal · Action · Transformation · Improvement · Vitality · Excellence. Web, iOS and Android branding updates now follow that decision.

## Body composition implementation evidence

The Web PR migration `20261213090000_add_member_body_measurements.sql` adds one row per account per measurement date and authenticated-member RLS. The Web UI reads and writes only with the signed-in user's Supabase session, shows saved history, and does not invent body-fat values when required profile or measurements are absent. US Navy estimate tests cover male/female equations, BMI, ratios and invalid/missing values. The migration has not been applied to the production Supabase project, so cloud persistence is not yet verified. The implementation currently exists only in the Web PR; native platform parity is pending.

## Multilingual clone investigation

OpenVoice V2 can carry speaker tone when paired with a suitable language-specific base TTS; the current MeloTTS setup is not that base for Hindi, Marathi or Kannada. AI4Bharat IndicF5 is the strongest local candidate found: its model card documents reference audio and transcript conditioning and includes all three languages. Package dependencies are installed in isolated `H:\GATIVX-Voice\indicf5-venv`, but the weights require a signed-in Hugging Face user to accept access conditions; no token is configured, so no download or inference was attempted. Speaker similarity, pronunciation, quality and CPU runtime remain untested. The laptop has 11.9 GiB RAM, a 2-core i5-3317U and Intel HD 4000 graphics, so low-latency local multilingual synthesis is a significant risk.
