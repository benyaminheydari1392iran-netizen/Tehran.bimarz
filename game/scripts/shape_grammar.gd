class_name ShapeGrammar
extends RefCounted
## v0.11 shape grammar for the city's ordinary apartment blocks (after Müller et al., "Procedural
## Modeling of Buildings", 2006), with rules taken from real Tehran 4-6 storey apartments:
##
##   Lot        -> Ground  Shaft  Crown
##   Ground     -> Shop | Pilotis                      (open parking under the building, پیلوت)
##   Shaft      -> Floor{n}  [Setback]                 (top floor pulled back = penthouse terrace)
##   Floor      -> Split_x(Pattern)                    (the building keeps ONE pattern on every floor)
##   Pattern    -> W W W | W B W | B W B | S W W | W S W | D W D | W B B W ...
##   W -> Window   B -> Balcony(window + slab + rail)   D -> WideWindow   S -> StairCore
##   StairCore  -> small square windows offset half a storey (landing light), a vertical strip
##   Crown      -> Parapet  RoofRoom(خرپشته over the stair)  Tanks  Dish
##
## derive() expands the rules into a plan; city.gd turns each terminal into batched meshes.

const PATTERNS := {
	2: [["W", "W"], ["W", "B"], ["S", "W"], ["D", "W"]],
	3: [["W", "W", "W"], ["W", "B", "W"], ["B", "W", "B"], ["S", "W", "W"], ["W", "S", "W"], ["D", "S", "D"]],
	4: [["W", "B", "B", "W"], ["B", "W", "W", "B"], ["W", "W", "S", "W"], ["D", "W", "W", "D"], ["W", "S", "B", "W"]],
	5: [["W", "B", "S", "B", "W"], ["B", "W", "S", "W", "B"], ["D", "W", "S", "W", "D"]],
}

## Expand Lot(w, floors). `has_shop` decides the Ground rule.
static func derive(rng: RandomNumberGenerator, w: float, floors: int, has_shop: bool) -> Dictionary:
	var n := clampi(int(round((w - 0.6) / 3.0)), 1, 6)
	var pat: Array
	if PATTERNS.has(n):
		var opts: Array = PATTERNS[n]
		pat = opts[rng.randi() % opts.size()]
	else:
		pat = []
		for i in n:
			pat.append("S" if i == n / 2 else ("B" if i % 2 == 0 and rng.randf() < 0.5 else "W"))
	var plan := {
		"ground": "shop" if has_shop else "pilotis",
		"pattern": pat,
		"bay_w": (w - 0.6) / float(n),
		"floors": floors,
		"setback": floors >= 4 and rng.randf() < 0.55,
		"stair": pat.find("S"),
		"crown": "roofroom" if pat.has("S") else "parapet",
		"balcony_rail": ["glass", "iron", "solid"][rng.randi() % 3],
		"ac_chance": rng.randf_range(0.05, 0.3),
	}
	return plan

## Bay centre x (building frame) for bay i of the plan.
static func bay_x(plan: Dictionary, i: int) -> float:
	var n: int = plan.pattern.size()
	var bw: float = plan.bay_w
	return -(n - 1) * bw / 2.0 + i * bw
