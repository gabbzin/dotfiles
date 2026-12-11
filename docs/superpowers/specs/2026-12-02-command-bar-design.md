# #11 Command Bar (Super + Space)

Parte do épico Nava (#17). Depende da #14 (localsearch ligado e indexando a home).

## Intenção
Uma barra de comando no centro da tela, no estilo do Nava OS. Num campo só você acha um
app, uma janela aberta ou um arquivo e age sobre ele sem tirar a mão do teclado. Para
arquivos e pastas, um "Abrir com" deixa escolher o app na hora (editor, Nautilus,
terminal…), com favoritos fixados no topo.

## Metas
- Abre e fecha com **Super + Space**, nas **duas variantes** (default e nava).
- Um campo só, resultados em grupos: **Apps**, **Janelas**, **Arquivos**.
- Ações do Caelestia com o prefixo `>` e a calculadora (`>calc`) continuam funcionando.
- Tudo navegável por teclado.
- "Abrir com" para arquivos e pastas, trocando a lista no lugar (mockup B), com favoritos.

## Não-metas
- Substituir o launcher do Super: ele continua como está nas duas variantes.
- Busca no conteúdo dos arquivos: a busca é pelo nome.
- Sub-listas do launcher (`>wallpaper`, `>scheme`, `>variant`): continuam só no launcher do Super.
- Gerenciar os apps padrão do sistema: isso é a #14 (`xdg.mimeApps`).

## Anti-metas (falharia mesmo funcionando)
- Digitar e sentir atraso: a consulta de arquivos não pode travar a interface.
- Visual diferente do Nava (vidro, curva `nava`, mesmos tokens do Control Center e do IdePicker).
- Mexer no fonte do upstream além de registrar o módulo no `shell.qml`.

## Restrições
- Um assunto por PR. Branch `feat/11-command-bar` a partir da `epic/nava` **depois** que a
  #14 entrar; PR para `epic/nava` com o título `feat(caelestia): #11 command bar`.
- Arquivo novo segue o padrão `// DIVERGÊNCIA NixOS (arquivo novo, copiado para ...)`.
- Hyprland em Lua: atalho em `variables.lua` (`kbCommandBar = "SUPER + SPACE"`) e bind em
  `keybinds.lua` para `hl.dsp.global("caelestia:commandBar")`, como o `kbIdePicker`. O
  `SUPER + SPACE` está livre hoje.
- Layer rule com blur nas variantes, como a do `caelestia-idepicker`.

## Abordagens consideradas
1. **Módulo próprio** `CommandBar.qml` (escolhida). Janela própria como o `IdePicker` e o
   `ControlCenter`, reaproveitando os serviços do launcher (`Apps`, `Actions`). Não mexe no
   upstream e mantém o visual do Nava. Custo: a lista e a busca são código nosso.
2. Estender o launcher do Caelestia por patch. Descartada: o launcher está preso às
   "drawers" da borda de baixo, e seria um segundo patch grande sobre o upstream.
3. Programa à parte (walker/anyrun). Descartada: outro toolkit e outro tema, e o
   "Abrir com" viraria plugin.

## Como (decidido com o Gabriel)

### Estrutura
- `nixos-config/files/caelestia/CommandBar.qml`, copiado no build para
  `modules/commandbar/CommandBar.qml` pelo `caelestia.nix`, e registrado no `shell.qml`
  depois do `IdePicker {}` (mesmo `substituteInPlace` encadeado).
- `CustomShortcut { name: "commandBar" }` + `IpcHandler { target: "commandBar" }` com
  `toggle()`, como no IdePicker.
- Abre no monitor com foco, `WlrLayer.Overlay`, foco de teclado exclusivo enquanto aberta,
  `HyprlandFocusGrab` (clique fora fecha), Esc fecha.

### Resultados
- **Apps**: `Apps.search(texto)` do launcher (fuzzy + frequência). Enter: `Apps.launch(entry)`.
- **Janelas**: `Hypr.toplevels`, casando o texto com classe e título. Enter: foca a janela
  (vai para o workspace dela).
- **Arquivos**: consulta ao localsearch pelo nome, assíncrona, com debounce. Cada resultado
  traz caminho e tipo MIME. Enter: entra no "Abrir com".
- Texto começando com `>`: lista das ações do Caelestia (`Actions.query`), como no launcher.
  Ações `autocomplete` só para `calc`; as outras (`wallpaper`, `scheme`, `variant`) ficam
  escondidas. `setMode` e comandos executam como no `Action.onClicked` do upstream (que
  recebe um `AppList`, então a lógica é reimplementada aqui, não chamada).
- ↑/↓ e Tab/Shift+Tab andam por todos os resultados, atravessando os grupos.

### "Abrir com" (mockup B: troca no lugar)
- Enter num arquivo ou pasta troca a lista pelo "Abrir com" do item, com cabeçalho
  (← nome, tipo e caminho). Esc ou ← voltam aos resultados, com a busca intacta.
- Candidatos (decidido: opção 3 da revisão):
  1. Os apps que o sistema registra para o tipo MIME do item (a mesma fonte do
     `gio mime <tipo>`, que já inclui os tipos-pai: `.py` e `.json` herdam os editores de
     `text/plain`), mais o padrão do sistema.
  2. **Entradas fixas em todo item**: "Mostrar no Nautilus" (grupo Arquivos; num arquivo é o
     mesmo que o Ctrl+Enter, numa pasta abre a pasta) e "Terminal na pasta" (grupo
     Terminal; abre o terminal do Caelestia, `GlobalConfig.general.apps.terminal`, na pasta
     do item ou na própria pasta).
  3. **Editores de código também em arquivos de texto** que não os registram: tipos `text/*`
     e scripts (ex.: `application/x-shellscript`, que hoje só registra kitty-open, nvim e
     vim). Os editores são os `.desktop` das categorias `TextEditor`/`IDE`/`Development`.
     Arquivos binários (ex.: `image/png`, que hoje só registra o Brave) não ganham editores.
  Sem duplicatas: um app que já veio pelo registro não é repetido pelas regras 2 e 3.
- Grupos, pela categoria do `.desktop` de cada app: **Favoritos**, **Editores de código**,
  **Arquivos**, **Terminal**, **Outros**.
- Pré-seleção: o primeiro favorito que abre o tipo; sem favorito, o padrão do sistema.
  Enter, Enter abre rápido.
- **Ctrl+F** fixa/desfixa o app selecionado nos favoritos.
- **Favoritos são globais**: um app fixado aparece no topo de tudo que ele consegue abrir.
  O app continua também no grupo dele.
- Favoritos ficam em `~/.local/state/caelestia/command-bar.json` (gravado pela barra, sem rebuild).
- Abrir: executa o `.desktop` escolhido com o caminho do item (pasta no terminal = abrir o
  terminal nessa pasta).
- **Ctrl+Enter** num arquivo ou pasta (na lista de resultados): abre a pasta dele no Nautilus
  com o item selecionado.

### Visual
- Centralizada na horizontal, no terço de cima da tela, largura fixa (a do launcher,
  `Tokens.sizes.launcher.itemWidth`, é a referência). Altura acompanha o conteúdo com
  `NavaAnim` (mesma curva do Control Center). Mesma técnica do Control Center: janela de
  altura fixa transparente com `mask`, quem anima é o retângulo de dentro.
- Troca resultados ↔ "Abrir com" com fade, como as páginas do Control Center.
- Rodapé com as dicas de tecla do contexto (como no mockup).

## Decisões minhas (o Gabriel pode corrigir)
- Ordem dos grupos: Apps → Janelas → Arquivos; até 5 apps, 5 janelas e 8 arquivos.
- Campo vazio mostra as janelas abertas (vira um alternador de janelas).
- Busca de arquivo começa a partir de 2 caracteres, com debounce de ~150 ms.
- Categorias → grupos: `TextEditor`/`IDE`/`Development` → Editores de código;
  `FileManager` → Arquivos; `TerminalEmulator` → Terminal; o resto → Outros.
- O `kitty-open.desktop` (que executa o arquivo) continua na lista quando registrado, no
  grupo Terminal, com o rótulo "Executar no terminal" para não confundir com "Terminal na pasta".
- O favorito aparece no topo **e** continua no grupo dele (o mockup B não repetia; vale o spec).
- Os grupos de resultados seguem a ordem acima (o mockup punha Arquivos primeiro; vale o spec).

## Fica com quem constrói
- Como consultar o localsearch (CLI `localsearch search`, `tinysparql query` via D-Bus
  em `org.freedesktop.LocalSearch3`, ou outra via), desde que seja assíncrono e traga
  caminho + MIME.
- Como obter os apps de um tipo MIME (parse do `gio mime` com `LC_ALL=C`, ou ler os
  `mimeinfo.cache`/`mimeapps.list`).
- A sintaxe exata do dispatch de foco de janela no Hyprland em Lua (`Hypr.usingLua`).
- Como reaproveitar a calculadora do launcher (`CalcItem`).

## Critérios de aceite
- App, janela e arquivo encontrados pelo mesmo campo.
- Navegável só por teclado, inclusive o "Abrir com" e o Ctrl+F.
- Funciona na default e no nava; o launcher do Super continua igual.
- Uma pasta dentro de um repositório git aparece; nada de `node_modules`.
