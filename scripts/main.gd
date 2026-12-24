extends Node
## Startet Titelbildschirm, danach Welt + Oberfläche; meldet den Charakter online an.

var title: Control
var world: World
var ui


func _ready() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	title = load("res://scripts/title.gd").new()
	cl.add_child(title)
	title.start_game.connect(_start)
	Audio.preload_all()
	for a in ["autotest", "autotest2", "autotest_mp", "autotest_cheat", "autotest3d", "autotest_ui", "autotest_pet", "autotest_trade", "autotest_skills", "autotest_quest", "autotest_duel", "balance", "autotest_pad", "autotest_ro", "autotest_cards", "autotest_newsys", "autotest_feel", "autotest_balance", "autotest_chars8", "autotest_weapons", "autotest_wpgame", "shot_title", "dump_sheets", "check_proj"]:
		if ("--" + a) in OS.get_cmdline_user_args() and ResourceLoader.exists("res://tools/%s.gd" % a):
			add_child(load("res://tools/%s.gd" % a).new())


func _start() -> void:
	title.get_parent().queue_free()
	world = World.new()
	add_child(world)
	ui = load("res://scripts/ui.gd").new()
	add_child(ui)
	ui.world = world
	world.ui = ui
	var v3 := View3D.new()
	v3.world = world
	add_child(v3)
	world.view3d = v3
	world.visible = false
	Net.start()
	if Net.online and str(Game.P.get("net_id", "")) != "":
		Net.my_id = str(Game.P.net_id)
		Net.secret = str(Game.P.net_secret)
	world.load_map(Game.P.map)
	if Net.online:
		if Net.my_id != "":
			world.mp.login_done()
			Game.msg.emit("Online verbunden.", Color(0.6, 1, 0.7))
		else:
			_register(str(Game.P.name))
	else:
		Game.msg.emit("Offline-Modus (Online-Spiel nur im Browser).", Color(0.7, 0.7, 0.8))
	if int(Game.P.tut) == 0:
		Game.P.tut = 1
		Game.msg.emit("Willkommen in Lumora, %s!" % Game.P.name, Color(1, 0.9, 0.5))
		Game.msg.emit("Tippe zum Laufen und auf Monster zum Angreifen. Sprich mit den NPCs auf dem Platz.", Color(0.85, 0.9, 1))
		Game.msg.emit("Die Lumora-Wiesen liegen östlich (Portal rechts).", Color(0.85, 0.9, 1))
		ui.dialog("Willkommen!", "Du bist ein Novize in der Stadt Lumora.\n\n• Tippen/Klicken: laufen, angreifen, sprechen, aufheben\n• Status (C), Items (I), Ausrüstung (E), Skills (K), Sozial (G)\n• 1–9: Hotbar · X: Sitzen · Enter: Chat · Alt+1–0: Emotes\n• Rechte Maustaste halten + ziehen: Kamera drehen · Mausrad: Zoom · Doppelklick rechts: Kamera zurücksetzen\n\nZiel: Job-Level 10 und Grundausbildung Lv 9 erreichen, dann bei Jobmeisterin Elva einen Beruf wählen.\nAndere Spieler siehst du automatisch, wenn sie auf derselben Karte sind.", [], func(_k): ui.close_dialog())


func _register(name: String) -> void:
	var secret := Net.new_secret()
	var data: Dictionary = Game.P.duplicate(true)
	data.erase("net_secret")
	Net.rpc_call("lumora_register", {"p_name": name, "p_secret": secret, "p_data": data}, func(id, err):
		if err != null:
			var e := str(err)
			if e.contains("name_taken") or e.contains("bad_name"):
				ui.ask_text("Name vergeben", "Der Name »%s« ist online schon vergeben oder ungültig. Bitte wähle einen anderen (2–16 Zeichen):" % name, name + "2", func(n):
					if n != "":
						_register(n))
			else:
				Game.msg.emit("Online-Anmeldung fehlgeschlagen – du spielst offline weiter.", Color(1, 0.6, 0.5))
			return
		Game.P.name = name
		Game.P.net_id = str(id)
		Game.P.net_secret = secret
		Net.my_id = str(id)
		Net.secret = secret
		Game.save_game()
		world.player.name_label.text = name
		world.mp.login_done()
		world._store_pos()
		world.load_map(world.map_id, "", world.player.tile())
		Game.msg.emit("Online angemeldet als %s." % name, Color(0.6, 1, 0.7)))
