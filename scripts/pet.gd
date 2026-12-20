class_name Pet
extends Actor
## Haustier wie in Ragnarok: läuft seinem Besitzer hinterher, spricht ab und zu, freut sich übers Futter.

var mob_id := ""
var pet_name := ""
var owner_node: Node2D
var sprite: Sprite2D
var size_px := Vector2(32, 32)
var frame_t := 0.0
var talk_text := ""
var talk_t := 0.0
var idle_talk_t := 0.0
var emote := ""
var emote_t := 0.0
var hop := 0.0
var is_mine := false


func setup(mid: String, owner: Node2D, pname: String, mine: bool) -> void:
	mob_id = mid
	owner_node = owner
	pet_name = pname
	is_mine = mine
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/mobs/%s.png" % mid)
	sprite.hframes = 2
	size_px = Vector2(sprite.texture.get_width() / 2.0, sprite.texture.get_height())
	sprite.offset = Vector2(0, -size_px.y / 2.0 + 3)
	add_child(sprite)
	speed = 175.0
	idle_talk_t = randf_range(15.0, 40.0)


func say(text: String, dur: float = 3.0) -> void:
	talk_text = text
	talk_t = dur


func show_emote(e: String) -> void:
	emote = e
	emote_t = 2.2


func update(delta: float) -> void:
	if not is_instance_valid(owner_node):
		return
	# Folgen: bleibt in 1–2 Feldern Abstand hinter dem Besitzer, teleportiert bei großer Distanz
	var d: float = position.distance_to(owner_node.position)
	if d > T * 12:
		position = owner_node.position + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * T
		path.clear()
	elif d > T * 2.2 and path.is_empty():
		var behind := Vector2.ZERO
		match int(owner_node.facing):
			0: behind = Vector2(0, -1)
			1: behind = Vector2(1, 0)
			2: behind = Vector2(0, 1)
			3: behind = Vector2(-1, 0)
		var target: Vector2 = owner_node.position + behind * T + Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)) * T
		if not go_to(target):
			position = position.move_toward(owner_node.position, speed * delta)
	var spd: float = speed * (1.5 if d > T * 5 else 1.0)
	step_path(delta, spd)
	if path.size() > 0 and position.distance_to(owner_node.position) < T * 1.1:
		path.clear()
	# Animation wie bei Monstern: 2 Frames, beim Laufen schneller
	frame_t += delta * (6.0 if moving else 2.0)
	sprite.frame = int(frame_t) % 2
	if hop > 0.0:
		hop = max(0.0, hop - delta)
		sprite.position.y = -sin(hop / 0.5 * PI) * 10.0
	else:
		sprite.position.y = 0.0
	if talk_t > 0.0:
		talk_t -= delta
	if emote_t > 0.0:
		emote_t -= delta
	if is_mine:
		idle_talk_t -= delta
		if idle_talk_t <= 0.0:
			idle_talk_t = randf_range(25.0, 60.0)
			var lines: Array = DB.PETS.get(mob_id, {}).get("talk", [])
			if not lines.is_empty():
				say(lines[randi() % lines.size()])
