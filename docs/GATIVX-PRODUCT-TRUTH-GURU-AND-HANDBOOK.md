# GATIVX Product Truth, Guru & Member Handbook Specification

**Owner:** Param IT Solutions · Belgaum, India  
**Status:** Approved execution baseline — 12 December 2026  
**Purpose:** One source of truth for what GATIVX does, why each feature exists, how it works, how its data is calculated, and how members should use it.

> This specification is not a claim that every listed feature is already implemented. Each capability must carry an implementation and verification status.

## 1. Product outcomes

GATIVX must help a member:
1. Capture reliable activity and wellness records.
2. Understand what each displayed value means and where it came from.
3. See progress against personal goals without fabricated or misleading data.
4. Receive concise, practical coaching from Guru.
5. Find relevant movement, nutrition, recovery and motivation content.
6. Access deeper explanations and reports only when wanted.

The product must not overwhelm members with metrics or long unsolicited coaching. Accuracy, privacy, accessibility and reliability take precedence over decorative features.

## 2. Required documentation standard

Every page, tab, card, heading, field and metric must have an entry containing:

- **Name and location:** page, subpage, card and exact UI label.
- **Purpose:** why it exists and what member decision it supports.
- **Plain-language meaning:** what the value actually represents.
- **Unit and time window:** e.g. steps/day, kcal/day, minutes/session.
- **Source:** device sensor, HealthKit, Health Connect, backend table/column, manual entry or external provider.
- **Processing:** ingestion, validation, deduplication, aggregation, timezone and missing-data behaviour.
- **Formula:** exact implemented formula, inputs, rounding and worked example.
- **Interpretation:** what high/low/change means, with limits and no diagnosis.
- **Freshness and confidence:** last updated, source state, measured vs estimated.
- **User action:** how to correct, refresh, connect or enter data.
- **Verification:** source file/function, automated test and device test evidence.

Do not publish a formula as implemented until code and tests confirm it. Mark each item **Verified**, **Estimated**, **Unavailable**, or **Needs investigation**. Never silently substitute zero for missing data or combine sources in a way that double-counts.

## 3. Current Web Hub evidence snapshot

The current `web-hub.html` inspected on 12 December 2026 reads these account datasets:
- `profiles`
- `daily_logs`
- `motion_daily_steps`
- `walk_sessions`
- `activity_sessions`

It queries profile fields including height, current/starting/target weight and goals; daily-log fields including steps, active energy, walking distance, water, protein, weight, waist and sleep duration; motion daily steps; and walk/activity sessions.

Important implementation observations from that source:
- Steps, distance, duration, calories, hydration, weight, BMI, waist, protein and sleep duration are displayed only when relevant saved values exist.
- The dashboard uses a 10,000-step reference label; the user's own goal must be distinguished from that reference.
- BMI is derived from saved weight and height where available. Document the exact source selection and rounding after verifying the full function.
- Several fields are explicitly null in the current data mapping: heart rate, SpO2, blood pressure, respiratory rate, heart points, health score, body fat, calorie intake, macro totals other than saved protein, fibre, sleep score/stages and readiness.
- Sleep stage breakdown is not in the current shared data contract.
- Hydration history uses saved `daily_logs.water_ml` records.
- Nutrition currently exposes saved protein only; calories, carbohydrates, fats, fibre and meal diary are not in the shared data contract.
- Guru web chat currently displays a message that it is not connected to a live AI service.
- Community posting reports that no post was saved because it is not connected to a shared data contract.
- Browser GPS control obtains a one-time browser location fix and explicitly does not save it as an activity.
- The Web Hub refreshes authenticated account records; it is not itself the mobile sensor source.

This snapshot must be refreshed after source changes. It is not a substitute for auditing native iOS/Android implementations and Supabase migrations/RPCs.

## 4. Guru — primary product experience

### 4.1 Product role
Guru is GATIVX's personal progress guide, not a generic chatbot. It reviews the member's verified records, personal goals, recent patterns and stated preferences, then recommends a small number of useful next actions.

### 4.2 Daily evening briefing
- Default duration: 2–3 minutes maximum; target concise spoken script, normally about 180–300 words depending on language and speaking pace.
- Default structure:
  1. Positive acknowledgement of the day.
  2. One or two meaningful achievements against the member's own goals.
  3. One or two gaps or changes that deserve attention.
  4. Up to three practical actions for tonight/tomorrow.
  5. One short, memorable encouragement.
