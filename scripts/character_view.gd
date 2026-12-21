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
		body.hframes = Chars.COLS
		body.vframes = Chars.ROWS
		body.centered = true
		body.offset = Vector2(0, -(Chars.FOOT - Chars.FH / 2.0))
		add_child(body)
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
	_apply()


func _process(delta: float) -> void:
	t += delta
	_apply()


func _apply() -> void:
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
