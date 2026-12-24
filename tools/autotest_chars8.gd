extends Node
## Neue 8-Richtungen-Figuren im Spiel: Aufnahmen beim Stehen, Gehen und Angreifen in jede Richtung.
## Aufruf: --autotest_chars8 [--sex=f|m]
var main
var w


func _ready() -> void:
	main = get_parent()
	_run()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/c8_%s.png" % n)


func _run() -> void:
	var sex := "f"
	var wpn := "wp_runesword"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sex="):
			sex = a.substr(6)
		if a.begins_with("--wpn="):
			wpn = a.substr(6)
	await _wait(0.8)
	Game.delete_save()
	Game.new_character("Test", 0, {"str": 30, "int": 5, "agi": 20, "luk": 5, "vit": 20, "dex": 20}, sex)
	Game.P.map = "stadt"
	Game.P.job = "knight"
	Game.P.blv = 70
	Game.add_item(wpn, 1, false)
	Game.equip_index(Game.find_item(wpn))
	Game.calc()
	main.title.start_game.emit()
	await _wait(1.5)
	for c in main.get_children():
		if c is World:
			w = c
	w.ui.close_dialog()
	Game.P.tut = 99
	var rado = null
	for n in w.npcs:
		if n.npc_id == "rado":
			rado = n
	w.player.position = rado.position + Vector2(48, 64)
	await _wait(1.5)
	print("SET8 player=", w.player.view.set8, " npc=", rado.view.set8)
	await _shot("town_" + sex)
	# Figur (ohne Waffe) sichern
	w.player.view.body.texture.get_image().save_png("/tmp/c8_sheet_%s.png" % sex)
	if OS.get_cmdline_user_args().has("--sheet"):
		get_tree().quit()
		return
	# Stehen, Gehen, Angriff in allen 8 Richtungen
	var spot: Vector2 = w.player.position
	for kind in [0, 2, 3]:
		for i in 8:
			var a := deg_to_rad(90.0 - i * 45.0)
			w.player.position = spot
			w.player.stop()
			w.player.set_process(false)
			w.set_process(false)
			w.player.heading = Vector2(cos(a), sin(a))
			if kind == 3:
				w.player.view.attack(0.6)
				await _wait(0.33)
			else:
				w.player.view.set_pose(w.player.facing, kind)
				await _wait(0.45)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var c := Vector2i(img.get_width() / 2, img.get_height() / 2)
			img.get_region(Rect2i(c - Vector2i(150, 190), Vector2i(300, 300))).save_png("/tmp/c8p_%d_%d.png" % [kind, i])
	# Echter Kampf: Laufen, Anhalten, Hiebe gegen ein Monster (Bildfolge)
	w.player.set_process(true)
	w.set_process(true)
	w.player.position = spot
	w.load_map("wiese", "stadt")
	await _wait(1.2)
	var mob = null
	for m in w.mobs:
		if not m.dead and (mob == null or m.position.distance_to(w.player.position) < mob.position.distance_to(w.player.position)):
			mob = m
	# Freie Stelle auf dem Weg, das Monster steht reihum in vier Richtungen
	var base: Vector2 = w.player.position + Vector2(96, 0)
	mob.d = mob.d.duplicate()
	mob.label.visible = false
	for k in 4:
		mob.hp = 999999
		w.player.target = null
		w.player.stop()
		w.player.position = base
		mob.position = base + [Vector2(32, 0), Vector2(0, 32), Vector2(-32, 0), Vector2(32, -32)][k]
		if k == 0:
			await _wait(1.0)
			mob.position = base + Vector2(32, 0)
		w.player.attack(mob)
		w.player.attack_cd = 0.0
		for i in 30:
			await RenderingServer.frame_post_draw
			var im2 := get_viewport().get_texture().get_image()
			var c2 := Vector2i(im2.get_width() / 2, im2.get_height() / 2)
			im2.get_region(Rect2i(c2 - Vector2i(130, 170), Vector2i(260, 240))).save_png("/tmp/c8f_%d_%02d.png" % [k, i])
	w.player.target = null
	w.load_map("stadt", "wiese")
	await _wait(1.0)
	w.player.position = spot
	# Sitzen und Reiten
	w.player.position = spot
	w.player.heading = Vector2(0, 1)
	w.player.view.set_pose(0, 0)
	w.player.set_process(true)
	w.set_process(true)
	w.player.sitting = true
	await _wait(0.6)
	await _shot("sit_" + sex)
	w.player.sitting = false
	Game.P.skills["kn_riding"] = 1 # Reiten erlauben
	Game.P["has_peco"] = true
	Game.P["riding"] = true
	Game.calc()
	for i in 4:
		var h: Vector2 = [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)][i]
		w.player.stop()
		w.player.set_process(false)
		w.player.heading = h
		await _wait(0.4)
		await _shot("ride%d_%s" % [i, sex])
	print("CHARS8 DONE")
	get_tree().quit()
