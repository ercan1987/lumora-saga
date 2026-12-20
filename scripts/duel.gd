class_name Duel
extends Node
## Duelle zwischen Spielern (PvP ohne eigene Arena): Herausfordern, annehmen, kämpfen.
## Wer auf 1 HP fällt, verliert – ohne Tod und ohne EXP-Verlust.

var world
var ui:
	get:
		return world.ui
var foe := ""          # ID des Gegners
var foe_name := ""
var foe_st := {}       # Kampfwerte des Gegners (DEF, FLEE, MDEF, Lv)
var req_to := ""


func _mp():
	return world.mp


func active() -> bool:
	return foe != ""


func _send(e: String, to: String, p: Dictionary = {}) -> void:
	p["to"] = to
	Net.send(_mp().map_ch, e, p)


func _my_stats() -> Dictionary:
	return {"def": int(Game.D.def), "vdef": int(Game.D.vdef), "flee": int(Game.D.flee), "mdef": int(Game.D.mdef),
		"lv": int(Game.P.blv), "n": Game.P.name}


func is_foe(r) -> bool:
	return active() and r is RemotePlayer and is_instance_valid(r) and r.pid == foe


func foe_node():
	var r = _mp().remotes.get(foe)
	return r if r and is_instance_valid(r) else null


# ---------------------------------------------------------------- Herausfordern
func challenge(r) -> void:
	if not _mp().active():
		Game.msg.emit("Duelle gehen nur online.", Color(1, 0.7, 0.5))
		return
	if active() or world.trade.busy():
		Game.msg.emit("Du bist gerade beschäftigt.", Color(1, 0.7, 0.5))
		return
	if world.map_id == "stadt":
		Game.msg.emit("In der Stadt sind Duelle verboten – geh vor die Tore.", Color(1, 0.7, 0.5))
		return
	req_to = r.pid
	_send("du_req", r.pid, {"n": Game.P.name})
	Game.msg.emit("Du forderst %s zum Duell heraus!" % r.info.get("name", "?"), Color(1, 0.75, 0.5))


func on_msg(from: String, e: String, p: Dictionary) -> void:
	var r = _mp().remotes.get(from)
	var who := str(p.get("n", r.info.get("name", "?") if r else "?"))
	match e:
		"du_req":
			if active() or world.trade.busy() or world.player.dead:
				_send("du_no", from, {})
				return
			Audio.ui("party_invite", -4.0)
			ui.dialog("Duell", "%s fordert dich zum Duell heraus! Wer zuerst auf 1 HP fällt, verliert (kein Tod, keine Strafe)." % who, ["Annehmen", "Ablehnen"], func(i):
				ui.close_dialog()
				if i == 0 and _mp().remotes.has(from) and not active():
					_send("du_ok", from, _my_stats())
				else:
					_send("du_no", from, {}))
		"du_no":
			if req_to == from:
				req_to = ""
				Game.msg.emit("%s hat das Duell abgelehnt." % who, Color(1, 0.7, 0.5))
		"du_ok":
			# Herausforderer bekommt die Zusage und antwortet mit seinen Werten
			if req_to == from and not active():
				req_to = ""
				_start(from, who, p)
				_send("du_go", from, _my_stats())
		"du_go":
			if not active():
				_start(from, who, p)
		"du_hit":
			if foe == from:
				_take_hit(r, int(p.get("d", 0)), bool(p.get("c", false)), str(p.get("s", "")))
		"du_miss":
			if foe == from and r:
				r.attack_anim = 0.25
				r.face_towards(world.player.position)
				world.float_text(Vector3(world.player.position.x, world.player.position.y, 60), "MISS", Color(0.8, 0.8, 0.85))
		"du_hp":
			if foe == from and r:
				r.hp = int(p.get("hp", r.hp))
				r.maxhp = int(p.get("mhp", r.maxhp))
		"du_end":
			if foe == from:
				var i_won := str(p.get("w", "")) == Net.my_id
				_finish(i_won)


func _start(id: String, who: String, st: Dictionary) -> void:
	foe = id
	foe_name = who
	foe_st = st
	Audio.jingle("jobup")
	Game.msg.emit("Duell gegen %s! Tippe ihn an, um anzugreifen." % who, Color(1, 0.6, 0.45))
	world.float_text(Vector3(world.player.position.x, world.player.position.y, 90), "DUELL!", Color(1, 0.5, 0.35), 1.6)
	_send("du_hp", id, {"hp": int(Game.P.hp), "mhp": int(Game.D.maxhp)})


func _finish(won: bool) -> void:
	var name := foe_name
	foe = ""
	foe_st = {}
	world.player.target = null
	world.player.stop()
	if won:
		SteamApi.unlock("DUEL_WIN")
		Audio.jingle("mvp")
		Game.msg.emit("Du hast das Duell gegen %s gewonnen!" % name, Color(1, 0.85, 0.35))
		world.float_text(Vector3(world.player.position.x, world.player.position.y, 90), "SIEG!", Color(1, 0.85, 0.3), 2.0)
		world.mp.say("/gg", "local")
	else:
		Game.msg.emit("Du hast das Duell gegen %s verloren." % name, Color(0.8, 0.8, 0.9))
	Game.changed.emit()


