class_name LumoraCatalog
extends Translation
## Übersetzungskatalog, der mehr kann als exakte Treffer – damit alle Texte im Spiel ohne
## Umbau der Aufrufstellen übersetzt werden:
##  1. exakter Treffer
##  2. Formatvorlagen: "Du verlierst %d Base-EXP." erkennt "Du verlierst 12 Base-EXP." und setzt die Werte
##     in die englische Vorlage ein (eingesetzte Namen werden ihrerseits übersetzt)
##  3. mehrzeilige Texte zeilenweise, zusammengesetzte Texte an " · " getrennt
##  4. bekannte Namen innerhalb längerer Texte (z. B. „Sehr starkes Feuer-Breitschwert [2]“)
## Ergebnisse werden zwischengespeichert, weil Godot bei jedem Textwechsel nachfragt.

var exact := {}
var templates: Array = []   # [{re: RegEx, en: String, hint: String}]
var names_re: RegEx
var names := {}
var cache := {}
const LETTER := "A-Za-zÄÖÜäöüß"


func load_json(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return
	exact = d
	var ph := RegEx.create_from_string("%[-+0-9.]*[dsf]|%%")
	var name_keys: Array = []
	for k in exact:
		var key: String = k
		if key.contains("%"):
			var parts: PackedStringArray = []
			var lits: Array = []
			var pos := 0
			var lit_len := 0
			var sgroups: Array = []
			var gi := 0
			for m in ph.search_all(key):
				var lit := key.substr(pos, m.get_start() - pos)
				parts.append(_esc(lit))
				lits.append(lit)
				lit_len += lit.strip_edges().length()
				var tok := m.get_string()
				if tok == "%%":
					parts.append("%")
				elif tok.ends_with("s"):
					parts.append("(.+?)")
					gi += 1
					sgroups.append(gi)
				elif tok.ends_with("f"):
					parts.append("([-+]?[0-9.,]+)")
					gi += 1
				else:
					parts.append("([-+−]?[0-9.,]+)")
					gi += 1
				pos = m.get_end()
			var tail := key.substr(pos)
			parts.append(_esc(tail))
			lits.append(tail)
			lit_len += tail.strip_edges().length()
			if lit_len < 3:
				continue  # reine Platzhalter („%s %d“) wären zu unspezifisch
			var hint := ""
			for l in lits:
				if l.length() > hint.length():
					hint = l
			var re := RegEx.new()
			if re.compile("^" + "".join(parts) + "$") == OK:
				# Chatzeilen: eingesetzter Spielertext bleibt unverändert
				var raw := key.begins_with("[") or key.begins_with("%s: ")
				templates.append({"re": re, "en": str(exact[k]), "hint": hint, "len": lit_len, "raw": raw,
					"sg": sgroups, "dot": key.contains("·"), "nl": key.contains("\n")})
		elif key.length() >= 4 and not key.contains("\n") and key.length() <= 40:
			name_keys.append(key)
	templates.sort_custom(func(a, b): return a.len > b.len)
	name_keys.sort_custom(func(a, b): return a.length() > b.length())
	var alts: PackedStringArray = []
	for k in name_keys:
		names[k] = exact[k]
		var tail := "" if not k.right(1).is_valid_identifier() and not k.right(1) in ["ä", "ö", "ü", "ß"] else "(?![%s])" % LETTER
		alts.append("(?<![%s])%s%s" % [LETTER, _esc(k), tail])
	names_re = RegEx.new()
	names_re.compile("(" + "|".join(alts) + ")")


static func _esc(s: String) -> String:
	var out := ""
	for c in s:
		if "\\^$.|?*+()[]{}/-".contains(c):
			out += "\\" + c
		else:
			out += c
	return out


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if cache.has(s):
		return cache[s]
	var r := tr_text(s)
	if cache.size() > 6000:
		cache.clear()
	var out := StringName(r) if r != s else &""
	cache[s] = out
	return out


func tr_text(s: String, depth: int = 0) -> String:
	if s.is_empty() or depth > 4:
		return s
	if exact.has(s):
		return exact[s]
	# Leerraum am Rand erhalten
	var st := s.strip_edges()
	if st != s and st != "":
		var a := s.find(st)
		return s.substr(0, a) + tr_text(st, depth + 1) + s.substr(a + st.length())
	if not _has_letters(s):
		return s
	for t in templates:
		if t.hint != "" and not s.contains(t.hint.strip_edges()):
			continue
		var m: RegExMatch = t.re.search(s)
		if m and _clean(t, m):
			return _fill(t.en, m, depth, t.raw)
	if s.contains("\n"):
		var lines := s.split("\n")
		for i in lines.size():
			lines[i] = tr_text(lines[i], depth + 1)
		return "\n".join(lines)
	for sep in ["   ·   ", "  ·  ", " · "]:
		if s.contains(sep):
			var ps := s.split(sep)
			for i in ps.size():
				ps[i] = tr_text(ps[i], depth + 1)
			return sep.join(ps)
	return _names(s)


## Ein Platzhalter darf keine Trennzeichen verschlucken, die die Vorlage selbst nicht hat
## (sonst greift „%d%% %s beim Angriff“ über mehrere Einträge hinweg).
func _clean(t: Dictionary, m: RegExMatch) -> bool:
	if t.raw:
		return true
	for g in t.sg:
		var v := m.get_string(g)
		if (not t.dot and v.contains("·")) or (not t.nl and v.contains("\n")):
			return false
	return true


func _fill(en: String, m: RegExMatch, depth: int, raw: bool = false) -> String:
	var out := ""
	var i := 0
	var g := 1
	while i < en.length():
		var c := en[i]
		if c == "%" and i + 1 < en.length():
			if en[i + 1] == "%":
				out += "%"
				i += 2
				continue
			var j := i + 1
			while j < en.length() and "-+0123456789.".contains(en[j]):
				j += 1
			if j < en.length() and en[j] in ["d", "s", "f"]:
				var val := m.get_string(g)
				g += 1
				out += tr_text(val, depth + 1) if en[j] == "s" and not raw else val
				i = j + 1
				continue
		out += c
		i += 1
	return out


func _names(s: String) -> String:
	if names_re == null:
		return s
	var ms := names_re.search_all(s)
	if ms.is_empty():
		return s
	var out := ""
	var pos := 0
	for m in ms:
		out += s.substr(pos, m.get_start() - pos) + str(names[m.get_string()])
		pos = m.get_end()
	return out + s.substr(pos)


static func _has_letters(s: String) -> bool:
	for c in s:
		if (c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or c in ["Ä", "Ö", "Ü", "ä", "ö", "ü", "ß"]:
			return true
	return false
