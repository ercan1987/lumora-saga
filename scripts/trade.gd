class_name Trade
extends Node
## Handel zwischen Spielern, Händler-Handwagen und Verkaufsstand – wie in Ragnarok Online.
## Alles läuft über den Kartenkanal; jede Nachricht hat ein "to" mit der Spieler-ID.

const MAX_OFFER := 10
const CART_SLOTS := 100
const CART_MAX_W := 8000

var world
var ui:
	get:
		return world.ui

# --- Handel
var t := {}             # laufender Handel
var req_to := ""        # an wen ich angefragt habe
var amount := 0         # Menge beim Anbieten (0 = alles)

# --- Verkaufsstand
var vend := {}          # mein Stand: {title, items: [{e, n, price}]}
var shop_view := {}     # fremder Stand, den ich gerade ansehe: {id, title, items}
var cart_sel := -1
var inv_cart_sel := -1


func _mp():
	return world.mp


func _send(e: String, to: String, p: Dictionary = {}) -> void:
	p["to"] = to
	Net.send(_mp().map_ch, e, p)


func _remote(id: String):
	var r = _mp().remotes.get(id)
	return r if r and is_instance_valid(r) else null


func busy() -> bool:
	return not t.is_empty() or not vend.is_empty()


# ================================================================== Nachrichten
func on_msg(from: String, e: String, p: Dictionary) -> void:
	var r = _remote(from)
	var who: String = str(p.get("n", r.info.get("name", "?") if r else "?"))
	match e:
		"tr_req":
			if busy() or Game.P.get("hp", 1) <= 0:
				_send("tr_no", from, {"why": "beschäftigt"})
				return
			Audio.ui("party_invite", -4.0)
			ui.dialog("Handelsanfrage", "%s möchte mit dir handeln." % who, ["Annehmen", "Ablehnen"], func(i):
				ui.close_dialog()
				if i == 0 and _remote(from) and not busy():
					_send("tr_ok", from, {"n": Game.P.name})
					_start(from, who)
				else:
					_send("tr_no", from, {}))
		"tr_ok":
			if req_to == from and t.is_empty():
				req_to = ""
				_start(from, who)
		"tr_no":
			if req_to == from:
				req_to = ""
				var why := str(p.get("why", ""))
				Game.msg.emit("%s hat den Handel abgelehnt%s." % [who, (" (" + why + ")") if why != "" else ""], Color(1, 0.7, 0.5))
		"tr_off":
			if _in_trade(from) and not t.my_lock:
				t.theirs = p.get("items", [])
				t.their_gold = int(p.get("gold", 0))
				t.their_lock = false
				t.their_go = false
				open_trade()
		"tr_lock":
			if _in_trade(from):
				t.their_lock = true
				Audio.ui("ui_click", -4.0)
				open_trade()
		"tr_go":
			if _in_trade(from):
				t.their_go = true
				_try_finish()
				if not t.is_empty():
					open_trade()
		"tr_cancel":
			if _in_trade(from):
				var why2 := str(p.get("why", ""))
				_end("Der Handel wurde abgebrochen" + ((" (" + why2 + ")") if why2 != "" else "") + ".")
		"vd_list":
			if not vend.is_empty():
				_send("vd_items", from, {"title": vend.title, "items": _vend_public()})
		"vd_items":
			if shop_view.get("id", "") == from:
				shop_view.title = str(p.get("title", ""))
				shop_view.items = p.get("items", [])
				open_shop_view()
		"vd_buy":
			_sell(from, who, int(p.get("k", -1)), int(p.get("c", 0)), int(p.get("price", 0)))
		"vd_sold":
			_bought(p)
		"vd_fail":
			Game.msg.emit("Kauf fehlgeschlagen: %s" % p.get("why", "?"), Color(1, 0.6, 0.5))
			if shop_view.get("id", "") == from:
				_send("vd_list", from)


