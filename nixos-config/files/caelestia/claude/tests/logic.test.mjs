// Testes da lógica do Claude no shell. Rodar: node --test nixos-config/files/caelestia/claude/tests/
import { test } from "node:test";
import assert from "node:assert/strict";
import { loadLogic, plain } from "./load-logic.mjs";

const L = loadLogic();
const MIN = 60 * 1000;
const ev = (event, session = "s1", tool = "", kind = "") => ({ event, session, tool, kind });
// Aplica vários eventos em sequência, um segundo de distância entre eles.
const run = (events, t0 = 1000) => events.reduce((acc, e, i) => L.applyEvent(acc, e, t0 + i * 1000), {});

test("parseConfig reads a valid file and merges gifs per state", () => {
  const r = plain(L.parseConfig('{"dock":false,"bar":true,"sleepMinutes":3,"gifs":{"working":"/w.gif"}}', null));
  assert.equal(r.error, "");
  assert.equal(r.config.dock, false);
  assert.equal(r.config.sleepMinutes, 3);
  assert.equal(r.config.gifs.working, "/w.gif");
  assert.equal(r.config.gifs.idle, L.DEFAULTS.gifs.idle);
});

test("parseConfig ignores unknown states and wrong types", () => {
  const r = plain(L.parseConfig('{"dock":"sim","sleepMinutes":-1,"gifs":{"nope":"/x.gif","idle":3}}', null));
  assert.equal(r.config.dock, true);
  assert.equal(r.config.sleepMinutes, 10);
  assert.equal(r.config.gifs.nope, undefined);
  assert.equal(r.config.gifs.idle, L.DEFAULTS.gifs.idle);
});

test("parseConfig keeps the previous config when the JSON is invalid (mid-edit)", () => {
  const prev = { dock: false, bar: false, sleepMinutes: 1, gifs: {} };
  const r = plain(L.parseConfig('{"dock": ', prev));
  assert.deepEqual(r.config, prev);
  assert.notEqual(r.error, "");
  assert.notEqual(plain(L.parseConfig("[]", null)).error, "");
});

test("stateForEvent maps the hook events", () => {
  const cases = [
    ["SessionStart", "", "", "greeting"],
    ["UserPromptSubmit", "", "", "thinking"],
    ["PreToolUse", "Bash", "", "working"],
    ["PreToolUse", "Edit", "", "working"],
    ["PreToolUse", "Read", "", "reading"],
    ["PreToolUse", "Grep", "", "searching"],
    ["PreToolUse", "WebFetch", "", "searching"],
    ["PostToolUse", "Bash", "", "thinking"],
    ["PostToolUseFailure", "Bash", "", "thinking"],
    ["PermissionRequest", "Bash", "", "attention"],
    ["Notification", "", "permission_prompt", "attention"],
    ["Notification", "", "idle_prompt", "sleeping"],
    ["Notification", "", "auth_success", null],
    ["PreCompact", "", "", "compacting"],
    ["Stop", "", "", "celebrating"],
    ["StopFailure", "", "", "error"],
    ["SubagentStart", "", "", null],
    ["Whatever", "", "", null],
  ];
  for (const [e, tool, kind, want] of cases) assert.equal(L.stateForEvent(e, tool, kind), want, `${e}/${tool}/${kind}`);
});

test("a normal turn: prompt, tool, answer", () => {
  let s = run([ev("SessionStart"), ev("UserPromptSubmit"), ev("PreToolUse", "s1", "Bash")]);
  assert.equal(L.aggregate(s), "working");
  s = L.applyEvent(s, ev("Stop"), 9000);
  assert.equal(L.aggregate(s), "celebrating");
});

test("applyEvent does not mutate the input", () => {
  const a = run([ev("UserPromptSubmit")]);
  const before = JSON.stringify(a);
  L.applyEvent(a, ev("Stop"), 5000);
  assert.equal(JSON.stringify(a), before);
});

