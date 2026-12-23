class_name World
extends Node2D
## Karte, Figuren, Eingabe und das komplette Kampfsystem.

const T := 32
var ui  # ui.gd
var gen: MapGen
var map_id = ""
var astar = AStarGrid2D.new()
var map_view: MapView
var entities: Node2D
var fx_layer: Node2D
var camera: Camera2D
var player: Player
var mobs: Array = []
var npcs: Array = []
var items: Array = []
var portals: Array = []
var respawns: Array = []   # {id, t}
var targeting = {}        # {id, lv} während auf ein Ziel gewartet wird
var hovered = null
var autosave_t = 0.0
var sec_t = 0.0
var warp_cd = 0.0
var mp: MP
var pet: Pet = null
var trade: Trade
var quests: Quests
var duel: Duel
var pet_t := 0.0


var ctx_guard_cb  # JS-Rückruf muss referenziert bleiben


func _ready() -> void:
	if OS.has_feature("web"):
		# Bei Grafik-Absturz im Browser (WebGL-Kontext verloren) sofort speichern
		ctx_guard_cb = JavaScriptBridge.create_callback(func(_a):
			if player:
				_store_pos()
			Game.save_game())
		var g = JavaScriptBridge.get_interface("LumoraGuard")
		if g:
			g.setSave(ctx_guard_cb)
	trade = Trade.new()
	trade.world = self
	add_child(trade)
	quests = Quests.new()
	quests.world = self
	add_child(quests)
	duel = Duel.new()
	duel.world = self
	add_child(duel)
	var gp := Gamepad.new()
	gp.world = self
	add_child(gp)
	map_view = MapView.new()
	add_child(map_view)
	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)
	fx_layer = Node2D.new()
	fx_layer.z_index = 40
	add_child(fx_layer)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	add_child(camera)
	mp = MP.new()
	mp.world = self
	add_child(mp)
	Game.level_up.connect(_on_level_up)
	Game.warp_requested.connect(_on_warp)


# ---------------------------------------------------------------- Karte laden
func load_map(id: String, from_map: String = "", at: Vector2i = Vector2i(-1, -1)) -> void:
	if trade:
		trade.cancel("Kartenwechsel")
		trade.close_vend()
	for n in entities.get_children():
		n.queue_free()
	for n in fx_layer.get_children():
		n.queue_free()
	mobs.clear()
	npcs.clear()
	items.clear()
	portals.clear()
	respawns.clear()
	targeting = {}
	map_id = id
	mp.enter_map(id)
	gen = MapGen.new(id)
	map_view.setup(gen)
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, gen.w, gen.h)
	astar.cell_size = Vector2(T, T)
	astar.offset = Vector2(T / 2.0, T / 2.0)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in gen.h:
		for x in gen.w:
			if gen.is_solid(x, y):
				astar.set_point_solid(Vector2i(x, y), true)
	# Requisiten
	for p in gen.props:
		if not ResourceLoader.exists("res://assets/props/%s.png" % p.name):
			continue
		var s = Sprite2D.new()
		s.texture = load("res://assets/props/%s.png" % p.name)
		var fp: Array = MapGen.PROPS[p.name]
		var wt: int = max(1, fp[0])
		s.position = Vector2(p.tx * T + wt * T / 2.0, p.ty * T + T - 2)
		s.offset = Vector2(0, -s.texture.get_height() / 2.0)
		entities.add_child(s)
	# Portale
	for p in gen.portals:
		var po = Portal.new()
		po.position = Actor.tile_center(Vector2i(p.tx, p.ty))
		po.setup(p.to, p.side)
		entities.add_child(po)
		portals.append({"node": po, "tx": p.tx, "ty": p.ty, "to": p.to, "side": p.side})
		if not Game.P.seen_maps.has(id):
			Game.P.seen_maps.append(id)
	# NPCs
	for n in gen.npcs:
		var npc = NPC.new()
		npc.world = self
		npc.position = Actor.tile_center(Vector2i(n.tx, n.ty))
		entities.add_child(npc)
		npc.setup(n.id)
		npcs.append(npc)
		astar.set_point_solid(Vector2i(n.tx, n.ty), true)
	# Spieler
	player = Player.new()
	player.world = self
	var start = Vector2i(int(Game.P.x), int(Game.P.y))
	if at.x >= 0:
		start = at
	elif from_map != "":
		for p in gen.portals:
			if p.to == from_map:
				var o = MapGen.inward(p.side) * 3
				start = Vector2i(p.tx, p.ty) + o
	if gen.is_solid(start.x, start.y):
		start = _nearest_free(start)
	player.position = Actor.tile_center(start)
	entities.add_child(player)
	pet = null
	spawn_pet()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = gen.w * T
	camera.limit_bottom = gen.h * T
	camera.position = player.position
	camera.reset_smoothing()
	# Monster
	for sp in DB.MAPS[id].spawns:
		for i in sp[1]:
			spawn_mob(sp[0], true)
	Game.P.map = id
	warp_cd = 1.0
	var mdef: Dictionary = DB.MAPS[id]
	Audio.stop_world()
	Audio.music(mdef.get("music", "field"))
	Audio.ambience(mdef.get("amb", ""))
	Audio.environment(mdef.get("env", "field"))
	if from_map != "" or at.x >= 0:
		Audio.ui("warp", -4.0)
	if view3d:
		view3d.build_map()
		_warmup_fx()
	if ui:
		ui.on_map_loaded()
	Game.msg.emit("Du betrittst: %s" % DB.MAPS[id].name, Color(0.7, 1, 0.8))
	Game.save_game()


var fx_warmed := false


## Shader-Vorwärmen: Der Browser übersetzt jede Shader-Variante beim ersten Gebrauch – das gibt
## einen Ruckler genau im Kampf. Deshalb spielen wir jede Effekt-Variante einmal kurz unter dem
## Boden ab (verdeckt, aber im Bild), direkt nach dem ersten Kartenaufbau.
func _warmup_fx() -> void:
	if fx_warmed or player == null:
		return
	fx_warmed = true
	var p: Vector2 = player.position
	var under := -260.0
	for spec in [["burst", 10.0], ["burst", 40.0], ["heal", 0.0], ["buff", 0.0], ["levelup", 0.0], ["slash", 0.0], ["pillar", 0.0], ["proj", 0.3], ["proj", 1.0]]:
		var f = FX.make(fx_layer, spec[0], Vector3(p.x, p.y, under))
		f.life = 0.3
		f.radius = spec[1] if spec[0] == "burst" else 32.0
		f.size = spec[1] if spec[0] == "proj" else 1.0
		f.from = p
		f.to = p + Vector2(4, 0)
		f.from_h = under
		f.to_h = under
	# Schadenszahl / Text einmal zeichnen (Schrift-Atlas füllen)
	float_text(Vector3(p.x, p.y, 0), "0123456789 MISS", Color(1, 1, 1, 0.0), 0.05)


