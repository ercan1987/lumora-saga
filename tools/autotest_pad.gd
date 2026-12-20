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


func _process(d: float) -> void:
	t += d
	if t < 1.0:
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
			print("PADTEST ", "OK" if ok else "FAIL")
			get_tree().quit()
	step += 1
