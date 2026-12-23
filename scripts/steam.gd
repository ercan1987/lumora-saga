extends Node
## Steam-Anbindung (optional). Läuft auch ohne Steam: alle Aufrufe werden dann still ignoriert.
## Für den Steam-Build das GodotSteam-GDExtension-Plugin einbinden und steam/steam_appid.txt
## mit der eigenen App-ID füllen. Errungenschaften werden zusätzlich lokal gemerkt.

const ACH := {
	"FIRST_KILL": "Erstes Monster besiegt",
	"FIRST_JOB": "Erster Beruf",
	"SECOND_JOB": "Zweiter Beruf",
	"REBIRTH": "Wiedergeboren",
	"TRANSCENDENT": "Transzendenter Held",
	"LEVEL_50": "Basis-Level 50",
	"LEVEL_99": "Basis-Level 99",
	"LEVEL_150": "Basis-Level 150",
	"MVP": "MVP-Bezwinger",
	"PET": "Treuer Begleiter",
	"QUESTS_10": "Kopfgeldjäger (10 Aufträge)",
	"TRADE": "Erster Handel",
	"DUEL_WIN": "Duellsieger",
	"REFINE_7": "Meisterschmied (+7)",
}

var steam = null
var ready_ok := false
var local := {}


func _ready() -> void:
	_load_local()
	if Engine.has_singleton("Steam"):
		steam = Engine.get_singleton("Steam")
		var r = steam.steamInitEx(false)
		ready_ok = typeof(r) == TYPE_DICTIONARY and int(r.get("status", 1)) == 0
		print("Steam: ", "verbunden" if ready_ok else "nicht verfügbar")


func _process(_d: float) -> void:
	if ready_ok:
		steam.run_callbacks()


func unlock(id: String) -> void:
	if local.has(id):
		return
	local[id] = Time.get_unix_time_from_system()
	_save_local()
	if Game.has_signal("msg") and ACH.has(id):
		Game.msg.emit("Errungenschaft: %s" % ACH[id], Color(1, 0.85, 0.35))
	if ready_ok:
		steam.setAchievement(id)
		steam.storeStats()


func _load_local() -> void:
	if FileAccess.file_exists("user://achievements.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://achievements.json"))
		if typeof(d) == TYPE_DICTIONARY:
			local = d


func _save_local() -> void:
	var f := FileAccess.open("user://achievements.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(local))
