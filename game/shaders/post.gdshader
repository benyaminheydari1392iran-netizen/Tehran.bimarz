// v0.10 full-screen post pass (drawn under the HUD): motion blur from camera turn + vehicle speed,
// colour grading (lift/gamma/gain, saturation, contrast, time-of-day tint) and a soft vignette.
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 blur_dir = vec2(0.0);
uniform float zoom_blur = 0.0;
uniform bool grading = true;
uniform float saturation = 1.1;
uniform float contrast = 1.06;
uniform vec3 lift = vec3(0.0);
uniform vec3 gain = vec3(1.0);
uniform float gamma = 1.0;
uniform vec3 tint = vec3(1.0);
uniform float vignette = 0.28;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c;
	if (length(blur_dir) + zoom_blur > 0.0008) {
		c = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float t = float(i) / 7.0 - 0.5;
			c += texture(screen_tex, uv + blur_dir * t + (uv - 0.5) * zoom_blur * t).rgb;
		}
		c /= 8.0;
	} else {
		c = texture(screen_tex, uv).rgb;
	}
	if (grading) {
		c = c * gain * tint + lift * (1.0 - c);
		c = pow(max(c, vec3(0.0)), vec3(1.0 / gamma));
		c = (c - 0.5) * contrast + 0.5;
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(vec3(l), c, saturation);
		vec2 d = uv - 0.5;
		c *= 1.0 - vignette * smoothstep(0.25, 0.85, length(d * vec2(1.25, 1.0)));
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
