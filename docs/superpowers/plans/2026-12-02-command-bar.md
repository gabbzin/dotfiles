# #11 Command Bar — Plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Barra de comando no centro da tela (Super + Space, nas duas variantes) que acha apps, janelas e arquivos num campo só, com um "Abrir com" para arquivos e pastas.

**Architecture:** Um módulo QML próprio (`CommandBar.qml`) no padrão do `IdePicker`, copiado no build para `modules/commandbar/`. Toda a lógica que não depende de QML (consulta ao índice, parse do `gio mime`, montagem das listas, favoritos) fica num `logic.js` (`.pragma library`) testado com Node. Abrir um `.desktop` com um caminho é um script pequeno (`command-bar-open`, `gio launch`), testado com bash.

**Tech Stack:** Quickshell/QML (Caelestia), JavaScript (QML `.pragma library`, testes com `node --test`), bash, NixOS/home-manager, Hyprland em Lua, localsearch/tinysparql 3.12, GLib 2.90 (`gio`).

**Spec:** `docs/superpowers/specs/2026-12-02-command-bar-design.md`

## Global Constraints

- Branch `feat/11-command-bar` (já criada a partir da `epic/nava` com a #14). PR para `epic/nava` (Squash), título `feat(caelestia): #11 command bar`, corpo com `Closes #11`.
- Commits em Conventional Commits, português, terminando com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` e `Claude-Session: https://claude.ai/code/session_01R64C9urXpAMkQLsvtLP7m7`.
- Arquivos novos do shell começam com `// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/commandbar/ no build).` (no `.sh`, `#` no lugar de `//`).
- Visual do Nava: `NavaAnim` (280 ms, `[0.2, 0.8, 0.2, 1, 1, 1]`), tokens `Tokens.*`/`Colours.*`, `StyledRect`, `StyledText`, `MaterialIcon`, como o `ControlCenter.qml` e o `IdePicker.qml`.
- O launcher do Super não muda. `>wallpaper`, `>scheme` e `>variant` não aparecem na Command Bar.
- Flake só enxerga arquivo versionado: antes de qualquer `nix build`/`nix eval` com arquivo novo, `git add` nele.
- `W=~/dotfiles/.superpowers/sdd/2026-12-02-command-bar` (workspace do plano, ignorado pelo git) para logs, screenshots e o shell de teste.
- **Laço de teste do QML sem sudo** (Tasks 3 e 4): `nix build ~/dotfiles/nixos-config#nixosConfigurations.nixos.config.home-manager.users.gab.programs.caelestia.package -o $W/shell`, depois `systemctl --user stop caelestia` e `QS_ICON_THEME=Papirus-Dark QT_QPA_PLATFORM=wayland $W/shell/bin/caelestia-shell > $W/shell.log 2>&1` em segundo plano. Abrir: `caelestia shell commandBar toggle`. Teclado: `nix run nixpkgs#wtype -- "texto"`, `nix run nixpkgs#wtype -- -k Return`, `nix run nixpkgs#wtype -- -M ctrl -k f -m ctrl`. Ver: `grim $W/<nome>.png` e ler a imagem. Ao terminar: matar o shell de teste e `systemctl --user start caelestia`.

## Review Focus

1. **Digitar rápido**: um resultado de arquivo atrasado (de "dot") não pode sobrescrever o do termo atual ("dotfiles"). Coberto na Task 3, Step 6 (digitação caractere a caractere + screenshot).
2. **Aspas, barra invertida e quebra de linha na busca** não podem quebrar a consulta SPARQL nem injetar nada. Coberto por `fileQuery escapes quotes and backslashes` (Task 1) e Task 3, Step 6 (`a"b\c` sem erro no log).
3. **Caminhos com espaço, acento e vírgula** abrem o arquivo certo. Coberto por `parseFileResults decodes paths` (Task 1).
4. **Enter, Enter num `.sh` sem favorito não executa o script.** Coberto por `openWithRows never preselects kitty-open` (Task 1).
5. **localsearch fora do ar ou consulta com erro**: a barra continua achando apps e janelas, sem travar. Coberto na Task 3 (saída ≠ 0 do `tinysparql` → zero arquivos) e Step 6 (busca com o serviço parado).

---

### Task 1: Lógica pura (`logic.js`) com testes

**Files:**
- Create: `nixos-config/files/caelestia/commandbar/logic.js`
- Create: `nixos-config/files/caelestia/commandbar/tests/load-logic.mjs`
- Create: `nixos-config/files/caelestia/commandbar/tests/logic.test.mjs`
- Add to commit: `docs/superpowers/specs/2026-12-02-command-bar-design.md`, `docs/superpowers/plans/2026-12-02-command-bar.md`

**Interfaces:**
- Produces (todas são `function` no topo do arquivo; constantes com `var`, nunca `const`/`let` no topo, para o loader do Node enxergar):
  - `fileQuery(term: string, limit: int): string`: SPARQL para `tinysparql query --dbus-service org.freedesktop.LocalSearch3`; `""` se `term.trim().length < 2`.
  - `parseFileResults(stdout: string): [{path, name, mime, isDir}]`
  - `matchWindows(windows: [{address, title, cls}], term: string, limit: int): [{address, title, cls}]`
  - `assembleResults(text: string, apps: [any], windows: [any], files: [any]): [{section, kind, item}]`, `kind` ∈ `"app" | "window" | "file"`, `section` ∈ `"Apps" | "Janelas" | "Arquivos"`
  - `parseGioMime(stdout: string): {defaultId: string|null, registered: [string]}` (ids sem `.desktop`)
  - `isTextMime(mime: string): bool`
  - `groupOf(categories: [string]): "editors" | "files" | "terminal" | "other"`
  - `openWithRows(o: {isDir, mime, registered, defaultId, editors, favorites, categoriesOf}): {rows: [{group, kind, appId?}], selected: int}`, `kind` ∈ `"app" | "reveal" | "terminalHere"`
  - `labelFor(appId: string, name: string): string`
  - `toggleFavorite(favorites: [string], appId: string): [string]`

- [ ] **Step 1: Escrever o loader e os testes**

`tests/load-logic.mjs`: lê `../logic.js`, remove a linha `.pragma library`, roda num `vm.createContext({})` e exporta `loadLogic()` (o contexto) e `plain(x) = JSON.parse(JSON.stringify(x))` (arrays de outro realm não passam no `deepStrictEqual`).

`tests/logic.test.mjs` (`node:test`, `node:assert/strict`; compare sempre `plain(resultado)`):

```js
test("fileQuery is empty below 2 chars", () => {
  assert.equal(L.fileQuery(" x ", 8), "");
});
test("fileQuery filters by lowercased name, orders prefix first, limits", () => {
  const q = L.fileQuery("DotF", 8);
  assert.match(q, /CONTAINS\(LCASE\(\?name\), "dotf"\)/);
  assert.match(q, /ORDER BY DESC\(STRSTARTS\(LCASE\(\?name\), "dotf"\)\) STRLEN\(\?url\)/);
  assert.match(q, /LIMIT 8$/);
});
test("fileQuery escapes quotes and backslashes", () => {
  const q = L.fileQuery('a"b\\c\nd', 8);
  assert.ok(q.includes('"a\\"b\\\\c\\nd"'));
});
test("parseFileResults decodes paths", () => {
  const out = 'Results:\n  file:///home/gab/dotfiles, inode/directory\n  file:///home/gab/Meus%20Docs/rel%C3%B3rio,%20v2.md, text/markdown\n';
  assert.deepEqual(plain(L.parseFileResults(out)), [
    { path: "/home/gab/dotfiles", name: "dotfiles", mime: "inode/directory", isDir: true },
    { path: "/home/gab/Meus Docs/relório, v2.md", name: "relório, v2.md", mime: "text/markdown", isDir: false },
  ]);
});
test("parseFileResults ignores noise and empty output", () => {
  assert.deepEqual(plain(L.parseFileResults("")), []);
  assert.deepEqual(plain(L.parseFileResults("Resultados:\n")), []);
});
test("matchWindows matches title and class, all words, keeps order, limits", () => {
  const w = [
    { address: "1", title: "dotfiles — Visual Studio Code", cls: "code" },
    { address: "2", title: "~", cls: "kitty" },
    { address: "3", title: "nixos-config", cls: "kitty" },
  ];
  assert.deepEqual(plain(L.matchWindows(w, "KITTY", 5)).map(x => x.address), ["2", "3"]);
  assert.deepEqual(plain(L.matchWindows(w, "kitty nix", 5)).map(x => x.address), ["3"]);
  assert.deepEqual(plain(L.matchWindows(w, "", 2)).map(x => x.address), ["1", "2"]);
});
test("assembleResults: empty text lists windows only (up to 10)", () => {
  const ws = Array.from({ length: 12 }, (_, i) => ({ address: String(i) }));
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
const cats = { code: ["Development", "IDE"], cursor: ["Development"], "antigravity-ide": ["Development"], "dev.zed.Zed": ["TextEditor"], nvim: ["Utility", "TextEditor"], vim: ["Utility", "TextEditor"], "org.gnome.Nautilus": ["FileManager"], "kitty-open": [], "brave-browser": ["WebBrowser"], "com.brave.Browser": ["WebBrowser"] };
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
```

Regras que os testes fixam (o implementador segue): grupos na ordem Favoritos → Editores de código → Arquivos → Terminal → Outros; um grupo vazio não gera linha. Favoritos só lista favoritos que estão entre os candidatos e o app continua também no grupo dele. Candidatos = registrados + (se `!isDir && isTextMime`) os `editors` que faltam, na ordem dada, sem duplicata. `kitty-open` vai sempre para Terminal e some quando `isDir` (o "Terminal na pasta" cobre). `reveal` entra em todo arquivo e em pasta só se `org.gnome.Nautilus` não estiver registrado; `terminalHere` entra sempre. Pré-seleção: primeira linha de Favoritos; senão a linha do `defaultId` (que é a primeira do grupo dela); senão 0. Nunca a linha `kitty-open`: nesse caso, 0.

- [ ] **Step 2: Rodar e ver falhar**

Run: `cd ~/dotfiles/nixos-config/files/caelestia/commandbar && node --test tests/` (sem `node` no PATH: `nix shell nixpkgs#nodejs -c node --test tests/`)
Expected: FAIL (o `logic.js` não existe).

- [ ] **Step 3: Implementar o `logic.js`**

Primeira linha `.pragma library`, depois o cabeçalho de DIVERGÊNCIA. A consulta usa exatamente o padrão já testado na máquina:
`SELECT ?url ?mime WHERE { ?f a nfo:FileDataObject ; nie:url ?url ; nfo:fileName ?name ; nie:interpretedAs ?ie . ?ie nie:mimeType ?mime . FILTER(CONTAINS(LCASE(?name), "<t>")) } ORDER BY DESC(STRSTARTS(LCASE(?name), "<t>")) STRLEN(?url) LIMIT <n>`.
`parseFileResults` aceita só linhas que, sem o recuo, começam com `file://`; separa no **último** `", "`; `decodeURIComponent` no caminho.

- [ ] **Step 4: Rodar e ver passar** (mesmo comando). Expected: todos os testes `ok`, `# fail 0`.

- [ ] **Step 5: Commit**

```bash
cd ~/dotfiles && git add nixos-config/files/caelestia/commandbar docs/superpowers/specs/2026-12-02-command-bar-design.md docs/superpowers/plans/2026-12-02-command-bar.md
git commit -m "feat(caelestia): #11 lógica da command bar com testes"   # + linhas de atribuição
```

---

### Task 2: Abrir um arquivo com um app (`command-bar-open`) e apps de terminal

**Files:**
- Create: `nixos-config/files/caelestia/commandbar/command-bar-open.sh`
- Create: `nixos-config/files/caelestia/commandbar/tests/command-bar-open.test.sh`
- Modify: `nixos-config/home/gab/caelestia.nix` (pacote `commandBarOpen` com `pkgs.writeShellApplication`, `runtimeInputs = [ pkgs.glib ]`, `text = builtins.readFile ../../files/caelestia/commandbar/command-bar-open.sh`; entra no `home.packages` da linha ~368)
- Modify: `nixos-config/home/gab/files.nix` (`pkgs.xdg-terminal-exec` no `home.packages`; `xdg.configFile."xdg-terminals.list".text = "kitty.desktop\n";`, com comentário: o GLib 2.90 só conhece `xdg-terminal-exec`/`gnome-terminal` para abrir apps `Terminal=true` como nvim e vim)

**Interfaces:**
- Produces: comando `command-bar-open <app-id> <caminho>` (app-id sem `.desktop`). Procura `<app-id>.desktop` em `${XDG_DATA_HOME:-$HOME/.local/share}/applications` e depois em cada `<dir>/applications` de `$XDG_DATA_DIRS`, nessa ordem; no primeiro achado, `exec gio launch <arquivo.desktop> <caminho>`. Não achou: mensagem no stderr e saída 1.

- [ ] **Step 1: Escrever o teste** (`command-bar-open.test.sh`, bash puro): cria diretórios temporários, põe um `gio` falso no `PATH` que grava `"$@"` num arquivo, e roda o script com `bash`. Casos:
  - `prefers XDG_DATA_HOME`: o mesmo `foo.desktop` em `$XDG_DATA_HOME/applications` e em `$XDG_DATA_DIRS`; o `gio` recebe `launch $XDG_DATA_HOME/applications/foo.desktop /tmp/a b.txt` (caminho com espaço chega como um argumento só).
  - `searches XDG_DATA_DIRS in order`: `XDG_DATA_DIRS=$d1:$d2`, só `$d2/applications/bar.desktop` existe → é ele.
  - `missing app exits 1`: `nope` → saída 1, `gio` não chamado.
  Termina com `exit` ≠ 0 se algum caso falhar, imprimindo `PASS`/`FAIL <caso>`.

- [ ] **Step 2: Rodar e ver falhar.** Run: `bash ~/dotfiles/nixos-config/files/caelestia/commandbar/tests/command-bar-open.test.sh`. Expected: FAIL (script não existe).

- [ ] **Step 3: Implementar** o script e a parte Nix (o `writeShellApplication` roda o shellcheck: o script tem que passar).

- [ ] **Step 4: Verificar**

```bash
bash ~/dotfiles/nixos-config/files/caelestia/commandbar/tests/command-bar-open.test.sh   # 3 PASS
cd ~/dotfiles && git add -A nixos-config && cd nixos-config
H=.#nixosConfigurations.nixos.config.home-manager.users.gab
nix eval --json $H.home.packages --apply 'ps: builtins.filter (n: n == "command-bar-open" || n == "xdg-terminal-exec") (map (p: p.pname or p.name or "") ps)'
nix eval --raw "$H"'.xdg.configFile."xdg-terminals.list".text'
nixos-rebuild build --flake . && rm result
```
Expected: `["command-bar-open","xdg-terminal-exec"]` (em qualquer ordem), `kitty.desktop`, build ok.

- [ ] **Step 5: Commit** `feat(caelestia): #11 abrir arquivo com um app escolhido`.

---

### Task 3: A barra (resultados, teclado, atalho)

**Files:**
- Create: `nixos-config/files/caelestia/commandbar/CommandBar.qml`
- Modify: `nixos-config/home/gab/caelestia.nix` (depois do bloco do IdePicker: `mkdir -p modules/commandbar`, copiar `CommandBar.qml` e `logic.js`; `substituteInPlace shell.qml` trocando `'import qs.modules.idepicker'` por ele + `import qs.modules.commandbar`, e `'    IdePicker {}'` por ele + `CommandBar {}`)
- Modify: `nixos-config/files/hypr/variables.lua` (`kbCommandBar = "SUPER + SPACE",` depois do `kbIdePicker`, com comentário)
- Modify: `nixos-config/files/hypr/hyprland/keybinds.lua` (`create_bind(vars.kbCommandBar, hl.dsp.global("caelestia:commandBar"))` depois do bind do IdePicker)
- Modify: `nixos-config/files/hypr/variants/default.lua` (`hl.layer_rule({ match = { namespace = "caelestia-commandbar" }, blur = true, ignore_alpha = 0.3, no_anim = true })` depois da regra do IdePicker; o Nava herda pelo `base.apply`)

**Interfaces:**
- Consumes: `logic.js` (Task 1) via `import "logic.js" as Logic`; o comando `command-bar-open` (Task 2) só na Task 4.
- Produces (para a Task 4): no `Scope` raiz, `property string page` (`""` = resultados, `"openwith"`), `property var target` (o item de arquivo `{path, name, mime, isDir}` do "Abrir com"), `function close(): void`, e a função `openFile(item)` que a Task 4 substitui.

- [ ] **Step 1: Escrever as checagens que falham** (`$W/t3.sh`):
  - Lua: `grep -c 'kbCommandBar *= "SUPER + SPACE"' files/hypr/variables.lua` = 1; `grep -c 'caelestia:commandBar' files/hypr/hyprland/keybinds.lua` = 1; `grep -c 'caelestia-commandbar' files/hypr/variants/default.lua` = 1.
  - pacote do shell construído (`$W/shell`): `grep -c 'CommandBar {}' $W/shell/share/caelestia-shell/shell.qml` = 1 e `test -f $W/shell/share/caelestia-shell/modules/commandbar/logic.js` (confirme o caminho real com `find $W/shell -name shell.qml`).
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar o `CommandBar.qml` e a ligação Nix/Lua.**
  - Janela: `StyledWindow { name: "commandbar" }` (namespace `caelestia-commandbar`), no monitor com foco (como `IdePicker.toggle()`), `WlrLayer.Overlay`, `WlrKeyboardFocus.Exclusive` aberta e `None` fechada, `HyprlandFocusGrab` (clique fora fecha), `CustomShortcut { name: "commandBar" }`, `IpcHandler { target: "commandBar"; function toggle() }`. Janela de altura fixa e transparente com `mask` no painel; o painel anima `implicitHeight`/`opacity`/`y` com `NavaAnim`, como o `ControlCenter`. Centralizado na horizontal, topo do painel a `Math.round(screen.height / 5)`; largura `Tokens.sizes.launcher.itemWidth + padding * 2`.
  - Campo: o `SearchBar` do launcher, com foco ao abrir; fechar limpa o texto e volta `page` para `""`.
  - Resultados: `ListView` com `section.property: "section"` e cabeçalhos no estilo do mockup B; modelo = `Logic.assembleResults(text, apps, windows, files)`. Apps = `Apps.search(text)` (de `qs.modules.launcher.services`). Janelas = `Logic.matchWindows(Hypr.toplevels.values.map(t => ({ address: t.address, title: t.title, cls: t.lastIpcObject?.class ?? "" })), text, 5)` (vazio: limite 10, quem corta é o `assembleResults`). Arquivos: `Timer` de 150 ms reiniciado a cada tecla; ao disparar, se `Logic.fileQuery(text, 8)` ≠ `""`, roda um `Process` `["tinysparql", "query", "--dbus-service", "org.freedesktop.LocalSearch3", query]` com `environment: ({ LC_ALL: "C" })`, guardando o termo da consulta; ao terminar, só aplica `Logic.parseFileResults` se o termo ainda for o atual, e saída ≠ 0 vira `[]`. Termo com menos de 2 caracteres zera os arquivos na hora.
  - Prefixo `GlobalConfig.launcher.actionPrefix` (`>`): lista `Actions.query(text)` sem as ações `command[0] === "autocomplete"` cujo `command[1] !== "calc"`. Enter numa ação: `autocomplete calc` troca o texto para `>calc `; `setMode` → `Colours.setMode(command[1])` e fecha; o resto → `SessionManager.exec(command)` ou `Quickshell.execDetached(command)` e fecha. `>calc <expr>`: uma linha com o resultado do `Qalculator` (`evalAsync` ao mudar a expressão, como no `CalcItem`); Enter copia (`wl-copy`, `Qalculator.rawResult`) e fecha.
  - Teclado: ↑/↓ e Tab/Shift+Tab andam por todas as linhas (atravessando seções). Enter: app → `Apps.launch(entry)`; janela → `Hypr.dispatch(Hypr.usingLua ? \`hl.dsp.focus({ window = "address:0x${address}" })\` : \`focuswindow address:0x${address}\`)`; arquivo → `openFile(item)`, que nesta task faz `gio open <path>` (a Task 4 troca pelo "Abrir com"); depois fecha. Ctrl+Enter num arquivo: `["nautilus", "--select", path]` e fecha. Esc fecha.
  - Ícones: app `Quickshell.iconPath(entry.icon, "image-missing")`; janela pelo `Icons` do Caelestia a partir da classe; arquivo `folder` / `description` (`MaterialIcon`).
  - Rodapé com as dicas do contexto: `Enter abrir · Ctrl+Enter mostrar na pasta · Esc fechar`.
- [ ] **Step 4: Rodar as checagens do Step 1 e ver passar** (depois de `git add -A nixos-config` e do `nix build` do shell).
- [ ] **Step 5: Subir o shell de teste** (laço das Global Constraints) e checar o log: `grep -iE "commandbar|logic\.js" $W/shell.log` vazio de `error`/`warn`.
- [ ] **Step 6: Aceite com teclado e screenshot** (abrir com `caelestia shell commandBar toggle` antes de cada caso):
  1. Campo vazio → `grim $W/t3-vazio.png`: só a seção Janelas, com as janelas abertas.
  2. `wtype -- "kitty"` → `t3-kitty.png`: Apps com o kitty e Janelas com as do kitty.
  3. Digitar `d`,`o`,`t`,`f`,`i`,`l`,`e`,`s` um por vez (`wtype -d 30 -- dotfiles`) → `t3-dotfiles.png`: Arquivos com a pasta `~/dotfiles` (Review Focus 1).
  4. `wtype -- 'a"b\c'` → log sem erro de SPARQL; Arquivos vazio (Review Focus 2).
  5. `>calc 2+2` → linha com `4`; Enter → `wl-paste` imprime `4`.
  6. `kitty` + ↓ até uma janela + Enter → `hyprctl activewindow -j` mostra essa janela.
  7. `systemctl --user stop localsearch-3` e buscar `kitty` → apps e janelas aparecem, sem travar (Review Focus 5); depois `systemctl --user start localsearch-3`.
  8. Esc fecha (`grim` sem a barra).
  Encerrar o shell de teste e `systemctl --user start caelestia`.
- [ ] **Step 7: Commit** `feat(caelestia): #11 command bar com apps, janelas e arquivos`.

---

### Task 4: "Abrir com" e favoritos

**Files:**
- Modify: `nixos-config/files/caelestia/commandbar/CommandBar.qml`

**Interfaces:**
- Consumes: `page`, `target`, `close()`, `openFile(item)` (Task 3); `Logic.parseGioMime`, `Logic.openWithRows`, `Logic.labelFor`, `Logic.toggleFavorite`, `Logic.groupOf` (Task 1); `command-bar-open` (Task 2).
- Produces: arquivo de estado `~/.local/state/caelestia/command-bar.json` = `{"favorites": ["<app-id>", ...]}`.

- [ ] **Step 1: Escrever a checagem que falha** (`$W/t4.sh`): `grep -c 'command-bar.json' files/caelestia/commandbar/CommandBar.qml` ≥ 1 e `grep -c 'openWithRows' ...` ≥ 1; e o aceite do Step 4 como roteiro.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
  - `openFile(item)`: `target = item`, `page = "openwith"`, roda `["gio", "mime", item.mime]` com `LC_ALL=C`; com a saída, `Logic.openWithRows({ isDir, mime, registered, defaultId, editors, favorites, categoriesOf })`. `editors` = ids (sem `.desktop`) de `DesktopEntries.applications.values` com `!noDisplay` e `Logic.groupOf(categories) === "editors"`. `categoriesOf(id)` = `DesktopEntries.byId(id)?.categories ?? []`.
  - Página "Abrir com" no lugar da lista, com fade (200 ms, como as páginas do Control Center): cabeçalho com `arrow_back`, o nome e `Pasta · <caminho curto>` ou `<mime> · <caminho curto>` (`Paths.shortenHome`); linhas agrupadas com cabeçalhos; ícone e nome do `.desktop` (`Logic.labelFor(id, entry.name)`), `Mostrar no Nautilus` (ícone `folder_open`) e `Terminal na pasta` (`terminal`); estrela nas linhas de apps favoritos. Linha pré-selecionada = `selected`.
  - Enter: app → `Quickshell.execDetached(["command-bar-open", appId, path])`; `reveal` → `["nautilus", "--select", path]` (arquivo) ou `["nautilus", path]` (pasta); `terminalHere` → `Quickshell.execDetached({ command: GlobalConfig.general.apps.terminal, workingDirectory: isDir ? path : <pasta do arquivo> })`. Depois fecha.
  - Ctrl+F numa linha de app: `Logic.toggleFavorite`, grava o JSON (`FileView` com `setText`; o arquivo pode não existir: lista vazia), recalcula as linhas e mantém a seleção no mesmo app.
  - Esc ou ← voltam para os resultados com o texto e a seleção intactos. Esc nos resultados continua fechando.
  - Rodapé no "Abrir com": `Enter abrir · Ctrl+F favoritar · ←/Esc voltar`.
- [ ] **Step 4: Aceite** (shell de teste, como na Task 3):
  1. `CONTRIBUTING` + Enter no `~/dotfiles/CONTRIBUTING.md` → `t4-md.png`: Editores de código, Arquivos (Mostrar no Nautilus) e Terminal (Terminal na pasta), pré-seleção no padrão.
  2. Ctrl+F no VS Code → `cat ~/.local/state/caelestia/command-bar.json` = `{"favorites":["code"]}`; `t4-fav.png` com Favoritos no topo e a estrela.
  3. Esc → voltou aos resultados com `CONTRIBUTING` no campo; Esc de novo fecha.
  4. `dotfiles` + Enter na pasta → Favoritos: VS Code; Arquivos: Nautilus; sem "Executar no terminal".
  5. Um `.sh` qualquer da home + Enter → a pré-seleção não é "Executar no terminal" (Review Focus 4).
  6. Enter no VS Code (num `.md` de teste em `$W`) → abre no VS Code; "Terminal na pasta" abre o kitty naquela pasta (`hyprctl activewindow -j`); nvim pela lista abre dentro do kitty (o `xdg-terminal-exec` da Task 2).
  Encerrar o shell de teste, `systemctl --user start caelestia` e apagar o `command-bar.json` de teste se o Gabriel não quiser manter.
- [ ] **Step 5: Commit** `feat(caelestia): #11 abrir com e favoritos na command bar`.

---

### Task 5: Aplicar, aceitar e abrir o PR

- [ ] **Step 1:** `nixos-rebuild build --flake ~/dotfiles/nixos-config` ok; pedir o `up` ao Gabriel (ou rodar com a digital dele, avisando antes).
- [ ] **Step 2:** Depois do `up`: o serviço `caelestia` reiniciou sem erro da Command Bar no `journalctl --user -u caelestia -b`; `hyprctl binds -j` mostra o Super + Space com `caelestia:commandBar`.
- [ ] **Step 3:** Pedir ao Gabriel o teste real com Super + Space nas duas variantes (`ui-variant default` / `ui-variant nava`), e confirmar que o launcher do Super continua igual.
- [ ] **Step 4:** Push e `gh pr create --base epic/nava --title "feat(caelestia): #11 command bar"` com corpo em português (o que entrou, como testar, `Closes #11`, a nota do `xdg-terminal-exec`) e a linha de atribuição. Não mergear sem o Gabriel pedir.
