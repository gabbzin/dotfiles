.pragma library
// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/commandbar/ no build).
// Lógica da Command Bar (#11) que não depende de QML: consulta ao índice de arquivos,
// montagem dos resultados, "Abrir com" e favoritos. Testada com Node (tests/).
//
// Só `function` e `var` no topo do arquivo: o loader dos testes roda isto num vm e só enxerga
// declarações que viram propriedades do contexto.

var MIN_FILE_QUERY = 2;
var LIMIT_APPS = 5;
var LIMIT_WINDOWS = 5;
var LIMIT_FILES = 8;
var LIMIT_WINDOWS_EMPTY = 10;

var GROUP_ORDER = ["Favoritos", "Editores de código", "Arquivos", "Terminal", "Outros"];
var GROUP_NAMES = { editors: "Editores de código", files: "Arquivos", terminal: "Terminal", other: "Outros" };

var NAUTILUS = "org.gnome.Nautilus";
var KITTY_OPEN = "kitty-open";

// Tipos de arquivo de texto além de text/*: scripts e formatos de configuração e dados.
var TEXT_MIMES = [
    "application/x-shellscript", "application/json", "application/javascript", "application/xml",
    "application/x-yaml", "application/yaml", "application/toml", "application/x-desktop",
    "application/sql", "application/x-php", "application/x-perl", "application/x-ruby",
    "application/x-python", "application/x-nix", "application/x-lua"
];

// String literal SPARQL entre aspas duplas.
function sparqlString(s) {
    return '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n").replace(/\r/g, "\\r") + '"';
}

// Consulta ao localsearch pelo nome do arquivo (ou pasta), com o tipo MIME quando houver. O tipo é
// gravado numa segunda etapa (o extrator), que pode não ter passado pelo arquivo ainda: sem o
// OPTIONAL esses arquivos sumiriam da busca. Vazia quando o termo é curto demais.
function fileQuery(term, limit) {
    var t = term.trim().toLowerCase();
    if (t.length < MIN_FILE_QUERY)
        return "";
    var s = sparqlString(t);
    return "SELECT DISTINCT ?url ?mime WHERE { ?f a nfo:FileDataObject ; nie:url ?url ; nfo:fileName ?name . " +
        "OPTIONAL { ?f nie:interpretedAs ?ie . ?ie nie:mimeType ?mime } FILTER(CONTAINS(LCASE(?name), " + s + ")) } " +
        "ORDER BY DESC(STRSTARTS(LCASE(?name), " + s + ")) STRLEN(?url) LIMIT " + limit;
}

// Saída do `tinysparql query` (LC_ALL=C): linhas "  file:///caminho, tipo/mime". Sem tipo
// indexado, o tinysparql escreve "(null)": o tipo fica "" (o "Abrir com" pergunta ao gio).
function parseFileResults(stdout) {
    var out = [];
    var lines = stdout.split("\n");
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim();
        if (line.indexOf("file://") !== 0)
            continue;
        var sep = line.lastIndexOf(", ");
        if (sep < 0)
            continue;
        var mime = line.slice(sep + 2).trim();
        if (mime === "(null)")
            mime = "";
        var path;
        try {
            path = decodeURIComponent(line.slice("file://".length, sep));
        } catch (e) {
            continue;
        }
        var name = path.slice(path.lastIndexOf("/") + 1);
        out.push({ path: path, name: name, mime: mime, isDir: mime === "inode/directory" });
    }
    return out;
}

// Janelas cujo título + classe contém todas as palavras do termo (sem caixa), na ordem dada.
// Janela sem workspace fica fora: é uma que já fechou e ficou na lista do Quickshell (o Spotify
// deixa uma ao iniciar).
function matchWindows(windows, term, limit) {
    var words = term.toLowerCase().split(/\s+/).filter(function (w) { return w.length > 0; });
    var out = [];
    for (var i = 0; i < windows.length && out.length < limit; i++) {
        if (!windows[i].ws)
            continue;
        var hay = ((windows[i].title || "") + " " + (windows[i].cls || "")).toLowerCase();
        var ok = true;
        for (var j = 0; j < words.length; j++) {
            if (hay.indexOf(words[j]) < 0) {
                ok = false;
                break;
            }
        }
        if (ok)
            out.push(windows[i]);
    }
    return out;
}

function rowsFor(section, kind, items, limit) {
    return items.slice(0, limit).map(function (item) {
        return { section: section, kind: kind, item: item };
    });
}

