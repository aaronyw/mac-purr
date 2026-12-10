#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .build
xcrun swiftc -O Sources/main.swift -o .build/mac-purr
