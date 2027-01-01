# Acabamento da barra do topo (design curto)

## Por quê

O Gabriel acha a barra "feinha". A estrutura está boa; o que pesa é o acabamento: cores demais (logo
rosado, título azul, status cinza, bateria verde fixa, relógio rosa), workspaces inativas quase
invisíveis, ícones de status soltos e relógio sem hierarquia.

## Decisão

- **Cores:** texto e ícones neutros (`m3onSurface`; apoio em `m3onSurfaceVariant`). `m3primary` só no
  que está ativo: workspace atual e "manter acordado" ligado.
- **Pílula comum** (`BarPill.qml`): fundo de `m3onSurface` a 10%, usada nas workspaces e nos status.
- **Workspaces:** ocupada cheia; vazia só com contorno; ativa alongada na cor primária.
- **Bateria:** ícone + porcentagem. Carregando, ícone com raio e `m3success`; abaixo de 20% fora da
  tomada, `m3error`. Sem bateria, some tudo.
- **Relógio:** data em `m3onSurfaceVariant`, hora em `m3onSurface` e DemiBold.

Vale para as duas variantes. Não muda: altura, faixa de ponta a ponta, Clawd, Now Bar, ondas, popouts,
cliques e o vermelho do power (só na default).

## Abordagens consideradas

1. **Faixa inteira com grupos** (escolhida): as ondas da música seguem atravessando a barra.
2. **Ilhas flutuantes:** mais leve, mas corta as ondas e solta os popouts da barra.

## Restrições

- `trayRow`, `nowPill` e `titleText` continuam filhos diretos do RowLayout principal: o `NowWaves` lê o
  `x` deles. O `statusRow` pode entrar na pílula, com os `EntryWrapper` como filhos diretos
  (`checkPopout` usa `childAt`).
