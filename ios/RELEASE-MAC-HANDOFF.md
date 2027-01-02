# GATIVX iOS Release preparation — Mac handoff

This branch adds a separate manual GitHub Actions workflow for an optimized iPhone Release candidate. It does not change the existing iOS CI workflow, the production app, Supabase, or the current installed iPhone app.

## What the Release candidate workflow does

1. Generates the Xcode project from `ios/gativx-project.yml`.
2. Builds the iPhone target using **Release** configuration (not Debug).
3. Assigns a unique India-time dated identity and a monotonically increasing workflow build number.
4. Sets the app's marketing version, bundle build number and `GATIVXReleaseID` Info.plist value.
5. Checks the packaged app metadata, permission descriptions and absence of the Debug dylib.
6. Produces a dated **unsigned Release IPA candidate** and retains the Xcode archive for 90 days.

The candidate is deliberately unsigned. It is not installable until Xcode signs it using a valid Apple development team and provisioning profile. A successful build does not prove HealthKit entitlement provisioning.

## Run the Release candidate workflow

Merging the approved iOS changes to `main` automatically starts this Release candidate workflow. You can also rerun it manually from the repository's Actions tab by choosing **GATIVX iOS Release Candidate** → **Run workflow**. Keep marketing version `1.0.0` unless a product-version change is approved. Download the dated artifact and retain the full artifact and archive as rollback evidence.

## Finish signing on the Mac

1. Install the current stable Xcode supported by the Mac and open Terminal.
2. Clone the repository and check out the approved GATIVX release commit/branch.
3. Install XcodeGen, then generate the project:
   ```sh
   brew install xcodegen
   cd Mission-75/ios
   xcodegen generate --spec gativx-project.yml --project .
   open GATIVX.xcodeproj
   ```
4. In Xcode, select the **GATIVX** target → **Signing & Capabilities**. Select the Apple account/team intended for testing and enable automatic signing.
5. Confirm Xcode can provision both **HealthKit** and **HealthKit Background Delivery** for this exact bundle identifier. Do not remove the entitlements just to make signing succeed: that would not be a HealthKit-capable build.
6. Select **Any iOS Device (arm64)** and choose **Product → Archive** with the Release configuration. Use the same marketing version/build number and release identity as the candidate, or increment the build number if rebuilding.
7. In Organizer, inspect the archive's signing and entitlements. Export/install only if Xcode reports a valid signed archive and the required HealthKit entitlements are present.
8. Install on the iPhone, preserve the existing app until the replacement is ready, then test sign-in, Apple Health permission, Active Energy, Steps, background refresh and cloud sync.

## If only a free Apple account is available

Try automatic signing and inspect the actual provisioning result. Apple may not allow the HealthKit capabilities for a free Personal Team. If Xcode refuses to provision them, stop there: do not strip the HealthKit entitlements and call the result a functional HealthKit release. Keep the existing installed app and use the unsigned Release archive only for engineering validation until an eligible signing route is available.

## Release identity

Every candidate is labelled `GATIVX-YYYYMMDD-HHMM-BUILDnnnn-Rnn` in India time. The identity is embedded in the app Info.plist as `GATIVXReleaseID`, included in the IPA filename, artifact name and ReleaseInfo.txt. The iOS CFBundleVersion uses the numeric workflow run number and attempt (for example `1.1`), so reruns receive a new build number too. Never relabel a Debug/test build as a Release.

## Device verification gate

A successful GitHub build is not a physical-device test. The release remains **not approved** until the signed app is installed on the iPhone and the HealthKit → native app → Supabase → Web Hub flow is observed with genuine readings. Keep the previous IPA/archive and app install untouched until that gate passes.
