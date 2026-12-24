extends Node
## Spielerzustand, abgeleitete Werte (RO-Formeln), EXP, Inventar, Speichern.

signal msg(text: String, color: Color)
signal changed  # irgendein Spielerwert hat sich geändert -> UI aktualisieren
signal level_up(kind: String)
signal warp_requested(kind: String)

var SAVE_PATH := "user://lumora_save.json"
const HAIR_COLORS := [Color(0.42, 0.26, 0.14), Color(0.12, 0.1, 0.12), Color(0.95, 0.82, 0.45),
	Color(0.85, 0.35, 0.2), Color(0.55, 0.75, 1.0), Color(0.95, 0.55, 0.75), Color(0.6, 0.9, 0.55), Color(0.92, 0.92, 0.95)]

var P = {}        # gespeicherter Zustand
var D = {}        # abgeleitete Werte
var buffs = {}    # id -> {until, vals, name}
var spheres := 0  # Ladung der Berufslinie (Glut, Resonanz, Fokus, Andacht, Atem, Schatten, Schwung) – nicht gespeichert


## Ladung der aktuellen Berufslinie (oder leeres Dictionary für den Spross)
func charge_def() -> Dictionary:
	var line: String = str(DB.CHARGE_OF.get(str(P.get("job", "novice")), ""))
	return DB.CHARGES.get(line, {})


func charge_name() -> String:
	var c := charge_def()
	if c.is_empty():
		return ""
	return str(c.en) if Tr.is_en() else str(c.de)


func charge_max() -> int:
	return int(charge_def().get("max", 0))


## Ladung hinzufügen (mit Obergrenze); gibt true zurück, wenn sich etwas geändert hat
func add_charge(n: int, cap: int = -1) -> bool:
	var mx := charge_max()
	if cap >= 0:
		mx = min(mx, cap)
	if mx <= 0 or spheres >= mx:
		return false
	spheres = min(mx, spheres + n)
	calc()
	return true


## Chance auf Ladung nach Ereignis ("hit", "cast", "support", "dodge", "crit")
func try_charge(event: String) -> bool:
	var c := charge_def()
	var base: float = float(c.get(event, 0))
	if base <= 0.0:
		return false
	var pct: float = base * (1.0 + float(D.get("charge_gain_pct", 0)) / 100.0) if event == "hit" else base
	if randf() * 100.0 < pct:
		return add_charge(1)
	return false
var status = {}   # poison/freeze/stun -> until
var barrier = 0
var exp_mult = 1.0      # Cheat: EXP-Boost
var exp_until = 0.0
var god = false        # Cheat: unverwundbar
var weight_bonus = 0   # Cheat: Tragkraft   # Lichtschild-HP


func _ready() -> void:
	var slot := ""
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('slot') || ''", true)
		slot = str(v) if v != null else ""
	else:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--slot="):
				slot = a.substr(7)
	slot = slot.validate_filename().substr(0, 12)
	if slot != "":
		SAVE_PATH = "user://lumora_save_%s.json" % slot


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func new_character(pname: String, hair: int, stats: Dictionary, sex: String = "m") -> void:
	P = {
		"name": pname, "hair": hair, "sex": sex, "job": "novice", "blv": 1, "jlv": 1, "bexp": 0, "jexp": 0,
		"stats": stats, "spoints": 48, "skpoints": 0, "skills": {"nv_firstaid": 1},
		"hp": 1, "sp": 1, "gold": 300, "inv": [], "equip": {},
		"hotbar": [null, null, null, null, null, null, null, null, null],
		"map": "stadt", "x": 23, "y": 24, "save_map": "stadt", "save_x": 23, "save_y": 24,
		"seen_maps": ["stadt"], "kills": 0, "mvp": 0, "tut": 0, "storage": [], "pet": {}, "cart": [], "has_cart": false, "riding": false, "has_peco": false, "ammo": "", "quests": {"active": [], "board": [], "done": 0},
		"net_id": "", "net_secret": "", "party_id": "", "guild_id": "", "guild_name": "", "saved_at": 0,
	}
	for s in DB.EQUIP_SLOTS:
		P.equip[s] = null
	add_item("pot_red", 6, false)
	add_item("wing_return", 1, false)
	add_item("wp_knife", 1, false)
	add_item("ar_shirt", 1, false)
	equip_index(find_item("wp_knife"))
	equip_index(find_item("ar_shirt"))
	P.hotbar[0] = {"t": "item", "id": "pot_red"}
	P.hotbar[1] = {"t": "skill", "id": "nv_firstaid"}
	calc()
	P.hp = D.maxhp
	P.sp = D.maxsp


# ---------------------------------------------------------------- Werte
## Aussehen für die Figurendarstellung: Beruf + Geschlecht ("knight#f")
func look_name() -> String:
	return "%s#%s" % [P.job, P.get("sex", "m")]


func job() -> Dictionary:
	return DB.JOBS[P.job]


func skill_lv(id: String) -> int:
	return int(P.skills.get(id, 0))


func visible_equip() -> Array:
	## Sichtbare Ausrüstung am Charakter (Kopf, Umhang, Schild)
	var out: Array = []
	for slot in ["head", "head_mid", "head_low", "garment", "shield"]:
		var e = P.equip.get(slot)
		if e != null:
			out.append(str(e.id))
	return out


func weapon_entry():
	return P.equip.get("weapon")


