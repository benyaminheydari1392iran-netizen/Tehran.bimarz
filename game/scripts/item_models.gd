class_name ItemModels
extends RefCounted
## v0.16.1: proper shapes for every item that used to be a grey cube (football, doll, RC car,
## books, flowers, sweets...). Built from primitives with real proportions, centred on the hand,
## +Y up, front -Z. Returns false for ids it does not know.

static func _m(c: Color, r := 0.6, me := 0.0) -> StandardMaterial3D:
	return Mat.col(c, r, me)

static func _ball_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
varying vec3 lp;
void vertex(){ lp = VERTEX; }
void fragment(){
	vec3 d = normalize(lp);
	// 12 pentagon centres = icosahedron vertices
	float g = 1.618034;
	vec3 c[12] = vec3[](vec3(-1,g,0),vec3(1,g,0),vec3(-1,-g,0),vec3(1,-g,0),vec3(0,-1,g),vec3(0,1,g),vec3(0,-1,-g),vec3(0,1,-g),vec3(g,0,-1),vec3(g,0,1),vec3(-g,0,-1),vec3(-g,0,1));
	float best = -1.0;
	for (int i = 0; i < 12; i++) best = max(best, dot(d, normalize(c[i])));
	float pent = step(0.93, best);
	float seam = smoothstep(0.004, 0.0, abs(fract(best * 18.0) - 0.5) - 0.47) * (1.0 - pent);
	ALBEDO = mix(vec3(0.95), vec3(0.04), pent) * (1.0 - seam * 0.35);
	ROUGHNESS = 0.45;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

static func build(id: String, n: Node3D) -> bool:
	match id:
		"toop":
			var b := Mat.sphere(n, 0.11, Vector3(0, 0.08, 0.04), _m(Color.WHITE), Vector3.ONE, 24)
			b.material_override = _ball_mat()
		"aroosak":
			var dress := _m(Color(0.85, 0.3, 0.45), 0.8)
			var skin := _m(Color(0.95, 0.78, 0.65), 0.7)
			Mat.cyl(n, 0.025, 0.05, 0.1, Vector3(0, 0.05, 0.04), dress, 12)
			Mat.sphere(n, 0.035, Vector3(0, 0.135, 0.04), skin, Vector3.ONE, 12)
			Mat.sphere(n, 0.038, Vector3(0, 0.15, 0.045), _m(Color(0.35, 0.2, 0.1), 0.9), Vector3(1, 0.7, 1), 10)
			for sx in [-1.0, 1.0]:
				var a := Mat.cyl(n, 0.009, 0.009, 0.07, Vector3(sx * 0.04, 0.07, 0.04), skin, 6)
				a.rotation.z = sx * 0.35
				Mat.cyl(n, 0.01, 0.01, 0.04, Vector3(sx * 0.015, -0.01, 0.04), skin, 6)
			Mat.sphere(n, 0.005, Vector3(-0.012, 0.14, 0.008), _m(Color.BLACK), Vector3.ONE, 6)
			Mat.sphere(n, 0.005, Vector3(0.012, 0.14, 0.008), _m(Color.BLACK), Vector3.ONE, 6)
		"mashin":
			var body := _m(Color(0.85, 0.1, 0.1), 0.3, 0.4)
			Mat.box(n, Vector3(0.12, 0.035, 0.22), Vector3(0, 0.04, 0.04), body)
			Mat.box(n, Vector3(0.1, 0.035, 0.1), Vector3(0, 0.072, 0.05), _m(Color(0.1, 0.12, 0.15), 0.1, 0.3))
			Mat.box(n, Vector3(0.12, 0.012, 0.03), Vector3(0, 0.09, -0.06), body)
			for wx in [-0.065, 0.065]:
				for wz in [-0.03, 0.11]:
					var w := Mat.cyl(n, 0.025, 0.025, 0.02, Vector3(wx, 0.025, wz), _m(Color(0.08, 0.08, 0.08), 0.9), 12)
					w.rotation.z = PI / 2
		"powerbank":
			Mat.box(n, Vector3(0.07, 0.13, 0.016), Vector3(0, 0.05, 0.04), _m(Color(0.15, 0.16, 0.18), 0.35, 0.3))
			for i in 4:
				Mat.box(n, Vector3(0.006, 0.006, 0.002), Vector3(-0.015 + i * 0.01, 0.09, 0.03), Mat.col(Color(0.2, 0.6, 1.0), 0.3, 0, Color(0.3, 0.7, 1.0), 1.5))
		"lamp":
			Mat.sphere(n, 0.03, Vector3(0, 0.09, 0.04), Mat.col(Color(0.97, 0.97, 0.95), 0.2, 0.0, Color(1, 0.97, 0.9), 0.4), Vector3(1, 1.15, 1), 14)
			Mat.cyl(n, 0.017, 0.022, 0.03, Vector3(0, 0.055, 0.04), _m(Color(0.95, 0.95, 0.95), 0.5), 12)
			Mat.cyl(n, 0.013, 0.013, 0.022, Vector3(0, 0.03, 0.04), _m(Color(0.75, 0.72, 0.6), 0.3, 0.9), 12)
		"saffron":
			Mat.box(n, Vector3(0.06, 0.02, 0.04), Vector3(0, 0.02, 0.04), _m(Color(0.9, 0.85, 0.7), 0.4))
			Mat.box(n, Vector3(0.05, 0.004, 0.032), Vector3(0, 0.032, 0.04), _m(Color(0.75, 0.12, 0.05), 0.8))
		"carpet":
			var cm := Mat.tex("carpet_persian", Color.WHITE, 1.0, 0.95) if ResourceLoader.exists("res://assets/tex/carpet_persian_diff.jpg") else _m(Color(0.55, 0.1, 0.12), 0.95)
			var r := Mat.cyl(n, 0.07, 0.07, 0.6, Vector3(0, 0.05, 0.1), cm, 16)
			r.rotation.x = PI / 2
		"copper":
			var cu := _m(Color(0.78, 0.45, 0.25), 0.3, 0.9)
			Mat.cyl(n, 0.07, 0.055, 0.1, Vector3(0, 0.05, 0.05), cu, 18)
			Mat.cyl(n, 0.074, 0.074, 0.008, Vector3(0, 0.104, 0.05), cu, 18)
			Mat.sphere(n, 0.012, Vector3(0, 0.118, 0.05), cu, Vector3.ONE, 8)
		"china":
			var pm := _m(Color(0.97, 0.96, 0.94), 0.2)
			for i in 4:
				Mat.cyl(n, 0.09 - i * 0.005, 0.07 - i * 0.005, 0.012, Vector3(0, 0.01 + i * 0.013, 0.06), pm, 20)
			Mat.cyl(n, 0.035, 0.028, 0.05, Vector3(0, 0.085, 0.06), pm, 16)
		"fabric":
			var f := Mat.cyl(n, 0.06, 0.06, 0.34, Vector3(0, 0.05, 0.08), _m(Color(0.55, 0.12, 0.2), 0.7), 16)
			f.rotation.z = PI / 2
			var f2 := Mat.cyl(n, 0.061, 0.061, 0.06, Vector3(0, 0.05, 0.08), _m(Color(0.85, 0.65, 0.2), 0.5), 16)
			f2.rotation.z = PI / 2
		"kotob", "divan", "roman", "majale":
			var cov: Color = {"kotob": Color(0.1, 0.45, 0.75), "divan": Color(0.45, 0.1, 0.08), "roman": Color(0.15, 0.35, 0.2), "majale": Color(0.9, 0.75, 0.1)}[id]
			var th := 0.008 if id == "majale" else 0.03
			Mat.box(n, Vector3(0.15, 0.21, th), Vector3(0, 0.07, 0.04), _m(cov, 0.6))
			Mat.box(n, Vector3(0.143, 0.2, th + 0.002), Vector3(0.004, 0.07, 0.04), _m(Color(0.96, 0.94, 0.88), 0.9))
			Mat.box(n, Vector3(0.15, 0.21, 0.003), Vector3(0, 0.07, 0.04 + th / 2.0), _m(cov, 0.6))
			if id == "divan":
				Mat.box(n, Vector3(0.09, 0.12, 0.001), Vector3(0, 0.07, 0.04 + th / 2.0 + 0.002), _m(Color(0.85, 0.68, 0.25), 0.3, 0.8))
		"daftar":
			Mat.box(n, Vector3(0.15, 0.21, 0.012), Vector3(0, 0.07, 0.04), _m(Color(0.2, 0.3, 0.6), 0.6))
			var pen := Mat.cyl(n, 0.005, 0.005, 0.14, Vector3(0.03, 0.08, 0.05), _m(Color(0.1, 0.2, 0.8), 0.3), 6)
			pen.rotation.z = 0.3
		"jamedadi":
			var j := Mat.cyl(n, 0.03, 0.03, 0.2, Vector3(0, 0.04, 0.04), _m(Color(0.2, 0.5, 0.75), 0.7), 12)
			j.rotation.z = PI / 2
			var z := Mat.box(n, Vector3(0.19, 0.004, 0.006), Vector3(0, 0.07, 0.04), _m(Color(0.75, 0.75, 0.78), 0.3, 0.9))
			z.name = "zip"
		"gol":
			var stem := _m(Color(0.2, 0.45, 0.15), 0.7)
			var wrap := _m(Color(0.95, 0.92, 0.85), 0.6)
			Mat.cyl(n, 0.05, 0.015, 0.18, Vector3(0, 0.06, 0.04), wrap, 12)
			var cols := [Color(0.85, 0.1, 0.15), Color(0.95, 0.75, 0.2), Color(0.95, 0.5, 0.6), Color(0.85, 0.1, 0.15), Color(0.98, 0.98, 0.95)]
			for i in 7:
				var a := i * TAU / 7.0
				var rr := 0.035 if i > 0 else 0.0
				Mat.sphere(n, 0.022, Vector3(cos(a) * rr, 0.17 + (0.01 if i == 0 else 0.0), 0.04 + sin(a) * rr), _m(cols[i % cols.size()], 0.7), Vector3(1, 0.8, 1), 8)
			for i in 4:
				var lf := Mat.sphere(n, 0.02, Vector3(cos(i * 1.7) * 0.05, 0.15, 0.04 + sin(i * 1.7) * 0.05), stem, Vector3(1, 0.3, 0.6), 6)
				lf.rotation.y = i * 1.7
		"seke":
			var c := Mat.cyl(n, 0.011, 0.011, 0.0015, Vector3(0, 0.02, 0.04), _m(Color(0.95, 0.75, 0.25), 0.2, 1.0), 20)
			c.rotation.x = PI / 2
		"eynak", "eynak_t":
			var fr := _m(Color(0.08, 0.08, 0.08) if id == "eynak" else Color(0.55, 0.45, 0.35), 0.3, 0.3)
			var lens := Mat.col(Color(0.05, 0.08, 0.1, 0.85) if id == "eynak" else Color(0.85, 0.9, 0.95, 0.3), 0.05, 0.2)
			lens.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			for sx in [-1.0, 1.0]:
				var l := Mat.cyl(n, 0.025, 0.025, 0.004, Vector3(sx * 0.032, 0.03, 0.04), lens, 16)
				l.rotation.x = PI / 2
				var rim := Mat.cyl(n, 0.027, 0.027, 0.003, Vector3(sx * 0.032, 0.03, 0.041), fr, 16)
				rim.rotation.x = PI / 2
				Mat.box(n, Vector3(0.004, 0.004, 0.13), Vector3(sx * 0.06, 0.035, 0.105), fr)
			Mat.box(n, Vector3(0.016, 0.004, 0.004), Vector3(0, 0.04, 0.04), fr)
		"katani":
			for sx in [-1.0, 1.0]:
				var up := _m(Color(0.92, 0.92, 0.94), 0.6)
				Mat.box(n, Vector3(0.085, 0.025, 0.26), Vector3(sx * 0.05, 0.012, 0.06), _m(Color(0.95, 0.95, 0.95), 0.8))
				Mat.sphere(n, 0.07, Vector3(sx * 0.05, 0.05, 0.02), up, Vector3(0.6, 0.55, 1.6), 12)
				Mat.box(n, Vector3(0.087, 0.012, 0.15), Vector3(sx * 0.05, 0.03, 0.06), _m(Color(0.1, 0.4, 0.85), 0.5))
		"medkit":
			Mat.box(n, Vector3(0.2, 0.14, 0.07), Vector3(0, 0.06, 0.04), _m(Color(0.92, 0.92, 0.9), 0.5))
			Mat.box(n, Vector3(0.06, 0.02, 0.072), Vector3(0, 0.06, 0.04), _m(Color(0.85, 0.1, 0.1), 0.5))
			Mat.box(n, Vector3(0.02, 0.06, 0.072), Vector3(0, 0.06, 0.04), _m(Color(0.85, 0.1, 0.1), 0.5))
			Mat.box(n, Vector3(0.08, 0.015, 0.02), Vector3(0, 0.14, 0.04), _m(Color(0.3, 0.3, 0.3), 0.5))
		"painkiller", "vitamin":
			Mat.box(n, Vector3(0.09, 0.05, 0.025), Vector3(0, 0.03, 0.04), _m(Color(0.95, 0.95, 0.97), 0.5))
			Mat.box(n, Vector3(0.091, 0.018, 0.026), Vector3(0, 0.03, 0.04), _m(Color(0.1, 0.4, 0.8) if id == "painkiller" else Color(0.95, 0.55, 0.1), 0.5))
		"shirini":
			Mat.box(n, Vector3(0.22, 0.06, 0.16), Vector3(0, 0.03, 0.06), _m(Color(0.95, 0.92, 0.85), 0.6))
			Mat.box(n, Vector3(0.222, 0.012, 0.03), Vector3(0, 0.061, 0.06), _m(Color(0.75, 0.1, 0.15), 0.5))
		"ajil":
			Mat.sphere(n, 0.065, Vector3(0, 0.06, 0.04), Mat.col(Color(0.9, 0.85, 0.75, 0.55), 0.2), Vector3(1, 1.3, 0.7), 12)
			for i in 9:
				Mat.sphere(n, 0.014, Vector3(-0.03 + (i % 3) * 0.03, 0.03 + (i / 3) * 0.025, 0.04), _m([Color(0.6, 0.42, 0.25), Color(0.75, 0.6, 0.35), Color(0.45, 0.6, 0.3)][i % 3], 0.8), Vector3(1, 0.7, 0.8), 6)
		"gaz":
			Mat.cyl(n, 0.075, 0.075, 0.04, Vector3(0, 0.02, 0.05), _m(Color(0.25, 0.45, 0.75), 0.5), 20)
			Mat.cyl(n, 0.076, 0.076, 0.01, Vector3(0, 0.035, 0.05), _m(Color(0.85, 0.7, 0.3), 0.3, 0.7), 20)
		"sohan":
			Mat.cyl(n, 0.085, 0.085, 0.03, Vector3(0, 0.015, 0.05), _m(Color(0.8, 0.65, 0.3), 0.3, 0.8), 20)
			Mat.cyl(n, 0.07, 0.07, 0.032, Vector3(0, 0.016, 0.05), _m(Color(0.75, 0.5, 0.2), 0.5), 20)
		"khorma":
			Mat.box(n, Vector3(0.14, 0.03, 0.1), Vector3(0, 0.015, 0.05), _m(Color(0.9, 0.85, 0.7), 0.6))
			for i in 8:
				Mat.sphere(n, 0.012, Vector3(-0.045 + (i % 4) * 0.03, 0.034, 0.03 + (i / 4) * 0.04), _m(Color(0.3, 0.15, 0.08), 0.35), Vector3(1.6, 0.8, 0.9), 6)
		"nabat":
			var stick := Mat.cyl(n, 0.004, 0.004, 0.16, Vector3(0, 0.07, 0.04), _m(Color(0.9, 0.85, 0.7), 0.8), 6)
			stick.name = "stick"
			var cr := Mat.col(Color(0.95, 0.65, 0.15, 0.8), 0.1, 0.0)
			cr.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			Mat.cyl(n, 0.014, 0.014, 0.08, Vector3(0, 0.1, 0.04), cr, 8)
		"anar":
			Mat.sphere(n, 0.045, Vector3(0, 0.045, 0.04), _m(Color(0.7, 0.08, 0.1), 0.45), Vector3.ONE, 14)
			Mat.cyl(n, 0.008, 0.014, 0.02, Vector3(0, 0.095, 0.04), _m(Color(0.6, 0.1, 0.1), 0.6), 6)
		"kaik":
			Mat.cyl(n, 0.035, 0.028, 0.035, Vector3(0, 0.018, 0.04), _m(Color(0.95, 0.9, 0.8), 0.7), 14)
			Mat.sphere(n, 0.036, Vector3(0, 0.04, 0.04), _m(Color(0.85, 0.55, 0.2), 0.6), Vector3(1, 0.55, 1), 12)
		"beans":
			Mat.cyl(n, 0.04, 0.04, 0.1, Vector3(0, 0.05, 0.04), _m(Color(0.7, 0.72, 0.75), 0.3, 0.8), 16)
			Mat.cyl(n, 0.0405, 0.0405, 0.06, Vector3(0, 0.05, 0.04), _m(Color(0.75, 0.2, 0.1), 0.6), 16)
		"puff":
			Mat.sphere(n, 0.08, Vector3(0, 0.08, 0.04), _m(Color(0.95, 0.55, 0.1), 0.35, 0.2), Vector3(0.75, 1.1, 0.35), 12)
		_:
			return false
	return true
