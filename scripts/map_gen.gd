class_name MapGen
extends RefCounted
## Erzeugt Karten deterministisch aus einer Map-ID.

enum T { GRASS0, GRASS1, GRASS2, FLOWERS, DIRT, COBBLE, SAND0, SAND1, CAVE0, CAVE1, WATER, ROCKWALL, TOWNWALL, WOOD, DARKGRASS, CRYSTAL }
const SOLID_TILES := [T.WATER, T.ROCKWALL, T.TOWNWALL]

# Requisiten: Textur, Fußabdruck in Kacheln (Breite, Höhe nach oben)
const PROPS := {
	"tree": [1, 1], "tree_autumn": [1, 1], "pine": [1, 1], "bush": [1, 1], "rock": [1, 1], "cactus": [1, 1],
	"crystal": [1, 1], "deadtree": [1, 1], "bones": [0, 0], "house_red": [3, 2], "house_blue": [3, 2],
	"house_green": [3, 2], "fountain": [2, 1], "stall": [2, 1], "lamp": [1, 1], "fence": [1, 1],
	"stalagmite": [1, 1], "tent": [2, 1], "altar": [1, 1], "flowerbed": [0, 0], "bench": [0, 0],
	"crates": [1, 1],
}

var id: String
var w: int
var h: int
var tiles: PackedInt32Array
var solid: PackedByteArray
var props: Array = []      # {name, tx, ty}
var portals: Array = []    # {tx, ty, to, side}
var npcs: Array = []       # {id, tx, ty}
var rng = RandomNumberGenerator.new()


func _init(map_id: String) -> void:
	id = map_id
	var def: Dictionary = DB.MAPS[map_id]
	w = def.w
	h = def.h
	rng.seed = hash(map_id) + 1337
	tiles.resize(w * h)
	solid.resize(w * h)
	match def.kind:
		"town": _town()
		"field": _field(false)
		"forest": _field(true)
		"desert": _desert()
		"cave": _cave(false)
		"crystal": _cave(true)
	for i in w * h:
		if SOLID_TILES.has(tiles[i]):
			solid[i] = 1


func idx(x: int, y: int) -> int:
	return y * w + x


