#!/bin/sh
cd /workspace/work/godot_tehran
cp /workspace/work/chars/out/char_*.glb assets/chars/
timeout 100 /workspace/tools/godot --headless --path . --import >/dev/null 2>&1
