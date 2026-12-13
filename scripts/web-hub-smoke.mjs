import { chromium } from "playwright";
import { pathToFileURL } from "node:url";
import path from "node:path";
const browser=await chromium.launch({headless:true});
const page=await browser.newPage({viewport:{width:1440,height:1000}});
const errors=[];
page.on("pageerror",e=>errors.push(e.message));
try{
 await page.goto(pathToFileURL(path.resolve("web-hub.html")).href,{waitUntil:"domcontentloaded"});
 const assert=(ok,message)=>{if(!ok)throw new Error(message)};
 assert(await page.locator("#appShell").isHidden(),"Private app shell must remain hidden before sign-in");
 assert(await page.locator("#authModal.open").isVisible(),"Registered-member sign-in modal must appear");
 await page.evaluate(()=>{document.getElementById("appShell").hidden=false;document.getElementById("authModal").classList.remove("open")});
 const pages=["dashboard","my-activity","journey","goals","activity","vitals","nutrition","sleep","hydration","media","guru","reports","community","challenges","settings","about"];
 assert(await page.locator("#sidebarNav .nav-item").count()===16,"Expected 16 separate navigation destinations");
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
 assert(await page.locator(".sidebar").isHidden(),"The mobile side rail must give way to compact navigation");
 assert(await page.locator("#mobileBottomNav").isVisible(),"Five-destination mobile navigation must remain visible");
 assert(await page.locator("#mobileBottomNav [data-mobile-view]").count()===5,"Bottom navigation must contain exactly five destinations");
 await page.locator('#mobileBottomNav [data-mobile-view="my-activity"]').click();
 assert(await page.locator("#view-my-activity").isVisible(),"Bottom Activity destination must open My Activity");
 await page.locator("#mobileDestinationsButton").click();
 assert(await page.locator("#mobileDestinations.open").isVisible(),"Additional destinations menu must open");
 assert(await page.locator("#mobileDestinations [data-mobile-view]").count()===11,"The menu must retain the other eleven destinations");
 await page.locator('#mobileDestinations [data-mobile-view="sleep"]').click();
 assert(await page.locator("#view-sleep").isVisible(),"Menu navigation must open destinations outside the bottom bar");
 assert(await page.locator("#mobileDestinations").isHidden(),"Menu must close after navigation");
 assert(errors.length===0,"Browser errors: "+errors.join("; "));
 console.log("PASS: approved page navigation, private sign-in gate, global search and responsive layout.");
}finally{await browser.close()}
