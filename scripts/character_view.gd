class_name CharacterView
extends Node2D
## Zeigt eine Figur aus dem zusammengesetzten Sheet (16 Frames x 3 Richtungen) und spielt
## die Animationen ab: Idle (2), Laufen (6), Angriff (6), Sitzen, Treffer.

var body: Sprite2D
var tint = Color.WHITE
var kind := 0  # 0 idle, 1/2 laufen, 3 Angriff, 4 sitzen, 5 zaubern
var facing := 0
var row := 0
var flip := false
var col := 0
var t := 0.0
var look_key := ""
var set8 := ""       # 8-Richtungen-Figur (assets/chars8) oder leer
var dir8 := 0        # 0 Süd, 1 Südost, 2 Ost … 7 Südwest
var atk_speed := 1.0
# Waffe der 8-Richtungen-Figuren: eigenes Bild, von WeaponRig in der Hand bewegt, Faust darüber
var rig: WeaponRig = null
var wpn: ColorRect = null
var fist: Sprite2D = null
var wpn_id := ""
var wpn_data: Dictionary = {}
var wpn_xf := Transform2D()
var cam_d8 := -1     # Blickrichtung relativ zur 3D-Kamera (setzt view3d.gd), -1 = dir8 gilt
var yaw := 0.0       # Kameradrehung in Radiant
var riding := false
var last_gp := Vector2.INF


## Angriff neu starten (auch wenn schon in Angriffspose) – Tempo passend zur ASPD
func attack(speed: float) -> void:
	atk_speed = speed
	kind = 3
	t = 0.0


## Hieb mit fester Dauer in Sekunden; start > 0 überspringt einen Teil des Ausholens (Sofort-Skills)
func strike(dur: float, start: float = 0.0) -> void:
	attack(0.33 / maxf(0.05, dur))
	t = dur * start


## Die Waffe trifft etwas: Rückprall in der Hand
func weapon_hit(strength: float = 1.0) -> void:
	if rig:
		rig.impact(strength)


func setup(sheet_name: String, hair_color: Color, show_hair: bool = true, weapon: String = "", equip: Array = []) -> void:
	if weapon == "" and sheet_name.begins_with("npc_"):
		weapon = Chars.weapon_for(sheet_name)
	var key = "%s|%s|%s|%s" % [sheet_name, hair_color.to_html(), weapon, ",".join(equip)]
	if key == look_key and body:
		return
	look_key = key
	if body == null:
		body = Sprite2D.new()
		body.centered = true
		body.offset = Vector2(0, -(Chars.FOOT - Chars.FH / 2.0))
		add_child(body)
	set8 = Chars.set8(sheet_name)
	body.frame = 0
	body.hframes = Chars.COLS8 if set8 != "" else Chars.COLS
	body.vframes = Chars.ROWS8 if set8 != "" else Chars.ROWS
	body.texture = Chars.sheet(sheet_name, hair_color, equip)
	_setup_weapon(weapon)
	_apply()


func _setup_weapon(id: String) -> void:
	wpn_data = Chars.weapon(id) if not Chars.hand(set8, 0, 0).is_empty() else {}
	if wpn_data.is_empty():
		rig = null
		wpn_id = ""
		if wpn:
			wpn.visible = false
			fist.visible = false
		return
	if wpn == null:
		wpn = ColorRect.new()
		wpn.size = Vector2(WeaponDraw.SIZE, WeaponDraw.SIZE)
		wpn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wpn.material = WeaponDraw.mat2d()
		add_child(wpn)
		fist = Sprite2D.new()
		add_child(fist)
	wpn.visible = true
	WeaponDraw.set_weapon(wpn.material, wpn_data)
	fist.hframes = Chars.COLS8 if set8 != "" else Chars.COLS
	fist.vframes = Chars.ROWS8 if set8 != "" else Chars.ROWS
	fist.texture = body.texture.get_meta("fists")
	if wpn_id != id + set8 or rig == null:
		wpn_id = id + set8
		rig = WeaponRig.new()
		rig.setup(str(wpn_data.style), float(wpn_data.tip), Chars.weapon_scale(set8))
		rig.lean_back = 1.0 if set8 != "" else 0.3


func set_pose(f: int, k: int) -> void:
	var new_kind = 1 if k == 2 else k
	if new_kind != kind:
		kind = new_kind
		t = 0.0
	facing = f
	match f:
		0:
			row = 0; flip = false
		1:
			row = 1; flip = false
		2:
			row = 2; flip = false
		3:
			row = 1; flip = true
	dir8 = [0, 6, 4, 2][f % 4]
	_apply()


func _process(delta: float) -> void:
	t += delta
	_apply()
	if rig:
		_step_weapon(delta)


