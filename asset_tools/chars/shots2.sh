#!/bin/sh
cd /workspace/work/godot_tehran
xvfb-run -a -s "-screen 0 1600x720x24" /workspace/tools/godot --path . --rendering-driver opengl3 --resolution 1600x720 res://scenes/Main.tscn -- shots v2 > /tmp/shots2.log 2>&1
echo DONE >> /tmp/shots2.log
