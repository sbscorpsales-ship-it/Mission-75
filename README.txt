GATIVX Web Hub
==============

The GATIVX Web Hub is the authenticated browser companion for the iOS and
Android apps. It reads member-scoped records from the shared Mission-75 cloud
service; it does not read phone sensors directly or write activity records.

Current Web Hub scope
---------------------
- Existing registered-member email/password sign-in through the shared
  Supabase project.
- Authenticated, member-scoped, read-only reads from mission75-cloud.
- Activity and walk sessions are combined by session ID to avoid duplicate
  GPS-route and step-only sessions.
- All 16 approved member destinations remain visible. Community and Challenges
  & Events disclose their missing shared-service integrations instead of
  being removed or filled with fabricated activity.
- Account data refreshes every 60 seconds while visible and when the tab
  becomes visible again.
- Missing, stale or unsupported values are identified; readings are never
  fabricated or silently replaced with zero.
- iPhone and Android apps collect data from the device and authorised health
  services; the Web Hub displays records only after they reach the cloud.
- Apple Health direct access is not available in the current iOS build.
  Core Motion movement data is labelled separately from Apple HealthKit.
- Sleep stages, food diary/calorie intake, Guru AI conversations, community
  and challenge records remain pending until their shared data contracts and
  live integrations are verified.

Entry points and checks
-----------------------
- `index.html`: canonical entry/splash route for the authenticated Web Hub.
- `web-hub.html`: canonical 16-destination authenticated Web Hub.
- `manifest.webmanifest`: PWA metadata points to the Web Hub.
- `app-v2.html`: retained separately; not the canonical Web Hub entry.
- `scripts/check-gativx-webhub.mjs`: static structure, security and contract checks.
- `scripts/web-hub-smoke.mjs`: sign-in gate, navigation and responsive checks.
- `scripts/web-hub-account-switch-smoke.mjs`: account-switch and sign-out privacy test.

Hosting and release
-------------------
GitHub Pages deployment is configured to run from `main` only. This feature
branch and PR #217 are not live. The public Web Hub URL, once the approved
changes are integrated into `main` and the Pages deployment succeeds, is:

`https://sbscorpsales-ship-it.github.io/Mission-75/web-hub.html`

Passing automated browser checks does not replace real registered-account
sign-in, authenticated mobile-to-cloud sync, member-isolation testing or
physical-device acceptance.
