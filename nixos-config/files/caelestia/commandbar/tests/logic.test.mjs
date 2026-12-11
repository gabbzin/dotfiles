// Testes da lógica da Command Bar (#11). Rodar: node --test tests/
import { test } from "node:test";
import assert from "node:assert/strict";
import { loadLogic, plain } from "./load-logic.mjs";

const L = loadLogic();

test("fileQuery is empty below 2 chars", () => {
  assert.equal(L.fileQuery(" x ", 8), "");
});

test("fileQuery filters by lowercased name, orders prefix first, limits", () => {
  const q = L.fileQuery("DotF", 8);
  assert.match(q, /CONTAINS\(LCASE\(\?name\), "dotf"\)/);
  assert.match(q, /ORDER BY DESC\(STRSTARTS\(LCASE\(\?name\), "dotf"\)\) STRLEN\(\?url\)/);
  assert.match(q, /LIMIT 8$/);
});

test("fileQuery returns each file once (localsearch keeps a file in several graphs)", () => {
  assert.match(L.fileQuery("kitty", 8), /^SELECT DISTINCT \?url \?mime WHERE/);
});

test("fileQuery finds files whose type is not indexed yet (mime is optional)", () => {
  const q = L.fileQuery("corte", 8);
  assert.match(q, /OPTIONAL \{ \?f nie:interpretedAs \?ie \. \?ie nie:mimeType \?mime \}/);
  assert.doesNotMatch(q, /nfo:fileName \?name ; nie:interpretedAs/);
});

test("fileQuery escapes quotes and backslashes", () => {
  const q = L.fileQuery('a"b\\c\nd', 8);
  assert.ok(q.includes('"a\\"b\\\\c\\nd"'), q);
});

test("parseFileResults decodes paths", () => {
  const out = "Results:\n  file:///home/gab/dotfiles, inode/directory\n  file:///home/gab/Meus%20Docs/rel%C3%B3rio,%20v2.md, text/markdown\n";
  assert.deepEqual(plain(L.parseFileResults(out)), [
    { path: "/home/gab/dotfiles", name: "dotfiles", mime: "inode/directory", isDir: true },
    { path: "/home/gab/Meus Docs/relório, v2.md", name: "relório, v2.md", mime: "text/markdown", isDir: false },
  ]);
});

test("parseFileResults keeps files without an indexed type", () => {
  assert.deepEqual(plain(L.parseFileResults("Results:\n  file:///home/gab/axon-corte/corte.sh, (null)\n")), [
    { path: "/home/gab/axon-corte/corte.sh", name: "corte.sh", mime: "", isDir: false },
  ]);
});

test("parseFileResults ignores noise and empty output", () => {
  assert.deepEqual(plain(L.parseFileResults("")), []);
  assert.deepEqual(plain(L.parseFileResults("Resultados:\n")), []);
});

test("matchWindows matches title and class, all words, keeps order, limits", () => {
  const w = [
    { address: "1", title: "dotfiles — Visual Studio Code", cls: "code", ws: "1" },
    { address: "2", title: "~", cls: "kitty", ws: "2" },
    { address: "3", title: "nixos-config", cls: "kitty", ws: "2" },
  ];
  assert.deepEqual(plain(L.matchWindows(w, "KITTY", 5)).map(x => x.address), ["2", "3"]);
  assert.deepEqual(plain(L.matchWindows(w, "kitty nix", 5)).map(x => x.address), ["3"]);
  assert.deepEqual(plain(L.matchWindows(w, "", 2)).map(x => x.address), ["1", "2"]);
});

test("matchWindows skips windows without a workspace (closed, still in the toplevel list)", () => {
  const w = [
    { address: "1", title: "Spotify Premium", cls: "Spotify", ws: "special:music" },
    { address: "2", title: "spotify", cls: "", ws: "" },
  ];
  assert.deepEqual(plain(L.matchWindows(w, "", 10)).map(x => x.address), ["1"]);
  assert.deepEqual(plain(L.matchWindows(w, "spot", 10)).map(x => x.address), ["1"]);
});

test("assembleResults: empty text lists windows only (up to 10)", () => {
  const ws = Array.from({ length: 12 }, (_, i) => ({ address: String(i), ws: "1" }));
  const r = plain(L.assembleResults("  ", [{ id: "a" }], ws, [{ path: "/x" }]));
  assert.equal(r.length, 10);
  assert.ok(r.every(x => x.section === "Janelas" && x.kind === "window"));
});

test("assembleResults: Apps, Janelas, Arquivos with 5/5/8", () => {
  const n = (k, c) => Array.from({ length: c }, (_, i) => ({ [k]: String(i) }));
  const r = plain(L.assembleResults("x", n("id", 7), n("address", 6), n("path", 9)));
  assert.deepEqual(r.map(x => x.section), [...Array(5).fill("Apps"), ...Array(5).fill("Janelas"), ...Array(8).fill("Arquivos")]);
  assert.deepEqual([...new Set(r.map(x => x.kind))], ["app", "window", "file"]);
});

test("parseGioMime reads default and registered (LC_ALL=C)", () => {
  const out = "Default application for “text/plain”: code.desktop\nRegistered applications:\n\tcode.desktop\n\tdev.zed.Zed.desktop\nRecommended applications:\n\tcode.desktop\n";
  assert.deepEqual(plain(L.parseGioMime(out)), { defaultId: "code", registered: ["code", "dev.zed.Zed"] });
  assert.deepEqual(plain(L.parseGioMime("No default applications for “image/x-foo”\nNo registered applications\nNo recommended applications\n")), { defaultId: null, registered: [] });
});