func tick() -> void:
	## Abbruch, wenn der Handelspartner verschwindet.
	if not t.is_empty() and _remote(t.with) == null:
		_end("Dein Handelspartner ist nicht mehr da.")
	if not shop_view.is_empty() and _remote(shop_view.id) == null:
		shop_view = {}
		if ui.wins.has("shopview"):
			ui.wins.shopview.visible = false


# ================================================================== Handel
func request(r) -> void:
	if not _mp().active():
		Game.msg.emit("Handeln geht nur online.", Color(1, 0.7, 0.5))
		return
	if busy():
		Game.msg.emit("Du handelst bereits oder hast einen Stand offen.", Color(1, 0.7, 0.5))
		return
	if world.player.position.distance_to(r.position) > 32 * 6:
		Game.msg.emit("Du bist zu weit weg zum Handeln.", Color(1, 0.7, 0.5))
		return
	req_to = r.pid
	_send("tr_req", r.pid, {"n": Game.P.name})
	Game.msg.emit("Handelsanfrage an %s gesendet." % r.info.get("name", "?"), Color(0.75, 0.85, 1))


func _start(id: String, who: String) -> void:
	t = {"with": id, "name": who, "mine": [], "gold": 0, "theirs": [], "their_gold": 0,
		"my_lock": false, "their_lock": false, "my_go": false, "their_go": false}
	amount = 0
	Audio.ui("ui_open", -4.0)
	Game.msg.emit("Handel mit %s begonnen." % who, Color(0.75, 0.85, 1))
	open_trade()


func _in_trade(from: String) -> bool:
	return not t.is_empty() and t.with == from


func _sync_offer() -> void:
	t.their_lock = false
	t.their_go = false
	_send("tr_off", t.with, {"items": t.mine, "gold": t.gold})


func offer_add(inv_i: int) -> void:
	if t.is_empty() or t.my_lock or inv_i < 0 or inv_i >= Game.P.inv.size():
		return
	var e: Dictionary = Game.P.inv[inv_i]
	var already := 0
	for o in t.mine:
		if Game.same_entry(o, e):
			already += int(o.n)
	var avail: int = Game.count_entry(Game.P.inv, e) - already
	if avail <= 0:
		return
	var n: int = avail if amount <= 0 else min(amount, avail)
	for o in t.mine:
		if Game.same_entry(o, e) and Game.is_stackable(e.id):
			o.n = int(o.n) + n
			_sync_offer()
			open_trade()
			return
	if t.mine.size() >= MAX_OFFER:
		Game.msg.emit("Höchstens %d Gegenstände pro Handel." % MAX_OFFER, Color(1, 0.7, 0.5))
		return
	var c: Dictionary = e.duplicate(true)
	c.n = n
	t.mine.append(c)
	Audio.ui("ui_click", -6.0)
	_sync_offer()
	open_trade()


func offer_remove(k: int) -> void:
	if t.is_empty() or t.my_lock or k < 0 or k >= t.mine.size():
		return
	t.mine.remove_at(k)
	_sync_offer()
	open_trade()


func set_gold(v: int) -> void:
	if t.is_empty() or t.my_lock:
		return
	t.gold = clamp(v, 0, int(Game.P.gold))
	_sync_offer()


func lock() -> void:
	if t.is_empty() or t.my_lock:
		return
	t.my_lock = true
	_send("tr_lock", t.with)
	Audio.ui("ui_click", -3.0)
	open_trade()


func go() -> void:
	if t.is_empty() or not (t.my_lock and t.their_lock) or t.my_go:
		return
	var err := _check()
	if err != "":
		cancel(err)
		return
	t.my_go = true
	_send("tr_go", t.with)
	_try_finish()
	if not t.is_empty():
		open_trade()


