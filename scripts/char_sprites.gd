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
var fists: Dictionary = {}       # Bogen-Textur -> kleine Textur mit den Fäusten (Zelle FIST x FIST je Bild)
const FIST := 9
var cache: Dictionary = {}
var queue: Array = []
var busy := false


func _ready() -> void:
	meta = _json("res://assets/chars_hd/base.json")
	wmeta = _json("res://assets/weapons_hd/weapons.json").get("items", {})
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


## Hand der Waffe in einem Bild: [Punkt (Pixelmitte, ab Fußpunkt), verdeckt] oder leer.
## id: 8-Richtungen-Figur oder "" (alte Figur: Spalte nach COL_NAMES, 3 Zeilen, rechts gespiegelt)
const LUNGE := [Vector2(0, 1), Vector2(0, -3), Vector2(0, -4), Vector2(0, 2), Vector2(0, 3), Vector2(0, 1)]


## Seitenangriff der alten Figuren: vordere Faust je Bild (sie führt die Waffe durchgehend)
const SIDE_ATK := [Vector2(-14, -32), Vector2(-27, -28), Vector2(-30, -40), Vector2(-18, -29), Vector2(-25, -37), Vector2(-19, -35)]


func hand(id: String, dir: int, c: int) -> Array:
	if id != "":
		var an = sets8.get(id, {}).get("anchors", {}).get("%s_%d" % [DIRS8[dir], c])
		return [] if an == null else [Vector2(an[0] + 0.5, an[1] + 0.5), int(an[3]) == 1]
	var r: int = 0 if dir == 0 else (2 if dir == 4 else 1)
	var cc := c
	var add := Vector2.ZERO
	if r != 1 and c >= 8 and c <= 13:
		# Von vorn und hinten gibt es keine eigenen Angriffsbilder: Hand bleibt am Körper, der sich vor- und zurückneigt
		cc = 0
		add = LUNGE[c - 8]
	var a: Dictionary = meta.get("anchors", {}).get("%s_%s" % [ROW_NAMES[r], COL_NAMES[clampi(cc, 0, COLS - 1)]], {})
	if a.is_empty():
		return []
	var p := Vector2(floor(float(a.x)) + 0.5, floor(float(a.y)) + 0.5) + add
	if r == 1 and c >= 8 and c <= 13:
		p = SIDE_ATK[c - 8] + Vector2(0.5, 0.5)
	if dir == 2:
		p.x = -p.x
	return [p, false]


## Seite der Waffenhand: 1 = rechte Hand, -1 = linke Hand
func hand_side(id: String, dir: int) -> float:
	if id == "":
		return -1.0 if dir == 6 else 1.0
	var a: Array = sets8.get(id, {}).get("side", [])
	return float(a[dir]) if a.size() > dir else 1.0


## Größe der Waffen an dieser Figur (die neuen Figuren sind kleiner gezeichnet)
func weapon_scale(id: String) -> float:
	return 0.96 if id != "" else 1.0


## Waffe zum Zeichnen: {tex (8-fach), piv (Griff), tip (Länge), style, trail, bow} oder leer
func weapon(id: String) -> Dictionary:
	if id == "" or not DB.ITEMS.has(id):
		return {}
	var spr := id
	if not wmeta.has(spr):
		spr = str(DB.ITEMS[id].get("sprite", id))
	if not wmeta.has(spr):
		return {}
	var m: Dictionary = wmeta[spr]
	var w := {"tex": load("res://assets/weapons_hd/%s.png" % spr), "piv": Vector2(m.piv[0], m.piv[1]), "tip": float(m.tip),
		"style": "crossbow" if spr == "wp_crossbow" else str(DB.ITEMS[id].get("wtype", "sword")), "trail": Color(str(m.get("trail", "ffffff")))}
	if m.has("bow"):
		w["bow"] = m.bow
	return w


