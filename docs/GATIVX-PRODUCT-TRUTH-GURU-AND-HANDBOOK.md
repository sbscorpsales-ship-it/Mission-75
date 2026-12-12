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
