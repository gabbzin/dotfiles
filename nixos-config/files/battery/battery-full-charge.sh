#!/usr/bin/env bash
# Carga completa (#38): sobe o limite de carga do ThinkPad para 100% ou volta ao limite do Nix.
# Empacotado pelo modules/system/hardware.nix, que embute CHARGE_LIMIT e CHARGE_START. Chamado pelo
# Control Center (usuário do grupo wheel, que pode gravar os dois arquivos) e pelo udev ao tirar
# da tomada (root). Só usa builtins do bash: o udev roda com PATH mínimo.
#
# Uso: battery-full-charge on|off|status
#   status imprime "on <fim>" se o fim é 100, senão "off <fim>".
set -euo pipefail

: "${CHARGE_LIMIT:?}" "${CHARGE_START:?}"
bat="${BATTERY_SYSFS:-/sys/class/power_supply/BAT0}"
start_file="$bat/charge_control_start_threshold"
end_file="$bat/charge_control_end_threshold"

# O kernel recusa início > fim: ao subir, grava o fim primeiro; ao descer, o início.
case "${1:-}" in
  on)
    printf '%s\n' 100 > "$end_file"
    # Início 99: com o início do Nix (75), uma bateria em 85% não voltaria a carregar.
    printf '%s\n' 99 > "$start_file"
    ;;
  off)
    printf '%s\n' "$CHARGE_START" > "$start_file"
    printf '%s\n' "$CHARGE_LIMIT" > "$end_file"
    ;;
  status)
    read -r end < "$end_file"
    if [ "$end" = 100 ]; then echo "on $end"; else echo "off $end"; fi
    ;;
  *)
    echo "uso: battery-full-charge on|off|status" >&2
    exit 2
    ;;
esac
