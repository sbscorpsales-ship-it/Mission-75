# GATIVX implementation tracker

Status date: 2026-12-13. This tracker records observed state, not release claims. PRs #198 (Web), #190 (iOS), and #191 (Android) remain separate and unmerged. STRIDE is outside scope.

| Workstream | Status | Evidence / remaining acceptance |
| --- | --- | --- |
| Web Hub | In progress | The 16-destination Web Hub and existing-account Supabase path pass the latest release, Web Hub and dashboard CI on the current Web PR head. Body-measurement form and formula checks pass locally; the new shared migration still needs approved rollout and real registered-account persistence verification. |
| iOS | In progress | PR #190 adds the shared body-measurement API, history UI and US Navy calculation tests. Latest unit/UI and IPA workflows are pending. Need HealthKit verification, device installation and owner iPhone test. |
| Android | In progress / CI pending | PR #191 adds the shared body-measurement API, history UI and US Navy calculation tests; local Android safeguards pass. New Android build/emulator run is pending. Previous run's instrumentation process crashed before executing any test (reported 0 tests), so navigation acceptance failed and no APK was produced. Health Connect and POCO C65 tests remain. |
| Shared backend and sync | Partial | GATIVX Supabase auth, member-scoped daily records, motion steps and GPS route RPCs exist. Account-wide authoritative profile, goals, nutrition, sleep and hydration contracts, offline conflict handling, and cross-platform change verification remain incomplete. No production migrations were applied. |
| Ikigai and purpose | Partial | GURU can use a saved goal/purpose and provide rule-based next actions. Progressive four-dimension discovery, answer review/approval, resume behavior and resulting 30/90/180/365-day plan are not implemented across platforms. |
| Body composition | In progress | Web, iOS and Android now share the proposed `body_measurements` REST contract and matching manual history UI, BMI, waist ratios and sex-specific US Navy estimates with explicit missing-input handling. Web/local formula tests pass; iOS XCTest and Android JVM tests are added and CI is pending. Migration is not applied to Supabase; actual authenticated account save/read and cross-platform verification remain pending. |
| Activity and workouts | Partial | Native GPS/motion and platform-health pathways exist; web release checks cover GPS session and sync safeguards. Step-only, moving metrics, elevation/calories, offline retry and cross-platform deduplication still need feature evidence. |
| Guru and cloned voice | In progress | Owner says the existing clone sample sounds recognizable but needs tuning; it is not approved. Local bridge passed authenticated TTS synthesis (56.3 seconds for 7.1 seconds of speech) and authenticated local Whisper STT (English tested on the supplied recording; recording temp removed). Owner can accept IndicF5's gated Hugging Face terms, but acceptance/weight access has not yet been verified. Hindi/Marathi/Kannada STT quality, clone similarity, AI/personality/context/history integration, and actual Web/iOS/Android playback tests remain outstanding. |
| Security | In progress | Local voice endpoints require signed GATIVX access tokens; the service is loopback-only by design. No production deployment, secrets, or account changes. Review CORS/local-origin handling before any app integration. |
| Release | In progress | Latest iOS test, IPA and Android CI workflows are running for the updated native PR heads. Previous unsigned iPhone IPA candidate passed, but new native body-measurement changes are not yet validated by CI. No merge/deployment, signed release or physical-device verification. |

## Voice clone evidence

The separate local Windows project at `H:\GATIVX-Voice\OpenVoice-Voice-Cloner` contains the user's recording, OpenVoice V2 converter checkpoint, MeloTTS Indian-English speaker embedding, cached target embedding and generated WAV. Its app currently binds its Gradio UI to `127.0.0.1:7860`; there was no listener at inspection time. Its local log reports roughly three minutes to generate 10.5 seconds on CPU. The installed MeloTTS build documents English, Spanish, French, Chinese and Japanese; this installation does not establish Hindi, Marathi or Kannada support.

The local bridge source is in `voice-service/`. It does not contain model weights, recordings, tokens or other user secrets. It speaks only English (India) and explicitly declines unsupported cloned TTS languages. Authenticated English speech-to-text was tested locally against the supplied recording and the temporary audio was deleted. It is not yet connected to the app UI or conversational AI. Five bridge unit tests passed; the live localhost requests used a test-signed identity, not a real owner login.

## Acceptance tracker rule

Use these states separately: not started, in progress, implemented, automated tests passed, CI passed, device verified, cross-platform verified, released. A passing build or static check does not advance a feature to device or cross-platform verified.

## Specification note

The owner confirmed the master command expansion: Goal · Action · Transformation · Improvement · Vitality · Excellence. Web, iOS and Android branding updates now follow that decision.

## Body composition implementation evidence

The Web PR migration `20261213090000_add_member_body_measurements.sql` adds one row per account per measurement date and authenticated-member RLS. Web, iOS and Android clients now read and write the same table using the signed-in member's token, show history, and leave estimates unavailable when required profile or measurements are absent. Matching US Navy formula tests cover male/female equations, BMI, ratios and invalid/missing values. The migration has not been applied to the Supabase project, so authenticated cloud persistence is not yet verified. The clients do not yet have a reliable offline retry queue for these new manual measurement writes; that remains an explicit gap.

## Multilingual clone investigation

OpenVoice V2 can carry speaker tone when paired with a suitable language-specific base TTS; the current MeloTTS setup is not that base for Hindi, Marathi or Kannada. AI4Bharat IndicF5 is the strongest local candidate found: its model card documents reference audio and transcript conditioning and includes all three languages. Package dependencies are installed in isolated `H:\GATIVX-Voice\indicf5-venv`, but the weights require a signed-in Hugging Face user to accept access conditions; no token is configured, so no download or inference was attempted. Speaker similarity, pronunciation, quality and CPU runtime remain untested. The laptop has 11.9 GiB RAM, a 2-core i5-3317U and Intel HD 4000 graphics, so low-latency local multilingual synthesis is a significant risk.