## Anteil des Angriffs (0–1), auf den sich Körperbild und Waffe gemeinsam beziehen
func phase8() -> float:
	return t * 3.0 * atk_speed


func _step_weapon(delta: float) -> void:
	var gp := global_position
	var vel := Vector2.ZERO
	if last_gp != Vector2.INF and delta > 0.0:
		vel = (gp - last_gp) / delta
		if vel.length() > 700.0:
			vel = Vector2.ZERO
	last_gp = gp
	var dd := _dir()
	var hd := Chars.hand(set8, dd, col)
	if hd.is_empty():
		return
	var ph := phase8() if kind == 3 else -1.0
	rig.step(delta, dd, yaw, Chars.hand_side(set8, dd), 6 if riding and kind in [0, 1] else kind, ph, 0.33 / atk_speed, vel, hd[0])
	place_weapon(dd, col)


## Blickrichtung in Achteln (0 Süd, 2 Ost, 4 Nord, 6 West), alte Figuren kennen nur die geraden
func _dir() -> int:
	return cam_d8 if cam_d8 >= 0 else dir8


## Waffe und Faust für dieses Bild an die Hand setzen (auch von view3d.gd aufgerufen)
func place_weapon(dd: int, c: int) -> void:
	if rig == null:
		return
	var hd := Chars.hand(set8, dd, c)
	wpn.visible = not hd.is_empty()
	fist.visible = false
	if hd.is_empty():
		return
	var h: Vector2 = hd[0]
	wpn_xf = rig.matrix(dd, yaw, Chars.hand_side(set8, dd), h, hd[1])
	if is_visible_in_tree():
		# 2D-Vorschau (Menüs, Titelbild)
		var o := wpn_xf.origin
		wpn.position = Vector2(floor(o.x), floor(o.y)) - Vector2(75, 75)
		wpn.material.set_shader_parameter("org", o - wpn.position)
		wpn.material.set_shader_parameter("tint", modulate)
		WeaponDraw.set_pose(wpn.material, wpn_xf, rig, wpn_data)
		move_child(wpn, 1 if rig.front else 0)
	fist.visible = rig.front and not hd[1]
	fist.position = h
	fist.flip_h = set8 == "" and dd == 2
	fist.frame = dd * Chars.COLS8 + c if set8 != "" else [0, 0, 1, 1, 2, 2, 1, 1][dd] * Chars.COLS + c


func _apply() -> void:
	if set8 != "":
		_apply8()
		return
	match kind:
		0:
			col = int(t / 0.55) % 2
		1:
			col = 2 + int(t * 10.0) % 6
		3:
			col = 8 + _attack_frame_old()
		4:
			col = 14
		5:
			col = 8
		_:
			col = 0
	if body:
		body.frame = row * Chars.COLS + col
		body.flip_h = flip


func _apply8() -> void:
	match kind:
		0:
			col = int(t / 0.6) % 2
		1:
			var n := Chars.count8(set8, "walk")
			col = Chars.WALK8 + int(t * (n / 0.62)) % n
		3:
			col = Chars.ATK8 + _attack_frame()
		4:
			col = Chars.SIT8
		5:
			col = Chars.ATK8 + 1
		_:
			col = 0
	if riding and kind != 3:
		col = Chars.SIT8
	if body:
		body.frame = (cam_d8 if cam_d8 >= 0 else dir8) * Chars.COLS8 + col
		body.flip_h = false


## Beginn jedes Angriffsbilds als Anteil der Dauer: ausholen, kurz halten, zuschlagen genau zum
## Aufprall (WeaponRig.CONTACT), danach länger ausschwingen
const ATK_AT := {
	9: [0.0, 0.05, 0.11, 0.18, 0.26, 0.36, 0.43, 0.54, 0.80],
	8: [0.0, 0.05, 0.14, 0.35, 0.40, 0.56, 0.74, 0.90],
}


## Alte Figuren: Seitenansicht hat echte Schlagbilder (Reihenfolge geglättet), sonst neigt sich der Körper
func _attack_frame_old() -> int:
	var p := phase8()
	var at: Array = [0.0, 0.07, 0.17, 0.40, 0.58, 0.80] if row == 1 else [0.0, 0.08, 0.18, 0.38, 0.50, 0.78]
	var f := 0
	for i in 6:
		if p >= at[i]:
			f = i
	return [0, 1, 2, 4, 3, 5][f] if row == 1 else f


func _attack_frame() -> int:
	var m := Chars.count8(set8, "attack")
	var p := phase8()
	if rig == null or not ATK_AT.has(m):
		return mini(m - 1, int(p * m))
	var f := 0
	for i in m:
		if p >= ATK_AT[m][i]:
			f = i
	return f
