import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const html = readFileSync("web-hub.html", "utf8");
assert.match(html, /<title>GATIVX Web Hub/);
assert.match(html, /--orange:#ff641e;--accent-strong:#ef3f16;--accent-soft:#ffb329;/, "Dashboard must have valid standalone orange theme defaults");
assert.doesNotMatch(html, /--orange:var\\(--orange\\)/, "Theme defaults must not self-reference");
assert.match(html, /id="gativx-accent-palette"/);
assert.match(html, /id="profile-hero-settings"/);
assert.match(html, /--accent-strong:/);
assert.match(html, /--accent-soft:/);
assert.match(html, /--accent-shadow:/);
assert.match(html, /gativx\.webhub\.accent-palette\.v1/);
for (const [label, value] of [["Peach", "peach"], ["Apricot", "apricot"], ["Orange", "orange"], ["Deep Orange", "deepOrange"]]) {
  assert.match(html, new RegExp(`<option value="${value}">${label}</option>`));
  assert.ok(html.includes(value), `Palette value ${value} must be supported by the theme map`);
}
assert.match(html, /localStorage\.setItem\(paletteStorageKey, savedPalette\)/);
assert.match(html, /root\.style\.setProperty\("--orange", palette\.orange\)/);
assert.match(html, /root\.style\.setProperty\("--accent-strong", palette\.strong\)/);
assert.match(html, /root\.style\.setProperty\("--accent-soft", palette\.soft\)/);
assert.match(html, /root\.style\.setProperty\("--accent-shadow", palette\.shadow\)/);
assert.match(html, /Layout, typography and Night Mode remain unchanged/);

const inlineScripts = html.split("<script>").slice(1).map(part => part.split("</script>")[0]);
assert.ok(inlineScripts.length >= 2, "Expected the navigation and member-preference scripts");
for (const [index, source] of inlineScripts.entries()) new vm.Script(source, { filename: `web-hub-inline-${index + 1}.js` });

console.log("PASS: GATIVX Web Hub structure, all four accent palettes, local persistence and inline JavaScript syntax.");
