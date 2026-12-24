extends Control
## Titelbildschirm und Charaktererstellung (Stat-Paare wie im Klassiker: Summe je Paar = 10).

signal start_game

const PAIRS := [["str", "int"], ["agi", "luk"], ["vit", "dex"]]
var stats = {"str": 5, "int": 5, "agi": 5, "luk": 5, "vit": 5, "dex": 5}
var hair = 0
var sex := "f"
var name_edit: LineEdit
var preview: CharacterView
var bg_tex: Texture2D
var hexa: Control
var panel: PanelContainer
var menu: VBoxContainer
var t = 0.0
var stat_labels = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = load_theme()
	set_meta("pad_closable", false)
	PadNav.add_provider(func(): return self if is_inside_tree() and visible else null)
	_build_menu()
	_lang_switch()
	Audio.music("title", 0.5)
	Audio.prefetch_music()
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
	if bg_tex == null:
		bg_tex = load("res://assets/ui/title_bg.png")
	# Hintergrund: gerendertes Dorf, langsamer Kameraschwenk (Ken-Burns)
	var ts: Vector2 = bg_tex.get_size()
	var sc: float = max(vs.x / ts.x, vs.y / ts.y) * (1.08 + 0.03 * sin(t * 0.05))
	var sz = ts * sc
	var off = (vs - sz) / 2 + Vector2(sin(t * 0.07) * (sz.x - vs.x) * 0.4, cos(t * 0.05) * (sz.y - vs.y) * 0.3)
	draw_texture_rect(bg_tex, Rect2(off, sz), false)
	# Abdunklung oben (Titel) und unten (Menü)
	var pts = PackedVector2Array()
	var cols = PackedColorArray()
	for i in 13:
		var k = i / 12.0
		var a = 0.6 * pow(1.0 - k, 2.2) + 0.4 * pow(k, 3.0)
		pts.append(Vector2(0, vs.y * k))
		pts.append(Vector2(vs.x, vs.y * k))
		cols.append(Color(0.03, 0.04, 0.12, a))
		cols.append(Color(0.03, 0.04, 0.12, a))
	for i in 12:
		var q = PackedVector2Array([pts[i * 2], pts[i * 2 + 1], pts[i * 2 + 3], pts[i * 2 + 2]])
		var qc = PackedColorArray([cols[i * 2], cols[i * 2 + 1], cols[i * 2 + 3], cols[i * 2 + 2]])
		draw_polygon(q, qc)
	# schwebende Lichtpartikel
	for i in 46:
		var x = fmod(i * 97.3 + t * (8 + i % 7), vs.x + 40) - 20
		var y = vs.y - fmod(i * 53.1 + t * (10 + i % 5) * 1.6, vs.y + 40)
		var r = 1.4 + (i % 4) * 0.7
		var al = 0.35 + 0.3 * sin(t * 1.7 + i)
		draw_circle(Vector2(x, y), r * 2.6, Color(1, 0.85, 0.55, al * 0.18))
		draw_circle(Vector2(x, y), r, Color(1, 0.95, 0.8, al))
	var f: Font = Settings.font_title
	var fu: Font = Settings.font_ui
	var title = "LUMORA SAGA"
	var ty := 112.0
	var fs := 76
	# Schatten und dunkle Kontur, dann Gold mit heller Oberkante (Prägung)
	draw_string_outline(f, Vector2(0, ty + 5), title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, 14, Color(0.03, 0.02, 0.1, 0.55))
	draw_string_outline(f, Vector2(0, ty), title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, 8, Color(0.16, 0.08, 0.04))
	draw_string(f, Vector2(0, ty + 2), title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, Color(0.62, 0.38, 0.14))
	draw_string(f, Vector2(0, ty), title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, Color(1.0, 0.84, 0.46))
	draw_string(f, Vector2(0, ty - 1), title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, Color(1.0, 0.95, 0.75, 0.35))
	# Zierlinie mit Edelstein
	var cx: float = vs.x / 2
	var ly := ty + 22
	for side in [-1.0, 1.0]:
		draw_line(Vector2(cx + side * 16, ly), Vector2(cx + side * 210, ly), Color(1, 0.85, 0.5, 0.85), 2.0)
		draw_line(Vector2(cx + side * 30, ly + 5), Vector2(cx + side * 150, ly + 5), Color(1, 0.85, 0.5, 0.4), 1.0)
		draw_circle(Vector2(cx + side * 214, ly), 3.0, Color(1, 0.85, 0.5))
	draw_colored_polygon(PackedVector2Array([Vector2(cx, ly - 9), Vector2(cx + 9, ly), Vector2(cx, ly + 9), Vector2(cx - 9, ly)]), Color(1, 0.85, 0.5))
	draw_colored_polygon(PackedVector2Array([Vector2(cx, ly - 5), Vector2(cx + 5, ly), Vector2(cx, ly + 5), Vector2(cx - 5, ly)]), Color(0.35, 0.7, 1.0))
	draw_string_outline(fu, Vector2(0, ly + 34), Tr.t("Ein klassisches Abenteuer im Geiste von Ragnarok"), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 18, 6, Color(0.03, 0.03, 0.1, 0.8))
	draw_string(fu, Vector2(0, ly + 34), Tr.t("Ein klassisches Abenteuer im Geiste von Ragnarok"), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 18, Color(0.88, 0.9, 1))
	draw_string(fu, Vector2(0, vs.y - 14), "© 2026 Lumora Saga", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 12, Color(0.8, 0.82, 0.95, 0.6))


