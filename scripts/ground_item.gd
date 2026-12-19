class_name GroundItem
extends Node2D
## Ein Item am Boden (RO: anklicken zum Aufheben).

var item_id = ""
var amount = 1
var age = 0.0
var spr: Sprite2D


func setup(id: String, n: int) -> void:
	item_id = id
	amount = n
	spr = Sprite2D.new()
	spr.texture = load("res://assets/icons/%s.png" % DB.item(id).icon)
	spr.offset = Vector2(0, -12)
	add_child(spr)
	spr.position = Vector2(0, -20)
	var tw = create_tween()
	tw.tween_property(spr, "position", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if item_id.begins_with("card_") or DB.item(id).type in ["weapon", "armor"]:
		var glow = create_tween().set_loops()
		glow.tween_property(spr, "modulate", Color(1.5, 1.4, 0.8), 0.5)
		glow.tween_property(spr, "modulate", Color.WHITE, 0.5)


func hit_rect() -> Rect2:
	return Rect2(position + Vector2(-16, -28), Vector2(32, 32))


func _process(delta: float) -> void:
	age += delta
	if age > 90.0:
		queue_free()
