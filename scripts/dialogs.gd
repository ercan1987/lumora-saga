class_name Dialogs
extends RefCounted
## NPC-Gespräche: Jobwechsel, Läden, Schmied, Reisedienst, Heilerin, Wache.

const STARTER := {
	"swordman": ["wp_shortsword", 1], "mage": ["wp_rod", 1], "archer": ["wp_bow", 1],
	"acolyte": ["wp_club", 1], "thief": ["wp_knife", 1], "merchant": ["wp_hatchet", 1],
	"knight": ["wp_glaive", 1], "wizard": ["wp_wand", 1], "hunter": ["wp_compbow", 1],
	"priest": ["wp_mace", 1], "assassin": ["wp_jur", 1], "blacksmith": ["wp_battleaxe", 1],
	"crusader": ["sh_buckler", 1], "sage": ["wp_book", 1], "bard": ["wp_violin", 1], "dancer": ["wp_rope", 1],
	"monk": ["wp_waghnak", 1], "rogue": ["wp_saber", 1], "alchemist": ["wp_battleaxe", 1],
}
var world
var ui
var tip_i = 0


func start(id: String, w, u) -> void:
	world = w
	ui = u
	call("_" + id)


func _name(id: String) -> String:
	return NPC.INFO[id].name


# ---------------------------------------------------------------- Elva
func _elva() -> void:
	var n = _name("elva")
	var j: Dictionary = Game.job()
	var opts: Array = []
	var text = ""
	if Game.P.job == "novice":
		if int(Game.P.jlv) >= 10 and Game.skill_lv("nv_basic") >= 9:
			text = "Du hast die Grundausbildung gemeistert, %s. Welchen Weg möchtest du einschlagen?" % Game.P.name
			opts = ["Jobwechsel", "Status & Skills zurücksetzen", "Tschüss"]
		else:
			text = "Willkommen in Lumora! Um einen Beruf zu wählen, brauchst du Job-Level 10 und die Fähigkeit Grundausbildung auf Lv 9.\n\nTipp: Skillpunkte verteilst du im Skill-Fenster (K)."
			opts = ["Erzähl mir von den Berufen", "Status & Skills zurücksetzen", "Tschüss"]
	elif j.tier == 1:
		if int(Game.P.jlv) >= 40:
			text = "Du bist als %s weit gekommen. Bereit für die nächste Stufe?" % j.name
			opts = ["Jobwechsel", "Status & Skills zurücksetzen", "Tschüss"]
		else:
			text = "Ab Job-Level 40 kannst du deinen zweiten Beruf wählen. Du bist auf Job-Level %d." % Game.P.jlv
			opts = ["Erzähl mir von den Berufen", "Status & Skills zurücksetzen", "Tschüss"]
	elif j.tier == 2 and Game.can_rebirth():
		text = "Du hast den Gipfel erreicht, %s – Basis-Level 99 und Job-Level 50. Wie die Legenden von Valhalla kannst du wiedergeboren werden: Du beginnst neu als Novize, aber stärker (100 Statuspunkte, +25%% HP und SP) und kannst danach zum %s aufsteigen." % [j.name, DB.JOBS[DB.TRANS[Game.P.job]].name]
		opts = ["Wiedergeburt", "Status & Skills zurücksetzen", "Tschüss"]
	elif j.tier == 2:
		text = "Ein wahrer %s! Mit Basis-Level 99 und Job-Level 50 kannst du bei mir wiedergeboren werden und ein transzendenter Held werden." % j.name
		opts = ["Status & Skills zurücksetzen", "Tschüss"]
	else:
		text = "Ein transzendenter %s! Die Kristallhöhle im Osten der Wüste birgt einen uralten Wyrm. Bist du stark genug?" % j.name
		opts = ["Status & Skills zurücksetzen", "Tschüss"]
	ui.dialog(n, text, opts, func(i):
		var o: String = opts[i] if i >= 0 else "Tschüss"
		if o == "Jobwechsel":
			_job_menu()
		elif o == "Wiedergeburt":
			ui.dialog(n, "Bist du sicher? Du verlierst Level, Statuswerte und Skills und beginnst als Novize neu. Deine Ausrüstung und dein Gold behältst du.", ["Ja, wiedergeboren werden!", "Lieber nicht"], func(k):
				if k == 0:
					_do_rebirth()
				else:
					ui.close_dialog())
		elif o == "Erzähl mir von den Berufen":
			_job_info(0)
		elif o == "Status & Skills zurücksetzen":
			_reset()
		else:
			ui.close_dialog())


