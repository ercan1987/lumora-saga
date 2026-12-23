extends Node
## Skill-Balancing: jeder Beruf auf mehreren Levels gegen ein gleichstarkes Referenzmonster.
## Misst jeden Skill (Schaden pro Einsatz, Zeit, SP) mit den echten Formeln des Spiels und
## simuliert daraus 60 s Dauerkampf (bestes bezahlbares Mittel, sonst Grundangriff, SP-Regeneration).
## Ausgabe: BAL-Zeilen für tools/skills/report.py
var main
var w
var step := 0
var t := 0.0

const BUILD := {
	# Beruf: [Statuspriorität, Waffe, Schild]
	"swordman": [["str", "str", "dex", "vit", "agi"], "sword", false],
	"knight": [["str", "str", "dex", "vit", "agi"], "spear", false],
	"lordknight": [["str", "str", "dex", "vit", "agi"], "spear", false],
	"crusader": [["str", "vit", "dex", "str", "int"], "sword", true],
	"paladin": [["str", "vit", "dex", "str", "int"], "sword", true],
	"mage": [["int", "int", "dex", "dex", "vit"], "rod", false],
	"wizard": [["int", "int", "dex", "dex", "vit"], "rod", false],
	"highwizard": [["int", "int", "dex", "dex", "vit"], "rod", false],
	"sage": [["int", "int", "dex", "dex", "vit"], "book", false],
	"professor": [["int", "int", "dex", "dex", "vit"], "book", false],
	"archer": [["dex", "dex", "agi", "luk", "int"], "bow", false],
	"hunter": [["dex", "dex", "agi", "luk", "int"], "bow", false],
	"sniper": [["dex", "dex", "agi", "luk", "int"], "bow", false],
	"bard": [["dex", "dex", "agi", "int", "vit"], "instrument", false],
	"clown": [["dex", "dex", "agi", "int", "vit"], "instrument", false],
	"dancer": [["dex", "dex", "agi", "int", "vit"], "whip", false],
	"gypsy": [["dex", "dex", "agi", "int", "vit"], "whip", false],
	"acolyte": [["int", "dex", "vit", "int", "str"], "mace", false],
	"priest": [["int", "dex", "vit", "int", "str"], "mace", false],
	"highpriest": [["int", "dex", "vit", "int", "str"], "mace", false],
	"monk": [["str", "agi", "str", "dex", "vit"], "knuckle", false],
	"champion": [["str", "agi", "str", "dex", "vit"], "knuckle", false],
	"thief": [["agi", "str", "agi", "dex", "luk"], "dagger", false],
	"assassin": [["agi", "str", "agi", "luk", "dex"], "katar", false],
	"assassincross": [["agi", "str", "agi", "luk", "dex"], "katar", false],
	"rogue": [["str", "dex", "agi", "str", "luk"], "dagger", false],
	"stalker": [["str", "dex", "agi", "str", "luk"], "dagger", false],
	"merchant": [["str", "dex", "vit", "str", "agi"], "axe", false],
	"blacksmith": [["str", "dex", "vit", "str", "agi"], "axe", false],
	"whitesmith": [["str", "dex", "vit", "str", "agi"], "axe", false],
	"alchemist": [["str", "int", "dex", "vit", "str"], "axe", false],
	"creator": [["str", "int", "dex", "vit", "str"], "axe", false],
}
var cases: Array = []


func _ready() -> void:
	main = get_parent()
	Settings.screen_shake = false
	var only := ""
	var ref := OS.get_cmdline_user_args().has("--ref")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs="):
			only = a.substr(7)
	for j in BUILD:
		if only != "" and not j in only.split(","):
			continue
		var tier := int(DB.JOBS[j].tier)
		var lvs: Array = [15, 40] if tier == 1 else ([60, 80, 99] if tier == 2 else [99, 125, 150])
		if ref:
			lvs = [[40], [80], [125]][tier - 1]
		for L in lvs:
			cases.append([j, L])


func _wrl():
	for c in main.get_children():
		if c is World:
			return c
	return null


func _process(d: float) -> void:
	t += d
	if step == 0 and t > 0.5:
		Game.delete_save()
		Game.new_character("Sim", 0, {"str": 5, "agi": 5, "vit": 5, "int": 5, "dex": 5, "luk": 5})
		Game.P.map = "wiese"
		Game.P.x = 32
		Game.P.y = 24
		main.title.start_game.emit()
		step = 1
		t = 0
	elif step == 1 and t > 1.5:
		w = _wrl()
		w.ui.close_dialog()
		for m in w.mobs:
			m.set_process(false)
			m.set_physics_process(false)
			m.visible = false
		step = 2
		set_process(false)
		_run()