func inb(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func set_t(x: int, y: int, t: int) -> void:
	if inb(x, y):
		tiles[idx(x, y)] = t


func get_t(x: int, y: int) -> int:
	if not inb(x, y):
		return T.ROCKWALL
	return tiles[idx(x, y)]


func is_solid(x: int, y: int) -> bool:
	if not inb(x, y):
		return true
	return solid[idx(x, y)] == 1 or SOLID_TILES.has(tiles[idx(x, y)])


func fill(t: int) -> void:
	for i in w * h:
		tiles[i] = t


func rect(x0: int, y0: int, x1: int, y1: int, t: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			set_t(x, y, t)


func border(t: int, thick: int = 1) -> void:
	for y in h:
		for x in w:
			if x < thick or y < thick or x >= w - thick or y >= h - thick:
				set_t(x, y, t)


func exit_pos(side: String) -> Vector2i:
	match side:
		"e": return Vector2i(w - 2, h / 2)
		"w": return Vector2i(1, h / 2)
		"n": return Vector2i(w / 2, 1)
		"s": return Vector2i(w / 2, h - 2)
	return Vector2i(w / 2, h / 2)


static func inward(side: String) -> Vector2i:
	match side:
		"e": return Vector2i(-1, 0)
		"w": return Vector2i(1, 0)
		"n": return Vector2i(0, 1)
		"s": return Vector2i(0, -1)
	return Vector2i.ZERO


func _make_exits(floor_t: int, path_t: int, carve_to: Vector2i) -> void:
	for ex in DB.MAPS[id].exits:
		var p = exit_pos(ex.side)
		portals.append({"tx": p.x, "ty": p.y, "to": ex.to, "side": ex.side})
		# Öffnung freimachen
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var q = Vector2i(p.x + dx, p.y + dy)
				if inb(q.x, q.y):
					set_t(q.x, q.y, floor_t)
		_walk_path(p, carve_to, path_t, floor_t)


func _walk_path(a: Vector2i, b: Vector2i, path_t: int, floor_t: int) -> void:
	var p = a
	var guard = 0
	while p != b and guard < 2000:
		guard += 1
		var d = b - p
		if rng.randf() < 0.65:
			if abs(d.x) > abs(d.y):
				p.x += sign(d.x)
			else:
				p.y += sign(d.y)
		else:
			if rng.randf() < 0.5 and d.x != 0:
				p.x += sign(d.x)
			elif d.y != 0:
				p.y += sign(d.y)
			else:
				p.x += sign(d.x)
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var q: Vector2i = p + o
			if inb(q.x, q.y) and q.x > 0 and q.y > 0 and q.x < w - 1 and q.y < h - 1:
				if path_t >= 0:
					set_t(q.x, q.y, path_t)
				else:
					set_t(q.x, q.y, floor_t)


func _free_area(x: int, y: int, fw: int, fh: int) -> bool:
	for yy in range(y - fh + 1, y + 1):
		for xx in range(x, x + fw):
			if not inb(xx, yy) or is_solid(xx, yy):
				return false
			var t = get_t(xx, yy)
			if t in [T.DIRT, T.COBBLE, T.WOOD]:
				return false
	for p in portals:
		if abs(p.tx - x) < 4 and abs(p.ty - y) < 4:
			return false
	return true


func place_prop(name: String, x: int, y: int, force: bool = false) -> bool:
	var fp: Array = PROPS[name]
	if not force and not _free_area(x, y, max(1, fp[0]), max(1, fp[1])):
		return false
	props.append({"name": name, "tx": x, "ty": y})
	for yy in range(y - fp[1] + 1, y + 1):
		for xx in range(x, x + fp[0]):
			if inb(xx, yy):
				solid[idx(xx, yy)] = 1
	return true


func scatter(names: Array, count: int, margin: int = 2) -> void:
	var tries = 0
	var placed = 0
	while placed < count and tries < count * 20:
		tries += 1
		var x = rng.randi_range(margin, w - margin - 2)
		var y = rng.randi_range(margin + 1, h - margin - 1)
		var n: String = names[rng.randi() % names.size()]
		if place_prop(n, x, y):
			placed += 1


func clusters(names: Array, n_clusters: int, per: int, spread: float) -> void:
	for c in n_clusters:
		var cx = rng.randi_range(4, w - 5)
		var cy = rng.randi_range(4, h - 5)
		for i in per:
			var x = int(cx + rng.randfn(0, spread))
			var y = int(cy + rng.randfn(0, spread))
			if x > 2 and y > 2 and x < w - 3 and y < h - 3:
				place_prop(names[rng.randi() % names.size()], x, y)


func ponds(n: int, t: int) -> void:
	for i in n:
		var cx = rng.randi_range(8, w - 9)
		var cy = rng.randi_range(8, h - 9)
		var rx = rng.randf_range(2, 4.5)
		var ry = rng.randf_range(1.5, 3.5)
		var ok = true
		for p in portals:
			if Vector2(p.tx - cx, p.ty - cy).length() < 10:
				ok = false
		if not ok:
			continue
		for y in range(cy - 5, cy + 6):
			for x in range(cx - 6, cx + 7):
				var d = pow((x - cx) / rx, 2) + pow((y - cy) / ry, 2)
				if d < 1.0 and get_t(x, y) != T.DIRT:
					set_t(x, y, t)


# ---------------------------------------------------------------- Kartentypen
func _ground_noise(a: Array, chance_alt: float) -> void:
	for y in h:
		for x in w:
			var t: int = a[0]
			var r = rng.randf()
			if r < chance_alt:
				t = a[rng.randi_range(1, a.size() - 1)]
			set_t(x, y, t)


func _field(forest: bool) -> void:
	if forest:
		_ground_noise([T.DARKGRASS, T.GRASS0], 0.04)
	else:
		_ground_noise([T.GRASS0, T.GRASS1, T.GRASS2, T.FLOWERS], 0.25)
	border(T.GRASS0, 0)
	var center = Vector2i(w / 2, h / 2)
	_make_exits(T.GRASS0, T.DIRT, center)
	# Rand mit Bäumen
	var edge_tree = "pine" if forest else "tree"
	for x in range(0, w, 1):
		for y in [0, h - 1]:
			place_prop(edge_tree, x, y)
	for y in range(0, h, 1):
		for x in [0, w - 1]:
			place_prop(edge_tree, x, y)
	ponds(2 if forest else 3, T.WATER)
	if forest:
		clusters(["pine", "tree", "pine", "bush"], 22, 9, 2.5)
		scatter(["bush", "rock", "tree_autumn"], 40)
	else:
		clusters(["tree", "tree", "bush"], 10, 6, 2.0)
		scatter(["bush", "rock", "tree", "fence"], 45)


func _desert() -> void:
	_ground_noise([T.SAND0, T.SAND1], 0.12)
	var center = Vector2i(w / 2, h / 2)
	_make_exits(T.SAND0, -1, center)
	for x in range(0, w):
		for y in [0, h - 1]:
			set_t(x, y, T.ROCKWALL)
	for y in range(0, h):
		for x in [0, w - 1]:
			set_t(x, y, T.ROCKWALL)
	for ex in DB.MAPS[id].exits:
		var p = exit_pos(ex.side)
		var o = inward(ex.side)
		set_t(p.x - o.x, p.y - o.y, T.SAND0)
	scatter(["cactus", "rock", "deadtree", "bones", "cactus"], 70)
	clusters(["rock", "rock", "deadtree"], 6, 6, 1.6)
	ponds(1, T.WATER)
	place_prop("tent", w / 2 + 3, h / 2 - 3)


func _cave(crystal: bool) -> void:
	var floor0 = T.CRYSTAL if crystal else T.CAVE0
	# Zellulärer Automat
	var grid = []
	for y in h:
		var row = []
		for x in w:
			var wall = x == 0 or y == 0 or x == w - 1 or y == h - 1 or rng.randf() < 0.44
			row.append(wall)
		grid.append(row)
	for it in 5:
		var ng = []
		for y in h:
			var row = []
			for x in w:
				var c = 0
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var xx = x + dx
						var yy = y + dy
						if xx < 0 or yy < 0 or xx >= w or yy >= h or grid[yy][xx]:
							c += 1
				row.append(c >= 5 or x == 0 or y == 0 or x == w - 1 or y == h - 1)
			ng.append(row)
		grid = ng
	for y in h:
		for x in w:
			if grid[y][x]:
				set_t(x, y, T.ROCKWALL)
			else:
				set_t(x, y, floor0 if rng.randf() < 0.8 else (T.CAVE1 if not crystal else T.CAVE0))
	var center = Vector2i(w / 2, h / 2)
	rect(center.x - 3, center.y - 3, center.x + 3, center.y + 3, floor0)
	# Tunnel zu den Ausgängen (breit)
	for ex in DB.MAPS[id].exits:
		var p = exit_pos(ex.side)
		portals.append({"tx": p.x, "ty": p.y, "to": ex.to, "side": ex.side})
		var a = p
		var guard = 0
		while a != center and guard < 3000:
			guard += 1
			var d = center - a
			if rng.randf() < 0.7:
				if abs(d.x) >= abs(d.y):
					a.x += sign(d.x)
				else:
					a.y += sign(d.y)
			else:
				a += [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][rng.randi() % 4]
				a.x = clamp(a.x, 1, w - 2)
				a.y = clamp(a.y, 1, h - 2)
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var q = a + Vector2i(dx, dy)
					if q.x > 0 and q.y > 0 and q.x < w - 1 and q.y < h - 1:
						set_t(q.x, q.y, floor0)
		var o = inward(ex.side)
		set_t(p.x, p.y, floor0)
		set_t(p.x + o.x, p.y + o.y, floor0)
	# Nur die größte zusammenhängende Fläche behalten
	_keep_main_region(center, T.ROCKWALL)
	scatter(["stalagmite", "rock", "crystal" if crystal else "bones", "stalagmite"], 45 if not crystal else 35)
	if crystal:
		scatter(["crystal"], 40)
		place_prop("altar", center.x, center.y - 3)


func _keep_main_region(start: Vector2i, wall: int) -> void:
	var seen = PackedByteArray()
	seen.resize(w * h)
	var q: Array[Vector2i] = [start]
	seen[idx(start.x, start.y)] = 1
	while not q.is_empty():
		var p: Vector2i = q.pop_back()
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + o
			if inb(n.x, n.y) and seen[idx(n.x, n.y)] == 0 and get_t(n.x, n.y) != wall:
				seen[idx(n.x, n.y)] = 1
				q.append(n)
	for y in h:
		for x in w:
			if seen[idx(x, y)] == 0:
				set_t(x, y, wall)


func _town() -> void:
	_ground_noise([T.GRASS0, T.GRASS1, T.FLOWERS], 0.15)
	border(T.TOWNWALL, 1)
	var cx = w / 2
	var cy = h / 2 + 2
	rect(cx - 8, cy - 6, cx + 8, cy + 5, T.COBBLE)
	# Straßen zu den Ausgängen
	for ex in DB.MAPS[id].exits:
		var p = exit_pos(ex.side)
		portals.append({"tx": p.x, "ty": p.y, "to": ex.to, "side": ex.side})
		if ex.side == "e":
			rect(cx, p.y - 1, w - 2, p.y + 1, T.COBBLE)
			set_t(w - 1, p.y, T.COBBLE)
			set_t(w - 1, p.y - 1, T.COBBLE)
			set_t(w - 1, p.y + 1, T.COBBLE)
		elif ex.side == "s":
			rect(p.x - 1, cy, p.x + 1, h - 2, T.COBBLE)
			set_t(p.x, h - 1, T.COBBLE)
			set_t(p.x - 1, h - 1, T.COBBLE)
			set_t(p.x + 1, h - 1, T.COBBLE)
	rect(cx - 1, 2, cx + 1, cy - 6, T.COBBLE)
	# Gebäude rund um den Platz
	place_prop("house_red", cx - 14, cy - 9, true)
	place_prop("house_blue", cx - 5, cy - 9 - 2, true)
	place_prop("house_green", cx + 4, cy - 9 - 2, true)
	place_prop("house_red", cx + 12, cy - 9, true)
	place_prop("house_blue", cx - 15, cy + 6, true)
	place_prop("house_green", cx + 12, cy + 7, true)
	place_prop("fountain", cx - 1, cy, true)
	place_prop("stall", cx - 7, cy - 3, true)
	place_prop("stall", cx + 5, cy - 3, true)
	for p in [Vector2i(cx - 8, cy - 7), Vector2i(cx + 8, cy - 7), Vector2i(cx - 8, cy + 6), Vector2i(cx + 8, cy + 6)]:
		place_prop("lamp", p.x, p.y, true)
	for i in 14:
		var x = rng.randi_range(3, w - 4)
		var y = rng.randi_range(3, h - 4)
		if get_t(x, y) != T.COBBLE:
			place_prop(["tree", "tree_autumn", "bush"][i % 3], x, y)
	scatter(["tree", "tree_autumn", "pine", "bush", "bush"], 20, 3)
	scatter(["flowerbed"], 22, 3)
	place_prop("bench", cx - 4, cy, true)
	place_prop("bench", cx + 3, cy, true)
	place_prop("crates", cx - 9, cy - 4, true)
	place_prop("crates", cx + 8, cy + 2, true)
	for x in range(cx - 18, cx - 10):
		place_prop("fence", x, cy + 12)
	# NPCs
	npcs = [
		{"id": "elva", "tx": cx - 2, "ty": cy - 5},
		{"id": "mira", "tx": cx - 6, "ty": cy - 1},
		{"id": "borin", "tx": cx + 6, "ty": cy - 1},
		{"id": "lia", "tx": cx + 3, "ty": cy + 3},
		{"id": "sana", "tx": cx - 4, "ty": cy + 3},
		{"id": "tomas", "tx": w - 6, "ty": h / 2 - 2},
	]


# ---------------------------------------------------------------- Hilfen
func random_floor(avoid: Vector2 = Vector2(-999, -999), min_dist: float = 0.0) -> Vector2i:
	for i in 400:
		var x = rng.randi_range(2, w - 3)
		var y = rng.randi_range(2, h - 3)
		if is_solid(x, y):
			continue
		if Vector2(x, y).distance_to(avoid) < min_dist:
			continue
		var near_portal = false
		for p in portals:
			if abs(p.tx - x) + abs(p.ty - y) < 6:
				near_portal = true
		if near_portal:
			continue
		return Vector2i(x, y)
	return Vector2i(w / 2, h / 2)


func minimap_image() -> Image:
	var img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cols = {
		T.GRASS0: Color(0.42, 0.68, 0.33), T.GRASS1: Color(0.42, 0.68, 0.33), T.GRASS2: Color(0.42, 0.68, 0.33),
		T.FLOWERS: Color(0.45, 0.7, 0.36), T.DIRT: Color(0.69, 0.53, 0.36), T.COBBLE: Color(0.6, 0.58, 0.56),
		T.SAND0: Color(0.9, 0.8, 0.55), T.SAND1: Color(0.88, 0.78, 0.52), T.CAVE0: Color(0.36, 0.33, 0.4),
		T.CAVE1: Color(0.38, 0.35, 0.42), T.WATER: Color(0.3, 0.5, 0.85), T.ROCKWALL: Color(0.12, 0.1, 0.14),
		T.TOWNWALL: Color(0.55, 0.5, 0.45), T.WOOD: Color(0.6, 0.45, 0.3), T.DARKGRASS: Color(0.3, 0.52, 0.25),
		T.CRYSTAL: Color(0.45, 0.6, 0.82),
	}
	for y in h:
		for x in w:
			var c: Color = cols.get(get_t(x, y), Color.BLACK)
			if solid[idx(x, y)] == 1 and not SOLID_TILES.has(get_t(x, y)):
				c = c.darkened(0.35)
			img.set_pixel(x, y, c)
	return img