test("an unknown session is created by any event, even one that does not change the state", () => {
  const s = plain(L.applyEvent({}, ev("SubagentStop", "x"), 10));
  assert.deepEqual(s, { x: { state: "idle", since: 10, last: 10 } });
});

test("an event without a state change keeps the state but refreshes last", () => {
  let s = run([ev("PreToolUse", "s1", "Bash")]);
  s = plain(L.applyEvent(s, ev("SubagentStart"), 50000));
  assert.equal(s.s1.state, "working");
  assert.equal(s.s1.since, 1000);
  assert.equal(s.s1.last, 50000);
});

test("SessionEnd removes the session; no session = off", () => {
  let s = run([ev("UserPromptSubmit"), ev("SessionEnd")]);
  assert.deepEqual(plain(s), {});
  assert.equal(L.aggregate(s), "off");
  assert.equal(L.gifFor(L.DEFAULTS, "off"), "");
});

test("aggregate shows the most urgent session", () => {
  const s = run([ev("UserPromptSubmit", "a"), ev("PermissionRequest", "b", "Bash"), ev("Stop", "c")]);
  assert.equal(L.aggregate(s), "attention");
  const t = L.applyEvent(s, ev("PostToolUse", "b", "Bash"), 99000);
  assert.equal(L.aggregate(t), "thinking");
});

test("aggregate breaks ties with the most recent", () => {
  const s = run([ev("PreToolUse", "a", "Bash"), ev("PreToolUse", "b", "Edit")]);
  s.a = { state: "working", since: 5, last: 5 };
  s.b = { state: "working", since: 9, last: 9 };
  assert.equal(L.aggregate(s), "working");
});

test("tick: transient states go back to idle", () => {
  const s = L.applyEvent({}, ev("Stop"), 0);
  assert.equal(L.tick(s, 4000, L.DEFAULTS), s, "same object while nothing changes");
  const t = L.tick(s, 5000, L.DEFAULTS);
  assert.equal(t.s1.state, "idle");
  assert.equal(L.applyEvent({}, ev("StopFailure"), 0).s1.state, "error");
  assert.equal(L.tick(L.applyEvent({}, ev("StopFailure"), 0), 6000, L.DEFAULTS).s1.state, "idle");
});

test("tick: idle for sleepMinutes falls asleep, and a prompt wakes it", () => {
  let s = { s1: { state: "idle", since: 0, last: 0 } };
  assert.equal(L.tick(s, 9 * MIN, L.DEFAULTS), s);
  s = L.tick(s, 10 * MIN, L.DEFAULTS);
  assert.equal(L.aggregate(s), "sleeping");
  assert.equal(L.aggregate(L.tick({ s1: { state: "idle", since: 0, last: 0 } }, 2 * MIN, { sleepMinutes: 2 })), "sleeping");
  s = L.applyEvent(s, ev("UserPromptSubmit"), 11 * MIN);
  assert.equal(L.aggregate(s), "thinking");
});

test("tick: a long-running state does not expire, but an abandoned session does", () => {
  const s = { s1: { state: "working", since: 0, last: 0 } };
  assert.equal(L.tick(s, 60 * MIN, L.DEFAULTS), s);
  assert.deepEqual(plain(L.tick(s, 6 * 60 * MIN + 1, L.DEFAULTS)), {});
});

test("gifFor falls back to the idle gif, and to nothing without one", () => {
  const cfg = { gifs: { idle: "/i.gif", working: "/w.gif" } };
  assert.equal(L.gifFor(cfg, "working"), "/w.gif");
  assert.equal(L.gifFor(cfg, "attention"), "/i.gif");
  assert.equal(L.gifFor({ gifs: { working: "/w.gif" } }, "attention"), "");
});

test("every state has a default gif", () => {
  for (const s of L.STATES) assert.ok(L.DEFAULTS.gifs[s], s);
});
