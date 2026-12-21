#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
CPU=${1:-$(uname -m)}
case "$CPU" in arm64|aarch64) CPU=aarch64;; x86_64|i386|powerpc) :;; *) echo "CPU non prevista" >&2; exit 1;; esac
WIDGETSET=${2:-cocoa}
case "$WIDGETSET" in cocoa|carbon) :;; *) echo "Widgetset non previsto" >&2; exit 1;; esac
LAZBUILD=${LAZBUILD:-lazbuild}
command -v "$LAZBUILD" >/dev/null 2>&1 || { echo "lazbuild non trovato: nessuna installazione automatica" >&2; exit 1; }
mkdir -p "$ROOT/dist/$CPU-darwin"
"$LAZBUILD" --build-all --cpu="$CPU" --os=darwin --widgetset="$WIDGETSET" "$ROOT/src/ferrum_machina_m00.lpi"
"$LAZBUILD" --build-all --cpu="$CPU" --os=darwin --widgetset="$WIDGETSET" "$ROOT/tests/fm_storage_tests.lpi"