func weapon_type() -> String:
	var w = weapon_entry()
	if w == null:
		return "fist"
	return DB.item(w.id).wtype


func _add_fx(t: Dictionary, fx: Dictionary) -> void:
	for k in fx:
		if k in ["welem", "armor_el"]:
			# Waffenelement wird nicht addiert – der zuletzt aktive Effekt gilt
			t[k] = int(fx[k])
		elif fx[k] is float or fx[k] is int:
			t[k] = t.get(k, 0) + fx[k]


func calc() -> void:
	var b = {}
	for k in ["str", "agi", "vit", "int", "dex", "luk"]:
		b[k] = int(P.stats[k])
	var bonus = {}
	# Job-Bonus wie in RO: feste Tabelle je Beruf und Job-Level
	var roj: Dictionary = RO.JOBS.get(str(P.job), RO.JOBS.novice)
	for e in roj.bonus:
		if int(e[0]) <= int(P.jlv) and e[1] in ["str", "agi", "vit", "int", "dex", "luk"]:
			bonus[e[1]] = bonus.get(e[1], 0) + int(e[2])
	# Ausrüstung + Karten
	var eq = {"def": 0, "mdef": 0, "atk": 0, "matk": 0, "flee": 0}
	var ref_def := 0
	var cards_on: Array = []
	for slot in DB.EQUIP_SLOTS:
		var e = P.equip.get(slot)
		if e == null:
			continue
		var it = DB.item(e.id)
		var ref = int(e.get("ref", 0))
		if it.type == "armor":
			eq.def += int(it.get("def", 0))
			ref_def += ref
		eq.mdef += int(it.get("mdef", 0))
		eq.flee += int(it.get("flee", 0))
		eq.matk += int(it.get("matk", 0))
		for st in ["str", "agi", "vit", "int", "dex", "luk", "sp", "hp", "hit", "crit"]:
			if it.has(st):
				bonus[st] = bonus.get(st, 0) + int(it[st])
		if it.has("fx"):
			_add_fx(bonus, it.fx)
		for c2 in e.get("cards", []):
			cards_on.append(str(c2).substr(5))
		for c in e.get("cards", []):
			if DB.CARDS.has(str(c).substr(5)):
				_add_fx(bonus, DB.CARDS[str(c).substr(5)].fx)
	# Kartensets: alle Karten des Sets irgendwo in der angelegten Ausrüstung
	var active_sets: Array = []
	for cs in DB.CARD_SETS:
		var all_in := true
		for c3 in cs.cards:
			if not cards_on.has(c3):
				all_in = false
		if all_in:
			_add_fx(bonus, cs.fx)
			active_sets.append(cs.name)
	# Ladung: je nach Linie ATK pro Ladung (Atem: +3), dazu Passive mit "charge_atk"
	if spheres > 0:
		bonus["atk"] = bonus.get("atk", 0) + int(charge_def().get("atk_per", 0)) * spheres
	# Haustier-Bonus ab Treue "Herzlich" (750)
	var pet: Dictionary = P.get("pet", {})
	if not pet.is_empty() and int(pet.get("int", 0)) >= 750 and DB.PETS.has(str(pet.get("mob", ""))):
		_add_fx(bonus, DB.PETS[pet.mob].bonus)
	# Passive Skills (datengetrieben: "passive": {wert: [basis, pro_lv], "weapon": [...]})
	# Passive Skills (datengetrieben): Werte [Basis, pro Stufe]; Sonderformen für Procs und Rassenboni
	var wt0 := weapon_type()
	var procs: Array = []
	var post_race := {}
	var def_race := {}
	for sk in P.skills:
		var sdef: Dictionary = DB.SKILLS.get(sk, {})
		if not sdef.has("passive"):
			continue
		var pv: Dictionary = sdef.passive
		if pv.has("weapon") and not pv.weapon.has(wt0):
			continue
		if pv.get("shield", false) and not has_shield():
			continue
		var slv := int(P.skills[sk])
		for k in pv:
			match k:
				"weapon", "shield":
					pass
				"proc":
					var pr: Dictionary = pv.proc
					if not pr.has("weapon") or pr.weapon.has(wt0):
						procs.append({"chance": DB.skill_val(pr.chance, slv), "hits": int(pr.get("hits", 1)), "mod": DB.skill_val(pr.mod, slv), "label": str(pr.get("label", ""))})
				"post_race", "def_race":
					var tgt: Dictionary = post_race if k == "post_race" else def_race
					for r in pv[k].races:
						tgt[r] = tgt.get(r, 0) + DB.skill_val(pv[k].val, slv)
				_:
					bonus[k] = bonus.get(k, 0) + DB.skill_val(pv[k], slv)
	if spheres > 0 and bonus.has("charge_atk"):
		bonus["atk"] = bonus.get("atk", 0) + int(bonus.charge_atk) * spheres
	# Buffs
	var t = now()
	for id in buffs.keys():
		if buffs[id].until < t:
			buffs.erase(id)
			msg.emit("%s ist abgelaufen." % buffs_name(id), Color(0.7, 0.7, 0.8))
			continue
		_add_fx(bonus, buffs[id].vals)
	D = {}
	D["base"] = b
	D["bonus"] = bonus
	var s = {}
	for k in b:
		s[k] = b[k] + int(bonus.get(k, 0))
	D["s"] = s
	var blv = int(P.blv)
	var j = job()
	# HP / SP
	# RO: Basis-HP = 35 + Lv × HpIncrease + Σ(HpFactor × i) für i = 2..Lv, danach × (1 + VIT%) × 1,25 (transzendent)
	var hpb: float = 35.0 + blv * float(roj.hp_inc) / 100.0
	for i in range(2, blv + 1):
		hpb += floor(roj.hp_factor * i / 100.0)
	var rb: float = 1.25 if bool(P.get("reborn", false)) else 1.0
	D["maxhp"] = int((hpb * rb * (1.0 + s.vit / 100.0) + bonus.get("hp", 0)) * (1.0 + bonus.get("hp_pct", 0) / 100.0))
	var spb: float = 10.0 + blv * float(roj.sp_inc) / 100.0
	for i in range(2, blv + 1):
		spb += floor(roj.sp_factor * i / 100.0)
	D["maxsp"] = int((spb * rb * (1.0 + s.int / 100.0) + bonus.get("sp", 0)) * (1.0 + bonus.get("sp_pct", 0) / 100.0))
	# Waffe
	var wt = weapon_type()
	D["wtype"] = wt
	var w = weapon_entry()
	var watk = 0
	var welem = 0
	D["wlv"] = 0
	D["refine_atk"] = 0
	D["over_max"] = 0
	if w != null:
		var wi = DB.item(w.id)
		var wl := DB.weapon_level(w.id)
		watk = int(wi.atk)
		D["refine_atk"] = int(w.get("ref", 0)) * int(DB.REFINE_ATK[wl])
		# Überverfeinerung (über die sichere Stufe hinaus): zufälliger Zusatzschaden wie in RO
		var over: int = int(w.get("ref", 0)) - int(DB.REFINE_SAFE[wl])
		if over > 0:
			D["over_max"] = over * int(DB.REFINE_OVER[wl])
		welem = int(wi.get("element", 0))
		# Geschmiedet: Element des Elementsteins, +5 ATK je Sternenstaub (in RO als Verfeinerungsbonus nach DEF)
		if int(w.get("el", 0)) > 0:
			welem = int(w.el)
		D["refine_atk"] += 5 * int(w.get("stars", 0))
		D["wlv"] = wl
	# Pfeile: ATK addieren, Element des Pfeils übernehmen (wie in RO)
	D["arrow_atk"] = 0
	if wt == "bow" and arrow_count() > 0:
		var ai: Dictionary = DB.item(str(P.ammo))
		D["arrow_atk"] = int(ai.get("atk", 0))
		welem = int(ai.get("element", 0))
	if int(bonus.get("welem", 0)) > 0:
		welem = int(bonus.welem)
	D["watk_base"] = watk + int(bonus.get("watk", 0))
	D["watk"] = D.watk_base + int(D.refine_atk)
	D["welem"] = welem
	# Status-ATK
	# Meisterschaften kommen aus den Passiven ("mastery" mit Waffenfilter) und zählen nach der Verteidigung
	var mastery: int = int(bonus.get("mastery", 0))
	D["mastery"] = mastery
	D["procs"] = procs
	D["post_race"] = post_race
	D["def_race"] = def_race
	D["proc_steal"] = float(bonus.get("proc_steal", 0))
	D["falcon_chance"] = float(bonus.get("falcon_chance", 0))
	D["falcon_atk"] = int(bonus.get("falcon_atk", 0))
	D["doublecast"] = float(bonus.get("doublecast", 0))
	D["charge_gain_pct"] = float(bonus.get("charge_gain_pct", 0))
	if wt == "bow":
		D["satk"] = s.dex + int(pow(s.dex / 10, 2)) + s.str / 5 + s.luk / 5
	else:
		D["satk"] = s.str + int(pow(s.str / 10, 2)) + s.dex / 5 + s.luk / 5
	D["atk"] = D.satk + D.watk + mastery + int(bonus.get("atk", 0))
	var mpct: float = 1.0 + bonus.get("matk_pct", 0) / 100.0
	# Flachere Kurve als RO (INT + (INT/5)²): Magie wächst sonst zu den hohen Levels viel schneller als Waffenschaden
	D["matk_min"] = int((s.int * 1.4 + int(pow(s.int / 10, 2)) + eq.matk + int(bonus.get("matk", 0))) * mpct)
	D["matk_max"] = int((s.int * 1.4 + int(pow(s.int / 8, 2)) + eq.matk + int(bonus.get("matk", 0))) * mpct)
	# RO (Pre-Renewal): jede Rüstungsverfeinerung gibt 0,7 harte DEF
	D["def"] = eq.def + int(round(ref_def * 0.7)) + int(bonus.get("def", 0))
	D["vdef"] = s.vit / 2 + max(0, s.vit - 10) / 4
	D["mdef"] = eq.mdef + int(bonus.get("mdef", 0))
	D["smdef"] = s.int
	D["hit"] = blv + s.dex + int(bonus.get("hit", 0))
	D["flee"] = blv + s.agi + eq.flee + int(bonus.get("flee", 0))
	D["pdodge"] = 1 + s.luk / 10 + int(bonus.get("pdodge", 0))
	var crit = 1.0 + s.luk * 0.3 + bonus.get("crit", 0)
	if wt == "katar":
		crit *= 1.25
	D["crit"] = crit
	# ASPD
	# RO: ASPD = 200 − (WD − (WD×AGI/25 + WD×DEX/100)/10) × (1 − SM), WD aus der Beruf/Waffen-Tabelle
	var wd: float = float(roj.aspd.get(wt, roj.aspd.get("fist", 50.0)))
	var red = wd - (round(wd * s.agi / 25.0) + round(wd * s.dex / 100.0)) / 10.0
	var speedmod = bonus.get("aspd", 0) / 100.0
	D["aspd"] = clamp(200.0 - red * (1.0 - speedmod), 100.0, 190.0)
	if riding():
		# Auf dem Federross greift man langsamer an – "Reitkunst" gleicht das aus
		var pen: float = 0.5 * (1.0 - 0.2 * skill_lv("kn_cavalier"))
		D["aspd"] = clamp(200.0 - (200.0 - D.aspd) * (1.0 + pen), 100.0, 190.0)
	D["adelay"] = (200.0 - D.aspd) * 20.0 / 1000.0
	# Reichweite
	var rng = 1
	if wt == "bow":
		rng = 9 + int(bonus.get("range", 0))
	elif wt == "spear":
		rng = 2
	D["range"] = rng
	D["move"] = 150.0 * (1.0 + bonus.get("move", 0) / 100.0)
	if riding():
		D["move"] *= 1.25
	# Handwagen bremst wie in RO – mit "Handwagen" Lv 10 läuft man wieder normal
	if bool(P.get("has_cart", false)):
		D["move"] *= 0.5 + 0.05 * skill_lv("mc_pushcart")
	D["maxweight"] = int(roj.max_weight) + s.str * 30 + 200 * skill_lv("mc_enlarge") + weight_bonus + (1000 if riding() else 0)
	D["armor_el"] = int(bonus.get("armor_el", 0))
	D["hpregen"] = int(bonus.get("hpregen", 0))
	D["spregen"] = int(bonus.get("spregen", 0))
	D["weight"] = calc_weight()
	D["dmg_pct"] = bonus.get("dmg", 0)
	D["lifesteal"] = bonus.get("lifesteal", 0)
	# Karteneffekte wie in RO: Rasse/Größe/Element (Angriff), Rasse/Element (Abwehr), Zustände
	D["race_dmg"] = {}
	D["size_dmg"] = {}
	D["ele_dmg"] = {}
	D["race_res"] = {}
	D["ele_res"] = {}
	D["status_atk"] = {}
	D["immune"] = {}
	var pref := {"race_": "race_dmg", "size_": "size_dmg", "ele_": "ele_dmg", "rres_": "race_res", "eres_": "ele_res", "sa_": "status_atk", "imm_": "immune"}
	for k in bonus:
		var ks := str(k)
		for p in pref:
			if ks.begins_with(p):
				var sub := ks.substr(str(p).length())
				D[pref[p]][int(sub) if pref[p] in ["size_dmg", "ele_dmg", "ele_res"] else sub] = bonus[k]
	D["boss_dmg"] = int(bonus.get("boss", 0))
	D["sets"] = active_sets
	D["cast_red"] = float(bonus.get("cast_red", 0))
	D["block"] = float(bonus.get("block", 0))
	D["rng_res"] = float(bonus.get("rng_res", 0))
	D["pot_bonus"] = float(bonus.get("pot_bonus", 0))
	D["bonus_atk_buff"] = bonus.get("atk", 0)
	P.hp = min(int(P.hp), D.maxhp)
	P.sp = min(int(P.sp), D.maxsp)
	changed.emit()


