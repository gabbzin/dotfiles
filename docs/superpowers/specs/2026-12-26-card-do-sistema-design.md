# Card do sistema (Super + Y)

## Intenção
Um card de vidro no centro da tela com as informações do sistema: o papel do fastfetch, mas
bonito, vivo e com a cara deste setup. O foco é o **NixOS e o axolote** (27.05 "Axolotl"), a
**versão dos dotfiles** e o lado **dev**: agentes instalados e stack. Serve para bater o olho em
como o PC está e para mostrar o setup.

## Metas
- Abre e fecha com **Super + Y** (o Y lembra uma brânquia do axolote), nas duas variantes (default e nava). Esc e clique fora fecham.
- Dois layouts, com troca por um botão: **Aquário** (padrão) e **Vitrine**. Lembra o último usado.
- Um axolote próprio, animado, que reage ao uso da CPU. Dá para trocar por um GIF.
- Duas seções separadas: **Agentes** e **Dev**, em ícones, com nome e versão ao passar o mouse.
- Botão que copia o card como imagem.
- Botão que abre as listas de Agentes e Dev no Neovim. Salvar já atualiza o card, sem rebuild.

## Não-metas
- Substituir o fastfetch (continua como está) ou o Clawd (continua na dock e na barra).
- Mostrar o Ollama: fica de fora por escolha do Gabriel.
- Monitor de processos, gráficos históricos ou alertas: isso é o btop e o dashboard.
- Abrir apps ou agentes ao clicar nos ícones.
- Rede: nenhuma consulta à internet, nem `git fetch`.

## Anti-metas (falharia mesmo funcionando)
- Gastar bateria com o card fechado: fechado, não há medição, processo nem animação.
- Abrir com atraso esperando a versão de alguma ferramenta.
- Destoar das outras ferramentas (vidro, curva do Nava, tokens do tema).
- Mexer no fonte do upstream além de registrar o módulo no `shell.qml`.

## Restrições
- Branch `feat/card-do-sistema` a partir da `developer`; PR com o título
  `feat(caelestia): card do sistema`.
- Arquivos novos seguem o padrão `// DIVERGÊNCIA NixOS (arquivo novo, copiado para ...)`.
- O repo é público: o card e o repo não expõem usuário, hostname nem caminhos pessoais.

## Abordagens consideradas
1. **Módulo próprio no shell** (escolhida). Como o Helper de atalhos e a Command Bar: usa o vidro e
   as cores do tema, abre na hora e reaproveita as medições do Caelestia. Custo: refazer o rascunho
   em QML.
2. Página web numa janela. Descartada: reaproveitaria o rascunho, mas carrega um navegador, abre mais
   devagar e fica fora do tema.
3. Aba no dashboard do Caelestia. Descartada: mexe em arquivos do upstream, que podem quebrar ao
   atualizar, e tira o destaque do card.

## Como (decidido com o Gabriel)

### Aquário (padrão)
```
╭──────────────────────────────────────────╮
│ ~~~~~~~~~ nível = memória livre ~~~~~~~~ │
│                         NixOS 27.05      │
│    axolote       Axolotl, geração 145    │
│    na água          [dotfiles v4.1.0]    │
│   ° bolhas = CPU           CPU em 31%    │
│                  81% de memória livre    │
├──────────────────────────────────────────┤
│ Agentes  [ícones em botões, coloridos]   │
│ Dev      [ícones na cor do tema, 9 col.] │
│ ──────────────────────────────────────── │
│ Ligado há   Bateria   Pacotes   Disco    │
╰──────────────────────────────────────────╯
```
- A altura da água é a **memória livre**; ela desce com animação quando a memória enche.
- As bolhas sobem mais rápido com a CPU alta e quase param com o PC parado.

### Vitrine
Card deitado: à esquerda, um quadro com o axolote e barras de **CPU, memória e gráficos**; à direita,
o título, a etiqueta dos dotfiles, Agentes, Dev e o mesmo rodapé. Sem GPU detectada, a barra some.

### Axolote
- Desenho original, em `2026-12-26-card-do-sistema-axolote.svg` (nesta pasta). As **seis brânquias
  são os seis braços do floco do Nix**, em forma de λ, alternando os azuis `#7EBAE4` e `#5277C3`.
- Sempre com movimento leve: brânquias, respiração, cauda e piscada.
- Humor pela CPU:

| Humor | Entra | Sai | Visual |
| :-- | :-- | :-- | :-- |
| dormindo | CPU < 5% por 8 s | CPU > 10% | olhos fechados, movimento lento |
| normal | | | sorriso, piscadas |
| assustado | CPU > 85% por 2 s | CPU < 70% | olhos arregalados, boca aberta, movimento rápido |

