# nixos-config — NixOS + Hyprland + Caelestia (flake)

## Estrutura
- `flake.nix` fino (inputs + host); `flake.lock` trava as versões validadas
- `hosts/nixos/default.nix` (hardware + sistema + home-manager)
- `hosts/nixos/hardware-configuration.nix` (gerado; fica no repo, não há mais `/etc/nixos`)
- `modules/system/{core,hardware,qylock}.nix` (sistema)
- `home/gab/*.nix` (home-manager: caelestia, hyprland, fish, kitty, nvim, editores, pacotes)
- `files/hypr/` (config Lua do Hyprland: base Caelestia + `variants/`)
- `files/caelestia/` (patch e QML do shell: barra no topo, ver abaixo)

## Aplicar
```bash
up                      # alias do fish: sudo nixos-rebuild switch --flake ~/dotfiles/nixos-config
sudo nixos-rebuild dry-run --flake ~/dotfiles/nixos-config#nixos
```
**Sempre com `--flake ~/dotfiles/nixos-config`.** Não existe mais `/etc/nixos`: um
`nixos-rebuild` sem `--flake` agora falha de propósito. (Já aconteceu de ele construir
uma geração a partir da cópia antiga e "perder" Hyprland, aliases e wallpaper.)

Hardware: atualizar após troca de disco/kernel com
```bash
sudo nixos-generate-config --show-hardware-config > ~/dotfiles/nixos-config/hosts/nixos/hardware-configuration.nix
```

## Atualizar versões (com cuidado)
`update` (fish) atualiza só o nixpkgs; `update all` atualiza todos os inputs. Depois:
1. `sudo nixos-rebuild build --flake ~/dotfiles/nixos-config#nixos` (compila sem ativar)
2. `up` e **reiniciar para testar** (Wi-Fi, shell, wallpaper) mantendo a geração anterior
3. só então apagar as gerações antigas

Se o `topbar.patch` não aplicar depois de atualizar o `caelestia-shell`, o build falha
avisando: regerar o patch contra o fonte novo (ver abaixo).

## Variantes de UI (sem rebuild)
```bash
ui-variant                  # sem argumento: ALTERNA para a próxima variante (ordem alfabética)
ui-variant <nome>           # escolhe uma variante: default | nava
ui-variant status           # só lê a variante atual; não troca nada
ui-primary all|<monitor>|toggle|status   # monitor principal (o outro vira auxiliar, só apps)
```
- Variantes: `default` é a base e o fallback (vidro translúcido, cantos de 15 px). `nava` parte da base
  com vidro mais leitoso (blur e vibrancy maiores, opacidade 0.80), movimento com uma curva só e
  layouts próprios no shell (`UiVariant.nava`, `TopBar.qml`).
  As ferramentas do shell (Control Center, Command Bar, dock, seletor de IDE, helper de atalhos,
  card do sistema) valem para as duas.
- Persistência: a escolha fica em `~/.local/state/caelestia/ui-variant`. O Hyprland lê esse arquivo ao
  carregar (`load_variant()` em `files/hypr/hyprland.lua`), e a ativação do home-manager regrava
  `~/.config/caelestia/shell.json` a partir dele em todo switch e no boot (`caelestiaShellJson` em
  `home/gab/caelestia.nix`). Um clone sem o arquivo de estado sobe na `default`.
- Estado também em `~/.config/caelestia/monitors/<monitor>/shell.json` (monitor principal).
- Variantes do Hyprland em `files/hypr/variants/<nome>.lua`; do shell em `home/gab/caelestia.nix`
  (`variants`).
- A tampa do notebook move a barra para o monitor externo (e volta ao abrir).
- Atalhos do Hyprland: `SUPER+U` alterna o monitor principal, `SUPER+SHIFT+F` maximiza/desflutua,
  `SUPER+SHIFT+U` tira do grupo.

### Atalhos do shell
Valem nas duas variantes. Os de tecla estão em `files/hypr/variables.lua` (a `hypr-vars.lua` do
`home/gab/hyprland.nix` sobrescreve alguns) e são ligados em `files/hypr/hyprland/keybinds.lua`.

| Atalho | O quê |
| :-- | :-- |
| `SUPER+D` | Launcher de apps (`>wallpaper ` no campo abre a galeria de wallpapers) |
| `SUPER+SPACE` | Command Bar: acha apps, janelas abertas e arquivos; `>` lista ações e `>calc 2+2` calcula |
| `SUPER+C` | Control Center: painel de vidro no canto direito (Esc ou clique fora fecha) |
| `SUPER+I` | Seletor de IDE: VS Code (e os perfis Frontend e Full Stack TS), Zed, Cursor e Neovim |
| `SUPER+H` | Helper de atalhos: painel no canto inferior direito com os atalhos do Hyprland |
| `SUPER+Y` | Card do sistema: NixOS, agentes, stack e o axolote (Esc ou clique fora fecha) |
| `SUPER+N` | Barra lateral de notificações |
| `SUPER+E` | Gerenciador de arquivos (Nautilus) |

- Dock: não tem atalho. Fica escondida na borda inferior e aparece quando o mouse encosta nela
  (`files/caelestia/dock/Dock.qml`); a config é o `dock.json` gerado no `home/gab/caelestia.nix`.

