# Instruções para agentes

Dotfiles pessoais do Gabriel: NixOS (flake) + Hyprland (config em Lua) + shell
Caelestia (Quickshell/QML). Idioma do repo: português (commits, PRs, comentários).

## Regras de trabalho

- **Leia e siga o [CONTRIBUTING.md](CONTRIBUTING.md)** (mesmo fluxo do axon): branch a partir da
  **`developer`** → Conventional Commits → PR para a `developer` (Squash) com título no mesmo padrão.
  A `main` só recebe a promoção `developer` → `main` (Merge commit) ou uma `hotfix/*`. Nunca commite
  direto na `developer` nem na `main`, e nunca mergeie sem o Gabriel pedir.
- Iniciativa de vários PRs interdependentes (ex.: o Nava): sub-PRs apontando para a `epic/<nome>`.
- Um assunto por PR. Variante nova, componente novo do shell e atualização de
  `flake.lock` vão em PRs separados.
- Versão e release são automáticos (`promote.yml` / `release.yml`): não crie tags à mão.
- Ative o hook de commit no clone: `git config core.hooksPath .githooks`.
- Quando o Gabriel estiver aprendendo algo (QML, Nix novo, etc.), prefira explicar e
  revisar o código dele em vez de entregar pronto, a menos que ele peça o código.

## Onde fica o quê

| Caminho | Conteúdo |
|---|---|
| `nixos-config/` | **a configuração ativa** (flake). Veja o README dela |
| `nixos-config/files/hypr/` | Lua do Hyprland; `variants/<nome>.lua` = variantes de UI |
| `nixos-config/files/caelestia/` | QML e `topbar.patch` aplicados sobre o Caelestia |
| `nixos-config/home/gab/` | módulos home-manager (`caelestia.nix` define as variantes do shell e o script `ui-variant`) |
| `fish/`, `kitty/`, `hyprland/`, `zed/`, `vscode/`, `applications/` (raiz) | dotfiles antigos, pré-NixOS, mantidos para resgate. Não são aplicados |

## Armadilhas conhecidas

- Sempre `nixos-rebuild ... --flake ~/dotfiles/nixos-config`. Não existe `/etc/nixos`.
- `hardware-configuration.nix` é gerado; só muda via `nixos-generate-config`.
- Variantes de UI: a base é `default` (vidro). Uma variante nova faz
  `require("variants.default")` e **copia** `vars` antes de sobrescrever, porque o
  `require` devolve a tabela em cache e alterá-la muda a base. No Nix:
  `lib.recursiveUpdate baseSettings { ... }`.
- O `topbar.patch` é aplicado sobre o fonte do `caelestia-shell`. Se o build falhar
  depois de atualizar o input, o patch precisa ser regerado (ver README).
- Gradiente de borda em Lua é tabela (`{ colors = {...}, angle = 45 }`), não a string
  do hyprlang.