- **GIF:** com um arquivo em `~/gifs/axolotl.gif`, o clique no axolote alterna entre o desenho e o
  GIF. Sem o arquivo, o clique não faz nada. O GIF fica fora do repo e não muda de humor.

### Agentes e Dev
- **Agentes:** Claude Code, Codex, OpenCode, Copilot, Antigravity, Cursor e T3 Code.
- **Dev:** TypeScript, React, Next.js, NestJS, Tailwind, Prisma, PostgreSQL, Node, Bun, Go, Rust, Java,
  Kotlin, Flutter, Docker, Git, Neovim e Biome.
- As duas listas ficam no `itens.json` do repo, ligado direto ao `~/.config` (nome, ícone e, quando houver, comando).
- Item **com comando** só aparece se estiver instalado e mostra a versão. Item **sem comando** (React,
  Prisma...) aparece sempre e mostra só o nome.

### Versão dos dotfiles
A última tag alcançável pela `origin/main` do clone local (`v4.1.0`). Se a `developer` tiver commits
ainda não promovidos, mostra também quantos (`v4.1.0 +3`). Sem clone ou sem tag, a etiqueta some.

### Copiar como imagem
Copia o card para a área de transferência em PNG e avisa por notificação. A imagem sai com fundo
opaco do tema (o desfoque do vidro é do Hyprland e não entra na captura) e sem os botões.

## Decisões de construção
- **Arquivos** em `nixos-config/files/caelestia/systemcard/`: `SystemCard.qml` (janela, atalho, IPC),
  `Aquario.qml`, `Vitrine.qml`, `Axolote.qml`, as partes comuns, `logic.js` com testes em Node e
  `icons/`. Copiados no build para `modules/systemcard/` e registrados no `shell.qml` depois do
  `KeybindHelper {}`.
- **Janela:** monitor com foco, `WlrLayer.Overlay`, teclado como no seletor de IDE. Atalho
  `kbSystemCard` no `variables.lua` → `caelestia:systemCard`; IPC `systemCard toggle`; regra de blur
  para `caelestia-systemcard` ao lado das outras.
- **Medições:** `Cpu`, `Memory` e `Gpu` do Caelestia com `ServiceRef`, que só mede com o
  card carregado. O conteúdo fica num `Loader` ativo só enquanto o card está visível.
- **Dados fixos:** um script `system-card-info` devolve um JSON com geração, pacotes, disco (do `df`:
  o serviço do shell soma o `/boot` e o espaço reservado), versão dos dotfiles e versão das ferramentas. As consultas rodam em paralelo, com limite de 3 s cada. O card
  mostra na hora o último resultado, salvo em `~/.cache/caelestia/system-card.json`, e atualiza quando
  o script termina. O script inclui no PATH o `~/.local/bin` e os shims do mise, que o serviço do
  shell não tem.
- **Pacotes:** os do sistema NixOS (1.557 hoje), pelo fastfetch.
- **Axolote em QML:** `Shape` com os mesmos caminhos do SVG, para animar cada parte.
- **Estado:** layout e axolote/GIF em `~/.local/state/caelestia/system-card.json`.
- **Ícones** versionados em `icons/`, com um README de origem e licença: lobe-icons (MIT) nos agentes,
  simple-icons (CC0) no Dev. As marcas são dos donos. O do T3 Code não existe nesses pacotes e vem do
  tema de ícones do sistema. O do Antigravity usa máscara, que o Qt pode não desenhar: conferir e, se
  preciso, usar a versão em PNG.
- **Números** no formato brasileiro (`1.557`) e textos em português.
- **Falhas:** dado que não veio some do card, sem "undefined", zero falso ou espaço vazio.

## Como validar
- `node --test` no `logic.js`: humor (entradas, saídas e tempos), filtro de instalados, versão dos
  dotfiles, formatação e JSON inválido ou incompleto.
- Teste do `system-card-info` com ferramenta ausente, que falha e que trava.
- `nixos-rebuild build`, sem ativar.
- Depois do `up`, com prints: os dois layouts nas duas variantes e nos dois monitores, os três
  humores, o GIF, a cópia da imagem, e Esc/clique fora.
- Com o card fechado, nenhum processo ou medição dele rodando. Com ele aberto, medir a CPU do shell: se
  as animações sozinhas passarem de 5%, o axolote nunca dormiria, e o limite precisa subir.

## Fica a cargo de quem constrói
Espaçamentos, tempos exatos das animações, posição dos botões de trocar layout e copiar, e a divisão
das partes comuns. O rascunho aprovado é a referência visual.
