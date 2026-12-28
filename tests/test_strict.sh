#!/usr/bin/env bash
set -u

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
EMPTY=$(mktemp -d)
trap 'rm -rf "$EMPTY"' EXIT

rc=0
"$ROOT/bin/yamlcheck" --strict "$EMPTY" >/dev/null 2>&1 || rc=$?

if [ "$rc" -ne 1 ]; then
  printf 'strict mode on an empty tree returned %s, expected 1\n' "$rc"
  exit 1
fi

printf 'strict mode on an empty tree returned 1 as expected\n'
