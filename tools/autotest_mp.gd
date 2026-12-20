extends Node
## Mehrspieler-Test mit zwei Instanzen über den lokalen Relay.
## godot ... -- --autotest_mp --relay=ws://127.0.0.1:8790 --role=a|b --slot=a|b

var main
var t := 0.0
var step := 0
var role := "a"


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
	get_viewport().get_texture().get_image().save_png("/tmp/mp_%s_%s.png" % [role, n])


func _process(d: float) -> void:
	t += d
	var w = _w()
	match step:
		0:
			if t > (1.0 if role == "a" else 5.0):
				Game.delete_save()
				Game.new_character("Alpha" if role == "a" else "Beta", 1 if role == "a" else 3, {"str": 8, "int": 2, "agi": 6, "luk": 4, "vit": 5, "dex": 5})
				Game.P.stats.str = 40
				Game.P.stats.dex = 30
				Game.P.blv = 15
				Game.P.map = "wiese"
				Game.P.x = 32
				Game.P.y = 24
				Game.calc()
				Game.P.hp = Game.D.maxhp
				if role == "b":
					Game.P.pet = {"mob": "wiesenhase", "name": "Hoppel", "int": 300, "hunger": 80}
				main.title.start_game.emit()
				step = 1
				t = 0
		1:
			if t > 3.0:
				w.ui.close_dialog()
				print("[%s] id=%s host=%s ich_bin_host=%s mobs=%d remotes=%d" % [role, Net.my_id.substr(0, 8), w.mp.host_id.substr(0, 8), w.mp.is_host(), w.mobs.size(), w.mp.remotes.size()])
				if role == "b":
					w.mp.say("Hallo Alpha!", "local")
				step = 2
				t = 0
		2:
			if role == "b" and (w.player.target == null) and w.player.action.is_empty():
				var best = null
				for m in w.mobs:
					if not m.dead and m.d.lv <= 12 and (best == null or m.position.distance_to(w.player.position) < best.position.distance_to(w.player.position)):
						best = m
				if best:
					w.player.attack(best)
			if t > 18.0:
				shot("kampf")
				print("[%s] mobs=%d remotes=%d kills=%d bexp=%d hp=%d/%d host=%s" % [role, w.mobs.size(), w.mp.remotes.size(), Game.P.kills, Game.P.bexp, Game.P.hp, Game.D.maxhp, w.mp.is_host()])
				if role == "a":
					var pets := 0
					for r in w.mp.remotes.values():
						if r.pet and is_instance_valid(r.pet) and r.pet.is_inside_tree():
							pets += 1
					print("[a] remote_pets=%d" % pets)
					for r in w.mp.remotes.values():
						print("[a] info pet=", r.info.get("pet", "<none>"), " key=", r.pet_key)
				else:
					print("[b] mypet=", Game.P.pet, " pres=", w.mp.my_pres().get("pet"))
				step = 3
				t = 0
		3:
			if t > (2.0 if role == "a" else 1.0):
				if role == "a":
					print("[a] Ende – verlasse Spiel (Host-Wechsel-Test)")
				get_tree().quit()