- Offer **View detailed report** separately; do not read the entire dashboard aloud.
- If data is missing, stale or contradictory, say so briefly and do not invent a conclusion.
- Do not shame, guilt, overstate trends or make medical diagnoses.
- Health-sensitive guidance must stay general and safe; urgent symptoms require appropriate medical help, not AI coaching.
- Respect quiet hours, notification preferences, consent and language selection. A briefing should be available on demand even if scheduled delivery is disabled.
- Personalisation must be scoped to the authenticated member; never retrieve another user's data.

### 4.3 Guru intelligence pipeline
1. Read only the authenticated member's permitted records.
2. Validate source, timestamp, unit, completeness and duplicate status.
3. Compare today's values with the member's personal target and appropriate baseline.
4. Separate measured values, manual entries and estimates.
5. Identify only material achievements, gaps and changes.
6. Select no more than three high-value actions.
7. Generate a concise script in the selected language.
8. Provide an optional detailed explanation with source values and calculations.
9. Record generation metadata and feedback without exposing private health data unnecessarily.

### 4.4 Ask Guru
A separate conversational mode for follow-up questions, detailed explanations, habit coaching and clarification. It must use the same account-scoped verified context and clearly distinguish general education from personal measurements.

### 4.5 Voice
Support English, Hindi, Marathi and Kannada. A cloned voice is a release dependency only after the owner has approved a clean reference recording, voice quality, pronunciation, privacy/consent handling and playback reliability. Do not claim cloned-voice support is live until verified on web, iOS and Android. Text briefing remains available if voice generation or network access fails.

## 5. Wellness and discovery channels

Restore as distinct, usable destinations with search/filtering and clear content attribution:

- **Yoga & Meditation:** beginner/intermediate/advanced, duration, breathing/relaxation and safety notes.
- **Zumba & Dance Fitness:** low-impact and standard options, duration, intensity and beginner guidance.
- **Gymnastics & Mobility:** age/ability-appropriate mobility, flexibility, coordination and progressive bodyweight basics; avoid unsafe advanced stunts.
- **Food & Diet:** vegetarian and other preference-aware meal education, recipes, portions, nutrition values only when sourced, and clear estimated-vs-verified labels.
- **Walking Music:** playlists by pace, mood and duration; links must be legitimate and playback behaviour clearly disclosed.
- **YouTube Fitness Library:** curated yoga, Zumba, strength, mobility, nutrition and wellness playlists/videos, with title, creator/channel, duration, language, level and external-link indication.

Each content item needs: category, title, creator/source, language, duration, level, equipment, accessibility/safety notes, rights/attribution, URL/provider ID, last checked date and availability state. Do not embed or redistribute content without appropriate provider permission. External links must be clearly identified.

Guru may recommend a content item only when its category, intensity, duration and language fit the member's goal, preferences and available context. Recommendations are suggestions, not proof of activity completion.

## 6. Member-facing handbook structure

1. Getting started, registration and profile.
2. Dashboard and every metric tile.
3. My Activity: walking, running, cycling, routes and workout history.
4. My Journey: missions, milestones, goals and streaks.
5. Goals & Missions: targets, baselines and progress calculations.
6. Activity & Workout: recording, pause/resume, finish, recovery and history.
7. Health & Vitals: each supported measurement, source and limitations.
8. Nutrition & Diet: meal logging and available nutrition fields.
9. Sleep: duration, stages and score availability.
10. Hydration: water entries, target and trend.
11. Media & Motivation: yoga, Zumba, mobility/gymnastics, food, YouTube and music.
12. Guru Mode: evening briefing, Ask Guru, voice, languages and detailed report.
13. Reports & Insights: date ranges, averages, trends, export and interpretation.
14. Community, Challenges & Events: available functions and privacy.
15. Settings: account, connected devices, permissions, notifications, units, privacy and deletion.
16. About, support, troubleshooting and glossary.

Every page entry must include navigation steps, purpose, every visible heading/control, data requirements, expected empty/error states, accessibility and common troubleshooting.

## 7. Engineering audit and delivery order

### P0 — Establish truth and protect working product
- Capture current main commit and deployed Web Hub snapshot.
- Inventory all navigation pages, sub-tabs, cards, fields and click actions in web-hub.html, app-v2.html, native iOS/Android and backend migrations/functions.
- Trace each displayed metric to its actual data source and calculation.
- Record feature status and evidence; do not make destructive data changes.
- Create automated checks for missing-data states and account isolation.

