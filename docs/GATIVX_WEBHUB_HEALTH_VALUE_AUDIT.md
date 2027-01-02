# GATIVX Web Hub — Health Value Audit and Cleanup

Date: 2027-01-02

## Release rule
A Web Hub control or metric is exposed only when it has a real data source or a clearly described, working purpose. Missing data is not zero. No metric is a diagnosis. No unsupported score, trend, sync operation or future feature is presented as live.

## Changes in this pass
- Restored all 16 approved destinations. Community remains visible with an explicit not-connected state and disabled posting controls; Challenges & Events shows authenticated recorded activity while clearly stating that the challenge catalogue, enrolment, events and rewards are not connected. No sample challenge is presented as live.
- Removed no-op sub-navigation controls wired to a function that did nothing.
- Removed the browser-only GPS probe because it did not save or sync an activity session.
- Removed the static notification bell and fabricated unread badge.
- Removed disabled nutrition, sleep and hydration actions and misleading "sync" buttons that only opened a read-only status modal.
- Removed the uncalculated Health Score and placeholder heart-rate trend.
- Removed the universal 2 L hydration progress target; the Web Hub now presents recorded intake without implying a personal prescription.
- Added plain-language explanations to the active health-related modules: what each metric measures, why it matters, how to use it, and what it cannot establish.
- Fixed the sign-in helper's stale focus target.

## Metric interpretation contract
| Metric | What it describes | What it does not prove |
|---|---|---|
| Steps | Recorded movement count | Fitness, calories, or a diagnosis |
| Active energy | Device-reported energy during activity | Total daily energy expenditure |
| Exercise minutes | Recorded exercise interval duration | A clinical heart-health score |
| Heart rate | Pulse frequency at measurement time | A diagnosis from one reading |
| Blood pressure | Systolic and diastolic arterial pressure | A diagnosis without clinical context |
| SpO₂ | Estimated oxygen saturation from a supported source | A substitute for clinical assessment |
| Respiratory rate | Breaths per minute at measurement time | A diagnosis from one reading |
| Weight | Body mass at measurement time | Body composition |
| BMI | Weight relative to height | Body fat percentage or diagnosis |
| Waist / neck / hip | Body circumference measurements | A complete assessment of body composition |
| Sleep duration | Recorded sleep time | Sleep quality or recovery readiness |
| Sleep stages | Source-classified sleep intervals | A validated sleep score |
| Hydration | Water intake logged in GATIVX | All fluid intake or a universal fluid requirement |
| Saved activity distance | Distance recorded with a saved activity/route | Distance inferred from steps |

## Retained modules
Dashboard, My Activity, My Journey, Goals & Missions, Activity & Workout, Health & Vitals, Nutrition & Diet, Sleep, Hydration, Media & Motivation, Guru Mode, Reports & Insights, Community, Challenges & Events, Settings, About.

## Still not release-ready as full workflows
- Nutrition: Web Hub displays available saved notes/protein only. Structured food logging, calories/macros, food library, recipes and diet-plan editing require a real shared data contract and tested write path.
- Sleep: measured duration and available source stages can be displayed. Goal-setting, reminders and a calculated readiness/quality score are not exposed.
- Hydration: recorded intake and history can be displayed. Web Hub-side intake entry, reminders and personal fluid targets are not exposed.
- Guru: Web Hub gateway integration exists; iOS and Android still need integration and end-to-end consent/privacy tests.
- External media: links are external resources, not GATIVX health measurements or monitored advice.

## Acceptance gates
1. Every visible control has a real, tested action or is removed.
2. Every visible metric has unit, source/status, time context where available, plain-language meaning and limitations.
3. No fabricated default values, false zeroes, placeholder charts or uncalculated scores.
4. Account data remains scoped to the authenticated member; account switching clears prior-member state.
5. All 16 approved pages load without browser errors and all visible navigation destinations work.
6. Playwright tests verify all 16 destinations, disclose unavailable Community / Challenges integrations, and reject fabricated challenge cards or dead controls.
7. The Web Hub workflow passes before the change is considered verified.

## Personalised multi-sport experience — product requirement (not yet implemented)

GATIVX is a multi-sport platform, not a walking-only tracker. The Web Hub should not expose thousands of sports or sport-specific panels to every member. It should show the member's selected activities and let them add, remove or reorder sports later.

### Member experience
- During onboarding, ask: **"Which sports and activities do you do or want to track?"**
- Start with five prominent choices: Walking, Running, Cycling, Swimming, and Strength Training / Gym.
- Offer an expandable **Add Sport** catalogue for activities such as hiking/trekking, boxing, football, basketball, tennis, badminton, yoga, dance, martial arts, rowing, skiing and other activities. The catalogue should be extensible rather than claiming to list every sport in the world.
- Allow multiple selections (including more than five), and let members change their selections later in Profile / Activity Preferences.
- Dashboard and quick actions should prioritise selected sports. Do not hide a sport's historical records if a member later removes it from favourites.
- Selecting a sport is a preference, not proof that the device can track it. Clearly show whether a session is device-measured, manually logged, or unavailable.

