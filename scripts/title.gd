extends Control
## Titelbildschirm und Charaktererstellung (Stat-Paare wie im Klassiker: Summe je Paar = 10).

signal start_game

const PAIRS := [["str", "int"], ["agi", "luk"], ["vit", "dex"]]
var stats = {"str": 5, "int": 5, "agi": 5, "luk": 5, "vit": 5, "dex": 5}
var hair = 0
var name_edit: LineEdit
var preview: CharacterView
var hexa: Control
var panel: PanelContainer
var menu: VBoxContainer
var t = 0.0
var stat_labels = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = load_theme()
	_build_menu()
	Audio.music("title", 0.5)
	Audio.ambience("")


func load_theme() -> Theme:
	var ui_script = load("res://scripts/ui.gd").new()
	var th: Theme = ui_script._make_theme()
	ui_script.free()
	return th


func _process(d: float) -> void:
	t += d
	if size != get_viewport_rect().size:
		size = get_viewport_rect().size
	queue_redraw()
	if preview:
		preview.set_pose(int(t * 0.8) % 4, 1 + int(t * 6) % 2)


func _draw() -> void:
	var vs = get_viewport_rect().size
	for i in 24:
		var c = Color(0.08, 0.12, 0.28).lerp(Color(0.45, 0.35, 0.6), i / 24.0)
		draw_rect(Rect2(0, vs.y * i / 24.0, vs.x, vs.y / 24.0 + 1), c)
	for i in 40:
		var x = fmod(i * 97.3 + t * (6 + i % 5), vs.x)
		var y = fmod(i * 53.1, vs.y * 0.6)
		draw_circle(Vector2(x, y), 1.2 + (i % 3) * 0.6, Color(1, 1, 0.9, 0.4 + 0.3 * sin(t * 2 + i)))
	# Hügel
	var pts = PackedVector2Array()
	pts.append(Vector2(0, vs.y))
	for i in 33:
		var x = vs.x * i / 32.0
		pts.append(Vector2(x, vs.y * 0.78 + sin(i * 0.7) * 18 + sin(i * 0.23) * 30))
	pts.append(Vector2(vs.x, vs.y))
	draw_colored_polygon(pts, Color(0.12, 0.2, 0.2))
	var f = ThemeDB.fallback_font
	var title = "LUMORA SAGA"
	for o in [Vector2(3, 3), Vector2(-2, 0), Vector2(2, 0)]:
		draw_string(f, Vector2(0, 92) + o, title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 58, Color(0.1, 0.05, 0.2, 0.8))
	draw_string(f, Vector2(0, 92), title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 58, Color(1, 0.86, 0.45))
	draw_string(f, Vector2(0, 124), "Ein klassisches Abenteuer-RPG im Browser", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 16, Color(0.85, 0.88, 1))


func _center(c: Control, ofs: Vector2, sz: Vector2) -> void:
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = ofs.x
	c.offset_top = ofs.y
	c.offset_right = ofs.x + sz.x
	c.offset_bottom = ofs.y + sz.y


func _build_menu() -> void:
	menu = VBoxContainer.new()
	_center(menu, Vector2(-120, -10), Vector2(240, 100))
	menu.custom_minimum_size = Vector2(240, 0)
	menu.add_theme_constant_override("separation", 8)
	add_child(menu)
	if Game.has_save():
		var b = Button.new()
		b.text = "Fortsetzen"
		b.custom_minimum_size.y = 42
		b.pressed.connect(func():
			if Game.load_game():
				start_game.emit())
		menu.add_child(b)
	var n = Button.new()
	n.text = "Neues Abenteuer"
	n.custom_minimum_size.y = 42
	n.pressed.connect(func():
		Audio.ui("ui_click", -4.0)
		if Game.has_save():
			_confirm_new()
		else:
			_build_creation())
	menu.add_child(n)
	var c := Button.new()
	c.text = "Mit Konto-Code laden"
	c.custom_minimum_size.y = 36
	c.pressed.connect(func():
		Audio.ui("ui_click", -4.0)
		_code_login())
	menu.add_child(c)


