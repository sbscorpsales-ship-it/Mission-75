import assert from "node:assert/strict";
import { chromium } from "playwright";
import { createServer } from "node:http";
import { readFileSync } from "node:fs";
import path from "node:path";

const server=createServer((req,res)=>{
  if(req.url==="/web-hub.html"||req.url==="/"){
    res.writeHead(200,{"content-type":"text/html; charset=utf-8"});
    res.end(readFileSync(path.resolve("web-hub.html")));
  }else{res.writeHead(404);res.end("Not found")}
});
await new Promise(resolve=>server.listen(0,"127.0.0.1",resolve));
const origin="http://127.0.0.1:"+server.address().port;
const browser=await chromium.launch({headless:true});
const page=await browser.newPage();
const pageErrors=[];
page.on("pageerror",e=>pageErrors.push(e.message));
await page.route("https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.120.0",route=>route.fulfill({contentType:"application/javascript",body:"window.supabase=window.__fakeSupabase;"}));
await page.addInitScript(()=>{
  window.__queriesStarted={};window.__queriesFinished={};window.__omitProfileVersion=false;
  let releaseA;const waitA=new Promise(resolve=>{releaseA=resolve});window.__releaseA=releaseA;
  let releaseC;const waitC=new Promise(resolve=>{releaseC=resolve});window.__releaseC=releaseC;
  const rowsFor=(table,id)=>{
    if(table==="profiles")return [{id,display_name:"Member "+id,goal_type:"Goal "+id,date_of_birth:id==="user-a"?"1990-01-15":null,height_cm:id==="user-a"?175:null,current_weight_kg:72,...(window.__omitProfileVersion?{}:{profile_version:id==="user-a"?2:3})}];
    if(table==="daily_logs")return [{log_date:id==="user-b"?"2027-01-02":new Date().toISOString().slice(0,10),weight_kg:id==="user-b"?85.0:null,steps:id==="user-a"?1111:2222,steps_source:id==="user-a"?"apple_health":"manual",active_energy_kcal:id==="user-a"?100:350,active_energy_source:id==="user-a"?"apple_health":"health_connect",water_ml:id==="user-a"?500:1500,sleep_hours:id==="user-a"?5:7,food_notes:id==="user-a"?"Breakfast oats":"Breakfast eggs"}];
    if(table==="motion_daily_steps")return [{log_date:new Date().toISOString().slice(0,10),steps:2222,distance_m:1250,source:"core_motion",measured_at:new Date().toISOString()}];
    if(table==="water_intake_operations")return [{log_date:new Date().toISOString().slice(0,10),amount_ml:id==="user-a"?500:1500,created_at:new Date().toISOString()}];
    if(table==="activity_sessions")return id==="user-b"?[{session_id:"cycle-b",activity:"Cycling",started_at:new Date().toISOString(),finished_at:new Date().toISOString(),duration_seconds:1800,steps:null,source:"manual",route_points:[]}]:[];
    if(table==="body_measurements")return [{measured_on:id==="user-b"?"2026-12-26":new Date().toISOString().slice(0,10),weight_kg:id==="user-a"?71:84.8,waist_cm:id==="user-a"?90:88,neck_cm:38,hip_cm:100,source:"manual"}];
 
    if(table==="health_source_status")return [{source_platform:"apple_healthkit",status:"ready",detail:"HealthKit permission granted",checked_at:new Date().toISOString()},{source_platform:"android_health_connect",status:"no_data",detail:"No records in selected range",checked_at:new Date().toISOString()}];
    if(table==="daily_metric_sources")return id==="user-b"?[{log_date:new Date().toISOString().slice(0,10),metric_key:"steps",metric_value:1111,unit:"count",source_platform:"health_connect",source_device:"Health Connect",source_updated_at:new Date().toISOString(),synced_at:new Date().toISOString(),calculation_method:"platform_daily_aggregate"}]:[];
    if(table==="health_measurements"){
      const start=new Date();start.setHours(8,0,0,0);
      const firstEnd=new Date(start.getTime()+(id==="user-a"?10:20)*60000);
      const secondStart=new Date(start.getTime()+10*60000);
      const secondEnd=new Date(start.getTime()+30*60000);
      return [
        {metric_key:"exercise_minutes",numeric_value:id==="user-a"?10:20,unit:"min",measured_at:start.toISOString(),ended_at:firstEnd.toISOString(),source:"apple_health",source_record_id:"exercise-a"},
        {metric_key:"exercise_minutes",numeric_value:20,unit:"min",measured_at:secondStart.toISOString(),ended_at:secondEnd.toISOString(),source:"health_connect",source_record_id:"exercise-b"}
      ];
    }
    return [];
  };
  const client={
    auth:{
      getSession:async()=>({data:{session:null},error:null}),
      onAuthStateChange(callback){window.__emitAuth=callback;return {data:{subscription:{unsubscribe(){}}}}},
      async resetPasswordForEmail(email,options){window.__lastResetRequest={email,options};return {data:{},error:null}},
      async updateUser(attributes){window.__lastPasswordUpdate=attributes;return {data:{user:{id:"user-a",email:"member@example.com",user_metadata:{}}},error:null}},
      async signInWithPassword({email,password}){window.__lastPasswordSignIn={email,password};const user={id:"user-a",email,user_metadata:{}};return {data:{user,session:{user}},error:null}},
      async signOut(options){window.__lastSignOutOptions=options;window.__emitAuth?.("SIGNED_OUT",null);return {error:null}}
    },
    from(table){
      const query={userId:null,select(){return this},eq(column,value){if(column==="user_id"||(table==="profiles"&&column==="id"))this.userId=value;return this},order(){return this},limit(){return this},
        async run(){const id=this.userId;window.__queriesStarted[id]=true;if(id==="user-a")await waitA;if(id==="user-c")await waitC;const data=rowsFor(table,id);window.__queriesFinished[id]=(window.__queriesFinished[id]||0)+1;return {data,error:null}},
        maybeSingle(){return this.run().then(r=>({...r,data:r.data[0]||null}))},
        then(resolve,reject){return this.run().then(resolve,reject)}
      };return query;
    },
    async rpc(name,args){
      window.__lastProfileRpc={name,args};
      if(window.__profileConflict)return {data:null,error:{code:"40001",message:"Profile version conflict: refresh before saving"}};
      return {data:[{...args.p_profile,profile_version:args.p_expected_profile_version+1}],error:null};
    }
  };
  window.__fakeSupabase={createClient:()=>client};
});
try{
  await page.goto(origin+"/web-hub.html",{waitUntil:"domcontentloaded"});
  await page.locator("#authModal.open").waitFor({state:"visible"});
  assert(await page.locator("#appShell").isHidden(),"Private app shell must be hidden before sign-in");
  await page.evaluate(()=>window.__emitAuth("SIGNED_IN",{user:{id:"user-a",email:"member-a@example.com",user_metadata:{}}}));
  await page.waitForFunction(()=>window.__queriesStarted["user-a"]===true);
  await page.evaluate(()=>window.__emitAuth("SIGNED_IN",{user:{id:"user-b",phone:"+919999000002",user_metadata:{}}}));
  await page.waitForFunction(()=>window.__queriesFinished["user-b"]>=10);
  assert.equal(await page.locator('[data-bind="steps"]').first().textContent(),"2,222","Second account data must replace the first account view");
  assert.equal(await page.locator('[data-bind="weight"]').first().textContent(),"85.0 kg","The newest dated saved weight must win across body measurements and daily logs.");
  assert.equal(await page.locator('[data-bind="waist"]').first().textContent(),"88.0 cm","Body-measurement records must feed the waist reading.");
  assert.equal(await page.locator('[data-bind="neck"]').first().textContent(),"38.0 cm","Saved neck measurements must populate Vitals.");
  assert.equal(await page.locator('[data-bind="hip"]').first().textContent(),"100.0 cm","Saved hip measurements must populate Vitals.");
  assert.equal(await page.locator('[data-bind="distance"]').first().textContent(),"1.25 km","Core Motion distance must populate activity readings.");
  assert.match(await page.locator("#statusIos").textContent(),/Core Motion|HealthKit records found/,"Dashboard must recognize real iPhone movement sync.");
  assert.match(await page.locator("#statusSourceLedger").textContent(),/1 raw row/,"Dashboard must report actual source-ledger rows queried.");
  assert.match(await page.locator("#dailyMetricSourcesList").innerText(),/health_connect[\s\S]*Health Connect[\s\S]*RAW \/ NOT ADDED/,"Raw source ledger must preserve its real platform/device and remain non-additive.");
  assert.doesNotMatch(await page.locator("#dailyMetricSourcesList").innerText(),/cloud-|iphone-core-motion/,"Raw source ledger must not invent device identifiers.");
  assert.equal(await page.locator('[data-bind="exerciseMinutes"]').first().textContent(),"30 min","Overlapping exercise intervals from Apple Health and Health Connect must count once as exercise duration, not Heart Points.");
  assert.equal(await page.locator('[data-bind="activeCalories"]').first().textContent(),"350","Active calorie ring must use the signed-in account's measured energy.");
  assert.equal(await page.locator('[data-bind="bmi"]').first().textContent(),"Not recorded","BMI must remain unavailable without verified profile height.");
  assert.equal(await page.locator('[data-bind="hydration"]').first().textContent(),"1.50 L","Hydration reading must use the signed-in account's saved water total.");
  assert.equal(await page.locator('[data-bind="sleepRingHours"]').first().textContent(),"7.0","Sleep duration ring must use the signed-in account's measured duration.");
  assert.match(await page.locator("#view-journey").innerText(),/Goal user-b/,"My Journey must render the active account's profile data.");
  assert.match(await page.locator("#view-nutrition").innerText(),/Breakfast eggs/,"Nutrition must render the member's saved meal note.");
  assert.match(await page.locator("#view-sleep").innerText(),/7\.0 h/,"Sleep page must display the active account's measured duration.");
  assert.match(await page.locator("#view-hydration").innerText(),/1,500 ml/,"Hydration timeline must render the active account's saved water operations.");
  assert.match(await page.locator("#reportsInsightsList").innerText(),/verified movement history/,"Reports must calculate insights from real account movement records.");
  assert.match(await page.locator("#reportsInsightsList").innerText(),/Average measured active energy/,"Reports must calculate active-energy averages from measured account data.");
  assert.match(await page.locator("#reportsRecommendationsList").innerText(),/Continue syncing measured activity/,"Reports recommendations must reflect the metrics actually available.");
  assert.match(await page.locator("#myActivitySessionsList").innerText(),/No saved activity sessions|GPS route|Step-only/,"My Activity must render its own authenticated session list.");
  assert.match(await page.locator("#myActivitySessionsList").innerText(),/Cycling/,"Saved sessions must retain their actual sport type instead of being shown as generic walks.");
  const ringProgress=await page.evaluate(()=>({steps:document.querySelector('#ringSteps').style.strokeDashoffset,calories:document.querySelector('#ringActiveCalories').style.strokeDashoffset,sleep:document.querySelector('#ringSleep').style.strokeDashoffset}));
  assert.equal(await page.locator('#ringHeartPoints').count(),0,"Unsupported Heart Points ring must not be rendered.");
  assert.notEqual(ringProgress.calories,'314',"Active Calories ring must render measured progress.");
  assert.notEqual(ringProgress.steps,'314',"Steps ring must render measured progress.");
  assert.equal(await page.locator("#view-hydration .ring-svg-box svg").count(),0,"Hydration must not show progress against a universal fluid target.");
  assert.notEqual(ringProgress.sleep,'314',"Sleep duration ring must render measured progress.");
  assert(await page.locator("#profileIntegrityBanner").isHidden(),"A profile with a positive cloud version must be verified.");
  assert.match(await page.locator("#profileIntegrityBanner").textContent(),/version 3/,"The active profile version must be visible.");
  await page.locator('#sidebarNav .nav-item[data-view="settings"]').click();
  await page.locator("#webProfileDisplayName").waitFor({state:"visible"});
  assert.equal(await page.locator("#webProfileDisplayName").inputValue(),"Member user-b","The Web Hub profile editor must load the active member's cloud profile.");
  assert.equal(await page.locator("#webProfileSaveButton").isEnabled(),true,"A verified versioned profile must enable shared profile saving.");
  await page.locator("#webProfileDisplayName").fill("Updated Member B");
  await page.locator("#webProfileSaveButton").click();
  await page.waitForFunction(()=>window.__lastProfileRpc?.name==="gativx_save_member_profile"&&document.getElementById("webProfileSaveStatus").textContent.includes("version 4"));
  const savedProfileCall=await page.evaluate(()=>window.__lastProfileRpc);
  assert.equal(savedProfileCall.args.p_expected_profile_version,3,"Web Hub must pass the version it actually loaded.");
  assert.equal(savedProfileCall.args.p_profile.id,"user-b","Web Hub must scope profile saves to the authenticated account.");
  assert.equal(savedProfileCall.args.p_profile.display_name,"Updated Member B","Web Hub must send the edited profile values to the shared RPC.");
  await page.evaluate(()=>{window.__omitProfileVersion=true;window.__emitAuth("SIGNED_IN",{user:{id:"user-c",user_metadata:{}}})});
  await page.waitForFunction(()=>window.__queriesStarted["user-c"]===true);
  assert.equal(await page.locator("#webProfileDisplayName").inputValue(),"","A previous account's profile values must clear immediately when the account changes.");
  assert.equal(await page.locator("#webProfileSaveButton").isEnabled(),false,"Profile saving must stay disabled while the new account profile is loading.");
  await page.evaluate(()=>window.__releaseC());
  await page.waitForFunction(()=>window.__queriesFinished["user-c"]>=10&&document.getElementById("profileIntegrityBanner").hidden===false);
  assert.match(await page.locator("#profileIntegrityBanner").textContent(),/without a verified version/i,"A legacy profile without profile_version must remain visible with editing paused.");
  await page.evaluate(()=>{window.__omitProfileVersion=false;window.__emitAuth("SIGNED_IN",{user:{id:"user-d",user_metadata:{}}})});
  await page.waitForFunction(()=>window.__queriesFinished["user-d"]>=10&&document.getElementById("profileIntegrityBanner").hidden===true);
  await page.evaluate(()=>window.__releaseA());
  await page.waitForFunction(()=>window.__queriesFinished["user-a"]>=10);
  assert.equal(await page.locator('[data-bind="steps"]').first().textContent(),"2,222","Late previous-account data must not overwrite the active account");
  await page.locator("#authButton").click();
  await page.waitForFunction(()=>document.getElementById("appShell").hidden===true);
  assert.deepEqual(await page.evaluate(()=>window.__lastSignOutOptions),{scope:"local"},"Signing out must revoke only the current browser session");
  assert(await page.locator("#authModal.open").isVisible(),"Sign-out must return to the sign-in gate");
  assert.equal(await page.locator('[data-bind="steps"]').first().textContent(),"—","Sign-out must clear previous account metrics");
  await page.reload({waitUntil:"domcontentloaded"});
  await page.locator("#authModal.open").waitFor({state:"visible"});
  assert(await page.locator("#appShell").isHidden(),"A reload after sign-out must remain behind the sign-in gate.");
  assert.equal(await page.locator('[data-bind="steps"]').first().textContent(),"—","No previous account steps may reappear after reload.");
  assert.equal(await page.locator('[data-bind="weight"]').first().textContent(),"— kg","No previous account weight may reappear after reload.");
  assert.equal(await page.locator('[data-bind="activeCalories"]').first().textContent(),"— kcal","No previous account active energy may reappear after reload.");
  assert.deepEqual(pageErrors,[],"Account switching must not create browser errors");
  console.log("PASS: account switching, stale-response protection and sign-out privacy.");
}finally{
  await browser.close();
  await new Promise(resolve=>server.close(resolve));
}
