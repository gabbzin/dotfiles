// Testes da lógica da dock (#12). Rodar: node --test nixos-config/files/caelestia/dock/tests/
import { test } from "node:test";
import assert from "node:assert/strict";
import { loadLogic, plain } from "./load-logic.mjs";

const L = loadLogic();
const DEFAULTS = {
  logo: "nix-snowflake",
  pinned: ["brave-browser", "kitty", "code"],
  metrics: ["cpu", "memory", "cpuTemp"],
  cat: "music",
  gif: "",
};

test("DEFAULTS match the spec", () => {
  assert.deepEqual(plain(L.DEFAULTS), DEFAULTS);
});

test("parseConfig reads a valid file", () => {
  const r = plain(L.parseConfig('{"logo":"","pinned":["kitty"],"metrics":["gpu"],"cat":"off","gif":"/home/gab/gato.gif"}', null));
  assert.deepEqual(r, { config: { logo: "", pinned: ["kitty"], metrics: ["gpu"], cat: "off", gif: "/home/gab/gato.gif" }, error: "" });
});

test("parseConfig keeps the previous config when the JSON is invalid (mid-edit)", () => {
  const prev = { pinned: ["kitty"], metrics: [], cat: "always" };
  const r = plain(L.parseConfig('{"pinned": [', prev));
  assert.deepEqual(r.config, prev);
  assert.notEqual(r.error, "");
});

test("parseConfig falls back to the defaults without a previous config", () => {
  const r = plain(L.parseConfig("", null));
  assert.deepEqual(r.config, DEFAULTS);
  assert.notEqual(r.error, "");
});

test("parseConfig filters metrics: known ids, no repeats, in order", () => {
  const r = plain(L.parseConfig('{"metrics":["cpu","bogus","cpu","gpuTemp"]}', null));
  assert.deepEqual(r.config.metrics, ["cpu", "gpuTemp"]);
});

test("parseConfig: unknown cat mode is music; wrong-typed pinned is the default", () => {
  const r = plain(L.parseConfig('{"cat":"x","pinned":"kitty"}', null));
  assert.equal(r.config.cat, "music");
  assert.deepEqual(r.config.pinned, DEFAULTS.pinned);
  assert.deepEqual(r.config.metrics, DEFAULTS.metrics);
});

test("parseConfig: wrong-typed logo and gif fall back to the defaults", () => {
  const r = plain(L.parseConfig('{"logo":3,"gif":["x"]}', null));
  assert.equal(r.config.logo, "nix-snowflake");
  assert.equal(r.config.gif, "");
});

test("metricRatio: percentages as they come, temperatures over 100 °C, clamped", () => {
  assert.equal(L.metricRatio("cpu", 0.42), 0.42);
  assert.equal(L.metricRatio("cpuTemp", 54), 0.54);
  assert.equal(L.metricRatio("gpuTemp", 130), 1);
  assert.equal(L.metricRatio("memory", NaN), 0);
});

test("parseConfig accepts an empty metrics list (hides the corner)", () => {
  assert.deepEqual(plain(L.parseConfig('{"metrics":[]}', null)).config.metrics, []);
});

const entries = { "org.gnome.Nautilus": true, kitty: true, code: true, "brave-browser": true };
const appIdOf = cls => ({ kitty: "kitty", Code: "code", "brave-browser": "brave-browser", "org.gnome.Nautilus": "org.gnome.Nautilus", Spotify: "spotify" })[cls] ?? "";
const hasEntry = id => !!entries[id];
const win = (address, cls, ws = "1", title = cls) => ({ address, cls, ws, title });
const ids = items => items.map(i => `${i.appId}:${i.windows.map(w => w.address).join(",")}${i.pinned ? "*" : ""}${i.focused ? "!" : ""}`);

test("buildItems: pinned first in config order, open pinned app keeps its slot", () => {
  const items = plain(L.buildItems(["org.gnome.Nautilus", "kitty"], [win("a", "Code"), win("b", "kitty")], "", appIdOf, hasEntry));
  assert.deepEqual(ids(items), ["org.gnome.Nautilus:*", "kitty:b*", "code:a"]);
});

test("buildItems groups windows of the same app and marks the focused one", () => {
  const items = plain(L.buildItems([], [win("a", "kitty"), win("b", "Code"), win("c", "kitty")], "c", appIdOf, hasEntry));
  assert.deepEqual(ids(items), ["kitty:a,c!", "code:b"]);
  assert.deepEqual(items[0].windows[1], { address: "c" });
});

test("buildItems ignores titles, so a title change does not change the items", () => {
  const a = plain(L.buildItems([], [win("a", "kitty", "1", "⠋ claude")], "", appIdOf, hasEntry));
  const b = plain(L.buildItems([], [win("a", "kitty", "1", "⠙ claude")], "", appIdOf, hasEntry));
  assert.equal(JSON.stringify(a), JSON.stringify(b));
});

test("buildItems drops ghost windows (no workspace) and pinned apps without an entry", () => {
  const items = plain(L.buildItems(["gone-app", "kitty"], [win("a", "kitty", ""), win("b", "Spotify", "special:music")], "", appIdOf, hasEntry));
  assert.deepEqual(ids(items), ["kitty:*", "spotify:b"]);
});

test("buildItems: a class without a .desktop becomes its own item keyed by the class", () => {
  const items = plain(L.buildItems([], [win("a", "steam_app_123"), win("b", "steam_app_123")], "", appIdOf, hasEntry));
  assert.deepEqual(ids(items), ["steam_app_123:a,b"]);
});

test("clickAction and dotCount", () => {
  const item = n => ({ windows: Array.from({ length: n }, (_, i) => ({ address: String(i) })) });
  assert.deepEqual([0, 1, 3].map(n => L.clickAction(item(n))), ["launch", "focus", "previews"]);
  assert.deepEqual([0, 1, 5].map(n => L.dotCount(item(n))), [0, 1, 3]);
});

test("revealBlocked only by real fullscreen on that workspace", () => {
  assert.equal(L.revealBlocked([{ ws: "1", fullscreen: 2 }], "1"), true);
  assert.equal(L.revealBlocked([{ ws: "1", fullscreen: 1 }], "1"), false);
  assert.equal(L.revealBlocked([{ ws: "2", fullscreen: 2 }], "1"), false);
});

test("formatPercent", () => {
  assert.equal(L.formatPercent(0.123), "12%");
  assert.equal(L.formatPercent(1), "100%");
  assert.equal(L.formatPercent(NaN), "–");
});
