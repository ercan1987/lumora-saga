class_name MapView
extends Node2D
## Zeichnet die Bodenkacheln einer Karte einmalig.

var gen: MapGen
var atlas: Texture2D


func setup(g: MapGen) -> void:
	gen = g
	atlas = load("res://assets/tiles.png")
	z_index = -10
	queue_redraw()


func _draw() -> void:
	if gen == null:
		return
	var cols = 8
	var T = 32
	for y in gen.h:
		for x in gen.w:
			var t = gen.get_t(x, y)
			var src = Rect2((t % cols) * T, (t / cols) * T, T, T)
			var dst = Rect2(x * T, y * T, T, T)
			if t == MapGen.T.ROCKWALL:
				# Vorderseite der Wand dunkler, Oberseite heller (3/4-Ansicht)
				var below = gen.get_t(x, y + 1)
				if below != MapGen.T.ROCKWALL and gen.inb(x, y + 1):
					draw_texture_rect_region(atlas, dst, src, Color(0.75, 0.72, 0.8))
					draw_rect(Rect2(x * T, y * T + T - 4, T, 4), Color(0, 0, 0, 0.35))
				else:
					draw_texture_rect_region(atlas, dst, src, Color(0.55, 0.52, 0.6))
			else:
				draw_texture_rect_region(atlas, dst, src)
				# Schatten unter Wänden
				if gen.get_t(x, y - 1) in [MapGen.T.ROCKWALL, MapGen.T.TOWNWALL] and gen.inb(x, y - 1):
					draw_rect(Rect2(x * T, y * T, T, 8), Color(0, 0, 0, 0.22))
				if t == MapGen.T.WATER:
					pass
