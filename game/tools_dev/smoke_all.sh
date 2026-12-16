#!/bin/sh
# Full smoke test in two headless runs (each must finish < 2 min in the sandbox).
cd "$(dirname "$0")/.."
G=/workspace/tools/godot
timeout 115 $G --headless res://scenes/Main.tscn -- smoke part1 2>&1 | grep -E "^(PASS|FAIL)|SMOKE RESULT|SCRIPT ERROR" > /tmp/smoke1.log
timeout 115 $G --headless res://scenes/Main.tscn -- smoke part2 2>&1 | grep -E "^(PASS|FAIL)|SMOKE RESULT|SCRIPT ERROR" > /tmp/smoke2.log
grep -h "FAIL\|SCRIPT ERROR\|SMOKE RESULT" /tmp/smoke1.log /tmp/smoke2.log