## Höchstes Base-Level: 99, nach der Wiedergeburt 150
func max_blv() -> int:
	return 150 if bool(P.get("reborn", false)) else 99


## Höchster Statuswert: 99, wiedergeborene Helden 120
func stat_cap() -> int:
	return 120 if bool(P.get("reborn", false)) else 99


func can_rebirth() -> bool:
	return int(job().tier) == 2 and int(P.blv) >= 99 and int(P.jlv) >= 50 and not bool(P.get("reborn", false))


func rebirth() -> void:
	## Wiedergeburt wie in RO: zurück zum Novizen, aber mit 100 Statuspunkten und +25% HP/SP.
	P.prev_job = P.job
	P.reborn = true
	SteamApi.unlock("REBIRTH")
	for slot in DB.EQUIP_SLOTS:
		if P.equip.get(slot) != null:
			unequip(slot)
	P.job = "novice"
	P.blv = 1
	P.jlv = 1
	P.bexp = 0
	P.jexp = 0
	for k in P.stats:
		P.stats[k] = 1
	P.spoints = 100
	P.skills = {"nv_firstaid": 1}
	P.skpoints = 0
	P.riding = false
	P.hotbar = [null, null, null, null, null, null, null, null, null]
	P.hotbar[0] = {"t": "item", "id": "pot_red"}
	P.hotbar[1] = {"t": "skill", "id": "nv_firstaid"}
	calc()
	P.hp = D.maxhp
	P.sp = D.maxsp
	changed.emit()


