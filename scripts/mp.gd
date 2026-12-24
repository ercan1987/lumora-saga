class_name MP
extends Node
## Mehrspieler-Logik einer Karte.
## Der Spieler mit dem frühesten Betreten der Karte ist "Host": er steuert die Monster-KI für alle.
## Andere Clients rechnen ihren eigenen Schaden aus und melden Treffer an den Host.

var world
var map_ch := ""
var host_id := ""
var remotes := {}          # id -> RemotePlayer
var mob_by_id := {}        # mid -> Monster
var mid_seq := 0
var poll_t := 0.0
var last_tx := Vector2i(-999, -999)
var last_pos_t := 0.0
var last_state := ""
var map_join_t := 0
var synced := true
var hp_t := 0.0
var maint_t := 0.0
var global_members := {}
var party_members_online := {}
var guild_members_online := {}
var group := {}            # Ergebnis von lumora_group_info
var save_t := 0.0
const GLOBAL := "lumora-global"


var look_sig := ""


func _ready() -> void:
	Net.channel_msg.connect(_on_msg)
	Net.presence.connect(_on_presence)
	Game.changed.connect(_check_look)


func _check_look() -> void:
	## Neue Waffe/Ausrüstung/Beruf sofort für andere Spieler sichtbar machen
	if Game.P.is_empty():
		return
	var we = Game.weapon_entry()
	var pd: Dictionary = Game.P.get("pet", {})
	var sig = "%s|%s|%s|%s" % [Game.P.job, str(we.id) if we != null else "", ",".join(Game.visible_equip()),
		("%s|%s" % [pd.mob, pd.get("name", "")]) if not pd.is_empty() else ""]
	sig += "|%s|%s|%s|%s" % [Game.riding(), Game.skill_lv("hu_falcon"), Game.P.get("has_cart", false), world.trade.vend.get("title", "") if world and world.trade else ""]
	if sig != look_sig:
		look_sig = sig
		retrack()


func active() -> bool:
	return Net.online and Net.my_id != ""


func is_host() -> bool:
	return not active() or host_id == "" or host_id == Net.my_id


func my_pres() -> Dictionary:
	var P: Dictionary = Game.P
	return {"id": Net.my_id, "name": P.name, "job": P.job, "hair": int(P.hair), "sex": str(P.get("sex", "m")), "blv": int(P.blv),
		"wpn": str(Game.weapon_entry().id) if Game.weapon_entry() != null else "",
		"eq": ",".join(Game.visible_equip()),
		"pet": ("%s|%s" % [P.pet.mob, P.pet.get("name", "")]) if not P.get("pet", {}).is_empty() else "",
		"shop": str(world.trade.vend.get("title", "")) if world.trade else "",
		"cart": 1 if bool(P.get("has_cart", false)) else 0,
		"ride": 1 if Game.riding() else 0,
		"falcon": 1 if (P.job in ["hunter", "sniper"] and Game.skill_lv("hu_falcon") > 0) else 0,
		"map": world.map_id, "party": str(P.get("party_id", "")), "guild": str(P.get("guild_id", "")),
		"gname": str(P.get("guild_name", "")), "move": Game.D.get("move", 150.0)}


# ---------------------------------------------------------------- Anmelden / Kanäle
func login_done() -> void:
	## Nach erfolgreicher Anmeldung: globale und Gruppen-Kanäle betreten.
	if not active():
		return
	var gp := my_pres()
	gp.erase("move")
	Net.join(GLOBAL, gp)
	refresh_group()


func refresh_group(cb: Callable = Callable()) -> void:
	if not active():
		return
	Net.rpc_call("lumora_group_info", {"p_id": Net.my_id, "p_secret": Net.secret}, func(data, err):
		if err != null or not (data is Dictionary):
			return
		group = data
		var pid := ""
		var gid := ""
		if data.get("party") is Dictionary:
			pid = str(data.party.id)
		if data.get("guild") is Dictionary:
			gid = str(data.guild.id)
			Game.P.guild_name = str(data.guild.name)
		else:
			Game.P.guild_name = ""
		_switch_group_channel("p", str(Game.P.get("party_id", "")), pid)
		_switch_group_channel("g", str(Game.P.get("guild_id", "")), gid)
		Game.P.party_id = pid
		Game.P.guild_id = gid
		retrack()
		for inv in data.get("invites", []):
			world.ui.show_invite(inv)
		if cb.is_valid():
			cb.call()
		world.ui.refresh_social())


