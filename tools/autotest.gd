extends Node
## Automatischer Test: erstellt Charakter, läuft herum, kämpft, öffnet Fenster, macht Screenshots.
## Start: godot --path . -- --autotest

var main
var step := 0
var t := 0.0
var shots := 0


func _ready() -> void:
	main = get_parent()


func shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("/tmp/shot_%02d_%s.png" % [shots, name])
	shots += 1


func _process(d: float) -> void:
	t += d
	var w = main.get_node_or_null("World") if main else null
	if w == null:
		for c in main.get_children():
			if c is World:
				w = c
	match step:
		0:
			if t > 1.0:
				shot("title")
				Game.delete_save()
				Game.new_character("Ercan", 0, {"str": 7, "int": 3, "agi": 6, "luk": 4, "vit": 5, "dex": 5})
				main.title.start_game.emit()
				step = 1
				t = 0
		1:
			if t > 1.5:
				w.ui.close_dialog()
				shot("town")
				# Fenster testen
				w.ui.toggle("status")
				w.ui.toggle("skills")
				step = 2
				t = 0
		2:
			if t > 0.6:
				shot("windows")
				w.ui.toggle("status")
				w.ui.toggle("skills")
				w.ui.toggle("inv")
				step = 3
				t = 0
		3:
			if t > 0.6:
				shot("inventory")
				w.ui.toggle("inv")
				# NPC ansprechen
				w.talk(w.npcs[0])
				step = 4
				t = 0
		4:
			if t > 0.6:
				shot("dialog")
				w.ui.close_dialog()
				w.dialogs.start("borin", w, w.ui)
				step = 5
				t = 0
		5:
			if t > 0.4:
				w.ui.open_shop(DB.SHOP_SMITH, "Schmied Borin")
				step = 6
				t = 0
		6:
			if t > 0.6:
				shot("shop")
				w.ui.wins.shop.visible = false
				w.load_map("wiese", "stadt")
				step = 7
				t = 0
		7:
			if t > 1.0:
				shot("field")
				# nächstes Monster angreifen
				var best = null
				for m in w.mobs:
					if best == null or m.position.distance_to(w.player.position) < best.position.distance_to(w.player.position):
						best = m
				w.player.attack(best)
				step = 8
				t = 0
		8:
			if t > 6.0:
				shot("combat")
				Game.gain_exp(5000, 3000)
				step = 9
				t = 0
		9:
			if t > 1.0:
				shot("levelup")
				Game.P.skills["nv_basic"] = 9
				Game.change_job("mage")
				Game.P.skills["mg_firebolt"] = 5
				Game.P.skills["mg_napalm"] = 3
				Game.P.stats["int"] = 40
				Game.add_item("wp_rod", 1, false)
				Game.equip_index(Game.find_item("wp_rod"))
				Game.calc()
				Game.P.hp = Game.D.maxhp
				Game.P.sp = Game.D.maxsp
				w.player.refresh_look()
				w.ui.assign_hotbar({"t": "skill", "id": "mg_firebolt"})
				w.ui.assign_hotbar({"t": "skill", "id": "mg_napalm"})
				var best = null
				for m in w.mobs:
					if not m.dead and (best == null or m.position.distance_to(w.player.position) < best.position.distance_to(w.player.position)):
						best = m
				w.player.attack(best)
				step = 10
				t = 0
		10:
			if t > 0.5:
				w.use_skill("mg_firebolt")
				step = 11
				t = 0
		11:
			if t > 1.6:
				shot("magic")
				step = 20
				t = 0
		20, 21, 22, 23:
			if t > 0.9:
				if step > 20:
					shot("map_" + w.map_id)
				if step < 23:
					w.load_map(["wald", "hoehle1", "hoehle2"][step - 20], "")
				step += 1
				t = 0
				if step == 24:
					# Tod testen
					Game.P.hp = 1
					w._player_die()
		24:
			if t > 0.8:
				shot("death")
				w.ui.close_dialog()
				w.respawn()
				step = 25
				t = 0
		25:
			if t > 0.8:
				shot("respawn")
				Game.add_item("card_waldwolf", 1, false)
				Game.add_item("wp_saber", 1, false)
				w.ui.inv_tab = "etc"
				w.ui.toggle("inv")
				step = 12
				t = 0
		12:
			if t > 0.8:
				shot("inv_card")
				print("AUTOTEST OK kills=", Game.P.kills, " blv=", Game.P.blv, " jlv=", Game.P.jlv)
				get_tree().quit()
