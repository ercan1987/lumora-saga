extends Node
## Screenshots von Titel, Charaktererstellung und den wichtigsten Fenstern.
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


func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("/tmp/ui_%s.png" % n)


func _process(d: float) -> void:
	t += d
	if t < 1.2:
		return
	t = 0
	var w = _w()
	match step:
		0:
			_shot("title")
			main.title._build_creation()
		1:
			_shot("create")
			Game.delete_save()
			Game.new_character("Ercan", 0, {"str": 8, "int": 2, "agi": 6, "luk": 4, "vit": 5, "dex": 5})
			main.title.start_game.emit()
		2:
			w.ui.close_dialog()
			w.player.position = Actor.tile_center(Vector2i(23, 27))
		3:
			_shot("game")
			w.ui._open_status()
			w.ui._open_inv()
		4:
			_shot("win1")
			Game.P.job = "knight"
			Game.P.skpoints = 12
			Game.P.skills["sw_bash"] = 6
			Game.P.skills["sw_mastery"] = 4
			Game.P.skills["nv_basic"] = 9
			w.ui.skill_sel = "sw_flame"
			w.ui._open_skills()
		5:
			_shot("win2")
			Game.add_item("pot_red", 5)
			Game.P.storage.append({"id": "pot_red", "n": 12})
			w.ui.open_storage()
		6:
			_shot("store")
			w.ui.skill_tab = "swordman"
			w.ui._open_skills()
		7:
			_shot("win3")
			get_tree().quit()
	step += 1
