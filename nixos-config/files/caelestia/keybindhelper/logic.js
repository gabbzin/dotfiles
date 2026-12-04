.pragma library
// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/keybindhelper/ no build).
// Lógica do helper de atalhos (#53) que não depende de QML: transforma o `hyprctl binds -j` em
// linhas agrupadas por categoria, com as teclas já em nomes amigáveis, e filtra.
// Testada com Node (tests/).
//
// Só `function` e `var` no topo do arquivo: o loader dos testes roda isto num vm e só enxerga
// declarações que viram propriedades do contexto.

// A descrição de cada atalho é "Categoria: texto" (create_bind no keybinds.lua).
var CATEGORY_ORDER = ["Janelas", "Colunas", "Workspaces", "Apps", "Shell", "Captura", "Mídia", "Sistema"];
var NO_CATEGORY = "Outros";

// Bitmask de modificadores do Hyprland, na ordem em que aparecem.
var MODIFIERS = [[64, "Super"], [4, "Ctrl"], [8, "Alt"], [1, "Shift"]];

var KEY_NAMES = {
    left: "←", right: "→", up: "↑", down: "↓",
    bracketleft: "[", bracketright: "]", apostrophe: "'", grave: "`",
    minus: "-", equal: "=", comma: ",", period: ".", slash: "/", backslash: "\\",
    semicolon: ";", space: "Espaço", return: "Enter", escape: "Esc", tab: "Tab",
    delete: "Del", backspace: "⌫", print: "PrtSc", page_up: "PgUp", page_down: "PgDn",
    mouse_down: "Rolar ↓", mouse_up: "Rolar ↑",
    "mouse:272": "Clique", "mouse:273": "Clique direito", "mouse:274": "Clique do meio"
};

// As teclinhas de um atalho, ex.: keyLabel(65, "bracketleft") → ["Super", "Shift", "["].
function keyLabel(modmask, key) {
    var keys = [];
    for (var i = 0; i < MODIFIERS.length; i++)
        if (modmask & MODIFIERS[i][0])
            keys.push(MODIFIERS[i][1]);
    var name = KEY_NAMES[String(key).toLowerCase()];
    keys.push(name !== undefined ? name : (String(key).length === 1 ? String(key).toUpperCase() : String(key)));
    return keys;
}

function categoryRank(category) {
    var i = CATEGORY_ORDER.indexOf(category);
    return i === -1 ? CATEGORY_ORDER.length : i;
}

// Linhas { category, text, combos } a partir do JSON do `hyprctl binds -j`. Atalhos sem descrição
// ficam de fora; atalhos com a mesma descrição viram uma linha com todas as combinações.
// Texto inválido devolve [] (o painel mostra a mensagem de erro).
function parseBinds(text) {
    var binds;
    try {
        binds = JSON.parse(text);
    } catch (e) {
        return [];
    }
    if (!Array.isArray(binds))
        return [];

    var rows = [];
    var byDescription = {};
    for (var i = 0; i < binds.length; i++) {
        var b = binds[i];
        var description = b && typeof b.description === "string" ? b.description.trim() : "";
        if (!description)
            continue;
        var combo = keyLabel(b.modmask || 0, b.key || "");
        if (byDescription[description]) {
            byDescription[description].combos.push(combo);
            continue;
        }
        var sep = description.indexOf(": ");
        var row = {
            category: sep > 0 ? description.slice(0, sep) : NO_CATEGORY,
            text: sep > 0 ? description.slice(sep + 2) : description,
            combos: [combo],
            order: rows.length
        };
        byDescription[description] = row;
        rows.push(row);
    }

    rows.sort(function (a, b) {
        var ra = categoryRank(a.category), rb = categoryRank(b.category);
        if (ra !== rb)
            return ra - rb;
        if (a.category !== b.category)
            return a.category < b.category ? -1 : 1;
        return a.order - b.order;
    });
    return rows.map(function (r) {
        return { category: r.category, text: r.text, combos: r.combos };
    });
}

// O texto é uma lista do `hyprctl binds -j`? Separa "não deu para ler" (mensagem de erro no
// painel) de "leu, mas nenhum atalho tem descrição".
function isBindList(text) {
    try {
        return Array.isArray(JSON.parse(text));
    } catch (e) {
        return false;
    }
}

// As combinações que a linha mostra. Uma sequência numerada (mesmos modificadores, tecla de um
// dígito: os 10 workspaces) vira "primeira … última"; qualquer outra linha mostra todas, porque
// a do meio costuma ser a ação oposta (ex.: Super + = na largura da coluna).
function shownCombos(combos) {
    var numbered = combos.length > 2 && combos.every(function (c) {
        return c.length === combos[0].length && /^[0-9]$/.test(c[c.length - 1])
            && c.slice(0, -1).join(" ") === combos[0].slice(0, -1).join(" ");
    });
    return numbered
        ? { collapsed: true, combos: [combos[0], combos[combos.length - 1]] }
        : { collapsed: false, combos: combos };
}

function normalize(s) {
    return String(s).normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
}

// Filtra pela categoria, pela descrição e pelas teclas, sem acento e sem caixa.
function filterRows(rows, query) {
    var q = normalize(query || "").trim();
    if (!q)
        return rows;
    return rows.filter(function (r) {
        var keys = r.combos.map(function (c) { return c.join(" "); }).join(" ");
        return normalize(r.category + " " + r.text + " " + keys).indexOf(q) !== -1;
    });
}
