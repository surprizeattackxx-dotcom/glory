#!/usr/bin/env bash
# Standalone health check for GLORY: dependencies, Python venv, shader freshness,
# JSON config validity, and systemd user unit status. Read-only.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
cfg_dir="${XDG_CONFIG_HOME:-$HOME/.config}/glory"
venv_py="${XDG_DATA_HOME:-$HOME/.local/share}/glory/venv/bin/python"

errors=0
warnings=0

ok()   { printf '  [OK]   %s\n' "$1"; }
warn() { printf '  [WARN] %s\n' "$1"; warnings=$((warnings + 1)); }
fail() { printf '  [FAIL] %s\n' "$1"; errors=$((errors + 1)); }
info() { printf '  [INFO] %s\n' "$1"; }

echo "==> Core runtime commands"
for cmd in qs hyprctl python3 wl-copy wl-paste; do
    if command -v "$cmd" >/dev/null 2>&1; then
        ok "$cmd ($(command -v "$cmd"))"
    else
        warn "$cmd not found on PATH"
    fi
done

echo "==> Optional feature commands"
for cmd in slurp grim pw-record qdbus6 tesseract magick flatpak; do
    if command -v "$cmd" >/dev/null 2>&1; then
        ok "$cmd ($(command -v "$cmd"))"
    else
        info "$cmd not installed (optional)"
    fi
done

echo "==> GLORY Python venv"
if [ -x "$venv_py" ]; then
    ok "venv python found ($venv_py)"
    for mod in PIL numpy rembg; do
        if "$venv_py" -c "import $mod" >/dev/null 2>&1; then
            ok "venv module: $mod"
        else
            warn "venv module missing: $mod"
        fi
    done
else
    warn "venv not found at $venv_py (wallpaper palette / cutout helpers use it)"
fi

echo "==> Shaders (.frag vs .frag.qsb)"
shader_count=0
shader_bad=0
QSB=${QSB:-$(command -v qsb 2>/dev/null || echo /usr/lib/qt6/bin/qsb)}
tmp_qsb=$(mktemp -d)
trap 'rm -rf "$tmp_qsb"' EXIT
for f in "$root"/shaders/*.frag; do
    [ -e "$f" ] || continue
    shader_count=$((shader_count + 1))
    name=$(basename "$f")
    if [ ! -f "$f.qsb" ]; then
        fail "missing compiled shader: shaders/$name.qsb"
        shader_bad=$((shader_bad + 1))
    elif [ -x "$QSB" ]; then
        out="$tmp_qsb/$name.qsb"
        if ! "$QSB" --qt6 --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$out" "$f" >/dev/null 2>&1 || ! cmp -s "$f.qsb" "$out"; then
            fail "stale compiled shader: shaders/$name.qsb differs from compiled $name"
            shader_bad=$((shader_bad + 1))
        fi
    else
        frag_t=$(stat -c %Y "$f")
        qsb_t=$(stat -c %Y "$f.qsb")
        if [ $((frag_t - qsb_t)) -gt 1 ]; then
            fail "stale compiled shader: shaders/$name is newer than $name.qsb"
            shader_bad=$((shader_bad + 1))
        fi
    fi
done
if [ "$shader_bad" -eq 0 ]; then
    ok "all $shader_count shaders compiled and up to date"
fi

echo "==> JSON config & palette files"
check_json() {
    local label="$1" path="$2" required="$3"
    if [ ! -f "$path" ]; then
        if [ "$required" = "1" ]; then
            fail "$label missing: $path"
        else
            info "$label not present yet: $path"
        fi
        return
    fi
    if python3 - "$path" <<'PY' >/dev/null 2>&1
import json, sys
with open(sys.argv[1], encoding="utf-8") as fh:
    json.load(fh)
PY
    then
        ok "$label valid JSON ($path)"
    else
        fail "$label invalid JSON ($path)"
    fi
}

check_json "core/palettes.json" "$root/core/palettes.json" 1
check_json "settings.json" "$cfg_dir/settings.json" 0
check_json "palette.json" "$cfg_dir/palette.json" 0

echo "==> User systemd services"
if command -v systemctl >/dev/null 2>&1; then
    glory_active=$(systemctl --user is-active glory.service 2>/dev/null || true)
    glory_enabled=$(systemctl --user is-enabled glory.service 2>/dev/null || true)
    if [ "$glory_active" = "active" ]; then
        ok "glory.service is active (${glory_enabled:-unknown})"
    else
        info "glory.service is ${glory_active:-inactive} (${glory_enabled:-unknown})"
    fi

    noct_active=$(systemctl --user is-active noctalia.service 2>/dev/null || true)
    noct_enabled=$(systemctl --user is-enabled noctalia.service 2>/dev/null || true)
    if [ "$noct_active" = "active" ]; then
        warn "noctalia.service is still active (${noct_enabled:-unknown})"
    else
        ok "noctalia.service is ${noct_active:-inactive} (${noct_enabled:-disabled/not-found})"
    fi
else
    info "systemctl not available; skipping service checks"
fi

echo ""
echo "Summary: $errors error(s), $warnings warning(s)"
[ "$errors" -eq 0 ]
