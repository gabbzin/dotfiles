# Helper de atalhos (Super + H) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Painel de atalhos no canto inferior direito (Super + H), lido ao vivo do Hyprland, que só pega o teclado com o mouse em cima.

**Architecture:** Cada atalho ganha `description = "Categoria: texto"` onde é criado. Um `logic.js` puro (testado com Node) transforma o `hyprctl binds -j` em linhas agrupadas por categoria, e um módulo QML novo do Caelestia desenha o painel.

**Tech Stack:** Lua (config do Hyprland 0.57), QML (Quickshell / Caelestia shell), JavaScript (`.pragma library`, testes com `node --test`), Nix (home-manager).

**Spec:** `docs/superpowers/specs/2026-12-04-helper-atalhos-design.md`

## Global Constraints

- Atalho: `kbKeybindHelper = "SUPER + H"` no `variables.lua`; atalho global `caelestia:keybindHelper`; IPC `keybindHelper` (`toggle`).
- Descrição: `"Categoria: texto"`. Ordem: `Janelas, Colunas, Workspaces, Apps, Shell, Captura, Mídia, Sistema`; categoria fora da lista vai para o fim, em ordem alfabética.
- Atalho sem descrição não aparece.
- Bitmask de modificadores: Super 64, Ctrl 4, Alt 8, Shift 1, exibidos nessa ordem.
- Ícones Nerd Font: NixOS ``, Tux `` (fonte `JetBrainsMono Nerd Font Propo`).
- Painel: Overlay, ancorado embaixo à direita, margem 6, `ExclusionMode.Ignore`, ~440 px de largura, até 60% da altura da tela.
- Foco: `WlrKeyboardFocus.None`; `Exclusive` só enquanto o mouse está em cima.
- Vale para as duas variantes. Idioma do código e dos comentários: português.
- Arquivos novos do shell começam com `// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/keybindhelper/ no build).`

## Review Focus

- **Mesma descrição em teclas de grupos diferentes** (ex.: `kbWindowDecreaseWidth = { "SUPER + Minus", "SUPER + ALT + Left" }`): uma linha só, com as duas combinações. Teste em `parseBinds` (Task 1).
- **Descrição sem `": "`** (alguém escreve só "abre o terminal"): vai para a categoria "Outros", sem quebrar. Teste na Task 1.
- **Filtro com acento ou maiúscula** ("ÁREA", "area"): acha "Captura: área da tela". Teste na Task 1.
- **`hyprctl` falha ou devolve JSON inválido**: o painel mostra "Não foi possível ler os atalhos" em vez de ficar vazio sem motivo. `parseBinds` devolve `[]` para texto inválido (teste na Task 1) e o QML mostra a mensagem (verificação na Task 3).
- **Painel aberto e o mouse sai durante a digitação**: o foco volta para a janela e as teclas seguintes vão para ela. Verificação manual na Task 3.

---

### Task 1: Lógica do painel (`logic.js`)

**Files:**
- Create: `nixos-config/files/caelestia/keybindhelper/logic.js`
- Create: `nixos-config/files/caelestia/keybindhelper/tests/load-logic.mjs` (cópia do loader do Command Bar, apontando para `../logic.js`)
- Test: `nixos-config/files/caelestia/keybindhelper/tests/logic.test.mjs`

**Interfaces:**
- Produces:
  - `keyLabel(modmask: number, key: string) -> string[]`: as teclinhas, ex.: `keyLabel(65, "bracketleft")` → `["Super", "Shift", "["]`.
  - `parseBinds(text: string) -> Row[]`, onde `Row = { category: string, text: string, combos: string[][] }`, já ordenado por categoria (ordem das constraints) e, dentro dela, pela ordem de criação.
  - `filterRows(rows: Row[], query: string) -> Row[]`.
  - `var CATEGORY_ORDER = ["Janelas", "Colunas", "Workspaces", "Apps", "Shell", "Captura", "Mídia", "Sistema"]`.

- [ ] **Step 1: Escrever os testes que falham** (`tests/logic.test.mjs`, padrão do `commandbar/tests/logic.test.mjs`)

