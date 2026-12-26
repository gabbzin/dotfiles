# Card do sistema (Super + Y) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Card de vidro no centro da tela com NixOS, axolote animado, versão dos dotfiles, agentes e stack, em dois layouts (Aquário e Vitrine).

**Architecture:** Um `logic.js` puro decide humor, itens visíveis e textos. Um script (`system-card-info`) coleta os dados lentos em JSON, com cache. Um módulo QML novo do Caelestia desenha tudo e só mede e anima enquanto está aberto.

**Tech Stack:** QML (Quickshell / Caelestia shell), JavaScript (`.pragma library`, testes com `node --test`), Bash + jq, Lua (Hyprland), Nix (home-manager).

**Spec:** `docs/superpowers/specs/2026-12-26-card-do-sistema-design.md` (o desenho do axolote está no SVG ao lado). Referência visual aprovada: `.superpowers/brainstorm/card-do-sistema/rascunho.html` (local, fora do git).

## Global Constraints

- Branch `feat/card-do-sistema`; PR para a `developer` com o título `feat(caelestia): card do sistema`. Não mergear sem o Gabriel pedir. Não mexer no `flake.lock`.
- Atalho: `kbSystemCard = "SUPER + Y"`; atalho global `caelestia:systemCard`; IPC `systemCard` (`toggle`); janela `systemcard` (namespace `caelestia-systemcard`).
- Arquivos em `nixos-config/files/caelestia/systemcard/`, copiados para `modules/systemcard/`. QML novo começa com `// DIVERGÊNCIA NixOS (arquivo novo, copiado para modules/systemcard/ no build).`
- Do upstream, só o `shell.qml` muda (registro do módulo).
- Humor: dorme com CPU < 5% por 8 s e acorda > 10%; assusta > 85% por 2 s e acalma < 70%.
- Azuis do Nix: `#7EBAE4` e `#5277C3`. O resto vem dos tokens do tema.
- Fechado: nenhuma medição, processo ou animação. Sem rede e sem `git fetch`.
- Dado ausente some do card: nunca "undefined", "NaN", zero falso ou espaço vazio.
- O card e o repo não mostram usuário, hostname nem caminho pessoal. Ollama fica de fora.
- Textos, comentários e commits em português; números no formato `1.557`.

## Review Focus

- **Ferramenta que trava ou responde sem número no `--version`**: o ícone aparece só com o nome, e as outras não esperam por ela. Teste na Task 2.
- **Primeira abertura, sem cache, ou cache corrompido**: o card abre na hora com o que é imediato e os ícones entram quando o script termina. Testes nas Tasks 1 e 2; verificação na Task 5.
- **CPU oscilando em volta do limite** (4%, 6%, 4%...): o axolote não fica trocando de cara. Teste na Task 1.
- **GIF escolhido e depois apagado**: volta ao desenho, sem quadro vazio. Verificação na Task 5.
- **Lista de Dev maior que 18 itens**: os ícones quebram em mais linhas e o card cresce, sem cortar o rodapé. Verificação com 27 itens na Task 4.

---

### Task 1: Lógica (`logic.js`)

**Files:**
- Create: `nixos-config/files/caelestia/systemcard/logic.js`
- Create: `nixos-config/files/caelestia/systemcard/tests/load-logic.mjs` (cópia do loader do `keybindhelper`)
- Test: `nixos-config/files/caelestia/systemcard/tests/logic.test.mjs`

