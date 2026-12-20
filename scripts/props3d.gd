class_name Props3D
extends RefCounted
## Prozedurale 3D-Modelle (Bäume, Häuser, Felsen, Kristalle …) mit gemeinsamen Materialien.

const TEX := "res://assets/tex3d/"
var mats = {}
var meshes = {}
var rng = RandomNumberGenerator.new()


func tex(name: String) -> Texture2D:
	return load(TEX + name + ".png")


func mat(name: String, tint: Color = Color.WHITE, triplanar: bool = true, scale: float = 1.0) -> StandardMaterial3D:
	var key = "%s|%s|%s|%s" % [name, tint, triplanar, scale]
	if mats.has(key):
		return mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_texture = tex(name)
	m.albedo_color = tint
	if ResourceLoader.exists(TEX + name + "_n.png"):
		m.normal_enabled = true
		m.normal_texture = tex(name + "_n")
		m.normal_scale = 0.8
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if triplanar:
		# Einheitliche Pixeldichte wie die Figuren (64 Texel = 64 Bildpunkte)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_triplanar_sharpness = 40.0
		m.uv1_scale = Vector3.ONE * 0.279 * (2.0 if scale >= 2.0 else 1.0)
	mats[key] = m
	return m


func color_mat(c: Color, rough: float = 0.8, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var key = "c|%s|%s|%s|%s" % [c, rough, emit, emit_e]
	if mats.has(key):
		return mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	mats[key] = m
	return m


func foliage_mat(name: String) -> ShaderMaterial:
	var key = "fol|" + name
	if mats.has(key):
		return mats[key]
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D ntex : hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform float clouds = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.6 + w.x * 0.7 + w.z * 0.5) * 0.045 + sin(TIME * 3.1 + w.z) * 0.015;
	VERTEX.x += sway * max(VERTEX.y, 0.0);
	VERTEX.z += sway * 0.6 * max(VERTEX.y, 0.0);
	wpos = w;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 b = abs(wnrm);
	vec3 c = b.y > b.x && b.y > b.z ? texture(tex, wpos.xz * 0.279).rgb : (b.x > b.z ? texture(tex, wpos.zy * 0.279).rgb : texture(tex, wpos.xy * 0.279).rgb);
	// Volumen: Unterseite und Inneres der Krone dunkler, Oberseite sonnig (in klaren Stufen)
	float up = wnrm.y * 0.5 + 0.5;
	float vol = up < 0.32 ? 0.6 : (up < 0.55 ? 0.82 : (up > 0.86 ? 1.1 : 1.0));
	// ziehende Wolkenschatten wie auf dem Boden
	float cl = texture(cloud_tex, wpos.xz * 0.011 + TIME * vec2(0.0045, 0.0022)).r * 0.75
		+ texture(cloud_tex, wpos.xz * 0.027 - TIME * vec2(0.002, 0.004)).g * 0.25;
	float cs = cl > 0.6 ? 1.0 - clouds : 1.0;
	ALBEDO = c * 1.05 * vol * cs;
	ROUGHNESS = 0.95;
	BACKLIGHT = vec3(0.3, 0.38, 0.16);
	NORMAL_MAP = texture(ntex, wpos.xz * 0.279).rgb;
	NORMAL_MAP_DEPTH = 0.6;
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", tex(name))
	m.set_shader_parameter("ntex", tex(name + "_n"))
	m.set_shader_parameter("cloud_tex", tex("noise"))
	mats[key] = m
	return m


func _mi(mesh: Mesh, m: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	return mi


func ball() -> SphereMesh:
	## Kleine, sparsame Kugel für Deko (Blüten, Beeren, Knäufe).
	if meshes.has("ball"):
		return meshes["ball"]
	var m = SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 10
	m.rings = 5
	meshes["ball"] = m
	return m


func _merge(root: Node3D) -> void:
	## Statische Teilmodelle mit gleichem Material zu einem Mesh zusammenfassen (weniger Draw Calls).
	var groups = {}
	var olds: Array = []
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e = stack.pop_back()
		for c in e[0].get_children():
			if not (c is Node3D):
				continue
			if c is CPUParticles3D or c is Light3D:
				continue
			var xf: Transform3D = e[1] * c.transform
			if c is MeshInstance3D and c.material_override != null and c.get_child_count() == 0:
				var m = c.material_override
				if not groups.has(m):
					groups[m] = []
				groups[m].append([c.mesh, xf])
				olds.append(c)
			elif c.get_class() == "Node3D":
				stack.append([c, xf])
	for m in groups:
		if groups[m].size() < 2:
			continue
		var st = SurfaceTool.new()
		for it in groups[m]:
			st.append_from(it[0], 0, it[1])
		var mi = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		root.add_child(mi)
		for it2 in olds.duplicate():
			if it2.material_override == m:
				it2.get_parent().remove_child(it2)
				it2.free()
				olds.erase(it2)
	# leere Hilfsknoten entfernen
	for c in root.get_children():
		if c.get_class() == "Node3D" and c.get_child_count() == 0:
			root.remove_child(c)
			c.free()


func blob_mesh(radius: float, seed: int, rough: float = 0.25, seg: int = 14) -> ArrayMesh:
	## Verformte Kugel (Laubkrone, Fels).
	var key = "blob|%s|%s|%s" % [radius, seed, rough]
	if meshes.has(key):
		return meshes[key]
	var sm = SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2
	sm.radial_segments = seg
	sm.rings = seg / 2 + 2
	var arr = sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n = FastNoiseLite.new()
	n.seed = seed
	n.frequency = 1.6 / radius
	for i in verts.size():
		var v: Vector3 = verts[i]
		var d = 1.0 + n.get_noise_3dv(v) * rough * 2.0
		verts[i] = v * d
	arr[Mesh.ARRAY_VERTEX] = verts
	var st = SurfaceTool.new()
	var am = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.create_from(am, 0)
	st.generate_normals()
	st.generate_tangents()
	var out = st.commit()
	meshes[key] = out
	return out


func cyl(top: float, bottom: float, h: float, seg: int = 10) -> CylinderMesh:
	var key = "cyl|%s|%s|%s|%s" % [top, bottom, h, seg]
	if meshes.has(key):
		return meshes[key]
	var c = CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	meshes[key] = c
	return c


func box(size: Vector3) -> BoxMesh:
	var key = "box|%s" % size
	if meshes.has(key):
		return meshes[key]
	var b = BoxMesh.new()
	b.size = size
	meshes[key] = b
	return b


func gable(w: float, d: float, h: float, over: float) -> ArrayMesh:
	## Satteldach entlang der X-Achse.
	var key = "gable|%s|%s|%s" % [w, d, h]
	if meshes.has(key):
		return meshes[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 = -w / 2 - over
	var x1 = w / 2 + over
	var z0 = -d / 2 - over
	var z1 = d / 2 + over
	var quads = [
		[Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, h, 0), Vector3(x0, h, 0)],
		[Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3(x0, h, 0), Vector3(x1, h, 0)],
	]
	for q in quads:
		var uvs = [Vector2(0, 1), Vector2(w, 1), Vector2(w, 0), Vector2(0, 0)]
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uvs[idx] * 0.8)
			st.add_vertex(q[idx])
	for side in [-1.0, 1.0]:
		var xs: float = w / 2 * side
		var tri = [Vector3(xs, 0, z1 - over), Vector3(xs, 0, z0 + over), Vector3(xs, h * 0.92, 0)]
		if side > 0:
			tri = [tri[1], tri[0], tri[2]]
		for v in tri:
			st.set_uv(Vector2(v.z, -v.y) * 0.5)
			st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()
	var m = st.commit()
	meshes[key] = m
	return m