func _do_rebirth() -> void:
	Game.rebirth()
	world.player.refresh_look()
	Audio.jingle("mvp")
	var f = FX.make(world.fx_layer, "levelup", world.player.position)
	f.life = 2.0
	world.float_text(Vector3(world.player.position.x, world.player.position.y, 95), "Wiedergeburt!", Color(1, 0.95, 0.6), 1.8)
	Game.msg.emit("Du wurdest wiedergeboren! Verteile deine 100 Statuspunkte (C).", Color(1, 0.9, 0.5))
	world.mp.announce("%s wurde wiedergeboren!" % Game.P.name)
	Game.save_game()
	ui.dialog(_name("elva"), "Willkommen zurück im Leben, %s. Dein Weg führt dich wieder über %s – und am Ende zum %s." % [Game.P.name, DB.JOBS[Game._first_job_of(Game.P.prev_job)].name, DB.JOBS[DB.TRANS[Game.P.prev_job]].name], [], func(_k): ui.close_dialog())


func _nexts() -> Array:
	## Nach der Wiedergeburt: derselbe Weg, aber als 2. Beruf die transzendente Klasse.
	var nexts: Array = Game.job().next
	if bool(Game.P.get("reborn", false)) and DB.JOBS.has(str(Game.P.get("prev_job", ""))):
		var prev: String = Game.P.prev_job
		if Game.P.job == "novice":
			return [Game._first_job_of(prev)]
		if int(Game.job().tier) == 1:
			return [DB.TRANS[prev]]
	return nexts


func _job_menu() -> void:
	var nexts: Array = _nexts()
	var opts: Array = []
	for k in nexts:
		opts.append(DB.JOBS[k].name)
	opts.append("Zurück")
	ui.dialog(_name("elva"), "Wähle deinen Beruf:", opts, func(i):
		if i < 0 or i >= nexts.size():
			_elva()
			return
		var jid: String = nexts[i]
		var jd: Dictionary = DB.JOBS[jid]
		ui.dialog(_name("elva"), "%s\n\n%s\n\nWaffen: %s\n\nBist du sicher? Dies ist endgültig." % [jd.name, jd.desc, _weapons(jid)],
			["Ja, ich werde %s!" % jd.name, "Zurück"], func(k):
				if k == 0:
					_do_change(jid)
				else:
					_job_menu()))


func _weapons(jid: String) -> String:
	var a: Array = []
	for w in DB.JOBS[jid].weapons:
		a.append(DB.WEAPON_NAMES[w])
	return ", ".join(a)


func _do_change(jid: String) -> void:
	Game.change_job(jid)
	world.player.refresh_look()
	Audio.jingle("jobchange")
	var f = FX.make(world.fx_layer, "levelup", world.player.position)
	f.life = 1.6
	world.float_text(Vector3(world.player.position.x, world.player.position.y, -(-95)), "Jobwechsel!", Color(1, 0.9, 0.3), 1.5)
	if STARTER.has(jid):
		Game.add_item(STARTER[jid][0], 1, false)
		if jid == "alchemist":
			Game.add_item("m_bowl", 20, false)
			Game.add_item("m_bottle", 10, false)
			Game.add_item("m_redherb", 10, false)
		if jid == "blacksmith":
			Game.add_item("m_ironore", 10, false)
		if jid in ["archer", "hunter", "sniper"]:
			Game.add_item("am_arrow", 500, false)
			Game.P.ammo = "am_arrow"
	Game.add_item("pot_orange", 10, false)
	Game.msg.emit("Du bist jetzt %s! Elva schenkt dir eine Waffe und Tränke." % DB.JOBS[jid].name, Color(1, 0.9, 0.4))
	Game.save_game()
	ui.dialog(_name("elva"), "Herzlichen Glückwunsch, %s! Ich habe dir eine Waffe ins Inventar gelegt. Rüste sie im Inventar (I) aus." % DB.JOBS[jid].name, [], func(_i): ui.close_dialog())


func _job_info(i: int) -> void:
	var list = ["swordman", "mage", "archer", "acolyte", "thief", "merchant"]
	var jid: String = list[i]
	var jd: Dictionary = DB.JOBS[jid]
	var nn: Array = []
	for nx in jd.next:
		nn.append(DB.JOBS[nx].name)
	var nxt: String = " oder ".join(nn)
	ui.dialog(_name("elva"), "%s, später %s\n\n%s\nWaffen: %s" % [jd.name, nxt, jd.desc, _weapons(jid)],
		["Weiter", "Zurück"], func(k):
			if k == 0:
				_job_info((i + 1) % list.size())
			else:
				_elva())


