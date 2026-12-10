GativX Web Hub
==============

The GativX Web Hub is the browser-based, account-aware companion for the iOS
and Android apps. `index.html` is the public entry point and opens
`web-hub.html`, the responsive 15-destination Web Hub.

Current Web Hub scope
---------------------
- Existing GativX email/password sign-in through the configured Supabase project.
- Authenticated, account-scoped reads from the shared profile and activity tables.
- Day/Night appearance, desktop and mobile-browser layouts, activity history,
  reports and goal/context summaries where shared data is available.
- Missing or unsupported data is presented as unavailable. The Web Hub does
  not read phone sensors directly and does not write to mobile activity records.
- Sleep, nutrition, community and challenge records require verified shared
  data contracts before their screens can be presented as live features.

Entry points and checks
-----------------------
- `index.html`: browser and home-screen entry point.
- `web-hub.html`: authenticated 15-destination Web Hub.
- `manifest.webmanifest`: GativX Web Hub home-screen metadata.
- `apple-health-shortcut.html`: setup guide for a user-run Apple Health import.
- `app-v2.html`: separate existing mobile-browser journal/import flow. It is
  retained for its direct Shortcut URL and is not the Web Hub entry point.
- `scripts/check-gativx-webhub.mjs`: static structure and contract checks.
- `scripts/web-hub-smoke.mjs`: browser navigation, theme and responsive smoke.
- `scripts/web-hub-account-switch-smoke.mjs`: sign-in, account-switch race and
  sign-out privacy smoke using mocked authentication responses.

Hosting
-------
Host the repository on an HTTPS static host to use browser location features.
The live deployment URL, Supabase email-confirmation redirect configuration,
physical-device behavior and cross-platform sync still require separate
verification. A successful source check or browser mock is not deployment or
real-account acceptance evidence.