# ------------------------------------------------------------------ Modelle
func build(name: String, seed: int) -> Node3D:
	rng.seed = seed
	var root = Node3D.new()
	match name:
		"tree", "tree_autumn":
			var s = rng.randf_range(0.85, 1.25)
			root.add_child(_mi(cyl(0.11, 0.19, 1.5, 8), mat("bark", Color.WHITE, true, 1.5), Vector3(0, 0.75, 0)))
			var fol = foliage_mat("foliage" if name == "tree" else "foliage_autumn")
			for i in 5:
				var a = i * TAU / 5 + rng.randf() * 0.6
				var r = 0.0 if i == 0 else rng.randf_range(0.35, 0.55)
				var y = 1.95 if i == 0 else rng.randf_range(1.45, 1.85)
				var rad = 0.75 if i == 0 else rng.randf_range(0.45, 0.6)
				root.add_child(_mi(blob_mesh(rad, seed + i, 0.18), fol, Vector3(cos(a) * r, y, sin(a) * r)))
			root.scale = Vector3.ONE * s
			root.rotation.y = rng.randf() * TAU
		"pine":
			var s2 = rng.randf_range(0.9, 1.3)
			root.add_child(_mi(cyl(0.08, 0.15, 1.0, 8), mat("bark"), Vector3(0, 0.5, 0)))
			var pm = foliage_mat("pine")
			for i in 4:
				var rr = 0.95 - i * 0.2
				root.add_child(_mi(cyl(0.0, rr, 0.9, 10), pm, Vector3(0, 0.9 + i * 0.55, 0)))
			root.scale = Vector3.ONE * s2
		"bush":
			var fm = foliage_mat("foliage")
			for i in 3:
				root.add_child(_mi(blob_mesh(rng.randf_range(0.28, 0.4), seed + i, 0.2, 10), fm, Vector3(rng.randf_range(-0.25, 0.25), 0.25, rng.randf_range(-0.25, 0.25))))
			for i in 4:
				root.add_child(_mi(ball(), color_mat(Color(0.85, 0.15, 0.2), 0.4), Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.3, 0.5), rng.randf_range(-0.3, 0.3)), Vector3.ZERO, Vector3.ONE * 0.08))
		"rock":
			var rm = blob_mesh(0.5, seed % 4, 0.3, 12)
			root.add_child(_mi(rm, mat("cliff", Color(1, 1, 1), true, 1.2), Vector3(0, 0.18, 0), Vector3(0, rng.randf() * TAU, 0), Vector3(1.0, 0.7, 0.9) * rng.randf_range(0.8, 1.2)))
		"stalagmite":
			for i in 3:
				var hh = rng.randf_range(0.8, 1.9)
				root.add_child(_mi(cyl(0.0, rng.randf_range(0.18, 0.32), hh, 7), mat("cavewall", Color.WHITE, true, 1.5), Vector3(rng.randf_range(-0.3, 0.3), hh / 2, rng.randf_range(-0.3, 0.3))))
		"cactus":
			# Saguaro mit Rippen, abgerundeten Spitzen, Armen mit Ellbogen und manchmal einer Blüte
			var cm = mat("cactus", Color.WHITE, true, 1.0)
			var th = rng.randf_range(1.3, 1.9)
			var trunk = CapsuleMesh.new()
			trunk.radius = 0.19
			trunk.height = th
			trunk.radial_segments = 10
			root.add_child(_mi(trunk, cm, Vector3(0, th / 2, 0)))
			var arms = 1 + rng.randi() % 2
			for k in arms:
				var side = 1.0 if k == 0 else -1.0
				var ay = rng.randf_range(0.55, 0.95)
				var up = rng.randf_range(0.45, 0.75)
				var elbow = CapsuleMesh.new()
				elbow.radius = 0.11
				elbow.height = 0.5
				root.add_child(_mi(elbow, cm, Vector3(0.2 * side, ay, 0), Vector3(0, 0, PI / 2)))
				var arm = CapsuleMesh.new()
				arm.radius = 0.11
				arm.height = up + 0.22
				root.add_child(_mi(arm, cm, Vector3(0.36 * side, ay + up / 2, 0)))
			if rng.randf() < 0.5:
				var fm = color_mat(Color(0.95, 0.45, 0.6), 0.6)
				for f in 3:
					root.add_child(_mi(ball(), fm, Vector3(rng.randf_range(-0.08, 0.08), th + 0.02, rng.randf_range(-0.08, 0.08)), Vector3.ZERO, Vector3.ONE * 0.09))
			root.rotation.y = rng.randf() * TAU
		"crystal":
			var col = Color(0.55, 0.85, 1.0)
			var cmt = color_mat(Color(0.45, 0.75, 1.0), 0.15, Color(0.35, 0.7, 1.0), 0.75)
			for i in 4:
				var hh2 = rng.randf_range(0.5, 1.4)
				root.add_child(_mi(cyl(0.02, rng.randf_range(0.1, 0.2), hh2, 6), cmt, Vector3(rng.randf_range(-0.25, 0.25), hh2 / 2, rng.randf_range(-0.25, 0.25)), Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))))
			var l = OmniLight3D.new()
			l.light_color = col
			l.light_energy = 0.9
			l.omni_range = 4.0
			l.position = Vector3(0, 0.8, 0)
			root.add_child(l)
		"deadtree":
			var dm = mat("bark", Color(0.75, 0.7, 0.65))
			root.add_child(_mi(cyl(0.07, 0.14, 1.6, 7), dm, Vector3(0, 0.8, 0)))
			for i in 3:
				root.add_child(_mi(cyl(0.02, 0.06, 0.8, 6), dm, Vector3(0, 1.0 + i * 0.25, 0), Vector3(rng.randf_range(-1.0, 1.0), rng.randf() * TAU, rng.randf_range(0.6, 1.1))))
		"bones":
			var bm = color_mat(Color(0.92, 0.9, 0.82), 0.6)
			for i in 3:
				var cap = CapsuleMesh.new()
				cap.radius = 0.04
				cap.height = 0.45
				root.add_child(_mi(cap, bm, Vector3(rng.randf_range(-0.3, 0.3), 0.04, rng.randf_range(-0.3, 0.3)), Vector3(PI / 2, rng.randf() * TAU, 0)))
			root.add_child(_mi(ball(), bm, Vector3(0.15, 0.1, 0.1), Vector3.ZERO, Vector3.ONE * 0.18))
		"house_red", "house_blue", "house_green":
			_house(root, name, rng)
			_smoke(root, Vector3(0.7, 3.4, -0.3))
		"inn":
			var inner = Node3D.new()
			_house(inner, name, rng)
			inner.scale = Vector3(1.42, 1.18, 1.6)
			root.add_child(inner)
			_smoke(root, Vector3(1.0, 4.1, -0.4))
			# Wirtshausschild
			root.add_child(_mi(box(Vector3(0.06, 0.06, 0.6)), color_mat(Color(0.3, 0.2, 0.14)), Vector3(1.4, 1.75, 1.55)))
			root.add_child(_mi(box(Vector3(0.5, 0.36, 0.05)), mat("planks", Color(0.95, 0.75, 0.5)), Vector3(1.4, 1.5, 1.8)))
			root.add_child(_mi(ball(), color_mat(Color(0.95, 0.8, 0.3), 0.4), Vector3(1.4, 1.5, 1.84), Vector3.ZERO, Vector3(0.18, 0.18, 0.04)))
		"cottage":
			var inner2 = Node3D.new()
			_house(inner2, name, rng)
			inner2.scale = Vector3(0.68, 0.82, 1.05)
			root.add_child(inner2)
			_smoke(root, Vector3(0.4, 2.7, -0.2))
		"chapel":
			_chapel(root)
		"barn":
			_barn(root, rng)
		"tree_big":
			var trunk = mat("bark", Color(0.95, 0.9, 0.9))
			root.add_child(_mi(cyl(0.22, 0.42, 2.0, 10), trunk, Vector3(0, 1.0, 0)))
			for k in 5:
				var a = k * TAU / 5 + rng.randf() * 0.4
				root.add_child(_mi(cyl(0.05, 0.16, 0.9, 6), trunk, Vector3(cos(a) * 0.35, 0.18, sin(a) * 0.35), Vector3(sin(a) * 1.2, 0, -cos(a) * 1.2)))
			var bf = foliage_mat("foliage")
			for i in 9:
				var a2 = i * TAU / 8 + rng.randf() * 0.5
				var r2 = 0.0 if i == 0 else rng.randf_range(0.7, 1.15)
				var y2 = 3.0 if i == 0 else rng.randf_range(2.2, 2.9)
				root.add_child(_mi(blob_mesh(1.0 if i == 0 else rng.randf_range(0.65, 0.85), seed + i, 0.18), bf, Vector3(cos(a2) * r2, y2, sin(a2) * r2)))
			root.rotation.y = rng.randf() * TAU
		"well":
			var st2 = mat("bricks", Color(0.95, 0.93, 0.9))
			root.add_child(_mi(cyl(0.48, 0.52, 0.6, 12), st2, Vector3(0, 0.3, 0)))
			root.add_child(_mi(cyl(0.38, 0.38, 0.05, 12), water_mat(), Vector3(0, 0.45, 0)))
			var wd = mat("planks")
			for x in [-0.45, 0.45]:
				root.add_child(_mi(box(Vector3(0.08, 1.2, 0.08)), wd, Vector3(x, 1.0, 0)))
			root.add_child(_mi(cyl(0.05, 0.05, 1.0, 8), wd, Vector3(0, 1.3, 0), Vector3(0, 0, PI / 2)))
			root.add_child(_mi(gable(1.15, 0.9, 0.42, 0.1), mat("roof", Color(0.75, 0.5, 0.4)), Vector3(0, 1.55, 0)))
			root.add_child(_barrel(Vector3(0.0, 0.62, 0.0), rng))
		"cart":
			var cw = mat("planks", Color(0.95, 0.85, 0.75))
			root.rotation.y = rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.5 else 0.0)
			root.add_child(_mi(box(Vector3(1.2, 0.35, 0.75)), cw, Vector3(0, 0.55, 0)))
			for x in [-0.35, 0.35]:
				for z in [-0.42, 0.42]:
					root.add_child(_mi(cyl(0.26, 0.26, 0.07, 12), mat("planks", Color(0.7, 0.55, 0.45)), Vector3(x, 0.26, z), Vector3(PI / 2, 0, 0)))
			root.add_child(_mi(box(Vector3(0.9, 0.05, 0.05)), cw, Vector3(1.0, 0.45, 0.15), Vector3(0, 0, -0.25)))
			root.add_child(_mi(box(Vector3(0.9, 0.05, 0.05)), cw, Vector3(1.0, 0.45, -0.15), Vector3(0, 0, -0.25)))
			for i in 3:
				root.add_child(_mi(blob_mesh(0.22, i, 0.2, 8), color_mat(Color(0.86, 0.72, 0.36)), Vector3(-0.3 + i * 0.3, 0.8, rng.randf_range(-0.15, 0.15))))
		"pushcart":
			# Händler-Handwagen: Griffe zeigen nach +X (zum Besitzer)
			var pw = mat("planks", Color(0.95, 0.82, 0.68))
			root.add_child(_mi(box(Vector3(0.78, 0.32, 0.56)), pw, Vector3(0, 0.5, 0)))
			root.add_child(_mi(box(Vector3(0.84, 0.06, 0.62)), mat("planks", Color(0.7, 0.52, 0.4)), Vector3(0, 0.67, 0)))
			for z in [-0.33, 0.33]:
				root.add_child(_mi(cyl(0.24, 0.24, 0.07, 12), mat("planks", Color(0.6, 0.45, 0.36)), Vector3(-0.05, 0.24, z), Vector3(PI / 2, 0, 0)))
				root.add_child(_mi(cyl(0.06, 0.06, 0.09, 6), color_mat(Color(0.35, 0.33, 0.36)), Vector3(-0.05, 0.24, z), Vector3(PI / 2, 0, 0)))
			for z in [-0.2, 0.2]:
				root.add_child(_mi(box(Vector3(0.7, 0.05, 0.05)), pw, Vector3(0.62, 0.62, z), Vector3(0, 0, 0.35)))
			root.add_child(_mi(box(Vector3(0.05, 0.05, 0.46)), pw, Vector3(0.94, 0.75, 0)))
			root.add_child(_mi(blob_mesh(0.2, 1, 0.2, 8), color_mat(Color(0.86, 0.74, 0.5)), Vector3(-0.12, 0.8, 0.1)))
			root.add_child(_mi(blob_mesh(0.16, 2, 0.2, 8), color_mat(Color(0.7, 0.55, 0.38)), Vector3(0.15, 0.78, -0.12)))
			root.add_child(_mi(box(Vector3(0.22, 0.2, 0.22)), mat("planks", Color(0.8, 0.66, 0.5)), Vector3(0.1, 0.8, 0.14), Vector3(0, 0.4, 0)))
		"haystack":
			var hm = mat("hay")
			root.add_child(_mi(blob_mesh(0.62, seed % 4, 0.15, 10), hm, Vector3(0, 0.38, 0), Vector3.ZERO, Vector3(1.0, 0.85, 1.0)))
			root.add_child(_mi(blob_mesh(0.4, (seed + 1) % 4, 0.15, 8), hm, Vector3(0.1, 0.8, 0.05)))
		"crops":
			var lm = color_mat(Color(0.42, 0.68, 0.3))
			var lm2 = color_mat(Color(0.6, 0.8, 0.36))
			for k in 3:
				root.add_child(_mi(blob_mesh(0.17, k, 0.3, 8), lm if k % 2 == 0 else lm2, Vector3(-0.3 + k * 0.3, 0.13, rng.randf_range(-0.08, 0.08)), Vector3.ZERO, Vector3(1, 0.8, 1)))
		"logs":
			var lg = mat("bark")
			root.rotation.y = rng.randf() * TAU
			for k in 3:
				root.add_child(_mi(cyl(0.16, 0.16, 1.3, 8), lg, Vector3(0, 0.16 + (0.27 if k == 2 else 0.0), -0.17 + (0.34 if k == 1 else 0.0) + (0.17 if k == 2 else 0.0)), Vector3(0, 0, PI / 2)))
			for k in 3:
				root.add_child(_mi(cyl(0.15, 0.15, 0.02, 8), color_mat(Color(0.86, 0.68, 0.46)), Vector3(0.66, 0.16 + (0.27 if k == 2 else 0.0), -0.17 + (0.34 if k == 1 else 0.0) + (0.17 if k == 2 else 0.0)), Vector3(0, 0, PI / 2)))
		"reeds":
			var rd = color_mat(Color(0.46, 0.6, 0.3))
			for k in 7:
				var hh = rng.randf_range(0.5, 0.95)
				var pp = Vector3(rng.randf_range(-0.35, 0.35), hh / 2, rng.randf_range(-0.35, 0.35))
				root.add_child(_mi(box(Vector3(0.04, hh, 0.04)), rd, pp, Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))))
				if k % 2 == 0:
					root.add_child(_mi(box(Vector3(0.07, 0.18, 0.07)), color_mat(Color(0.45, 0.3, 0.2)), pp + Vector3(0, hh / 2, 0)))
		"lily":
			var lp = color_mat(Color(0.36, 0.62, 0.34))
			for k in 3:
				root.add_child(_mi(cyl(0.18, 0.18, 0.02, 10), lp, Vector3(rng.randf_range(-0.3, 0.3), -0.02, rng.randf_range(-0.3, 0.3))))
			if rng.randf() < 0.6:
				root.add_child(_mi(ball(), color_mat(Color(1.0, 0.75, 0.85), 0.5, Color(1.0, 0.7, 0.8), 0.2), Vector3(0.05, 0.03, 0.05), Vector3.ZERO, Vector3(0.14, 0.09, 0.14)))
		"rock_small":
			for k in 1 + rng.randi() % 3:
				root.add_child(_mi(blob_mesh(0.18, k, 0.3, 8), mat("cliff"), Vector3(rng.randf_range(-0.3, 0.3), 0.07, rng.randf_range(-0.3, 0.3)), Vector3.ZERO, Vector3(1, 0.65, 1) * rng.randf_range(0.7, 1.3)))
		"mushroom":
			for k in 2 + rng.randi() % 3:
				var mp = Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				var hh2 = rng.randf_range(0.1, 0.22)
				root.add_child(_mi(cyl(0.03, 0.04, hh2, 6), color_mat(Color(0.95, 0.9, 0.8)), mp + Vector3(0, hh2 / 2, 0)))
				root.add_child(_mi(ball(), color_mat([Color(0.86, 0.25, 0.2), Color(0.85, 0.6, 0.35)][k % 2]), mp + Vector3(0, hh2, 0), Vector3.ZERO, Vector3(0.18, 0.1, 0.18)))
		"signpost":
			var sp = mat("planks")
			root.add_child(_mi(box(Vector3(0.1, 1.4, 0.1)), sp, Vector3(0, 0.7, 0)))
			root.add_child(_mi(box(Vector3(0.8, 0.2, 0.05)), sp, Vector3(0.25, 1.2, 0), Vector3(0, 0, 0.08)))
			root.add_child(_mi(box(Vector3(0.7, 0.2, 0.05)), sp, Vector3(-0.2, 0.92, 0.02), Vector3(0, 0, -0.06)))
		"tall_grass":
			var gm = foliage_mat("grass")
			for k in 9:
				var a3 = rng.randf() * TAU
				var r3 = rng.randf_range(0.0, 0.4)
				var hh3 = rng.randf_range(0.3, 0.6)
				root.add_child(_mi(cyl(0.0, 0.06, hh3, 3), gm, Vector3(cos(a3) * r3, hh3 / 2, sin(a3) * r3), Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))))
		"hedge":
			var hf = foliage_mat("foliage")
			root.add_child(_mi(box(Vector3(1.0, 0.7, 0.6)), hf, Vector3(0, 0.35, 0)))
			root.add_child(_mi(blob_mesh(0.42, seed % 4, 0.2, 8), hf, Vector3(0, 0.62, 0), Vector3.ZERO, Vector3(1.3, 0.6, 0.8)))
		"barrel":
			root.add_child(_barrel(Vector3.ZERO, rng))
		"flowerbed":
			var leaf = foliage_mat("foliage")
			var cols = [Color(0.95, 0.35, 0.45), Color(1.0, 0.85, 0.3), Color(0.75, 0.5, 0.95), Color(1.0, 0.6, 0.3), Color(1, 1, 1)]
			var base = cols[rng.randi() % cols.size()]
			for k in 11:
				var a = rng.randf() * TAU
				var r = rng.randf_range(0.0, 0.5)
				var p = Vector3(cos(a) * r, 0, sin(a) * r)
				root.add_child(_mi(blob_mesh(0.2, k % 4, 0.3, 8), leaf, p + Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 0.75, 1)))
				var fc: Color = base if rng.randf() < 0.7 else cols[rng.randi() % cols.size()]
				for f in 3:
					var fp = p + Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.2, 0.27), rng.randf_range(-0.14, 0.14))
					root.add_child(_mi(ball(), color_mat(fc, 0.6, fc, 0.18), fp, Vector3.ZERO, Vector3(0.11, 0.07, 0.11)))
		"bench":
			var wood = mat("planks", Color(0.95, 0.75, 0.55))
			var iron = color_mat(Color(0.22, 0.22, 0.26), 0.4)
			for k in 3:
				root.add_child(_mi(box(Vector3(1.2, 0.05, 0.1)), wood, Vector3(0, 0.42, -0.12 + k * 0.12)))
			for k in 2:
				root.add_child(_mi(box(Vector3(1.2, 0.08, 0.04)), wood, Vector3(0, 0.62 + k * 0.14, -0.2)))
			for x in [-0.5, 0.5]:
				root.add_child(_mi(box(Vector3(0.06, 0.42, 0.06)), iron, Vector3(x, 0.21, 0.1)))
				root.add_child(_mi(box(Vector3(0.06, 0.82, 0.06)), iron, Vector3(x, 0.41, -0.2)))
		"crates":
			root.add_child(_crate(Vector3(-0.15, 0, 0.05), rng))
			root.add_child(_crate(Vector3(0.24, 0, -0.1), rng))
			var c2 = _crate(Vector3(0.0, 0.36, 0.0), rng)
			c2.scale = Vector3.ONE * 0.8
			root.add_child(c2)
			root.add_child(_barrel(Vector3(0.3, 0, 0.32), rng))
		"fountain":
			# Achteckiges Becken mit breitem Rand, Wasserfläche, Säule mit zwei Schalen
			var stone = mat("bricks", Color(0.95, 0.95, 1.0), true, 1.2)
			var rim = mat("plaster", Color(0.92, 0.9, 0.95), true, 1.0)
			root.add_child(_mi(cyl(0.95, 1.0, 0.42, 8), stone, Vector3(0, 0.21, 0)))
			root.add_child(_mi(cyl(1.04, 1.02, 0.1, 8), rim, Vector3(0, 0.46, 0)))
			root.add_child(_mi(cyl(0.84, 0.84, 0.04, 24), fountain_water(), Vector3(0, 0.4, 0)))
			root.add_child(_mi(cyl(0.16, 0.22, 1.0, 10), stone, Vector3(0, 0.9, 0)))
			root.add_child(_mi(cyl(0.55, 0.16, 0.16, 16), rim, Vector3(0, 1.0, 0)))
			root.add_child(_mi(cyl(0.48, 0.48, 0.03, 16), fountain_water(), Vector3(0, 1.08, 0)))
			root.add_child(_mi(cyl(0.3, 0.1, 0.14, 12), rim, Vector3(0, 1.46, 0)))
			root.add_child(_mi(ball(), rim, Vector3(0, 1.6, 0), Vector3.ZERO, Vector3.ONE * 0.16))
			# Wasserschleier von der oberen Schale
			var veil = CPUParticles3D.new()
			veil.amount = 50
			veil.lifetime = 0.6
			veil.position = Vector3(0, 1.0, 0)
			veil.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
			veil.emission_ring_radius = 0.5
			veil.emission_ring_inner_radius = 0.48
			veil.emission_ring_height = 0.02
			veil.emission_ring_axis = Vector3.UP
			veil.direction = Vector3(0, -1, 0)
			veil.spread = 5
			veil.initial_velocity_min = 0.2
			veil.initial_velocity_max = 0.4
			veil.gravity = Vector3(0, -6, 0)
			veil.scale_amount_min = 0.03
			veil.scale_amount_max = 0.05
			var vm = SphereMesh.new()
			vm.radius = 0.5
			vm.height = 1.0
			vm.radial_segments = 4
			vm.rings = 2
			veil.mesh = vm
			veil.material_override = color_mat(Color(0.75, 0.9, 1.0), 0.1, Color(0.6, 0.8, 1.0), 0.6)
			root.add_child(veil)
			var p = CPUParticles3D.new()
			p.amount = 60
			p.lifetime = 1.0
			p.position = Vector3(0, 1.65, 0)
			p.direction = Vector3(0, 1, 0)
			p.spread = 25
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 1.6
			p.gravity = Vector3(0, -5, 0)
			p.scale_amount_min = 0.04
			p.scale_amount_max = 0.07
			var qm = SphereMesh.new()
			qm.radius = 0.5
			qm.height = 1.0
			qm.radial_segments = 4
			qm.rings = 2
			p.mesh = qm
			p.material_override = color_mat(Color(0.7, 0.88, 1.0), 0.1, Color(0.5, 0.75, 1.0), 0.5)
			root.add_child(p)
		"stall":
			# Marktstand: Holztheke, gestreifte Markise mit Wellen-Saum, Obstkisten, Laternen
			var wood = mat("planks", Color(1.0, 0.92, 0.82), true, 1.0)
			var dark = mat("planks", Color(0.62, 0.46, 0.36), true, 1.0)
			root.add_child(_mi(box(Vector3(1.8, 0.72, 0.62)), wood, Vector3(0, 0.36, 0.22)))
			root.add_child(_mi(box(Vector3(1.9, 0.07, 0.72)), dark, Vector3(0, 0.75, 0.22)))
			root.add_child(_mi(box(Vector3(1.76, 0.1, 0.02)), dark, Vector3(0, 0.55, 0.54)))
			for x in [-0.86, 0.86]:
				for z in [-0.3, 0.5]:
					root.add_child(_mi(box(Vector3(0.08, 1.75 if z < 0 else 1.45, 0.08)), dark, Vector3(x, (1.75 if z < 0 else 1.45) / 2.0, z)))
			var awn = mat("cloth_stripe", Color.WHITE, true, 1.0)
			root.add_child(_mi(box(Vector3(2.05, 0.05, 1.05)), awn, Vector3(0, 1.62, 0.12), Vector3(0.3, 0, 0)))
			# Wellen-Saum vorne
			var red = color_mat(Color(0.78, 0.24, 0.22), 0.8)
			var white = color_mat(Color(0.95, 0.92, 0.86), 0.8)
			for k in 8:
				root.add_child(_mi(cyl(0.13, 0.13, 0.03, 8), red if k % 2 == 0 else white, Vector3(-0.9 + k * 0.257, 1.42, 0.64), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.9)))
			# Ware: Kisten mit Obst und Gemüse
			var fruit = [Color(0.9, 0.2, 0.2), Color(1, 0.6, 0.12), Color(0.95, 0.85, 0.2), Color(0.45, 0.75, 0.3), Color(0.6, 0.3, 0.7)]
			for k in 3:
				var cx = -0.55 + k * 0.55
				root.add_child(_mi(box(Vector3(0.46, 0.14, 0.36)), dark, Vector3(cx, 0.85, 0.2)))
				var fc: Color = fruit[(k + seed) % fruit.size()]
				for f in 5:
					root.add_child(_mi(ball(), color_mat(fc, 0.45), Vector3(cx - 0.14 + (f % 3) * 0.14, 0.95 + (0.05 if f >= 3 else 0.0), 0.12 + (f / 3) * 0.14), Vector3.ZERO, Vector3.ONE * 0.13))
			# Laterne am Pfosten
			root.add_child(_mi(box(Vector3(0.12, 0.16, 0.12)), color_mat(Color(1.0, 0.86, 0.55), 0.3, Color(1.0, 0.7, 0.35), 2.2), Vector3(0.86, 1.25, 0.6)))
		"bunting":
			# Wimpelkette über den Platz (14 Kacheln, hängt leicht durch)
			var flag_cols = [Color(0.86, 0.26, 0.26), Color(0.98, 0.8, 0.3), Color(0.3, 0.55, 0.9), Color(0.4, 0.75, 0.4), Color(0.95, 0.95, 0.9)]
			var L := 14.0
			var rope = color_mat(Color(0.35, 0.28, 0.22), 0.9)
			var n := 28
			for k in n:
				var t0 := float(k) / n
				var t1 := float(k + 1) / n
				var y0 := 2.15 - sin(t0 * PI) * 0.55
				var y1 := 2.15 - sin(t1 * PI) * 0.55
				var len := Vector2(L / n, y1 - y0).length()
				root.add_child(_mi(box(Vector3(len, 0.02, 0.02)), rope, Vector3((t0 + t1) / 2.0 * L, (y0 + y1) / 2.0, 0), Vector3(0, 0, atan2(y1 - y0, L / n))))
				var fm = color_mat(flag_cols[k % flag_cols.size()], 0.8)
				root.add_child(_mi(cyl(0.0, 0.13, 0.26, 3), fm, Vector3((t0 + t1) / 2.0 * L, (y0 + y1) / 2.0 - 0.15, 0), Vector3(PI, 0, 0), Vector3(1, 1, 0.15)))
		"planter":
			var pm = mat("bricks", Color(0.95, 0.88, 0.8), true, 2.0)
			root.add_child(_mi(box(Vector3(0.7, 0.36, 0.7)), pm, Vector3(0, 0.18, 0)))
			root.add_child(_mi(box(Vector3(0.78, 0.06, 0.78)), mat("plaster", Color(0.95, 0.92, 0.9), true, 1.0), Vector3(0, 0.38, 0)))
			var leaf2 = foliage_mat("foliage")
			root.add_child(_mi(blob_mesh(0.3, seed % 4, 0.25, 10), leaf2, Vector3(0, 0.52, 0), Vector3.ZERO, Vector3(1, 0.6, 1)))
			var fcs = [Color(0.95, 0.35, 0.45), Color(1.0, 0.85, 0.3), Color(0.75, 0.5, 0.95), Color(1, 1, 1)]
			var fc2: Color = fcs[seed % fcs.size()]
			for k in 7:
				var a = k * TAU / 7
				root.add_child(_mi(ball(), color_mat(fc2, 0.6, fc2, 0.15), Vector3(cos(a) * 0.2, 0.66, sin(a) * 0.2), Vector3.ZERO, Vector3.ONE * 0.1))
		"lamp":
			root.add_child(_mi(cyl(0.05, 0.07, 2.0, 8), color_mat(Color(0.18, 0.18, 0.22), 0.5), Vector3(0, 1.0, 0)))
			root.add_child(_mi(box(Vector3(0.28, 0.32, 0.28)), color_mat(Color(1.0, 0.85, 0.55), 0.3, Color(1.0, 0.7, 0.35), 2.5), Vector3(0, 2.1, 0)))
			root.add_child(_mi(cyl(0.0, 0.24, 0.16, 4), color_mat(Color(0.18, 0.18, 0.22), 0.5), Vector3(0, 2.34, 0)))
			var ll = OmniLight3D.new()
			ll.light_color = Color(1.0, 0.75, 0.45)
			ll.light_energy = 1.1
			ll.omni_range = 5.0
			ll.position = Vector3(0, 2.0, 0)
			root.add_child(ll)
		"fence":
			var wm = mat("planks", Color(0.9, 0.85, 0.8), true, 1.0)
			for x in [-0.45, 0.45]:
				root.add_child(_mi(box(Vector3(0.1, 0.7, 0.1)), wm, Vector3(x, 0.35, 0)))
			for y in [0.25, 0.5]:
				root.add_child(_mi(box(Vector3(1.0, 0.08, 0.05)), wm, Vector3(0, y, 0)))
		"tent":
			# Nomadenzelt: Stoffbahnen mit Streifen, Stangen, Seile, Teppich davor
			var tm = mat("cloth_tan", Color.WHITE, true, 1.0)
			var tr = mat("cloth_red", Color.WHITE, true, 1.0)
			root.add_child(_mi(gable(1.7, 1.3, 1.5, 0.05), tm, Vector3(0, 0, 0), Vector3(0, PI / 2, 0)))
			root.add_child(_mi(box(Vector3(0.12, 1.36, 1.62)), tr, Vector3(0, 0.67, 0)))
			var pm = mat("planks", Color(0.8, 0.7, 0.6))
			for z in [-0.82, 0.82]:
				root.add_child(_mi(cyl(0.035, 0.04, 1.55, 6), pm, Vector3(0, 0.77, z)))
				root.add_child(_mi(ball(), color_mat(Color(0.85, 0.7, 0.3), 0.4), Vector3(0, 1.58, z), Vector3.ZERO, Vector3.ONE * 0.07))
			var rope = color_mat(Color(0.75, 0.66, 0.5), 0.9)
			for sx in [-1.0, 1.0]:
				for z in [-0.82, 0.82]:
					root.add_child(_mi(cyl(0.01, 0.01, 1.0, 4), rope, Vector3(sx * 0.95, 0.65, z * 1.15), Vector3(0, 0, sx * -0.95)))
			root.add_child(_mi(box(Vector3(0.9, 0.02, 0.7)), tr, Vector3(1.25, 0.01, 0)))
		"altar":
			var am = mat("bricks", Color(0.85, 0.85, 1.0), true, 1.0)
			root.add_child(_mi(box(Vector3(1.4, 0.5, 0.9)), am, Vector3(0, 0.25, 0)))
			root.add_child(_mi(box(Vector3(1.0, 0.4, 0.6)), am, Vector3(0, 0.7, 0)))
			var orb = _mi(ball(), color_mat(Color(1, 0.95, 0.7), 0.1, Color(1, 0.85, 0.5), 3.0), Vector3(0, 1.4, 0), Vector3.ZERO, Vector3.ONE * 0.35)
			root.add_child(orb)
			var al = OmniLight3D.new()
			al.light_color = Color(1, 0.85, 0.55)
			al.light_energy = 1.5
			al.omni_range = 6.0
			al.position = Vector3(0, 1.4, 0)
			root.add_child(al)
	_merge(root)
	return root


