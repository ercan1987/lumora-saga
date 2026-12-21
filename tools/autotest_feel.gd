extends Node
## Spielgefühl-Test: Treffer-Frame, Treffer-Stopp, Rückstoß, Aufblitzen; Bewegung & Kamera.
## Speichert Bildfolgen nach /tmp/feel_*.png

var main
var t := 0.0
var step := 0
var ok := true
var shots := 0
var mob = null
var hit_seen := false
var t_attack := 0.0


func _ready() -> void:
	main = get_parent()


func _w():
	for c in main.get_children():
		if c is World:
			return c
	return null


func _chk(c: bool, m: String) -> void:
	if not c:
		ok = false
		print("FEELFAIL ", m)


func _process(d: float) -> void:
	t += d
	var w = _w()
	match step:
		0:
			if t > 0.5:
				Game.delete_save()
				Game.new_character("Ercan", 2, {"str": 9, "int": 1, "agi": 6, "luk": 4, "vit": 5, "dex": 5})
				Game.P.stats.str = 40
				Game.calc()
				main.title.start_game.emit()
				step = 1
				t = 0
		1:
			if t > 0.6:
				w.ui.close_dialog()
				w.load_map("wiese", "stadt")
				step = 2
				t = 0
		2:
			if t > 0.12 and not has_meta("warm"):
				set_meta("warm", true)
				get_viewport().get_texture().get_image().save_png("/tmp/feel_warm.png")
			if t > 0.8:
				var best = null
				for m in w.mobs:
					if not m.dead and (best == null or m.position.distance_to(w.player.position) < best.position.distance_to(w.player.position)):
						best = m
				mob = best
				# direkt daneben stellen, damit sofort angegriffen wird
				w.player.position = mob.position + Vector2(-32, 0)
				mob.d = mob.d.duplicate()
				mob.hp = 99999
				w.player.attack(mob)
				step = 3
				t = 0
		3:
			# Bildfolge des ersten Schlags
			if not w.player.pending_hit.is_empty() and t_attack == 0.0:
				t_attack = t
				_chk(mob.hp == 99999, "Schaden kam schon beim Ausholen")
			if t_attack > 0.0 and mob.hurt_flash > 0 and not hit_seen:
				hit_seen = true
				print("FEEL impact after %.3f s, kick=%s, squash=%.2f, timescale=%.2f" % [t - t_attack, str(mob.kick), mob.squash, Engine.time_scale])
				_chk(mob.kick.length() > 1.0, "kein Rückstoß")
			if t_attack > 0.0 and shots < 8:
				get_viewport().get_texture().get_image().save_png("/tmp/feel_%d.png" % shots)
				shots += 1
			if t > 3.0:
				_chk(hit_seen, "kein Treffer gesehen")
				_chk(Engine.time_scale == 1.0, "Zeit läuft nach Treffer-Stopp nicht normal weiter")
				# Bewegung: schräger Weg über die Wiese
				w.player.target = null
				w.player.stop()
				var from: Vector2 = w.player.position
				var best_to := from
				var best_n := 0
				for dx in range(-10, 11, 2):
					for dy in range(-8, 9, 2):
						var to := from + Vector2(dx, dy) * 32.0
						var raw: Array[Vector2] = w.find_path(from, to)
						if raw.size() > best_n and raw.size() < 16:
							best_n = raw.size()
							best_to = to
				var raw2: Array[Vector2] = w.find_path(from, best_to)
				var sm: Array[Vector2] = w.smooth_path(from, raw2)
				print("FEEL path raw=%d smooth=%d" % [raw2.size(), sm.size()])
				_chk(sm.size() <= raw2.size(), "Glättung verlängert den Weg")
				w.player.walk_to(best_to)
				set_meta("flips", 0)
				set_meta("lastf", w.player.facing)
				step = 4
				t = 0
		4:
			if w.player.facing != int(get_meta("lastf")):
				set_meta("flips", int(get_meta("flips")) + 1)
				set_meta("lastf", w.player.facing)
			if w.player.path.is_empty() or t > 6.0:
				print("FEEL walk done in %.2f s, facing changes=%d" % [t, int(get_meta("flips"))])
				_chk(int(get_meta("flips")) <= 3, "Blickrichtung flackert beim Laufen")
				print("FEELTEST ", "OK" if ok else "FAIL")
				get_tree().quit()
