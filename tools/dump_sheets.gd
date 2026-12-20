extends Node
## Speichert zusammengesetzte Sheets verschiedener Berufe/Waffen als PNG (Prüfung).
var looks = [["novice", "wp_knife"], ["swordman", "wp_broadsword"], ["mage", "wp_arcane"], ["archer", "wp_bow"],
	["knight", "wp_greatsword"], ["acolyte", "wp_mace"], ["merchant", "wp_battleaxe"], ["assassin", "wp_stormkatar"],
	["wizard", "wp_crystalstaff"], ["priest", "wp_morningstar"], ["thief", "wp_kris"], ["hunter", "wp_longbow"]]
var texs = []
var t := 0.0


func _ready() -> void:
	for i in looks.size():
		var eq = [["hd_helm", "gm_riding", "sh_tower"], ["hd_wizhat", "gm_muffler"], ["hd_band", "sh_buckler"], ["hd_cap", "gm_hood", "sh_guard"]][i % 4]
		texs.append(Chars.sheet(looks[i][0], Game.HAIR_COLORS[i % Game.HAIR_COLORS.size()], looks[i][1], eq))


func _process(d: float) -> void:
	t += d
	if t > 3.0:
		for i in looks.size():
			texs[i].get_image().save_png("/tmp/sheet_%s.png" % looks[i][0])
		get_tree().quit()