func _house(root: Node3D, name: String, rng: RandomNumberGenerator) -> void:
	## Fachwerkhaus im Stil moderner JRPG-Dörfer: Steinsockel, Putz, dunkle Balken,
	## vorkragendes Obergeschoss, Fensterläden, Blumenkästen, Laterne und Deko davor.
	var tint = {"house_red": Color(0.86, 0.38, 0.3), "house_blue": Color(0.38, 0.52, 0.86), "house_green": Color(0.42, 0.68, 0.4),
		"inn": Color(0.78, 0.42, 0.28), "cottage": Color(0.95, 0.62, 0.3)}.get(name, Color(0.86, 0.38, 0.3))
	var W = 2.5
	var D = 1.45
	var H1 = 1.05
	var H2 = 0.95
	var plaster = mat("plaster", Color(1.0, 0.96, 0.88), true, 0.5)
	var beam = color_mat(Color(0.3, 0.2, 0.14), 0.85)
	var stone = mat("bricks", Color(0.92, 0.9, 0.86), true, 1.3)
	# Sockel + Erdgeschoss
	root.add_child(_mi(box(Vector3(W + 0.12, 0.32, D + 0.12)), stone, Vector3(0, 0.16, 0)))
	root.add_child(_mi(box(Vector3(W, H1, D)), plaster, Vector3(0, H1 / 2 + 0.1, 0)))
	# Obergeschoss leicht vorkragend
	var y2 = H1 + 0.1
	root.add_child(_mi(box(Vector3(W + 0.16, 0.1, D + 0.16)), beam, Vector3(0, y2 + 0.05, 0)))
	root.add_child(_mi(box(Vector3(W + 0.12, H2, D + 0.12)), plaster, Vector3(0, y2 + 0.1 + H2 / 2, 0)))
	var top = y2 + 0.1 + H2
	# Fachwerk-Balken vorne/hinten
	for zs in [1.0, -1.0]:
		var z = zs * (D / 2 + 0.065)
		for x in [-W / 2 - 0.02, -W / 6, W / 6, W / 2 + 0.02]:
			root.add_child(_mi(box(Vector3(0.09, H2, 0.04)), beam, Vector3(x, y2 + 0.1 + H2 / 2, z)))
		root.add_child(_mi(box(Vector3(W + 0.16, 0.08, 0.04)), beam, Vector3(0, top - 0.04, z)))
		for k in [-1, 1]:
			var bx = k * W / 3
			root.add_child(_mi(box(Vector3(0.07, H2 * 1.08, 0.035)), beam, Vector3(bx, y2 + 0.1 + H2 / 2, z), Vector3(0, 0, 0.62 * k)))
	for xs in [1.0, -1.0]:
		var x = xs * (W / 2 + 0.065)
		for zz in [-D / 2, 0.0, D / 2]:
			root.add_child(_mi(box(Vector3(0.04, H2, 0.09)), beam, Vector3(x, y2 + 0.1 + H2 / 2, zz)))
	# Eckpfosten Erdgeschoss
	for x in [-W / 2, W / 2]:
		for z in [-D / 2, D / 2]:
			root.add_child(_mi(box(Vector3(0.1, H1, 0.1)), beam, Vector3(x, H1 / 2 + 0.1, z)))
	# Dach (Farbe je Haus) + Giebelputz + First
	var roofm = mat("roof", tint, false)
	root.add_child(_mi(gable(W + 0.12, D + 0.12, 1.15, 0.24), roofm, Vector3(0, top, 0)))
	root.add_child(_mi(box(Vector3(W + 0.6, 0.09, 0.12)), color_mat(tint.darkened(0.35), 0.7), Vector3(0, top + 1.12, 0)))
	# Schornstein
	var chx = rng.randf_range(0.5, 0.85) * (1 if rng.randf() < 0.5 else -1)
	root.add_child(_mi(box(Vector3(0.3, 0.8, 0.3)), stone, Vector3(chx, top + 0.75, -0.3)))
	root.add_child(_mi(box(Vector3(0.36, 0.06, 0.36)), beam, Vector3(chx, top + 1.16, -0.3)))
	# Tür mit Rahmen und Vordach
	var fz = D / 2 + 0.03
	root.add_child(_mi(box(Vector3(0.62, 0.92, 0.06)), beam, Vector3(0, 0.56, fz)))
	root.add_child(_mi(box(Vector3(0.5, 0.84, 0.07)), mat("planks", Color(0.72, 0.5, 0.36), true, 1.4), Vector3(0, 0.54, fz + 0.01)))
	root.add_child(_mi(ball(), color_mat(Color(0.95, 0.8, 0.35), 0.3), Vector3(0.16, 0.55, fz + 0.06), Vector3.ZERO, Vector3.ONE * 0.05))
	root.add_child(_mi(box(Vector3(0.85, 0.05, 0.38)), color_mat(tint.darkened(0.2), 0.7), Vector3(0, 1.1, fz + 0.16), Vector3(0.35, 0, 0)))
	# Laterne neben der Tür
	var lamp = color_mat(Color(1.0, 0.86, 0.55), 0.3, Color(1.0, 0.7, 0.35), 2.2)
	root.add_child(_mi(box(Vector3(0.1, 0.14, 0.1)), lamp, Vector3(0.45, 0.95, fz + 0.08)))
	var ll = OmniLight3D.new()
	ll.light_color = Color(1.0, 0.72, 0.4)
	ll.light_energy = 0.6
	ll.omni_range = 2.2
	ll.position = Vector3(0.45, 0.95, fz + 0.3)
	root.add_child(ll)
	# Fenster: warmes Licht, Kreuzsprossen, farbige Läden, Blumenkästen
	var win = color_mat(Color(1.0, 0.85, 0.55), 0.3, Color(1.0, 0.72, 0.38), 1.1)
	var shut = color_mat(tint.darkened(0.1), 0.7)
	var fl_cols = [Color(0.95, 0.35, 0.45), Color(1.0, 0.85, 0.3), Color(0.75, 0.5, 0.95), Color(1.0, 0.55, 0.3)]
	var wins = [Vector2(-0.82, 0.62), Vector2(0.82, 0.62), Vector2(-0.62, y2 + 0.6), Vector2(0.62, y2 + 0.6)]
	for wi in wins.size():
		var wp: Vector2 = wins[wi]
		var wz = fz + (0.06 if wi >= 2 else 0.0)
		root.add_child(_mi(box(Vector3(0.4, 0.38, 0.05)), win, Vector3(wp.x, wp.y, wz)))
		root.add_child(_mi(box(Vector3(0.44, 0.04, 0.07)), beam, Vector3(wp.x, wp.y, wz + 0.01)))
		root.add_child(_mi(box(Vector3(0.04, 0.42, 0.07)), beam, Vector3(wp.x, wp.y, wz + 0.01)))
		for sx in [-1, 1]:
			root.add_child(_mi(box(Vector3(0.16, 0.42, 0.04)), shut, Vector3(wp.x + sx * 0.3, wp.y, wz + 0.02)))
		root.add_child(_mi(box(Vector3(0.5, 0.1, 0.14)), mat("planks", Color(0.7, 0.5, 0.35), true, 2.0), Vector3(wp.x, wp.y - 0.25, wz + 0.07)))
		for k in 4:
			var fc: Color = fl_cols[(wi + k) % fl_cols.size()]
			var leaf = color_mat(Color(0.3, 0.6, 0.3), 0.8)
			root.add_child(_mi(ball(), leaf, Vector3(wp.x - 0.18 + k * 0.12, wp.y - 0.17, wz + 0.08), Vector3.ZERO, Vector3(0.12, 0.08, 0.1)))
			root.add_child(_mi(ball(), color_mat(fc, 0.6, fc, 0.15), Vector3(wp.x - 0.18 + k * 0.12 + 0.02, wp.y - 0.13, wz + 0.1), Vector3.ZERO, Vector3.ONE * 0.065))
	# Deko vor dem Haus
	var side = 1 if rng.randf() < 0.5 else -1
	root.add_child(_barrel(Vector3(side * 1.05, 0, fz + 0.25), rng))
	if rng.randf() < 0.7:
		root.add_child(_barrel(Vector3(side * 0.78, 0, fz + 0.3), rng))
	root.add_child(_crate(Vector3(-side * 1.0, 0, fz + 0.28), rng))
	if rng.randf() < 0.6:
		var c2 = _crate(Vector3(-side * 1.0, 0.36, fz + 0.28), rng)
		c2.scale = Vector3.ONE * 0.75
		root.add_child(c2)


