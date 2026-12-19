extends Node
## Balancetest: Novize grindet 90 Spielsekunden (4x Tempo), dann Jobwechsel per Dialog-Logik.

var main
var t := 0.0
var step := 0
var deaths := 0


func _ready() -> void:
	main = get_parent()
	Engine.time_scale = 4.0


func _w():
	for c in main.get_children():
		if c is World:
			return c
	return null


func _process(d: float) -> void:
	t += d / Engine.time_scale
	var w = _w()
	match step:
		0:
			if t > 0.5:
				Game.delete_save()
				main.title._build_creation()
				step = 1
				t = 0
		1:
			if t > 0.5:
				get_viewport().get_texture().get_image().save_png("/tmp/shot_create.png")
				Game.new_character("Ercan", 2, {"str": 8, "int": 2, "agi": 6, "luk": 4, "vit": 5, "dex": 5})
				Game.P.stats.str = 20
				Game.P.stats.agi = 15
				Game.calc()
				main.title.start_game.emit()
				step = 2
				t = 0
		2:
			if t > 0.5:
				w.ui.close_dialog()
				w.load_map("wiese", "stadt")
				step = 3
				t = 0
		3:
			if w.player.dead:
				deaths += 1
				w.respawn()
				w.load_map("wiese", "stadt")
			if w.player.sitting:
				if int(Game.P.hp) >= Game.D.maxhp * 0.9:
					w.player.stand_up()
				else:
					return
			if w.player.target == null and int(Game.P.hp) < Game.D.maxhp * 0.45 and Game.skill_lv("nv_basic") >= 3:
				w.player.toggle_sit()
				return
			if w.player.target == null and w.player.action.is_empty():
				var best = null
				for m in w.mobs:
					if not m.dead and m.d.lv <= Game.P.blv + 1 and (best == null or m.position.distance_to(w.player.position) < best.position.distance_to(w.player.position)):
						best = m
				if best:
					w.player.attack(best)
			if int(Game.P.hp) < Game.D.maxhp * 0.35 and Game.count_item("pot_red") > 0:
				w.use_item(Game.find_item("pot_red"))
			if int(Game.P.spoints) >= 2:
				Game.raise_stat("str" if Game.P.stats.str < 40 else "agi")
			if int(Game.P.skpoints) > 0:
				Game.learn("nv_basic")
			if t > 90.0:
				get_viewport().get_texture().get_image().save_png("/tmp/shot_grind.png")
				print("GRIND blv=", Game.P.blv, " jlv=", Game.P.jlv, " kills=", Game.P.kills, " deaths=", deaths, " inv=", Game.P.inv.size(), " basic=", Game.skill_lv("nv_basic"))
				step = 4
				t = 0
		4:
			Engine.time_scale = 1.0
			Game.P.jlv = 10
			Game.P.skills.nv_basic = 9
			w.load_map("stadt", "wiese")
			step = 5
			t = 0
		5:
			if t > 0.5:
				w.talk(w.npcs[0])
				step = 6
				t = 0
		6:
			if t > 0.3:
				w.ui.dialog_cb.call(0)  # Jobwechsel
				step = 7
				t = 0
		7:
			if t > 0.3:
				w.ui.dialog_cb.call(0)  # Schwertkämpfer
				step = 8
				t = 0
		8:
			if t > 0.3:
				w.ui.dialog_cb.call(0)  # Bestätigen
				step = 9
				t = 0
		9:
			if t > 1.0:
				get_viewport().get_texture().get_image().save_png("/tmp/shot_jobchange.png")
				print("JOB=", Game.P.job, " inv=", Game.P.inv.map(func(e): return e.id))
				w.ui.toggle("skills")
				step = 10
				t = 0
		10:
			if t > 0.5:
				get_viewport().get_texture().get_image().save_png("/tmp/shot_skills2.png")
				get_tree().quit()
