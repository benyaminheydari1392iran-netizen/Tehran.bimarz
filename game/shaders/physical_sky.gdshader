// v0.10 physical sky: Rayleigh + Mie single scattering (after Godot's PhysicalSkyMaterial),
// a sun disk, procedural fbm clouds lit by the sun, and stars + moon glow at night.
// sun_dir / day are driven by main.gd's day-night cycle (the sun light becomes the moon at night).
shader_type sky;
uniform vec3 sun_dir = vec3(0.3, 0.6, 0.2);
uniform float day : hint_range(0, 1) = 1.0;
uniform float rayleigh = 2.0;
uniform vec4 rayleigh_color : source_color = vec4(0.26, 0.41, 0.58, 1.0);
uniform float mie = 0.005;
uniform float mie_eccentricity = 0.8;
uniform vec4 mie_color : source_color = vec4(0.63, 0.77, 0.92, 1.0);
uniform float turbidity = 10.0;
uniform float exposure = 0.42;
uniform float cloud_cover : hint_range(0, 1) = 0.45;
uniform bool clouds = true;
uniform vec4 ground_color : source_color = vec4(0.32, 0.3, 0.28, 1.0);

const float MPI = 3.14159265;
const vec3 UP = vec3(0.0, 1.0, 0.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}
float hg(float c, float g) { return 0.0795774715 * (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * c, 1.5); }

vec3 scatter(vec3 dir, vec3 sdir, float energy) {
	float zen_a = clamp(dot(UP, sdir), -1.0, 1.0);
	float sun_e = max(0.0, 1.0 - exp(-((MPI * 0.5) - acos(zen_a)))) * energy * 1000.0;
	float fade = 1.0 - clamp(1.0 - exp(sdir.y), 0.0, 1.0);
	vec3 rb = (rayleigh - (1.0 - fade)) * rayleigh_color.rgb * 0.0001;
	vec3 mb = turbidity * mie * mie_color.rgb * 0.000434;
	float zen = acos(max(0.0, dot(UP, dir)));
	float om = 1.0 / (cos(zen) + 0.15 * pow(max(93.885 - degrees(zen), 0.001), -1.253));
	vec3 ext = exp(-(rb * 8.4e3 * om + mb * 1.25e3 * om));
	float ct = dot(dir, sdir);
	vec3 brt = rb * (3.0 / (16.0 * MPI)) * (1.0 + pow(ct * 0.5 + 0.5, 2.0));
	vec3 bmt = mb * hg(ct, mie_eccentricity);
	vec3 lin = pow(sun_e * ((brt + bmt) / (rb + mb)) * (1.0 - ext), vec3(1.5));
	lin *= mix(vec3(1.0), pow(sun_e * ((brt + bmt) / (rb + mb)) * ext, vec3(0.5)), clamp(pow(1.0 - zen_a, 5.0), 0.0, 1.0));
	float disk = smoothstep(0.99985, 0.99993, ct);
	vec3 l0 = sun_e * 40.0 * ext * disk;
	vec3 c = (lin + l0) * 0.04;
	return pow(max(c, vec3(0.0)), vec3(1.0 / (1.2 + 1.2 * fade)));
}

void sky() {
	vec3 dir = EYEDIR;
	vec3 sd = normalize(sun_dir);
	vec3 col = scatter(normalize(vec3(dir.x, max(dir.y, 0.0) + 0.001, dir.z)), sd, 1.0) * exposure;
	// night: deep blue + stars + moon glow opposite the sun
	vec3 night = vec3(0.012, 0.018, 0.04) + vec3(0.03, 0.04, 0.08) * (1.0 - max(dir.y, 0.0));
	if (!AT_CUBEMAP_PASS && dir.y > 0.0) {
		vec2 sp = dir.xz / (dir.y + 0.4) * 180.0;
		float st = step(0.9965, hash(floor(sp))) * (0.6 + 0.4 * sin(TIME * 2.0 + hash(floor(sp)) * 40.0));
		night += vec3(st) * smoothstep(0.0, 0.25, dir.y);
	}
	vec3 moon = -sd;
	night += vec3(0.9, 0.92, 1.0) * smoothstep(0.9993, 0.9996, dot(dir, moon)) + vec3(0.08, 0.1, 0.16) * pow(max(dot(dir, moon), 0.0), 40.0);
	col = mix(night, col, day);
	// clouds on a plane above the city
	if (clouds && dir.y > 0.01) {
		vec2 cp = dir.xz / (dir.y + 0.12) * 1.6 + vec2(TIME * 0.006, TIME * 0.002);
		float n = fbm(cp * 1.3);
		float cov = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.35, n);
		float lit = clamp(fbm(cp * 1.3 + sd.xz * 0.08) - n + 0.6, 0.0, 1.0);
		vec3 sun_c = mix(vec3(1.0, 0.55, 0.32), vec3(1.0), clamp(sd.y * 3.0, 0.0, 1.0));
		vec3 ccol = mix(vec3(0.55, 0.58, 0.64), sun_c * 1.05, lit) * mix(0.06, 1.0, day);
		col = mix(col, ccol, cov * smoothstep(0.01, 0.2, dir.y) * 0.92);
	}
	if (dir.y < 0.0) {
		col = mix(col, ground_color.rgb * mix(0.04, 0.6, day), smoothstep(0.0, -0.08, dir.y));
	}
	COLOR = col;
}
