#!/bin/sh
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="${TB_GODOT_DIR:-$HERE/../../game}"
GODOT="${GODOT:-godot}"
cd "$GAME"
xvfb-run -a -s "-screen 0 1600x700x24" "$GODOT" --path . --rendering-driver opengl3 --resolution 1600x700 --script res://tools_dev/preview.gd -- "$@" 2>&1 | grep -E "TRIS|ERROR|SCRIPT" | head -20
