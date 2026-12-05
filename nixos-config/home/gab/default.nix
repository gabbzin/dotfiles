# Home do gab. Só importa os módulos. Otimização global de pkgs fica aqui.
{ caelestia-shell, claude-desktop, ... }:

{
  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "backup";

  home-manager.users.gab = {
    imports = [
      ./caelestia.nix
      ./hyprland.nix
      ./night-light.nix
      ./fish.nix
      ./terminal.nix
      ./kitty.nix
      ./nvim.nix
      ./editors.nix
      ./tools.nix
      ./packages.nix
      ./files.nix
    ];
  };

  home-manager.extraSpecialArgs = { inherit caelestia-shell claude-desktop; };
}