func _best(kind: String, slot: String, wtype: String, L: int) -> String:
	var best := ""
	var bv := -1
	for id in DB.ITEMS:
		var it: Dictionary = DB.ITEMS[id]
		if it.type != kind or int(it.get("lv", 1)) > L:
			continue
		if kind == "weapon" and it.get("wtype", "") != wtype:
			continue
		if kind == "armor" and it.get("slot", "") != slot:
			continue
		var v := int(it.get("atk", 0)) + int(it.get("matk", 0)) + int(it.get("def", 0)) * 10 + int(it.get("mdef", 0)) * 5
		if v > bv:
			bv = v
			best = id
	return best


func _mob_at(L: int) -> Dictionary:
	var d: Dictionary = DB.mob("gelblob").duplicate(true)
	var fl := float(L)
	d["lv"] = L
	d["hp"] = int(round(30.0 + pow(fl, 1.65) * 2.6))
	d["def"] = int(fl * 0.3)
	d["mdef"] = int(min(70.0, fl * 0.5))
	d["el"] = 0
	d["el_lv"] = 1
	d["race"] = "tier"
	d["size"] = 1
	for st in ["str", "agi", "vit", "int", "dex", "luk"]:
		d[st] = max(1, int(fl * 0.7 + 1))
	d["ai"] = []
	return d


func _setup(j: String, L: int) -> void:
	var tier := int(DB.JOBS[j].tier)
	Game.P.reborn = tier == 3
	Game.P.job = j
	Game.P.blv = L
	Game.P.jlv = int(DB.JOBS[j].job_max)
	Game.P.riding = false
	Game.P.has_cart = true
	var pts := 100 if tier == 3 else 48
	for l in range(2, L + 1):
		pts += l / 5 + 3
	Game.P.stats = {"str": 1, "agi": 1, "vit": 1, "int": 1, "dex": 1, "luk": 1}
	Game.P.spoints = pts
	var prio: Array = BUILD[j][0]
	var i := 0
	var fails := 0
	while fails < prio.size() and int(Game.P.spoints) >= 2:
		var k: String = prio[i % prio.size()]
		i += 1
		if Game.raise_stat(k):
			fails = 0
		else:
			fails += 1
	Game.P.skills = {"nv_basic": 9, "nv_firstaid": 1}
	for sk in Game.skill_list():
		if not DB.SKILLS[sk].get("granted", false):
			Game.P.skills[sk] = int(DB.SKILLS[sk].max)
	Game.P.equip = {}
	for s in DB.EQUIP_SLOTS:
		Game.P.equip[s] = null
	var wp := _best("weapon", "", str(BUILD[j][1]), L)
	if wp != "":
		Game.P.equip["weapon"] = {"id": wp, "n": 1, "ref": 4, "cards": []}
	for s in ["armor", "shoes", "garment", "head"]:
		var a := _best("armor", s, "", L)
		if a != "":
			Game.P.equip[s] = {"id": a, "n": 1, "ref": 4, "cards": []}
	if BUILD[j][2]:
		var sh := _best("armor", "shield", "", L)
		if sh != "":
			Game.P.equip["shield"] = {"id": sh, "n": 1, "ref": 4, "cards": []}
	Game.weight_bonus = 9999999
	Game.P.inv = [{"id": "am_arrow", "n": 5000}]
	Game.P.ammo = "am_arrow"
	for it in ["al_acidbottle", "al_firebottle", "pot_red", "pot_white", "m_redherb", "pot_blue"]:
		Game.add_item(it, 200, false)
	Game.P.gold = 99999999
	Game.status.clear()
	Game.buffs.clear()
	Game.spheres = 0
	Game.calc()
	if Game.skill_lv("kn_riding") > 0:
		Game.P.riding = true
		Game.calc()
	Game.P.hp = Game.D.maxhp
	Game.P.sp = Game.D.maxsp


func _dummies(L: int) -> Array:
	var out: Array = []
	for m in w.mobs.duplicate():
		if m.has_meta("sim"):
			w.mobs.erase(m)
			m.queue_free()
	var base: Vector2i = w.player.tile()
	for k in 3:
		var m = w.spawn_mob_near("gelblob", base + Vector2i(1, k - 1))
		m.position = Actor.tile_center(base + Vector2i(1, k - 1))
		m.d = _mob_at(L)
		m.hp = 1000000000
		m.set_process(false)
		m.set_physics_process(false)
		m.set_meta("sim", 0)
		out.append(m)
	return out


