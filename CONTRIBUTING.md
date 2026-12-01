# Como contribuir

Vale pra mim e pra qualquer agente que mexer neste repo.

## Fluxo

1. Branch a partir da `main` atualizada: `tipo/descricao-curta`
   (ex.: `feat/variante-nava`, `fix/blur-launcher`, `ci/release-please`).
2. Commits pequenos, cada um no padrão abaixo.
3. PR para a `main`. **O título do PR segue o mesmo padrão dos commits**: o merge é
   sempre *squash*, então o título vira o commit que fica na `main`, e é ele que o
   release-please lê.
4. Nada vai direto pra `main`.

## Commits: Conventional Commits

```
tipo(escopo): descrição no imperativo, minúscula, sem ponto final

Corpo opcional explicando o porquê (não o quê).

BREAKING CHANGE: opcional, descreve o que quebra
```

### Tipos

| Tipo | Quando usar | Versão |
|---|---|---|
| `feat` | funcionalidade ou visual novo (variante, atalho, componente do shell) | minor |
| `fix` | corrige algo quebrado | patch |
| `perf` | mais rápido/leve sem mudar comportamento | patch |
| `refactor` | reorganiza sem mudar o resultado | patch (aparece no changelog) |
| `docs` | README, CONTRIBUTING, comentários | não gera release |
| `style` | formatação (stylua, nixfmt) | não gera release |
| `chore` | manutenção (atualizar `flake.lock`, limpar arquivos) | não gera release |
| `ci` | workflows do GitHub Actions | não gera release |
| `revert` | desfaz um commit anterior | patch |

`!` depois do escopo (`feat(hypr)!: ...`) ou `BREAKING CHANGE:` no corpo indica uma
mudança que exige ação manual (ex.: variante removida, atalho trocado, caminho de
arquivo mudou). Isso gera versão **major**.

### Escopos

Use o componente afetado:

| Escopo | O quê |
|---|---|
| `variants` | variantes de UI (`files/hypr/variants/`, `variants` no `caelestia.nix`, `ui-variant`) |
| `caelestia` | shell Caelestia: QML, `topbar.patch`, settings |
| `hypr` | config Lua do Hyprland (`files/hypr/`) |
| `nixos` | sistema: `hosts/`, `modules/system/` |
| `home` | home-manager: `home/gab/` (quando não cabe num escopo mais específico) |
| `flake` | `flake.nix`, `flake.lock` |
| `fish`, `kitty`, `nvim`, `tmux`, `zed`, `vscode`, `btop`, `fastfetch` | o app correspondente |
| `sddm` | login (qylock) |
| `opencode` | config/skills de agentes |
| `release` | uso exclusivo do release-please |

Mudança em vários componentes? Use o mais importante ou omita o escopo.

### Exemplos

```
feat(variants): variante nava com curva de movimento única
fix(caelestia): blur do launcher some depois do hyprctl reload
chore(flake): atualiza nixpkgs
refactor(hypr)!: move atalhos para keybinds.lua

BREAKING CHANGE: hypr-user.lua não é mais lido; mova os atalhos pessoais.
```

## Antes de abrir o PR

- [ ] `sudo nixos-rebuild build --flake ~/dotfiles/nixos-config#nixos` passa
      (o shellcheck dos scripts `writeShellApplication` roda aqui)
- [ ] Se mexeu em variantes: testou `ui-variant <nome>` e `ui-variant toggle`
- [ ] Se mexeu em Lua: `stylua` (config em `stylua.toml`)
- [ ] README atualizado se mudou algum comando, atalho ou fluxo

## Releases

Feitas pelo [release-please](https://github.com/googleapis/release-please-action):

1. Cada push na `main` abre ou atualiza um PR `chore(main): release X.Y.Z` com o
   `CHANGELOG.md` gerado a partir dos commits.
2. Ao mergear esse PR, sai a tag `vX.Y.Z` e a GitHub Release.

Não edite o `CHANGELOG.md`, o `version.txt` nem o `.release-please-manifest.json` à
mão. Pra corrigir uma entrada do changelog, edite o corpo do PR de release.
