import test from "node:test";
import assert from "node:assert/strict";
import { loadLogic, plain } from "./load-logic.mjs";

const L = loadLogic();

// Monta um buffer RGBA como o do Canvas: [[contagem, r, g, b], ...] com canais de 0 a 255.
const pixels = parts => parts.flatMap(([n, r, g, b]) => Array.from({ length: n }, () => [r, g, b, 255]).flat());
const close = (got, want) => want.forEach((v, i) => assert.ok(Math.abs(got[i] - v / 255) < 0.01, `${got} != ${want}`));

test("pickColour: a cor viva ganha do fundo preto, mesmo ocupando pouco", () => {
    close(plain(L.pickColour(pixels([[900, 0, 0, 0], [100, 32, 168, 200]]))), [32, 168, 200]);
});

test("pickColour: vermelho com metade do peso da vencedora ganha dela", () => {
    close(plain(L.pickColour(pixels([[70, 228, 107, 31], [50, 184, 23, 27]]))), [184, 23, 27]);
});

test("pickColour: vermelho fraco não passa na frente", () => {
    close(plain(L.pickColour(pixels([[90, 228, 107, 31], [10, 184, 23, 27]]))), [228, 107, 31]);
});

test("pickColour: soma o vermelho das duas pontas da roda", () => {
    // 0deg e 357deg caem em baldes diferentes; juntos passam da metade do laranja.
    const [r, g] = plain(L.pickColour(pixels([[70, 228, 107, 31], [25, 200, 40, 30], [25, 200, 30, 40]])));
    assert.ok(r > g * 3, "deveria sair vermelho");
});

test("pickColour: capa sem cor viva usa a média", () => {
    close(plain(L.pickColour(pixels([[50, 0, 0, 0], [50, 200, 200, 200]]))), [100, 100, 100]);
});

test("outputName: encurta alto-falantes, fones e HDMI; o resto fica", () => {
    assert.equal(L.outputName("Ryzen HD Audio Controller Speaker"), "Alto-falantes");
    assert.equal(L.outputName("Ryzen HD Audio Controller Headphones"), "Fones");
    assert.equal(L.outputName("Radeon HDMI / DisplayPort"), "HDMI");
    assert.equal(L.outputName("Gabriel Buds FE"), "Gabriel Buds FE");
});

test("formatTime: mm:ss, sem negativo", () => {
    assert.equal(L.formatTime(89.7), "01:29");
    assert.equal(L.formatTime(-3), "00:00");
});

test("parseWaves: lê a escolha salva; ausente ou inválida vira ligadas no Forte", () => {
    assert.deepEqual(plain(L.parseWaves("off medium\n")), { enabled: false, level: "medium" });
    assert.deepEqual(plain(L.parseWaves("")), { enabled: true, level: "strong" });
    assert.deepEqual(plain(L.parseWaves("on enorme")), { enabled: true, level: "strong" });
});

test("waveGain: Suave < Média < Forte", () => {
    assert.ok(L.waveGain("soft") < L.waveGain("medium") && L.waveGain("medium") < L.waveGain("strong"));
});