func arrow_count() -> int:
	var a := str(P.get("ammo", ""))
	return count_item(a) if a != "" else 0


func set_ammo(id: String) -> void:
	P.ammo = id
	msg.emit("%s als Munition ausgerüstet (%d Stück)." % [DB.item(id).name, count_item(id)], Color(0.75, 0.9, 1))
	calc()


func use_arrow() -> bool:
	## Ein Pfeil pro Schuss. Ohne Pfeile kein Bogenangriff.
	if weapon_type() != "bow":
		return true
	if arrow_count() <= 0:
		# automatisch auf andere vorhandene Pfeile wechseln
		for e in P.inv:
			if DB.item(e.id).type == "ammo":
				set_ammo(str(e.id))
				break
		if arrow_count() <= 0:
			msg.emit("Keine Pfeile! Rüste Pfeile aus (bei Mira erhältlich).", Color(1, 0.55, 0.45))
			return false
	remove_item(str(P.ammo), 1)
	if arrow_count() == 0:
		calc()
	elif arrow_count() == 50:
		msg.emit("Nur noch 50 Pfeile.", Color(1, 0.85, 0.5))
	return true


func has_shield() -> bool:
	return P.equip.get("shield") != null


func riding() -> bool:
	return bool(P.get("riding", false)) and skill_lv("kn_riding") > 0