## Fäuste aus dem fertigen Bogen ausschneiden: Sie liegen im Spiel über dem Waffengriff.
func _make_fists(key: String, id: String, img: Image) -> void:
	var nc: int = COLS8 if id != "" else COLS
	var nr: int = ROWS8 if id != "" else ROWS
	var out := Image.create(FIST * nc, FIST * nr, false, Image.FORMAT_RGBA8)
	for r in nr:
		for c in nc:
			var hd := hand(id, r if id != "" else [0, 6, 4][r], c)
			if hd.is_empty() or hd[1]:
				continue
			var at := Vector2i(c * FW + CX, r * FH + FOOT) + Vector2i(floor(hd[0].x), floor(hd[0].y))
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if dx * dx + dy * dy <= 7:
						var q := at + Vector2i(dx, dy)
						if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
							out.set_pixel(c * FIST + 4 + dx, r * FIST + 4 + dy, img.get_pixel(q.x, q.y))
	fists[key].set_image(out)


func sheet(job: String, hair: Color, equip: Array = []) -> ImageTexture:
	## Liefert sofort eine Textur; ihr Inhalt wird gefüllt, sobald das Rendern fertig ist.
	## equip: sichtbare Ausrüstung (Kopf, Umhang, Schild) – wie die Headgears in Ragnarok
	## Die Waffe steckt nicht im Bild (weapon_rig.gd / weapon_draw.gd), ein Bogen passt also zu jeder Waffe.
	var key = "%s|%s|%s" % [job.split("#")[0], hair.to_html(), ",".join(equip)]
	var is8 := set8(job) != ""
	if cache.has(key) and not is8:
		return cache[key]
	if is8:
		# Haarfarbe und Ausrüstung stecken nicht im Bild: ein Bogen je Figur genügt
		key = "8|" + set8(job)
		if cache.has(key):
			return cache[key]
	var img = Image.create(FW * (COLS8 if is8 else COLS), FH * (ROWS8 if is8 else ROWS), false, Image.FORMAT_RGBA8)
	var t = ImageTexture.create_from_image(img)
	cache[key] = t
	var ft := ImageTexture.create_from_image(Image.create(FIST * (COLS8 if is8 else COLS), FIST * (ROWS8 if is8 else ROWS), false, Image.FORMAT_RGBA8))
	fists[key] = ft
	t.set_meta("fists", ft)
	queue.append([key, job, hair, equip.duplicate()])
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
			await _render8(q[0], set8(q[1]))
		else:
			await _render(q[0], str(q[1]).split("#")[0], q[2], q[3])
	busy = false


func _eq_path(id: String) -> String:
	var p = "res://assets/chars_hd/equip_%s.png" % id
	return p if ResourceLoader.exists(p) else ""


func _render(key: String, job: String, hair: Color, equip: Array = []) -> void:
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
	for r in ROWS:
		for c in COLS:
			var base = Vector2(c * FW + ox, r * FH + oy)
			if r != 1 and c >= 8 and c <= 13:
				base += LUNGE[c - 8]
			for L in layers:
				var s = Sprite2D.new()
				s.texture = load(L[0])
				s.centered = false
				s.region_enabled = true
				s.region_rect = Rect2(c * bw, r * bh, bw, bh)
				s.position = base
				s.modulate = L[1]
				vp.add_child(s)
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	cache[key].set_image(img)
	_make_fists(key, "", img)
	vp.queue_free()


## 8-Richtungen-Figur: nur der Körper – die Waffe ist ein eigenes Objekt (weapon_rig.gd, character_view.gd)
func _render8(key: String, id: String) -> void:
	var st: Dictionary = sets8[id]
	var bw: int = int(st.cell[0])
	var bh: int = int(st.cell[1])
	var src: Image = load("res://assets/chars8/%s.png" % id).get_image()
	src.convert(Image.FORMAT_RGBA8)
	var img := Image.create(FW * COLS8, FH * ROWS8, false, Image.FORMAT_RGBA8)
	for r in ROWS8:
		for c in COLS8:
			var at := Vector2i(c * FW + CX - bw / 2, r * FH + FOOT - int(st.foot))
			img.blit_rect(src, Rect2i(c * bw, r * bh, bw, bh), at)
	cache[key].set_image(img)
	_make_fists(key, id, img)
