class_name CharacterView
extends Node2D
## Zeichnet eine Figur aus Körper-, Haar- und Hut-Ebene (5 Frames x 3 Richtungen).

const COLS := 5
var body: Sprite2D
var hair: Sprite2D
var hat: Sprite2D
var tint = Color.WHITE


func setup(sheet_name: String, hair_color: Color, show_hair: bool = true) -> void:
	for c in get_children():
		c.queue_free()
	body = _layer("res://assets/chars/%s.png" % sheet_name)
	hair = _layer("res://assets/chars/hair.png") if show_hair else null
	if hair:
		hair.modulate = hair_color
	var hp = "res://assets/chars/%s_hat.png" % sheet_name
	hat = _layer(hp) if ResourceLoader.exists(hp) else null


func _layer(p: String) -> Sprite2D:
	var s = Sprite2D.new()
	s.texture = load(p)
	s.hframes = COLS
	s.vframes = 3
	s.centered = true
	s.offset = Vector2(0, -50)
	s.scale = Vector2(0.54, 0.54)
	add_child(s)
	return s


func set_pose(facing: int, frame: int) -> void:
	# frame: 0 idle, 1 walk1, 2 walk2, 3 attack, 4 sit
	var row = 0
	var flip = false
	match facing:
		0: row = 0
		1: row = 1
		2: row = 2
		3:
			row = 1
			flip = true
	for s in [body, hair, hat]:
		if s:
			s.frame = row * COLS + frame
			s.flip_h = flip