func _nearest_free(t: Vector2i) -> Vector2i:
	for r in range(1, 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var q = t + Vector2i(dx, dy)
				if not gen.is_solid(q.x, q.y) and not astar.is_point_solid(q):
					return q
	return gen.random_floor()


func spawn_mob(id: String, initial: bool = false) -> void:
	var m = Monster.new()
	m.world = self
	var avoid = Vector2(-999, -999)
	if player:
		avoid = Vector2(player.tile())
	var t = gen.random_floor(avoid, 6.0 if initial else 10.0)
	if id == "kristallwyrm":
		t = Vector2i(gen.w / 2, gen.h / 2 - 1)
	m.position = Actor.tile_center(t)
	m.spawn_tile = t
	entities.add_child(m)
	m.setup(id)
	mobs.append(m)
	mp.register_mob(m)
	if not initial and id == "kristallwyrm":
		Game.msg.emit("Ein Beben geht durch die Höhle... Der Kristallwyrm ist erwacht!", Color(1, 0.6, 0.3))
		Audio.ui("mob_dragon_spawn", -4.0)


func spawn_mob_near(id: String, at: Vector2i = Vector2i(-1, -1)):
	## Monster direkt neben dem Spieler bzw. einer Stelle (Cheat, Herbeirufen) – kein Respawn
	var m = Monster.new()
	m.world = self
	var pt: Vector2i = player.tile() if at.x < 0 else at
	var t := pt
	for k in 40:
		var q := pt + Vector2i(randi_range(-4, 4), randi_range(-4, 4))
		if q != pt and astar.is_in_boundsv(q) and not astar.is_point_solid(q):
			t = q
			break
	m.position = Actor.tile_center(t)
	m.spawn_tile = t
	m.no_respawn = true
	entities.add_child(m)
	m.setup(id)
	mobs.append(m)
	mp.register_mob(m)
	return m


func find_path(from: Vector2, to: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var a = Vector2i(int(from.x / T), int(from.y / T))
	var b = Vector2i(int(to.x / T), int(to.y / T))
	if not astar.is_in_boundsv(a) or not astar.is_in_boundsv(b):
		return out
	if astar.is_point_solid(b):
		var best = Vector2i(-1, -1)
		var bd = 999.0
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var q = b + Vector2i(dx, dy)
				if astar.is_in_boundsv(q) and not astar.is_point_solid(q):
					var dd = Vector2(q - a).length() * 0.2 + Vector2(q - b).length()
					if dd < bd:
						bd = dd
						best = q
		if best.x < 0:
			return out
		b = best
	var was_solid = astar.is_point_solid(a)
	astar.set_point_solid(a, false)
	var ids = astar.get_id_path(a, b)
	astar.set_point_solid(a, was_solid)
	for i in range(1, ids.size()):
		out.append(Actor.tile_center(ids[i]))
	return out


## Wegglättung: Zwischenpunkte entfallen, solange die gerade Strecke für einen Körper
## (±7 px) frei ist. Aus der Treppenstufen-Route über Kachelmitten wird eine flüssige Linie.
func smooth_path(from: Vector2, pts: Array[Vector2]) -> Array[Vector2]:
	if pts.size() < 2:
		return pts
	var out: Array[Vector2] = []
	var anchor := from
	var i := 0
	while i < pts.size():
		var j := i
		while j + 1 < pts.size() and _walk_clear(anchor, pts[j + 1]):
			j += 1
		out.append(pts[j])
		anchor = pts[j]
		i = j + 1
	return out


func _walk_clear(a: Vector2, b: Vector2) -> bool:
	var seg := a.distance_to(b)
	if seg > T * 9:
		return false  # lange Geraden nicht prüfen – Route bleibt dann stückweise
	var n := int(seg / 6.0) + 1
	var perp := (b - a).normalized().orthogonal() * 7.0
	for k in range(n + 1):
		var p := a.lerp(b, float(k) / n)
		for q in [p, p + perp, p - perp]:
			var tt := Vector2i(int(floor(q.x / T)), int(floor(q.y / T)))
			if not astar.is_in_boundsv(tt) or astar.is_point_solid(tt):
				return false
	return true


func has_los(a: Vector2i, b: Vector2i) -> bool:
	var n: int = max(abs(b.x - a.x), abs(b.y - a.y))
	for i in range(1, n):
		var t = float(i) / n
		var x = int(round(lerp(float(a.x), float(b.x), t)))
		var y = int(round(lerp(float(a.y), float(b.y), t)))
		var tt = gen.get_t(x, y)
		if tt == MapGen.T.ROCKWALL or tt == MapGen.T.TOWNWALL:
			return false
	return true


# ---------------------------------------------------------------- Schleife
var hitstop_until := 0
var hitstop_cool := 0


## Treffer-Stopp: das Spiel hält für einen Augenblick fast an, damit Treffer Gewicht bekommen.
## Gemessen in Echtzeit, damit die Pause unabhängig von der Bildrate gleich lang ist.
func _exit_tree() -> void:
	Engine.time_scale = 1.0


func hitstop(sec: float) -> void:
	if not Settings.screen_shake or OS.get_cmdline_user_args().has("--autotest2"):
		return
	var now := Time.get_ticks_msec()
	if now < hitstop_cool and sec < 0.06:
		return  # Flächenzauber: nicht jeder Einzeltreffer stoppt
	Engine.time_scale = 0.04
	hitstop_until = max(hitstop_until, now + int(sec * 1000.0))
	hitstop_cool = now + 90


func _process(delta: float) -> void:
	if hitstop_until > 0 and Time.get_ticks_msec() >= hitstop_until:
		hitstop_until = 0
		Engine.time_scale = 1.0
	if player == null:
		return
	player.update(delta)
	mp.tick(delta)
	for n in entities.get_children():
		if n is Pet and not n.is_queued_for_deletion():
			n.update(delta)
	_pet_tick(delta)
	trade.tick()
	duel.tick()
	for m in mobs.duplicate():
		if not is_instance_valid(m):
			mobs.erase(m)
			continue
		m.update(delta)
		if m.dead and m.death_t > 0.6:
			mobs.erase(m)
			m.queue_free()
	camera.position = player.position
	# Respawns
	for r in respawns.duplicate():
		r.t -= delta
		if r.t <= 0:
			respawns.erase(r)
			spawn_mob(r.id)
	# Portale
	warp_cd = max(0.0, warp_cd - delta)
	if warp_cd <= 0.0 and not player.dead:
		var pt = player.tile()
		for p in portals:
			if abs(pt.x - p.tx) <= 0 and abs(pt.y - p.ty) <= 0:
				Game.P.x = pt.x
				Game.P.y = pt.y
				call_deferred("load_map", p.to, map_id)
				return
	# Sekündliche Effekte
	sec_t += delta
	if sec_t >= 1.0:
		sec_t = 0.0
		var v := 0
		for bid in Game.buffs:
			v += int(Game.buffs[bid].vals.get("regen", 0))
		if v > 0 and not player.dead:
			if int(Game.P.hp) < int(Game.D.maxhp):
				Game.P.hp = min(Game.D.maxhp, int(Game.P.hp) + v)
				float_text(Vector3(player.position.x, player.position.y, -(-50)), "+%d" % v, Color(0.5, 1, 0.5), 0.9)
				Game.changed.emit()
		if not Game.buffs.is_empty():
			Game.calc()
		_boss_music()
	autosave_t += delta
	if autosave_t > 20.0:
		autosave_t = 0.0
		_store_pos()
		Game.save_game()
	_update_hover()


func _boss_music() -> void:
	if map_id != "hoehle2":
		return
	var fight := false
	for m in mobs:
		if m.d.get("mvp", false) and not m.dead and (m.aggro_on or m.dist_tiles(player) <= 12):
			fight = true
	Audio.music("boss" if fight else "cave", 1.2)


func snd(name: String, pos: Vector2, db: float = 0.0, rp: float = 0.06) -> void:
	Audio.sfx(name, pos, db, rp)


func mob_snd(m, kind: String, db: float = 0.0) -> void:
	var fam: String = m.d.get("snd", "beast")
	var pitch := 1.0
	match m.d.size:
		0: pitch = 1.15
		2: pitch = 0.85
	Audio.sfx("mob_%s_%s" % [fam, kind], m.position, db, 0.08, pitch)


func swing_snd() -> String:
	match Game.D.wtype:
		"dagger", "katar": return "swing_light"
		"2hsword", "axe", "mace": return "swing_heavy"
		"bow": return "bow_shot"
		"fist": return "swing_light"
	return "swing_med"


func hit_snd() -> String:
	match Game.D.wtype:
		"dagger", "sword", "katar": return "hit_slash"
		"spear": return "hit_pierce"
		"bow": return "arrow_hit"
		"fist": return "punch"
	return "hit_blunt"


func _store_pos() -> void:
	var t = player.tile()
	Game.P.x = t.x
	Game.P.y = t.y
	Game.P.map = map_id


func _update_hover() -> void:
	if view3d != null:
		return
	var mp = get_global_mouse_position()
	var h = _mob_at(mp)
	if h != hovered:
		if hovered and is_instance_valid(hovered):
			hovered.hovered = false
		hovered = h
		if h:
			h.hovered = true


func _mob_at(p: Vector2):
	var best = null
	var by = -1e9
	for m in mobs:
		if not m.dead and m.hit_rect().has_point(p) and m.position.y > by:
			best = m
			by = m.position.y
	return best


# ---------------------------------------------------------------- Eingabe
var view3d = null  # 3D-Darstellung (übernimmt Maus-Eingaben)


func _unhandled_input(ev: InputEvent) -> void:
	if player == null:
		return
	if ev is InputEventMouseButton and ev.pressed:
		if view3d != null:
			return
		var mp = get_global_mouse_position()
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			cancel_targeting()
			return
		if ev.button_index != MOUSE_BUTTON_LEFT:
			return
		get_viewport().set_input_as_handled()
		var it_hit = null
		for it in items:
			if is_instance_valid(it) and it.hit_rect().has_point(mp):
				it_hit = it
		var npc_hit = null
		for n in npcs:
			if n.hit_rect().has_point(mp):
				npc_hit = n
		click_at(mp, _mob_at(mp), npc_hit, it_hit, player.position.distance_to(mp) < 40)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = ev.keycode
		if ev.alt_pressed:
			pass
		elif k >= KEY_1 and k <= KEY_9:
			use_hotbar(k - KEY_1)
		elif k == KEY_X or k == KEY_INSERT:
			player.toggle_sit()
		elif k == KEY_ESCAPE:
			cancel_targeting()


func click_at(mp: Vector2, m, npc_hit, it_hit, on_self: bool, rp = null) -> void:
	## Klick/Tipp auf die Welt: Ziel, NPC, Item oder Boden.
	if player.dead:
		return
	if targeting.has("tame"):
		if m:
			try_tame(m, str(targeting.tame))
		else:
			Game.msg.emit("Tippe auf das Monster, das du zähmen willst.", Color(1, 0.9, 0.6))
		targeting = {}
		ui.set_targeting("")
		return
	if targeting.has("id") and rp and duel.is_foe(rp):
		_queue_skill(targeting.id, targeting.lv, rp, rp.position)
		targeting = {}
		ui.set_targeting("")
		return
	if not targeting.is_empty():
		var s: Dictionary = DB.SKILLS[targeting.id]
		var ground_ok: bool = s.type in ["aoe_target", "magic_aoe"]
		var self_ok: bool = s.type == "heal"
		if m:
			_queue_skill(targeting.id, targeting.lv, m, m.position)
			targeting = {}
		elif self_ok and on_self:
			_queue_skill(targeting.id, targeting.lv, null, player.position)
			targeting = {}
		elif ground_ok:
			_queue_skill(targeting.id, targeting.lv, null, mp)
			targeting = {}
		else:
			Game.msg.emit("Ziel: Tippe auf ein Monster.", Color(1, 0.9, 0.6))
		ui.set_targeting("")
		return
	if it_hit:
		player.walk_to(it_hit.position)
		player.action = {"type": "pickup", "item": it_hit}
		return
	if m:
		player.attack(m)
		return
	if rp and is_instance_valid(rp) and not on_self:
		if duel.is_foe(rp):
			player.attack(rp)
		else:
			trade.player_menu(rp)
		return
	if npc_hit:
		player.walk_to(npc_hit.position)
		player.action = {"type": "talk", "npc": npc_hit}
		return
	player.walk_to(mp)
	float_marker(mp)


func float_marker(p: Vector2) -> void:
	var f = FX.make(fx_layer, "burst", p)
	f.color = Color(0.6, 1, 0.7)
	f.radius = 10
	f.life = 0.35


func cancel_targeting() -> void:
	if not targeting.is_empty():
		targeting = {}
		ui.set_targeting("")


# ---------------------------------------------------------------- Hotbar / Items
func use_hotbar(i: int) -> void:
	var e = Game.P.hotbar[i]
	if e == null:
		return
	if e.t == "item":
		var idx = Game.find_item(e.id)
		if idx < 0:
			Game.msg.emit("Du hast kein %s mehr." % DB.item(e.id).name, Color(1, 0.6, 0.5))
			return
		use_item(idx)
	else:
		use_skill(e.id)


func use_item(idx: int) -> void:
	if player.dead or idx < 0 or idx >= Game.P.inv.size():
		return
	var e: Dictionary = Game.P.inv[idx]
	var it = DB.item(e.id)
	if it.type == "egg":
		hatch_egg(idx)
		return
	if it.type == "ammo":
		Game.set_ammo(str(e.id))
		Audio.ui("equip_metal", -4.0)
		return
	if it.has("tame"):
		targeting = {"tame": e.id}
		ui.set_targeting(it.name + " – wähle ein Monster")
		return
	if it.get("petfood", false):
		feed_pet(idx)
		return
	if it.type in ["weapon", "armor"]:
		var heavy: bool = it.type == "weapon" or it.get("icon", "") in ["a_plate", "a_helm", "a_ironshield", "a_shield"]
		Game.equip_index(idx)
		player.refresh_look()
		Audio.ui("equip_metal" if heavy else "equip_cloth", -2.0)
		return
	if it.type != "use":
		return
	if it.has("heal"):
		var v = randi_range(it.heal[0], it.heal[1])
		v = int(v * (1.0 + Game.D.s.vit * 0.02 + float(Game.D.get("pot_bonus", 0)) / 100.0))
		Game.P.hp = min(Game.D.maxhp, int(Game.P.hp) + v)
		float_text(Vector3(player.position.x, player.position.y, -(-56)), "+%d" % v, Color(0.5, 1, 0.5))
		FX.make(fx_layer, "heal", player.position)
		Audio.ui("potion", -2.0)
	if it.has("sp"):
		Audio.ui("potion", -2.0)
		var v2 = randi_range(it.sp[0], it.sp[1])
		Game.P.sp = min(Game.D.maxsp, int(Game.P.sp) + v2)
		float_text(Vector3(player.position.x, player.position.y, -(-56)), "+%d SP" % v2, Color(0.5, 0.7, 1))
	if it.get("cure", false):
		for st in ["poison", "blind", "silence", "curse", "stun", "freeze"]:
			Game.status.erase(st)
		Audio.ui("potion", -2.0)
		Game.msg.emit("Statusveränderungen geheilt.", Color(0.6, 1, 0.6))
	Game.remove_index(idx, 1)
	if it.has("warp"):
		_on_warp(it.warp)
	Game.changed.emit()


func _on_warp(kind: String) -> void:
	player.stop()
	Audio.ui("wing", -2.0)
	if kind == "save":
		Game.P.map = Game.P.save_map
		load_map(Game.P.save_map, "", Vector2i(int(Game.P.save_x), int(Game.P.save_y)))
	elif kind == "random":
		var t = gen.random_floor()
		player.position = Actor.tile_center(t)
		player.target = null
		player.stop()
		camera.position = player.position
		camera.reset_smoothing()
		FX.make(fx_layer, "buff", player.position).color = Color(0.8, 0.7, 1)


func pickup(it: GroundItem) -> void:
	if not is_instance_valid(it):
		return
	if Game.add_item(it.item_id, it.amount):
		Audio.ui("pickup", -3.0)
		Game.msg.emit("Erhalten: %s x%d" % [DB.item(it.item_id).name, it.amount], Color(0.95, 0.95, 0.7))
		items.erase(it)
		it.queue_free()


func drop_item(id: String, n: int, at: Vector2) -> void:
	var gi = GroundItem.new()
	gi.position = at + Vector2(randf_range(-22, 22), randf_range(-14, 14))
	entities.add_child(gi)
	gi.setup(id, n)
	items.append(gi)
	if id.begins_with("card_"):
		snd("card_drop", gi.position, 2.0, 0.0)
	else:
		snd("item_drop", gi.position, -6.0)


# ---------------------------------------------------------------- Skills
func use_skill(id: String) -> void:
	if player.dead:
		return
	var s: Dictionary = DB.SKILLS[id]
	var lv = Game.skill_lv(id)
	if lv <= 0:
		return
	if s.type == "passive":
		Game.msg.emit("%s ist eine passive Fähigkeit." % s.name, Color(0.8, 0.8, 0.9))
		return
	if s.type == "vending":
		trade.start_vending_setup()
		return
	if s.type == "craft":
		ui.open_craft(str(s.craft))
		return
	if not _skill_ok(id, lv):
		return
	player.stand_up()
	if s.get("self_center", false) or id == "bs_greed" or s.get("self", false) or _is_self_special(s):
		_queue_skill(id, lv, null, player.position)
		return
	match s.type:
		"buff", "aoe_self":
			_queue_skill(id, lv, null, player.position)
		"heal":
			if s.get("target", "") == "self":
				_queue_skill(id, lv, null, player.position)
			elif player.target is Monster and is_instance_valid(player.target) and not player.target.dead and player.target.d.el == 9:
				_queue_skill(id, lv, player.target, player.target.position)
			else:
				_queue_skill(id, lv, null, player.position)
		_:
			if player.target and is_instance_valid(player.target) and not player.target.dead:
				_queue_skill(id, lv, player.target, player.target.position)
			else:
				targeting = {"id": id, "lv": lv}
				ui.set_targeting(s.name)


## Spezial-Skills ohne Ziel: Ladung sammeln/füllen, Kräutergarten, Sammeltrieb
func _is_self_special(s: Dictionary) -> bool:
	return s.type == "special" and (s.has("charge_gain") or s.get("charge_fill", false) or s.has("heal_pct") or s.get("name", "") == DB.SKILLS.get("ct_plant", {}).get("name", "-"))


## Sichtbare Rückmeldung, wenn Ladung entsteht
func _charge_fx(gained: bool) -> void:
	if not gained or player == null:
		return
	var c: Dictionary = Game.charge_def()
	var col := Color(c.col[0], c.col[1], c.col[2]) if c.has("col") else Color(1, 1, 1)
	float_text(Vector3(player.position.x, player.position.y, -(-74)), "%s %d" % [Game.charge_name(), Game.spheres], col, 0.7)
	Game.changed.emit()


var charge_mult := 1.0  # Bonus aus entladener Ladung für den gerade ausgeführten Skill


func skill_range(id: String, lv: int) -> int:
	var s: Dictionary = DB.SKILLS[id]
	if s.has("range_lv"):
		return int(DB.skill_val(s.range_lv, lv))
	if s.has("range"):
		return int(s.range)
	if s.get("ranged", false) or s.type == "ranged":
		return Game.D.range
	if s.type in ["melee", "special"]:
		return max(1, Game.D.range) if Game.D.wtype != "bow" else 1
	return 1


func _queue_skill(id: String, lv: int, tgt, pos: Vector2) -> void:
	var s: Dictionary = DB.SKILLS[id]
	if s.type in ["buff", "aoe_self"] or (s.type == "heal" and tgt == null) or s.get("self_center", false) or s.get("self", false) or (s.type == "special" and (id == "bs_greed" or _is_self_special(s))):
		player.stop()
		player.target = null
		begin_cast(id, lv, null, player.position)
		return
	player.cancel_cast()
	player.action = {"type": "skill", "id": id, "lv": lv, "target": tgt, "pos": pos, "range": skill_range(id, lv)}
	if tgt != null:
		player.target = null


func _skill_ok(id: String, lv: int) -> bool:
	var s: Dictionary = DB.SKILLS[id]
	if player.skill_delay > 0.0:
		return false
	if Game.has_status("silence"):
		Game.msg.emit("Du bist verstummt und kannst keine Skills einsetzen.", Color(0.8, 0.6, 1))
		Audio.ui("ui_error", -4.0)
		return false
	if int(Game.P.sp) < DB.skill_sp(id, lv):
		Game.msg.emit("Nicht genug SP.", Color(0.6, 0.7, 1))
		Audio.ui("ui_error", -4.0)
		float_text(Vector3(player.position.x, player.position.y, -(-60)), "SP!", Color(0.6, 0.7, 1), 0.8)
		return false
	if s.get("need_mount", false) and not Game.riding():
		Game.msg.emit("%s geht nur auf dem Federross." % s.name, Color(1, 0.6, 0.5))
		Audio.ui("ui_error", -4.0)
		return false
	if int(s.get("charge_need", 0)) > Game.spheres:
		Game.msg.emit("%s braucht mindestens %d %s." % [s.name, int(s.charge_need), Game.charge_name()], Color(1, 0.8, 0.5))
		Audio.ui("ui_error", -4.0)
		return false
	if s.has("need") and not s.need.has(Game.D.wtype):
		Game.msg.emit("%s benötigt: %s" % [s.name, DB.WEAPON_NAMES[s.need[0]]], Color(1, 0.6, 0.5))
		Audio.ui("ui_error", -4.0)
		return false
	if s.get("need_shield", false) and not Game.has_shield():
		Game.msg.emit("%s benötigt einen Schild." % s.name, Color(1, 0.6, 0.5))
		Audio.ui("ui_error", -4.0)
		return false
	if int(s.get("spheres", 0)) > Game.spheres or (s.get("spheres_hits", false) and Game.spheres <= 0):
		Game.msg.emit("Zu wenig %s (%d nötig, %d vorhanden)." % [Game.charge_name(), max(1, int(s.get("spheres", 1))), Game.spheres], Color(1, 0.8, 0.5))
		Audio.ui("ui_error", -4.0)
		return false
	if s.has("item_cost") and Game.count_item(str(s.item_cost)) <= 0:
		Game.msg.emit("%s braucht: %s" % [s.name, DB.item(str(s.item_cost)).name], Color(1, 0.6, 0.5))
		Audio.ui("ui_error", -4.0)
		return false
	if s.has("hp_cost_pct") and int(Game.P.hp) <= int(Game.D.maxhp * float(s.hp_cost_pct) / 100.0):
		Game.msg.emit("Zu wenig HP für %s." % s.name, Color(1, 0.6, 0.5))
		return false
	if s.has("heal_pot") and Game.count_item(_heal_pot_id(s, lv)) <= 0:
		Game.msg.emit("%s braucht: %s" % [s.name, DB.item(_heal_pot_id(s, lv)).name], Color(1, 0.6, 0.5))
		Audio.ui("ui_error", -4.0)
		return false
	if s.get("need_cart", false) and not bool(Game.P.get("has_cart", false)):
		Game.msg.emit("%s braucht einen Handwagen." % s.name, Color(1, 0.6, 0.5))
		Audio.ui("ui_error", -4.0)
		return false
	if s.has("gold") and int(Game.P.gold) < int(DB.skill_val(s.gold, lv)):
		Game.msg.emit("Nicht genug Gold.", Color(1, 0.8, 0.4))
		return false
	if Game.weight_ratio() >= 0.9:
		Game.msg.emit("Du bist überladen!", Color(1, 0.5, 0.4))
		return false
	return true


func begin_cast(id: String, lv: int, tgt, pos: Vector2) -> void:
	if not _skill_ok(id, lv):
		return
	var s: Dictionary = DB.SKILLS[id]
	var ct = DB.skill_val(s.get("cast"), lv) * (1.0 - min(Game.D.s.dex, 150) / 150.0) * (1.0 - min(90.0, float(Game.D.get("cast_red", 0))) / 100.0)
	var c = {"id": id, "lv": lv, "target": tgt, "pos": pos, "t": 0.0, "total": ct}
	if ct > 0.05:
		player.casting = c
		snd(DB.CAST_SFX[int(s.get("element", 0))], player.position, -2.0, 0.02)
		mp.send_act("cast", null, {"s": id})
		float_text(Vector3(player.position.x, player.position.y, -(-78)), s.name, Color(1, 1, 0.8), 0.7)
	else:
		finish_cast(c)


func finish_cast(c: Dictionary) -> void:
	var id: String = c.id
	var lv: int = c.lv
	var s: Dictionary = DB.SKILLS[id]
	var tgt = c.target
	if tgt != null and (not is_instance_valid(tgt) or tgt.dead):
		return
	Game.P.sp = int(Game.P.sp) - DB.skill_sp(id, lv)
	# Zusatzkosten: Items, HP, Geistkugeln, beim Asura-Schlag alle SP
	if s.has("item_cost"):
		Game.remove_item(str(s.item_cost), 1)
	if s.has("hp_cost_pct"):
		Game.P.hp = max(1, int(Game.P.hp) - int(Game.D.maxhp * float(s.hp_cost_pct) / 100.0))
	last_spheres = 0
	if s.get("spheres_hits", false):
		last_spheres = Game.spheres
	elif s.has("spheres"):
		last_spheres = int(s.spheres)
	if last_spheres > 0:
		Game.spheres = max(0, Game.spheres - last_spheres)
		Game.calc()
	if s.get("asura", false):
		asura_sp = int(Game.P.sp)
		Game.P.sp = 0
	# Ladung entladen: +X% Wirkung je Ladung
	charge_mult = 1.0
	if s.has("charge_use") and Game.spheres > 0:
		charge_mult = 1.0 + float(s.charge_use) * Game.spheres / 100.0
		float_text(Vector3(player.position.x, player.position.y, -(-92)), "%s ×%d!" % [Game.charge_name(), Game.spheres], Color(1, 0.85, 0.5), 0.8)
		Game.spheres = 0
		Game.calc()
	# Sturmlauf / Lanzenansturm: an das Ziel heranspringen
	if s.get("dash", false) and tgt != null and is_instance_valid(tgt):
		var dirv: Vector2 = (player.position - tgt.position).normalized()
		player.position = tgt.position + dirv * T
		player.stop()
		var df = FX.make(fx_layer, "burst", player.position)
		df.radius = 18
		df.life = 0.3
	if s.has("gold"):
		Game.P.gold = int(Game.P.gold) - int(DB.skill_val(s.gold, lv))
	player.skill_delay = max(0.3, DB.skill_val(s.get("delay"), lv) if s.has("delay") else 0.5)
	player.attack_anim = 0.25
	float_text(Vector3(player.position.x, player.position.y, -(-80)), s.name + "!", Color(1, 1, 0.75), 0.75)
	var pos: Vector2 = c.pos if tgt == null else tgt.position
	_skill_sound(id, s, pos)
	mp.send_act("sk", tgt, {"s": id, "px": pos.x, "py": pos.y})
	if s.has("need") and "bow" in s.need and not Game.use_arrow():
		return
	if tgt is RemotePlayer:
		if duel.is_foe(tgt):
			duel.skill(id, lv, tgt)
			player.target = tgt
		Game.changed.emit()
		return
	match s.type:
		"melee", "ranged":
			_skill_phys_single(id, lv, tgt)
		"bolt", "magic":
			_skill_magic_single(id, lv, tgt)
		"aoe_target":
			_skill_phys_area(id, lv, pos, false)
		"aoe_self":
			_skill_phys_area(id, lv, player.position, true)
		"magic_aoe":
			_skill_magic_area(id, lv, pos)
		"heal":
			_skill_heal(id, lv, tgt)
		"buff":
			_skill_buff(id, lv)
		"special":
			if id == "th_steal":
				_steal(lv, tgt)
			elif id == "bs_greed":
				_greed()
			elif s.get("charge_fill", false):
				Game.spheres = Game.charge_max()
				Game.calc()
				_charge_fx(true)
			elif s.has("charge_gain") and tgt == null and not s.has("mark"):
				# Tiefer Atem: Ladung (höchstens Skillstufe) und etwas Heilung
				var gained := Game.add_charge(int(s.charge_gain), lv if s.get("charge_cap_lv", false) else -1)
				if s.has("heal_pct"):
					var hv := int(Game.D.maxhp * float(s.heal_pct) / 100.0)
					Game.P.hp = min(Game.D.maxhp, int(Game.P.hp) + hv)
					float_text(Vector3(player.position.x, player.position.y, -(-56)), "+%d" % hv, Color(0.5, 1, 0.5))
				_charge_fx(gained or true)
			elif s.has("mark"):
				_mark(lv, tgt, s)
			elif s.has("status_skill"):
				_strip(lv, tgt, str(s.status_skill))
			elif s.get("dice", false) or s.get("tarot", false):
				_tarot(lv, tgt)
			elif id == "ct_plant":
				var herbs := ["m_redherb", "m_yellowherb", "m_whiteherb", "m_blueherb"]
				var got: Array = []
				for k in randi_range(1, lv):
					var hb: String = herbs[min(3, randi() % (1 + lv / 2 + 1))]
					Game.add_item(hb, 1, false)
					got.append(DB.item(hb).name)
				Game.msg.emit("Gezüchtet: " + ", ".join(got), Color(0.6, 1, 0.6))
	charge_mult = 1.0
	# Ladung sammeln: feste Menge aus dem Skill, Zauber (Resonanz), Heilen/Stärken (Andacht)
	if s.has("charge_gain") and s.type != "special":
		_charge_fx(Game.add_charge(int(s.charge_gain)))
	elif s.type in ["magic", "magic_aoe", "bolt"] and not s.has("charge_use"):
		_charge_fx(Game.try_charge("cast"))
	elif s.type in ["heal", "buff"]:
		_charge_fx(Game.try_charge("support"))
	if tgt != null and is_instance_valid(tgt) and not tgt.dead and s.type != "heal":
		player.target = tgt  # danach weiter automatisch angreifen
	Game.changed.emit()


func _skill_sound(id: String, s: Dictionary, pos: Vector2) -> void:
	var el := int(s.get("element", 0))
	match s.type:
		"melee":
			snd("swing_heavy", player.position, 0.0)
		"ranged":
			snd("bow_shot", player.position, 0.0)
			get_tree().create_timer(0.09).timeout.connect(func(): snd("bow_shot", player.position, -3.0))
		"bolt", "magic":
			snd("bolt_fire" if el == 3 else "miss", player.position, -2.0 if el == 3 else -6.0)
		"aoe_target":
			if s.get("ranged", false):
				for i in 3:
					get_tree().create_timer(i * 0.07).timeout.connect(func(): snd("bow_shot", player.position, -4.0))
			else:
				snd("swing_heavy", player.position)
			if s.has("element"):
				snd(DB.ELEMENT_SFX[el], pos, 0.0)
		"aoe_self", "magic_aoe":
			var n: String = DB.SKILL_SFX.get(id, DB.ELEMENT_SFX[el])
			get_tree().create_timer(0.2).timeout.connect(func(): snd(n, pos, 2.0, 0.02))
		"heal":
			snd("heal", pos if c_target_pos_ok(pos) else player.position, 0.0, 0.0)
		"buff":
			snd("buff", player.position, 0.0, 0.0)
		"special":
			snd("steal", player.position, 0.0)


func c_target_pos_ok(_p: Vector2) -> bool:
	return true


func _hits_for(s: Dictionary, lv: int, m) -> int:
	if s.has("hits_size"):
		return int(s.hits_size[m.d.size])
	if s.get("hits_half", false):
		return int((lv + 1) / 2)
	if s.get("hits_lv2", false):
		return 1 + int(lv / 2)
	if s.type == "bolt":
		return lv
	if s.has("hits"):
		var h = s.hits
		if h is Array:
			return max(1, int(DB.skill_val(h, lv)))
		return int(h)
	return 1


func _skill_phys_single(id: String, lv: int, m) -> void:
	var s: Dictionary = DB.SKILLS[id]
	var hits = _hits_for(s, lv, m)
	var mod = DB.skill_val(s.get("mod", [100, 0]), lv) * charge_mult
	var elem: int = s.get("element", -1)
	var flat = int(DB.skill_val(s.get("flat"), lv))
	var hb: int = int(s.get("hit_bonus", 0)) * lv
	if s.get("asura", false):
		# Asura-Schlag wie in RO: ATK × (8 + SP/10) + 250 + 150 × Lv, trifft immer
		mod = (8.0 + asura_sp / 10.0) * 100.0
		flat = 250 + 150 * lv
		hb = 999
	if s.get("spheres_hits", false):
		hits = max(1, last_spheres)
	var total = 0
	var missed = true
	var r = {}
	for i in hits:
		r = phys_damage(m, mod, elem, flat, hb, 0, false, bool(s.get("pierce", false)))
		if not r.miss:
			missed = false
			total += r.dmg
	var ranged: bool = Game.D.wtype == "bow" and s.type == "ranged"
	if ranged:
		for i in hits:
			_arrow(player.position, m.position, i * 0.08)
	else:
		FX.make(fx_layer, "slash", Vector3(m.position.x, m.position.y, -(-20)))
	if missed:
		float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y)), "MISS", Color(0.8, 0.8, 0.85))
		snd("miss", m.position, -4.0)
		m.take_hit(0)
		return
	if elem > 0:
		snd(DB.ELEMENT_SFX[elem], m.position, -2.0)
	var hs := hit_snd()
	get_tree().create_timer(0.18 if ranged else 0.0).timeout.connect(func():
		if is_instance_valid(m):
			snd("hit_crit" if r.get("crit", false) else hs, m.position, 1.0)
			mob_snd(m, "hurt", -4.0))
	var split = int(s.get("split", 1))
	if split > 1:
		for i in split:
			var part = total / split
			get_tree().create_timer(i * 0.06).timeout.connect(func():
				if is_instance_valid(m):
					float_text(Vector3(m.position.x + (randf_range(-8, 8)), m.position.y, -(-m.size_px.y - i * 3)), str(part), Color(1, 0.95, 0.95), 0.9))
		apply_mob_damage(m, total, false, true)
	else:
		apply_mob_damage(m, total, r.get("crit", false))
	_try_status(s, lv, m)
	if s.get("push", false):
		_knockback(m, 2)


