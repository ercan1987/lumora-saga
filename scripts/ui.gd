extends CanvasLayer
## Komplette Oberfläche im Stil klassischer MMORPG-Fenster.

const REFINE_CHANCE := [100, 100, 100, 100, 60, 45, 30, 20, 12, 6]
var world: World
var root: Control
var theme: Theme
var info: Control
var minimap: Control
var log_box: RichTextLabel
var hotslots: Array = []
var target_banner: PanelContainer
var target_label: Label
var wins = {}
var inv_tab = "use"
var inv_sel = -1
var last_click = {"i": -1, "t": 0.0}
var skill_sel = ""
var shop_items: Array = []
var shop_title = ""
var dialog_cb: Callable
var mini_tex: ImageTexture
var card_mode = -1
var chat_input: LineEdit
var chat_chan := "local"
var chan_btn: Button
var last_whisper := ""
var social_tab := "party"
var ranking: Array = []
const CHAN_NAMES := {"local": "Lokal", "party": "Gruppe", "guild": "Gilde", "all": "Alle"}
var _hot_t = 0.0
var _rotate_hint: PanelContainer


func _ready() -> void:
	layer = 10
	_preload_icons()
	theme = _make_theme()
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)
	_build_info()
	_build_minimap()
	_build_log()
	_build_hotbar()
	_build_menu()
	_build_banner()
	_build_cam_buttons()
	_rotate_hint = PanelContainer.new()
	_rotate_hint.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.1, 0.22, 0.96), Color(0.9, 0.8, 0.4), 8, 2, 16))
	var rl = _lbl("Bitte drehe dein Gerät ins Querformat,\num Lumora Saga zu spielen.", 26, Color(1, 0.9, 0.6))
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_hint.add_child(rl)
	_rotate_hint.visible = false
	root.add_child(_rotate_hint)
	Game.msg.connect(_on_msg)
	Game.changed.connect(_on_changed)


# ---------------------------------------------------------------- Theme
## Moderne JRPG-Palette: helle Hintergründe werden zu tiefem, halbtransparentem Nachtblau
## (bzw. dunkler Variante ihres Farbtons), Ränder werden zu Gold-/Lichtakzenten.
const UI_BG := Color(0.055, 0.07, 0.15, 0.97)
const UI_GOLD := Color(0.88, 0.74, 0.44)


static func _bgc(c: Color) -> Color:
	if c.v < 0.55:
		return c
	if c.s < 0.15:
		return Color(UI_BG.r, UI_BG.g, UI_BG.b, UI_BG.a if c.a > 0.5 else c.a)
	var n = Color.from_hsv(c.h, clamp(c.s * 1.1 + 0.3, 0.0, 0.8), 0.2 + c.s * 0.22, max(c.a, 0.85))
	return n


static func _bdc(c: Color) -> Color:
	if c.a < 0.01:
		return c
	if c.h > 0.55 and c.h < 0.75 and c.v < 0.8:
		return Color(UI_GOLD.r, UI_GOLD.g, UI_GOLD.b, 0.75 * c.a)
	return Color.from_hsv(c.h, min(c.s, 0.6), max(c.v, 0.85), c.a)


static func _tc(c: Color) -> Color:
	## Dunkle Schriftfarben (für helle Panels gedacht) -> helle Varianten mit gleichem Farbton.
	if c.v >= 0.75:
		return c
	return Color.from_hsv(c.h, min(c.s, 0.5), min(0.97, 0.74 + c.v * 0.45), c.a)


func _sb(bg: Color, border: Color, radius: int = 4, bw: int = 1, pad: int = 6) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = _bgc(bg)
	s.border_color = _bdc(border)
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius + 3)
	s.anti_aliasing = true
	if bg.a > 0.8 and radius >= 6:
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = 6
		s.shadow_offset = Vector2(0, 3)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad - 2
	s.content_margin_bottom = pad - 2
	return s


func _make_theme() -> Theme:
	var t = Theme.new()
	t.default_font_size = 13
	var panel = _sb(Color(0.93, 0.95, 0.99, 1.0), Color(0.35, 0.45, 0.7), 6, 2, 10)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	var bn = StyleBoxFlat.new()
	bn.bg_color = Color(0.13, 0.17, 0.32, 0.92)
	bn.border_color = Color(0.42, 0.52, 0.85, 0.55)
	bn.set_border_width_all(1)
	bn.border_width_bottom = 2
	bn.set_corner_radius_all(7)
	bn.anti_aliasing = true
	bn.content_margin_left = 8
	bn.content_margin_right = 8
	bn.content_margin_top = 4
	bn.content_margin_bottom = 4
	var bh = bn.duplicate()
	bh.bg_color = Color(0.2, 0.27, 0.48, 0.96)
	bh.border_color = UI_GOLD
	var bp = bn.duplicate()
	bp.bg_color = Color(0.08, 0.1, 0.2, 0.96)
	bp.border_color = UI_GOLD
	var bd = bn.duplicate()
	bd.bg_color = Color(0.1, 0.11, 0.17, 0.6)
	bd.border_color = Color(0.3, 0.32, 0.4, 0.4)
	t.set_stylebox("normal", "Button", bn)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("disabled", "Button", bd)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(0.93, 0.95, 1.0))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.93, 0.7))
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.86, 0.5))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.52, 0.6))
	t.set_color("font_color", "Label", Color(0.92, 0.94, 1.0))
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.45))
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_color("font_color", "CheckBox", Color(0.92, 0.94, 1.0))
	t.set_color("font_hover_color", "CheckBox", Color(1.0, 0.93, 0.7))
	t.set_color("default_color", "RichTextLabel", Color(0.92, 0.94, 1.0))
	var le = StyleBoxFlat.new()
	le.bg_color = Color(0.03, 0.04, 0.09, 0.75)
	le.border_color = Color(0.42, 0.52, 0.85, 0.5)
	le.set_border_width_all(1)
	le.set_corner_radius_all(7)
	le.content_margin_left = 8
	le.content_margin_right = 8
	le.content_margin_top = 4
	le.content_margin_bottom = 4
	t.set_stylebox("normal", "LineEdit", le)
	var lf = le.duplicate()
	lf.border_color = UI_GOLD
	t.set_stylebox("focus", "LineEdit", lf)
	t.set_color("font_color", "LineEdit", Color(0.95, 0.96, 1.0))
	t.set_color("font_placeholder_color", "LineEdit", Color(0.6, 0.64, 0.78, 0.7))
	t.set_color("caret_color", "LineEdit", UI_GOLD)
	var pbg = StyleBoxFlat.new()
	pbg.bg_color = Color(0.03, 0.04, 0.09, 0.8)
	pbg.set_corner_radius_all(4)
	var pfg = StyleBoxFlat.new()
	pfg.bg_color = Color(0.4, 0.75, 1.0)
	pfg.set_corner_radius_all(4)
	t.set_stylebox("background", "ProgressBar", pbg)
	t.set_stylebox("fill", "ProgressBar", pfg)
	t.set_color("font_color", "ProgressBar", Color.WHITE)
	var sl = StyleBoxFlat.new()
	sl.bg_color = Color(0.03, 0.04, 0.09, 0.8)
	sl.set_corner_radius_all(3)
	sl.content_margin_top = 3
	sl.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", sl)
	var ga = StyleBoxFlat.new()
	ga.bg_color = UI_GOLD
	ga.set_corner_radius_all(3)
	ga.content_margin_top = 3
	ga.content_margin_bottom = 3
	t.set_stylebox("grabber_area", "HSlider", ga)
	t.set_stylebox("grabber_area_highlight", "HSlider", ga)
	var sg = StyleBoxFlat.new()
	sg.bg_color = Color(0.4, 0.5, 0.8, 0.6)
	sg.set_corner_radius_all(4)
	sg.content_margin_left = 4
	sg.content_margin_right = 4
	t.set_stylebox("grabber", "VScrollBar", sg)
	var sgh = sg.duplicate()
	sgh.bg_color = UI_GOLD
	t.set_stylebox("grabber_highlight", "VScrollBar", sgh)
	t.set_stylebox("grabber_pressed", "VScrollBar", sgh)
	var ss = StyleBoxFlat.new()
	ss.bg_color = Color(0, 0, 0, 0.25)
	ss.set_corner_radius_all(4)
	ss.content_margin_left = 4
	ss.content_margin_right = 4
	t.set_stylebox("scroll", "VScrollBar", ss)
	var ps = StyleBoxFlat.new()
	ps.bg_color = Color(0.05, 0.07, 0.15, 0.96)
	ps.border_color = UI_GOLD
	ps.set_border_width_all(1)
	ps.set_corner_radius_all(8)
	ps.content_margin_left = 10
	ps.content_margin_right = 10
	ps.content_margin_top = 6
	ps.content_margin_bottom = 6
	t.set_stylebox("panel", "TooltipPanel", ps)
	t.set_color("font_color", "TooltipLabel", Color(0.95, 0.96, 1.0))
	return t


