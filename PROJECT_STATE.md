# GATIVX Project State — 20 December 2026

**Release target:** Sunday, 27 December 2026  
**Repository:** `sbscorpsales-ship-it/Mission-75`  
**Release integration branch:** `release/gativx-2026-12-27`  
**Branch base:** PR #210 head `4a027e3ceaf2f47ad1d72deae1df06578d6c14c2`  
**Production policy:** no merge, production deployment, production migration, or public release without owner sign-off.

## Identity and scope

- Product identity: GATIVX™.
- Pillars: GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE.
- Palette: Orange `#F36B16`, Midnight Navy `#0A1A3A`, White `#FFFFFF`, Champagne Gold `#C5A16B`.
- Attribution: A Product of Param IT Solutions, Belgaum.
- Shree Ram Weekly Fund and Pigmy & Loan Collect are out of scope and must not be added to this repository.
- Authentication target: registered mobile-number OTP only. The current PR #210 CI source-acceptance script still asserts email/password signup and sign-in endpoints in `ios/GATIVX/Cloud/SupabaseRESTClient.swift` and `ios/GATIVX/ContentView.swift`. This is a verified mismatch with the release requirement, not a passed auth gate.
- Sensor-data target: real HealthKit on iOS and Health Connect on Android; no Shortcut or manual/mock fallback as a release data source.

## Current source and workflow truth

### Pull requests
- PR #210 is open, unmerged, base `main`, head `4a027e3ceaf2f47ad1d72deae1df06578d6c14c2`.
- PR #211 is open, draft, unmerged, head `94ad644cf4f321c4bf25d8b62bea4c47a483a4fa`. Its base is an earlier PR #210-branch commit `682c16b585d5d3a6df3540ba960ee6d7386aa99a`.
- PR #211 and the current PR #210 head have diverged (GitHub compare: 12 commits ahead / 16 behind when comparing PR #210 head to PR #211 head). PR #211 touches overlapping iOS files; do not wholesale copy its versions over PR #210.

### Latest observed PR #210 workflows (head `4a027e3ceaf2f47ad1d72deae1df06578d6c14c2`)
- GATIVX Android CI run `50606786892`: success.
- GATIVX Web Hub refinement checks run `50606786932`: success.
- GATIVX iOS CI run `50606786915`: failure.
- GATIVX iOS focused UI retests run `50606786893`: failure.
- GATIVX web release checks run `50606786894`: failure.
- Unsigned iPhone IPA candidate run `50606786948`: cancelled.
- These runs are completed; no currently running job was returned for this head during this audit.

### Exact failed step names returned by GitHub
- iOS CI: `Verify free-sideload Core Motion configuration`, `Verify real-time tracking safeguards`, `Verify simulator privacy strings and free-sideload entitlements`, and `Enforce complete GATIVX release validation` failed. IPA/simulator uploads were skipped by the gate.
- Focused iOS retest: `Run the GATIVX Guru Mode full-screen acceptance test` failed.
- Web release: `Run existing mobile browser smoke test` failed; desktop smoke was skipped.
- The workflow-job log download endpoint returned a GitHub BlobNotFound/404 for the requested log artifact. This is a confirmed log retrieval failure; the root causes of those tests remain unknown until fresh always-uploaded logs or result bundles are available.

## Completion matrix

Status means evidence on the exact current release-branch base, not historical feature claims.

