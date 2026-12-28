#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc -module-cache-path build/cache App/{Catalog,Movie,Transaction}.swift Tests/Checks.swift -o build/checks
build/checks "$@"