### P1 — Guru vertical slice
- Define and test the account-scoped daily summary contract.
- Implement data validation and prioritisation.
- Implement concise evening text briefing and optional detailed report.
- Connect live AI service only through a secure server-side boundary; no API secrets in client code.
- Add consent, quiet hours, language selection, fallback and observability.
- Test fabricated/missing/stale/contradictory input cases and cross-account isolation.

### P2 — Restore content channels
- Audit current channel UI and existing approved URLs/assets.
- Restore navigation and working category views.
- Add curated metadata and link validation.
- Add Guru-to-content recommendation mapping.
- Do not imply content tracking or workout completion unless it is actually recorded.

### P3 — Handbook and contextual help
- Publish this complete member handbook after code verification.
- Add searchable help and a contextual “What does this mean?” action beside supported metrics.
- Link every formula explanation to its verified implementation and test.

### P4 — Cross-platform verification
- Web Hub authenticated user, data freshness, empty/error states and responsive behaviour.
- Android and iOS account sync, activity/health permissions and Guru parity.
- Voice playback and language checks.
- Regression tests for walking/step-only records, GPS routes, history preservation and sign-out isolation.
- Publish only after CI and deployment checks pass.

## 8. Definition of done

A feature is not complete because a card or button is visible. It is complete only when:
- The user can reach it and complete its intended task.
- Real data or clearly labelled sample/empty states are shown.
- Source, processing and failure states are understood.
- Security and account isolation are tested.
- Automated checks pass and platform-specific behaviour is tested.
- The handbook accurately describes the shipped behaviour.
- No existing critical activity, sync, authentication or history workflow regresses.

## 9. Reporting format

Progress updates must state:
- **Completed:** concrete files/PRs/tests and links.
- **In progress:** exact task and current blocker.
- **Blocked:** dependency and who can resolve it.
- **Not started:** remaining scope.
- **Evidence:** commit, CI run, deployed URL or test result.

Never report estimated progress as completed work. Do not ask the product owner to run terminal commands or perform developer tasks that can be completed through repository tooling. Request real-device acceptance only when a specific device permission, sensor or install test genuinely requires it.


## 10. Binding product architecture decision — Web Hub is the standard

**Owner decision, 12 December 2026: The existing GATIVX Web Hub is the primary product and the reference implementation.** All handset experiences are secondary clients. iOS and Android must collect supported device data and synchronise it into the same member-owned GATIVX data system so that the Web Hub presents the same canonical records and meanings. Do not build separate mobile definitions, competing dashboards, independent goal logic or parallel metric calculations.

This decision does not mean a handset can obtain device sensor data from a browser. Native capabilities remain useful capture/integration adapters:
- iOS: HealthKit, Core Motion and Core Location, subject to member permission and platform delivery limits.
- Android: Health Connect, motion/sensor APIs and Core Location/Fused Location, subject to member permission and platform delivery limits.
- Web Hub: primary member experience, canonical presentation, explanation, reports, settings and acceptance reference.

### 10.1 One canonical data contract
- The shared backend/database is the canonical persistence and synchronisation layer behind the Web Hub. The Web Hub's visible behaviour and documented metric definitions are the product standard; the backend is not a competing product.
- Every client reads and writes the same versioned member-owned contract. No private mobile-only metric definition or separate source of truth.
- Define canonical units, date/timezone rules, null/unknown states, source provenance, measurement timestamps, ingestion timestamps, device/provider IDs, stable external record IDs and schema versions.
- Separate raw/source measurements, intentional workout sessions and derived daily summaries. Never mix a passive daily total with a workout total in a way that double-counts.
- Keep each metric's source and derivation traceable. Derived values must be reproducible from their inputs and formula version.
- The Web Hub and handsets must use the same metric definitions, target logic, rounding, aggregation windows and empty/error states. Prefer shared server-side calculations or a shared, tested contract over duplicated client calculations.

