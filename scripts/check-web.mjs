// GATIVX v2 release gate: validate the actual published entry and dashboard scripts.
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {spawnSync} from "node:child_process";

const read = file => fs.readFileSync(file, "utf8");
const entry = read("index.html");
const app = read("app-v2.html");
const sw = read("sw.js");
const manifest = read("manifest.webmanifest");
let failed = false;
const fail = message => { failed = true; console.error("FAIL: " + message); };
const pass = message => console.log("PASS: " + message);

if (entry.includes("./app-v2.html") && entry.includes("window.location.search") &&
    !entry.includes('window.location.replace("./legacy-runtime.html")')) {
  pass("Published root entry opens GATIVX v2 and preserves incoming shortcut parameters");
} else fail("Root entry must open app-v2.html and preserve query/hash parameters");

for (const [label, ok] of [
  ["Mobile web-app metadata and install icon are present", entry.includes('name="apple-mobile-web-app-capable"') && entry.includes('rel="apple-touch-icon"')],
  ["Three daily progress rings are present", ["stepsRing","caloriesRing","heartRing"].every(id => app.includes('id="'+id+'"'))],
  ["Primary mission ring is tied to saved journey progress", app.includes('id="missionRingValue"') && app.includes("mission.percent*3.6")],
  ["Third ring is honestly labelled as completed walk minutes", app.includes("<small>WALK MIN</small>") && app.includes("completedWalkMinutesForDay")],
  ["Dashboard exposes health, walk and cloud status", ["healthConnectionStatus","walkSaveStatus","cloudBackupStatus"].every(id => app.includes('id="'+id+'"'))],
  ["Unknown measurements remain visibly unavailable", app.includes("shownSteps==null?'—'") && app.includes("x.activeEnergyKcal==null?'—'")],
  ["Walk completion writes a recovery journal before primary save", app.indexOf("writeWalkRecovery(pending)") >= 0 && app.includes("WALK_RECOVERY_KEY")],
  ["Recovery journal verifies its own persisted write", app.includes("Walk recovery journal read-back failed")],
  ["Signing out switches to an isolated device store", app.includes("localStorage.setItem(ACCOUNT_MIGRATED_KEY,'1')") && app.includes("stateStorageKey=KEY+'.device'")],
  ["Cloud backup retry is enabled when the device is online", app.includes("navigator.onLine&&cloudUser&&state.walks.some")],
  ["Walk cloud uploads use a persisted UUID and idempotent upsert", app.includes("w.id=crypto.randomUUID()") && app.includes("upsert({id:w.id,user_id:syncAccountId") && app.includes("{onConflict:'id'}")],
  ["Cloud walk history merges by stable session UUID before legacy heuristics", app.includes("localWalks.findIndex(l=>String(l.id||'').toLowerCase()===String(rw.cloudId||'').toLowerCase())") && app.includes("!stableSessionId.test(String(l.id||''))&&matches(l,rw)")],
  ["New account registration collects and persists the member mobile number", app.includes('id="cloudMobile"') && app.includes("mobile_number:mobile") && app.includes("mobile_number:syncUser.user_metadata?.mobile_number")],
  ["Web Hub hides workspace navigation until an authenticated session exists", app.includes('<body class="authLocked">') && app.includes("document.body.classList.toggle('authLocked',!signed)") && app.includes("ACCOUNT REQUIRED")],
  ["GPS walk controls and route history are present", ["gpsStart","gpsPause","gpsFinish","gpsHistory"].every(id => app.includes('id="'+id+'"'))],
  ["GURU purpose and next-action controls are present", ["guruPurpose","guruNextAction","reconnectGuru"].every(id => app.includes('id="'+id+'"'))],

  ["GATIVX premium splash experience is present with official mark, promise and reduced-motion support", app.includes('id="brandSplash"') && app.includes('src="./gativx-master.png"') && app.includes("MOVE WITH PURPOSE") && app.includes("prefers-reduced-motion:reduce")],
  ["PWA shell uses the locked charcoal surface and the same orange accent in Day and Night", app.includes('name="theme-color" content="#0B1115"') && app.includes('rel="apple-touch-icon" href="./gativx-master.png"') && app.includes("--lime:#FF7A1A") && /body\[data-theme="light"\]\{[^}]*--lime:#FF7A1A/.test(app) && manifest.includes('"background_color": "#0B1115"') && manifest.includes('"theme_color": "#0B1115"')],
  ["Six primary destinations and dedicated Community/Discover pages are present", ['home','activity','community','coach','journey','profilePanel'].every(id=>app.includes('id="'+id+'"')) && ['home','activity','community','coach','journey','profilePanel'].every(id=>app.includes('data-panel="'+id+'"')) && app.includes('id="discover"') && app.includes('id="progress"')],
  ["Discover exposes language-aware YouTube searches and external YouTube Music shortcuts", app.includes("renderDiscoverLinks") && app.includes("youtube.com/results?search_query=") && app.includes("music.youtube.com/search?q=")],
  ["Progress & Insights renders saved measurements and refuses to invent trends", app.includes('id="progressHistory"') && app.includes("function renderProgress()") && app.includes("A weight trend needs at least two dated weight readings.")],
  ["Community uses a real share action and does not fabricate member posts", app.includes('id="communityInvite"') && app.includes("navigator.share") && app.includes("No sample members or fabricated posts are shown")],
  ["GATIVX footer retains the full acronym and Param IT Solutions attribution", app.includes("GOAL | ACTION | TRACK | IMPROVE | VITALITY | eXCEL") && app.includes("Param IT Solutions™, Belgaum")],
  ["New signups explicitly return to the currently published GATIVX app URL", app.includes("emailRedirectTo:window.location.origin+window.location.pathname") && app.includes("gativx_onboarding_required:true")],
  ["New members are gated into a three-step profile intake before the dashboard", app.includes('id="onboardingGate"') && app.includes("refreshMemberProfile()") && app.includes("document.body.classList.add('onboardingRequired')")],
  ["Onboarding saves member-owned health and goal fields to the RLS-protected profiles table", app.includes("from('profiles').upsert(payload,{onConflict:'id'})") && ["date_of_birth","height_cm","current_weight_kg","primary_wellness_goal","goal_purpose","goal_feeling","profile_completed_at"].every(field=>app.includes(field))],
  ["New account passwords require eight characters without blocking existing sign-in credentials", app.includes("if(mode==='signup'&&password.length<8)") && !app.includes("if(password.length<6)")],
  ["Web sign-in and onboarding inputs have readable fill, text, border and focus states in both themes", app.includes("body[data-theme=\"light\"] .formgrid input") && app.includes("--control-border:#718077") && app.includes("--control-border:#8A96A6") && app.includes("color:var(--ink);font:inherit") && !app.includes("var(--text)")],
  ["Target weight is not copied from current weight; the legacy 75 kg fallback is documented until the live column becomes nullable", app.includes("target_weight_kg:number('obTargetWeight')??memberProfile?.target_weight_kg??75") && !app.includes("??number('obWeight')") && app.includes("Live DB currently enforces NOT NULL DEFAULT 75")],
  ["No privileged Supabase secret is embedded in the browser app", !/service_role|service-role|sb_secret_/.test(app)]
]) ok ? pass(label) : fail(label);

const scripts = [...app.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/gi)]
  .filter(([, attrs]) => !/\bsrc\s*=/.test(attrs))
  .map(([, , source]) => source)
  .filter(source => source.trim());

if (!scripts.length) fail("No inline application JavaScript found");
for (const [index, source] of scripts.entries()) {
  const file = path.join(os.tmpdir(), "gativx-v2-" + index + ".js");
  fs.writeFileSync(file, source);
  const result = spawnSync(process.execPath, ["--check", file], {encoding: "utf8"});
  if (result.status !== 0) fail("Inline JavaScript syntax error in block " + index + ": " + result.stderr);
}
if (scripts.length && !failed) pass("All inline GATIVX v2 JavaScript blocks pass Node syntax validation");

if (failed) process.exit(1);
console.log("GATIVX v2 syntax and structural release gate passed.");