func _taken(ms: Array) -> Array:
	var a := 0
	for m in ms:
		a += int(m.get_meta("sim", 0))
	return [int(ms[0].get_meta("sim", 0)), a]


func _reset(ms: Array) -> void:
	for m in ms:
		m.set_meta("sim", 0)
		m.hp = 1000000000
		m.dead = false
		m.position = Actor.tile_center(w.player.tile() + Vector2i(1, ms.find(m) - 1))
		m.mark_until = 0
		m.status.clear()


func _flush() -> void:
	# verzögerte Treffer (Projektile, Mehrfachtreffer) abwarten
	Engine.time_scale = 20.0
	await get_tree().create_timer(1.6).timeout
	Engine.time_scale = 1.0


func _cast(sk: String, lv: int, tgt) -> void:
	var s: Dictionary = DB.SKILLS[sk]
	w.player.skill_delay = 0
	Game.P.sp = Game.D.maxsp
	Game.P.hp = Game.D.maxhp
	if s.type in ["buff", "aoe_self"] or s.get("self_center", false) or s.get("self", false) or w._is_self_special(s):
		w.finish_cast({"id": sk, "lv": lv, "target": null, "pos": w.player.position})
	elif s.type == "heal":
		w.finish_cast({"id": sk, "lv": lv, "target": null, "pos": w.player.position})
	else:
		w.finish_cast({"id": sk, "lv": lv, "target": tgt if not s.type in ["aoe_target", "magic_aoe"] else null, "pos": tgt.position})


func _ctime(sk: String, lv: int) -> Array:
	var s: Dictionary = DB.SKILLS[sk]
	var ct = DB.skill_val(s.get("cast"), lv) * (1.0 - min(Game.D.s.dex, 150) / 150.0) * (1.0 - min(90.0, float(Game.D.get("cast_red", 0))) / 100.0)
	var dl = max(0.3, DB.skill_val(s.get("delay"), lv) if s.has("delay") else 0.5)
	return [ct, dl]