func buffs_name(id: String) -> String:
	if DB.SKILLS.has(id):
		return DB.SKILLS[id].name
	return id


func calc_weight() -> int:
	var w = 0
	for e in P.inv:
		w += int(DB.item(e.id).get("weight", 0)) * int(e.n)
	for slot in DB.EQUIP_SLOTS:
		var e = P.equip.get(slot)
		if e != null:
			w += int(DB.item(e.id).get("weight", 0))
	return w


func weight_ratio() -> float:
	return float(D.get("weight", 0)) / max(1.0, float(D.get("maxweight", 1)))


# ---------------------------------------------------------------- EXP / Level
func base_need() -> int:
	return DB.base_need(int(P.blv))


func job_need() -> int:
	return DB.job_need(int(P.jlv), int(job().tier))


func exp_boost() -> float:
	if exp_mult > 1.0 and now() < exp_until:
		return exp_mult
	return 1.0


func gain_exp(b: int, j: int) -> void:
	var mult := exp_boost()
	b = int(b * mult)
	j = int(j * mult)
	if int(P.blv) < max_blv():
		P.bexp = int(P.bexp) + b
	if int(P.jlv) < int(job().job_max):
		P.jexp = int(P.jexp) + j
	msg.emit("+%d Base-EXP, +%d Job-EXP" % [b, j], Color(0.75, 0.85, 1.0))
	while int(P.blv) < max_blv() and int(P.bexp) >= base_need():
		P.bexp = int(P.bexp) - base_need()
		P.blv = int(P.blv) + 1
		if int(P.blv) >= 50:
			SteamApi.unlock("LEVEL_50")
		if int(P.blv) >= 99:
			SteamApi.unlock("LEVEL_99")
		if int(P.blv) >= 150:
			SteamApi.unlock("LEVEL_150")
		var pts = int(P.blv) / 5 + 3
		P.spoints = int(P.spoints) + pts
		calc()
		P.hp = D.maxhp
		P.sp = D.maxsp
		msg.emit("Base-Level %d erreicht! +%d Statuspunkte" % [P.blv, pts], Color(1, 0.9, 0.3))
		level_up.emit("base")
	if int(P.blv) >= max_blv():
		P.bexp = 0
	while int(P.jlv) < int(job().job_max) and int(P.jexp) >= job_need():
		P.jexp = int(P.jexp) - job_need()
		P.jlv = int(P.jlv) + 1
		P.skpoints = int(P.skpoints) + 1
		msg.emit("Job-Level %d erreicht! +1 Skillpunkt" % P.jlv, Color(1, 0.8, 0.5))
		level_up.emit("job")
		calc()
	if int(P.jlv) >= int(job().job_max):
		P.jexp = 0
	changed.emit()


func death_penalty() -> void:
	if P.job == "novice":
		return
	var loss = int(base_need() * 0.01)
	P.bexp = max(0, int(P.bexp) - loss)
	msg.emit("Du verlierst %d Base-EXP." % loss, Color(1, 0.5, 0.5))


# ---------------------------------------------------------------- Status
static func stat_cost(v: int) -> int:
	return (v - 1) / 10 + 2


func raise_stat(k: String) -> bool:
	var v = int(P.stats[k])
	if v >= stat_cap():
		return false
	var c = stat_cost(v)
	if int(P.spoints) < c:
		return false
	P.spoints = int(P.spoints) - c
	P.stats[k] = v + 1
	calc()
	return true


# ---------------------------------------------------------------- Skills
func skill_list() -> Array:
	var out: Array = []
	var chain = ["novice"]
	var j: String = P.job
	if DB.JOBS[j].tier >= 1 and j != "novice":
		chain.append(_first_job_of(j))
	if DB.JOBS[j].tier == 2:
		chain.append(j)
	if DB.JOBS[j].tier == 3:
		chain.append(DB.JOBS[j].base)
		chain.append(j)
	for jj in chain:
		for sk in DB.JOBS[jj].skills:
			if not out.has(sk):
				out.append(sk)
	return out


func _first_job_of(j: String) -> String:
	if DB.JOBS[j].tier == 3:
		j = DB.JOBS[j].base
	if DB.JOBS[j].tier == 1:
		return j
	for k in DB.JOBS:
		if DB.JOBS[k].tier == 1 and DB.JOBS[k].next.has(j):
			return k
	return j


