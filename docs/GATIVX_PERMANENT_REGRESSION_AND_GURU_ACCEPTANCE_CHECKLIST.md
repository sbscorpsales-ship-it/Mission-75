# GATIVX Permanent Regression & Release Acceptance Checklist

**Purpose:** Keep one durable, evidence-based checklist for GATIVX. A test is only marked complete after it passes on the exact commit under review. On pass, retain the completed item as strikethrough with the commit, workflow/test evidence and date. Never mark a feature passed from UI appearance or a previous commit alone.

**Current audit base:** PR #210 head `4be40ab0c4dd210fce01fb4fd185e228e7ba59b7`  
**Status:** PR #210 is open and unmerged. This checklist is a companion audit branch; it does not change or merge PR #210.

## Status legend

- `[ ]` Not yet proven / outstanding.
- `[x] ~~...~~` Passed on the exact referenced commit; evidence must be recorded.
- `[!] ...` Failed or blocked; keep open until corrected and retested.

## A. Permanent activity and health regression gates

### Activity lifecycle and persistence
- [ ] Start and complete a step-only walk with GPS disabled; saved record must contain valid steps, duration and source attribution.
- [ ] Start and complete a GPS walk; route points, distance, duration and moving time must persist.
- [ ] Pause/resume; paused time must not inflate moving time or distance.
- [ ] Finish & Save; verify success only after durable local write and read-back.
- [ ] Force-close/relaunch; completed activity remains visible with unchanged values.
- [ ] Reopen an activity; detail view matches the stored record.
- [ ] Retry a failed upload; one logical activity creates one server record.
- [ ] Switch authenticated accounts; pending records never leak or upload under another account.
- [ ] Test background/locked-screen tracking and permission revocation/recovery on physical devices.

### Step totals, distance and reports
- [ ] Reconcile Core Motion daily totals, activity-session steps, HealthKit totals and imported legacy totals by source and day.
- [ ] Prove session steps are not added twice when already included in daily Core Motion totals.
- [ ] Keep Core Motion distance and GPS route distance separately labelled; never sum them as one distance.
- [ ] Verify local-day/time-zone boundaries, midnight rollover and daylight-saving-safe date handling.
- [ ] Reconcile seven-day report totals against raw daily records and saved sessions.
- [ ] Verify streak logic, goal changes, incomplete/deleted/imported records and empty-data states.
- [ ] Verify all report values after refresh, sign-out/sign-in and a second device sync.

### Hydration and Apple Health
- [ ] Concurrent water events from Web/iOS/Android produce an exact atomic total without lost updates.
- [ ] Retry after an unknown network response reuses the same idempotency key and does not double-add.
- [ ] Pending water events remain scoped to the authenticated account during account switching.
- [ ] Apple Health permissions, read/write types and denial/revocation states are explicit and tested.
- [ ] Workout and distance exports are de-duplicated; no HealthKit/Core Motion double counting.
- [ ] Verify real device HealthKit read/write behaviour; simulator-only evidence is not sufficient.

## B. Guru Mode — product contract

### Intended role and domain boundary
Guru is a natural, two-way conversational wellness coach and mentor inside GATIVX—not a fixed menu of canned commands and not a general-purpose assistant.

**Allowed topics**
- GATIVX app usage, dashboard, goals, missions, activity and progress.
- Walking, running, strength training, gym routines, mobility, stretching and recovery habits.
- Nutrition, food choices, meal planning, hydration and healthy routines (general coaching, not clinical prescriptions).
- Yoga, pranayama/breathing, meditation, mindfulness, tai chi and gentle movement.
- Sleep routines, motivation, consistency, habit formation, Ikigai and wellness goal-setting.

**Out-of-scope topics**
- General-purpose discussion unrelated to GATIVX or wellness.
- Diagnosis, treatment decisions, medication or supplement prescriptions, interpretation that substitutes for a clinician, or emergency triage.
- If a user moves outside scope, Guru should politely redirect: “I’m here to help with your GATIVX fitness and wellness journey. I’m not authorised to advise on that topic.”

### Conversational behaviour
- [ ] Replace keyword-only canned reply routing with a genuinely conversational response engine.
- [ ] Handle natural phrasing, follow-up questions, corrections, clarifications and multi-turn context—not just exact trigger words.
- [ ] Ground personal answers in the signed-in member’s actual profile, goals and measured GATIVX data; state clearly when a value is unavailable.
- [ ] Ask a short clarifying question when the request is ambiguous or necessary information is missing.
- [ ] Keep coaching practical, encouraging, non-judgmental and proportionate; do not invent activity, nutrition or health measurements.
- [ ] Enforce the wellness-only boundary on every turn, including follow-ups and attempts to redirect the conversation.
- [ ] Preserve account isolation: one member must never see another member’s Guru history or profile context.
- [ ] Do not expose secrets or privileged AI credentials in the iOS, Android or Web client. Any remote model access must use a secured server-side integration and approved configuration.

### Voice and language
- [ ] English, Hindi, Marathi and Kannada speech recognition tested on supported physical devices.
- [ ] Replies are generated in the selected/requested language; language changes do not mislabel earlier messages.
- [ ] Auto-speak plays the complete response; manual replay and immediate stop both work.
- [ ] Listening → transcription → submit → reply → speech lifecycle works repeatedly without stale audio-engine state.
- [ ] Incoming call, app backgrounding, interruption and audio-route changes recover safely.
- [ ] Text fallback remains available when speech permission or language recognition is unavailable.
- [ ] Confirm actual audible playback on a physical iPhone; avatar animation or a “Speaking” label alone is not proof.

