# Now Bar (#73)

## Intenção
Ter a música à vista na barra, no estilo da One UI, com destaque na cor da capa.

## Objetivos
- Pílula à esquerda, ao lado do nome do app: capa, nome e indicador, fundo **sólido** na cor exata
  da capa (sem clarear); texto branco, escuro só se a capa for muito clara.
- Clique abre um popout como os outros da barra: capa, título, artista, ondas, progresso com seek e
  anterior / play-pause / próxima.
- Ondas atravessando a barra inteira, atrás dos itens, na cor da capa, só com música tocando.
- Control Center: "Ondas na barra" liga/desliga e intensidade Suave | Média | Forte; a escolha
  persiste, como o "Clawd na barra".
- As duas variantes.

- Pílula compacta (cerca de 62% da altura da barra). Título que passa de ~130 px rola sozinho
  (pausa de 2 s, ~35 px/s, em volta contínua); pausado, fica parado no começo.

## Card (referência: Now Bar da One UI, imagem enviada em 10/12)
- Capa como fundo, escurecida, cantos bem arredondados.
- Topo: fone e nome curto da saída de áudio ("Alto-falantes", "Fones", "HDMI"; Bluetooth mantém o nome); botão que abre o popout de áudio.
- Linha "música • artista" rolando, com o nome do player à direita.
- Barra de progresso na cor da capa, onda sobre a parte já tocada, bolinha com borda branca.
- Controles: aleatório, anterior, play/pause, próxima, repetir (o MPRIS não tem "curtir").

## Cor da capa
Matiz **viva** mais presente, não a dominante (em capa escura ela é preta). Vermelho com pelo menos
metade do peso da vencedora ganha dela. Capa sem cor viva: média.

- No Control Center o botão "Ondas" é um tile normal da grade; ele e o tamanho só aparecem com música
  (tocando ou pausada).

- As ondas quase somem atrás do texto da esquerda e dos ícones e relógio da direita; cheias no meio.

- Tamanho padrão das ondas: **Forte** (preferência confirmada no teste).

## Fora do escopo
Visualizador no dashboard; áudio de outro aparelho (Spotify Connect), que o cava não ouve.

## Abordagens
1. **No shell, com o que o Caelestia já tem** (Players, Audio.cava, ImageAnalyser, popouts). Escolhida:
   sem dependência nova e já provada em protótipo.
2. Visualizador externo em outra camada: mais um processo e não acompanha o tema nem a barra.

## Restrições
- Depende do épico Nava na developer (TopBar.qml mudou muito nele).
- Suave = ondas do protótipo; Média e Forte sobem altura e opacidade (valores a critério de quem implementa).
- Pausado: a pílula fica; as ondas somem.

## Em aberto
"Um ícone que acompanhe o mouse na barra" (pedido no teste): falta definir o que é; não entra aqui.
