# Dock com auto-hide — design (#12)

## Intenção
O Nava quer uma dock de vidro embaixo, no espírito do Dash to Dock do GNOME: some quando não está
em uso, aparece ao encostar o mouse na borda e leva rápido a um app (fixado ou aberto). Além disso,
o Gabriel quer um canto de métricas configurável e um toque de personalidade: o bongocat do
dashboard batucando ao lado.

## Objetivos
- Dock escondida que não ocupa espaço das janelas; aparece ao encostar o mouse na borda inferior.
- Apps fixados (lista configurável) mais os apps abertos, com indicador de aberto.
- Clique: abre o app fixado fechado; foca o app com uma janela; com várias janelas, sobe um popup
  de miniaturas ao vivo acima do ícone, e clicar numa miniatura leva até aquela janela.
- Canto de métricas configurável (quais e em que ordem) e o gato com modo configurável.
- Mesmo vidro, cores e movimento do resto do Nava (curva `nava`, blur por regra de layer).

## Não objetivos
- Menu de botão direito, fixar/desafixar pela interface, arrastar para reordenar, fechar janela
  pela miniatura, contador de notificações, nova instância com clique do meio, teclado.
- Dock na variante default.

## Anti-objetivos
- Aparecer por cima de jogo ou vídeo em tela cheia só porque o mouse passou na borda.
- Roubar foco ou teclado (a dock nunca pega o teclado).
- Ficar visível sozinha (só aparece por hover; nada de "intellihide").

## Abordagens
- **Escolhida: componente próprio em QML no Caelestia**, como a Command Bar. Reaproveita a lista de
  janelas do Hyprland, o mapeamento janela → app, ícones, cores, a prévia ao vivo (`ScreencopyView`)
  e os serviços de métricas (`Cpu`, `Memory`, `Gpu`, `Storage`). Fica com a mesma cara e o mesmo
  movimento, sem outro processo.
- nwg-dock-hyprland: pronta, mas com estilo em CSS à parte (cores fixas, animação dela) e mais um
  processo. Descartada pelo Gabriel.
- Copiar uma dock em QML de outro dotfiles (end-4): presa aos módulos internos do outro projeto;
  adaptar custa quase o mesmo que escrever.

## Decidido com o Gabriel
- Popup de clique: **só miniaturas** que levam ao app/janela. Sem menu de opções.
- Tudo configurável: apps fixados, quais métricas, modo do gato.
- Gato: o `bongocat.gif` do Caelestia (o do cartão de mídia do dashboard).
- Configuração gerada pelo Nix, como o `ide-picker.json`.

## Desenho

### Configuração: `~/.config/caelestia/dock.json` (gerado pelo `caelestia.nix`)
```json
{
  "pinned": ["org.gnome.Nautilus", "brave-browser", "kitty", "code"],
  "metrics": ["cpu", "memory", "cpuTemp"],
  "cat": "music"
}
```
- `pinned`: ids de `.desktop` (sem a extensão), na ordem da dock. Id que não existe é ignorado.
- `metrics`: ids de `cpu`, `cpuTemp`, `memory`, `gpu`, `gpuTemp`, `storage`, na ordem. Id
  desconhecido é ignorado; lista vazia esconde o canto de métricas.
- `cat`: `music` (anima só com música, no ritmo da batida, como no dashboard), `always` (sempre,
  velocidade normal) ou `off` (sem gato).
- Recarrega ao vivo (`FileView` com `watchChanges`). Arquivo ausente ou inválido: valores padrão
  acima, com um aviso no log.

### Itens da dock
- Ordem: fixados (na ordem da config) e depois os abertos que não estão fixados, na ordem em que
  aparecem em `Hypr.toplevels`.
- App fixado que está aberto fica na posição dele entre os fixados (não duplica), com os pontos.
- Agrupamento por app: chave = id do `.desktop` de `DesktopEntries.heuristicLookup(classe)`; sem
  entrada, a própria classe. Janela sem workspace (fantasma, como a do Spotify ao iniciar) fica fora.
