#!/bin/sh
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="${TB_GODOT_DIR:-$HERE/../../game}"
GODOT="${GODOT:-godot}"
# build both GLBs (parallel), then render uniform contact sheets
cd "$HERE"
if [ "$1" != "norebuild" ]; then
  (timeout 115 blender -b --python build_char.py -- male > log_male.txt 2>&1) &
  (timeout 115 blender -b --python build_char.py -- female > log_female.txt 2>&1) &
  wait
  grep -h "DONE\|Traceback\|Error:" log_male.txt log_female.txt | grep -v Draco
fi
