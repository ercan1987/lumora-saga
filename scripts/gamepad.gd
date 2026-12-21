class_name Gamepad
extends Node
## Controller-Steuerung (Xbox/PlayStation/Steam Deck):
## Linker Stick laufen · A angreifen/sprechen/aufheben · B abbrechen/Fenster schließen
## X sitzen · Y Menü · Steuerkreuz + LB/RB/LT/RT Schnellleiste 1–8
## Rechter Stick: Kamera drehen (links/rechts) und zoomen (hoch/runter) · Start Menü · Select Inventar

var world
var move_t := 0.0
var cam_t := 0.0
var trig := [false, false]
var was_moving := false
const DEAD := 0.28


func _input(ev: InputEvent) -> void:
	if world == null or world.player == null:
		return
	if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		PadNav.note_pad()
	if ev is InputEventJoypadButton and ev.pressed:
		# Ist ein Fenster offen, steuert PadNav die Menüs; hier nur Menü-Tasten (Start/Y/Select)
		if PadNav.menu_open() and not (ev.button_index in [JOY_BUTTON_Y, JOY_BUTTON_START, JOY_BUTTON_BACK]):
			return
		match ev.button_index:
			JOY_BUTTON_A: _primary()
			JOY_BUTTON_B: _cancel()
			JOY_BUTTON_X: world.player.toggle_sit()
			JOY_BUTTON_Y, JOY_BUTTON_START: world.ui.toggle("menu")
			JOY_BUTTON_BACK: world.ui.toggle("status")
			JOY_BUTTON_DPAD_UP: world.use_hotbar(0)
			JOY_BUTTON_DPAD_RIGHT: world.use_hotbar(1)
			JOY_BUTTON_DPAD_DOWN: world.use_hotbar(2)
			JOY_BUTTON_DPAD_LEFT: world.use_hotbar(3)
			JOY_BUTTON_LEFT_SHOULDER: world.use_hotbar(4)
			JOY_BUTTON_RIGHT_SHOULDER: world.use_hotbar(5)
			_: return
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if world == null or world.player == null or Input.get_connected_joypads().is_empty():
		return
	var pad: int = Input.get_connected_joypads()[0]
	if PadNav.menu_open():
		# im Menü läuft die Figur nicht mit dem Stick
		if was_moving:
			was_moving = false
			world.player.stop()
		return
	# Trigger als Tasten 7 und 8
	for i in 2:
		var v := Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT if i == 0 else JOY_AXIS_TRIGGER_RIGHT)
		if v > 0.6 and not trig[i]:
			world.use_hotbar(6 + i)
		trig[i] = v > 0.6
	# Laufen relativ zur Kamera
	var st := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
	move_t -= delta
	if st.length() > DEAD:
		var dir := _cam_dir(st)
		if move_t <= 0.0:
			move_t = 0.1
			world.player.walk_to(world.player.position + dir * 48.0)
		was_moving = true
	elif was_moving:
		was_moving = false
		world.player.stop()
	# Kamera
	var rs := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
	if world.view3d:
		if abs(rs.x) > DEAD:
			world.view3d.target_yaw -= rs.x * delta * 120.0
		cam_t -= delta
		if abs(rs.y) > 0.7 and cam_t <= 0.0:
			cam_t = 0.35
			world.view3d.zoom_cam(0.8 if rs.y < 0 else 1.25)


func _cam_dir(st: Vector2) -> Vector2:
	## Stick nach oben = auf dem Bildschirm nach oben, egal wie die Kamera gedreht ist
	if world.view3d == null:
		return st.normalized()
	var a := deg_to_rad(world.view3d.yaw)
	var fwd := Vector2(-sin(a), -cos(a))
	var right := Vector2(cos(a), -sin(a))
	return (right * st.x - fwd * st.y).normalized()


func _primary() -> void:
	## A: nächstes sinnvolles Ziel – Zielauswahl bestätigen, NPC ansprechen, Beute aufheben, angreifen
	var pl = world.player
	var best_m = null
	var bd := 32.0 * 9
	for m in world.mobs:
		if m.dead:
			continue
		var d: float = m.position.distance_to(pl.position)
		if d < bd:
			bd = d
			best_m = m
	if not world.targeting.is_empty():
		world.click_at(best_m.position if best_m else pl.position, best_m, null, null, best_m == null)
		return
	for n in world.npcs:
		if n.position.distance_to(pl.position) < 32.0 * 2.2:
			world.click_at(n.position, null, n, null, false)
			return
	for it in world.items:
		if is_instance_valid(it) and it.position.distance_to(pl.position) < 32.0 * 2.0:
			world.click_at(it.position, null, null, it, false)
			return
	if best_m:
		pl.attack(best_m)


func _cancel() -> void:
	if not world.targeting.is_empty():
		world.cancel_targeting()
		return
	for k in world.ui.wins:
		var wv = world.ui.wins[k]
		if wv.visible and k != "death":
			wv.visible = false
			return
	if world.player.sitting:
		world.player.stand_up()
