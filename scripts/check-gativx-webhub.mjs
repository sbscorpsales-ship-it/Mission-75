import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const html=readFileSync("web-hub.html","utf8");
const entry=readFileSync("index.html","utf8");
const manifest=JSON.parse(readFileSync("manifest.webmanifest","utf8"));
const bodyMigration=readFileSync("supabase/migrations/20261213090000_add_member_body_measurements.sql","utf8");
const script=(html.match(/<script>([\s\S]*?)<\/script>/)||[])[1]||"";
assert.match(entry,/window\.location\.replace\("\.\/app-v2\.html"\+window\.location\.search\+window\.location\.hash\)/,"Existing root GATIVX app remains the public entry point");
assert.equal(manifest.start_url,"./");
assert.equal(manifest.id,"./");
assert.equal((html.match(/<section[^>]*class="[^"]*view-section/g)||[]).length,16,"All 16 approved pages must be present");
assert.equal((html.match(/class="nav-item/g)||[]).length,16,"All 16 navigation destinations must be present");
assert.equal((html.match(/data-mobile-view="(?:dashboard|my-activity|goals|guru|settings)"/g)||[]).length,5,"Mobile bottom navigation must expose exactly five destinations");
assert.equal((html.match(/class="mobile-destinations-list"[\s\S]*?<li>/)||[]).length,1,"The remaining destinations must be available in the mobile menu");
assert.equal((html.match(/<li><button data-mobile-view="(?:journey|activity|vitals|nutrition|sleep|hydration|media|reports|community|challenges|about)"/g)||[]).length,11,"The mobile menu must retain all eleven non-bottom destinations");
assert.match(html,/id="view-my-activity"/,"The separate My Activity page must exist");
assert.match(html,/id="myActivityDailyHistory"/,"My Activity must render saved daily history");
assert.match(html,/id="latestActivityMessage"[\s\S]*id="latestActivityMetrics"/,"My Activity must prioritize today's latest saved session");
assert.match(html,/Today's latest saved session, with older activity details available when you open them/i,"Activity history must be compact by default");
assert.match(html,/id="bodyMeasuredOn"[\s\S]*id="saveBodyMeasurement"/,"Body measurements must be enterable from Health & Vitals");
assert.match(html,/US Navy circumference method/,"Body-fat estimates must disclose their calculation method");
assert.match(bodyMigration,/alter table public\.body_measurements enable row level security/i,"Body measurement records must enforce RLS");
assert.match(bodyMigration,/user_id = \(select auth\.uid\(\)\)/i,"Body measurements must be scoped to the authenticated account");
assert.match(bodyMigration,/unique \(user_id, measured_on\)/i,"Retries cannot create duplicate daily measurement records");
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
assert.equal((script.match(/\.eq\('user_id',uid\)/g)||[]).length,7,"All user-owned reads and hydration writes must be user-scoped");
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
assert.doesNotMatch(html,/id="myActivitySessionsList"/,"Do not render duplicate activity-history lists");
assert.match(script,/button\.className='activity-history-toggle'/,"Older sessions must expand on demand");
assert.match(script,/button\.setAttribute\('aria-expanded',String\(expandedActivityId===id\)\)/,"History expand controls must expose their state accessibly");
assert.match(script,/function activityGpsDistanceMeters\(/,"Activity details must distinguish GPS route distance from other distance sources");
assert.match(script,/function activityMetricCards\(/,"Activity details must be limited to available saved fields");
assert.doesNotMatch(script,/\['Active calories'|\['Calories'/,"Do not fabricate per-session calorie values");
assert.match(html,/data-bind="avgSteps"/,"Reports must show an actual average, not today’s step count");
assert.match(html,/data-bind="avgCalories"/,"Reports must show average active energy from logged days");
assert.match(html,/data-bind="avgHydration"/,"Reports must show average saved hydration");
assert.match(html,/Cumulative Synced Totals \(loaded history\)/,"History labels must not claim lifetime totals when reads are bounded");
assert.doesNotMatch(script,/window\.GATIVX_Telemetry|gativx_live_telemetry|ev\.data\.type/,"Remove the untrusted telemetry/localStorage bridge");
const writes=[...script.matchAll(/client\.from\('([^']+)'\)\.(insert|upsert|update|delete)\(/g)].map(match=>match[1]+'.'+match[2]).sort();
assert.deepEqual(writes,["body_measurements.insert","daily_logs.insert","daily_logs.update"],"Only member measurements and account-scoped hydration totals may be written");
const hydrationStart=script.indexOf("let hydrationSaving=false;");
const hydrationEnd=script.indexOf("function renderReports()",hydrationStart);
assert.ok(hydrationStart>=0&&hydrationEnd>hydrationStart,"Hydration write flow must exist");
const hydrationWrite=script.slice(hydrationStart,hydrationEnd);
assert.match(hydrationWrite,/\.eq\('user_id',uid\)[\s\S]*\.eq\('log_date',date\)/,"Hydration writes must be scoped to the current account and day");
assert.match(hydrationWrite,/\.eq\('water_ml',previous\)|\.is\('water_ml',null\)/,"Hydration updates must use compare-and-set against the value read");
assert.match(hydrationWrite,/attempt<4/,"Hydration conflicts must retry a bounded number of times");
async function verifyConcurrentHydration(initialWaterMl, amounts, expectedWaterMl) {
  let row=initialWaterMl==null?null:{user_id:"member-a",log_date:"2026-12-13",water_ml:initialWaterMl};
  let readCount=0,releaseReads;
  const firstReads=new Promise(resolve=>{releaseReads=resolve});
  const scopes=[];
  const client={from(table){assert.equal(table,"daily_logs");let action="select",body=null,filters=[];const query={
    select(){return query},eq(column,value){filters.push([column,value]);return query},is(column,value){filters.push([column,value]);return query},
    update(value){action="update";body=value;return query},insert(value){action="insert";body=value;return query},
    async maybeSingle(){
      const owner=filters.find(([key])=>key==="user_id")?.[1]??body?.user_id,day=filters.find(([key])=>key==="log_date")?.[1]??body?.log_date;
      scopes.push([owner,day]);if(owner!=="member-a"||day!=="2026-12-13")throw new Error(`unexpected scope action=${action} filters=${JSON.stringify(filters)}`);
      if(action==="select") {const snapshot=row&&{...row};readCount++;if(readCount<=2){if(readCount===2)releaseReads();await firstReads}return {data:snapshot,error:null}}
      if(action==="insert"){if(row)return {data:null,error:{code:"23505"}};row={...body};return {data:{...row},error:null}}
      if(action==="update") {const matches=filters.every(([key,value])=>key==="water_ml"?(value===null?row?.water_ml==null:row?.water_ml===value):row?.[key]===value);if(!matches)return {data:null,error:null};row={...row,...body};return {data:{log_date:row.log_date,water_ml:row.water_ml},error:null}}
      throw new Error("unexpected hydration operation: "+action)
    }
  };return query}};
  function makeContext(){const status={textContent:""},context={client,user:{id:"member-a"},daily:[],todayKey:()=>"2026-12-13",num:value=>Number.isFinite(Number(value))?Number(value):null,lastRefresh:null,updateData(){},$:()=>status,fmtTime:()=>"now",console};vm.runInNewContext(hydrationWrite,context);return {context,status}}
  const clients=amounts.map(()=>makeContext());
  const saved=await Promise.all(clients.map(({context},index)=>context.addWater(amounts[index])));
  assert.ok(saved.every(Boolean),"Concurrent hydration additions must each receive confirmed success");
  assert.equal(row?.water_ml,expectedWaterMl,"Concurrent hydration additions must preserve every distinct drink");
  assert.ok(scopes.length>=amounts.length*2,"Each hydration operation must read and write under an account/day scope");
}
await verifyConcurrentHydration(1000,[250,500],1750);
await verifyConcurrentHydration(null,[250,500],750);
assert.doesNotMatch(script,/auth\.signUp/,"Web Hub signs in existing registered accounts only");
assert.doesNotMatch(html,/8420|465 kcal|6\.1 km|118 \/ 76|spo2: 98/i,"Illustrative health payload values must not be present");

const stepStart=script.indexOf("function motionForDay(");
const stepEnd=script.indexOf("function latestDaily()",stepStart);
assert.ok(stepStart>=0&&stepEnd>stepStart,"Core Motion/day-step helpers must exist");
const stepContext={daily:[{log_date:"2026-12-08",steps:1200,steps_source:"manual"}],motion:[{log_date:"2026-12-09",steps:4321}],todayKey:()=>"2026-12-09",num:v=>Number.isFinite(Number(v))?Number(v):null,sourceLabel:v=>v};
vm.runInNewContext(script.slice(stepStart,stepEnd),stepContext);
assert.equal(stepContext.effectiveSteps(null),4321);
assert.equal(stepContext.effectiveSteps({log_date:"2026-12-09",steps:300,steps_source:"manual"}),4321);
assert.equal(stepContext.effectiveSteps({log_date:"2026-12-09",steps:5100,steps_source:"apple_health"}),5100);

const sessionStart=script.indexOf("function routeDistanceMeters(");
const sessionEnd=script.indexOf("function renderJourney()",sessionStart);
assert.ok(sessionStart>=0&&sessionEnd>sessionStart,"Session route and deduplication helpers must exist");
const sessionContext={num:v=>Number.isFinite(Number(v))?Number(v):null,fmt:v=>String(Math.round(v)),walks:[{id:"shared-route",distance_m:1500,route_points:[{latitude:0,longitude:0},{latitude:0,longitude:.001}]}],activities:[{session_id:"shared-route",steps:42,route_points:[{latitude:0,longitude:0},{latitude:0,longitude:.002}]},{session_id:"android-route",steps:12,route_points:[{latitude:0,longitude:0},{latitude:0,longitude:.001},{latitude:0,longitude:.002,breakBefore:true},{latitude:0,longitude:.003}]},{session_id:"step-only",steps:500,route_points:[]}]};
vm.runInNewContext(script.slice(sessionStart,sessionEnd),sessionContext);
const merged=sessionContext.allWorkouts();
assert.equal(merged.length,3,"Same session IDs must deduplicate");
assert.equal(merged.find(x=>x.id==="shared-route").distance_m,1500,"Stored GPS distance remains authoritative");
assert.equal(merged.find(x=>x.id==="step-only").distance_m,null,"Step-only sessions must not invent GPS distance");
assert.ok(Math.abs(sessionContext.workoutDistanceMeters(merged.find(x=>x.id==="android-route"))-222.39)<1,"Route breaks must not be bridged");
assert.equal(sessionContext.activityGpsDistanceMeters({distance_m:4200,route_points:[]}),null,"Do not label a route-less distance as GPS route distance");
assert.ok(Math.abs(sessionContext.activityGpsDistanceMeters(merged.find(x=>x.id==="android-route"))-222.39)<1,"GPS display uses only measured route points");
assert.equal(sessionContext.activityElapsedSeconds({started_at:"2026-12-09T10:00:00Z"}),null,"Do not invent duration when no reliable end is saved");
assert.equal(sessionContext.activityElapsedSeconds({duration_seconds:86401}),null,"Reject implausible saved session durations");
assert.equal(JSON.stringify(Array.from(sessionContext.activityMetricCards({steps:250,active_energy_kcal:99}))),JSON.stringify([["Steps","250 · saved session"]]),"Show only fields supported by the saved session contract");
new vm.Script(script,{filename:"gativx-webhub-inline.js"});
console.log("PASS: 16-page experience, compact expandable activity history, source-attributed GPS metrics, registered-only sign-in, user-scoped GATIVX reads, step-only/GPS session merge, no fake health data, member-scoped body-measurement write.");
