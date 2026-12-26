.pragma library

// Lógica do card do sistema (Super + Y): humor do axolote, itens visíveis e textos. Sem QML, para
// testar com Node (tests/logic.test.mjs).

// Humor pela CPU (0 a 100). Entrar e sair têm limites diferentes, e entrar exige um tempo, para o
// axolote não ficar trocando de cara quando a CPU oscila em volta de um limite.
var MOOD = {
    sleepBelow: 5,
    sleepAfter: 8000,
    wakeAbove: 10,
    scareAbove: 85,
    scareAfter: 2000,
    calmBelow: 70
};

// lowSince/highSince: instante (ms) em que a CPU cruzou o limite de entrada; 0 = não está contando.
function initialMood() {
    return { mood: "normal", lowSince: 0, highSince: 0 };
}

function nextMood(prev, cpu, now) {
    if (typeof cpu !== "number" || isNaN(cpu))
        return prev;

    let mood = prev.mood;
    const lowSince = cpu < MOOD.sleepBelow ? prev.lowSince || now : 0;
    const highSince = cpu > MOOD.scareAbove ? prev.highSince || now : 0;

    if ((mood === "dormindo" && cpu > MOOD.wakeAbove) || (mood === "assustado" && cpu < MOOD.calmBelow))
        mood = "normal";
    if (mood === "normal" && lowSince && now - lowSince >= MOOD.sleepAfter)
        mood = "dormindo";
    else if (mood === "normal" && highSince && now - highSince >= MOOD.scareAfter)
        mood = "assustado";

    if (mood === prev.mood && lowSince === prev.lowSince && highSince === prev.highSince)
        return prev;
    return { mood: mood, lowSince: lowSince, highSince: highSince };
}

function parseObject(text, fallback) {
    try {
        const v = JSON.parse(text);
        return isObject(v) ? v : fallback;
    } catch (e) {
        return fallback;
    }
}

function isObject(v) {
    return v !== null && typeof v === "object" && !Array.isArray(v);
}

function numberOrNull(v) {
    return typeof v === "number" && isFinite(v) ? v : null;
}

// Listas do itens.json. null = JSON quebrado (alguém editando): quem chama mantém a lista anterior.
function parseConfig(text) {
    const v = parseObject(text, null);
    if (!v)
        return null;
    const items = list => Array.isArray(list) ? list.filter(i => isObject(i) && i.name) : [];
    return { agentes: items(v.agentes), dev: items(v.dev) };
}

// tools: só os instalados, { comando: versão }; "" = instalado, mas sem versão legível.
function parseInfo(text) {
    const v = parseObject(text, {});
    const d = v.dotfiles;
    const k = v.disk;
    return {
        generation: numberOrNull(v.generation),
        packages: numberOrNull(v.packages),
        dotfiles: isObject(d) && typeof d.tag === "string" && d.tag ? { tag: d.tag, ahead: numberOrNull(d.ahead) || 0 } : null,
        disk: isObject(k) && numberOrNull(k.used) !== null && numberOrNull(k.total) ? { used: k.used, total: k.total } : null,
        tools: isObject(v.tools) ? v.tools : {}
    };
}

function parseState(text) {
    const v = parseObject(text, {});
    return { layout: v.layout === "vitrine" ? "vitrine" : "aquario", pet: v.pet === "gif" ? "gif" : "axolote" };
}

// Texto do /etc/os-release.
function parseOsRelease(text) {
    const field = name => {
        const m = text.match(new RegExp("^" + name + '="?([^"\\n]*)', "m"));
        return m ? m[1] : "";
    };
    const codename = field("VERSION_CODENAME");
    return { version: field("VERSION_ID"), codename: codename.charAt(0).toUpperCase() + codename.slice(1) };
}

// Item com comando só aparece instalado; sem comando (React, Prisma...), sempre.
function visibleItems(items, info) {
    return items.filter(i => !i.command || typeof info.tools[i.command] === "string").map(i => {
        const version = i.command ? info.tools[i.command] : "";
        return { name: i.name, icon: i.icon || "", tip: version ? i.name + " " + version : i.name };
    });
}

function dotfilesLabel(d) {
    if (!d)
        return "";
    return "dotfiles " + d.tag + (d.ahead > 0 ? " +" + d.ahead : "");
}

// Sem Intl: o motor de JS do QML não garante o pt-BR.
function formatCount(n) {
    return numberOrNull(n) === null ? "" : String(Math.round(n)).replace(/\B(?=(\d{3})+$)/g, ".");
}

function formatUptime(seconds) {
    if (numberOrNull(seconds) === null)
        return "";
    const min = Math.floor(seconds / 60);
    const h = Math.floor(min / 60);
    const d = Math.floor(h / 24);
    const parts = d > 0 ? [[d, "d"], [h % 24, "h"]] : [[h, "h"], [min % 60, "min"]];
    return parts.filter(p => p[0] > 0).map(p => p[0] + p[1]).join(" ") || "menos de 1min";
}

// disk: { used, total } em bytes.
function formatDisk(disk) {
    if (!disk || !disk.total)
        return "";
    const gb = b => formatCount(b / Math.pow(2, 30));
    return gb(disk.used) + " de " + gb(disk.total) + " GB";
}
