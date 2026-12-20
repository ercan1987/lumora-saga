extends Node
## Balance-Simulation: typische Builds gegen gleichstarke Monster (Treffer bis Kill, Zeit bis Kill/Tod).
var world


func _ready() -> void:
	await get_tree().process_frame
	var mobs: Array = DB.MOBS.keys()
	mobs.sort_custom(func(a, b): return DB.mob(a).lv < DB.mob(b).lv)
	print("MOBS: ", ", ".join(mobs.map(func(m): return "%s:%d(%dhp)" % [m, DB.mob(m).lv, DB.mob(m).hp])))
	for build in ["str", "agi", "dex", "int"]:
		for L in [1, 5, 10, 15, 20, 30, 40, 50, 60, 70, 85, 99]:
			_sim(build, L, mobs)
	get_tree().quit()


func _best(kind: String, wtype: String, L: int) -> String:
	var best := ""
	var bv := -1
	for id in DB.ITEMS:
		var it: Dictionary = DB.ITEMS[id]
		if it.type != kind or int(it.get("lv", 1)) > L:
			continue
		if kind == "weapon" and it.wtype != wtype:
			continue
		if kind == "armor" and it.get("slot", "") != "armor":
			continue
		var v := int(it.get("atk", 0)) + int(it.get("matk", 0)) + int(it.get("def", 0)) * 10
		if v > bv:
			bv = v
			best = id
	return best


func _sim(build: String, L: int, mobs: Array) -> void:
	Game.new_character("Sim", 0, {"str": 5, "agi": 5, "vit": 5, "int": 5, "dex": 5, "luk": 5})
	var job: String = {"str": "swordman", "agi": "thief", "dex": "archer", "int": "mage"}[build]
	if L >= 50:
		job = {"str": "knight", "agi": "assassin", "dex": "hunter", "int": "wizard"}[build]
	Game.P.job = job
	Game.P.blv = L
	Game.P.jlv = min(50, L / 2 + 1)
	var pts := 48
	for l in range(2, L + 1):
		pts += l / 5 + 3
	Game.P.stats = {"str": 1, "agi": 1, "vit": 1, "int": 1, "dex": 1, "luk": 1}
	Game.P.spoints = pts
	var prio: Array = {"str": ["str", "str", "agi", "vit", "dex"], "agi": ["agi", "agi", "str", "dex", "luk"],
		"dex": ["dex", "dex", "agi", "luk", "str"], "int": ["int", "int", "dex", "dex", "vit"]}[build]
	var i := 0
	var guard := 0
	while guard < 2000:
		guard += 1
		var k: String = prio[i % prio.size()]
		i += 1
		if not Game.raise_stat(k):
			if int(Game.P.spoints) < 2:
				break
	var wt: String = {"str": "sword", "agi": "dagger", "dex": "bow", "int": "rod"}[build]
	if job == "assassin":
		wt = "katar"
	if job == "knight":
		wt = "spear"
	var w := _best("weapon", wt, L)
	var a := _best("armor", "", L)
	Game.P.equip = {}
	for s in DB.EQUIP_SLOTS:
		Game.P.equip[s] = null
	if w != "":
		Game.P.equip["weapon"] = {"id": w, "n": 1, "ref": 0, "cards": []}
	if wt == "bow":
		Game.P.inv = [{"id": "am_arrow", "n": 500}]
		Game.P.ammo = "am_arrow"
	if a != "":
		Game.P.equip["armor"] = {"id": a, "n": 1, "ref": 0, "cards": []}
	Game.calc()
	# Monster mit passendstem Level
	var mid: String = mobs[0]
	for m in mobs:
		if DB.mob(m).get("mvp", false):
			continue
		if abs(DB.mob(m).lv - L) < abs(DB.mob(mid).lv - L):
			mid = m
	var md: Dictionary = DB.mob(mid)
	var fake = {"d": md}
	# erwarteter Schaden pro Angriff
	var D: Dictionary = Game.D
	var hit_ch: float = clamp(80.0 + D.hit - (md.lv + md.agi), 5.0, 95.0) / 100.0
	var crit_ch: float = clamp(D.crit - md.luk * 0.2, 0, 100) / 100.0
	var watk: float = D.watk_base
	var wmin: float = min(D.s.dex * (0.8 + 0.2 * int(D.get("wlv", 1))), watk)
	var size_mod: float = DB.SIZE_MOD[D.wtype][md.size] / 100.0
	var base: float = D.satk + ((wmin + watk) / 2.0 + D.get("arrow_atk", 0)) * size_mod
	var el: float = DB.elem(D.welem, md.el, md.get("el_lv", 1)) / 100.0
	var normal: float = max(1.0, (base * (100.0 - md.def) / 100.0 - md.vit + D.mastery + D.refine_atk) * el)
	var critd: float = ((D.satk + (watk + D.get("arrow_atk", 0)) * size_mod) + D.mastery + D.refine_atk) * el
	var per_swing: float = (1.0 - crit_ch) * hit_ch * normal + crit_ch * critd
	if build == "int":
		var matk: float = (D.matk_min + D.matk_max) / 2.0
		per_swing = max(1.0, (matk * (100.0 - md.mdef) / 100.0 - md.int - md.vit / 2) * DB.elem(3, md.el, md.get("el_lv", 1)) / 100.0)  # pro Feuerpfeil-Treffer
	var hits: float = md.hp / max(0.1, per_swing)
	var ttk: float = hits * D.adelay if build != "int" else ceil(hits / max(1, min(10, L / 4 + 1))) * (2.0 * (1.0 - min(D.s.dex, 150) / 150.0) + 1.0)
	# Monster gegen Spieler
	var mhit: float = clamp(80.0 + md.lv + md.dex - D.flee, 5.0, 95.0) / 100.0
	var v: float = D.s.vit
	var mdmg: float = max(1.0, (md.atk1 + md.atk2) / 2.0 * (100.0 - D.def) / 100.0 - (v / 2.0 + (v * 0.3 + max(v * 0.3, v * v / 150.0 - 1)) / 2.0))
	var mper: float = mhit * mdmg * (1.0 - D.pdodge / 100.0)
	var ttd: float = D.maxhp / max(0.1, mper) * md.delay / 1000.0
	print("%-4s L%-2d %-9s %-13s vs %-16s lv%-2d hp%-6d | ATK %d MATK %d HIT %d(%.0f%%) FLEE %d(%.0f%% getroffen) ASPD %d HP %d | Treffer %.1f  Kill %.1fs  Tod %.0fs  (%.1f%% HP/Treffer)" % [
		build, L, job, w, mid, md.lv, md.hp, D.atk, D.matk_max, D.hit, hit_ch * 100, D.flee, mhit * 100, int(D.aspd), D.maxhp, hits, ttk, ttd, mdmg / D.maxhp * 100.0])
