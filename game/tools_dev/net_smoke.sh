#!/bin/sh
# Local online smoke test: 1 headless dedicated server + 2 headless clients on ws://127.0.0.1:7860.
cd "$(dirname "$0")/.."
G=/workspace/tools/godot
rm -f /tmp/net_srv.log /tmp/net_a.log /tmp/net_b.log
timeout 100 $G --headless res://scenes/Main.tscn -- --server > /tmp/net_srv.log 2>&1 &
S=$!
sleep 3
timeout 90 $G --headless res://scenes/Main.tscn -- smoke netclient name=A > /tmp/net_a.log 2>&1 &
A=$!
timeout 90 $G --headless res://scenes/Main.tscn -- smoke netclient name=B > /tmp/net_b.log 2>&1 &
B=$!
wait $A; wait $B
kill $S 2>/dev/null
grep -h "NETRESULT" /tmp/net_a.log /tmp/net_b.log
grep -h "\[server\]" /tmp/net_srv.log | head -20
grep -h "SCRIPT ERROR" /tmp/net_srv.log /tmp/net_a.log /tmp/net_b.log | head
n=$(grep -h "NETRESULT" /tmp/net_a.log /tmp/net_b.log | grep -c "seen=true moved=true")
echo "NET SMOKE: $n/2 clients see each other moving"
