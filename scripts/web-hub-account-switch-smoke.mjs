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
  window.__queriesStarted={};window.__queriesFinished={};
  let releaseA;const waitA=new Promise(resolve=>{releaseA=resolve});window.__releaseA=releaseA;
  const rowsFor=(table,id)=>{
    if(table==="profiles")return [{id,display_name:"Member "+id,goal_type:"Goal "+id}];
    if(table==="daily_logs")return [{log_date:new Date().toISOString().slice(0,10),steps:id==="user-a"?1111:2222,steps_source:"apple_health"}];
    return [];
  };
  const client={
    auth:{
      getSession:async()=>({data:{session:null},error:null}),
      onAuthStateChange(callback){window.__emitAuth=callback;return {data:{subscription:{unsubscribe(){}}}}},
      async signInWithPassword({email}){const user=email.startsWith("a-")?{id:"user-a",email,user_metadata:{}}:{id:"user-b",email,user_metadata:{}};window.__emitAuth?.("SIGNED_IN",{user});return {data:{user},error:null}},
      async signOut(){window.__emitAuth?.("SIGNED_OUT",null);return {error:null}}
    },
    from(table){
      const query={userId:null,select(){return this},eq(column,value){if(column==="user_id"||(table==="profiles"&&column==="id"))this.userId=value;return this},order(){return this},limit(){return this},
        async run(){const id=this.userId;window.__queriesStarted[id]=true;if(id==="user-a")await waitA;const data=rowsFor(table,id);window.__queriesFinished[id]=(window.__queriesFinished[id]||0)+1;return {data,error:null}},
        maybeSingle(){return this.run().then(r=>({...r,data:r.data[0]||null}))},
        then(resolve,reject){return this.run().then(resolve,reject)}
      };return query;
    }
  };
  window.__fakeSupabase={createClient:()=>client};
});
try{
  await page.goto(origin+"/web-hub.html",{waitUntil:"domcontentloaded"});
  assert(await page.locator("#appShell").isHidden(),"Private app shell must be hidden before sign-in");
  await page.locator("#authEmail").fill("a-member@example.test");
  await page.locator("#authPassword").fill("not-a-real-password");
  await page.locator("#authModal button[type=submit]").click();
  await page.waitForFunction(()=>window.__queriesStarted["user-a"]===true);
  await page.evaluate(()=>window.__emitAuth("SIGNED_IN",{user:{id:"user-b",email:"b-member@example.test",user_metadata:{}}}));
  await page.waitForFunction(()=>window.__queriesFinished["user-b"]>=5);
  assert.equal(await page.locator('[data-bind="steps"]').first().textContent(),"2,222","Second account data must replace the first account view");
  await page.evaluate(()=>window.__releaseA());
  await page.waitForFunction(()=>window.__queriesFinished["user-a"]>=5);
  assert.equal(await page.locator('[data-bind="steps"]').first().textContent(),"2,222","Late previous-account data must not overwrite the active account");
  await page.locator("#authButton").click();
  await page.waitForFunction(()=>document.getElementById("appShell").hidden===true);
  assert(await page.locator("#authModal.open").isVisible(),"Sign-out must return to the sign-in gate");
  assert.equal(await page.locator('[data-bind="steps"]').first().textContent(),"—","Sign-out must clear previous account metrics");
  assert.deepEqual(pageErrors,[],"Account switching must not create browser errors");
  console.log("PASS: account switching, stale-response protection and sign-out privacy.");
}finally{
  await browser.close();
  await new Promise(resolve=>server.close(resolve));
}
