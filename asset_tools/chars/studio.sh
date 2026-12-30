#!/bin/sh
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="${TB_GODOT_DIR:-$HERE/../../game}"
GODOT="${GODOT:-godot}"
cd "$GAME"
xvfb-run -a -s "-screen 0 1600x900x24" "$GODOT" --path . --rendering-driver opengl3 --resolution 1600x900 --script res://tools_dev/studio.gd -- "$@" 2>&1 | grep -E "SHOT|ERROR|SCRIPT" | grep -v ERR_CANT_OPEN | head -30