func _check() -> String:
	for o in t.mine:
		if Game.count_entry(Game.P.inv, o) < int(o.n):
			return "Gegenstand fehlt"
	if int(Game.P.gold) < int(t.gold):
		return "zu wenig Gold"
	var w_in := 0
	var w_out := 0
	for o in t.theirs:
		w_in += Game.entry_weight(o, int(o.n))
	for o in t.mine:
		w_out += Game.entry_weight(o, int(o.n))
	if Game.calc_weight() - w_out + w_in > int(Game.D.maxweight):
		return "zu schwer"
	return ""


func _try_finish() -> void:
	if t.is_empty() or not (t.my_go and t.their_go):
		return
	for o in t.mine:
		Game.take_entry(Game.P.inv, o, int(o.n))
	for o in t.theirs:
		if DB.ITEMS.has(str(o.id)) or str(o.id).begins_with("card_"):
			Game.give_entry(o, int(o.n))
	Game.P.gold = int(Game.P.gold) - int(t.gold) + int(t.their_gold)
	Game.calc()
	Game.save_game()
	Audio.ui("ui_coin", -2.0)
	SteamApi.unlock("TRADE")
	_end("Handel mit %s abgeschlossen!" % t.name, Color(0.6, 1, 0.65))


func cancel(why: String = "") -> void:
	if t.is_empty():
		return
	_send("tr_cancel", t.with, {"why": why})
	_end("Handel abgebrochen" + ((" (" + why + ")") if why != "" else "") + ".")


func _end(text: String, col: Color = Color(1, 0.75, 0.5)) -> void:
	t = {}
	Game.msg.emit(text, col)
	if ui.wins.has("trade"):
		ui.wins.trade.visible = false
	Game.changed.emit()


# ================================================================== Handwagen
func can_cart() -> bool:
	return Game.skill_lv("mc_pushcart") > 0


func rent_cart() -> bool:
	if not can_cart():
		return false
	if int(Game.P.gold) < 800:
		Game.msg.emit("Die Miete kostet 800 Gold.", Color(1, 0.7, 0.5))
		return false
	Game.P.gold = int(Game.P.gold) - 800
	Game.P.has_cart = true
	Game.calc()
	Game.changed.emit()
	Audio.ui("equip_metal", -3.0)
	Game.msg.emit("Du ziehst jetzt einen Handwagen. (Fenster: W)", Color(0.7, 1, 0.75))
	return true


func drop_cart() -> void:
	if not Game.P.cart.is_empty():
		Game.msg.emit("Leere erst deinen Handwagen.", Color(1, 0.7, 0.5))
		return
	Game.P.has_cart = false
	Game.calc()
	Game.changed.emit()
	if ui.wins.has("cart"):
		ui.wins.cart.visible = false
	Game.msg.emit("Handwagen zurückgegeben.", Color(0.8, 0.85, 1))


func cart_put(i: int) -> void:
	if not vend.is_empty():
		return
	if i < 0 or i >= Game.P.inv.size():
		return
	var e: Dictionary = Game.P.inv[i]
	var n := int(e.n)
	if Game.P.cart.size() >= CART_SLOTS and not (Game.is_stackable(e.id) and Game.count_entry(Game.P.cart, e) > 0):
		Game.msg.emit("Der Handwagen ist voll.", Color(1, 0.7, 0.5))
		return
	if Game.cart_weight() + Game.entry_weight(e, n) > CART_MAX_W:
		Game.msg.emit("Der Handwagen ist zu schwer beladen.", Color(1, 0.7, 0.5))
		return
	var c: Dictionary = e.duplicate(true)
	Game.take_entry(Game.P.inv, c, n)
	Game.put_entry(Game.P.cart, c, n)
	inv_cart_sel = -1
	Audio.ui("pickup", -6.0)
	Game.changed.emit()
	open_cart()


func cart_take(i: int) -> void:
	if not vend.is_empty():
		return
	if i < 0 or i >= Game.P.cart.size():
		return
	var e: Dictionary = Game.P.cart[i]
	var n := int(e.n)
	if Game.calc_weight() + Game.entry_weight(e, n) > int(Game.D.maxweight):
		Game.msg.emit("Zu schwer für dein Inventar.", Color(1, 0.7, 0.5))
		return
	var c: Dictionary = e.duplicate(true)
	Game.take_entry(Game.P.cart, c, n)
	Game.give_entry(c, n)
	cart_sel = -1
	Audio.ui("pickup", -6.0)
	Game.changed.emit()
	open_cart()


