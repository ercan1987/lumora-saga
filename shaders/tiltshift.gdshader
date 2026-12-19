shader_type canvas_item;
// HD-2D-Look: Tilt-Shift-Unschärfe oben/unten, leichte Vignette und warme Farbabstimmung.
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float focus_y = 0.56;
uniform float band = 0.24;
uniform float strength = 2.2;
uniform float vignette = 0.5;
uniform vec3 grade = vec3(1.035, 1.0, 0.95);

const vec2 TAPS[12] = vec2[](
	vec2(-0.326, -0.406), vec2(-0.840, -0.074), vec2(-0.696, 0.457), vec2(-0.203, 0.621),
	vec2(0.962, -0.195), vec2(0.473, -0.480), vec2(0.519, 0.767), vec2(0.185, -0.893),
	vec2(0.507, 0.064), vec2(0.896, 0.412), vec2(-0.322, -0.933), vec2(-0.792, -0.598)
);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = texture(scr, uv).rgb;
	float d = abs(uv.y - focus_y);
	float b = smoothstep(band, 0.55, d) * strength * (1.0 / SCREEN_PIXEL_SIZE.y) / 720.0;
	if (b > 0.15) {
		vec3 acc = col;
		float w = 1.0;
		for (int i = 0; i < 12; i++) {
			acc += texture(scr, uv + TAPS[i] * SCREEN_PIXEL_SIZE * b * 2.2).rgb;
			w += 1.0;
		}
		col = acc / w;
	}
	vec2 q = uv - 0.5;
	col *= 1.0 - dot(q, q) * vignette;
	col *= grade;
	COLOR = vec4(col, 1.0);
}
