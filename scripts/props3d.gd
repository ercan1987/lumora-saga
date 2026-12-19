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
	m.roughness = 0.92
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
	mats[key] = m
	return m


func color_mat(c: Color, rough: float = 0.8, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var key = "c|%s|%s|%s|%s" % [c, rough, emit, emit_e]
	if mats.has(key):
		return mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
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
render_mode diffuse_lambert_wrap;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ntex : hint_normal, filter_linear_mipmap, repeat_enable;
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
	b = b / (b.x + b.y + b.z);
	vec3 c = texture(tex, wpos.zy * 0.7).rgb * b.x + texture(tex, wpos.xz * 0.7).rgb * b.y + texture(tex, wpos.xy * 0.7).rgb * b.z;
	ALBEDO = c * 1.08;
	ROUGHNESS = 0.95;
	BACKLIGHT = vec3(0.25, 0.32, 0.15);
	NORMAL_MAP = texture(ntex, wpos.xz * 0.7).rgb;
	NORMAL_MAP_DEPTH = 0.6;
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", tex(name))
	m.set_shader_parameter("ntex", tex(name + "_n"))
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
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[idx] * 0.8)
			st.add_vertex(q[idx])
	for side in [-1.0, 1.0]:
		var xs: float = w / 2 * side
		var tri = [Vector3(xs, 0, z1 - over), Vector3(xs, 0, z0 + over), Vector3(xs, h * 0.92, 0)]
		if side < 0:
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
			var cm = color_mat(Color(0.3, 0.6, 0.3), 0.7)
			root.add_child(_mi(cyl(0.16, 0.2, 1.5, 10), cm, Vector3(0, 0.75, 0)))
			root.add_child(_mi(ball(), cm, Vector3(0, 1.5, 0), Vector3.ZERO, Vector3(0.33, 0.25, 0.33)))
			root.add_child(_mi(cyl(0.1, 0.1, 0.6, 8), cm, Vector3(0.35, 0.9, 0), Vector3(0, 0, 0)))
			root.add_child(_mi(cyl(0.1, 0.1, 0.35, 8), cm, Vector3(0.22, 0.65, 0), Vector3(0, 0, PI / 2)))
			root.rotation.y = rng.randf() * TAU
		"crystal":
			var col = Color(0.55, 0.85, 1.0)
			var cmt = color_mat(Color(0.6, 0.85, 1.0), 0.15, col, 1.8)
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
			var wood = mat("planks", Color(0.85, 0.62, 0.42), true, 2.0)
			var iron = color_mat(Color(0.22, 0.22, 0.26), 0.4)
			root.rotation.y = PI / 2
			root.add_child(_mi(box(Vector3(1.1, 0.06, 0.34)), wood, Vector3(0, 0.38, 0)))
			root.add_child(_mi(box(Vector3(1.1, 0.24, 0.05)), wood, Vector3(0, 0.6, -0.16), Vector3(-0.15, 0, 0)))
			for x in [-0.45, 0.45]:
				root.add_child(_mi(box(Vector3(0.06, 0.38, 0.3)), iron, Vector3(x, 0.19, 0)))
		"crates":
			root.add_child(_crate(Vector3(-0.15, 0, 0.05), rng))
			root.add_child(_crate(Vector3(0.24, 0, -0.1), rng))
			var c2 = _crate(Vector3(0.0, 0.36, 0.0), rng)
			c2.scale = Vector3.ONE * 0.8
			root.add_child(c2)
			root.add_child(_barrel(Vector3(0.3, 0, 0.32), rng))
		"fountain":
			var stone = mat("bricks", Color(0.95, 0.95, 1.0), true, 1.2)
			root.add_child(_mi(cyl(0.95, 1.0, 0.4, 20), stone, Vector3(0, 0.2, 0)))
			root.add_child(_mi(cyl(0.85, 0.85, 0.06, 20), water_mat(), Vector3(0, 0.38, 0)))
			root.add_child(_mi(cyl(0.12, 0.16, 0.9, 10), stone, Vector3(0, 0.75, 0)))
			root.add_child(_mi(cyl(0.38, 0.12, 0.18, 14), stone, Vector3(0, 1.25, 0)))
			var p = CPUParticles3D.new()
			p.amount = 60
			p.lifetime = 1.0
			p.position = Vector3(0, 1.35, 0)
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
			root.add_child(_mi(box(Vector3(1.7, 0.75, 0.6)), mat("planks", Color.WHITE, true, 1.5), Vector3(0, 0.375, 0.2)))
			for x in [-0.8, 0.8]:
				for z in [-0.25, 0.45]:
					root.add_child(_mi(cyl(0.04, 0.04, 1.6, 6), mat("bark"), Vector3(x, 0.8, z)))
			root.add_child(_mi(box(Vector3(1.9, 0.05, 1.1)), mat("cloth_red", Color.WHITE, false), Vector3(0, 1.6, 0.1), Vector3(0.18, 0, 0)))
			for i in 6:
				var fc = [Color(0.9, 0.2, 0.2), Color(1, 0.6, 0.1), Color(0.95, 0.85, 0.2), Color(0.4, 0.75, 0.3)][i % 4]
				root.add_child(_mi(ball(), color_mat(fc, 0.4), Vector3(-0.6 + i * 0.24, 0.82, 0.25), Vector3.ZERO, Vector3.ONE * 0.13))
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
			var tm = mat("cloth_tan", Color.WHITE, false)
			root.add_child(_mi(gable(1.6, 1.4, 1.3, 0.05), tm, Vector3(0, 0, 0), Vector3(0, PI / 2, 0)))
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
	var tint = {"house_red": Color(0.86, 0.38, 0.3), "house_blue": Color(0.38, 0.52, 0.86), "house_green": Color(0.42, 0.68, 0.4)}[name]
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


func water_mat() -> ShaderMaterial:
	if mats.has("water"):
		return mats.water
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.08, 0.32, 0.55);
uniform vec3 shallow : source_color = vec3(0.3, 0.68, 0.85);
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv1 = wpos.xz * 0.25 + vec2(TIME * 0.03, TIME * 0.02);
	vec2 uv2 = wpos.xz * 0.37 - vec2(TIME * 0.025, -TIME * 0.035);
	float n = texture(noise_tex, uv1).r * 0.5 + texture(noise_tex, uv2).g * 0.5;
	vec3 nm = normalize(vec3(texture(noise_tex, uv1).g - 0.5, 1.0, texture(noise_tex, uv2).r - 0.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, n) + fres * 0.25;
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	ALPHA = 0.78 + fres * 0.2;
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", tex("noise"))
	mats.water = m
	return m
