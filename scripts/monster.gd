class_name Monster
extends Actor
## Monster mit RO-artiger KI: passiv/aggressiv, Verfolgen, Angriffsverzögerung.

var d: Dictionary
var hp = 1
var no_respawn := false
var dead = false
var sprite: Sprite2D
var state = "idle"
var think_t = 0.0
var attack_t = 0.0
var aggro_on = false
var spawn_tile = Vector2i.ZERO
var stolen = false
var status = {}       # freeze/stun/poison -> Restzeit
var poison_tick = 0.0
var hurt_flash = 0.0
var mark_pct := 0.0          # Zielmarke: Mehrschaden in %
var mark_until := 0
var kick := Vector2.ZERO     # sichtbarer Rückstoß beim Treffer (nur Darstellung)
var squash := 0.0            # kurzes Stauchen beim Treffer
var hovered = false
var label: Label
var frame_t = 0.0
var size_px = Vector2(32, 32)
var death_t = 0.0
var mid := ""
var remote := false
var tgt = null
var dealers := {}
# Monster-Skills wie in RO (Zauber, Stampfen, Heilen, Wut, Teleport, Herbeirufen …)
var casting := {}
var sk_cd := {}
var skill_t := 0.5
var bash := 0.0
var bash_status := ""
var loot: Array = []
var master = null


func setup(mob_id: String) -> void:
	d = DB.mob(mob_id)
	hp = d.hp
	speed = float(d.speed)
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/mobs/%s.png" % mob_id)
	sprite.hframes = 2
	# Monster-Pixelart v3: 1 Texturpixel = 1 Bildpunkt im Spiel (2 Frames nebeneinander)
	size_px = Vector2(sprite.texture.get_width() / 2.0, sprite.texture.get_height())
	sprite.scale = Vector2.ONE
	sprite.offset = Vector2(0, -size_px.y / 2.0 + 3)
	add_child(sprite)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(1, 0.85, 0.85) if d.aggro else Color(0.95, 0.95, 1))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(180, 16)
	label.position = Vector2(-90, 8)
	label.text = "%s (Lv %d)" % [d.name, d.lv]
	if d.get("mvp", false):
		label.text = "[MVP] " + label.text
		label.add_theme_color_override("font_color", Color(1, 0.8, 0.3))
	label.visible = false
	add_child(label)
	think_t = randf() * 2.0


func hit_rect() -> Rect2:
	return Rect2(position + Vector2(-size_px.x / 2 - 4, -size_px.y - 2), size_px + Vector2(8, 10))


