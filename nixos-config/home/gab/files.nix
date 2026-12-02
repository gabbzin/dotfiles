# Arquivos (#14): Nautilus como gerenciador de arquivos e os apps padrão declarados no Nix.
#
# O ~/.config/mimeapps.list passa a ser gerado aqui. Antes ele era mexido à mão e só tinha o
# navegador e os handlers de esquema; a pasta abria no VS Code só porque o code.desktop era o
# primeiro app registrado para inode/directory. Um padrão novo agora entra nesta lista.
{ pkgs, lib, ... }:

{
  home.packages = [
    pkgs.nautilus
    pkgs.xdg-terminal-exec
  ];

  # Apps de terminal (Terminal=true no .desktop, ex.: nvim e vim) abertos pelo Nautilus ou pelo
  # "Abrir com" da Command Bar (#11): o GLib 2.90 só conhece xdg-terminal-exec e gnome-terminal
  # para isso. O xdg-terminal-exec lê esta lista e abre no kitty.
  xdg.configFile."xdg-terminals.list".text = "kitty.desktop\n";

  # O que o localsearch indexa (o serviço é ligado no modules/system/core.nix): a home inteira,
  # com subpastas. Pastas e arquivos ocultos ficam fora por padrão. Os repositórios git entram
  # (o padrão ignora qualquer pasta com .git); as pastas geradas, não.
  dconf.settings."org/freedesktop/tracker/miner/files" = {
    index-recursive-directories = [ "$HOME" ];
    index-single-directories = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;
    ignored-directories = [
      # padrão do localsearch
      "po"
      "CVS"
      "core-dumps"
      "lost+found"
      # gerado por build e gerenciador de pacotes
      "node_modules"
      "target"
      "dist"
      "build"
      "vendor"
    ];
    # Padrão sem o ".git".
    ignored-directories-with-content = [
      ".trackerignore"
      ".hg"
      ".nomedia"
    ];
  };

  # ~/SDKs guarda SDKs de ferramentas (Android, …): milhares de arquivos que só poluiriam a busca.
  # O .trackerignore tira a pasta inteira do índice, inclusive o que for adicionado depois.
  home.file."SDKs/.trackerignore".text = "";
  # O SDK do Android saiu de ~/Android/Sdk (o caminho que o Flutter procura sem a variável).
  home.sessionVariables.ANDROID_HOME = "$HOME/SDKs/Android/Sdk";

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "inode/directory" = "org.gnome.Nautilus.desktop";

      "text/html" = "brave-browser.desktop";
      "x-scheme-handler/http" = "brave-browser.desktop";
      "x-scheme-handler/https" = "brave-browser.desktop";
      "x-scheme-handler/about" = "brave-browser.desktop";
      "x-scheme-handler/unknown" = "brave-browser.desktop";

      "x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
      "x-scheme-handler/t3code" = "com.t3tools.T3Code.desktop";
    };
  };
  # Um app pode gravar no mimeapps.list (ex.: "Sempre usar este app" no Nautilus) e trocar o
  # symlink por um arquivo comum. Sem force, o próximo switch tentaria fazer backup e falharia
  # se o mimeapps.list.backup já existisse. Vale o que está declarado aqui.
  xdg.configFile."mimeapps.list".force = true;
}
