#!/bin/sh
# refresh the global class cache after adding class_name scripts
cd "$(dirname "$0")/.." && timeout 115 /workspace/tools/godot --headless --editor --quit-after 600 >/dev/null 2>&1
