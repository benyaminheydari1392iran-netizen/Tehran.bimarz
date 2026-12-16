#!/bin/sh
cd /workspace/work/godot_tehran
xvfb-run -a -s "-screen 0 1600x700x24" /workspace/tools/godot --path . --rendering-driver opengl3 --resolution 1600x700 --script res://tools_dev/preview.gd -- "$@" 2>&1 | grep -E "TRIS|ERROR|SCRIPT" | head -20
