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


## Angriff neu starten (auch wenn schon in Angriffspose) – Tempo passend zur ASPD
func attack(speed: float) -> void:
	atk_speed = speed
	kind = 3
	t = 0.0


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
	body.texture = Chars.sheet(sheet_name, hair_color, weapon, equip)
	_apply()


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
			col = 8 + min(5, int(t * 18.0 * atk_speed))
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
			var m := Chars.count8(set8, "attack")
			col = Chars.ATK8 + min(m - 1, int(t * 3.0 * m * atk_speed))
		4:
			col = Chars.SIT8
		5:
			col = Chars.ATK8 + 1
		_:
			col = 0
	if body:
		body.frame = dir8 * Chars.COLS8 + col
		body.flip_h = false
