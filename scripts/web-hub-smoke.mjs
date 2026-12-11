import { chromium } from "playwright";
import { pathToFileURL } from "node:url";
import path from "node:path";
const browser=await chromium.launch({headless:true});
const page=await browser.newPage({viewport:{width:1440,height:1000}});
const errors=[];
page.on("pageerror",e=>errors.push(e.message));
try{
 await page.goto(pathToFileURL(path.resolve("index.html")).href,{waitUntil:"domcontentloaded"});
 await page.waitForURL(/web-hub\\.html/,{timeout:5000});
 const assert=(ok,message)=>{if(!ok)throw new Error(message)};
 assert(await page.locator("#appShell").isHidden(),"Private app shell must remain hidden before sign-in");
 assert(await page.locator("#authModal.open").isVisible(),"Registered-member sign-in modal must appear");
 await page.evaluate(()=>{document.getElementById("appShell").hidden=false;document.getElementById("authModal").classList.remove("open")});
 const pages=["dashboard","journey","goals","activity","vitals","nutrition","sleep","hydration","media","guru","reports","community","challenges","settings","about"];
 assert(await page.locator("#sidebarNav .nav-item").count()===15,"Expected 15 separate navigation destinations");
 for(const id of pages){
  await page.locator('#sidebarNav .nav-item[data-view="'+id+'"]').click();
  assert(await page.locator('#view-'+id).isVisible(),"Page content did not open: "+id);
  assert((await page.locator('#sidebarNav .nav-item[data-view="'+id+'"]').getAttribute("class")).includes("active"),"Navigation did not activate "+id);
 }
 assert((await page.locator("#topPageTitle").textContent()).includes("About"),"Header must follow the active page");
 await page.locator("#globalSearch").fill("sleep");
 await page.locator("#globalSearch").press("Enter");
 assert(await page.locator("#view-sleep").isVisible(),"Global search should open Sleep");
 await page.setViewportSize({width:390,height:844});
 assert(await page.locator(".sidebar").isVisible(),"Responsive navigation must remain visible");
 assert(errors.length===0,"Browser errors: "+errors.join("; "));
 console.log("PASS: approved page navigation, private sign-in gate, global search and responsive layout.");
}finally{await browser.close()}