func _anchor(c: Control, preset: int, ofs: Vector2, sz: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = ofs.x
	c.offset_top = ofs.y
	c.offset_right = ofs.x + sz.x
	c.offset_bottom = ofs.y + sz.y


func _lbl(text: String, size: int = 13, col: Color = Color(0.92, 0.94, 1.0)) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", _tc(col))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _btn(text: String, cb: Callable, minw: int = 0) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if minw > 0:
		b.custom_minimum_size.x = minw
	b.pressed.connect(func(): Audio.ui("ui_click", -6.0))
	b.pressed.connect(cb)
	return b


var _icons = {}


func _icon(id: String) -> Texture2D:
	var name: String = DB.item(id).icon
	if not _icons.has(name):
		_icons[name] = load("res://assets/icons/%s.png" % name)
	return _icons[name]


func _preload_icons() -> void:
	for id in DB.ITEMS:
		_icon(id)
	_icon("card_gelblob")


# ---------------------------------------------------------------- Fenster
class Win extends PanelContainer:
	var body: VBoxContainer
	var title_lbl: Label
	var dragging = false
	var ui

	func _init(t: String, u, closable: bool = true) -> void:
		ui = u
		var v = VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		add_child(v)
		var bar = PanelContainer.new()
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.22, 0.42, 0.95)
		sb.border_color = Color(0.88, 0.74, 0.44, 0.6)
		sb.border_width_bottom = 1
		sb.set_corner_radius_all(7)
		sb.content_margin_left = 8
		sb.content_margin_right = 4
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		bar.add_theme_stylebox_override("panel", sb)
		v.add_child(bar)
		var h = HBoxContainer.new()
		bar.add_child(h)
		title_lbl = Label.new()
		title_lbl.text = t
		title_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62))
		title_lbl.add_theme_font_size_override("font_size", 14)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(title_lbl)
		if closable:
			var x = Button.new()
			x.text = "×"
			x.focus_mode = Control.FOCUS_NONE
			x.custom_minimum_size = Vector2(26, 22)
			x.pressed.connect(func():
				visible = false
				Audio.ui("ui_close", -6.0))
			h.add_child(x)
		bar.gui_input.connect(_drag)
		body = VBoxContainer.new()
		body.add_theme_constant_override("separation", 4)
		v.add_child(body)

	func _drag(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			dragging = ev.pressed
		elif ev is InputEventMouseMotion and dragging:
			position += ev.relative
			var vs = get_viewport().get_visible_rect().size
			position.x = clamp(position.x, -size.x + 60, vs.x - 60)
			position.y = clamp(position.y, 0, vs.y - 30)

	func clear() -> void:
		for c in body.get_children():
			body.remove_child(c)
			c.queue_free()


func _win(key: String, title: String, pos: Vector2, closable: bool = true) -> Win:
	if wins.has(key):
		return wins[key]
	var w = Win.new(title, self, closable)
	w.position = pos
	w.visible = false
	root.add_child(w)
	wins[key] = w
	return w


func toggle(key: String) -> void:
	var builders = {"status": _open_status, "inv": _open_inv, "equip": _open_equip, "skills": _open_skills, "menu": _open_menu, "social": _open_social, "pet": _open_pet}
	if wins.has(key) and wins[key].visible:
		wins[key].visible = false
		Audio.ui("ui_close", -6.0)
		return
	Audio.ui("ui_open", -6.0)
	builders[key].call()


func _show(w: Win) -> void:
	# Immer nur ein Fenster gleichzeitig: keine überlappenden, unlesbaren Fenster mehr
	for k in wins:
		if wins[k] != w and wins[k].visible and k != "death":
			wins[k].visible = false
	w.visible = true
	w.reset_size()
	w.move_to_front()
	await get_tree().process_frame
	var vs = root.get_viewport_rect().size
	w.position.x = clamp(w.position.x, 0, max(0, vs.x - w.size.x))
	w.position.y = clamp(w.position.y, 0, max(0, vs.y - w.size.y))


func any_window_open() -> bool:
	for k in wins:
		if wins[k].visible:
			return true
	return false


# ---------------------------------------------------------------- Info-Fenster (oben links)
func _build_info() -> void:
	info = Control.new()
	info.position = Vector2(6, 6)
	info.size = Vector2(236, 112)
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	info.draw.connect(_draw_info)
	root.add_child(info)


func _draw_info() -> void:
	var P = Game.P
	var D = Game.D
	if P.is_empty() or D.is_empty():
		return
	var f = ThemeDB.fallback_font
	info.draw_style_box(_sb(Color(0.93, 0.95, 0.99, 0.93), Color(0.35, 0.45, 0.7), 6, 2), Rect2(Vector2.ZERO, info.size))
	info.draw_rect(Rect2(8, 21, info.size.x - 16, 1), Color(0.88, 0.74, 0.44, 0.5))
	info.draw_string(f, Vector2(9, 16), P.name, HORIZONTAL_ALIGNMENT_LEFT, 130, 13, Color(1.0, 0.9, 0.62))
	info.draw_string(f, Vector2(9, 16), Game.job().name, HORIZONTAL_ALIGNMENT_RIGHT, info.size.x - 18, 12, Color(0.7, 0.8, 1.0))
	var y = 26.0
	_bar(f, y, "HP", int(P.hp), int(D.maxhp), Color(0.3, 0.8, 0.35) if float(P.hp) / D.maxhp > 0.25 else Color(0.9, 0.3, 0.3))
	y += 17
	_bar(f, y, "SP", int(P.sp), int(D.maxsp), Color(0.35, 0.55, 0.95))
	y += 19
	var bn = Game.base_need()
	var bp = 1.0 if bn == 0 else float(P.bexp) / bn
	info.draw_string(f, Vector2(8, y + 10), "Base Lv %d" % P.blv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _tc(Color(0.15, 0.17, 0.3)))
	_thin(Vector2(78, y + 3), 150, bp, Color(0.95, 0.75, 0.25))
	info.draw_string(f, Vector2(196, y + 10), "%.1f%%" % (bp * 100), HORIZONTAL_ALIGNMENT_RIGHT, 32, 10, _tc(Color(0.3, 0.3, 0.4)))
	y += 15
	var jn = Game.job_need()
	var jp = 1.0 if int(P.jlv) >= int(Game.job().job_max) else float(P.jexp) / max(1, jn)
	info.draw_string(f, Vector2(8, y + 10), "Job Lv %d" % P.jlv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _tc(Color(0.15, 0.17, 0.3)))
	_thin(Vector2(78, y + 3), 150, jp, Color(0.95, 0.55, 0.3))
	info.draw_string(f, Vector2(196, y + 10), "%.1f%%" % (jp * 100), HORIZONTAL_ALIGNMENT_RIGHT, 32, 10, _tc(Color(0.3, 0.3, 0.4)))
	y += 17
	var wr = Game.weight_ratio()
	var wc = Color(0.75, 0.8, 0.95) if wr < 0.5 else (Color(1.0, 0.7, 0.3) if wr < 0.9 else Color(1.0, 0.4, 0.35))
	info.draw_string(f, Vector2(8, y + 10), "Gewicht %d/%d" % [D.weight, D.maxweight], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, wc)
	info.draw_string(f, Vector2(130, y + 10), "%s Gold" % _fmt(int(P.gold)), HORIZONTAL_ALIGNMENT_RIGHT, 100, 11, _tc(Color(0.55, 0.42, 0.05)))


func _bar(f: Font, y: float, name: String, v: int, mx: int, col: Color) -> void:
	info.draw_string(f, Vector2(8, y + 11), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _tc(Color(0.15, 0.17, 0.3)))
	var r = Rect2(30, y + 1, 198, 13)
	info.draw_rect(r, Color(0.02, 0.03, 0.07, 0.85))
	info.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2) * clamp(float(v) / max(1, mx), 0, 1), r.size.y - 2)), col)
	info.draw_string(f, Vector2(30, y + 12), "%d / %d" % [v, mx], HORIZONTAL_ALIGNMENT_CENTER, 198, 11, Color.WHITE)


func _thin(p: Vector2, w: float, pct: float, col: Color) -> void:
	info.draw_rect(Rect2(p, Vector2(w * 0.78, 7)), Color(0.02, 0.03, 0.07, 0.85))
	info.draw_rect(Rect2(p + Vector2(1, 1), Vector2((w * 0.78 - 2) * clamp(pct, 0, 1), 5)), col)


static func _fmt(n: int) -> String:
	var s = str(n)
	var out = ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


# ---------------------------------------------------------------- Minimap
func _build_minimap() -> void:
	minimap = Control.new()
	_anchor(minimap, Control.PRESET_TOP_RIGHT, Vector2(-156, 6), Vector2(150, 130))
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.draw.connect(_draw_minimap)
	root.add_child(minimap)


func _build_cam_buttons() -> void:
	var h = HBoxContainer.new()
	_anchor(h, Control.PRESET_TOP_RIGHT, Vector2(-156, 140), Vector2(150, 30))
	h.add_theme_constant_override("separation", 2)
	root.add_child(h)
	for e in [["<", func(): world.view3d.rotate_cam(-45)], [">", func(): world.view3d.rotate_cam(45)], ["+", func(): world.view3d.zoom_cam(0.85)], ["-", func(): world.view3d.zoom_cam(1.15)], ["R", func(): world.view3d.reset_cam()]]:
		var b = _btn(e[0], e[1])
		b.custom_minimum_size = Vector2(28, 26)
		b.tooltip_text = "Kamera (rechte Maustaste ziehen: drehen, Mausrad: zoomen)"
		h.add_child(b)


func on_map_loaded() -> void:
	if world.quests.tracker == null:
		world.quests.build_tracker()
	world.quests.refresh_tracker()
	mini_tex = ImageTexture.create_from_image(world.gen.minimap_image())
	minimap.queue_redraw()


func _draw_minimap() -> void:
	if world == null or world.gen == null or mini_tex == null:
		return
	var f = ThemeDB.fallback_font
	var r = Rect2(0, 18, 150, 112)
	minimap.draw_style_box(_sb(Color(0.93, 0.95, 0.99, 0.9), Color(0.35, 0.45, 0.7), 6, 2), Rect2(0, 0, 150, 130))
	minimap.draw_string(f, Vector2(0, 14), DB.MAPS[world.map_id].name, HORIZONTAL_ALIGNMENT_CENTER, 150, 12, _tc(Color(0.15, 0.2, 0.4)))
	var g = world.gen
	var sc: float = min((r.size.x - 8) / g.w, (r.size.y - 8) / g.h)
	var off = r.position + (r.size - Vector2(g.w, g.h) * sc) / 2
	minimap.draw_texture_rect(mini_tex, Rect2(off, Vector2(g.w, g.h) * sc), false)
	for p in world.portals:
		minimap.draw_circle(off + Vector2(p.tx + 0.5, p.ty + 0.5) * sc, 3, Color(1, 0.4, 0.7))
	for n in world.npcs:
		minimap.draw_circle(off + n.position / 32.0 * sc, 2.5, Color(0.2, 0.9, 0.4))
	for m in world.mobs:
		if m.d.get("mvp", false) and not m.dead:
			minimap.draw_circle(off + m.position / 32.0 * sc, 3.5, Color(1, 0.6, 0.1))
	for rp in world.mp.remotes.values():
		if is_instance_valid(rp):
			minimap.draw_circle(off + rp.position / 32.0 * sc, 3.0, Color(0.3, 1, 0.5) if rp.in_party else Color(0.4, 0.7, 1))
	if world.player:
		var pp: Vector2 = off + world.player.position / 32.0 * sc
		minimap.draw_circle(pp, 3.5, Color(1, 1, 1))
		minimap.draw_circle(pp, 2.5, Color(0.95, 0.15, 0.15))


var target_box: PanelContainer
var target_lbl: Label
var target_sub: Label
var target_bar: ColorRect


func _update_target_box() -> void:
	## Zielanzeige oben: Name, Level, Element mit Stufe, Rasse, Größe und HP – wichtig für Elementwahl wie in RO
	if target_box == null:
		target_box = PanelContainer.new()
		target_box.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.1, 0.82), Color(0.55, 0.45, 0.25), 6, 1, 6))
		target_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v = VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		target_box.add_child(v)
		target_lbl = _lbl("", 13, Color(1, 0.92, 0.7))
		target_sub = _lbl("", 11, Color(0.75, 0.8, 0.95))
		var bg = ColorRect.new()
		bg.color = Color(0.16, 0.06, 0.06)
		bg.custom_minimum_size = Vector2(200, 6)
		target_bar = ColorRect.new()
		target_bar.color = Color(0.9, 0.28, 0.25)
		target_bar.size = Vector2(200, 6)
		bg.add_child(target_bar)
		for c in [target_lbl, target_sub, bg]:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(c)
		root.add_child(target_box)
	var t = world.player.target if world and world.player else null
	if t == null or not is_instance_valid(t) or not (t is Monster) or t.dead:
		target_box.visible = false
		return
	var d: Dictionary = t.d
	target_box.visible = true
	target_lbl.text = "%s  Lv %d%s" % [d.name, d.lv, "  ★ MVP" if d.get("mvp", false) else ""]
	var ee: Array = world.mob_element(t)
	target_sub.text = "%s · %s · %s" % [DB.elem_name(ee[0], ee[1]), DB.RACES.get(d.race, d.race), DB.SIZES[d.size]]
	target_sub.add_theme_color_override("font_color", DB.ELEMENT_COLORS[ee[0]].lerp(Color.WHITE, 0.35))
	target_bar.size = Vector2(200.0 * clamp(float(t.hp) / max(1.0, float(d.hp)), 0.0, 1.0), 6)
	target_box.reset_size()
	target_box.position = Vector2((root.size.x - target_box.size.x) / 2.0, 8)


func _process(_d: float) -> void:
	if root.size != root.get_viewport_rect().size:
		root.size = root.get_viewport_rect().size
	_update_target_box()
	if minimap:
		minimap.queue_redraw()
	var vs = root.size
	_rotate_hint.visible = vs.y > vs.x * 1.15
	if _rotate_hint.visible:
		_rotate_hint.position = (vs - _rotate_hint.size) / 2
		_rotate_hint.move_to_front()
	_hot_t += _d
	if _hot_t > 0.25:
		_hot_t = 0.0
		_redraw_hot()


# ---------------------------------------------------------------- Chat-Log
func _build_log() -> void:
	var p = PanelContainer.new()
	var sb = _sb(Color(0.05, 0.07, 0.15, 0.55), Color(0.3, 0.35, 0.55, 0.6), 6, 1, 6)
	p.add_theme_stylebox_override("panel", sb)
	_anchor(p, Control.PRESET_BOTTOM_LEFT, Vector2(6, -158), Vector2(340, 120))
	p.custom_minimum_size = Vector2(340, 120)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	log_box = RichTextLabel.new()
	log_box.scroll_following = true
	log_box.bbcode_enabled = true
	log_box.add_theme_font_size_override("normal_font_size", 12)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(log_box)
	var row = HBoxContainer.new()
	_anchor(row, Control.PRESET_BOTTOM_LEFT, Vector2(6, -34), Vector2(340, 30))
	root.add_child(row)
	chan_btn = _btn("Lokal", func(): _cycle_chan(), 64)
	row.add_child(chan_btn)
	chat_input = LineEdit.new()
	chat_input.placeholder_text = "Nachricht (Enter) · /w Name · /p · /g · /a"
	chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_input.max_length = 120
	chat_input.add_theme_font_size_override("font_size", 12)
	chat_input.text_submitted.connect(_chat_submit)
	row.add_child(chat_input)