```js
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
const B = (modmask, key, description) => ({ modmask, key, description, has_description: !!description });
test("parseBinds drops binds without description", () => {
  assert.deepEqual(plain(L.parseBinds(JSON.stringify([B(64, "q", ""), B(64, "t", "Apps: terminal")]))),
    [{ category: "Apps", text: "terminal", combos: [["Super", "T"]] }]);
});
test("parseBinds merges equal descriptions into one row", () => {
  const rows = L.parseBinds(JSON.stringify([B(64, "Minus", "Janelas: diminui a largura"), B(72, "Left", "Janelas: diminui a largura")]));
  assert.equal(rows.length, 1);
  assert.deepEqual(plain(rows[0].combos), [["Super", "-"], ["Super", "Alt", "←"]]);
});
test("parseBinds orders by category list, unknown ones last alphabetically", () => {
  const rows = L.parseBinds(JSON.stringify([B(64, "z", "Zebra: z"), B(64, "a", "Apps: a"), B(64, "b", "Banana: b"), B(64, "j", "Janelas: j")]));
  assert.deepEqual(rows.map(r => r.category), ["Janelas", "Apps", "Banana", "Zebra"]);
});
test("parseBinds puts a description without category under Outros", () => {
  assert.equal(L.parseBinds(JSON.stringify([B(64, "x", "sem categoria")]))[0].category, "Outros");
});
test("parseBinds returns [] for invalid text", () => {
  assert.deepEqual(plain(L.parseBinds("not json")), []);
});
test("filterRows ignores case and accents, and matches category and keys", () => {
  const rows = L.parseBinds(JSON.stringify([B(64, "s", "Captura: área da tela"), B(64, "t", "Apps: terminal")]));
  assert.equal(L.filterRows(rows, "AREA").length, 1);
  assert.equal(L.filterRows(rows, "apps").length, 1);
  assert.equal(L.filterRows(rows, "super").length, 2);
  assert.equal(L.filterRows(rows, "").length, 2);
});
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `cd nixos-config/files/caelestia/keybindhelper && nix shell nixpkgs#nodejs -c node --test tests/`
Expected: FAIL (`logic.js` não existe)

- [ ] **Step 3: Implementar `keyLabel`, `parseBinds`, `filterRows` em `logic.js`**

`.pragma library`, só `function`/`var` no topo. Junção pela string completa da descrição. O normalizador do filtro usa `normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase()` e compara com a categoria, o texto e as teclas unidas por espaço.

- [ ] **Step 4: Rodar e ver passar**

Run: `cd nixos-config/files/caelestia/keybindhelper && nix shell nixpkgs#nodejs -c node --test tests/`
Expected: todos PASS

- [ ] **Step 5: Commit**

```bash
git add nixos-config/files/caelestia/keybindhelper
git commit -m "feat(caelestia): #53 lógica do helper de atalhos"
```

### Task 2: Descrições nos atalhos e o atalho Super + H

**Files:**
- Modify: `nixos-config/files/hypr/hyprland/keybinds.lua` (`create_bind` e todas as chamadas dele)
- Modify: `nixos-config/files/hypr/variables.lua` (`kbKeybindHelper`)
- Modify: `nixos-config/home/gab/hyprland.nix` (`hl.bind` do `hypr-user.lua`)

**Interfaces:**
- Produces: `create_bind(keybinds, action, flags, description?)`: quando `description` vem, cada tecla é registrada com `description` somada às flags dela (tabela ou função por tecla); bind `vars.kbKeybindHelper` → `hl.dsp.global("caelestia:keybindHelper")` com a descrição `"Shell: atalhos (este painel)"`.

- [ ] **Step 1: Estender `create_bind`** com o 4º parâmetro opcional, sem mudar o comportamento de quem não passa descrição.

