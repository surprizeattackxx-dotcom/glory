#!/bin/sh
# Builds tools/glory-gamma (night light) into ~/.local/share/glory/bin. Needs gcc, wayland-scanner, libwayland.
set -e
cd "$(dirname "$0")"
OUT="$HOME/.local/share/glory/bin"; mkdir -p "$OUT"
wayland-scanner client-header wlr-gamma-control-unstable-v1.xml /tmp/wlr-gamma-control-unstable-v1-client-protocol.h
wayland-scanner private-code wlr-gamma-control-unstable-v1.xml /tmp/wlr-gamma-control-unstable-v1-protocol.c
gcc -O2 -Wall -I/tmp -o "$OUT/glory-gamma" glory-gamma.c /tmp/wlr-gamma-control-unstable-v1-protocol.c -lwayland-client -lm
echo "built $OUT/glory-gamma"
