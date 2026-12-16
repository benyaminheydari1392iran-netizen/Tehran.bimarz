# Cars (assets_v3/cars): status and next steps — 2026-12-16

## Done
- 16 GLBs built from `build_cars.py` (v2 builder, original kept as `build_cars_v0_original.py`):
  parandeh, pars_no, saman, paykanak, donya, mersedeh, beemer, porche, hodai, lander, vanti,
  taxi, police, ambulance, bus, motor. Triangles: 3.5k (motor) to 6.3k (bus); all inside budget.
- Body is a loft with **real wheel arches** (arched cut-outs and wheel-well tunnels) and
  **door openings cut out of the body**: opening a door shows the cabin (floor, seats, dash,
  side cards, steering wheel). Doors are solidified panels (outside = paint, inside = interior
  card) with their window and handle in a child node `<door>_glass`.
- 4-door cars have `door_l door_r door_rl door_rr`; porche, vanti, ambulance have 2;
  bus has `door_l` (driver), `door_r` (front passenger), `door_rr` (middle passenger).
- Orientation is +Y up, front at -Z, metres. Wheels have their origin at the wheel centre. The
  door origin is on the front hinge edge, so turning `rotation.y` opens the door (left doors
  negative, right doors positive; angles are in cars_report.json).
- Materials: `paint` (recolourable), `accent`, `glass` (BLEND, double-sided), `light_head` /
  `light_tail` / `light_beacon` emissive, `chrome`, `trim`, `interior`, `tyre`/`rim`/`decal` use atlas.png.
- `renders/sheet_cars.png` is the contact sheet. Each car has two tiles: a front 3/4 view with the
  doors shut, and a rear 3/4 view with the left doors open. Tiles are in `renders/tiles/`.
- `cars_report.json` lists files, tris, nodes, the hierarchy, dimensions, wheel centres in Godot
  axes, doors (hinge position, open angle, length), materials and paint colour variants.

## How to rebuild
```
blender -b --python build_cars.py -- [--only parandeh,bus] [--render]
python3 make_sheet.py            # -> renders/sheet_cars.png
python3 glbcheck.py [name]       # inspect GLB node tree / material flags
```
Blender here is Debian's `blender` 4.3.2 (arm64) plus `python3-numpy`. I installed them with apt
on 2026-12-16 because /usr/bin/blender was missing. If the sandbox resets, run:
`sudo apt-get install -y --no-install-recommends blender python3-numpy`.
The previews come from the numpy software rasterizer `carrender.py`, because EEVEE and Workbench don't run here.

## Mismatches with the current Godot code (godot_tehran was NOT touched)
1. `scripts/car.gd` treats the model as facing **+Z** (car's left = +X), but these GLBs face **-Z**.
   Fix it in Godot: wrap the model in a Node3D with `rotation_degrees.y = 180`, or flip the
   signs in car.gd. Once rotated, the door sign convention in car.gd (door_l uses the negative
   angle) still holds.
2. car.gd only collects `door_l` / `door_r`. To animate the rear doors it also needs
   `door_rl` / `door_rr`, and for the bus the middle door `door_rr`.
3. `asset_hook.gd` documents `steering_wheel` and `lightbar`. Those are the names used here.
4. The motorbike has only `wheel_fl` and `wheel_rl`. car.gd builds a VehicleWheel3D per wheel
   node, so a bike needs its own balance logic, or two hidden outrigger wheels.
5. car.gd builds its own code interior (`_build_interior`). The GLBs now carry a real
   `interior` node, so the code one can be dropped or hidden for these models.
6. Copy the GLBs to `res://assets/v3/cars/` when Godot integration is approved.

## Possible improvements (not done)
- The sedans share one silhouette family with different proportions. They could use more
  individual noses (grille/lamp shapes) and a bonnet/trunk crease.
- There are no openable bonnet or trunk nodes. The bus doors swing like car doors; they are not folding doors.
- Real LODs are not made. A ~2k-tri LOD could come from the same builder with a larger
  `station_step` and `wheel_seg=14`.
- The previews are orthographic software renders. Check materials once in the Godot editor,
  especially glass sorting and emissive strength.
