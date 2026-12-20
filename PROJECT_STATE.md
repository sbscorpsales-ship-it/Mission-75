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
- GitHub workflow job-log download returned BlobNotFound/404, but the workflow uploaded usable XCTest evidence artifacts. Artifact `GATIVX-iOS-Full-XCTest-Evidence` (ID `17360409376`) contains `GATIVX-Full-xctest.log`; it ends `TEST SUCCEEDED`: 138 unit tests and 12 UI tests passed. This does not clear post-test static release gates.
- Artifact `GATIVX-iOS-Focused-XCTest-Evidence` (ID `17359666042`) contains `GATIVX-Focused-xctest.log`; Guru full-screen test failed at `ios/GATIVXUITests/GATIVXDashboardUITests.swift:305`: the expectation that the field value contains `unsaved` timed out after typing. This is the confirmed failure; root cause in app vs simulator accessibility must be diagnosed before changing test logic.
- The Core Motion configuration gate's failure cause is proven from its source assertion: it rejects any non-empty `ios/GATIVX/GATIVX.entitlements` and rejects all `NSHealth*` keys in `ios/GATIVX/Info.plist`. The current files contain HealthKit entitlements and `NSHealthShareUsageDescription`, intentionally contradicting the old free-sideload gate. The release gate must be redesigned around the real HealthKit capability requirement, not weakened to hide the conflict.
- The separate `Verify real-time tracking safeguards` failure is still not attributed to a specific assertion; fresh captured script stdout/stderr is required before diagnosing it.

## Completion matrix

Status means evidence on the exact current release-branch base, not historical feature claims.

| Slice | Status | Evidence / paths |
|---|---|---|
| Brand assets and iOS module foundation | PARTIAL | PR #210 changed `ios/GATIVX/Assets.xcassets/**`, `ios/GATIVX/Views/GATIVXBrand.swift`, `ios/GATIVX/Modules/**`; CI source checks exist, but failed release gate prevents acceptance. |
| Registered mobile OTP-only auth | BROKEN | `ios/GATIVX/Cloud/SupabaseRESTClient.swift`, `ios/GATIVX/ContentView.swift`; current CI explicitly asserts email/password signup/token flow. |
| iOS real HealthKit read/write | BROKEN for release target / PARTIAL in source | `ios/GATIVX/HealthKit/HealthKitManager.swift`, `ios/GATIVX/GATIVX.entitlements`, `ios/GATIVX/Info.plist`, `ios/gativx-project.yml`; manager has real HealthKit code for steps, energy, distance, exercise time, heart rate and workout export, but CI enforces optional HealthKit disabled in the free-sideload target. Entitlements and privacy strings exist but CI rejects them. No physical-device acceptance. |
| Blood pressure / SpO2 / broader HealthKit metrics | MISSING / UNVERIFIED | Not proven by current CI evidence; inspect HealthKit type allow-list, entitlements, UI bindings and real-device availability before claiming support. |
| iOS motion/tracking release gate | BROKEN | `ios/GATIVX/Models/MotionFitnessMetrics.swift`, `ios/GATIVX/GPSRouteRecorder.swift`, `ios/GATIVX/ContentView.swift`; current Core Motion and tracking safeguards failed. |
| Guru UI and voice | PARTIAL | `ios/GATIVX/Services/GATIVXGuruVoiceCoordinator.swift`, `ios/GATIVX/Modules/GuruModeModuleView.swift`, `ios/GATIVXUITests/GATIVXDashboardUITests.swift`; latest focused full-screen acceptance failed. Natural conversational provider and physical multilingual audio not proven. |
| Durable iOS hydration outbox | PARTIAL | PR #211 changes `ios/GATIVX/Cloud/SupabaseRESTClient.swift`, `ios/GATIVX/ContentView.swift`, `ios/GATIVXTests/HealthSyncOutboxStoreTests.swift`; PR #211 is based on an older divergent base and latest durable-outbox commit has no fresh CI proof. |
| Server idempotent hydration bridge | PARTIAL / UNVERIFIED | PR #195 documents `add_water_intake` RPC; inspect current `supabase/functions/**/bridge.js` and migrations before accepting offline/replay/partial-batch semantics. |
| Android real Health Connect | PARTIAL / UNVERIFIED | `android/**`; Android CI passed on PR #210 head, but Health Connect real-device authorization/read/write acceptance is not established by that CI result alone. |
| Web Hub | PARTIAL | `web-hub.html`, `scripts/browser-smoke.mjs`, `scripts/check-web.mjs`; refinement checks passed, mobile browser smoke failed. |
| Release artifacts | PARTIAL | PR #210 IPA package step completed but final validation failed and artifact upload was skipped. Android APK artifact ID `17358751077` retrieved; build info says versionCode 625/versionName 0.1.625, SHA-256 `cdfdec1179bda1a6fc65cbae9038aa965899ef8c72c4696b107495dad591103a`. Web Hub source exists; no fresh Web release package generated in this audit. |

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

## Recovered artifact inventory

- iOS full XCTest artifact: `GATIVX-iOS-Full-XCTest-Evidence`, artifact ID `17360409376`; recovered `GATIVX-Full-xctest.log`, 138 unit tests + 12 UI tests passed.
- iOS focused Guru artifact: `GATIVX-iOS-Focused-XCTest-Evidence`, artifact ID `17359666042`; recovered log confirms timeout at the unsaved-draft assertion in `GATIVXDashboardUITests.swift:305`.
- Android APK artifact: `GATIVX-Android-debug-625-f1c0600419ab947406b032120ad75b3e1cfad7f0`, artifact ID `17358751077`; exact APK checksum recorded above.
- iOS IPA candidate artifact was not uploaded because the release validation gate failed; there is no current IPA to hand off.