func _confirm_new() -> void:
	menu.visible = false
	var p = PanelContainer.new()
	_center(p, Vector2(-170, -30), Vector2(340, 80))
	add_child(p)
	var v = VBoxContainer.new()
	p.add_child(v)
	var l = Label.new()
	l.text = "Ein neuer Charakter überschreibt deinen\nbisherigen Spielstand. Fortfahren?"
	v.add_child(l)
	var h = HBoxContainer.new()
	v.add_child(h)
	var y = Button.new()
	y.text = "Ja, neu beginnen"
	y.pressed.connect(func():
		p.queue_free()
		_build_creation())
	h.add_child(y)
	var no = Button.new()
	no.text = "Zurück"
	no.pressed.connect(func():
		p.queue_free()
		menu.visible = true)
	h.add_child(no)


func _build_creation() -> void:
	menu.visible = false
	panel = PanelContainer.new()
	_center(panel, Vector2(-300, -100), Vector2(600, 300))
	panel.custom_minimum_size = Vector2(600, 0)
	add_child(panel)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var hl = Label.new()
	hl.text = "Charaktererstellung"
	hl.add_theme_font_size_override("font_size", 18)
	hl.add_theme_color_override("font_color", Color(0.2, 0.25, 0.55))
	v.add_child(hl)
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	v.add_child(h)
	# Links: Vorschau + Name + Haare
	var left = VBoxContainer.new()
	h.add_child(left)
	var pv = Control.new()
	pv.custom_minimum_size = Vector2(150, 110)
	pv.draw.connect(func():
		pv.draw_rect(Rect2(Vector2.ZERO, pv.size), Color(0.45, 0.68, 0.4))
		pv.draw_set_transform(Vector2(75, 104), 0, Vector2(1, 0.4))
		pv.draw_circle(Vector2.ZERO, 22, Color(0, 0, 0, 0.25)))
	left.add_child(pv)
	preview = CharacterView.new()
	preview.position = Vector2(75, 100)
	preview.scale = Vector2(1.6, 1.6)
	pv.add_child(preview)
	preview.setup("novice", Game.HAIR_COLORS[hair])
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Name eingeben"
	name_edit.max_length = 16
	name_edit.text = "Held"
	left.add_child(name_edit)
	var hh = HBoxContainer.new()
	left.add_child(hh)
	var hlab = Label.new()
	hlab.text = "Haar:"
	hh.add_child(hlab)
	var hg = GridContainer.new()
	hg.columns = 4
	left.add_child(hg)
	for i in Game.HAIR_COLORS.size():
		var b = Button.new()
		b.custom_minimum_size = Vector2(34, 26)
		var sb = StyleBoxFlat.new()
		sb.bg_color = Game.HAIR_COLORS[i]
		sb.set_corner_radius_all(4)
		sb.border_color = Color(0.2, 0.2, 0.3)
		sb.set_border_width_all(1)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		var ii = i
		b.pressed.connect(func():
			hair = ii
			preview.setup("novice", Game.HAIR_COLORS[hair]))
		hg.add_child(b)
	# Mitte: Stat-Paare
	var mid = VBoxContainer.new()
	h.add_child(mid)
	var info = Label.new()
	info.text = "Verteile die Grundwerte.\nJedes Paar ergibt zusammen 10."
	info.add_theme_font_size_override("font_size", 12)
	mid.add_child(info)
	for pr in PAIRS:
		var row = HBoxContainer.new()
		mid.add_child(row)
		var a: String = pr[0]
		var b2: String = pr[1]
		var la = Label.new()
		la.custom_minimum_size.x = 56
		row.add_child(la)
		var minus = Button.new()
		minus.text = "<"
		minus.pressed.connect(func(): _shift(a, b2, -1))
		row.add_child(minus)
		var plus = Button.new()
		plus.text = ">"
		plus.pressed.connect(func(): _shift(a, b2, 1))
		row.add_child(plus)
		var lb = Label.new()
		lb.custom_minimum_size.x = 56
		row.add_child(lb)
		stat_labels[a] = la
		stat_labels[b2] = lb
	var tip = Label.new()
	tip.text = "STR: Nahkampf-ATK, Tragkraft\nAGI: Angriffstempo, FLEE\nVIT: HP, Verteidigung\nINT: Magie, SP\nDEX: Treffer, Fernkampf, Zauberzeit\nLUK: Kritisch, Glück"
	tip.add_theme_font_size_override("font_size", 11)
	tip.add_theme_color_override("font_color", Color(0.35, 0.37, 0.5))
	mid.add_child(tip)
	# Rechts: Hexagon
	hexa = Control.new()
	hexa.custom_minimum_size = Vector2(170, 170)
	hexa.draw.connect(_draw_hex)
	h.add_child(hexa)
	var go = Button.new()
	go.text = "Abenteuer beginnen!"
	go.custom_minimum_size.y = 40
	go.pressed.connect(_begin)
	v.add_child(go)
	_update_stats()


