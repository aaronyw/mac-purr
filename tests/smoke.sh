#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
./build.sh
cli=./.build/mac-purr
"$cli" --help | grep -q -- '--seconds'
"$cli" --dry-run | grep -q '3 s, B:'
"$cli" --seconds 10 --dry-run | grep -q '10 s, B:'
"$cli" --seconds 5 --original --dry-run | grep -q '5 s, A:'
"$cli" --seconds 1 --dry-run >/dev/null
"$cli" --seconds 30 --dry-run >/dev/null
for n in 0 31 2.5 cat; do
  if "$cli" --seconds "$n" --dry-run >/dev/null 2>&1; then
    printf 'Accepted invalid duration: %s\n' "$n" >&2
    exit 1
  fi
done
if "$cli" --seconds >/dev/null 2>&1; then exit 1; fi
printf 'Smoke tests passed; no vibration played.\n'