// Linhas da lista de resultados. Campo vazio: só as janelas (alternador de janelas).
function assembleResults(text, apps, windows, files) {
    if (text.trim() === "")
        return rowsFor("Janelas", "window", windows, LIMIT_WINDOWS_EMPTY);
    return rowsFor("Apps", "app", apps, LIMIT_APPS)
        .concat(rowsFor("Janelas", "window", windows, LIMIT_WINDOWS))
        .concat(rowsFor("Arquivos", "file", files, LIMIT_FILES));
}

function stripDesktop(id) {
    return id.replace(/\.desktop$/, "");
}

// Saída do `gio mime <tipo>` com LC_ALL=C.
function parseGioMime(stdout) {
    var defaultId = null;
    var registered = [];
    var inRegistered = false;
    var lines = stdout.split("\n");
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i];
        var m = line.match(/^Default application for .*:\s*(\S+)\s*$/);
        if (m) {
            defaultId = stripDesktop(m[1]);
            continue;
        }
        if (/^Registered applications:/.test(line)) {
            inRegistered = true;
            continue;
        }
        if (/^\S/.test(line)) {
            inRegistered = false;
            continue;
        }
        if (inRegistered && line.trim() !== "")
            registered.push(stripDesktop(line.trim()));
    }
    return { defaultId: defaultId, registered: registered };
}

// Saída do comando do "Abrir com": "content-type: <tipo>" (do `gio info`) e, se houver tipo, a
// saída do `gio mime <tipo>`.
function parseOpenWithProbe(stdout) {
    var m = stdout.match(/^content-type: *(\S*)/m);
    var apps = parseGioMime(stdout);
    return { mime: m ? m[1] : "", defaultId: apps.defaultId, registered: apps.registered };
}

function isTextMime(mime) {
    return mime.indexOf("text/") === 0 || TEXT_MIMES.indexOf(mime) >= 0;
}

function groupOf(categories) {
    var has = function (c) { return categories.indexOf(c) >= 0; };
    if (has("TerminalEmulator"))
        return "terminal";
    if (has("FileManager"))
        return "files";
    if (has("TextEditor") || has("IDE") || has("Development"))
        return "editors";
    return "other";
}

// Linhas do "Abrir com" e a linha pré-selecionada.
// o: { isDir, mime, registered, defaultId, editors, favorites, categoriesOf(id) }
function openWithRows(o) {
    // Candidatos: registrados para o tipo + editores em arquivos de texto, sem duplicata.
    var candidates = [];
    var add = function (id) {
        if (candidates.indexOf(id) < 0)
            candidates.push(id);
    };
    o.registered.forEach(add);
    if (!o.isDir && isTextMime(o.mime))
        o.editors.forEach(add);
    // Numa pasta, "Terminal na pasta" já cobre o kitty-open.
    if (o.isDir)
        candidates = candidates.filter(function (id) { return id !== KITTY_OPEN; });
    // O padrão do sistema vem primeiro dentro do grupo dele.
    if (o.defaultId && candidates.indexOf(o.defaultId) >= 0)
        candidates = [o.defaultId].concat(candidates.filter(function (id) { return id !== o.defaultId; }));

    var groups = {};
    GROUP_ORDER.forEach(function (g) { groups[g] = []; });

    o.favorites.forEach(function (id) {
        if (candidates.indexOf(id) >= 0)
            groups["Favoritos"].push({ group: "Favoritos", kind: "app", appId: id });
    });
    candidates.forEach(function (id) {
        var g = id === KITTY_OPEN ? "Terminal" : GROUP_NAMES[groupOf(o.categoriesOf(id))];
        groups[g].push({ group: g, kind: "app", appId: id });
    });
    if (!o.isDir || candidates.indexOf(NAUTILUS) < 0)
        groups["Arquivos"].push({ group: "Arquivos", kind: "reveal" });
    groups["Terminal"].push({ group: "Terminal", kind: "terminalHere" });

    var rows = [];
    GROUP_ORDER.forEach(function (g) { rows = rows.concat(groups[g]); });

    // Pré-seleção: favorito; senão o padrão; nunca "Executar no terminal".
    var selected = 0;
    if (groups["Favoritos"].length === 0 && o.defaultId && o.defaultId !== KITTY_OPEN) {
        for (var i = 0; i < rows.length; i++) {
            if (rows[i].kind === "app" && rows[i].appId === o.defaultId) {
                selected = i;
                break;
            }
        }
    }
    return { rows: rows, selected: selected };
}

function labelFor(appId, name) {
    return appId === KITTY_OPEN ? "Executar no terminal" : name;
}

function toggleFavorite(favorites, appId) {
    return favorites.indexOf(appId) >= 0
        ? favorites.filter(function (id) { return id !== appId; })
        : favorites.concat([appId]);
}
