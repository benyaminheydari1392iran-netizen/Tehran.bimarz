#!/bin/sh
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="${TB_GODOT_DIR:-$HERE/../../game}"
GODOT="${GODOT:-godot}"
cd "$GAME"
cp "${TB_CHARS_OUT:-$HERE/out}"/char_*.glb assets/chars/
timeout 100 "$GODOT" --headless --path . --import >/dev/null 2>&1