test("parseOpenWithProbe reads the content type from gio info, then the apps from gio mime", () => {
  const out = "content-type: text/x-shellscript\nDefault application for “text/x-shellscript”: kitty-open.desktop\nRegistered applications:\n\tkitty-open.desktop\n\tnvim.desktop\nRecommended applications:\n\tnvim.desktop\n";
  assert.deepEqual(plain(L.parseOpenWithProbe(out)), { mime: "text/x-shellscript", defaultId: "kitty-open", registered: ["kitty-open", "nvim"] });
  assert.deepEqual(plain(L.parseOpenWithProbe("content-type: \n")), { mime: "", defaultId: null, registered: [] });
  assert.deepEqual(plain(L.parseOpenWithProbe("")), { mime: "", defaultId: null, registered: [] });
});

test("isTextMime", () => {
  for (const m of ["text/plain", "text/x-python", "application/x-shellscript", "application/json", "application/javascript", "application/xml", "application/x-yaml", "application/toml"]) assert.equal(L.isTextMime(m), true, m);
  for (const m of ["image/png", "application/pdf", "inode/directory", "video/mp4"]) assert.equal(L.isTextMime(m), false, m);
});

test("groupOf", () => {
  assert.equal(L.groupOf(["System", "TerminalEmulator"]), "terminal");
  assert.equal(L.groupOf(["GNOME", "Utility", "FileManager"]), "files");
  assert.equal(L.groupOf(["Utility", "TextEditor"]), "editors");
  assert.equal(L.groupOf(["Development", "IDE"]), "editors");
  assert.equal(L.groupOf(["Network", "WebBrowser"]), "other");
  assert.equal(L.groupOf([]), "other");
});

const cats = {
  code: ["Development", "IDE"],
  cursor: ["Development"],
  "antigravity-ide": ["Development"],
  "dev.zed.Zed": ["TextEditor"],
  nvim: ["Utility", "TextEditor"],
  vim: ["Utility", "TextEditor"],
  "org.gnome.Nautilus": ["FileManager"],
  "kitty-open": [],
  "brave-browser": ["WebBrowser"],
  "com.brave.Browser": ["WebBrowser"],
};
const categoriesOf = id => cats[id] ?? [];
const editors = ["code", "cursor", "dev.zed.Zed", "antigravity-ide", "nvim", "vim"];
const rowsOf = r => r.rows.map(x => `${x.group}:${x.kind === "app" ? x.appId : x.kind}`);

test("openWithRows: folder with favorite", () => {
  const r = plain(L.openWithRows({ isDir: true, mime: "inode/directory", registered: ["code", "cursor", "kitty-open", "antigravity-ide", "org.gnome.Nautilus"], defaultId: "org.gnome.Nautilus", editors, favorites: ["code"], categoriesOf }));
  assert.deepEqual(rowsOf(r), ["Favoritos:code", "Editores de código:code", "Editores de código:cursor", "Editores de código:antigravity-ide", "Arquivos:org.gnome.Nautilus", "Terminal:terminalHere"]);
  assert.equal(r.selected, 0);
});

test("openWithRows: shell script gets editors, never preselects kitty-open", () => {
  const r = plain(L.openWithRows({ isDir: false, mime: "application/x-shellscript", registered: ["kitty-open", "nvim", "vim"], defaultId: "kitty-open", editors, favorites: [], categoriesOf }));
  assert.deepEqual(rowsOf(r), ["Editores de código:nvim", "Editores de código:vim", "Editores de código:code", "Editores de código:cursor", "Editores de código:dev.zed.Zed", "Editores de código:antigravity-ide", "Arquivos:reveal", "Terminal:kitty-open", "Terminal:terminalHere"]);
  assert.equal(r.selected, 0);
});

test("openWithRows: image gets no editors, preselects default", () => {
  const r = plain(L.openWithRows({ isDir: false, mime: "image/png", registered: ["brave-browser", "com.brave.Browser"], defaultId: "brave-browser", editors, favorites: ["code"], categoriesOf }));
  assert.deepEqual(rowsOf(r), ["Arquivos:reveal", "Terminal:terminalHere", "Outros:brave-browser", "Outros:com.brave.Browser"]);
  assert.equal(r.selected, 2);
});

test("openWithRows: default app comes first inside its group", () => {
  const r = plain(L.openWithRows({ isDir: false, mime: "text/plain", registered: ["code", "cursor", "dev.zed.Zed"], defaultId: "dev.zed.Zed", editors: [], favorites: [], categoriesOf }));
  assert.equal(rowsOf(r)[0], "Editores de código:dev.zed.Zed");
  assert.equal(r.selected, 0);
});

test("labelFor", () => {
  assert.equal(L.labelFor("kitty-open", "kitty URL Launcher"), "Executar no terminal");
  assert.equal(L.labelFor("code", "Visual Studio Code"), "Visual Studio Code");
});

test("toggleFavorite", () => {
  assert.deepEqual(plain(L.toggleFavorite(["code"], "cursor")), ["code", "cursor"]);
  assert.deepEqual(plain(L.toggleFavorite(["code", "cursor"], "code")), ["cursor"]);
});
