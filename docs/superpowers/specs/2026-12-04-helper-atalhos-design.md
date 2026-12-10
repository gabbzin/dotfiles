# Helper de atalhos (Super + H) — design

Issue: #53. Vale para as duas variantes (default e Nava).

## Por quê

Muitos atalhos mudaram de uma vez: Nava, colunas do layout scrolling (#15), terminal rápido (#13),
Control Center (#10), Command Bar (#11). O Gabriel quer uma cola à vista enquanto treina, sem abrir o
`keybinds.lua`.

## Comportamento (decidido com o Gabriel)

- **Super + H** abre um painel no **canto inferior direito** e o mesmo atalho fecha.
- O painel **fica aberto** enquanto ele usa o sistema e **não rouba o teclado**: os atalhos continuam
  indo para as janelas e para o Hyprland.
- **Só com o mouse em cima** o painel ganha o teclado, para rolar e filtrar. Saiu o mouse, o foco volta.
  Esc fecha quando ele está com foco.
- Não reserva espaço (as janelas não se espremem); fica por cima do canto.
- Cabeçalho com as logos do **NixOS** e do **Linux (Tux)**.

## Abordagens

1. **Ao vivo, pela descrição de cada atalho (escolhida).** O `hl.bind` aceita `description`, e o
   `hyprctl binds -j` devolve cada atalho com ela. O painel lê isso toda vez que abre. Um atalho que
   muda de tecla já aparece certo. O custo é escrever a descrição de cada atalho, uma vez, onde ele é
   criado.
2. **Lista fixa num JSON.** Descartada: fica desatualizada no primeiro atalho que mudar, e o
   `variables.lua`, o `hypr-vars.lua` e a variante podem trocar as teclas em runtime.
3. **Extrair do Lua no build.** Descartada: os atalhos são montados em runtime (variáveis, variante,
   `hypr-user.lua`), então o build não sabe a tecla final.

## Desenho

### Descrições nos atalhos

- `create_bind(keybinds, action, flags, description)` (em `hyprland/keybinds.lua`) ganha um quarto
  parâmetro opcional. Quando vem, cada tecla do bind recebe `description` nas opções (as flags podem
  ser uma tabela ou uma função por tecla; as duas formas continuam valendo).
- Formato da descrição: **`"Categoria: texto"`**, ex.: `"Colunas: move a coluna para a esquerda"`.
- Categorias, nesta ordem: Janelas, Colunas, Workspaces, Apps, Shell, Captura, Mídia, Sistema.
  Uma categoria fora da lista vai para o fim, em ordem alfabética.
- Os `hl.bind` do `hypr-user.lua` (em `home/gab/hyprland.nix`) recebem a descrição direto nas opções.
- Atalho sem descrição **não aparece** (teclas de mídia do teclado, mouse, testes). Assim o painel
  mostra só o que vale a pena decorar.

### Lógica (`files/caelestia/keybindhelper/logic.js`, testada com Node)

Mesmo padrão do Command Bar: `.pragma library`, só `function`/`var` no topo, testes em
`keybindhelper/tests/` rodando com `node --test`.

- `keyLabel(modmask, key)`: modificadores pelo bitmask do Hyprland (64 Super, 4 Ctrl, 8 Alt, 1 Shift,
  nessa ordem) e nomes amigáveis de tecla (`left` → `←`, `bracketleft` → `[`, `apostrophe` → `'`,
  `Return` → `Enter`, `mouse_down` → `Rolar ↓`, `mouse:272` → `Clique`...). Devolve a lista de
  "teclinhas", ex.: `["Super", "["]`.
- `parseBinds(json)`: filtra os que têm descrição, separa categoria e texto, e **junta** atalhos com a
  mesma descrição numa linha só (ex.: os 10 workspaces viram "Super + 1 … Super + 0"). Ordena pelas
  categorias acima e, dentro delas, pela ordem em que os atalhos foram criados.
- `filterRows(rows, text)`: filtro sem acento e sem caixa, pela descrição, pela categoria e pelas teclas.

### Painel (`files/caelestia/keybindhelper/KeybindHelper.qml`)

- `PanelWindow` no layer Overlay, ancorado embaixo à direita (margem 6), `ExclusionMode.Ignore`.
- `WlrLayershell.keyboardFocus`: `None` normalmente; `Exclusive` enquanto o mouse está em cima
  (`HoverHandler`); volta a `None` quando o mouse sai. O filtro só recebe teclas nesse intervalo.
- Toggle pelo atalho global `caelestia:keybindHelper` (`CustomShortcut`) e por
  `caelestia shell keybindHelper toggle` (`IpcHandler`). Esc fecha quando tem foco.
- Lê `hyprctl binds -j` (`Process`) toda vez que abre.
- Visual de vidro igual ao do Control Center (mesmas cores e tokens do shell), com o movimento do Nava.
- Cabeçalho: ícones Nerd Font do NixOS (U+F313) e do Tux (U+F31A), título "Atalhos" e o filtro.
- Corpo: lista rolável, com títulos de categoria e cada linha com as teclinhas e a descrição.
- Tamanho: cerca de 440 px de largura e até 60% da altura da tela.

### Instalação

- `home/gab/caelestia.nix`: copia `keybindhelper/` para `modules/keybindhelper/` e registra
  `KeybindHelper {}` no `shell.qml`, como o Control Center e o seletor de IDE.
- `variables.lua`: `kbKeybindHelper = "SUPER + H"` (livre hoje). Bind em `keybinds.lua`.

## Fora do escopo

- Editar atalhos pelo painel.
- Mostrar atalhos sem descrição.
- Atalhos internos dos apps (kitty, Brave...).

## Base e PRs

O painel descreve os atalhos de coluna, que só existem na #15. Por isso a branch sai de
`feat/15-layout-scrolling` (como a #33 saiu da #10). Os atalhos que chegam por outros PRs abertos
(#13 terminal rápido, #52 Control Center nas duas variantes) ganham descrição quando se encontrarem
na integração.

## Deixado para quem implementa

Textos exatos das descrições, o espaçamento e o tamanho das teclinhas, e a animação de entrada
(segue a do Control Center).
