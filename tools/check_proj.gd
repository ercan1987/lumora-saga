extends Node
## Prüft, ob Klick-/Namensprojektion (Hauptkamera) mit dem angezeigten Pixelbild übereinstimmt.
var main
var t := 0.0
var done := false


func _ready() -> void:
	main = get_parent()


func _process(d: float) -> void:
	t += d
	if t > 1.0 and not done and main.title != null and is_instance_valid(main.title):
		Game.delete_save()
		Game.new_character("Test", 0, {"str": 5, "int": 5, "agi": 5, "luk": 5, "vit": 5, "dex": 5})
		main.title.start_game.emit()
		done = true
	if t > 4.0:
		var w = null
		for c in main.get_children():
			if c is World:
				w = c
		var v = w.view3d
		var sc = get_viewport().get_visible_rect().size / Vector2(get_window().size)
		for kk in [v._k_min(), v._k_max()]:
			v.pix_k = kk
			v._resize_pixel_render()
			v._process(0.0)
			var P0 = v.to3(w.player.position)
			var a0 = v.cam.unproject_position(P0)
			var b0 = v.lr_cam.unproject_position(P0) * v.pix_k * sc + v.lr_rect.position
			print("ZOOM k=%d diff=%.2f rect=%s want=%s" % [kk, a0.distance_to(b0), v.lr_rect.size, Vector2(v.lr_vp.size) * v.pix_k * sc])
		for yaw in [0.0]:
			v.yaw = yaw
			v.target_yaw = yaw
			v._process(0.0)
			for off in [Vector3(0, 0, 0), Vector3(5, 0, 3), Vector3(-6, 1.5, -4)]:
				var P = v.to3(w.player.position) + off
				var a = v.cam.unproject_position(P)
				var b = v.lr_cam.unproject_position(P) * v.pix_k * sc + v.lr_rect.position
				print("PROJ yaw=%d off=%s main=%s lr=%s diff=%.2f" % [yaw, off, a, b, a.distance_to(b)])
		print("WIN ", get_window().size, " VIS ", get_viewport().get_visible_rect().size, " K ", v.pix_k, " LR ", v.lr_vp.size)
		get_tree().quit()