## Release-branch execution since the initial audit

- Created one integration branch, `release/gativx-2026-12-27`, from the exact PR #210 head. No production branch was modified.
- Ported PR #211's durable hydration event work selectively into the current PR #210 code: `ios/GATIVX/Cloud/SupabaseRESTClient.swift`, `ios/GATIVX/ContentView.swift`, and `ios/GATIVXTests/HealthSyncOutboxStoreTests.swift`. The event outbox uses a unique revision UUID per water event and calls `public.add_water_intake`; no absolute daily-total overwrite remains in that signed-in handler.
- Deliberately did **not** port PR #211's Core Motion active-calorie estimate fallback. The release rule requires real measured sensor data only; active calories remain sourced from HealthKit and are blank when no HealthKit sample exists.
- Added `NSHealthUpdateUsageDescription` to `ios/GATIVX/Info.plist` and `ios/gativx-project.yml`.
- Replaced the old iOS CI assertions that required HealthKit to be disabled with checks for the HealthKit entitlement, XcodeGen binding, read/write privacy strings, authorization, observer and workout export. The real-time tracking check now captures stdout/stderr to `build/verify-real-time-tracking.log`; CI uploads diagnostic logs with `if: always()`.
- Added `scripts/gativx` commands: `verify:logs`, `verify:ios-entitlements`, `verify:guru`, `verify:web-smoke`, `verify:outbox`, `build:all`. These are committed but have not yet run on a macOS/Android-capable runner.
- Replaced the browser smoke tests to target `web-hub.html` directly without a Shortcut fixture or test-only auth bypass. The Web Hub root entry and PWA manifest now route to the canonical Web Hub and use the approved orange/navy tokens.
- Rewrote `scripts/check-web.mjs` to enforce mobile OTP-only auth. This currently fails against the actual Web Hub implementation because `web-hub.html` still calls `signInWithPassword` and has email/password fields. That is a deliberately visible release blocker, not a passed check.

## Live Supabase evidence (read-only inspection)

- Repository client points to project `crarbbsvcczwmtvxyrxo` (`mission75-cloud`), which reports `ACTIVE_HEALTHY`.
- Live Auth aggregate query returned 10 existing users, 0 with a phone number, 0 phone-confirmed, and 10 with email addresses. The current app's password-based login therefore cannot simply be replaced by phone OTP without mapping and verifying existing member phone numbers; silently creating new phone identities would orphan the current account-owned records.
- Supabase documentation confirms phone OTP requires phone auth enabled and an SMS provider configured. The provider configuration could not be verified from the available project tools. Existing users' phone numbers must be verified and linked before registered-member-only phone OTP can replace email/password.
- The live database contains `public.add_water_intake(uuid,date,integer)`. Its definition uses `auth.uid()`, a unique `(user_id, operation_id)` operation record, `ON CONFLICT DO NOTHING`, rejects reuse of an operation ID with different details, and atomically increments `daily_logs.water_ml`. This supports idempotent retry for the PR #211 client port.
- The live database migration list currently ends at `20261215174518`; repository migration `supabase/migrations/20261219160000_gativx_release1_hydration_event_history.sql` is not applied. It adds `hydration_logs` history and an undo RPC. No migration was applied during this sprint.
- `list_edge_functions` for the referenced live project returned an empty function list. No deployed Supabase Edge Function named `bridge` exists there; idempotency is currently provided by the SQL RPC, not a deployed `bridge.js` Edge Function.

## Platform capability gaps still open

- iOS `ios/GATIVX/HealthKit/HealthKitManager.swift` currently reads steps, active energy, walking/running distance, Apple Exercise Time and average heart rate, and exports workouts/distance. It does not yet read blood pressure, blood oxygen, weight, sleep, HRV, respiratory rate or body temperature.
- Android `android/app/src/main/java/com/paramitsolutions/gativx/MainActivity.kt` uses Health Connect aggregates for `StepsRecord.COUNT_TOTAL` and `ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL`. Broader health metric coverage and physical-device permission tests are still missing.
- The Web Hub reads account-owned `profiles`, `daily_logs`, `motion_daily_steps`, `walk_sessions` and `activity_sessions`; it does not itself collect phone sensor data. The app currently authenticates with email/password, not mobile OTP.
- The unsigned IPA can be built without a signing identity, but installation with HealthKit requires a provisioning profile that carries the HealthKit entitlement. The current free AltStore/personal-signing path has not been proven to support that restricted entitlement. A real iPhone 11 Pro Max install/authorization test is mandatory before claiming HealthKit works on the device.

## Current branch checkpoint

- The first consolidated implementation checkpoint was `bbd81ad79a96b0f254ac80afdc5c247320fb25ea`; this state document is subsequently updated in the release branch.
- No CI run has yet been triggered for this release branch; all earlier PR #210 evidence is historical evidence for its own head, not proof of this branch.
- Current release artifacts: **none built from this release branch**. The previously recovered Android APK is from PR #210 head commit `f1c0600419ab947406b032120ad75b3e1cfad7f0` and is not a current release artifact. No verified unsigned IPA or Web Hub ZIP exists for this branch.
- No production merge, deployment, database migration or live account mutation has been performed.

- Consolidated draft PR: [#213](https://github.com/sbscorpsales-ship-it/Mission-75/pull/213), head `release/gativx-2026-12-27`, base `main`. It remains draft and unmerged.
- PR #210 and PR #211 were closed as superseded by PR #213; both source branches remain preserved. PR #212 regression checklist remains open.
