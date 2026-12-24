class_name MapGen
extends RefCounted
## Erzeugt Karten deterministisch aus einer Map-ID.

enum T { GRASS0, GRASS1, GRASS2, FLOWERS, DIRT, COBBLE, SAND0, SAND1, CAVE0, CAVE1, WATER, ROCKWALL, TOWNWALL, WOOD, DARKGRASS, CRYSTAL }
const SOLID_TILES := [T.WATER, T.ROCKWALL, T.TOWNWALL]

# Requisiten: Textur, Fußabdruck in Kacheln (Breite, Höhe nach oben)
const PROPS := {
	"tree": [1, 1], "tree_autumn": [1, 1], "pine": [1, 1], "bush": [1, 1], "rock": [1, 1], "cactus": [1, 1],
	"crystal": [1, 1], "deadtree": [1, 1], "bones": [0, 0], "house_red": [3, 2], "house_blue": [3, 2],
	"house_green": [3, 2], "fountain": [2, 2], "stall": [2, 1], "lamp": [1, 1], "fence": [1, 1],
	"stalagmite": [1, 1], "tent": [2, 1], "altar": [1, 1], "flowerbed": [0, 0], "bench": [0, 0],
	"crates": [1, 1], "inn": [4, 3], "cottage": [2, 2], "chapel": [3, 3], "barn": [3, 2], "tree_big": [2, 2],
	"well": [1, 1], "cart": [1, 1], "haystack": [1, 1], "crops": [0, 0], "logs": [1, 1], "reeds": [0, 0],
	"lily": [0, 0], "rock_small": [0, 0], "mushroom": [0, 0], "signpost": [0, 0], "tall_grass": [0, 0],
	"hedge": [1, 1], "barrel": [1, 1], "bunting": [0, 0], "planter": [0, 0],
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
				if d < 1.0 and get_t(x, y) != T.DIRT and get_t(x, y) != T.ROCKWALL:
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
	# Felskanten und Felsinseln wie in den RO-Feldern – das Gelände bekommt Höhe und Form
	_rock_formations(3 if forest else 4, 2.5 if forest else 3.0)
	_keep_main_region(center, T.ROCKWALL)
	_cliff_tops(["pine", "pine", "tree", "bush"] if forest else ["tree", "bush", "tree_autumn", "rock"], 0.3)
	# Rand mit Bäumen
	var edge_tree = "pine" if forest else "tree"
	for x in range(0, w, 1):
		for y in [0, h - 1]:
			place_prop(edge_tree, x, y)
	for y in range(0, h, 1):
		for x in [0, w - 1]:
			place_prop(edge_tree, x, y)
	ponds(2 if forest else 3, T.WATER)
	# zweite, lockere Baumreihe am Rand für einen dichten Waldsaum
	for x in range(1, w - 1):
		for y in [1, h - 2]:
			if rng.randf() < 0.45:
				place_prop(edge_tree if rng.randf() < 0.7 else "bush", x, y)
	for y in range(1, h - 1):
		for x in [1, w - 2]:
			if rng.randf() < 0.45:
				place_prop(edge_tree if rng.randf() < 0.7 else "bush", x, y)
	_water_decor()
	if forest:
		clusters(["pine", "tree", "pine", "bush"], 22, 9, 2.5)
		scatter(["tree_big"], 6, 4)
		scatter(["bush", "rock", "tree_autumn", "logs"], 46)
		scatter(["mushroom", "mushroom", "tall_grass", "rock_small", "flowerbed"], 120, 2)
	else:
		clusters(["tree", "tree", "bush", "tree_autumn"], 12, 6, 2.0)
		scatter(["tree_big"], 4, 4)
		scatter(["bush", "rock", "tree", "fence", "logs", "hedge"], 50)
		scatter(["tall_grass", "tall_grass", "flowerbed", "flowerbed", "rock_small", "mushroom"], 150, 2)


func _water_decor() -> void:
	## Schilf und Steine am Ufer, Seerosen auf dem Wasser
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var t = get_t(x, y)
			if t == T.WATER:
				if rng.randf() < 0.07:
					props.append({"name": "lily", "tx": x, "ty": y})
				continue
			if is_solid(x, y):
				continue
			var shore = false
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if get_t(x + o.x, y + o.y) == T.WATER:
					shore = true
			if shore and rng.randf() < 0.35:
				props.append({"name": "reeds" if rng.randf() < 0.7 else "rock_small", "tx": x, "ty": y})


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
	# Tafelberge und zerklüftete Ränder aus Sandstein
	_rock_formations(6, 4.0)
	_keep_main_region(center, T.ROCKWALL)
	_cliff_tops(["deadtree", "rock", "cactus"], 0.06)
	for ex in DB.MAPS[id].exits:
		var p = exit_pos(ex.side)
		var o = inward(ex.side)
		set_t(p.x - o.x, p.y - o.y, T.SAND0)
	scatter(["cactus", "rock", "deadtree", "bones", "cactus"], 70)
	scatter(["rock_small", "rock_small", "bones"], 60, 2)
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
	## Dorf Lumora: Marktplatz mit Brunnen, Kapelle im Norden, Wirtshaus, Wohnhäuser mit
	## Gärten, Scheune mit Feldern, Teich mit Schilf und viele kleine Details.
	_ground_noise([T.GRASS0, T.GRASS1, T.FLOWERS], 0.12)
	border(T.TOWNWALL, 1)
	var cx = w / 2
	var cy = h / 2 + 2
	# Marktplatz mit abgerundeten Ecken
	for y in range(cy - 5, cy + 5):
		for x in range(cx - 7, cx + 8):
			var dx = min(x - (cx - 7), cx + 7 - x)
			var dy = min(y - (cy - 5), cy + 4 - y)
			if dx + dy >= 1:
				set_t(x, y, T.COBBLE)
	for ex in DB.MAPS[id].exits:
		var p = exit_pos(ex.side)
		portals.append({"tx": p.x, "ty": p.y, "to": ex.to, "side": ex.side})
		if ex.side == "e":
			rect(cx + 7, p.y - 1, w - 1, p.y + 1, T.COBBLE)
		elif ex.side == "s":
			rect(p.x - 1, cy + 4, p.x + 1, h - 1, T.COBBLE)
	# Weg zur Kapelle
	rect(cx - 1, 8, cx + 1, cy - 5, T.COBBLE)
	# Teich im Westen
	for y in range(cy - 4, cy + 5):
		for x in range(2, 13):
			var e = pow((x - 7.0) / 4.6, 2) + pow((y - (cy + 0.5)) / 3.4, 2)
			if e < 1.0:
				set_t(x, y, T.WATER)
			elif e < 1.5 and get_t(x, y) != T.WATER:
				set_t(x, y, T.DIRT if rng.randf() < 0.35 else T.GRASS1)
	# Gebäude (Türen zeigen nach Süden) + Erdwege zu den Türen
	var houses = [
		["chapel", cx - 1, 7], ["inn", 8, 13], ["house_blue", 14, 11], ["house_green", 27, 11],
		["cottage", 33, 10], ["house_red", 38, 13], ["house_red", 6, 31], ["cottage", 13, 32],
		["barn", 29, 31], ["house_green", 36, 31],
	]
	for hs in houses:
		place_prop(hs[0], hs[1], hs[2], true)
		var fw: int = PROPS[hs[0]][0]
		var door = Vector2i(hs[1] + fw / 2, hs[2] + 1)
		_dirt_path(door, Vector2i(door.x, cy - 5 if door.y < cy else cy + 4))
	_dirt_path(Vector2i(13, cy - 1), Vector2i(cx - 7, cy - 1))
	# Brunnen, Marktstände, Bänke, Laternen
	place_prop("fountain", cx - 1, cy, true)
	place_prop("stall", cx - 6, cy - 3, true)
	place_prop("stall", cx + 4, cy - 3, true)
	place_prop("well", cx + 5, cy + 2, true)
	place_prop("bench", cx - 4, cy, true)
	place_prop("bench", cx + 3, cy, true)
	place_prop("crates", cx - 7, cy - 4, true)
	place_prop("barrel", cx + 6, cy - 4, true)
	place_prop("signpost", cx + 9, cy - 4, true)
	# Wimpelketten zwischen den Platzlaternen und Blumenkübel am Brunnen
	place_prop("bunting", cx - 7, cy - 5, true)
	place_prop("bunting", cx - 7, cy + 4, true)
	for pl in [Vector2i(cx - 3, cy - 2), Vector2i(cx + 2, cy - 2), Vector2i(cx - 3, cy + 2), Vector2i(cx + 2, cy + 2)]:
		if not is_solid(pl.x, pl.y):
			place_prop("planter", pl.x, pl.y, true)
	for p in [Vector2i(cx - 7, cy - 5), Vector2i(cx + 7, cy - 5), Vector2i(cx - 7, cy + 4), Vector2i(cx + 7, cy + 4),
			Vector2i(cx + 13, cy - 4), Vector2i(cx + 19, cy - 4), Vector2i(cx + 2, cy + 9), Vector2i(cx - 2, 11)]:
		place_prop("lamp", p.x, p.y, true)
	# Scheune: Felder, Heu, Karren
	for y in range(34, 37):
		for x in range(27, 38):
			if not is_solid(x, y):
				set_t(x, y, T.DIRT)
				if (y - 34) % 2 == 0 and x % 2 == 0:
					place_prop("crops", x, y, true)
	for x in range(26, 39):
		if x < 29 or x > 33:
			place_prop("fence", x, 33)
	place_prop("haystack", 33, 30, true)
	place_prop("haystack", 34, 31, true)
	place_prop("cart", 27, 29, true)
	place_prop("logs", 41, 28, true)
	# Garten beim Häuschen
	for y in range(34, 37):
		for x in range(11, 17):
			set_t(x, y, T.DIRT)
			if x % 2 == 1:
				place_prop("crops", x, y, true)
	# Teich-Details
	for k in 16:
		var a = k * TAU / 16
		var px = int(round(7 + cos(a) * 5.6))
		var py = int(round(cy + 0.5 + sin(a) * 4.2))
		if inb(px, py) and not is_solid(px, py):
			place_prop("reeds" if k % 3 != 0 else "rock_small", px, py, true)
	for k in 5:
		var lx = rng.randi_range(4, 10)
		var ly = rng.randi_range(cy - 2, cy + 3)
		if get_t(lx, ly) == T.WATER:
			props.append({"name": "lily", "tx": lx, "ty": ly})
	# Hecken an der Mauer, große Bäume, Bäume, Büsche, Blumen
	place_prop("tree_big", 3, 9, true)
	place_prop("tree_big", 41, 24, true)
	place_prop("tree_big", 19, 30, true)
	for x in range(3, w - 3, 2):
		if rng.randf() < 0.55:
			place_prop(["tree", "pine", "tree", "tree_autumn"][rng.randi() % 4], x, 2)
	for y in range(4, h - 3, 3):
		place_prop(["tree", "pine", "bush"][rng.randi() % 3], 1 + 1, y)
		place_prop(["tree", "pine", "bush"][rng.randi() % 3], w - 3, y)
	scatter(["tree", "tree_autumn", "bush", "bush", "hedge"], 14, 3)
	scatter(["flowerbed", "flowerbed", "tall_grass", "rock_small", "mushroom"], 46, 2)
	# NPCs
	npcs = [
		{"id": "elva", "tx": cx - 2, "ty": cy - 6},
		{"id": "mira", "tx": cx - 5, "ty": cy - 1},
		{"id": "borin", "tx": cx + 5, "ty": cy - 1},
		{"id": "lia", "tx": cx + 3, "ty": cy + 2},
		{"id": "sana", "tx": cx - 4, "ty": cy + 2},
		{"id": "tomas", "tx": w - 6, "ty": h / 2 - 2},
		{"id": "rado", "tx": w - 9, "ty": h / 2 - 2},
	]


func _dirt_path(a: Vector2i, b: Vector2i) -> void:
	var x = a.x
	var y = a.y
	while y != b.y:
		if get_t(x, y) in [T.GRASS0, T.GRASS1, T.FLOWERS]:
			set_t(x, y, T.DIRT)
		y += 1 if b.y > y else -1
	while x != b.x:
		if get_t(x, y) in [T.GRASS0, T.GRASS1, T.FLOWERS]:
			set_t(x, y, T.DIRT)
		x += 1 if b.x > x else -1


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



# ---------------------------------------------------------------- Felsformationen
func _protected(x: int, y: int) -> bool:
	## Wege, Ausgänge und Wasser bleiben frei.
	var t := get_t(x, y)
	if t in [T.DIRT, T.WATER, T.COBBLE]:
		return true
	for p in portals:
		if abs(p.tx - x) <= 4 and abs(p.ty - y) <= 4:
			return true
	if abs(x - w / 2) <= 4 and abs(y - h / 2) <= 4:
		return true
	return false


func _rock_formations(n_islands: int, border_amp: float) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = hash(id) + 404
	nz.frequency = 0.08
	# 1) unregelmäßiger Felsrand: 0 bis ~4 Kacheln dick, wechselnd
	for y in h:
		for x in w:
			var d: int = min(min(x, y), min(w - 1 - x, h - 1 - y))
			var thick: float = (nz.get_noise_2d(x * 1.0, y * 1.0) * 0.5 + 0.5) * border_amp - 0.6
			if d < thick and not _protected(x, y):
				set_t(x, y, T.ROCKWALL)
	# 2) Felsinseln im Inneren (abgerundete Klumpen mit Noise-Rand)
	var placed := 0
	var tries := 0
	while placed < n_islands and tries < 200:
		tries += 1
		var cx := rng.randi_range(8, w - 9)
		var cy := rng.randi_range(7, h - 8)
		var r := rng.randf_range(1.6, 3.4)
		var ok := true
		for y in range(cy - 5, cy + 6):
			for x in range(cx - 6, cx + 7):
				if _protected(x, y):
					ok = false
		if not ok:
			continue
		placed += 1
		var sx := rng.randf_range(0.8, 1.5)
		for y in range(cy - 5, cy + 6):
			for x in range(cx - 6, cx + 7):
				var dx := (x - cx) / (r * sx)
				var dy := (y - cy) / r
				var dd := sqrt(dx * dx + dy * dy) + nz.get_noise_2d(x * 3.0, y * 3.0) * 0.45
				if dd < 1.0 and inb(x, y):
					set_t(x, y, T.ROCKWALL)



func _cliff_tops(names: Array, chance: float) -> void:
	## Bewuchs auf den Felskuppen (wird in 3D auf die Geländehöhe gehoben)
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if get_t(x, y) != T.ROCKWALL:
				continue
			var inner := true
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					if get_t(x + ox, y + oy) != T.ROCKWALL:
						inner = false
			if inner and rng.randf() < chance:
				props.append({"name": names[rng.randi() % names.size()], "tx": x, "ty": y, "top": true})