func _smoke(root: Node3D, pos: Vector3) -> void:
	## Schornsteinrauch: langsam aufsteigende, verblassende Wölkchen
	var p = CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 4.0
	p.preprocess = 4.0
	p.position = pos
	p.direction = Vector3(0.3, 1, 0)
	p.spread = 12.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.45
	p.gravity = Vector3(0.12, 0.05, 0)
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.5
	var c = Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = c
	var g = Gradient.new()
	g.set_color(0, Color(0.92, 0.9, 0.95, 0.75))
	g.set_color(1, Color(0.8, 0.8, 0.88, 0.0))
	p.color_ramp = g
	var q = QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	p.mesh = q
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex("soft")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	p.material_override = m
	root.add_child(p)


func _chapel(root: Node3D) -> void:
	var stone = mat("bricks", Color(1.0, 0.98, 0.95))
	var roofm = mat("roof", Color(0.55, 0.62, 0.85))
	var beam = color_mat(Color(0.3, 0.2, 0.14), 0.85)
	root.add_child(_mi(box(Vector3(2.6, 2.0, 2.4)), stone, Vector3(0, 1.0, 0.1)))
	root.add_child(_mi(gable(2.75, 2.55, 1.3, 0.2), roofm, Vector3(0, 2.0, 0.1)))
	# Glockenturm vorne
	root.add_child(_mi(box(Vector3(1.0, 3.6, 1.0)), stone, Vector3(0, 1.8, 1.0)))
	root.add_child(_mi(box(Vector3(0.6, 0.6, 1.05)), color_mat(Color(0.12, 0.1, 0.14)), Vector3(0, 3.0, 1.0)))
	root.add_child(_mi(ball(), color_mat(Color(0.95, 0.78, 0.35), 0.3), Vector3(0, 2.95, 1.0), Vector3.ZERO, Vector3.ONE * 0.32))
	root.add_child(_mi(cyl(0.0, 0.78, 1.3, 4), roofm, Vector3(0, 4.25, 1.0), Vector3(0, PI / 4, 0)))
	root.add_child(_mi(box(Vector3(0.05, 0.45, 0.05)), color_mat(Color(0.95, 0.8, 0.35)), Vector3(0, 5.1, 1.0)))
	root.add_child(_mi(box(Vector3(0.3, 0.05, 0.05)), color_mat(Color(0.95, 0.8, 0.35)), Vector3(0, 5.2, 1.0)))
	# Portal und Rosettenfenster
	root.add_child(_mi(box(Vector3(0.6, 1.0, 0.06)), mat("planks", Color(0.8, 0.45, 0.32)), Vector3(0, 0.5, 1.52)))
	root.add_child(_mi(cyl(0.3, 0.3, 0.06, 10), mat("planks", Color(0.8, 0.45, 0.32)), Vector3(0, 1.0, 1.52), Vector3(PI / 2, 0, 0)))
	root.add_child(_mi(cyl(0.24, 0.24, 0.06, 10), color_mat(Color(0.5, 0.7, 1.0), 0.3, Color(0.4, 0.6, 1.0), 0.8), Vector3(0, 2.0, 1.52), Vector3(PI / 2, 0, 0)))
	for x in [-0.9, 0.9]:
		root.add_child(_mi(box(Vector3(0.3, 0.7, 0.05)), color_mat(Color(0.95, 0.8, 0.5), 0.3, Color(1.0, 0.7, 0.4), 0.9), Vector3(x, 1.1, 1.32)))
		root.add_child(_mi(box(Vector3(0.36, 0.06, 0.08)), beam, Vector3(x, 0.74, 1.33)))


