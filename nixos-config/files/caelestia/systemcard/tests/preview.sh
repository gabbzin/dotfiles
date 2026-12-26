#!/usr/bin/env bash
# Bancada visual do card do sistema: desenha um componente e salva um PNG, sem mexer no shell em uso.
#   tests/preview.sh <componente> <saida.png> [propriedade=valor ...]
#   tests/preview.sh Axolote /tmp/axolote.png mood=dormindo width=544 height=432
# O valor é JSON quando dá para ler assim; senão, texto. Sai com 1 se o componente der erro ou aviso.
#
# Roda uma cópia do shell instalado (ou de $SYSTEM_CARD_SHELL, um caelestia-shell construído) com os
# arquivos deste diretório, em D-Bus e estado próprios.
# PREVIEW_DELAY: espera antes da foto, em ms (1200). PREVIEW_BG: cor de fundo.
set -euo pipefail

[ $# -ge 2 ] || { sed -n '2,5p' "$0"; exit 2; }
component="$1"
out="$(realpath -m "$2")"
shift 2

here="$(cd "$(dirname "$0")" && pwd)"
bin="${SYSTEM_CARD_SHELL:-$(dirname "$(dirname "$(readlink -f "$(command -v caelestia-shell)")")")}"
real_state="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia"
real_config="${XDG_CONFIG_HOME:-$HOME/.config}/caelestia"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp"/{state,cache,config}/caelestia
cp -r "$bin/share/caelestia-shell" "$tmp/shell"
chmod -R u+w "$tmp/shell"
# Os ícones do simple-icons vêm do pacote instalado; os da pasta icons/ entram por cima.
icons="$bin/share/caelestia-shell/modules/systemcard/icons"
rm -rf "$tmp/shell/modules/systemcard"
mkdir -p "$tmp/shell/modules/systemcard"
cp "$here"/../*.qml "$here"/../*.js "$tmp/shell/modules/systemcard/" 2> /dev/null || true
mkdir "$tmp/shell/modules/systemcard/icons"
[ ! -d "$icons" ] || cp "$icons"/*.svg "$tmp/shell/modules/systemcard/icons/"
chmod -R u+w "$tmp/shell/modules/systemcard/icons"
cp "$here"/../icons/*.svg "$tmp/shell/modules/systemcard/icons/"
cp "$here/Preview.qml" "$tmp/shell/shell.qml"
# Só as cores e a aparência do shell em uso.
cp "$real_state/scheme.json" "$tmp/state/caelestia/" 2> /dev/null || true
cp -L "$real_config/shell.json" "$tmp/config/caelestia/" 2> /dev/null || true

# O comando do pacote só abre o shell dele. As variáveis e o qs saem da descrição que o
# makeBinaryWrapper deixa dentro dos dois binários.
env_file="$tmp/env.sh"
for b in "$bin/bin/caelestia-shell" "$bin/bin/.caelestia-shell-wrapped"; do
  strings -n 8 "$b" | sed -nE \
    -e "s/^ *--prefix '([^']+)' ':' '([^']+)'.*/export \1='\2'\"\${\1:+:\$\1}\"/p" \
    -e "s/^ *--set '([^']+)' '([^']+)'.*/export \1='\2'/p" \
    -e "s/^makeCWrapper '([^']+\/bin\/qs)'.*/qs='\1'/p"
done > "$env_file"
qs=""
# shellcheck source=/dev/null
. "$env_file"

props="$(python3 - "$@" <<'EOF'
import json, sys
props = {}
for arg in sys.argv[1:]:
    key, _, value = arg.partition("=")
    try:
        props[key] = json.loads(value)
    except ValueError:
        props[key] = value
print(json.dumps(props))
EOF
)"

rm -f "$out"
code=0
XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config" \
  QT_QPA_PLATFORM=wayland QS_ICON_THEME="${QS_ICON_THEME:-Papirus-Dark}" \
  PREVIEW_COMPONENT="$component" PREVIEW_PROPS="$props" PREVIEW_OUT="$out" \
  PREVIEW_DELAY="${PREVIEW_DELAY:-1200}" PREVIEW_BG="${PREVIEW_BG:-#101420}" \
  timeout 20 dbus-run-session -- "$qs" -p "$tmp/shell" > "$tmp/log" 2>&1 || code=$?

if grep -E 'systemcard|PREVIEW' "$tmp/log"; then code=1; fi
if [ ! -s "$out" ]; then
  tail -n 15 "$tmp/log"
  code=1
fi
exit "$code"
