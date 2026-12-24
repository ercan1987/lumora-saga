class_name View3D
extends Node3D
## 2.5D-Darstellung: 3D-Welt + Pixel-Sprites (Billboards), drehbare Kamera, Picking.
## Die Spiellogik läuft weiter in World (2D-Koordinaten in Pixeln, 32 px = 1 Einheit).

const S := 1.0 / 32.0
const PIX := 0.032  # Spiel-Pixel -> Welteinheiten
const SPR_PIX := 0.014  # Monster-Textur-Pixel (doppelte Auflösung) -> Welteinheiten
const CHAR_PIX := 0.028  # = UPP  # Figuren etwas größer, wie in RO
var world: World
var props = Props3D.new()
var env: Environment
var sun: DirectionalLight3D
var rig: Node3D
var cam: Camera3D
var map_root: Node3D
var reps = {}            # Instanz-ID des 2D-Knotens -> {n: Node3D, ...}
var fx_reps = {}
var yaw = 0.0
var pitch = 52.0
var dist = 30.0
var target_yaw = 0.0
var target_dist = 30.0
var focus = Vector3.ZERO
var dragging = false
var drag_moved = 0.0
var press_pos = Vector2.ZERO
var overlay: Control
var post: ColorRect
var sprite_light := Color.WHITE
var char_tex = {}
var mob_tex = {}
var torch: OmniLight3D
var target_ring: MeshInstance3D
var hover_ring: MeshInstance3D
var ambient_fx: CPUParticles3D
var map_kind = "field"
var shake := 0.0


func add_shake(a: float) -> void:
	shake = min(0.6, shake + a)
var touches = {}
var pinch_d = 0.0


func _ready() -> void:
	var we = WorldEnvironment.new()
	env = Environment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_blur = 0.0
	add_child(sun)
	rig = Node3D.new()
	add_child(rig)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.5
	cam.far = 160.0
	rig.add_child(cam)
	_setup_pixel_render()
	torch = OmniLight3D.new()
	torch.light_color = Color(1.0, 0.72, 0.42)
	torch.omni_range = 7.0
	torch.light_energy = 0.0
	torch.shadow_enabled = false
	add_child(torch)
	Settings.quality_changed.connect(apply_quality)
	target_ring = _ring(Color(1, 0.3, 0.3))
	hover_ring = _ring(Color(1, 1, 0.6))
	# Nachbearbeitung (Tilt-Shift, Vignette, Farbabstimmung) liegt unter Namen/Leisten
	var pl = CanvasLayer.new()
	pl.layer = 1
	add_child(pl)
	post = ColorRect.new()
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm = ShaderMaterial.new()
	sm.shader = load("res://shaders/tiltshift.gdshader")
	post.material = sm
	pl.add_child(post)
	var cl = CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	cl.add_child(overlay)


func _ring(c: Color) -> MeshInstance3D:
	var t = TorusMesh.new()
	t.inner_radius = 0.42
	t.outer_radius = 0.5
	t.rings = 24
	t.ring_segments = 4
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.5
	var mi = MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = m
	mi.scale = Vector3(1, 0.15, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


static func to3(p: Vector2, h: float = 0.0) -> Vector3:
	return Vector3(p.x * S, h, p.y * S)


# ================================================================== Karte bauen
func build_map() -> void:
	if map_root:
		map_root.queue_free()
	for k in reps.keys():
		_free_rep(k)
	reps.clear()
	for k in fx_reps.keys():
		if is_instance_valid(fx_reps[k]):
			fx_reps[k].queue_free()
	fx_reps.clear()
	map_root = Node3D.new()
	add_child(map_root)
	var gen: MapGen = world.gen
	map_kind = DB.MAPS[world.map_id].kind
	_setup_env(map_kind)
	var t0 := Time.get_ticks_msec()
	var cl: float = {"town": 0.16, "field": 0.2, "desert": 0.14, "forest": 0.1}.get(map_kind, 0.0)
	for fname in ["foliage", "foliage_autumn", "pine", "grass"]:
		props.foliage_mat(fname).set_shader_parameter("clouds", cl)
	_build_ground(gen)
	if "--timing" in OS.get_cmdline_user_args():
		print("TERRAIN %s %d ms" % [world.map_id, Time.get_ticks_msec() - t0])
	_build_walls(gen, true)
	_build_water(gen)
	if map_kind in ["field", "forest", "town"]:
		_build_grass(gen)
	var i = 0
	var props_root = Node3D.new()
	map_root.add_child(props_root)
	for p in gen.props:
		var fp: Array = MapGen.PROPS[p.name]
		var wt: float = max(1, fp[0])
		var ht: float = max(1, fp[1])
		var node = props.build(p.name, hash(world.map_id) + i * 7919)
		node.position += Vector3(p.tx + wt / 2.0, 0, p.ty + 1 - ht / 2.0)
		if p.get("top", false):
			node.position.y = terrain_h(node.position.x, node.position.z) - 0.05
		props_root.add_child(node)
		i += 1
	# Alle statischen Requisiten nach Material zusammenfassen: wenige Draw Calls, auch im Browser flüssig
	props._merge(props_root)
	_ambient_particles()
	_spawn_life(gen)
	focus = to3(world.player.position)
	rig.position = focus


const POST := {
	"town": {"shadow_tint": Vector3(0.9, 0.93, 1.1), "high_tint": Vector3(1.07, 1.02, 0.92), "sat": 1.1, "contrast": 1.06, "bloom": 0.35, "strength": 1.0, "vignette": 0.5},
	"field": {"shadow_tint": Vector3(0.9, 0.95, 1.08), "high_tint": Vector3(1.06, 1.03, 0.92), "sat": 1.12, "contrast": 1.06, "bloom": 0.35, "strength": 1.0, "vignette": 0.5},
	"forest": {"shadow_tint": Vector3(0.86, 0.95, 1.05), "high_tint": Vector3(1.04, 1.03, 0.94), "sat": 1.02, "contrast": 1.1, "bloom": 0.5, "strength": 1.1, "vignette": 0.75},
	"desert": {"shadow_tint": Vector3(0.92, 0.92, 1.08), "high_tint": Vector3(1.0, 0.98, 0.93), "sat": 0.98, "contrast": 1.04, "bloom": 0.2, "strength": 0.9, "vignette": 0.5},
	"cave": {"shadow_tint": Vector3(0.9, 0.86, 1.15), "high_tint": Vector3(1.08, 1.0, 0.95), "sat": 1.12, "contrast": 1.1, "bloom": 0.9, "strength": 1.0, "vignette": 0.95},
	"crystal": {"shadow_tint": Vector3(0.86, 0.92, 1.1), "high_tint": Vector3(0.98, 1.02, 1.06), "sat": 1.0, "contrast": 1.06, "bloom": 0.9, "strength": 1.0, "vignette": 0.95},
}


func _setup_env(kind: String) -> void:
	var pp: Dictionary = POST.get(kind, POST.field)
	for k in pp:
		post.material.set_shader_parameter(k, pp[k])
	# Pixelart: lineare Farben ohne Filmkompression, kräftige Palette
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.04
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 48.0
	env.fog_depth_end = 115.0
	env.fog_depth_curve = 1.6
	env.fog_sky_affect = 0.0
	var sky = ProceduralSkyMaterial.new()
	var day = kind in ["town", "field", "forest", "desert"]
	# Unbeleuchtete Sprites gleichen den Tonemapper aus; Höhlen etwas kühler und dunkler
	sprite_light = {"town": Color(1.04, 1.02, 0.98), "field": Color(1.04, 1.02, 0.98), "forest": Color(0.96, 1.0, 0.94),
		"desert": Color(1.06, 1.02, 0.94), "cave": Color(0.8, 0.8, 0.92), "crystal": Color(0.8, 0.86, 1.0)}.get(kind, Color.WHITE)
	if day:
		env.background_mode = Environment.BG_SKY
		env.sky = Sky.new()
		env.sky.sky_material = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	else:
		env.background_mode = Environment.BG_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sun.visible = true
	torch.light_energy = 0.0
	torch.omni_range = 7.0
	if day:
		# Farbige Schatten wie in Pixel-JRPGs: warmes Sonnenlicht, kühles violettes Umgebungslicht
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.5, 0.48, 0.78)
	match kind:
		"town", "field":
			sky.sky_top_color = Color(0.32, 0.55, 0.9)
			sky.sky_horizon_color = Color(0.78, 0.86, 0.95)
			sky.ground_horizon_color = Color(0.7, 0.78, 0.7)
			sun.light_color = Color(1.0, 0.9, 0.7)
			sun.light_energy = 1.1
			sun.rotation_degrees = Vector3(-50, 35, 0)
			env.ambient_light_energy = 0.62
			env.fog_light_color = Color(0.75, 0.85, 0.95)
			env.fog_density = 0.008
		"forest":
			sky.sky_top_color = Color(0.25, 0.42, 0.55)
			sky.sky_horizon_color = Color(0.6, 0.72, 0.62)
			sun.light_color = Color(1.0, 0.9, 0.66)
			sun.light_energy = 1.0
			sun.rotation_degrees = Vector3(-56, -25, 0)
			env.ambient_light_energy = 0.55
			env.ambient_light_color = Color(0.42, 0.5, 0.72)
			env.fog_light_color = Color(0.45, 0.6, 0.48)
			env.fog_density = 0.022
			env.adjustment_saturation = 1.08
		"desert":
			sky.sky_top_color = Color(0.42, 0.6, 0.85)
			sky.sky_horizon_color = Color(0.98, 0.88, 0.68)
			sun.light_color = Color(1.0, 0.88, 0.66)
			sun.light_energy = 0.92
			sun.rotation_degrees = Vector3(-60, 60, 0)
			env.ambient_light_energy = 0.5
			env.ambient_light_color = Color(0.6, 0.48, 0.72)
			env.fog_light_color = Color(0.95, 0.82, 0.6)
			env.fog_density = 0.014
		"cave":
			env.background_color = Color(0.03, 0.03, 0.06)
			env.ambient_light_color = Color(0.3, 0.28, 0.42)
			env.ambient_light_energy = 0.4
			sun.light_color = Color(0.55, 0.6, 0.9)
			sun.light_energy = 0.35
			sun.rotation_degrees = Vector3(-70, 20, 0)
			env.fog_light_color = Color(0.06, 0.05, 0.1)
			env.fog_density = 0.035
			torch.light_energy = 2.8
			torch.omni_range = 9.0
			env.glow_intensity = 0.9
		"crystal":
			env.background_color = Color(0.02, 0.04, 0.08)
			env.ambient_light_color = Color(0.25, 0.4, 0.65)
			env.ambient_light_energy = 0.6
			sun.light_color = Color(0.5, 0.7, 1.0)
			sun.light_energy = 0.4
			sun.rotation_degrees = Vector3(-70, -20, 0)
			env.fog_light_color = Color(0.05, 0.1, 0.18)
			env.fog_density = 0.03
			torch.light_energy = 1.4
			env.glow_intensity = 1.1


func _ground_set(kind: String) -> Array:
	match kind:
		"town": return ["cobble", "grass", "meadow", "dirt"]
		"forest": return ["forest", "grass", "dirt", "leafbed"]
		"desert": return ["sand", "hardpan", "dirt", "sandstone"]
		"cave": return ["cavefloor", "cavegravel", "crystalfloor", "cavewall"]
		"crystal": return ["crystalfloor", "cavefloor", "dirt", "cavewall"]
	return ["grass", "meadow", "dirt", "sand"]


func _channel(t: int, kind: String) -> int:
	match t:
		MapGen.T.COBBLE: return 0
		MapGen.T.GRASS0, MapGen.T.GRASS1, MapGen.T.GRASS2:
			return 0 if kind in ["field"] else 1
		MapGen.T.FLOWERS: return 2 if kind == "town" else 1
		MapGen.T.DARKGRASS: return 0
		MapGen.T.DIRT, MapGen.T.WOOD: return 2 if kind != "desert" else 2
		MapGen.T.SAND0: return 0
		MapGen.T.SAND1: return 1
		MapGen.T.CAVE0: return 0 if kind == "cave" else 1
		MapGen.T.CAVE1: return 1 if kind == "cave" else 1
		MapGen.T.CRYSTAL: return 2 if kind == "cave" else 0
		MapGen.T.WATER: return 3 if kind == "field" else 2
	return 3


