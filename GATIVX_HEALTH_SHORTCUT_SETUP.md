# GATIVX Today — Apple Health Shortcut bridge

The dashboard is a static page. iOS Safari cannot read HealthKit directly; the iPhone Shortcut must read Apple Health and pass a JSON payload to this page.

## Dashboard URL (after the page is deployed)
`https://sbscorpsales-ship-it.github.io/Mission-75/health-today.html`

## Payload contract
Pass a URL-encoded JSON object in the `data` query parameter (or base64url JSON in `data64`).

```json
{
  "date": "2026-11-29",
  "name": "Ranjeetsingh N. Rajput",
  "steps": 2994,
  "activeKcal": 121,
  "exerciseMin": null,
  "distanceKm": 2.8,
  "restingKcal": 1536,
  "latestHr": null,
  "avgHr": null,
  "walkingSpeed": null,
  "stepLength": null,
  "flights": 1,
  "asymmetry": null,
  "workoutMin": null,
  "sleepHours": null,
  "doubleSupportTime": 28.8,
  "oxygen": null
}
```

Use `null` when a reading is not available. Never use a historical average as today's value. Sleep should be the most recent completed sleep period, labelled with its actual date if it is not last night's sleep.

## Shortcut workflow
1. Grant Shortcuts read access to the relevant Health categories in Health → profile → Apps and Services → Shortcuts.
2. In the Shortcut, use **Find Health Samples** for each metric, with Start Date set to Today for daily totals. For heart rate use the latest sample within the selected period; for average heart rate calculate the average of today's samples. For workout duration and exercise minutes use their corresponding Health sample types.
3. Convert units before building the payload: metres → km, m/s → km/h, metres → cm, seconds → minutes/hours as appropriate.
4. Build a Dictionary using the exact keys above. Use numeric values, not formatted strings; unavailable readings should be null or omitted.
5. Get the dictionary as JSON, URL-encode it, and open the dashboard URL with `?data=` followed by the encoded JSON.
6. Test against Health → Show All Health Data for the same date before trusting the totals.

The page itself never fabricates a reading. It displays an em dash for missing values and keeps a same-day local cache only.
