// v0.16 "interior mapping": every window shows a real room behind the glass (walls, floor, ceiling,
// sofa, shelf, picture, ceiling lamp, rug), traced per pixel in the window's own space. No geometry,
// no textures: one shader on the glass. Rooms vary per window; at night some are lit, warm or cool.
shader_type spatial;
render_mode cull_back;

uniform vec3 room_min = vec3(-1.5, 0.05, -3.6);
uniform vec3 room_max = vec3(1.5, 3.0, 0.5);
uniform float daylight = 1.0;      // 0 night .. 1 noon (set by main every frame)
uniform float lit_chance = 0.38;
uniform int mode = 0;            // 0 home, 1 shop (shelves of goods, tiles, strip lights)

varying vec3 lpos;
varying vec3 lcam;
varying flat vec3 iorg;
varying flat vec3 iscale;

float h1(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void vertex() {
	lpos = VERTEX;
	mat4 inv = inverse(MODEL_MATRIX);
	lcam = (inv * vec4(INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
	iorg = MODEL_MATRIX[3].xyz;
	iscale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

float box2(vec2 p, vec2 c, vec2 h) { vec2 d = abs(p - c) - h; return step(max(d.x, d.y), 0.0); }

void fragment() {
	vec3 ro = lpos;
	vec3 rd = normalize(lpos - lcam);
	float seed = h1(floor(iorg * 2.0 + vec3(0.37)));
	float seed2 = h1(floor(iorg * 2.0) + vec3(5.1, 1.3, 7.7));
	vec3 bmin = room_min;
	vec3 bmax = room_max;
	float tx = ((rd.x > 0.0 ? bmax.x : bmin.x) - ro.x) / (abs(rd.x) < 1e-4 ? 1e-4 : rd.x);
	float ty = ((rd.y > 0.0 ? bmax.y : bmin.y) - ro.y) / (abs(rd.y) < 1e-4 ? 1e-4 : rd.y);
	float tz = (bmin.z - ro.z) / min(rd.z, -1e-4);
	float t = min(tx, min(ty, tz));
	vec3 hp = ro + rd * t;
	vec3 sz = bmax - bmin;
	vec3 uvw = (hp - bmin) / sz;          // 0..1 inside the room

	// palette per room
	vec3 walls[6] = vec3[](vec3(0.86, 0.82, 0.74), vec3(0.78, 0.84, 0.86), vec3(0.88, 0.80, 0.72), vec3(0.82, 0.86, 0.78), vec3(0.90, 0.88, 0.86), vec3(0.74, 0.70, 0.78));
	vec3 wall = walls[int(seed * 5.99)];
	vec3 sofa_c = mix(vec3(0.42, 0.20, 0.16), vec3(0.18, 0.26, 0.40), step(0.5, seed2));
	vec3 col;
	if (mode >= 1) {
		// shops (sizes in metres via the instance scale). mode 1 grocery shelves, 2 eatery (tiled walls,
		// menu board, long counter), 3 clothes (garment rails), 4 showroom (glass cabinets, few items),
		// 5 books/toys (wooden shelves, slim items)
		vec3 szm = sz * iscale;
		vec3 shelf = (mode == 5) ? vec3(0.45, 0.3, 0.18) : vec3(0.88, 0.88, 0.86);
		if (t == tz || t == tx) {
			float u = (t == tz) ? uvw.x * szm.x : uvw.z * szm.z;
			float hy = uvw.y * szm.y;
			col = wall;
			if (mode == 1 || mode == 5) {
				if (hy > 0.25 && hy < 2.2) {
					float rh = (mode == 5) ? 0.33 : 0.39;
					float cw = (mode == 5) ? 0.06 : 0.22;
					float row = floor((hy - 0.25) / rh);
					float ry = fract((hy - 0.25) / rh);
					float cell = floor(u / cw);
					float cu = fract(u / cw);
					vec3 rnd = vec3(h1(vec3(cell, row, seed * 9.0)), h1(vec3(row, cell, 2.0 + seed)), h1(vec3(cell + 7.0, row, 5.0)));
					vec3 good = mix(vec3(0.75), rnd, 0.55);
					float gh = 0.45 + 0.4 * h1(vec3(cell, row, 9.0));
					col = shelf * 0.25;
					col = mix(col, good, step(ry, 0.08 + gh * 0.85) * step(0.1, ry) * step(0.08, cu) * step(cu, 0.94));
					col = mix(col, shelf, step(ry, 0.08));
				}
			} else if (mode == 2) {
				// white tiles to 1.6 m with a blue band, warm plaster above
				vec2 tq = vec2(u, hy) / 0.15;
				col = (hy < 1.6) ? vec3(0.93, 0.94, 0.95) * (0.9 + 0.1 * step(0.06, fract(tq.x)) * step(0.06, fract(tq.y))) : vec3(0.92, 0.82, 0.66);
				col = mix(col, vec3(0.12, 0.35, 0.65), step(abs(hy - 1.45), 0.07));
				if (t == tz && hy > 1.75 && hy < 2.4 && abs(uvw.x - 0.5) * szm.x < 1.1) {
					col = vec3(0.08, 0.09, 0.1);
					col = mix(col, vec3(0.95, 0.85, 0.5), step(0.55, fract(hy / 0.12)) * step(abs(uvw.x - 0.5) * szm.x, 0.9) * step(0.4, h1(vec3(floor(hy / 0.12), 3.0, seed))));
				}
			} else if (mode == 3) {
				col = wall * 0.95;
				// garment rail at 1.65 m with hanging clothes down to 0.75 m
				if (hy > 0.75 && hy < 1.65) {
					float cell = floor(u / 0.09);
					vec3 rnd = vec3(h1(vec3(cell, 1.0, seed)), h1(vec3(cell, 2.0, seed)), h1(vec3(cell, 3.0, seed)));
					vec3 cloth = mix(vec3(0.3), rnd, 0.6);
					float len = 0.75 + 0.5 * h1(vec3(cell, 4.0, seed));
					col = mix(col, cloth * (0.8 + 0.2 * fract(u / 0.09)), step(1.65 - hy, len * 0.9) * step(0.12, fract(u / 0.09)));
				}
				col = mix(col, vec3(0.7, 0.7, 0.72), step(abs(hy - 1.67), 0.02));
			} else {
				col = wall;
				// glass cabinets to 1.0 m (lit) and wall cases with a few lit items
				if (hy < 1.0) col = mix(vec3(0.85, 0.87, 0.9), vec3(0.2, 0.22, 0.25), step(hy, 0.15));
				if (hy > 0.82 && hy < 0.98) col = vec3(0.92, 0.95, 1.0) * (0.7 + 0.6 * step(0.7, h1(vec3(floor(u / 0.25), 1.0, seed))));
				if (hy > 1.3 && hy < 2.1) {
					float cell = floor(u / 0.5);
					col = mix(vec3(0.95, 0.96, 0.98), vec3(0.15), step(0.2, fract(u / 0.5)) * step(fract(u / 0.5), 0.3) * step(fract((hy - 1.3) / 0.27), 0.25));
				}
			}
			if (t == tz) {
				float cx = (uvw.x - 0.5) * szm.x;
				float cl = (mode == 2) ? szm.x * 0.42 : min(1.2, szm.x * 0.25);
				if (hy < 1.0 && abs(cx - szm.x * (mode == 2 ? 0.0 : 0.18)) < cl) col = mix(vec3(0.82, 0.82, 0.84), vec3(0.25, 0.26, 0.3), step(0.92, hy));
			}
		} else if (hp.y < (bmin.y + bmax.y) * 0.5) {
			vec2 p = vec2(hp.x * iscale.x, hp.z * iscale.z);
			col = (mode == 5) ? vec3(0.55, 0.38, 0.24) * (0.9 + 0.1 * step(0.03, fract(p.x * 5.0))) : vec3(0.9, 0.89, 0.86) * (0.88 + 0.12 * step(0.03, fract(p.x * 1.6)) * step(0.03, fract(p.y * 1.6)));
		} else {
			col = vec3(0.95, 0.95, 0.94);
			col = mix(col, vec3(1.7, 1.7, 1.65), step(abs(fract(hp.z * iscale.z * 0.5) - 0.5), 0.05) * step(abs(hp.x * iscale.x), 0.8));
		}
	} else if (t == tz) {
		// back wall: sofa, picture, shelf or wardrobe, skirting
		vec2 p = vec2(uvw.x, hp.y - bmin.y);
		col = wall;
		col = mix(col, wall * 0.7, step(p.y, 0.1));
		float sx = mix(0.3, 0.7, seed2);
		col = mix(col, sofa_c, box2(p, vec2(sx, 0.42), vec2(0.26, 0.42)));
		col = mix(col, sofa_c * 0.75, box2(p, vec2(sx, 0.62), vec2(0.27, 0.06)));
		col = mix(col, vec3(0.30, 0.22, 0.16), box2(p, vec2(sx, 1.75), vec2(0.13, 0.28)));
		col = mix(col, mix(vec3(0.75, 0.55, 0.35), vec3(0.35, 0.55, 0.6), seed), box2(p, vec2(sx, 1.75), vec2(0.11, 0.24)));
		float shx = sx > 0.5 ? 0.1 : 0.9;
		float shelf = box2(p, vec2(shx, 1.0), vec2(0.09, 1.0));
		vec3 shelf_c = vec3(0.36, 0.25, 0.17) * (0.75 + 0.25 * step(0.5, fract(p.y * 2.6)));
		col = mix(col, shelf_c, shelf);
	} else if (t == tx) {
		// side wall: a door on one side, a hung curtain edge near the window
		vec2 p = vec2(uvw.z, hp.y - bmin.y);
		col = wall * 0.88;
		float door_side = step(0.5, seed2) * 2.0 - 1.0;
		if (sign(hp.x) == door_side) {
			col = mix(col, vec3(0.45, 0.32, 0.22), box2(p, vec2(0.35, 1.05), vec2(0.12, 1.05)));
		}
		col = mix(col, wall * 0.7, step(p.y, 0.1));
	} else if (hp.y < (bmin.y + bmax.y) * 0.5) {
		// floor: wood planks or stone, a rug in the middle
		vec2 p = vec2(hp.x, hp.z);
		vec3 wood = vec3(0.50, 0.34, 0.22) * (0.85 + 0.15 * h1(vec3(floor(p.x * 5.0), 0.0, floor(p.y * 1.3 + floor(p.x * 5.0) * 0.37))));
		vec3 stone = vec3(0.78, 0.76, 0.72) * (0.9 + 0.1 * step(0.03, fract(p.x * 1.6)) * step(0.03, fract(p.y * 1.6)));
		col = seed > 0.45 ? wood : stone;
		vec2 rc = vec2((bmin.x + bmax.x) * 0.5, mix(bmin.z, bmax.z, 0.45));
		float rug = box2(p, rc, vec2(sz.x * 0.28, sz.z * 0.22));
		vec3 rug_c = mix(vec3(0.55, 0.12, 0.12), vec3(0.15, 0.2, 0.42), seed2) * (0.8 + 0.2 * sin(p.x * 20.0) * sin(p.y * 20.0));
		col = mix(col, rug_c, rug);
	} else {
		// ceiling with a lamp
		vec2 p = vec2(hp.x, hp.z);
		col = vec3(0.92, 0.91, 0.88);
		vec2 lc = vec2((bmin.x + bmax.x) * 0.5, mix(bmin.z, bmax.z, 0.5));
		col = mix(col, vec3(1.4, 1.3, 1.1), step(length(p - lc), 0.18));
	}
	// soft corners and depth
	vec3 e = min(uvw, 1.0 - uvw);
	float corner = smoothstep(0.0, 0.12, min(min(e.x * sz.x, e.y * sz.y) , e.z * sz.z * 2.0) * 0.6 + 0.02);
	col *= 0.55 + 0.45 * corner;
	float depth = clamp((ro.z - hp.z) / sz.z, 0.0, 1.0);
	// light: daylight falls off into the room; at night only lit rooms glow
	bool lit = h1(iorg + vec3(3.3)) < lit_chance;
	vec3 warm = mix(vec3(1.0, 0.78, 0.5), vec3(0.85, 0.92, 1.0), step(0.75, seed2));
	float day_in = daylight * mix(0.62, 0.2, depth);
	vec3 lamp = lit ? warm * mix(1.25, 0.8, depth) : vec3(0.03, 0.035, 0.05);
	if (mode >= 1) lamp = vec3(1.0, 0.98, 0.94) * mix(1.35, 1.0, depth);
	vec3 inside = col * (vec3(day_in) + lamp * (mode >= 1 ? 0.85 : (1.0 - daylight * 0.85)));
	ALBEDO = vec3(0.015);
	EMISSION = inside;
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.55;
}