func _run() -> void:
	w.ui.one_hit = false
	for cs in cases:
		var j: String = cs[0]
		var L: int = cs[1]
		_setup(j, L)
		var ms := _dummies(L)
		w.player.position = Actor.tile_center(w.player.tile())
		w.player.target = ms[0]
		# 1) Stärkungen einmal wirken (als ob sie dauerhaft gehalten werden) und deren Kosten merken
		var buff_t := 0.0
		var buff_sp := 0.0
		var actives: Array = []
		for sk in Game.skill_list():
			var s: Dictionary = DB.SKILLS[sk]
			var lv := Game.skill_lv(sk)
			if lv <= 0 or s.type in ["passive", "craft", "vending"] or s.get("granted", false):
				continue
			if s.type == "buff" and not s.get("target", "") == "other":
				var dur := float(DB.skill_val(s.get("dur"), lv))
				if dur <= 0:
					dur = 60.0
				if s.has("need_mount") and not Game.riding():
					continue
				if s.has("need") and not Game.D.wtype in s.need:
					continue
				_cast(sk, lv, ms[0])
				var tt := _ctime(sk, lv)
				buff_t += (tt[0] + tt[1]) / dur
				buff_sp += DB.skill_sp(sk, lv) / dur
				continue
			actives.append(sk)
		Game.calc()
		# 2) Grundangriff
		_reset(ms)
		var n_aa := 300
		for k in n_aa:
			Game.spheres = 0
			w.player_auto_attack(ms[0])
		await _flush()
		var aa := float(_taken(ms)[0]) / n_aa
		var adelay := float(Game.D.adelay)
		# Ladung durch Grundangriffe (pro Angriff)
		Game.spheres = 0
		var gain_hits := 0
		for k in 200:
			var before := Game.spheres
			Game.spheres = 0
			Game.try_charge("hit")
			gain_hits += Game.spheres
		Game.spheres = 0
		var opts: Array = [{"id": "AA", "d1": aa, "d3": aa, "t": adelay, "sp": 0.0, "use": 0}]
		var lines: Array = []
		for sk in actives:
			var s: Dictionary = DB.SKILLS[sk]
			var lv := Game.skill_lv(sk)
			if s.has("need") and not Game.D.wtype in s.need:
				lines.append("%s:needs_weapon" % sk)
				continue
			if s.get("need_shield", false) and not Game.has_shield():
				lines.append("%s:needs_shield" % sk)
				continue
			if s.get("need_mount", false) and not Game.riding():
				lines.append("%s:needs_mount" % sk)
				continue
			if s.type == "heal":
				Game.P.hp = 1
				w.player.skill_delay = 0
				Game.P.sp = Game.D.maxsp
				w.finish_cast({"id": sk, "lv": lv, "target": null, "pos": w.player.position})
				var tt := _ctime(sk, lv)
				lines.append("%s:heal=%d,t=%.2f,sp=%d" % [sk, int(Game.P.hp) - 1, tt[0] + tt[1], DB.skill_sp(sk, lv)])
				continue
			if s.type == "special" and not (s.has("mark")):
				lines.append("%s:special" % sk)
				continue
			# Schaden ohne Ladung
			var reps := 20
			_reset(ms)
			for k in reps:
				var need := int(s.get("charge_need", 0))
				Game.spheres = max(need, int(s.get("spheres", 0)))
				_cast(sk, lv, ms[0])
				_reset_pos(ms)
			await _flush()
			var tk := _taken(ms)
			var d1 := float(tk[0]) / reps
			var d3 := float(tk[1]) / reps
			# mit voller Ladung
			var d1c := d1
			if s.has("charge_use"):
				_reset(ms)
				for k in reps:
					Game.spheres = Game.charge_max()
					_cast(sk, lv, ms[0])
					_reset_pos(ms)
				await _flush()
				d1c = float(_taken(ms)[0]) / reps
			Game.spheres = 0
			var tt := _ctime(sk, lv)
			var tot: float = tt[0] + tt[1]
			var spc := DB.skill_sp(sk, lv)
			lines.append("%s:d1=%d,d3=%d,dch=%d,t=%.2f,sp=%d,dps=%d" % [sk, int(d1), int(d3), int(d1c), tot, spc, int(d1 / tot)])
			if d1 > 0 or d3 > 0:
				opts.append({"id": sk, "d1": d1, "d3": d3, "t": tot, "sp": float(spc), "use": int(s.get("charge_need", 0))})
		# 3) 60 s Dauerkampf (Einzelziel und 3 Ziele)
		var res := []
		var own_opts: Array = []
		for o in opts:
			if o.id == "AA" or str(o.id) in DB.JOBS[j].skills:
				own_opts.append(o)
		for key in ["d1", "d3", "own"]:
			var pool: Array = opts
			if key == "own":
				pool = own_opts
				key = "d1"
			var tt := 0.0
			var sp := float(Game.D.maxsp)
			var total := 0.0
			var regen: float = (1.0 + Game.D.maxsp / 100 + Game.D.s.int / 6 + int(Game.D.get("spregen", 0))) / 8.0 - buff_sp
			var used := {}
			while tt < 120.0:
				var best = pool[0]
				var bv := -1.0
				for o in pool:
					if o.sp > sp:
						continue
					var v: float = o[key] / o.t
					if v > bv:
						bv = v
						best = o
				total += best[key]
				tt += best.t
				sp += regen * best.t - best.sp
				used[best.id] = int(used.get(best.id, 0)) + 1
				sp = min(sp, float(Game.D.maxsp))
			res.append(int(total / 120.0 * (1.0 - min(0.5, buff_t))))
			res.append(used)
		var mhp := int(_mob_at(L).hp)
		print("BAL %s %d | stats=%s hp=%d sp=%d atk=%d matk=%d-%d aspd=%d crit=%d hit=%d flee=%d def=%d mdef=%d wp=%s | AA=%d/%.2fs chg/hit=%.2f buffT=%.2f buffSP=%.2f | DPS1=%d DPS3=%d DPSO=%d TTK=%.1fs | use1=%s use3=%s | %s" % [
			j, L, JSON.stringify(Game.P.stats).replace(" ", ""), Game.D.maxhp, Game.D.maxsp, Game.D.atk, Game.D.matk_min, Game.D.matk_max,
			int(Game.D.aspd), int(Game.D.get("crit", 0)), int(Game.D.get("hit", 0)), int(Game.D.get("flee", 0)), int(Game.D.def), int(Game.D.get("mdef", 0)),
			str(Game.P.equip.weapon.id) if Game.P.equip.weapon else "-",
			int(aa), adelay, gain_hits / 200.0, buff_t, buff_sp, res[0], res[2], res[4], mhp / max(1.0, float(res[0])),
			JSON.stringify(res[1]).replace(" ", ""), JSON.stringify(res[3]).replace(" ", ""), " ".join(lines)])
		# Stärkungen zurücksetzen
		Game.buffs.clear()
	print("BALANCE DONE")
	get_tree().quit()


func _reset_pos(ms: Array) -> void:
	for k in ms.size():
		ms[k].position = Actor.tile_center(w.player.tile() + Vector2i(1, k - 1))
		ms[k].dead = false
		ms[k].hp = 1000000000
		ms[k].status.clear()
	w.player.position = Actor.tile_center(w.player.tile())
