extends Node
## Haustier-Test: Köder kaufen, Monster zähmen, Ei ausbrüten, füttern, Bonus prüfen, ins Ei zurück.
var main
var t := 0.0
var step := 0
var ok := true


func _ready() -> void:
	main = get_parent()


func _w():
	for c in main.get_children():
		if c is World:
			return c
	return null


func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("/tmp/pet_%s.png" % n)


func _check(c: bool, what: String) -> void:
	if not c:
		ok = false
		print("PETFAIL: ", what)


func _process(d: float) -> void:
	t += d
	if t < 1.0:
		return
	t = 0
	var w = _w()
	match step:
		0:
			Game.delete_save()
			Game.new_character("Ercan", 0, {"str": 8, "int": 2, "agi": 6, "luk": 4, "vit": 5, "dex": 5})
			Game.P.map = "wiese"
			Game.P.x = 32
			Game.P.y = 24
			main.title.start_game.emit()
		1:
			w.ui.close_dialog()
			Game.add_item("tm_apple", 3)
			Game.add_item("pf_juice", 10)
			Game.god = true
			var blob = null
			for m in w.mobs:
				if m.d.id == "gelblob":
					blob = m
			if blob == null:
				w.spawn_mob("gelblob")
				blob = w.mobs[-1]
			w.player.position = blob.position + Vector2(64, 0)
			w.use_item(Game.find_item("tm_apple"))
			_check(w.targeting.has("tame"), "targeting")
			w.click_at(blob.position, blob, null, null, false)
			Game.god = false
		2:
			_check(Game.find_item("egg_gelblob") >= 0, "egg in inventory")
			var e = Game.P.inv[Game.find_item("egg_gelblob")]
			_check(e.has("pet"), "egg has pet data")
			w.use_item(Game.find_item("egg_gelblob"))
			_check(w.pet != null and not Game.P.pet.is_empty(), "hatched")
		3:
			w.player.walk_to(w.player.position + Vector2(160, 64))
		4:
			_check(w.pet.position.distance_to(w.player.position) < 32 * 4, "pet follows (%.0f)" % w.pet.position.distance_to(w.player.position))
			var luk0 = Game.D.s.luk
			Game.P.pet.hunger = 20
			Game.P.pet.int = 740
			w.feed_pet()
			_check(int(Game.P.pet.int) >= 750, "intimacy up")
			_check(Game.D.s.luk == luk0 + 2, "bonus luk %d -> %d" % [luk0, Game.D.s.luk])
			w.ui.toggle("pet")
		5:
			_shot("window")
			w.ui.wins.char.visible = false
			w.pet_perform()
			Game.P.has_cart = true
			Game.calc()
		6:
			_shot("world")
			w.return_pet()
			_check(Game.P.pet.is_empty() and w.pet == null, "returned")
			_check(Game.find_item("egg_gelblob") >= 0 and int(Game.P.inv[Game.find_item("egg_gelblob")].pet.int) >= 750, "egg keeps intimacy")
			Game.save_game()
			_check(Game.load_game(), "reload")
			_check(Game.P.inv[Game.find_item("egg_gelblob")].has("pet"), "pet data saved")
			print("PETTEST ", "OK" if ok else "FAIL")
			get_tree().quit()
	step += 1
