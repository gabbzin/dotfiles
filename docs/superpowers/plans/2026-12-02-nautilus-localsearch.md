# #14 Nautilus + índice localsearch — Plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Trocar o Dolphin pelo Nautilus (atalho, "abrir pasta", apps padrão no Nix) e ligar o localsearch indexando a home, para a Command Bar (#11) consultar depois.

**Architecture:** Um módulo home-manager novo, `home/gab/files.nix`, junta o que muda junto: o pacote Nautilus, o `xdg.mimeApps` e a configuração do miner do localsearch (dconf). A parte de sistema (serviços localsearch/tinysparql, gvfs, udisks2 e o `wantedBy` da unidade do miner) vai no `modules/system/core.nix`, ao lado do `gnome-keyring`.

**Tech Stack:** NixOS (flake em `nixos-config/`), home-manager, dconf, localsearch 3.12, Nautilus 51.

**Spec:** `docs/superpowers/specs/2026-12-02-nautilus-localsearch-design.md`

## Global Constraints

- Branch `feat/14-nautilus` a partir da `epic/nava` atualizada; PR para `epic/nava` (Squash).
- Título do PR: `feat(home)!: #14 nautilus como gerenciador de arquivos`; corpo com `Closes #14` e `BREAKING CHANGE:` (o app padrão de pasta muda).
- Commits em Conventional Commits, em português (o hook `.githooks/commit-msg` valida; `git config core.hooksPath .githooks`).
- Validação = `nixos-rebuild build --flake ~/dotfiles/nixos-config` (não existe `/etc/nixos`). O `switch` (`up`) é com sudo: quem roda é o Gabriel.
- Todo `nix eval` abaixo roda em `~/dotfiles/nixos-config`. Prefixos: `S=.#nixosConfigurations.nixos.config` e `H=$S.home-manager.users.gab`.
- Nunca mergear: o Gabriel faz o merge.

## Review Focus

1. **`~/.config/mimeapps.list.backup` já existe** → o switch do home-manager falha ao mover o arquivo antigo. Coberto na Task 3, Step 1 (checar antes do `up`).
2. **Pastas ocultas não podem entrar no índice** (ex.: `~/.config/caelestia/hypr-vars.lua`). Coberto na Task 3, Step 5.
3. **Arquivo em `node_modules` não pode aparecer**, e um arquivo de repositório git tem que aparecer. Coberto na Task 3, Step 5.
4. **Super + E nas duas variantes** abre o Nautilus (o `hypr-vars.lua` vale para as duas). Coberto na Task 3, Step 4.
5. **O miner sobe sozinho a cada login** (não só por ativação D-Bus). Coberto na Task 2 (`wantedBy` no build) e na Task 3, Step 3 (`systemctl --user is-enabled`/`is-active`).

---

### Task 1: Nautilus como explorador e apps padrão no Nix

**Files:**
- Create: `nixos-config/home/gab/files.nix`
- Modify: `nixos-config/home/gab/default.nix` (adicionar `./files.nix` nos `imports`)
- Modify: `nixos-config/home/gab/packages.nix:27` (remover `kdePackages.dolphin`)
- Modify: `nixos-config/home/gab/hyprland.nix:19` (`fileExplorer = "nautilus",`)
- Add to commit: `docs/superpowers/specs/2026-12-02-nautilus-localsearch-design.md`, `docs/superpowers/plans/2026-12-02-nautilus-localsearch.md`

**Interfaces:**
- Produces: `home/gab/files.nix`, um módulo home-manager `{ pkgs, lib, ... }: { ... }`. A Task 2 acrescenta o bloco `dconf.settings` nele.

