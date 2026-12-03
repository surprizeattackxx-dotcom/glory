#!/usr/bin/env bash
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
cd "$root"

echo "==> Shell & Python syntax checks"
for s in scripts/*.sh; do
    bash -n "$s"
done
python3 -m py_compile scripts/*.py
echo "All shell and Python scripts syntax-checked."

echo "==> Python unit tests"
python3 -m unittest discover -s tests -p "test_*.py" -v

echo "==> Shader artifacts & compilation"
QSB=${QSB:-$(command -v qsb || echo /usr/lib/qt6/bin/qsb)}
tmp_qsb=$(mktemp -d)
trap 'rm -rf "$tmp_qsb"' EXIT

for f in shaders/*.frag; do
    if [ ! -f "$f.qsb" ]; then
        echo "MISSING compiled shader: $f.qsb" >&2
        exit 1
    fi
    if [ -x "$QSB" ]; then
        out="$tmp_qsb/$(basename "$f").qsb"
        "$QSB" --qt6 --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$out" "$f" >/dev/null
        if ! cmp -s "$f.qsb" "$out"; then
            echo "STALE compiled shader: $f.qsb differs from compiled $f (run scripts/build-shaders.sh)" >&2
            exit 1
        fi
    else
        frag_t=$(stat -c %Y "$f")
        qsb_t=$(stat -c %Y "$f.qsb")
        if [ $((frag_t - qsb_t)) -gt 1 ]; then
            echo "STALE compiled shader: $f is newer than $f.qsb (run scripts/build-shaders.sh)" >&2
            exit 1
        fi
    fi
done
echo "All $(ls shaders/*.frag | wc -l) shaders verified."

echo "==> QML syntax check"
QMLLINT=${QMLLINT:-$(command -v qmllint || echo /usr/lib/qt6/bin/qmllint)}
if [ -x "$QMLLINT" ]; then
    lint_out=$("$QMLLINT" shell.qml core/*.qml services/*.qml components/*.qml modules/*/*.qml modules/pill/settings/*.qml 2>&1 || true)
    syntax_errs=$(printf '%s\n' "$lint_out" | grep -E "Error:|\[syntax\]" || true)
    if [ -n "$syntax_errs" ]; then
        printf '%s\n' "$syntax_errs" >&2
        exit 1
    fi
    echo "QML syntax OK."
else
    echo "qmllint not found; skipping QML syntax check."
fi