- [ ] **Step 2: Descrever os atalhos do dia a dia** nas categorias do Global Constraints: janelas (foco, mover, fechar, flutuar, tela cheia, maximizar, PiP, fixar, centralizar, largura/altura, grupos), colunas (as 4 do #15), workspaces (ir, mover janela, anterior/próximo, specials: música, mensagens, todo, sysmon, special, terminal rápido), apps (terminal, navegador, editor/seletor de IDE, arquivos, áudio, Command Bar, launcher), shell (Control Center, sessão, sidebar, painéis, notificações, bloquear, clipboard, emoji), captura (print, área, congelar, gravar), mídia (play/pausa, próxima, anterior, mudo) e sistema (suspender, recarregar o shell, caffeine, monitor principal, layout). Teclas de mídia `XF86*`, mouse e o "Testing" ficam sem descrição. Os 10 workspaces compartilham a mesma descrição por ação ("Workspaces: vai para o workspace 1–10").

- [ ] **Step 3: Adicionar `kbKeybindHelper = "SUPER + H"` e o bind**, e descrições nos `hl.bind` do `hypr-user.lua` (Alt + F4, Jarvis, Super + Alt + Enter, Super + Shift + F, Super + Alt + ←/→, Super + Shift + I, Super + U).

- [ ] **Step 4: Verificar a sintaxe e o build**

Run: `cd nixos-config && nix shell nixpkgs#lua5_4 -c luac -p files/hypr/hyprland/keybinds.lua files/hypr/variables.lua && nix build .#nixosConfigurations.nixos.config.system.build.toplevel --no-link`
Expected: sem saída de erro

- [ ] **Step 5: Commit**

```bash
git add nixos-config/files/hypr nixos-config/home/gab/hyprland.nix
git commit -m "feat(hypr): #53 descrições nos atalhos e Super + H"
```

### Task 3: Painel (`KeybindHelper.qml`) e instalação

**Files:**
- Create: `nixos-config/files/caelestia/keybindhelper/KeybindHelper.qml`
- Modify: `nixos-config/home/gab/caelestia.nix` (copia a pasta e registra `KeybindHelper {}` depois do `Dock {}`)

**Interfaces:**
- Consumes: `parseBinds`, `filterRows`, `Row` (Task 1); o atalho global `caelestia:keybindHelper` (Task 2).
- Produces: `CustomShortcut { name: "keybindHelper" }`, `IpcHandler { target: "keybindHelper"; function toggle() }`.

- [ ] **Step 1: Escrever o `KeybindHelper.qml`** no molde do `ControlCenter.qml` (mesmos imports, tokens, cores e o `NavaAnim` de entrada), com os valores do Global Constraints. Toda vez que abre: `Process` com `["hyprctl", "binds", "-j"]` → `parseBinds`; lista vazia por texto inválido mostra "Não foi possível ler os atalhos". Cabeçalho com os dois ícones, o título "Atalhos" e um `TextField` de filtro. Corpo em `ListView` com seções por categoria e linhas de teclinhas + texto. `HoverHandler` alterna `keyboardFocus` entre `None` e `Exclusive`; Esc fecha.

- [ ] **Step 2: Registrar no `caelestia.nix`**: `mkdir -p modules/keybindhelper`, copiar o `KeybindHelper.qml` e o `logic.js`, e acrescentar `import qs.modules.keybindhelper` e `KeybindHelper {}` encadeados depois do Dock.

- [ ] **Step 3: Build**

Run: `cd nixos-config && nix build .#nixosConfigurations.nixos.config.system.build.toplevel --no-link`
Expected: sem erro

- [ ] **Step 4: Verificar na máquina** (depois do `up`)

Run: `caelestia shell keybindHelper toggle`, depois `grim` e conferir o print: painel no canto inferior direito, logos, categorias na ordem e atalhos de workspace numa linha só. `journalctl --user -u caelestia-shell --since -2min | grep -i keybindhelper` sem erro de QML.
Manual (Gabriel): com o painel aberto, Super + ←/→ e Super + 1 continuam funcionando; com o mouse em cima, digitar filtra; tirando o mouse, as teclas voltam para a janela; Super + H fecha; o mesmo na variante default.

- [ ] **Step 5: Commit**

```bash
git add nixos-config/files/caelestia/keybindhelper nixos-config/home/gab/caelestia.nix
git commit -m "feat(caelestia): #53 painel do helper de atalhos"
```
