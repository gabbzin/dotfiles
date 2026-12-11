# Sistema base. Espelho do antigo /etc/nixos/configuration.nix, sem mudar comportamento.
# Etapa 1: só reorganiza. Customizações entram nas próximas etapas.
{ pkgs, lib, ... }:

{
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Kernel mais recente (amdgpu novo p/ Radeon 680M). Para voltar ao LTS, remover esta linha.
  boot.kernelPackages = pkgs.linuxPackages_latest;

  networking.networkmanager.enable = true;

  time.timeZone = "America/Sao_Paulo";

  i18n.defaultLocale = "pt_BR.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "pt_BR.UTF-8";
    LC_IDENTIFICATION = "pt_BR.UTF-8";
    LC_MEASUREMENT = "pt_BR.UTF-8";
    LC_MONETARY = "pt_BR.UTF-8";
    LC_NAME = "pt_BR.UTF-8";
    LC_NUMERIC = "pt_BR.UTF-8";
    LC_PAPER = "pt_BR.UTF-8";
    LC_TELEPHONE = "pt_BR.UTF-8";
    LC_TIME = "pt_BR.UTF-8";
  };

  services.xserver.xkb = {
    layout = "br";
    variant = "";
  };
  console.keyMap = "br-abnt2";

  virtualisation.docker.enable = true;
  virtualisation.virtualbox.host.enable = true;

  users.users."gab" = {
    isNormalUser = true;
    description = "Gabriel";
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker"
      "vboxusers"
    ];
    packages = with pkgs; [ ];
    shell = pkgs.fish;
  };

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  
  nixpkgs.config = {
    allowUnfree = true;

    permittedInsecurePackages = [
      "ventoy-1.1.17"
      "ventoy-1.1.18"
    ];
  };

  programs.fish.enable = true;

  services.tailscale.enable = true;
  services.flatpak.enable = true;

  # Firmware e BIOS pelo LVFS: `fwupdmgr refresh && fwupdmgr get-updates`, depois `fwupdmgr update`.
  services.fwupd.enable = true;

  networking.firewall.checkReversePath = "loose";
  networking.firewall.allowedUDPPorts = [ 41641 ];
  networking.firewall.allowedTCPPorts = [ 22 ];

  services.openssh.enable = true;
  systemd.services.sshd.wantedBy = lib.mkForce [ ];

  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };

  # Seletor de arquivos (#14): o Nautilus 51 implementa o FileChooser do portal, mas não instala
  # o .portal dele. Sem isto, anexar um arquivo (navegador, Discord, …) abria o seletor antigo do
  # GTK3, do portal gtk. O Nautilus vem do home/gab/files.nix e sobe pelo D-Bus quando chamado.
  # O resto continua com o hyprland e o gtk (a mesma ordem do hyprland-portals.conf); o gtk só
  # assume o seletor se o nautilus.portal sumir.
  xdg.portal = {
    extraPortals = [
      (pkgs.writeTextDir "share/xdg-desktop-portal/portals/nautilus.portal" ''
        [portal]
        DBusName=org.gnome.Nautilus
        Interfaces=org.freedesktop.impl.portal.FileChooser;
      '')
    ];
    config.hyprland = {
      default = [ "hyprland" "gtk" ];
      "org.freedesktop.impl.portal.FileChooser" = [ "nautilus" "gtk" ];
    };
  };

  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --time 0 --remember --remember-session --user gab --cmd \"uwsm start hyprland-uwsm.desktop\"";
        user = "greeter";
      };
    };
  };

  programs.nix-ld.enable = true;

  services.gnome.gnome-keyring.enable = true;
  services.gnome.gcr-ssh-agent.enable = false;
  programs.dconf.enable = true;

  # Índice de arquivos do GNOME (#14): usado pelo Nautilus e pela Command Bar (#11).
  # O que entra no índice fica no home/gab/files.nix (dconf do miner).
  services.gnome.localsearch.enable = true;
  services.gnome.tinysparql.enable = true;
  # O miner não sobe sozinho fora do GNOME: o autostart dele é OnlyShowIn=GNOME;KDE;XFCE;…
  # e a unidade não tem [Install] (só ativação D-Bus). Sobe com a sessão gráfica (UWSM), e só
  # depois dela: a unidade tem ConditionEnvironment=XDG_SESSION_CLASS=user, variável que o UWSM
  # importa no início da sessão. Partindo antes, a condição falha e a unidade é pulada em silêncio.
  systemd.user.services.localsearch-3 = {
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
  };

  # Lixeira, pendrive, celular e rede no Nautilus.
  services.gvfs.enable = true;
  services.udisks2.enable = true;

  # A ativação do home-manager roda no boot, antes do login: sem XDG_RUNTIME_DIR e com um D-Bus
  # temporário (dbus-run-session do dconfSettings). O dconf, carregando o módulo do gvfs, subia o
  # gvfsd ali; sem XDG_RUNTIME_DIR ele montava o FUSE em ~/.gvfs e morria com o barramento,
  # deixando uma montagem morta ("Conexão recusada" no Nautilus e o localsearch sem indexar a home).
  # A ativação não precisa do gvfs: arquivos locais bastam.
  systemd.services.home-manager-gab.environment.GIO_USE_VFS = "local";

  # gpu-screen-recorder exige cap_sys_admin no gsr-kms-server (store é
  # read-only: setcap direto impossível). Wrapper com a capability.
  security.wrappers.gsr-kms-server = {
    owner = "root";
    group = "root";
    capabilities = "cap_sys_admin+ep";
    source = "${pkgs.gpu-screen-recorder}/bin/gsr-kms-server";
  };

  # AnyDesk não assistido: daemon como root (o pacote nix não traz o service).
  # Após o switch: sudo anydesk --set-password (senha de acesso) e anota o ID.
  systemd.services.anydesk = {
    description = "AnyDesk";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${pkgs.anydesk}/bin/anydesk --service";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # Steam (Radeon 680M: Mesa/RADV, sem nada de NVIDIA). O módulo já liga
  # hardware.graphics.enable32Bit e hardware.steam-hardware, e o pipewire.alsa
  # de 32 bits. Heroic continua no home/gab/packages.nix para jogos da Epic/GOG.
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
  };

  
  fonts.packages = with pkgs; [
    material-symbols
    nerd-fonts.jetbrains-mono
    nerd-fonts.caskaydia-cove
    cascadia-code
  ];

  
  environment.systemPackages = with pkgs; [
    vim # reserva: root/TTY sem home-manager
    git # root usa no rebuild (flake é repo git)
    curl
    wget
    anydesk # daemon root + `sudo anydesk --set-password`
    powertop # via sudo (secure_path não inclui o home)
    docker # daemon do sistema; CLI p/ todos
    # O pty.node (node-pty) do pacote vem sem libstdc++ no RUNPATH → o servidor
    # morre em loop e a janela nunca abre. Wrapper injeta a lib (sem rebuild).
    # (t3code é um symlinkJoin: overrideAttrs no postBuild é ignorado, por isso
    # embrulhamos num symlinkJoin nosso.)
    (symlinkJoin {
      name = "t3code-${t3code.version}";
      paths = [ t3code ];
      nativeBuildInputs = [ makeBinaryWrapper ];
      postBuild = ''
        for program in "$out/bin"/*; do
          wrapProgram "$program" --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ stdenv.cc.cc.lib ]}
        done
      '';
    })
    antigravity-ide
    antigravity-cli
    bibata-cursors
    adwaita-icon-theme
  ];
}
