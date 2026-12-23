extends Node
## Karten, Zustände, Verfeinerung und Cheats nach RO-Vorbild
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
		print("CARDFAIL ", what)


func _avg(w, m, n: int) -> float:
	var s := 0.0
	var k := 0
	for i in n:
		var r = w.phys_damage(m, 100, -1, 0, 200, 0, false)
		if not r.miss:
			s += r.dmg
			k += 1
	return s / max(1, k)


func _process(d: float) -> void:
	t += d
	if t < 1.0:
		return
	t = 0
	var w = _w()
	match step:
		0:
			Game.delete_save()
			Game.new_character("Karte", 0, {"str": 9, "int": 1, "agi": 5, "luk": 1, "vit": 5, "dex": 9})
			Game.P.map = "wiese"
			Game.P.x = 32
			Game.P.y = 24
			main.title.start_game.emit()
		1:
			w.ui.close_dialog()
			Game.god = true
			Game.P.job = "swordman"
			# Karten-Texte
			for c in DB.CARDS:
				chk(DB.item("card_" + c).desc.length() > 3, "Kartentext " + c)
			# Waffe mit Größenkarte gegen kleines Monster
			Game.P.equip.weapon = {"id": "wp_knife", "n": 1, "ref": 0, "cards": []}
			Game.calc()
			w.spawn_mob_near("wiesenhase")
			var m = w.mobs[w.mobs.size() - 1]
			chk(m.no_respawn, "Cheat-Monster ohne Respawn")
			m.d.def = 0
			m.d.vit = 0
			var base := _avg(w, m, 400)
			Game.P.equip.weapon.cards = ["card_stachelbiene"]
			Game.calc()
			chk(int(Game.D.size_dmg.get(0, 0)) == 15, "Größenkarte aggregiert")
			var with_card := _avg(w, m, 400)
			print("Größenkarte: ohne %.1f mit %.1f" % [base, with_card])
			chk(with_card > base * 1.08, "Größenkarte erhöht Schaden")
			# Rassenkarte (Tier) und Elementkarte
			Game.P.equip.weapon.cards = ["card_waldwolf", "card_sandskorpion"]
			Game.calc()
			chk(int(Game.D.race_dmg.get("tier", 0)) == 20, "Rassenkarte")
			chk(int(Game.D.ele_dmg.get(2, 0)) == 20, "Elementkarte")
			# Abwehrkarten
			Game.P.equip.shield = {"id": "sh_guard", "n": 1, "ref": 0, "cards": ["card_panzerkaefer"]}
			Game.P.equip.garment = {"id": "gm_hood", "n": 1, "ref": 0, "cards": ["card_feuerimp"]}
			Game.P.equip.head = {"id": "hd_cap", "n": 1, "ref": 0, "cards": ["card_dornling"]}
			Game.P.equip.armor = {"id": "ar_shirt", "n": 1, "ref": 10, "cards": ["card_moosgolem"]}
			Game.calc()
			chk(int(Game.D.race_res.get("tier", 0)) == 25, "Schildkarte Rasse")
			chk(int(Game.D.ele_res.get(3, 0)) == 30, "Umhangkarte Element")
			chk(int(Game.D.armor_el) == 2, "Rüstungselement Erde")
			chk(bool(Game.D.immune.get("sleep", false)), "Schlaf-Immunität")
			# Rüstungsverfeinerung: +10 = 7 DEF (0,7 je Stufe)
			var def10: int = Game.D.def
			Game.P.equip.armor.ref = 0
			Game.calc()
			chk(def10 - int(Game.D.def) == 7, "Rüstungsverfeinerung 0,7/Stufe (%d)" % (def10 - int(Game.D.def)))
			# Überverfeinerung Waffe Stufe 1 (+10 = 3 Stufen über +7 → bis 9)
			Game.P.equip.weapon.ref = 10
			Game.calc()
			chk(int(Game.D.over_max) == 9, "Überverfeinerung %d" % int(Game.D.over_max))
			chk(DB.refine_rate("wp_knife", 7) == 60 and DB.refine_rate("ar_shirt", 4) == 60 and DB.refine_rate("wp_kris", 5) == 60, "Verfeinerungschancen")
			# Zustände am Spieler
			Game.god = false
			chk(not w.inflict_player("sleep", 100.0, 5.0), "Schlaf wird durch Karte geblockt")
			Game.P.stats.int = 1
			Game.P.stats.vit = 1
			Game.P.stats.luk = 1
			Game.calc()
			var got := false
			for i in 30:
				if w.inflict_player("silence", 100.0, 5.0):
					got = true
					break
			chk(got and Game.has_status("silence"), "Stille wirkt")
			Game.P.skills["sw_strike"] = 1
			chk(not w._skill_ok("sw_strike", 1), "Stille blockt Skills")
			Game.status.clear()
			# Statuskarte beim Angriff
			Game.P.equip.weapon.cards = ["card_pilzling"]
			Game.calc()
			chk(int(Game.D.status_atk.get("poison", 0)) == 5, "Giftkarte")
			var m2 = w.mobs[w.mobs.size() - 1]
			m2.d.vit = 0
			m2.d.luk = 0
			var slept := false
			for k in 10:
				if w.inflict_mob(m2, "sleep", 5.0):
					slept = true
					break
			chk(slept, "Monster schläft")
			chk(m2.has_status("sleep"), "Schlafstatus gesetzt")
			m2.take_hit(1)
			chk(not m2.has_status("sleep"), "Schaden weckt auf")
			# Cheats: Ein Schlag + Kartenchance
			w.ui.one_hit = true
			w.apply_mob_damage(m2, 1, false, true)
			chk(m2.dead, "Ein-Schlag-Cheat")
			w.ui.one_hit = false
			w.ui._cheat_job("hunter")
			chk(Game.P.job == "hunter" and Game.arrow_count() > 0, "Berufswechsel-Cheat mit Pfeilen")
			w.dmg_log = true
			w.phys_damage(w.mobs[0])
			w.dmg_log = false
			w.ui._open_cheats()
			for tb in ["items", "fight", "world", "char"]:
				w.ui.cheat_tab = tb
				w.ui._open_cheats()
			for tb in ["status", "equip", "inv", "skills", "pet"]:
				w.ui.toggle(tb)
				chk(w.ui.tab_open(tb), "Reiter " + tb)
			w.ui.cycle_tab(1)
			chk(w.ui.tab_open("status"), "Reiter weiterblättern")
		2:
			print("CARDTEST OK" if ok else "CARDTEST FAILED")
			get_tree().quit()
	step += 1