func _skill_magic_single(id: String, lv: int, m) -> void:
	var s: Dictionary = DB.SKILLS[id]
	# Doppelzauber (Professor): Bolzen werden mit Chance ein zweites Mal gewirkt
	var dc: float = float(Game.D.get("doublecast", 0))
	if s.type in ["bolt", "magic"] and not s.get("falcon", false) and dc > 0 and not _doublecasting and randf() * 100.0 < dc:
		_doublecasting = true
		get_tree().create_timer(0.35).timeout.connect(func():
			if is_instance_valid(m) and not m.dead:
				float_text(Vector3(player.position.x, player.position.y, -(-84)), "Doppelzauber!", Color(0.8, 0.8, 1), 0.7)
				_skill_magic_single(id, lv, m)
			_doublecasting = false)
	var hits = _hits_for(s, lv, m)
	var mod = DB.skill_val(s.get("mod", [100, 0]), lv) * charge_mult
	var elem: int = s.get("element", 0)
	var total = 0
	for i in hits:
		var dmg = magic_damage(m, mod, elem)
		if s.get("falcon", false):
			dmg = int(falcon_damage(m) * (DB.skill_val(s.falcon_mult, lv) if s.has("falcon_mult") else 1.0))
		if s.has("undead_bonus") and m.d.el == 9:
			dmg = int(dmg * (1.0 + s.undead_bonus * lv / 100.0))
		if s.has("evil_bonus") and m.d.race in ["untot", "daemon"]:
			dmg = int(dmg * (1.0 + s.evil_bonus / 100.0))
		total += dmg
	if s.get("falcon", false):
		falcon_strike(m)
	var col: Color = DB.ELEMENT_COLORS[elem]
	var n: int = min(hits, 6)
	for i in n:
		var f = FX.make(fx_layer, "proj", Vector3(player.position.x, player.position.y, -(-30)))
		f.from = player.position + Vector2(randf_range(-10, 10), 0)
		f.from_h = 30 + i * 4
		f.to = m.position
		f.to_h = m.size_px.y / 2
		f.life = 0.25 + i * 0.07
		f.color = col
		f.size = 1.2
	var mm = m
	get_tree().create_timer(0.3).timeout.connect(func():
		if is_instance_valid(mm) and not mm.dead:
			var b = FX.make(fx_layer, "burst", Vector3(mm.position.x, mm.position.y, -(-mm.size_px.y / 2)))
			b.color = col
			b.radius = 20
			b.life = 0.35
			snd(DB.ELEMENT_SFX[elem], mm.position, 0.0)
			apply_mob_damage(mm, total, false)
			_try_status(s, lv, mm)
			if s.get("push", false):
				_knockback(mm, 2))