**Interfaces:**
- Produces:
  - `initialMood() -> Mood`, com `Mood = { mood: "dormindo"|"normal"|"assustado", lowSince: number, highSince: number }` (0 = não está contando).
  - `nextMood(prev: Mood, cpu: number, now: number) -> Mood`: `cpu` de 0 a 100, `now` em ms. Devolve o mesmo objeto quando nada muda.
  - `parseConfig(text) -> { agentes: Item[], dev: Item[] }`, com `Item = { name, icon, command?, args? }`. Texto inválido → listas vazias.
  - `parseInfo(text) -> Info`, com `Info = { generation: number|null, packages: number|null, dotfiles: {tag, ahead}|null, tools: {[command]: string} }`. Em `tools`, só os instalados; valor `""` = instalado sem versão. Texto inválido → tudo `null` e `tools: {}`.
  - `visibleItems(items: Item[], info: Info) -> { name, icon, tip }[]`.
  - `dotfilesLabel(d) -> string`, `formatCount(n) -> string`, `formatUptime(seconds) -> string`, `formatDisk(used, total) -> string` (bytes). Valor ausente → `""`.
  - `parseState(text) -> { layout: "aquario"|"vitrine", pet: "axolote"|"gif" }`.

- [ ] **Step 1: Escrever os testes que falham**

