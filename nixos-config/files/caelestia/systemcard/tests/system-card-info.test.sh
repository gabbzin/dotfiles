#!/usr/bin/env bash
# Testes do system-card-info. Rodar (o script precisa do jq):
#   nix shell nixpkgs#jq -c bash tests/system-card-info.test.sh
# O modo estrito (-euo pipefail) é o do writeShellApplication, que embrulha o script no build.
# Usa ferramentas falsas no PATH e um HOME temporário: nada do sistema real é lido.
set -u

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../system-card-info.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
command -v jq >/dev/null || { echo "FAIL falta o jq no PATH"; exit 1; }

fail=0
check() { # nome, esperado, obtido
  if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1"; echo "  esperado: $2"; echo "  obtido:   $3"; fail=1; fi
}

mkdir -p "$tmp/bin" "$tmp/home" "$tmp/cache"
fake() { # nome, corpo
  printf '#!/usr/bin/env bash\n%s\n' "$2" > "$tmp/bin/$1"
  chmod +x "$tmp/bin/$1"
}
fake go '[ "$1" = version ] && echo "go version go1.27.3 linux/amd64"'
fake java '[ "$1" = -version ] && echo "openjdk version \"17.0.2\" 2022-01-18" >&2'
fake node 'echo v24.21.0'
fake foo 'echo "dev build"'
fake bar 'echo "erro 1.2.3"; exit 1'
fake lento 'sleep 30; echo 9.9.9'
fake df '[ "${*: -1}" = / ] && printf "Usado Tamanho\n%s %s\n" 441649369088 972992733184'
fake fastfetch 'echo "[{\"type\":\"Packages\",\"result\":{\"all\":3432,\"nixSystem\":1557,\"nixUser\":1863}}]"'

cat > "$tmp/config.json" <<'EOF'
{ "agentes": [ { "name": "Foo", "icon": "x", "command": "foo" }, { "name": "Bar", "icon": "x", "command": "bar" },
               { "name": "Lento", "icon": "x", "command": "lento" }, { "name": "Falta", "icon": "x", "command": "naotem" } ],
  "dev": [ { "name": "Go", "icon": "x", "command": "go", "args": ["version"] },
           { "name": "Java", "icon": "x", "command": "java", "args": ["-version"] },
           { "name": "Node", "icon": "x", "command": "node" }, { "name": "React", "icon": "x" } ] }
EOF

# Repo com a main na v1.2.0 e a developer dois commits à frente.
repo="$tmp/repo"
(
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
  git init -q -b main "$repo" && cd "$repo" || exit 1
  c() { git -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$1"; }
  c a; git tag v1.2.0; git update-ref refs/remotes/origin/main HEAD
  c b; c c; git update-ref refs/remotes/origin/developer HEAD
)
ln -s system-145-link "$tmp/system"

run() { # config, dotfiles → stdout do script
  HOME="$tmp/home" XDG_CACHE_HOME="$tmp/cache" PATH="$tmp/bin:$PATH" \
    SYSTEM_CARD_PROFILE="$tmp/system" SYSTEM_CARD_DOTFILES="$2" bash -euo pipefail "$script" "$1"
}
q() { jq -c "$1" <<< "$out" 2>/dev/null; }

start=$(date +%s%N)
out=$(run "$tmp/config.json" "$repo"); code=$?
ms=$(( ($(date +%s%N) - start) / 1000000 ))

check "sai com 0" 0 "$code"
check "versão com prefixo" '"1.27.3"' "$(q .tools.go)"
check "versão no stderr" '"17.0.2"' "$(q .tools.java)"
check "argumento padrão" '"24.21.0"' "$(q .tools.node)"
check "sem número: instalado sem versão" '""' "$(q .tools.foo)"
check "falha: instalado sem versão" '""' "$(q .tools.bar)"
check "trava: instalado sem versão" '""' "$(q .tools.lento)"
check "ausente fica de fora" false "$(q '.tools | has("naotem")')"
check "quem trava não segura os outros (< 5 s)" sim "$([ "$ms" -lt 5000 ] && echo sim || echo "$ms ms")"
check "geração" 145 "$(q .generation)"
check "dotfiles" '{"tag":"v1.2.0","ahead":2}' "$(q .dotfiles)"
check "pacotes" 1557 "$(q .packages)"
check "disco da raiz" '{"used":441649369088,"total":972992733184}' "$(q .disk)"
check "cache igual à saída" "$out" "$(cat "$tmp/cache/caelestia/system-card.json" 2>/dev/null)"
check "sem temporário sobrando no cache" 1 "$(find "$tmp/cache/caelestia" -type f 2>/dev/null | wc -l)"

echo '{' > "$tmp/ruim.json"
fake fastfetch 'exit 1'
fake df 'exit 1'
rm "$tmp/system"
out=$(run "$tmp/ruim.json" "$tmp/naoexiste"); code=$?
check "config inválida: sai com 0" 0 "$code"
check "config inválida: sem ferramentas" '{}' "$(q .tools)"
check "sem dotfiles, geração, pacotes e disco" '[null,null,null,null]' "$(q '[.dotfiles, .generation, .packages, .disk]')"

# Filho em outra sessão, segurando a saída: o timeout não o alcança.
fake solto '(setsid sleep 6 &); echo 4.5.6'
fake aviso 'echo "WARN update 2026.12.1 available" >&2; echo "tool 1.0.5"'
echo '{ "dev": [ { "command": "solto" }, { "command": "aviso" } ] }' > "$tmp/extra.json"
start=$(date +%s%N)
out=$(run "$tmp/extra.json" "$repo")
ms=$(( ($(date +%s%N) - start) / 1000000 ))
check "filho solto não segura a coleta (< 3 s)" sim "$([ "$ms" -lt 3000 ] && echo sim || echo "$ms ms")"
check "filho solto: versão lida" '"4.5.6"' "$(q .tools.solto)"
check "aviso no stderr não vira versão" '"1.0.5"' "$(q .tools.aviso)"

# Lento desta vez: vale o que estava no cache.
fake aviso 'sleep 30'
fake fastfetch 'sleep 30'
echo '{"packages":1557,"tools":{"aviso":"1.0.5"}}' > "$tmp/cache/caelestia/system-card.json"
echo '{ "dev": [ { "command": "aviso" } ] }' > "$tmp/lento.json"
out=$(run "$tmp/lento.json" "$repo")
check "lento: mantém a versão e os pacotes do cache" '["1.0.5",1557]' "$(q '[.tools.aviso, .packages]')"
fake fastfetch 'exit 1'

out=$(HOME="$tmp/home" XDG_CACHE_HOME=/proc/nada PATH="$tmp/bin:$PATH" SYSTEM_CARD_PROFILE="$tmp/system" \
  SYSTEM_CARD_DOTFILES="$repo" bash -euo pipefail "$script" "$tmp/ruim.json" 2> /dev/null); code=$?
check "cache sem permissão: imprime e sai com 0" '0 "v1.2.0"' "$code $(q .dotfiles.tag)"

out=$(run "$tmp/semarquivo.json" "$repo"); code=$?
check "config ausente: sai com 0" '0 {}' "$code $(q .tools)"

exit $fail
