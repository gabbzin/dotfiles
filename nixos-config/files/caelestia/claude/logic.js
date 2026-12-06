.pragma library
// DIVERGÊNCIA NixOS (arquivo novo, copiado para services/claude/ no build).
// Lógica do Claude no shell: transforma os eventos dos hooks do Claude Code (claude-shell-hook ->
// IPC "claude") num estado por sessão e escolhe o GIF do estado mais urgente entre as sessões.
// Sem QML: testada com Node (tests/).
//
// Só `function` e `var` no topo do arquivo: o loader dos testes roda isto num vm e só enxerga
// declarações que viram propriedades do contexto.

// Estados, do mais urgente para o menos. "off" = nenhuma sessão aberta (o shell volta ao normal).
var STATES = ["attention", "error", "working", "reading", "searching", "compacting", "thinking", "celebrating", "greeting", "idle", "sleeping"];

// Estados passageiros: depois de N segundos a sessão volta a "idle" sozinha.
var TRANSIENT_SECONDS = { celebrating: 5, greeting: 3, error: 6 };

// Ferramentas que viram "reading" e "searching" no lugar de "working".
var READ_TOOLS = ["Read", "NotebookRead"];
var SEARCH_TOOLS = ["Grep", "Glob", "WebSearch", "WebFetch", "ToolSearch"];

// Sessão sem evento nenhum por esse tempo foi embora sem SessionEnd (terminal fechado, crash).
var STALE_MS = 6 * 60 * 60 * 1000;

// dock/bar: onde o Claude aparece. sleepMinutes: "idle" por esse tempo vira "sleeping".
// gifs: GIF de cada estado; estado sem GIF usa o do "idle" ("" no idle = não mostra nada).
var DEFAULTS = {
    dock: true,
    bar: true,
    sleepMinutes: 10,
    gifs: {
        idle: "~/gifs/clawd/idle.gif",
        thinking: "~/gifs/clawd/work_read.gif",
        working: "~/gifs/clawd/work.gif",
        reading: "~/gifs/clawd/work_read.gif",
        searching: "~/gifs/clawd/work_search.gif",
        attention: "~/gifs/clawd/attention.gif",
        celebrating: "~/gifs/clawd/celebrate.gif",
        greeting: "~/gifs/clawd/wave.gif",
        compacting: "~/gifs/clawd/dance.gif",
        error: "~/gifs/clawd/startled.gif",
        sleeping: "~/gifs/clawd/sleep.gif"
    }
};

// Config do claude.json. JSON inválido mantém a anterior (ou os padrões); campo com tipo errado cai
// no padrão. `gifs` é mesclado por estado: o arquivo só precisa trazer o que muda.
function parseConfig(text, previous) {
    var raw;
    try {
        raw = JSON.parse(text);
    } catch (e) {
        return { config: previous || DEFAULTS, error: "claude.json inválido: " + e.message };
    }
    if (raw === null || typeof raw !== "object" || Array.isArray(raw))
        return { config: previous || DEFAULTS, error: "claude.json inválido: não é um objeto" };

    var gifs = {};
    Object.keys(DEFAULTS.gifs).forEach(function (s) {
        gifs[s] = DEFAULTS.gifs[s];
    });
    if (raw.gifs !== null && typeof raw.gifs === "object" && !Array.isArray(raw.gifs)) {
        Object.keys(raw.gifs).forEach(function (s) {
            if (STATES.indexOf(s) >= 0 && typeof raw.gifs[s] === "string")
                gifs[s] = raw.gifs[s];
        });
    }
    return {
        config: {
            dock: typeof raw.dock === "boolean" ? raw.dock : DEFAULTS.dock,
            bar: typeof raw.bar === "boolean" ? raw.bar : DEFAULTS.bar,
            sleepMinutes: typeof raw.sleepMinutes === "number" && raw.sleepMinutes > 0 ? raw.sleepMinutes : DEFAULTS.sleepMinutes,
            gifs: gifs
        },
        error: ""
    };
}