func _barn(root: Node3D, rng: RandomNumberGenerator) -> void:
	var wood = mat("planks", Color(0.72, 0.4, 0.34))
	var trim = mat("planks", Color(1.0, 0.95, 0.9))
	root.add_child(_mi(box(Vector3(2.6, 1.6, 1.6)), wood, Vector3(0, 0.8, 0)))
	root.add_child(_mi(gable(2.75, 1.75, 1.0, 0.2), mat("roof", Color(0.6, 0.55, 0.5)), Vector3(0, 1.6, 0)))
	root.add_child(_mi(box(Vector3(1.0, 1.15, 0.06)), mat("planks", Color(0.7, 0.36, 0.3)), Vector3(0, 0.58, 0.81)))
	for k in [-1, 1]:
		root.add_child(_mi(box(Vector3(0.07, 1.4, 0.04)), trim, Vector3(0, 0.6, 0.85), Vector3(0, 0, 0.62 * k)))
	root.add_child(_mi(box(Vector3(1.1, 0.08, 0.05)), trim, Vector3(0, 1.17, 0.85)))
	root.add_child(_mi(box(Vector3(0.5, 0.4, 0.05)), color_mat(Color(0.15, 0.1, 0.08)), Vector3(0, 1.85, 0.86)))
	for k in 3:
		root.add_child(_mi(blob_mesh(0.18, k, 0.2, 8), color_mat(Color(0.9, 0.75, 0.38)), Vector3(-0.12 + k * 0.12, 1.75, 0.9)))


