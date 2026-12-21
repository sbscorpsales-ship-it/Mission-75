import { chromium } from "playwright";
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import path from "node:path";

const root = path.resolve(".");
const server = createServer(async (req, res) => {
  try {
    const pathname = new URL(req.url || "/", "http://127.0.0.1").pathname;
    if (pathname !== "/web-hub.html") {
      res.writeHead(404).end("Not found");
      return;
    }
    const body = await readFile(path.join(root, "web-hub.html"));
    res.writeHead(200, {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "no-store"
    });
    res.end(body);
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
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  // The smoke test is deliberately signed-out and offline: it must not fabricate
  // health samples or authenticate against a real member account.
  await page.route("https://**/*", route => route.abort());
  await page.goto(`http://127.0.0.1:${server.address().port}/web-hub.html`, {
    waitUntil: "domcontentloaded"
  });
  await page.locator("#authModal").waitFor({ state: "visible", timeout: 10000 });

  const result = await page.evaluate(() => {
    const css = getComputedStyle(document.documentElement);
    return {
      title: document.title,
      acronymInPrivateWorkspace: document.querySelector("#appShell")?.textContent.includes(
        "GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE"
      ) === true,
      attribution: document.body.innerText.includes("A Product of Param IT Solutions, Belgaum"),
      brand: {
        orange: css.getPropertyValue("--orange").trim(),
        navy: css.getPropertyValue("--navy").trim(),
        gold: css.getPropertyValue("--gold").trim(),
        card: css.getPropertyValue("--card").trim()
      },
      loginVisible: document.querySelector("#authModal")?.classList.contains("open") === true,
      workspaceHidden: getComputedStyle(document.querySelector("#appShell")).display === "none",
      navigationCount: document.querySelectorAll("#sidebarNav .nav-item").length,
      pages: document.querySelectorAll(".view-section").length,
      containsShortcutFallback: /shortcuts:\/\/run-shortcut|apple_health_shortcuts|gativx_steps=/.test(document.documentElement.innerHTML)
    };
  });

  const assert = (condition, message) => {
    if (!condition) throw new Error(message);
  };
  assert(result.title.includes("GATIVX™"), "Web Hub title must carry the GATIVX™ identity.");
  assert(result.acronymInPrivateWorkspace, "The six approved GATIVX pillars are missing from the private workspace.");
  assert(result.attribution, "Param IT Solutions, Belgaum attribution is missing.");
  assert(result.brand.orange === "#F36B16", "Approved orange token is incorrect.");
  assert(result.brand.navy === "#0A1A3A", "Approved midnight navy token is incorrect.");
  assert(result.brand.gold === "#C5A16B", "Approved champagne gold token is incorrect.");
  assert(result.loginVisible && result.workspaceHidden, "Signed-out Web Hub must keep account data behind authentication.");
  assert(result.navigationCount >= 14 && result.pages >= 14, "The existing Web Hub module navigation is incomplete.");
  assert(!result.containsShortcutFallback, "Web Hub must not contain Apple Shortcuts sensor import fallbacks.");
  assert(errors.length === 0, "Browser runtime errors: " + errors.join("; "));
  console.log("PASS: GATIVX™ Web Hub identity, brand palette and Param IT attribution.");
  console.log("PASS: signed-out account gate hides member workspace.");
  console.log("PASS: module navigation is present.");
  console.log("PASS: no Apple Shortcuts sensor fallback exists in the Web Hub.");
} finally {
  await browser.close();
  server.close();
}