func _switch_group_channel(kind: String, old: String, new: String) -> void:
	if old != "" and old != new:
		Net.leave("lumora-%s-%s" % [kind, old])
	if new != "" and not Net.is_joined("lumora-%s-%s" % [kind, new]):
		Net.join("lumora-%s-%s" % [kind, new], _group_pres())


func _group_pres() -> Dictionary:
	return {"id": Net.my_id, "name": Game.P.name, "job": Game.P.job, "blv": int(Game.P.blv),
		"hp": int(Game.P.hp), "maxhp": int(Game.D.get("maxhp", 1)), "map": world.map_id}


func retrack() -> void:
	if not active():
		return
	var gp := my_pres()
	gp.erase("move")
	Net.track(GLOBAL, gp)
	if map_ch != "":
		var mp := my_pres()
		mp["t"] = map_join_t
		Net.track(map_ch, mp)
	for kind in ["p", "g"]:
		var id := str(Game.P.get("party_id" if kind == "p" else "guild_id", ""))
		if id != "":
			Net.track("lumora-%s-%s" % [kind, id], _group_pres())


func enter_map(id: String) -> void:
	## Wird von world.load_map aufgerufen.
	for r in remotes.values():
		if is_instance_valid(r):
			r.queue_free()
	remotes.clear()
	mob_by_id.clear()
	host_id = ""
	synced = true
	if not active():
		return
	if map_ch != "":
		Net.leave(map_ch)
	map_ch = "lumora-m-" + id
	map_join_t = int(Time.get_unix_time_from_system() * 1000)
	var p := my_pres()
	p["t"] = map_join_t
	Net.join(map_ch, p)
	last_tx = Vector2i(-999, -999)
	retrack()


func register_mob(m) -> void:
	mid_seq += 1
	if m.mid == "":
		m.mid = "%s-%d" % [Net.my_id.substr(0, 6), mid_seq]
	mob_by_id[m.mid] = m
	if active() and is_host():
		Net.send(map_ch, "ms", _mob_info(m))


func _mob_info(m) -> Dictionary:
	var t: Vector2i = m.tile()
	var tgt := Vector2i(-1, -1)
	if not m.path.is_empty():
		var e: Vector2 = m.path[m.path.size() - 1]
		tgt = Vector2i(int(e.x / 32), int(e.y / 32))
	return {"m": m.mid, "k": m.d.id, "x": t.x, "y": t.y, "tx": tgt.x, "ty": tgt.y, "hp": m.hp}


# ---------------------------------------------------------------- Presence
func _on_presence(ch: String, members: Dictionary) -> void:
	if ch == GLOBAL:
		global_members = members
		world.ui.refresh_social()
		return
	if ch.begins_with("lumora-p-"):
		party_members_online = members
		for id in members:
			if remotes.has(id):
				remotes[id].hp = int(members[id].get("hp", 1))
				remotes[id].maxhp = int(members[id].get("maxhp", 1))
		world.ui.refresh_social()
		return
	if ch.begins_with("lumora-g-"):
		guild_members_online = members
		world.ui.refresh_social()
		return
	if ch != map_ch:
		return
	# Spieler hinzufügen / entfernen
	for id in members:
		if id == Net.my_id:
			continue
		var inf: Dictionary = members[id]
		if str(inf.get("map", "")) != world.map_id:
			continue
		if not remotes.has(id):
			var r := RemotePlayer.new()
			r.world = world
			r.position = Actor.tile_center(Vector2i(int(inf.get("x", world.gen.w / 2)), int(inf.get("y", world.gen.h / 2))))
			world.entities.add_child(r)
			r.setup(id, inf)
			remotes[id] = r
			Game.msg.emit("%s ist hier." % inf.get("name", "?"), Color(0.6, 0.85, 1))
			# Neue Spieler bekommen sofort meine Position
			Net.send(map_ch, "ps", _my_pos())
		else:
			remotes[id].apply_info(inf)
	for id in remotes.keys():
		if not members.has(id):
			if is_instance_valid(remotes[id]):
				Game.msg.emit("%s ist gegangen." % remotes[id].info.get("name", "?"), Color(0.6, 0.7, 0.85))
				remotes[id].queue_free()
			remotes.erase(id)
	_elect_host(members)


