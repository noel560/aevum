#!/bin/bash
# Builds Terminal's small QML module (tools/term-history) as a regular user. Prints the folder
# that goes on QML_IMPORT_PATH (with AevumTerm in it) as its last line.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
build="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/term-history"
cmake -S "$repo/tools/term-history" -B "$build" >&2
cmake --build "$build" >&2
install -Dm755 "$build/libaevumterm.so" "$build/qml/AevumTerm/libaevumterm.so"
install -Dm644 "$repo/tools/term-history/qmldir" "$build/qml/AevumTerm/qmldir"
echo "$build/qml"
