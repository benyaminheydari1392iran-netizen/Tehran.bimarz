# تهران بی‌مرز — dedicated server 0.3.0 (EXPERIMENTAL)

`tehran-bimarz-server.pck` is the game exported with the feature tag `dedicated_server`, so it
starts straight into server mode (WebSocket, port 7860, protocol 2). No city, HUD or graphics
are built on the server.

Run with the official Godot 4.3-stable binary for your machine (not included: the sandbox had no
x86_64 Linux export template):

    ./Godot_v4.3-stable_linux.x86_64 --headless --main-pack tehran-bimarz-server.pck

Clients: in the game menu choose «آنلاین (آزمایشی)» → enter `ws://SERVER_IP:7860`
(or `wss://USERNAME-SPACENAME.hf.space` behind Hugging Face's TLS proxy) → «وصل شو».
The same APK can also host on a phone («میزبان شو», same Wi-Fi) or run a server with
`-- --server`.

Tested: this .pck run with Godot 4.3 (linux arm64, headless) + 2 headless game clients on
ws://127.0.0.1:7860: both joined, saw each other's name, outfit and movement, left cleanly.
Not tested: x86_64 binary, Hugging Face Space / wss, real phones, internet/NAT.
