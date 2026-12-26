#!/usr/bin/env bash
# system-card-info <config.json>: dados lentos do card do sistema (Super + Y), em JSON.
#
# Imprime e grava em ~/.cache/caelestia/system-card.json (o card abre com o cache e atualiza depois):
#   { "generation": 145, "packages": 1557, "dotfiles": { "tag": "v4.1.0", "ahead": 0 },
#     "disk": { "used": 441649369088, "total": 972992733184 },
#     "tools": { "git": "2.55.0", ... } }
# Em `tools`, só os comandos instalados; "" = instalado, mas sem versão legível. O que não deu para
# ler vira null. Sempre sai com 0 e não usa a rede.

config="${1:-}"
profile="${SYSTEM_CARD_PROFILE:-/nix/var/nix/profiles/system}"
dotfiles="${SYSTEM_CARD_DOTFILES:-$HOME/dotfiles}"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/caelestia"

# O serviço do shell não tem os shims do mise no PATH.
export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PATH"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Versão de um comando: a primeira na saída (o java usa o stderr). O limite vale para cada um.
version() { # arquivo de saída, comando, args...
  local file="$1" out
  shift
  if out="$(timeout -k 1 3 "$@" < /dev/null 2>&1)"; then
    grep -oE '[0-9]+(\.[0-9]+)+' <<< "$out" | head -n1 > "$file" || true
  fi
}

# Uma linha por comando, sem repetir: comando e argumentos separados por \x1f.
mapfile -t tools < <(
  jq -r '[(.agentes, .dev)[]? | select(.command)] | unique_by(.command)[]
    | [.command, (.args // ["--version"])[]] | join("\u001f")' "$config" 2> /dev/null
)

names=()
for i in "${!tools[@]}"; do
  IFS=$'\x1f' read -r -a cmd <<< "${tools[$i]}"
  command -v "${cmd[0]}" > /dev/null || continue
  names[i]="${cmd[0]}"
  version "$tmp/$i" "${cmd[@]}" &
done

(timeout -k 1 3 fastfetch -c none --logo none -s Packages --format json 2> /dev/null |
  jq '.[0].result.nixSystem // empty' > "$tmp/packages" 2> /dev/null || true) &
wait

for i in "${!names[@]}"; do
  jq -n --arg k "${names[$i]}" --arg v "$(cat "$tmp/$i" 2> /dev/null || true)" '{ ($k): $v }'
done > "$tmp/tools"

generation="$(readlink "$profile" 2> /dev/null | sed -nE 's/^.*-([0-9]+)-link$/\1/p' || true)"
packages="$(cat "$tmp/packages" 2> /dev/null || true)"
tag="$(git -C "$dotfiles" describe --tags --abbrev=0 origin/main 2> /dev/null || true)"
ahead="$(git -C "$dotfiles" rev-list --count origin/main..origin/developer 2> /dev/null || echo 0)"

# Do df, e não do serviço do shell, que soma o /boot e conta o espaço reservado como usado.
read -r used total < <(df -B1 --output=used,size / 2> /dev/null | tail -n1) || true

mkdir -p "$cache"
new="$(mktemp "$cache/.system-card.XXXXXX")"
jq -s --arg generation "$generation" --arg packages "$packages" --arg tag "$tag" --arg ahead "$ahead" \
  --arg used "${used:-}" --arg total "${total:-}" '{
  generation: ($generation | tonumber? // null),
  packages: ($packages | tonumber? // null),
  dotfiles: (if $tag == "" then null else { tag: $tag, ahead: ($ahead | tonumber? // 0) } end),
  disk: (($used | tonumber? // null) as $u | ($total | tonumber? // null) as $t
    | if $u and $t then { used: $u, total: $t } else null end),
  tools: (add // {})
}' "$tmp/tools" > "$new"
# mktemp + mv: quem lê o cache nunca pega um arquivo pela metade.
mv "$new" "$cache/system-card.json"
cat "$cache/system-card.json"