# ================================================================== Verkaufsstand
func start_vending_setup() -> void:
	if not Game.P.has_cart:
		Game.msg.emit("Für einen Verkaufsstand brauchst du einen Handwagen (bei Lia mieten).", Color(1, 0.7, 0.5))
		return
	if Game.P.cart.is_empty():
		Game.msg.emit("Dein Handwagen ist leer – lege erst Waren hinein (W).", Color(1, 0.7, 0.5))
		return
	if not t.is_empty():
		return
	open_vend_setup()


func open_vend(title: String, rows: Array) -> void:
	var items: Array = []
	for r in rows:
		if int(r.n) > 0 and int(r.price) > 0:
			items.append(r)
	var maxn := Game.skill_lv("mc_vending") + 2
	if items.is_empty():
		Game.msg.emit("Wähle mindestens eine Ware mit Preis aus.", Color(1, 0.7, 0.5))
		return
	if items.size() > maxn:
		Game.msg.emit("Mit Verkaufsstand Lv %d kannst du %d Warenarten anbieten." % [Game.skill_lv("mc_vending"), maxn], Color(1, 0.7, 0.5))
		return
	var sp := DB.skill_sp("mc_vending", Game.skill_lv("mc_vending"))
	if int(Game.P.sp) < sp:
		Game.msg.emit("Nicht genug SP.", Color(1, 0.6, 0.5))
		return
	Game.P.sp = int(Game.P.sp) - sp
	vend = {"title": title.strip_edges() if title.strip_edges() != "" else "%ss Laden" % Game.P.name, "items": items}
	world.player.stop()
	world.player.sitting = true
	if ui.wins.has("vendsetup"):
		ui.wins.vendsetup.visible = false
	Audio.ui("ui_coin", -2.0)
	Game.msg.emit("Verkaufsstand »%s« eröffnet." % vend.title, Color(0.6, 1, 0.65))
	_mp().retrack()
	Game.changed.emit()
	open_my_vend()


func close_vend() -> void:
	if vend.is_empty():
		return
	vend = {}
	world.player.sitting = false
	if ui.wins.has("myvend"):
		ui.wins.myvend.visible = false
	Game.msg.emit("Verkaufsstand geschlossen.", Color(0.8, 0.85, 1))
	_mp().retrack()
	Game.changed.emit()


func _vend_public() -> Array:
	var out: Array = []
	for i in vend.items.size():
		var r: Dictionary = vend.items[i]
		out.append({"k": i, "e": r.e, "n": int(r.n), "price": int(r.price)})
	return out


func _sell(from: String, who: String, k: int, c: int, price: int) -> void:
	if vend.is_empty() or k < 0 or k >= vend.items.size() or c <= 0:
		_send("vd_fail", from, {"why": "Ware nicht mehr da"})
		return
	var r: Dictionary = vend.items[k]
	if int(r.n) < c or int(r.price) != price or Game.count_entry(Game.P.cart, r.e) < c:
		_send("vd_fail", from, {"why": "Ware nicht mehr da"})
		return
	Game.take_entry(Game.P.cart, r.e, c)
	r.n = int(r.n) - c
	var total := c * int(r.price)
	Game.P.gold = int(Game.P.gold) + total
	_send("vd_sold", from, {"item": r.e, "c": c, "total": total, "n": Game.P.name})
	Game.msg.emit("Verkauft: %s x%d an %s für %s Gold." % [DB.item(r.e.id).name, c, who, ui._fmt(total)], Color(1, 0.9, 0.5))
	Audio.ui("ui_coin", -2.0)
	var left := false
	for it in vend.items:
		if int(it.n) > 0:
			left = true
	Game.save_game()
	if not left:
		Game.msg.emit("Alles ausverkauft!", Color(1, 0.9, 0.5))
		close_vend()
	else:
		_send("vd_items", from, {"title": vend.title, "items": _vend_public()})
		Game.changed.emit()
		if ui.wins.has("myvend") and ui.wins.myvend.visible:
			open_my_vend()


