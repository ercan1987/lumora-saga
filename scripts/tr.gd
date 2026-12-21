extends Node
## Sprache des Spiels. Deutsch ist die Quellsprache; Englisch kommt aus assets/i18n/en.json.
## Alle Labels, Knöpfe, Tooltips und Fenstertitel übersetzt Godot automatisch über den TranslationServer.
## Für selbst gezeichnete Texte (draw_string) und Chatzeilen: Tr.t(text).

const PATH := "user://language.cfg"
const LANGS := [["de", "Deutsch"], ["en", "English"]]
var lang := "de"
var en_cat: LumoraCatalog
signal changed


func _ready() -> void:
	en_cat = LumoraCatalog.new()
	en_cat.locale = "en"
	en_cat.load_json("res://assets/i18n/en.json")
	TranslationServer.add_translation(en_cat)
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		lang = str(c.get_value("lang", "lang", lang))
	else:
		# erster Start: Systemsprache – Deutsch für deutschsprachige Systeme, sonst Englisch
		lang = "de" if OS.get_locale_language() == "de" else "en"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			lang = a.substr(7)
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('lang') || ''", true)
		if str(q) in ["de", "en"]:
			lang = str(q)
	TranslationServer.set_locale(lang)


func set_lang(l: String) -> void:
	lang = l
	TranslationServer.set_locale(l)
	en_cat.cache.clear()
	var c := ConfigFile.new()
	c.set_value("lang", "lang", l)
	c.save(PATH)
	changed.emit()


func t(s: String) -> String:
	if lang == "de" or s.is_empty():
		return s
	return String(TranslationServer.translate(s))


func is_en() -> bool:
	return lang == "en"
