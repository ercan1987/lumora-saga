extends Node
## Handel + Verkaufsstand mit zwei Instanzen über den lokalen Relay.
## godot ... -- --autotest_trade --relay=ws://127.0.0.1:8790 --role=a|b --slot=a|b
## a = Käufer/Abenteurer, b = Händler mit Handwagen

var main
var t := 0.0
var step := 0
var role := "a"
var ok := true


func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			role = a.substr(7)


func _w():
	for c in main.get_children():
		if c is World:
			return c
	return null


func shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("/tmp/tr_%s_%s.png" % [role, n])


func chk(c: bool, what: String) -> void:
	if not c:
		ok = false
		print("[%s] TRFAIL %s" % [role, what])


func _other(w):
	for r in w.mp.remotes.values():
		return r
	return null


func _process(d: float) -> void:
	t += d
	var w = _w()
	if w and w.ui and w.ui.wins.has("dialog") and w.ui.wins.dialog.visible and w.ui.wins.dialog.title_lbl.text == "Handelsanfrage":
		w.ui.dialog_cb.call(0)
	match step:
		0:
			if t > (6.0 if role == "a" else 4.0):
				Game.delete_save()
				Game.new_character("Kunde" if role == "a" else "Krämer", 2 if role == "a" else 4, {"str": 8, "int": 2, "agi": 6, "luk": 4, "vit": 5, "dex": 5})
				Game.P.map = "stadt"
				Game.P.x = 22 if role == "a" else 24
				Game.P.y = 26
				if role == "b":
					Game.P.job = "merchant"
					Game.P.blv = 40
					Game.P.stats.int = 40
					Game.P.skills["mc_enlarge"] = 5
					Game.P.skills["mc_pushcart"] = 5
					Game.P.skills["mc_vending"] = 3
					Game.P.has_cart = true
					Game.P.cart = [{"id": "pot_red", "n": 20}, {"id": "tm_apple", "n": 3}]
					Game.add_item("pot_orange", 5, false)
					Game.P.gold = 1000
				else:
					Game.P.gold = 5000
				Game.calc()
				Game.P.hp = Game.D.maxhp
				Game.P.sp = Game.D.maxsp
				main.title.start_game.emit()
				step = 1
				t = 0
		1:
			if t > 4.0:
				w.ui.close_dialog()
				chk(w.mp.remotes.size() == 1, "remote da")
				if role == "b":
					w.trade.request(_other(w))
				step = 2
				t = 0
		2:
			if t > 2.0:
				chk(not w.trade.t.is_empty(), "handel offen")
				if role == "b":
					w.trade.amount = 3
					w.trade.offer_add(Game.find_item("pot_orange"))
					w.trade.set_gold(200)
				else:
					w.trade.amount = 2
					w.trade.offer_add(Game.find_item("pot_red"))
				step = 3
				t = 0
		3:
			if t > 2.0:
				shot("handel")
				w.trade.lock()
				step = 4
				t = 0
		4:
			if t > 1.5:
				w.trade.go()
				step = 5
				t = 0
		5:
			if t > 2.0:
				chk(w.trade.t.is_empty(), "handel beendet")
				if role == "a":
					chk(Game.count_item("pot_orange") == 3, "a hat 3 orange (%d)" % Game.count_item("pot_orange"))
					chk(Game.count_item("pot_red") == 4, "a hat 4 rot (%d)" % Game.count_item("pot_red"))
					chk(int(Game.P.gold) == 5200, "a gold 5200 (%d)" % Game.P.gold)
				else:
					chk(Game.count_item("pot_orange") == 2, "b hat 2 orange")
					chk(Game.count_item("pot_red") == 8, "b hat 8 rot (%d)" % Game.count_item("pot_red"))
					chk(int(Game.P.gold) == 800, "b gold 800 (%d)" % Game.P.gold)
					w.trade.open_vend("Krämers Tränke", [{"e": {"id": "pot_red", "n": 1}, "n": 10, "price": 50}, {"e": {"id": "tm_apple", "n": 1}, "n": 3, "price": 400}])
					chk(not w.trade.vend.is_empty(), "stand offen")
				step = 6
				t = 0
		6:
			if t > 2.5:
				if role == "a":
					var r = _other(w)
					chk(str(r.info.get("shop", "")) == "Krämers Tränke", "shop presence (%s)" % r.info.get("shop", ""))
					chk(int(r.info.get("cart", 0)) == 1, "cart presence")
					w.trade.view_shop(r)
				step = 7
				t = 0
		7:
			if t > 2.0:
				if role == "a":
					chk(w.trade.shop_view.items.size() == 2, "shop items (%d)" % w.trade.shop_view.items.size())
					shot("laden")
					w.trade.buy(0, 4)
				step = 8
				t = 0
		8:
			if t > 2.5:
				if role == "a":
					chk(Game.count_item("pot_red") == 8, "a gekauft (%d)" % Game.count_item("pot_red"))
					chk(int(Game.P.gold) == 5000, "a gold 5000 (%d)" % Game.P.gold)
				else:
					shot("stand")
					chk(int(Game.P.gold) == 1000, "b gold 1000 (%d)" % Game.P.gold)
					chk(Game.count_entry(Game.P.cart, {"id": "pot_red", "n": 1}) == 16, "cart 16 rot")
				print("[%s] TRADETEST %s" % [role, "OK" if ok else "FAIL"])
				step = 9
				t = 0
		9:
			if t > 1.0:
				get_tree().quit()
