.pragma library
// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/dock/ no build).
// Lógica da dock (#12) que não depende de QML: config (dock.json), itens (fixados + abertos),
// ação do clique e o bloqueio por tela cheia. Testada com Node (tests/).
//
// Só `function` e `var` no topo do arquivo: o loader dos testes roda isto num vm e só enxerga
// declarações que viram propriedades do contexto.

// logo: ícone do tema mostrado no começo da dock, só decorativo ("" esconde).
// gif: caminho do GIF do gato ("" = o bongocat do Caelestia).
var DEFAULTS = {
    logo: "nix-snowflake",
    pinned: ["brave-browser", "kitty", "code"],
    metrics: ["cpu", "memory", "cpuTemp"],
    cat: "music",
    gif: ""
};

var METRICS = ["cpu", "cpuTemp", "memory", "gpu", "gpuTemp", "storage"];
var CAT_MODES = ["music", "always", "off"];
var MAX_DOTS = 3;

function isStringArray(v) {
    return Array.isArray(v) && v.every(function (x) { return typeof x === "string"; });
}

// Config do dock.json. JSON inválido (ex.: no meio de uma edição, com o watchChanges) mantém a
// config anterior; sem anterior, os padrões. Campo ausente ou com tipo errado cai no padrão.
function parseConfig(text, previous) {
    var raw;
    try {
        raw = JSON.parse(text);
    } catch (e) {
        return { config: previous || DEFAULTS, error: "dock.json inválido: " + e.message };
    }
    if (raw === null || typeof raw !== "object" || Array.isArray(raw))
        return { config: previous || DEFAULTS, error: "dock.json inválido: não é um objeto" };

    var metrics = DEFAULTS.metrics;
    if (isStringArray(raw.metrics)) {
        metrics = [];
        raw.metrics.forEach(function (m) {
            if (METRICS.indexOf(m) >= 0 && metrics.indexOf(m) < 0)
                metrics.push(m);
        });
    }
    return {
        config: {
            logo: typeof raw.logo === "string" ? raw.logo : DEFAULTS.logo,
            pinned: isStringArray(raw.pinned) ? raw.pinned : DEFAULTS.pinned,
            metrics: metrics,
            cat: CAT_MODES.indexOf(raw.cat) >= 0 ? raw.cat : DEFAULTS.cat,
            gif: typeof raw.gif === "string" ? raw.gif : DEFAULTS.gif
        },
        error: ""
    };
}

// Itens da dock: fixados (que existem) na ordem da config, depois os abertos não fixados na ordem
// das janelas. Janelas do mesmo app viram um item; app sem .desktop usa a própria classe como id.
// Janela sem workspace fica fora (já fechou e ficou na lista do Quickshell, como a do Spotify).
// Sem títulos de propósito: o título muda o tempo todo (o spinner do terminal) e cada mudança
// recriaria os ícones da dock. A miniatura lê o título direto da janela.
function buildItems(pinned, windows, focusedAddress, appIdOf, hasEntry) {
    var items = [];
    var byId = {};
    var add = function (id, isPinned) {
        var item = { appId: id, pinned: isPinned, windows: [], focused: false };
        byId[id] = item;
        items.push(item);
        return item;
    };
    pinned.forEach(function (id) {
        if (!byId[id] && hasEntry(id))
            add(id, true);
    });
    windows.forEach(function (w) {
        if (!w.ws)
            return;
        var id = appIdOf(w.cls) || w.cls;
        var item = byId[id] || add(id, false);
        item.windows.push({ address: w.address });
        if (w.address === focusedAddress)
            item.focused = true;
    });
    return items;
}

function clickAction(item) {
    var n = item.windows.length;
    return n === 0 ? "launch" : n === 1 ? "focus" : "previews";
}

function dotCount(item) {
    return Math.min(item.windows.length, MAX_DOTS);
}

// Tela cheia de verdade (estado interno 2: jogo, vídeo) no workspace visível bloqueia a dock.
// Janela maximizada (estado 1) não.
function revealBlocked(windows, wsName) {
    return windows.some(function (w) { return w.ws === wsName && w.fullscreen === 2; });
}

// Preenchimento do anel de uma métrica (0 a 1): porcentagens como vêm, temperaturas sobre 100 °C.
function metricRatio(id, v) {
    if (isNaN(v))
        return 0;
    var r = id === "cpuTemp" || id === "gpuTemp" ? v / 100 : v;
    return Math.max(0, Math.min(1, r));
}

function formatPercent(v) {
    return isNaN(v) ? "–" : Math.round(v * 100) + "%";
}
