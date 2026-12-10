import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const html = readFileSync("web-hub.html", "utf8");
const entry = readFileSync("index.html", "utf8");
const manifest = JSON.parse(readFileSync("manifest.webmanifest", "utf8"));
const requiredPages = ["dashboard","activity","journey","goals","workouts","health","nutrition","sleep","hydration","media","guru","reports","community","challenges","settings"];
assert.match(entry, /window\.location\.replace\("\.\/web-hub\.html"\+window\.location\.search\+window\.location\.hash\)/, "The hosted root must preserve query/hash and open the Web Hub");
assert.match(entry, /rel="canonical" href="\.\/web-hub\.html"/, "The hosted root must identify the Web Hub as its canonical app");
assert.equal(manifest.start_url, "./web-hub.html", "A home-screen install must launch the Web Hub");
assert.equal(manifest.id, "./web-hub.html", "A home-screen install must identify the Web Hub app");
assert.match(html, /rel="manifest" href="\.\/manifest\.webmanifest"/, "The Web Hub must expose its install metadata");
assert.match(html, /<title>GATIVX — Your Web Hub<\/title>/);
assert.match(html, /Meaning of GATIVX:<\/strong> Goal · Activity · Tracking · Insight · Vitality · Xcellence\./, "The GATIVX acronym must end with Xcellence, not Transform.");
assert.match(html, /id="login-screen"/, "Existing GATIVX account sign-in must be present");
assert.match(html, /signInWithPassword/, "Web Hub must use the existing email/password account");
assert.match(html, /crarbbsvcczwmtvxyrxo\.supabase\.co/, "Use the existing GATIVX Supabase project");
assert.match(html, /sb_publishable_XAGRFtrWrFqJ-SfXh2WbRQ_jCcPnr-6/, "Use the existing publishable key, never a service-role key");
assert.match(html, /onAuthStateChange/, "Account state must be observed");
assert.match(html, /function clearAccountData\(/, "Account-scoped data must be cleared when the signed-in member changes");
assert.match(html, /function clearSignedOutView\(/, "Sign-out must clear rendered account data and identity fields");
assert.match(html, /activeAccountLoads=new Set\(\)/, "Concurrent refreshes must be tracked per member so an old account request cannot block a new member's load");
assert.match(html, /if\(!user\|\|user\.id!==uid\)return/, "A response for a previous account must not update the current account view");
assert.match(html, /#login-screen\[hidden\],#app-shell\[hidden\]\{display:none!important\}/, "The sign-in gate and private app shell must honor their hidden state despite layout CSS");
assert.match(html, /auth\.getSession/, "Existing sessions must be restored");
assert.match(html, /startAutoRefresh/, "Account data must refresh automatically while the Web Hub is open");
assert.match(html, /setInterval/, "Automatic account refresh timer must be present");
assert.match(html, /visibilitychange/, "Returning to a visible Web Hub tab must trigger an immediate refresh");
assert.match(html, /data-theme="day"/, "Day mode must be the default");
assert.match(html, /theme-night/, "Night mode control must exist");
assert.match(html, /localStorage\.setItem\('gativx\.webhub\.theme\.v1'/, "Theme preference must persist locally");
for (const page of requiredPages) {
  assert.ok(html.includes('data-page="' + page + '"'), "Missing navigation item: " + page);
  assert.ok(html.includes("['" + page + "'"), "Missing page registry entry: " + page);
}
assert.equal((html.match(/data-page="/g) || []).length, 15, "Exactly 15 top-level pages must be present");
for (const table of ["profiles","daily_logs","motion_daily_steps","walk_sessions","activity_sessions"]) {
  assert.ok(html.includes(".from('" + table + "')"), "Missing shared account table: " + table);
}
assert.match(html, /\.from\('activity_sessions'\)/, "Step-only and GPS activity sessions must be read from the shared session table");
assert.match(html, /sleep_hours/, "Sleep page must read the existing logged sleep-duration field");
assert.match(html, /id="sleep-latest"/, "Sleep page must expose the latest logged duration");
assert.match(html, /function renderSleep\(/, "Sleep page must render saved duration history");
assert.match(html, /\.eq\('user_id',uid\)/, "Member data queries must be scoped to the authenticated user");
assert.match(html, /\.eq\('id',uid\)/, "Profile query must be scoped to the authenticated user");
assert.match(html, /read-only in this Web Hub release/i, "Web Hub must clearly state its read-only scope");
assert.match(html, /Not connected to the current Web Hub data contract/, "Unsupported sleep/health metrics must not be fabricated");
assert.match(html, /youtube\.com\/results\?search_query=/, "YouTube discovery links must exist");
assert.match(html, /music\.youtube\.com/, "YouTube Music link must exist");
assert.match(html, /open\.spotify\.com/, "Music provider link must exist");
assert.doesNotMatch(html, /7,842|362 kcal|1,520 kcal|72 bpm|5\.6 km/, "No illustrative health or activity metrics may be shown as live member data");
assert.doesNotMatch(html, /signUp\(|\.insert\(|\.upsert\(/, "Web Hub is read-only; it must not create or mutate account records");

const stepHelpersStart = html.indexOf("function motionForDay(");
const stepHelpersEnd = html.indexOf("function latestWeight()", stepHelpersStart);
assert.ok(stepHelpersStart >= 0 && stepHelpersEnd > stepHelpersStart, "Dashboard must define shared Core Motion fallback helpers");
const stepHelpers = html.slice(stepHelpersStart, stepHelpersEnd);
const stepContext = {
  daily: [{ log_date: "2026-12-08", steps: 1200, steps_source: "manual" }],
  motion: [{ log_date: "2026-12-09", steps: 4321 }],
  todayKey: () => "2026-12-09",
  num: value => Number.isFinite(Number(value)) ? Number(value) : null,
  sourceLabel: value => value === "apple_health" ? "Apple Health" : value
};
vm.runInNewContext(stepHelpers, stepContext);
assert.equal(stepContext.effectiveSteps(null), 4321, "Today's motion steps must display even when daily_logs has no row");
assert.equal(stepContext.effectiveStepSource(null), "Device pedometer", "A motion-only dashboard value must identify its source");
assert.equal(stepContext.effectiveSteps({ log_date: "2026-12-09", steps: 5100, steps_source: "apple_health" }), 5100, "Measured Apple Health total must retain priority when present");
assert.equal(stepContext.effectiveSteps({ log_date: "2026-12-09", steps: 300, steps_source: "manual" }), 4321, "Current device pedometer total must supersede a stale manual daily value");
assert.equal(JSON.stringify(stepContext.combinedDailyRows().map(row => row.log_date)), JSON.stringify(["2026-12-09", "2026-12-08"]), "Motion-only dates must appear in the activity and reports history");

const sessionHelpersStart = html.indexOf("function routeDistanceMeters(");
const sessionHelpersEnd = html.indexOf("function renderAll(", sessionHelpersStart);
assert.ok(sessionHelpersStart >= 0 && sessionHelpersEnd > sessionHelpersStart, "Web Hub must define GPS route merge and distance helpers");
const sessionContext = {
  num: value => Number.isFinite(Number(value)) ? Number(value) : null,
  walks: [{ id: "shared-route", distance_m: 1500, route_points: [{ latitude: 0, longitude: 0 }, { latitude: 0, longitude: 0.001 }] }],
  activities: [
    { session_id: "shared-route", steps: 42, route_points: [{ latitude: 0, longitude: 0 }, { latitude: 0, longitude: 0.002 }] },
    { session_id: "android-route", steps: 12, route_points: [{ latitude: 0, longitude: 0 }, { latitude: 0, longitude: 0.001 }, { latitude: 0, longitude: 0.002, breakBefore: true }, { latitude: 0, longitude: 0.003 }] },
    { session_id: "step-only", steps: 500, route_points: [] }
  ]
};
vm.runInNewContext(html.slice(sessionHelpersStart, sessionHelpersEnd), sessionContext);
const mergedSessions = sessionContext.allWorkouts();
const sharedRoute = mergedSessions.find(row => row.id === "shared-route");
const androidRoute = mergedSessions.find(row => row.id === "android-route");
const stepOnly = mergedSessions.find(row => row.id === "step-only");
assert.equal(mergedSessions.length, 3, "Shared session IDs must deduplicate cross-table records");
assert.equal(sharedRoute.route_points.length, 2, "The authoritative walk route must survive cross-table merge");
assert.equal(sharedRoute.distance_m, 1500, "A stored walk distance must remain authoritative after merge");
assert.equal(androidRoute.route_points.length, 4, "Android activity-session GPS points must not be discarded");
assert.ok(Math.abs(sessionContext.workoutDistanceMeters(androidRoute) - 222.39) < 1, "Activity-session GPS distance must derive from real points without bridging route breaks");
assert.equal(sessionContext.workoutDistanceLabel(stepOnly), "—", "Step-only sessions must not show fabricated zero distance");


const inlineScripts = html.split("<script>").slice(1).map(part => part.split("</script>")[0]);
assert.ok(inlineScripts.length >= 1, "Expected the Web Hub application script");
for (const [index, source] of inlineScripts.entries()) new vm.Script(source, { filename: "gativx-webhub-inline-" + (index + 1) + ".js" });
console.log("PASS: 15-page GATIVX Web Hub, existing-account auth, member-scoped read-only Supabase sync, day/night mode, media links and inline JavaScript syntax.");