func _reset() -> void:
	var cost = 5000
	ui.dialog(_name("elva"), "Ich kann deine Statuspunkte und Skillpunkte zurücksetzen, damit du sie neu verteilen kannst. Das kostet %d Gold." % cost,
		["Zurücksetzen (%d Gold)" % cost, "Lieber nicht"], func(i):
			if i != 0:
				_elva()
				return
			if int(Game.P.gold) < cost:
				ui.dialog(_name("elva"), "Du hast nicht genug Gold.", [], func(_k): ui.close_dialog())
				return
			Game.P.gold = int(Game.P.gold) - cost
			Audio.ui("ui_coin", -3.0)
			var refund = 0
			for k in Game.P.stats:
				var v = int(Game.P.stats[k])
				for x in range(1, v):
					refund += Game.stat_cost(x)
				Game.P.stats[k] = 1
			Game.P.spoints = int(Game.P.spoints) + refund
			var sk = 0
			for id in Game.P.skills.keys():
				if id == "nv_firstaid":
					continue
				if id == "nv_basic" and Game.P.job != "novice":
					continue
				sk += int(Game.P.skills[id])
				Game.P.skills.erase(id)
			Game.P.skpoints = int(Game.P.skpoints) + sk
			Game.calc()
			ui.dialog(_name("elva"), "Erledigt! Du hast jetzt %d Status- und %d Skillpunkte zu verteilen." % [Game.P.spoints, Game.P.skpoints], [], func(_k): ui.close_dialog()))


# ---------------------------------------------------------------- Mira
func _mira() -> void:
	ui.dialog(_name("mira"), "Tränke, Flügel, Federn – alles, was ein Abenteurer braucht! Und für Tierfreunde: Zähmungsköder und Futter.", ["Kaufen", "Tierbedarf", "Verkaufen", "Wie zähme ich ein Haustier?", "Tschüss"], func(i):
		if i == 0:
			ui.open_shop(DB.SHOP_TOOLS, _name("mira"))
		elif i == 1:
			ui.open_shop(DB.SHOP_PET, _name("mira"))
		elif i == 2:
			ui.open_shop([], _name("mira"))
		elif i == 3:
			ui.dialog(_name("mira"), "Jedes zähmbare Monster mag einen bestimmten Köder – Gelblobs lieben unreife Äpfel, Waldwölfe saftige Knochen. Benutze den Köder und tippe auf das Monster. Je erschöpfter es ist, desto eher vertraut es dir. Aus dem Ei schlüpft dann dein Begleiter. Füttere ihn regelmäßig mit seinem Lieblingsfutter, dann wird er treu und hilft dir im Kampf!", [], func(_k): _mira())
		else:
			ui.close_dialog())


# ---------------------------------------------------------------- Borin
func _borin() -> void:
	ui.dialog(_name("borin"), "Hrmpf. Gute Waffen, solide Rüstungen. Und mit Lumenerz mache ich deine Ausrüstung stärker – wenn das Glück mitspielt.",
		["Ausrüstung kaufen", "Material kaufen", "Verkaufen", "Verfeinern", "Wie funktionieren Karten?", "Schmieden & Brauen?", "Tschüss"], func(i):
			if i == 0:
				ui.open_shop(DB.SHOP_SMITH, _name("borin"))
			elif i == 1:
				ui.open_shop(DB.SHOP_MATERIAL, _name("borin"))
			elif i == 2:
				ui.open_shop([], _name("borin"))
			elif i == 3:
				ui.open_refine()
			elif i == 4:
				ui.dialog(_name("borin"), "Monster lassen manchmal Karten fallen. Ausrüstung mit freien Slots [n] kann Karten aufnehmen. Wähle im Inventar die Karte und tippe auf »Einsetzen«. Achtung: Karten bleiben für immer drin!\n\nManche Karten wirken zusammen stärker – ein Kartenset. Schau in die Beschreibung einer Karte.", [], func(_k): _borin())
			elif i == 5:
				ui.dialog(_name("borin"), "Schmiede härten Eisenerz zu Eisen, Eisen und Kohle zu Stahl – und schmieden daraus Waffen. Mit einem Elementherz bekommt die Waffe ein Element, jedes Korn Sternenstaub macht sie stärker. Dein Name steht dann auf der Klinge!\n\nAlchemisten brauen mit Mischschale, Kräutern und leeren Flaschen Tränke, Säure- und Brandflaschen.", [], func(_k): _borin())
			else:
				ui.close_dialog())


