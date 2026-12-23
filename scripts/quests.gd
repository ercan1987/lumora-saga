class_name Quests
extends Node
## Kopfgeld-Aufträge wie die Quest-Bretter in Ragnarok: Monster jagen oder Beute sammeln,
## bei Wache Tomas annehmen und abgeben. Fortschritt wird im Spielstand gespeichert.

const MAX_ACTIVE := 3
const BOARD_SIZE := 6

var world
var ui:
	get:
		return world.ui
var tracker: PanelContainer
var tracker_box: VBoxContainer


func data() -> Dictionary:
	if not Game.P.has("quests") or typeof(Game.P.quests) != TYPE_DICTIONARY:
		Game.P["quests"] = {"active": [], "board": [], "done": 0}
	return Game.P.quests


# ---------------------------------------------------------------- Erzeugen
func _mob_map(mid: String) -> String:
	for k in DB.MAPS:
		for sp in DB.MAPS[k].get("spawns", []):
			if sp[0] == mid:
				return DB.MAPS[k].name
	return "?"


func _candidates() -> Array:
	var blv := int(Game.P.blv)
	var list: Array = []
	for mid in DB.MOBS:
		var d: Dictionary = DB.mob(mid)
		if d.get("mvp", false):
			continue
		list.append(mid)
	list.sort_custom(func(a, b): return abs(DB.mob(a).lv - blv - 3) < abs(DB.mob(b).lv - blv - 3))
	return list.slice(0, 6)


func _make(mid: String, kind: String) -> Dictionary:
	var d: Dictionary = DB.mob(mid)
	var q := {"uid": str(randi()), "kind": kind, "mob": mid, "have": 0}
	if kind == "kill":
		q.need = [10, 15, 20, 25][randi() % 4]
		q.exp = int(d.exp * q.need * 1.6)
		q.jexp = int(d.jexp * q.need * 1.6)
		q.gold = int(d.lv * q.need * 10)
	else:
		var it: String = d.drops[0][0]
		q.item = it
		q.need = [5, 8, 10, 15][randi() % 4]
		var per: float = 100.0 / max(5.0, float(d.drops[0][1]))
		q.exp = int(d.exp * q.need * per * 1.4)
		q.jexp = int(d.jexp * q.need * per * 1.4)
		q.gold = int(d.lv * q.need * per * 12)
	if randf() < 0.35:
		q.bonus = ["pot_orange", "pot_yellow", "pot_blue", "wing_return", "ore"][randi() % 5]
	return q


func refill_board(force: bool = false) -> void:
	var dq := data()
	if force:
		dq.board = []
	var cands := _candidates()
	var tries := 0
	while dq.board.size() < BOARD_SIZE and tries < 40:
		tries += 1
		var mid: String = cands[randi() % cands.size()]
		var kind := "kill" if randf() < 0.6 else "collect"
		var dup := false
		for q in dq.board + dq.active:
			if q.mob == mid and q.kind == kind:
				dup = true
		if not dup:
			dq.board.append(_make(mid, kind))


func title(q: Dictionary) -> String:
	var mname: String = DB.MOBS[q.mob].name
	if q.kind == "kill":
		return "Jage %d× %s" % [int(q.need), mname]
	return "Sammle %d× %s" % [int(q.need), DB.item(q.item).name]


func progress(q: Dictionary) -> int:
	if q.kind == "kill":
		return int(q.have)
	return min(int(q.need), Game.count_item(q.item))


func is_done(q: Dictionary) -> bool:
	return progress(q) >= int(q.need)


# ---------------------------------------------------------------- Ereignisse
func on_kill(mid: String) -> void:
	var changed := false
	for q in data().active:
		if q.kind == "kill" and q.mob == mid and int(q.have) < int(q.need):
			q.have = int(q.have) + 1
			changed = true
			if int(q.have) == int(q.need):
				Game.msg.emit("Auftrag erfüllt: %s – melde dich bei Wache Tomas!" % title(q), Color(1, 0.88, 0.45))
				Audio.ui("ui_learn", -2.0)
	if changed:
		refresh_tracker()


func accept(i: int) -> void:
	var dq := data()
	if dq.active.size() >= MAX_ACTIVE:
		Game.msg.emit("Du kannst höchstens %d Aufträge gleichzeitig annehmen." % MAX_ACTIVE, Color(1, 0.7, 0.5))
		return
	var q: Dictionary = dq.board[i]
	dq.board.remove_at(i)
	dq.active.append(q)
	Audio.ui("ui_learn", -4.0)
	Game.msg.emit("Auftrag angenommen: %s (%s)" % [title(q), _mob_map(q.mob)], Color(0.75, 0.9, 1))
	refill_board()
	refresh_tracker()
	open_board(log_only)


func abandon(i: int) -> void:
	var dq := data()
	dq.active.remove_at(i)
	refresh_tracker()
	open_board(log_only)


func turn_in(i: int) -> void:
	var dq := data()
	var q: Dictionary = dq.active[i]
	if not is_done(q):
		return
	if q.kind == "collect":
		Game.remove_item(q.item, int(q.need))
	dq.active.remove_at(i)
	dq.done = int(dq.get("done", 0)) + 1
	if int(dq.done) >= 10:
		SteamApi.unlock("QUESTS_10")
	Game.P.gold = int(Game.P.gold) + int(q.gold)
	Game.gain_exp(int(q.exp), int(q.jexp))
	if q.has("bonus"):
		Game.add_item(q.bonus, 1 if q.bonus != "ore" else 3, false)
	Audio.jingle("jobup")
	Game.msg.emit("Belohnung: %d Base-EXP, %d Job-EXP, %s Gold%s" % [int(q.exp), int(q.jexp), ui._fmt(int(q.gold)),
		(", " + DB.item(q.bonus).name) if q.has("bonus") else ""], Color(1, 0.9, 0.5))
	FX.make(world.fx_layer, "levelup", world.player.position)
	Game.save_game()
	refresh_tracker()
	open_board()


