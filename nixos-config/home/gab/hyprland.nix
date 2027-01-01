# Hyprland = base Caelestia (files/hypr, cópia versionada do dots) + overrides seus.
# - hypr-vars.lua: fundido em variables.lua pelo hyprland.lua do Caelestia.
# - hypr-user.lua: executado por último (require no fim do hyprland.lua).
# Sincronizar com upstream: diff -r files/hypr ~/GitHub/caelestia/hypr
{ pkgs, ... }:

{
  xdg.configFile."hypr" = {
    source = ../../files/hypr;
    recursive = true;
  };

  # O blueman-applet (autostart no hypr-user.lua, abaixo) bloqueia o rádio no rfkill quando acha o
  # adaptador desligado, e o toggle da barra não desfaz isso. Sem o KillSwitch, o Bluetooth nasce
  # desligado (powerOnBoot = false no modules/system/hardware.nix) e liga normal pelo toggle.
  dconf.settings."org/blueman/general".plugin-list = [ "!KillSwitch" ];

  # layout-mode [scrolling|dwindle|toggle|status] (#15): troca o layout das janelas sem rebuild.
  # Grava a escolha em ~/.local/state/caelestia/layout (o general.lua lê no boot e em todo reload)
  # e aplica na hora. O tile "Colunas" do Control Center (Nava) chama este script.
  # O hyprctl vem do PATH da sessão, para casar com o Hyprland que está rodando.
  home.packages = [
    (pkgs.writeShellApplication {
      name = "layout-mode";
      runtimeInputs = [ pkgs.coreutils pkgs.libnotify ];
      text = ''
        state="$HOME/.local/state/caelestia/layout"
        current=scrolling
        if [ -r "$state" ] && [ "$(head -n1 "$state")" = dwindle ]; then current=dwindle; fi

        case "''${1:-status}" in
          status) echo "$current"; exit 0 ;;
          toggle) if [ "$current" = scrolling ]; then new=dwindle; else new=scrolling; fi ;;
          scrolling | dwindle) new="$1" ;;
          *)
            echo "uso: layout-mode scrolling|dwindle|toggle|status" >&2
            exit 2
            ;;
        esac

        mkdir -p "$(dirname "$state")"
        printf '%s\n' "$new" > "$state"
        hyprctl eval "hl.config({ general = { layout = \"$new\" } })" >/dev/null

        if [ "$new" = scrolling ]; then label="Colunas (scrolling)"; else label="Lado a lado (dwindle)"; fi
        notify-send -t 2000 "Layout" "$label" || true
      '';
    })
  ];

  # Apps reais desta máquina + seus atalhos (launcher SÓ SUPER+D).
  xdg.configFile."caelestia/hypr-vars.lua".text = ''
    return {
      terminal = "kitty",
      browser = "brave",
      editor = "code",
      fileExplorer = "nautilus",
      audioSettings = "pwvucontrol",

      cursorTheme = "Bibata-Modern-Ice",
      cursorSize = 24,

      kbLauncher = "SUPER + D",
      kbTerminal = { "SUPER + Return", "SUPER + T" },
      kbCloseWindow = "SUPER + Q",
      -- SUPER+D é do launcher (não mexe); modo de mensagens vai para SUPER+G.
      kbCommunicationWs = "SUPER + G",

      -- SUPER+U passa a alternar o monitor principal (ui-primary); "tirar do grupo" vai para SUPER+SHIFT+U.
      kbUngroup = "SUPER + SHIFT + U",

      windowGapsOut = 4,
      singleWindowGapsOut = 4,

      -- Trackpad (#15): 3 dedos na horizontal rolam as colunas do layout scrolling e 4 trocam de
      -- workspace (padrão do variables.lua). 3 dedos para cima/baixo continuam indo pro special.
    }
  '';

  # Resgates do dotfile antigo (dotfiles/hyprland, em análise).
  xdg.configFile."caelestia/hypr-user.lua".text = ''
    -- ALT+F4 também fecha a janela (hábito Windows).
    hl.bind("ALT + F4", hl.dsp.window.close(), { description = "Janelas: fecha a janela" })

    -- JARVIS: sem trava de workspace (regras removidas de propósito).
    -- O jarvis instancia direto no ws via exec_cmd com workspace.
    -- Spotify continua no special:music (padrão do Caelestia em rules.lua, SUPER+M puxa).

    -- JARVIS: SUPER+J abre o setup direto, SUPER+SHIFT+J é push-to-talk.
    -- Caminho absoluto porque o Hyprland não herda o PATH do fish.
    hl.bind("SUPER + J", hl.dsp.exec_cmd("/home/gab/.local/bin/jarvis"), { description = "Apps: Jarvis" })
    hl.bind("SUPER + SHIFT + J", hl.dsp.exec_cmd("/home/gab/.local/bin/jarvis-push"), { description = "Apps: Jarvis, aperte e fale" })
    -- Tecla Copilot do ThinkPad (wev: SUPER+SHIFT+key201 XF86Assistant).
    -- Sozinha = setup direto; com ALT segurado = push-to-talk.
    hl.bind("SUPER + SHIFT + XF86Assistant", hl.dsp.exec_cmd("/home/gab/.local/bin/jarvis"))
    hl.bind("SUPER + SHIFT + ALT + XF86Assistant", hl.dsp.exec_cmd("/home/gab/.local/bin/jarvis-push"))

    -- SUPER+Return abre o kitty limpo (kbTerminal); SUPER+ALT+Return
    -- pergunta o nome antes (kitty-title). Dentro do kitty, o rename
    -- continua no Ctrl+Shift+Alt+T nativo.
    hl.bind("SUPER + ALT + Return", hl.dsp.exec_cmd("kitty-title"), { description = "Apps: terminal com nome" })

    -- SUPER+SHIFT+F: "preenche a tela mantendo a barra". Se a janela estiver flutuante,
    -- deixa de flutuar e maximiza; se não, alterna maximizado (SUPER+F segue sendo fullscreen).
    hl.bind("SUPER + SHIFT + F", function()
      local a = hl.get_active_window()
      if a and a.floating then
        hl.dispatch(hl.dsp.window.float())
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized" }))
      else
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized" }))
      end
    end, { description = "Janelas: preenche a tela mantendo a barra" })

    -- SUPER+ALT+setas (#55) agora vive no keybinds.lua: ←/→ foco na coluna, ↑/↓ workspace.

    -- Tampa do notebook: switch:on = tampa fechada, switch:off = aberta (testado em runtime com log).
    -- Fechar: eDP-1 sai do ar e o Hyprland re-aloca os workspaces dele pro monitor externo.
    -- Abrir: eDP-1 volta no modo preferred (os workspaces ficam onde estão).
    -- Junto com isso, a barra do shell acompanha: vai para o externo ao fechar e volta ao abrir.
    hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd(
      "hyprctl keyword monitor eDP-1,disable; /etc/profiles/per-user/gab/bin/ui-primary lid-close"
    ))
    hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd(
      "hyprctl keyword monitor eDP-1,preferred,auto,1; /etc/profiles/per-user/gab/bin/ui-primary lid-open"
    ))

    -- SUPER+SHIFT+I: liga/desliga o "manter acordado" (caffeine): tela sem bloquear/apagar
    -- (o ícone de café na barra mostra o estado). Caminho absoluto: o Hyprland não herda o PATH do fish.
    hl.bind("SUPER + SHIFT + I", hl.dsp.exec_cmd("/etc/profiles/per-user/gab/bin/keep-awake toggle"), { description = "Sistema: manter acordado (caffeine)" })

    -- SUPER+U: alterna o monitor principal (o outro vira auxiliar, só com apps).
    hl.bind("SUPER + U", hl.dsp.exec_cmd("/etc/profiles/per-user/gab/bin/ui-primary toggle"), { description = "Sistema: troca o monitor principal" })

    -- Foco/workspace em outro monitor não pode teleportar o mouse (os atalhos de workspace
    -- agem no monitor principal mesmo com o mouse no auxiliar).
    hl.config({
      cursor = { no_warps = true },
    })

    -- Monitor externo Samsung em 100 Hz (o "preferred" dele é 60 Hz).
    hl.monitor({
      output   = "desc:Samsung Electric Company LS24D300G",
      mode     = "1920x1080@100",
      position = "auto",
      scale    = 1,
    })

    -- Teclado ABNT2 (o input.lua do Caelestia fixa "us").
    hl.config({
      input = {
        kb_layout = "br",
        kb_variant = "abnt2",
      },
    })

    -- Scroll natural no touchpad (padrão do Caelestia; explícito aqui pra travar o comportamento).
    hl.config({
      input = {
        touchpad = { natural_scroll = true },
      },
    })

    -- Agente de pareamento bluetooth (registra agent no BlueZ; sem ele Pairable=no).
    -- O módulo Bluetooth do Caelestia usa Quickshell.Bluetooth direto, o applet é só o agent + tray.
    hl.exec_cmd("blueman-applet")
  '';
}