func _shift(a: String, b: String, d: int) -> void:
	Audio.ui("ui_click", -6.0, 1.0 + d * 0.08)
	var na: int = stats[a] + d
	var nb: int = stats[b] - d
	if na < 1 or na > 9 or nb < 1 or nb > 9:
		return
	stats[a] = na
	stats[b] = nb
	_update_stats()


func _update_stats() -> void:
	for k in stat_labels:
		stat_labels[k].text = "%s %d" % [k.to_upper(), stats[k]]
	if hexa:
		hexa.queue_redraw()


func _draw_hex() -> void:
	var c = hexa.size / 2
	var order = ["str", "agi", "vit", "int", "luk", "dex"]
	var f = ThemeDB.fallback_font
	for ring in [1.0, 0.66, 0.33]:
		var pts = PackedVector2Array()
		for i in 7:
			var a = -PI / 2 + i * TAU / 6
			pts.append(c + Vector2(cos(a), sin(a)) * 66 * ring)
		hexa.draw_polyline(pts, Color(0.5, 0.55, 0.75, 0.6), 1)
	var poly = PackedVector2Array()
	for i in 6:
		var a = -PI / 2 + i * TAU / 6
		poly.append(c + Vector2(cos(a), sin(a)) * 66 * stats[order[i]] / 9.0)
	hexa.draw_colored_polygon(poly, Color(0.95, 0.6, 0.3, 0.55))
	poly.append(poly[0])
	hexa.draw_polyline(poly, Color(0.85, 0.4, 0.15), 2)
	for i in 6:
		var a = -PI / 2 + i * TAU / 6
		var p = c + Vector2(cos(a), sin(a)) * 80
		hexa.draw_string(f, p + Vector2(-16, 5), order[i].to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 32, 11, Color(0.2, 0.25, 0.5))


func _begin() -> void:
	Audio.ui("ui_learn", -2.0)
	var n = name_edit.text.strip_edges()
	if n == "":
		n = "Held"
	Game.new_character(n, hair, stats.duplicate())
	Game.save_game()
	start_game.emit()


func _code_login() -> void:
	menu.visible = false
	var p := PanelContainer.new()
	_center(p, Vector2(-200, -40), Vector2(400, 120))
	add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var l := Label.new()
	l.text = "Füge deinen Konto-Code ein (Menü › Konto-Code kopieren):"
	v.add_child(l)
	var le := LineEdit.new()
	le.placeholder_text = "Konto-Code"
	v.add_child(le)
	var info := Label.new()
	info.add_theme_color_override("font_color", Color(0.6, 0.2, 0.2))
	v.add_child(info)
	var h := HBoxContainer.new()
	v.add_child(h)
	var go := Button.new()
	go.text = "Laden"
	h.add_child(go)
	var back := Button.new()
	back.text = "Zurück"
	back.pressed.connect(func():
		p.queue_free()
		menu.visible = true)
	h.add_child(back)
	go.pressed.connect(func():
		var raw := le.text.strip_edges()
		var js = JSON.parse_string(Marshalls.base64_to_utf8(raw)) if raw != "" else null
		if not (js is Dictionary) or not js.has("i"):
			info.text = "Ungültiger Code."
			return
		if not Net.start():
			info.text = "Keine Verbindung (nur im Browser verfügbar)."
			return
		info.text = "Lade…"
		Net.rpc_call("lumora_load", {"p_id": str(js.i), "p_secret": str(js.s)}, func(data, err):
			if err != null or not (data is Dictionary):
				info.text = "Laden fehlgeschlagen: Code falsch?"
				return
			if not Game.apply_data(data.get("data", {})):
				info.text = "Spielstand beschädigt."
				return
			Game.P.name = str(data.get("name", Game.P.name))
			Game.P.net_id = str(js.i)
			Game.P.net_secret = str(js.s)
			Game.save_game()
			start_game.emit()))
