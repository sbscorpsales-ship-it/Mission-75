# GATIVX Safe Parallel Debugging Workstream

## Purpose
This branch is an isolated engineering lane for reducing debugging complexity without changing the active PR #173 candidate or the production/base branch.

## Safety rules
- Keep this branch separate from PR #173 until its changes are independently reviewed and tested.
- Do not rewrite or delete existing activity, profile, health, or account data.
- Do not change production Supabase data, schemas, credentials, or policies from this lane.
- Keep iOS, Android, and Web Hub changes and test evidence separate.
- Make one defect-focused change per commit; include a regression test with each behavior change.
- Never label a build or integration as verified without CI evidence; never label device behavior as verified without a real-device test.
- Preserve the approved GATIVX visual design and existing cross-platform data contracts.

## Current source boundaries
- iOS UI/orchestration: `ios/GATIVX/ContentView.swift` (large view/orchestration file; refactor only in small behavior-preserving slices).
- iOS activity persistence: `ios/GATIVX/Storage/ActivitySessionStore.swift`.
- iOS route capture: `ios/GATIVX/GPSRouteRecorder.swift`.
- iOS HealthKit: `ios/GATIVX/HealthKit/HealthKitManager.swift`.
- iOS cloud/account transport: `ios/GATIVX/Cloud/SupabaseRESTClient.swift`.
- iOS data models: `ios/GATIVX/Models/`.
- iOS UI regression tests: `ios/GATIVXUITests/GATIVXDashboardUITests.swift`.

## Debug order
1. Reproduce the reported defect with a focused test.
2. Trace one owner for state, persistence, and sync; avoid duplicate sources of truth.
3. Make the smallest isolated change.
4. Run the focused regression test, then the platform suite.
5. Inspect logs and artifacts; record the exact commit and run IDs.
6. Promote only tested commits through review; do not merge automatically.

## Initial priorities
- Confirm the profile and Guru editor keyboard-focus regressions on a clean simulator.
- Confirm Finish & Save persists exactly one session and survives app relaunch.
- Confirm GPS route, moving time, and calorie summaries are saved with the same session.
- Verify HealthKit permission and export behavior separately from local activity persistence.
- Preserve account/guest isolation and ensure no guest data is uploaded.
- Keep Android Health Connect and Web Hub browser checks in their own workstreams.

## Status vocabulary
Use only: **Fixed**, **Under implementation**, **Pending verification**, **Blocked**, **Not tested**, or **Failed**. A successful build alone does not prove runtime behavior.