func _skill_phys_area(id: String, lv: int, center: Vector2, around_self: bool) -> void:
	var s: Dictionary = DB.SKILLS[id]
	var rad = float(s.get("radius", 1)) * T + 16
	var mod = DB.skill_val(s.get("mod", [100, 0]), lv) * charge_mult
	var elem: int = s.get("element", -1)
	var b = FX.make(fx_layer, "burst", center)
	b.radius = rad
	b.color = DB.ELEMENT_COLORS[max(0, elem)] if elem >= 0 else Color(1, 0.95, 0.8)
	b.life = 0.45
	if s.get("ranged", false) and Game.D.wtype == "bow":
		for i in 5:
			_arrow(player.position, center + Vector2(randf_range(-rad, rad) * 0.6, randf_range(-rad, rad) * 0.4), i * 0.05)
	for m in mobs.duplicate():
		if m.dead or m.position.distance_to(center) > rad:
			continue
		# Mehrfachtreffer (Messerregen, Sichelmondtanz …) zählen je Ziel
		var r = {"miss": true, "dmg": 0, "crit": false}
		for k in _hits_for(s, lv, m):
			var rk = phys_damage(m, mod, elem, 0, 0, int(s.get("crit_bonus", 0)), false)
			if not rk.miss:
				r.miss = false
				r.dmg += rk.dmg
				r.crit = r.crit or rk.crit
		if r.miss:
			float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y)), "MISS", Color(0.8, 0.8, 0.85))
			m.take_hit(0)
			continue
		apply_mob_damage(m, r.dmg, r.crit)
		_try_status(s, lv, m)
		if s.get("push", false) and not m.dead:
			_knockback(m, 2, center)


func _skill_magic_area(id: String, lv: int, center: Vector2) -> void:
	var s: Dictionary = DB.SKILLS[id]
	var rad = float(s.get("radius", 1)) * T + 16
	var elem: int = s.get("element", 0)
	var col: Color = DB.ELEMENT_COLORS[elem]
	var hits = _hits_for(s, lv, null) if not s.has("hits_size") else 1
	var waves: int = min(hits, 4)
	for w in waves:
		var tm = get_tree().create_timer(w * 0.18)
		tm.timeout.connect(func():
			var b = FX.make(fx_layer, "burst", center + Vector2(randf_range(-10, 10), randf_range(-6, 6)))
			b.radius = rad
			b.color = col
			b.life = 0.5
			if elem in [2, 3, 6]:
				for i in 4:
					var p = FX.make(fx_layer, "pillar", center + Vector2(randf_range(-rad, rad) * 0.7, randf_range(-rad, rad) * 0.4))
					p.color = col
					p.radius = 14
					p.life = 0.5)
	var mod = DB.skill_val(s.get("mod", [100, 0]), lv) * charge_mult
	get_tree().create_timer(0.25).timeout.connect(func():
		for m in mobs.duplicate():
			if m.dead or m.position.distance_to(center) > rad:
				continue
			var total = 0
			if s.get("trap", false):
				var base: float = (Game.D.s.dex * (3 + lv) / 2.0) * (1.0 + Game.D.s.int / 35.0) * 2.0
				total = int(base * DB.elem(elem, mob_element(m)[0], mob_element(m)[1]) / 100.0 * float(s.get("trap_mult", 1.0)))
			else:
				for i in hits:
					total += magic_damage(m, mod, elem)
			if s.has("evil_bonus") and m.d.race in ["untot", "daemon"]:
				total = int(total * (1.0 + s.evil_bonus / 100.0))
			apply_mob_damage(m, max(1, total), false)
			_try_status(s, lv, m))


func _skill_heal(id: String, lv: int, tgt) -> void:
	var s: Dictionary = DB.SKILLS[id]
	var amount: int
	if s.has("heal_pot"):
		# Tränkewurf: Trank verbrauchen, Wirkung verstärkt durch Skill-Lv und Heilkunde
		var pid := _heal_pot_id(s, lv)
		if not Game.remove_item(pid, 1):
			return
		var pit: Dictionary = DB.item(pid)
		var mult: float = (DB.skill_val(s.heal_mult, lv) if s.has("heal_mult") else 1.0 + 0.1 * lv) + float(Game.D.get("pot_bonus", 0)) / 100.0
		if pit.has("heal"):
			var hv := int(randi_range(pit.heal[0], pit.heal[1]) * mult)
			Game.P.hp = min(Game.D.maxhp, int(Game.P.hp) + hv)
			float_text(Vector3(player.position.x, player.position.y, -(-56)), "+%d" % hv, Color(0.5, 1, 0.5))
		if pit.has("sp"):
			var sv := int(randi_range(pit.sp[0], pit.sp[1]) * mult)
			Game.P.sp = min(Game.D.maxsp, int(Game.P.sp) + sv)
			float_text(Vector3(player.position.x, player.position.y, -(-66)), "+%d SP" % sv, Color(0.5, 0.7, 1))
		FX.make(fx_layer, "heal", player.position)
		return
	if s.get("cure", false):
		for st in ["poison", "blind", "silence", "curse", "stun", "freeze", "sleep"]:
			Game.clear_status(st)
		FX.make(fx_layer, "heal", player.position)
		float_text(Vector3(player.position.x, player.position.y, -(-60)), "Gereinigt!", Color(0.6, 1, 0.7), 0.8)
		Game.calc()
		return
	if s.has("heal_charge_pct"):
		var n: int = Game.spheres
		Game.spheres = 0
		Game.calc()
		amount = int(Game.D.maxhp * DB.skill_val(s.heal_charge_pct, lv) * n / 100.0)
		tgt = null
	elif s.has("heal_fixed"):
		amount = int(s.heal_fixed)
	else:
		# Grundheilung nach Basis-Level und INT (Kerzenschein); Vielfache für stärkere Heilungen
		amount = int((Game.P.blv + Game.D.s.int) / 8) * (4 + 8 * min(lv, 10))
		if s.has("heal_mult"):
			amount = int(amount * DB.skill_val(s.heal_mult, lv))
	if tgt != null and is_instance_valid(tgt):
		# Heilung schadet Untoten (Heilig)
		var dmg = int(amount / 2.0 * DB.elem(6, mob_element(tgt)[0], mob_element(tgt)[1]) / 100.0)
		var f = FX.make(fx_layer, "pillar", tgt.position)
		f.color = Color(1, 1, 0.7)
		f.radius = 30
		f.life = 0.6
		apply_mob_damage(tgt, max(0, dmg), false)
		return
	Game.P.hp = min(Game.D.maxhp, int(Game.P.hp) + amount)
	float_text(Vector3(player.position.x, player.position.y, -(-56)), "+%d" % amount, Color(0.5, 1, 0.5))
	FX.make(fx_layer, "heal", player.position)


