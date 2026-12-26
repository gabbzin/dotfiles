// Testes da lógica do card do sistema. Rodar: node --test tests/
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { loadLogic, plain } from "./load-logic.mjs";

const L = loadLogic();
// steps: [[cpu em %, instante em ms], ...]
const run = (steps, start = L.initialMood()) => steps.reduce((m, [cpu, t]) => L.nextMood(m, cpu, t), start);

test("dorme só depois de 8 s abaixo de 5%", () => {
  assert.equal(run([[2, 1000], [2, 8999]]).mood, "normal");
  assert.equal(run([[2, 1000], [2, 9000]]).mood, "dormindo");
});

test("um pico no meio zera a contagem do sono", () => {
  assert.equal(run([[2, 1000], [6, 5000], [2, 6000], [2, 9500]]).mood, "normal");
});

test("dormindo só acorda acima de 10%", () => {
  const s = run([[2, 1000], [2, 9000]]);
  assert.equal(run([[9, 10000], [4, 11000], [10, 12000]], s).mood, "dormindo");
  assert.equal(run([[11, 10000]], s).mood, "normal");
});

test("assusta depois de 2 s acima de 85% e acalma abaixo de 70%", () => {
  const s = run([[90, 1000], [90, 3000]]);
  assert.equal(run([[90, 1000], [90, 2999]]).mood, "normal");
  assert.equal(s.mood, "assustado");
  assert.equal(run([[75, 4000]], s).mood, "assustado");
  assert.equal(run([[69, 4000]], s).mood, "normal");
});

test("dormindo se assusta se a CPU continua alta depois de acordar", () => {
  const s = run([[2, 1000], [2, 9000]]);
  assert.equal(run([[95, 10000]], s).mood, "normal");
  assert.equal(run([[95, 10000], [95, 12000]], s).mood, "assustado");
});

test("nada mudou: devolve o mesmo objeto", () => {
  const m = L.nextMood(L.initialMood(), 30, 1000);
  assert.equal(L.nextMood(m, 40, 2000), m);
});

test("leitura inválida mantém o humor", () => {
  const s = run([[90, 1000], [90, 3000]]);
  assert.equal(L.nextMood(s, NaN, 4000), s);
  assert.equal(L.nextMood(s, undefined, 4000), s);
});

test("visibleItems esconde o que não está instalado e mantém itens sem comando", () => {
  const items = [{ name: "Node", icon: "n", command: "node" }, { name: "Go", icon: "g", command: "go" }, { name: "Git", icon: "i", command: "git" }, { name: "React", icon: "r" }];
  const info = L.parseInfo(JSON.stringify({ tools: { node: "24.21.0", git: "" } }));
  assert.deepEqual(plain(L.visibleItems(items, info)), [
    { name: "Node", icon: "n", tip: "Node 24.21.0" }, { name: "Git", icon: "i", tip: "Git" }, { name: "React", icon: "r", tip: "React" }]);
});

test("JSON inválido ou incompleto vira vazio", () => {
  const vazio = { generation: null, packages: null, dotfiles: null, disk: null, tools: {} };
  for (const t of ["", "{", "null", "[]", "{}", '{"generation":"x","dotfiles":{},"disk":{"used":1},"tools":[]}'])
    assert.deepEqual(plain(L.parseInfo(t)), vazio);
  assert.deepEqual(plain(L.parseConfig('{"dev":3}')), { agentes: [], dev: [] });
  for (const t of ["", "null", '{"layout":"x","pet":1}']) assert.deepEqual(plain(L.parseState(t)), { layout: "aquario", pet: "axolote" });
});

test("JSON válido passa inteiro", () => {
  const info = { generation: 145, packages: 1557, dotfiles: { tag: "v4.1.0", ahead: 2 }, disk: { used: 4, total: 9 }, tools: { git: "2.55.0" } };
  assert.deepEqual(plain(L.parseInfo(JSON.stringify(info))), info);
  assert.deepEqual(plain(L.parseState('{"layout":"vitrine","pet":"gif"}')), { layout: "vitrine", pet: "gif" });
  // Sem nome não tem o que mostrar; sem ícone, o card usa a inicial.
  const ok = { name: "Git", icon: "git.svg" };
  assert.deepEqual(plain(L.parseConfig(JSON.stringify({ agentes: [ok, { name: "x" }, { icon: "y.svg" }, null], dev: [] }))), { agentes: [ok, { name: "x" }], dev: [] });
  assert.deepEqual(plain(L.visibleItems([{ name: "x" }], L.parseInfo(""))), [{ name: "x", icon: "", tip: "x" }]);
});

test("textos", () => {
  assert.equal(L.dotfilesLabel({ tag: "v4.1.0", ahead: 0 }), "dotfiles v4.1.0");
  assert.equal(L.dotfilesLabel({ tag: "v4.1.0", ahead: 3 }), "dotfiles v4.1.0 +3");
  assert.equal(L.formatCount(1557), "1.557");
  assert.equal(L.formatCount(1234567), "1.234.567");
  assert.equal(L.formatCount(42), "42");
  assert.equal(L.formatUptime(5880), "1h 38min");
  assert.equal(L.formatUptime(59), "menos de 1min");
  assert.equal(L.formatUptime(2400), "40min");
  assert.equal(L.formatUptime(7200), "2h");
  assert.equal(L.formatUptime(187200), "2d 4h");
  assert.equal(L.formatDisk({ used: 410 * 2 ** 30, total: 906 * 2 ** 30 }), "410 de 906 GB");
  for (const f of ["dotfilesLabel", "formatCount", "formatUptime", "formatDisk"]) assert.equal(L[f](null), "");
  assert.equal(L.formatDisk({ used: 0, total: 0 }), "");
});

test("parseOsRelease lê a versão e o codinome", () => {
  assert.deepEqual(plain(L.parseOsRelease('NAME=NixOS\nVERSION="27.05 (Axolotl)"\nVERSION_CODENAME=axolotl\nVERSION_ID="27.05"\n')), { version: "27.05", codename: "Axolotl" });
  assert.deepEqual(plain(L.parseOsRelease("")), { version: "", codename: "" });
});

test("parseConfig devolve null com JSON quebrado, para o card manter a lista anterior", () => {
  for (const t of ["", "null", "[]", '{"dev": [ {"name": "Git"}, ] }']) assert.equal(L.parseConfig(t), null);
});

test("itens.json do repo é válido e todo item aparece com nome e ícone", () => {
  const c = L.parseConfig(readFileSync(new URL("../itens.json", import.meta.url), "utf8"));
  assert.ok(c.agentes.length > 0 && c.dev.length > 0);
  for (const i of [...c.agentes, ...c.dev]) assert.ok(i.name && i.icon, JSON.stringify(plain(i)));
});
