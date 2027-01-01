# Caelestia = prioridade para Hyprland (base).
# Etapa 2 vai adicionar hypr-vars.lua (kitty, SUPER+D) + hypr-user.lua (atalhos resgatados).
{ caelestia-shell, config, pkgs, lib, ... }:

let
  # Settings base do shell (visual "default"). Cada variante de UI vira um JSON em
  # ~/.config/caelestia/variants/<nome>.json; o script `ui-variant` copia o escolhido
  # para ~/.config/caelestia/shell.json (arquivo gravável, não symlink da store).
  baseSettings = {
    # Barra: mostra só o nome do programa (último segmento após " - "),
    # em vez do título completo da janela.
    bar.activeWindow.compact = true;
    bar.clock.showDate = true;
    bar.clock.showSeconds = false;
    sidebar.enabled = true;
    notifs.expire = true;
    # Seus wallpapers viram a galeria do launcher (SUPER+D > ">wallpaper ").
    paths.wallpaperDir = "/home/gab/images/wallpapers";
    # Mais miniaturas visíveis de uma vez (ímpar; tela limita o máximo real).
    launcher.maxWallpapers = 9;
    # Sem moldura na tela: só a barra lateral.
    border.thickness = 0;
    border.rounding = 0;
    # Bluetooth: um ícone só. Ativo o Status da própria barra (abre popout de
    # conexões); o ícone de tray do blueman-applet fica escondido (o applet
    # continua rodando como agente de pareamento).
    bar.statusIcons = [
      { id = "lockStatus"; enabled = true; }
      { id = "audio"; enabled = false; }
      { id = "microphone"; enabled = false; }
      { id = "kbLayout"; enabled = false; }
      # Manter acordado (caffeine): id próprio deste fork, ver KeepAwakeStatus.qml.
      { id = "idleInhibitor"; enabled = true; }
      { id = "network"; enabled = true; }
      { id = "bluetooth"; enabled = true; }
      { id = "battery"; enabled = true; }
    ];
    bar.tray.hiddenIcons = [ "blueman" "blueman-tray" ];
    # TRIAGE crash do dashboard: aba de mídia religada a pedido; se o
    # SIGKILL voltar ao abrir o painel, o gatilho é o widget de mídia.
    dashboard.showMedia = true;
    # Dashboard religado (precisa do % da bateria); crash em investigação.
    dashboard.enabled = true;
    # Ocioso: os mesmos passos do padrão do Caelestia (bloqueia em 3 min, apaga a tela em 5),
    # mas a suspensão dos 10 min só vale na bateria. Na tomada, a tela bloqueia e apaga e os
    # processos seguem rodando. A lista substitui a padrão inteira, por isso repete as três etapas.
    general.idle.timeouts = [
      { timeout = 180; idleAction = "lock"; }
      { timeout = 300; idleAction = "dpms off"; returnAction = "dpms on"; }
      { timeout = 600; idleAction = [ "suspendThenHibernate" ]; inhibitWhenCharging = true; }
    ];
    # Visual base em vidro: superfícies do shell translúcidas (o Caelestia liga o
    # blur do caelestia-drawers sozinho quando transparency.enabled = true).
    appearance.transparency = {
      enabled = true;
      base = 0.6;
      layers = 0.35;
    };
  };

  # Dock (#12), nas duas variantes: ~/.config/caelestia/dock.json, recarregado ao vivo.
  # logo: ícone do tema no começo da dock, só decorativo ("" esconde).
  # pinned: ids de .desktop (sem a extensão), na ordem da dock.
  # metrics: cpu, cpuTemp, memory, gpu, gpuTemp, storage (na ordem; [] esconde o canto).
  # cat: "music" (anima com música, no ritmo), "always" ou "off".
  # gif: caminho do GIF do gato ("" = o bongocat do Caelestia; aceita ~).
  dock = {
    logo = "nix-snowflake";
    pinned = [ "brave-browser" "kitty" "code" ];
    metrics = [ "cpu" "memory" "cpuTemp" ];
    cat = "music";
    # Kakashi (arquivo local, fora do repositório).
    gif = "~/gifs/kakshi.gif";
  };

  # Claude Code no shell: o Clawd reage aos eventos do Claude Code na dock e na barra do topo,
  # nas duas variantes. ~/.config/caelestia/claude.json, recarregado ao vivo (logic.js do claude/).
  # dock: na dock, no lugar do gato enquanto houver sessão aberta.
  # bar: na barra do topo, até a primeira escolha no Control Center ("Clawd na barra"), que vale daí em diante.
  # sleepMinutes: parado por esse tempo, ele dorme.
  # gifs: GIF de cada estado; estado sem GIF usa o do idle. Os do Clawd saem do `clawd-gifs`
  # (uma vez só; baixa do clawd-pet para ~/gifs/clawd, fora do repositório: a arte não é nossa).
  claude = {
    dock = true;
    bar = true;
    sleepMinutes = 10;
    gifs = lib.mapAttrs (_: name: "~/gifs/clawd/${name}.gif") {
      idle = "idle";
      greeting = "wave"; # sessão nova (passageiro)
      thinking = "work_read"; # prompt enviado, entre uma ferramenta e outra
      working = "work"; # Bash, Edit, Write e o resto
      reading = "work_read"; # Read
      searching = "work_search"; # Grep, Glob, WebSearch, WebFetch
      attention = "attention"; # pedido de permissão
      compacting = "dance";
      celebrating = "celebrate"; # terminou a resposta (passageiro)
      error = "startled"; # a resposta falhou (passageiro)
      sleeping = "sleep";
    };
  };

  # Hook do Claude Code: repassa cada evento para o IPC "claude" do shell. Só o nome do evento, o id
  # da sessão, o nome da ferramenta e o tipo do aviso (nada de prompt, comando ou arquivo).
  # Sempre sai com 0 e em até 2 s: com o shell fechado, o Claude Code segue normal.
  # Fala com o shell pelo `caelestia-shell ipc` do próprio pacote (o mesmo -p da instância rodando):
  # `qs` não está no PATH, e `qs -c caelestia` procuraria uma config com esse nome, que não existe aqui.
  claudeShellHook = pkgs.writeShellApplication {
    name = "claude-shell-hook";
    runtimeInputs = [ pkgs.coreutils pkgs.jq config.programs.caelestia.package ];
    text = ''
      # Separador \x1f (não é espaço em branco): com tab, o `read` juntaria campos vazios.
      IFS=$'\x1f' read -r event session tool kind < <(
        jq -r '[.hook_event_name, .session_id, .tool_name, .notification_type] | map(. // "" | tostring) | join("\u001f")' 2>/dev/null
      ) || exit 0
      [ -n "$event" ] || exit 0
      timeout 2 caelestia-shell ipc call claude event "$event" "$session" "$tool" "$kind" >/dev/null 2>&1 || true
    '';
  };

  # Eventos ligados ao hook. "*" = matcher das ferramentas (todas).
  claudeHookEvents = {
    SessionStart = null;
    SessionEnd = null;
    UserPromptSubmit = null;
    PreToolUse = "*";
    PostToolUse = "*";
    PostToolUseFailure = "*";
    PermissionRequest = "*";
    Notification = null;
    PreCompact = null;
    Stop = null;
    StopFailure = null;
  };
  claudeHooks = lib.mapAttrs (_: matcher:
    [ ({ hooks = [ { type = "command"; command = "${claudeShellHook}/bin/claude-shell-hook"; async = true; timeout = 5; } ]; }
      // lib.optionalAttrs (matcher != null) { inherit matcher; }) ]
  ) claudeHookEvents;

  # clawd-demo: passa o Clawd por todos os estados, na ordem de uma sessão (para mostrar a dock e a
  # barra sem abrir o Claude Code). Usa uma sessão falsa no IPC "claude" e a encerra no fim (ou no
  # Ctrl+C). Começa com `reset`: sessões reais mais urgentes esconderiam a demo; elas voltam sozinhas
  # no próximo evento do Claude Code. Os passageiros (greeting 3 s, celebrating 5 s, error 6 s)
  # voltam a idle antes se o tempo por estado for maior que o deles.
  clawdDemo = pkgs.writeShellApplication {
    name = "clawd-demo";
    runtimeInputs = [ pkgs.coreutils config.programs.caelestia.package ];
    text = ''
      uso="Uso: clawd-demo [segundos por estado, padrão 3] [-l|--loop]"
      hold=3
      loop=0
      for arg in "$@"; do
        case "$arg" in
          -l|--loop) loop=1 ;;
          -h|--help) echo "$uso"; exit 0 ;;
          *)
            if [[ "$arg" =~ ^[0-9]+([.][0-9]+)?$ ]]; then hold=$arg
            else echo "$uso" >&2; exit 2
            fi ;;
        esac
      done

      session=clawd-demo
      ipc() { timeout 2 caelestia-shell ipc call claude "$@"; }
      send() { ipc event "$1" "$session" "''${2:-}" "''${3:-}" >/dev/null; }

      if ! ipc current >/dev/null 2>&1; then
        echo "clawd-demo: o shell não respondeu ao IPC \"claude\" (o caelestia está rodando?)" >&2
        exit 1
      fi
      [ -d "$HOME/gifs/clawd" ] || echo "clawd-demo: ~/gifs/clawd não existe; rode clawd-gifs antes" >&2

      trap 'send SessionEnd 2>/dev/null || true' EXIT
      trap 'echo; exit 130' INT TERM

      # rótulo, depois evento, ferramenta e tipo do aviso (como o claude-shell-hook manda).
      step() {
        local label=$1
        shift
        send "$@"
        printf '  %-12s %s\n' "$(ipc current)" "$label"
        sleep "$hold"
      }

      demo() {
        step "sessão nova" SessionStart
        # idle não tem evento próprio: sessão recriada por um evento que não muda o estado.
        send SessionEnd
        step "parado, esperando o prompt" Demo
        step "prompt enviado" UserPromptSubmit
        step "lendo um arquivo" PreToolUse Read
        step "procurando" PreToolUse Grep
        step "rodando uma ferramenta" PreToolUse Bash
        step "pedindo permissão" PermissionRequest Bash
        step "compactando o contexto" PreCompact
        step "a resposta falhou" StopFailure
        step "terminou a resposta" Stop
        step "esperando há um tempo" Notification "" idle_prompt
      }

      ipc reset >/dev/null
      echo "Clawd: todos os estados, $hold s cada (Ctrl+C para parar)"
      demo
      while [ "$loop" = 1 ]; do
        send SessionEnd
        echo "  ---"
        demo
      done
    '';
  };

  # clawd-gifs: baixa os GIFs do Clawd e deixa o fundo transparente (ver o script).
  clawdGifs = pkgs.writers.writePython3Bin "clawd-gifs" {
    libraries = [ pkgs.python3Packages.pillow ];
    flakeIgnore = [ "E501" ];
  } (builtins.readFile ../../files/caelestia/claude/clawd-gifs.py);

  # Seletor de IDE (Super + I, #25). A ordem vira o atalho numérico (1, 2, 3...).
  # `icon` é o nome do ícone do tema (o mesmo do Icon= do .desktop).
  vscodeProfiles = [ "Frontend" "Full Stack TS" ];
  idePicker =
    [ { name = "VS Code"; icon = "vscode"; command = [ "code" ]; } ]
    ++ map (p: { name = "VS Code · ${p}"; icon = "vscode"; command = [ "code" "--profile" p ]; }) vscodeProfiles
    ++ [
      { name = "Zed"; icon = "zed"; command = [ "zeditor" ]; }
      { name = "Cursor"; icon = "cursor"; command = [ "cursor" ]; }
      { name = "Neovim"; icon = "nvim"; command = [ "kitty" "nvim" ]; }
    ];

  # Dados lentos do card (versões, geração, pacotes, disco, tag dos dotfiles), em JSON.
  systemCardInfo = pkgs.writeShellApplication {
    name = "system-card-info";
    # Sem o git: ele entraria na frente do git em uso, e o card mostraria a versão errada.
    runtimeInputs = [ pkgs.coreutils pkgs.fastfetch pkgs.gnugrep pkgs.gnused pkgs.jq ];
    text = builtins.readFile ../../files/caelestia/systemcard/system-card-info.sh;
  };

  # Ícones do card: o simple-icons inteiro (CC0), para incluir uma ferramenta só com o nome do arquivo,
  # e por cima os da pasta icons/ (agentes, do lobe-icons).
  systemCardIcons = pkgs.runCommand "system-card-icons" {
    src = pkgs.fetchurl {
      url = "https://registry.npmjs.org/simple-icons/-/simple-icons-16.41.0.tgz";
      hash = "sha512-29nOUWjDlGmcPn2IOPbYRsvDDPnQgtI3WHv2Fm/BD4eVe8rtdf+h07v4rAEco0B/jx9H3vsFjPbKZzrbzs/xbQ==";
    };
  } ''
    mkdir "$out"
    tar xzf "$src" --strip-components=2 -C "$out" package/icons
    cp -f ${../../files/caelestia/systemcard/icons}/*.svg "$out"
  '';

  # Só o que vai para o shell: mexer nos testes ou nas listas não reconstrói o pacote.
  systemCardFiles = lib.sourceByRegex ../../files/caelestia/systemcard [ "[A-Za-z]+\\.qml" "logic\\.js" ];

  # Cada variante nova parte da base: `nome = lib.recursiveUpdate baseSettings { ... };`
  variants = {
    default = baseSettings;
    # Nava (épico #17): por enquanto o shell é igual à base; a barra, o dock e os
    # painéis próprios entram nos próximos sub-PRs.
    nava = lib.recursiveUpdate baseSettings { };
  };

  uiVariant = pkgs.writeShellApplication {
    name = "ui-variant";
    runtimeInputs = [ pkgs.coreutils pkgs.libnotify ];
    text = ''
      # ui-variant [<nome>|toggle|status]   (toggle = próxima variante, em ordem alfabética)
      # "Reseta" a interface entre variantes: grava a escolha, troca o shell.json
      # do Caelestia e recarrega o Hyprland.
      state="$HOME/.local/state/caelestia/ui-variant"
      variants_dir="$HOME/.config/caelestia/variants"
      shell_json="$HOME/.config/caelestia/shell.json"

      current=default
      [ -r "$state" ] && current="$(head -n1 "$state")"

      cmd="''${1:-toggle}"
      case "$cmd" in
        status) echo "$current"; exit 0 ;;
        toggle)
          # Gira entre as variantes instaladas; se a atual não existir mais, volta à primeira.
          mapfile -t all < <(for f in "$variants_dir"/*.json; do basename "$f" .json; done)
          new="''${all[0]}"
          for i in "''${!all[@]}"; do
            if [ "''${all[$i]}" = "$current" ]; then
              new="''${all[$(( (i + 1) % ''${#all[@]} ))]}"
            fi
          done
          ;;
        *) new="$cmd" ;;
      esac

      if [ ! -f "$variants_dir/$new.json" ] || [ ! -f "$HOME/.config/hypr/variants/$new.lua" ]; then
        echo "variante desconhecida: $new" >&2
        echo -n "disponíveis:" >&2
        for f in "$variants_dir"/*.json; do b="$(basename "$f" .json)"; echo -n " $b" >&2; done
        echo >&2
        exit 1
      fi

      mkdir -p "$(dirname "$state")"
      printf '%s\n' "$new" > "$state"

      # Hyprland primeiro (o reload apaga regras de layer em runtime); depois o
      # shell.json, para o Caelestia reaplicar o que for dele. Escrita in-place
      # (mesmo inode) para não quebrar o file watcher do shell.
      hyprctl reload >/dev/null
      cat "$variants_dir/$new.json" > "$shell_json"

      notify-send -t 2000 "UI variant" "$new" || true
    '';
  };

  # Monitor principal: só ele recebe barra, painéis e exclusões de tela do shell; os
  # outros ficam "auxiliares" (só os apps, como no GNOME). Usa a config por monitor
  # do Caelestia (~/.config/caelestia/monitors/<nome>/shell.json), recarregada ao vivo.
  uiPrimary = pkgs.writeShellApplication {
    name = "ui-primary";
    runtimeInputs = [ pkgs.coreutils pkgs.jq pkgs.hyprland pkgs.libnotify ];
    text = ''
      # ui-primary [status|toggle|all|<monitor>|lid-close|lid-open|ensure]
      # lid-close/lid-open são chamados pelo atalho da tampa: ao fechar, a barra vai para
      # o monitor externo (se houver); ao abrir, volta ao que estava antes.
      # ensure é chamado pelo watcher (ui-primary-watch): se nenhum monitor conectado
      # estiver como principal (ex.: o externo que era principal foi desconectado),
      # devolve a barra para todos — sem isso a tela fica sem barra nenhuma.
      dir="$HOME/.config/caelestia/monitors"
      saved="$HOME/.local/state/caelestia/primary-before-lid"

      # "monitors all" inclui o notebook mesmo com a tampa fechada (monitor desligado).
      mapfile -t mons < <(hyprctl monitors all -j | jq -r '.[].name')
      [ "''${#mons[@]}" -gt 0 ] || { echo "nenhum monitor encontrado" >&2; exit 1; }

      is_aux() { grep -q '"enabled"[[:space:]]*:[[:space:]]*false' "$dir/$1/shell.json" 2>/dev/null; }

      current=()
      for m in "''${mons[@]}"; do is_aux "$m" || current+=("$m"); done

      cmd="''${1:-status}"
      case "$cmd" in
        status)
          if [ "''${#current[@]}" -eq "''${#mons[@]}" ]; then echo "all"; else echo "''${current[*]}"; fi
          exit 0 ;;
        toggle)
          # Passa para o próximo monitor depois do atual (se estiver em "all", vai para o primeiro).
          target="''${mons[0]}"
          if [ "''${#current[@]}" -eq 1 ]; then
            for i in "''${!mons[@]}"; do
              if [ "''${mons[$i]}" = "''${current[0]}" ]; then target="''${mons[$(( (i + 1) % ''${#mons[@]} ))]}"; fi
            done
          fi ;;
        ensure)
          # Nenhum monitor conectado é o principal (o principal foi desconectado):
          # devolve a barra para todos os conectados. Caso normal: não faz nada.
          [ "''${#current[@]}" -gt 0 ] && exit 0
          target="" ;;
        all) target="" ;;
        lid-close)
          # Primeiro monitor que não é a tela interna (eDP/LVDS/DSI); sem externo, não há o que mover.
          target=""
          for m in "''${mons[@]}"; do
            case "$m" in eDP*|LVDS*|DSI*) ;; *) [ -n "$target" ] || target="$m" ;; esac
          done
          [ -n "$target" ] || exit 0
          # Só guarda o estado anterior na primeira vez (evita sobrescrever se a tampa "pular").
          if [ ! -f "$saved" ]; then
            mkdir -p "$(dirname "$saved")"
            if [ "''${#current[@]}" -eq "''${#mons[@]}" ]; then echo all > "$saved"; else echo "''${current[0]:-all}" > "$saved"; fi
          fi ;;
        lid-open)
          [ -f "$saved" ] || exit 0
          target="$(head -n1 "$saved")"
          rm -f "$saved"
          [ "$target" != all ] || target="" ;;
        *) target="$cmd" ;;
      esac

      if [ -n "$target" ]; then
        found=0
        for m in "''${mons[@]}"; do [ "$m" = "$target" ] && found=1; done
        if [ "$found" -eq 0 ]; then
          if [ "$cmd" = lid-open ]; then
            target=""   # o monitor salvo sumiu (ex.: externo desconectado): volta para todos
          else
            echo "monitor desconhecido: $target (disponíveis: ''${mons[*]})" >&2
            exit 1
          fi
        fi
      fi

      for m in "''${mons[@]}"; do
        mkdir -p "$dir/$m"
        if [ -z "$target" ] || [ "$m" = "$target" ]; then
          printf '{\n}\n' > "$dir/$m/shell.json"
        else
          printf '{\n  "enabled": false\n}\n' > "$dir/$m/shell.json"
        fi
      done

      # Os workspaces acompanham o monitor principal: numerados vão para ele, o "ext"
      # (workspace do auxiliar, ver hyprland/rules.lua) vai para o outro monitor ativo.
      # Só roda com um principal definido ("all" não mexe em nada).
      if [ -n "$target" ]; then
        mapfile -t active < <(hyprctl monitors -j | jq -r '.[].name')
        other=""
        for m in "''${active[@]}"; do [ "$m" = "$target" ] || other="$m"; done
        if printf '%s\n' "''${active[@]}" | grep -qx "$target"; then
          # Reaplica as regras de workspace (hyprland/rules.lua só as lê ao carregar a config):
          # sem isso 1..50 continuam presos ao monitor antigo e o Hyprland puxa os workspaces
          # de volta para ele, travando os atalhos até voltar o principal anterior.
          # hl.workspace_rule com o mesmo workspace substitui a regra existente.
          rules="for i = 1, 50 do hl.workspace_rule({ workspace = tostring(i), monitor = \"$target\", persistent = i <= 10, default = i == 1 }) end"
          [ -z "$other" ] || rules="$rules hl.workspace_rule({ workspace = \"name:ext\", monitor = \"$other\", persistent = true, default = true })"
          hyprctl eval "$rules" >/dev/null || true
          while read -r id name; do
            if [ "$name" = ext ]; then
              [ -z "$other" ] || hyprctl dispatch "hl.dsp.workspace.move({ id = $id, monitor = \"$other\" })" >/dev/null
            else
              hyprctl dispatch "hl.dsp.workspace.move({ id = $id, monitor = \"$target\" })" >/dev/null
            fi
          done < <(hyprctl workspaces -j | jq -r '.[] | select(.name | startswith("special:") | not) | "\(.id) \(.name)"')
          # Devolve o foco ao principal, que é onde o usuário está trabalhando.
          hyprctl dispatch "hl.dsp.focus({ monitor = \"$target\" })" >/dev/null || true
        fi
      fi

      notify-send -t 2000 "Monitor principal" "''${target:-todos}" || true
    '';
  };
  # Atalho do "manter acordado" (SUPER+SHIFT+I): alterna o inibidor de ociosidade do Caelestia via IPC
  # e avisa o novo estado (a barra mostra o ícone, mas o aviso ajuda quando o jogo está em tela cheia).
  keepAwake = pkgs.writeShellApplication {
    name = "keep-awake";
    runtimeInputs = [ pkgs.coreutils pkgs.libnotify ];
    text = ''
      # keep-awake [toggle|on|off|status]
      ipc() { qs -c caelestia ipc call idleInhibitor "$@"; }
      case "''${1:-toggle}" in
        toggle) ipc toggle ;;
        on) ipc enable ;;
        off) ipc disable ;;
        status) ipc isEnabled; exit 0 ;;
        *) echo "uso: keep-awake [toggle|on|off|status]" >&2; exit 1 ;;
      esac
      if [ "$(ipc isEnabled)" = true ]; then
        notify-send -t 2000 "Manter acordado" "ligado: a tela não bloqueia nem apaga" || true
      else
        notify-send -t 2000 "Manter acordado" "desligado: gerenciamento de energia normal" || true
      fi
    '';
  };

  # Watcher do ui-primary: se o monitor principal é desconectado, ninguém devolve a
  # barra pro monitor que sobrou (shell.json dele fica com "enabled": false) e a tela
  # fica sem barra nenhuma. Esse loop roda `ui-primary ensure` de tempos em tempos.
  uiPrimaryWatch = pkgs.writeShellApplication {
    name = "ui-primary-watch";
    runtimeInputs = [ pkgs.coreutils uiPrimary ];
    text = ''
      while true; do
        ui-primary ensure || true
        sleep 5
      done
    '';
  };

  # Rebloqueio: quem desenha a tela de bloqueio é o shell. Se ele reinicia com a sessão bloqueada
  # (rebuild, crash), o Hyprland continua travado, mas o shell novo sobe sem a tela de senha.
  # Aqui o shell novo reassume o bloqueio (exige misc.allow_session_lock_restore). Só bloqueia,
  # nunca desbloqueia. Com a sessão livre, não faz nada.
  caelestiaRelock = pkgs.writeShellApplication {
    name = "caelestia-relock";
    runtimeInputs = [ pkgs.coreutils pkgs.jq pkgs.hyprland config.programs.caelestia.package ];
    text = ''
      session_locked() { timeout 2 hyprctl locked -j 2>/dev/null | jq -e '.locked' >/dev/null 2>&1; }
      ipc() { timeout 2 caelestia-shell ipc call lock "$@" 2>/dev/null; }

      # O IPC só responde depois que o QML carrega, por isso as tentativas. O limite fica bem abaixo
      # dos 90 s de início do systemd: se estourasse, ele derrubaria o shell.
      while [ "$SECONDS" -lt 20 ]; do
        session_locked || exit 0
        ipc lock >/dev/null || true
        if [ "$(ipc isLocked || true)" = true ]; then exit 0; fi
        sleep 0.5
      done
      echo "sessão bloqueada, mas o shell não reassumiu a tela de bloqueio" >&2
      exit 1
    '';
  };

  # "Abrir com" da Command Bar (#11): abre um caminho com o .desktop escolhido (gio launch).
  commandBarOpen = pkgs.writeShellApplication {
    name = "command-bar-open";
    runtimeInputs = [ pkgs.glib ];
    text = builtins.readFile ../../files/caelestia/commandbar/command-bar-open.sh;
  };

  # Animações do shell no ritmo do monitor mais rápido, e não no da tela do notebook: o porquê está
  # no .cpp. Carregada só pelo wrapper do shell (postInstall do package, abaixo).
  fastestScreenRate = pkgs.runCommandCC "caelestia-fastest-screen-rate"
    {
      nativeBuildInputs = [ pkgs.pkg-config ];
      buildInputs = [ pkgs.qt6.qtbase ];
      dontWrapQtApps = true;
    }
    ''
      mkdir -p $out/lib
      $CXX -std=c++20 -O2 -Wall -shared -fPIC ${../../files/caelestia/fastest-screen-rate.cpp} \
        -o $out/lib/libfastest-screen-rate.so $(pkg-config --cflags --libs Qt6Gui)
    '';
in
{
  imports = [ caelestia-shell.homeManagerModules.default ];

  home.stateVersion = "26.05";

  # Tema de ícones pro shell/apps (Quickshell resolve via dconf).
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      icon-theme = "Papirus";
    };
  };

  programs.caelestia = {
    enable = true;
    cli.enable = true;

    # Patch versionado: barra do topo e % ao lado do ícone da bateria (sem chave upstream).
    package = caelestia-shell.packages.${pkgs.stdenv.hostPlatform.system}.with-cli.overrideAttrs (old: {
      # Barra no topo (todas as variantes): diff nos arquivos do upstream (BarWrapper, ContentWindow,
      # Exclusions, Interactions, Panels, Regions). Se o upstream mexer neles, o build falha
      # avisando em vez de aplicar errado; aí é só regerar o patch (ver files/caelestia/).
      patches = (old.patches or [ ]) ++ [ ../../files/caelestia/topbar.patch ];

      postPatch = (old.postPatch or "") + ''
        # Arquivos novos da barra do topo (a seleção da variante vem de ~/.local/state/caelestia/ui-variant).
        cp ${../../files/caelestia/UiVariant.qml} services/UiVariant.qml
        cp ${../../files/caelestia/TopBar.qml} modules/bar/TopBar.qml
        cp ${../../files/caelestia/TopWorkspaces.qml} modules/bar/components/TopWorkspaces.qml
        cp ${../../files/caelestia/BarPill.qml} modules/bar/components/BarPill.qml

        # Logo na cor do texto, como o resto da barra (o upstream usa a terciária).
        substituteInPlace modules/bar/components/OsIcon.qml \
          --replace-fail "Colours.palette.m3tertiary" "Colours.palette.m3onSurface"

        cp ${../../files/caelestia/BatteryStatus.qml} modules/bar/components/status/BatteryStatus.qml

        # Ícone "manter acordado" (caffeine) nos status da barra (delegate na TopBar.qml).
        cp ${../../files/caelestia/KeepAwakeStatus.qml} modules/bar/components/status/KeepAwakeStatus.qml

        # Monitor auxiliar (ui-primary): sem barra/painéis, mas COM papel de parede.
        # O wallpaper usava Screens.screens (já filtrada por `enabled`); passa a usar todas as telas.
        substituteInPlace modules/background/Background.qml \
          --replace-fail "model: Screens.screens.filter(" "model: Quickshell.screens.filter("

        # Control Center (#10): módulo novo, registrado no shell.qml. Abre pelo atalho global
        # caelestia:controlCenter (Super + C, kbControlCenter no variables.lua), nas duas variantes.
        mkdir -p modules/controlcenter
        cp ${../../files/caelestia/ControlCenter.qml} modules/controlcenter/ControlCenter.qml
        substituteInPlace shell.qml \
          --replace-fail 'import qs.modules.lock' 'import qs.modules.lock
        import qs.modules.controlcenter' \
          --replace-fail '    AreaPicker {}' '    AreaPicker {}
            ControlCenter {}'

        # Seletor de IDE (#25), nas duas variantes: Super + I chama caelestia:idePicker.
        mkdir -p modules/idepicker
        cp ${../../files/caelestia/IdePicker.qml} modules/idepicker/IdePicker.qml
        substituteInPlace shell.qml \
          --replace-fail 'import qs.modules.controlcenter' 'import qs.modules.controlcenter
        import qs.modules.idepicker' \
          --replace-fail '    ControlCenter {}' '    ControlCenter {}
            IdePicker {}'

        # Command Bar (#11), nas duas variantes: Super + Space chama caelestia:commandBar.
        # O logic.js vai junto (import "logic.js" no CommandBar.qml).
        mkdir -p modules/commandbar
        cp ${../../files/caelestia/commandbar/CommandBar.qml} modules/commandbar/CommandBar.qml
        cp ${../../files/caelestia/commandbar/logic.js} modules/commandbar/logic.js
        substituteInPlace shell.qml \
          --replace-fail 'import qs.modules.idepicker' 'import qs.modules.idepicker
        import qs.modules.commandbar' \
          --replace-fail '    IdePicker {}' '    IdePicker {}
            CommandBar {}'

        # Dock (#12), nas duas variantes.
        mkdir -p modules/dock
        cp ${../../files/caelestia/dock/Dock.qml} modules/dock/Dock.qml
        cp ${../../files/caelestia/dock/logic.js} modules/dock/logic.js
        substituteInPlace shell.qml \
          --replace-fail 'import qs.modules.commandbar' 'import qs.modules.commandbar
        import qs.modules.dock' \
          --replace-fail '    CommandBar {}' '    CommandBar {}
            Dock {}'

        # Now Bar (#73): pílula e card de música, ondas na barra e o tamanho delas no Control Center
        # (TopBar.qml e ControlCenter.qml usam). O card entra como mais um popout da barra.
        mkdir -p services/nowbar
        cp ${../../files/caelestia/nowbar/logic.js} services/nowbar/logic.js
        cp ${../../files/caelestia/nowbar/NowBarState.qml} services/NowBarState.qml
        cp ${../../files/caelestia/nowbar/NowPill.qml} modules/bar/NowPill.qml
        cp ${../../files/caelestia/nowbar/NowWaves.qml} modules/bar/NowWaves.qml
        cp ${../../files/caelestia/nowbar/Marquee.qml} modules/bar/Marquee.qml
        cp ${../../files/caelestia/nowbar/CoverColour.qml} modules/bar/CoverColour.qml
        cp ${../../files/caelestia/nowbar/NowPlaying.qml} modules/bar/popouts/NowPlaying.qml
        ${pkgs.qt6.qtshadertools}/bin/qsb --qt6 -o modules/bar/waves.frag.qsb ${../../files/caelestia/nowbar/waves.frag}
        # Âncora de uma linha só; o novo popout entra antes dos menus da bandeja.
        substituteInPlace modules/bar/popouts/Content.qml \
          --replace-fail 'Repeater {' 'Popout {
                    name: "nowplaying"
                    sourceComponent: NowPlaying {
                        popouts: root.popouts
                    }
                }

                Repeater {'

        # Claude Code no shell: serviço (IPC "claude") e o Clawd, usado pela dock e pela barra do topo.
        cp ${../../files/caelestia/claude/ClaudeState.qml} services/ClaudeState.qml
        mkdir -p services/claude
        cp ${../../files/caelestia/claude/logic.js} services/claude/logic.js
        cp ${../../files/caelestia/claude/ClaudePet.qml} components/ClaudePet.qml

        # Ícone das notificações. O iconPath do Quickshell não entende file:// (é como o Claude Desktop
        # manda o ícone) e desenha um bloco roxo: vira caminho puro. E o Claude Code avisa pelo kitty,
        # sem se identificar: só o título ("Claude Code · <sessão>") diz que é ele. Ganha o ícone do
        # Claude e um nome próprio, para não se misturar com o kitty na sidebar.
        substituteInPlace services/NotifData.qml \
          --replace-fail 'notif.appIcon = notif.notification.appIcon;' 'notif.appIcon = notif.iconFor(notif.notification);' \
          --replace-fail 'notif.appName = notif.notification.appName;' 'notif.appName = notif.nameFor(notif.notification);' \
          --replace-fail '        appIcon = notification.appIcon;' '        appIcon = iconFor(notification);' \
          --replace-fail '        appName = notification.appName;' '        appName = nameFor(notification);' \
          --replace-fail '    function updateTimeStr(): void {' '    function isClaudeCode(n: Notification): bool {
                return n.appName === "kitty" && /^Claude Code( · |$)/.test(n.summary);
            }

            function iconFor(n: Notification): string {
                if (isClaudeCode(n))
                    return "claude-desktop";
                return n.appIcon.startsWith("file://") ? decodeURIComponent(n.appIcon.slice(7)) : n.appIcon;
            }

            function nameFor(n: Notification): string {
                return isClaudeCode(n) ? "Claude Code" : n.appName;
            }

            function updateTimeStr(): void {'

        # Helper de atalhos (#53), nas duas variantes: Super + H chama caelestia:keybindHelper.
        mkdir -p modules/keybindhelper
        cp ${../../files/caelestia/keybindhelper/KeybindHelper.qml} modules/keybindhelper/KeybindHelper.qml
        cp ${../../files/caelestia/keybindhelper/logic.js} modules/keybindhelper/logic.js
        substituteInPlace shell.qml \
          --replace-fail 'import qs.modules.dock' 'import qs.modules.dock
        import qs.modules.keybindhelper' \
          --replace-fail '    Dock {}' '    Dock {}
            KeybindHelper {}'

        # Card do sistema, nas duas variantes: Super + Y chama caelestia:systemCard.
        cp -r ${systemCardFiles} modules/systemcard
        chmod -R u+w modules/systemcard
        ln -s ${systemCardIcons} modules/systemcard/icons
        substituteInPlace shell.qml \
          --replace-fail 'import qs.modules.keybindhelper' 'import qs.modules.keybindhelper
        import qs.modules.systemcard' \
          --replace-fail '    KeybindHelper {}' '    KeybindHelper {}
            SystemCard {}'
      '';

      postInstall = (old.postInstall or "") + ''
        wrapProgram $out/bin/caelestia-shell \
          --set LD_PRELOAD ${fastestScreenRate}/lib/libfastest-screen-rate.so
      '';
    });

    settings = baseSettings;
  };

  # shell.json deixa de ser symlink da store: vira arquivo gravável escolhido por variante.
  xdg.configFile = {
    "caelestia/shell.json".enable = lib.mkForce false;
    "caelestia/ide-picker.json".text = builtins.toJSON idePicker;
    "caelestia/dock.json".text = builtins.toJSON dock;
    "caelestia/claude.json".text = builtins.toJSON claude;
  } // lib.mapAttrs' (name: settings:
    lib.nameValuePair "caelestia/variants/${name}.json" { text = builtins.toJSON settings; }
  ) variants;

  home.packages = [ uiVariant uiPrimary keepAwake commandBarOpen claudeShellHook clawdGifs clawdDemo systemCardInfo ];

  # O plugin qtengine não chega ao Quickshell, então o Qt cairia no tema hicolor
  # (ícones de notificação quebrados). QS_ICON_THEME força o tema.
  systemd.user.services.caelestia.Service.Environment = [ "QS_ICON_THEME=Papirus-Dark" ];

  # Reassume a tela de bloqueio se o shell reiniciar com a sessão bloqueada (ver caelestiaRelock).
  # O "-" evita que uma falha aqui derrube o shell.
  systemd.user.services.caelestia.Service.ExecStartPost = [ "-${caelestiaRelock}/bin/caelestia-relock" ];

  # Mantém a barra viva mesmo se o monitor principal sumir (ver uiPrimaryWatch).
  systemd.user.services.ui-primary-watch = {
    Unit = {
      Description = "Recoloca a barra num monitor conectado quando o principal some";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${uiPrimaryWatch}/bin/ui-primary-watch";
      Restart = "always";
      RestartSec = 3;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # Hooks do Claude Code no ~/.claude/settings.json. O arquivo é do Claude Code (ele grava permissões
  # e preferências nele), então não vira symlink da store: a cada rebuild, tira os hooks antigos do
  # claude-shell-hook (o caminho na store muda) e põe os atuais, sem mexer no resto. JSON inválido
  # fica como está, com um aviso.
  home.activation.claudeShellHooks = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    settings="$HOME/.claude/settings.json"
    jq=${pkgs.jq}/bin/jq
    if [ -e "$settings" ] && ! $jq -e 'type == "object"' "$settings" >/dev/null 2>&1; then
      warnEcho "$settings não é um objeto JSON válido; hooks do Claude no shell não instalados"
    else
      current="$( [ -e "$settings" ] && cat "$settings" || echo '{}' )"
      updated="$(printf '%s' "$current" | $jq --argjson ours ${lib.escapeShellArg (builtins.toJSON claudeHooks)} '
        def mine: (.command // "") | test("/bin/claude-shell-hook$");
        .hooks = (
          ((.hooks // {}) | with_entries(.value |= (map(.hooks |= map(select(mine | not))) | map(select(.hooks | length > 0)))))
          | with_entries(select(.value | length > 0))
        )
        | reduce ($ours | to_entries[]) as $e (.; .hooks[$e.key] = ((.hooks[$e.key] // []) + $e.value))
      ')"
      if [ "$updated" != "$current" ]; then
        run mkdir -p "$HOME/.claude"
        run sh -c 'printf "%s\n" "$1" > "$2"' _ "$updated" "$settings"
      fi
    fi
  '';

  # A cada rebuild, regrava o shell.json a partir da variante ativa (fonte da verdade = Nix).
  # Listas do card do sistema (Super + Y): link direto para o repo, para o botão de editar valer na hora,
  # sem rebuild (mesmo motivo do editors.nix).
  home.activation.caelestiaSystemCard = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run ln -sfn "$HOME/dotfiles/nixos-config/files/caelestia/systemcard/itens.json" "$HOME/.config/caelestia/system-card.json"
  '';

  home.activation.caelestiaShellJson = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    state="$HOME/.local/state/caelestia/ui-variant"
    dir="$HOME/.config/caelestia"
    v=default
    [ -r "$state" ] && v="$(head -n1 "$state")"
    # Variante que deixou de existir (ex.: a antiga "glass") volta para default, inclusive no estado.
    if [ ! -f "$dir/variants/$v.json" ]; then
      v=default
      run sh -c "printf '%s\n' default > '$state'"
    fi
    if [ -L "$dir/shell.json" ]; then run rm -f "$dir/shell.json"; fi
    run sh -c "cat '$dir/variants/$v.json' > '$dir/shell.json'"
  '';
}
