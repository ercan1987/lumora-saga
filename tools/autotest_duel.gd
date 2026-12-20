extends Node
## Duell-Test mit zwei Instanzen: b fordert a heraus und kämpft, bis a auf 1 HP fällt.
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


func chk(c: bool, what: String) -> void:
	if not c:
		ok = false
		print("[%s] DFAIL %s" % [role, what])


func _other(w):
	for r in w.mp.remotes.values():
		return r
	return null


func _process(d: float) -> void:
	t += d
	var w = _w()
	if w and w.ui and w.ui.wins.has("dialog") and w.ui.wins.dialog.visible and w.ui.wins.dialog.title_lbl.text == "Duell":
		w.ui.dialog_cb.call(0)
	match step:
		0:
			if t > (6.0 if role == "a" else 4.0):
				Game.delete_save()
				Game.new_character("Opfer" if role == "a" else "Held", 2, {"str": 30, "int": 2, "agi": 6, "luk": 4, "vit": 5, "dex": 30})
				Game.P.map = "wiese"
				Game.P.x = 30 if role == "a" else 32
				Game.P.y = 25
				Game.P.blv = 30
				Game.calc()
				Game.P.hp = Game.D.maxhp
				main.title.start_game.emit()
				step = 1
				t = 0
		1:
			if t > 4.0:
				w.ui.close_dialog()
				Game.god = true
				if role == "b":
					w.duel.challenge(_other(w))
				step = 2
				t = 0
		2:
			if t > 2.0:
				chk(w.duel.active(), "duell aktiv")
				if role == "b":
					w.player.attack(_other(w))
				step = 3
				t = 0
		3:
			if role == "b" and w.duel.active() and t > 0.5:
				t = 0
				w.player.attack(_other(w))
			if (not w.duel.active()) or t > 25.0:
				if role == "a":
					chk(int(Game.P.hp) == 1, "a hat 1 HP (%d)" % Game.P.hp)
					chk(not w.player.dead, "a lebt")
				chk(not w.duel.active(), "duell beendet")
				get_viewport().get_texture().get_image().save_png("/tmp/duel_%s.png" % role)
				print("[%s] DUELTEST %s" % [role, "OK" if ok else "FAIL"])
				step = 4
				t = 0
		4:
			if t > 2.0:
				get_tree().quit()