// Estado que um evento de hook produz; null = o evento não muda o estado (ex.: SubagentStop).
function stateForEvent(event, tool, kind) {
    switch (event) {
    case "SessionStart":
        return "greeting";
    case "UserPromptSubmit":
    case "PostToolUse":
    case "PostToolUseFailure": // falha de ferramenta é rotina; o Claude segue pensando
        return "thinking";
    case "PreToolUse":
        if (READ_TOOLS.indexOf(tool) >= 0)
            return "reading";
        if (SEARCH_TOOLS.indexOf(tool) >= 0)
            return "searching";
        return "working";
    case "PermissionRequest":
        return "attention";
    case "Notification":
        // idle_prompt: o Claude terminou e está esperando há um tempo. Outros avisos não mudam nada.
        return kind === "permission_prompt" ? "attention" : kind === "idle_prompt" ? "sleeping" : null;
    case "PreCompact":
        return "compacting";
    case "Stop":
        return "celebrating";
    case "StopFailure":
        return "error";
    default:
        return null;
    }
}

function copy(sessions) {
    var out = {};
    Object.keys(sessions).forEach(function (id) {
        out[id] = sessions[id];
    });
    return out;
}

// Aplica um evento ({ event, session, tool, kind }) e devolve um objeto novo (o QML só reage a
// reatribuição). Sessão desconhecida é criada no primeiro evento: o shell pode ter reiniciado no meio.
function applyEvent(sessions, ev, now) {
    var id = ev.session || "?";
    var out = copy(sessions);
    if (ev.event === "SessionEnd") {
        delete out[id];
        return out;
    }
    var state = stateForEvent(ev.event, ev.tool || "", ev.kind || "");
    var prev = out[id];
    if (state === null) {
        // Não muda o estado, mas mostra que a sessão está viva (e a cria, se for nova).
        out[id] = prev ? { state: prev.state, since: prev.since, last: now } : { state: "idle", since: now, last: now };
        return out;
    }
    out[id] = { state: state, since: prev && prev.state === state ? prev.since : now, last: now };
    return out;
}

// Passagem do tempo: passageiros voltam a "idle", "idle" demorado dorme, sessão abandonada some.
// Sem mudança devolve o MESMO objeto, para o QML não refazer nada a cada segundo.
function tick(sessions, now, config) {
    var out = null;
    var sleepMs = (config && config.sleepMinutes ? config.sleepMinutes : DEFAULTS.sleepMinutes) * 60 * 1000;
    Object.keys(sessions).forEach(function (id) {
        var s = sessions[id];
        var next = s;
        if (now - s.last > STALE_MS)
            next = null;
        else if (TRANSIENT_SECONDS[s.state] && now - s.since >= TRANSIENT_SECONDS[s.state] * 1000)
            next = { state: "idle", since: now, last: s.last };
        else if (s.state === "idle" && now - s.since >= sleepMs)
            next = { state: "sleeping", since: now, last: s.last };
        if (next !== s) {
            out = out || copy(sessions);
            if (next)
                out[id] = next;
            else
                delete out[id];
        }
    });
    return out || sessions;
}

// Estado mostrado: o mais urgente entre as sessões; empate, o mais recente. Nenhuma sessão = "off".
function aggregate(sessions) {
    var best = null;
    Object.keys(sessions).forEach(function (id) {
        var s = sessions[id];
        var rank = STATES.indexOf(s.state);
        if (rank < 0)
            return;
        if (!best || rank < best.rank || (rank === best.rank && s.since > best.since))
            best = { rank: rank, since: s.since, state: s.state };
    });
    return best ? best.state : "off";
}

// GIF do estado ("" = não mostra). Estado sem GIF configurado usa o do "idle".
function gifFor(config, state) {
    if (state === "off")
        return "";
    var gifs = (config && config.gifs) || DEFAULTS.gifs;
    return gifs[state] || gifs.idle || "";
}

