#!/bin/sh
# Compile every shaders/*.frag to .frag.qsb (Qt Shader Baker, from qt6-shadertools).
set -e
cd "$(dirname "$0")/../shaders"
QSB=${QSB:-/usr/lib/qt6/bin/qsb}
for f in *.frag; do
  "$QSB" --qt6 --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$f.qsb" "$f"
  echo "built $f.qsb"
done