### 10.2 Synchronisation and conflict rules
- Use idempotent writes with stable record identifiers, unique constraints, retry-safe upserts and per-member/per-source watermarks.
- Preserve source records and provenance; never overwrite a valid measurement merely because another device synced later.
- Resolve conflicts per metric using documented source-priority and overlap/deduplication rules. There is no universal "latest timestamp wins" rule for every metric.
- Distinguish event time from upload time. Delayed HealthKit/Health Connect deliveries must be accepted and reconciled into the correct local day.
- Apply a single canonical timezone/day-boundary policy and retain original timestamps/timezone context.
- Acknowledge queued writes only after server confirmation; retain failed writes for retry. Never clear an outbox on timeout or ambiguous response.
- Handle offline capture, token expiry, sign-out, account switching and device changes without cross-account leakage.
- Do not create zeros for missing permissions, absent samples, unsupported metrics or failed sync. Expose clear states: measured, estimated, manual, unavailable, permission denied, stale, pending sync or sync error.
- Maintain reconciliation logs so any mismatch between Web Hub, iOS and Android can be investigated by member, metric, date, source and record ID.

### 10.3 Data parity acceptance gate
A release is not accepted until the same test account and test period produce matching canonical values and record counts in:
1. Supabase canonical records and derived summaries.
2. Web Hub.
3. Android client.
4. iOS client.

Test at minimum: same-day and prior-day steps, overlapping health providers, step-only walks with no GPS points, GPS route walks, manual entries, delayed sync, offline retries, duplicate delivery, timezone/day-boundary changes, sign-out/account switching, missing permissions and conflicting source records.

For each test, compare raw inputs, canonical rows, derived values, units, date bucket, provenance and visible UI values. Any unexplained mismatch blocks release. Device-specific capture limitations must be disclosed; they must not silently change the meaning of the shared metric.

### 10.4 Priority rule
When a handset implementation differs from the Web Hub's verified behaviour, do not alter the Web Hub merely to accommodate a divergent mobile calculation. First determine whether the Hub definition is correct and documented. If the Hub is correct, fix the handset adapter/sync path. If the Hub itself is wrong, correct the canonical definition once, update the handbook and tests, then bring all clients into parity.

### 10.5 Non-negotiable release principle
**One member. One canonical record set. One definition per metric. One set of calculations. One consistent experience across Web, Android and iPhone.** The Web Hub is the acceptance reference; mobile is a sensor-enabled companion that synchronises into it.


## 11. Canonical 16-destination navigation registry

The following destination IDs and product scope are the canonical GATIVX information architecture for Web Hub, iOS and Android. A platform may use tabs, a drawer, cards or nested navigation, but it must expose the same destinations and functional subheads. A visual placeholder is not implementation parity.

| ID | Canonical destination | Required subheads / functions |
|---|---|---|
| `dashboard` | Dashboard | Daily summary; steps, active energy and goal rings; hydration/sleep/heart-rate snapshots when available; quick actions; data freshness and source state. |
| `my_activity` | My Activity | All-day activity timeline; steps and movement bouts; sensor-supported inactivity/sedentary periods; daily/weekly activity history; records and personal bests. |
| `my_journey` | My Journey | Personal journey; milestones; achievements/trophies; streaks; historical progress. |
| `goals_missions` | My Goals & Missions | Goal selection; baseline; target and duration; mission plan; prescribed versus measured progress; edit/pause history. |
| `activity_workout` | Activity & Workout | Walk, run, cycle and supported workouts; automatic detection; manual start; pause/resume; GPS route; moving/elapsed time; distance, pace and calories; finish/save/recovery/history. |
| `health_vitals` | Health & Vitals | Steps; active/resting/total energy; heart rate; blood pressure; SpO2; respiratory rate; weight/body metrics; sedentary/inactivity summary; vitality; source, timestamp and availability for each supported metric. |
| `nutrition_diet` | Nutrition & Diet | Meal diary; food search; portions; calories and macros when sourced; vegetarian/preferences; meal plans and recipes. |
| `sleep` | Sleep | Sleep duration; stages only when supplied by a supported source; schedule; sleep trend; source and freshness. |
| `hydration` | Hydration | Water/fluid entries; daily total; personal target; reminders; history and trends. |
| `media_motivation` | Media & Motivation | Yoga; meditation; Zumba/dance; mobility/gymnastics; walking music; YouTube/learning library; content attribution and safety notes. |
| `guru` | Guru Mode | Daily briefing; Ask Guru; goal/purpose context; actionable recommendations; voice; English/Hindi/Marathi/Kannada; detailed report; unavailable-data handling. |
| `reports_insights` | Reports & Insights | Day/week/month/year ranges; trends; averages; source-aware comparisons; export; calculation explanations. |
| `community` | Community | Member feed; groups; member profiles; posting and reactions; moderation and privacy controls. |
| `challenges_events` | Challenges & Events | Challenges; events/calendar; joining and progress; leaderboards; completion and rewards. |
| `settings` | Settings | Profile; connected devices; permissions; notifications; units; privacy/data export; account security; deletion and recovery. |
| `about` | About | Product and company identity; version/build; support/contact; help; privacy policy; terms; acknowledgements. |

