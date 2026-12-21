shader_type canvas_item;
// HD-2D-Look: Tilt-Shift-Unschärfe oben/unten, Farbabstimmung (kühle Schatten, warme Lichter),
// sanftes Leuchten heller Stellen und Vignette – pro Gebiet einstellbar.
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float focus_y = 0.56;
uniform float band = 0.26;
uniform float strength = 1.0;
uniform float vignette = 0.55;
uniform vec3 grade = vec3(1.0, 1.0, 1.0);
uniform vec3 shadow_tint = vec3(0.9, 0.94, 1.1);
uniform vec3 high_tint = vec3(1.06, 1.01, 0.92);
uniform float sat = 1.1;
uniform float contrast = 1.06;
uniform float bloom = 0.35;
uniform int taps = 12;   // Grafikstufe: 0 / 6 / 12 Abtastpunkte

const vec2 TAPS[12] = vec2[](
	vec2(-0.326, -0.406), vec2(-0.840, -0.074), vec2(-0.696, 0.457), vec2(-0.203, 0.621),
	vec2(0.962, -0.195), vec2(0.473, -0.480), vec2(0.519, 0.767), vec2(0.185, -0.893),
	vec2(0.507, 0.064), vec2(0.896, 0.412), vec2(-0.322, -0.933), vec2(-0.792, -0.598)
);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = texture(scr, uv).rgb;
	float res = (1.0 / SCREEN_PIXEL_SIZE.y) / 720.0;
	float d = abs(uv.y - focus_y);
	float b = smoothstep(band, 0.62, d) * strength * res;
	// ein Durchgang für Unschärfe und Leuchten: helle Stellen strahlen weich in die Umgebung
	vec3 acc = col;
	vec3 glow = vec3(0.0);
	float r = max(b * 2.2, 3.0 * res);
	for (int i = 0; i < 12; i++) {
		if (i >= taps) { break; }
		vec3 s = texture(scr, uv + TAPS[i] * SCREEN_PIXEL_SIZE * r).rgb;
		acc += s;
		glow += max(s - vec3(0.72), vec3(0.0));
	}
	float nt = float(taps);
	if (b > 0.15 && taps > 0) {
		col = mix(col, acc / (nt + 1.0), clamp(b / 2.0, 0.0, 1.0));
	}
	col += glow / max(nt, 1.0) * bloom;
	// Farbabstimmung
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, sat);
	col = (col - 0.5) * contrast + 0.5;
	col *= mix(shadow_tint, high_tint, smoothstep(0.12, 0.8, l));
	vec2 q = uv - 0.5;
	col *= 1.0 - dot(q * vec2(0.9, 1.1), q * vec2(0.9, 1.1)) * vignette;
	col *= grade;
	COLOR = vec4(col, 1.0);
}
