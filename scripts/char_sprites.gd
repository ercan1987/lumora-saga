extends Node
## Setzt Charakter-Spritesheets zusammen: Körper + eingefärbte Kleidung + eingefärbte Haare
## + die individuelle Waffe in jedem Frame an der Hand (Anker aus base.json).
## Gerendert wird einmal auf der Grafikkarte (SubViewport), danach als ImageTexture gecacht.

const FW := 184
const FH := 132
const FOOT := 112
const CX := 92
const COLS := 16
const ROWS := 3
const COL_NAMES := ["idle0", "idle1", "w0", "w1", "w2", "w3", "w4", "w5", "a0", "a1", "a2", "a3", "a4", "a5", "sit", "hurt"]
const ROW_NAMES := ["down", "left", "up"]

## Kleidungsfarbe je Beruf / NPC (Novize behält die Originalfarben)
const CLOTH := {
	"novice": null,
	"swordman": Color(0.42, 0.55, 0.85), "mage": Color(0.62, 0.42, 0.85), "archer": Color(0.5, 0.78, 0.45),
	"acolyte": Color(0.95, 0.95, 1.0), "thief": Color(0.45, 0.42, 0.55), "merchant": Color(0.95, 0.66, 0.36),
	"knight": Color(0.75, 0.8, 0.92), "wizard": Color(0.32, 0.38, 0.85), "hunter": Color(0.42, 0.7, 0.4),
	"priest": Color(1.0, 0.98, 0.95), "assassin": Color(0.5, 0.34, 0.6), "blacksmith": Color(0.8, 0.52, 0.36),
	"npc_elder": Color(0.7, 0.36, 0.3), "npc_shop": Color(0.38, 0.75, 0.75), "npc_smith": Color(0.6, 0.45, 0.34),
	"lordknight": Color(0.95, 0.82, 0.5), "highwizard": Color(0.5, 0.22, 0.58), "sniper": Color(0.28, 0.5, 0.36),
	"highpriest": Color(1.0, 0.9, 0.66), "assassincross": Color(0.72, 0.2, 0.26), "whitesmith": Color(0.96, 0.96, 1.0),
	"npc_guide": Color(0.95, 0.45, 0.62), "npc_guard": Color(0.72, 0.75, 0.85), "npc_healer": Color(0.95, 0.97, 1.0),
	"crusader": Color(0.92, 0.92, 0.98), "sage": Color(0.42, 0.62, 0.5), "bard": Color(0.32, 0.62, 0.66), "dancer": Color(0.95, 0.5, 0.62),
	"monk": Color(0.86, 0.56, 0.3), "rogue": Color(0.38, 0.46, 0.4), "alchemist": Color(0.86, 0.84, 0.74),
	"paladin": Color(1.0, 0.88, 0.62), "professor": Color(0.32, 0.36, 0.6), "clown": Color(0.85, 0.32, 0.4), "gypsy": Color(0.6, 0.3, 0.75),
	"champion": Color(0.92, 0.36, 0.26), "stalker": Color(0.26, 0.28, 0.36), "creator": Color(0.98, 0.98, 1.0),
}
## Standardwaffen für NPCs
const NPC_WEAPON := {"npc_guard": "wp_spear", "npc_smith": "wp_hatchet", "npc_healer": "wp_wand", "npc_elder": "wp_arcane"}

## Neue Figuren ("chars8"): 8 gezeichnete Richtungen je Beruf und Geschlecht.
## Bildbogen assets/chars8/<look>_<f|m>.png aus tools/chars8/build.py, Zeilen = Richtungen,
## Spalten = Stehen (2), Gehen (bis 9), Angriff (bis 9), Sitzen. Fehlt ein Bogen, gilt die alte Figur.
const COLS8 := 21
const ROWS8 := 8
const DIRS8 := ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const WALK8 := 2
const ATK8 := 11
const SIT8 := 20

var sets8: Dictionary = {}
var meta: Dictionary = {}
var wmeta: Dictionary = {}
var cache: Dictionary = {}
var queue: Array = []
var busy := false


func _ready() -> void:
	meta = _json("res://assets/chars_hd/base.json")
	wmeta = _json("res://assets/weapons/weapons.json")
	sets8 = _json("res://assets/chars8/sets.json")


func _json(p: String) -> Dictionary:
	var f = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func weapon_for(job_or_sheet: String) -> String:
	return NPC_WEAPON.get(job_or_sheet, "")


## Name der 8-Richtungen-Figur für ein Aussehen ("knight#f") oder "" für die alte Darstellung
func set8(look_name: String) -> String:
	var parts := look_name.split("#")
	var look: String = str(DB.JOBS.get(parts[0], {}).get("base", parts[0]))
	var id := look + ("_" + parts[1] if parts.size() > 1 else "")
	return id if sets8.has(id) else ""


## Anzahl der Geh- bzw. Angriffsbilder einer 8-Richtungen-Figur
func count8(id: String, what: String) -> int:
	return int(sets8.get(id, {}).get(what, 1))


