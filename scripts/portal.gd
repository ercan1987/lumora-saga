class_name Portal
extends Node2D
## Wirbelndes Warp-Portal am Kartenrand.

var to = ""
var side = ""
var label: Label


func setup(target: String, s: String) -> void:
	to = target
	side = s
	z_index = -5
	label = Label.new()
	label.text = "» " + DB.MAPS[target].name
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(1, 0.95, 0.7))
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.1))
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(160, 16)
	label.position = Vector2(-80, -48)
	label.z_index = 60
	add_child(label)


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var t = Time.get_ticks_msec() / 1000.0
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.55))
	draw_circle(Vector2.ZERO, 22, Color(0.9, 0.3, 0.5, 0.25))
	for i in 3:
		var r = 8.0 + i * 6 + sin(t * 3 + i) * 2
		draw_arc(Vector2.ZERO, r, t * (2 + i) , t * (2 + i) + 4.5, 20, Color(1, 0.5 - i * 0.1, 0.7, 0.85), 3)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for i in 5:
		var a = t * 1.5 + i * TAU / 5
		var h = fmod(t * 30 + i * 13, 40)
		draw_circle(Vector2(cos(a) * 12, -h), 2, Color(1, 0.7, 0.9, 1 - h / 40))
