#!/bin/sh
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="${TB_GODOT_DIR:-$HERE/../../game}"
GODOT="${GODOT:-godot}"
cd "$GAME"
xvfb-run -a -s "-screen 0 1600x720x24" "$GODOT" --path . --rendering-driver opengl3 --resolution 1600x720 res://scenes/Main.tscn -- shots v2 > /tmp/shots2.log 2>&1
echo DONE >> /tmp/shots2.log