func buy(k: int, c: int) -> void:
	if shop_view.is_empty():
		return
	var row: Dictionary = {}
	for it in shop_view.items:
		if int(it.k) == k:
			row = it
	if row.is_empty() or c <= 0 or c > int(row.n):
		return
	var total := c * int(row.price)
	if int(Game.P.gold) < total:
		Game.msg.emit("Nicht genug Gold.", Color(1, 0.6, 0.5))
		Audio.ui("ui_error", -4.0)
		return
	if Game.calc_weight() + Game.entry_weight(row.e, c) > int(Game.D.maxweight):
		Game.msg.emit("Zu schwer!", Color(1, 0.6, 0.5))
		return
	_send("vd_buy", shop_view.id, {"k": k, "c": c, "price": int(row.price), "n": Game.P.name})


func _bought(p: Dictionary) -> void:
	var e: Dictionary = p.get("item", {})
	if e.is_empty() or not (DB.ITEMS.has(str(e.id)) or str(e.id).begins_with("card_")):
		return
	var c := int(p.get("c", 1))
	Game.P.gold = max(0, int(Game.P.gold) - int(p.get("total", 0)))
	Game.give_entry(e, c)
	Game.msg.emit("Gekauft: %s x%d für %s Gold." % [DB.item(e.id).name, c, ui._fmt(int(p.get("total", 0)))], Color(0.6, 1, 0.65))
	Audio.ui("ui_coin", -2.0)
	Game.calc()
	Game.save_game()
	Game.changed.emit()


func view_shop(r) -> void:
	shop_view = {"id": r.pid, "title": str(r.info.get("shop", "")), "items": []}
	_send("vd_list", r.pid)
	open_shop_view()


# ================================================================== Spieler-Menü
func player_menu(r) -> void:
	if str(r.info.get("shop", "")) != "":
		view_shop(r)
		return
	var nm := str(r.info.get("name", "?"))
	ui.dialog(nm, "Lv %d %s" % [int(r.info.get("blv", 1)), DB.JOBS.get(str(r.info.get("job", "novice")), DB.JOBS.novice).name],
		["Handel anfragen", "In Gruppe einladen", "Flüstern", "Zum Duell fordern", "Abbrechen"], func(i):
			ui.close_dialog()
			if i == 0:
				request(r)
			elif i == 1:
				ui.invite("party", nm)
			elif i == 3:
				world.duel.challenge(r)
			elif i == 2:
				ui.chat_input.text = "/w %s " % nm
				ui.chat_input.grab_focus()
				ui.chat_input.caret_column = ui.chat_input.text.length())


# ================================================================== Fenster
func _item_btn(e: Dictionary, cb: Callable, selected: bool = false) -> Button:
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.icon = ui._icon(e.id)
	b.expand_icon = true
	b.custom_minimum_size = Vector2(42, 42)
	var tip: String = Game.item_label(e)
	if e.has("pet"):
		tip += " – " + str(e.pet.get("name", ""))
	b.tooltip_text = tip
	if int(e.n) > 1:
		var l = ui._lbl(str(int(e.n)), 11, Color(1, 1, 1))
		l.position = Vector2(2, 28)
		b.add_child(l)
	if selected:
		b.add_theme_stylebox_override("normal", ui._sb(Color(1, 0.92, 0.65), Color(0.85, 0.6, 0.2), 4, 2, 2))
	b.pressed.connect(cb)
	return b


