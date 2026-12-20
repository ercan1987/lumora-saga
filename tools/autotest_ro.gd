extends Node
## RO-Mechanik: Pfeile werden verbraucht, Pfeilelement wirkt, Elementstufen, Job-Tabellen, Zielanzeige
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
		print("ROFAIL ", what)


func _process(d: float) -> void:
	t += d
	if t < 1.0:
		return
	t = 0
	var w = _w()
	match step:
		0:
			Game.delete_save()
			Game.new_character("Schuetze", 0, {"str": 5, "int": 1, "agi": 9, "luk": 1, "vit": 5, "dex": 9})
			Game.P.map = "wiese"
			Game.P.x = 32
			Game.P.y = 24
			main.title.start_game.emit()
		1:
			w.ui.close_dialog()
			Game.change_job("archer")
			Game.P.inv.append({"id": "wp_bow", "n": 1, "ref": 0, "cards": []})
			Game.equip_index(Game.P.inv.size() - 1)
			Game.add_item("am_arrow", 3, false)
			Game.set_ammo("am_arrow")
			chk(Game.D.arrow_atk == 25, "Pfeil-ATK %d" % Game.D.arrow_atk)
			var m = w.mobs[0]
			m.position = w.player.position + Vector2(96, 0)
			w.player.attack(m)
		2:
			pass
		3:
			chk(Game.arrow_count() < 3, "Pfeile verbraucht (%d)" % Game.arrow_count())
			for mm in w.mobs:
				if not mm.dead and mm.d.id != "gelblob":
					w.player.target = mm
					break
			await get_tree().process_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("/tmp/ro_target.png")
		4:
			# Feuerpfeile gegen Erde 1 = 150 %
			Game.add_item("am_firearrow", 50, false)
			Game.set_ammo("am_firearrow")
			chk(Game.D.welem == 3, "Feuerpfeil-Element")
			chk(DB.elem(3, 2, 1) == 150 and DB.elem(3, 1, 3) == 0 and DB.elem(6, 9, 4) == 200, "Elementtabelle mit Stufen")
			chk(w.ui.target_box != null, "Zielanzeige")
			# HP nach RO-Tabelle: Ritter Lv 99, VIT 1 -> 35 + 495 + Σ floor(1.5 i)
			Game.P.job = "knight"
			Game.P.blv = 99
			for k in Game.P.stats:
				Game.P.stats[k] = 1
			Game.P.equip.weapon = null
			Game.calc()
			var exp := 35.0 + 99 * 5
			for i in range(2, 100):
				exp += floor(150 * i / 100.0)
			var ex2 := int(exp * (1.0 + Game.D.s.vit / 100.0))
			chk(abs(Game.D.maxhp - ex2) <= 2, "Ritter-HP %d (erwartet %d)" % [Game.D.maxhp, ex2])
			chk(int(Game.D.aspd) == 160, "Ritter Faust-ASPD %d" % int(Game.D.aspd))
			print("ROTEST ", "OK" if ok else "FAIL")
			get_tree().quit()
	step += 1