## Barra no topo (patch no Caelestia)
O shell só tem barra lateral; a barra horizontal, que a substitui, vem de `files/caelestia/`:
`topbar.patch` (BarWrapper, ContentWindow, Interactions, Regions, Panels, Exclusions,
ClipWrapper) + `TopBar.qml`, `TopWorkspaces.qml`, `BarPill.qml`, `UiVariant.qml`. Valem para todas as
variantes.

Regerar o patch contra um `caelestia-shell` novo: copiar o fonte do input para uma pasta
temporária, reaplicar as edições, e `diff -u --label a/<f> --label b/<f> orig/<f> new/<f>`
arquivo a arquivo. Testar sem rebuild rodando uma cópia do shell com
`quickshell -p <pasta>` (parar o serviço `caelestia` antes e religar depois).

## Animações a 100 Hz
O Qt anima todas as janelas do shell no ritmo da tela primária (a do notebook, 60 Hz), mesmo no
monitor externo. `files/caelestia/fastest-screen-rate.cpp`, carregada só no wrapper do shell, faz
valer o monitor mais rápido. A taxa é lida quando o shell sobe: se o monitor de 100 Hz for ligado
depois, `systemctl --user restart caelestia`.

## Now Bar (música na barra)
Com um player aberto, aparece uma pílula ao lado do nome do app, na cor da capa; o clique abre o
card com progresso e controles. Tocando, as ondas atravessam a barra. No Control Center (`Super + C`)
o botão **Ondas** liga e desliga, com tamanho Suave, Média ou Forte (salvo em
`~/.local/state/caelestia/now-bar-waves`); ele só aparece quando há música. As ondas só reagem ao
áudio que sai deste computador (Spotify Connect em outro aparelho não conta).

Peças em `files/caelestia/nowbar/`; a lógica é testada com
`node --test nixos-config/files/caelestia/nowbar/tests/*.test.mjs`.

## Claude Code no shell (o Clawd)
O Clawd reage ao Claude Code na dock (no lugar do gato, enquanto houver sessão aberta) e na
barra do topo, nas duas variantes. Na barra é um botão do Control Center ("Clawd na barra"):
ligado, ele fica sempre lá e dorme sem sessão aberta; desligado, não aparece. A escolha fica em
`~/.local/state/caelestia/claude-bar`. Peças em `files/caelestia/claude/`: `ClaudeState.qml`
(serviço com o IPC `claude`), `ClaudePet.qml` (o GIF), `logic.js` (eventos → estado, testada
com `node --test nixos-config/files/caelestia/claude/tests/*.test.mjs`) e `clawd-gifs.py`.

- Uma vez só, depois do `up`: `clawd-gifs` baixa os GIFs do
  [clawd-pet](https://github.com/ItzSkyeYT/clawd-pet) para `~/gifs/clawd`, com o fundo
  transparente. A arte não é nossa (all rights reserved): fica fora do repositório.
- O rebuild põe os hooks do `claude-shell-hook` no `~/.claude/settings.json`, sem mexer no resto do
  arquivo. Se uma sessão já aberta não reagir, reabra o Claude Code.
- Estados, GIF de cada um, dock/barra e o tempo até dormir: `claude` no `home/gab/caelestia.nix`.
- Testar sem o Claude Code: `caelestia-shell ipc call claude event PermissionRequest teste Bash ""`,
  depois `... event SessionEnd teste "" ""`. Estado atual: `caelestia-shell ipc call claude current`.
- Mostrar todas as animações: `clawd-demo` (3 s por estado), `clawd-demo 5` ou `clawd-demo --loop`
  (até o Ctrl+C). Começa esquecendo as sessões abertas; as reais voltam no próximo evento.

## Card do sistema
Um "fastfetch" de vidro (`SUPER+Y`), com o axolote do NixOS 27.05. Ele dorme com a CPU parada e se
assusta quando ela passa de 85%. Peças em `files/caelestia/systemcard/`.

- Botões no canto: trocar entre os layouts Aquário (a água é a memória livre) e Vitrine, editar as
  listas, copiar o card como imagem e fechar.
- Clicar no axolote troca o desenho pelo `~/gifs/axolotl.gif`, se ele existir. A escolha e o layout
  ficam em `~/.local/state/caelestia/system-card.json`.
- Agentes e Dev: o botão do lápis abre o `files/caelestia/systemcard/itens.json` no Neovim. Salvar já
  atualiza o card, sem rebuild (o `~/.config/caelestia/system-card.json` é um link para ele); depois é
  só commitar. O próprio arquivo explica os campos, e o ícone é um nome do
  [simpleicons.org](https://simpleicons.org) com `.svg`.
- Versões, geração, pacotes, disco e a tag dos dotfiles vêm do `system-card-info`, que roda ao abrir o
  card.
- Testes: `node --test nixos-config/files/caelestia/systemcard/tests/*.test.mjs` e
  `nix shell nixpkgs#jq -c bash nixos-config/files/caelestia/systemcard/tests/system-card-info.test.sh`.
  Para ver um layout sem rebuild:
  `bash nixos-config/files/caelestia/systemcard/tests/preview.sh Aquario /tmp/card.png`.

## Limpar gerações antigas (só depois de validar a atual)
```bash
sudo nix-env -p /nix/var/nix/profiles/system --delete-generations old
sudo nix-collect-garbage
sudo /nix/var/nix/profiles/system/bin/switch-to-configuration boot
```