- [ ] **Step 0: Branch.** `cd ~/dotfiles && git fetch origin && git switch -c feat/14-nautilus origin/epic/nava` (os docs não versionados vêm junto; o spec da #11 **não** entra nesta branch).

- [ ] **Step 1: Escrever as checagens que falham**

```bash
cd ~/dotfiles/nixos-config
S=.#nixosConfigurations.nixos.config; H=$S.home-manager.users.gab
nix eval --json $H.xdg.mimeApps.defaultApplications
nix eval --json $H.home.packages --apply 'ps: builtins.filter (n: n == "nautilus" || n == "dolphin") (map (p: p.pname or "") ps)'
nix eval --raw "$H"'.xdg.configFile."caelestia/hypr-vars.lua".text' | grep fileExplorer
```

Esperado depois da Task 1 (8 chaves exatas; cada valor é uma lista de um item):
```json
{"inode/directory":["org.gnome.Nautilus.desktop"],"text/html":["brave-browser.desktop"],"x-scheme-handler/about":["brave-browser.desktop"],"x-scheme-handler/claude-cli":["claude-code-url-handler.desktop"],"x-scheme-handler/http":["brave-browser.desktop"],"x-scheme-handler/https":["brave-browser.desktop"],"x-scheme-handler/t3code":["com.t3tools.T3Code.desktop"],"x-scheme-handler/unknown":["brave-browser.desktop"]}
```
```
["nautilus"]
      fileExplorer = "nautilus",
```

- [ ] **Step 2: Rodar e ver falhar**

Esperado hoje: `{}` (ou erro de `mimeApps` vazio), `["dolphin"]` e `fileExplorer = "dolphin",`.

- [ ] **Step 3: Implementar**

`files.nix`: comentário de cabeçalho em português (o que o módulo faz e que entrou na #14), `home.packages = [ pkgs.nautilus ]`, `xdg.mimeApps.enable = true` e `xdg.mimeApps.defaultApplications` com as 8 entradas do Step 1. Remover o Dolphin do `packages.nix` e trocar o `fileExplorer` no `hyprland.nix`. Importar `./files.nix` no `default.nix`, depois de `./packages.nix`.

- [ ] **Step 4: Rodar as checagens do Step 1 e ver passar**

- [ ] **Step 5: Commit**

```bash
cd ~/dotfiles
git add nixos-config/home/gab/{files,default,packages,hyprland}.nix docs/superpowers/specs/2026-12-02-nautilus-localsearch-design.md docs/superpowers/plans/2026-12-02-nautilus-localsearch.md
git commit -m "feat(home)!: #14 nautilus no lugar do dolphin e apps padrão no nix"
```

---

### Task 2: Índice localsearch (e gvfs/udisks2 para o Nautilus)

**Files:**
- Modify: `nixos-config/modules/system/core.nix` (perto da linha 94, junto do `services.gnome.gnome-keyring`)
- Modify: `nixos-config/home/gab/files.nix` (bloco `dconf.settings`)

**Interfaces:**
- Consumes: `home/gab/files.nix` da Task 1.
- Produces: miner `localsearch-3.service` ativo na sessão, serviço D-Bus `org.freedesktop.LocalSearch3` (a #11 consulta por ele).

- [ ] **Step 1: Escrever as checagens que falham**

```bash
cd ~/dotfiles/nixos-config
S=.#nixosConfigurations.nixos.config; H=$S.home-manager.users.gab
for o in services.gnome.localsearch.enable services.gnome.tinysparql.enable services.gvfs.enable services.udisks2.enable systemd.user.services.localsearch-3.wantedBy; do printf '%s = ' $o; nix eval --json $S.$o; done
nix eval --json "$H.dconf.settings" --apply 's: builtins.attrNames (s."org/freedesktop/tracker/miner/files" or {})'
```

Esperado depois da Task 2:
```
services.gnome.localsearch.enable = true
services.gnome.tinysparql.enable = true
services.gvfs.enable = true
services.udisks2.enable = true
systemd.user.services.localsearch-3.wantedBy = ["graphical-session.target"]
["ignored-directories","ignored-directories-with-content","index-recursive-directories","index-single-directories"]
```

- [ ] **Step 2: Rodar e ver falhar** (hoje: `false` nos quatro, `[]` no `wantedBy` e no dconf)

- [ ] **Step 3: Implementar**

`core.nix`: os quatro `enable = true` e `systemd.user.services.localsearch-3.wantedBy = [ "graphical-session.target" ];`, com comentário dizendo por quê (o autostart do localsearch é `OnlyShowIn=GNOME;KDE;XFCE;…` e a unidade não tem `[Install]`).

`files.nix`, em `dconf.settings."org/freedesktop/tracker/miner/files"`, valores exatos:
- `index-recursive-directories = [ "$HOME" ];` (string literal `$HOME`: o localsearch expande)
- `index-single-directories = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;`
- `ignored-directories = [ "po" "CVS" "core-dumps" "lost+found" "node_modules" "target" "dist" "build" "vendor" ];`
- `ignored-directories-with-content = [ ".trackerignore" ".hg" ".nomedia" ];` (o padrão sem `.git`)

- [ ] **Step 4: Rodar as checagens do Step 1 e ver passar**

- [ ] **Step 5: Build completo e unidade ligada na sessão**

```bash
cd ~/dotfiles/nixos-config && nixos-rebuild build --flake .
ls result/etc/systemd/user/graphical-session.target.wants/ | grep localsearch-3.service
```
Esperado: build sem erro e a linha `localsearch-3.service`.

- [ ] **Step 6: Commit**

```bash
cd ~/dotfiles
git add nixos-config/modules/system/core.nix nixos-config/home/gab/files.nix
git commit -m "feat(nixos): #14 localsearch indexando a home, gvfs e udisks2"
```

---

### Task 3: Aplicar, aceitar e abrir o PR

**Files:** nenhum novo.

- [ ] **Step 1: Pré-switch.** `ls ~/.config/mimeapps.list.backup` não deve existir. Se existir, mostrar o conteúdo ao Gabriel e pedir para ele decidir antes de apagar.

- [ ] **Step 2: Pedir ao Gabriel para rodar `up`** (sudo). Esperar a confirmação. `rm result` depois.

- [ ] **Step 3: Miner no ar**

```bash
systemctl --user start localsearch-3.service   # nesta sessão; nas próximas sobe pelo graphical-session.target
systemctl --user is-enabled localsearch-3.service; systemctl --user is-active localsearch-3.service
gsettings get org.freedesktop.Tracker3.Miner.Files index-recursive-directories
```
Esperado: `enabled` (ou `static`, com o link em `~/.config/systemd/user/graphical-session.target.wants` / `/etc/systemd/user/...`), `active` e `['$HOME']`.

- [ ] **Step 4: Apps padrão e atalho**

```bash
xdg-mime query default inode/directory     # org.gnome.Nautilus.desktop
xdg-mime query default x-scheme-handler/https   # brave-browser.desktop
```
Pedir ao Gabriel para testar Super + E (abre o Nautilus) e um "Abrir pasta" num app (ex.: "mostrar na pasta" do Brave), nas duas variantes (`ui-variant default` / `ui-variant nava`).

- [ ] **Step 5: Índice**

Esperar `LC_ALL=C localsearch status` dizer que os miners estão ociosos (pode levar minutos). Depois:
```bash
localsearch search --disable-snippets CONTRIBUTING      # tem que listar ~/dotfiles/CONTRIBUTING.md (repo git)
localsearch search --disable-snippets hypr-vars          # não pode listar nada de ~/.config (oculto)
f=$(find ~ -path '*/.*' -prune -o -path '*/node_modules/*' -type f -name '*.js' -print 2>/dev/null | head -1); n=$(basename "$f" .js)
localsearch search --disable-snippets "$n" | grep node_modules   # não pode imprimir nada
```

- [ ] **Step 6: Push e PR**

```bash
cd ~/dotfiles && git push -u origin feat/14-nautilus
gh pr create --base epic/nava --title "feat(home)!: #14 nautilus como gerenciador de arquivos" --body-file <corpo>
```
Corpo (português): o que muda (Nautilus, apps padrão no Nix, localsearch, gvfs/udisks2), como testar (Steps 3–5), `Closes #14`, e no fim:
```
BREAKING CHANGE: pastas passam a abrir no Nautilus em vez do VS Code, e o ~/.config/mimeapps.list vira gerenciado pelo home-manager: um padrão gravado por um app (ex.: "Sempre usar este app") se perde no próximo `up`; padrões novos se declaram em home/gab/files.nix. O arquivo antigo fica em mimeapps.list.backup.
```
seguido da linha de atribuição do Claude Code. Não mergear.
