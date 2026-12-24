class_name RemotePlayer
extends Actor
## Ein anderer Spieler auf derselben Karte.

var pid := ""
var info := {}
var view: CharacterView
var name_label: Label
var bubble: PanelContainer
var bubble_lbl: Label
var bubble_t := 0.0
var attack_anim := 0.0
var sitting := false
var dead := false
var hp := 1
var maxhp := 1
var in_party := false
var step_t := 0.0
var look := ""
var pet: Pet = null
var pet_key := ""


func setup(id: String, inf: Dictionary) -> void:
	pid = id
	view = CharacterView.new()
	add_child(view)
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 11)
	name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	name_label.add_theme_constant_override("outline_size", 4)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.size = Vector2(200, 30)
	name_label.position = Vector2(-100, 6)
	add_child(name_label)
	bubble = PanelContainer.new()
	var sb := StyleBoxFlat.new()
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
	apply_info(inf)


func apply_info(inf: Dictionary) -> void:
	info = inf
	var sex := "f" if str(inf.get("sex", "m")) == "f" else "m"
	var lk := "%s#%s|%s|%s|%s" % [inf.get("job", "novice"), sex, inf.get("hair", 0), inf.get("wpn", ""), inf.get("eq", "")]
	if lk != look:
		look = lk
		var job: String = str(inf.get("job", "novice"))
		if not DB.JOBS.has(job):
			job = "novice"
		view.setup(job + "#" + sex, Game.HAIR_COLORS[int(inf.get("hair", 0)) % Game.HAIR_COLORS.size()], true, str(inf.get("wpn", "")), Array(str(inf.get("eq", "")).split(",", false)))
	var pk := str(inf.get("pet", ""))
	if pk != pet_key:
		pet_key = pk
		if pet and is_instance_valid(pet):
			pet.queue_free()
		pet = null
		var parts := pk.split("|")
		if pk != "" and DB.PETS.has(parts[0]) and world:
			pet = Pet.new()
			pet.world = world
			pet.position = position + Vector2(-T * 0.8, T * 0.4)
			world.entities.add_child.call_deferred(pet)
			pet.setup(parts[0], self, parts[1] if parts.size() > 1 else DB.MOBS[parts[0]].name, false)
	var g := str(inf.get("gname", ""))
	name_label.text = str(inf.get("name", "?")) + (("\n[" + g + "]") if g != "" else "")
	in_party = str(inf.get("party", "")) != "" and str(inf.get("party", "")) == str(Game.P.get("party_id", ""))
	name_label.add_theme_color_override("font_color", Color(0.6, 1, 0.75) if in_party else Color(0.85, 0.9, 1))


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


func hit_rect() -> Rect2:
	return Rect2(position + Vector2(-18, -60), Vector2(36, 66))


func _draw() -> void:
	draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.45))
	draw_circle(Vector2.ZERO, 13, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if in_party:
		var w := 36.0
		draw_rect(Rect2(-w / 2 - 1, 34, w + 2, 5), Color(0.1, 0.1, 0.12))
		draw_rect(Rect2(-w / 2, 35, w * clamp(float(hp) / max(1, maxhp), 0, 1), 3), Color(0.3, 0.85, 0.4))


## Schlagbewegung ohne eigenes Ausholen (Skills, Mitspieler): mit Waffe steigt die Bewegung kurz vor dem Hieb ein
func swing() -> void:
	if view.rig:
		attack_anim = 0.34
		view.strike(0.45, 0.24)
	else:
		attack_anim = 0.25


func update(delta: float) -> void:
	attack_anim = max(0.0, attack_anim - delta)
	if bubble_t > 0:
		bubble_t -= delta
		if bubble_t <= 0:
			bubble.visible = false
	step_path(delta, float(info.get("move", 150.0)))
	var fr := 0
	if dead:
		fr = 4
		view.modulate = Color(0.6, 0.6, 0.7, 0.8)
	else:
		view.modulate = Color.WHITE
		if sitting:
			fr = 4
		elif attack_anim > 0:
			fr = 3
		elif moving:
			anim_t += delta
			fr = 1 + int(anim_t * 7.0) % 2
	view.set_pose(facing, fr)
	queue_redraw()


func _exit_tree() -> void:
	if pet and is_instance_valid(pet):
		pet.queue_free()
