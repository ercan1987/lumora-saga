extends Node
## Rendert ein Titelbild der Stadt (ohne UI) nach assets/ui/title_bg.png.
var main
var t := 0.0
var step := 0


func _ready() -> void:
	main = get_parent()


func _w():
	for c in main.get_children():
		if c is World:
			return c
	return null


func _process(d: float) -> void:
	t += d
	var w = _w()
	match step:
		0:
			if t > 0.5:
				Game.delete_save()
				Game.new_character("Ercan", 0, {"str": 8, "int": 2, "agi": 6, "luk": 4, "vit": 5, "dex": 5})
				main.title.start_game.emit()
				step = 1
				t = 0
		1:
			if t > 1.0:
				w.ui.close_dialog()
				w.ui.visible = false
				w.player.position = Actor.tile_center(Vector2i(23, 22))
				var v = w.view3d
				v.overlay.visible = false
				v.pitch = 30.0
				v.target_yaw = 24.0
				v.yaw = 24.0
				v.target_dist = 21.0
				v.dist = 21.0
				step = 2
				t = 0
		2:
			if t > 2.5:
				get_viewport().get_texture().get_image().save_png("res://assets/ui/title_bg.png")
				get_tree().quit()
