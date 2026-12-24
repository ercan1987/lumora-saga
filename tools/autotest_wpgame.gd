extends Node
## Waffen im echten Spiel beurteilen: Bildfolgen mit festem Takt (mit --fixed-fps 60 starten).
## Aufruf: --autotest_wpgame [--job=knight] [--sex=f|m] [--wpn=…] [--act=idle,run,turn,hit] [--every=2]
## Ergebnis: /tmp/wg_<job>_<wpn>_<act>_<nn>.png (Ausschnitt um die Figur)
var main
var w


func _arg(n: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n):
			return a.substr(n.length() + 3)
	return d


func _ready() -> void:
	main = get_parent()
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	await _frames(20)
	var tag := _arg("job", "knight")
	Game.delete_save()
	Game.new_character("Test", 0, {"str": 30, "int": 5, "agi": 20, "luk": 5, "vit": 20, "dex": 90}, _arg("sex", "f"))
	Game.P.map = "wiese"
	Game.P.job = tag
	Game.P.blv = 99
	Game.P.tut = 99
	Game.god = true
	Game.calc()
	main.title.start_game.emit()
	await _frames(60)
	for c in main.get_children():
		if c is World:
			w = c
	w.ui.close_dialog()
	w.ui.visible = false
	var base: Vector2 = w.player.position + Vector2(96, 0)
	w.player.name_label.visible = false
	var mob = null
	for m in w.mobs:
		if not m.dead:
			mob = m
			break
	mob.d = mob.d.duplicate()
	mob.d["speed"] = 0
	mob.position = base + Vector2(4000, 0)
	for wp in _arg("wpn", "wp_runesword").split(","):
		Game.add_item(wp, 1, false)
		Game.equip_index(Game.find_item(wp))
		Game.calc()
		w.player.refresh_look()
		for act in _arg("act", "idle,run,hit").split(","):
			w.player.target = null
			w.player.stop()
			w.player.position = base
			await _frames(40)
			var n := 0
			var every := int(_arg("every", "2"))
			for i in 200:
				if act == "idle" and i >= 8:
					break
				if act == "run":
					var leg := i / 34
					if leg >= 5:
						break
					if i % 34 == 0:
						var to: Vector2 = [Vector2(110, 0), Vector2(0, 0), Vector2(0, 90), Vector2(0, 0), Vector2(80, -80)][leg]
						w.player.walk_to(base + to)
				if act == "hit":
					if i >= 128:
						break
					if i % 32 == 0:
						w.player.position = base
						mob.hp = 9999999
						mob.position = base + [Vector2(32, 0), Vector2(0, 32), Vector2(-32, 0), Vector2(0, -32)][i / 32]
						w.player.attack(mob)
						w.player.attack_cd = 0.0
				await get_tree().process_frame
				if i % every == 0:
					await RenderingServer.frame_post_draw
					var im := get_viewport().get_texture().get_image()
					var c := Vector2i(im.get_width() / 2, im.get_height() / 2)
					if w.view3d and w.view3d.cam:
						c = Vector2i(w.view3d.cam.unproject_position(w.view3d.to3(w.player.position)) * (im.get_width() / get_viewport().get_visible_rect().size.x))
					im.get_region(Rect2i(c - Vector2i(110, 150), Vector2i(220, 200))).save_png("/tmp/wg_%s_%s_%s_%03d.png" % [tag, wp, act, n])
					n += 1
			mob.position = base + Vector2(4000, 0)
	print("WPGAME DONE")
	get_tree().quit()