func _skill_buff(id: String, lv: int) -> void:
	var s: Dictionary = DB.SKILLS[id]
	var vals = {}
	for k in s.buff:
		vals[k] = DB.skill_val(s.buff[k], lv)
	if vals.has("barrier"):
		Game.barrier = int(Game.D.maxhp * vals.barrier / 100.0)
		vals.erase("barrier")
	var dur = DB.skill_val(s.dur, lv)
	if vals.has("welem"):
		# nur eine Waffenverzauberung gleichzeitig
		for bid in Game.buffs.keys():
			if bid != id and Game.buffs[bid].vals.has("welem"):
				Game.buffs.erase(bid)
	Game.add_buff(id, dur, vals)
	if s.has("taunt"):
		for m in mobs:
			if not m.dead and m.dist_tiles(player) <= int(s.taunt):
				m.aggro_on = true
		var tf = FX.make(fx_layer, "burst", player.position)
		tf.radius = float(s.taunt) * T
		tf.color = Color(1, 0.6, 0.3)
		tf.life = 0.5
	var f = FX.make(fx_layer, "buff", player.position)
	f.color = Color(1, 0.9, 0.5)
	f.life = 0.8
	Game.msg.emit("%s aktiv (%d s)." % [s.name, int(dur)], Color(1, 0.95, 0.6))


## Zielmarke: das Ziel erleidet für einige Sekunden mehr Schaden
func _mark(lv: int, m, s: Dictionary) -> void:
	if m == null or not is_instance_valid(m) or m.dead:
		return
	m.mark_pct = DB.skill_val(s.mark, lv)
	m.mark_until = Time.get_ticks_msec() + int(float(s.get("mark_dur", 15)) * 1000.0)
	m.aggro_on = true
	float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y - 10)), "Markiert!", Color(1, 0.9, 0.4), 0.8)
	var f = FX.make(fx_layer, "burst", m.position)
	f.radius = 22
	f.color = Color(1, 0.85, 0.3)
	f.life = 0.5
	_charge_fx(Game.add_charge(int(s.get("charge_gain", 0))))


func _steal(lv: int, m) -> void:
	if m == null or not is_instance_valid(m):
		return
	if m.stolen or m.d.get("mvp", false):
		Game.msg.emit("Hier gibt es nichts mehr zu stehlen.", Color(0.8, 0.8, 0.8))
		return
	var chance: float = 4 + 6 * lv + (Game.D.s.dex - m.d.dex) / 2.0
	var drops: Array = m.d.drops
	if randf() * 100.0 < chance and drops.size() > 0:
		var pick: Array = drops[randi() % drops.size()]
		m.stolen = true
		if Game.add_item(pick[0], 1):
			Game.msg.emit("Gestohlen: %s!" % DB.item(pick[0]).name, Color(0.9, 1, 0.6))
			float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y)), "Gestohlen!", Color(0.9, 1, 0.6))
	else:
		float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y)), "Fehlgeschlagen", Color(0.8, 0.8, 0.85))
	m.aggro_on = true


func _try_status(s: Dictionary, lv: int, m) -> void:
	if not s.has("status") or m.dead or m.d.get("mvp", false):
		return
	if randf() * 100.0 < DB.skill_val(s.chance, lv):
		var dur = _status_dur(s.status)
		if s.status == "freeze":
			dur = 3.0 + lv * 0.5
		inflict_mob(m, s.status, dur)


func _knockback(m, tiles: int, from: Vector2 = Vector2.INF) -> void:
	if m.dead or m.d.get("mvp", false) or not mp.is_host():
		return
	var src = player.position if from == Vector2.INF else from
	var dir = (m.position - src)
	if dir.length() < 1:
		dir = Vector2.DOWN
	dir = dir.normalized()
	var t: Vector2i = m.tile()
	for i in tiles:
		var n = Vector2i(int(round(t.x + dir.x)), int(round(t.y + dir.y)))
		if gen.is_solid(n.x, n.y):
			break
		t = n
	m.stop()
	var tw = m.create_tween()
	tw.tween_property(m, "position", Actor.tile_center(t), 0.15)
	tw.tween_callback(func(): mp.mob_moved(m))


func _arrow(a: Vector2, b: Vector2, delay: float = 0.0) -> void:
	var f = FX.make(fx_layer, "proj", Vector3(a.x, a.y, -(-26)))
	f.from = a
	f.from_h = 26
	f.to = b
	f.to_h = 16
	f.life = 0.18 + delay
	f.size = 0.3


# ---------------------------------------------------------------- Schaden
func mob_element(m) -> Array:
	## [Element, Stufe] des Ziels – Einfrieren macht in RO zu Wasser 1, Versteinern zu Erde 1
	if m.has_status("freeze"):
		return [1, 1]
	return [int(m.d.el), int(m.d.get("el_lv", 1))]


func phys_damage(m, mod: float = 100.0, elem: int = -1, flat: int = 0, hit_bonus: int = 0, crit_bonus: int = 0, can_crit: bool = true, pierce: bool = false) -> Dictionary:
	## Physischer Schaden nach RO (Pre-Renewal):
	## (Status-ATK + Waffen-ATK × Größe) × Skill% × Karten% (Rasse × Größe × Element) → harte DEF (%) und weiche DEF (VIT)
	## → + Verfeinerung + Überverfeinerung + Meisterschaft (ignorieren DEF) → × Element (mit Elementstufe)
	## Kritische Treffer: maximaler Waffenschaden, ignorieren DEF und FLEE.
	var D: Dictionary = Game.D
	var md: Dictionary = m.d
	var crit = false
	var crit_ch: float = D.crit + crit_bonus - md.luk * 0.2
	if m.has_status("sleep"):
		crit_ch *= 2.0
	if (can_crit or crit_bonus > 0) and randf() * 100.0 < crit_ch:
		crit = true
	if not crit:
		# Blindheit senkt HIT bzw. FLEE um 25 %
		var my_hit: float = D.hit * (0.75 if Game.has_status("blind") else 1.0)
		var mob_flee: float = (md.lv + md.agi) * (0.75 if m.has_status("blind") else 1.0)
		var hit_ch: float = clamp(80.0 + my_hit + hit_bonus - mob_flee, 5.0, 95.0)
		if m.has_status("freeze") or m.has_status("stun") or m.has_status("sleep"):
			hit_ch = 100.0
		if randf() * 100.0 >= hit_ch:
			if dmg_log:
				Game.msg.emit("[Rechnung] MISS – Trefferchance %d%% (HIT %d vs. FLEE %d)" % [int(hit_ch), int(my_hit + hit_bonus), int(mob_flee)], Color(0.7, 0.75, 0.85))
			return {"miss": true, "dmg": 0, "crit": false}
	var watk: int = D.watk_base
	var wl: int = int(D.get("wlv", 1))
	# RO: Mindestschaden der Waffe = DEX × (0,8 + 0,2 × Waffenstufe), höchstens Waffen-ATK; Bögen: DEX-Anteil
	var wmin: int = min(int(D.s.dex * (0.8 + 0.2 * wl)), watk)
	if D.wtype == "bow":
		wmin = int(watk * min(1.0, D.s.dex / 100.0))
	var wdmg = watk if crit else randi_range(min(wmin, watk), watk)
	var size_mod: float = DB.SIZE_MOD[D.wtype][md.size] / 100.0
	var ee: Array = mob_element(m)
	var base: float = D.satk + (wdmg + int(D.get("arrow_atk", 0))) * size_mod + int(D.get("bonus_atk_buff", 0)) + flat
	var dmg: float = base * mod / 100.0
	# Karten wie in RO: gleiche Kategorie addiert, verschiedene Kategorien multipliziert
	var card_mul: float = (1.0 + D.race_dmg.get(md.race, 0) / 100.0) * (1.0 + D.size_dmg.get(int(md.size), 0) / 100.0) \
		* (1.0 + D.ele_dmg.get(int(ee[0]), 0) / 100.0) * (1.0 + (D.boss_dmg if md.get("mvp", false) else 0) / 100.0)
	dmg *= card_mul
	if Game.has_status("curse"):
		dmg *= 0.75
	var pre_def: float = dmg
	var vdef: int = 0
	var mdef_h: float = float(md.def)
	var mvit: int = int(md.vit)
	if m.has_status("stripa"):
		mdef_h *= 0.5
		mvit = mvit / 2
	if m.has_status("guard"):
		mdef_h = min(90.0, mdef_h * 1.5 + 20.0)
	if not crit and not pierce:
		vdef = mvit + (randi_range(0, max(0, int(pow(mvit / 20.0, 2)) - 1)) if mvit >= 20 else 0)
		dmg = dmg * (100.0 - min(mdef_h, 99)) / 100.0 - vdef
	# Verfeinerung, Überverfeinerung und Meisterschaften werden nach der Verteidigung addiert
	var over: int = randi_range(1, int(D.over_max)) if int(D.get("over_max", 0)) > 0 else 0
	var post: int = int(D.get("refine_atk", 0)) + over + D.mastery
	post += int(Game.D.get("post_race", {}).get(md.race, 0))
	dmg += post
	var e: int = clamp(D.welem if elem < 0 else elem, 0, 9)
	var ef: int = DB.elem(e, ee[0], ee[1])
	dmg *= ef / 100.0
	dmg *= 1.0 + D.dmg_pct / 100.0
	var out = int(dmg)
	if ef > 0:
		out = max(1, out)
	else:
		out = 0
	if dmg_log:
		Game.msg.emit("[Rechnung] %s%d = (StatusATK %d + WaffenATK %d × Größe %d%%) × Skill %d%% × Karten %d%%%s → DEF %d%% − VIT %d → + Verf./Meist. %d → × %s gegen %s = %d%%" % [
			"KRIT " if crit else "", out, int(D.satk), int(wdmg + int(D.get("arrow_atk", 0))), int(size_mod * 100), int(mod), int(round(card_mul * 100)),
			" × Fluch 75%" if Game.has_status("curse") else "", 0 if crit else int(md.def), vdef, post, DB.ELEMENTS[e], DB.elem_name(ee[0], ee[1]), ef], Color(0.75, 0.85, 1))
	if out > 0:
		_card_procs(m)
	return {"miss": false, "dmg": out, "crit": crit}


var dmg_log := false   # Cheat: Schadensrechnung im Chat anzeigen
var last_spheres := 0  # beim letzten Skill verbrauchte Geistkugeln
var asura_sp := 0
var _doublecasting := false


func _heal_pot_id(s: Dictionary, lv: int) -> String:
	var pid: String = str(s.heal_pot)
	if pid == "lv":
		pid = ["pot_red", "pot_orange", "pot_yellow", "pot_white", "pot_blue"][clamp(lv - 1, 0, 4)]
	return pid


func _strip(lv: int, m, kind: String) -> void:
	## Entwaffnen wie beim Schurken in RO: Chance nach Lv und DEX-Unterschied, MVPs sind immun
	if m == null or not is_instance_valid(m) or m.dead:
		return
	if m.d.get("mvp", false):
		float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y)), "Immun", Color(0.8, 0.8, 0.85))
		return
	var ch: float = 5 + 5 * lv + (Game.D.s.dex - m.d.dex) / 5.0
	if randf() * 100.0 >= ch:
		float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y)), "Fehlgeschlagen", Color(0.8, 0.8, 0.85))
		return
	var dur := 20.0 + lv * 5.0
	for st in (["stripw", "stripa"] if kind == "full" else [kind]):
		m.status[st] = dur
		mp.mob_status(m, st, dur)
	float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y - 14)), {"stripw": "Entwaffnet!", "stripa": "Rüstung weg!", "full": "Völlig entblößt!"}[kind], Color(1, 0.9, 0.5), 0.9)
	snd("steal", m.position, 0.0)


func _tarot(lv: int, m) -> void:
	## Tarot des Schicksals: zufällige Karte – meist gut für dich, selten schlecht
	if m == null or not is_instance_valid(m) or m.dead:
		return
	var cards := ["Der Narr", "Der Magier", "Die Herrscherin", "Der Turm", "Das Rad", "Der Mond", "Die Sonne", "Der Tod"]
	var k := randi() % cards.size()
	float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y - 18)), cards[k] + "!", Color(1, 0.85, 1), 1.0)
	match k:
		0: Game.P.sp = int(Game.P.sp) / 2
		1: inflict_mob(m, "silence", 20.0)
		2: inflict_mob(m, "curse", 20.0)
		3: apply_mob_damage(m, int(m.d.hp * 0.1) if not m.d.get("mvp", false) else 1000 * lv, false)
		4: _strip(5, m, "full")
		5: inflict_mob(m, "sleep", 15.0)
		6:
			m.status["stripw"] = 30.0
			inflict_mob(m, "blind", 20.0)
		7:
			if not m.d.get("mvp", false):
				inflict_mob(m, "stun", 5.0)
				apply_mob_damage(m, int(m.hp * 0.3), false)


func _card_procs(m) -> void:
	## Karten mit Statuseffekt beim Angriff (z. B. Gift, Blindheit)
	for st in Game.D.get("status_atk", {}):
		if randf() * 100.0 < float(Game.D.status_atk[st]):
			inflict_mob(m, str(st), _status_dur(str(st)))


