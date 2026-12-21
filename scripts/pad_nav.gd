extends Node
## Controller-Navigation für alle Menüs und Fenster.
## Ein goldener Rahmen springt zwischen Knöpfen, Reglern und Feldern des obersten offenen Fensters:
## Steuerkreuz / linker Stick bewegen · A drücken · B schließen/zurück · LB/RB Reiter wechseln
## Regler und Zahlenfelder: links/rechts ändert den Wert.
## Maus und Tastatur bleiben unberührt – der Rahmen erscheint nur, solange der Controller benutzt wird.
## Eigene Steuerelemente können `pad_items() -> Array[{rect: Rect2 (lokal), cb: Callable, key}]` anbieten.

var providers: Array[Callable] = []
var active := false          # Rahmen sichtbar
var pad_recent := false      # zuletzt wurde der Controller benutzt (auch in der Spielwelt)
var root: Control = null     # aktuelles Fenster
var target = null            # Control oder virtueller Eintrag {owner, rect, cb, key}
var last_center := Vector2.ZERO
var cursor: Panel
var hint: Label
var rep_t := 0.0
var rep_dir := Vector2.ZERO
var pulse := 0.0
const DEAD := 0.5
const CLOSE_WORDS := ["abbrechen", "tschüss", "schließen", "zurück", "nein", "nein danke", "lieber nicht", "auf wiedersehen", "nichts", "später", "danke",
	"cancel", "bye", "close", "back", "no", "later", "nothing", "leave"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cl := CanvasLayer.new()
	cl.layer = 120
	add_child(cl)
	cursor = Panel.new()
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(1.0, 0.84, 0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(1.0, 0.75, 0.25, 0.45)
	sb.shadow_size = 6
	cursor.add_theme_stylebox_override("panel", sb)
	cursor.visible = false
	cl.add_child(cursor)
	hint = Label.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(1, 0.93, 0.75))
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	hint.add_theme_constant_override("outline_size", 4)
	hint.visible = false
	cl.add_child(hint)


## Vom Spiel-Controller aufgerufen: neue Fenster zeigen den Rahmen dann sofort
func note_pad() -> void:
	pad_recent = true


func add_provider(c: Callable) -> void:
	providers.append(c)


## Oberstes Fenster, das gerade bedient werden soll (oder null = Spielwelt)
func current_root() -> Control:
	for i in range(providers.size() - 1, -1, -1):
		var c: Callable = providers[i]
		if not c.is_valid():
			continue
		var r = c.call()
		if r is Control and is_instance_valid(r) and r.is_visible_in_tree():
			return r
	return null


func menu_open() -> bool:
	return current_root() != null


# ------------------------------------------------------------------ Eingabe
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.relative.length() > 3.0 or ev is InputEventMouseButton or ev is InputEventKey:
		pad_recent = false
		if active:
			active = false
			_refresh_cursor()
		return
	if not (ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
		return
	pad_recent = true
	var r := current_root()
	if r == null:
		return
	if ev is InputEventJoypadMotion:
		if abs(ev.axis_value) > DEAD and ev.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			_wake(r)
			get_viewport().set_input_as_handled()
		return
	if not ev.pressed:
		if ev.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			get_viewport().set_input_as_handled()
		return
	var was_active := active
	_wake(r)
	match ev.button_index:
		JOY_BUTTON_DPAD_UP: _step(Vector2.UP, true)
		JOY_BUTTON_DPAD_DOWN: _step(Vector2.DOWN, true)
		JOY_BUTTON_DPAD_LEFT: _step(Vector2.LEFT, true)
		JOY_BUTTON_DPAD_RIGHT: _step(Vector2.RIGHT, true)
		JOY_BUTTON_A:
			if was_active:
				_accept()
		JOY_BUTTON_B: _back()
		JOY_BUTTON_LEFT_SHOULDER: _tab(-1)
		JOY_BUTTON_RIGHT_SHOULDER: _tab(1)
		_: return   # Start/Y usw. bleiben beim Spiel (Menü öffnen/schließen)
	get_viewport().set_input_as_handled()


func _wake(r: Control) -> void:
	if root != r:
		root = r
		target = null
	active = true
	if not _valid(target):
		target = _pick_start()
	_refresh_cursor()


func _process(delta: float) -> void:
	pulse += delta
	var r := current_root()
	if r == null:
		if root != null:
			root = null
			target = null
		cursor.visible = false
		hint.visible = false
		return
	if r != root:
		root = r
		target = null
		if pad_recent:
			active = true
		if active:
			target = _pick_start()
	if active and not _valid(target):
		target = _pick_nearest(last_center) if last_center != Vector2.ZERO else _pick_start()
	# Halten = wiederholen (Steuerkreuz und linker Stick)
	if active and not Input.get_connected_joypads().is_empty():
		var pad: int = Input.get_connected_joypads()[0]
		var d := Vector2.ZERO
		var st := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if st.length() > DEAD:
			d = Vector2(sign(st.x), 0) if abs(st.x) > abs(st.y) else Vector2(0, sign(st.y))
		for b in [[JOY_BUTTON_DPAD_UP, Vector2.UP], [JOY_BUTTON_DPAD_DOWN, Vector2.DOWN], [JOY_BUTTON_DPAD_LEFT, Vector2.LEFT], [JOY_BUTTON_DPAD_RIGHT, Vector2.RIGHT]]:
			if Input.is_joy_button_pressed(pad, b[0]):
				d = b[1]
		if d == Vector2.ZERO:
			rep_dir = Vector2.ZERO
		elif d != rep_dir:
			# Stick-Ausschlag zählt als erster Schritt; Steuerkreuz kam schon über _input
			if st.length() > DEAD and rep_dir == Vector2.ZERO:
				_step(d, true)
			rep_dir = d
			rep_t = 0.38
		else:
			rep_t -= delta
			if rep_t <= 0.0:
				rep_t = 0.11
				_step(d, false)
	_refresh_cursor()


# ------------------------------------------------------------------ Kandidaten
func _valid(t) -> bool:
	if t == null:
		return false
	if t is Dictionary:
		return is_instance_valid(t.owner) and t.owner.is_visible_in_tree() and root and root.is_ancestor_of(t.owner)
	return is_instance_valid(t) and t.is_visible_in_tree() and root != null and root.is_ancestor_of(t) and _usable(t)


func _usable(c: Control) -> bool:
	if c is BaseButton:
		return not c.disabled or c.get_meta("pad_disabled_ok", false)
	return c is Range or c is LineEdit


func _collect(n: Node, out: Array) -> void:
	for c in n.get_children():
		if not (c is Control) or not c.visible:
			continue
		if c.has_method("pad_items"):
			for it in c.pad_items():
				var d: Dictionary = it.duplicate()
				d.owner = c
				out.append(d)
		if c.mouse_filter != Control.MOUSE_FILTER_IGNORE and _usable(c) and not (c is BaseButton and c.text == "×"):
			if not (c is ScrollBar):
				out.append(c)
				if c is SpinBox:
					continue
		_collect(c, out)


func _cands() -> Array:
	var out: Array = []
	if root:
		_collect(root, out)
	return out


func _rect(t) -> Rect2:
	if t is Dictionary:
		var o: Control = t.owner
		var r: Rect2 = t.rect
		return Rect2(o.get_global_transform_with_canvas() * r.position, r.size * o.get_global_transform_with_canvas().get_scale())
	var c: Control = t
	return Rect2(c.get_global_transform_with_canvas().origin, c.size * c.get_global_transform_with_canvas().get_scale())


func _is_tab(t) -> bool:
	return t is Control and t.has_meta("pad_tab")


func _pick_start():
	var cs := _cands()
	# Ja/Nein-Abfragen beginnen auf „Nein“ – zweimal A aus Versehen löst nichts Endgültiges aus
	if root and root.get_meta("pad_default_last", false):
		for i in range(cs.size() - 1, -1, -1):
			if not _is_tab(cs[i]):
				return cs[i]
	# zuerst den Inhalt (nicht die Reiterleiste), damit A sofort etwas Sinnvolles tut
	for c in cs:
		if not _is_tab(c):
			return c
	return cs[0] if not cs.is_empty() else null


func _pick_nearest(p: Vector2):
	var best = null
	var bd := INF
	for c in _cands():
		var d := _rect(c).get_center().distance_to(p)
		if d < bd:
			bd = d
			best = c
	return best


func _step(d: Vector2, first: bool) -> void:
	if target == null:
		target = _pick_start()
		return
	# Regler und Zahlenfelder: links/rechts ändert den Wert
	if target is Range and d.x != 0.0:
		var rg: Range = target
		var st: float = rg.step if rg.step > 0.0 else (rg.max_value - rg.min_value) / 20.0
		if rg is SpinBox and not first:
			st *= 5.0
		rg.value = clamp(rg.value + st * d.x, rg.min_value, rg.max_value)
		Audio.ui("ui_click", -14.0)
		return
	var from := _rect(target).get_center()
	var best = null
	var bs := INF
	for c in _cands():
		if c == target or (c is Dictionary and target is Dictionary and c.owner == target.owner and c.get("key") == target.get("key")):
			continue
		var v := _rect(c).get_center() - from
		var along := v.dot(d)
		if along < 6.0:
			continue
		var perp: float = abs(v.x * d.y - v.y * d.x)
		var s := along + perp * 2.2
		if s < bs:
			bs = s
			best = c
	if best != null:
		target = best
		Audio.ui("ui_click", -16.0, 1.25)
		_scroll_into_view(best)


func _scroll_into_view(t) -> void:
	var c: Control = t.owner if t is Dictionary else t
	var p := c.get_parent()
	while p:
		if p is ScrollContainer:
			p.ensure_control_visible(c)
			break
		p = p.get_parent()


func _accept() -> void:
	if not _valid(target):
		return
	if target is Dictionary:
		var cb: Callable = target.cb
		if cb.is_valid():
			cb.call()
		return
	if target is LineEdit:
		target.grab_focus()
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
			DisplayServer.virtual_keyboard_show(target.text)
		return
	if target is BaseButton:
		var b: BaseButton = target
		if b.disabled:
			return
		if b.toggle_mode:
			b.button_pressed = not b.button_pressed
		else:
			b.pressed.emit()


func _back() -> void:
	# eigenes Verhalten des Fensters (z. B. Dialog mit „Tschüss“)
	if root and root.has_meta("pad_back"):
		var cb: Callable = root.get_meta("pad_back")
		if cb.is_valid():
			cb.call()
			return
	for c in _cands():
		if c is BaseButton and not c.disabled:
			var t: String = c.text.to_lower().strip_edges()
			for w in CLOSE_WORDS:
				if t == w or t.begins_with(w + " ") or t.ends_with(" " + w):
					c.pressed.emit()
					return
	if root and root.has_method("pad_close"):
		root.pad_close()
	elif root and root.get_meta("pad_closable", true):
		root.visible = false
		Audio.ui("ui_close", -6.0)


func _tab(d: int) -> void:
	var tabs: Array = []
	var cur := -1
	for c in _cands():
		if _is_tab(c):
			if c.get_meta("pad_tab_cur", false):
				cur = tabs.size()
			tabs.append(c)
	if tabs.size() < 2:
		return
	var n: BaseButton = tabs[(cur + d + tabs.size()) % tabs.size()]
	n.pressed.emit()
	Audio.ui("ui_open", -9.0)


# ------------------------------------------------------------------ Anzeige
func _refresh_cursor() -> void:
	var show := active and _valid(target)
	cursor.visible = show
	hint.visible = show
	if not show:
		return
	var r := _rect(target).grow(3)
	last_center = r.get_center()
	var a := 0.75 + 0.25 * sin(pulse * 6.0)
	cursor.modulate = Color(1, 1, 1, a)
	cursor.position = r.position
	cursor.size = r.size
	hint.text = Tr.t("Ⓐ Wählen   Ⓑ Zurück") + ("   LB/RB " + Tr.t("Reiter") if _has_tabs() else "")
	# Hinweis unter das Fenster, nicht über den Inhalt
	var vs := get_viewport().get_visible_rect().size
	var wr := _rect(root)
	var y := wr.end.y + 4.0
	if y > vs.y - 22.0:
		y = wr.position.y - 22.0
	hint.position = Vector2(clamp(wr.position.x + 8.0, 4.0, vs.x - 280.0), clamp(y, 2.0, vs.y - 20.0))


func _has_tabs() -> bool:
	for c in _cands():
		if _is_tab(c):
			return true
	return false