### Sport-specific measurement model
Use a common session record (sport/activity type, start/end time, duration, source, distance where available, route/elevation where available, heart-rate samples where available, energy value and provenance) plus optional sport-specific fields. Never force the same metrics onto every sport.

| Activity | Useful measures when supported | Important limitations |
|---|---|---|
| Walking / running | Duration, distance, pace, steps, cadence, elevation, heart rate, active energy | Steps and GPS distance are different measurements; avoid adding or double-counting them |
| Cycling | Duration, distance, speed, elevation, cadence, power, heart rate, active energy | Power/cadence need a compatible sensor; GPS alone does not measure them |
| Swimming | Duration, pool/open-water distance, laps, pace, stroke type, heart rate, active energy | Laps and stroke recognition require compatible watch/device and pool configuration; do not infer them from elapsed time |
| Strength training / gym | Duration, sets, reps, load, rest, exercise type, heart rate | Sets/reps/load need user or equipment records; heart rate alone cannot establish training volume |
| Hiking / trekking | Duration, route, distance, elevation gain, grade, pace, heart rate | Elevation needs a suitable barometer/GPS source; route gaps must be shown |
| Boxing / martial arts | Round/session duration, work-rest intervals, heart rate, recovery, optional supported motion measures | Do not claim punch count, force or technique quality without a validated compatible sensor |
| Team / racquet sports | Session duration, movement distance, speed, heart rate, active energy; optional supported event statistics | Sport-specific event counts require a real sensor or user-entered record |

### Energy and physiology rules
- Prefer device-reported active energy with its source and timestamp (for example, Apple Health / HealthKit or Android Health Connect) when the record is genuinely available.
- If a device value is unavailable and an estimate is offered, label it **Estimated**, show the method and assumptions (such as body mass, duration and activity intensity/MET category), and never style it as a measured reading. A MET estimate is a broad population estimate, not a precise personal calorie measurement.
- Do not derive precise calorie burn from heart rate alone. Heart-rate-based estimation requires an appropriate validated model and adequate personal/device inputs; otherwise show heart rate and energy separately.
- Use heart-rate zones only when the required personal or measured threshold data is available. Label age-based formulas as rough estimates, not personalised clinical limits. Show the source and time context.
- BMI is a profile-derived height/weight ratio, not a workout-performance metric or body-fat percentage. Show the measurement date and explain that BMI does not describe body composition.
- Compare progress primarily with the member's own previous sessions of the same sport and comparable duration/conditions. Do not rank unlike sports by raw calories or distance.
- Explain each displayed measure: what it represents, how it was obtained, what it can and cannot tell the member, and one sensible training/routine action. Do not diagnose or prescribe medical treatment.

### Multi-sport implementation status — 2027-01-02 refinement

- Web Hub saved-session history now displays the stored activity label (for example, Cycling) instead of classifying every saved record only as GPS-route or step-only.
- Android Health Connect already reads `ExerciseSessionRecord` records. This branch now maps the official Health Connect exercise type to a stable GATIVX sport label and upserts the session into the signed-in member's `activity_sessions` history, while preserving the existing exercise-minute interval record.
- Health Connect sessions may have no step count. The accompanying migration makes `activity_sessions.steps` nullable so GATIVX stores NULL (not a fabricated zero) for sports such as swimming or boxing where no step count is supplied.
- The shared `activity_sessions` contract still contains only sport label, start/end, duration, optional steps, source and route points. It does not yet persist sport-specific laps/strokes, cycling power/cadence, elevation gain, boxing rounds, repetitions/load or per-session heart-rate/energy streams.
- iOS activity records preserve an activity label, steps and route/distance data, but the existing native calorie estimate explicitly supports walking only. Web Hub continues to show only device-reported active energy; it does not estimate calories for other sports.
- Member sport favourites, the onboarding sport picker and the editable Add Sport catalogue are not implemented yet. The five prominent sports and expandable catalogue remain a product requirement, not a live feature.
- Migration `20270102032701_allow_health_connect_sessions_without_steps` was applied to Mission-75 and verified; the repository migration file uses that exact applied version. The code changes remain in a draft PR. Android build/tests and real Health Connect-to-Web Hub end-to-end validation are still required before calling the sport-session flow available.

### Data and release gates before enabling sport-specific panels
1. Add a member-scoped sport-preferences data contract with safe defaults and account-isolation tests; do not store preferences in browser-only local state as the authority.
2. Confirm platform source mapping for each metric on iOS and Android, including units, sample aggregation, permissions, timestamps and duplicate suppression.
3. Preserve missing / permission-denied / connected-with-no-samples / measured-zero / stale / estimated / manually logged as distinct states.
4. Add tests for unit conversion, session deduplication, route gaps, energy provenance, and sport-specific fields.
5. Only expose a sport metric when its capture path and interpretation guide are implemented and tested on the relevant platform.
6. Until those gates pass, show the sport preference/catalogue as a planned capability only; do not imply that all sports are already tracked or that Web Hub can directly read every watch sensor.
