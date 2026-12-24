class_name WeaponDraw
extends RefCounted
## Zeichnet eine frei gedrehte Waffe sauber ins Pixelraster: Für jeden Bildpunkt wird das hochaufgelöste
## Waffenbild flächig abgetastet (kein Zackenrand), danach kommt eine gleichmäßige, 1 Pixel breite Kontur
## in der abgedunkelten Eigenfarbe dazu. Biegung (Peitsche, Schaft) und Bogensehne rechnet der Shader mit.

const SIZE := 150.0   # Kantenlänge der Zeichenfläche in Bildpunkten (Hand in der Mitte)

const COMMON := """
uniform sampler2D wtex : source_color, filter_nearest, repeat_disable;
uniform vec4 inv = vec4(1.0, 0.0, 0.0, 1.0);
uniform vec2 piv = vec2(0.0);
uniform vec2 tsz = vec2(1.0);
uniform float bend = 0.0;
uniform float reach = 40.0;
uniform float lum = 1.0;
uniform vec4 bow = vec4(0.0);      // halbe Höhe, Sehnenabstand, Spannung in Pixeln, Pfeil sichtbar
uniform vec4 tint : source_color = vec4(1.0);

vec4 tap(vec2 p) {
	vec2 w = vec2(dot(inv.xy, p), dot(inv.zw, p));
	if (w.y > 0.0) { w.x -= bend * w.y * w.y / reach; }
	vec2 t = piv + vec2(w.x, -w.y) * 8.0;
	if (t.x < 0.0 || t.y < 0.0 || t.x >= tsz.x || t.y >= tsz.y) { return vec4(0.0); }
	return textureLod(wtex, t / tsz, 0.0);
}
vec4 area(vec2 p) {
	vec4 s = vec4(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec4 c = tap(p + vec2(float(x), float(y)) * 0.333);
			s += vec4(c.rgb * c.a, c.a);
		}
	}
	return vec4(s.rgb / max(s.a, 0.001), s.a / 9.0);
}
float seg(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / max(dot(d, d), 0.0001), 0.0, 1.0));
}
vec4 weapon(vec2 p) {
	// weit neben der Waffe gar nicht erst abtasten
	vec2 q = vec2(dot(inv.xy, p), dot(inv.zw, p));
	if (q.y > 0.0) { q.x -= bend * q.y * q.y / reach; }
	vec2 e = piv + vec2(q.x, -q.y) * 8.0;
	float mg = 8.0 * (1.8 + 2.0 * abs(bend)) * max(length(inv.xy), length(inv.zw));
	bool near_tex = e.x > -mg && e.y > -mg && e.x < tsz.x + mg && e.y < tsz.y + mg;
	if (!near_tex && (bow.x <= 0.0 || abs(q.y) > bow.x + 2.0 || abs(q.x) > 30.0)) { return vec4(0.0); }
	vec4 c = near_tex ? area(p) : vec4(0.0);
	vec4 o = vec4(0.0);
	if (c.a >= 0.44) {
		o = vec4(c.rgb * lum, 1.0);
	} else if (near_tex) {
		vec4 a = area(p + vec2(1.0, 0.0));
		vec4 b = area(p - vec2(1.0, 0.0));
		if (b.a > a.a) { a = b; }
		b = area(p + vec2(0.0, 1.0));
		if (b.a > a.a) { a = b; }
		b = area(p - vec2(0.0, 1.0));
		if (b.a > a.a) { a = b; }
		if (a.a >= 0.44) { o = vec4(a.rgb * 0.16 + vec3(0.012, 0.008, 0.02), 1.0); }
	}
	if (bow.x > 0.0 && o.a < 0.5) {
		vec2 w = vec2(dot(inv.xy, p), dot(inv.zw, p));
		float k = 0.55 * length(inv.xy);
		vec2 nock = vec2(bow.y + bow.z, 0.0);
		if (min(seg(w, vec2(bow.y, bow.x), nock), seg(w, vec2(bow.y, -bow.x), nock)) < k * 0.8) { o = vec4(0.93, 0.9, 0.8, 1.0); }
	}
	if (bow.w > 0.5) {
		vec2 w = vec2(dot(inv.xy, p), dot(inv.zw, p));
		float x0 = bow.y + bow.z;
		float k = 0.6 * length(inv.xy);
		if (abs(w.y) < k && w.x < x0 && w.x > x0 - 24.0) { o = vec4(mix(vec3(0.55, 0.36, 0.2), vec3(0.85, 0.88, 0.95), step(w.x, x0 - 21.0)), 1.0); }
		if (abs(w.y) < 1.7 && w.x < x0 - 0.5 && w.x > x0 - 4.0) { o = vec4(0.86, 0.3, 0.26, 1.0); }
	}
	return o * tint;
}
"""