### 11.1 Shared page contract

Every destination must use the same canonical ID, title, metric names, units, source semantics and account scope on all three platforms. Subheads may be presented differently to respect native design, but no destination or function may silently disappear on iOS or Android.

Each subhead must declare: data source; whether it is measured, manually entered, estimated or unavailable; unit and time window; refresh/sync behaviour; empty/error state; and the same member-scoped backend record contract.

### 11.2 Verified navigation gap snapshot

Read-only inspection of the current implementation branches found:
- Web Hub has the main wellness destinations, but My Activity is not clearly separated from Activity & Workouts and About is not yet an equivalent full destination.
- The Android 14-screen branch exposes 14 destinations. My Activity is not a separate destination and About is absent.
- The inspected iOS premium branch exposes five primary tabs (Home, Activity, Missions, Guru, Profile); its module drawer repeats those same five entries rather than exposing the complete 16-destination registry.

This is a navigation and feature-parity gap, not a reason to duplicate business logic. The next implementation should create one shared destination registry and wire each platform's native navigation to it. Keep the approved visual design; do not rebuild the screens merely to change their navigation labels.

### 11.3 Parity release gate

A page is counted as present only when:
1. Its canonical destination is reachable by a signed-in member.
2. Its required subheads are reachable.
3. Controls perform their advertised action.
4. Data comes from the canonical account-scoped source or is clearly marked local-only.
5. Empty, denied-permission, offline and error states are handled.
6. A platform navigation test verifies the destination and its primary action.

The 16 destinations must be checked on Web Hub, iPhone and Android in one release matrix. A page title or decorative card alone does not count as functional parity.


## 12. Open engineering backlog and branch-dependency control

Read-only GitHub inspection on 13 December 2026 found 84 open pull requests. They are not 84 independent deliverables: several are stacked branches, overlapping drafts or alternative implementations. Do not merge a child branch directly into `main` before reviewing the parent changes it depends on.

### 12.1 Known dependency chains

| Workstream | Current PR chain / dependency | Handling |
|---|---|---|
| iOS session metrics | #114 → #117 → #159 → #160 → #162 → #163 | Review bottom-up. #162 now has GPS session-boundary and no-uncalibrated-stride corrections; #163 is its UI integration. |
| Android saved activity safeguards | #127 → #129 → #137 → #165 | Keep the old local-only calorie draft parked until it is reconciled with the current Android 14-screen branch and canonical cloud profile inputs. |
| Android 14-screen experience | #106 → #107 → #173 → #181 → #189 → #191 | Treat #191 as the current runtime/navigation release gate on top of the screen and refinement branches. |
| iOS premium navigation / health baseline | #106 → #107 → #173 → #185; #106 → #107 → #173 → #177 | Consolidate the approved Home, rings and navigation changes on one iOS release branch. |
| GPS map and premium navigation | #106 → #107 → #173 → #179 → #180 | Review map/route changes with the navigation parent; do not merge the GPS child in isolation. |

### 12.2 Main-based candidates requiring independent review

The following were directly based on `main` at inspection time: #131 (shared activity engine), #90 (measured sleep sync), #92 (Apple Health validation specification), #106 (iOS HealthKit/workout acceptance), #158 (native Supabase key/auth contract) and this handbook PR #193.

A `main` base does not automatically mean merge-ready. Each candidate still requires current diff review, migration/RLS review where applicable, passing checks, and confirmation that it does not conflict with newer work.

### 12.3 Consolidation rules

1. Select one current release branch per platform; do not keep multiple competing implementations active.
2. Rebase or port only reviewed changes onto that release branch; preserve existing member data and session history.
3. Keep one shared calculation specification and golden test vectors for JavaScript, Swift and Kotlin.
4. Keep the 16-destination registry as the navigation acceptance contract.
5. Close or archive superseded drafts only after their useful commits have been preserved or explicitly determined redundant.
6. Do not merge a PR solely because its CI passes: CI proves the tested branch builds, not that its data contract, product behaviour or cross-platform integration is complete.