func _elect_host(members: Dictionary) -> void:
	var best := Net.my_id
	var best_t := map_join_t
	for id in members:
		var inf: Dictionary = members[id]
		if str(inf.get("map", "")) != world.map_id:
			continue
		var t := int(inf.get("t", 0))
		if t < best_t or (t == best_t and str(id) < best):
			best = str(id)
			best_t = t
	var was_host := is_host()
	host_id = best
	var now_host := is_host()
	if was_host and not now_host:
		# Ein anderer Spieler steuert die Monster -> lokale Monster verwerfen, Stand anfordern
		for m in world.mobs:
			m.queue_free()
		world.mobs.clear()
		world.respawns.clear()
		mob_by_id.clear()
		synced = false
		Net.send_now(map_ch, "rq", {})
	elif now_host and not was_host:
		# Wir übernehmen die Monster-KI
		for m in world.mobs:
			m.remote = false
		Game.msg.emit("(Du steuerst jetzt die Monster dieser Karte.)", Color(0.55, 0.6, 0.7))


# ---------------------------------------------------------------- Nachrichten
func _on_msg(ch: String, from: String, e: String, p: Dictionary) -> void:
	if ch == GLOBAL:
		_global_msg(from, e, p)
		return
	if ch.begins_with("lumora-p-") or ch.begins_with("lumora-g-"):
		if e == "c":
			var party := ch.begins_with("lumora-p-")
			world.ui.chat_line("[%s] %s: %s" % ["Gruppe" if party else "Gilde", p.get("n", "?"), p.get("x", "")],
				Color(0.55, 1, 0.65) if party else Color(0.75, 0.75, 1))
			Audio.ui("chat_pop", -8.0)
		elif e == "chg":
			refresh_group()
		return
	if ch != map_ch:
		return
	if e.begins_with("tr_") or e.begins_with("vd_") or e.begins_with("du_"):
		if str(p.get("to", "")) == Net.my_id:
			if e.begins_with("du_"):
				world.duel.on_msg(from, e, p)
			else:
				world.trade.on_msg(from, e, p)
		return
	var r = remotes.get(from)
	match e:
		"mv":
			if r:
				var cur := Actor.tile_center(Vector2i(int(p.x), int(p.y)))
				if r.position.distance_to(cur) > 96:
					r.position = cur
				r.sitting = false
				r.go_to(Actor.tile_center(Vector2i(int(p.tx), int(p.ty))))
		"ps":
			if r:
				var cur2 := Actor.tile_center(Vector2i(int(p.x), int(p.y)))
				if r.path.is_empty() and r.position.distance_to(cur2) > 40:
					r.go_to(cur2)
				r.sitting = bool(p.get("s", false))
				r.dead = bool(p.get("d", false))
				r.hp = int(p.get("hp", r.hp))
				r.maxhp = int(p.get("mhp", r.maxhp))
		"say":
			if r:
				r.say(str(p.get("x", "")))
			world.ui.chat_line("%s: %s" % [p.get("n", "?"), p.get("x", "")], Color(1, 1, 1))
			Audio.ui("chat_pop", -8.0)
		"act":
			_remote_act(r, p)
		"rq":
			if is_host():
				var list: Array = []
				for m in world.mobs:
					if not m.dead:
						list.append(_mob_info(m))
				Net.send_now(map_ch, "sy", {"l": list, "to": from})
		"sy":
			if str(p.get("to", "")) == Net.my_id and not is_host():
				for m in world.mobs:
					m.queue_free()
				world.mobs.clear()
				mob_by_id.clear()
				for inf in p.get("l", []):
					_spawn_remote_mob(inf)
				synced = true
		"ms":
			if not is_host():
				_spawn_remote_mob(p)
		"mm":
			var m = mob_by_id.get(str(p.m))
			if m and not is_host() and not m.dead:
				var cur3 := Actor.tile_center(Vector2i(int(p.x), int(p.y)))
				if m.position.distance_to(cur3) > 80:
					m.position = cur3
				if int(p.tx) >= 0:
					m.go_to(Actor.tile_center(Vector2i(int(p.tx), int(p.ty))))
				else:
					m.stop()
		"mh":
			var m2 = mob_by_id.get(str(p.m))
			if m2 and not m2.dead:
				m2.hp = min(m2.hp, int(p.hp)) if not is_host() else m2.hp
				if not is_host():
					m2.hp = int(p.hp)
				m2.hurt_flash = 0.1
		"hit":
			# Treffer eines anderen Spielers beim Host
			if is_host():
				var m3 = mob_by_id.get(str(p.m))
				if m3 and not m3.dead:
					var dmg := int(p.d)
					m3.dealers[from] = int(m3.dealers.get(from, 0)) + dmg
					if r:
						m3.tgt = r
						m3.aggro_on = true
					m3.take_hit(dmg, false)
					m3.aggro_on = true
					world.float_text(Vector3(m3.position.x + (randf_range(-6, 6)), m3.position.y, -(-m3.size_px.y)), str(dmg), Color(0.85, 0.9, 1), 0.9)
					mob_hp(m3)
					if m3.dead:
						world._kill(m3)
		"st":
			var m4 = mob_by_id.get(str(p.m))
			if m4 and not m4.dead:
				m4.status[str(p.s)] = float(p.dur)
				m4.stop()
				if is_host() and str(p.get("relay", "")) == "":
					p["relay"] = "1"
					Net.send(map_ch, "st", p)
		"ma":
			var m5 = mob_by_id.get(str(p.m))
			if m5 and not m5.dead:
				m5.attack_visual(remotes.get(str(p.t)) if str(p.t) != Net.my_id else world.player)
				if str(p.t) == Net.my_id:
					world.mob_attack(m5)
		"mt":
			var m7 = mob_by_id.get(str(p.m))
			if m7:
				world.remove_tamed_mob(m7)
				if r:
					var ft = FX.make(world.fx_layer, "levelup", m7.position)
					ft.life = 1.0
		"md":
			var m6 = mob_by_id.get(str(p.m))
			if m6:
				if not m6.dead:
					m6.hp = 0
					m6.dead = true
					m6.label.visible = false
				world.resolve_kill(m6, p.get("dl", {}))
		"lvl":
			if r:
				var f = FX.make(world.fx_layer, "levelup", r.position)
				f.life = 1.2
				Audio.sfx("buff", r.position, -6.0)