static func _status_dur(st: String) -> float:
	match st:
		"poison": return 12.0
		"stun": return 2.5
		"freeze": return 4.0
		"blind": return 10.0
		"silence": return 10.0
		"sleep": return 6.0
		"curse": return 10.0
	return 4.0


func inflict_mob(m, st: String, dur: float) -> bool:
	## Zustand auf ein Monster legen (MVPs sind immun, Widerstand über VIT/INT/MDEF/LUK wie in RO)
	if m.dead or m.d.get("mvp", false):
		return false
	if st == "freeze" and int(m.d.el) == 9:
		return false
	var res: float = status_resist(st, m.d.vit, m.d.mdef, m.d.luk, m.d.int)
	if res <= 0.0 or randf() > res:
		return false
	m.status[st] = dur * max(0.3, res)
	snd(st if st in ["freeze", "stun", "poison"] else "poison", m.position, -2.0, 0.0)
	mp.mob_status(m, st, m.status[st])
	var names = {"freeze": "Eingefroren!", "stun": "Betäubt!", "poison": "Vergiftet!", "blind": "Geblendet!", "silence": "Verstummt!", "sleep": "Schläft!", "curse": "Verflucht!"}
	float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y - 14)), names.get(st, st), Color(0.7, 0.9, 1), 0.8)
	if st in ["freeze", "stun", "sleep"]:
		m.stop()
	return true


func inflict_player(st: String, chance: float, dur: float) -> bool:
	## Zustand auf den Spieler – Karten-Immunität und RO-Widerstand (VIT/INT/MDEF/LUK)
	if Game.god or bool(Game.D.get("immune", {}).get(st, false)):
		return false
	var S: Dictionary = Game.D.s
	var res: float = status_resist(st, S.vit, Game.D.mdef, S.luk, S.int)
	if randf() * 100.0 >= chance * res:
		return false
	Game.status[st] = Game.now() + dur * max(0.3, res)
	var names = {"freeze": "Eingefroren!", "stun": "Betäubt!", "poison": "Vergiftet!", "blind": "Geblendet!", "silence": "Verstummt!", "sleep": "Eingeschlafen!", "curse": "Verflucht!"}
	float_text(Vector3(player.position.x, player.position.y, -(-80)), names.get(st, st), Color(1, 0.85, 0.5))
	Game.msg.emit("Zustand: %s" % DB.STATUS_NAMES.get(st, st), Color(0.85, 0.6, 1))
	snd(st if st in ["freeze", "stun", "poison"] else "poison", player.position)
	if st in ["freeze", "stun", "sleep"]:
		player.stop()
	Game.changed.emit()
	return true


func magic_damage(m, mod: float, elem: int) -> int:
	## Magie nach RO: MATK (Spanne) × Skill% → harte MDEF (%) und weiche MDEF (INT + VIT/2) → × Element
	var D: Dictionary = Game.D
	var matk = randi_range(D.matk_min, max(D.matk_min, D.matk_max))
	var dmg = matk * mod / 100.0
	dmg = dmg * (100.0 - min(m.d.mdef, 99)) / 100.0 - (m.d.int + m.d.vit / 2)
	var ee: Array = mob_element(m)
	var ef: int = DB.elem(elem, ee[0], ee[1])
	dmg *= ef / 100.0
	dmg *= 1.0 + D.dmg_pct / 100.0
	if ef <= 0:
		return 0
	return max(1, int(dmg))


func player_auto_attack(m) -> void:
	if m is RemotePlayer:
		if duel.is_foe(m):
			duel.auto_attack(m)
		else:
			player.target = null
		return
	if not Game.use_arrow():
		player.target = null
		player.stop()
		return
	mp.send_act("atk", m)
	var r = phys_damage(m)
	snd(swing_snd(), player.position, -3.0)
	var bow: bool = Game.D.wtype == "bow"
	if bow:
		_arrow(player.position, m.position)
	elif not r.miss:
		FX.make(fx_layer, "slash", Vector3(m.position.x, m.position.y, -(-20))).life = 0.2
	if r.miss:
		float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y)), "MISS", Color(0.8, 0.8, 0.85))
		snd("miss", m.position, -5.0)
		m.take_hit(0)
		return
	var hs := "hit_crit" if r.crit else hit_snd()
	if r.crit:
		hitstop(0.085)
		view3d.add_shake(0.08)
	var mm0 = m
	get_tree().create_timer(0.17 if bow else 0.04).timeout.connect(func():
		if is_instance_valid(mm0):
			snd(hs, mm0.position, 0.0 if not r.crit else 2.0)
			if randf() < 0.55:
				mob_snd(mm0, "hurt", -5.0))
	var dmg: int = r.dmg
	# Ladung durch Treffer und kritische Treffer
	_charge_fx(Game.try_charge("hit"))
	if r.crit:
		_charge_fx(Game.try_charge("crit"))
	# Procs aus Passiven (Wirbelfäuste, Zwillingsstich …): zusätzliche Treffer
	var dbl = false
	for pr in Game.D.get("procs", []):
		if randf() * 100.0 < float(pr.chance):
			var extra := 0
			for k in int(pr.hits):
				var rp = phys_damage(m, float(pr.mod), -1, 0, 0, 0, false)
				if not rp.miss:
					extra += rp.dmg
			if int(pr.hits) == 1:
				dmg += extra
				dbl = true
			else:
				dmg = extra
				float_text(Vector3(m.position.x, m.position.y, -(-m.size_px.y - 16)), str(pr.label), Color(1, 0.9, 0.6), 0.8)
			break
	# Gelegenheit (Halunke): nebenbei stehlen
	if float(Game.D.get("proc_steal", 0)) > 0 and not m.stolen and randf() * 100.0 < float(Game.D.proc_steal):
		_steal(max(1, Game.skill_lv("th_steal")), m)
	apply_mob_damage(m, dmg, r.crit, false, dbl)
	# Falke (Falkenbund)
	if bow and float(Game.D.get("falcon_chance", 0)) > 0 and not m.dead and randf() * 100.0 < float(Game.D.falcon_chance) + Game.D.s.luk / 5.0:
		var fd = falcon_damage(m)
		var mm = m
		falcon_strike(m)
		get_tree().create_timer(0.25).timeout.connect(func():
			if is_instance_valid(mm) and not mm.dead:
				float_text(Vector3(mm.position.x, mm.position.y, -(-mm.size_px.y - 22)), "Falke!", Color(0.6, 1, 1), 0.8)
				apply_mob_damage(mm, fd, false))


func apply_mob_damage(m, dmg: int, crit: bool, silent: bool = false, double: bool = false) -> void:
	if m.dead:
		return
	if dmg > 0 and m.mark_until > Time.get_ticks_msec():
		dmg = int(dmg * (1.0 + m.mark_pct / 100.0))
	if ui and ui.one_hit and dmg > 0:
		dmg = max(dmg, m.hp)
	if dmg > 0 and m.has_meta("sim"):
		m.set_meta("sim", int(m.get_meta("sim")) + dmg)  # Balancing-Simulation
	if not silent:
		var col = Color(1, 1, 1)
		var sz = 1.0
		if crit:
			col = Color(1, 0.85, 0.2)
			sz = 1.35
		var txt = str(dmg)
		if double:
			txt = "%d ×2" % dmg
		float_text(Vector3(m.position.x + (randf_range(-6, 6)), m.position.y, -(-m.size_px.y)), txt, col, sz)
		if crit:
			if view3d:
				view3d.add_shake(0.07)
			var b = FX.make(fx_layer, "burst", Vector3(m.position.x, m.position.y, -(-m.size_px.y / 2)))
			b.color = Color(1, 0.4, 0.2)
			b.radius = 22
			b.life = 0.25
	if not mp.is_host():
		# Ein anderer Spieler ist Host: Treffer melden, Monster stirbt erst auf seine Bestätigung
		m.hp = max(1, m.hp - dmg)
		m.hurt_flash = 0.12
		m.aggro_on = true
		mp.remote_hit(m, dmg)
	else:
		m.take_hit(dmg)
		mp.mob_hp(m)
	if Game.D.lifesteal > 0 and dmg > 0:
		var ls = int(dmg * Game.D.lifesteal / 100.0)
		if ls > 0:
			Game.P.hp = min(Game.D.maxhp, int(Game.P.hp) + ls)
			Game.changed.emit()
	if m.dead:
		_kill(m)


# ---------------------------------------------------------------- Monster-KI (Skills wie in RO)
func mob_try_skill(m) -> bool:
	## Wählt einen Monster-Skill (Chance, HP-Schwelle, Abklingzeit). true = Skill eingesetzt.
	var ai: Array = m.d.get("ai", [])
	if ai.is_empty() or m.tgt == null or not is_instance_valid(m.tgt) or m.has_status("silence"):
		return false
	var hpf: float = float(m.hp) / max(1.0, float(m.d.hp))
	var now := Time.get_ticks_msec() / 1000.0
	var local: bool = m.tgt == player
	for sk in ai:
		var key: String = str(sk.id) + str(sk.get("name", ""))
		if hpf > float(sk.get("hp", 1.0)) or now < float(m.sk_cd.get(key, 0.0)):
			continue
		if randf() * 100.0 >= float(sk.get("chance", 20)):
			continue
		var dist: float = m.dist_tiles(m.tgt)
		match str(sk.id):
			"bolt":
				if not local or dist > float(sk.get("range", 6)) or not has_los(m.tile(), m.tgt.tile()):
					continue
			"stomp":
				if not local or dist > float(sk.get("radius", 1)) + 0.5:
					continue
			"bash":
				if not local or dist > float(m.d.range) + 1.0:
					continue
			"blink":
				if dist < 3.0:
					continue
			"summon":
				var alive := 0
				for o in mobs:
					if not o.dead and o.master == m:
						alive += 1
				if alive >= int(sk.get("max", 4)):
					continue
		m.sk_cd[key] = now + float(sk.get("cd", 8))
		_mob_use(m, sk)
		return true
	return false


func _mob_use(m, sk: Dictionary) -> void:
	var nm: String = str(sk.get("name", ""))
	var top := Vector3(m.position.x, m.position.y, m.size_px.y + 16)
	match str(sk.id):
		"bolt":
			m.stop()
			m.casting = {"sk": sk, "t": 0.0, "total": float(sk.get("cast", 1.0))}
			float_text(top, nm + "…", Color(1, 0.85, 0.5), 0.8)
			snd(DB.CAST_SFX[int(sk.get("el", 0))], m.position, -4.0, 0.02)
		"stomp":
			float_text(top, nm + "!", Color(1, 0.7, 0.5), 0.9)
			var b = FX.make(fx_layer, "burst", m.position)
			b.color = DB.ELEMENT_COLORS[int(sk.get("el", 0))]
			b.radius = (float(sk.get("radius", 1)) + 0.5) * T
			b.life = 0.5
			snd("aoe_earth" if int(sk.get("el", 0)) == 2 else "aoe_storm", m.position, -2.0)
			if view3d:
				view3d.add_shake(0.12)
			if m.dist_tiles(player) <= float(sk.get("radius", 1)) + 0.5:
				_mob_skill_hit(m, sk)
		"bash":
			m.bash = float(sk.get("mult", 2.0))
			m.bash_status = str(sk.get("status", ""))
			m.attack_t = 0.0
			float_text(top, nm + "!", Color(1, 0.6, 0.5), 0.9)
		"heal":
			var hv: int = int(m.d.hp * float(sk.get("pct", 15)) / 100.0)
			m.hp = min(int(m.d.hp), m.hp + hv)
			mp.mob_hp(m)
			float_text(top, "+%d" % hv, Color(0.5, 1, 0.5), 0.9)
			FX.make(fx_layer, "heal", m.position)
		"rage":
			m.status["rage"] = float(sk.get("dur", 12))
			mp.mob_status(m, "rage", float(sk.get("dur", 12)))
			float_text(top, nm + "!", Color(1, 0.35, 0.3), 1.0)
		"guard":
			m.status["guard"] = float(sk.get("dur", 8))
			mp.mob_status(m, "guard", float(sk.get("dur", 8)))
			float_text(top, nm + "!", Color(0.7, 0.85, 1), 0.9)
		"teleport":
			var t: Vector2i = gen.random_floor(Vector2(m.tile()), 6.0)
			FX.make(fx_layer, "burst", m.position).color = Color(0.8, 0.7, 1)
			m.position = Actor.tile_center(t)
			m.stop()
			m.aggro_on = false
			m.tgt = null
			if player.target == m:
				player.target = null
			snd("warp", m.position, -6.0)
			mp.mob_moved(m)
		"blink":
			var pt: Vector2i = m.tgt.tile()
			for k in 12:
				var q := pt + Vector2i(randi_range(-1, 1), randi_range(-1, 1))
				if q != pt and astar.is_in_boundsv(q) and not astar.is_point_solid(q):
					FX.make(fx_layer, "burst", m.position).color = Color(0.5, 0.4, 0.7)
					m.position = Actor.tile_center(q)
					m.stop()
					mp.mob_moved(m)
					break
			float_text(top, nm + "!", Color(0.8, 0.7, 1), 0.9)
		"summon":
			float_text(top, nm + "!", Color(1, 0.8, 0.4), 1.1)
			Game.msg.emit("%s ruft Verstärkung!" % m.d.name, Color(1, 0.75, 0.4))
			for k in int(sk.get("n", 2)):
				var s2 = spawn_mob_near(str(sk.mob), m.tile())
				if s2:
					s2.master = m
					s2.aggro_on = true
					s2.tgt = m.tgt