| Slice | Status | Evidence / paths |
|---|---|---|
| Brand assets and iOS module foundation | PARTIAL | PR #210 changed `ios/GATIVX/Assets.xcassets/**`, `ios/GATIVX/Views/GATIVXBrand.swift`, `ios/GATIVX/Modules/**`; CI source checks exist, but failed release gate prevents acceptance. |
| Registered mobile OTP-only auth | BROKEN | `ios/GATIVX/Cloud/SupabaseRESTClient.swift`, `ios/GATIVX/ContentView.swift`; current CI explicitly asserts email/password signup/token flow. |
| iOS real HealthKit read/write | PARTIAL | `ios/GATIVX/HealthKit/HealthKitManager.swift`, `ios/GATIVX/Storage/HealthSyncOutboxStore.swift`, `ios/GATIVX/Storage/HealthKitWorkoutOutboxStore.swift`; current manager requests steps, energy, distance, exercise time, heart rate and workouts, and exports workouts/distance. Physical-device and full metric acceptance not proven. |
| Blood pressure / SpO2 / broader HealthKit metrics | MISSING / UNVERIFIED | Not proven by current CI evidence; inspect HealthKit type allow-list, entitlements, UI bindings and real-device availability before claiming support. |
| iOS motion/tracking release gate | BROKEN | `ios/GATIVX/Models/MotionFitnessMetrics.swift`, `ios/GATIVX/GPSRouteRecorder.swift`, `ios/GATIVX/ContentView.swift`; current Core Motion and tracking safeguards failed. |
| Guru UI and voice | PARTIAL | `ios/GATIVX/Services/GATIVXGuruVoiceCoordinator.swift`, `ios/GATIVX/Modules/GuruModeModuleView.swift`, `ios/GATIVXUITests/GATIVXDashboardUITests.swift`; latest focused full-screen acceptance failed. Natural conversational provider and physical multilingual audio not proven. |
| Durable iOS hydration outbox | PARTIAL | PR #211 changes `ios/GATIVX/Cloud/SupabaseRESTClient.swift`, `ios/GATIVX/ContentView.swift`, `ios/GATIVXTests/HealthSyncOutboxStoreTests.swift`; PR #211 is based on an older divergent base and latest durable-outbox commit has no fresh CI proof. |
| Server idempotent hydration bridge | PARTIAL / UNVERIFIED | PR #195 documents `add_water_intake` RPC; inspect current `supabase/functions/**/bridge.js` and migrations before accepting offline/replay/partial-batch semantics. |
| Android real Health Connect | PARTIAL / UNVERIFIED | `android/**`; Android CI passed on PR #210 head, but Health Connect real-device authorization/read/write acceptance is not established by that CI result alone. |
| Web Hub | PARTIAL | `web-hub.html`, `scripts/browser-smoke.mjs`, `scripts/check-web.mjs`; refinement checks passed, mobile browser smoke failed. |
| Release artifacts | PARTIAL | PR #210 IPA package step completed but final validation failed and artifact upload was skipped; Android CI passed but this audit has not retrieved a fresh APK artifact; Web Hub source is present, no verified release package generated by this audit. |

## Keep / merge carefully

Keep as the release foundation:
- PR #210 current head and its integrated iOS module, branding, Android and Web Hub work.
- `ios/GATIVX/HealthKit/HealthKitManager.swift`
- `ios/GATIVX/Storage/HealthSyncOutboxStore.swift`
- `ios/GATIVX/Storage/HealthKitWorkoutOutboxStore.swift`
- `ios/GATIVX/Services/GATIVXGuruVoiceCoordinator.swift`
- `android/**`, `web-hub.html`, `scripts/**`, and existing regression tests.

Port selectively from PR #211 after reviewing exact hunks and current target files:
- `ios/GATIVX/Cloud/SupabaseRESTClient.swift`
- `ios/GATIVX/ContentView.swift`
- `ios/GATIVX/Models/MotionFitnessMetrics.swift`
- `ios/GATIVX/Modules/DashboardModuleView.swift`
- `ios/GATIVX/Modules/GATIVXModuleDrawer.swift`
- `ios/GATIVXTests/HealthSyncOutboxStoreTests.swift`
- `ios/GATIVXTests/MotionFitnessMetricsTests.swift`

Quarantine/archive candidates only after reference search and dependency proof:
- superseded app shells `app-v2.html` and duplicate web entry points if not linked by deployment/install flows;
- old standalone RunJeet/Mission-75 copies and duplicated legacy assets;
- stale feature branches and obsolete scripts only after confirming no open PR, workflow, release or rollback depends on them.
No source file or branch has been deleted or archived in this checkpoint.

## CI/log recovery work still required

1. Add `if: always()` diagnostic capture and artifact upload for iOS xcodebuild logs, .xcresult bundles, web browser logs/screenshots, Android test reports and package identity.
2. Add durable scripts/commands: `verify:logs`, `verify:ios-entitlements`, `verify:guru`, `verify:web-smoke`, `verify:outbox`, and `build:all`.
3. Fix only from fresh log evidence; preserve the failed run evidence.
4. Validate PR #211 offline queue, process restart, server idempotency, partial-batch failure, account switching and local-midnight rollover.
5. Do not claim a successful native HealthKit/Health Connect release until physical-device checks are recorded.

## Current blockers / owner-side checks

- GitHub Actions job-log download returned BlobNotFound for the latest PR #210 failures; fresh diagnostic artifacts must be produced by a rerun.
- Physical iPhone 11 Pro Max + AltStore install/permission/background tracking test is required; unsigned IPA cannot be installed as-is without a signing step.
- Physical Android Health Connect test is required.
- No production secrets, certificates or database credentials should be requested or copied into source. Any required secret must be identified by exact workflow/config reference first.
