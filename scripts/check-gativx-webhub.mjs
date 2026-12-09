import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const html = readFileSync("web-hub.html", "utf8");
const requiredPages = ["dashboard","activity","journey","goals","workouts","health","nutrition","sleep","hydration","media","guru","reports","community","challenges","settings"];
assert.match(html, /<title>GATIVX — Your Web Hub<\/title>/);
assert.match(html, /id="login-screen"/, "Existing GATIVX account sign-in must be present");
assert.match(html, /signInWithPassword/, "Web Hub must use the existing email/password account");
assert.match(html, /crarbbsvcczwmtvxyrxo\.supabase\.co/, "Use the existing GATIVX Supabase project");
assert.match(html, /sb_publishable_XAGRFtrWrFqJ-SfXh2WbRQ_jCcPnr-6/, "Use the existing publishable key, never a service-role key");
assert.match(html, /onAuthStateChange/, "Account state must be observed");
assert.match(html, /auth\.getSession/, "Existing sessions must be restored");
assert.match(html, /data-theme="day"/, "Day mode must be the default");
assert.match(html, /theme-night/, "Night mode control must exist");
assert.match(html, /localStorage\.setItem\('gativx\.webhub\.theme\.v1'/, "Theme preference must persist locally");
for (const page of requiredPages) {
  assert.ok(html.includes('data-page="' + page + '"'), "Missing navigation item: " + page);
  assert.ok(html.includes("['" + page + "'"), "Missing page registry entry: " + page);
}
assert.equal((html.match(/data-page="/g) || []).length, 15, "Exactly 15 top-level pages must be present");
for (const table of ["profiles","daily_logs","motion_daily_steps","walk_sessions"]) {
  assert.ok(html.includes(".from('" + table + "')"), "Missing shared account table: " + table);
}
assert.match(html, /\.eq\('user_id',uid\)/, "Member data queries must be scoped to the authenticated user");
assert.match(html, /\.eq\('id',uid\)/, "Profile query must be scoped to the authenticated user");
assert.match(html, /read-only in this Web Hub release/i, "Web Hub must clearly state its read-only scope");
assert.match(html, /Not connected to the current Web Hub data contract/, "Unsupported sleep/health metrics must not be fabricated");
assert.match(html, /youtube\.com\/results\?search_query=/, "YouTube discovery links must exist");
assert.match(html, /music\.youtube\.com/, "YouTube Music link must exist");
assert.match(html, /open\.spotify\.com/, "Music provider link must exist");
assert.doesNotMatch(html, /7,842|362 kcal|1,520 kcal|72 bpm|5\.6 km/, "No illustrative health or activity metrics may be shown as live member data");
assert.doesNotMatch(html, /signUp\(|\.insert\(|\.upsert\(/, "Web Hub is read-only; it must not create or mutate account records");

const inlineScripts = html.split("<script>").slice(1).map(part => part.split("</script>")[0]);
assert.ok(inlineScripts.length >= 1, "Expected the Web Hub application script");
for (const [index, source] of inlineScripts.entries()) new vm.Script(source, { filename: "gativx-webhub-inline-" + (index + 1) + ".js" });
console.log("PASS: 15-page GATIVX Web Hub, existing-account auth, member-scoped read-only Supabase sync, day/night mode, media links and inline JavaScript syntax.");
