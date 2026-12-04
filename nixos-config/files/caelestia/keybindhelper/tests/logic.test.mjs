// Testes da lógica do helper de atalhos (#53). Rodar: node --test tests/
import { test } from "node:test";
import assert from "node:assert/strict";
import { loadLogic, plain } from "./load-logic.mjs";

const L = loadLogic();
const B = (modmask, key, description) => ({ modmask, key, description, has_description: !!description });
const parse = binds => L.parseBinds(JSON.stringify(binds));

test("keyLabel orders modifiers Super, Ctrl, Alt, Shift", () => {
  assert.deepEqual(plain(L.keyLabel(64 + 4 + 8 + 1, "T")), ["Super", "Ctrl", "Alt", "Shift", "T"]);
});

test("keyLabel names keys", () => {
  assert.deepEqual(plain(L.keyLabel(64, "left")), ["Super", "←"]);
  assert.deepEqual(plain(L.keyLabel(64, "bracketleft")), ["Super", "["]);
  assert.deepEqual(plain(L.keyLabel(64, "apostrophe")), ["Super", "'"]);
  assert.deepEqual(plain(L.keyLabel(64, "Return")), ["Super", "Enter"]);
  assert.deepEqual(plain(L.keyLabel(64, "mouse_down")), ["Super", "Rolar ↓"]);
  assert.deepEqual(plain(L.keyLabel(64, "mouse:272")), ["Super", "Clique"]);
  assert.deepEqual(plain(L.keyLabel(64, "q")), ["Super", "Q"]);
});

test("parseBinds drops binds without description", () => {
  assert.deepEqual(plain(parse([B(64, "q", ""), B(64, "t", "Apps: terminal")])),
    [{ category: "Apps", text: "terminal", combos: [["Super", "T"]] }]);
});

test("parseBinds merges equal descriptions into one row", () => {
  const rows = parse([B(64, "Minus", "Janelas: diminui a largura"), B(72, "Left", "Janelas: diminui a largura")]);
  assert.equal(rows.length, 1);
  assert.deepEqual(plain(rows[0].combos), [["Super", "-"], ["Super", "Alt", "←"]]);
});

test("parseBinds orders by category list, unknown ones last alphabetically", () => {
  const rows = parse([B(64, "z", "Zebra: z"), B(64, "a", "Apps: a"), B(64, "b", "Banana: b"), B(64, "j", "Janelas: j")]);
  assert.deepEqual(plain(rows.map(r => r.category)), ["Janelas", "Apps", "Banana", "Zebra"]);
});

test("parseBinds keeps creation order inside a category", () => {
  const rows = parse([B(64, "b", "Apps: segundo"), B(64, "a", "Apps: primeiro")]);
  assert.deepEqual(plain(rows.map(r => r.text)), ["segundo", "primeiro"]);
});

test("parseBinds puts a description without category under Outros", () => {
  assert.equal(parse([B(64, "x", "sem categoria")])[0].category, "Outros");
});

test("parseBinds returns [] for invalid text", () => {
  assert.deepEqual(plain(L.parseBinds("not json")), []);
  assert.deepEqual(plain(L.parseBinds("")), []);
});

test("filterRows ignores case and accents, and matches category and keys", () => {
  const rows = parse([B(64, "s", "Captura: área da tela"), B(64, "t", "Apps: terminal")]);
  assert.equal(L.filterRows(rows, "AREA").length, 1);
  assert.equal(L.filterRows(rows, "apps").length, 1);
  assert.equal(L.filterRows(rows, "super").length, 2);
  assert.equal(L.filterRows(rows, "").length, 2);
});

test("isBindList tells a read failure from a list without descriptions", () => {
  assert.equal(L.isBindList("not json"), false);
  assert.equal(L.isBindList(""), false);
  assert.equal(L.isBindList("{}"), false);
  assert.equal(L.isBindList(JSON.stringify([B(64, "q", "")])), true);
});

test("shownCombos collapses only a numbered sequence", () => {
  const ws = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0].map(n => ["Super", String(n)]);
  assert.deepEqual(plain(L.shownCombos(ws)), { collapsed: true, combos: [["Super", "1"], ["Super", "0"]] });
});

test("shownCombos keeps every combo of a mixed row", () => {
  const width = [["Super", "-"], ["Super", "Alt", "←"], ["Super", "="], ["Super", "Alt", "→"]];
  assert.deepEqual(plain(L.shownCombos(width)), { collapsed: false, combos: width });
});