func tick() -> void:
	if active() and foe_node() == null:
		Game.msg.emit("Dein Duellgegner ist nicht mehr da.", Color(0.8, 0.8, 0.9))
		foe = ""
		world.player.target = null


func give_up() -> void:
	if active():
		_send("du_end", foe, {"w": foe})
		_finish(false)


# ---------------------------------------------------------------- Kampf
func _hit_chance(bonus: int = 0) -> float:
	return clamp(80.0 + Game.D.hit + bonus - int(foe_st.get("flee", 0)), 5.0, 95.0)


func _phys(mod: float, hit_bonus: int = 0, crit_bonus: int = 0) -> Dictionary:
	var crit: bool = randf() * 100.0 < Game.D.crit + crit_bonus
	if not crit and randf() * 100.0 >= _hit_chance(hit_bonus):
		return {"miss": true}
	var atk: float = randf_range(Game.D.atk * 0.85, Game.D.atk * 1.05) * mod / 100.0
	atk *= 1.0 + Game.D.dmg_pct / 100.0
	var dmg: float = atk
	if not crit:
		dmg = dmg * (100.0 - min(80, int(foe_st.get("def", 0)))) / 100.0 - randi_range(int(foe_st.get("vdef", 0)) / 2, int(foe_st.get("vdef", 0)))
	else:
		dmg *= 1.4
	# Duelle sollen ein paar Schläge dauern: halber Schaden gegen Spieler (wie in RO-PvP-Räumen)
	return {"miss": false, "d": max(1, int(dmg * 0.5)), "c": crit}


func auto_attack(r) -> void:
	var res := _phys(100.0)
	world.snd(world.swing_snd(), world.player.position, -3.0)
	if Game.D.wtype == "bow":
		world._arrow(world.player.position, r.position)
	if res.miss:
		world.float_text(Vector3(r.position.x, r.position.y, 70), "MISS", Color(0.8, 0.8, 0.85))
		_send("du_miss", foe)
		return
	FX.make(world.fx_layer, "slash", Vector3(r.position.x, r.position.y, 20)).life = 0.2
	_deal(r, res.d, res.c, "")


func skill(id: String, lv: int, r) -> void:
	var s: Dictionary = DB.SKILLS[id]
	var mod: float = DB.skill_val(s.get("mod", [100, 0]), lv)
	var hits := 1
	if s.has("hits"):
		hits = max(1, int(DB.skill_val(s.hits, lv))) if s.hits is Array else int(s.hits)
	if s.type == "bolt":
		hits = lv
	if s.type in ["bolt", "magic", "magic_aoe"]:
		var total := 0
		for i in hits:
			var matk: float = randf_range(Game.D.matk_min, max(Game.D.matk_min, Game.D.matk_max)) * mod / 100.0
			total += max(1, int(matk * (100.0 - min(80, int(foe_st.get("mdef", 0)))) / 100.0 * 0.5))
		var f = FX.make(world.fx_layer, "burst", Vector3(r.position.x, r.position.y, 40))
		f.color = DB.ELEMENT_COLORS[int(s.get("element", 0))]
		f.radius = 22
		_deal(r, total, false, s.name)
		return
	var total2 := 0
	var crit := false
	for i in hits:
		var res := _phys(mod, int(s.get("hit_bonus", 0)) * lv, int(s.get("crit_bonus", 0)))
		if not res.miss:
			total2 += res.d
			crit = crit or res.c
	if total2 <= 0:
		world.float_text(Vector3(r.position.x, r.position.y, 70), "MISS", Color(0.8, 0.8, 0.85))
		_send("du_miss", foe)
		return
	FX.make(world.fx_layer, "slash", Vector3(r.position.x, r.position.y, 20))
	_deal(r, total2, crit, s.name)


func _deal(r, dmg: int, crit: bool, sname: String) -> void:
	world.float_text(Vector3(r.position.x + randf_range(-6, 6), r.position.y, 70), str(dmg), Color(1, 0.95, 0.4) if crit else Color(1, 1, 1), 1.2 if crit else 1.0)
	world.snd("hit_crit" if crit else world.hit_snd(), r.position, 0.0)
	r.hp = max(1, r.hp - dmg)
	_send("du_hit", foe, {"d": dmg, "c": crit, "s": sname})


func _take_hit(r, dmg: int, crit: bool, sname: String) -> void:
	if r:
		r.attack_anim = 0.25
		r.face_towards(world.player.position)
	var out := dmg
	if Game.barrier > 0:
		var ab: int = min(Game.barrier, out)
		Game.barrier -= ab
		out -= ab
	Game.P.hp = max(1, int(Game.P.hp) - out)
	world.snd("player_hurt", world.player.position, -1.0)
	world.float_text(Vector3(world.player.position.x + randf_range(-6, 6), world.player.position.y, 60),
		(sname + " " if sname != "" else "") + str(out), Color(1, 0.35, 0.35), 1.2 if crit else 1.0)
	world.player.view.modulate = Color(1.6, 0.6, 0.6)
	if world.player.sitting:
		world.player.stand_up()
	_send("du_hp", foe, {"hp": int(Game.P.hp), "mhp": int(Game.D.maxhp)})
	if int(Game.P.hp) <= 1:
		_send("du_end", foe, {"w": foe})
		_finish(false)
	Game.changed.emit()
