import assert from "node:assert/strict";
import { chromium } from "playwright";
import { pathToFileURL } from "node:url";
import path from "node:path";

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage();
const pageErrors = [];
page.on("pageerror", error => pageErrors.push(error.message));
await page.route("https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2", route =>
  route.fulfill({
    contentType: "application/javascript",
    body: "window.supabase = window.__fakeSupabase;"
  })
);
await page.addInitScript(() => {
  window.__queriesStarted = {};
  window.__queriesFinished = {};
  let releaseAccountA;
  const accountAWait = new Promise(resolve => { releaseAccountA = resolve; });
  window.__releaseAccountA = releaseAccountA;

  const rowsFor = (table, userId) => {
    if (table === "profiles") return [{ id: userId, goal_type: "Goal " + userId }];
    if (table === "daily_logs") return [{
      log_date: new Date().toISOString().slice(0, 10),
      steps: userId === "user-a" ? 1111 : 2222,
      steps_source: "manual"
    }];
    return [];
  };

  const client = {
    auth: {
      getSession: async () => ({ data: { session: null }, error: null }),
      onAuthStateChange(callback) {
        window.__emitAuth = callback;
        return { data: { subscription: { unsubscribe() {} } } };
      },
      async signInWithPassword({ email }) {
        const user = email.startsWith("a-")
          ? { id: "user-a", email, user_metadata: {} }
          : { id: "user-b", email, user_metadata: {} };
        window.__emitAuth?.("SIGNED_IN", { user });
        return { data: { user }, error: null };
      },
      async signOut() {
        window.__emitAuth?.("SIGNED_OUT", null);
        return { error: null };
      }
    },
    from(table) {
      const query = {
        userId: null,
        select() { return this; },
        eq(column, value) { if (column === "user_id" || (table === "profiles" && column === "id")) this.userId = value; return this; },
        order() { return this; },
        limit() { return this; },
        async run() {
          const userId = this.userId;
          window.__queriesStarted[userId] = true;
          if (userId === "user-a") await accountAWait;
          const data = rowsFor(table, userId);
          window.__queriesFinished[userId] = (window.__queriesFinished[userId] || 0) + 1;
          return { data, error: null };
        },
        maybeSingle() { return this.run().then(result => ({ ...result, data: result.data[0] || null })); },
        then(resolve, reject) { return this.run().then(resolve, reject); }
      };
      return query;
    }
  };
  window.__fakeSupabase = { createClient: () => client };
});

try {
  await page.goto(pathToFileURL(path.resolve("web-hub.html")).href, { waitUntil: "domcontentloaded" });
  assert(await page.locator("#login-screen").isVisible(), "The account sign-in screen must appear before login.");
  assert(await page.locator("#app-shell").isHidden(), "Private account pages must not render before sign-in.");
  await page.locator("#email").fill("a-member@example.test");
  await page.locator("#password").fill("not-a-real-password");
  await page.locator("#login-button").click();
  await page.waitForFunction(() => window.__queriesStarted["user-a"] === true);

  // Trigger a second authenticated account while the first account's reads are still pending.
  await page.evaluate(() => window.__emitAuth("SIGNED_IN", {
    user: { id: "user-b", email: "b-member@example.test", user_metadata: {} }
  }));
  await page.waitForFunction(() => window.__queriesFinished["user-b"] >= 5);
  assert(await page.locator("#login-screen").isHidden(), "The sign-in screen must hide after authentication.");
  assert.equal(await page.locator("#dash-steps").textContent(), "2,222",
    "The second member's data must replace the previous member's view.");

  await page.evaluate(() => window.__releaseAccountA());
  await page.waitForFunction(() => window.__queriesFinished["user-a"] >= 5);
  assert.equal(await page.locator("#dash-steps").textContent(), "2,222",
    "A late response from the previous member must not overwrite the active account.");
  assert.equal(await page.locator("#member-email").textContent(), "b-member@example.test");

  await page.locator('[data-page="settings"]').click();
  await page.locator("#signout").click();
  await page.waitForFunction(() => document.getElementById("app-shell").hidden === true);
  assert(await page.locator("#app-shell").isHidden(), "Signed-out account pages must be hidden.");
  assert(await page.locator("#login-screen").isVisible(), "The sign-in screen must return after logout.");
  assert.equal(await page.locator("#dash-steps").textContent(), "—",
    "Sign-out must clear previously rendered health/activity values.");
  assert.equal(await page.locator("#member-email").textContent(), "—",
    "Sign-out must clear the previous member's identity from the page.");
  assert.deepEqual(pageErrors, [], "The account-switch smoke test must not produce browser errors.");
  console.log("PASS: mocked Web Hub account switching clears old data, ignores late previous-account reads, and clears signed-out content.");
} finally {
  await browser.close();
}