func _spawn_remote_mob(inf: Dictionary) -> void:
	var id := str(inf.get("k", ""))
	if not DB.MOBS.has(id) or mob_by_id.has(str(inf.m)):
		return
	var m := Monster.new()
	m.world = world
	m.mid = str(inf.m)
	m.remote = true
	var t := Vector2i(int(inf.x), int(inf.y))
	m.position = Actor.tile_center(t)
	m.spawn_tile = t
	world.entities.add_child(m)
	m.setup(id)
	m.hp = int(inf.get("hp", m.hp))
	world.mobs.append(m)
	mob_by_id[m.mid] = m
	if int(inf.get("tx", -1)) >= 0:
		m.go_to(Actor.tile_center(Vector2i(int(inf.tx), int(inf.ty))))


func _remote_act(r, p: Dictionary) -> void:
	if r == null:
		return
	var k := str(p.get("k", ""))
	var m = mob_by_id.get(str(p.get("m", "")))
	if m:
		r.face_towards(m.position)
	if k == "falcon":
		if m and world.view3d:
			world.view3d.falcon_dive_to(r, m.position)
		return
	r.attack_anim = 0.25
	match k:
		"atk":
			var job: String = str(r.info.get("job", "novice"))
			var bow: bool = job in ["archer", "hunter"]
			Audio.sfx("bow_shot" if bow else "swing_med", r.position, -6.0)
			if m:
				if bow:
					world._arrow(r.position, m.position)
				Audio.sfx("arrow_hit" if bow else "hit_slash", m.position, -6.0)
		"sk":
			var sid := str(p.get("s", ""))
			if DB.SKILLS.has(sid):
				var s: Dictionary = DB.SKILLS[sid]
				var el := int(s.get("element", 0))
				var pos := Vector2(float(p.get("px", r.position.x)), float(p.get("py", r.position.y)))
				world.float_text(Vector3(r.position.x, r.position.y, -(-80)), s.name + "!", Color(1, 1, 0.75), 0.7)
				var b = FX.make(world.fx_layer, "burst", pos)
				b.color = DB.ELEMENT_COLORS[el]
				b.radius = 32 + 32 * float(s.get("radius", 0))
				b.life = 0.45
				match s.type:
					"heal": Audio.sfx("heal", pos, -4.0)
					"buff": Audio.sfx("buff", r.position, -4.0)
					_: Audio.sfx(DB.SKILL_SFX.get(sid, DB.ELEMENT_SFX[el]), pos, -3.0)
		"cast":
			var sid2 := str(p.get("s", ""))
			if DB.SKILLS.has(sid2):
				Audio.sfx(DB.CAST_SFX[int(DB.SKILLS[sid2].get("element", 0))], r.position, -8.0)