### Guru acceptance tests
- [ ] “How am I doing today?” uses real available steps, activity, hydration and goals without fabricating missing values.
- [ ] Follow-up “What should I do next?” uses the immediately preceding conversation context.
- [ ] A user can ask a wellness question in ordinary conversational language that does not contain a predefined keyword.
- [ ] A yoga / tai chi / breathing / mobility question receives an in-scope coaching response.
- [ ] An unrelated general-knowledge question receives the polite scope-boundary response.
- [ ] A medical diagnosis or medication request receives a safe non-medical boundary and appropriate direction to a qualified professional.
- [ ] A member with no recorded data receives an honest “not available” response, not a guessed number.
- [ ] Switch between EN/HI/MR/KN mid-session; subsequent transcript, reply and audio language remain aligned.
- [ ] Switch accounts; conversation history and personal context are isolated.

## C. Branding, navigation and release quality
- [ ] Approved GATIVX logo, Day splash and Night splash originals are used without redesign, recolouring, cropping or substitution.
- [ ] Full-screen splash preserves original aspect ratio and is legible on supported iPhone sizes.
- [ ] Dashboard rings and approved Design C layout remain visually unchanged unless a separately approved correction is required.
- [ ] Day/Night/System preference persists after relaunch and is consistent across all modules.
- [ ] Registered-member release gate and account switching remain correct; no guest data leaks into member records.
- [ ] All 16 modules and About navigation open, render, return and preserve state correctly.
- [ ] Accessibility labels, Dynamic Type, safe areas and touch targets are checked on device.
- [ ] iOS unit tests, UI tests, simulator build and unsigned IPA packaging pass on the same commit.
- [ ] Android unit tests, instrumentation tests and APK packaging pass on the same commit.
- [ ] Web Hub smoke, account-isolation and refresh-retention tests pass on the same commit.
- [ ] Physical-device acceptance is recorded separately from CI/simulator success.
- [ ] No merge, deployment or public release until the required gates pass and owner approval is recorded.

## D. Evidence recorded for PR #210 head

Exact head: `4be40ab0c4dd210fce01fb4fd185e228e7ba59b7`

- [x] ~~Focused Guru Mode full-screen UI retest passed on this head.~~ Evidence: [workflow run 50503423404](https://github.com/sbscorpsales-ship-it/Mission-75/actions/runs/50503423404), completed 19 Dec 2026. **Scope:** focused UI test only; it does not prove conversational intelligence or audible multilingual playback.
- [x] ~~Android CI passed on this head.~~ Evidence: [workflow run 50503423398](https://github.com/sbscorpsales-ship-it/Mission-75/actions/runs/50503423398), completed 19 Dec 2026. **Scope:** CI only; physical POCO C65 acceptance remains separate.
- [x] ~~Web Hub refinement checks passed on this head.~~ Evidence: [workflow run 50503423399](https://github.com/sbscorpsales-ship-it/Mission-75/actions/runs/50503423399), completed 19 Dec 2026.
- [!] Unsigned IPA candidate workflow failed on this head. Evidence: [workflow run 50503423425](https://github.com/sbscorpsales-ship-it/Mission-75/actions/runs/50503423425). The failing step is “Verify free-sideload permissions and entitlements”; no artifact was uploaded.
- [!] iOS CI failed on this head. Evidence: [workflow run 50503423400](https://github.com/sbscorpsales-ship-it/Mission-75/actions/runs/50503423400). The workflow reports failures in free-sideload configuration, real-time tracking safeguards, simulator privacy/entitlement checks and complete release validation.
- [!] Web release checks failed on this head. Evidence: [workflow run 50503423401](https://github.com/sbscorpsales-ship-it/Mission-75/actions/runs/50503423401).
- [ ] Physical iPhone test of Guru microphone, actual audio playback, language switching and interruption recovery.
- [ ] Complete activity-save/read-back, seven-day report reconciliation and cross-device sync tests against approved non-production data.

## E. Source-code finding — Guru Mode

At PR #210 head, `GATIVXGuruVoiceCoordinator.submitText` calls `GATIVXGuruVoiceResponder.reply`. The responder routes using fixed keyword checks for hydration, steps, purpose, diet and recovery, then returns predefined language-specific templates or a fixed next-action prompt.

The app already has useful foundations: Speech recognition, AVSpeechSynthesizer, four language selections, per-account local conversation storage and focused UI/unit tests. These foundations do **not** yet establish the requested natural conversational intelligence or a reliable wellness-only policy boundary.

**Implementation direction:** preserve the working voice/UI/account-isolation foundations; replace the template responder behind a testable provider interface; enforce wellness scope and safety before returning content; ground context in real GATIVX data; keep model credentials server-side; and add deterministic tests for allowed, disallowed, missing-data, multilingual and account-isolation cases. Do not claim this is complete until a real conversational provider is connected and tested.

## F. Rules for maintaining this checklist

1. Never tick a test because code was written; tick it only after the test passes.
2. Record the exact commit SHA, workflow/run URL, test name and date beside every completed item.
3. A pass on an earlier commit does not carry forward to a new head unless the test is rerun there.
4. A failed or cancelled run remains open; rerun after the defect is fixed.
5. Keep physical-device checks separate from simulator and static-source checks.
6. Do not delete failed evidence. Preserve it and add the successful rerun beside it.
7. Do not merge or deploy from this checklist branch. The PR is an evidence/acceptance companion only.
