extends Node
## Waffenbewegung prüfen: rechnet Bildfolgen mit festem Zeitschritt und legt sie als Tafel ab.
## Aufruf: --autotest_weapons [--sex=f|m] [--wpn=wp_runesword] [--mode=hold|hit|run]
## Ergebnis: /tmp/wp_<sex>_<wpn>_<mode>.png (Zeilen = 8 Richtungen, Spalten = Zeitpunkte)
const CW := 112
const CH := 104


func _arg(n: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n):
			return a.substr(n.length() + 3)
	return d


func _ready() -> void:
	await get_tree().create_timer(0.5).timeout
	for wp in _arg("wpn", "wp_runesword").split(","):
		for mode in _arg("mode", "hit").split(","):
			for sex in _arg("sex", "f").split(","):
				await _sheet(sex, wp, mode)
	print("WEAPONS DONE")
	get_tree().quit()


func _sheet(sex: String, wp: String, mode: String) -> void:
	var times: Array = {"hit": [0.02, 0.06, 0.10, 0.14, 0.17, 0.19, 0.21, 0.24, 0.28, 0.34, 0.42, 0.52, 0.66, 0.9],
		"hold": [0.0, 0.5, 1.1], "run": [0.05, 0.12, 0.2, 0.3, 0.45, 0.6, 0.75, 0.9, 0.95, 1.0, 1.08, 1.18, 1.3, 1.6]}[mode]
	var vp := SubViewport.new()
	vp.size = Vector2i(CW * times.size(), CH * 8)
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.40, 0.52, 0.40)
	bg.size = vp.size
	vp.add_child(bg)
	for r in 8:
		for c in times.size():
			var v := CharacterView.new()
			vp.add_child(v)
			v.set_process(false)
			v.setup((_arg("job", "knight")) + "#" + sex, Color.WHITE, true, wp)
			v.cam_d8 = r
			v.position = Vector2(c * CW + CW / 2, r * CH + CH - 26)
			var t := 0.0
			var dir := Vector2(sin(r * PI / 4.0), cos(r * PI / 4.0))
			if mode == "hit":
				v.rig.alert = 1.0
				for i in 60:
					v._process(0.0166)
				v.attack(0.33 / 0.5)
			var hit := false
			while t < times[c] - 0.001:
				var dt := minf(1.0 / 60.0, times[c] - t)
				t += dt
				if mode == "run":
					v.last_gp = v.global_position - (dir * 150.0 * dt if t < 0.92 else Vector2.ZERO)
					v.set_pose(0, 1 if t < 0.92 else 0)
				if mode == "hit":
					if t > 0.5 and v.kind == 3:
						v.set_pose(0, 0)
					if t >= 0.2 and not hit:
						hit = true
						v.weapon_hit()
				v._process(dt)
			if times[c] == 0.0:
				v._process(0.001)
			if mode == "hit" and v.rig.trail.size() > 2:
				var pl := Line2D.new()
				pl.width = 1.0
				pl.default_color = Color(1, 1, 0.9, 0.7)
				for q in v.rig.trail:
					pl.add_point(q[1])
				v.add_child(pl)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("/tmp/wp_%s_%s_%s.png" % [sex, wp, mode])
	vp.queue_free()