func _on_msg(text: String, col: Color) -> void:
	log_box.append_text("[color=#%s]%s[/color]\n" % [col.to_html(false), text])
	if log_box.get_line_count() > 80:
		log_box.remove_paragraph(0)


# ---------------------------------------------------------------- Hotbar
class HotSlot extends Control:
	var i = 0
	var ui
	var press_t = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(42, 42)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = "Taste %d · Rechtsklick/gedrückt halten: leeren" % (i + 1)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			if ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
				Game.P.hotbar[i] = null
				queue_redraw()
			elif ev.button_index == MOUSE_BUTTON_LEFT:
				if ev.pressed:
					press_t = Time.get_ticks_msec() / 1000.0
				else:
					if Time.get_ticks_msec() / 1000.0 - press_t > 0.7:
						Game.P.hotbar[i] = null
						Audio.ui("ui_close", -8.0)
						queue_redraw()
					else:
						if Game.P.hotbar[i] == null:
							Audio.ui("hotbar_empty", -6.0)
						ui.world.use_hotbar(i)
			accept_event()

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("t") and data.has("id")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		var hb: Array = Game.P.hotbar
		for k in hb.size():
			if hb[k] != null and hb[k].t == data.t and hb[k].id == data.id:
				hb[k] = null
		hb[i] = {"t": data.t, "id": data.id}
		Audio.ui("ui_click", -6.0)
		ui._redraw_hot()

	func _get_drag_data(_at: Vector2) -> Variant:
		var e = Game.P.hotbar[i]
		if e == null:
			return null
		Game.P.hotbar[i] = null
		queue_redraw()
		var pv = TextureRect.new()
		pv.texture = ui.skill_icon(e.id) if e.t == "skill" else ui._icon(e.id)
		pv.custom_minimum_size = Vector2(32, 32)
		pv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_drag_preview(pv)
		return e

	func _draw() -> void:
		var r = Rect2(Vector2.ZERO, size)
		draw_style_box(ui._sb(Color(0.9, 0.93, 0.99, 0.92), Color(0.35, 0.45, 0.7), 5, 2), r)
		var e = Game.P.hotbar[i] if not Game.P.is_empty() else null
		var f = ThemeDB.fallback_font
		if e != null:
			if e.t == "item":
				var tex: Texture2D = ui._icon(e.id)
				draw_texture_rect(tex, Rect2(5, 4, 32, 32), false)
				var n = Game.count_item(e.id)
				draw_string(f, Vector2(2, 39), str(n), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 5, 11, Color(1, 1, 1) if n > 0 else Color(1, 0.4, 0.35))
			else:
				ui.draw_skill_badge(self, e.id, Rect2(5, 5, 32, 30))
				if ui.world and ui.world.player and ui.world.player.skill_delay > 0:
					draw_rect(Rect2(3, 3, size.x - 6, size.y - 6), Color(0, 0, 0, 0.35))
		draw_string(f, Vector2(4, 13), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ui._tc(Color(0.3, 0.35, 0.6)))


func draw_skill_badge(c: CanvasItem, id: String, r: Rect2) -> void:
	var ic = skill_icon(id)
	if ic:
		c.draw_texture_rect(ic, Rect2(r.position + (r.size - Vector2(32, 32)) / 2, Vector2(32, 32)), false)
		return
	var s: Dictionary = DB.SKILLS[id]
	var col = Color(0.55, 0.6, 0.75)
	match s.type:
		"melee", "ranged", "aoe_target", "aoe_self": col = Color(0.85, 0.45, 0.3)
		"bolt", "magic", "magic_aoe": col = DB.ELEMENT_COLORS[s.get("element", 0)].darkened(0.25)
		"heal": col = Color(0.4, 0.8, 0.45)
		"buff": col = Color(0.9, 0.75, 0.3)
		"passive": col = Color(0.55, 0.55, 0.65)
		"special": col = Color(0.6, 0.45, 0.8)
	c.draw_rect(r, col)
	c.draw_rect(r, Color(0.1, 0.1, 0.2), false, 1.5)
	var words: PackedStringArray = s.name.split(" ")
	var ab = ""
	for w in words:
		if w.length() > 0 and ab.length() < 2:
			ab += w.substr(0, 1)
	if ab.length() < 2:
		ab = s.name.substr(0, 2)
	var f = ThemeDB.fallback_font
	c.draw_string(f, r.position + Vector2(0, r.size.y / 2 + 6), ab, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, Color.WHITE)


func _build_hotbar() -> void:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	_anchor(h, Control.PRESET_CENTER_BOTTOM, Vector2(-95, -50), Vector2(402, 44))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(h)
	for i in 9:
		var s = HotSlot.new()
		s.i = i
		s.ui = self
		h.add_child(s)
		hotslots.append(s)


func assign_hotbar(entry: Dictionary) -> void:
	var hb: Array = Game.P.hotbar
	for i in hb.size():
		if hb[i] != null and hb[i].t == entry.t and hb[i].id == entry.id:
			Game.msg.emit("Liegt bereits auf Taste %d." % (i + 1), Color(0.8, 0.8, 0.9))
			return
	var slot = hb.find(null)
	if slot < 0:
		slot = 8
	hb[slot] = entry
	Game.msg.emit("Auf Taste %d gelegt." % (slot + 1), Color(0.8, 0.9, 1))
	_redraw_hot()


func _redraw_hot() -> void:
	for s in hotslots:
		s.queue_redraw()


# ---------------------------------------------------------------- Menüleiste
func _build_menu() -> void:
	var v = VBoxContainer.new()
	_anchor(v, Control.PRESET_BOTTOM_RIGHT, Vector2(-96, -310), Vector2(90, 304))
	v.add_theme_constant_override("separation", 3)
	root.add_child(v)
	for e in [["Status (C)", "status"], ["Items (I)", "inv"], ["Ausrüst. (E)", "equip"], ["Skills (K)", "skills"], ["Sozial (G)", "social"], ["Haustier (J)", "pet"]]:
		var key: String = e[1]
		var b = _btn(e[0], func(): toggle(key), 90)
		b.custom_minimum_size.y = 34
		v.add_child(b)
	var sit = _btn("Sitzen (X)", func(): world.player.toggle_sit(), 90)
	sit.custom_minimum_size.y = 34
	v.add_child(sit)
	var m = _btn("Menü", func(): toggle("menu"), 90)
	m.custom_minimum_size.y = 34
	v.add_child(m)


func _build_banner() -> void:
	target_banner = PanelContainer.new()
	_anchor(target_banner, Control.PRESET_CENTER_TOP, Vector2(-150, 8), Vector2(300, 34))
	target_banner.custom_minimum_size = Vector2(300, 0)
	target_banner.add_theme_stylebox_override("panel", _sb(Color(1, 0.95, 0.75, 0.95), Color(0.8, 0.6, 0.2), 6, 2))
	var h = HBoxContainer.new()
	target_banner.add_child(h)
	target_label = _lbl("", 13, Color(0.4, 0.25, 0.05))
	target_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(target_label)
	h.add_child(_btn("Abbrechen", func(): world.cancel_targeting()))
	target_banner.visible = false
	root.add_child(target_banner)


func set_targeting(name: String) -> void:
	target_banner.visible = name != ""
	target_label.text = "Ziel wählen: %s" % name


# ---------------------------------------------------------------- Aktualisieren
func _on_changed() -> void:
	info.queue_redraw()
	_redraw_hot()
	if wins.has("status") and wins.status.visible:
		_open_status()
	if wins.has("inv") and wins.inv.visible:
		_open_inv()
	if wins.has("equip") and wins.equip.visible:
		_open_equip()
	if wins.has("skills") and wins.skills.visible:
		_open_skills()
	if wins.has("pet") and wins.pet.visible:
		_open_pet()


var _refresh_lock = false


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if get_viewport().gui_get_focus_owner() is LineEdit:
			return
		if ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			chat_input.grab_focus()
			get_viewport().set_input_as_handled()
			return
		match ev.keycode:
			KEY_G, KEY_O: toggle("social")
			KEY_C, KEY_A: toggle("status")
			KEY_I: toggle("inv")
			KEY_E, KEY_Q: toggle("equip")
			KEY_K, KEY_S: toggle("skills")
			KEY_J: toggle("pet")
			KEY_L:
				if wins.has("quests") and wins.quests.visible:
					wins.quests.visible = false
				else:
					world.quests.open_log()
			KEY_W:
				if wins.has("cart") and wins.cart.visible:
					wins.cart.visible = false
				else:
					world.trade.open_cart()
			KEY_ESCAPE:
				for k in wins:
					if wins[k].visible and k != "death":
						wins[k].visible = false


# ---------------------------------------------------------------- Status
func _open_status() -> void:
	var w = _win("status", "Status", Vector2(250, 60))
	w.clear()
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	w.body.add_child(h)
	var g = GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	h.add_child(g)
	var D = Game.D
	var tips := {
		"str": "STR – Stärke\nNahkampf-ATK +1 pro Punkt (Bonus alle 10 Punkte)\nTragkraft +30",
		"agi": "AGI – Beweglichkeit\nFLEE +1 pro Punkt, Angriffstempo (ASPD) steigt",
		"vit": "VIT – Vitalität\nMax. HP +1%, weiche DEF, HP-Regeneration\nWiderstand gegen Gift und Betäubung",
		"int": "INT – Intelligenz\nMATK (Bonus alle 5/7 Punkte), Max. SP +1%\nSP-Regeneration, weiche MDEF",
		"dex": "DEX – Geschick\nHIT +1, Fernkampf-ATK, weniger Streuung beim Schaden\nZauberzeit −1/150 pro Punkt, leichtes ASPD-Plus",
		"luk": "LUK – Glück\nKrit +0,3, perfektes Ausweichen +0,1\nkleiner ATK/HIT-Bonus und Statuswiderstand",
	}
	for k in ["str", "agi", "vit", "int", "dex", "luk"]:
		var kl = _lbl(k.to_upper(), 13, Color(0.2, 0.25, 0.5))
		kl.tooltip_text = tips[k]
		kl.mouse_filter = Control.MOUSE_FILTER_STOP
		g.add_child(kl)
		var bonus = int(D.bonus.get(k, 0))
		g.add_child(_lbl("%d%s" % [Game.P.stats[k], (" + %d" % bonus) if bonus != 0 else ""]))
		var cost = Game.stat_cost(int(Game.P.stats[k]))
		var kk: String = k
		var b = _btn("+", func():
			if Game.raise_stat(kk):
				Audio.ui("ui_learn", -4.0, 0.9 + randf() * 0.2))
		b.disabled = int(Game.P.spoints) < cost or int(Game.P.stats[k]) >= 99
		b.custom_minimum_size = Vector2(30, 28)
		g.add_child(b)
		g.add_child(_lbl(str(cost), 11, Color(0.45, 0.45, 0.55)))
	var g2 = GridContainer.new()
	g2.columns = 2
	g2.add_theme_constant_override("h_separation", 10)
	h.add_child(g2)
	var rows = [
		["ATK", "%d + %d" % [D.satk, D.watk + D.mastery + int(D.bonus_atk_buff)]],
		["MATK", "%d ~ %d" % [D.matk_min, D.matk_max]],
		["HIT", str(D.hit)],
		["FLEE", "%d + %d" % [D.flee, D.pdodge]],
		["KRIT", "%.1f" % D.crit],
		["DEF", "%d + %d" % [D.def, D.vdef]],
		["MDEF", "%d + %d" % [D.mdef, D.smdef]],
		["ASPD", "%d" % int(D.aspd)],
		["Waffe", DB.WEAPON_NAMES[D.wtype]],
	]
	var tips2 := {"ATK": "Status-ATK + Waffen-ATK (inkl. Verfeinerung und Meisterschaft)", "MATK": "Magieschaden-Spanne aus INT und Ausrüstung",
		"HIT": "Trefferwert: Basis-Level + DEX. Trefferchance = 80% + HIT − Gegner-FLEE",
		"FLEE": "Ausweichen: Basis-Level + AGI, dahinter perfektes Ausweichen (LUK). Ab 3 Angreifern sinkt FLEE um 10% je weiterem Gegner",
		"KRIT": "Krit-Chance in %. Kritische Treffer ignorieren DEF und FLEE (+40% Schaden). Gegner-LUK senkt sie",
		"DEF": "harte DEF (Ausrüstung, % Reduktion) + weiche DEF (VIT, feste Reduktion)", "MDEF": "harte MDEF (Ausrüstung) + weiche MDEF (INT)",
		"ASPD": "Angriffsgeschwindigkeit (max. 190) – abhängig von Beruf, Waffe, AGI und DEX"}
	for r in rows:
		var rl = _lbl(r[0], 13, Color(0.2, 0.25, 0.5))
		if tips2.has(r[0]):
			rl.tooltip_text = tips2[r[0]]
			rl.mouse_filter = Control.MOUSE_FILTER_STOP
		g2.add_child(rl)
		g2.add_child(_lbl(r[1]))
	w.body.add_child(_lbl("Statuspunkte: %d" % Game.P.spoints, 14, Color(0.6, 0.3, 0.05)))
	if not w.visible:
		_show(w)


