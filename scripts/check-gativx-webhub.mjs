import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const html=readFileSync("web-hub.html","utf8");
const entry=readFileSync("index.html","utf8");
const manifest=JSON.parse(readFileSync("manifest.webmanifest","utf8"));
const script=(html.match(/<script>([\s\S]*?)<\/script>/)||[])[1]||"";
assert.match(entry,/window\.location\.replace\("\.\/app-v2\.html"\+window\.location\.search\+window\.location\.hash\)/,"Existing root GATIVX app remains the public entry point");
assert.equal(manifest.start_url,"./");
assert.equal(manifest.id,"./");
assert.equal((html.match(/<section[^>]*class="[^"]*view-section/g)||[]).length,15,"The uploaded 15-page design must remain intact");
assert.equal((html.match(/class="nav-item/g)||[]).length,15,"All 15 navigation destinations must remain intact");
assert.match(html,/id="appShell"/,"Private app shell must exist");
assert.match(html,/hidden="" id="appShell"/,"Private app shell must be hidden before authentication");
assert.match(html,/id="authModal"/,"Registered-member sign-in modal must exist");
assert.match(script,/signInWithPassword/,"Use existing GATIVX email/password authentication");
assert.match(script,/onAuthStateChange/,"Observe Supabase auth state");
assert.match(script,/auth\.getSession/,"Restore an existing session");
assert.match(script,/https:\/\/crarbbsvcczwmtvxyrxo\.supabase\.co/,"Use mission75-cloud");
assert.match(script,/sb_publishable_XAGRFtrWrFqJ-SfXh2WbRQ_jCcPnr-6/,"Use the existing publishable key only");
assert.match(html,/@supabase\/supabase-js@2\.120\.0/,"Pin the browser SDK");
for(const table of ["profiles","daily_logs","motion_daily_steps","walk_sessions","activity_sessions"])assert.ok(script.includes(".from('"+table+"')"),"Missing query for "+table);
assert.equal((script.match(/\.eq\('user_id',uid\)/g)||[]).length,4,"All user-owned reads must be user-scoped");
assert.match(script,/\.eq\('id',uid\)/,"Profile read must be user-scoped");
assert.match(script,/if\(!user\|\|user\.id!==uid\)return/,"Late responses must not overwrite a different signed-in account");
assert.match(script,/setInterval/,"60-second refresh timer must exist");
assert.match(script,/},60000\)/,"Refresh interval must be exactly 60 seconds");
assert.match(script,/visibilitychange/,"Returning to a visible tab must refresh account data");
assert.match(script,/function allWorkouts\(/,"Merge activity_sessions and walk_sessions");
assert.match(script,/session_id/,"Match activity sessions by session id");
assert.match(script,/sleep_hours/,"Use logged sleep duration only");
assert.match(html,/Apple Health direct access/,"Disclose direct Apple Health limitation");
assert.match(html,/unavailable in the current shared data contract/i,"Unsupported metrics must be identified");
assert.match(html,/id="activitySessionsList"/,"Show saved GPS and step-only session history");
assert.match(html,/data-bind="avgSteps"/,"Reports must show an actual average, not today’s step count");
assert.match(html,/data-bind="avgCalories"/,"Reports must show average active energy from logged days");
assert.match(html,/data-bind="avgHydration"/,"Reports must show average saved hydration");
assert.match(html,/Cumulative Synced Totals \(loaded history\)/,"History labels must not claim lifetime totals when reads are bounded");
assert.doesNotMatch(script,/window\.GATIVX_Telemetry|gativx_live_telemetry|ev\.data\.type/,"Remove the untrusted telemetry/localStorage bridge");
assert.doesNotMatch(script,/client\.from\([^)]*\)\.(insert|upsert|update|delete)\(/,"Web Hub must not write or delete account/mobile records");
assert.doesNotMatch(script,/auth\.signUp/,"Web Hub signs in existing registered accounts only");
assert.doesNotMatch(html,/8420|465 kcal|6\.1 km|118 \/ 76|spo2: 98/i,"Illustrative health payload values must not be present");

// Enforce the single owner-approved GATIVX acronym.
for (const [letter,word] of [["G","Goal"],["A","Activity"],["T","Tracking"],["I","Insight"],["V","Values"],["X","Transform"]]) {
  assert.match(html,new RegExp('<span class="letter-badge">'+letter+'</span><span><strong>'+word+'</strong>'),"Official GATIVX acronym mismatch for "+letter);
}
assert.doesNotMatch(html,/<strong>(Vitality|Xcellence|Action|Transformation|Improvement|Excellence)<\/strong>/i,"Conflicting GATIVX acronym remains in About page");

const stepStart=script.indexOf("function motionForDay(");
const stepEnd=script.indexOf("function latestDaily()",stepStart);
assert.ok(stepStart>=0&&stepEnd>stepStart,"Core Motion/day-step helpers must exist");
const stepContext={daily:[{log_date:"2026-12-08",steps:1200,steps_source:"manual"}],motion:[{log_date:"2026-12-09",steps:4321}],todayKey:()=>"2026-12-09",num:v=>Number.isFinite(Number(v))?Number(v):null,sourceLabel:v=>v};
vm.runInNewContext(script.slice(stepStart,stepEnd),stepContext);
assert.equal(stepContext.effectiveSteps(null),4321);
assert.equal(stepContext.effectiveSteps({log_date:"2026-12-09",steps:300,steps_source:"manual"}),4321);
assert.equal(stepContext.effectiveSteps({log_date:"2026-12-09",steps:5100,steps_source:"apple_health"}),5100);

const sessionStart=script.indexOf("function routeDistanceMeters(");
const sessionEnd=script.indexOf("function activeStreak()",sessionStart);
assert.ok(sessionStart>=0&&sessionEnd>sessionStart,"Session route and deduplication helpers must exist");
const sessionContext={num:v=>Number.isFinite(Number(v))?Number(v):null,walks:[{id:"shared-route",distance_m:1500,route_points:[{latitude:0,longitude:0},{latitude:0,longitude:.001}]}],activities:[{session_id:"shared-route",steps:42,route_points:[{latitude:0,longitude:0},{latitude:0,longitude:.002}]},{session_id:"android-route",steps:12,route_points:[{latitude:0,longitude:0},{latitude:0,longitude:.001},{latitude:0,longitude:.002,breakBefore:true},{latitude:0,longitude:.003}]},{session_id:"step-only",steps:500,route_points:[]}]};
vm.runInNewContext(script.slice(sessionStart,sessionEnd),sessionContext);
const merged=sessionContext.allWorkouts();
assert.equal(merged.length,3,"Same session IDs must deduplicate");
assert.equal(merged.find(x=>x.id==="shared-route").distance_m,1500,"Stored GPS distance remains authoritative");
assert.equal(merged.find(x=>x.id==="step-only").distance_m,null,"Step-only sessions must not invent GPS distance");
assert.ok(Math.abs(sessionContext.workoutDistanceMeters(merged.find(x=>x.id==="android-route"))-222.39)<1,"Route breaks must not be bridged");
new vm.Script(script,{filename:"gativx-webhub-inline.js"});
console.log("PASS: finalized 15-page design, registered-only sign-in, user-scoped mission75-cloud reads, 60-second refresh, step-only/GPS session merge, no fake health data, read-only access.");