func can_learn(id: String) -> bool:
	var s: Dictionary = DB.SKILLS[id]
	if s.get("granted", false):
		return false
	if skill_lv(id) >= int(s.max) or int(P.skpoints) <= 0:
		return false
	for r in s.get("req", {}):
		if skill_lv(r) < int(s.req[r]):
			return false
	# Skills des Grundjobs nur mit diesem Job lernbar? In RO darf man sie weiter steigern.
	return true


func learn(id: String) -> void:
	if not can_learn(id):
		return
	P.skills[id] = skill_lv(id) + 1
	P.skpoints = int(P.skpoints) - 1
	calc()


func change_job(j: String) -> void:
	P.job = j
	var tier := int(DB.JOBS[j].tier)
	if tier > 0:
		SteamApi.unlock(["", "FIRST_JOB", "SECOND_JOB", "TRANSCENDENT"][clamp(tier, 1, 3)])
	P.jlv = 1
	P.jexp = 0
	calc()
	P.hp = D.maxhp
	P.sp = D.maxsp
	changed.emit()


# ---------------------------------------------------------------- Inventar
func find_item(id: String) -> int:
	for i in P.inv.size():
		if P.inv[i].id == id:
			return i
	return -1


func count_item(id: String) -> int:
	var n = 0
	for e in P.inv:
		if e.id == id:
			n += int(e.n)
	return n


func is_stackable(id: String) -> bool:
	return not (DB.item(id).type in ["weapon", "armor", "egg"])


func add_item(id: String, n: int = 1, check_weight: bool = true, extra: Dictionary = {}) -> bool:
	if id == "gold":
		P.gold = int(P.gold) + n
		changed.emit()
		return true
	var w = int(DB.item(id).get("weight", 0)) * n
	if check_weight and calc_weight() + w > int(D.get("maxweight", 99999)):
		msg.emit("Zu schwer! Du kannst %s nicht tragen." % DB.item(id).name, Color(1, 0.5, 0.4))
		return false
	if is_stackable(id):
		var i = find_item(id)
		if i >= 0:
			P.inv[i].n = int(P.inv[i].n) + n
		else:
			P.inv.append({"id": id, "n": n})
	else:
		for k in n:
			var e = {"id": id, "n": 1, "ref": int(extra.get("ref", 0)), "cards": extra.get("cards", []).duplicate()}
			# Geschmiedete Waffen: Element, Sternenstaub, Name des Schmieds
			for fk in ["el", "stars", "by"]:
				if extra.has(fk):
					e[fk] = extra[fk]
			if extra.has("pet"):
				e["pet"] = extra.pet.duplicate()
			P.inv.append(e)
	if not D.is_empty():
		D.weight = calc_weight()
	changed.emit()
	return true


func remove_index(i: int, n: int = 1) -> void:
	if i < 0 or i >= P.inv.size():
		return
	P.inv[i].n = int(P.inv[i].n) - n
	if int(P.inv[i].n) <= 0:
		P.inv.remove_at(i)
	D.weight = calc_weight()
	changed.emit()


# ---------------------------------------------------------------- Einträge vergleichen (Handel, Wagen, Verkaufsstand)
static func same_entry(a: Dictionary, b: Dictionary) -> bool:
	if str(a.id) != str(b.id):
		return false
	if DB.item(a.id).type in ["weapon", "armor", "egg"]:
		return int(a.get("ref", 0)) == int(b.get("ref", 0)) and str(a.get("cards", [])) == str(b.get("cards", [])) \
			and str(a.get("pet", {})) == str(b.get("pet", {})) and int(a.get("el", -1)) == int(b.get("el", -1)) \
			and int(a.get("stars", 0)) == int(b.get("stars", 0)) and str(a.get("by", "")) == str(b.get("by", ""))
	return true


func count_entry(arr: Array, e: Dictionary) -> int:
	var n := 0
	for x in arr:
		if same_entry(x, e):
			n += int(x.n)
	return n


func take_entry(arr: Array, e: Dictionary, n: int) -> bool:
	## Entfernt n Stück eines passenden Eintrags aus inv/cart/storage.
	if count_entry(arr, e) < n:
		return false
	var left := n
	var i := 0
	while left > 0 and i < arr.size():
		if same_entry(arr[i], e):
			var take: int = min(left, int(arr[i].n))
			arr[i].n = int(arr[i].n) - take
			left -= take
			if int(arr[i].n) <= 0:
				arr.remove_at(i)
				continue
		i += 1
	if is_same(arr, P.inv) and not D.is_empty():
		D.weight = calc_weight()
	return true


func put_entry(arr: Array, e: Dictionary, n: int) -> void:
	## Legt n Stück in ein Array (Wagen/Lager) und stapelt, wo möglich.
	if is_stackable(e.id):
		for x in arr:
			if x.id == e.id:
				x.n = int(x.n) + n
				return
		arr.append({"id": e.id, "n": n})
	else:
		for k in n:
			var c: Dictionary = e.duplicate(true)
			c.n = 1
			arr.append(c)


func entry_weight(e: Dictionary, n: int) -> int:
	return int(DB.item(e.id).get("weight", 0)) * n


func cart_weight() -> int:
	var w := 0
	for e in P.get("cart", []):
		w += entry_weight(e, int(e.n))
	return w


func give_entry(e: Dictionary, n: int) -> void:
	## Ins Inventar, mit allen Extras (Verfeinerung, Karten, Haustier-Daten).
	var extra := {"ref": int(e.get("ref", 0)), "cards": e.get("cards", [])}
	if e.has("pet"):
		extra["pet"] = e.pet
	add_item(str(e.id), n, false, extra)


