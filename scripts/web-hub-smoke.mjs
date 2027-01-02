import { chromium } from "playwright";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import path from "node:path";

const root = path.resolve(".");
const server = createServer(async (_req, res) => {
  try {
    const html = await readFile(path.join(root, "web-hub.html"));
    res.writeHead(200, { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store" });
    res.end(html);
  } catch (error) {
    res.writeHead(500).end(String(error));
  }
});
await new Promise((resolve, reject) => {
  server.once("error", reject);
  server.listen(0, "127.0.0.1", resolve);
});
server.unref();

const browser = await chromium.launch({ headless: true });
try {
  const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  await page.route("https://**/*", route => route.abort());
  await page.goto(`http://127.0.0.1:${server.address().port}/`, { waitUntil: "domcontentloaded" });
  await page.locator("#authModal").waitFor({ state: "visible", timeout: 10000 });

  const state = await page.evaluate(() => ({
    locked: getComputedStyle(document.querySelector("#appShell")).display === "none",
    authOpen: document.querySelector("#authModal")?.classList.contains("open") === true,
    navItems: [...document.querySelectorAll("#sidebarNav .nav-item")].map(item => item.dataset.view),
    pageSections: [...document.querySelectorAll(".view-section")].map(item => item.id),
    hasGativxMark: document.body.innerText.includes("GATIVX™"),
    hasAttribution: document.body.innerText.includes("A Product of Param IT Solutions™, Belgaum")
  }));
  const expected = ["dashboard","my-activity","journey","goals","activity","vitals","nutrition","sleep","hydration","media","guru","reports","community","challenges","settings","about"];
  const assert = (ok, message) => { if (!ok) throw new Error(message); };
  assert(state.locked && state.authOpen, "The Web Hub must remain locked behind registered-member authentication.");
  assert(expected.every(view => state.navItems.includes(view)), "One or more required Web Hub destinations are missing.");
  assert(expected.every(view => state.pageSections.includes("view-" + view)), "One or more required Web Hub page sections are missing.");
  assert(state.hasGativxMark && state.hasAttribution, "GATIVX™ identity or Param IT attribution is missing.");
  assert(errors.length === 0, "Browser errors: " + errors.join("; "));
  console.log("PASS: private Web Hub remains locked before registered-member authentication.");
  console.log("PASS: all 16 approved destinations and page sections are present.");
  console.log("PASS: GATIVX™ identity and Param IT attribution are visible.");

  // Exercise every route after the smoke harness explicitly opens the private shell.
  await page.evaluate(() => {
    document.querySelector("#appShell").hidden = false;
    document.querySelector("#authModal").classList.remove("open");
  });
  for (const view of expected) {
    const navItem = page.locator('#sidebarNav .nav-item[data-view="' + view + '"]');
    await navItem.click();
    await page.locator("#view-" + view + ".view-section.active").waitFor({ state: "visible" });
    const active = await page.locator("#sidebarNav .nav-item.active").getAttribute("data-view");
    assert(active === view, "Navigation did not activate the expected destination: " + view);
  }
  const cleaned = await page.evaluate(() => ({
    vitalsHasScore: document.querySelector("#view-vitals")?.textContent.includes("Health Score") === true,
    vitalsHasPlaceholderTrend: document.querySelector("#view-vitals")?.textContent.includes("Heart Rate Trend") === true,
    nutritionHasDeadActions: [...(document.querySelectorAll("#view-nutrition button")||[])].some(button => /Add Food|My Diet Plan|Sync Meal/.test(button.textContent)),
    sleepHasDeadActions: [...document.querySelectorAll("#view-sleep button")].some(button => /Set Sleep Goal|Bedtime Reminder|Sync Sleep Data/.test(button.textContent)),
    hydrationHasDeadActions: [...document.querySelectorAll("#view-hydration button")].some(button => /Set Daily Goal|Water Reminder|Sync Water Intake/.test(button.textContent)),
    explanationGuides: document.querySelectorAll(".health-value-guide").length
  }));
  assert(!cleaned.vitalsHasScore && !cleaned.vitalsHasPlaceholderTrend, "Unsupported score and placeholder heart-rate trend must not be visible.");
  assert(!cleaned.nutritionHasDeadActions && !cleaned.sleepHasDeadActions && !cleaned.hydrationHasDeadActions, "Non-working nutrition, sleep and hydration actions must not be visible.");
  assert(cleaned.explanationGuides >= 11, "Health-related modules must show their metric meaning, practical use and limitations.");
  assert(errors.length === 0, "Browser errors during page navigation: " + errors.join("; "));
  console.log("PASS: all 16 destinations open and activate their matching page sections.");
} finally {
  await browser.close();
  server.close();
}