- Indicador: um ponto por janela, até 3. App com a janela focada: pontos na cor primária e o
  primeiro alongado (pílula).
- Hover num ícone sem popup aberto: o nome do app num rótulo acima do ícone.

### Clique
- App sem janela: abre (`Apps.launch` da entrada) e esconde a dock.
- Uma janela: foca (`hl.dsp.focus({ window = "address:0x…" })`, como a Command Bar) e esconde.
- Várias: abre o popup de miniaturas acima do ícone; clicar de novo no ícone fecha.
- Miniatura: `ScreencopyView` ao vivo da janela (só enquanto o popup está aberto), título embaixo
  (cortado com reticências), destaque no hover. Clique foca a janela e esconde a dock. Se a captura
  não tiver conteúdo (janela em outro workspace sem frame), mostra o ícone do app no lugar.

### Auto-hide
- Uma faixa invisível de 2 px na borda inferior de cada tela captura o hover e revela a dock.
- A dock some 400 ms depois que o mouse sai dela e do popup (voltar dentro do prazo cancela).
- Não revela se o workspace visível daquela tela tem uma janela em tela cheia de verdade (estado
  interno 2). Janela maximizada (estado 1) não bloqueia.
- Não reserva espaço (`ExclusionMode.Ignore`), nunca pega teclado (`WlrKeyboardFocus.None`), e a
  máscara de input cobre só a faixa (escondida) ou a dock + popup (visível): o resto da tela
  continua clicável.
- Animação: sobe e aparece com a curva `nava` (280 ms, `[0.2, 0.8, 0.2, 1]`), a mesma do Control
  Center e da Command Bar.

### Layout
```
                 ┌────────────────────────────┐
                 │ [prévia] [prévia] [prévia] │   ← popup acima do ícone
                 └──────────────▲─────────────┘
 ┌──────────────────────────────────────────────────────────┐
 │  📁  🌐  💻•  ⚙••  │  CPU 12%  RAM 41%  54°  🐱          │
 └──────────────────────────────────────────────────────────┘
```
- Centralizada embaixo, flutuando com margem; ícones de 40 px; painel em
  `Qt.alpha(m3surfaceContainer, 0.88)` com blur (como a Command Bar).
- Separador vertical entre os apps e as métricas (só se houver métricas ou gato).
- Métricas: ícone + valor (`12%`, `54°`). Os serviços só são ativados (`ServiceRef`) enquanto a
  dock está visível.
- Gato: `AnimatedImage` com `Config.paths.mediaGif`; no modo `music`, `playing` segue
  `Players.active.isPlaying` e a velocidade segue `Audio.beatTracker.bpm`, como no dashboard.

### Onde aparece
- Só na variante Nava (`UiVariant.nava`); na default não há dock nem faixa.
- Uma dock por tela, cada uma com todos os apps.

### Integração
- `files/caelestia/dock/Dock.qml` e `files/caelestia/dock/logic.js` (lógica pura testada com Node,
  como a da Command Bar), copiados para `modules/dock/` no `postPatch` do `caelestia.nix` e
  instanciados no `shell.qml`.
- Namespace de layer `caelestia-dock`, com regra de blur no `variants/nava.lua`
  (`blur = true, ignore_alpha = 0.3, no_anim = true`).
- IPC `dock` com `open`/`close`/`isOpen` (para teste; idempotente, ver memória sobre `wtype`).
  Sem atalho de teclado.

## Decisões minhas (para o Gabriel conferir)
- Fixados padrão: Nautilus, Brave, kitty e VS Code; métricas padrão: CPU, RAM e temperatura da CPU.
- Não revelar sobre tela cheia de verdade (jogo, vídeo).
- Uma dock por tela; só no Nava.
- Até 3 pontos por app; rótulo com o nome no hover; some 400 ms depois de sair.
- No modo `music`, o gato fica parado (primeiro quadro) sem música, como no dashboard.

## Deixado ao implementador
- Tamanhos exatos de popup e miniatura (algo perto de 240 px de largura), espaçamentos, ícones das
  métricas.
- Como montar a máscara de input e a faixa (mesma janela com máscara ou janela separada).