## Sprachwahl oben rechts (Deutsch / English)
func _lang_switch() -> void:
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	h.offset_left = -190
	h.offset_top = 12
	h.offset_right = -12
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 4)
	add_child(h)
	var btns: Array = []
	for lg in Tr.LANGS:
		var b := Button.new()
		var code: String = lg[0]
		b.text = lg[1]
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(84, 30)
		b.pressed.connect(func():
			Tr.set_lang(code)
			_mark(btns)
			queue_redraw())
		h.add_child(b)
		btns.append(b)
	_mark(btns)


func _mark(btns: Array) -> void:
	for i in btns.size():
		var on: bool = Tr.LANGS[i][0] == Tr.lang
		btns[i].add_theme_color_override("font_color", Color(1, 0.86, 0.45) if on else Color(0.75, 0.78, 0.9))


func _center(c: Control, ofs: Vector2, sz: Vector2) -> void:
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = ofs.x
	c.offset_top = ofs.y
	c.offset_right = ofs.x + sz.x
	c.offset_bottom = ofs.y + sz.y


func _build_menu() -> void:
	var frame = PanelContainer.new()
	_center(frame, Vector2(-150, 10), Vector2(300, 100))
	add_child(frame)
	menu = VBoxContainer.new()
	menu.custom_minimum_size = Vector2(260, 0)
	menu.add_theme_constant_override("separation", 8)
	frame.add_child(menu)
	menu.tree_exiting.connect(func(): frame.queue_free())
	menu.visibility_changed.connect(func(): frame.visible = menu.visible)
	if Game.has_save():
		var b = Button.new()
		b.text = "Fortsetzen"
		b.custom_minimum_size.y = 42
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func():
			if Game.load_game():
				start_game.emit())
		menu.add_child(b)
	var n = Button.new()
	n.text = "Neues Abenteuer"
	n.custom_minimum_size.y = 42
	n.add_theme_font_size_override("font_size", 16)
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
	hl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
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
		pv.draw_rect(Rect2(Vector2.ZERO, pv.size), Color(0.13, 0.18, 0.32, 0.9))
		pv.draw_set_transform(Vector2(75, 104), 0, Vector2(1, 0.4))
		pv.draw_circle(Vector2.ZERO, 22, Color(0, 0, 0, 0.25)))
	left.add_child(pv)
	preview = CharacterView.new()
	preview.position = Vector2(75, 104)
	preview.scale = Vector2(1.2, 1.2)
	pv.clip_contents = true
	pv.add_child(preview)
	_preview()
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Name eingeben"
	name_edit.max_length = 16
	name_edit.text = Tr.t("Held")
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
		sb.border_color = Color(0.88, 0.74, 0.44, 0.7)
		sb.set_border_width_all(1)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		var ii = i
		b.pressed.connect(func():
			hair = ii
			_preview())
		hg.add_child(b)
	# Geschlecht: Figur im Spiel (neue Figuren gibt es zuerst für die Sonnenklinge)
	var sh = HBoxContainer.new()
	left.add_child(sh)
	var grp := ButtonGroup.new()
	for sx in [["f", "Weiblich"], ["m", "Männlich"]]:
		var sb2 = Button.new()
		sb2.text = sx[1]
		sb2.toggle_mode = true
		sb2.button_group = grp
		sb2.button_pressed = sx[0] == sex
		sb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sv: String = sx[0]
		sb2.pressed.connect(func():
			sex = sv
			_preview())
		sh.add_child(sb2)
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
	tip.add_theme_color_override("font_color", Color(0.7, 0.74, 0.88))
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
		hexa.draw_string(f, p + Vector2(-16, 5), order[i].to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 32, 11, Color(0.85, 0.88, 1.0))


func _preview() -> void:
	preview.setup("novice#" + sex, Game.HAIR_COLORS[hair], true, "wp_knife")


func _begin() -> void:
	Audio.ui("ui_learn", -2.0)
	var n = name_edit.text.strip_edges()
	if n == "":
		n = Tr.t("Held")
	Game.new_character(n, hair, stats.duplicate(), sex)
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
	info.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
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
