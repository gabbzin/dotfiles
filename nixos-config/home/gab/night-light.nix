# Luz noturna (#31): hyprsunset nas duas variantes, ligado por horário.
# O toggle fica no Control Center do Nava (ControlCenter.qml), que chama o script `night-light`.
# Horários e temperatura ficam só aqui: o script devolve o próximo horário para o tile.
{ pkgs, ... }:
let
  morning = "06:30"; # desliga (identity)
  evening = "19:00"; # liga
  temperature = 4500; # K quando ligada
in
{
  services.hyprsunset = {
    enable = true;
    settings.profile = [
      {
        time = morning;
        identity = true;
      }
      {
        time = evening;
        inherit temperature;
      }
    ];
  };

  # night-light on|off|status. O toggle manual vale até o próximo horário do perfil.
  # status: "on <hora que desliga>" ou "off <hora que liga>"; sem hyprsunset, não imprime nada.
  # O hyprctl vem do PATH da sessão, para casar com o Hyprland que está rodando.
  home.packages = [
    (pkgs.writeShellApplication {
      name = "night-light";
      text = ''
        case "''${1:-status}" in
          on) hyprctl hyprsunset temperature ${toString temperature} >/dev/null ;;
          off) hyprctl hyprsunset identity >/dev/null ;;
          status)
            case "$(hyprctl hyprsunset identity get 2>/dev/null)" in
              false) echo "on ${morning}" ;;
              true) echo "off ${evening}" ;;
              *) exit 1 ;;
            esac
            ;;
          *)
            echo "uso: night-light on|off|status" >&2
            exit 2
            ;;
        esac
      '';
    })
  ];
}
