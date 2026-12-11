GATIVX Web Hub
==============

The GATIVX Web Hub is the browser-based, account-aware companion for the iOS
and Android apps. It preserves the user-approved 15-page HTML layout and is
served as a separate route at `/web-hub.html`.

Current Web Hub scope
---------------------
- Existing GATIVX email/password sign-in through the shared Supabase project.
- Authenticated, user-scoped, read-only reads from `mission75-cloud`.
- Activity and walk sessions are combined by session ID so step-only sessions
  appear without duplicating GPS-route sessions.
- Dashboard, journey, goals, activity, health, nutrition, sleep, hydration,
  media, Guru, reports, community, challenges, settings and about pages remain
  in the supplied visual design.
- Refreshes account data every 60 seconds while visible and on tab visibility.
- Missing or unsupported values are shown as unavailable, never fabricated.
- The Web Hub does not access phone sensors directly or write mobile activity.
- Direct Apple Health access remains unavailable in the current free-sideload
  iOS configuration. Core Motion records are labelled separately.
- Sleep stages, food diary/calorie intake, Guru AI conversations, community and
  challenge records remain pending until shared data contracts are verified.

Entry points and checks
-----------------------
- `index.html`: unchanged existing GATIVX root entry point; it continues to
  open `app-v2.html`.
- `web-hub.html`: separate authenticated 15-page Web Hub route.
- `manifest.webmanifest`: unchanged existing root-app PWA metadata.
- `app-v2.html`: retained existing mobile-browser journal/import flow.
- `scripts/check-gativx-webhub.mjs`: static structure, security and contract checks.
- `scripts/web-hub-smoke.mjs`: Web Hub sign-in gate, navigation and responsive checks.
- `scripts/web-hub-account-switch-smoke.mjs`: account-switch and sign-out privacy test.

Hosting
-------
The repository already has a GitHub Pages deployment workflow on `main`.
After the existing Web Hub PR is approved and merged, the Web Hub will be
available at:

`https://sbscorpsales-ship-it.github.io/Mission-75/web-hub.html`

The root app remains separate. A passing browser mock does not replace a
real registered-account sign-in, mobile sync or physical-device acceptance.
