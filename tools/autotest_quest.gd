extends Node
## Aufträge (annehmen, jagen, sammeln, abgeben) + Peco-Reiten + Falke (Bildschirmfotos).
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
		print("QFAIL ", what)


func _process(d: float) -> void:
	t += d
	if t < 1.0:
		return
	t = 0
	var w = _w()
	match step:
		0:
			Game.delete_save()
			Game.new_character("Ritter", 1, {"str": 30, "int": 5, "agi": 20, "luk": 10, "vit": 20, "dex": 20})
			Game.P.map = "wiese"
			Game.P.x = 32
			Game.P.y = 24
			Game.P.blv = 5
			main.title.start_game.emit()
		1:
			w.ui.close_dialog()
			var qs = w.quests
			qs.refill_board(true)
			chk(qs.data().board.size() == 6, "board 6")
			# Gezielter Jagdauftrag auf Gelblobs + Sammelauftrag
			qs.data().board[0] = qs._make("gelblob", "kill")
			qs.data().board[0].need = 2
			qs.data().board[1] = qs._make("gelblob", "collect")
			qs.data().board[1].need = 3
			qs.accept(0)
			qs.accept(0)
			chk(qs.data().active.size() == 2, "2 aktiv")
		2:
			_shot("board")
			var qs = w.quests
			var kills := 0
			for m in w.mobs.duplicate():
				if m.d.id == "gelblob" and kills < 2:
					m.hp = 0
					m.dealers = {"local": 10}
					m.dead = true
					w._kill(m)
					kills += 1
			Game.add_item("m_jelly", 3, false)
			chk(qs.is_done(qs.data().active[0]), "jagd erfüllt (%d)" % qs.data().active[0].have)
			chk(qs.is_done(qs.data().active[1]), "sammeln erfüllt")
			var g0 := int(Game.P.gold)
			var b0 := int(Game.P.bexp) + int(Game.P.blv) * 100000
			qs.turn_in(0)
			qs.turn_in(0)
			chk(int(Game.P.gold) > g0, "gold belohnt")
			chk(Game.count_item("m_jelly") == 0 or Game.count_item("m_jelly") < 3, "jelly abgegeben")
			chk(qs.data().active.is_empty() and int(qs.data().done) == 2, "abgegeben")
			w.ui.wins.quests.visible = false
		3:
			# Peco + Falke
			Game.P.job = "knight"
			Game.P.skills["sw_endure"] = 1
			Game.P.skills["kn_riding"] = 1
			Game.P.has_peco = true
			var mv0 = Game.D.move
			w.dialogs.set_riding(true)
			chk(Game.riding() and Game.D.move > mv0, "reiten schneller")
			w.player.walk_to(w.player.position + Vector2(96, 0))
		4:
			_shot("peco_side")
			w.view3d.rotate_cam(90)
		5:
			_shot("peco_rot")
			w.dialogs.set_riding(false)
			Game.P.job = "hunter"
			Game.P.skills["hu_falcon"] = 1
			Game.calc()
			w.view3d.reset_cam()
		6:
			var tgt = null
			for m in w.mobs:
				if not m.dead:
					tgt = m
			w.falcon_strike(tgt)
		7:
			_shot("falcon")
			print("QUESTTEST ", "OK" if ok else "FAIL")
			get_tree().quit()
	step += 1


func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("/tmp/q_%s.png" % n)
