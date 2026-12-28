import fs from "node:fs";

const entry = fs.readFileSync("index.html", "utf8");
const hub = fs.readFileSync("web-hub.html", "utf8");
const manifest = JSON.parse(fs.readFileSync("manifest.webmanifest", "utf8"));
const checks = [
  ["Root entry routes directly to the canonical Web Hub", entry.includes("./web-hub.html") && !entry.includes("app-v2.html")],
  ["GATIVX™ identity and six pillars are present", hub.includes("GATIVX™") && hub.includes("GOAL | ACTIVITY | TRACKING | INSIGHT | VITALITY | EXCELLENCE")],
  ["Approved brand palette is present", ["#F36B16", "#0A1A3A", "#FFFFFF", "#C5A16B"].every(color => hub.includes(color))],
  ["Param IT Solutions™, Belgaum attribution is present", hub.includes("A Product of Param IT Solutions™, Belgaum")],
  ["Web Hub account gate is present", hub.includes('id="authModal"') && hub.includes('id="appShell"') && hub.includes("clearSignedOutView")],
  ["Web Hub reads member-owned server records", ["profiles", "daily_logs", "motion_daily_steps", "walk_sessions", "activity_sessions", "health_measurements"].every(table => hub.includes("from('" + table + "')"))],
  ["No Apple Shortcuts import or manual sensor fallback remains in the Web Hub", !/shortcuts:\/\/run-shortcut|apple_health_shortcuts|gativx_steps=/.test(hub)],
  ["Installed web app opens the canonical Web Hub", manifest.start_url === "./web-hub.html" && manifest.id === "./web-hub.html"],
  ["Installed web app uses the approved orange and navy", manifest.theme_color === "#F36B16" && manifest.background_color === "#0A1A3A"],
  ["Existing-member email/password sign-in is available without account creation or guest fallback", hub.includes('id="authEmail"') && hub.includes('id="authPassword"') && hub.includes("signInWithPassword") && !hub.includes("signInWithOtp") && !hub.includes("signInAnonymously") && !hub.includes("signUp(")],
  ["Password recovery includes reset request, recovery callback and secure password update", hub.includes("resetPasswordForEmail") && hub.includes("PASSWORD_RECOVERY") && hub.includes("updateUser({password") && hub.includes('id="passwordResetForm"') && hub.includes('minlength="8"')],
  ["Web sign-out explicitly revokes only the current device session", hub.includes("signOut({scope:'local'})")]
];
let failed = false;
for (const [label, ok] of checks) {
  console.log((ok ? "PASS: " : "FAIL: ") + label);
  if (!ok) failed = true;
}
if (failed) process.exit(1);
console.log("GATIVX Web Hub structural release checks passed.");
