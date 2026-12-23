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
			Game.P.skills["sw_strike"] = 6
			Game.P.skills["sw_mastery"] = 4
			Game.P.skills["nv_basic"] = 9
			w.ui.skill_sel = "sw_cleave"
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
			Game.add_item("wp_knife", 1)
			Game.add_item("card_gelblob", 1)
			Game.add_item("card_waldwolf", 1)
			Game.add_item("pot_green", 3)
			Game.P.inv[0]["cards"] = ["card_waldwolf"]
			Game.P.equip.weapon = {"id": "wp_knife", "n": 1, "ref": 5, "cards": ["card_waldwolf", "card_pilzling"]}
			Game.calc()
			w.ui.inv_tab = "all"
			w.ui.inv_sel = -1
			w.ui._open_inv()
		8:
			_shot("inv")
			for i in Game.P.inv.size():
				if Game.P.inv[i].id == "wp_knife":
					w.ui.inv_sel = i
			w.ui._open_inv()
		9:
			_shot("inv_sel")
			w.ui._open_equip()
		10:
			_shot("equip")
			w.ui._open_status()
		11:
			_shot("status")
			w.ui._open_menu()
		12:
			_shot("menu")
			w.ui.menu_tab = "help"
			w.ui._open_menu()
		13:
			_shot("help")
			w.ui._open_cheats()
		14:
			_shot("cheats")
			w.ui.cheat_tab = "items"
			w.ui._open_cheats()
		15:
			_shot("cheats2")
			w.ui.cheat_tab = "fight"
			w.ui._open_cheats()
		16:
			_shot("cheats3")
			w.ui.wins.cheats.visible = false
			Game.status["blind"] = Game.now() + 30.0
			Game.status["poison"] = Game.now() + 30.0
			Game.add_buff("ac_warmth", 60.0, {"str": 1})
			w.ui._update_status_row()
		17:
			_shot("hud")
			w.ui.open_refine()
		18:
			_shot("refine")
			get_tree().quit()
	step += 1
