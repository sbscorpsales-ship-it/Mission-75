# GATIVX Premium Application Screen Contract

**Baseline:** 4 December 2026  
**Visual direction:** Clean premium orange; warm ivory Day Mode; midnight navy Night Mode  
**Platforms:** Android, iOS and Web PWA

## Global design lock

- Primary brand accent: GATIVX orange (#FF7A1A).
- Day Mode: warm ivory background, white surfaces, charcoal text and orange actions.
- Night Mode: midnight/charcoal surfaces, white text and orange actions.
- Day and Night use the same information architecture and component geometry.
- Cards remain individually identifiable, with generous spacing and restrained shadows.
- Every main screen keeps the compact GATIVX identity and Param IT Solutions™, Belgaum attribution.
- Brand footer: **GOAL | ACTION | TRACK | IMPROVE | VITALITY | eXCEL**.
- No fake health readings, fabricated member posts, or false sync-success states.
- Do not repeat the full cloud-backup panel on every destination.

## Ten screen destinations

| # | Screen | Required contents | Current implementation status |
|---|---|---|---|
| 01 | Welcome / Onboarding | Approved GATIVX mark, Param IT Solutions™ attribution, acronym, sign-in/sign-up and profile intake | Existing foundation retained |
| 02 | Home | Hero greeting, measured activity rings, mission progress, quick actions, Guru and Community entry points | Existing dashboard retained; Android orange hero and media entry added |
| 03 | Activity | Measured health activity, workouts, walk history, distance, duration, pace and source labels | Existing activity data retained; Android/Web navigation added |
| 04 | WalkOn GPS | Live map, route, distance, duration, pace, elevation, pause/finish, local save and cloud status | Existing GPS foundation retained; Activity entry added |
| 05 | GATIVX Guru | Purpose reminder, check-in, motivation, habits, nutrition/fitness guidance and one next action | Dedicated Android guided screen; existing iOS/PWA Guru retained |
| 06 | Community | Member feed, groups, challenges, achievements, reactions and leaderboards | Dedicated Android/iOS/Web entry and invite; live feed requires backend |
| 07 | Mission | Personal purpose, measurable goals, roadmap, milestones and daily action | Existing purpose/target separation retained |
| 08 | Profile & Settings | Member identity, DOB, gender, height/weight, connected health services, account, privacy and appearance | Existing profile foundation retained; Android appearance toggle added |
| 09 | Progress & Insights | Trends, activity summaries, weight trend, milestones and exports | Measured-only Progress screen added to Android/iOS/Web; richer historical charts and export integration remain pending |
| 10 | Discover & Media | YouTube channel discovery, language filters, learning topics, music and guided audio shortcuts | Dedicated Android/iOS/Web discovery entry added; curated channel list still requires approved URLs |

## Navigation contract

Six primary destinations:
1. Home
2. Activity
3. Community
4. Guru
5. Mission
6. Profile

Secondary destinations:
- WalkOn GPS and Daily Journal are opened from Activity.
- Discover & Media is opened from Home and Guru.
- Progress & Insights is opened from Home/Activity.
- Settings and account/privacy controls live inside Profile.

## Feature integrity requirements

### Guru
The coaching experience must connect the member's saved purpose to measured progress and one practical next action. The Android screen in this change is a guided-coaching interface; it must not be represented as a live conversational AI service until the Guru backend is connected.

### Community
Member posts, groups, comments, reactions and leaderboards must be account-scoped and protected by authorization policies. Do not render invented sample users or posts. The current UI provides a real invite/share action while the live community service remains pending.

### YouTube and Music
The current Discover screen uses language-aware topic searches and external YouTube Music shortcuts. These links open the provider's own app/site; media playback is not tracked as fitness activity. A curated channel catalogue must use verified, owner-approved channel URLs.

### Health, GPS and cloud
- Measured Health Connect/HealthKit data remains separate from manual entries and GPS-derived estimates.
- GPS route save and cloud upload states remain distinct.
- A generic cloud-success message must never imply every data category has synced.
- Existing Health Connect, HealthKit, GPS, member profile, authentication and sync logic must not be removed by UI work.

## Release acceptance

- [ ] All ten destinations have an identifiable screen and reachable entry point.
- [ ] Six primary navigation destinations are visible and consistent on supported phone sizes.
- [ ] Day/Night theme is persistent and has readable text, controls and focus states.
- [ ] Android and iOS use the same information architecture and design tokens.
- [ ] Full acronym and Param IT Solutions™, Belgaum branding remain intact.
- [ ] Guru backend and Community backend are integrated before claiming those services are fully live.
- [ ] YouTube channel catalogue contains verified URLs before being described as curated.
- [ ] Native builds, UI tests, Android APK install and real-device regression tests pass.
- [ ] No regression in measured health data, GPS persistence, account/profile saving or cloud synchronization.

## Current change scope

This implementation adds dedicated navigation and entry points, orange Day/Night styling, measured-only Progress screens and media shortcuts. It does **not** claim that live Community services, conversational AI, a curated channel catalogue, all progress reports, or physical-device parity are complete. Those remain explicit engineering acceptance items rather than hidden placeholders.