func _build_ground(gen: MapGen) -> void:
	var w = gen.w
	var h = gen.h
	# Splatmap: pro Kachel ein Pixel, lineare Filterung ergibt weiche Übergänge
	var img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var t = gen.get_t(x, y)
			var ch = _channel(t, map_kind)
			var c = Color(0, 0, 0, 0)
			c[ch] = 1.0
			img.set_pixel(x, y, c)
	var splat = ImageTexture.create_from_image(img)
	var set = _ground_set(map_kind)
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D t0 : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D t1 : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D t2 : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D t3 : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 map_size;
uniform float uv_scale = 0.279;
const float TS = 128.0;
uniform vec4 layer_h = vec4(0.0);
uniform float edges = 1.0;
uniform vec3 rim_light : source_color = vec3(0.75, 0.9, 0.5);
uniform vec3 warm_tint = vec3(1.05, 1.04, 0.95);
uniform vec3 cool_tint = vec3(0.92, 0.96, 1.0);
uniform float clouds = 0.0;
uniform float dapple = 0.0;
uniform sampler2D rock : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D cap : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 cap_tint : source_color = vec3(1.0);
uniform vec3 rim_col : source_color = vec3(0.7, 0.85, 0.45);
uniform float wall_h = 2.4;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[i]) / 16.0;
}
int dom(vec2 tw) {
	vec3 nz = texture(noise_tex, tw * 0.11).rgb;
	vec2 suv = (tw + (nz.rg - 0.5) * 1.3) / map_size;
	vec4 w = texture(splat, suv);
	vec2 tp = floor(tw * uv_scale * TS);
	float d = (bayer4(tp) - 0.5) * 0.35;
	vec4 sc = w + vec4(d, -d * 0.5, d * 0.7, -d);
	if (sc.r >= sc.g && sc.r >= sc.b && sc.r >= sc.a) return 0;
	if (sc.g >= sc.b && sc.g >= sc.a) return 1;
	if (sc.b >= sc.a) return 2;
	return 3;
}
float lh(int i) {
	return i == 0 ? layer_h.x : (i == 1 ? layer_h.y : (i == 2 ? layer_h.z : layer_h.w));
}
void fragment() {
	vec2 uv = wpos.xz * uv_scale;
	// Texel-genaue Position: Übergänge und Variation bleiben auf dem Pixelraster
	vec2 tp = floor(uv * TS);
	vec2 tw = (tp + 0.5) / TS / uv_scale;
	int ci = dom(tw);
	vec3 c;
	if (ci == 0) { c = texture(t0, uv).rgb; }
	else if (ci == 1) { c = texture(t1, uv).rgb; }
	else if (ci == 2) { c = texture(t2, uv).rgb; }
	else { c = texture(t3, uv).rgb; }
	float px = 1.0 / TS / uv_scale;
	// Kanten wie in handgezeichneten Karten: höher liegende Fläche (Gras) wirft einen Schatten
	// auf den Weg darunter, ihre Vorderkante bekommt eine helle Lichtkante
	float hc = lh(ci);
	if (edges > 0.5) {
		float hn1 = lh(dom(tw + vec2(0.0, -px)));
		float hn2 = lh(dom(tw + vec2(0.0, -px * 3.0)));
		float hs1 = lh(dom(tw + vec2(0.0, px)));
		if (hn1 > hc + 0.5) { c *= 0.58; }
		else if (hn2 > hc + 0.5) { c *= 0.78; }
		else if (hs1 < hc - 0.5) { c = mix(c, rim_light, 0.55); }
		else if (lh(dom(tw + vec2(-px, 0.0))) != hc || lh(dom(tw + vec2(px, 0.0))) != hc) { c *= hc > 0.5 ? 1.0 : 0.85; }
	}
	// große, ruhige Farbflächen (Sonnenflecken und schattigere Mulden) statt Wiederholung
	float macro = texture(noise_tex, tw * 0.018).b * 0.7 + texture(noise_tex, tw * 0.05).g * 0.3;
	float mq = macro + (bayer4(tp) - 0.5) * 0.12;
	vec3 tint = mq < 0.4 ? cool_tint : (mq > 0.62 ? warm_tint : vec3(1.0));
	c *= tint;
	float shade = 1.0;
	// Sonnenflecken unter dem Blätterdach (Wald)
	if (dapple > 0.0 && wpos.y < 0.35) {
		float dp = texture(noise_tex, wpos.xz * 0.07 + vec2(sin(TIME * 0.13), cos(TIME * 0.09)) * 0.012).r;
		float dq = dp + (bayer4(tp) - 0.5) * 0.05;
		c *= dq > 0.66 ? vec3(1.28, 1.22, 0.96) : (dq > 0.62 ? vec3(1.1, 1.08, 0.98) : vec3(1.0 - dapple * 0.22));
	}
	// ziehende Wolkenschatten
	if (clouds > 0.0) {
		float cl = texture(noise_tex, wpos.xz * 0.011 + TIME * vec2(0.0045, 0.0022)).r;
		cl = cl * 0.75 + texture(noise_tex, wpos.xz * 0.027 - TIME * vec2(0.002, 0.004)).g * 0.25;
		float cq = cl + (bayer4(tp) - 0.5) * 0.06;
		shade *= cq > 0.6 ? 1.0 - clouds : (cq > 0.56 ? 1.0 - clouds * 0.5 : 1.0);
	}
	// Felsen: steile Flächen bekommen die Felstextur (Projektion entlang der Hauptachse – bleibt pixelscharf),
	// flache Felskuppen eine eigene Deckschicht mit heller Kante
	float slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);
	float bth = (bayer4(tp) - 0.5) * 0.12;
	if (wpos.y > 0.04 && slope > 0.30 + bth) {
		vec2 ruv = (abs(wnrm.x) > abs(wnrm.z) ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y)) * uv_scale;
		vec2 rp = floor(ruv * TS);
		ruv = (rp + 0.5) / TS;
		c = texture(rock, ruv).rgb;
		// unten dunkler, oben heller (Luftperspektive der Klippe)
		float hk = clamp(wpos.y / wall_h, 0.0, 1.0);
		c *= mix(0.66, 1.1, hk);
	} else if (wpos.y > 0.35) {
		c = texture(cap, uv).rgb * cap_tint;
		if (slope > 0.16 + bth) { c = mix(c, rim_col, 0.7); }
	}
	ALBEDO = c * shade * COLOR.rgb;
	ROUGHNESS = 1.0;
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("splat", splat)
	for i in 4:
		m.set_shader_parameter("t%d" % i, props.tex(set[i]))
	m.set_shader_parameter("noise_tex", props.tex("noise"))
	m.set_shader_parameter("map_size", Vector2(w, h))
	m.set_shader_parameter("uv_scale", 0.279)
	# Welche Ebene liegt „höher" (Gras über Weg) – für Schattenkante und Lichtkante
	var lay: Vector4 = {"town": Vector4(0, 1, 1, 0), "field": Vector4(1, 1, 0, 0), "forest": Vector4(1, 1, 0, 1),
		"desert": Vector4(0, 1, 0, 1)}.get(map_kind, Vector4.ZERO)
	m.set_shader_parameter("layer_h", lay)
	m.set_shader_parameter("edges", 1.0 if map_kind in ["town", "field", "forest", "desert"] else 0.0)
	m.set_shader_parameter("rim_light", {"desert": Color(1.0, 0.9, 0.7), "forest": Color(0.55, 0.78, 0.42)}.get(map_kind, Color(0.72, 0.9, 0.48)))
	m.set_shader_parameter("dapple", 1.0 if map_kind == "forest" else 0.0)
	m.set_shader_parameter("clouds", {"town": 0.16, "field": 0.2, "desert": 0.14, "forest": 0.1}.get(map_kind, 0.0))
	if map_kind in ["cave", "crystal"]:
		m.set_shader_parameter("warm_tint", Vector3(1.04, 1.0, 1.08))
		m.set_shader_parameter("cool_tint", Vector3(0.88, 0.9, 1.0))
	elif map_kind == "desert":
		m.set_shader_parameter("warm_tint", Vector3(1.05, 1.02, 0.94))
		m.set_shader_parameter("cool_tint", Vector3(0.95, 0.94, 0.98))
	var cap_name: String = {"field": "grass", "forest": "forest", "desert": "hardpan", "cave": "cavewall", "crystal": "cavewall", "town": "grass"}.get(map_kind, "grass")
	var rock_name: String = "sandstone" if map_kind == "desert" else ("cavewall" if map_kind in ["cave", "crystal"] else "cliff")
	m.set_shader_parameter("rock", props.tex(rock_name))
	m.set_shader_parameter("cap", props.tex(cap_name))
	m.set_shader_parameter("cap_tint", {"field": Color(0.92, 0.96, 0.9), "forest": Color(0.9, 0.95, 0.9), "desert": Color(1.0, 0.97, 0.92),
		"cave": Color(0.3, 0.28, 0.38), "crystal": Color(0.3, 0.36, 0.52)}.get(map_kind, Color.WHITE))
	m.set_shader_parameter("rim_col", {"field": Color(0.62, 0.78, 0.4), "forest": Color(0.42, 0.62, 0.36), "desert": Color(0.95, 0.82, 0.58),
		"cave": Color(0.45, 0.42, 0.62), "crystal": Color(0.45, 0.6, 0.9)}.get(map_kind, Color(0.7, 0.8, 0.5)))
	var wall_h: float = {"desert": 2.2, "cave": 3.0, "crystal": 3.0}.get(map_kind, 2.5)
	m.set_shader_parameter("wall_h", wall_h)
	var mi = MeshInstance3D.new()
	mi.mesh = _terrain_mesh(gen, wall_h)
	mi.material_override = m
	map_root.add_child(mi)
	_build_outer(gen, set)


func _build_outer(gen: MapGen, set: Array) -> void:
	## Umland außerhalb der Karte: Boden als Ring auf Kartenhöhe, darauf dichter Wald bzw. Felsen –
	## keine leeren, dunklen Flächen mehr am Bildrand.
	var w := float(gen.w)
	var h := float(gen.h)
	var tex_name: String = {"field": "forest", "town": "forest", "forest": "forest", "desert": "sand"}.get(map_kind, set[3])
	var tint: Color = {"field": Color(0.82, 0.86, 0.8), "town": Color(0.82, 0.86, 0.8), "forest": Color(0.7, 0.76, 0.72), "desert": Color(0.95, 0.92, 0.88)}.get(map_kind, Color(0.5, 0.5, 0.55))
	var om = props.mat(tex_name, tint, true, 1.0)
	var y0 := -0.01 if map_kind in ["field", "town", "forest", "desert"] else -0.6
	var E := 60.0
	for r in [Rect2(-E, -E, E, h + 2 * E), Rect2(w, -E, E, h + 2 * E), Rect2(0, -E, w, E), Rect2(0, h, w, E)]:
		var pm = PlaneMesh.new()
		pm.size = r.size
		var mi = MeshInstance3D.new()
		mi.mesh = pm
		mi.position = Vector3(r.position.x + r.size.x / 2, y0, r.position.y + r.size.y / 2)
		mi.material_override = om
		map_root.add_child(mi)
	if map_kind in ["cave", "crystal"]:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(world.map_id) + 99
	var depth := 9.0
	var stp := 1.25 if map_kind != "desert" else 2.4
	var pts: Array = []
	var x := -depth
	while x < w + depth:
		var z := -depth
		while z < h + depth:
			var px := x + rng.randf_range(-0.5, 0.5)
			var pz := z + rng.randf_range(-0.5, 0.5)
			z += stp
			if px > -0.4 and px < w + 0.4 and pz > -0.4 and pz < h + 0.4:
				continue
			var free := false
			for p in gen.portals:
				var gx := float(p.tx) + 0.5
				var gz := float(p.ty) + 0.5
				match str(p.side):
					"e": free = free or (px > w - 1 and abs(pz - gz) < 2.8)
					"w": free = free or (px < 1 and abs(pz - gz) < 2.8)
					"n": free = free or (pz < 1 and abs(px - gx) < 2.8)
					"s": free = free or (pz > h - 1 and abs(px - gx) < 2.8)
			if free:
				continue
			# Abstand zum Kartenrand: vorne kleiner, nach außen größer und dichter
			var dist: float = max(max(-px, px - w), max(-pz, pz - h))
			pts.append(Vector4(px, pz, dist, rng.randf()))
		x += stp
	if pts.is_empty():
		return
	if map_kind == "desert":
		_border_multimesh(pts, [props.blob_mesh(1.0, 3, 0.32, 10), props.blob_mesh(1.0, 7, 0.36, 10)], props.mat("sandstone", Color(1, 1, 1), true, 1.0),
			func(p: Vector4) -> Transform3D:
				var s: float = clamp(0.8 + p.z * 0.22, 0.8, 2.6) * (0.8 + p.w * 0.5)
				return Transform3D(Basis(Vector3.UP, p.w * TAU).scaled(Vector3(s * 1.3, s * (0.8 + p.w), s)), Vector3(p.x, s * 0.35, p.y)))
		return
	var fol = props.foliage_mat("pine" if map_kind == "forest" else "foliage")
	var canopies = [props.blob_mesh(1.0, 11, 0.2, 12), props.blob_mesh(1.0, 12, 0.22, 12), props.blob_mesh(1.0, 13, 0.18, 12)]
	_border_multimesh(pts, canopies, fol, func(p: Vector4) -> Transform3D:
		var s: float = clamp(0.75 + p.z * 0.12, 0.75, 1.5) * (0.85 + p.w * 0.35)
		return Transform3D(Basis(Vector3.UP, p.w * 40.0).scaled(Vector3(s * 1.05, s * 0.9, s)), Vector3(p.x, 1.15 + s * 0.95, p.y)))
	# Stämme der vorderen Reihe
	var front: Array = []
	for p in pts:
		if p.z < 2.2:
			front.append(p)
	var trunk := props.cyl(0.12, 0.2, 1.6, 7)
	_border_multimesh(front, [trunk], props.mat("bark", Color.WHITE, true, 1.0), func(p: Vector4) -> Transform3D:
		return Transform3D(Basis.IDENTITY, Vector3(p.x, 0.8, p.y)))


func _border_multimesh(pts: Array, meshes_: Array, m: Material, xf: Callable) -> void:
	for k in meshes_.size():
		var sel: Array = []
		for i in pts.size():
			if i % meshes_.size() == k:
				sel.append(pts[i])
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes_[k]
		mm.instance_count = sel.size()
		for i in sel.size():
			mm.set_instance_transform(i, xf.call(sel[i]))
		var mmi = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = m
		map_root.add_child(mmi)


