class_name AssetHook
extends RefCounted
## Drop-in point for the Blender assets being made in parallel (cars, items, props, weapons,
## phones, food, uniforms). Code asks for an asset by id; if the GLB exists it is used, otherwise
## a simple placeholder mesh built in code is returned. Nothing else has to change when the real
## GLBs land: copy them to the folders below (keep the node names documented in V3_NOTES.md).
##
##   res://assets/v3/cars/<model>.glb    body, wheel_fl wheel_fr wheel_rl wheel_rr, door_l door_r,
##                                       (optional) seat_driver, steering_wheel, lightbar
##   res://assets/v3/items/<id>.glb      fridge: door_top door_bottom   toaster: lever slot_l slot_r
##                                       kettle: lid button   phone: screen   wallet: flap
##                                       weapons: mag muzzle grip   tv: screen   console: (none)
##
## Pivots: a door / flap / lever node must have its origin on the hinge, so rotating it opens it.

const ROOTS := {"car": ["res://assets/v3/cars/"], "item": ["res://assets/v3/items/", "res://assets/v3/props/"],
	"building": ["res://assets/v3/buildings/"]}
static var _cache := {}

static func path_for(kind: String, id: String) -> String:
	for r in ROOTS.get(kind, []):
		var p: String = r + id + ".glb"
		if _cache.has(p):
			return p if _cache[p] != null else ""
		if ResourceLoader.exists(p):
			return p
	return ""

## Returns an instance of the GLB for (kind, id) or null when it is not there yet.
static func instance(kind: String, id: String) -> Node3D:
	var p := path_for(kind, id)
	if p == "":
		return null
	if not _cache.has(p):
		_cache[p] = load(p)
	var ps = _cache[p]
	if ps == null:
		return null
	return (ps as PackedScene).instantiate()

## Finds a descendant by exact node name (GLB node names are kept on import).
static func find(root: Node, nm: String) -> Node3D:
	if root == null:
		return null
	if str(root.name) == nm:
		return root as Node3D
	for c in root.get_children():
		var r := find(c, nm)
		if r:
			return r
	return null
