extends Node
## Neue Systeme: Kopfplätze, Kartensets, Schmieden, Brauen, Monster-KI, Geistkugeln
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


func chk(c: bool, what: String) -> void:
	if not c:
		ok = false
		print("NEWFAIL ", what)


func _process(d: float) -> void:
	t += d
	if t < 1.0:
		return
	t = 0
	var w = _w()
	match step:
		0:
			Game.delete_save()
			Game.new_character("Schmied", 0, {"str": 9, "int": 5, "agi": 5, "luk": 5, "vit": 5, "dex": 9})
			Game.P.map = "wiese"
			Game.P.x = 32
			Game.P.y = 24
			main.title.start_game.emit()
		1:
			w.ui.close_dialog()
			Game.P.blv = 60
			# --- Kopfplätze
			Game.add_item("hd_band", 1, false)
			Game.add_item("hd_glasses", 1, false)
			Game.add_item("hd_pipe", 1, false)
			Game.add_item("hd_shades", 1, false)
			for id in ["hd_band", "hd_glasses", "hd_pipe"]:
				Game.equip_index(Game.find_item(id))
			chk(Game.P.equip.head != null and Game.P.equip.head.id == "hd_band", "Kopf oben")
			chk(Game.P.equip.head_mid != null and Game.P.equip.head_mid.id == "hd_glasses", "Kopf Mitte")
			chk(Game.P.equip.head_low != null and Game.P.equip.head_low.id == "hd_pipe", "Kopf unten")
			chk(Game.visible_equip().size() >= 3, "sichtbare Kopfteile")
			Game.add_item("card_dornling", 1, false)
			chk(Game.compound_card(Game.find_item("card_dornling"), Game.find_item("hd_shades")), "Kopfkarte in Kopf-Mitte-Item")
			Game.equip_index(Game.find_item("hd_shades"))
			chk(bool(Game.D.immune.get("blind", false)) and bool(Game.D.immune.get("sleep", false)), "Sonnenbrille + Karte: Immunitäten")
			# --- Kartenset
			Game.P.equip.weapon = {"id": "wp_knife", "n": 1, "ref": 0, "cards": ["card_waldwolf", "card_stachelbiene"]}
			Game.calc()
			chk(Game.D.sets.has("Rudeljagd"), "Kartenset aktiv")
			# --- Schmieden
			Game.P.job = "blacksmith"
			Game.P.jlv = 50
			Game.P.skills = {"nv_basic": 9, "bs_forge": 1, "bs_irontemper": 5, "bs_smith_dagger": 3}
			Game.calc()
			Game.add_item("m_ironore", 40, false)
			var irons := 0
			for i in 30:
				if Game.craft("forge", "m_iron") == 1:
					irons += 1
			chk(irons > 5 and Game.count_item("m_iron") == irons, "Eisen gehärtet (%d)" % irons)
			Game.add_item("m_iron", 20, false)
			Game.add_item("m_flameheart", 20, false)
			Game.add_item("m_starcrumb", 40, false)
			var forged = null
			for i in 20:
				if Game.craft("forge", "wp_knife", "m_flameheart", 2) == 1:
					forged = Game.P.inv[Game.P.inv.size() - 1]
					break
			chk(forged != null and int(forged.el) == 3 and int(forged.stars) == 2 and str(forged.by) == "Schmied", "Feuer-Messer mit 2 Sternen")
			if forged:
				print("Geschmiedet: ", Game.item_label(forged))
				Game.P.equip.weapon = null
				Game.equip_index(Game.P.inv.find(forged))
				chk(int(Game.D.welem) == 3, "geschmiedetes Element wirkt")
			chk(Game.craft("forge", "wp_kris") == -1, "fehlendes Material erkannt")
			w.ui.open_craft("forge")
			# --- Brauen
			Game.P.job = "alchemist"
			Game.P.skills = {"nv_basic": 9, "al_pharmacy": 10, "al_learning": 5}
			Game.calc()
			Game.add_item("m_redherb", 20, false)
			Game.add_item("m_bottle", 20, false)
			Game.add_item("m_bowl", 20, false)
			var before := Game.count_item("pot_red")
			for i in 15:
				Game.craft("brew", "pot_red")
			chk(Game.count_item("pot_red") > before, "Rote Tränke gebraut (%d)" % (Game.count_item("pot_red") - before))
			chk(Game.count_item("m_bowl") == 5, "Mischschalen verbraucht")
			w.ui.open_craft("brew")
			# --- Geistkugeln und Asura
			Game.P.job = "monk"
			Game.P.skills = {"nv_basic": 9, "mo_spirits": 5, "mo_asura": 5}
			Game.spheres = 0
			Game.calc()
			var atk0: int = int(Game.D.bonus_atk_buff)
			for i in 5:
				w.finish_cast({"id": "mo_spirits", "lv": 5, "target": null, "pos": w.player.position})
			chk(Game.spheres == 5 and int(Game.D.bonus_atk_buff) == atk0 + 15, "5 Geistkugeln = ATK +15")
		2:
			# --- Monster-KI
			Game.god = false
			Game.P.hp = Game.D.maxhp
			var imp = w.spawn_mob_near("feuerimp")
			imp.d.ai = [{"id": "bolt", "el": 3, "mult": 1.6, "cast": 0.2, "range": 9, "chance": 100, "cd": 1, "name": "Feuerpfeil"}]
			imp.aggro_on = true
			imp.tgt = w.player
			chk(w.mob_try_skill(imp) and not imp.casting.is_empty(), "Monster beginnt Zauber")
			var hp0: int = int(Game.P.hp)
			w._mob_skill_hit(imp, imp.d.ai[0])
			chk(int(Game.P.hp) < hp0, "Monsterzauber trifft")
			Game.P.hp = Game.D.maxhp
			var n0: int = w.mobs.size()
			var wolf = w.spawn_mob_near("waldwolf")
			wolf.d.ai = [{"id": "summon", "mob": "gelblob", "n": 2, "max": 4, "chance": 100, "cd": 1, "name": "Ruf"}]
			wolf.aggro_on = true
			wolf.tgt = w.player
			w.mob_try_skill(wolf)
			var slaves := 0
			for m in w.mobs:
				if m.master == wolf:
					slaves += 1
			chk(slaves == 2, "Herbeirufen (%d)" % slaves)
			var w2 = w.spawn_mob_near("waldwolf")
			var w3 = w.spawn_mob_near("waldwolf")
			w2.position = wolf.position + Vector2(32, 0)
			w3.position = wolf.position + Vector2(0, 32)
			w3.aggro_on = false
			w2.take_hit(1)
			chk(w3.aggro_on, "Rudelhilfe")
			var blob = w.spawn_mob_near("gelblob")
			w.drop_item("pot_red", 1, blob.position)
			var it = w.nearest_item(blob.position, 3.0)
			chk(it != null, "Item am Boden")
			w.mob_pickup(blob, it)
			chk(blob.loot.size() == 1, "Sammler hebt auf")
			var items0: int = w.items.size()
			w._kill(blob)
			chk(w.items.size() > items0, "Sammler lässt Beute fallen")
			var lizard = w.spawn_mob_near("wuestenechse")
			lizard.d.ai = [{"id": "rage", "dur": 5, "chance": 100, "cd": 1, "name": "Wut"}]
			lizard.aggro_on = true
			lizard.tgt = w.player
			w.mob_try_skill(lizard)
			chk(lizard.has_status("rage"), "Wutanfall")
		3:
			for m in w.mobs:
				if not m.dead and m.d.id != "feuerimp":
					m.position = Vector2(-9999, -9999)
			Game.P.job = "dancer"
			Game.P.equip.weapon = null
			Game.add_item("wp_lariat", 1, false)
			Game.equip_index(Game.find_item("wp_lariat"))
			w.player.refresh_look()
			w.ui._open_equip()
		4:
			get_viewport().get_texture().get_image().save_png("/tmp/new_equip.png")
			Game.P.job = "blacksmith"
			Game.P.skills = {"nv_basic": 9, "bs_forge": 1, "bs_irontemper": 5, "bs_steeltemper": 3, "bs_smith_dagger": 3, "bs_smith_sword": 2, "bs_smith_mace": 1}
			Game.add_item("m_coal", 5, false)
			Game.calc()
			w.ui.craft_stone = "m_flameheart"
			w.ui.craft_stars = 1
			w.ui.open_craft("forge")
		5:
			get_viewport().get_texture().get_image().save_png("/tmp/new_forge.png")
			w.ui.wins.craft.visible = false
			for m in w.mobs:
				if not m.dead and m.d.id == "feuerimp":
					m.position = w.player.position + Vector2(96, -40)
					m.casting = {"sk": {"name": "Feuerpfeil", "el": 3}, "t": 0.6, "total": 5.0}
					m.status["rage"] = 5.0
		6:
			get_viewport().get_texture().get_image().save_png("/tmp/new_cast.png")
			print("NEWTEST OK" if ok else "NEWTEST FAILED")
			get_tree().quit()
	step += 1
