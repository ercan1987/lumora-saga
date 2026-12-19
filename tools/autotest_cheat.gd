extends Node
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
			if t > 1.0:
				Game.delete_save()
				Game.new_character("Tester", 0, {"str": 8, "int": 2, "agi": 6, "luk": 4, "vit": 5, "dex": 5})
				main.title.start_game.emit()
				step = 1
				t = 0
		1:
			if t > 1.5:
				w.ui.close_dialog()
				w.ui._open_cheats()
				step = 2
				t = 0
		2:
			if t > 0.6:
				var before := int(Game.P.bexp)
				w.ui._boost(10.0)
				Game.gain_exp(10, 10)
				print("BOOST: +10 EXP ergab ", int(Game.P.bexp) - before, " (erwartet 100)")
				w.ui._lv(10, 0)
				w.ui._lv(0, 9)
				print("LEVEL: blv=", Game.P.blv, " jlv=", Game.P.jlv)
				w.ui._items(w.ui._all_of("weapon"), "Alle Waffen")
				Game.god = true
				print("ITEMS: ", Game.P.inv.size(), " god=", Game.god)
				step = 3
				t = 0
		3:
			if t > 2.5:
				get_viewport().get_texture().get_image().save_png("/tmp/cheat.png")
				get_tree().quit()
