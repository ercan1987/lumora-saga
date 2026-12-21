class_name FX
extends Node2D
## Kurzlebige Effekte: Schadenszahlen, Geschosse, Explosionen, Heilung, Level-Up.

var kind = ""
var t = 0.0
var life = 1.0
var text = ""
var color = Color.WHITE
var vel = Vector2.ZERO
var from = Vector2.ZERO
var to = Vector2.ZERO
var radius = 32.0
var size = 1.0
var on_arrive: Callable
var h = 0.0        # Höhe über dem Boden (px)
var from_h = 0.0
var to_h = 0.0


static func make(parent: Node, k: String, pos) -> FX:
	var f = FX.new()
	f.kind = k
	if pos is Vector3:
		f.position = Vector2(pos.x, pos.y)
		f.h = pos.z
	else:
		f.position = pos
	f.z_index = 50
	parent.add_child(f)
	return f


func _process(delta: float) -> void:
	t += delta
	match kind:
		"text":
			vel.y += 380 * delta
			position += vel * delta
		"proj":
			var p = clampf(t / life, 0, 1)
			position = from.lerp(to, p)
			if p >= 1.0:
				if on_arrive.is_valid():
					on_arrive.call()
				queue_free()
				return
	if t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var p = t / life
	match kind:
		"text":
			var font = ThemeDB.fallback_font
			var fs = int(16 * size)
			var a = 1.0 if p < 0.6 else 1.0 - (p - 0.6) / 0.4
			var tx := Tr.t(text)
			var w = font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
				draw_string(font, Vector2(-w / 2, 0) + o * 1.5, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.05, 0.03, 0.08, a))
			draw_string(font, Vector2(-w / 2, 0), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(color, a))
		"proj":
			var dir = (to - from).normalized()
			if size < 0.5:  # Pfeil
				draw_line(-dir * 14, dir * 4, Color(0.95, 0.9, 0.75), 2)
				draw_line(dir * 4, dir * 8, Color(0.85, 0.85, 0.9), 3)
			else:
				draw_circle(Vector2.ZERO, 7 * size, Color(color, 0.35))
				draw_circle(Vector2.ZERO, 4 * size, color)
				draw_circle(Vector2.ZERO, 2 * size, Color(1, 1, 1, 0.9))
		"burst":
			var r = radius * (0.3 + 0.7 * p)
			draw_circle(Vector2.ZERO, r, Color(color, 0.35 * (1 - p)))
			draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(color, 0.9 * (1 - p)), 3)
			for i in 8:
				var a = i * TAU / 8 + p * 2
				draw_circle(Vector2(cos(a), sin(a) * 0.5) * r, 3 * (1 - p), Color(1, 1, 1, 1 - p))
		"heal":
			for i in 10:
				var a = i * TAU / 10
				var y = -p * 60 - (i % 3) * 8
				draw_circle(Vector2(cos(a + p * 4) * 16, y), 2.5, Color(0.6, 1, 0.6, 1 - p))
			draw_arc(Vector2(0, 0), 20 + p * 10, 0, TAU, 32, Color(0.6, 1, 0.6, 0.6 * (1 - p)), 2)
		"buff":
			draw_arc(Vector2(0, -24), 22 + p * 12, 0, TAU, 32, Color(color, 1 - p), 3)
			for i in 6:
				var a = i * TAU / 6 + p * 3
				draw_circle(Vector2(cos(a) * 18, -24 - p * 40 + sin(a) * 6), 2.5, Color(color, 1 - p))
		"levelup":
			for k in 3:
				var rr = 20 + k * 12 + p * 30
				draw_arc(Vector2(0, -30), rr, 0, TAU, 40, Color(1, 0.85, 0.3, (1 - p) * 0.8), 3)
			for i in 14:
				var a = i * TAU / 14
				draw_line(Vector2(cos(a), sin(a)) * 10 + Vector2(0, -30), Vector2(cos(a), sin(a)) * (40 + p * 60) + Vector2(0, -30), Color(1, 0.95, 0.6, 1 - p), 2)
		"slash":
			var a0 = -1.2 + p * 2.4
			draw_arc(Vector2.ZERO, 22, a0 - 0.9, a0, 10, Color(1, 1, 1, 1 - p), 3)
		"pillar":
			var hgt = 120.0 * min(1.0, p * 3)
			draw_rect(Rect2(-radius / 2, -hgt, radius, hgt), Color(color, 0.4 * (1 - p)))
			draw_rect(Rect2(-radius / 4, -hgt, radius / 2, hgt), Color(1, 1, 1, 0.5 * (1 - p)))
