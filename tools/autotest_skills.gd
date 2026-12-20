extends Node
## Skillbäume aller Berufe abfotografieren und neue Skills einmal auslösen.
var main
var t := 0.0
var step := 0
var jobs := ["swordman", "mage", "archer", "acolyte", "thief", "merchant", "knight", "wizard", "hunter", "priest", "assassin", "blacksmith",
	"crusader", "sage", "bard", "dancer", "monk", "rogue", "alchemist",
	"lordknight", "highwizard", "sniper", "highpriest", "assassincross", "whitesmith", "paladin", "professor", "clown", "gypsy", "champion", "stalker", "creator"]


func _ready() -> void:
	main = get_parent()


func _w():
	for c in main.get_children():
		if c is World:
			return c
	return null


func _process(d: float) -> void:
	t += d
	if t < 0.8:
		return
	t = 0
	var w = _w()
	if step == 0:
		Game.delete_save()
		Game.new_character("Test", 0, {"str": 30, "int": 30, "agi": 20, "luk": 10, "vit": 20, "dex": 30})
		Game.P.map = "wiese"
		Game.P.x = 32
		Game.P.y = 24
		main.title.start_game.emit()
	elif step == 1:
		w.ui.close_dialog()
	elif step >= 2 and step < 2 + jobs.size():
		var j: String = jobs[step - 2]
		Game.P.job = j
		Game.P.blv = 80
		Game.P.skills = {"nv_basic": 9, "nv_firstaid": 1}
		for sk in Game.skill_list():
			if not DB.SKILLS[sk].get("granted", false):
				Game.P.skills[sk] = int(DB.SKILLS[sk].max)
		Game.P.skpoints = 0
		Game.calc()
		Game.P.sp = Game.D.maxsp
		w.ui.skill_tab = j
		w.ui._open_skills()
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/sk_%s.png" % j)
		# jede aktive Fähigkeit einmal benutzen
		var tgt = null
		for m in w.mobs:
			if not m.dead:
				tgt = m
				break
		Game.spheres = 5
		Game.add_item("al_acidbottle", 5, false)
		Game.add_item("al_firebottle", 5, false)
		Game.add_item("pot_red", 5, false)
		Game.add_item("pot_white", 5, false)
		for sk in DB.JOBS[j].skills:
			var s: Dictionary = DB.SKILLS[sk]
			if s.type == "craft":
				w.ui.open_craft(str(s.craft))
				continue
			if s.type == "passive" or s.type == "vending":
				continue
			w.player.skill_delay = 0
			Game.P.sp = Game.D.maxsp
			var lv := Game.skill_lv(sk)
			Game.spheres = 5
			if tgt == null or not is_instance_valid(tgt) or tgt.dead:
				for m in w.mobs:
					if not m.dead:
						tgt = m
						break
			if s.type in ["buff", "aoe_self"] or s.get("self_center", false) or s.get("self", false) or sk == "bs_greed":
				w.finish_cast({"id": sk, "lv": lv, "target": null, "pos": w.player.position})
			elif tgt and is_instance_valid(tgt) and not tgt.dead:
				w.finish_cast({"id": sk, "lv": lv, "target": tgt if not s.type in ["aoe_target", "magic_aoe"] else null, "pos": tgt.position})
		w.player.refresh_look()
		print("SKILLJOB ", j, " ok maxhp=", Game.D.maxhp, " atk=", Game.D.atk, " matk=", Game.D.matk_max)
	elif step == 2 + jobs.size():
		# Wiedergeburt-Ablauf
		Game.P.job = "knight"
		Game.P.blv = 99
		Game.P.jlv = 50
		print("REBIRTH can=", Game.can_rebirth())
		w.dialogs.world = w
		w.dialogs.ui = w.ui
		w.dialogs._do_rebirth()
		print("REBIRTH job=", Game.P.job, " sp=", Game.P.spoints, " reborn=", Game.P.reborn, " nexts=", w.dialogs._nexts())
		Game.change_job(w.dialogs._nexts()[0])
		print("REBIRTH first=", Game.P.job, " nexts=", w.dialogs._nexts())
		Game.change_job(w.dialogs._nexts()[0])
		print("REBIRTH trans=", Game.P.job, " tabs=", w.ui._skill_jobs(), " jobmax=", Game.job().job_max)
	else:
		print("SKILLTEST DONE")
		get_tree().quit()
	step += 1