func sheet(job: String, hair: Color, weapon: String = "", equip: Array = []) -> ImageTexture:
	## Liefert sofort eine Textur; ihr Inhalt wird gefüllt, sobald das Rendern fertig ist.
	## equip: sichtbare Ausrüstung (Kopf, Umhang, Schild) – wie die Headgears in Ragnarok
	var key = "%s|%s|%s|%s" % [job, hair.to_html(), weapon, ",".join(equip)]
	if cache.has(key):
		return cache[key]
	var is8 := set8(job) != ""
	var img = Image.create(FW * (COLS8 if is8 else COLS), FH * (ROWS8 if is8 else ROWS), false, Image.FORMAT_RGBA8)
	var t = ImageTexture.create_from_image(img)
	cache[key] = t
	queue.append([key, job, hair, weapon, equip.duplicate()])
	if not busy:
		_work()
	return t


func _layer_path(job: String, layer: String) -> String:
	## Eigenes Sheet je Beruf möglich: assets/chars_hd/<job>.png (+ _hair/_cloth)
	var own = "res://assets/chars_hd/%s%s.png" % [job, layer]
	if ResourceLoader.exists(own):
		return own
	return "res://assets/chars_hd/base%s.png" % layer


func _work() -> void:
	busy = true
	while not queue.is_empty():
		var q = queue.pop_front()
		if set8(q[1]) != "":
			await _render8(q[0], set8(q[1]), q[3])
		else:
			await _render(q[0], str(q[1]).split("#")[0], q[2], q[3], q[4])
	busy = false


func _eq_path(id: String) -> String:
	var p = "res://assets/chars_hd/equip_%s.png" % id
	return p if ResourceLoader.exists(p) else ""


func _render(key: String, job: String, hair: Color, weapon: String, equip: Array = []) -> void:
	var vp = SubViewport.new()
	vp.size = Vector2i(FW * COLS, FH * ROWS)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var bw: int = int(meta.get("frame_w", 124))
	var bh: int = int(meta.get("frame_h", 102))
	var bfoot: int = int(meta.get("foot_y", 97))
	var ox = CX - bw / 2
	var oy = FOOT - bfoot
	# Transzendente Berufe tragen das Kostüm ihres Grundberufs in eigenen Farben
	var cj: String = job
	var look: String = str(DB.JOBS.get(job, {}).get("base", job))
	var layers = [[_layer_path(look, ""), Color.WHITE]]
	var cc = CLOTH.get(cj)
	if cc != null:
		layers.append([_layer_path(look, "_cloth"), cc])
	else:
		layers.append([_layer_path(look, "_cloth"), Color(0.7, 0.6, 0.44)])
	layers.append([_layer_path(look, "_hair"), hair])
	var cos = "res://assets/chars_hd/costume_%s.png" % look
	if ResourceLoader.exists(cos):
		layers.append([cos, Color.WHITE])
	var head = ""
	var face: Array = []
	for e in equip:
		if str(e).begins_with("gm_") and _eq_path(e) != "":
			layers.append([_eq_path(e), Color.WHITE])
		if str(e).begins_with("hd_") and _eq_path(e) != "":
			# Kopf oben ersetzt den Berufshut, Mitte/unten (Brille, Maske, Pfeife) liegen zusätzlich darüber
			if str(DB.item(e).get("slot", "head")) == "head":
				head = _eq_path(e)
			else:
				face.append(_eq_path(e))
	if head != "":
		layers.append([head, Color.WHITE])
	elif ResourceLoader.exists("res://assets/chars_hd/costume_%s_hat.png" % look):
		layers.append(["res://assets/chars_hd/costume_%s_hat.png" % look, Color.WHITE])
	for fp in face:
		layers.append([fp, Color.WHITE])
	for e in equip:
		if str(e).begins_with("sh_") and _eq_path(e) != "":
			layers.append([_eq_path(e), Color.WHITE])
	var wtex: Texture2D = null
	var wm: Dictionary = {}
	# Spätere Waffen ohne eigenes Bild leihen sich das Bild einer verwandten Waffe ("sprite")
	if weapon != "" and DB.ITEMS.has(weapon):
		weapon = str(DB.ITEMS[weapon].get("sprite", weapon))
	if weapon != "" and ResourceLoader.exists("res://assets/weapons/%s.png" % weapon):
		wtex = load("res://assets/weapons/%s.png" % weapon)
		wm = wmeta.get(weapon, {})
	var anchors: Dictionary = meta.get("anchors", {})
	# Körperbewegung beim Angriff nach vorne/hinten (dort gibt es keine eigenen Angriffsbilder)
	var lunge = [Vector2(0, 1), Vector2(0, -3), Vector2(0, -4), Vector2(0, 2), Vector2(0, 3), Vector2(0, 1)]
	for r in ROWS:
		for c in COLS:
			var base = Vector2(c * FW + ox, r * FH + oy)
			if r != 1 and c >= 8 and c <= 13:
				base += lunge[c - 8]
			var an: Dictionary = anchors.get("%s_%s" % [ROW_NAMES[r], COL_NAMES[c]], {})
			var ws: Sprite2D = null
			if wtex:
				ws = _weapon_sprite(wtex, wm, an, r, c, Vector2(c * FW + CX, r * FH + FOOT))
			if ws and an.get("back", false) or (ws and r == 2 and c < 8):
				vp.add_child(ws)
				ws = null
			for L in layers:
				var s = Sprite2D.new()
				s.texture = load(L[0])
				s.centered = false
				s.region_enabled = true
				s.region_rect = Rect2(c * bw, r * bh, bw, bh)
				s.position = base
				s.modulate = L[1]
				vp.add_child(s)
			if ws:
				vp.add_child(ws)
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	# Halbtransparente Kanten (aus gedrehten Waffen) hart machen
	cache[key].set_image(img)
	vp.queue_free()


