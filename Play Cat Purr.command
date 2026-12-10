#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ ! -x .build/mac-purr ]; then
  printf 'Run ./build.sh first.\n' >&2
  exit 1
fi
printf 'Rest a finger lightly on the built-in trackpad. Starting in 2 seconds.\n'
sleep 2
exec .build/mac-purr "$@"
