# GATIVX Apple Health Shortcut Bridge

## Purpose

Provide a free, user-initiated Apple Health → Shortcuts → authenticated GATIVX Web Hub → Supabase bridge for daily Active Energy. This is a fallback and diagnostic path; it does not replace native HealthKit.

## Security model

- The Shortcut runs locally on the member's iPhone and asks Apple for Health access.
- The Shortcut returns a small JSON result through Apple's documented x-callback-url mechanism.
- The callback opens the HTTPS GATIVX Web Hub. The Web Hub requires the existing signed-in Supabase session.
- The Web Hub validates the JSON and calls the existing authenticated sync_healthkit_daily_energy RPC. That RPC derives user_id from auth.uid(); the payload cannot choose another member.
- No service-role key, password, access token, or long-lived secret is stored in the Shortcut.
- The member confirms the import before any write. Repeated imports are idempotent and the RPC rejects older timestamps.
- No sample is represented as zero. If Apple returns no samples, nothing is written.

## Create the Shortcut once

Apple does not let a third-party website silently install a Shortcut into a member's Shortcuts library. The member must add the workflow in the Shortcuts app once. Name it exactly:

GATIVX Health Sync

Actions, in order:

1. **Find Health Samples**
   - Find All Health Samples.
   - Filter: Type is Active Energy.
   - Filter: Start Date is in the last 30 days.
   - Unit: kcal.
   - Group by: Day.
   - Sort by: Start Date, oldest first.
   - Turn Limit off.
   - Turn any Fill Missing option off. Missing days must remain absent, not become zeroes.
2. **Repeat with Each** item from the Health Samples result.
3. Inside the repeat:
   - Get Start Date from the Repeat Item.
   - Format Date as custom yyyy-MM-dd using the iPhone's local calendar.
   - Get Value from the Repeat Item.
   - Round to 0 decimal places (the current GATIVX daily field stores whole kcal).
   - Create a Dictionary with keys date and kcal.
   - Add that Dictionary to a variable/list named Days.
4. After the repeat, create a Dictionary:
   - version: Number 1
   - metric: Text active_energy
   - days: the Days list
5. Convert the Dictionary to JSON text (use Get Text from Input on the Dictionary if required by the current Shortcuts version).
6. Make that JSON text the final Shortcut output. Do not add a later action that replaces the output.

Expected output shape:

```json
{
  "version": 1,
  "metric": "active_energy",
  "days": [
    {"date": "2027-01-01", "kcal": 412},
    {"date": "2027-01-02", "kcal": 287}
  ]
}
```

Only include days for which Apple returned a genuine Active Energy sample. The example values are illustrative, not health readings.

## Run from GATIVX

1. Open the GATIVX Web Hub on the iPhone in Safari.
2. Sign in to the same GATIVX account used by the iOS app.
3. Open Account Sync Status.
4. Tap Sync from Apple Health Shortcut.
5. Approve Apple's Health read prompt for Active Energy when asked.
6. The Shortcut returns to the Web Hub through x-success.
7. Review and confirm the number of days before import.
8. The Web Hub calls the authenticated sync_healthkit_daily_energy RPC for each day and refreshes the account display.

The callback URL uses Apple's documented scheme:

```
shortcuts://x-callback-url/run-shortcut?name=GATIVX%20Health%20Sync&x-success=<URL-encoded-GATIVX-callback>
```

Apple appends the Shortcut's textual result to the success URL as the result parameter. The Web Hub removes the callback payload from the visible address bar before processing it.

## First-run validation

Before trusting the bridge for long-term use, compare at least three dates against Health → Activity → Active Energy (and the detailed daily view). If the Shortcut total differs, do not import that period as authoritative until the grouping/source behaviour is understood.

Check:
- Does the Health app show Active Energy for the date?
- Does Find Health Samples return the same daily total?
- Does the returned date use the iPhone's local day, not UTC?
- Does GATIVX show the same integer kcal after import?
- Does a repeated run leave the value unchanged?
- Does an empty result leave the existing cloud record untouched?

## Known limitations

- This is a user-initiated bridge. A Shortcut can also be scheduled through a personal automation, but iOS may require confirmation or foreground execution for Health access and callback handling. Do not promise silent background sync until tested on the actual iPhone.
- Apple's Shortcuts UI and action labels can vary by iOS release.
- Group By Day must be checked against the Health app because source overlap and data-source priority can affect totals.
- This first bridge imports Active Energy only. Steps, distance, exercise, heart rate, sleep and other metrics require separate metric-specific validation and mappings.
- The bridge does not bypass HealthKit privacy. Apple can return no visible samples even when the Health app itself displays data, depending on access and sample availability.

## Official references

- Apple: Find and Filter actions in Shortcuts: https://support.apple.com/guide/shortcuts/intro-to-find-and-filter-actions-apd3c845e881/ios
- Apple: Dictionaries in Shortcuts: https://support.apple.com/guide/shortcuts/using-dictionaries-in-shortcuts-apd43b69f337/ios
- Apple: Run a Shortcut by URL: https://support.apple.com/guide/shortcuts/run-a-shortcut-using-a-url-scheme-apd624386f42/ios
- Apple: x-callback-url: https://support.apple.com/guide/shortcuts/use-x-callback-url-apdcd7f20a6f/ios
- Apple: Export all Health data: https://support.apple.com/guide/iphone/share-your-health-data-iph5ede58c3d/ios
