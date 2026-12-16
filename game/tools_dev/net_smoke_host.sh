#!/bin/sh
# Listen-server test: client H hosts inside the game (plays as peer 1), client B joins it.
cd "$(dirname "$0")/.."
G=/workspace/tools/godot
timeout 90 $G --headless res://scenes/Main.tscn -- smoke netclient nethost name=H > /tmp/net_h.log 2>&1 &
H=$!
sleep 4
timeout 85 $G --headless res://scenes/Main.tscn -- smoke netclient name=B > /tmp/net_b2.log 2>&1 &
B=$!
wait $H; wait $B
grep -h "NETRESULT\|SCRIPT ERROR" /tmp/net_h.log /tmp/net_b2.log
n=$(grep -h "NETRESULT" /tmp/net_h.log /tmp/net_b2.log | grep -c "seen=true moved=true")
echo "NET HOST SMOKE: $n/2 see each other moving"