# ---------------------------------------------------------------- Inventar
func _inv_filter(e: Dictionary) -> bool:
	var t: String = DB.item(e.id).type
	match inv_tab:
		"use": return t in ["use", "egg"]
		"equip": return t in ["weapon", "armor", "ammo"]
		_: return t in ["etc", "card"]


func _open_inv() -> void:
	var w = _win("inv", "Inventar", Vector2(500, 50))
	w.clear()
	var tabs = HBoxContainer.new()
	w.body.add_child(tabs)
	for t in [["Verbrauch", "use"], ["Ausrüstung", "equip"], ["Sonstiges", "etc"]]:
		var tt: String = t[1]
		var b = _btn(t[0], func():
			inv_tab = tt
			inv_sel = -1
			card_mode = -1
			_open_inv())
		if inv_tab == tt:
			b.add_theme_stylebox_override("normal", _sb(Color(0.65, 0.75, 0.95), Color(0.3, 0.4, 0.75), 4, 1, 6))
		tabs.add_child(b)
	var sc = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(312, 190)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w.body.add_child(sc)
	var g = GridContainer.new()
	g.columns = 7
	sc.add_child(g)
	var inv: Array = Game.P.inv
	if inv_sel >= inv.size():
		inv_sel = -1
	for i in inv.size():
		var e: Dictionary = inv[i]
		if not _inv_filter(e):
			continue
		var b = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.icon = _icon(e.id)
		b.custom_minimum_size = Vector2(42, 42)
		b.expand_icon = true
		b.tooltip_text = Game.item_label(e) + "\n" + DB.item_desc(e.id)
		if int(e.n) > 1:
			var l = _lbl(str(e.n), 11, Color(1, 1, 1))
			l.position = Vector2(2, 28)
			b.add_child(l)
		if i == inv_sel:
			b.add_theme_stylebox_override("normal", _sb(Color(1, 0.92, 0.65), Color(0.85, 0.6, 0.2), 4, 2, 2))
		var ii = i
		b.pressed.connect(func(): _inv_click(ii))
		g.add_child(b)
	# Details
	if inv_sel >= 0:
		var e: Dictionary = inv[inv_sel]
		var it = DB.item(e.id)
		w.body.add_child(_lbl(Game.item_label(e), 14, Color(0.15, 0.2, 0.5)))
		var dl = _lbl(DB.item_desc(e.id), 12)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size.x = 300
		w.body.add_child(dl)
		if e.has("cards") and e.cards.size() > 0:
			var cn: Array = []
			for c in e.cards:
				cn.append(DB.item(c).name)
			w.body.add_child(_lbl("Karten: " + ", ".join(cn), 12, Color(0.45, 0.3, 0.7)))
		var act = HBoxContainer.new()
		w.body.add_child(act)
		if it.type == "ammo":
			act.add_child(_btn("Als Munition", func():
				world.use_item(inv_sel)
				_open_inv()))
		if it.type == "egg":
			act.add_child(_btn("Ausbrüten", func():
				world.use_item(inv_sel)
				inv_sel = -1
				_open_inv()))
		if it.type == "use":
			act.add_child(_btn("Benutzen", func(): world.use_item(inv_sel)))
			act.add_child(_btn("Auf Leiste", func(): assign_hotbar({"t": "item", "id": e.id})))
		elif it.type in ["weapon", "armor"]:
			act.add_child(_btn("Ausrüsten", func():
				world.use_item(inv_sel)
				inv_sel = -1
				_open_inv()))
		elif it.type == "card":
			act.add_child(_btn("Einsetzen", func():
				card_mode = inv_sel
				_card_targets()))
		act.add_child(_btn("Wegwerfen", func():
			var n: int = int(e.n)
			Game.remove_index(inv_sel, n)
			Game.msg.emit("%s x%d weggeworfen." % [it.name, n], Color(0.7, 0.7, 0.75))
			inv_sel = -1
			_open_inv()))
	w.body.add_child(_lbl("Gewicht %d / %d   ·   %s Gold" % [Game.D.weight, Game.D.maxweight, _fmt(int(Game.P.gold))], 12, Color(0.35, 0.35, 0.45)))
	if not w.visible:
		_show(w)
	else:
		w.reset_size()


func _inv_click(i: int) -> void:
	var t = Time.get_ticks_msec() / 1000.0
	if last_click.i == i and t - last_click.t < 0.4:
		var it = DB.item(Game.P.inv[i].id)
		if it.type in ["use", "weapon", "armor", "egg", "ammo"]:
			world.use_item(i)
			inv_sel = -1
			last_click.i = -1
			_open_inv()
			return
	last_click = {"i": i, "t": t}
	inv_sel = i
	_open_inv()


func _card_targets() -> void:
	var card: Dictionary = Game.P.inv[card_mode]
	var ci = DB.item(card.id)
	var opts: Array = []
	var idxs: Array = []
	for i in Game.P.inv.size():
		var e: Dictionary = Game.P.inv[i]
		var it = DB.item(e.id)
		if not (it.type in ["weapon", "armor"]):
			continue
		var sl: String = "weapon" if it.type == "weapon" else it.slot
		if sl == ci.slot and e.cards.size() < int(it.get("slots", 0)):
			opts.append(Game.item_label(e))
			idxs.append(i)
	if opts.is_empty():
		dialog(ci.name, "Kein passendes Item mit freiem Slot im Inventar.\nPlatz: %s. Ausgerüstete Items zuerst ablegen." % ("Accessoire" if ci.slot == "acc" else DB.SLOT_NAMES[ci.slot]), [], func(_k): close_dialog())
		return
	opts.append("Abbrechen")
	dialog(ci.name, "In welches Item einsetzen? (Endgültig!)", opts, func(k):
		close_dialog()
		if k >= 0 and k < idxs.size():
			Game.compound_card(card_mode, idxs[k])
		card_mode = -1
		inv_sel = -1
		_open_inv())


# ---------------------------------------------------------------- Ausrüstung
func _open_equip() -> void:
	var w = _win("equip", "Ausrüstung", Vector2(250, 260))
	w.clear()
	var g = GridContainer.new()
	g.columns = 2
	w.body.add_child(g)
	for slot in DB.EQUIP_SLOTS:
		g.add_child(_lbl(DB.SLOT_NAMES[slot], 12, _tc(Color(0.3, 0.35, 0.6))))
		var e = Game.P.equip.get(slot)
		var sl: String = slot
		var b = _btn(Game.item_label(e) if e != null else "—", func(): Game.unequip(sl), 200)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if e != null:
			b.icon = _icon(e.id)
			var tip = DB.item_desc(e.id)
			if e.get("cards", []).size() > 0:
				var cn: Array = []
				for c in e.cards:
					cn.append(DB.item(c).name)
				tip += "\nKarten: " + ", ".join(cn)
			b.tooltip_text = tip + "\n(Antippen zum Ablegen)"
		else:
			b.disabled = true
		g.add_child(b)
	if Game.weapon_type() == "bow" or str(Game.P.get("ammo", "")) != "":
		var am := str(Game.P.get("ammo", ""))
		var ab = _btn(("%s × %d" % [DB.item(am).name, Game.arrow_count()]) if am != "" and Game.arrow_count() > 0 else "— keine Pfeile —", func(): pass, 200)
		ab.disabled = true
		if am != "":
			ab.icon = _icon(am)
		g.add_child(_lbl("Munition", 12, _tc(Color(0.3, 0.35, 0.6))))
		g.add_child(ab)
	w.body.add_child(_lbl("Antippen = ablegen. Ausrüsten im Inventar (Doppeltipp).", 11, Color(0.4, 0.4, 0.5)))
	if not w.visible:
		_show(w)


# ---------------------------------------------------------------- Skills
var skill_tab = ""


func _skill_jobs() -> Array:
	## Berufslinie des Spielers (Novize -> 1. Beruf -> 2. Beruf), wie die Reiter im RO-Skillfenster
	var out: Array = []
	for id in Game.skill_list():
		var o = _skill_owner(id)
		if not out.has(o):
			out.append(o)
	return out


func _open_skills() -> void:
	var w = _win("skills", "Skillbaum", Vector2(230, 40))
	w.clear()
	var jobs = _skill_jobs()
	if skill_tab == "" or not jobs.has(skill_tab):
		skill_tab = jobs[jobs.size() - 1]
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	w.body.add_child(top)
	for j in jobs:
		var jj: String = j
		var tb = _btn(DB.JOBS[j].name, func():
			skill_tab = jj
			_open_skills(), 0)
		if j == skill_tab:
			tb.add_theme_stylebox_override("normal", _sb(Color(1, 0.92, 0.65), Color(0.85, 0.6, 0.2), 4, 1, 6))
		top.add_child(tb)
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(_lbl("Skillpunkte: %d" % Game.P.skpoints, 14, Color(0.6, 0.3, 0.05)))
	var tree = SkillTree.new()
	tree.ui = self
	tree.job = skill_tab
	w.body.add_child(tree)
	# Detailbereich unten
	var sel = skill_sel if DB.SKILLS.has(skill_sel) and DB.JOBS[skill_tab].skills.has(skill_sel) else ""
	var box = HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	w.body.add_child(box)
	if sel != "":
		var s: Dictionary = DB.SKILLS[sel]
		var lv = Game.skill_lv(sel)
		var ic = TextureRect.new()
		ic.texture = skill_icon(sel)
		ic.custom_minimum_size = Vector2(32, 32)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		box.add_child(ic)
		var t: String = "%s   Lv %d / %d\n%s" % [s.name, lv, s.max, s.desc]
		if s.type != "passive":
			t += "\nSP: %d" % DB.skill_sp(sel, max(1, lv))
		if s.has("req"):
			var rq: Array = []
			for r in s.req:
				rq.append("%s Lv %d" % [DB.SKILLS[r].name, s.req[r]])
			t += "\nVoraussetzung: " + ", ".join(rq)
		var dl = _lbl(t, 12)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(300, 64)
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(dl)
		var bx = VBoxContainer.new()
		box.add_child(bx)
		var sid: String = sel
		var up = _btn("Lv +", func():
			Game.learn(sid)
			Audio.ui("ui_learn", -4.0), 70)
		up.disabled = not Game.can_learn(sel)
		bx.add_child(up)
		if s.type != "passive":
			var hb = _btn("Auf Leiste", func(): assign_hotbar({"t": "skill", "id": sid}), 70)
			hb.disabled = lv == 0
			bx.add_child(hb)
	else:
		box.add_child(_lbl("Skill anklicken für Details. Ziehen auf die Leiste oder Doppelklick zum Belegen.", 11, Color(0.65, 0.7, 0.85)))
	if not w.visible:
		_show(w)


var skill_icons = {}


func skill_icon(id: String) -> Texture2D:
	if not skill_icons.has(id):
		var p = "res://assets/icons/skills/%s.png" % id
		skill_icons[id] = load(p) if ResourceLoader.exists(p) else null
	return skill_icons[id]


