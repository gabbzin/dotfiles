#!/usr/bin/env bash
# Testes do command-bar-open (#11). Rodar: bash tests/command-bar-open.test.sh
# Usa um `gio` falso no PATH que grava os argumentos recebidos.
set -u

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../command-bar-open.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/bin"
cat > "$tmp/bin/gio" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$GIO_LOG"
EOF
chmod +x "$tmp/bin/gio"

fail=0
check() { # nome, esperado, obtido
  if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1"; echo "  esperado: $2"; echo "  obtido:   $3"; fail=1; fi
}

run() { # data_home, data_dirs, app, caminho → saída do script; deixa o log em $tmp/gio.log
  rm -f "$tmp/gio.log"
  XDG_DATA_HOME="$1" XDG_DATA_DIRS="$2" GIO_LOG="$tmp/gio.log" PATH="$tmp/bin:$PATH" bash "$script" "$3" "$4"
}

# prefers XDG_DATA_HOME
mkdir -p "$tmp/home/applications" "$tmp/sys/applications"
touch "$tmp/home/applications/foo.desktop" "$tmp/sys/applications/foo.desktop"
run "$tmp/home" "$tmp/sys" foo "/tmp/a b.txt"
check "prefers XDG_DATA_HOME" "$(printf 'launch\n%s\n/tmp/a b.txt' "$tmp/home/applications/foo.desktop")" "$(cat "$tmp/gio.log" 2>/dev/null)"

# searches XDG_DATA_DIRS in order
mkdir -p "$tmp/d1/applications" "$tmp/d2/applications"
touch "$tmp/d2/applications/bar.desktop"
run "$tmp/home" "$tmp/d1:$tmp/d2" bar /tmp/x
check "searches XDG_DATA_DIRS in order" "$(printf 'launch\n%s\n/tmp/x' "$tmp/d2/applications/bar.desktop")" "$(cat "$tmp/gio.log" 2>/dev/null)"

# missing app exits 1
run "$tmp/home" "$tmp/d1:$tmp/d2" nope /tmp/x 2>/dev/null
code=$?
check "missing app exits 1" "1 no-gio" "$code $([ -f "$tmp/gio.log" ] && echo gio-called || echo no-gio)"

exit $fail
