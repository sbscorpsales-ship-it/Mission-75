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
    const workspaceInitiallyHidden =
      getComputedStyle(document.querySelector("#appShell")).display === "none";
    return {
      title: document.title,
      acronymInPrivateWorkspace: (() => {
        const about = document.querySelector("#appShell #view-about");
        const rows = [...(about?.querySelectorAll(".acronym-row") || [])];
        // Ignore the leading letter badge: row.textContent begins "GGoal",
        // "AAction", etc. Read the semantic pillar label inside the row instead.
        const pillars = rows.map(row =>
          row.querySelector("strong")?.textContent.trim().toUpperCase() || ""
        );
        const expected = ["GOAL", "ACTION", "TRAIN", "IMPROVE", "VITALITY", "EXCELLENCE"];
        return rows.length === expected.length &&
          pillars.every((pillar, index) => pillar === expected[index]);
      })(),
      privateWorkspaceMobileLayout: (() => {
        const shell = document.querySelector("#appShell");
        const about = shell?.querySelector("#view-about");
        if (!shell || !about) return false;
        // Reveal only the static private-workspace markup in this offline test.
        // No account is authenticated and no member data is loaded.
        shell.hidden = false;
        shell.style.display = "flex";
        about.classList.add("active");
        const card = [...about.querySelectorAll(".card")].find(node =>
          node.textContent.includes("Meaning of GATIVX")
        );
        if (!card) return false;
        const rect = card.getBoundingClientRect();
        return rect.width > 0 &&
          rect.right <= window.innerWidth + 1 &&
          [...card.querySelectorAll(".acronym-row")].every(row =>
            row.getBoundingClientRect().width > 0 &&
            row.scrollWidth <= row.clientWidth + 1
          );
      })(),
      attribution: document.body.innerText.includes("A Product of Param IT Solutionsâ„¢, Belgaum"),
      brand: {
        orange: css.getPropertyValue("--orange").trim(),
        navy: css.getPropertyValue("--navy").trim(),
        gold: css.getPropertyValue("--gold").trim(),
        card: css.getPropertyValue("--card").trim()
      },
      loginVisible: document.querySelector("#authModal")?.classList.contains("open") === true,
      workspaceHidden: workspaceInitiallyHidden,
      navigationCount: document.querySelectorAll("#sidebarNav .nav-item").length,
      pages: document.querySelectorAll(".view-section").length,
      containsShortcutFallback: /shortcuts:\/\/run-shortcut|apple_health_shortcuts|gativx_steps=/.test(document.documentElement.innerHTML)
    };
  });

  const assert = (condition, message) => {
    if (!condition) throw new Error(message);
  };
  assert(result.title.includes("GATIVXâ„¢"), "Web Hub title must carry the GATIVXâ„¢ identity.");
  assert(result.acronymInPrivateWorkspace, "The six approved GATIVX pillars are missing from the private workspace About section.");
  assert(result.privateWorkspaceMobileLayout, "The private workspace About/pillars card is clipped or overflows at the 390px mobile viewport.");
  assert(result.attribution, "A Product of Param IT Solutionsâ„¢, Belgaum attribution is missing.");
  assert(result.brand.orange === "#F36B16", "Approved orange token is incorrect.");
  assert(result.brand.navy === "#0A1A3A", "Approved midnight navy token is incorrect.");
  assert(result.brand.gold === "#C5A16B", "Approved champagne gold token is incorrect.");
  assert(result.loginVisible && result.workspaceHidden, "Signed-out Web Hub must keep account data behind authentication.");
  assert(result.navigationCount >= 14 && result.pages >= 14, "The existing Web Hub module navigation is incomplete.");
  assert(!result.containsShortcutFallback, "Web Hub must not contain Apple Shortcuts sensor import fallbacks.");
  assert(errors.length === 0, "Browser runtime errors: " + errors.join("; "));
  console.log("PASS: GATIVXâ„¢ Web Hub identity, brand palette and Param IT attribution.");
  console.log("PASS: all six canonical pillars render in the private workspace About section.");
  console.log("PASS: private workspace About/pillars card fits the 390px mobile viewport.");
  console.log("PASS: signed-out account gate hides member workspace.");
  console.log("PASS: module navigation is present.");
  console.log("PASS: no Apple Shortcuts sensor fallback exists in the Web Hub.");
} finally {
  await browser.close();
  server.close();
}