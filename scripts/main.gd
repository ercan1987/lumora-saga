extends Node
## Startet Titelbildschirm, danach Welt + Oberfläche.

var title: Control


func _ready() -> void:
	var cl = CanvasLayer.new()
	add_child(cl)
	title = load("res://scripts/title.gd").new()
	cl.add_child(title)
	title.start_game.connect(_start)
	for a in ["autotest", "autotest2"]:
		if ("--" + a) in OS.get_cmdline_user_args() and ResourceLoader.exists("res://tools/%s.gd" % a):
			add_child(load("res://tools/%s.gd" % a).new())


func _start() -> void:
	title.get_parent().queue_free()
	var world = World.new()
	add_child(world)
	var ui = load("res://scripts/ui.gd").new()
	add_child(ui)
	ui.world = world
	world.ui = ui
	world.load_map(Game.P.map)
	if int(Game.P.tut) == 0:
		Game.P.tut = 1
		Game.msg.emit("Willkommen in Lumora, %s!" % Game.P.name, Color(1, 0.9, 0.5))
		Game.msg.emit("Tippe zum Laufen und auf Monster zum Angreifen. Sprich mit den NPCs auf dem Platz.", Color(0.85, 0.9, 1))
		Game.msg.emit("Die Lumora-Wiesen liegen östlich (Portal rechts).", Color(0.85, 0.9, 1))
		ui.dialog("Willkommen!", "Du bist ein Novize in der Stadt Lumora.\n\n• Tippen/Klicken: laufen, angreifen, sprechen, aufheben\n• Status (C), Items (I), Ausrüstung (E), Skills (K)\n• 1–9: Hotbar · X: Sitzen\n\nZiel: Job-Level 10 und Grundausbildung Lv 9 erreichen, dann bei Jobmeisterin Elva einen Beruf wählen.\nDie Wiesen liegen östlich der Stadt.", [], func(_k): ui.close_dialog())
