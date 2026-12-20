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
				var tile = Vector2i(23, 22)
				for a in OS.get_cmdline_user_args():
					if a.begins_with("--tile="):
						var pp = a.substr(7).split(",")
						tile = Vector2i(int(pp[0]), int(pp[1]))
					if a.begins_with("--map="):
						w.load_map(a.substr(6))
				w.player.position = Actor.tile_center(tile)
				var v = w.view3d
				v.overlay.visible = "--overlay" in OS.get_cmdline_user_args()
				v.pitch = 40.0
				v.target_yaw = 20.0
				v.yaw = 20.0
				var k = 2
				for a in OS.get_cmdline_user_args():
					if a.begins_with("--k="):
						k = int(a.substr(4))
				v.pix_k = k
				v._resize_pixel_render()
				step = 2
				t = 0
		2:
			if t > 2.5:
				var out = "res://assets/ui/title_bg.png"
				for a in OS.get_cmdline_user_args():
					if a.begins_with("--out="):
						out = a.substr(6)
				get_viewport().get_texture().get_image().save_png(out)
				get_tree().quit()