```js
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
test("leitura inválida mantém o humor", () => {
  const s = run([[90, 1000], [90, 3000]]);
  assert.equal(L.nextMood(s, NaN, 4000), s);
});
test("visibleItems esconde o que não está instalado e mantém itens sem comando", () => {
  const items = [{ name: "Node", icon: "n", command: "node" }, { name: "Go", icon: "g", command: "go" }, { name: "Git", icon: "i", command: "git" }, { name: "React", icon: "r" }];
  const info = L.parseInfo(JSON.stringify({ tools: { node: "24.21.0", git: "" } }));
  assert.deepEqual(plain(L.visibleItems(items, info)), [
    { name: "Node", icon: "n", tip: "Node 24.21.0" }, { name: "Git", icon: "i", tip: "Git" }, { name: "React", icon: "r", tip: "React" }]);
});
test("JSON inválido ou incompleto vira vazio", () => {
  const vazio = { generation: null, packages: null, dotfiles: null, tools: {} };
  for (const t of ["", "{", "null", "[]", "{}"]) assert.deepEqual(plain(L.parseInfo(t)), vazio);
  for (const t of ["", "null", '{"dev":3}']) assert.deepEqual(plain(L.parseConfig(t)), { agentes: [], dev: [] });
  for (const t of ["", "null", '{"layout":"x","pet":1}']) assert.deepEqual(plain(L.parseState(t)), { layout: "aquario", pet: "axolote" });
});
test("textos", () => {
  assert.equal(L.dotfilesLabel({ tag: "v4.1.0", ahead: 0 }), "dotfiles v4.1.0");
  assert.equal(L.dotfilesLabel({ tag: "v4.1.0", ahead: 3 }), "dotfiles v4.1.0 +3");
  assert.equal(L.formatCount(1557), "1.557");
  assert.equal(L.formatCount(1234567), "1.234.567");
  assert.equal(L.formatUptime(5880), "1h 38min");
  assert.equal(L.formatUptime(59), "menos de 1min");
  assert.equal(L.formatUptime(2400), "40min");
  assert.equal(L.formatUptime(187200), "2d 4h");
  assert.equal(L.formatDisk(410 * 2 ** 30, 906 * 2 ** 30), "410 de 906 GB");
  for (const f of ["dotfilesLabel", "formatCount", "formatUptime", "formatDisk"]) assert.equal(L[f](null), "");
});
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `node --test nixos-config/files/caelestia/systemcard/tests/*.test.mjs`
Expected: FAIL (`logic.js` não existe)

- [ ] **Step 3: Implementar o `logic.js`** com as assinaturas acima. `.pragma library`, sem `Intl` (o motor JS do QML não garante): os milhares saem por regex.

- [ ] **Step 4: Rodar e ver passar** (mesmo comando; Expected: todos PASS)

- [ ] **Step 5: Commit** `feat(caelestia): lógica do card do sistema`

---

### Task 2: Coleta (`system-card-info`)

**Files:**
- Create: `nixos-config/files/caelestia/systemcard/system-card-info.sh`
- Test: `nixos-config/files/caelestia/systemcard/tests/system-card-info.test.sh` (padrão do `command-bar-open.test.sh`: binários falsos no PATH)

**Interfaces:**
- Consumes: o JSON de config da Task 1 (`agentes` e `dev`, cada item com `command` e `args` opcionais; `args` padrão `["--version"]`).
- Produces: `system-card-info <config.json>` imprime o JSON lido por `parseInfo` e grava o mesmo conteúdo em `$XDG_CACHE_HOME/caelestia/system-card.json`, com arquivo temporário + `mv`. Sai com 0 mesmo com dados faltando.
- Variáveis para teste: `SYSTEM_CARD_PROFILE` (padrão `/nix/var/nix/profiles/system`), `SYSTEM_CARD_DOTFILES` (padrão `$HOME/dotfiles`).

- [ ] **Step 1: Escrever os testes que falham**, com `check nome esperado obtido`:

| Teste | Preparo | Esperado (via `jq`) |
| :-- | :-- | :-- |
| versão com prefixo | `go` falso imprime `go version go1.27.3 linux/amd64` | `.tools.go == "1.27.3"` |
| versão no stderr | `java` falso, `args: ["-version"]`, imprime `openjdk version "17.0.2"` no stderr | `.tools.java == "17.0.2"` |
| sem número | `foo` falso imprime `dev build` | `.tools.foo == ""` |
| falha | `bar` falso sai com 1 sem imprimir | `.tools.bar == ""` |
| ausente | `naotem` | `.tools \| has("naotem") == false` |
| trava | `lento` falso faz `sleep 30` | `.tools.lento == ""`, os outros presentes e tempo total < 5 s |
| geração | profile falso → `system-145-link` | `.generation == 145` |
| dotfiles | repo temporário: tag `v1.2.0` na `origin/main` e 2 commits a mais na `origin/developer` | `.dotfiles == {"tag":"v1.2.0","ahead":2}` |
| sem dotfiles | diretório inexistente | `.dotfiles == null` |
| pacotes | `fastfetch` falso com o JSON real (`nixSystem: 1557`) | `.packages == 1557` |
| cache | após rodar | arquivo de cache igual ao stdout |
| config inválida | `{` | sai com 0 e `.tools == {}` |

- [ ] **Step 2: Rodar e ver falhar**

Run: `bash nixos-config/files/caelestia/systemcard/tests/system-card-info.test.sh`
Expected: FAIL (script não existe)

- [ ] **Step 3: Implementar.** Decisões:
  - Prefixar o PATH com `~/.local/bin` e `~/.local/share/mise/shims`.
  - Uma tarefa em segundo plano por comando, cada uma com `timeout -k 1 3`, stdin em `/dev/null` e saída num arquivo próprio de um `mktemp -d` (apagado no `trap`).
  - Versão: primeira ocorrência de `[0-9]+(\.[0-9]+)+` na saída (stdout + stderr) de um comando que saiu com 0.
  - Dotfiles: `git -C <dir> describe --tags --abbrev=0 origin/main` e `git rev-list --count origin/main..origin/developer`.
  - Pacotes: `fastfetch -c none --logo none -s Packages --format json` → `nixSystem`.

- [ ] **Step 4: Rodar e ver passar.** Depois, com as ferramentas reais, conferir se as versões batem com as do terminal.

- [ ] **Step 5: Commit** `feat(caelestia): coleta de dados do card do sistema`

---

### Task 3: Axolote e bancada de testes visuais

**Files:**
- Create: `nixos-config/files/caelestia/systemcard/Axolote.qml`
- Create: `nixos-config/files/caelestia/systemcard/tests/preview.sh` e `tests/Preview.qml`

**Interfaces:**
- Produces:
  - `Axolote { property string mood: "normal"; property bool running: true; property string gif: "" }`. Proporção 272:216. Com `gif` preenchido e carregado, mostra o GIF; se o GIF falhar, mostra o desenho.
  - `preview.sh <componente> <saida.png> [propriedade=valor ...]`: roda o componente numa cópia do shell construído, em D-Bus isolado (`dbus-run-session`) e com `XDG_STATE_HOME`/`XDG_CACHE_HOME` temporários, salva o PNG com `CUtils.saveItem` e encerra. Falha com código ≠ 0 se o QML der erro ou aviso no componente. Não para nem altera o serviço `caelestia`.

- [ ] **Step 1: Criar a bancada** e confirmar que `preview.sh Axolote /tmp/x.png` falha porque o componente não existe.

- [ ] **Step 2: Implementar o `Axolote.qml`.** `Shape`/`ShapePath` com `PathSvg` e os mesmos caminhos, cores e ordem do SVG da spec. Partes animadas separadas: seis brânquias (giro em torno da base, defasadas), cabeça, cauda e olhos.

| Humor | Ciclo | Rosto |
| :-- | :-- | :-- |
| dormindo | 6,5 s | olhos fechados, sorriso |
| normal | 3,4 s; pisca a cada 5 s | olhos abertos, sorriso |
| assustado | 0,55 s | olhos 1,25× mais altos, boca aberta |

  Toda animação depende de `running && visible`.

- [ ] **Step 3: Gerar os três humores e comparar com o SVG e o rascunho.** Expected: seis brânquias em λ com azuis alternados, sem serrilhado nem parte cortada.

- [ ] **Step 4: Commit** `feat(caelestia): axolote animado do card do sistema`

---

### Task 4: Layouts Aquário e Vitrine

**Files:**
- Create em `nixos-config/files/caelestia/systemcard/`: `Aquario.qml`, `Vitrine.qml`, `IconSections.qml` (Agentes e Dev), `Footer.qml` (rodapé), `TitleBlock.qml` (NixOS, codinome, geração e etiqueta)
- Create: `icons/*.svg|png` e `icons/README.md` (origem, licença e aviso de marca de cada conjunto)

**Interfaces:**
- Consumes: `Axolote` (Task 3), textos e itens já prontos do `logic.js`.
- Produces: `Aquario` e `Vitrine` com as mesmas propriedades e o mesmo sinal, para serem intercambiáveis:
  - `property var card: { version, codename, generation, dotfiles, agentes, dev, uptime, battery, packages, disk }` (textos prontos; `""` = não mostrar; `agentes`/`dev` no formato de `visibleItems`)
  - `property real cpu`, `memory`, `gpu` (0 a 1; `gpu: -1` = sem GPU), `property string mood`, `property string gif`, `property bool running`
  - `signal petClicked()`

- [ ] **Step 1: Trazer os ícones** do rascunho: agentes coloridos do lobe-icons, Dev em uma cor do simple-icons. T3 Code vem do tema de ícones (`Quickshell.iconPath`). Conferir cada um na bancada; se o do Antigravity (usa máscara) sair errado, trocar por PNG de 96 px.

- [ ] **Step 2: Implementar as partes comuns.** Agentes em botões de 50 px; Dev em grade de 9 colunas na cor do tema; dica com `tip` ao passar o mouse; seção sem itens e campo vazio do rodapé somem.

- [ ] **Step 3: Implementar o `Aquario.qml`** (640 px de largura, tanque de 290 px). Água em `(1 - memory)` da altura, com transição de 1,2 s; onda contínua; bolhas com duração ligada ao humor. Textos: `CPU em 31%` e `81% de memória livre`.

- [ ] **Step 4: Implementar o `Vitrine.qml`** (800 px de largura, quadro de 270 px). Barras CPU, Memória e Gráficos; com `gpu: -1`, a de Gráficos some.

- [ ] **Step 5: Conferir na bancada**, comparando com o rascunho: os dois layouts nos três humores; com todos os textos vazios; com 27 itens no Dev; com `memory` 0,02 e 0,98 (texto legível com o tanque quase vazio). Expected: nada cortado, sobreposto ou "undefined".

- [ ] **Step 6: Commit** `feat(caelestia): layouts aquário e vitrine do card do sistema`

---

### Task 5: Janela, atalho e integração

**Files:**
- Create: `nixos-config/files/caelestia/systemcard/SystemCard.qml`
- Modify: `nixos-config/home/gab/caelestia.nix` (cópia dos arquivos e registro depois do `KeybindHelper {}`; listas de agentes e dev em `caelestia/system-card.json`; `system-card-info` com `writeShellApplication` lendo o `.sh`)
- Modify: `nixos-config/files/hypr/variables.lua`, `nixos-config/files/hypr/hyprland/keybinds.lua` (descrição `Shell: card do sistema`), `nixos-config/files/hypr/variants/default.lua` (regra de blur igual à do `keybindhelper`)
- Modify: `nixos-config/README.md` (linha na tabela de atalhos e seção curta: layouts, GIF, listas, testes)

**Interfaces:**
- Consumes: tudo das Tasks 1 a 4.
- Produces: `caelestia-shell ipc call systemCard toggle`.

- [ ] **Step 1: Implementar a janela** no padrão do `IdePicker.qml` (centralizada, `Overlay`, `HyprlandFocusGrab`, Esc fecha, curva do Nava, abre no monitor com foco).
  - Conteúdo num `Loader` ativo só enquanto aberto ou na animação de saída. Dentro dele: `ServiceRef` de `Cpu`, `Memory`, `Gpu` e `Storage`, o relógio do humor (1 s) e o do uptime (60 s).
  - Ao abrir: lê o cache, mostra, e roda o `system-card-info`. Fechar no meio não perde a atualização, porque o script grava o cache sozinho.
  - Versão e codinome de `/etc/os-release` (`VERSION_ID`, `VERSION_CODENAME` com inicial maiúscula). Disco da raiz (`mount` `/`), conferindo a unidade contra o `df`. Bateria pelo `UPower`; sem bateria, some.
  - Estado em `${Paths.state}/system-card.json`, por `parseState`.

- [ ] **Step 2: Botões no canto** do card: trocar layout, copiar como imagem e fechar.
  - Copiar: `CUtils.saveItem` do card com fundo opaco (`m3surfaceContainer`) e sem botões, num PNG em `$XDG_RUNTIME_DIR`, depois `wl-copy --type image/png` e notificação "Card copiado". Se falhar, notificação "Não foi possível copiar o card".
  - Clique no axolote: alterna com `~/gifs/axolotl.gif` se o arquivo existir; senão, nada.

- [ ] **Step 3: Ligar no Nix e no Hyprland** e atualizar o README.

- [ ] **Step 4: Validar sem ativar**

Run: `node --test nixos-config/files/caelestia/*/tests/*.test.mjs`, os dois `*.test.sh`, `luac -p` nos três `.lua` e `nix build --no-link ./nixos-config#nixosConfigurations.nixos.config.system.build.toplevel`
Expected: tudo passa

- [ ] **Step 5: Commit** `feat(caelestia): card do sistema com Super + Y`

- [ ] **Step 6: Pedir o `rebuild` ao Gabriel** (precisa de senha) e conferir no sistema real, com prints:
  - `Super + Y`, Esc e clique fora; nas variantes default e nava; no notebook e no Samsung.
  - Troca de layout e de GIF continuam depois de reiniciar o shell; apagar o GIF volta ao desenho.
  - Primeira abertura com o cache apagado.
  - Imagem copiada: opaca, sem botões, sem dado pessoal.
  - Humores com carga real (`stress` curto numa parte dos núcleos).
  - Fechado: nenhum processo do card e CPU do shell igual à de antes. Aberto e parado: se só as animações passarem de 5% da CPU total, subir os limites do sono na spec, no `logic.js` e nos testes.

- [ ] **Step 7: Push e PR** para a `developer`, com o modelo do repo e um print de cada layout. Sem mergear.
