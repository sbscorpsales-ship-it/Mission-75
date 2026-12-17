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


## Founder-requested Web Hub health metrics + branding audit (2026-12-13)

**Audit scope:** source inspection of `web-hub.html` on `main` (commit `21043b90812b10be779eebfe8bfde2b26eaa6b57`), current Web draft PR #198 head (`90560140731c2f0d5b0fbeebd433abe52dade222`), and hydration draft PR #195 head (`d460609643e7866547cf1eea019913dd926140ea`). The hosted Pages URL could not be retrieved by the available web inspection client in this run, so this is a code/data-flow audit, not a claim of live-browser visual verification.

### Confirmed source findings

1. **Sidebar logo — still incorrect in PR #198 head.** The sidebar still loads `gativx-logo.svg` at `web-hub.html` line 573. Replace it with the founder-approved orange/navy GATIVX master artwork supplied on 2026-12-13. Preserve the full aspect ratio; create a readable compact sidebar lock-up (approved symbol + wordmark) rather than cropping the square master into a distorted icon. Verify desktop expanded sidebar and mobile collapsed sidebar, alt text, and cache-busted asset URL. Do not use a generated approximation.
2. **Heart rate — confirmed nonfunctional in Web Hub data contract.** In PR #198, `updateData()` explicitly assigns `heartRate:null`; status is hard-coded to `Not in shared data`. The current `daily_logs` select does not request a heart-rate field and the shared contract currently documents HR/SpO₂/BP/sleep stages as unavailable. Audit native iOS HealthKit and Android Health Connect read/permission paths and the actual Supabase schema before designing a safe, account-scoped shared record contract. Implement resting/current HR only when genuine timestamped readings and source metadata exist; otherwise show a precise unavailable/permission state. Never fabricate.
3. **Active calories — partially wired, not proven end-to-end.** Web reads `daily_logs.active_energy_kcal` and its source/update metadata. The UI remains blank if there is no saved daily value. Verify iOS HealthKit active-energy reads, Android Health Connect active-calorie reads, write/sync pipeline, units, date/time-zone bucketing, stale-value handling and member isolation. Clearly distinguish measured/imported from estimated exercise calories; do not infer a value from steps unless an approved formula and label are provided.
4. **Hydration — implementation exists only in draft PR #195.** Its current branch includes 250/500 ml and custom entry, account-scoped writes and a conditional compare-and-set retry loop (four attempts) to reduce concurrent lost updates. This is stronger than the original read-add-write implementation. It remains unmerged and is not present on `main` or the separate PR #198 head. Reconcile the PRs without dropping either change; add cross-tab / Web+iOS+Android concurrency tests and verify today's total and history after reload. Do not claim mobile sync until native clients are verified against the same `daily_logs.water_ml` contract.
5. **Body fat / body composition — partial draft implementation in PR #198.** The branch adds a manual measurement form/history and a US Navy circumference estimate module with male/female and missing-input tests. The new `body_measurements` table migration includes authenticated-member RLS and one-row-per-member-per-date uniqueness, but the migration explicitly says it has NOT been applied to hosted Supabase. The UI itself says measurements are unavailable until migration. Apply only through the approved migration workflow after schema/security review, then verify authenticated save/read/update, account isolation, history and iOS/Android interoperability. Ensure profile sex and measurement consent/units are handled correctly; distinguish estimated body-fat percentage from measured values. Existing BMI/waist metrics must use the same latest valid measurement record.
6. **Data contract / refresh.** Web uses authenticated Supabase reads with 60-second refresh and visibility refresh. Audit all required select columns, error handling, account switching and date boundaries. A query error must not be converted into a normal empty/no-record state. Add visible source/last-updated labels and per-metric status.
7. **Integration risk.** PR #195 and PR #198 both change `web-hub.html` from different branches. Do not merge either blindly. Rebase/stack or make one integration branch, resolve conflicts, run the full Web Hub checks, and verify the final combined file includes hydration CAS + body-measurement UI + approved logo.
8. **Live verification limitation.** The public GitHub Pages URL was not accessible to the inspection client. After CI, use a real browser/Playwright against the deployed preview and then production URL; capture desktop and mobile screenshots and test with a registered account. Do not mark deployed or visually verified based only on source inspection.

