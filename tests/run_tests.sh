#!/usr/bin/env bash
set -u

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BIN="$ROOT/bin/yamlcheck"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0

check() {
  local label=$1 expected=$2 actual=$3
  if [ "$expected" = "$actual" ]; then
    pass=$((pass + 1))
    printf 'ok   %s\n' "$label"
  else
    fail=$((fail + 1))
    printf 'FAIL %s (expected %s, got %s)\n' "$label" "$expected" "$actual"
  fi
}

run() {
  local rc=0
  "$BIN" "$@" >/dev/null 2>&1 || rc=$?
  printf '%s' "$rc"
}

mkdir -p "$WORK/good" "$WORK/bad" "$WORK/empty"

cat > "$WORK/good/logs.yml" <<'YAML'
# nginx access log rotation
rotation:
  schedule: daily
  keep: 14
  paths:
    - /var/log/nginx/access.log
    - /var/log/nginx/error.log
YAML

cat > "$WORK/bad/tabs.yml" <<'YAML'
server:
	name: edge
YAML

cat > "$WORK/bad/dupes.yml" <<'YAML'
keep: 7
keep: 9
YAML

printf 'name: no-newline' > "$WORK/bad/eof.yml"

cat > "$WORK/bad/wide.yml" <<YAML
note: $(printf 'x%.0s' $(seq 1 220))
YAML

check "clean file passes" "0" "$(run "$WORK/good/logs.yml")"
check "tab indentation fails" "1" "$(run "$WORK/bad/tabs.yml")"
check "duplicate key fails" "1" "$(run "$WORK/bad/dupes.yml")"
check "missing newline fails" "1" "$(run "$WORK/bad/eof.yml")"
check "long line fails" "1" "$(run "$WORK/bad/wide.yml")"
check "directory scan fails" "1" "$(run "$WORK/bad")"
check "missing path exits 2" "2" "$(run "$WORK/does-not-exist")"
check "unknown flag exits 2" "2" "$(run --nope)"
check "strict empty dir fails" "1" "$(run --strict "$WORK/empty")"
check "config raises line limit" "0" "$(run -c "$ROOT/config/yamlcheck.toml" "$WORK/good/logs.yml")"

quiet_out=$("$BIN" --quiet "$WORK/good/logs.yml")
check "quiet prints nothing" "" "$quiet_out"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
if [ "$fail" -gt 0 ]; then
  exit 1
fi