func _build_walls(gen: MapGen, town_only: bool = false) -> void:
	## Nur noch Stadtmauern als gemauerte Blöcke – Felsen entstehen organisch im Gelände (_build_ground).
	var w = gen.w
	var h = gen.h
	var wall_types = [MapGen.T.TOWNWALL] if town_only else [MapGen.T.ROCKWALL, MapGen.T.TOWNWALL]
	var any = false
	for i in w * h:
		if gen.tiles[i] in wall_types:
			any = true
			break
	if not any:
		return
	var noise = FastNoiseLite.new()
	noise.seed = hash(world.map_id)
	noise.frequency = 0.25
	var town = map_kind == "town"
	var base_h = 1.6 if town else (2.0 if map_kind == "desert" else 2.6)
	var jit = 0.0 if town else 0.32
	# Eckpunkte teilen -> wasserdichte, unregelmäßige Felsen
	var corner = func(cx: int, cy: int, top: bool) -> Vector3:
		var jx = noise.get_noise_2d(cx * 3.1, cy * 1.7) * jit
		var jz = noise.get_noise_2d(cx * 1.3 + 50, cy * 2.9) * jit
		var y = 0.0
		if top:
			y = base_h + (0.0 if town else noise.get_noise_2d(cx * 0.9, cy * 0.9) * 0.9 + 0.3)
		return Vector3(cx + jx, y, cy + jz)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_top = SurfaceTool.new()
	st_top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var merlons: Array = []
	var is_wall = func(x: int, y: int) -> bool:
		if x < 0 or y < 0 or x >= w or y >= h:
			return true
		return gen.get_t(x, y) in wall_types
	for y in h:
		for x in w:
			if not is_wall.call(x, y):
				continue
			var a: Vector3 = corner.call(x, y, true)
			var b: Vector3 = corner.call(x + 1, y, true)
			var c: Vector3 = corner.call(x + 1, y + 1, true)
			var d: Vector3 = corner.call(x, y + 1, true)
			_quad(st_top if town else st, a, b, c, d, true)
			# Seitenflächen zu begehbaren Nachbarn
			var sides = [
				[Vector2i(0, -1), [x + 1, y], [x, y]],
				[Vector2i(1, 0), [x + 1, y + 1], [x + 1, y]],
				[Vector2i(0, 1), [x, y + 1], [x + 1, y + 1]],
				[Vector2i(-1, 0), [x, y], [x, y + 1]],
			]
			for sd in sides:
				var o: Vector2i = sd[0]
				if is_wall.call(x + o.x, y + o.y):
					continue
				if town and (x + y) % 2 == 0:
					# Zinnen auf der Mauerkrone
					merlons.append(Vector3(x + 0.5 + o.x * 0.32, base_h + 0.22, y + 0.5 + o.y * 0.32))
				var p0: Array = sd[1]
				var p1: Array = sd[2]
				var t0: Vector3 = corner.call(p0[0], p0[1], true)
				var t1: Vector3 = corner.call(p1[0], p1[1], true)
				var b0: Vector3 = corner.call(p0[0], p0[1], false) + Vector3(0, -0.4, 0)
				var b1: Vector3 = corner.call(p1[0], p1[1], false) + Vector3(0, -0.4, 0)
				# zwei Reihen mit Ausbuchtung für Felsstruktur
				var bulge = Vector3(o.x, 0, o.y) * (0.0 if town else 0.12 + noise.get_noise_2d(x * 5.0, y * 5.0) * 0.1)
				var m0 = (t0 + b0) / 2 + bulge
				var m1 = (t1 + b1) / 2 + bulge
				_quad(st, t0, t1, m1, m0, false)
				_quad(st, m0, m1, b1, b0, false)
	st.generate_normals()
	st.generate_tangents()
	var mi = MeshInstance3D.new()
	mi.mesh = st.commit()
	var tn = "bricks" if town else ("sandstone" if map_kind == "desert" else ("cavewall" if map_kind in ["cave", "crystal"] else "cliff"))
	mi.material_override = props.mat(tn, Color(0.96, 0.9, 0.82) if town else Color.WHITE, true, 0.5 if not town else 0.7)
	map_root.add_child(mi)
	if town:
		st_top.generate_normals()
		var mt = MeshInstance3D.new()
		mt.mesh = st_top.commit()
		mt.material_override = props.mat("cobble", Color(0.78, 0.76, 0.74), true, 1.0)
		map_root.add_child(mt)
		if not merlons.is_empty():
			var mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = props.box(Vector3(0.42, 0.44, 0.42))
			mm.instance_count = merlons.size()
			for i in merlons.size():
				mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, merlons[i]))
			var mmi = MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = props.mat("bricks", Color(0.96, 0.9, 0.82), true, 1.0)
			map_root.add_child(mmi)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, top: bool) -> void:
	for v in [a, b, c, a, c, d]:
		if top:
			st.set_uv(Vector2(v.x, v.z))
		else:
			st.set_uv(Vector2(v.x + v.z, -v.y))
		st.add_vertex(v)


func _build_water(gen: MapGen) -> void:
	## Pixelart-Wasser: weiche Uferlinie aus einem Abstandsfeld, Schaumkante, Tiefenstufen
	var wm := PackedByteArray()
	wm.resize(gen.w * gen.h)
	var any = false
	for i in gen.w * gen.h:
		wm[i] = 1 if gen.tiles[i] == MapGen.T.WATER else 0
		if wm[i] == 1:
			any = true
	if not any:
		return
	# 8er-Nachbarschaft -> runde Ufer statt Rauten
	var dist := _chamfer(wm, gen.w, gen.h, 1)
	var img = Image.create(gen.w, gen.h, false, Image.FORMAT_RF)
	for y in gen.h:
		for x in gen.w:
			img.set_pixel(x, y, Color(clamp((dist[y * gen.w + x] - 0.5) / 4.0 + 0.125, 0.0, 1.0) if wm[y * gen.w + x] == 1 else 0.0, 0, 0))
	img.resize(gen.w * 4, gen.h * 4, Image.INTERPOLATE_CUBIC)
	var mask = ImageTexture.create_from_image(img)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in gen.h:
		for x in gen.w:
			var near = false
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					if gen.get_t(x + ox, y + oy) == MapGen.T.WATER:
						near = true
			if not near:
				continue
			var yy = -0.06
			for v in [Vector3(x, yy, y), Vector3(x + 1, yy, y), Vector3(x + 1, yy, y + 1), Vector3(x, yy, y), Vector3(x + 1, yy, y + 1), Vector3(x, yy, y + 1)]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	var mi = MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: ShaderMaterial = props.water_mat().duplicate()
	m.set_shader_parameter("mask", mask)
	m.set_shader_parameter("map_size", Vector2(gen.w, gen.h))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_root.add_child(mi)


func _build_grass(gen: MapGen) -> void:
	var spots: Array = []
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(world.map_id) + 5
	var per = 5 if map_kind != "town" else 3
	for y in gen.h:
		for x in gen.w:
			var t = gen.get_t(x, y)
			if not (t in [MapGen.T.GRASS0, MapGen.T.GRASS1, MapGen.T.GRASS2, MapGen.T.FLOWERS, MapGen.T.DARKGRASS]):
				continue
			if gen.solid[gen.idx(x, y)] == 1:
				continue
			for i in per:
				spots.append(Vector3(x + rng.randf(), 0, y + rng.randf()))
	if spots.is_empty():
		return
	# gemischt, damit eine niedrigere Grafikstufe gleichmäßig ausdünnt statt Kartenteile abzuschneiden
	for i in range(spots.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = spots[i]
		spots[i] = spots[j]
		spots[j] = tmp
	# Grasbüschel aus 9 schmalen, leicht geneigten Halmen
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var br = RandomNumberGenerator.new()
	br.seed = 77
	for k in 9:
		var a = br.randf() * TAU
		var off = Vector3(br.randf_range(-0.16, 0.16), 0, br.randf_range(-0.16, 0.16))
		var side = Vector3(cos(a), 0, sin(a)) * 0.022
		var hh = br.randf_range(0.16, 0.3)
		var lean = Vector3(br.randf_range(-0.06, 0.06), 0, br.randf_range(-0.06, 0.06))
		var top = off + lean + Vector3(0, hh, 0)
		for v in [[off - side, Vector2(0, 1)], [off + side, Vector2(1, 1)], [top, Vector2(0.5, 0)]]:
			st.set_uv(v[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var blade = st.commit()
	var sh = Shader.new()
	var c1 = Color(0.2, 0.36, 0.12) if map_kind != "forest" else Color(0.1, 0.22, 0.1)
	var c2 = Color(0.5, 0.72, 0.28) if map_kind != "forest" else Color(0.3, 0.5, 0.22)
	sh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;
uniform vec3 base_c : source_color;
uniform vec3 tip_c : source_color;
varying float tipf;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = 1.0 - UV.y;
	float s = sin(TIME * 2.0 + w.x * 0.8 + w.z * 0.6) * 0.07 + sin(TIME * 3.7 + w.z * 1.3) * 0.025;
	VERTEX.x += s * h;
	VERTEX.z += s * 0.5 * h;
	tipf = h;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	ALBEDO = mix(base_c, tip_c, tipf) * COLOR.rgb;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.2, 0.3, 0.1);
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("base_c", c1)
	m.set_shader_parameter("tip_c", c2)
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade
	mm.instance_count = spots.size()
	for i in spots.size():
		var tr = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.35)), spots[i])
		mm.set_instance_transform(i, tr)
		var v = rng.randf_range(0.8, 1.15)
		mm.set_instance_color(i, Color(v, v, v * rng.randf_range(0.85, 1.0)))
	var mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_root.add_child(mmi)
	grass_mm = mm
	apply_quality()


func _ambient_particles() -> void:
	ambient_fx = CPUParticles3D.new()
	ambient_fx.amount = 70
	ambient_fx.lifetime = 6.0
	ambient_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ambient_fx.emission_box_extents = Vector3(14, 2, 10)
	ambient_fx.gravity = Vector3.ZERO
	ambient_fx.direction = Vector3(1, 0.2, 0)
	ambient_fx.spread = 60
	ambient_fx.initial_velocity_min = 0.1
	ambient_fx.initial_velocity_max = 0.4
	ambient_fx.scale_amount_min = 0.04
	ambient_fx.scale_amount_max = 0.08
	var q = QuadMesh.new()
	q.size = Vector2.ONE
	ambient_fx.mesh = q
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = props.tex("soft")
	m.vertex_color_use_as_albedo = true
	var c = Color(1, 1, 0.8, 0.6)
	match map_kind:
		"forest":
			c = Color(0.9, 1.0, 0.4, 0.9)
			ambient_fx.amount = 50
		"desert":
			c = Color(1.0, 0.85, 0.6, 0.35)
			ambient_fx.initial_velocity_min = 0.8
			ambient_fx.initial_velocity_max = 1.6
			ambient_fx.amount = 90
		"cave":
			c = Color(0.7, 0.6, 1.0, 0.5)
		"crystal":
			c = Color(0.5, 0.85, 1.0, 0.9)
			ambient_fx.amount = 90
		"town":
			c = Color(1.0, 0.95, 0.85, 0.35)
	m.albedo_color = c
	ambient_fx.material_override = m
	ambient_fx.color = c
	ambient_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_root.add_child(ambient_fx)
	ambient_base = ambient_fx.amount
	perf_t = 0.0
	perf_frames = 0
	perf_time = 0.0
	_ambient_fall()
	_god_rays()
	apply_quality()


var fall_fx: CPUParticles3D
var rays: Node3D
var grass_mm: MultiMesh
var ambient_base := 70
var perf_t := 0.0
var perf_frames := 0
var perf_time := 0.0


## Grafikstufe anwenden (0 Niedrig · 1 Mittel · 2 Hoch) – sofort, ohne Neuaufbau der Karte
func apply_quality() -> void:
	var q: int = Settings.quality
	if sun:
		sun.shadow_enabled = q >= 1
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
		RenderingServer.directional_shadow_atlas_set_size(4096 if q >= 2 else 2048, true)
	if env:
		env.glow_enabled = q >= 1
	if post and post.material:
		post.material.set_shader_parameter("taps", [0, 6, 12][q])
	if grass_mm and is_instance_valid(grass_mm):
		grass_mm.visible_instance_count = int(grass_mm.instance_count * [0.35, 0.65, 1.0][q])
	if ambient_fx and is_instance_valid(ambient_fx):
		ambient_fx.amount = maxi(8, int(ambient_base * [0.3, 0.6, 1.0][q]))
	if fall_fx and is_instance_valid(fall_fx):
		fall_fx.visible = q >= 1
	if rays and is_instance_valid(rays):
		rays.visible = q >= 2


## Automatische Anpassung: bleibt die Bildrate längere Zeit niedrig, eine Stufe tiefer schalten
func _perf_watch(delta: float) -> void:
	if not Settings.auto_quality or Settings.quality == 0 or not OS.get_cmdline_user_args().is_empty():
		return
	perf_t += delta
	if perf_t < 3.0:
		return  # Laden und Aufbau ignorieren
	perf_frames += 1
	perf_time += delta
	if perf_time >= 6.0:
		var fps = perf_frames / perf_time
		perf_frames = 0
		perf_time = 0.0
		if fps < 38.0:
			Settings.set_value("quality", Settings.quality - 1)
			perf_t = 0.0
			Game.msg.emit("Grafik automatisch auf „%s“ gesenkt (%d FPS) – änderbar unter Menü › Grafik." % [Settings.QUALITY_NAMES[Settings.quality], int(fps)], Color(1, 0.85, 0.5))


