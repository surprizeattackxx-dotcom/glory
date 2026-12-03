#!/bin/sh
# Compile every shaders/*.frag to .frag.qsb (Qt Shader Baker, from qt6-shadertools).
# Pass --check to verify every .frag has an up-to-date .frag.qsb without rebuilding.
set -e
cd "$(dirname "$0")/../shaders"

QSB=${QSB:-$(command -v qsb 2>/dev/null || echo /usr/lib/qt6/bin/qsb)}

if [ "${1:-}" = "--check" ]; then
  stale=0
  tmp_qsb=$(mktemp -d)
  trap 'rm -rf "$tmp_qsb"' EXIT
  for f in *.frag; do
    if [ ! -f "$f.qsb" ]; then
      echo "MISSING: $f.qsb" >&2
      stale=1
    elif [ -x "$QSB" ]; then
      "$QSB" --qt6 --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$tmp_qsb/$f.qsb" "$f" >/dev/null
      if ! cmp -s "$f.qsb" "$tmp_qsb/$f.qsb"; then
        echo "STALE: $f.qsb does not match compiled $f" >&2
        stale=1
      fi
    else
      frag_t=$(stat -c %Y "$f")
      qsb_t=$(stat -c %Y "$f.qsb")
      if [ $((frag_t - qsb_t)) -gt 1 ]; then
        echo "STALE: $f is newer than $f.qsb" >&2
        stale=1
      fi
    fi
  done
  if [ "$stale" -ne 0 ]; then
    exit 1
  fi
  echo "All shaders up to date."
  exit 0
fi

for f in *.frag; do
  "$QSB" --qt6 --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$f.qsb" "$f"
  echo "built $f.qsb"
done