func remove_item(id: String, n: int = 1) -> bool:
	if count_item(id) < n:
		return false
	var left = n
	while left > 0:
		var i = find_item(id)
		var take: int = min(left, int(P.inv[i].n))
		remove_index(i, take)
		left -= take
	return true


func can_equip(id: String) -> String:
	var it = DB.item(id)
	if it.type == "weapon":
		if not job().weapons.has(it.wtype):
			return "Dein Job kann diese Waffe nicht benutzen."
	if int(it.get("lv", 1)) > int(P.blv):
		return "Benötigt Base-Level %d." % it.lv
	if it.has("jobs") and not it.jobs.has(P.job):
		return "Dein Job kann das nicht tragen."
	return ""


func equip_index(i: int) -> void:
	if i < 0 or i >= P.inv.size():
		return
	var e: Dictionary = P.inv[i]
	var it = DB.item(e.id)
	if not (it.type in ["weapon", "armor"]):
		return
	var err = can_equip(e.id)
	if err != "":
		msg.emit(err, Color(1, 0.5, 0.4))
		return
	var slot: String = "weapon" if it.type == "weapon" else it.slot
	if slot == "acc":
		slot = "acc1" if P.equip.acc1 == null else "acc2"
	P.inv.remove_at(i)
	if P.equip.get(slot) != null:
		P.inv.append(P.equip[slot])
	P.equip[slot] = e
	calc()


func unequip(slot: String) -> void:
	var e = P.equip.get(slot)
	if e == null:
		return
	P.inv.append(e)
	P.equip[slot] = null
	calc()


static func entry_slots(e: Dictionary) -> int:
	## Geschmiedete Waffen haben wie in RO keine Kartenslots
	if e.has("by"):
		return 0
	return int(DB.item(e.id).get("slots", 0))


func item_label(e: Dictionary) -> String:
	var it = DB.item(e.id)
	var s: String = it.name
	# Geschmiedet wie in RO: „Sehr sehr starkes Feuer-Messer von Ercan"
	if e.has("by") or e.has("el") or int(e.get("stars", 0)) > 0:
		var pre := ""
		var st := int(e.get("stars", 0))
		if st > 0:
			pre = ["", "Starkes ", "Sehr starkes ", "Sehr sehr starkes "][clamp(st, 0, 3)]
		if int(e.get("el", -1)) > 0:
			pre += ["", "Wasser-", "Erd-", "Feuer-", "Wind-"][clamp(int(e.el), 0, 4)]
		s = pre + s
		if str(e.get("by", "")) != "":
			s += " von " + str(e.by)
	if int(e.get("ref", 0)) > 0:
		s = "+%d %s" % [e.ref, s]
	var slots = entry_slots(e)
	if it.type in ["weapon", "armor"] and slots > 0:
		s += " [%d]" % slots
	return s


func compound_card(card_index: int, target_index: int) -> bool:
	var card: Dictionary = P.inv[card_index]
	var tgt: Dictionary = P.inv[target_index]
	var ci = DB.item(card.id)
	var ti = DB.item(tgt.id)
	var tslot: String = "weapon" if ti.type == "weapon" else ti.get("slot", "")
	if tslot.begins_with("head"):
		tslot = "head"
	if tslot != ci.slot:
		return false
	if tgt.cards.size() >= entry_slots(tgt):
		return false
	tgt.cards.append(card.id)
	remove_index(card_index, 1)
	msg.emit("%s wurde in %s eingesetzt." % [ci.name, ti.name], Color(0.8, 0.7, 1))
	calc()
	return true


# ---------------------------------------------------------------- Schmieden & Brauen (wie in RO)
func forge_rate(id: String, stone: String = "", stars: int = 0) -> int:
	var rec: Dictionary = DB.FORGE[id]
	var slv := skill_lv(str(rec.skill))
	var weapon: bool = DB.item(id).type == "weapon"
	var r: float = float(rec.base) + slv * (10 if weapon else 5) + D.s.dex / 10.0 + D.s.luk / 10.0 + int(P.jlv) / 5.0 \
		+ 5 * skill_lv("ws_masterforge") + 2 * skill_lv("bs_weaponry")
	if stone != "":
		r -= 15
	r -= 10 * stars
	return int(clamp(r, 5, 95))


func brew_rate(id: String) -> int:
	var rec: Dictionary = DB.BREW[id]
	var r: float = float(rec.base) + 4 * skill_lv("al_pharmacy") + 2 * skill_lv("al_learning") + int(P.jlv) * 0.2 \
		+ D.s.dex * 0.1 + D.s.luk * 0.1 + D.s.int * 0.05 + 3 * skill_lv("ct_plant")
	return int(clamp(r, 5, 98))


func has_mats(mats: Array, extra: Array = []) -> bool:
	var need := {}
	for m in mats + extra:
		need[m[0]] = int(need.get(m[0], 0)) + int(m[1])
	for k in need:
		if count_item(k) < int(need[k]):
			return false
	return true


