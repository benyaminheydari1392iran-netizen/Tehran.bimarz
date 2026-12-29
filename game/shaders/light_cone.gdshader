// v0.10 cheap volumetric light: an additive cone under each street lamp, brightest at the lamp,
// fading to the ground and towards the cone's silhouette (looks like light through dusty air).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.78, 0.5, 1.0);
uniform float strength = 0.22;
varying float h;
void vertex() { h = clamp(VERTEX.y / 6.6 + 0.5, 0.0, 1.0); }
void fragment() {
	float rim = pow(abs(dot(NORMAL, VIEW)), 1.6);
	ALBEDO = color.rgb * strength * rim * pow(h, 1.4);
}