# ---------------------------------------------------------------- Lia
func _lia() -> void:
	ui.dialog(_name("lia"), "Willkommen beim Lumora-Reisedienst – wie die Kafra-Damen im Königreich! Ich speichere deinen Punkt, verwahre deine Sachen im Lager und bringe dich an bekannte Orte.",
		["Hier speichern", "Teleport", "Lager öffnen (40 Gold)", "Handwagen mieten (800 Gold)", "Tschüss"], func(i):
			if i == 0:
					var t: Vector2i = world.player.tile()
					Game.P.save_map = world.map_id
					Game.P.save_x = t.x
					Game.P.save_y = t.y
					Game.save_game()
					Audio.ui("ui_learn", -3.0)
					ui.dialog(_name("lia"), "Dein Speicherpunkt ist jetzt hier in Lumora.", [], func(_k): ui.close_dialog())
			elif i == 1:
				_teleport()
			elif i == 2:
				if int(Game.P.gold) < 40:
					ui.dialog(_name("lia"), "Die Lagergebühr beträgt 40 Gold.", [], func(_k): ui.close_dialog())
					return
				Game.P.gold = int(Game.P.gold) - 40
				Audio.ui("ui_open", -4.0)
				ui.close_dialog()
				ui.open_storage()
			elif i == 3:
				if not world.trade.can_cart():
					ui.dialog(_name("lia"), "Handwagen vermiete ich nur an Händler, die gelernt haben, einen zu ziehen (Fähigkeit »Handwagen«).", [], func(_k): ui.close_dialog())
				elif Game.P.has_cart:
					ui.dialog(_name("lia"), "Du hast doch schon einen Handwagen! Öffne ihn mit W.", [], func(_k): ui.close_dialog())
				elif world.trade.rent_cart():
					ui.dialog(_name("lia"), "Bitte sehr, dein Handwagen! Pass gut darauf auf. Öffnen kannst du ihn mit W.", [], func(_k): ui.close_dialog())
				else:
					ui.close_dialog()
			else:
				ui.close_dialog())


func _teleport() -> void:
	var dests: Array = []
	for m in Game.P.seen_maps:
		if m != world.map_id and DB.MAPS.has(m):
			dests.append(m)
	if dests.is_empty():
		ui.dialog(_name("lia"), "Ich kann dich nur an Orte bringen, die du schon besucht hast.", [], func(_k): ui.close_dialog())
		return
	var cost = 600
	var opts: Array = []
	for m in dests:
		opts.append("%s (%d Gold)" % [DB.MAPS[m].name, cost])
	opts.append("Zurück")
	ui.dialog(_name("lia"), "Wohin möchtest du?", opts, func(i):
		if i < 0 or i >= dests.size():
			_lia()
			return
		if int(Game.P.gold) < cost:
			ui.dialog(_name("lia"), "Dafür reicht dein Gold nicht.", [], func(_k): ui.close_dialog())
			return
		Game.P.gold = int(Game.P.gold) - cost
		ui.close_dialog()
		var dest: String = dests[i]
		world.call_deferred("load_map", dest, DB.MAPS[dest].exits[0].to))


# ---------------------------------------------------------------- Sana
func _sana() -> void:
	ui.dialog(_name("sana"), "Möge das Licht dich behüten. Soll ich dich heilen und segnen?", ["Ja, bitte", "Nein danke"], func(i):
		if i == 0:
			Game.P.hp = Game.D.maxhp
			Game.P.sp = Game.D.maxsp
			Game.status.clear()
			Game.add_buff("ac_warmth", 240, {"hpregen": 6, "spregen": 3, "def": 3})
			Game.add_buff("ac_swift", 240, {"move": 15, "flee": 6})
			FX.make(world.fx_layer, "heal", world.player.position)
			Audio.ui("heal", -2.0)
			get_tree_timer(0.6, func(): Audio.ui("buff", -3.0))
			var f = FX.make(world.fx_layer, "buff", world.player.position)
			f.color = Color(1, 0.95, 0.6)
			Game.msg.emit("Sana heilt dich und schenkt dir Kerzenwärme und flinkes Licht.", Color(0.7, 1, 0.8))
			Game.changed.emit()
		ui.close_dialog())