func _global_msg(from: String, e: String, p: Dictionary) -> void:
	match e:
		"c":
			world.ui.chat_line("[Alle] %s: %s" % [p.get("n", "?"), p.get("x", "")], Color(1, 0.85, 0.55))
			Audio.ui("chat_pop", -8.0)
		"wh":
			if str(p.get("to", "")) == Net.my_id:
				world.ui.chat_line("[von %s] %s" % [p.get("n", "?"), p.get("x", "")], Color(1, 0.7, 0.95))
				world.ui.last_whisper = str(p.get("n", ""))
				Audio.ui("whisper", -4.0)
		"inv":
			if str(p.get("to", "")) == Net.my_id:
				refresh_group()
				Audio.ui("party_invite", -2.0)
		"ann":
			world.ui.chat_line(str(p.get("x", "")), Color(1, 0.8, 0.3))


# ---------------------------------------------------------------- Lokale Ereignisse senden
func _my_pos() -> Dictionary:
	var t: Vector2i = world.player.tile()
	return {"x": t.x, "y": t.y, "s": world.player.sitting, "d": world.player.dead,
		"hp": int(Game.P.hp), "mhp": int(Game.D.maxhp)}


func send_act(kind: String, m = null, extra: Dictionary = {}) -> void:
	if not active() or remotes.is_empty():
		return
	var p := {"k": kind}
	if m != null and is_instance_valid(m) and m is Monster:
		p["m"] = m.mid
	p.merge(extra)
	Net.send(map_ch, "act", p)


func say(text: String, channel: String) -> void:
	if channel == "local":
		world.ui.chat_line("%s: %s" % [Game.P.name, text], Color(1, 1, 1))
		world.player_say(text)
		if active():
			Net.send(map_ch, "say", {"n": Game.P.name, "x": text})
	elif not active():
		Game.msg.emit("Offline – nur lokaler Chat möglich.", Color(1, 0.6, 0.5))
	elif channel == "all":
		world.ui.chat_line("[Alle] %s: %s" % [Game.P.name, text], Color(1, 0.85, 0.55))
		Net.send(GLOBAL, "c", {"n": Game.P.name, "x": text})
	elif channel == "party":
		var pid := str(Game.P.get("party_id", ""))
		if pid == "":
			Game.msg.emit("Du bist in keiner Gruppe.", Color(1, 0.6, 0.5))
			return
		world.ui.chat_line("[Gruppe] %s: %s" % [Game.P.name, text], Color(0.55, 1, 0.65))
		Net.send("lumora-p-" + pid, "c", {"n": Game.P.name, "x": text})
	elif channel == "guild":
		var gid := str(Game.P.get("guild_id", ""))
		if gid == "":
			Game.msg.emit("Du bist in keiner Gilde.", Color(1, 0.6, 0.5))
			return
		world.ui.chat_line("[Gilde] %s: %s" % [Game.P.name, text], Color(0.75, 0.75, 1))
		Net.send("lumora-g-" + gid, "c", {"n": Game.P.name, "x": text})


func whisper(name: String, text: String) -> void:
	if not active():
		return
	for id in global_members:
		if str(global_members[id].get("name", "")).to_lower() == name.to_lower():
			Net.send(GLOBAL, "wh", {"to": id, "n": Game.P.name, "x": text})
			world.ui.chat_line("[an %s] %s" % [global_members[id].name, text], Color(1, 0.7, 0.95))
			return
	Game.msg.emit("%s ist nicht online." % name, Color(1, 0.6, 0.5))


func announce(text: String) -> void:
	if active():
		Net.send(GLOBAL, "ann", {"x": text})


func notify_group_change(kind: String) -> void:
	var id := str(Game.P.get("party_id" if kind == "p" else "guild_id", ""))
	if id != "":
		Net.send("lumora-%s-%s" % [kind, id], "chg", {})


func notify_invite(target_id: String) -> void:
	Net.send_now(GLOBAL, "inv", {"to": target_id})


# ---------------------------------------------------------------- Monster (Host)
func mob_moved(m) -> void:
	if active() and is_host() and not remotes.is_empty():
		Net.send(map_ch, "mm", _mob_info(m))


func mob_hp(m) -> void:
	if active() and is_host() and not remotes.is_empty():
		Net.send(map_ch, "mh", {"m": m.mid, "hp": m.hp})


func mob_status(m, s: String, dur: float) -> void:
	if active() and not remotes.is_empty():
		Net.send(map_ch, "st", {"m": m.mid, "s": s, "dur": dur})


