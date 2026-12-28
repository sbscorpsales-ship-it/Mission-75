# GATIVX Single-Product Identity and Legacy Retirement Policy

**Status:** Mandatory project rule  
**Effective:** 6 December 2026  
**Applies to:** iOS, Android, Web Hub, backend, database, APIs, CI/CD, documentation, support and release assets.

## 1. One product only

GATIVX is the only product name and the only member-facing application identity. All platforms are implementations of the same GATIVX product, not separate apps or successor products.

Use **GATIVX** consistently in:
- App names, launch/splash screens, icons, login, registration, onboarding and navigation.
- Member profiles, activity history, settings, notifications and support messages.
- Website/Web Hub titles, metadata, manifests, install prompts and service-worker labels.
- Backend-facing product labels, release notes, documentation and marketing material.

## 2. Legacy names are not product identities

Names from earlier experiments, prototypes, internal projects or development approaches must not appear as current product names, app choices, separate destinations or member-facing branding.

Do not create parallel applications, duplicate account systems, separate member identities, competing dashboards or new product namespaces under legacy names.

Where old identifiers remain necessary for technical compatibility (for example, database keys, package identifiers, migration history, repository paths, class names or historical records):
- Treat them strictly as internal legacy identifiers, not product branding.
- Do not rename or delete them blindly if doing so could break installed builds, app-store identity, data access, authentication, sync, backups or upgrades.
- Prefer a documented, tested migration to GATIVX naming where technically safe.
- Preserve user data and account continuity. Never discard historical activity or profile records as part of a branding cleanup.

## 3. One coordinated product across platforms

iOS, Android and Web Hub remain separate engineering workstreams, but must share:
- One GATIVX product identity and member-facing experience.
- The same account/member identity and authorization boundaries.
- Compatible profile, activity-session, history and synchronization contracts.
- Consistent onboarding requirements, terminology, privacy disclosures and user-visible status.

Platform-specific implementation details may differ where required by the operating system. They must not create separate products or incompatible member data.

## 4. No feature expansion before stabilization

Prioritize existing release blockers, data integrity, authentication, onboarding, activity save/recovery/sync, privacy and platform CI. Do not add unrelated features while critical defects remain open.

## 5. Required audit before legacy removal

For every legacy identifier found, classify it as:
1. User-visible branding — replace with GATIVX.
2. Internal compatibility identifier — retain until a safe migration is proven.
3. Historical record or migration — preserve; do not rewrite historical data destructively.
4. Dead code or unused asset — remove only after reference checks and tests demonstrate it is safe.

Before changing a technical identifier, search all source, build configuration, manifests, deep links, entitlements, database schema/RPCs, migrations, stored data, CI workflows and release scripts. Test upgrades and sign-in continuity.

## 6. Acceptance criteria

A release may claim GATIVX-only branding only when:
- All user-facing surfaces consistently display GATIVX.
- No legacy product names are presented as separate apps or choices.
- Existing member accounts and historical activities remain accessible.
- iOS, Android and Web Hub use compatible identity and data contracts.
- Automated checks and platform tests pass for the affected changes.
- Any unavoidable internal legacy identifiers are documented as compatibility-only.

This policy does not authorize destructive deletion, unreviewed package/bundle-ID changes, database renames, or removal of existing member data.