# ---------------------------------------------------------------- Fenster
var log_only := false


func open_log() -> void:
	log_only = true
	open_board(true)


func open_board(only_log: bool = false) -> void:
	log_only = only_log
	ui.close_dialog()
	refill_board()
	var dq := data()
	var w = ui._win("quests", "Kopfgeld-Aufträge", Vector2(200, 50))
	w.clear()
	w.title_lbl.text = "Auftragsbuch" if only_log else "Kopfgeld-Aufträge – Wache Tomas"
	w.body.add_child(ui._lbl("Deine Aufträge (%d/%d) · erledigt insgesamt: %d" % [dq.active.size(), MAX_ACTIVE, int(dq.get("done", 0))], 13, Color(1, 0.88, 0.55)))
	if dq.active.is_empty():
		w.body.add_child(ui._lbl("Noch keine – wähle unten einen Auftrag.", 12, Color(0.7, 0.75, 0.9)))
	for i in dq.active.size():
		var q: Dictionary = dq.active[i]
		var h = HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		w.body.add_child(h)
		var done := is_done(q)
		var l = ui._lbl("%s  %d/%d  · %s" % [title(q), progress(q), int(q.need), _mob_map(q.mob)], 12,
			Color(0.6, 1, 0.65) if done else Color(0.92, 0.94, 1))
		l.custom_minimum_size.x = 330
		h.add_child(l)
		var ii: int = i
		if done and not only_log:
			h.add_child(ui._btn("Abgeben", func(): turn_in(ii), 90))
		elif not done:
			h.add_child(ui._btn("Abbrechen", func(): abandon(ii), 90))
	if only_log:
		w.body.add_child(ui._lbl("Neue Aufträge und Belohnungen gibt es bei Wache Tomas in Lumora.", 12, Color(0.7, 0.75, 0.9)))
		if not w.visible:
			ui._show(w)
		else:
			w.reset_size()
		return
	w.body.add_child(HSeparator.new())
	w.body.add_child(ui._lbl("Aushang", 13, Color(1, 0.88, 0.55)))
	for i in dq.board.size():
		var q2: Dictionary = dq.board[i]
		var h2 = HBoxContainer.new()
		h2.add_theme_constant_override("separation", 6)
		w.body.add_child(h2)
		var ic = TextureRect.new()
		ic.texture = ui._icon(q2.item) if q2.kind == "collect" else ui.skill_icon("sw_strike")
		ic.custom_minimum_size = Vector2(24, 24)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h2.add_child(ic)
		var l2 = ui._lbl("%s  (Lv %d, %s)\n   Lohn: %s Base · %s Job · %s Gold%s" % [title(q2), DB.MOBS[q2.mob].lv, _mob_map(q2.mob),
			ui._fmt(int(q2.exp)), ui._fmt(int(q2.jexp)), ui._fmt(int(q2.gold)), (" · " + DB.item(q2.bonus).name) if q2.has("bonus") else ""], 12)
		l2.custom_minimum_size.x = 300
		h2.add_child(l2)
		var ii2: int = i
		var b = ui._btn("Annehmen", func(): accept(ii2), 90)
		b.disabled = dq.active.size() >= MAX_ACTIVE
		h2.add_child(b)
	w.body.add_child(ui._btn("Neue Aushänge", func():
		refill_board(true)
		open_board(), 140))
	if not w.visible:
		ui._show(w)
	else:
		w.reset_size()


func _ready() -> void:
	Game.changed.connect(func():
		for q in data().active:
			if q.kind == "collect":
				refresh_tracker()
				return)


func build_tracker() -> void:
	## Kleine Auftragsliste unter der Minimap (wie das Quest-Fenster in RO).
	tracker = PanelContainer.new()
	tracker.add_theme_stylebox_override("panel", ui._sb(Color(0.05, 0.06, 0.1, 0.72), Color(0.4, 0.35, 0.2, 0.8), 6, 1, 6))
	tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker.anchor_left = 1.0
	tracker.anchor_right = 1.0
	tracker.offset_left = -236
	tracker.offset_right = -6
	tracker.offset_top = 176
	tracker_box = VBoxContainer.new()
	tracker_box.add_theme_constant_override("separation", 1)
	tracker_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tracker.add_child(tracker_box)
	ui.root.add_child(tracker)
	refresh_tracker()


func refresh_tracker() -> void:
	if tracker == null:
		return
	for c in tracker_box.get_children():
		c.queue_free()
	var act: Array = data().active
	tracker.visible = not act.is_empty()
	if act.is_empty():
		return
	tracker_box.add_child(ui._lbl("Aufträge", 12, Color(1, 0.85, 0.5)))
	for q in act:
		var done := is_done(q)
		var l = ui._lbl(("✓ " if done else "• ") + "%s %d/%d" % [title(q), progress(q), int(q.need)], 11,
			Color(0.6, 1, 0.65) if done else Color(0.9, 0.92, 1))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tracker_box.add_child(l)
	tracker.reset_size()