static var sh3: Shader
static var sh2: Shader
static var sh_trail: Shader


static func mat3d() -> ShaderMaterial:
	if sh3 == null:
		sh3 = Shader.new()
		sh3.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled;\n" + COMMON + """
uniform float depth_bias = 0.7;
uniform float pix = 0.028;
uniform vec2 center = vec2(0.0);   // Hand in Bildpunkten, y nach oben
varying vec2 lp;
void vertex() {
	lp = VERTEX.xy * 150.0;
	VERTEX.xy = (lp + center) * pix;
	VERTEX.z = 0.0;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec4 c = weapon(vec2(lp.x, -lp.y));
	if (c.a < 0.5) { discard; }
	ALBEDO = c.rgb;
	vec4 vp = VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0);
	vp.z += depth_bias;
	vec4 cp = PROJECTION_MATRIX * vp;
	DEPTH = cp.z / cp.w * 0.5 + 0.5;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh3
	return m


static func mat2d() -> ShaderMaterial:
	if sh2 == null:
		sh2 = Shader.new()
		sh2.code = "shader_type canvas_item;\n" + COMMON + """
uniform vec2 org = vec2(75.0);
void fragment() {
	vec4 c = weapon(floor(UV * 150.0) + 0.5 - org);
	if (c.a < 0.5) { discard; }
	COLOR = vec4(c.rgb, 1.0) * COLOR.a;
	COLOR.a = 1.0;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh2
	return m


## Schweif: weich verblassende Fläche ohne Raster, Tiefe wie die Figur
static func mat_trail() -> ShaderMaterial:
	if sh_trail == null:
		sh_trail = Shader.new()
		sh_trail.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
uniform float depth_bias = 0.7;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = floor(COLOR.a * 6.0 + 0.5) / 6.0;
	vec4 vp = VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0);
	vp.z += depth_bias;
	vec4 cp = PROJECTION_MATRIX * vp;
	DEPTH = cp.z / cp.w * 0.5 + 0.5;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh_trail
	return m


## Festwerte einer Waffe (Bild, Griffpunkt) in ein Material schreiben
static func set_weapon(m: ShaderMaterial, w: Dictionary) -> void:
	m.set_shader_parameter("wtex", w.tex)
	m.set_shader_parameter("piv", w.piv)
	m.set_shader_parameter("tsz", w.tex.get_size())
	m.set_shader_parameter("reach", float(w.tip))


## Werte des aktuellen Bildes; x = Matrix Waffeneinheiten (quer, längs nach oben) -> Bildpunkte (y nach unten)
static func set_pose(m: ShaderMaterial, x: Transform2D, rig: WeaponRig, w: Dictionary) -> void:
	var i := Transform2D(x.x, x.y, Vector2.ZERO).affine_inverse()
	# w.x = inv.xy · p, w.y = inv.zw · p
	m.set_shader_parameter("inv", Vector4(i.x.x, i.y.x, i.x.y, i.y.y))
	m.set_shader_parameter("bend", rig.bend)
	m.set_shader_parameter("lum", rig.lum)
	if w.has("bow"):
		m.set_shader_parameter("bow", Vector4(w.bow[0], w.bow[1], rig.pull * 9.0, 1.0 if rig.arrow and rig.facing_cam > 0.5 else 0.0))
	else:
		m.set_shader_parameter("bow", Vector4.ZERO)
