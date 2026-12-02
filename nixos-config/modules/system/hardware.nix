# Hardware / energia / áudio / bluetooth — tudo versionado aqui.
# Motivo: Quickshell (Battery.qml, PowerProfile.qml, SystemStatus.qml) usa
# Quickshell.Services.UPower, que exige o daemon UPower ativo.
# Sem services.upower.enable, a bateria existe no kernel (/sys/class/power_supply/BAT0)
# mas aparece como "No battery / Unknown" no Hyprland.
{ pkgs, ... }:
let
  # Limite de carga do ThinkPad (80/85/90/95). Troca aqui + rebuild.
  # Começa a recarregar 5 pontos abaixo do limite (evita micro-ciclos no topo).
  chargeLimit = 80;
  chargeStart = chargeLimit - 5;

  # Carga completa (#38): `on` sobe o limite para 100%, `off` volta ao limite acima.
  # O tile do Control Center chama este script; o udev chama o `off` ao tirar da tomada.
  batteryFullCharge = pkgs.writeShellApplication {
    name = "battery-full-charge";
    text = ''
      CHARGE_LIMIT=${toString chargeLimit}
      CHARGE_START=${toString chargeStart}
    '' + builtins.readFile ../../files/battery/battery-full-charge.sh;
  };
  bat = "/sys/class/power_supply/BAT0";
in
{
  # Bateria: UPower + power-profiles-daemon + powerManagement
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;
  powerManagement.enable = true;

  # Teto de carga via sysfs do thinkpad_acpi (oneshot tardio: sysfs já existe).
  # Também libera os dois arquivos de limiar para o grupo wheel: o tile "Carga completa" do
  # Control Center grava neles sem senha. Nada além deles fica gravável.
  # Runtime (sem rebuild): battery-full-charge on|off|status
  systemd.services.battery-charge-limit = {
    description = "Limita carga da bateria (ThinkPad)";
    wantedBy = [ "multi-user.target" ];
    serviceConfig.Type = "oneshot";
    # Fica "ativo" depois de rodar: assim o switch o reinicia quando o script muda (senão só no boot).
    serviceConfig.RemainAfterExit = true;
    script = ''
      for f in ${bat}/charge_control_start_threshold ${bat}/charge_control_end_threshold; do
        ${pkgs.coreutils}/bin/chgrp wheel "$f"
        ${pkgs.coreutils}/bin/chmod g+w "$f"
      done
      ${batteryFullCharge}/bin/battery-full-charge off
    '';
  };
  # Carga completa volta ao limite quando o carregador sai (mesmo com o shell fechado).
  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", KERNEL=="AC", ACTION=="change", ATTR{online}=="0", RUN+="${batteryFullCharge}/bin/battery-full-charge off"
  '';

  # Áudio: PipeWire explícito e versionado (wpctl/wireplumber usados nos keybinds).
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };

  # Bluetooth: sempre ligado no boot. Já tentamos um bluetooth-power-off.service
  # (bluetoothctl power off no boot), mas o chip RTL8852BU tem um bug conhecido:
  # desligar o controlador via software derruba o rádio do barramento USB
  # (~20s depois), e aí o toggle da barra não recupera o adaptador. Em idle, sem
  # nada conectado, o rádio entra em modo de baixo consumo por conta própria.
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services.blueman.enable = true;
  nixpkgs.overlays = [
    (final: prev: {
      blueman = prev.blueman.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace blueman/plugins/applet/ConnectionNotifier.py \
            --replace-fail 'notification.set_notification_icon("battery")' 'pass'
        '';
      });
    })
  ];

  # Tampa fechada na tomada: só bloqueia, não suspende (os processos seguem rodando).
  # Na bateria continua suspendendo. Com monitor externo ("docked") o padrão já é ignorar.
  services.logind.settings.Login.HandleLidSwitchExternalPower = "lock";

  # Digital (ELAN 04f3:0c8c): login por senha (SDDM) + sudo com digital.
  # Se fprintd-enroll disser "no devices", ligar tod: services.fprintd.tod.enable = true.
  services.fprintd.enable = true;
  security.pam.services.login.fprintAuth = false;
  security.pam.services.greetd.fprintAuth = true;
  security.pam.services.sudo.fprintAuth = true;

  # Ferramentas CLI usadas pelos atalhos QML/keybinds — antes ausentes no PATH:
  # brightnessctl (XF86MonBrightness*), playerctl (mídia), upower (debug),
  # grim+slurp (Print), wl-clipboard+cliphist (clipboard), pwvucontrol (audioSettings do Caelestia).
  environment.systemPackages = with pkgs; [
    upower
    brightnessctl
    playerctl
    grim
    slurp
    wl-clipboard
    cliphist
    pwvucontrol
    cava # visualizador de áudio do widget de mídia (Audio.cava)
    batteryFullCharge # tile "Carga completa" do Control Center (#38)
  ];
}
