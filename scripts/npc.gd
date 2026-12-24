class_name NPC
extends Actor

const INFO := {
	"elva": {"name": "Jobmeisterin Elva", "sheet": "npc_elder", "hair": Color(0.9, 0.9, 0.95)},
	"mira": {"name": "Händlerin Mira", "sheet": "npc_shop", "hair": Color(0.85, 0.4, 0.2)},
	"borin": {"name": "Schmied Borin", "sheet": "npc_smith", "hair": Color(0.25, 0.18, 0.12)},
	"lia": {"name": "Reiseführerin Lia", "sheet": "npc_guide", "hair": Color(0.95, 0.8, 0.45)},
	"sana": {"name": "Heilerin Sana", "sheet": "npc_healer", "hair": Color(0.55, 0.75, 1.0)},
	"tomas": {"name": "Wache Tomas", "sheet": "npc_captain", "hair": Color(0.3, 0.2, 0.15)},
	"rado": {"name": "Fechtmeister Rado", "sheet": "npc_fencer", "hair": Color(0.8, 0.4, 0.2)},
}

var npc_id = ""
var view: CharacterView
var act_t := 2.0


func setup(id: String) -> void:
	npc_id = id
	var inf: Dictionary = INFO[id]
	view = CharacterView.new()
	add_child(view)
	view.setup(inf.sheet, inf.hair)
	view.set_pose(0, 0)
	var l = Label.new()
	l.text = inf.name
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.6, 1, 0.7))
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(180, 16)
	l.position = Vector2(-90, -78)
	add_child(l)


## Neue Figuren (8 Richtungen) wenden sich dem Spieler zu; der Fechtmeister übt seine Hiebe.
func _process(delta: float) -> void:
	if view == null or view.set8 == "":
		return
	if npc_id == "rado":
		act_t -= delta
		if act_t <= 0.0:
			act_t = randf_range(2.2, 4.5)
			view.attack(0.42)
		elif view.kind == 3 and view.t > 0.95:
			view.set_pose(0, 0)
	elif world and world.player and position.distance_to(world.player.position) < T * 4.5:
		heading = (world.player.position - position).normalized()


func display_name() -> String:
	return INFO[npc_id].name


func hit_rect() -> Rect2:
	return Rect2(position + Vector2(-20, -60), Vector2(40, 66))


func _draw() -> void:
	draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.45))
	draw_circle(Vector2.ZERO, 13, Color(0, 0, 0, 0.28))