func _draw() -> void:
	if dead:
		return
	draw_set_transform(Vector2(0, 3), 0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, size_px.x * 0.4, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if hp < d.hp or hovered:
		var w = 36.0
		draw_rect(Rect2(-w / 2 - 1, 4, w + 2, 5), Color(0.1, 0.1, 0.12))
		draw_rect(Rect2(-w / 2, 5, w * float(hp) / d.hp, 3), Color(0.9, 0.25, 0.25) if not d.get("mvp", false) else Color(1, 0.6, 0.1))
	if world and world.player and world.player.target == self:
		draw_arc(Vector2(0, 2), size_px.x * 0.45 + 4, 0, TAU, 24, Color(1, 0.3, 0.3, 0.8), 2)
	if has_status("stun"):
		for i in 3:
			var a = Time.get_ticks_msec() / 300.0 + i * TAU / 3
			draw_circle(Vector2(cos(a) * 10, -size_px.y - 4 + sin(a) * 3), 2.5, Color(1, 0.95, 0.4))


func has_status(s: String) -> bool:
	return status.get(s, 0.0) > 0.0


func update(delta: float) -> void:
	if dead:
		death_t += delta
		modulate.a = max(0.0, 1.0 - death_t * 2.0)
		return
	for k in status.keys():
		status[k] -= delta
		if status[k] <= 0:
			status.erase(k)
	hurt_flash = max(0.0, hurt_flash - delta)
	kick = kick.lerp(Vector2.ZERO, 1.0 - exp(-delta * 12.0))
	squash = max(0.0, squash - delta * 3.5)
	var col = Color.WHITE
	if has_status("freeze"):
		col = Color(0.55, 0.8, 1.3)
	elif has_status("sleep"):
		col = Color(0.6, 0.6, 0.8)
	elif has_status("curse"):
		col = Color(0.8, 0.5, 0.7)
	elif has_status("blind"):
		col = Color(0.55, 0.55, 0.6)
	elif has_status("poison"):
		col = Color(0.85, 0.6, 1.0)
	if hurt_flash > 0.1:
		col = Color(2.6, 2.6, 2.6)      # erst weiß aufblitzen …
	elif hurt_flash > 0:
		col = Color(1.6, 0.75, 0.75)    # … dann rötlich abklingen
	sprite.modulate = col
	label.visible = hovered or (world.player.target == self)
	queue_redraw()
	if has_status("poison") and not remote:
		poison_tick += delta
		if poison_tick >= 1.0:
			poison_tick = 0.0
			var pd: int = max(1, d.hp / 60)
			if hp > pd:
				hp -= pd
				world.float_text(Vector3(position.x, position.y, -(-size_px.y)), str(pd), Color(0.8, 0.5, 1), 0.8)
				world.mp.mob_hp(self)
	if has_status("freeze") or has_status("stun") or has_status("sleep"):
		return
	# Animation
	frame_t += delta * (2.5 if not moving else 6.0)
	sprite.frame = int(frame_t) % 2
	attack_t = max(0.0, attack_t - delta)
	if not casting.is_empty() and not remote:
		# Zaubert gerade: steht still, bis die Zauberzeit abgelaufen ist
		casting.t = float(casting.t) + delta
		if float(casting.t) >= float(casting.total):
			var c := casting
			casting = {}
			world.mob_cast_done(self, c)
		return
	if remote:
		# Ein anderer Spieler steuert dieses Monster – nur Bewegung darstellen
		step_path(delta, speed * (0.5 if has_status("curse") else 1.0))
		_flip()
		return
	# Ziel bestimmen (lokaler Spieler oder andere Spieler)
	if tgt != null and (not is_instance_valid(tgt) or tgt.dead):
		tgt = null
		aggro_on = false
	if d.aggro and not aggro_on:
		var best = null
		var bd = 8.0
		for pl in world.all_players():
			if pl.dead:
				continue
			var dd = dist_tiles(pl)
			if dd <= 7 and dd < bd and world.has_los(tile(), pl.tile()):
				best = pl
				bd = dd
		if best:
			tgt = best
			aggro_on = true
			world.mob_snd(self, "attack", -9.0)
	if aggro_on and tgt == null:
		tgt = world.player if not world.player.dead else null
		if tgt == null:
			aggro_on = false
	if aggro_on and tgt != null:
		skill_t -= delta
		if skill_t <= 0.0:
			skill_t = 0.8
			if world.mob_try_skill(self):
				_flip()
				return
		var dist = dist_tiles(tgt)
		if dist > 14:
			aggro_on = false
			tgt = null
			stop()
			world.mp.mob_moved(self)
		elif dist <= d.range and world.has_los(tile(), tgt.tile()):
			if not path.is_empty():
				stop()
				world.mp.mob_moved(self)
			face_towards(tgt.position)
			if attack_t <= 0.0:
				attack_t = d.delay / 1000.0 * (0.7 if has_status("rage") else 1.0)
				attack_visual(tgt)
				if tgt == world.player:
					world.mob_attack(self)
					world.mp.mob_attack_local_notify(self)
				else:
					world.mp.mob_attack_remote(self, tgt)
		elif speed > 0:
			think_t -= delta
			if think_t <= 0.0 or path.is_empty():
				think_t = 0.4
				go_to(tgt.position)
				world.mp.mob_moved(self)
	else:
		think_t -= delta
		if think_t <= 0.0 and speed > 0 and d.get("looter", false) and loot.size() < 10:
			# Sammler wie Poring: hebt Items vom Boden auf (lässt sie beim Tod wieder fallen)
			var it = world.nearest_item(position, 4.0)
			if it != null:
				think_t = 0.5
				if position.distance_to(it.position) < 20.0:
					world.mob_pickup(self, it)
				else:
					go_to(it.position)
					world.mp.mob_moved(self)
		if think_t <= 0.0 and speed > 0:
			think_t = randf_range(2.0, 6.0)
			if randf() < 0.6:
				var t = tile() + Vector2i(randi_range(-4, 4), randi_range(-4, 4))
				if Vector2(t - spawn_tile).length() < 12:
					go_to(tile_center(t))
					world.mp.mob_moved(self)
	step_path(delta, speed * (0.5 if has_status("curse") else 1.0))
	_flip()


func _flip() -> void:
	if facing == 3:
		sprite.flip_h = true
	elif facing == 1:
		sprite.flip_h = false


func attack_visual(target) -> void:
	if target == null or not is_instance_valid(target):
		return
	face_towards(target.position)
	_flip()
	var tw = create_tween()
	var dir = (target.position - position).normalized() * 6
	tw.tween_property(sprite, "position", dir, 0.08)
	tw.tween_property(sprite, "position", Vector2.ZERO, 0.12)


func take_hit(dmg: int, from_player: bool = true) -> void:
	if dead:
		return
	hp -= dmg
	if dmg > 0:
		hurt_flash = 0.17
		var src: Vector2 = world.player.position if from_player and world.player else position + Vector2(randf_range(-1, 1), -1)
		var dir := (position - src).normalized()
		var big := 1.0 if size_px.y < 60 else 0.45   # große Monster wackeln weniger
		kick = dir * 7.0 * big
		squash = 0.28 * big
		if from_player:
			world.hitstop(0.035)
	if from_player:
		if not aggro_on:
			world.mob_assist(self)
		aggro_on = true
		tgt = world.player
		var me: String = Net.my_id if world.mp.active() else "local"
		dealers[me] = int(dealers.get(me, 0)) + dmg
	if dmg > 0:
		status.erase("freeze")
		status.erase("sleep")
	if hp <= 0:
		hp = 0
		dead = true
		label.visible = false
		queue_redraw()
