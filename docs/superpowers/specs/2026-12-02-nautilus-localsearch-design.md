# #14 Nautilus como gerenciador de arquivos (+ índice localsearch)

Parte do épico Nava (#17). Design curto: mudança pequena, um caminho só.

## Intenção
Trocar o Dolphin pelo Nautilus nas duas variantes e ligar o índice de arquivos do GNOME
(localsearch/tinysparql), que o Nautilus usa e que a Command Bar (#11) vai consultar.

## Metas
- Nautilus instalado e usado pelo atalho do explorador (`SUPER + E`, `vars.fileExplorer`).
- "Abrir pasta" em qualquer app cai no Nautilus (hoje `inode/directory` abre no VS Code).
- Apps padrão declarados no Nix (`xdg.mimeApps`), mantendo os de hoje; só a pasta muda.
- localsearch indexando a home inteira, menos o que é oculto ou gerado.

## Não-metas
- Mudar outros apps padrão (o `.sh` continua com o `kitty-open`; a Command Bar resolve
  a escolha pelo "Abrir com").
- Busca por conteúdo, extração de metadados pesada, ou indexar fora da home.

## Como (decidido)
- `home/gab/packages.nix`: sai `kdePackages.dolphin`, entra `nautilus`.
- `home/gab/hyprland.nix`: `fileExplorer = "nautilus"`.
- `xdg.mimeApps` no home-manager com os padrões atuais. O `~/.config/mimeapps.list` de hoje
  só tem o navegador e os handlers de esquema (Brave, `claude-cli`, `t3code`); o
  `inode/directory → VS Code` não está escrito em lugar nenhum, vem de o `code.desktop` ser o
  primeiro app registrado. O Nix passa a declarar essas 7 entradas mais
  `inode/directory = org.gnome.Nautilus.desktop`. O arquivo antigo sai do caminho pelo
  `home-manager.backupFileExtension = "backup"` que já existe (vira `mimeapps.list.backup`), e o
  arquivo gerado tem `force = true`: um app pode gravar nele (ex.: "Sempre usar este app" no
  Nautilus, `xdg-mime default`), mas a gravação se perde no próximo switch, sem quebrar o
  switch. Um padrão novo que deva ficar é declarado no Nix.
- NixOS: `services.gnome.localsearch.enable = true` e `services.gnome.tinysparql.enable = true`.
  **O miner não sobe sozinho no Hyprland**: o autostart dele é `OnlyShowIn=GNOME;KDE;XFCE;…`
  e a unidade `localsearch-3.service` não tem `[Install]` (só ativação D-Bus). Então:
  `systemd.user.services.localsearch-3` com `wantedBy`, `after` e `partOf` =
  `graphical-session.target`. O `after` é obrigatório: a condição da unidade
  (`XDG_SESSION_CLASS=user`) só passa a valer depois que o UWSM importa o ambiente da sessão.
- NixOS: `services.gvfs.enable = true` e `services.udisks2.enable = true` (decisão minha:
  hoje os dois estão desligados, e sem eles o Nautilus fica sem lixeira, sem montar pendrive
  e sem celular/rede).
- `dconf.settings."org/freedesktop/tracker/miner/files"`:
  - `index-recursive-directories = [ "$HOME" ]`, `index-single-directories = [ ]`
  - `ignored-directories`: padrão (`po`, `CVS`, `core-dumps`, `lost+found`) +
    `node_modules`, `target`, `dist`, `build`, `vendor`
  - `ignored-directories-with-content`: padrão **sem** `.git` (os 29 repositórios entram)
  - pastas e arquivos ocultos já ficam fora no localsearch.
  - `~/SDKs` (decidido depois da revisão): pasta para SDKs de ferramentas, fora do índice por um
    `~/SDKs/.trackerignore` declarado no Nix. O SDK do Android (~28 mil arquivos, quase metade do
    índice) saiu de `~/Android` para `~/SDKs/Android`, com `ANDROID_HOME` no caminho novo. O
    Android Studio, os `local.properties` e o AVD foram atualizados à mão (fora do repo).
  Medido em 2026-12-02: ~75 mil arquivos nesse recorte.

## Critérios de aceite
- "Abrir pasta" de qualquer app cai no Nautilus.
- `localsearch status` mostra a home indexada; um arquivo dentro de um repositório git
  aparece em `localsearch search <nome>`, e um de `node_modules` não.
- `BREAKING CHANGE:` no corpo do PR (o app padrão muda).

**PR:** `feat(home)!: #14 nautilus como gerenciador de arquivos`, para `epic/nava`.
