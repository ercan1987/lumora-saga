extends Node
## Controller-Tasten (A greift an, B schließt Fenster, Y öffnet Menü, Steuerkreuz nutzt Schnellleiste)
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


func _btn(i: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = i
	e.pressed = true
	Input.parse_input_event(e)


func _chk(c: bool, msg: String) -> void:
	if not c:
		ok = false
		print("PADFAIL ", msg)


func _process(d: float) -> void:
	t += d
	if t < (1.0 if step < 6 else 0.4):
		return
	t = 0
	var w = _w()
	match step:
		0:
			Game.delete_save()
			Game.new_character("Pad", 0, {"str": 9, "int": 1, "agi": 9, "luk": 1, "vit": 9, "dex": 1})
			Game.P.map = "wiese"
			Game.P.x = 32
			Game.P.y = 24
			main.title.start_game.emit()
		1:
			w.ui.close_dialog()
			var m = w.mobs[0]
			m.position = w.player.position + Vector2(64, 0)
			_btn(JOY_BUTTON_A)
		2:
			if w.player.target == null:
				ok = false
				print("PADFAIL A greift nicht an")
			_btn(JOY_BUTTON_Y)
		3:
			if not w.ui.wins.has("menu") or not w.ui.wins.menu.visible:
				ok = false
				print("PADFAIL Y öffnet kein Menü")
			_btn(JOY_BUTTON_B)
		4:
			if w.ui.wins.menu.visible:
				ok = false
				print("PADFAIL B schließt nicht")
			var hp0 := int(Game.P.hp)
			Game.P.hp = 10
			_btn(JOY_BUTTON_DPAD_UP)
		5:
			if int(Game.P.hp) <= 10:
				ok = false
				print("PADFAIL Schnellleiste 1 (Trank) wirkt nicht")
			_btn(JOY_BUTTON_Y)   # Menü auf – Rahmen erscheint sofort
		6:
			_chk(PadNav.active and PadNav.target is Button and PadNav.target.text == "Spiel speichern", "Startauswahl im Menü: %s" % [PadNav.target.text if PadNav.target is Button else str(PadNav.target)])
			_btn(JOY_BUTTON_DPAD_DOWN)
		7:
			_chk(PadNav.target is Button and PadNav.target.text != "Spiel speichern", "Steuerkreuz bewegt den Rahmen nicht")
			get_viewport().get_texture().get_image().save_png("/tmp/pad_menu.png")
			_btn(JOY_BUTTON_RIGHT_SHOULDER)
		8:
			_chk(w.ui.menu_tab == "sound", "RB wechselt den Reiter nicht (%s)" % w.ui.menu_tab)
			_btn(JOY_BUTTON_RIGHT_SHOULDER)
		9:
			_chk(w.ui.menu_tab == "gfx", "zweites RB")
			# Grafikstufe per Controller: Rahmen auf „Niedrig“ und A
			for c in PadNav._cands():
				if c is Button and c.text == "Niedrig":
					PadNav.target = c
			_btn(JOY_BUTTON_A)
		10:
			_chk(Settings.quality == 0, "A auf „Niedrig“ setzt die Grafikstufe nicht")
			Settings.set_value("quality", 2)
			_btn(JOY_BUTTON_B)
		11:
			_chk(not w.ui.wins.menu.visible, "B schließt das Menü nicht")
			_btn(JOY_BUTTON_BACK)  # Charakterfenster
		12:
			_chk(w.ui.wins.has("char") and w.ui.wins.char.visible, "Select öffnet kein Charakterfenster")
			var t0: String = w.ui.char_tab
			_btn(JOY_BUTTON_RIGHT_SHOULDER)
			set_meta("t0", t0)
		13:
			_chk(w.ui.char_tab != str(get_meta("t0")), "RB im Charakterfenster")
			w.ui._open_tab("skills")
		14:
			var virt := 0
			for c in PadNav._cands():
				if c is Dictionary:
					virt += 1
			_chk(virt > 0, "Skillbaum bietet keine Controller-Felder")
			for c in PadNav._cands():
				if c is Dictionary:
					PadNav.target = c
					break
			_btn(JOY_BUTTON_A)
		15:
			_chk(w.ui.skill_sel != "", "A wählt keinen Skill im Skillbaum")
			_btn(JOY_BUTTON_B)
		16:
			_chk(not w.ui.wins.char.visible, "B schließt das Charakterfenster nicht")
			w.ui.dialog("Test", "Wirklich?", ["Ja, sicher", "Lieber nicht"], func(k):
				set_meta("dlg", k)
				w.ui.close_dialog())
		17:
			_chk(PadNav.target is Button and PadNav.target.text == "Lieber nicht", "Ja/Nein beginnt nicht auf Nein")
			get_viewport().get_texture().get_image().save_png("/tmp/pad_dlg.png")
			_btn(JOY_BUTTON_B)
		18:
			_chk(get_meta("dlg", -9) == 1, "B wählt im Dialog nicht „Lieber nicht“ (%s)" % str(get_meta("dlg", -9)))
			print("PADTEST ", "OK" if ok else "FAIL")
			get_tree().quit()
	step += 1
