#!/bin/sh
# Text from the screen: no argument = drag a region (slurp + grim), or give an image file.
# Cleans the picture up for tesseract (grayscale, upscale small regions, invert light-on-dark), copies the text to the
# clipboard and prints it. Exit 1 = cancelled, 2 = nothing readable. English data lives in ~/.local/share/glory/tessdata.
export TESSDATA_PREFIX="${GLORY_TESSDATA:-$HOME/.local/share/glory/tessdata}"
export PATH="$HOME/.local/bin:$PATH"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/glory-ocr.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT

if [ -n "$1" ]; then
    cp "$1" "$tmp/in.png" || exit 1
else
    geom=$(slurp -d -b 00000055 -c 89d0f5ff -w 2 </dev/null) || exit 1    # </dev/null: slurp reads regions from an open stdin pipe
    grim -g "$geom" "$tmp/in.png" || exit 1
fi

w=$(magick "$tmp/in.png" -format %w info: 2>/dev/null || echo 0)
mean=$(magick "$tmp/in.png" -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null || echo 1)
scale=100; [ "$w" -lt 1600 ] && scale=200; [ "$w" -lt 500 ] && scale=300
neg=""; [ "$(awk -v m="$mean" 'BEGIN { print (m < 0.45) ? 1 : 0 }')" = "1" ] && neg="-negate"
magick "$tmp/in.png" -colorspace Gray -resize "${scale}%" $neg -normalize "$tmp/p.png" 2>/dev/null || cp "$tmp/in.png" "$tmp/p.png"

text=$(tesseract "$tmp/p.png" stdout -l eng --psm 6 2>/dev/null | sed 's/[[:space:]]*$//')
[ -z "$(printf '%s' "$text" | tr -d '[:space:]')" ] && text=$(tesseract "$tmp/p.png" stdout -l eng --psm 11 2>/dev/null | sed 's/[[:space:]]*$//')
text=$(printf '%s\n' "$text" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')
[ -z "$(printf '%s' "$text" | tr -d '[:space:]')" ] && exit 2

printf '%s' "$text" | wl-copy
printf '%s\n' "$text"