func _ambient_fall() -> void:
	## Herabtrudelnde Blütenblätter (Stadt), Blätter (Wald), Pusteblumensamen (Wiese), Staubschleier (Wüste)
	fall_fx = null
	var cols: Array = []
	match map_kind:
		"town": cols = [Color(1.0, 0.72, 0.82), Color(1.0, 0.86, 0.9), Color(1, 1, 1)]
		"forest": cols = [Color(0.56, 0.78, 0.32), Color(0.85, 0.62, 0.25), Color(0.75, 0.82, 0.35)]
		"field": cols = [Color(1, 1, 0.95), Color(1.0, 0.95, 0.75)]
		_: return
	var p = CPUParticles3D.new()
	p.amount = 34 if map_kind != "field" else 26
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(16, 0.5, 12)
	p.direction = Vector3(0.6, -0.4, 0.2)
	p.spread = 25
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0.05, -0.12 if map_kind != "field" else 0.02, 0)
	p.angular_velocity_min = -120
	p.angular_velocity_max = 120
	p.angle_min = 0
	p.angle_max = 360
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var q = QuadMesh.new()
	q.size = Vector2(0.11, 0.07) if map_kind != "field" else Vector2(0.08, 0.08)
	p.mesh = q
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if map_kind != "field" else BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = props.tex("soft") if map_kind == "field" else null
	p.material_override = m
	var g = Gradient.new()
	g.set_color(0, cols[0])
	g.set_color(1, cols[cols.size() - 1])
	if cols.size() > 2:
		g.add_point(0.5, cols[1])
	p.color_initial_ramp = g
	var fade = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.1, Color(1, 1, 1, 1))
	fade.add_point(0.85, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	if map_kind == "field":
		p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map_root.add_child(p)
	fall_fx = p


func _god_rays() -> void:
	## Schräge Lichtstrahlen durch das Blätterdach (nur Wald)
	rays = null
	if map_kind != "forest":
		return
	rays = Node3D.new()
	map_root.add_child(rays)
	var gt = GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var gr = Gradient.new()
	gr.set_color(0, Color(1, 0.95, 0.75, 0.55))
	gr.set_color(1, Color(1, 0.95, 0.75, 0.0))
	gt.gradient = gr
	var rng = RandomNumberGenerator.new()
	rng.seed = 5
	for i in 6:
		var q = QuadMesh.new()
		q.size = Vector2(rng.randf_range(0.8, 1.6), 9.0)
		var m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = gt
		m.albedo_color = Color(1, 1, 1, 0.5)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi = MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(rng.randf_range(-11, 11), 3.2, rng.randf_range(-8, 8))
		mi.rotation = Vector3(0, deg_to_rad(rng.randf_range(-20, 20)), deg_to_rad(-28))
		mi.set_meta("ph", rng.randf() * TAU)
		rays.add_child(mi)


# ================================================================== Sprites
func _char_texture(sheet: String, hair: Color, with_hair: bool = true) -> Texture2D:
	var key = "%s|%s" % [sheet, hair.to_html()]
	if char_tex.has(key):
		return char_tex[key]
	var body: Image = load("res://assets/chars/%s.png" % sheet).get_image()
	body.convert(Image.FORMAT_RGBA8)
	if with_hair:
		var hi: Image = load("res://assets/chars/hair.png").get_image()
		hi.convert(Image.FORMAT_RGBA8)
		for y in hi.get_height():
			for x in hi.get_width():
				var c = hi.get_pixel(x, y)
				if c.a > 0.01:
					var outline = c.r < 0.2 and c.g < 0.2
					var tinted = c if outline else Color(c.r * hair.r, c.g * hair.g, c.b * hair.b, c.a)
					body.set_pixel(x, y, body.get_pixel(x, y).blend(tinted))
	var hp = "res://assets/chars/%s_hat.png" % sheet
	if ResourceLoader.exists(hp):
		var ht: Image = load(hp).get_image()
		ht.convert(Image.FORMAT_RGBA8)
		body.blend_rect(ht, Rect2i(0, 0, ht.get_width(), ht.get_height()), Vector2i.ZERO)
	var t = ImageTexture.create_from_image(body)
	char_tex[key] = t
	return t


var sprite_shader: Shader


func _sprite_mat(tex: Texture2D) -> ShaderMaterial:
	## Billboard wie in Ragnarok, aber mit der Tiefe des Fußpunkts: Figuren werden nicht mehr
	## von Wänden, Bäumen oder Häusern HINTER ihnen angeschnitten.
	if sprite_shader == null:
		sprite_shader = Shader.new()
		sprite_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_nearest;
uniform float depth_bias = 0.7;
void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sc.x, INV_VIEW_MATRIX[1] * sc.y, INV_VIEW_MATRIX[2] * sc.z, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[q.x + q.y * 4]) + 0.5) / 16.0;
}
void fragment() {
	vec4 t = texture(tex, UV);
	float a = t.a * COLOR.a;
	if (a < 0.5 || (COLOR.a < 0.99 && COLOR.a < bayer4(FRAGCOORD.xy))) { discard; }
	ALBEDO = t.rgb * COLOR.rgb;
	vec4 vp = VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0);
	vp.z += depth_bias;
	vec4 cp = PROJECTION_MATRIX * vp;
	DEPTH = cp.z / cp.w * 0.5 + 0.5;
}
"""
	var m = ShaderMaterial.new()
	m.shader = sprite_shader
	m.set_shader_parameter("tex", tex)
	return m


func _set_sprite_tex(s: Sprite3D, tex: Texture2D) -> void:
	s.texture = tex
	if s.material_override is ShaderMaterial:
		s.material_override.set_shader_parameter("tex", tex)


func _sprite(tex: Texture2D, hf: int, vf: int, foot_px: float) -> Sprite3D:
	var s = Sprite3D.new()
	s.texture = tex
	s.material_override = _sprite_mat(tex)
	s.hframes = hf
	s.vframes = vf
	s.pixel_size = SPR_PIX
	# Wie in Ragnarok: Sprites schauen immer voll zur Kamera und werden nicht von der
	# 3D-Beleuchtung schattiert (sonst wirken sie wie aufgestellte Pappfiguren).
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fh: float = tex.get_height() / float(vf)
	var fw: float = tex.get_width() / float(hf)
	# Bei ungerader Breite/Höhe läge das zentrierte Bild einen halben Pixel neben dem Raster
	s.offset = Vector2(0.5 if int(fw) % 2 == 1 else 0.0, fh / 2.0 - foot_px + (0.5 if int(fh) % 2 == 1 else 0.0))
	return s


func _shadow_blob(r: float) -> MeshInstance3D:
	var q = QuadMesh.new()
	q.size = Vector2(r * 2, r * 2)
	q.orientation = PlaneMesh.FACE_Y
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = props.tex("soft")
	m.albedo_color = Color(0, 0, 0, 0.45)
	var mi = MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position.y = 0.02
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_rep(n: Node) -> Dictionary:
	var root = Node3D.new()
	add_child(root)
	var r = {"n": root, "kind": ""}
	if n is Player or n is RemotePlayer or n is NPC:
		r.kind = "char"
		var spr = _sprite(n.view.body.texture, n.view.body.hframes, n.view.body.vframes, float(Chars.FH - Chars.FOOT))
		root.add_child(spr)
		spr.pixel_size = CHAR_PIX
		r.spr = spr
		root.add_child(_shadow_blob(0.42))
	elif n is Monster:
		r.kind = "mob"
		var tex: Texture2D = n.sprite.texture
		var spr2 = _sprite(tex, 2, 1, 3.0)
		spr2.pixel_size = UPP
		root.add_child(spr2)
		r.spr = spr2
		root.add_child(_shadow_blob(clamp(n.size_px.x * PIX * 0.5, 0.3, 2.0)))
	elif n is Pet:
		r.kind = "pet"
		var spr4 = _sprite(n.sprite.texture, 2, 1, 3.0)
		spr4.pixel_size = UPP
		root.add_child(spr4)
		r.spr = spr4
		root.add_child(_shadow_blob(clamp(n.size_px.x * PIX * 0.45, 0.25, 1.0)))
	elif n is GroundItem:
		r.kind = "item"
		var spr3 = _sprite(n.spr.texture, 1, 1, -6.0)
		spr3.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr3.pixel_size = 0.018
		root.add_child(spr3)
		r.spr = spr3
		root.add_child(_shadow_blob(0.18))
	elif n is Portal:
		r.kind = "portal"
		var p = CPUParticles3D.new()
		p.amount = 50
		p.lifetime = 1.6
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = 0.6
		p.emission_ring_inner_radius = 0.4
		p.emission_ring_height = 0.05
		p.direction = Vector3.UP
		p.spread = 10
		p.gravity = Vector3(0, 0.6, 0)
		p.initial_velocity_min = 0.4
		p.initial_velocity_max = 1.0
		p.scale_amount_min = 0.04
		p.scale_amount_max = 0.09
		p.tangential_accel_min = 2.0
		p.tangential_accel_max = 3.0
		var q = QuadMesh.new()
		p.mesh = q
		var m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = props.tex("soft")
		m.albedo_color = Color(1.0, 0.55, 0.85, 0.45)
		p.material_override = m
		root.add_child(p)
		var l = OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.85)
		l.light_energy = 0.55
		l.omni_range = 3.5
		l.position.y = 0.6
		root.add_child(l)
		var ring = _ring(Color(1.0, 0.55, 0.9))
		remove_child(ring)
		ring.visible = true
		ring.scale = Vector3(1.4, 0.1, 1.4)
		ring.position.y = 0.03
		root.add_child(ring)
	return r


func _look(n: Node) -> Array:
	if n is Player:
		return [Game.P.job, Game.HAIR_COLORS[int(Game.P.hair) % Game.HAIR_COLORS.size()]]
	if n is RemotePlayer:
		var job: String = str(n.info.get("job", "novice"))
		if not DB.JOBS.has(job):
			job = "novice"
		return [job, Game.HAIR_COLORS[int(n.info.get("hair", 0)) % Game.HAIR_COLORS.size()]]
	var inf: Dictionary = NPC.INFO[n.npc_id]
	return [inf.sheet, inf.hair]


func _free_rep(k) -> void:
	var r: Dictionary = reps[k]
	if r.has("falcon") and is_instance_valid(r.falcon):
		r.falcon.queue_free()
	if is_instance_valid(r.n):
		r.n.queue_free()


func _screen_dir(facing: int) -> Array:
	## Blickrichtung relativ zur Kamera -> [Zeile, gespiegelt]
	var f = Vector3.ZERO
	match facing:
		0: f = Vector3(0, 0, 1)
		1: f = Vector3(-1, 0, 0)
		2: f = Vector3(0, 0, -1)
		3: f = Vector3(1, 0, 0)
	var y = deg_to_rad(yaw)
	var down = Vector3(sin(y), 0, cos(y))
	var right = Vector3(cos(y), 0, -sin(y))
	var sd = f.dot(down)
	var sr = f.dot(right)
	if abs(sd) >= abs(sr):
		return [0, false] if sd > 0 else [2, false]
	return [1, true] if sr > 0 else [1, false]


## Wie _screen_dir, aber mit 8 Richtungen (0 Süd, 1 Südost, 2 Ost … 7 Südwest). Die alte Richtung
## bleibt, bis die neue klar überwiegt – sonst flackert die Figur auf Grenzwinkeln.
func _screen_dir8(h: Vector2, last: int) -> int:
	var y = deg_to_rad(yaw)
	var sd := h.dot(Vector2(sin(y), cos(y)))
	var sr := h.dot(Vector2(cos(y), -sin(y)))
	var a := fposmod(rad_to_deg(atan2(sr, sd)), 360.0)
	if last >= 0 and abs(wrapf(a - last * 45.0, -180.0, 180.0)) < 30.0:
		return last
	return int(round(a / 45.0)) % 8


## Figuren auf das Pixelraster der Kamera legen: sonst springen sie beim Laufen um ein ganzes
## Bildpixel hin und her (bei 3-fachem Pixelmaßstab = 3 Bildschirmpixel), während der Boden ruhig bleibt.
func _snap_px(p: Vector3) -> Vector3:
	var b: Basis = lr_cam.global_transform.basis if lr_cam else cam.global_transform.basis
	var pr := p.dot(b.x)
	var pu := p.dot(b.y)
	return p + b.x * (round(pr / UPP) * UPP - pr) + b.y * (round(pu / UPP) * UPP - pu)


func _sync_entities() -> void:
	var seen = {}
	for n in world.entities.get_children():
		if not (n is Player or n is RemotePlayer or n is NPC or n is Monster or n is Pet or n is GroundItem or n is Portal):
			continue
		if n.is_queued_for_deletion():
			continue
		var id = n.get_instance_id()
		seen[id] = true
		if not reps.has(id):
			reps[id] = _make_rep(n)
		var r: Dictionary = reps[id]
		var root: Node3D = r.n
		root.position = to3(n.position)
		match r.kind:
			"char":
				var v: CharacterView = n.view
				if v and v.body:
					if r.spr.texture != v.body.texture:
						r.spr.frame = 0
						r.spr.hframes = v.body.hframes
						r.spr.vframes = v.body.vframes
						_set_sprite_tex(r.spr, v.body.texture)
					var sd = _screen_dir(n.facing)
					var col: int = v.col
					var riding := _is_riding(n)
					if v.set8 != "":
						r["d8"] = _screen_dir8(n.heading if n is Actor else Vector2(0, 1), int(r.get("d8", -1)))
						v.cam_d8 = int(r.d8)
						v.yaw = deg_to_rad(yaw)
						v.riding = riding
						if riding and v.kind != 3:
							col = Chars.SIT8
						r.spr.frame = int(r.d8) * Chars.COLS8 + col
						r.spr.flip_h = false
						# Reittier hat drei Ansichten: Süd, Nord und Seite – passend zur Richtung der Figur
						sd = [0, false] if r.d8 == 0 else ([2, false] if r.d8 == 4 else [1, r.d8 < 4])
					else:
						if riding and not (col >= 8 and col <= 13):
							col = 14  # Sitzpose auf dem Federross
						r.spr.frame = sd[0] * Chars.COLS + col
						r.spr.flip_h = sd[1]
						r["d8"] = 0 if sd[0] == 0 else (4 if sd[0] == 2 else (2 if sd[1] else 6))
						v.cam_d8 = r.d8
						v.yaw = deg_to_rad(yaw)
						v.riding = riding
					_update_mount(r, n, riding, sd)
					_update_weapon(r, v, col)
					_update_falcon(r, n, sd)
				r.spr.modulate = (v.modulate if v else Color.WHITE) * sprite_light
			"mob":
				var m: Monster = n
				r.spr.frame = m.sprite.frame
				var sd2 = _screen_dir(m.facing)
				r.spr.flip_h = sd2[1] and sd2[0] == 1
				var mc: Color = m.sprite.modulate * sprite_light
				mc.a = m.modulate.a
				r.spr.modulate = mc
				root.position += Vector3(m.sprite.position.x + m.kick.x, 0, m.sprite.position.y + m.kick.y) * S
				if not r.has("bs"):
					r["bs"] = r.spr.scale
				var q: float = m.squash
				r.spr.scale = r.bs * Vector3(1.0 + q * 0.45, 1.0 - q * 0.35, 1.0)
				r.spr.visible = m.modulate.a > 0.02
			"pet":
				var pt: Pet = n
				r.spr.frame = pt.sprite.frame
				var sd3 = _screen_dir(pt.facing)
				r.spr.flip_h = sd3[1] and sd3[0] == 1
				r.spr.modulate = Color.WHITE * sprite_light
				r.spr.position.y = -pt.sprite.position.y * UPP
			"item":
				r.spr.position.y = 0.25 + sin(Time.get_ticks_msec() / 400.0 + id) * 0.06
				r.spr.modulate = n.spr.modulate
		if r.kind in ["char", "mob", "pet"]:
			root.position = _snap_px(root.position)
	for k in reps.keys():
		if not seen.has(k):
			_free_rep(k)
			reps.erase(k)
	_sync_carts()


# ================================================================== Effekte
func _fx_mat(c: Color, additive: bool = true) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


var hit_tex: ImageTexture


## Vier Bilder: Funke, voller Stern, aufgebrochener Stern, letzte Splitter (je 25x25)
func _hit_tex() -> ImageTexture:
	if hit_tex:
		return hit_tex
	var im := Image.create(100, 25, false, Image.FORMAT_RGBA8)
	var cw := Color(1.0, 0.98, 0.90)
	var cy := Color(1.0, 0.80, 0.36)
	var cr := Color(0.92, 0.42, 0.18)
	for f in 4:
		for y in 25:
			for x in 25:
				var q := Vector2(x - 12, y - 12)
				var r := q.length()
				var a := atan2(q.y, q.x) + 0.35
				var ray := pow(absf(cos(a * 2.0)), 6.0)
				var len: float = [4.0, 11.5, 12.0, 12.0][f] * (0.30 + 0.70 * ray)
				var inner: float = [0.0, 0.0, 6.0, 9.5][f]
				if r <= len and r >= inner:
					var u := r / maxf(len, 0.1)
					im.set_pixel(f * 25 + x, y, cw if u < [0.75, 0.55, 0.62, 0.0][f] else (cy if u < 0.85 else cr))
	hit_tex = ImageTexture.create_from_image(im)
	return hit_tex


func _burst_particles(c: Color, amount: int, speed: float, up: float, size: float) -> CPUParticles3D:
	var p = CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.8
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 180
	p.gravity = Vector3(0, up, 0)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	var q = QuadMesh.new()
	p.mesh = q
	var m = _fx_mat(c)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = props.tex("soft")
	p.material_override = m
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _make_fx(f: FX) -> Node3D:
	var root = Node3D.new()
	add_child(root)
	match f.kind:
		"burst":
			var ring = MeshInstance3D.new()
			var t = TorusMesh.new()
			t.inner_radius = 0.85
			t.outer_radius = 1.0
			t.rings = 32
			t.ring_segments = 4
			ring.mesh = t
			ring.material_override = _fx_mat(f.color)
			ring.scale = Vector3(1, 0.05, 1)
			ring.name = "ring"
			root.add_child(ring)
			if f.radius > 14:
				var p = _burst_particles(f.color, int(clamp(f.radius / 3, 8, 40)), f.radius * S * 3.0, -2.0, 0.18)
				p.position.y = 0.3
				root.add_child(p)
				var l = OmniLight3D.new()
				l.light_color = f.color
				l.light_energy = 2.0
				l.omni_range = clamp(f.radius * S * 2.5, 2.0, 7.0)
				l.position.y = 0.8
				l.name = "light"
				root.add_child(l)
		"heal", "buff", "levelup":
			var c = Color(0.5, 1, 0.55) if f.kind == "heal" else (f.color if f.kind == "buff" else Color(1, 0.85, 0.35))
			var p2 = _burst_particles(c, 30 if f.kind != "levelup" else 70, 1.2, 1.5, 0.15)
			p2.spread = 30
			p2.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
			p2.emission_ring_axis = Vector3.UP
			p2.emission_ring_radius = 0.5
			p2.emission_ring_inner_radius = 0.3
			p2.emission_ring_height = 0.1
			p2.lifetime = 1.2
			root.add_child(p2)
			if f.kind == "levelup":
				var cyl = MeshInstance3D.new()
				var cm = CylinderMesh.new()
				cm.top_radius = 0.6
				cm.bottom_radius = 0.6
				cm.height = 4.0
				cm.cap_top = false
				cm.cap_bottom = false
				cyl.mesh = cm
				cyl.material_override = _fx_mat(Color(1, 0.85, 0.35, 0.35))
				cyl.position.y = 2.0
				cyl.name = "pillar"
				root.add_child(cyl)
			var l2 = OmniLight3D.new()
			l2.light_color = c
			l2.light_energy = 1.5
			l2.omni_range = 4.0
			l2.position.y = 1.0
			l2.name = "light"
			root.add_child(l2)
		"slash":
			# Kurzer, gezeichneter Treffer-Stern statt Partikelwolke: verdeckt weder Klinge noch Gegner
			var hs := _sprite(_hit_tex(), 4, 1, 12.0)
			hs.pixel_size = CHAR_PIX
			hs.name = "star"
			hs.flip_h = randf() < 0.5
			hs.material_override.set_shader_parameter("depth_bias", 1.1)
			root.add_child(hs)
		"pillar":
			var cyl2 = MeshInstance3D.new()
			var cm2 = CylinderMesh.new()
			cm2.top_radius = f.radius * S * 0.6
			cm2.bottom_radius = f.radius * S * 0.6
			cm2.height = 4.0
			cm2.cap_top = false
			cm2.cap_bottom = false
			cyl2.mesh = cm2
			cyl2.material_override = _fx_mat(Color(f.color, 0.5))
			cyl2.position.y = 2.0
			cyl2.name = "pillar"
			root.add_child(cyl2)
		"proj":
			if f.size < 0.5:
				var arrow = MeshInstance3D.new()
				arrow.mesh = props.box(Vector3(0.03, 0.03, 0.55))
				arrow.material_override = props.color_mat(Color(0.85, 0.78, 0.6), 0.6)
				arrow.name = "body"
				root.add_child(arrow)
			else:
				var orb = MeshInstance3D.new()
				var sm = SphereMesh.new()
				sm.radius = 0.12 * f.size
				sm.height = 0.24 * f.size
				orb.mesh = sm
				var om = props.color_mat(f.color, 0.2, f.color, 1.6)
				orb.material_override = om
				orb.name = "body"
				root.add_child(orb)
				var tr = CPUParticles3D.new()
				tr.amount = 14
				tr.lifetime = 0.25
				tr.gravity = Vector3.ZERO
				tr.initial_velocity_max = 0.2
				tr.scale_amount_min = 0.06
				tr.scale_amount_max = 0.14
				var q = QuadMesh.new()
				tr.mesh = q
				var tm = _fx_mat(Color(f.color, 0.45))
				tm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
				tm.albedo_texture = props.tex("soft")
				tr.material_override = tm
				tr.local_coords = false
				root.add_child(tr)
				var l3 = OmniLight3D.new()
				l3.light_color = f.color
				l3.light_energy = 1.4
				l3.omni_range = 2.5
				root.add_child(l3)
	return root


func _sync_fx() -> void:
	var seen = {}
	for f in world.fx_layer.get_children():
		if not (f is FX) or f.is_queued_for_deletion() or f.kind == "text":
			continue
		var id = f.get_instance_id()
		seen[id] = true
		if not fx_reps.has(id):
			fx_reps[id] = _make_fx(f)
		var n: Node3D = fx_reps[id]
		var p: float = clamp(f.t / max(0.01, f.life), 0.0, 1.0)
		match f.kind:
			"proj":
				var a = to3(f.from, f.from_h * S)
				var b = to3(f.to, f.to_h * S)
				n.position = a.lerp(b, p) + Vector3(0, sin(p * PI) * 0.15, 0)
				if f.size < 0.5 and n.position.distance_to(b) > 0.05:
					n.look_at(b, Vector3.UP)
			"burst":
				n.position = to3(f.position, f.h * S)
				var ring = n.get_node_or_null("ring")
				if ring:
					var rr: float = f.radius * S * (0.3 + 0.7 * p)
					ring.scale = Vector3(rr, 0.05, rr)
					ring.material_override.albedo_color.a = 1.0 - p
				var l = n.get_node_or_null("light")
				if l:
					l.light_energy = 2.0 * (1.0 - p)
			"pillar":
				n.position = to3(f.position)
				var pl = n.get_node_or_null("pillar")
				if pl:
					pl.material_override.albedo_color.a = 0.5 * (1.0 - p)
					pl.scale = Vector3(1, min(1.0, p * 3), 1)
			_:
				n.position = to3(f.position, f.h * S)
				var stn = n.get_node_or_null("star")
				if stn:
					stn.frame = mini(3, int(p * 4.0))
				var pl2 = n.get_node_or_null("pillar")
				if pl2:
					pl2.material_override.albedo_color.a = 0.35 * (1.0 - p)
				var l2 = n.get_node_or_null("light")
				if l2:
					l2.light_energy = 1.5 * (1.0 - p)
	for k in fx_reps.keys():
		if not seen.has(k):
			var n2: Node3D = fx_reps[k]
			fx_reps.erase(k)
			if is_instance_valid(n2):
				# Partikel noch ausklingen lassen
				for c in n2.get_children():
					if c is MeshInstance3D or c is OmniLight3D or c is Sprite3D:
						c.visible = false
					elif c is CPUParticles3D and not c.one_shot:
						c.emitting = false  # sonst sprüht der Schweif eines Geschosses am Einschlag weiter
				get_tree().create_timer(1.2).timeout.connect(func():
					if is_instance_valid(n2):
						n2.queue_free())


# ================================================================== Dorfleben
## Rein optische Bewohner und Tiere (lokal, ohne Spiel-Logik): Dorfbewohner laufen zwischen
## Wegen, Hühner picken, Schmetterlinge flattern über Wiesen.
var life: Array = []
const VILLAGERS := [["npc_shop", Color(0.3, 0.2, 0.15)], ["npc_guide", Color(0.95, 0.85, 0.5)], ["merchant", Color(0.45, 0.28, 0.16)],
	["acolyte", Color(0.85, 0.85, 0.9)], ["archer", Color(0.75, 0.38, 0.2)], ["npc_smith", Color(0.2, 0.18, 0.2)],
	["thief", Color(0.15, 0.12, 0.14)], ["npc_elder", Color(0.92, 0.92, 0.95)]]


func _walkable(gen: MapGen, x: float, z: float) -> bool:
	var tx = int(floor(x))
	var ty = int(floor(z))
	return gen.inb(tx, ty) and not gen.is_solid(tx, ty)


func _line_free(gen: MapGen, a: Vector3, b: Vector3) -> bool:
	var n = int(a.distance_to(b) * 3.0) + 1
	for i in n + 1:
		var p = a.lerp(b, float(i) / n)
		if not _walkable(gen, p.x, p.z):
			return false
	return true


func _life_sprite(tex: Texture2D, hf: int, vf: int, foot: float, px: float) -> Sprite3D:
	var s = _sprite(tex, hf, vf, foot)
	s.pixel_size = px
	map_root.add_child(s)
	return s


func _spawn_life(gen: MapGen) -> void:
	life.clear()
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(world.map_id) + 99
	var paths: Array = []
	var grass: Array = []
	for y in range(2, gen.h - 2):
		for x in range(2, gen.w - 2):
			if gen.is_solid(x, y):
				continue
			var t = gen.get_t(x, y)
			if t in [MapGen.T.COBBLE, MapGen.T.DIRT]:
				paths.append(Vector3(x + 0.5, 0, y + 0.5))
			elif t in [MapGen.T.GRASS0, MapGen.T.GRASS1, MapGen.T.FLOWERS, MapGen.T.DARKGRASS]:
				grass.append(Vector3(x + 0.5, 0, y + 0.5))
	if map_kind == "town" and not paths.is_empty():
		for i in 7:
			var v = VILLAGERS[i % VILLAGERS.size()]
			var tex = Chars.sheet(v[0], v[1])
			var spr = _life_sprite(tex, Chars.COLS, Chars.ROWS, float(Chars.FH - Chars.FOOT), CHAR_PIX)
			var sh = _shadow_blob(0.36)
			map_root.add_child(sh)
			var p0: Vector3 = paths[rng.randi() % paths.size()]
			life.append({"kind": "walker", "spr": spr, "sh": sh, "pos": p0, "tgt": p0, "wait": rng.randf_range(0.0, 3.0), "t": rng.randf() * 5, "face": 0, "pool": paths})
		var ch = load("res://assets/critters/chicken.png")
		for i in 6:
			var c0: Vector3 = (grass if not grass.is_empty() else paths)[rng.randi() % (grass.size() if not grass.is_empty() else paths.size())]
			var spr2 = _life_sprite(ch, 4, 1, 1.0, CHAR_PIX)
			life.append({"kind": "chicken", "spr": spr2, "pos": c0, "tgt": c0, "wait": rng.randf_range(0.0, 2.0), "t": rng.randf() * 5, "home": c0})
	if map_kind in ["town", "field", "forest"] and not grass.is_empty():
		var names = ["bfly_yellow", "bfly_blue", "bfly_pink", "bfly_white"]
		for i in (8 if map_kind != "forest" else 5):
			var b0: Vector3 = grass[rng.randi() % grass.size()]
			var spr3 = _life_sprite(load("res://assets/critters/%s.png" % names[i % 4]), 2, 1, 0.0, CHAR_PIX)
			life.append({"kind": "bfly", "spr": spr3, "pos": b0 + Vector3(0, 0.8, 0), "home": b0, "t": rng.randf() * 10, "seed": rng.randf() * 10})


func _life_face(v: Vector3) -> int:
	if abs(v.z) > abs(v.x):
		return 0 if v.z > 0 else 2
	return 1 if v.x < 0 else 3


func _update_life(delta: float) -> void:
	var gen: MapGen = world.gen
	for L in life:
		L.t += delta
		var spr: Sprite3D = L.spr
		if not is_instance_valid(spr):
			continue
		match L.kind:
			"walker":
				if L.wait > 0:
					L.wait -= delta
					var sd = _screen_dir(L.face)
					spr.frame = sd[0] * Chars.COLS + int(L.t / 0.55) % 2
					spr.flip_h = sd[1]
					if L.wait <= 0:
						for k in 8:
							var cand: Vector3 = L.pool[randi() % L.pool.size()]
							if cand.distance_to(L.pos) < 9.0 and cand.distance_to(L.pos) > 2.0 and _line_free(gen, L.pos, cand):
								L.tgt = cand
								break
				else:
					var d: Vector3 = L.tgt - L.pos
					if d.length() < 0.05:
						L.wait = randf_range(1.5, 5.0)
					else:
						var stp = d.normalized() * min(d.length(), 1.15 * delta)
						L.pos += stp
						L.face = _life_face(d)
						var sd2 = _screen_dir(L.face)
						spr.frame = sd2[0] * Chars.COLS + 2 + int(L.t * 10.0) % 6
						spr.flip_h = sd2[1]
				spr.position = L.pos
				L.sh.position = L.pos + Vector3(0, 0.02, 0)
				spr.modulate = sprite_light
			"chicken":
				if L.wait > 0:
					L.wait -= delta
					spr.frame = 2 if fmod(L.t, 1.2) < 0.3 else 0
					if L.wait <= 0:
						var c = L.home + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
						if _line_free(gen, L.pos, c):
							L.tgt = c
				else:
					var d2: Vector3 = L.tgt - L.pos
					if d2.length() < 0.05:
						L.wait = randf_range(0.8, 3.0)
					else:
						L.pos += d2.normalized() * min(d2.length(), 0.9 * delta)
						spr.frame = 1 + int(L.t * 8.0) % 2 * 2
						var sr = d2.dot(cam.global_transform.basis.x)
						spr.flip_h = sr > 0
				spr.position = L.pos
				spr.modulate = sprite_light
			"bfly":
				var sdd: float = L.seed
				var p = L.home + Vector3(sin(L.t * 0.37 + sdd) * 2.2 + sin(L.t * 1.3) * 0.4, 0.7 + sin(L.t * 2.1 + sdd) * 0.25, cos(L.t * 0.29 + sdd) * 2.2)
				spr.position = p
				spr.frame = int(L.t * 9.0 + sdd) % 2


# ================================================================== Pixelart-Renderer
## Die 3D-Welt wird in niedriger Auflösung gerendert (1 Bildpunkt = 1 Sprite-Pixel) und mit
## ganzzahligem Faktor ohne Glättung hochskaliert. Die Kamera rastet auf das Pixelraster ein,
## der Rest wird über eine Verschiebung des Bildes ausgeglichen (kein Flimmern beim Scrollen).
const UPP := 0.028  # Welteinheiten pro Bildpunkt (= Pixelgröße der Figuren)
var pix_k := 3
var lr_vp: SubViewport
var lr_cam: Camera3D
var lr_rect: TextureRect
var zoom_acc := 0.0


func _setup_pixel_render() -> void:
	var layer = CanvasLayer.new()
	layer.layer = -5
	add_child(layer)
	lr_vp = SubViewport.new()
	lr_vp.world_3d = get_viewport().find_world_3d()
	lr_vp.msaa_3d = Viewport.MSAA_DISABLED
	lr_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	layer.add_child(lr_vp)
	lr_cam = Camera3D.new()
	lr_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	lr_cam.near = 0.5
	lr_cam.far = 160.0
	lr_vp.add_child(lr_cam)
	lr_cam.current = true
	lr_rect = TextureRect.new()
	lr_rect.texture = lr_vp.get_texture()
	lr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lr_rect.stretch_mode = TextureRect.STRETCH_SCALE
	# Wichtig: sonst wird das Bild beim Herauszoomen auf seine Pixelgröße festgehalten (Versatz!)
	lr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lr_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(lr_rect)
	cam.current = false
	get_viewport().size_changed.connect(_resize_pixel_render)
	var wh = float(get_window().size.y)
	pix_k = clampi(int(round(wh / 450.0)), 1, 8)
	_resize_pixel_render()


func _win() -> Vector2:
	return Vector2(get_window().size)


func _resize_pixel_render() -> void:
	var w = _win()
	pix_k = clampi(pix_k, _k_min(), _k_max())
	lr_vp.size = Vector2i(int(ceil(w.x / pix_k)) + 2, int(ceil(w.y / pix_k)) + 2)
	cam.size = (w.y / pix_k) * UPP
	lr_cam.size = lr_vp.size.y * UPP


func _k_min() -> int:
	return max(1, int(ceil(_win().y / 640.0)))


func _k_max() -> int:
	return max(_k_min(), int(floor(_win().y / 200.0)))


func _sync_pixel_cam() -> void:
	var b = cam.global_transform.basis
	var p = cam.global_position
	var pr = p.dot(b.x)
	var pu = p.dot(b.y)
	var dr = round(pr / UPP) * UPP - pr
	var du = round(pu / UPP) * UPP - pu
	lr_cam.global_transform = Transform3D(b, p + b.x * dr + b.y * du)
	# Bild in Fensterpixeln verschieben, dann in Canvas-Einheiten umrechnen
	var w = _win()
	var vis = get_viewport().get_visible_rect().size
	var sc = vis / w
	var off = Vector2(-pix_k, -pix_k) + Vector2(dr, -du) / UPP * pix_k
	lr_rect.position = off * sc
	lr_rect.size = Vector2(lr_vp.size) * pix_k * sc


# ================================================================== Kamera & Eingabe
func _process(delta: float) -> void:
	if world == null or world.player == null or map_root == null:
		return
	_perf_watch(delta)
	var tp = to3(world.player.position)
	focus = focus.lerp(tp, min(1.0, delta * 8.0))
	rig.position = focus
	if shake > 0.001:
		shake = max(0.0, shake - delta * 2.5)
		if Settings.screen_shake:
			rig.position += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * shake * 0.6
	yaw = lerp_angle_deg(yaw, target_yaw, min(1.0, delta * 10.0))
	dist = lerp(dist, target_dist, min(1.0, delta * 10.0))
	var yr = deg_to_rad(yaw)
	var pr = deg_to_rad(pitch)
	cam.position = Vector3(sin(yr) * cos(pr), sin(pr), cos(yr) * cos(pr)) * dist + Vector3(0, 0.6, 0)
	cam.look_at(rig.global_position + Vector3(0, 0.6, 0), Vector3.UP)
	_sync_pixel_cam()
	torch.position = tp + Vector3(0, 1.6, 0.3)
	if ambient_fx:
		ambient_fx.position = tp + Vector3(0, 1.2, 0)
	if fall_fx and is_instance_valid(fall_fx):
		fall_fx.position = tp + Vector3(-3, 5.0, -2)
	if rays and is_instance_valid(rays):
		rays.position = Vector3(round(tp.x / 24.0) * 24.0, 0, round(tp.z / 18.0) * 18.0)
		var tt := Time.get_ticks_msec() / 1000.0
		for r in rays.get_children():
			r.material_override.albedo_color.a = 0.28 + 0.22 * sin(tt * 0.4 + float(r.get_meta("ph")))
	_sync_entities()
	_sync_fx()
	_update_life(delta)
	# Zielring
	var t = world.player.target
	target_ring.visible = t != null and is_instance_valid(t) and not t.dead
	if target_ring.visible:
		var rr: float = clamp(t.size_px.x * PIX * 0.55, 0.35, 2.0) if t is Monster else 0.45
		target_ring.position = to3(t.position, 0.04)
		target_ring.scale = Vector3(rr * 2, 0.15, rr * 2)
	var hv = world.hovered
	hover_ring.visible = hv != null and is_instance_valid(hv) and not hv.dead and hv != t
	if hover_ring.visible:
		var hr: float = clamp(hv.size_px.x * PIX * 0.55, 0.35, 2.0)
		hover_ring.position = to3(hv.position, 0.04)
		hover_ring.scale = Vector3(hr * 2, 0.15, hr * 2)
	overlay.queue_redraw()


static func lerp_angle_deg(a: float, b: float, t: float) -> float:
	return rad_to_deg(lerp_angle(deg_to_rad(a), deg_to_rad(b), t))


func rotate_cam(deg: float) -> void:
	target_yaw += deg


func zoom_cam(f: float) -> void:
	## Zoom in ganzen Pixelstufen (bleibt pixelgenau)
	zoom_acc += log(f)
	if abs(zoom_acc) < 0.09:
		return
	var nk = pix_k + (1 if zoom_acc < 0 else -1)
	zoom_acc = 0.0
	if nk >= _k_min() and nk <= _k_max() and nk != pix_k:
		pix_k = nk
		_resize_pixel_render()


func reset_cam() -> void:
	target_yaw = 0.0
	target_dist = 30.0
	pix_k = clampi(int(round(_win().y / 450.0)), _k_min(), _k_max())
	_resize_pixel_render()
	pitch = 52.0


func ground_point(sp: Vector2):
	var o = cam.project_ray_origin(sp)
	var d = cam.project_ray_normal(sp)
	if abs(d.y) < 0.0001:
		return null
	var t = -o.y / d.y
	if t < 0:
		return null
	var p = o + d * t
	return Vector2(p.x / S, p.z / S)


func pick(sp: Vector2) -> Dictionary:
	## Was liegt unter dem Bildschirmpunkt? Sprites werden über ihre projizierte Fläche getroffen.
	var res = {"mob": null, "npc": null, "item": null, "self": false, "player": null}
	var best_d = INF
	for n in world.mobs:
		if n.dead:
			continue
		var r = _screen_rect(n.position, n.size_px.y * PIX, max(0.5, n.size_px.x * PIX))
		if r.grow(6).has_point(sp):
			var d = cam.global_position.distance_to(to3(n.position))
			if d < best_d:
				best_d = d
				res.mob = n
	for n in world.npcs:
		if _screen_rect(n.position, 1.75, 0.75).has_point(sp):
			res.npc = n
	for it in world.items:
		if is_instance_valid(it) and _screen_rect(it.position, 0.6, 0.6).grow(8).has_point(sp):
			res.item = it
	res.self = _screen_rect(world.player.position, 1.75, 0.85).has_point(sp)
	var best_p := INF
	for r in world.mp.remotes.values():
		if not is_instance_valid(r):
			continue
		var rr := _screen_rect(r.position, 1.75, 0.85)
		# Verkaufsstand-Schild über dem Kopf ist ebenfalls anklickbar
		if str(r.info.get("shop", "")) != "":
			rr = rr.merge(Rect2(rr.position + Vector2(-40, -44), Vector2(rr.size.x + 80, 40)))
		if rr.has_point(sp):
			var dd = cam.global_position.distance_to(to3(r.position))
			if dd < best_p:
				best_p = dd
				res.player = r
	return res


func _shop_sign(f: Font, p: Vector2, text: String) -> void:
	## Ladenschild wie die RO-Verkaufsstände: Holzschild mit Goldrand über dem Kopf
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 34
	var r := Rect2(p + Vector2(-w / 2, -30), Vector2(w, 24))
	overlay.draw_rect(r.grow(2), Color(0.25, 0.15, 0.08, 0.95))
	overlay.draw_rect(r, Color(0.62, 0.42, 0.22, 0.97))
	overlay.draw_rect(r, Color(1, 0.82, 0.35), false, 1.5)
	overlay.draw_circle(r.position + Vector2(12, 12), 6, Color(1, 0.82, 0.3))
	overlay.draw_circle(r.position + Vector2(12, 12), 3.5, Color(0.85, 0.62, 0.15))
	overlay.draw_string_outline(f, r.position + Vector2(24, 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0.2, 0.1, 0.03))
	overlay.draw_string(f, r.position + Vector2(24, 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.95, 0.8))


func _screen_rect(p: Vector2, height: float, width: float) -> Rect2:
	var base = to3(p)
	if cam.is_position_behind(base):
		return Rect2()
	var b = cam.unproject_position(base)
	var t = cam.unproject_position(base + Vector3(0, height, 0))
	var right = cam.global_transform.basis.x * width * 0.5
	var sx = cam.unproject_position(base + right)
	var hw: float = abs(sx.x - b.x)
	return Rect2(Vector2(b.x - hw, t.y), Vector2(hw * 2, b.y - t.y))


func _unhandled_input(ev: InputEvent) -> void:
	if world == null or world.player == null:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			touches[ev.index] = ev.position
		else:
			touches.erase(ev.index)
		pinch_d = 0.0
		return
	if ev is InputEventScreenDrag and touches.size() >= 2:
		touches[ev.index] = ev.position
		var keys = touches.keys()
		var a: Vector2 = touches[keys[0]]
		var b: Vector2 = touches[keys[1]]
		var d = a.distance_to(b)
		if pinch_d > 0.0:
			zoom_cam(pinch_d / max(1.0, d))
		pinch_d = d
		rotate_cam(-ev.relative.x * 0.25)
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			zoom_cam(0.9)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			zoom_cam(1.1)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_LEFT and ev.pressed:
			rotate_cam(-8.0 * max(ev.factor, 1.0))
		elif ev.button_index == MOUSE_BUTTON_WHEEL_RIGHT and ev.pressed:
			rotate_cam(8.0 * max(ev.factor, 1.0))
		elif ev.button_index == MOUSE_BUTTON_RIGHT or ev.button_index == MOUSE_BUTTON_MIDDLE or (ev.button_index == MOUSE_BUTTON_LEFT and ev.ctrl_pressed):
			# Wie in Ragnarok: rechte Maustaste halten und ziehen dreht die Kamera,
			# Doppelklick rechts setzt sie zurück. (Mac: Ctrl+Klick zählt als Rechtsklick)
			get_viewport().set_input_as_handled()
			if ev.pressed:
				dragging = true
				drag_moved = 0.0
				if ev.double_click:
					reset_cam()
			else:
				dragging = false
				if drag_moved < 6.0 and ev.button_index == MOUSE_BUTTON_RIGHT:
					world.cancel_targeting()
		elif ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			if touches.size() >= 2:
				return
			get_viewport().set_input_as_handled()
			var gp = ground_point(ev.position)
			var pk = pick(ev.position)
			if gp == null:
				return
			world.click_at(gp, pk.mob, pk.npc, pk.item, pk.self, pk.player)
	elif ev is InputEventPanGesture:
		# Trackpad: zwei Finger seitlich wischen dreht, hoch/runter zoomt
		if abs(ev.delta.x) > abs(ev.delta.y):
			rotate_cam(ev.delta.x * 6.0)
		else:
			zoom_cam(1.0 + ev.delta.y * 0.05)
		get_viewport().set_input_as_handled()
	elif ev is InputEventMagnifyGesture:
		zoom_cam(1.0 / max(0.01, ev.factor))
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion:
		if dragging and not (ev.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_LEFT)):
			dragging = false
		if dragging:
			drag_moved += abs(ev.relative.x) + abs(ev.relative.y)
			target_yaw -= ev.relative.x * 0.4
			if ev.shift_pressed:
				pitch = clamp(pitch - ev.relative.y * 0.25, 30.0, 75.0)
			get_viewport().set_input_as_handled()
		else:
			var pk2 = pick(ev.position)
			if pk2.mob != world.hovered:
				if world.hovered and is_instance_valid(world.hovered):
					world.hovered.hovered = false
				world.hovered = pk2.mob
				if pk2.mob:
					pk2.mob.hovered = true
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if get_viewport().gui_get_focus_owner() is LineEdit:
			return
		if ev.alt_pressed and ev.keycode >= KEY_0 and ev.keycode <= KEY_9:
			var n = (ev.keycode - KEY_1) if ev.keycode != KEY_0 else 9
			world.mp.say(Player.EMOTE_KEYS[n], "local")
			get_viewport().set_input_as_handled()
			return
		match ev.keycode:
			KEY_COMMA, KEY_PAGEUP: rotate_cam(-45)
			KEY_PERIOD, KEY_PAGEDOWN: rotate_cam(45)
			KEY_PLUS, KEY_KP_ADD: zoom_cam(0.85)
			KEY_MINUS, KEY_KP_SUBTRACT: zoom_cam(1.15)
			KEY_HOME: reset_cam()


# ================================================================== Overlay (Namen, Balken, Zahlen, Blasen)
func _proj(p: Vector2, h_units: float):
	var w = to3(p, h_units)
	if cam.is_position_behind(w):
		return null
	return cam.unproject_position(w)


func _text(f: Font, pos: Vector2, s: String, size: int, col: Color, outline: Color = Color(0.04, 0.03, 0.08)) -> void:
	s = Tr.t(s)
	var wdt = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p = pos - Vector2(wdt / 2, 0)
	overlay.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, outline)
	overlay.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


var emote_tex = {}


func _emote_tex(n: String) -> Texture2D:
	if not emote_tex.has(n):
		var p = "res://assets/emotes/%s.png" % n
		emote_tex[n] = load(p) if ResourceLoader.exists(p) else null
	return emote_tex[n]


func _bubble(f: Font, pos: Vector2, s: String) -> void:
	var lines = s.split("\n")
	var wdt = 0.0
	for l in lines:
		wdt = max(wdt, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	wdt = min(wdt, 220)
	var hgt = 16.0 * lines.size()
	var r = Rect2(pos - Vector2(wdt / 2 + 7, hgt + 10), Vector2(wdt + 14, hgt + 6))
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.95)
	sb.border_color = Color(0.3, 0.35, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	overlay.draw_style_box(sb, r)
	overlay.draw_colored_polygon(PackedVector2Array([pos + Vector2(-5, -5), pos + Vector2(5, -5), pos + Vector2(0, 2)]), Color(1, 1, 1, 0.95))
	for i in lines.size():
		overlay.draw_string(f, r.position + Vector2(7, 15 + i * 16), lines[i], HORIZONTAL_ALIGNMENT_LEFT, wdt, 12, Color(0.1, 0.1, 0.2))


func _bar(pos: Vector2, w: float, pct: float, col: Color) -> void:
	overlay.draw_rect(Rect2(pos - Vector2(w / 2 + 1, 1), Vector2(w + 2, 6)), Color(0.08, 0.08, 0.12, 0.9))
	overlay.draw_rect(Rect2(pos - Vector2(w / 2, 0), Vector2(w * clamp(pct, 0, 1), 4)), col)


func _draw_overlay() -> void:
	if world == null or world.player == null:
		return
	var f = ThemeDB.fallback_font
	var pl: Player = world.player
	# Portale
	for p in world.portals:
		var sp = _proj(Actor.tile_center(Vector2i(p.tx, p.ty)), 1.8)
		if sp:
			_text(f, sp, "» " + DB.MAPS[p.to].name, 12, Color(1, 0.92, 0.7))
	# NPCs
	for n in world.npcs:
		var sp2 = _proj(n.position, 2.3)
		if sp2:
			_text(f, sp2, n.display_name(), 12, Color(0.6, 1, 0.7))
	# Monster
	for m in world.mobs:
		if m.dead:
			continue
		var top: float = m.size_px.y * PIX
		if m.hp < m.d.hp or m.hovered:
			var bp = _proj(m.position, -0.05)
			if bp:
				_bar(bp + Vector2(0, 8), 40, float(m.hp) / m.d.hp, Color(0.92, 0.25, 0.25) if not m.d.get("mvp", false) else Color(1, 0.6, 0.1))
		if m.hovered or pl.target == m:
			var np = _proj(m.position, top + 0.15)
			if np:
				var nm: String = "%s (Lv %d)" % [m.d.name, m.d.lv]
				_text(f, np, nm, 12, Color(1, 0.85, 0.85) if m.d.aggro else Color(0.95, 0.95, 1))
		if m.has_status("stun"):
			var sp3 = _proj(m.position, top + 0.1)
			if sp3:
				for i in 3:
					var a = Time.get_ticks_msec() / 300.0 + i * TAU / 3
					overlay.draw_circle(sp3 + Vector2(cos(a) * 10, sin(a) * 3), 3, Color(1, 0.95, 0.4))
		if not m.casting.is_empty():
			# Zauberbalken über dem Monster (wie in RO)
			var cp = _proj(m.position, top + 0.5)
			if cp:
				var pct: float = clamp(float(m.casting.t) / max(0.01, float(m.casting.total)), 0.0, 1.0)
				_text(f, cp + Vector2(0, -8), str(m.casting.sk.get("name", "")), 11, Color(1, 0.85, 0.5))
				_bar(cp + Vector2(0, -2), 44, pct, Color(1, 0.6, 0.25))
		if not m.status.is_empty():
			var tags: Array = []
			for st in [["sleep", "Zz", Color(0.75, 0.8, 1)], ["poison", "Gift", Color(0.8, 0.5, 1)], ["blind", "Blind", Color(0.75, 0.75, 0.8)],
					["curse", "Fluch", Color(1, 0.5, 0.7)], ["silence", "Stille", Color(0.6, 0.9, 1)], ["freeze", "Frost", Color(0.6, 0.9, 1)],
					["rage", "Wut", Color(1, 0.4, 0.35)], ["guard", "Panzer", Color(0.7, 0.85, 1)], ["stripw", "Waffenlos", Color(1, 0.9, 0.5)],
					["stripa", "Rüstungslos", Color(1, 0.9, 0.5)]]:
				if m.has_status(st[0]):
					tags.append(st)
			if not tags.is_empty():
				var sp4 = _proj(m.position, top + 0.32)
				if sp4:
					var x0: float = sp4.x - tags.size() * 18.0
					for tg in tags:
						_text(f, Vector2(x0 + 18.0, sp4.y), tg[1], 11, tg[2])
						x0 += 36.0
	# Haustiere: Name, Sprechblase, Emote
	for n in world.entities.get_children():
		if not (n is Pet) or n.is_queued_for_deletion():
			continue
		var pb = _proj(n.position, -0.1)
		if pb:
			_text(f, pb + Vector2(0, 14), n.pet_name, 11, Color(1, 0.9, 0.65))
		var ptop: float = n.size_px.y * PIX + 0.2
		var ph = _proj(n.position, ptop)
		if ph and n.talk_t > 0.0:
			_bubble(f, ph, n.talk_text)
		elif ph and n.emote_t > 0.0:
			var et2: Texture2D = _emote_tex(n.emote)
			if et2:
				var bob2 = sin(Time.get_ticks_msec() / 150.0) * 2.0
				overlay.draw_texture_rect(et2, Rect2(ph + Vector2(-20, -40 + bob2), Vector2(40, 37)), false)
	# Spieler + andere Spieler
	var chars: Array = [pl]
	for r in world.mp.remotes.values():
		if is_instance_valid(r):
			chars.append(r)
	for c in chars:
		var base = _proj(c.position, -0.1)
		if base == null:
			continue
		var nm2: String = Game.P.name if c == pl else str(c.name_label.text)
		var foe: bool = c != pl and world.duel.is_foe(c)
		_text(f, base + Vector2(0, 16), nm2.split("\n")[0], 12, Color.WHITE if c == pl else (Color(1, 0.45, 0.4) if foe else (Color(0.6, 1, 0.75) if c.in_party else Color(0.85, 0.9, 1))))
		if c != pl and c.name_label.text.contains("\n"):
			_text(f, base + Vector2(0, 30), nm2.split("\n")[1], 11, Color(0.8, 0.8, 1))
		if c == pl:
			_bar(base + Vector2(0, 22), 40, float(Game.P.hp) / max(1, Game.D.maxhp), Color(0.3, 0.85, 0.35))
			_bar(base + Vector2(0, 28), 40, float(Game.P.sp) / max(1, Game.D.maxsp), Color(0.35, 0.55, 0.95))
		elif c.in_party or foe:
			_bar(base + Vector2(0, 22), 40, float(c.hp) / max(1, c.maxhp), Color(0.92, 0.3, 0.3) if foe else Color(0.3, 0.85, 0.35))
		var shop_t: String = str(world.trade.vend.get("title", "")) if c == pl else str(c.info.get("shop", ""))
		if shop_t != "":
			var sp5 = _proj(c.position, 2.3)
			if sp5:
				_shop_sign(f, sp5, shop_t)
		var head = _proj(c.position, 2.1)
		if head and c.bubble.visible:
			_bubble(f, head, c.bubble_lbl.text)
		if head and c.emote_t > 0.0:
			c.emote_t -= get_process_delta_time()
			var et: Texture2D = _emote_tex(c.emote)
			if et:
				var bob = sin(Time.get_ticks_msec() / 150.0) * 2.0
				var sz = Vector2(52, 48)
				overlay.draw_texture_rect(et, Rect2(head + Vector2(-sz.x / 2 + 14, -sz.y - 6 + bob), sz), false)
	# Zauberleiste
	if not pl.casting.is_empty():
		var hp2 = _proj(pl.position, 2.25)
		if hp2:
			var pct: float = clamp(pl.casting.t / max(0.01, pl.casting.total), 0, 1)
			overlay.draw_rect(Rect2(hp2 + Vector2(-30, -4), Vector2(60, 8)), Color(0.08, 0.08, 0.12, 0.9))
			overlay.draw_rect(Rect2(hp2 + Vector2(-29, -3), Vector2(58 * pct, 6)), Color(0.45, 0.8, 1.0))
	# Schadenszahlen und Texte
	for fx in world.fx_layer.get_children():
		if fx is FX and fx.kind == "text" and not fx.is_queued_for_deletion():
			var start: Vector2 = fx.get_meta("start", fx.position)
			if not fx.has_meta("start"):
				fx.set_meta("start", fx.position)
				start = fx.position
			var sp4 = _proj(start, fx.h * PIX * 0.9)
			if sp4 == null:
				continue
			var off: Vector2 = fx.position - start
			var p: float = fx.t / fx.life
			var a2 = 1.0 if p < 0.6 else 1.0 - (p - 0.6) / 0.4
			var size = int(17 * fx.size)
			var col: Color = fx.color
			col.a = a2
			_text(f, sp4 + off, fx.text, size, col, Color(0.04, 0.03, 0.08, a2))


# ================================================================== Handwagen
var carts := {}  # Besitzer-ID -> {n: Node3D, p: Vector2}


func _sync_carts() -> void:
	var owners: Array = []
	if bool(Game.P.get("has_cart", false)):
		owners.append(world.player)
	for r in world.mp.remotes.values():
		if is_instance_valid(r) and int(r.info.get("cart", 0)) == 1:
			owners.append(r)
	var seen := {}
	for o in owners:
		var id = o.get_instance_id()
		seen[id] = true
		if not carts.has(id):
			var node: Node3D = props.build("pushcart", 7)
			add_child(node)
			node.scale = Vector3.ONE * 1.1
			carts[id] = {"n": node, "p": o.position + Vector2(-26, 0)}
		var c: Dictionary = carts[id]
		# Wagen hängt an einer "Deichsel" von 26 px hinter dem Besitzer
		var d: Vector2 = o.position - c.p
		if d.length() > 26.0:
			c.p = o.position - d.normalized() * 26.0
		if d.length() > 200.0:
			c.p = o.position + Vector2(-26, 0)
		var dir: Vector2 = (o.position - c.p)
		var node2: Node3D = c.n
		node2.position = to3(c.p)
		if dir.length() > 2.0:
			node2.rotation.y = lerp_angle(node2.rotation.y, atan2(-dir.y, dir.x), 0.3)
	for k in carts.keys():
		if not seen.has(k):
			if is_instance_valid(carts[k].n):
				carts[k].n.queue_free()
			carts.erase(k)


# ================================================================== Peco & Falke
var peco_back_tex: Texture2D
var peco_front_tex: Texture2D
var falcon_tex: Texture2D
const PECO_FW := 120
const PECO_FH := 112
const PECO_GROUND := 106
const PECO_SEAT := [Vector2(60, 50), Vector2(66, 47), Vector2(60, 50)]
var falcon_dives: Array = []  # {from_n, to: Vector2, t}


func _is_riding(n) -> bool:
	if n is Player:
		return Game.riding()
	if n is RemotePlayer:
		return int(n.info.get("ride", 0)) == 1
	return false


func _has_falcon(n) -> bool:
	if n is Player:
		return Game.P.job in ["hunter", "sniper"] and Game.skill_lv("hu_falcon") > 0
	if n is RemotePlayer:
		return int(n.info.get("falcon", 0)) == 1
	return false


func _update_mount(r: Dictionary, n, riding: bool, sd: Array) -> void:
	if not r.has("base_off"):
		r.base_off = r.spr.offset
	if not riding:
		if r.has("mb"):
			r.mb.queue_free()
			r.mf.queue_free()
			r.erase("mb")
			r.erase("mf")
			r.spr.offset = r.base_off
			r.spr.material_override.set_shader_parameter("depth_bias", 0.7)
		return
	if not r.has("mb"):
		if peco_back_tex == null:
			peco_back_tex = load("res://assets/mounts/peco_back.png")
			peco_front_tex = load("res://assets/mounts/peco_front.png")
		r.mb = _sprite(peco_back_tex, 6, 3, float(PECO_FH - PECO_GROUND))
		r.mf = _sprite(peco_front_tex, 6, 3, float(PECO_FH - PECO_GROUND))
		for sp in [r.mb, r.mf]:
			sp.pixel_size = CHAR_PIX
			r.n.add_child(sp)
		# Reihenfolge: Peco-Körper hinter dem Reiter, Hals/Kopf davor
		r.mb.material_override.set_shader_parameter("depth_bias", 0.62)
		r.spr.material_override.set_shader_parameter("depth_bias", 0.7)
		r.mf.material_override.set_shader_parameter("depth_bias", 0.78)
	var row: int = sd[0]
	var moving: bool = n.moving if "moving" in n else false
	var f: int = (2 + int(Time.get_ticks_msec() / 110) % 4) if moving else int(Time.get_ticks_msec() / 500) % 2
	for sp in [r.mb, r.mf]:
		sp.frame = row * 6 + f
		sp.flip_h = sd[1]
		sp.modulate = r.spr.modulate
	var seat: Vector2 = PECO_SEAT[row]
	var dx: float = (seat.x - PECO_FW / 2.0) * (-1.0 if sd[1] else 1.0)
	var bob := 1.0 if (moving and f % 2 == 1) else 0.0
	# Neue Figuren sind kleiner gezeichnet: höher setzen, damit sie nicht hinter dem Hals verschwinden
	var lift: float = [14.0, -2.0, -5.0][row] if n.view.set8 != "" else 0.0
	r.spr.offset = r.base_off + Vector2(dx, float(PECO_GROUND) - seat.y + 6.0 + lift - bob)


## Waffe einer Figur: eigenes Objekt hinter oder vor dem Körper, die Faust liegt über dem Griff
func _update_weapon(r: Dictionary, v: CharacterView, col: int) -> void:
	if v.rig == null:
		if r.has("wp"):
			for k in ["wp", "fist", "trail"]:
				r[k].queue_free()
				r.erase(k)
			r.erase("wtex")
		return
	if not r.has("wp"):
		r.wp = MeshInstance3D.new()
		r.wp.mesh = _wp_quad()
		r.wp.material_override = WeaponDraw.mat3d()
		r.fist = _sprite(v.fist.texture, v.fist.hframes, v.fist.vframes, 0.0)
		r.fist.pixel_size = CHAR_PIX
		r.trail = MeshInstance3D.new()
		r.trail.mesh = ImmediateMesh.new()
		r.trail.material_override = WeaponDraw.mat_trail()
		for sp in [r.wp, r.fist, r.trail]:
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sp.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
			r.n.add_child(sp)
	var m: ShaderMaterial = r.wp.material_override
	if r.get("wtex") != v.wpn_data.tex:
		r["wtex"] = v.wpn_data.tex
		WeaponDraw.set_weapon(m, v.wpn_data)
	if r.fist.texture != v.fist.texture:
		r.fist.frame = 0
		r.fist.hframes = v.fist.hframes
		r.fist.vframes = v.fist.vframes
		_set_sprite_tex(r.fist, v.fist.texture)
	v.place_weapon(int(r.d8), col)
	r.wp.visible = v.wpn.visible
	var shift: Vector2 = r.spr.offset - r.base_off
	var x: Transform2D = v.wpn_xf
	WeaponDraw.set_pose(m, x, v.rig, v.wpn_data)
	m.set_shader_parameter("center", Vector2(x.origin.x + shift.x, -x.origin.y + shift.y))
	m.set_shader_parameter("tint", r.spr.modulate)
	var base: float = 0.7
	m.set_shader_parameter("depth_bias", base + (0.02 if v.rig.front else -0.02))
	r.fist.visible = v.fist.visible
	r.fist.frame = v.fist.frame
	r.fist.flip_h = v.fist.flip_h
	r.fist.offset = Vector2(v.fist.position.x, -v.fist.position.y) + shift
	r.fist.modulate = r.spr.modulate
	r.fist.material_override.set_shader_parameter("depth_bias", base + 0.03)
	_draw_trail(r, v.rig.trail, shift, base + (0.015 if v.rig.front else -0.03), v.wpn_data.trail)


var wp_quad: ArrayMesh


func _wp_quad() -> ArrayMesh:
	if wp_quad == null:
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0)])
		ar[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		wp_quad = ArrayMesh.new()
		wp_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return wp_quad


## Schweif hinter der Klinge: weiche Sichel in der Farbe der Waffe, außen hell, verblasst in 0,12 s
func _draw_trail(r: Dictionary, tr: Array, shift: Vector2, bias: float, tint: Color) -> void:
	var im: ImmediateMesh = r.trail.mesh
	im.clear_surfaces()
	if tr.size() < 4:
		return
	r.trail.material_override.set_shader_parameter("depth_bias", bias)
	# Kurve glätten: Handbilder springen, der Schweif soll es nicht
	var pts: Array = []
	for i in tr.size():
		var a: Array = tr[maxi(0, i - 2)]
		var b: Array = tr[i]
		var c: Array = tr[mini(tr.size() - 1, i + 2)]
		pts.append([b[0], (a[1] + b[1] * 2.0 + c[1]) * 0.25, (a[2] + b[2] * 2.0 + c[2]) * 0.25])
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var q0: Array = pts[i]
		var q1: Array = pts[i + 1]
		var f0: float = clampf(1.0 - q0[0] / 0.12, 0.0, 1.0)
		var f1: float = clampf(1.0 - q1[0] / 0.12, 0.0, 1.0)
		var o0: Vector2 = q0[1] + shift * Vector2(1, -1)
		var o1: Vector2 = q1[1] + shift * Vector2(1, -1)
		var i0: Vector2 = o0.lerp(q0[2] + shift * Vector2(1, -1), 0.15 + 0.85 * f0)
		var i1: Vector2 = o1.lerp(q1[2] + shift * Vector2(1, -1), 0.15 + 0.85 * f1)
		var c0 := Color(tint, 0.95 * f0)
		var c1 := Color(tint, 0.95 * f1)
		var n0 := Color(tint, 0.12 * f0)
		for e in [[o0, c0], [o1, c1], [i1, n0], [o0, c0], [i1, n0], [i0, n0]]:
			im.surface_set_color(e[1])
			im.surface_add_vertex(Vector3(e[0].x, -e[0].y, 0) * CHAR_PIX)
	im.surface_end()


func _update_falcon(r: Dictionary, n, sd: Array) -> void:
	var has := _has_falcon(n)
	if not has:
		if r.has("falcon"):
			r.falcon.queue_free()
			r.erase("falcon")
		return
	if not r.has("falcon"):
		if falcon_tex == null:
			falcon_tex = load("res://assets/mounts/falcon.png")
		var fs := _sprite(falcon_tex, 2, 1, 0.0)
		fs.pixel_size = CHAR_PIX
		add_child(fs)
		r.falcon = fs
		r.falcon_dive = {}
	var fs2: Sprite3D = r.falcon
	var shoulder: Vector3 = r.n.position + Vector3(0, (84.0 if _is_riding(n) else 30.0) * CHAR_PIX + 1.75 * 0.0, 0)
	var side: float = -1.0 if sd[1] else 1.0
	var dive: Dictionary = r.falcon_dive
	if not dive.is_empty():
		dive.t += get_process_delta_time()
		var k: float = dive.t / 0.7
		if k >= 1.0:
			r.falcon_dive = {}
		else:
			var tgt: Vector3 = to3(dive.to) + Vector3(0, 0.5, 0)
			var p: float = sin(k * PI)
			fs2.position = shoulder.lerp(tgt, p) + Vector3(0, sin(k * PI) * 0.6, 0) + Vector3(0, 1.9, 0) * (1.0 - p)
			fs2.frame = int(Time.get_ticks_msec() / 60) % 2
			fs2.flip_h = tgt.x > shoulder.x
			return
	# Sitzt auf der Schulter (leicht wippend, ab und zu Flügelschlag)
	var tms := Time.get_ticks_msec()
	fs2.position = shoulder + Vector3(0, 1.9 + sin(tms / 400.0) * 0.02, 0)
	fs2.offset = Vector2(14.0 * side, 0)
	fs2.flip_h = sd[1]
	fs2.frame = 1 if (tms / 3000) % 4 != 0 else int(tms / 90) % 2
	fs2.modulate = r.spr.modulate


func falcon_dive_to(owner, pos: Vector2) -> void:
	for k in reps:
		var r: Dictionary = reps[k]
		if r.kind == "char" and r.has("falcon") and is_instance_valid(owner) and k == owner.get_instance_id():
			r.falcon_dive = {"to": pos, "t": 0.0}


# ================================================================== Gelände (organische Felsen)
const TR := 4  # Stützpunkte pro Kachel


func _terrain_mesh(gen: MapGen, wall_h: float) -> ArrayMesh:
	## Ein durchgehendes Höhenfeld statt Klötzen: Felswände wachsen mit runden Kanten und
	## unregelmäßigen Kuppen aus dem Boden, Gewässer liegen in weichen Mulden.
	var w: int = gen.w
	var h: int = gen.h
	var vw := w * TR + 1
	var vh := h * TR + 1
	var n := vw * vh
	var wallf := PackedFloat32Array()
	var waterf := PackedFloat32Array()
	wallf.resize(w * h)
	waterf.resize(w * h)
	for y in h:
		for x in w:
			var t = gen.tiles[y * w + x]
			wallf[y * w + x] = 1.0 if t == MapGen.T.ROCKWALL else 0.0
			waterf[y * w + x] = 1.0 if t == MapGen.T.WATER else 0.0
	var sample = func(f: PackedFloat32Array, fx: float, fy: float) -> float:
		var x0: int = int(floor(fx))
		var y0: int = int(floor(fy))
		var ax: float = fx - x0
		var ay: float = fy - y0
		var v := 0.0
		for oy in 2:
			for ox in 2:
				var cx: int = clamp(x0 + ox, 0, w - 1)
				var cy: int = clamp(y0 + oy, 0, h - 1)
				var wt: float = (ax if ox == 1 else 1.0 - ax) * (ay if oy == 1 else 1.0 - ay)
				v += f[cy * w + cx] * wt
		return v
	# Masken an den Stützpunkten (bilinear über Kachelmitten -> abgerundete Ecken)
	var inside := PackedByteArray()
	var inwater := PackedByteArray()
	inside.resize(n)
	inwater.resize(n)
	for vy in vh:
		for vx in vw:
			var fx: float = vx / float(TR) - 0.5
			var fy: float = vy / float(TR) - 0.5
			inside[vy * vw + vx] = 1 if sample.call(wallf, fx, fy) > 0.5 else 0
			inwater[vy * vw + vx] = 1 if sample.call(waterf, fx, fy) > 0.5 else 0
	var d_in := _chamfer(inside, vw, vh, 1)    # Abstand ins Felsinnere
	var d_out := _chamfer(inside, vw, vh, 0)   # Abstand vom Fels nach außen
	var d_wat := _chamfer(inwater, vw, vh, 1)  # Abstand ins Wasser
	var noise := FastNoiseLite.new()
	noise.seed = hash(world.map_id) + 77
	noise.frequency = 0.09
	var fine := FastNoiseLite.new()
	fine.seed = hash(world.map_id) + 78
	fine.frequency = 0.45
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(n)
	cols.resize(n)
	var hts := PackedFloat32Array()
	hts.resize(n)
	for vy in vh:
		for vx in vw:
			var i := vy * vw + vx
			var wx: float = vx / float(TR)
			var wz: float = vy / float(TR)
			var y := 0.0
			var din: float = d_in[i] / float(TR)
			if inside[i] == 1:
				# steile Flanke mit runder Oberkante, darauf unregelmäßige Kuppen
				var k: float = clamp(din / 0.9, 0.0, 1.0)
				var prof: float = 1.0 - pow(1.0 - k, 2.2)
				var top: float = noise.get_noise_2d(wx * 3.0, wz * 3.0) * 0.55 + fine.get_noise_2d(wx * 3.0, wz * 3.0) * 0.18
				y = wall_h * prof + max(0.0, top + 0.15) * clamp(din - 0.4, 0.0, 1.0) * wall_h * 0.5
			elif inwater[i] == 1:
				var dk: float = clamp(d_wat[i] / float(TR) / 1.2, 0.0, 1.0)
				y = -0.08 - 0.42 * dk * dk * (3.0 - 2.0 * dk)
			hts[i] = y
			verts[i] = Vector3(wx, y, wz)
			# Umgebungsverdeckung: Fuß der Felsen und Ufer dunkler
			var ao := 1.0
			var dout: float = d_out[i] / float(TR)
			if inside[i] == 0 and dout < 1.0:
				ao -= 0.32 * (1.0 - dout) * (1.0 - dout)
			if inwater[i] == 1:
				ao -= 0.2
			cols[i] = Color(ao, ao, ao)
	# Felsflanken leicht verbiegen (nur Stützpunkte im Fels), damit keine geraden Kanten bleiben
	for vy in vh:
		for vx in vw:
			var i := vy * vw + vx
			if inside[i] == 1 and hts[i] > 0.05 and hts[i] < wall_h * 0.97:
				var wx: float = vx / float(TR)
				var wz: float = vy / float(TR)
				var j: float = clamp(hts[i] / wall_h, 0.0, 1.0) * (1.0 - clamp(hts[i] / wall_h, 0.0, 1.0)) * 4.0
				verts[i] += Vector3(fine.get_noise_2d(wx * 5.0, wz * 5.0 + 100.0), 0.0, fine.get_noise_2d(wx * 5.0 + 50.0, wz * 5.0)) * 0.16 * j
	# Normalen aus dem Höhenfeld
	var nrm := PackedVector3Array()
	nrm.resize(n)
	for vy in vh:
		for vx in vw:
			var l: float = hts[vy * vw + max(vx - 1, 0)]
			var r: float = hts[vy * vw + min(vx + 1, vw - 1)]
			var u: float = hts[max(vy - 1, 0) * vw + vx]
			var d: float = hts[min(vy + 1, vh - 1) * vw + vx]
			nrm[vy * vw + vx] = Vector3((l - r) * TR * 0.5, 1.0, (u - d) * TR * 0.5).normalized()
	var idx := PackedInt32Array()
	idx.resize((vw - 1) * (vh - 1) * 6)
	var k2 := 0
	for vy in vh - 1:
		for vx in vw - 1:
			var a := vy * vw + vx
			var b := a + 1
			var c := a + vw + 1
			var d := a + vw
			# Diagonale entlang des geringeren Höhenunterschieds -> weichere Silhouetten
			if abs(hts[a] - hts[c]) <= abs(hts[b] - hts[d]):
				idx[k2] = a; idx[k2 + 1] = b; idx[k2 + 2] = c
				idx[k2 + 3] = a; idx[k2 + 4] = c; idx[k2 + 5] = d
			else:
				idx[k2] = a; idx[k2 + 1] = b; idx[k2 + 2] = d
				idx[k2 + 3] = b; idx[k2 + 4] = c; idx[k2 + 5] = d
			k2 += 6
	var uvs := PackedVector2Array()
	uvs.resize(n)
	var tans := PackedFloat32Array()
	tans.resize(n * 4)
	for i in n:
		uvs[i] = Vector2(verts[i].x, verts[i].z)
		tans[i * 4] = 1.0
		tans[i * 4 + 3] = 1.0
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TANGENT] = tans
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	t_hts = hts
	t_vw = vw
	t_vh = vh
	return mesh


var t_hts := PackedFloat32Array()
var t_vw := 0
var t_vh := 0


func terrain_h(x: float, z: float) -> float:
	## Geländehöhe (Welteinheiten) an einer Stelle – für Requisiten auf Felskuppen
	if t_vw == 0:
		return 0.0
	var fx: float = clamp(x * TR, 0.0, t_vw - 1.001)
	var fz: float = clamp(z * TR, 0.0, t_vh - 1.001)
	var x0 := int(fx)
	var z0 := int(fz)
	var ax := fx - x0
	var az := fz - z0
	var a := t_hts[z0 * t_vw + x0]
	var b := t_hts[z0 * t_vw + x0 + 1]
	var c := t_hts[(z0 + 1) * t_vw + x0]
	var d := t_hts[(z0 + 1) * t_vw + x0 + 1]
	return lerp(lerp(a, b, ax), lerp(c, d, ax), az)


static func _chamfer(mask: PackedByteArray, vw: int, vh: int, target: int) -> PackedFloat32Array:
	## Abstand (in Stützpunkten) jedes Punkts mit mask==target zum nächsten Punkt mit anderem Wert (3-4-Chamfer).
	var big := 1e6
	var d := PackedFloat32Array()
	d.resize(vw * vh)
	for i in vw * vh:
		d[i] = big if mask[i] == target else 0.0
	for y in vh:
		for x in vw:
			var i := y * vw + x
			if d[i] == 0.0:
				continue
			var v: float = d[i]
			if x > 0: v = min(v, d[i - 1] + 1.0)
			if y > 0:
				v = min(v, d[i - vw] + 1.0)
				if x > 0: v = min(v, d[i - vw - 1] + 1.414)
				if x < vw - 1: v = min(v, d[i - vw + 1] + 1.414)
			d[i] = v
	for y in range(vh - 1, -1, -1):
		for x in range(vw - 1, -1, -1):
			var i := y * vw + x
			if d[i] == 0.0:
				continue
			var v: float = d[i]
			if x < vw - 1: v = min(v, d[i + 1] + 1.0)
			if y < vh - 1:
				v = min(v, d[i + vw] + 1.0)
				if x < vw - 1: v = min(v, d[i + vw + 1] + 1.414)
				if x > 0: v = min(v, d[i + vw - 1] + 1.414)
			d[i] = v
	return d
