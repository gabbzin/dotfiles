#!/usr/bin/env bash
# Testes do battery-full-charge (#38). Rodar: bash nixos-config/files/battery/tests/battery-full-charge.test.sh
# Usa um sysfs falso (dois arquivos). A ordem de escrita é provada travando um dos arquivos:
# o que deve ser escrito primeiro já tem de estar com o valor novo quando o outro falha.
set -u

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../battery-full-charge.sh"
tmp=$(mktemp -d)
trap 'chmod -R u+w "$tmp"; rm -rf "$tmp"' EXIT

fail=0
check() { # nome, esperado, obtido
  if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1"; echo "  esperado: $2"; echo "  obtido:   $3"; fail=1; fi
}

bat="$tmp/BAT0"
setup() { # início, fim
  mkdir -p "$bat"
  chmod u+w "$bat"/* 2>/dev/null
  echo "$1" > "$bat/charge_control_start_threshold"
  echo "$2" > "$bat/charge_control_end_threshold"
}
state() { echo "$(cat "$bat/charge_control_start_threshold")/$(cat "$bat/charge_control_end_threshold")"; }
run() { CHARGE_LIMIT=80 CHARGE_START=75 BATTERY_SYSFS="$bat" bash "$script" "$@" 2>/dev/null; }

setup 75 80
run on
check "on from the default limit charges to 100" "99/100" "$(state)"

setup 99 100
run off
check "off goes back to the Nix limit" "75/80" "$(state)"

setup 75 80
check "status off" "off 80" "$(run status)"
setup 99 100
check "status on" "on 100" "$(run status)"

# Ordem: no `on` o fim sobe primeiro (início > fim é recusado pelo kernel).
setup 75 80
chmod a-w "$bat/charge_control_start_threshold"
run on
check "on writes the end threshold first" "75/100" "$(state)"

# No `off` o início desce primeiro.
setup 99 100
chmod a-w "$bat/charge_control_end_threshold"
run off
check "off writes the start threshold first" "75/100" "$(state)"

setup 75 80
chmod a-w "$bat/charge_control_end_threshold"
run on
check "on fails when it cannot write" "1" "$?"

run bogus
check "invalid argument exits 2" "2" "$?"

CHARGE_LIMIT=80 CHARGE_START=75 BATTERY_SYSFS="$tmp/missing" bash "$script" status >/dev/null 2>&1
check "status without a battery fails" "1" "$?"

exit "$fail"
