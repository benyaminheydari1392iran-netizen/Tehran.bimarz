# AI Handoff Guide — تهران بی‌مرز (Tehran Bi-Marz)

> **برای صاحب پروژه (بنیامین):** این فایل را همراه لینک مخزن به هر هوش مصنوعی دیگری (ChatGPT، Claude، Gemini، Cursor، Copilot…) بدهید. بخش «پرامپت آماده» در پایین را کپی کنید. بقیهٔ فایل به انگلیسی است چون مدل‌های کدنویسی با آن دقیق‌تر کار می‌کنند؛ ولی به هوش مصنوعی بگویید **با شما فارسی حرف بزند**.

This document lets another AI agent (or human) continue this project exactly where it was left, with the same rules and quality bar. Read it fully before touching code.

---


## 0. FIRST: the task board (mandatory)

**docs/TASKS.md is the live task board.** Read it before anything else. Every time you start a task, add it under "In progress"; when it is finished and tested, delete it from "In progress" and add a dated line under "Done" with the commit hash. Never delete unfinished work — update where it stopped. Update TASKS.md in the same commit as the work. This rule is part of the project; keep it in this file and in TASKS.md.

## 1. What the game is

- 3D open-world life-sim set in Tehran, **Android first**, full **Persian (RTL) UI**. Engine: **Godot 4.3-stable, GL Compatibility renderer** (do not upgrade to 4.4+, do not switch to Forward+/Mobile, do not port to Unity).
- Player starts from zero at a **bus station** (no story intro cutscene). Needs: hunger, thirst, energy, health. First goal: **driving school** → licence → **Snap** (Iranian ride-hailing) job.
- Long-term vision: **Roblox-like** customisation and **online roles played by real people** (police, smugglers, hackers, document forgers, doctors). Today: **single-player offline is the real game; online is experimental.**
- Violence is non-graphic: people fall down and get up, no blood.

## 2. Repository layout

```
game/                 Godot 4.3 project (open game/project.godot)
  scenes/Main.tscn    the only main scene; everything is built in code
  scripts/            all GDScript (see §4)
  assets/             GLB models (chars, items, cars), textures, fonts
  tools_dev/          dev-only scenes/scripts (preview, studio, refresh_classes.sh)
  export_presets.cfg  Android export preset (package ir.tehranbimarz.game)
asset_tools/          Blender 4.3 Python generators (models are procedural, NOT hand-sculpted, NOT Tripo/AI-generated)
  chars/              male/female bodies, 53-bone rig, clothes, hair, uniforms (uniforms_catalog.py)
  items/              65 handheld/interactive items (build_items.py) + _tex/ textures
  cars/               16 cars inspired by Iranian/foreign models (build_cars.py)
docs/                 ARCHITECTURE, ASSET_STYLE_GUIDE, ONLINE_GUIDE, ROADMAP, examples/, this file
```

Excluded from git on purpose: `.godot/` (import cache), APK builds except tagged releases, Blender render sheets, intermediate GLBs in asset_tools (built GLBs live in `game/assets`).

## 3. Build & run

```bash
# Desktop run
godot --path game                       # F5 in editor; mouse emulates touch
# Headless smoke test (must pass before every commit)
godot --headless --path game res://scenes/Main.tscn -- smoke
# After adding any script with class_name
bash game/tools_dev/refresh_classes.sh
# Android APK (needs Android SDK + Godot 4.3 export templates + debug keystore)
godot --headless --path game --export-debug "Android" ../tehran-bimarz.apk
apksigner verify --print-certs tehran-bimarz.apk
# Rebuild assets (Blender 4.3, background mode)
blender -b --factory-startup --python asset_tools/items/build_items.py -- all
blender -b --factory-startup --python asset_tools/cars/build_cars.py
blender -b --factory-startup --python asset_tools/chars/build_char.py
```

⚠️ Blender scripts contain absolute sandbox paths (`/workspace/work/...`). Replace them with paths relative to the script (`os.path.dirname(__file__)`) before running on your machine. This is a known TODO.

Screenshots/video in a headless Linux box: `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game ...` (see `tools_dev/preview.gd`, `--write-movie` for video).

## 4. Code architecture (short — full version in docs/ARCHITECTURE.md)

| Script | Role |
|---|---|
| `game_state.gd` (autoload `GameState`) | money, needs, licence, inventory, wanted stars, save/load (`user://`, autosave 60 s), local accounts |
| `network.gd` (autoload `Network`) | experimental multiplayer (WebSocketMultiplayerPeer, port 7860). The old ENet `Net` autoload was removed in v0.4 |
| `main.gd` | boots loader → menu → character creator → world; owns game loop & mode switches |
| `loader.gd` | loading screen (Tehran skyline, rotating tips, progress) |
| `city.gd` | builds the neighbourhood procedurally (streets, jube, lights, shop facades & interiors) |
| `player.gd`, `humanoid.gd`, `arm_pose.gd` | character controller, skeleton/animation, hand poses for held items |
| `wardrobe.gd`, `dresser.gd` | clothing catalogue + applying outfits/colours/patterns to the rig |
| `items.gd`, `prop.gd`, `asset_hook.gd` | item GLB registry (`Items.GLB_NAMES`), interactive props (fridge door, toaster slots, TV, sofa) |
| `car.gd` | VehicleBody3D cars: doors, steering wheel, paint recolour, lights; models face −Z and are rotated to +Z on load |
| `npcs.gd` | pedestrians, traffic, role NPCs (uniformed police/doctors) |
| `weapons.gd` | non-graphic weapons, aiming, ammo, police wanted system |
| `hud.gd`, `ui_kit.gd`, `ui_icon.gd`, `joystick.gd`, `map_view.gd` | Persian UI, phone with apps (messages, Snap, bank, map, camera, contacts, settings), touch joystick, minimap |
| `smoke_test.gd` | automated test run with `-- smoke`; prints PASS/FAIL per check |