func remote_hit(m, dmg: int) -> void:
	Net.send(map_ch, "hit", {"m": m.mid, "d": dmg})


func mob_attack_remote(m, r) -> void:
	Net.send(map_ch, "ma", {"m": m.mid, "t": r.pid})


func mob_attack_local_notify(m) -> void:
	if active() and not remotes.is_empty():
		Net.send(map_ch, "ma", {"m": m.mid, "t": Net.my_id, "v": 1})


func mob_tamed(m) -> void:
	if active() and not remotes.is_empty():
		Net.send_now(map_ch, "mt", {"m": m.mid})


func mob_died(m) -> void:
	if active() and not remotes.is_empty():
		Net.send_now(map_ch, "md", {"m": m.mid, "dl": m.dealers})


func exp_share(dealers: Dictionary) -> float:
	## Anteil der EXP für mich (0..1) – nach Schaden, Gruppen teilen gleichmäßig.
	var total := 0.0
	for k in dealers:
		total += float(dealers[k])
	if total <= 0.0:
		return 0.0
	var me := Net.my_id if active() else "local"
	var pid := str(Game.P.get("party_id", ""))
	if pid == "" or not active():
		return float(dealers.get(me, 0)) / total
	var party_dmg := 0.0
	for k in dealers:
		if k == me or (remotes.has(k) and str(remotes[k].info.get("party", "")) == pid):
			party_dmg += float(dealers[k])
	var n := 1
	for id in remotes:
		var r = remotes[id]
		if str(r.info.get("party", "")) == pid and abs(int(r.info.get("blv", 1)) - int(Game.P.blv)) <= 15 and not r.dead:
			n += 1
	return party_dmg / total / n


func is_top_dealer(dealers: Dictionary) -> bool:
	var me := Net.my_id if active() else "local"
	var best := ""
	var bd := -1.0
	for k in dealers:
		if float(dealers[k]) > bd:
			bd = float(dealers[k])
			best = str(k)
	return best == me or dealers.is_empty()


# ---------------------------------------------------------------- Schleife
func tick(delta: float) -> void:
	if not active() or world.player == null:
		return
	poll_t += delta
	last_pos_t += delta
	hp_t += delta
	save_t += delta
	for r in remotes.values():
		if is_instance_valid(r):
			r.update(delta)
	if poll_t >= 0.12:
		poll_t = 0.0
		var pl: Player = world.player
		var tx := pl.tile()
		if not pl.path.is_empty():
			var e: Vector2 = pl.path[pl.path.size() - 1]
			tx = Vector2i(int(e.x / 32), int(e.y / 32))
		var st := "%s%s" % [pl.sitting, pl.dead]
		if tx != last_tx:
			last_tx = tx
			var t := pl.tile()
			Net.send(map_ch, "mv", {"x": t.x, "y": t.y, "tx": tx.x, "ty": tx.y})
		if st != last_state or last_pos_t > 2.5:
			last_state = st
			last_pos_t = 0.0
			Net.send(map_ch, "ps", _my_pos())
	if hp_t > 3.0:
		hp_t = 0.0
		var pid := str(Game.P.get("party_id", ""))
		if pid != "":
			Net.track("lumora-p-" + pid, _group_pres())
	if save_t > 45.0:
		save_t = 0.0
		cloud_save()
	if is_host():
		maint_t += delta
		if maint_t > 4.0:
			maint_t = 0.0
			_maintain_spawns()


func _maintain_spawns() -> void:
	## Nach Host-Wechsel: fehlende Monster nachspawnen.
	var want := {}
	for sp in DB.MAPS[world.map_id].spawns:
		want[sp[0]] = int(sp[1])
	for m in world.mobs:
		if not m.dead:
			want[m.d.id] = int(want.get(m.d.id, 0)) - 1
	for r in world.respawns:
		want[r.id] = int(want.get(r.id, 0)) - 1
	for id in want:
		for i in int(want[id]):
			world.respawns.append({"id": id, "t": randf_range(2.0, 8.0) if id != "kristallwyrm" else 120.0})


func cloud_save() -> void:
	if not active():
		return
	Game.P.saved_at = int(Time.get_unix_time_from_system())
	var data: Dictionary = Game.P.duplicate(true)
	data.erase("net_secret")
	Net.rpc_call("lumora_save", {"p_id": Net.my_id, "p_secret": Net.secret, "p_data": data})