func _barrel(pos: Vector3, rng: RandomNumberGenerator) -> Node3D:
	var n = Node3D.new()
	n.position = pos
	n.rotation.y = rng.randf() * TAU
	var wood = mat("planks", Color(0.78, 0.55, 0.38), true, 2.5)
	n.add_child(_mi(cyl(0.16, 0.16, 0.48, 12), wood, Vector3(0, 0.24, 0)))
	n.add_child(_mi(cyl(0.185, 0.185, 0.2, 12), wood, Vector3(0, 0.24, 0)))
	var ring = color_mat(Color(0.35, 0.33, 0.32), 0.4)
	for y in [0.07, 0.41]:
		n.add_child(_mi(cyl(0.172, 0.172, 0.035, 12), ring, Vector3(0, y, 0)))
	return n


func _crate(pos: Vector3, rng: RandomNumberGenerator) -> Node3D:
	var n = Node3D.new()
	n.position = pos
	n.rotation.y = rng.randf_range(-0.4, 0.4)
	var wood = mat("planks", Color(0.86, 0.68, 0.48), true, 3.0)
	n.add_child(_mi(box(Vector3(0.38, 0.36, 0.38)), wood, Vector3(0, 0.18, 0)))
	var dark = color_mat(Color(0.42, 0.28, 0.18), 0.8)
	for z in [-0.195, 0.195]:
		n.add_child(_mi(box(Vector3(0.06, 0.36, 0.02)), dark, Vector3(-0.16, 0.18, z)))
		n.add_child(_mi(box(Vector3(0.06, 0.36, 0.02)), dark, Vector3(0.16, 0.18, z)))
		n.add_child(_mi(box(Vector3(0.42, 0.05, 0.02)), dark, Vector3(0, 0.18, z), Vector3(0, 0, 0.75)))
	return n


