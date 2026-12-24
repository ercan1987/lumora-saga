class_name Player
extends Actor
## Die Spielfigur: Klick-Bewegung, Auto-Angriff, Zauber wirken, Sitzen.

var view: CharacterView
var target = null          # Monster, das automatisch angegriffen wird
var action = {}           # ausstehende Aktion: talk/pickup/skill
var attack_cd = 0.0
var attack_anim = 0.0
var chase_tile := Vector2i(-999, -999)
var pending_hit = {}       # Treffer wartet auf den Aufprall-Frame der Angriffsanimation
var sitting = false
var dead = false
var casting = {}          # {id, lv, target, pos, t, total}
var skill_delay = 0.0
var regen_hp_t = 0.0
var regen_sp_t = 0.0
var regen_skill_t = 0.0
var poison_t = 0.0
var name_label: Label
var step_t = 0.0
var bubble: PanelContainer
var bubble_lbl: Label
var bubble_t = 0.0
var step_i = 0


func _ready() -> void:
	view = CharacterView.new()
	add_child(view)
	refresh_look()
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 11)
	name_label.add_theme_color_override("font_color", Color.WHITE)
	name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	name_label.add_theme_constant_override("outline_size", 4)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.size = Vector2(160, 16)
	name_label.position = Vector2(-80, 6)
	add_child(name_label)
	name_label.text = Game.P.name
	bubble = PanelContainer.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.94)
	sb.border_color = Color(0.3, 0.35, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	bubble.add_theme_stylebox_override("panel", sb)
	bubble_lbl = Label.new()
	bubble_lbl.add_theme_font_size_override("font_size", 11)
	bubble_lbl.add_theme_color_override("font_color", Color(0.1, 0.1, 0.2))
	bubble_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_lbl.custom_minimum_size.x = 140
	bubble.add_child(bubble_lbl)
	bubble.visible = false
	bubble.z_index = 70
	add_child(bubble)


func refresh_look() -> void:
	var we = Game.weapon_entry()
	var wid: String = str(we.id) if we != null else ""
	view.setup(Game.look_name(), Game.HAIR_COLORS[int(Game.P.hair) % Game.HAIR_COLORS.size()], true, wid, Game.visible_equip())


func _draw() -> void:
	draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.45))
	draw_circle(Vector2.ZERO, 13, Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if not casting.is_empty():
		var pct: float = clamp(casting.t / max(0.01, casting.total), 0, 1)
		draw_rect(Rect2(-22, -70, 44, 6), Color(0.1, 0.1, 0.15))
		draw_rect(Rect2(-21, -69, 42 * pct, 4), Color(0.4, 0.8, 1.0))
	if Game.barrier > 0:
		draw_arc(Vector2(0, -24), 26, 0, TAU, 32, Color(1, 1, 0.7, 0.55), 2)
	if Game.has_status("poison"):
		draw_circle(Vector2(0, -60), 3, Color(0.6, 0.3, 0.8))


func stand_up() -> void:
	if sitting:
		sitting = false
		Audio.ui("sit", -6.0, 1.2)
		Game.msg.emit("Du stehst auf.", Color(0.8, 0.8, 0.8))


func toggle_sit() -> void:
	if dead:
		return
	if sitting:
		stand_up()
		return
	if Game.skill_lv("nv_basic") < 3:
		Game.msg.emit("Sitzen erfordert Grundausbildung Lv 3.", Color(1, 0.6, 0.5))
		return
	stop()
	target = null
	action = {}
	sitting = true
	Audio.ui("sit", -4.0)
	Game.msg.emit("Du setzt dich. (Doppelte Regeneration)", Color(0.8, 0.8, 0.8))


func walk_to(p: Vector2) -> void:
	if world and world.trade and not world.trade.vend.is_empty():
		Game.msg.emit("Dein Verkaufsstand ist geöffnet. Schließe ihn, um weiterzugehen.", Color(1, 0.85, 0.5))
		return
	if dead or _locked():
		return
	stand_up()
	cancel_cast()
	target = null
	action = {}
	go_to(p)


func attack(mob) -> void:
	if dead or _locked():
		return
	stand_up()
	cancel_cast()
	target = mob
	action = {}


func cancel_cast() -> void:
	if not casting.is_empty():
		casting = {}
		queue_redraw()


func _locked() -> bool:
	if world and world.trade and not world.trade.vend.is_empty():
		return true
	return Game.has_status("freeze") or Game.has_status("stun") or Game.has_status("sleep")


const EMOTES := {"/!": "ex", "/?": "q", "/lv": "lv", "/ho": "ho", "/swt": "swt", "/an": "an", "/...": "dots",
	"/zzz": "zzz", "/heh": "heh", "/thx": "thx", "/gg": "gg", "/$": "money"}
const EMOTE_KEYS := ["/!", "/?", "/ho", "/lv", "/swt", "/heh", "/an", "/thx", "/...", "/gg"]
var emote := ""
var emote_t := 0.0


func show_emote(text: String) -> bool:
	## Ragnarok-Emotes: Befehl im Chat oder Alt+1..0 zeigt eine Blase über dem Kopf
	var k = text.strip_edges().to_lower()
	if EMOTES.has(k):
		emote = EMOTES[k]
		emote_t = 3.0
		return true
	return false


func say(text: String) -> void:
	if show_emote(text):
		return
	bubble_lbl.text = text
	bubble.visible = true
	bubble.reset_size()
	bubble.position = Vector2(-bubble.size.x / 2, -92 - bubble.size.y)
	bubble_t = 5.0


func update(delta: float) -> void:
	refresh_look()
	if bubble_t > 0:
		bubble_t -= delta
		if bubble_t <= 0:
			bubble.visible = false
	if dead:
		view.set_pose(facing, 4)
		view.modulate = Color(0.6, 0.6, 0.7, 0.8)
		return
	view.modulate = Color(0.6, 0.8, 1.0) if Game.has_status("freeze") else Color.WHITE
	attack_cd = max(0.0, attack_cd - delta)
	attack_anim = max(0.0, attack_anim - delta)
	if not pending_hit.is_empty():
		pending_hit.t -= delta
		if pending_hit.t <= 0.0:
			var ht = pending_hit.target
			pending_hit = {}
			if is_instance_valid(ht) and not ht.dead and dist_tiles(ht) <= int(Game.D.range) + 1:
				world.player_auto_attack(ht)
				view.weapon_hit()
	skill_delay = max(0.0, skill_delay - delta)
	_regen(delta)
	if _locked():
		_pose()
		return
	if not casting.is_empty():
		casting.t += delta
		queue_redraw()
		if casting.t >= casting.total:
			var c = casting
			casting = {}
			world.finish_cast(c)
		_pose()
		return
	# Ausstehende Aktion
	if not action.is_empty():
		_do_action(delta)
	elif target != null:
		if not is_instance_valid(target) or target.dead:
			target = null
			stop()
		else:
			var rng: int = Game.D.range
			if dist_tiles(target) <= rng and world.has_los(tile(), target.tile()):
				stop()
				face_towards(target.position)
				if attack_cd <= 0.0:
					if Game.weight_ratio() >= 0.9:
						Game.msg.emit("Du bist überladen und kannst nicht angreifen!", Color(1, 0.5, 0.4))
						target = null
					else:
						# Ausholen -> Aufprall -> Ausschwingen: der Schaden kommt erst, wenn die Waffe trifft
						attack_cd = Game.D.adelay
						var new8: bool = view.rig != null
						# Neue Figuren schwingen die Waffe mit Gewicht: etwas mehr Zeit für Ausholen und Ausschwingen
						var dur: float = clamp(Game.D.adelay * 0.85, 0.16, 0.50 if new8 else 0.34)
						attack_anim = dur
						view.attack(0.33 / dur)
						pending_hit = {"t": dur * (WeaponRig.CONTACT if new8 else 0.36), "target": target}
			elif path.is_empty() or target.tile() != chase_tile:
				# nur neu planen, wenn das Ziel tatsächlich die Kachel gewechselt hat (kein Zufalls-Ruckeln)
				chase_tile = target.tile()
				go_to(target.position)
	var spd: float = Game.D.move * (0.6 if Game.has_status("curse") else 1.0)
	if Game.weight_ratio() >= 0.9:
		spd *= 0.6
	step_path(delta, spd)
	_pose()


func _do_action(delta: float) -> void:
	var a = action
	match a.type:
		"talk":
			if not is_instance_valid(a.npc):
				action = {}
				return
			if dist_tiles(a.npc) <= 2:
				stop()
				face_towards(a.npc.position)
				action = {}
				world.talk(a.npc)
			elif path.is_empty():
				if not go_to(a.npc.position):
					action = {}
		"pickup":
			if not is_instance_valid(a.item):
				action = {}
				return
			if position.distance_to(a.item.position) < 40:
				stop()
				action = {}
				world.pickup(a.item)
			elif path.is_empty():
				if not go_to(a.item.position):
					action = {}
		"skill":
			var rng: int = a.range
			var tp: Vector2 = a.pos
			if a.target != null:
				if not is_instance_valid(a.target) or a.target.dead:
					action = {}
					return
				tp = a.target.position
			var close: bool = position.distance_to(tp) <= rng * T + 16
			if a.target != null:
				close = dist_tiles(a.target) <= rng and world.has_los(tile(), a.target.tile())
			if close:
				stop()
				face_towards(tp)
				action = {}
				world.begin_cast(a.id, a.lv, a.target, tp)
			elif path.is_empty():
				if not go_to(tp):
					action = {}
	step_path(delta, Game.D.move * (0.6 if Game.has_status("curse") else 1.0))


## Schlagbewegung ohne eigenes Ausholen (Skills, Mitspieler): neue Figuren steigen kurz vor dem Hieb ein
func swing() -> void:
	if view.rig:
		attack_anim = 0.34
		view.strike(0.45, 0.24)
	else:
		attack_anim = 0.25


func _pose() -> void:
	var fr = 0
	if sitting:
		fr = 4
	elif not casting.is_empty():
		fr = 5
	elif attack_anim > 0.0:
		fr = 3
	elif moving:
		anim_t += get_process_delta_time()
		fr = 1 + int(anim_t * 7.0) % 2
		step_t += get_process_delta_time()
		if step_t >= 0.29:
			step_t = 0.0
			step_i += 1
			_footstep()
	view.set_pose(facing, fr)


func _regen(delta: float) -> void:
	var mult = 2.0 if sitting else 1.0
	var over = Game.weight_ratio() >= 0.5
	regen_hp_t += delta * mult
	regen_sp_t += delta * mult
	regen_skill_t += delta
	if regen_hp_t >= 6.0:
		regen_hp_t = 0.0
		if not over and int(Game.P.hp) < int(Game.D.maxhp):
			var v: int = max(1, Game.D.maxhp / 200 + Game.D.s.vit / 5) + int(Game.D.get("hpregen", 0))
			Game.P.hp = min(Game.D.maxhp, int(Game.P.hp) + v)
			Game.changed.emit()
	if regen_sp_t >= 8.0:
		regen_sp_t = 0.0
		if not over and int(Game.P.sp) < int(Game.D.maxsp):
			var v: int = 1 + Game.D.maxsp / 100 + Game.D.s.int / 6 + int(Game.D.get("spregen", 0))
			Game.P.sp = min(Game.D.maxsp, int(Game.P.sp) + v)
			Game.changed.emit()
	if regen_skill_t >= 10.0:
		regen_skill_t = 0.0
		var lv = 0
		if lv > 0 and int(Game.P.hp) < int(Game.D.maxhp):
			var v = int(lv * 5 + Game.D.maxhp * 0.002 * lv)
			Game.P.hp = min(Game.D.maxhp, int(Game.P.hp) + v)
			world.float_text(Vector3(position.x, position.y, -(-50)), "+%d" % v, Color(0.5, 1, 0.5), 0.8)
			Game.changed.emit()
	if Game.has_status("poison"):
		poison_t += delta
		if poison_t >= 1.0:
			poison_t = 0.0
			if int(Game.P.hp) > Game.D.maxhp / 4:
				var dmg: int = max(1, Game.D.maxhp / 50)
				Game.P.hp = int(Game.P.hp) - dmg
				world.float_text(Vector3(position.x, position.y, -(-50)), str(dmg), Color(0.8, 0.5, 1), 0.8)
				Game.changed.emit()


func _footstep() -> void:
	var t: int = world.gen.get_t(tile().x, tile().y)
	var kind := "step_grass"
	match t:
		MapGen.T.COBBLE, MapGen.T.WOOD:
			kind = "step_stone"
		MapGen.T.SAND0, MapGen.T.SAND1, MapGen.T.DIRT:
			kind = "step_sand"
		MapGen.T.CAVE0, MapGen.T.CAVE1, MapGen.T.CRYSTAL:
			kind = "step_cave"
	Audio.sfx(kind + str(step_i % 2), position, -13.0, 0.1)