class SkillTree extends Control:
	## Skillbaum wie in Ragnarok: festes Raster, Icons mit Stufen, Linien zu Voraussetzungen,
	## Plus-Knopf zum Steigern, Ziehen auf die Hotkey-Leiste.
	const CW := 62
	const CH := 66
	const COLS := 7
	const ROWS := 4
	var ui
	var job := ""
	var pos := {}
	var last_click := {"id": "", "t": 0.0}

	var rows := ROWS

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_layout()
		rows = 2
		for id in pos:
			rows = max(rows, pos[id].y + 2)
		rows = min(rows, ROWS)
		custom_minimum_size = Vector2(COLS * CW + 8, rows * CH + 6)

	func _layout() -> void:
		pos.clear()
		var used := {}
		var row0 := 0
		for id in DB.JOBS[job].skills:
			var s: Dictionary = DB.SKILLS[id]
			var cell := Vector2i(-1, -1)
			if s.has("req"):
				for r in s.req:
					if pos.has(r):
						cell = pos[r] + Vector2i(0, 1)
						break
			if cell.x < 0:
				cell = Vector2i(row0, 0)
				row0 += 1
			while used.has(cell) and cell.x < COLS:
				cell.x += 1
			if cell.x >= COLS:
				cell = Vector2i(0, cell.y + 1)
				while used.has(cell):
					cell.x += 1
			pos[id] = cell
			used[cell] = true

	func _cell_rect(c: Vector2i) -> Rect2:
		return Rect2(Vector2(4 + c.x * CW + 13, 3 + c.y * CH + 4), Vector2(36, 36))

	func _hit(p: Vector2) -> String:
		for id in pos:
			if _cell_rect(pos[id]).grow(4).has_point(p):
				return id
		return ""

	func _plus_rect(c: Vector2i) -> Rect2:
		var r = _cell_rect(c)
		return Rect2(r.position + Vector2(r.size.x - 6, -6), Vector2(14, 14))

	func _draw() -> void:
		var f = ThemeDB.fallback_font
		# Raster-Hintergrund
		for y in rows:
			for x in COLS:
				var r = _cell_rect(Vector2i(x, y))
				draw_rect(r, Color(0, 0, 0, 0.25))
				draw_rect(r, Color(0.35, 0.4, 0.6, 0.35), false, 1.0)
		# Verbindungen zu Voraussetzungen
		for id in pos:
			var s: Dictionary = DB.SKILLS[id]
			if s.has("req"):
				for r in s.req:
					if pos.has(r):
						var a = _cell_rect(pos[r])
						var b = _cell_rect(pos[id])
						var ok = Game.skill_lv(r) >= int(s.req[r])
						var col = Color(1.0, 0.85, 0.4) if ok else Color(0.45, 0.5, 0.65)
						var p0 = a.position + Vector2(a.size.x / 2, a.size.y)
						var p1 = b.position + Vector2(b.size.x / 2, 0)
						var mid = Vector2(p1.x, (p0.y + p1.y) / 2)
						draw_polyline(PackedVector2Array([p0, Vector2(p0.x, mid.y), mid, p1]), col, 2.0)
						draw_string(f, Vector2(p1.x + 3, mid.y + 4), str(s.req[r]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, col)
		for id in pos:
			var c: Vector2i = pos[id]
			var r = _cell_rect(c)
			var lv = Game.skill_lv(id)
			var s: Dictionary = DB.SKILLS[id]
			var tex = ui.skill_icon(id)
			var mod = Color.WHITE if lv > 0 else (Color(0.8, 0.8, 0.85) if Game.can_learn(id) else Color(0.4, 0.4, 0.48))
			if tex:
				draw_texture_rect(tex, Rect2(r.position + Vector2(2, 2), Vector2(32, 32)), false, mod)
			if ui.skill_sel == id:
				draw_rect(r.grow(2), Color(1.0, 0.85, 0.4), false, 2.0)
			var lc = Color(1, 0.9, 0.6) if lv >= int(s.max) else (Color(0.9, 0.93, 1) if lv > 0 else Color(0.55, 0.58, 0.7))
			draw_string(f, Vector2(r.position.x - 12, r.end.y + 13), "%d/%d" % [lv, s.max], HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 24, 11, lc)
			if Game.can_learn(id):
				var pr = _plus_rect(c)
				draw_rect(pr, Color(0.95, 0.75, 0.3))
				draw_rect(pr, Color(0.3, 0.2, 0.1), false, 1.0)
				draw_string(f, pr.position + Vector2(0, 11), "+", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 13, Color(0.2, 0.1, 0.05))

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			for id in pos:
				if Game.can_learn(id) and _plus_rect(pos[id]).has_point(ev.position):
					Game.learn(id)
					Audio.ui("ui_learn", -4.0)
					ui.skill_sel = id
					accept_event()
					return
			var hit = _hit(ev.position)
			if hit != "":
				var t = Time.get_ticks_msec() / 1000.0
				if last_click.id == hit and t - last_click.t < 0.4 and DB.SKILLS[hit].type != "passive" and Game.skill_lv(hit) > 0:
					ui.assign_hotbar({"t": "skill", "id": hit})
				last_click = {"id": hit, "t": t}
				ui.skill_sel = hit
				Audio.ui("ui_click", -10.0)
				ui._open_skills()
			accept_event()

	func _get_drag_data(at: Vector2) -> Variant:
		var hit = _hit(at)
		if hit == "" or DB.SKILLS[hit].type == "passive" or Game.skill_lv(hit) <= 0:
			return null
		var pv = TextureRect.new()
		pv.texture = ui.skill_icon(hit)
		pv.custom_minimum_size = Vector2(32, 32)
		pv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_drag_preview(pv)
		return {"t": "skill", "id": hit}

	func _get_tooltip(at: Vector2) -> String:
		var hit = _hit(at)
		if hit == "":
			return ""
		var s: Dictionary = DB.SKILLS[hit]
		return "%s (Lv %d/%d)" % [s.name, Game.skill_lv(hit), s.max]


# ---------------------------------------------------------------- Lager (Kafra)
var store_sel = -1
var inv_store_sel = -1


func open_storage() -> void:
	## Lager wie bei Kafra: 300 Plätze, gemeinsam für alle Karten; Klick = auswählen, Knopf = verschieben
	if not Game.P.has("storage"):
		Game.P.storage = []
	var w = _win("storage", "Lager", Vector2(200, 40))
	w.clear()
	var st: Array = Game.P.storage
	w.body.add_child(_lbl("Lager: %d / 300 Plätze   ·   Klick wählt, Doppelklick verschiebt" % st.size(), 12, Color(0.7, 0.75, 0.9)))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	w.body.add_child(row)
	for side in ["Lager", "Inventar"]:
		var col = VBoxContainer.new()
		row.add_child(col)
		col.add_child(_lbl(side, 13, Color(1, 0.88, 0.55)))
		var sc = ScrollContainer.new()
		sc.custom_minimum_size = Vector2(278, 200)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		col.add_child(sc)
		var g = GridContainer.new()
		g.columns = 6
		sc.add_child(g)
		var arr: Array = st if side == "Lager" else Game.P.inv
		for i in arr.size():
			var e: Dictionary = arr[i]
			var b = Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.icon = _icon(e.id)
			b.expand_icon = true
			b.custom_minimum_size = Vector2(42, 42)
			b.tooltip_text = Game.item_label(e)
			if int(e.n) > 1:
				var l = _lbl(str(e.n), 11, Color(1, 1, 1))
				l.position = Vector2(2, 28)
				b.add_child(l)
			var sel = store_sel if side == "Lager" else inv_store_sel
			if i == sel:
				b.add_theme_stylebox_override("normal", _sb(Color(1, 0.92, 0.65), Color(0.85, 0.6, 0.2), 4, 2, 2))
			var ii = i
			var sd: String = side
			b.gui_input.connect(func(ev):
				if ev is InputEventMouseButton and ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT:
					if sd == "Lager":
						_store_take(ii)
					else:
						_store_put(ii))
			b.pressed.connect(func():
				if sd == "Lager":
					store_sel = ii
					inv_store_sel = -1
				else:
					inv_store_sel = ii
					store_sel = -1
				open_storage())
			g.add_child(b)
	var bar = HBoxContainer.new()
	w.body.add_child(bar)
	var put = _btn("Einlagern →", func(): _store_put(inv_store_sel), 120)
	put.text = "← Einlagern"
	put.disabled = inv_store_sel < 0
	bar.add_child(put)
	var take = _btn("Herausnehmen →", func(): _store_take(store_sel), 120)
	take.disabled = store_sel < 0
	bar.add_child(take)
	if not w.visible:
		_show(w)


func _store_put(i: int) -> void:
	var inv: Array = Game.P.inv
	if i < 0 or i >= inv.size():
		return
	var e: Dictionary = inv[i]
	for k in Game.P.equip:
		if Game.P.equip[k] != null and is_same(Game.P.equip[k], e):
			return
	var st: Array = Game.P.storage
	if st.size() >= 300:
		Game.msg.emit("Das Lager ist voll.", Color(1, 0.6, 0.4))
		return
	var n = int(e.n)
	if Game.is_stackable(e.id):
		var found = false
		for s2 in st:
			if s2.id == e.id:
				s2.n = int(s2.n) + n
				found = true
		if not found:
			st.append({"id": e.id, "n": n})
	else:
		st.append(e.duplicate(true))
	Game.remove_index(i, n)
	inv_store_sel = -1
	Audio.ui("ui_click", -6.0)
	open_storage()


func _store_take(i: int) -> void:
	var st: Array = Game.P.storage
	if i < 0 or i >= st.size():
		return
	var e: Dictionary = st[i]
	var n = int(e.n)
	if Game.add_item(e.id, n, true, e):
		st.remove_at(i)
		store_sel = -1
		Audio.ui("ui_click", -6.0)
	open_storage()


func _skill_owner(id: String) -> String:
	for j in DB.JOBS:
		if DB.JOBS[j].skills.has(id):
			return j
	return "novice"


# ---------------------------------------------------------------- Menü
func _open_menu() -> void:
	var w = _win("menu", "Menü", Vector2(360, 120))
	w.clear()
	w.body.add_child(_btn("Spiel speichern", func():
		world._store_pos()
		Game.save_game()
		Game.msg.emit("Spiel gespeichert.", Color(0.7, 1, 0.7)), 240))
	w.body.add_child(_btn("Steuerung & Hilfe", func(): _help(), 240))
	if bool(Game.P.get("has_peco", false)) and Game.skill_lv("kn_riding") > 0:
		w.body.add_child(_btn("Absitzen" if Game.riding() else "Auf den Peco steigen", func():
			world.dialogs.set_riding(not Game.riding())
			_open_menu(), 240))
	if str(Game.P.get("net_id", "")) != "":
		w.body.add_child(_btn("Konto-Code kopieren", func():
			Net.copy_text(account_code())
			dialog("Konto-Code", "Dein Konto-Code wurde kopiert:\n\n%s\n\nDamit lädst du deinen Charakter auf einem anderen Gerät (Titelbildschirm › Mit Konto-Code laden). Gib ihn niemandem weiter!" % account_code(), [], func(_k): close_dialog()), 240))
	w.body.add_child(_lbl("Klang", 14, Color(0.2, 0.25, 0.55)))
	for e in [["Gesamt", "master"], ["Musik", "music"], ["Effekte", "sfx"], ["Umgebung", "amb"]]:
		var row = HBoxContainer.new()
		var l = _lbl(e[0], 12)
		l.custom_minimum_size.x = 72
		row.add_child(l)
		var sl = HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = Audio.vol[e[1]]
		sl.custom_minimum_size = Vector2(160, 24)
		var key: String = e[1]
		sl.value_changed.connect(func(v):
			Audio.set_volume(key, v)
			if key == "sfx":
				Audio.ui("ui_click", -4.0))
		row.add_child(sl)
		w.body.add_child(row)
	var mute = CheckBox.new()
	mute.text = "Ton aus"
	mute.button_pressed = Audio.muted
	mute.toggled.connect(func(_on): Audio.toggle_mute())
	w.body.add_child(mute)
	w.body.add_child(_lbl("Grafik", 14, Color(0.2, 0.25, 0.55)))
	for opt in [["Vollbild (F11)", "fullscreen"], ["VSync", "vsync"], ["FPS anzeigen", "show_fps"], ["Bildschirmwackeln", "screen_shake"]]:
		var cb = CheckBox.new()
		cb.text = opt[0]
		var key2: String = opt[1]
		cb.button_pressed = bool(Settings.get(key2))
		cb.disabled = key2 in ["fullscreen", "vsync"] and not Settings.desktop()
		cb.toggled.connect(func(on): Settings.set_value(key2, on))
		w.body.add_child(cb)
	if not Settings.is_release():
		w.body.add_child(_btn("Cheats (Testmodus)", func(): _open_cheats(), 240))
	w.body.add_child(_btn("Zum Titelbildschirm", func():
		world._store_pos()
		Game.save_game()
		get_tree().reload_current_scene(), 240))
	w.body.add_child(_lbl("Besiegte Monster: %d   ·   MVPs: %d" % [Game.P.kills, Game.P.mvp], 11, Color(0.4, 0.4, 0.5)))
	if not w.visible:
		_show(w)


func _help() -> void:
	dialog("Steuerung", "Tippen/Klicken: laufen, Monster angreifen, NPCs ansprechen, Items aufheben.\n1–9: Hotbar (Skills & Tränke)\nC: Status · I: Inventar · E: Ausrüstung · K: Skills\nX: Sitzen (doppelte Regeneration)\nZielskills: Skill wählen, dann Monster antippen. Rechtsklick/Esc bricht ab.\nHotbar-Feld gedrückt halten oder Rechtsklick: Feld leeren. Skills aus dem Skillbaum auf die Leiste ziehen.\nKamera: rechte Maustaste halten und ziehen (Shift: Neigung), Mausrad: Zoom, Doppelklick rechts: zurücksetzen.\nEmotes: Alt+1–0 oder /! /? /lv /ho /swt /an /heh /thx /gg /zzz /... /$\nLager: bei Reiseführerin Lia (Kafra-Dienst).\nZiel antippen: oben stehen Element (mit Stufe 1–4), Rasse und Größe – wähle passende Elemente und Pfeile!\nBogen braucht Pfeile (bei Mira): Feuer, Wasser, Wind, Erde, Silber (Heilig), Schatten.\nL: Auftragsbuch (Kopfgeld-Aufträge bei Wache Tomas)\nRitter: Peco im Stall bei Wache Tomas mieten, Auf-/Absitzen im Menü.\nJ: Haustier (Köder bei Mira, Monster antippen, Ei ausbrüten, füttern)\nAndere Spieler antippen: Handeln, Einladen, Flüstern – oder ihren Verkaufsstand öffnen.\nHändler: W öffnet den Handwagen (bei Lia mieten), »Verkaufsstand« eröffnet einen Laden.\n\nStatuspunkte & Skillpunkte verteilst du in Status (C) und Skills (K).", [], func(_k): close_dialog())


# ---------------------------------------------------------------- Dialog
func dialog(title: String, text: String, options: Array, cb: Callable) -> void:
	var w = _win("dialog", title, Vector2(0, 0), false)
	w.title_lbl.text = title
	w.clear()
	var l = _lbl(text, 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 440
	w.body.add_child(l)
	dialog_cb = cb
	if options.is_empty():
		w.body.add_child(_btn("Schließen", func(): dialog_cb.call(-1)))
	else:
		for i in options.size():
			var ii = i
			var b = _btn(str(options[i]), func(): dialog_cb.call(ii))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size.y = 30
			w.body.add_child(b)
	w.visible = true
	w.reset_size()
	w.move_to_front()
	await get_tree().process_frame
	var vs = root.get_viewport_rect().size
	w.position = Vector2((vs.x - w.size.x) / 2, vs.y - w.size.y - 60)


func close_dialog() -> void:
	if wins.has("dialog"):
		wins.dialog.visible = false


func show_death() -> void:
	dialog("Besiegt", "Du wurdest besiegt...\nKehre zu deinem Speicherpunkt zurück.", ["Zum Speicherpunkt"], func(_k):
		close_dialog()
		world.respawn())


# ---------------------------------------------------------------- Shop
func open_shop(items: Array, title: String) -> void:
	close_dialog()
	shop_items = items
	shop_title = title
	_render_shop()


func _render_shop() -> void:
	var w = _win("shop", "Laden", Vector2(260, 40))
	var buying = not shop_items.is_empty()
	w.title_lbl.text = "%s – %s" % [shop_title, "Kaufen" if buying else "Verkaufen"]
	w.clear()
	var sc = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(420, 290)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w.body.add_child(sc)
	var v = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	if buying:
		for id in shop_items:
			var it = DB.item(id)
			var row = HBoxContainer.new()
			v.add_child(row)
			var ic = TextureRect.new()
			ic.texture = _icon(id)
			ic.custom_minimum_size = Vector2(28, 28)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.tooltip_text = DB.item_desc(id)
			row.add_child(ic)
			var nl = _lbl(it.name, 13)
			nl.custom_minimum_size.x = 160
			nl.tooltip_text = DB.item_desc(id)
			nl.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(nl)
			var price = Game.buy_price(id)
			row.add_child(_lbl("%s G" % _fmt(price), 12, _tc(Color(0.55, 0.42, 0.05))))
			var iid: String = id
			if Game.is_stackable(id):
				row.add_child(_btn("1", func(): _buy(iid, 1)))
				row.add_child(_btn("10", func(): _buy(iid, 10)))
			else:
				var err = Game.can_equip(id)
				var b = _btn("Kaufen", func(): _buy(iid, 1))
				if err != "":
					b.tooltip_text = err
					b.modulate = Color(1, 1, 1, 0.6)
				row.add_child(b)
	else:
		for i in Game.P.inv.size():
			var e: Dictionary = Game.P.inv[i]
			var it = DB.item(e.id)
			var row = HBoxContainer.new()
			v.add_child(row)
			var ic = TextureRect.new()
			ic.texture = _icon(e.id)
			ic.custom_minimum_size = Vector2(28, 28)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			row.add_child(ic)
			var nl = _lbl("%s x%d" % [Game.item_label(e), e.n], 13)
			nl.custom_minimum_size.x = 190
			row.add_child(nl)
			var p = Game.sell_price(e.id)
			row.add_child(_lbl("%s G" % _fmt(p), 12, _tc(Color(0.55, 0.42, 0.05))))
			var ii = i
			row.add_child(_btn("1", func(): _sell(ii, 1)))
			if int(e.n) > 1:
				row.add_child(_btn("Alle", func(): _sell(ii, int(Game.P.inv[ii].n))))
	var bottom = HBoxContainer.new()
	w.body.add_child(bottom)
	bottom.add_child(_lbl("%s Gold" % _fmt(int(Game.P.gold)), 13, _tc(Color(0.55, 0.42, 0.05))))
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(sp)
	bottom.add_child(_btn("Schließen", func(): w.visible = false))
	if not w.visible:
		_show(w)


func _buy(id: String, n: int) -> void:
	var cost = Game.buy_price(id) * n
	if int(Game.P.gold) < cost:
		Game.msg.emit("Nicht genug Gold.", Color(1, 0.6, 0.4))
		Audio.ui("ui_error", -4.0)
		return
	if Game.add_item(id, n):
		Audio.ui("ui_coin", -3.0)
		Game.P.gold = int(Game.P.gold) - cost
		Game.msg.emit("Gekauft: %s x%d für %s Gold." % [DB.item(id).name, n, _fmt(cost)], Color(0.95, 0.9, 0.6))
		Game.changed.emit()
	_render_shop()


func _sell(i: int, n: int) -> void:
	if i >= Game.P.inv.size():
		return
	var id: String = Game.P.inv[i].id
	var g = Game.sell_price(id) * n
	Game.remove_index(i, n)
	Audio.ui("ui_coin", -3.0)
	Game.P.gold = int(Game.P.gold) + g
	Game.msg.emit("Verkauft: %s x%d für %s Gold." % [DB.item(id).name, n, _fmt(g)], Color(0.95, 0.9, 0.6))
	Game.changed.emit()
	_render_shop()


# ---------------------------------------------------------------- Verfeinern
func open_refine() -> void:
	close_dialog()
	var w = _win("refine", "Verfeinern – Schmied Borin", Vector2(260, 60))
	w.clear()
	w.body.add_child(_lbl("Kosten: 1 Lumenerz + Gold. Bis +4 sicher, danach kann das Item zerbrechen!", 12, Color(0.5, 0.25, 0.1)))
	w.body.add_child(_lbl("Lumenerz im Inventar: %d" % Game.count_item("ore"), 12))
	var sc = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(440, 240)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w.body.add_child(sc)
	var v = VBoxContainer.new()
	sc.add_child(v)
	var entries: Array = []
	for slot in DB.EQUIP_SLOTS:
		if Game.P.equip.get(slot) != null:
			entries.append({"e": Game.P.equip[slot], "where": "slot", "key": slot})
	for i in Game.P.inv.size():
		var e: Dictionary = Game.P.inv[i]
		if DB.item(e.id).type in ["weapon", "armor"]:
			entries.append({"e": e, "where": "inv", "key": i})
	for en in entries:
		var e: Dictionary = en.e
		var r = int(e.get("ref", 0))
		var row = HBoxContainer.new()
		v.add_child(row)
		var ic = TextureRect.new()
		ic.texture = _icon(e.id)
		ic.custom_minimum_size = Vector2(28, 28)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		row.add_child(ic)
		var nl = _lbl(Game.item_label(e) + (" (angelegt)" if en.where == "slot" else ""), 13)
		nl.custom_minimum_size.x = 200
		row.add_child(nl)
		if r >= 10:
			row.add_child(_lbl("Maximum", 12))
			continue
		var gold = 500 * (r + 1)
		row.add_child(_lbl("%d%% · %s G" % [REFINE_CHANCE[r], _fmt(gold)], 12, Color(0.4, 0.35, 0.2)))
		var enn: Dictionary = en
		row.add_child(_btn("+%d" % (r + 1), func(): _refine(enn, gold)))
	w.body.add_child(_btn("Schließen", func(): w.visible = false))
	if not w.visible:
		_show(w)


func _refine(en: Dictionary, gold: int) -> void:
	var e: Dictionary = en.e
	if Game.count_item("ore") < 1:
		Game.msg.emit("Du brauchst Lumenerz.", Color(1, 0.6, 0.4))
		return
	if int(Game.P.gold) < gold:
		Game.msg.emit("Nicht genug Gold.", Color(1, 0.6, 0.4))
		return
	Game.remove_item("ore", 1)
	Game.P.gold = int(Game.P.gold) - gold
	var r = int(e.get("ref", 0))
	Audio.ui("refine_hammer", -2.0)
	await get_tree().create_timer(0.7).timeout
	if randi() % 100 < REFINE_CHANCE[r]:
		Audio.ui("refine_ok", 0.0)
		e.ref = r + 1
		if int(e.ref) >= 7:
			SteamApi.unlock("REFINE_7")
		Game.msg.emit("Erfolg! %s" % Game.item_label(e), Color(0.6, 1, 0.6))
		world.float_text(Vector3(world.player.position.x, world.player.position.y, -(-90)), "Erfolg!", Color(0.6, 1, 0.6), 1.3)
	else:
		Game.msg.emit("Fehlschlag... %s ist zerbrochen." % DB.item(e.id).name, Color(1, 0.4, 0.4))
		Audio.ui("refine_fail", 0.0)
		world.float_text(Vector3(world.player.position.x, world.player.position.y, -(-90)), "Zerbrochen!", Color(1, 0.4, 0.4), 1.3)
		if en.where == "slot":
			Game.P.equip[en.key] = null
		else:
			Game.P.inv.erase(e)
		world.player.refresh_look()
	Game.calc()
	open_refine()


# ---------------------------------------------------------------- Chat
func chat_line(text: String, col: Color) -> void:
	_on_msg(text, col)


func _cycle_chan() -> void:
	var order := ["local", "party", "guild", "all"]
	chat_chan = order[(order.find(chat_chan) + 1) % order.size()]
	chan_btn.text = CHAN_NAMES[chat_chan]


func _chat_submit(text: String) -> void:
	chat_input.text = ""
	chat_input.release_focus()
	text = text.strip_edges()
	if text == "":
		return
	if text.begins_with("/"):
		var parts := text.split(" ", false, 2)
		var cmd := parts[0].to_lower()
		match cmd:
			"/w":
				if parts.size() >= 3:
					world.mp.whisper(parts[1], parts[2])
				return
			"/r":
				if last_whisper != "" and parts.size() >= 2:
					world.mp.whisper(last_whisper, text.substr(3))
				return
			"/p":
				world.mp.say(text.substr(3), "party")
				return
			"/g":
				world.mp.say(text.substr(3), "guild")
				return
			"/a":
				world.mp.say(text.substr(3), "all")
				return
			"/l":
				world.mp.say(text.substr(3), "local")
				return
			"/invite":
				if parts.size() >= 2:
					invite("party", parts[1])
				return
			"/ginvite":
				if parts.size() >= 2:
					invite("guild", parts[1])
				return
		if Player.EMOTES.has(cmd):
			world.mp.say(cmd, "local")
			return
		Game.msg.emit("Befehle: /w Name Text · /r Text · /p · /g · /a · /invite Name · /ginvite Name · Emotes: /! /? /lv /ho /swt /an /heh /thx /gg /zzz /... /$ (oder Alt+1..0)", Color(0.8, 0.8, 0.9))
		return
	world.mp.say(text, chat_chan)


func account_code() -> String:
	return Marshalls.utf8_to_base64(JSON.stringify({"i": Game.P.get("net_id", ""), "s": Game.P.get("net_secret", "")}))


# ---------------------------------------------------------------- Sozial
func refresh_social() -> void:
	if wins.has("social") and wins.social.visible:
		_open_social()


func _net_err(err) -> String:
	var e := str(err)
	var map := {"name_taken": "Name ist schon vergeben.", "already_member": "Bereits Mitglied einer Gruppe/Gilde.",
		"unknown_player": "Spieler nicht gefunden.", "target_busy": "Der Spieler ist schon in einer Gruppe/Gilde.",
		"not_member": "Du bist nicht Mitglied.", "not_leader": "Nur der Anführer darf das.", "full": "Die Gruppe/Gilde ist voll.",
		"bad_name": "Ungültiger Name (2–20 Zeichen).", "offline": "Keine Verbindung.", "auth_failed": "Anmeldung fehlgeschlagen."}
	for k in map:
		if e.contains(k):
			return map[k]
	return "Fehler: " + e


func _auth() -> Dictionary:
	return {"p_id": Net.my_id, "p_secret": Net.secret}


func invite(kind: String, name: String) -> void:
	if not world.mp.active():
		Game.msg.emit("Offline.", Color(1, 0.6, 0.5))
		return
	var a := _auth()
	a["p_kind"] = kind
	a["p_target_name"] = name
	Net.rpc_call("lumora_invite", a, func(data, err):
		if err != null:
			Game.msg.emit(_net_err(err), Color(1, 0.6, 0.5))
			Audio.ui("ui_error", -4.0)
			return
		world.mp.notify_invite(str(data))
		Game.msg.emit("Einladung an %s gesendet." % name, Color(0.7, 1, 0.8)))


func show_invite(inv: Dictionary) -> void:
	var kind := "Gruppe" if str(inv.get("kind", "")) == "party" else "Gilde"
	dialog("Einladung", "%s lädt dich in die %s »%s« ein." % [inv.get("from", "?"), kind, inv.get("group", "?")], ["Annehmen", "Ablehnen"], func(k):
		close_dialog()
		var a := _auth()
		a["p_invite"] = str(inv.id)
		a["p_accept"] = k == 0
		Net.rpc_call("lumora_answer_invite", a, func(_d, err):
			if err != null:
				Game.msg.emit(_net_err(err), Color(1, 0.6, 0.5))
				return
			if k == 0:
				Audio.ui("party_invite", -2.0)
				world.mp.refresh_group(func(): world.mp.notify_group_change("p" if str(inv.kind) == "party" else "g"))))


func _group_action(fn: String, args: Dictionary, ok_msg: String, kind: String) -> void:
	var a := _auth()
	a.merge(args)
	Net.rpc_call(fn, a, func(_d, err):
		if err != null:
			Game.msg.emit(_net_err(err), Color(1, 0.6, 0.5))
			Audio.ui("ui_error", -4.0)
			return
		if ok_msg != "":
			Game.msg.emit(ok_msg, Color(0.7, 1, 0.8))
		world.mp.notify_group_change(kind)
		world.mp.refresh_group(func(): world.mp.notify_group_change(kind)))


func _member_rows(v: VBoxContainer, members: Array, online: Dictionary, leader: String, kind: String, can_kick: bool) -> void:
	for mem in members:
		var row := HBoxContainer.new()
		v.add_child(row)
		var on: bool = online.has(str(mem.id))
		var dot := _lbl("●", 12, Color(0.2, 0.8, 0.3) if on else Color(0.6, 0.6, 0.65))
		row.add_child(dot)
		var job: String = DB.JOBS.get(str(mem.job), DB.JOBS.novice).name
		var txt := "%s%s  Lv %d %s" % [mem.name, " ★" if str(mem.id) == leader else "", int(mem.blv), job]
		if on and online[str(mem.id)].has("map"):
			txt += "  · " + str(DB.MAPS.get(str(online[str(mem.id)].map), {"name": "?"}).name)
		var l := _lbl(txt, 12)
		l.custom_minimum_size.x = 300
		row.add_child(l)
		if kind == "p" and on:
			var o: Dictionary = online[str(mem.id)]
			var bar := ProgressBar.new()
			bar.custom_minimum_size = Vector2(70, 12)
			bar.max_value = max(1, int(o.get("maxhp", 1)))
			bar.value = int(o.get("hp", 0))
			bar.show_percentage = false
			row.add_child(bar)
		if can_kick and str(mem.id) != Net.my_id:
			var mid := str(mem.id)
			row.add_child(_btn("×", func(): _group_action("lumora_kick", {"p_kind": "guild" if kind == "g" else "party", "p_target": mid}, "Entfernt.", kind)))


func _open_social() -> void:
	var w := _win("social", "Sozial", Vector2(240, 40))
	w.clear()
	var mp = world.mp
	if not mp.active():
		w.body.add_child(_lbl("Offline – der Online-Modus ist im Browser auf der Spielseite verfügbar.", 12, Color(0.5, 0.3, 0.2)))
		if not w.visible:
			_show(w)
		return
	w.body.add_child(_lbl("Online: %d Spieler" % mp.global_members.size(), 12, Color(0.2, 0.5, 0.3)))
	var tabs := HBoxContainer.new()
	w.body.add_child(tabs)
	for t in [["Gruppe", "party"], ["Gilde", "guild"], ["Online", "online"], ["Rangliste", "rank"]]:
		var tt: String = t[1]
		var b := _btn(t[0], func():
			social_tab = tt
			if tt == "rank":
				Net.rpc_call("lumora_ranking", {}, func(d, _e):
					ranking = d if d is Array else []
					_open_social())
			_open_social())
		if social_tab == tt:
			b.add_theme_stylebox_override("normal", _sb(Color(0.65, 0.75, 0.95), Color(0.3, 0.4, 0.75), 4, 1, 6))
		tabs.add_child(b)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(470, 250)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w.body.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	var g: Dictionary = mp.group
	match social_tab:
		"party":
			if not (g.get("party") is Dictionary):
				v.add_child(_lbl("Du bist in keiner Gruppe. In einer Gruppe wird die EXP gleichmäßig geteilt (max. 15 Level Unterschied).", 12))
				var row := HBoxContainer.new()
				v.add_child(row)
				var le := LineEdit.new()
				le.placeholder_text = "Gruppenname"
				le.custom_minimum_size.x = 200
				le.max_length = 20
				row.add_child(le)
				row.add_child(_btn("Gruppe gründen", func(): _group_action("lumora_create_group", {"p_kind": "party", "p_name": le.text, "p_emblem": 0}, "Gruppe gegründet.", "p")))
			else:
				var party: Dictionary = g.party
				v.add_child(_lbl("Gruppe »%s«" % party.name, 14, Color(0.2, 0.5, 0.3)))
				var lead := str(party.leader_id) == Net.my_id
				_member_rows(v, g.get("party_members", []), mp.party_members_online, str(party.leader_id), "p", lead)
				_invite_row(v, "party")
				v.add_child(_btn("Gruppe verlassen", func(): _group_action("lumora_leave_group", {"p_kind": "party"}, "Du hast die Gruppe verlassen.", "p")))
		"guild":
			if not (g.get("guild") is Dictionary):
				v.add_child(_lbl("Du bist in keiner Gilde. Eine Gilde zu gründen kostet 10.000 Gold.", 12))
				var row2 := HBoxContainer.new()
				v.add_child(row2)
				var le2 := LineEdit.new()
				le2.placeholder_text = "Gildenname"
				le2.custom_minimum_size.x = 200
				le2.max_length = 20
				row2.add_child(le2)
				row2.add_child(_btn("Gilde gründen", func():
					if int(Game.P.gold) < 10000:
						Game.msg.emit("Dafür brauchst du 10.000 Gold.", Color(1, 0.6, 0.5))
						Audio.ui("ui_error", -4.0)
						return
					var a := _auth()
					a.merge({"p_kind": "guild", "p_name": le2.text, "p_emblem": randi() % 8})
					Net.rpc_call("lumora_create_group", a, func(_d, err):
						if err != null:
							Game.msg.emit(_net_err(err), Color(1, 0.6, 0.5))
							return
						Game.P.gold = int(Game.P.gold) - 10000
						Audio.jingle("jobup")
						Game.msg.emit("Gilde »%s« gegründet!" % le2.text, Color(0.8, 0.8, 1))
						mp.refresh_group())))
			else:
				var guild: Dictionary = g.guild
				var master := str(guild.master_id) == Net.my_id
				v.add_child(_lbl("Gilde »%s«" % guild.name, 14, Color(0.3, 0.3, 0.7)))
				if master:
					var nrow := HBoxContainer.new()
					v.add_child(nrow)
					var ne := LineEdit.new()
					ne.text = str(guild.get("notice", ""))
					ne.placeholder_text = "Mitteilung an die Gilde"
					ne.custom_minimum_size.x = 330
					ne.max_length = 200
					nrow.add_child(ne)
					nrow.add_child(_btn("Speichern", func(): _group_action("lumora_guild_notice", {"p_notice": ne.text}, "Mitteilung gespeichert.", "g")))
				elif str(guild.get("notice", "")) != "":
					var nl := _lbl("Mitteilung: " + str(guild.notice), 12, Color(0.35, 0.3, 0.5))
					nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					nl.custom_minimum_size.x = 440
					v.add_child(nl)
				_member_rows(v, g.get("guild_members", []), mp.guild_members_online, str(guild.master_id), "g", master)
				_invite_row(v, "guild")
				v.add_child(_btn("Gilde verlassen", func(): _group_action("lumora_leave_group", {"p_kind": "guild"}, "Du hast die Gilde verlassen.", "g")))
		"online":
			var ids: Array = mp.global_members.keys()
			ids.sort_custom(func(a, b): return int(mp.global_members[a].get("blv", 1)) > int(mp.global_members[b].get("blv", 1)))
			for id in ids:
				var inf: Dictionary = mp.global_members[id]
				var row3 := HBoxContainer.new()
				v.add_child(row3)
				var job2: String = DB.JOBS.get(str(inf.get("job", "novice")), DB.JOBS.novice).name
				var l3 := _lbl("%s  Lv %d %s  · %s" % [inf.get("name", "?"), int(inf.get("blv", 1)), job2, DB.MAPS.get(str(inf.get("map", "")), {"name": "?"}).name], 12)
				l3.custom_minimum_size.x = 300
				row3.add_child(l3)
				if str(id) != Net.my_id:
					var nm := str(inf.get("name", ""))
					row3.add_child(_btn("Flüstern", func():
						chat_input.text = "/w %s " % nm
						chat_input.grab_focus()
						chat_input.caret_column = chat_input.text.length()))
					row3.add_child(_btn("Einladen", func(): invite("party", nm)))
		"rank":
			if ranking.is_empty():
				v.add_child(_lbl("Lade Rangliste…", 12))
			for i in ranking.size():
				var e: Dictionary = ranking[i]
				var job3: String = DB.JOBS.get(str(e.get("job", "novice")), DB.JOBS.novice).name
				var gtxt := ("  [" + str(e.guild) + "]") if e.get("guild") != null else ""
				v.add_child(_lbl("%d. %s  Lv %d %s%s" % [i + 1, e.get("name", "?"), int(e.get("blv", 1)), job3, gtxt], 13))
	if not w.visible:
		_show(w)


func _invite_row(v: VBoxContainer, kind: String) -> void:
	var row := HBoxContainer.new()
	v.add_child(row)
	var le := LineEdit.new()
	le.placeholder_text = "Spielername"
	le.custom_minimum_size.x = 200
	row.add_child(le)
	row.add_child(_btn("Einladen", func(): invite(kind, le.text.strip_edges())))


func ask_text(title: String, text: String, initial: String, cb: Callable) -> void:
	var w := _win("ask", title, Vector2(300, 150), false)
	w.title_lbl.text = title
	w.clear()
	var l := _lbl(text, 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 340
	w.body.add_child(l)
	var le := LineEdit.new()
	le.text = initial
	le.max_length = 16
	w.body.add_child(le)
	var ok := func():
		w.visible = false
		cb.call(le.text.strip_edges())
	le.text_submitted.connect(func(_t): ok.call())
	w.body.add_child(_btn("OK", ok))
	_show(w)
	le.grab_focus()


# ---------------------------------------------------------------- Cheats
func _cheat_msg(t: String) -> void:
	Game.msg.emit("[Cheat] " + t, Color(1, 0.6, 1))
	Audio.ui("ui_learn", -4.0)


func _open_cheats() -> void:
	var w := _win("cheats", "Cheats (Testmodus)", Vector2(300, 30))
	w.clear()
	var boost := Game.exp_boost()
	var left: int = max(0, int(Game.exp_until - Game.now()))
	w.body.add_child(_lbl("EXP-Boost aktiv: x%d (noch %d:%02d min)" % [int(boost), left / 60, left % 60] if boost > 1.0 else "Kein EXP-Boost aktiv", 12, Color(0.5, 0.2, 0.6)))
	var sections := [
		["EXP-Boost-Packs (30 Min.)", [
			["x2", func(): _boost(2.0)], ["x5", func(): _boost(5.0)], ["x10", func(): _boost(10.0)],
			["x50", func(): _boost(50.0)], ["x100", func(): _boost(100.0)], ["Aus", func(): _boost(1.0)]]],
		["Level", [
			["+1 Base", func(): _lv(1, 0)], ["+10 Base", func(): _lv(10, 0)], ["Base 99", func(): _lv(98, 0)],
			["+1 Job", func(): _lv(0, 1)], ["+10 Job", func(): _lv(0, 10)], ["Job max", func(): _lv(0, 49)]]],
		["Punkte & Gold", [
			["+50 Status", func():
				Game.P.spoints = int(Game.P.spoints) + 50
				Game.calc()
				_cheat_msg("+50 Statuspunkte")],
			["+10 Skill", func():
				Game.P.skpoints = int(Game.P.skpoints) + 10
				Game.calc()
				_cheat_msg("+10 Skillpunkte")],
			["+100.000 Gold", func():
				Game.P.gold = int(Game.P.gold) + 100000
				Game.changed.emit()
				Audio.ui("ui_coin", -3.0)
				_cheat_msg("+100.000 Gold")],
			["Tragkraft +10.000", func():
				Game.weight_bonus += 10000
				Game.calc()
				_cheat_msg("Tragkraft +10.000")],
			["Grundausb. 9", func():
				Game.P.skills["nv_basic"] = 9
				Game.calc()
				_cheat_msg("Grundausbildung auf Lv 9")]]],
		["Items", [
			["Tränke-Paket", func(): _items([["pot_white", 30], ["pot_yellow", 30], ["pot_blue", 20], ["pot_green", 10], ["wing_return", 10], ["feather_tp", 20]], "Tränke-Paket")],
			["Erz x20", func(): _items([["ore", 20]], "20 Lumenerz")],
			["Alle Waffen", func(): _items(_all_of("weapon"), "Alle Waffen")],
			["Alle Rüstungen", func(): _items(_all_of("armor"), "Alle Rüstungen")],
			["Alle Karten", func():
				var l: Array = []
				for m in DB.CARDS:
					l.append(["card_" + m, 1])
				_items(l, "Alle Karten")]]],
		["Zustand", [
			["Voll heilen", func():
				Game.P.hp = Game.D.maxhp
				Game.P.sp = Game.D.maxsp
				Game.status.clear()
				Game.changed.emit()
				Audio.ui("heal", -3.0)
				_cheat_msg("Voll geheilt")],
			["Unverwundbar: " + ("AN" if Game.god else "AUS"), func():
				Game.god = not Game.god
				_cheat_msg("Unverwundbar " + ("an" if Game.god else "aus"))
				_open_cheats()]]],
	]
	for sec in sections:
		w.body.add_child(_lbl(sec[0], 13, Color(0.2, 0.25, 0.55)))
		var g := GridContainer.new()
		g.columns = 3
		w.body.add_child(g)
		for b in sec[1]:
			var bt := _btn(b[0], b[1], 130)
			g.add_child(bt)
	w.body.add_child(_lbl("Teleport", 13, Color(0.2, 0.25, 0.55)))
	var tg := GridContainer.new()
	tg.columns = 3
	w.body.add_child(tg)
	for mid in DB.MAPS:
		var m: String = mid
		tg.add_child(_btn(DB.MAPS[m].name, func():
			if not Game.P.seen_maps.has(m):
				Game.P.seen_maps.append(m)
			Audio.ui("wing", -3.0)
			world.call_deferred("load_map", m, DB.MAPS[m].exits[0].to)
			w.visible = false, 130))
	if not w.visible:
		_show(w)
	else:
		w.reset_size()


func _boost(mult: float) -> void:
	Game.exp_mult = mult
	Game.exp_until = Game.now() + 1800.0
	_cheat_msg("EXP-Boost x%d für 30 Minuten" % int(mult) if mult > 1.0 else "EXP-Boost aus")
	_open_cheats()


func _lv(b: int, j: int) -> void:
	if b > 0:
		Game.cheat_base_levels(b)
	if j > 0:
		Game.cheat_job_levels(j)
	_cheat_msg("Base Lv %d · Job Lv %d" % [Game.P.blv, Game.P.jlv])
	_open_cheats()


func _items(list: Array, label: String) -> void:
	for e in list:
		Game.add_item(e[0], e[1], false)
	Game.calc()
	Audio.ui("pickup", -3.0)
	_cheat_msg(label + " erhalten")


func _all_of(kind: String) -> Array:
	var out: Array = []
	for id in DB.ITEMS:
		if DB.ITEMS[id].type == kind:
			out.append([id, 1])
	return out


# ---------------------------------------------------------------- Haustier
func _meter(text: String, v: float, col: Color) -> Control:
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.add_child(_lbl(text, 12, Color(0.85, 0.88, 1)))
	var pb = ProgressBar.new()
	pb.custom_minimum_size = Vector2(230, 12)
	pb.show_percentage = false
	pb.max_value = 1.0
	pb.value = clamp(v, 0.0, 1.0)
	pb.add_theme_stylebox_override("background", _sb(Color(0.08, 0.08, 0.12), Color(0.3, 0.3, 0.4), 3, 1, 0))
	pb.add_theme_stylebox_override("fill", _sb(col, col.darkened(0.3), 3, 1, 0))
	box.add_child(pb)
	return box


func _open_pet() -> void:
	var w = _win("pet", "Haustier", Vector2(380, 90))
	w.clear()
	var pd: Dictionary = Game.P.get("pet", {})
	if pd.is_empty():
		w.body.add_child(_lbl("Du hast gerade kein Haustier dabei.", 13))
		var help = _lbl("So bekommst du eins (wie in Ragnarok):\n1. Kaufe bei Mira einen Zähmungsköder.\n2. Benutze ihn und tippe auf das passende Monster –\n    je weniger HP es hat, desto eher klappt es.\n3. Brüte das Ei im Inventar aus.", 12, Color(0.75, 0.8, 0.95))
		w.body.add_child(help)
		var eggs: Array = []
		for e in Game.P.inv:
			if DB.item(e.id).type == "egg":
				eggs.append(e)
		if not eggs.is_empty():
			w.body.add_child(_lbl("Eier im Inventar:", 12, Color(1, 0.88, 0.55)))
			for e in eggs:
				var ee: Dictionary = e
				var nm: String = ee.get("pet", {}).get("name", DB.item(ee.id).name)
				var b = _btn("Ausbrüten: " + nm, func(): world.hatch_egg(Game.P.inv.find(ee)))
				b.icon = _icon(ee.id)
				w.body.add_child(b)
		if not w.visible:
			_show(w)
		else:
			w.reset_size()
		return
	var pdef: Dictionary = DB.PETS[pd.mob]
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	w.body.add_child(top)
	var frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _sb(Color(0.16, 0.2, 0.17), Color(0.4, 0.5, 0.4), 6, 1, 4))
	top.add_child(frame)
	var tr = TextureRect.new()
	var at = AtlasTexture.new()
	var tex: Texture2D = load("res://assets/mobs/%s.png" % pd.mob)
	at.atlas = tex
	at.region = Rect2(0, 0, tex.get_width() / 2.0, tex.get_height())
	tr.texture = at
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(96, 96)
	frame.add_child(tr)
	var info_box = VBoxContainer.new()
	top.add_child(info_box)
	info_box.add_child(_lbl(str(pd.name), 16, Color(1, 0.9, 0.6)))
	info_box.add_child(_lbl("%s · Lv %d" % [DB.MOBS[pd.mob].name, DB.MOBS[pd.mob].lv], 12, Color(0.7, 0.75, 0.9)))
	var iv := int(pd.int)
	var h := int(pd.hunger)
	info_box.add_child(_meter("Treue: %s (%d/1000)" % [DB.intimacy_name(iv), iv], iv / 1000.0, Color(1, 0.55, 0.7)))
	info_box.add_child(_meter("Hunger: %s (%d/100)" % [world.hunger_name(h), h], h / 100.0, Color(0.95, 0.75, 0.3)))
	var active := iv >= 750
	w.body.add_child(_lbl(("Bonus aktiv: " if active else "Bonus ab Treue »Herzlich«: ") + pdef.text, 12,
		Color(0.55, 1, 0.6) if active else Color(0.65, 0.65, 0.75)))
	var food: String = pdef.food
	w.body.add_child(_lbl("Lieblingsfutter: %s (du hast %d)" % [DB.item(food).name, Game.count_item(food)], 12, Color(0.8, 0.85, 1)))
	var act = HBoxContainer.new()
	act.add_theme_constant_override("separation", 6)
	w.body.add_child(act)
	var fb = _btn("Füttern", func(): world.feed_pet())
	fb.disabled = Game.count_item(food) <= 0
	fb.icon = _icon(food)
	act.add_child(fb)
	act.add_child(_btn("Kunststück", func(): world.pet_perform()))
	act.add_child(_btn("Ins Ei zurück", func(): world.return_pet()))
	if not bool(pd.get("renamed", false)):
		var rn = HBoxContainer.new()
		w.body.add_child(rn)
		var le = LineEdit.new()
		le.placeholder_text = "Neuer Name (einmalig)"
		le.max_length = 16
		le.custom_minimum_size = Vector2(200, 0)
		rn.add_child(le)
		rn.add_child(_btn("Umbenennen", func():
			var t: String = le.text.strip_edges()
			if t.length() < 2:
				return
			pd.name = t
			pd.renamed = true
			if world.pet:
				world.pet.pet_name = t
			Audio.ui("ui_learn", -6.0)
			Game.changed.emit()))
	if not w.visible:
		_show(w)
	else:
		w.reset_size()
