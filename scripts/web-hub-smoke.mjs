import { chromium } from "playwright";
import { pathToFileURL } from "node:url";
import path from "node:path";

const browser = await chromium.launch({headless:true});
const page = await browser.newPage({viewport:{width:1440,height:1000}});
const errors=[];
page.on("pageerror",e=>errors.push(e.message));
await page.goto(pathToFileURL(path.resolve("index.html")).href,{waitUntil:"domcontentloaded"});
await page.waitForURL(/web-hub\.html/, { timeout: 5000 });
const assert=(ok,message)=>{if(!ok)throw new Error(message)};
assert(page.url().endsWith("web-hub.html"),"The public root entry must route to the GATIVX Web Hub");
assert(await page.locator("#login-screen").isVisible(),"Account sign-in gate is missing");
assert(await page.locator("#app-shell").isHidden(),"Private account content must remain hidden before sign-in");
// The smoke test has no live member credentials. Reveal the signed-in shell only for
// navigation/theme layout checks; the application still starts behind the real sign-in gate.
await page.evaluate(()=>{
  document.getElementById("login-screen").hidden=true;
  document.getElementById("app-shell").hidden=false;
});
const pages=["dashboard","activity","journey","goals","workouts","health","nutrition","sleep","hydration","media","guru","reports","community","challenges","settings"];
assert(await page.locator("[data-page]").count()===15,"Expected 15 separate navigation destinations");
for(const id of pages){
  await page.locator('[data-page="'+id+'"]').click();
  assert(await page.locator('[data-page="'+id+'"]').getAttribute("class").then(x=>x.includes("active")),"Navigation did not activate "+id);
  assert(await page.locator("#page-"+id).isVisible(),"Page content did not open: "+id);
}
assert((await page.locator("#top-page-title").textContent()).includes("Settings"),"Header must follow the active page");
await page.locator("#theme-night").click();
assert(await page.locator("html").getAttribute("data-theme")==="night","Night theme did not activate");
await page.locator("#theme-day").click();
assert(await page.locator("html").getAttribute("data-theme")==="day","Day theme did not activate");
await page.setViewportSize({width:390,height:844});
assert(await page.locator(".sidebar").isVisible(),"Responsive navigation is missing");
assert(errors.length===0,"Browser errors: "+errors.join("; "));
await browser.close();
console.log("GATIVX Web Hub smoke passed from the public root: 15 destinations, private sign-in gate, Day/Night mode and responsive navigation.");