func mob_cast_done(m, c: Dictionary) -> void:
	if m.dead or m.tgt == null or not is_instance_valid(m.tgt) or m.tgt != player or player.dead:
		return
	var sk: Dictionary = c.sk
	var f = FX.make(fx_layer, "proj", Vector3(m.position.x, m.position.y, m.size_px.y / 2))
	f.from = m.position
	f.from_h = m.size_px.y / 2
	f.to = player.position
	f.to_h = 26
	f.life = 0.3
	f.color = DB.ELEMENT_COLORS[int(sk.get("el", 0))]
	f.size = 1.2
	float_text(Vector3(m.position.x, m.position.y, m.size_px.y + 16), str(sk.get("name", "")) + "!", Color(1, 0.85, 0.5), 0.9)
	var mm = m
	get_tree().create_timer(0.3).timeout.connect(func():
		if is_instance_valid(mm) and not mm.dead and not player.dead:
			_mob_skill_hit(mm, sk))


func _mob_skill_hit(m, sk: Dictionary) -> void:
	## Magischer Monsterschaden: MDEF (hart %) und INT (weich), Element gegen Rüstungselement, Kartenresistenzen
	if Game.god:
		float_text(Vector3(player.position.x, player.position.y, 60), "0", Color(0.8, 0.8, 1))
		return
	var el: int = int(sk.get("el", 0))
	var dmg: float = randi_range(int(m.d.atk1), int(m.d.atk2)) * float(sk.get("mult", 1.5))
	dmg = dmg * (100.0 - min(Game.D.mdef, 90)) / 100.0 - Game.D.s.int / 2.0
	dmg *= DB.elem(el, int(Game.D.get("armor_el", 0)), 1) / 100.0
	dmg *= (1.0 - min(95, int(Game.D.ele_res.get(el, 0))) / 100.0) * (1.0 - min(95, int(Game.D.race_res.get(m.d.race, 0))) / 100.0)
	var out: int = max(1, int(dmg)) if DB.elem(el, int(Game.D.get("armor_el", 0)), 1) > 0 else 0
	Game.P.hp = int(Game.P.hp) - out
	Game.status.erase("sleep")
	snd("player_hurt", player.position, -1.0)
	float_text(Vector3(player.position.x + randf_range(-6, 6), player.position.y, 60), str(out), Color(1, 0.45, 0.8))
	player.view.modulate = Color(1.6, 0.6, 0.6)
	if sk.has("status"):
		inflict_player(str(sk.status), 40.0, 4.0)
	if int(Game.P.hp) <= 0:
		_player_die()
	Game.changed.emit()


func mob_assist(m) -> void:
	## Rudeltiere wie in RO: Artgenossen in der Nähe greifen mit an
	for o in mobs:
		if o == m or o.dead or o.aggro_on or not o.d.get("assist", false):
			continue
		if o.d.id == m.d.id and o.dist_tiles(m) <= 7:
			o.aggro_on = true
			o.tgt = player


func nearest_item(pos: Vector2, tiles: float):
	var best = null
	var bd := tiles * T
	for it in items:
		if is_instance_valid(it):
			var dd: float = it.position.distance_to(pos)
			if dd < bd:
				bd = dd
				best = it
	return best


func mob_pickup(m, it) -> void:
	if not is_instance_valid(it):
		return
	m.loot.append([it.item_id, it.amount])
	items.erase(it)
	it.queue_free()
	float_text(Vector3(m.position.x, m.position.y, m.size_px.y + 10), "*schnapp*", Color(1, 0.9, 0.6), 0.7)


func _kill(m) -> void:
	## Nur der Host entscheidet über den Tod eines Monsters.
	for lt in m.loot:
		drop_item(str(lt[0]), int(lt[1]), m.position)
	m.loot.clear()
	mp.mob_died(m)
	resolve_kill(m, m.dealers)


func resolve_kill(m, dealers: Dictionary) -> void:
	if player.target == m:
		player.target = null
	mob_snd(m, "die", 0.0 if not m.d.get("mvp", false) else 4.0)
	var md: Dictionary = m.d
	var share := mp.exp_share(dealers)
	if share > 0.0:
		quests.on_kill(md.id)
		SteamApi.unlock("FIRST_KILL")
		Game.P.kills = int(Game.P.kills) + 1
		Game.gain_exp(max(1, int(md.exp * share)), max(1, int(md.jexp * share)))
	if mp.is_host() and not m.no_respawn:
		var delay = 300.0 if md.get("mvp", false) else randf_range(8.0, 16.0)
		respawns.append({"id": md.id, "t": delay})
	if not mp.is_top_dealer(dealers):
		Game.changed.emit()
		return
	# Drops (nur für den Spieler mit dem meisten Schaden)
	for dr in md.drops:
		if randf() * 100.0 < float(dr[1]):
			drop_item(dr[0], 1, m.position)
	var card_rate: float = float(md.get("card_rate", 0.4)) * (ui.cheat_card_rate if ui else 1.0)
	if randf() * 100.0 < card_rate:
		drop_item("card_" + md.id, 1, m.position)
		Game.msg.emit("Eine %s-Karte ist gefallen!" % md.name, Color(0.85, 0.7, 1))
	if md.get("mvp", false):
		Game.P.mvp = int(Game.P.mvp) + 1
		if view3d:
			view3d.add_shake(0.45)
		SteamApi.unlock("MVP")
		Game.msg.emit("MVP! Du hast den %s besiegt!" % md.name, Color(1, 0.8, 0.2))
		mp.announce("MVP! %s hat den %s besiegt!" % [Game.P.name, md.name])
		Audio.jingle("mvp")
		float_text(Vector3(player.position.x, player.position.y, -(-90)), "MVP!", Color(1, 0.8, 0.2), 2.0)
		Game.add_item("ore", 5, false)
		Game.add_item("pot_white", 5, false)
		FX.make(fx_layer, "levelup", player.position)
	Game.changed.emit()


func mob_attack(m) -> void:
	if player.dead:
		return
	if Game.god:
		mob_snd(m, "attack", -3.0)
		float_text(Vector3(player.position.x, player.position.y, -(-60)), "0", Color(0.8, 0.8, 1))
		return
	var md: Dictionary = m.d
	mob_snd(m, "attack", -3.0)
	if md.get("ranged", false) or md.range > 1:
		var f = FX.make(fx_layer, "proj", Vector3(m.position.x, m.position.y, -(-m.size_px.y / 2)))
		f.from = m.position
		f.from_h = m.size_px.y / 2
		f.to = player.position
		f.to_h = 26
		f.life = 0.25
		f.color = DB.ELEMENT_COLORS[md.el]
		f.size = 0.8
	# Perfektes Ausweichen
	if randf() * 100.0 < Game.D.pdodge:
		float_text(Vector3(player.position.x, player.position.y, -(-60)), "Glück!", Color(0.6, 1, 0.9))
		_charge_fx(Game.try_charge("dodge"))
		return
	var attackers = 0
	for o in mobs:
		if not o.dead and o.aggro_on and o.dist_tiles(player) <= 2:
			attackers += 1
	var flee: float = Game.D.flee * (1.0 - max(0, attackers - 2) * 0.1)
	if Game.has_status("blind"):
		flee *= 0.75
	var mob_hit: float = (md.lv + md.dex) * (0.75 if m.has_status("blind") else 1.0)
	var hit_ch: float = clamp(80.0 + mob_hit - flee, 5.0, 95.0)
	if Game.has_status("sleep") or Game.has_status("stun") or Game.has_status("freeze"):
		hit_ch = 100.0
	if randf() * 100.0 >= hit_ch:
		float_text(Vector3(player.position.x, player.position.y, -(-60)), "MISS", Color(0.7, 0.9, 1))
		snd("miss", player.position, -6.0)
		_charge_fx(Game.try_charge("dodge"))
		return
	var ranged_mob: bool = md.get("ranged", false) or int(md.range) > 1
	# Blocken (Wächterhaltung/Klingenabwehr) gegen Nahkampftreffer
	if not ranged_mob and float(Game.D.get("block", 0)) > 0 and randf() * 100.0 < float(Game.D.block):
		float_text(Vector3(player.position.x, player.position.y, -(-60)), "Geblockt!", Color(0.8, 0.9, 1))
		snd("hit_metal", player.position, -3.0)
		return
	var dmg = float(randi_range(md.atk1, md.atk2))
	if m.has_status("stripw"):
		dmg *= 0.75
	if m.has_status("rage"):
		dmg *= 1.5
	if m.bash > 0.0:
		dmg *= m.bash
		m.bash = 0.0
	if ranged_mob:
		dmg *= 1.0 - min(90.0, float(Game.D.get("rng_res", 0))) / 100.0
	# RO: VIT-DEF = VIT/2 + Zufall(VIT×0,3 … max(VIT×0,3, VIT²/150 − 1))
	var v: int = Game.D.s.vit
	var lo: int = int(v * 0.3)
	var vdef: int = v / 2 + randi_range(lo, max(lo, int(v * v / 150.0) - 1))
	dmg = dmg * (100.0 - min(Game.D.def, 99)) / 100.0 - vdef
	var aen: int = int(md.get("atk_el", 0))
	dmg *= DB.elem(aen, int(Game.D.get("armor_el", 0)), 1) / 100.0
	# Karten: weniger Schaden von Rasse / Element (Schild- und Umhangkarten)
	dmg *= (1.0 - min(95, int(Game.D.race_res.get(md.race, 0))) / 100.0) * (1.0 - min(95, int(Game.D.ele_res.get(aen, 0))) / 100.0)
	if m.has_status("curse"):
		dmg *= 0.75
	dmg -= int(Game.D.get("def_race", {}).get(md.race, 0))
	var out: int = max(1, int(dmg))
	if Game.barrier > 0:
		var ab: int = min(Game.barrier, out)
		Game.barrier -= ab
		out -= ab
		if Game.barrier <= 0:
			Game.msg.emit("Dein Lichtschild ist zerbrochen.", Color(1, 1, 0.7))
		player.queue_redraw()
	Game.P.hp = int(Game.P.hp) - out
	if view3d and out > Game.D.maxhp * 0.12:
		view3d.add_shake(0.12 + min(0.2, float(out) / Game.D.maxhp * 0.5))
	snd("player_hurt" if out > 0 else "hit_metal", player.position, -1.0)
	float_text(Vector3(player.position.x + (randf_range(-6, 6)), player.position.y, -(-60)), str(out), Color(1, 0.35, 0.35))
	player.view.modulate = Color(1.6, 0.6, 0.6)
	if player.sitting:
		player.stand_up()
	if m.bash_status != "":
		inflict_player(m.bash_status, 50.0, 6.0)
		m.bash_status = ""
	# Schlaf endet bei Schaden
	if Game.status.has("sleep") and out > 0:
		Game.status.erase("sleep")
	# Monster-Statuseffekte aus den Monsterdaten (Widerstand wie in RO, Karten-Immunität)
	if md.has("inflict"):
		inflict_player(str(md.inflict[0]), float(md.inflict[1]), float(md.inflict[2]))
	if md.id == "kristallwyrm" and randf() < 0.15:
		_wyrm_breath(m)
	if int(Game.P.hp) <= 0:
		_player_die()
	Game.changed.emit()


func _wyrm_breath(m) -> void:
	snd("aoe_storm", player.position, 0.0)
	var b = FX.make(fx_layer, "burst", player.position)
	b.color = Color(0.6, 0.85, 1)
	b.radius = 90
	b.life = 0.6
	var dmg = int(randi_range(m.d.atk1, m.d.atk2) * 1.5 * (100.0 - Game.D.mdef) / 100.0 \
		* DB.elem(1, int(Game.D.get("armor_el", 0)), 1) / 100.0 * (1.0 - min(95, int(Game.D.ele_res.get(1, 0))) / 100.0)
		* (1.0 - min(95, int(Game.D.race_res.get("drache", 0))) / 100.0))
	Game.P.hp = int(Game.P.hp) - dmg
	float_text(Vector3(player.position.x, player.position.y, -(-80)), "Frostatem %d" % dmg, Color(0.6, 0.85, 1), 1.2)