func fountain_water() -> ShaderMaterial:
	## Kleine Wasserflächen (Brunnen): bewegte Ringe, Glitzern, pixelgenau
	if mats.has("fwater"):
		return mats.fwater
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec3 lpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lpos = VERTEX; }
void fragment() {
	vec2 px = floor(wpos.xz / 0.028);
	vec2 p = (px + 0.5) * 0.028;
	float r = length(lpos.xz);
	float ring = sin(r * 22.0 - TIME * 4.0);
	float n = texture(noise_tex, p * 0.4 + TIME * 0.03).r;
	vec3 c = mix(vec3(0.2, 0.42, 0.72), vec3(0.32, 0.6, 0.85), n);
	if (ring > 0.82) { c = mix(c, vec3(0.75, 0.9, 1.0), 0.6); }
	if (fract(sin(dot(px + floor(TIME * 4.0), vec2(12.9898, 78.233))) * 43758.5453) > 0.994) { c = vec3(1.0); }
	ALBEDO = c;
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", tex("noise"))
	mats.fwater = m
	return m


func water_mat() -> ShaderMaterial:
	if mats.has("water"):
		return mats.water
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(64.0, 64.0);
uniform vec3 deep : source_color = vec3(0.13, 0.22, 0.46);
uniform vec3 mid : source_color = vec3(0.2, 0.36, 0.64);
uniform vec3 shallow : source_color = vec3(0.3, 0.55, 0.76);
uniform vec3 foam : source_color = vec3(0.86, 0.95, 0.98);
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[q.x + q.y * 4]) + 0.5) / 16.0;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	// auf das Pixelraster einrasten (gleiche Dichte wie Boden und Figuren)
	vec2 px = floor(wpos.xz / 0.028);
	vec2 p = (px + 0.5) * 0.028;
	float b = bayer4(px);
	float m = texture(mask, p / map_size).r;
	// Uferlinie atmet leicht
	float breathe = sin(TIME * 1.3 + p.x * 0.7 + p.y * 0.5) * 0.012;
	if (m < 0.12 + breathe) { discard; }
	// Tiefenstufen mit Dithering an den Übergängen
	float dm = m + (b - 0.5) * 0.06;
	vec3 c = dm < 0.2 ? shallow : (dm < 0.42 ? mid : deep);
	// Kaustik: zwei gegenläufig wandernde Rauschfelder, helle Linien wo sie sich kreuzen
	float n1 = texture(noise_tex, p * 0.21 + vec2(TIME * 0.018, TIME * 0.011)).r;
	float n2 = texture(noise_tex, p * 0.17 - vec2(TIME * 0.013, -TIME * 0.016)).g;
	float caust = 1.0 - abs(n1 - n2) * 9.0;
	if (caust > 0.72 + b * 0.2 && m > 0.18) { c = mix(c, shallow * 1.25, 0.55); }
	// weiche Wellenkämme in der Tiefe
	float wv = texture(noise_tex, p * 0.09 + vec2(TIME * 0.02, 0.0)).b;
	if (wv > 0.66 + b * 0.08 && m > 0.3) { c = mix(c, mid * 1.15, 0.4); }
	// Schaumkante am Ufer, die sich bewegt
	float fe = 0.12 + breathe + 0.05 + sin(TIME * 2.0 + (p.x + p.y) * 2.3) * 0.012;
	if (m < fe + (b - 0.5) * 0.03) { c = foam; }
	// Glitzern
	float sp = hash(px + floor(TIME * 3.0));
	if (sp > 0.997 && m > 0.2) { c = vec3(1.0); }
	ALBEDO = c;
	ALPHA = m < fe ? 0.96 : mix(0.82, 0.92, clamp(m * 1.6, 0.0, 1.0));
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", tex("noise"))
	mats.water = m
	return m
