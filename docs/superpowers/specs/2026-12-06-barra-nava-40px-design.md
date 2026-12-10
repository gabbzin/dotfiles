# Barra do topo do Nava com 40 px (design curto)

## Por quê

O Clawd da barra do topo usa a altura inteira dela, e no Nava a barra tem 32 px (80% da default).
Com a folga que os GIFs trazem em cima (balão de "!", chapéu de festa), ele fica pequeno demais para
acompanhar o Claude Code trabalhando. O Gabriel quer ele maior sem fixar a dock.

## Decisão

A barra do Nava passa a ter a mesma altura da default: `Tokens.sizes.bar.innerWidth` (40 px). Some o
caso especial `UiVariant.nava ? innerWidth * 0.8 : innerWidth` no `contentHeight` do `topbar.patch`.

## Abordagens consideradas

- **Clawd pendurado para fora da barra** (maior, por cima do canto das janelas): tampa abas e títulos.
- **Dock fixa por atalho**: Clawd de 48 px, mas ocupa espaço embaixo enquanto estiver fixa.
- **Barra mais alta** (escolhida): primeiro em 48 px, depois o Gabriel preferiu os mesmos 40 px da default.

## Efeitos

- O Clawd da barra vai de 32 para 40 px no Nava, sem mexer no `ClaudePet` (`size: root.height`).
- Workspaces, bandeja, ícones e relógio mantêm o tamanho, centralizados.
- Janelas começam 8 px mais abaixo; Control Center e popouts seguem a zona exclusiva sozinhos.
- Na default nada muda.

## Fora

- Dock fixa com atalho (pode virar outro PR).

## Teste

- `nixos-rebuild build --flake ~/dotfiles/nixos-config`
- Depois do switch, com `ui-variant nava` e `ui-variant default`: `hyprctl monitors` reserva 40 px no
  topo do monitor principal, o Clawd está maior e popouts/Control Center abrem alinhados.