Conventions: everything built in code (no hand-made .tscn trees beyond Main); Persian strings directly in code (UTF-8); `class_name` registries refreshed with `refresh_classes.sh`; GLB node names are a contract (e.g. cars: `door_l/door_r/door_rl/door_rr`, `steering_wheel`, material `paint`, `light_head/light_tail`; toaster: `slot_l/slot_r`).

## 5. Rules the owner set (keep them)

1. **Talk to the owner in Persian.** Use absolute dates (YYYY-MM-DD).
2. **Research briefly before building**; don't over-search.
3. **3D assets are generated with Blender Python scripts** in `asset_tools/`. No Tripo or other AI 3D services. Keep the style guide (docs/ASSET_STYLE_GUIDE.md): low-poly but clean, good textures, cars 3.5k–6.5k tris.
4. **Shops are entered by walking through the door** (no "enter" menu teleport).
5. **No story intro**; the game starts at the bus station.
6. In-game console/debug PIN is `1234` (owner's own use).
7. **Never claim online multiplayer works** unless it was actually tested between two devices over the internet. Say exactly what was tested.
8. **Owner approves the look (screenshots) before an APK is exported/released.**
9. Single-player offline must always keep working.
10. Don't embed copyrighted PDFs/music; generate or use clearly free assets.
11. Run the smoke test before each commit; commit small, descriptive messages.

## 6. Current state (2026-12-16, v0.3.0 in progress)

Done: 16 cars with working doors/steering/paint · 65 Blender items (food, phones, wallet, consoles, kitchen) · ~70 clothing pieces + 30 uniform pieces / 21 role outfits · 17 hair styles · kitchen props wired (fridge, toaster, TV, sofa) · weapons + police wanted stars · wallet/ATM/gun shop/kiosk · console mini-game · phone apps · new loading screen · driving school + Snap job · smoke test (76 checks at last count).

Open / next (see docs/ROADMAP.md):
- Kitchen interactions polish (cook, eat at table)
- Shooting ↔ police AI tuning
- More phone apps
- Expand Tehran beyond one neighbourhood; better skyline on loading screen
- Hair & face customisation depth
- Uniform clipping fixes (long coat etc.)
- Make Blender scripts path-independent
- Sound & music (none yet)
- Player-run roles online (police, smuggler, hacker) — design only
- Release signing key (currently debug-signed); test on real phones (low-end performance unknown); verify Persian keyboard input on Android

Known issues: some GLB node names vs code mismatches were fixed in v0.3 — re-check with smoke test if you rebuild assets. The motorbike model has 2 wheels (car.gd uses outrigger wheels).

## 7. Online status (be honest)

- `network.gd` (autoload `Network`) uses Godot `WebSocketMultiplayerPeer`, protocol 2, port 7860. Tested **locally** (1 server + 2 clients on 127.0.0.1). Not tested across the internet.
- To play over the internet you need a always-on server. Guide: docs/ONLINE_GUIDE.md (Hugging Face Docker Space → `wss://USERNAME-SPACENAME.hf.space`; may require a paid plan — unverified; alternatives: any VPS running the headless build with `--server`).
- Accounts are local only (`user://accounts.json`); no server-side accounts yet.

## 8. How to work on this project (process that worked)

1. Read README, this file, ARCHITECTURE.md, ROADMAP.md.
2. Pick one roadmap item; state the plan to the owner in 2–3 Persian sentences.
3. If it needs new models: extend the right `asset_tools/*` script, render a preview sheet, show the owner.
4. Wire into `game/scripts/*`, add a smoke-test check, run smoke test.
5. Take screenshots (xvfb) → owner approves → export APK → verify with `apksigner` → note size + SHA-256.
6. Update docs/TASKS.md (move the task to Done), then commit + push; for a release, create a GitHub Release with honest notes (what's tested / not tested).

---

## 9. پرامپت آماده (کپی کنید و به هوش مصنوعی دیگر بدهید)

```
You are continuing development of my Godot 4.3 Android game "تهران بی‌مرز" (Tehran Bi-Marz).
Repository: https://github.com/benyaminheydari1392iran-netizen/Tehran.bimarz
First read docs/TASKS.md, README.md, docs/AI_HANDOFF.md, docs/ARCHITECTURE.md and docs/ROADMAP.md completely.
Follow every rule in section 5 of AI_HANDOFF.md. Always answer me in Persian.
Stay on Godot 4.3 + GL Compatibility; build 3D models only with the Blender Python scripts in asset_tools/.
Never say online works unless you tested it between two devices; keep single-player working.
Before exporting an APK, show me screenshots and wait for my approval.
Start by telling me (in Persian) what state the project is in and propose the next 3 tasks from the roadmap.
```

اگر هوش مصنوعی به مخزن دسترسی مستقیم ندارد: مخزن را از GitHub به‌صورت ZIP دانلود کنید (Code ← Download ZIP) و فایل‌ها را به آن بدهید، یا حداقل `README.md`، `docs/AI_HANDOFF.md` و فایل اسکریپتی که می‌خواهید تغییر کند را آپلود کنید.