### Immediate Codex execution request

- Treat this as a current-version defect correction under the existing frozen requirements in this issue; no new features or redesign.
- Create one coordinated Web Hub integration PR based on the latest relevant heads. Include approved logo asset, correct sidebar layout, hydration PR #195, body composition PR #198, and any required safe contract corrections.
- Investigate and implement real HR + active-energy data paths across iOS HealthKit / Android Health Connect / shared Supabase only where existing platform permissions and schema permit. If backend/schema changes are needed, propose migration + RLS + tests; do not silently apply a production migration or invent data.
- Update the implementation tracker with each item and evidence. Add regression tests for data-source mapping, date/time-zone boundaries, missing/denied permissions, account isolation, save/read persistence, hydration concurrent writes, body-fat formula inputs and UI status.
- Run relevant scripts and CI. Then test authenticated Web Hub at desktop and mobile widths, including refresh/reload and account switching. Attach screenshots, logs, exact commit/PR, test results and deployment URL.
- Keep PR draft/unmerged until review, migration approval (if needed), CI and browser acceptance pass. Do not claim complete merely because cards render.

**Current status at audit:** logo replacement not committed; HR contract absent; active calories are wired to a field but upstream sync unverified; hydration fix exists in unmerged PR #195 with CAS retry; body composition exists in unmerged PR #198 but its database migration is unapplied. No production deployment or live visual acceptance is claimed.


## Founder-approved Universal Smart Wearable & Health Synchronisation (2026-12-13)

**Decision:** GATIVX must provide one extensible, account-centred health-data integration architecture. Do not implement disconnected one-off wearable features or re-write metric pipelines for each device. A member's GATIVX identity is the account identity for their GATIVX health history. Once a supported source is linked and the required OS/provider permissions are granted, supported measurements synchronise automatically and become available to every signed-in GATIVX client for that same account.

### Required connection and member experience

- Add a single **Connected Health Sources / Wearables** management area in Settings/Profile, with source name, connection state, last successful sync, permissions, supported metrics, errors and disconnect/reconnect controls.
- First connection: explain and request the relevant native OS permission or provider OAuth consent. Store a member-scoped source link and provider account reference securely. Never ask for or store wearable-provider passwords.
- Returning session / another GATIVX device: resolve the same authenticated GATIVX member, load the member's existing health history and linked-source state, and resume eligible sync automatically. Do not prompt to connect again when the same source link is already active and permission/token is still valid.
- A new physical phone may require its own OS-level HealthKit / Health Connect permission grant; explain this platform security requirement clearly. The GATIVX account link and cloud health history must not be duplicated or reset.
- Provide a manual **Sync now** action and clear status, but background/automatic sync is the default where the OS/provider permits it. Handle revocation, expired OAuth, offline mode and provider rate limits gracefully.
- A source must only show connected after consent, token/permission verification and a successful read test. Never show false success.

### One canonical integration architecture (avoid future rewrites)