# ---------------------------------------------------------------- Tomas
const TIPS := [
	"Östlich der Stadt liegen die Lumora-Wiesen. Gelblobs und Hasen sind ideal für Anfänger (Lv 1–10).",
	"Hinter den Wiesen beginnt der Flüsterwald. Waldwölfe und Stachelbienen greifen von selbst an! (Lv 12–25)",
	"Südlich der Stadt liegt die Glutsandwüste. Skelettkrieger sind untot – Heilung und Feuer schaden ihnen sehr. (Lv 25–40)",
	"Elemente zählen! Feuer schlägt Erde, Wasser schlägt Feuer, Wind schlägt Wasser, Erde schlägt Wind. Geister nehmen kaum normalen Schaden.",
	"Waffengrößen zählen auch: Dolche sind gut gegen kleine, Äxte und Speere gegen große Monster.",
	"Sitzt du (X), regenerierst du doppelt so schnell. Dafür brauchst du Grundausbildung Lv 3.",
	"Ganz tief in der Kristallhöhle haust der Kristallwyrm – ein MVP-Boss. Nimm genug Tränke mit!",
	"Wirst du besiegt, verlierst du 1% deiner Base-EXP (Novizen nicht) und erwachst am Speicherpunkt.",
]


func _rado() -> void:
	ui.dialog(_name("rado"), "Arm locker, Blick nach vorn – und dann aus der Hüfte! Wer die Klinge führt, sammelt mit jedem Treffer Ladung. Heb sie dir für den starken Schlag auf.", ["Wie funktioniert Ladung?", "Ich übe weiter"], func(i):
		if i == 0:
			ui.dialog(_name("rado"), "Jede Berufslinie hat ihre eigene: Glut, Resonanz, Fokus, Andacht, Atem, Schatten oder Schwung. Bis zu fünf Ladungen siehst du oben bei deinen Werten. Skills wie der Glutschlag verbrauchen sie alle auf einmal und treffen dafür viel härter.", [], func(_k): ui.close_dialog())
		else:
			ui.close_dialog())


func _tomas() -> void:
	ui.dialog(_name("tomas"), TIPS[tip_i % TIPS.size()], ["Noch ein Tipp", "Kopfgeld-Aufträge", "Federross-Stall", "Danke"], func(i):
		tip_i += 1
		if i == 0:
			_tomas()
		elif i == 1:
			world.quests.open_board()
		elif i == 2:
			_stable()
		else:
			ui.close_dialog())


func _stable() -> void:
	## Peco-Stall der Stadtwache: wie der Pecopeco-Züchter in Prontera.
	if Game.skill_lv("kn_riding") <= 0:
		ui.dialog(_name("tomas"), "Federrösser vermieten wir nur an Sonnenklingen, die das Reiten gelernt haben (Fähigkeit »Federrossreiten«).", [], func(_k): _tomas())
		return
	if not bool(Game.P.get("has_peco", false)):
		ui.dialog(_name("tomas"), "Ein prächtiges Federross für eine Sonnenklinge! Miete: 2.500 Gold. Auf ihm läufst du schneller und trägst mehr – nur das Zuschlagen dauert etwas länger, bis du die Reitkunst beherrschst.", ["Federross mieten (2.500 Gold)", "Zurück"], func(k):
			if k == 0:
				if int(Game.P.gold) < 2500:
					ui.dialog(_name("tomas"), "Dafür reicht dein Gold nicht.", [], func(_k2): _tomas())
					return
				Game.P.gold = int(Game.P.gold) - 2500
				Game.P.has_peco = true
				set_riding(true)
				ui.dialog(_name("tomas"), "Aufgesessen! Absteigen und wieder aufsteigen kannst du im Menü.", [], func(_k2): ui.close_dialog())
			else:
				_tomas())
		return
	ui.dialog(_name("tomas"), "Dein Federross wartet schon.", ["Aufsitzen" if not Game.riding() else "Absitzen", "Federross zurückgeben", "Zurück"], func(k):
		if k == 0:
			set_riding(not Game.riding())
			ui.close_dialog()
		elif k == 1:
			set_riding(false)
			Game.P.has_peco = false
			ui.dialog(_name("tomas"), "Danke, wir kümmern uns gut um ihn.", [], func(_k2): ui.close_dialog())
		else:
			_tomas())


func set_riding(on: bool) -> void:
	if on and (Game.skill_lv("kn_riding") <= 0 or not bool(Game.P.get("has_peco", false))):
		return
	Game.P.riding = on
	Game.calc()
	Audio.ui("pet_happy" if on else "pet_return", -2.0)
	Game.msg.emit("Du sitzt auf deinem Federross." if on else "Du bist abgestiegen.", Color(1, 0.9, 0.55))
	Game.changed.emit()


func get_tree_timer(t: float, cb: Callable) -> void:
	world.get_tree().create_timer(t).timeout.connect(cb)