func _player_die() -> void:
	Game.P.hp = 0
	player.dead = true
	player.stop()
	player.target = null
	player.action = {}
	player.cancel_cast()
	Game.msg.emit("Du wurdest besiegt...", Color(1, 0.4, 0.4))
	Audio.ui("player_die")
	Audio.jingle("death")
	for m in mobs:
		m.aggro_on = false
		m.stop()
	ui.show_death()


func respawn() -> void:
	Game.death_penalty()
	Game.status.clear()
	Game.barrier = 0
	Game.calc()
	Game.P.hp = max(1, Game.D.maxhp / 2)
	Game.P.sp = max(1, Game.D.maxsp / 2)
	load_map(Game.P.save_map, "", Vector2i(int(Game.P.save_x), int(Game.P.save_y)))


func _on_level_up(kind: String) -> void:
	Audio.jingle("levelup" if kind == "base" else "jobup")
	if mp.active():
		Net.send(mp.map_ch, "lvl", {})
		mp.retrack()
	if player:
		var f = FX.make(fx_layer, "levelup", player.position)
		f.life = 1.4
		float_text(Vector3(player.position.x, player.position.y, -(-95)), "Base Level Up!" if kind == "base" else "Job Level Up!",
			Color(1, 0.9, 0.3) if kind == "base" else Color(1, 0.75, 0.45), 1.4)


func float_text(p, s: String, c: Color, size: float = 1.0) -> void:
	var f = FX.make(fx_layer, "text", p)
	f.text = s
	f.color = c
	f.size = size
	f.life = 1.0
	f.vel = Vector2(randf_range(-30, 30), -210)


var dialogs = Dialogs.new()


func talk(npc: NPC) -> void:
	dialogs.start(npc.npc_id, self, ui)


func all_players() -> Array:
	var out: Array = [player]
	for r in mp.remotes.values():
		if is_instance_valid(r):
			out.append(r)
	return out


func player_say(text: String) -> void:
	player.say(text)


# ---------------------------------------------------------------- Haustiere
func spawn_pet() -> void:
	if pet and is_instance_valid(pet):
		pet.queue_free()
	pet = null
	var pd: Dictionary = Game.P.get("pet", {})
	if pd.is_empty() or not DB.PETS.has(str(pd.get("mob", ""))):
		return
	pet = Pet.new()
	pet.world = self
	pet.position = player.position + Vector2(-T * 0.8, T * 0.4)
	entities.add_child(pet)
	pet.setup(str(pd.mob), player, str(pd.get("name", DB.MOBS[pd.mob].name)), true)


func try_tame(m, tame_id: String) -> void:
	if m.dead or player.dead:
		return
	var it: Dictionary = DB.item(tame_id)
	var want: String = it.get("tame", "")
	if Game.find_item(tame_id) < 0:
		return
	if m.d.id != want:
		Game.msg.emit("%s wirkt nur auf %s." % [it.name, DB.MOBS[want].name], Color(1, 0.7, 0.5))
		Audio.ui("ui_error", -4.0)
		return
	if player.position.distance_to(m.position) > T * 9:
		Game.msg.emit("Das Monster ist zu weit weg.", Color(1, 0.7, 0.5))
		return
	Game.remove_item(tame_id, 1)
	player.face_towards(m.position)
	Audio.sfx("pet_tame_try", m.position, -2.0)
	var hp_ratio: float = float(m.hp) / max(1.0, float(m.d.hp))
	# Wie in RO: je weniger HP das Monster hat, desto höher die Chance; Glück hilft ein bisschen
	var chance: float = float(DB.PETS[want].rate) * (1.5 - hp_ratio) + float(Game.D.s.luk) * 0.1
	if Game.god:
		chance = 100.0
	var f = FX.make(fx_layer, "buff", m.position)
	f.color = Color(1, 0.75, 0.9)
	if randf() * 100.0 < chance:
		_tame_success(m)
	else:
		Game.msg.emit("Das Zähmen ist fehlgeschlagen! (Chance %.0f%%)" % clamp(chance, 0, 100), Color(1, 0.6, 0.5))
		float_text(Vector3(m.position.x, m.position.y, 60), "Fehlgeschlagen", Color(1, 0.6, 0.5))
		get_tree().create_timer(0.35).timeout.connect(func(): Audio.ui("pet_tame_fail", -3.0))
		if not m.remote:
			m.aggro_on = true
			m.tgt = player


func _tame_success(m) -> void:
	var mid: String = m.d.id
	remove_tamed_mob(m)
	mp.mob_tamed(m)
	var pd = {"mob": mid, "name": DB.MOBS[mid].name, "int": 250, "hunger": 100, "renamed": false}
	Game.add_item("egg_" + mid, 1, false, {"pet": pd})
	Game.msg.emit("Gezähmt! Du hast ein %s-Ei erhalten. Benutze es im Inventar, um es auszubrüten." % DB.MOBS[mid].name, Color(1, 0.85, 0.5))
	float_text(Vector3(m.position.x, m.position.y, 60), "Gezähmt!", Color(1, 0.85, 0.4), 1.6)
	FX.make(fx_layer, "levelup", m.position)
	get_tree().create_timer(0.3).timeout.connect(func(): Audio.ui("pet_tame_ok", -2.0))


func remove_tamed_mob(m) -> void:
	## Gezähmtes Monster verschwindet ohne EXP und Beute; der Host plant den Respawn.
	if m.dead:
		return
	m.hp = 0
	m.dead = true
	m.label.visible = false
	if player.target == m:
		player.target = null
	if mp.is_host():
		respawns.append({"id": m.d.id, "t": randf_range(8.0, 16.0)})


func hatch_egg(idx: int) -> void:
	if not Game.P.get("pet", {}).is_empty():
		Game.msg.emit("Du hast bereits ein Haustier dabei. Schicke es erst ins Ei zurück.", Color(1, 0.7, 0.5))
		Audio.ui("ui_error", -4.0)
		return
	var e: Dictionary = Game.P.inv[idx]
	var mid: String = DB.item(e.id).egg
	var pd: Dictionary = e.get("pet", {}).duplicate()
	if pd.is_empty():
		pd = {"mob": mid, "name": DB.MOBS[mid].name, "int": 250, "hunger": 100, "renamed": false}
	Game.remove_index(idx, 1)
	Game.P.pet = pd
	SteamApi.unlock("PET")
	spawn_pet()
	if pet:
		pet.hop = 0.5
		pet.show_emote("ex")
	Audio.ui("pet_hatch", -2.0)
	FX.make(fx_layer, "heal", player.position)
	Game.msg.emit("%s ist geschlüpft! (Haustier-Fenster: J)" % pd.name, Color(1, 0.85, 0.5))
	Game.calc()
	Game.changed.emit()


func return_pet() -> void:
	var pd: Dictionary = Game.P.get("pet", {})
	if pd.is_empty():
		return
	if not Game.add_item("egg_" + str(pd.mob), 1, true, {"pet": pd}):
		return
	Game.P.pet = {}
	if pet and is_instance_valid(pet):
		FX.make(fx_layer, "buff", pet.position).color = Color(1, 0.9, 0.7)
		pet.queue_free()
	pet = null
	Audio.ui("pet_return", -3.0)
	Game.msg.emit("%s ist ins Ei zurückgekehrt." % pd.name, Color(0.8, 0.85, 1))
	Game.calc()
	Game.changed.emit()


func hunger_name(h: int) -> String:
	if h <= 10:
		return "Am Verhungern"
	if h <= 25:
		return "Sehr hungrig"
	if h <= 75:
		return "Hungrig" if h <= 50 else "Zufrieden"
	if h <= 90:
		return "Satt"
	return "Vollgefressen"


func feed_pet(idx: int = -1) -> void:
	var pd: Dictionary = Game.P.get("pet", {})
	if pd.is_empty() or pet == null:
		Game.msg.emit("Du hast kein Haustier dabei.", Color(1, 0.7, 0.5))
		return
	var food: String = DB.PETS[pd.mob].food
	if idx < 0:
		idx = Game.find_item(food)
	if idx < 0 or Game.P.inv[idx].id != food:
		var fname: String = DB.item(food).name
		Game.msg.emit("%s frisst nur %s." % [pd.name, fname], Color(1, 0.7, 0.5))
		Audio.ui("ui_error", -4.0)
		return
	Game.remove_index(idx, 1)
	var h := int(pd.hunger)
	var gain := 0
	if h > 90:
		gain = -100   # Überfüttert: Haustier ist genervt
	elif h > 75:
		gain = -20
	elif h > 25:
		gain = 30
	else:
		gain = 60
	pd.hunger = min(100, h + 20)
	pd.int = clamp(int(pd.int) + gain, 0, 1000)
	pet.hop = 0.5
	Audio.ui("pet_eat", -2.0)
	if gain > 0:
		pet.show_emote("lv")
		get_tree().create_timer(0.7).timeout.connect(func(): Audio.ui("pet_happy", -6.0))
		pet.say(["Mmmh!", "Lecker!", "*schmatz*"][randi() % 3], 2.0)
	else:
		pet.show_emote("dots")
		pet.say("Zu viel...", 2.0)
		Game.msg.emit("%s ist überfüttert – die Treue sinkt!" % pd.name, Color(1, 0.6, 0.5))
	Game.calc()
	Game.changed.emit()


func pet_perform() -> void:
	if pet == null:
		return
	pet.hop = 0.5
	var lines: Array = DB.PETS[pet.mob_id].talk
	pet.say(lines[randi() % lines.size()], 2.5)
	var pd: Dictionary = Game.P.pet
	pet.show_emote("lv" if int(pd.int) >= 750 else ("heh" if int(pd.int) >= 250 else "dots"))
	Audio.ui("pet_happy", -6.0)


func _pet_tick(delta: float) -> void:
	var pd: Dictionary = Game.P.get("pet", {})
	if pd.is_empty():
		return
	pet_t += delta
	if pet_t < 30.0:
		return
	pet_t = 0.0
	pd.hunger = max(0, int(pd.hunger) - 1)
	if int(pd.hunger) == 25 and pet:
		pet.say("Hunger...", 3.0)
		Game.msg.emit("%s hat Hunger! Füttere es mit %s." % [pd.name, DB.item(DB.PETS[pd.mob].food).name], Color(1, 0.85, 0.5))
	if int(pd.hunger) <= 10:
		var before := int(pd.int)
		pd.int = max(0, int(pd.int) - 20)
		if before >= 750 and int(pd.int) < 750:
			Game.calc()
		if int(pd.int) <= 0:
			Game.msg.emit("%s ist vor Hunger weggelaufen..." % pd.name, Color(1, 0.5, 0.45))
			Game.P.pet = {}
			if pet:
				pet.queue_free()
			pet = null
			Game.calc()
	Game.changed.emit()


# ---------------------------------------------------------------- Falke, Gier
func falcon_damage(m) -> int:
	## Falkenschlag wie Blitz Beat: Schaden nach DEX/INT, ignoriert FLEE und DEF.
	var base: int = 80 + Game.D.s.dex / 10 * 2 + Game.D.s.int / 2 * 2 + int(Game.D.get("falcon_atk", 0))
	return int(base * randf_range(0.9, 1.1) * DB.elem(0, mob_element(m)[0], mob_element(m)[1]) / 100.0)


signal falcon_dive(target_pos: Vector2)


func falcon_strike(m) -> void:
	falcon_dive.emit(m.position)
	if view3d:
		view3d.falcon_dive_to(player, m.position)
	mp.send_act("falcon", m, {})
	snd("hit_wind", m.position, -2.0)


func _greed() -> void:
	var n := 0
	for it in items.duplicate():
		if is_instance_valid(it) and it.position.distance_to(player.position) <= T * 2.5:
			var before := items.size()
			pickup(it)
			if items.size() < before:
				n += 1
	if n == 0:
		Game.msg.emit("Hier liegt nichts.", Color(0.8, 0.8, 0.85))


static func status_resist(st: String, vit: int, mdef: int, luk: int, int_: int) -> float:
	## Anteil, der vom Effekt durchkommt (RO: Gift/Betäubung über VIT, Frost über MDEF, dazu etwas LUK).
	var r := 0.0
	match st:
		"stun", "poison":
			r = vit / 100.0 + luk / 300.0
		"freeze":
			r = mdef / 100.0 + luk / 300.0
		"blind", "silence":
			r = (int_ + vit) / 200.0 + luk / 300.0
		"sleep":
			r = int_ / 100.0 + luk / 300.0
		"curse":
			r = luk / 100.0 + vit / 300.0
	return clamp(1.0 - r, 0.0, 1.0)
