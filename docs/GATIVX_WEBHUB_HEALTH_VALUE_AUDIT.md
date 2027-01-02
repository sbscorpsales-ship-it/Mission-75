# GATIVX Web Hub — Health Value Audit and Cleanup

Date: 2027-01-02

## Release rule
A Web Hub control or metric is exposed only when it has a real data source or a clearly described, working purpose. Missing data is not zero. No metric is a diagnosis. No unsupported score, trend, sync operation or future feature is presented as live.

## Changes in this pass
- Retired Community and Challenges from the Web Hub navigation and removed their preview-only pages until shared backend contracts and working flows exist.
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
Dashboard, My Activity, My Journey, My Goals, Activity & Workouts, Health & Vitals, Nutrition Records, Sleep, Hydration, Media / Motivation, Guru Mode, Reports & Insights, Settings, About.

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
5. All 14 exposed pages load without browser errors and all visible navigation destinations work.
6. Playwright tests verify that retired pages and dead controls are not exposed.
7. The Web Hub workflow passes before the change is considered verified.
