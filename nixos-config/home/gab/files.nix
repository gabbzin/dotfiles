# Arquivos (#14): Nautilus como gerenciador de arquivos e os apps padrão declarados no Nix.
#
# O ~/.config/mimeapps.list passa a ser gerado aqui. Antes ele era mexido à mão e só tinha o
# navegador e os handlers de esquema; a pasta abria no VS Code só porque o code.desktop era o
# primeiro app registrado para inode/directory. Um padrão novo agora entra nesta lista.
{ pkgs, ... }:

{
  home.packages = [ pkgs.nautilus ];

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
}
