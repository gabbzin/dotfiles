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

  # Zera ac_status/dc_status do acpi-tad (o driver só aceita 0). Ver limpa-alarme-acpi abaixo.
  limpaAlarmeAcpi = pkgs.writeShellScript "limpa-alarme-acpi" ''
    for f in /sys/bus/platform/devices/ACPI000E:*/ac_status /sys/bus/platform/devices/ACPI000E:*/dc_status; do
      [ -w "$f" ] && echo 0 > "$f"
    done
    exit 0
  '';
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

  # Bluetooth: nasce desligado; liga pelo toggle da barra ou do Control Center.
  # Duas armadilhas daqui:
  #   * Com powerOnBoot = false, o plugin KillSwitch do Blueman via o adaptador desligado e
  #     bloqueava o rádio no rfkill, e aí o toggle não ligava mais. Ele fica desativado no
  #     home/gab/hyprland.nix (dconf do blueman).
  #   * O chip RTL8852BU é instável: caía do barramento USB depois de desligado por software. A
  #     última queda no journal é de 17/11/2026 (de 24/11 a 01/01, 38 desligamentos sem nenhuma),
  #     mas em dezembro ainda houve falhas soltas (tx timeout, "download fw command failed").
  #     Se o toggle não ligar: `journalctl -b _TRANSPORT=kernel | grep -E "usb 1-4|hci0"`.
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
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

  # Tampa fechada na bateria: suspende e, se passar de 30 min, hiberna.
  # Motivo: às vezes o s2idle do AMD não chega no sono profundo do hardware
  # (/sys/power/suspend_stats/last_hw_sleep ≈ 0 numa suspensão de 1h+) e o note
  # esquenta na mochila. Hibernando, ele desliga de verdade depois do prazo.
  services.logind.settings.Login.HandleLidSwitch = "suspend-then-hibernate";
  systemd.sleep.settings.Sleep.HibernateDelaySec = "30min";

  # Desliga o watchdog do logind (padrão: 3 min). Em 02/01/2027, na volta de 2h35 de suspensão,
  # o systemd o matou por "Watchdog timeout". Com o logind reiniciado, o SDDM abriu outro login
  # na tty1 por cima da sessão viva (tty2), e cada senha aceita caía no login de novo.
  # Custo: se o logind travar de verdade, o systemd não o reinicia sozinho.
  systemd.services.systemd-logind.serviceConfig.WatchdogSec = 0;

  # Hibernação grava a RAM na partição de swap (~8,8 GiB; o kernel comprime e
  # enxuga a imagem pra caber). O swapfile de 16 GiB exigiria resume_offset.
  boot.resumeDevice = "/dev/disk/by-uuid/03509078-10db-4e02-97c3-604dabd68124";

  # A tela de login (SDDM) não tem idle: o hypridle só roda dentro do Hyprland.
  # Sem isto a máquina fica ligada para sempre no greeter (foi o que esvaziou a
  # bateria em 04/12). Sem nenhuma sessão de usuário por 15 min, suspende.
  systemd.services.greeter-idle-suspend = {
    description = "Suspende a máquina ociosa na tela de login";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "greeter-idle-suspend" ''
        # Sessão de usuário (Hyprland, TTY, SSH...) existe? Então o idle é com o hypridle.
        for id in $(${pkgs.systemd}/bin/loginctl list-sessions --no-legend | ${pkgs.gawk}/bin/awk '{print $1}'); do
          class=$(${pkgs.systemd}/bin/loginctl show-session "$id" -p Class --value 2>/dev/null)
          if [ "$class" = "user" ]; then
            ${pkgs.coreutils}/bin/rm -f /run/greeter-idle.stamp
            exit 0
          fi
        done

        # Só no greeter: começa a contar agora e suspende 15 min depois.
        if [ ! -e /run/greeter-idle.stamp ]; then
          ${pkgs.coreutils}/bin/touch /run/greeter-idle.stamp
          exit 0
        fi
        age=$(( $(${pkgs.coreutils}/bin/date +%s) - $(${pkgs.coreutils}/bin/stat -c %Y /run/greeter-idle.stamp) ))
        if [ "$age" -ge 900 ]; then
          ${pkgs.coreutils}/bin/rm -f /run/greeter-idle.stamp
          exec ${pkgs.systemd}/bin/systemctl suspend-then-hibernate
        fi
      '';
    };
  };

  systemd.timers.greeter-idle-suspend = {
    description = "Confere a cada minuto se o greeter está ocioso";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5min";
      OnUnitActiveSec = "1min";
      AccuracySec = "30s";
    };
  };

  # O alarme do suspend-then-hibernate cai no relógio do ACPI (acpi-tad, ACPI000E, que é o
  # rtc0 e o "ACDC" do /proc/acpi/wakeup). Quando o timer acorda o note, o firmware marca
  # "expirou e acordou" (ac_status/dc_status = 0x03) e ninguém limpa. Com a marca de pé, todo
  # poweroff ou hibernação religa sozinho uns 20 s depois, e o timer não dispara de novo.
  # Limpa a marca no boot, no desligamento e antes e depois de cada sono (inclusive entre o
  # suspend e o hibernate do suspend-then-hibernate).
  systemd.services.limpa-alarme-acpi = {
    description = "Limpa a marca de despertar do relógio de alarme do ACPI";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = limpaAlarmeAcpi;
      ExecStop = limpaAlarmeAcpi;
    };
  };
  environment.etc."systemd/system-sleep/limpa-alarme-acpi".source = limpaAlarmeAcpi;

  # Digital (ELAN 04f3:0c8c): sudo e tela de bloqueio (o bloqueio do Caelestia usa o próprio
  # PAM, assets/pam.d/fprint).
  # Se fprintd-enroll disser "no devices", ligar tod: services.fprintd.tod.enable = true.
  services.fprintd.enable = true;
  # Login (SDDM, que é só `substack login`) fica com senha de propósito: entrando pela digital o
  # PAM não recebe a senha, o gnome-keyring não destrava e pede a senha de novo na sessão.
  security.pam.services.login.fprintAuth = false;
  security.pam.services.greetd.fprintAuth = true;
  security.pam.services.sudo.fprintAuth = true;

  # Se a tela bloqueia na hora de suspender (tampa fechada), o fprintd fica preso no "identify"
  # que o suspend interrompeu ("Cannot run while suspended") e, ao acordar, toda tentativa de
  # digital falha (PAM código 9) até reiniciar o serviço. Ele é ativado sob demanda: parando ao
  # acordar, a próxima tentativa do bloqueio sobe um fprintd limpo.
  powerManagement.resumeCommands = "${pkgs.systemd}/bin/systemctl stop fprintd.service || true";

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