## 8-Richtungen-Figur: Körperbild + Waffe an der Hand (Anker aus sets.json: x, y ab Fußpunkt, Winkel, hinten)
func _render8(key: String, id: String, weapon: String) -> void:
	var st: Dictionary = sets8[id]
	var bw: int = int(st.cell[0])
	var bh: int = int(st.cell[1])
	var body: Texture2D = load("res://assets/chars8/%s.png" % id)
	var vp = SubViewport.new()
	vp.size = Vector2i(FW * COLS8, FH * ROWS8)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var wtex: Texture2D = null
	var wm: Dictionary = {}
	if weapon != "" and DB.ITEMS.has(weapon):
		weapon = str(DB.ITEMS[weapon].get("sprite", weapon))
	if weapon != "" and ResourceLoader.exists("res://assets/weapons/%s.png" % weapon):
		wtex = load("res://assets/weapons/%s.png" % weapon)
		wm = wmeta.get(weapon, {})
	var anchors: Dictionary = st.get("anchors", {})
	for r in ROWS8:
		for c in COLS8:
			var origin := Vector2(c * FW + CX, r * FH + FOOT)
			var an = anchors.get("%s_%d" % [DIRS8[r], c])
			var ws: Sprite2D = null
			if wtex and an is Array:
				ws = _weapon8(wtex, wm, an, origin, c >= ATK8 and c < SIT8, r)
			if ws and int(an[3]) == 1:
				vp.add_child(ws)
				ws = null
			var s = Sprite2D.new()
			s.texture = body
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2(c * bw, r * bh, bw, bh)
			s.position = origin - Vector2(bw / 2, int(st.foot))
			vp.add_child(s)
			if ws:
				vp.add_child(ws)
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	cache[key].set_image(img)
	vp.queue_free()


func _weapon8(tex: Texture2D, wm: Dictionary, an: Array, origin: Vector2, attack: bool, r: int) -> Sprite2D:
	var s = Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = -Vector2(float(wm.get("px", tex.get_width() / 2.0)), float(wm.get("py", tex.get_height() - 6)))
	var a: float = float(an[2])
	var hold: String = str(wm.get("hold", "blade"))
	var side := -1.0 if r >= 5 else 1.0
	if not attack and hold == "pole":
		a = 8.0 * side
	elif hold == "bow":
		a = 12.0 * side
	s.rotation = deg_to_rad(a)
	s.position = origin + Vector2(float(an[0]), float(an[1]))
	return s


func _weapon_sprite(tex: Texture2D, wm: Dictionary, an: Dictionary, r: int, c: int, hand_origin: Vector2) -> Sprite2D:
	if an.is_empty():
		return null
	var s = Sprite2D.new()
	s.texture = tex
	s.centered = false
	var piv = Vector2(float(wm.get("px", tex.get_width() / 2.0)), float(wm.get("py", tex.get_height() - 6)))
	s.offset = -piv
	var hold: String = str(wm.get("hold", "blade"))
	var a: float = float(an.get("a", 0.0))
	var attack = c >= 8 and c <= 13
	var left = r == 1
	var L: float = piv.y
	if hold == "bow":
		a = 0.0 if not attack else (-12.0 if left else 12.0)
	elif hold == "pole" and not attack:
		a = -10.0 if left else 10.0
		if r == 0:
			a = -14.0
		elif r == 2:
			a = 14.0
	elif hold == "pole" and attack and r != 1:
		a = clamp(a, -60.0, 60.0) if abs(a) <= 90 else (a - 180.0 if a > 0 else a + 180.0) * 0.5
	if hold != "bow":
		# Spitze darf nicht in den Boden ragen: sonst nach oben spiegeln
		var dir = Vector2(sin(deg_to_rad(a)), -cos(deg_to_rad(a)))
		var tip_y = float(an.get("y", 0.0)) + dir.y * L
		if tip_y > -3.0:
			a = 180.0 - a
	s.rotation = deg_to_rad(a)
	s.position = hand_origin + Vector2(float(an.get("x", 0.0)), float(an.get("y", 0.0)))
	return s