func _grid(parent: Control, arr: Array, cols: int, h: float, cb: Callable, sel: int = -1) -> void:
	var sc = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(cols * 46 + 8, h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var g = GridContainer.new()
	g.columns = cols
	sc.add_child(g)
	for i in arr.size():
		var ii := i
		g.add_child(_item_btn(arr[i], func(): cb.call(ii), i == sel))


func _offer_box(title: String, items: Array, gold: int, locked: bool, mine: bool) -> Control:
	var box = PanelContainer.new()
	box.add_theme_stylebox_override("panel", ui._sb(Color(0.12, 0.14, 0.2) if not locked else Color(0.14, 0.2, 0.14),
		Color(0.35, 0.4, 0.55) if not locked else Color(0.4, 0.75, 0.45), 6, 2, 6))
	var v = VBoxContainer.new()
	box.add_child(v)
	v.add_child(ui._lbl(title + ("  ✓ OK" if locked else ""), 13, Color(1, 0.88, 0.55) if not locked else Color(0.6, 1, 0.65)))
	var cb := func(k):
		if mine:
			offer_remove(k)
	_grid(v, items, 5, 100, cb)
	v.add_child(ui._lbl("Gold: %s" % ui._fmt(gold), 12, Color(1, 0.85, 0.4)))
	return box


func open_trade() -> void:
	if t.is_empty():
		return
	var w = ui._win("trade", "Handel", Vector2(220, 60))
	w.clear()
	w.title_lbl.text = "Handel mit %s" % t.name
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	w.body.add_child(row)
	row.add_child(_offer_box(t.name, t.theirs, int(t.their_gold), t.their_lock, false))
	row.add_child(_offer_box("Du", t.mine, int(t.gold), t.my_lock, true))
	if not t.my_lock:
		w.body.add_child(ui._lbl("Dein Inventar – tippen zum Anbieten (Angebot antippen = zurücknehmen):", 12, Color(0.75, 0.8, 0.95)))
		var inv_items: Array = []
		for e in Game.P.inv:
			inv_items.append(e)
		_grid(w.body, inv_items, 10, 96, func(i): offer_add(i))
		var opts = HBoxContainer.new()
		w.body.add_child(opts)
		opts.add_child(ui._lbl("Menge (0 = alle):", 12))
		var am = SpinBox.new()
		am.min_value = 0
		am.max_value = 30000
		am.value = amount
		am.value_changed.connect(func(v): amount = int(v))
		opts.add_child(am)
		opts.add_child(ui._lbl("   Gold:", 12))
		var gs = SpinBox.new()
		gs.min_value = 0
		gs.max_value = max(0, int(Game.P.gold))
		gs.step = 10
		gs.value = int(t.gold)
		gs.custom_minimum_size.x = 110
		gs.value_changed.connect(func(v): set_gold(int(v)))
		opts.add_child(gs)
	var act = HBoxContainer.new()
	act.add_theme_constant_override("separation", 8)
	w.body.add_child(act)
	var ok = ui._btn("OK (sperren)", func(): lock(), 120)
	ok.disabled = t.my_lock
	act.add_child(ok)
	var gob = ui._btn("Handeln", func(): go(), 120)
	gob.disabled = not (t.my_lock and t.their_lock) or t.my_go
	act.add_child(gob)
	act.add_child(ui._btn("Abbrechen", func(): cancel(), 100))
	var st := ""
	if t.my_go:
		st = "Warte auf %s…" % t.name
	elif t.my_lock and t.their_lock:
		st = "Beide bereit – jetzt »Handeln« drücken."
	elif t.my_lock:
		st = "Warte, bis %s OK drückt…" % t.name
	if st != "":
		w.body.add_child(ui._lbl(st, 12, Color(0.6, 1, 0.65)))
	if not w.visible:
		ui._show(w)
	else:
		w.reset_size()


func open_cart() -> void:
	if not Game.P.has_cart:
		if can_cart():
			Game.msg.emit("Du hast keinen Handwagen. Miete einen bei Lia.", Color(1, 0.8, 0.5))
		else:
			Game.msg.emit("Nur Händler mit der Fähigkeit »Handwagen« können einen Wagen ziehen.", Color(1, 0.8, 0.5))
		return
	var w = ui._win("cart", "Handwagen", Vector2(220, 50))
	w.clear()
	w.body.add_child(ui._lbl("Wagen: %d / %d Plätze · %d / %d Gewicht   ·   Doppeltipp verschiebt" % [Game.P.cart.size(), CART_SLOTS, Game.cart_weight(), CART_MAX_W], 12, Color(0.7, 0.75, 0.9)))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	w.body.add_child(row)
	for side in ["Wagen", "Inventar"]:
		var col = VBoxContainer.new()
		row.add_child(col)
		col.add_child(ui._lbl(side, 13, Color(1, 0.88, 0.55)))
		var arr: Array = Game.P.cart if side == "Wagen" else Game.P.inv
		var sd: String = side
		var sel: int = cart_sel if side == "Wagen" else inv_cart_sel
		var cb := func(i):
			if sd == "Wagen":
				if cart_sel == i:
					cart_take(i)
					return
				cart_sel = i
				inv_cart_sel = -1
			else:
				if inv_cart_sel == i:
					cart_put(i)
					return
				inv_cart_sel = i
				cart_sel = -1
			open_cart()
		_grid(col, arr, 6, 200, cb, sel)
	var bar = HBoxContainer.new()
	w.body.add_child(bar)
	var put = ui._btn("← In den Wagen", func(): cart_put(inv_cart_sel), 130)
	put.disabled = inv_cart_sel < 0 or not vend.is_empty()
	bar.add_child(put)
	var take = ui._btn("Ins Inventar →", func(): cart_take(cart_sel), 130)
	take.disabled = cart_sel < 0 or not vend.is_empty()
	bar.add_child(take)
	if Game.skill_lv("mc_vending") > 0 and vend.is_empty():
		bar.add_child(ui._btn("Verkaufsstand…", func(): world.use_skill("mc_vending"), 130))
	if Game.P.cart.is_empty():
		bar.add_child(ui._btn("Wagen abgeben", func(): drop_cart(), 120))
	if not w.visible:
		ui._show(w)
	else:
		w.reset_size()


func open_vend_setup() -> void:
	var w = ui._win("vendsetup", "Verkaufsstand einrichten", Vector2(240, 60))
	w.clear()
	var maxn := Game.skill_lv("mc_vending") + 2
	w.body.add_child(ui._lbl("Wähle bis zu %d Waren aus deinem Handwagen und lege Preise fest." % maxn, 12, Color(0.75, 0.8, 0.95)))
	var trow = HBoxContainer.new()
	w.body.add_child(trow)
	trow.add_child(ui._lbl("Name:", 12))
	var title = LineEdit.new()
	title.text = "%ss Laden" % Game.P.name
	title.max_length = 30
	title.custom_minimum_size.x = 260
	trow.add_child(title)
	var sc = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(520, 260)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w.body.add_child(sc)
	var list = VBoxContainer.new()
	sc.add_child(list)
	var rows: Array = []
	for e in Game.P.cart:
		var ce: Dictionary = e
		var h = HBoxContainer.new()
		list.add_child(h)
		var cb = CheckBox.new()
		cb.focus_mode = Control.FOCUS_NONE
		h.add_child(cb)
		var ic = TextureRect.new()
		ic.texture = ui._icon(ce.id)
		ic.custom_minimum_size = Vector2(28, 28)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.add_child(ic)
		var nl = ui._lbl(Game.item_label(ce) + (" – " + str(ce.pet.get("name", "")) if ce.has("pet") else ""), 12)
		nl.custom_minimum_size.x = 190
		h.add_child(nl)
		var n = SpinBox.new()
		n.min_value = 1
		n.max_value = int(ce.n)
		n.value = int(ce.n)
		n.custom_minimum_size.x = 80
		h.add_child(n)
		h.add_child(ui._lbl("Preis:", 12))
		var pr = SpinBox.new()
		pr.min_value = 1
		pr.max_value = 10000000
		pr.step = 1
		pr.value = max(1, int(DB.item(ce.id).get("price", 10)))
		pr.custom_minimum_size.x = 120
		h.add_child(pr)
		rows.append({"cb": cb, "e": ce, "n": n, "pr": pr})
	var act = HBoxContainer.new()
	w.body.add_child(act)
	act.add_child(ui._btn("Stand eröffnen", func():
		var sel: Array = []
		for r in rows:
			if r.cb.button_pressed:
				var c: Dictionary = r.e.duplicate(true)
				c.n = 1
				sel.append({"e": c, "n": int(r.n.value), "price": int(r.pr.value)})
		open_vend(title.text, sel), 140))
	act.add_child(ui._btn("Abbrechen", func(): w.visible = false, 100))
	ui._show(w)


func open_my_vend() -> void:
	if vend.is_empty():
		return
	var w = ui._win("myvend", "Mein Verkaufsstand", Vector2(20, 120))
	w.clear()
	w.body.add_child(ui._lbl(vend.title, 14, Color(1, 0.88, 0.55)))
	for r in vend.items:
		var h = HBoxContainer.new()
		w.body.add_child(h)
		var ic = TextureRect.new()
		ic.texture = ui._icon(r.e.id)
		ic.custom_minimum_size = Vector2(24, 24)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.add_child(ic)
		h.add_child(ui._lbl("%s  x%d  à %s Gold" % [Game.item_label(r.e), int(r.n), ui._fmt(int(r.price))], 12,
			Color(0.9, 0.92, 1) if int(r.n) > 0 else Color(0.5, 0.5, 0.55)))
	w.body.add_child(ui._btn("Stand schließen", func(): close_vend(), 160))
	if not w.visible:
		w.visible = true
		w.reset_size()
	else:
		w.reset_size()


func open_shop_view() -> void:
	if shop_view.is_empty():
		return
	var w = ui._win("shopview", "Verkaufsstand", Vector2(260, 80))
	w.clear()
	var r = _remote(shop_view.id)
	w.title_lbl.text = "Stand: " + (str(r.info.get("name", "?")) if r else "?")
	w.body.add_child(ui._lbl(str(shop_view.title), 15, Color(1, 0.88, 0.55)))
	if shop_view.items.is_empty():
		w.body.add_child(ui._lbl("Lade Waren…", 12, Color(0.7, 0.75, 0.9)))
	for it in shop_view.items:
		var row: Dictionary = it
		if int(row.n) <= 0:
			continue
		var h = HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		w.body.add_child(h)
		var ic = TextureRect.new()
		ic.texture = ui._icon(row.e.id)
		ic.custom_minimum_size = Vector2(28, 28)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.tooltip_text = DB.item_desc(row.e.id)
		h.add_child(ic)
		var nm := Game.item_label(row.e)
		if row.e.has("pet"):
			nm += " – " + str(row.e.pet.get("name", ""))
		var l = ui._lbl("%s  (%d da)" % [nm, int(row.n)], 12)
		l.custom_minimum_size.x = 210
		h.add_child(l)
		h.add_child(ui._lbl("%s Gold" % ui._fmt(int(row.price)), 12, Color(1, 0.85, 0.4)))
		var n = SpinBox.new()
		n.min_value = 1
		n.max_value = int(row.n)
		n.value = 1
		n.custom_minimum_size.x = 70
		h.add_child(n)
		var k := int(row.k)
		h.add_child(ui._btn("Kaufen", func(): buy(k, int(n.value)), 80))
	w.body.add_child(ui._lbl("Dein Gold: %s" % ui._fmt(int(Game.P.gold)), 12, Color(1, 0.85, 0.4)))
	if not w.visible:
		ui._show(w)
	else:
		w.reset_size()