1. **Provider adapters:** stable adapter interface for Apple HealthKit (including Apple Watch data exposed through HealthKit), Android Health Connect (including supported Wear OS/device integrations), and future direct provider adapters such as Garmin, Fitbit and Samsung Health where official supported APIs/permissions allow. Add adapters without changing dashboard, analytics or metric consumers.
2. **Canonical health record contract:** normalize records into typed, source-attributed observations: member ID, metric type, value, unit, start/end or observed timestamp, timezone/offset, source/provider/device identifier, external record ID, sync/import time, permission/consent state and quality/metadata. Preserve original source identity and provenance.
3. **Canonical metric types:** resting heart rate and time-series heart rate; active energy (kcal) distinct from basal energy; steps; walking/running distance; workouts and duration; weight; body measurements/body-fat (clearly distinguish measured vs calculated estimates); sleep duration/stages when supported; hydration (manual or provider-sourced, with provenance); blood pressure, SpO2 and other values only when a connected source genuinely provides them. Unsupported metrics remain explicitly unavailable.
4. **Shared account store:** persist normalized observations under the authenticated GATIVX user ID with strict row-level security and account isolation. All GATIVX clients read the same canonical history. Device-local caches are caches/outboxes only, never competing authorities.
5. **Incremental, idempotent sync engine:** provider cursors/watermarks, external record IDs, stable deduplication keys, upserts, bounded retries/backoff, offline outbox, tombstone/deletion handling where source APIs support it, and conflict policy that preserves provenance. Replaying a sync must never double-count calories, distance, steps, workouts or water.
6. **Metric aggregation layer:** dashboard, Health & Vitals, Activity, Hydration, Nutrition/Reports and insights consume the canonical service, not provider-specific tables or duplicated formulas. Daily totals use one documented timezone/day-boundary policy and metric-specific aggregation rules.
7. **Security and lifecycle:** least-privilege permissions, explicit consent, encrypted provider tokens/secrets, server-side token handling for cloud APIs, revocation/disconnect, account deletion/export policy, audit logs and no cross-account leakage. Never collect provider credentials or infer health readings.

### Platform boundaries that must be explained honestly

- Apple Watch data commonly reaches GATIVX through the iPhone HealthKit permission pathway; an Apple Watch does not automatically grant GATIVX access merely because the user signs into GATIVX.
- Android wearables can contribute through Health Connect when the wearable/vendor app writes the supported records and the user grants GATIVX the corresponding read permissions.
- Direct Garmin/Fitbit/Samsung or other cloud-provider integration requires each provider's official supported API, its own one-time OAuth/link consent, developer approval/availability and applicable quotas. A GATIVX username/password alone cannot authorise a third-party provider.
- Native permissions are device/OS scoped and may need granting again on a new physical device. The GATIVX member account link, canonical cloud records and history remain shared; do not ask users to re-enter measurements.
- Background execution frequency is governed by iOS/Android and provider limits; do not promise instantaneous or continuous background delivery where the OS does not guarantee it.

### Mandatory acceptance matrix

Test one member with a supported wearable/source and verify:
1. Connect and grant permission once; a genuine read succeeds and source status is accurate.
2. Import HR/resting HR, active energy, steps, workouts, weight and sleep only where that source actually exposes them; retain timestamps, units and source labels.
3. Re-run sync repeatedly and prove no duplicate totals or records.
4. Open the same GATIVX account on another supported phone/client: existing canonical history appears without re-entering measurements or re-linking an already account-linked cloud provider.
5. Verify required new-device OS permission separately and explain it without creating a duplicate source/account.
6. Revoke permission, expire OAuth, go offline, reconnect and retry; show truthful status and recover without data loss.
7. Test two providers reporting overlapping metrics; apply documented deduplication/source precedence without double counting.
8. Verify timezone/day-boundary, account switching, RLS isolation, export/disconnect and supported deletion behavior.
9. Test on iPhone/HealthKit + Apple Watch, Android/Health Connect + a supported wearable, and Web Hub viewing the same account history. Direct provider adapters require their own real provider test account/device evidence.

### Delivery instruction

This is a current-version architecture and quality requirement, not permission to expand into unrelated features or redesign approved screens. Audit the existing native HealthKit and Health Connect implementations and Supabase schema first. Reuse working provider code and route it through the canonical contract; refactor only where necessary to avoid parallel/duplicated pipelines. Propose schema migrations, RLS and tests before any production migration. Update the same tracker and master issue with adapter inventory, existing code reused, gaps, commits, tests and device evidence. Do not mark a provider supported until a real consent/read/sync/read-back test passes.

**Status at entry:** Architecture and acceptance requirements recorded; no claim that universal wearable integration has been implemented or device-verified.
