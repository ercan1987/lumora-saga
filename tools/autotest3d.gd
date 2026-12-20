extends Node
## Screenshots der 3D-Ansicht in allen Gebieten.
var main
var t := 0.0
var step := 0
var maps := ["stadt", "wiese", "wald", "wueste", "hoehle1", "hoehle2"]
var mi := 0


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
				var only := ""
				for a in OS.get_cmdline_user_args():
					if a.begins_with("--map="):
						only = a.substr(6)
				if only != "":
					maps = [only]
				for a in OS.get_cmdline_user_args():
					if a.begins_with("--zoom="):
						w.view3d.zoom_cam(float(a.substr(7)))
					if a.begins_with("--at="):
						var pp = a.substr(5).split(",")
						set_meta("at", Vector2i(int(pp[0]), int(pp[1])))
				step = 2
				t = 0
		2:
			if mi >= maps.size():
				get_tree().quit()
				return
			if t > 0.2 and not get_meta("loaded", false):
				w.load_map(maps[mi], DB.MAPS[maps[mi]].exits[0].to if maps[mi] != "stadt" else "")
				if maps[mi] == "stadt":
					w.player.position = Actor.tile_center(Vector2i(23, 27))
				if has_meta("at"):
					w.player.position = Actor.tile_center(get_meta("at"))
				set_meta("loaded", true)
				t = 0
			elif get_meta("loaded", false) and t > 1.6:
				get_viewport().get_texture().get_image().save_png("/tmp/v3_%s.png" % maps[mi])
				w.view3d.rotate_cam(60)
				set_meta("rot", true)
				t = 0
				step = 3
		3:
			if t > 0.8:
				get_viewport().get_texture().get_image().save_png("/tmp/v3_%s_rot.png" % maps[mi])
				w.view3d.rotate_cam(-60)
				mi += 1
				set_meta("loaded", false)
				step = 2
				t = 0
