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

# Roda com limite de 3 s, guardando a saída em <arquivo>.out e .err. Em arquivo, e não em $(...): um
# processo filho que o comando deixe aberto seguraria a leitura.
limited() { # arquivo, comando, args...
  local file="$1"
  shift
  timeout -k 1 3 "$@" < /dev/null > "$file.out" 2> "$file.err"
}

timed_out() { [ "$1" = 124 ] || [ "$1" = 137 ]; }

previous() { # argumentos do jq → valor da última coleta
  jq -r "$@" "$cache/system-card.json" 2> /dev/null || true
}

# Versão de um comando: a primeira no stdout ou, sem nenhuma lá, no stderr (é o caso do java). Se
# estourar o limite (CPU cheia), vale a da última coleta.
version() { # arquivo de saída, comando, args...
  local file="$1" code=0 stream
  shift
  limited "$file" "$@" || code=$?
  if [ "$code" = 0 ]; then
    for stream in out err; do
      [ -s "$file" ] || grep -oE '[0-9]+(\.[0-9]+)+' "$file.$stream" | head -n1 > "$file" || true
    done
  elif timed_out "$code"; then
    previous --arg k "$1" '.tools[$k] // empty' > "$file"
  fi
}

packages() { # arquivo de saída
  local file="$1" code=0
  limited "$file" fastfetch -c none --logo none -s Packages --format json || code=$?
  if timed_out "$code"; then
    previous '.packages // empty' > "$file"
  else
    jq '.[0].result.nixSystem // empty' "$file.out" > "$file" 2> /dev/null || true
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

packages "$tmp/packages" &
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

jq -s --arg generation "$generation" --arg packages "$packages" --arg tag "$tag" --arg ahead "$ahead" \
  --arg used "${used:-}" --arg total "${total:-}" '{
  generation: ($generation | tonumber? // null),
  packages: ($packages | tonumber? // null),
  dotfiles: (if $tag == "" then null else { tag: $tag, ahead: ($ahead | tonumber? // 0) } end),
  disk: (($used | tonumber? // null) as $u | ($total | tonumber? // null) as $t
    | if $u and $t then { used: $u, total: $t } else null end),
  tools: (add // {})
}' "$tmp/tools" > "$tmp/result"

# mktemp + mv: quem lê o cache nunca pega um arquivo pela metade. Sem cache, o card ainda recebe a saída.
if mkdir -p "$cache" 2> /dev/null && new="$(mktemp "$cache/.system-card.XXXXXX" 2> /dev/null)"; then
  cat "$tmp/result" > "$new"
  mv "$new" "$cache/system-card.json"
fi
cat "$tmp/result"
