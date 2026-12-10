#!/usr/bin/env bash
# DIVERGÊNCIA NixOS (arquivo novo, empacotado como `command-bar-open` pelo caelestia.nix).
# "Abrir com" da Command Bar (#11): abre <caminho> com o app <app-id> (id do .desktop sem a
# extensão). Procura o .desktop como o XDG manda (XDG_DATA_HOME, depois XDG_DATA_DIRS em ordem)
# e deixa o `gio launch` tratar os códigos do Exec e os apps de terminal.
#
# Uso: command-bar-open <app-id> <caminho>
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "uso: command-bar-open <app-id> <caminho>" >&2
  exit 2
fi

app="$1"
target="$2"

dirs="${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
IFS=: read -r -a dir_list <<< "$dirs"

for dir in "${dir_list[@]}"; do
  [ -n "$dir" ] || continue
  file="$dir/applications/$app.desktop"
  if [ -f "$file" ]; then
    exec gio launch "$file" "$target"
  fi
done

echo "command-bar-open: $app.desktop não encontrado" >&2
exit 1