func craft(kind: String, id: String, stone: String = "", stars: int = 0) -> int:
	## -1 = Material fehlt, 0 = Fehlschlag, 1 = Erfolg. Material wird immer verbraucht (wie in RO).
	var rec: Dictionary = DB.FORGE[id] if kind == "forge" else DB.BREW[id]
	var extra: Array = []
	if kind == "brew":
		extra.append(["m_bowl", 1])
	if stone != "":
		extra.append([stone, 1])
	if stars > 0:
		extra.append(["m_starcrumb", stars])
	if not has_mats(rec.mats, extra):
		return -1
	for m in rec.mats + extra:
		remove_item(str(m[0]), int(m[1]))
	var rate := forge_rate(id, stone, stars) if kind == "forge" else brew_rate(id)
	if randf() * 100.0 >= rate:
		changed.emit()
		return 0
	if DB.item(id).type == "weapon":
		var ex := {"by": str(P.name)}
		if stone != "":
			ex["el"] = int(DB.FORGE_STONES[stone])
		if stars > 0:
			ex["stars"] = stars
		add_item(id, 1, false, ex)
	else:
		add_item(id, int(rec.get("n", 1)), false)
	return 1


func buy_price(id: String) -> int:
	var p = int(DB.item(id).price)
	var disc = 0
	if skill_lv("mc_discount") > 0:
		disc = 5 + 2 * skill_lv("mc_discount")
	return max(1, p * (100 - disc) / 100)


func sell_price(id: String) -> int:
	var p = int(DB.item(id).price) / 2
	if skill_lv("mc_overcharge") > 0:
		p = p * (105 + 2 * skill_lv("mc_overcharge")) / 100
	return p


# ---------------------------------------------------------------- Buffs
func add_buff(id: String, dur: float, vals: Dictionary) -> void:
	buffs[id] = {"until": now() + dur, "vals": vals}
	calc()


func has_status(s: String) -> bool:
	return status.has(s) and status[s] > now()


func clear_status(s: String) -> void:
	status.erase(s)


# ---------------------------------------------------------------- Speichern
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	if P.is_empty():
		return
	P.saved_at = int(Time.get_unix_time_from_system())
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(P))
		f.close()


func load_game() -> bool:
	if not has_save():
		return false
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return apply_data(data)


func apply_data(data) -> bool:
	if typeof(data) != TYPE_DICTIONARY or not data.has("stats"):
		return false
	P = data
	for k in ["net_id", "net_secret", "party_id", "guild_id", "guild_name"]:
		P[k] = str(P.get(k, ""))
	P["saved_at"] = int(P.get("saved_at", 0))
	P["sex"] = "f" if str(P.get("sex", "m")) == "f" else "m"
	# JSON liefert floats -> zurück in int
	for k in ["blv", "jlv", "bexp", "jexp", "spoints", "skpoints", "hp", "sp", "gold", "x", "y", "save_x", "save_y", "kills", "mvp", "hair", "tut"]:
		P[k] = int(P.get(k, 0))
	for k in P.stats:
		P.stats[k] = int(P.stats[k])
	var refund := 0
	for k in P.skills.keys():
		if not DB.SKILLS.has(k):
			refund += int(P.skills[k])
			P.skills.erase(k)
		else:
			P.skills[k] = int(P.skills[k])
	if refund > 0:
		P.skpoints = int(P.get("skpoints", 0)) + refund
		P["skill_refund"] = refund
	for e in P.inv:
		e.n = int(e.n)
		if e.has("ref"):
			e.ref = int(e.ref)
	for s in DB.EQUIP_SLOTS:
		if not P.equip.has(s):
			P.equip[s] = null
		elif P.equip[s] != null:
			P.equip[s].ref = int(P.equip[s].get("ref", 0))
			P.equip[s].n = 1
	while P.hotbar.size() < 9:
		P.hotbar.append(null)
	for hi in P.hotbar.size():
		var he = P.hotbar[hi]
		if he is Dictionary and str(he.get("t", "")) == "skill" and not DB.SKILLS.has(str(he.get("id", ""))):
			P.hotbar[hi] = null
	if not P.has("storage") or typeof(P.storage) != TYPE_ARRAY:
		P["storage"] = []
	if not P.has("pet") or typeof(P.pet) != TYPE_DICTIONARY:
		P["pet"] = {}
	if not P.has("ammo"):
		P["ammo"] = ""
		# ältere Spielstände: Bogenschützen bekommen einen Köcher, damit sie weiterschießen können
		if str(P.get("job", "")) in ["archer", "hunter", "sniper"]:
			P.inv.append({"id": "am_arrow", "n": 500})
			P["ammo"] = "am_arrow"
	if not P.has("cart") or typeof(P.cart) != TYPE_ARRAY:
		P["cart"] = []
	P["has_cart"] = bool(P.get("has_cart", false))
	for e in P.storage:
		e.n = int(e.n)
		if e.has("ref"):
			e.ref = int(e.ref)
	buffs.clear()
	status.clear()
	calc()
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


# ---------------------------------------------------------------- Cheats (Testmodus)
func cheat_base_levels(n: int) -> void:
	for i in n:
		if int(P.blv) >= max_blv():
			break
		var keep = exp_mult
		exp_mult = 1.0
		gain_exp(max(0, base_need() - int(P.bexp)), 0)
		exp_mult = keep


func cheat_job_levels(n: int) -> void:
	for i in n:
		if int(P.jlv) >= int(job().job_max):
			break
		var need = max(0, job_need() - int(P.jexp))
		var keep = exp_mult
		exp_mult = 1.0
		gain_exp(0, need)
		exp_mult = keep
