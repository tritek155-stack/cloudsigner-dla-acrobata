#!/bin/bash
# Testy rdzenia synchronizacji na katalogach tymczasowych (bez Acrobata i CloudSignera).
set -euo pipefail
cd "$(dirname "$0")"
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
cp Tests/CoreTests.swift "$OUT/main.swift"
swiftc -O Sources/Core.swift "$OUT/main.swift" -o "$OUT/coretests"
"$OUT/coretests"
