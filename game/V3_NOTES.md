# Tehran Bi-Marz v0.3.0 — notes (2026-12-16)

## Delivered
- APK: /workspace/output/tehran-bimarz-v0.3.apk (0.3.0, versionCode 3, debug-signed, 87,717,678 bytes,
  SHA-256 00d52738bcc3c7b98a0d7f165dd39f3855a64ef68b0a54d1658b3419b67e84e7, apksigner v1+v2+v3 OK, arm64 + armv7)
- Server pack: /workspace/output/tehran-bimarz-server-0.3.0/tehran-bimarz-server.pck (+ README.md)
- Screenshots: /workspace/output/tehran-bimarz-screenshots/v3/ (Xvfb + llvmpipe)

## Done in v0.3
- main.gd wiring: nearest-prop context buttons (touch only), hold_item / stow_item / use_held / consume_item,
  eat & drink arm animation, sit_on, sleep_in_bed, open_console_game, ATM (card -> cash), gun seller (cash),
  kiosk (cash), on_target_hit, on_wanted_changed -> npcs.dispatch_police, arrest (fine, guns confiscated,
  wake at bus station), Weapons node with fire/aim/reload/use/stow (HUD buttons + J/K/R/G/H keys),
  car enter/exit through the driver door with door animation, supermarket groceries go to the bag,
  _tip_once Persian guided tip for every new system.
- hud.gd: fire/aim/reload/use/stow buttons, context row, crosshair, ammo (LTR), wanted stars (drawn),
  bag inventory with hold/eat buttons, wallet sheet (card + cash), ATM sheet, console mini-game
  «شکار ستاره», phone apps: messages, Snap, bank+wallet, map, camera (saves user://photos), gallery,
  contacts with canned offline replies, settings.
- Blender assets: 16 cars in res://assets/v3/cars (wrapped 180°, door_l/r/rl/rr, steering_wheel,
  `paint` recolour, GLB interior, bike on outrigger wheels), traffic + police/ambulance/taxi/bus use them;
  65 item GLBs in res://assets/v3/items (Items.GLB_NAMES; fridge/toaster/kettle/tv/console/sofa/bed props).
- Uniforms: new char_male/female.glb, 37 uniform items + 21 ROLE_OUTFITS in wardrobe.gd (9th field = meta),
  meta-aware visibility (over_hijab, hides_hair, open_front, short_sleeve, needs), long coats never on
  random males, every 3rd pedestrian in a job uniform, traffic officer + guard, uniforms in the wardrobe.
- Loader port (scripts/loader.gd): radial red bg + pattern, Tehran skyline (Alborz, Milad, Azadi,
  blinking windows), floating logo, RTL progress + spark + Persian %, rotating tips, city-reveal fade.
- EXPERIMENTAL online (scripts/network.gd autoload `Network`, WebSocket, protocol 2): main-menu and
  game-menu «آنلاین (آزمایشی)» sheet: Host (listen server in the game, port 7860, same Wi-Fi),
  Join (ws://IP:7860, bare IP, wss://NAME.hf.space), Leave; `-- --server` or the server.pck =
  dedicated headless server. Synced: spawn/despawn, position, yaw, walk speed, sit/drive/hidden flags,
  outfit, name label. Everything else stays local. Offline is the default.

## Tests
- tools_dev/smoke_all.sh: part1 48/48 + part2 45/45 = 93/93 headless.
- tools_dev/net_smoke.sh: dedicated server + 2 headless clients on 127.0.0.1:7860 -> both see each
  other's name, outfit colour and movement (2/2). Also run with the exported server.pck (2/2).
- tools_dev/net_smoke_host.sh: in-game host + 1 client -> both saw each other moving.
- Not tested: real phones, real Wi-Fi/LAN between devices, Hugging Face wss, internet/NAT,
  more than 2 clients, x86_64 server binary, performance on Android GPUs.

## Hooks / conventions
- AssetHook: res://assets/v3/cars/<id>.glb, res://assets/v3/items/<id>.glb (fallback placeholders).
- Prop.GLB_IDS maps prop kind -> GLB name (console -> console_home).
- Screenshot tour: `xvfb-run ... godot --rendering-driver opengl3 res://scenes/Main.tscn -- shots v3a|v3b|v3c|v3d|v3e`
  (~1 fps on llvmpipe; each group < 2 min).

## Remaining / next
- Job-uniform line-up screenshot (06) came out empty (camera faced away); fix and re-shoot.
- Online: server-authoritative money/items/roles, chat UI (RPC exists), car sync, interpolation buffer,
  reconnect, HF Space deploy test.
- Remote players in cars show as a seated driver without a car.
- Tip card is modal-ish and can cover context buttons; consider a smaller tip style.
- Real-device FPS check; LODs for cars; release signing key.
