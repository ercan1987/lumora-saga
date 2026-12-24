extends Node

const ELEMENT_SFX := ["hit_blunt", "hit_water", "hit_earth", "hit_fire", "hit_wind", "hit_poison", "hit_holy", "hit_ghost", "hit_ghost", "hit_ghost"]
const CAST_SFX := ["cast_neutral", "cast_water", "cast_earth", "cast_fire", "cast_wind", "cast_ghost", "cast_holy", "cast_ghost", "cast_ghost", "cast_ghost"]
const SKILL_SFX := {"wz_storm": "aoe_storm", "wz_meteor": "aoe_meteor", "pr_magnus": "aoe_holy", "wz_heaven": "aoe_earth", "hu_trap": "aoe_fire", "sw_flame": "aoe_fire", "bs_hammer": "aoe_earth"}
## Alle Spieldaten: Jobs, Skills, Monster, Items, Karten, Element-/Größentabellen.

const TILE := 32

# ---------------------------------------------------------------- Grundtabellen
const STAT_NAMES := ["STR", "AGI", "VIT", "INT", "DEX", "LUK"]
const ELEMENTS := ["Neutral", "Wasser", "Erde", "Feuer", "Wind", "Gift", "Heilig", "Schatten", "Geist", "Untot"]
const ELEMENT_COLORS := [Color(1, 1, 1), Color(0.5, 0.75, 1), Color(0.8, 0.65, 0.4), Color(1, 0.5, 0.3),
	Color(0.6, 1, 0.6), Color(0.7, 0.4, 0.9), Color(1, 0.95, 0.6), Color(0.55, 0.45, 0.7), Color(0.7, 0.9, 1), Color(0.6, 0.6, 0.6)]
const RACES := {"formlos": "Formlos", "untot": "Untot", "tier": "Tier", "pflanze": "Pflanze", "insekt": "Insekt",
	"daemon": "Dämon", "mensch": "Humanoid", "drache": "Drache"}
const SIZES := ["Klein", "Mittel", "Groß"]
# Angreifer-Element -> Verteidiger-Element (in %)
const ELEMENT_TABLE := [
	[100, 100, 100, 100, 100, 100, 100, 100, 25, 100],
	[100, 25, 100, 150, 50, 100, 75, 100, 100, 100],
	[100, 100, 25, 50, 150, 100, 75, 100, 100, 100],
	[100, 50, 150, 25, 100, 100, 75, 100, 100, 125],
	[100, 175, 50, 100, 25, 100, 75, 100, 100, 100],
	[100, 100, 125, 125, 125, 0, 75, 50, 100, 50],
	[100, 100, 100, 100, 100, 100, 0, 125, 100, 150],
	[100, 100, 100, 100, 100, 50, 125, 0, 100, 25],
	[25, 100, 100, 100, 100, 100, 75, 75, 125, 100],
	[100, 100, 100, 125, 100, 50, 100, 0, 100, 0],
]
# Waffentyp -> Größenmodifikator [klein, mittel, groß]
const SIZE_MOD := {  # wie in RO (Pre-Renewal): [klein, mittel, groß]
	"fist": [100, 100, 100], "dagger": [100, 75, 50], "sword": [75, 100, 75], "2hsword": [75, 75, 100],
	"spear": [75, 75, 100], "mace": [75, 100, 100], "axe": [50, 75, 100], "rod": [100, 100, 100],
	"bow": [100, 100, 75], "katar": [75, 100, 75], "knuckle": [100, 100, 75], "book": [100, 100, 50],
	"instrument": [75, 100, 75], "whip": [75, 100, 50],
}
# Monster-Profile: wie stark welcher Status gegenüber dem Level ausgeprägt ist (RO-Monster sind sehr unterschiedlich gebaut)
const MOB_PROFILES := {
	"blob": {"str": 0.6, "agi": 0.6, "vit": 0.8, "int": 0.3, "dex": 0.7, "luk": 2.5},
	"swift": {"str": 0.8, "agi": 1.9, "vit": 0.6, "int": 0.4, "dex": 1.2, "luk": 1.0},
	"tank": {"str": 1.1, "agi": 0.4, "vit": 1.6, "int": 0.4, "dex": 0.8, "luk": 0.4},
	"brute": {"str": 1.8, "agi": 0.9, "vit": 1.2, "int": 0.3, "dex": 1.0, "luk": 0.5},
	"caster": {"str": 0.5, "agi": 1.1, "vit": 0.6, "int": 2.2, "dex": 1.4, "luk": 0.8},
	"archer": {"str": 0.8, "agi": 1.0, "vit": 0.7, "int": 0.6, "dex": 2.0, "luk": 0.8},
	"balanced": {"str": 1.0, "agi": 1.0, "vit": 1.0, "int": 1.0, "dex": 1.0, "luk": 1.0},
}
const WEAPON_ASPD := {"fist": 8, "dagger": 5, "sword": 0, "2hsword": -6, "spear": -5, "mace": -4,
	"axe": -8, "rod": -8, "bow": -4, "katar": 6, "knuckle": 6, "book": 0, "instrument": -2, "whip": -2}
const WEAPON_NAMES := {"fist": "Faust", "dagger": "Dolch", "sword": "Schwert", "2hsword": "Zweihänder",
	"spear": "Speer", "mace": "Keule", "axe": "Axt", "rod": "Stab", "bow": "Bogen", "katar": "Katar",
	"knuckle": "Schlagring", "book": "Buch", "instrument": "Instrument", "whip": "Peitsche"}
const SLOT_NAMES := {"weapon": "Waffe", "shield": "Schild", "head": "Kopf oben", "head_mid": "Kopf Mitte", "head_low": "Kopf unten",
	"armor": "Rüstung", "garment": "Umhang", "shoes": "Schuhe", "acc1": "Accessoire", "acc2": "Accessoire"}
const EQUIP_SLOTS := ["head", "head_mid", "head_low", "armor", "weapon", "shield", "garment", "shoes", "acc1", "acc2"]

# ---------------------------------------------------------------- Jobs
var JOBS = {
	"novice": {"name": "Spross", "tier": 0, "job_max": 10, "hp": [5, 0.0], "sp": 1.0, "aspd": 146,
		"weapons": ["dagger", "sword", "mace", "axe", "rod"], "skills": ["nv_basic", "nv_firstaid", "nv_dash"],
		"bonus": [], "next": ["swordman", "mage", "archer", "acolyte", "thief", "merchant"],
		"desc": "Jedes Abenteuer in Lumora beginnt als Spross."},
	"swordman": {"name": "Wächter", "tier": 1, "job_max": 50, "hp": [5, 0.7], "sp": 2.0, "aspd": 152,
		"weapons": ["dagger", "sword", "2hsword", "spear", "mace", "axe"],
		"skills": ["sw_mastery", "sw_heart", "sw_strike", "sw_cleave", "sw_iron", "sw_warcry", "sw_rush"],
		"bonus": [0, 2, 4, 0, 2, 1, 5, 0, 2, 4], "next": ["knight", "crusader"],
		"desc": "Robuster Nahkämpfer, der Glut im Kampf sammelt und in wuchtigen Schlägen entlädt."},
	"mage": {"name": "Funkenwirker", "tier": 1, "job_max": 50, "hp": [5, 0.15], "sp": 6.0, "aspd": 140,
		"weapons": ["dagger", "rod"],
		"skills": ["mg_ember", "mg_frost", "mg_gale", "mg_pebble", "mg_release", "mg_rain", "mg_spregen", "mg_memory"],
		"bonus": [3, 4, 3, 1, 4, 3, 1, 4, 3, 2], "next": ["wizard", "sage"],
		"desc": "Webt Elementfunken aus der Ferne. Wenig HP, viel SP."},
	"archer": {"name": "Späher", "tier": 1, "job_max": 50, "hp": [5, 0.3], "sp": 2.0, "aspd": 148,
		"weapons": ["dagger", "bow"],
		"skills": ["ar_eye", "ar_steady", "ar_bowlore", "ar_needle", "ar_fan", "ar_mark", "ar_retreat"],
		"bonus": [4, 1, 4, 4, 5, 1, 0, 4, 1, 3], "next": ["hunter", "bard", "dancer"],
		"desc": "Fernkämpfer mit Bogen, der Ziele markiert und auf Abstand bleibt."},
	"acolyte": {"name": "Kerzenträger", "tier": 1, "job_max": 50, "hp": [5, 0.4], "sp": 5.0, "aspd": 145,
		"weapons": ["mace", "rod"],
		"skills": ["ac_heal", "ac_warmth", "ac_swift", "ac_purge", "ac_ward", "ac_beacon", "ac_cleanse"],
		"bonus": [5, 3, 2, 3, 5, 1, 4, 0, 3, 5], "next": ["priest", "monk"],
		"desc": "Hüter des Lichts: heilt, segnet und brennt Untotes aus."},
	"thief": {"name": "Schleicher", "tier": 1, "job_max": 50, "hp": [5, 0.45], "sp": 2.0, "aspd": 156,
		"weapons": ["dagger", "sword", "bow"],
		"skills": ["th_shadowstep", "th_twin", "th_steal", "th_ambush", "th_dust", "th_smoke", "th_venom"],
		"bonus": [1, 4, 1, 0, 4, 5, 1, 0, 4, 1], "next": ["assassin", "rogue"],
		"desc": "Flink und schwer zu treffen, schlägt aus dem Hinterhalt und plündert nebenbei."},
	"merchant": {"name": "Krämer", "tier": 1, "job_max": 50, "hp": [5, 0.55], "sp": 3.0, "aspd": 146,
		"weapons": ["dagger", "sword", "mace", "axe"],
		"skills": ["mc_enlarge", "mc_discount", "mc_overcharge", "mc_pushcart", "mc_vending", "mc_coin", "mc_cartswing", "mc_goodmood"],
		"bonus": [2, 4, 0, 2, 4, 5, 0, 2, 4, 1], "next": ["blacksmith", "alchemist"],
		"desc": "Handelt klug, trägt viel und lässt Gold für sich kämpfen."},
	"knight": {"name": "Sonnenklinge", "tier": 2, "job_max": 50, "hp": [5, 1.4], "sp": 3.0, "aspd": 155,
		"weapons": ["dagger", "sword", "2hsword", "spear", "mace", "axe"],
		"skills": ["kn_spear", "kn_sunthrust", "kn_sunwheel", "kn_banner", "kn_riding", "kn_cavalier", "kn_lancecharge", "kn_embers"],
		"bonus": [0, 2, 0, 4, 1, 0, 2, 5, 0, 4, 2, 0], "next": [],
		"desc": "Gepanzerter Frontkämpfer, der Glut in Sonnenfeuer verwandelt."},
	"wizard": {"name": "Sternenrufer", "tier": 2, "job_max": 50, "hp": [5, 0.4], "sp": 9.0, "aspd": 142,
		"weapons": ["dagger", "rod"],
		"skills": ["wz_starfire", "wz_whirl", "wz_orb", "wz_rift", "wz_comet", "wz_focus", "wz_lore"],
		"bonus": [3, 4, 3, 4, 1, 3, 4, 2, 3, 4, 1, 3], "next": [],
		"desc": "Ruft Sternenfeuer auf ganze Gruppen herab."},
	"hunter": {"name": "Falkner", "tier": 2, "job_max": 50, "hp": [5, 0.75], "sp": 4.0, "aspd": 152,
		"weapons": ["dagger", "bow"],
		"skills": ["hu_falcon", "hu_talons", "hu_dive", "hu_rootsnare", "hu_embertrap", "hu_beast", "hu_hawkeye"],
		"bonus": [4, 1, 4, 5, 4, 1, 3, 4, 0, 4, 1, 3], "next": [],
		"desc": "Kämpft Seite an Seite mit seinem Falken und legt Fallen."},
	"priest": {"name": "Lichtgeweihter", "tier": 2, "job_max": 50, "hp": [5, 0.75], "sp": 8.0, "aspd": 147,
		"weapons": ["mace", "rod"],
		"skills": ["pr_sanctuary", "pr_shield", "pr_verdict", "pr_renewal", "pr_mace", "pr_glow", "pr_circle"],
		"bonus": [3, 4, 5, 2, 3, 4, 1, 5, 3, 2, 4, 0], "next": [],
		"desc": "Heilt Gruppen, schützt mit Lichtschilden und richtet Untote."},
	"assassin": {"name": "Dämmerklinge", "tier": 2, "job_max": 50, "hp": [5, 1.1], "sp": 4.0, "aspd": 160,
		"weapons": ["dagger", "katar", "sword"],
		"skills": ["as_pair", "as_duskwhirl", "as_shadewalk", "as_fog", "as_throw", "as_dusk"],
		"bonus": [1, 0, 4, 1, 5, 0, 1, 4, 0, 1, 5, 2], "next": [],
		"desc": "Zwei Kristallklingen, Schatten und tödliches Gift."},
	"blacksmith": {"name": "Glutschmied", "tier": 2, "job_max": 50, "hp": [5, 0.9], "sp": 4.0, "aspd": 150,
		"weapons": ["dagger", "sword", "mace", "axe"],
		"skills": ["bs_weaponry", "bs_anvil", "bs_glowrush", "bs_hardskin", "bs_greed", "bs_forge", "bs_irontemper", "bs_steeltemper", "bs_smith_dagger", "bs_smith_sword", "bs_smith_axe", "bs_smith_mace", "bs_smith_spear"],
		"bonus": [0, 4, 2, 5, 0, 2, 4, 1, 0, 5, 2, 4], "next": [],
		"desc": "Schmiedet Waffen und stärkt sich mit Esse und Hammer."},
	"crusader": {"name": "Morgenschild", "tier": 2, "job_max": 50, "hp": [5, 1.2], "sp": 4.0, "aspd": 152,
		"weapons": [], "skills": ["cr_faith", "cr_wall", "cr_bash", "cr_dawn", "cr_vow", "cr_throw", "cr_offering"],
		"bonus": [], "next": [], "desc": "Schildträger des Morgens: blockt, schützt andere und straft mit Licht."},
	"sage": {"name": "Runengelehrter", "tier": 2, "job_max": 50, "hp": [5, 0.4], "sp": 7.0, "aspd": 146,
		"weapons": [], "skills": ["sa_flamerune", "sa_frostrune", "sa_stormrune", "sa_rockrune", "sa_tome", "sa_counter", "sa_circle", "sa_dart"],
		"bonus": [], "next": [], "desc": "Schreibt Runen auf Waffen und Boden und lenkt fremde Zauber um."},
	"bard": {"name": "Liedweber", "tier": 2, "job_max": 50, "hp": [5, 0.75], "sp": 4.5, "aspd": 150,
		"weapons": [], "skills": ["ba_strings", "ba_wave", "ba_vigor", "ba_wind", "ba_clarity", "ba_discord", "ba_lullaby"],
		"bonus": [], "next": [], "desc": "Webt Lieder, die die Gruppe stärken, und trifft mit Klangwellen."},
	"dancer": {"name": "Schleiertänzer", "tier": 2, "job_max": 50, "hp": [5, 0.75], "sp": 4.5, "aspd": 150,
		"weapons": [], "skills": ["da_veils", "da_lash", "da_grace", "da_fortune", "da_ember", "da_whirl", "da_daze"],
		"bonus": [], "next": [], "desc": "Tanzt Schleier, die Gegner verwirren und Verbündete beflügeln."},
	"monk": {"name": "Geistfaust", "tier": 2, "job_max": 50, "hp": [5, 0.9], "sp": 4.5, "aspd": 154,
		"weapons": [], "skills": ["mo_breath", "mo_fist", "mo_flurry", "mo_push", "mo_spiritwave", "mo_calm", "mo_windstep"],
		"bonus": [], "next": [], "desc": "Kämpft mit Fäusten und gebündeltem Atem."},
	"rogue": {"name": "Halunke", "tier": 2, "job_max": 50, "hp": [5, 0.85], "sp": 3.5, "aspd": 156,
		"weapons": [], "skills": ["rg_snatcher", "rg_disarm", "rg_rend", "rg_backknife", "rg_tripwire", "rg_feint", "rg_saber"],
		"bonus": [], "next": [], "desc": "Trickreicher Gauner mit Fallen, Finten und flinken Fingern."},
	"alchemist": {"name": "Elixiermischer", "tier": 2, "job_max": 50, "hp": [5, 0.9], "sp": 4.5, "aspd": 150,
		"weapons": [], "skills": ["al_pharmacy", "al_learning", "al_acid", "al_firevial", "al_toss", "al_axe", "al_lacquer"],
		"bonus": [], "next": [], "desc": "Mischt Elixiere, wirft Phiolen und ruft einen Homunkulus aus Ton."},
	# Transzendente Berufe (nach der Wiedergeburt, wie die Rebirth-Klassen in RO)
	"lordknight": {"name": "Zenitklinge", "tier": 3, "base": "knight", "job_max": 70, "hp": [5, 1.6], "sp": 3.5, "aspd": 157,
		"weapons": ["dagger", "sword", "2hsword", "spear", "mace", "axe"],
		"skills": ["lk_zenith", "lk_wrath", "lk_parry", "lk_spiral", "lk_dominion"],
		"bonus": [0, 2, 0, 4, 1, 0, 2, 5, 0, 4, 2, 0, 1, 0, 3, 5], "next": [],
		"desc": "Sonnenklinge im Zenit: entfesselt die volle Glut."},
	"highwizard": {"name": "Novarufer", "tier": 3, "base": "wizard", "job_max": 70, "hp": [5, 0.5], "sp": 10.5, "aspd": 144,
		"weapons": ["dagger", "rod"],
		"skills": ["hw_nova", "hw_chain", "hw_timewarp", "hw_well", "hw_echo"],
		"bonus": [3, 4, 3, 4, 1, 3, 4, 2, 3, 4, 1, 3, 3, 4, 3, 4],  "next": [],
		"desc": "Lässt Sterne bersten und beherrscht die Zeit des Zauberns."},
	"sniper": {"name": "Fernauge", "tier": 3, "base": "hunter", "job_max": 70, "hp": [5, 0.85], "sp": 4.5, "aspd": 154,
		"weapons": ["dagger", "bow"],
		"skills": ["sn_farshot", "sn_storm", "sn_sight", "sn_wind", "sn_volley"],
		"bonus": [4, 1, 4, 5, 4, 1, 3, 4, 0, 4, 1, 3, 4, 1, 4, 5], "next": [],
		"desc": "Trifft aus größter Entfernung, mit Falke und Präzision."},
	"highpriest": {"name": "Strahlenhüter", "tier": 3, "base": "priest", "job_max": 70, "hp": [5, 0.85], "sp": 9.0, "aspd": 149,
		"weapons": ["mace", "rod"],
		"skills": ["hp_radiance", "hp_judgment", "hp_grace", "hp_halo", "hp_dawnray"],
		"bonus": [3, 4, 5, 2, 3, 4, 1, 5, 3, 2, 4, 0, 3, 4, 5, 2], "next": [],
		"desc": "Hüter des reinen Lichts: rettet Verbündete vor dem Fall."},
	"assassincross": {"name": "Nachtsichel", "tier": 3, "base": "assassin", "job_max": 70, "hp": [5, 1.25], "sp": 4.5, "aspd": 162,
		"weapons": ["dagger", "katar", "sword"],
		"skills": ["ax_reap", "ax_shroud", "ax_moon", "ax_deathbane", "ax_master"],
		"bonus": [1, 0, 4, 1, 5, 0, 1, 4, 0, 1, 5, 2, 1, 0, 4, 1], "next": [],
		"desc": "Erntet in der Dunkelheit, unsichtbar und gnadenlos."},
	"whitesmith": {"name": "Sternenschmied", "tier": 3, "base": "blacksmith", "job_max": 70, "hp": [5, 1.0], "sp": 4.5, "aspd": 152,
		"weapons": ["dagger", "sword", "mace", "axe"],
		"skills": ["ws_masterforge", "ws_skyanvil", "ws_glowblade", "ws_sparks", "ws_stardust"],
		"bonus": [0, 4, 2, 5, 0, 2, 4, 1, 0, 5, 2, 4, 0, 4, 2, 5], "next": [],
		"desc": "Schmiedet mit Sternenglut und schlägt mit dem Amboss zu."},
	"paladin": {"name": "Bastion", "tier": 3, "base": "crusader", "job_max": 70, "hp": [5, 1.4], "sp": 4.5, "aspd": 154,
		"weapons": [], "skills": ["pa_aegis", "pa_verdict", "pa_bulwark", "pa_cascade", "pa_resolve"],
		"bonus": [], "next": [], "desc": "Unerschütterliche Festung aus Licht für die ganze Gruppe."},
	"professor": {"name": "Runenweiser", "tier": 3, "base": "sage", "job_max": 70, "hp": [5, 0.5], "sp": 8.0, "aspd": 148,
		"weapons": [], "skills": ["pf_chain", "pf_break", "pf_soul", "pf_ward", "pf_mind"],
		"bonus": [], "next": [], "desc": "Meister der Runen: verkettet Zauber und bricht Schutz."},
	"clown": {"name": "Gaukler", "tier": 3, "base": "bard", "job_max": 70, "hp": [5, 0.85], "sp": 5.0, "aspd": 152,
		"weapons": [], "skills": ["cl_dice", "cl_knives", "cl_heroes", "cl_juggle", "cl_brave"],
		"bonus": [], "next": [], "desc": "Spielt mit dem Zufall: Lieder, Würfel und Wurfmesser."},
	"gypsy": {"name": "Mondtänzer", "tier": 3, "base": "dancer", "job_max": 70, "hp": [5, 0.85], "sp": 5.0, "aspd": 152,
		"weapons": [], "skills": ["gy_moonveil", "gy_charm", "gy_crescent", "gy_blessing", "gy_lunar"],
		"bonus": [], "next": [], "desc": "Tanzt im Mondlicht, bezaubert Gegner und trägt die Gruppe."},
	"champion": {"name": "Donnerfaust", "tier": 3, "base": "monk", "job_max": 70, "hp": [5, 1.05], "sp": 5.0, "aspd": 156,
		"weapons": [], "skills": ["ch_stormbreath", "ch_thunder", "ch_chain", "ch_rumble", "ch_steel"],
		"bonus": [], "next": [], "desc": "Bündelt den Atem zu Donnerschlägen."},
	"stalker": {"name": "Schattenfuchs", "tier": 3, "base": "rogue", "job_max": 70, "hp": [5, 1.0], "sp": 4.0, "aspd": 158,
		"weapons": [], "skills": ["st_foxpath", "st_clearcut", "st_foxbite", "st_shadowdart", "st_instinct"],
		"bonus": [], "next": [], "desc": "Unsichtbarer Jäger, der Fähigkeiten von Gegnern abschaut."},
	"creator": {"name": "Essenzweber", "tier": 3, "base": "alchemist", "job_max": 70, "hp": [5, 1.0], "sp": 5.0, "aspd": 152,
		"weapons": [], "skills": ["ct_plant", "ct_bomb", "ct_armor", "ct_mist", "ct_lore"],
		"bonus": [], "next": [], "desc": "Webt reine Essenzen zu Elixieren, Bomben und Schutz."},
}
const TRANS := {"knight": "lordknight", "wizard": "highwizard", "hunter": "sniper", "priest": "highpriest",
	"assassin": "assassincross", "blacksmith": "whitesmith", "crusader": "paladin", "sage": "professor", "bard": "clown",
	"dancer": "gypsy", "monk": "champion", "rogue": "stalker", "alchemist": "creator"}

# ---------------------------------------------------------------- Skills
# Typen: passive, melee, ranged, bolt, magic, aoe_self, aoe_target, magic_aoe, heal, buff, special
# mod/hits/sp/cast als Arrays über die Level werden in skill_val() ausgewertet: [basis, pro_level]
const CHARGES = {"swordman": {"de": "Glut", "en": "Ember", "max": 5, "hit": 25, "atk_per": 0, "col": [1.0, 0.55, 0.25]}, "mage": {"de": "Resonanz", "en": "Resonance", "max": 5, "cast": 100, "atk_per": 0, "col": [0.6, 0.7, 1.0]}, "archer": {"de": "Fokus", "en": "Focus", "max": 5, "hit": 30, "atk_per": 0, "col": [0.7, 1.0, 0.6]}, "acolyte": {"de": "Andacht", "en": "Devotion", "max": 5, "support": 100, "atk_per": 0, "col": [1.0, 0.95, 0.6]}, "monk": {"de": "Atem", "en": "Breath", "max": 5, "hit": 20, "atk_per": 3, "col": [0.6, 0.85, 1.0]}, "thief": {"de": "Schatten", "en": "Shadow", "max": 5, "dodge": 100, "crit": 100, "atk_per": 0, "col": [0.65, 0.5, 0.9]}, "merchant": {"de": "Schwung", "en": "Momentum", "max": 5, "hit": 25, "atk_per": 0, "col": [1.0, 0.85, 0.35]}}
const CHARGE_OF = {"swordman": "swordman", "knight": "swordman", "crusader": "swordman", "lordknight": "swordman", "paladin": "swordman", "mage": "mage", "wizard": "mage", "sage": "mage", "highwizard": "mage", "professor": "mage", "archer": "archer", "hunter": "archer", "bard": "archer", "dancer": "archer", "sniper": "archer", "clown": "archer", "gypsy": "archer", "acolyte": "acolyte", "priest": "acolyte", "highpriest": "acolyte", "monk": "monk", "champion": "monk", "thief": "thief", "assassin": "thief", "rogue": "thief", "assassincross": "thief", "stalker": "thief", "merchant": "merchant", "blacksmith": "merchant", "alchemist": "merchant", "whitesmith": "merchant", "creator": "merchant"}


var SKILLS = {
	# novice
	"nv_basic": {"name": "Grundausbildung", "max": 9, "type": "passive", "desc": "Grundlagen des Abenteurerlebens. Ab Lv 3: Sitzen (X). Lv 9 nötig für den Berufswechsel."},
	"nv_firstaid": {"name": "Erste Hilfe", "max": 1, "type": "heal", "granted": true, "sp": [3, 0], "target": "self", "heal_fixed": 12, "desc": "Verbindet kleine Wunden: heilt 12 HP."},
	"nv_dash": {"name": "Spurt", "max": 1, "type": "buff", "granted": true, "sp": [6, 0], "dur": [6, 0], "buff": {"move": [25, 0]}, "desc": "Kurzer Antritt: 6 s lang 25% schneller."},
	# swordman
	"sw_mastery": {"name": "Klingenführung", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "hit": [0, 1], "weapon": ["dagger", "sword", "2hsword"]}, "desc": "+3 ATK und +1 Treffer pro Stufe mit Dolch, Schwert und Zweihänder."},
	"sw_heart": {"name": "Glutherz", "max": 5, "type": "passive", "passive": {"hpregen": [0, 2], "charge_gain_pct": [0, 5]}, "desc": "HP-Regeneration +2 und Glut-Chance +5% pro Stufe."},
	"sw_strike": {"name": "Glutschlag", "max": 10, "type": "melee", "mod": [90, 11], "sp": [7, 1], "hit_bonus": 3, "charge_use": 25, "delay": 0.6, "desc": "Wuchtiger Hieb (101–200%). Entlädt alle Glut: +25% Schaden je Glut."},
	"sw_cleave": {"name": "Bogenhieb", "max": 10, "type": "aoe_self", "mod": [65, 9], "sp": [12, 1], "radius": 1, "charge_gain": 1, "req": {"sw_strike": 3}, "delay": 0.9, "desc": "Weiter Schwung um dich herum (74–155%), sammelt 1 Glut."},
	"sw_iron": {"name": "Eisenhaut", "max": 5, "type": "buff", "sp": [14, 2], "dur": [20, 4], "buff": {"def": [0, 3], "mdef": [0, 2], "hpregen": [0, 2]}, "req": {"sw_heart": 1}, "desc": "DEF +3, MDEF +2 und HP-Regeneration +2 pro Stufe für 24–40 s."},
	"sw_warcry": {"name": "Kampfruf", "max": 5, "type": "buff", "sp": [10, 1], "dur": [20, 4], "buff": {"atk": [0, 4]}, "taunt": 3, "charge_gain": 2, "req": {"sw_iron": 1}, "desc": "Lockt Gegner im Umkreis von 3 Feldern an, ATK +4 pro Stufe, sammelt 2 Glut."},
	"sw_rush": {"name": "Sturmlauf", "max": 5, "type": "melee", "mod": [125, 25], "sp": [10, 1], "range": 5, "dash": true, "push": true, "charge_gain": 1, "req": {"sw_strike": 1}, "delay": 1.0, "desc": "Stürmt auf ein Ziel bis 5 Felder entfernt (150–250%), stößt es zurück, sammelt 1 Glut."},
	# knight
	"kn_spear": {"name": "Lanzenführung", "max": 10, "type": "passive", "passive": {"mastery": [0, 4], "weapon": ["spear"]}, "desc": "+4 ATK pro Stufe mit Speeren."},
	"kn_sunthrust": {"name": "Sonnenstoß", "max": 10, "type": "melee", "mod": [300, 50], "sp": [12, 1], "element": 3, "charge_use": 30, "need": ["spear", "2hsword"], "delay": 0.8, "desc": "Glühender Stoß (350–800%, Feuer). Entlädt Glut: +30% je Glut. Speer oder Zweihänder."},
	"kn_sunwheel": {"name": "Sonnenrad", "max": 10, "type": "aoe_self", "mod": [220, 40], "sp": [20, 1], "radius": 2, "element": 3, "push": true, "charge_gain": 1, "req": {"kn_sunthrust": 3}, "delay": 1.2, "desc": "Feuerrad um dich herum (260–620%, Feuer), stößt zurück, sammelt 1 Glut."},
	"kn_banner": {"name": "Sonnenbanner", "max": 5, "type": "buff", "sp": [24, 2], "dur": [30, 6], "buff": {"atk": [0, 5], "hit": [0, 2]}, "desc": "ATK +5 und Treffer +2 pro Stufe für 36–60 s."},
	"kn_riding": {"name": "Federrossreiten", "max": 1, "type": "passive", "desc": "Erlaubt das Reiten eines Federrosses (Stall der Stadtwache): +25% Tempo, +1000 Tragkraft."},
	"kn_cavalier": {"name": "Reitkunst", "max": 5, "type": "passive", "passive": {"dmg": [0, 2]}, "req": {"kn_riding": 1}, "desc": "Senkt den Tempo-Nachteil beim Reiten (0 bei Stufe 5), Schaden +2% pro Stufe."},
	"kn_lancecharge": {"name": "Lanzenansturm", "max": 5, "type": "melee", "mod": [400, 100], "sp": [18, 2], "range": 6, "dash": true, "push": true, "need_mount": true, "need": ["spear"], "req": {"kn_cavalier": 1}, "delay": 1.2, "desc": "Vom Federross auf ein Ziel bis 6 Felder (500–900%). Nur beritten, mit Speer."},
	"kn_embers": {"name": "Glutsammler", "max": 5, "type": "passive", "passive": {"charge_gain_pct": [0, 4], "crit": [0, 1]}, "desc": "Glut-Chance +4% und Kritisch +1 pro Stufe."},
	# crusader
	"cr_faith": {"name": "Morgenglaube", "max": 10, "type": "passive", "passive": {"hp_pct": [0, 2], "mdef": [0, 1]}, "desc": "Max. HP +2% und MDEF +1 pro Stufe."},
	"cr_wall": {"name": "Schildwall", "max": 10, "type": "passive", "passive": {"block": [0, 3], "shield": true}, "desc": "Blockt 3% pro Stufe der Nahkampftreffer. Benötigt einen Schild."},
	"cr_bash": {"name": "Schildstoß", "max": 10, "type": "melee", "mod": [170, 21], "sp": [10, 1], "status": "stun", "chance": [8, 3], "push": true, "need_shield": true, "charge_gain": 1, "delay": 0.8, "desc": "Stößt mit dem Schild (191–380%), betäubt (11–38%), sammelt 1 Glut."},
	"cr_dawn": {"name": "Morgenröte", "max": 10, "type": "aoe_self", "mod": [100, 20], "sp": [20, 2], "radius": 2, "element": 6, "evil_bonus": 50, "charge_use": 20, "req": {"cr_faith": 3}, "delay": 1.2, "desc": "Heiliges Licht um dich (120–300%, +50% gegen Untote und Dämonen). Entlädt Glut: +20% je Glut."},
	"cr_vow": {"name": "Schutzgelübde", "max": 5, "type": "buff", "sp": [20, 2], "dur": [30, 6], "buff": {"def": [0, 4], "rng_res": [0, 6]}, "req": {"cr_wall": 3}, "desc": "DEF +4 und −6% Fernschaden pro Stufe für 36–60 s."},
	"cr_throw": {"name": "Schildwurf", "max": 5, "type": "melee", "mod": [150, 34], "sp": [12, 1], "range": 6, "need_shield": true, "req": {"cr_bash": 3}, "delay": 0.9, "desc": "Wirft den Schild auf ein Ziel bis 6 Felder (184–320%)."},
	"cr_offering": {"name": "Glutopfer", "max": 5, "type": "heal", "target": "self", "sp": [12, 2], "heal_charge_pct": [2, 1], "charge_need": 1, "req": {"cr_faith": 5}, "desc": "Verbrennt alle Glut und heilt 3–7% der max. HP je Glut."},
	# lordknight
	"lk_zenith": {"name": "Zenitschlag", "max": 10, "type": "melee", "mod": [490, 70], "sp": [25, 2], "element": 3, "charge_use": 40, "delay": 1.0, "desc": "Schlag aus der Mittagssonne (560–1190%, Feuer). Entlädt Glut: +40% je Glut."},
	"lk_wrath": {"name": "Sonnenzorn", "max": 5, "type": "buff", "sp": [40, 0], "hp_cost_pct": 10, "dur": [20, 4], "buff": {"dmg": [0, 8], "aspd": [0, 4], "def": [0, -4]}, "desc": "Kostet 10% HP: Schaden +8%, Tempo +4% pro Stufe, DEF −4 pro Stufe für 24–40 s."},
	"lk_parry": {"name": "Klingenparade", "max": 10, "type": "passive", "passive": {"block": [0, 2], "weapon": ["2hsword", "spear"]}, "desc": "Pariert 2% pro Stufe der Nahkampftreffer mit Zweihänder oder Speer."},
	"lk_spiral": {"name": "Sonnenspirale", "max": 5, "type": "melee", "mod": [110, 28], "hits": 5, "sp": [30, 2], "need": ["spear", "2hsword"], "split": 5, "req": {"lk_zenith": 3}, "delay": 1.4, "desc": "Fünf kreisende Stöße (je 138–250%)."},
	"lk_dominion": {"name": "Glutherrschaft", "max": 5, "type": "passive", "passive": {"charge_gain_pct": [0, 6], "charge_atk": [0, 2]}, "desc": "Glut-Chance +6% pro Stufe; jede Glut gibt ATK +2 pro Stufe."},
	# paladin
	"pa_aegis": {"name": "Lichtaegis", "max": 5, "type": "buff", "sp": [40, 4], "dur": [30, 0], "buff": {"barrier": [8, 4], "def": [0, 3]}, "desc": "Lichtschild, der 12–28% der max. HP an Schaden schluckt, DEF +3 pro Stufe."},
	"pa_verdict": {"name": "Strahlengericht", "max": 10, "type": "aoe_target", "mod": [145, 28], "sp": [30, 2], "radius": 2, "range": 7, "element": 6, "evil_bonus": 50, "charge_use": 25, "delay": 1.3, "desc": "Lichtsäule bis 7 Felder (173–425%, Heilig). Entlädt Glut: +25% je Glut."},
	"pa_bulwark": {"name": "Bollwerk", "max": 5, "type": "buff", "sp": [30, 2], "dur": [20, 4], "buff": {"block": [0, 5], "move": [-20, 0]}, "need_shield": true, "desc": "Blockt zusätzlich 5% pro Stufe, aber 20% langsamer."},
	"pa_cascade": {"name": "Schildkaskade", "max": 5, "type": "melee", "mod": [135, 29], "hits": 3, "sp": [28, 2], "range": 7, "need_shield": true, "split": 3, "delay": 1.3, "desc": "Der Schild prallt dreimal ab (je 164–280%)."},
	"pa_resolve": {"name": "Unbeugsam", "max": 5, "type": "passive", "passive": {"hp_pct": [0, 3], "hpregen": [0, 3]}, "desc": "Max. HP +3% und HP-Regeneration +3 pro Stufe."},
	# mage
	"mg_ember": {"name": "Glimmfunke", "max": 10, "type": "magic", "element": 3, "mod": [175, 35], "sp": [10, 2], "cast": [0.4, 0.06], "delay": [0.6, 0.05], "range": 9, "desc": "Feuerfunke (210–525%, Feuer)."},
	"mg_frost": {"name": "Reifsplitter", "max": 10, "type": "magic", "element": 1, "mod": [160, 30], "sp": [13, 2], "cast": [0.5, 0.05], "delay": [0.7, 0.05], "range": 9, "status": "freeze", "chance": [4, 2], "desc": "Eissplitter (190–460%, Wasser), friert mit 6–24% ein."},
	"mg_gale": {"name": "Windnadel", "max": 10, "type": "magic", "element": 4, "mod": [75, 15], "hits": 2, "sp": [11, 2], "cast": [0.2, 0.02], "delay": [0.5, 0.03], "range": 9, "desc": "Zwei schnelle Windnadeln (je 90–225%, Wind)."},
	"mg_pebble": {"name": "Kieselschlag", "max": 10, "type": "magic", "element": 2, "mod": [215, 36], "sp": [13, 2], "cast": [0.6, 0.06], "delay": [0.7, 0.05], "range": 9, "status": "stun", "chance": [2, 1], "desc": "Steinschlag (251–575%, Erde), betäubt mit 3–12%."},
	"mg_release": {"name": "Entladung", "max": 5, "type": "magic", "element": 8, "mod": [210, 55], "sp": [32, 5], "cast": [0.5, 0.1], "delay": 1.0, "range": 9, "charge_use": 60, "charge_need": 1, "req": {"mg_ember": 3}, "desc": "Entlädt alle Resonanz in einem Geiststrahl (265–485%, +60% je Resonanz)."},
	"mg_rain": {"name": "Funkenregen", "max": 10, "type": "magic_aoe", "element": 0, "mod": [95, 15], "hits": 2, "sp": [32, 3], "radius": 2, "cast": [1.2, 0.1], "delay": 1.0, "range": 9, "req": {"mg_gale": 3}, "desc": "Funken regnen auf ein Gebiet (2 × 110–245%)."},
	"mg_spregen": {"name": "Stille Quelle", "max": 10, "type": "passive", "passive": {"spregen": [0, 3]}, "desc": "SP-Regeneration +3 pro Stufe."},
	"mg_memory": {"name": "Funkengedächtnis", "max": 10, "type": "passive", "passive": {"cast_red": [0, 3]}, "desc": "Zauberzeit −3% pro Stufe."},
	# wizard
	"wz_starfire": {"name": "Sternenfeuer", "max": 10, "type": "magic_aoe", "element": 3, "mod": [30, 5], "hits": 3, "sp": [40, 3], "radius": 2, "cast": [2.2, 0.15], "delay": 1.5, "range": 9, "desc": "Brennende Sterne auf ein Gebiet (3 × 35–80%, Feuer)."},
	"wz_whirl": {"name": "Eiswirbel", "max": 10, "type": "magic_aoe", "element": 1, "mod": [20, 3], "hits": 4, "sp": [45, 3], "radius": 3, "cast": [3.0, 0.15], "delay": 1.8, "range": 9, "status": "freeze", "chance": [10, 3], "desc": "Eissturm (4 × 23–50%, Wasser), friert mit 13–40% ein."},
	"wz_orb": {"name": "Kugelblitz", "max": 10, "type": "magic", "element": 4, "mod": [30, 5], "hits_lv2": true, "sp": [20, 2], "cast": [0.8, 0.1], "delay": 0.8, "range": 9, "desc": "Kugelblitz mit 1–6 Treffern (je 35–80%, Wind)."},
	"wz_rift": {"name": "Erdbruch", "max": 10, "type": "magic_aoe", "element": 2, "mod": [30, 6], "hits": 2, "sp": [30, 2], "radius": 2, "cast": [1.6, 0.1], "delay": 1.2, "range": 9, "status": "stun", "chance": [5, 2], "desc": "Der Boden bricht auf (2 × 36–90%, Erde), betäubt mit 7–25%."},
	"wz_comet": {"name": "Komet", "max": 5, "type": "magic_aoe", "element": 0, "mod": [100, 20], "sp": [70, 5], "radius": 3, "cast": [4.0, 0.0], "delay": 2.0, "range": 9, "charge_use": 40, "req": {"wz_starfire": 5}, "desc": "Ein Komet schlägt ein (120–200%). Entlädt Resonanz: +40% je Resonanz."},
	"wz_focus": {"name": "Sternenfokus", "max": 5, "type": "buff", "sp": [30, 2], "dur": [30, 6], "buff": {"matk_pct": [0, 3]}, "desc": "MATK +3% pro Stufe für 36–60 s."},
	"wz_lore": {"name": "Sternenkunde", "max": 10, "type": "passive", "passive": {"matk_pct": [0, 1]}, "desc": "MATK +1% pro Stufe."},
	# sage
	"sa_flamerune": {"name": "Glutrune", "max": 5, "type": "buff", "sp": [30, 0], "dur": [60, 30], "buff": {"welem": 3, "atk": [0, 2]}, "desc": "Waffe wird feurig (Feuer), ATK +2 pro Stufe, 90–210 s."},
	"sa_frostrune": {"name": "Frostrune", "max": 5, "type": "buff", "sp": [30, 0], "dur": [60, 30], "buff": {"welem": 1, "atk": [0, 2]}, "desc": "Waffe wird eisig (Wasser), ATK +2 pro Stufe, 90–210 s."},
	"sa_stormrune": {"name": "Sturmrune", "max": 5, "type": "buff", "sp": [30, 0], "dur": [60, 30], "buff": {"welem": 4, "atk": [0, 2]}, "desc": "Waffe wird stürmisch (Wind), ATK +2 pro Stufe, 90–210 s."},
	"sa_rockrune": {"name": "Felsrune", "max": 5, "type": "buff", "sp": [30, 0], "dur": [60, 30], "buff": {"welem": 2, "atk": [0, 2]}, "desc": "Waffe wird steinern (Erde), ATK +2 pro Stufe, 90–210 s."},
	"sa_tome": {"name": "Buchkunde", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "cast_red": [0, 1], "weapon": ["book"]}, "desc": "+3 ATK und Zauberzeit −1% pro Stufe mit Büchern."},
	"sa_counter": {"name": "Gegenrune", "max": 5, "type": "buff", "sp": [25, 2], "dur": [30, 6], "buff": {"mdef": [0, 4], "rng_res": [0, 4]}, "desc": "MDEF +4 und −4% Fernschaden pro Stufe für 36–60 s."},
	"sa_circle": {"name": "Runenkreis", "max": 10, "type": "magic_aoe", "element": 8, "mod": [95, 19], "hits": 2, "sp": [25, 2], "radius": 2, "cast": [1.4, 0.1], "delay": 1.2, "range": 8, "desc": "Leuchtender Runenkreis (2 × 114–285%, Geist)."},
	"sa_dart": {"name": "Runenpfeil", "max": 10, "type": "magic", "element": 0, "mod": [50, 9], "hits": 3, "sp": [12, 1], "cast": [0.3, 0.02], "delay": 0.7, "range": 9, "desc": "Drei schnelle Runenpfeile (je 59–140%)."},
	# highwizard
	"hw_nova": {"name": "Supernova", "max": 5, "type": "magic_aoe", "element": 0, "mod": [215, 43], "sp": [90, 6], "radius": 3, "cast": [5.0, 0.0], "delay": 2.5, "range": 9, "charge_use": 50, "desc": "Ein Stern birst (258–430%). Entlädt Resonanz: +50% je Resonanz."},
	"hw_chain": {"name": "Sternenkette", "max": 10, "type": "magic", "element": 4, "mod": [40, 8], "hits": 5, "sp": [35, 3], "cast": [1.2, 0.1], "delay": 1.0, "range": 9, "desc": "Fünf verkettete Blitze (je 48–120%, Wind)."},
	"hw_timewarp": {"name": "Zeitfaden", "max": 5, "type": "buff", "sp": [40, 2], "dur": [30, 6], "buff": {"cast_red": [0, 8]}, "desc": "Zauberzeit −8% pro Stufe für 36–60 s."},
	"hw_well": {"name": "Astralquelle", "max": 5, "type": "passive", "passive": {"sp_pct": [0, 2], "spregen": [0, 2]}, "desc": "Max. SP +2% und SP-Regeneration +2 pro Stufe."},
	"hw_echo": {"name": "Echozauber", "max": 5, "type": "passive", "passive": {"doublecast": [10, 6]}, "desc": "Einzelzauber werden mit 16–40% Chance ein zweites Mal gewirkt."},
	# professor
	"pf_chain": {"name": "Runenkette", "max": 5, "type": "passive", "passive": {"doublecast": [15, 5]}, "desc": "Einzelzauber werden mit 20–40% Chance ein zweites Mal gewirkt."},
	"pf_break": {"name": "Bannbruch", "max": 10, "type": "magic", "element": 8, "mod": [400, 80], "sp": [30, 2], "cast": [1.0, 0.05], "delay": 1.0, "range": 9, "status": "curse", "chance": [10, 5], "desc": "Bricht Schutzzauber (480–1200%, Geist), verflucht mit 15–60%."},
	"pf_soul": {"name": "Seelenzapfen", "max": 5, "type": "magic", "element": 8, "mod": [300, 60], "hits": 2, "sp": [25, 2], "cast": [0.8, 0.0], "delay": 1.0, "range": 9, "charge_gain": 2, "desc": "Zapft das Ziel an (2 × 360–600%, Geist) und sammelt 2 Resonanz."},
	"pf_ward": {"name": "Runenwall", "max": 5, "type": "buff", "sp": [35, 2], "dur": [30, 6], "buff": {"rng_res": [0, 8], "mdef": [0, 5]}, "desc": "−8% Fernschaden und MDEF +5 pro Stufe für 36–60 s."},
	"pf_mind": {"name": "Gelehrtengeist", "max": 10, "type": "passive", "passive": {"matk_pct": [0, 2]}, "desc": "MATK +2% pro Stufe."},
	# archer
	"ar_eye": {"name": "Adlerblick", "max": 5, "type": "passive", "passive": {"range": [0, 1], "hit": [0, 2], "weapon": ["bow"]}, "desc": "Reichweite +1 und Treffer +2 pro Stufe mit Bogen."},
	"ar_steady": {"name": "Ruhige Hand", "max": 10, "type": "passive", "passive": {"dex": [0, 1], "crit": [0, 0.5]}, "desc": "DEX +1 und Kritisch +0,5 pro Stufe."},
	"ar_bowlore": {"name": "Bogenkunde", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["bow"]}, "desc": "+3 ATK pro Stufe mit Bögen."},
	"ar_needle": {"name": "Nadelschuss", "max": 10, "type": "ranged", "mod": [45, 6], "sp": [9, 1], "crit_bonus": 10, "charge_use": 30, "need": ["bow"], "delay": 0.6, "desc": "Präziser Schuss (51–105%, +10 Kritisch). Entlädt Fokus: +30% je Fokus."},
	"ar_fan": {"name": "Fächerschuss", "max": 10, "type": "aoe_target", "ranged": true, "mod": [25, 4], "sp": [15, 1], "radius": 1, "need": ["bow"], "req": {"ar_needle": 3}, "delay": 0.9, "desc": "Pfeilfächer auf ein Gebiet (29–65%)."},
	"ar_mark": {"name": "Zielmarke", "max": 5, "type": "special", "sp": [10, 1], "mark": [8, 3], "mark_dur": 15, "charge_gain": 2, "range": 12, "desc": "Markiert ein Ziel 15 s: es erleidet 11–23% mehr Schaden. Sammelt 2 Fokus."},
	"ar_retreat": {"name": "Rückzugsschuss", "max": 5, "type": "ranged", "mod": [45, 6], "sp": [10, 1], "push": true, "need": ["bow"], "req": {"ar_needle": 1}, "delay": 0.7, "desc": "Schuss, der das Ziel zurückwirft (51–75%)."},
	# hunter
	"hu_falcon": {"name": "Falkenbund", "max": 5, "type": "passive", "passive": {"falcon_chance": [2, 2]}, "desc": "Dein Falke greift bei Bogentreffern mit 4–12% Chance (+LUK/5) mit an."},
	"hu_talons": {"name": "Krallenschärfe", "max": 10, "type": "passive", "passive": {"falcon_atk": [0, 8]}, "req": {"hu_falcon": 1}, "desc": "Falkenschaden +8 pro Stufe."},
	"hu_dive": {"name": "Sturzflug", "max": 5, "type": "magic", "falcon": true, "falcon_mult": [1.0, 0.4], "sp": [18, 2], "delay": 1.0, "range": 12, "req": {"hu_falcon": 3}, "desc": "Der Falke stößt herab (140–300% Falkenschaden), trifft immer."},
	"hu_rootsnare": {"name": "Wurzelfalle", "max": 5, "type": "magic_aoe", "trap": true, "trap_mult": 0.06, "sp": [12, 0], "radius": 1, "status": "freeze", "chance": [40, 10], "range": 4, "delay": 1.0, "desc": "Wurzeln halten Gegner fest (50–90%) bei geringem Schaden."},
	"hu_embertrap": {"name": "Glutfalle", "max": 5, "type": "magic_aoe", "trap": true, "element": 3, "sp": [16, 3], "radius": 2, "range": 4, "delay": 1.5, "req": {"hu_rootsnare": 1}, "trap_mult": 0.3, "desc": "Explodierende Falle (Feuer), Schaden nach DEX und INT."},
	"hu_beast": {"name": "Wildkunde", "max": 10, "type": "passive", "passive": {"post_race": {"races": ["tier", "insekt"], "val": [0, 4]}}, "desc": "+4 Schaden pro Stufe gegen Tiere und Insekten."},
	"hu_hawkeye": {"name": "Falkenauge", "max": 5, "type": "buff", "sp": [20, 2], "dur": [40, 8], "buff": {"hit": [0, 3], "crit": [0, 1]}, "desc": "Treffer +3 und Kritisch +1 pro Stufe für 48–80 s."},
	# bard
	"ba_strings": {"name": "Saitenspiel", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["instrument"]}, "desc": "+3 ATK pro Stufe mit Instrumenten."},
	"ba_wave": {"name": "Klangwelle", "max": 10, "type": "ranged", "mod": [110, 15], "sp": [10, 1], "range": 7, "need": ["instrument"], "delay": 0.7, "desc": "Klangwelle auf ein Ziel bis 7 Felder (125–260%)."},
	"ba_vigor": {"name": "Lied der Ausdauer", "max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"hp_pct": [0, 3], "hpregen": [0, 2]}, "desc": "Max. HP +3% und HP-Regeneration +2 pro Stufe für 72–120 s."},
	"ba_wind": {"name": "Lied des Windes", "max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"aspd": [0, 2], "move": [0, 3]}, "desc": "Angriffstempo +2% und Lauftempo +3% pro Stufe für 72–120 s."},
	"ba_clarity": {"name": "Lied der Klarheit", "max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"cast_red": [0, 3], "spregen": [0, 1]}, "desc": "Zauberzeit −3% und SP-Regeneration +1 pro Stufe für 72–120 s."},
	"ba_discord": {"name": "Missklang", "max": 10, "type": "aoe_self", "mod": [25, 4], "hits": 2, "sp": [20, 2], "radius": 2, "need": ["instrument"], "split": 2, "delay": 1.0, "desc": "Schrille Töne um dich (2 × 29–65%)."},
	"ba_lullaby": {"name": "Schlummerweise", "max": 5, "type": "aoe_self", "mod": [30, 0], "sp": [20, 2], "radius": 2, "status": "sleep", "chance": [20, 6], "delay": 1.0, "desc": "Leise Melodie: schläfert Gegner um dich ein (26–50%)."},
	# dancer
	"da_veils": {"name": "Schleierkunst", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["whip"]}, "desc": "+3 ATK pro Stufe mit Peitschen."},
	"da_lash": {"name": "Peitschenschnalzer", "max": 10, "type": "melee", "mod": [105, 13], "sp": [10, 1], "range": 4, "need": ["whip"], "delay": 0.7, "desc": "Peitschenhieb bis 4 Felder (118–235%)."},
	"da_grace": {"name": "Schleier der Anmut", "max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"flee": [0, 3], "pdodge": [0, 1]}, "desc": "FLEE +3 und perfektes Ausweichen +1 pro Stufe für 72–120 s."},
	"da_fortune": {"name": "Glücksschleier", "max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"crit": [0, 2], "luk": [0, 1]}, "desc": "Kritisch +2 und LUK +1 pro Stufe für 72–120 s."},
	"da_ember": {"name": "Glutschleier", "max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"atk": [0, 4]}, "desc": "ATK +4 pro Stufe für 72–120 s."},
	"da_whirl": {"name": "Wirbeltanz", "max": 10, "type": "aoe_self", "mod": [15, 3], "hits": 3, "sp": [20, 2], "radius": 1, "split": 3, "delay": 1.0, "desc": "Drehung mit drei Treffern um dich (je 18–45%)."},
	"da_daze": {"name": "Taumelblick", "max": 5, "type": "melee", "mod": [50, 0], "sp": [15, 1], "range": 5, "status": "blind", "chance": [20, 6], "delay": 0.8, "desc": "Ein Blick, der blendet (26–50%)."},
	# clown
	"cl_dice": {"name": "Schicksalswürfel", "max": 5, "type": "special", "dice": true, "sp": [40, 0], "range": 9, "delay": 1.5, "desc": "Wirft einen Würfel auf das Ziel: von hohem Schaden über Schlaf bis zum Pech für dich."},
	"cl_knives": {"name": "Messerregen", "max": 10, "type": "aoe_target", "ranged": true, "mod": [65, 16], "hits": 4, "sp": [30, 2], "radius": 1, "range": 9, "delay": 1.2, "desc": "Wurfmesser auf ein Gebiet (4 × 81–225%)."},
	"cl_heroes": {"name": "Echo der Helden", "max": 5, "type": "buff", "sp": [40, 2], "dur": [60, 12], "buff": {"atk": [0, 3], "matk_pct": [0, 2]}, "desc": "ATK +3 und MATK +2% pro Stufe für 72–120 s."},
	"cl_juggle": {"name": "Jonglage", "max": 5, "type": "passive", "passive": {"aspd": [0, 2], "dex": [0, 1]}, "desc": "Angriffstempo +2% und DEX +1 pro Stufe."},
	"cl_brave": {"name": "Lied der Tapferen", "max": 5, "type": "buff", "sp": [35, 2], "dur": [60, 12], "buff": {"def": [0, 3], "mdef": [0, 2]}, "desc": "DEF +3 und MDEF +2 pro Stufe für 72–120 s."},
	# gypsy
	"gy_moonveil": {"name": "Mondschleier", "max": 5, "type": "buff", "sp": [40, 2], "dur": [60, 12], "buff": {"flee": [0, 4], "matk_pct": [0, 3]}, "desc": "FLEE +4 und MATK +3% pro Stufe für 72–120 s."},
	"gy_charm": {"name": "Bezauberung", "max": 5, "type": "magic", "mod": [40, 0], "sp": [25, 2], "range": 8, "status": "sleep", "chance": [30, 8], "cast": [0.6, 0.0], "delay": 1.0, "desc": "Ein Blick, der einschläfert (38–70%)."},
	"gy_crescent": {"name": "Sichelmondtanz", "max": 10, "type": "aoe_self", "mod": [90, 20], "hits": 3, "sp": [30, 2], "radius": 2, "split": 3, "delay": 1.2, "desc": "Mondsicheltanz mit drei Treffern um dich (je 110–290%)."},
	"gy_blessing": {"name": "Mondsegen", "max": 5, "type": "heal", "target": "self", "sp": [30, 3], "heal_mult": [0.8, 0.2], "desc": "Mondlicht heilt dich (100–180% einer Heilung)."},
	"gy_lunar": {"name": "Mondlicht", "max": 5, "type": "passive", "passive": {"spregen": [0, 2], "cast_red": [0, 2]}, "desc": "SP-Regeneration +2 und Zauberzeit −2% pro Stufe."},
	# sniper
	"sn_farshot": {"name": "Weitschuss", "max": 10, "type": "ranged", "mod": [75, 10], "sp": [24, 2], "crit_bonus": 20, "pierce": true, "charge_use": 35, "need": ["bow"], "delay": 1.0, "desc": "Schuss aus größter Ferne (85–175%), durchschlägt Rüstung, +20 Kritisch. Entlädt Fokus: +35% je Fokus."},
	"sn_storm": {"name": "Falkensturm", "max": 5, "type": "magic", "falcon": true, "falcon_mult": [2.0, 0.6], "sp": [35, 3], "delay": 1.5, "range": 12, "desc": "Der Falke stößt mehrfach herab (260–500% Falkenschaden)."},
	"sn_sight": {"name": "Scharfblick", "max": 10, "type": "passive", "passive": {"crit": [0, 1], "hit": [0, 3], "mastery": [0, 2], "weapon": ["bow"]}, "desc": "Kritisch +1, Treffer +3 und ATK +2 pro Stufe mit Bogen."},
	"sn_wind": {"name": "Windläufer", "max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"move": [0, 5], "flee": [0, 2]}, "desc": "Lauftempo +5% und FLEE +2 pro Stufe für 72–120 s."},
	"sn_volley": {"name": "Pfeilhagel", "max": 10, "type": "aoe_target", "ranged": true, "mod": [35, 7], "hits": 3, "sp": [35, 2], "radius": 2, "need": ["bow"], "delay": 1.3, "desc": "Hagel aus Pfeilen auf ein Gebiet (3 × 42–105%)."},
	# acolyte
	"ac_heal": {"name": "Kerzenschein", "max": 10, "type": "heal", "sp": [10, 3], "desc": "Heilt dich oder ein Ziel; schadet Untoten (Heilig). Sammelt 1 Andacht."},
	"ac_warmth": {"name": "Kerzenwärme", "max": 10, "type": "buff", "sp": [16, 2], "dur": [120, 12], "buff": {"hpregen": [0, 2], "spregen": [0, 1], "def": [0, 1]}, "desc": "HP-Regeneration +2, SP-Regeneration +1 und DEF +1 pro Stufe für 132–240 s."},
	"ac_swift": {"name": "Flinkes Licht", "max": 10, "type": "buff", "sp": [16, 2], "dur": [120, 12], "buff": {"move": [0, 3], "flee": [0, 2]}, "desc": "Lauftempo +3% und FLEE +2 pro Stufe für 132–240 s."},
	"ac_purge": {"name": "Läuterung", "max": 10, "type": "magic", "element": 6, "mod": [215, 39], "sp": [12, 2], "cast": [0.6, 0.04], "delay": 0.8, "range": 9, "evil_bonus": 50, "charge_use": 30, "req": {"ac_heal": 2}, "desc": "Heiliger Strahl (254–605%, +50% gegen Untote und Dämonen). Entlädt Andacht: +30% je Andacht."},
	"ac_ward": {"name": "Lichtbann", "max": 10, "type": "passive", "passive": {"post_race": {"races": ["untot", "daemon"], "val": [0, 3]}, "def_race": {"races": ["untot", "daemon"], "val": [0, 3]}}, "desc": "Gegen Untote und Dämonen: +3 Schaden und −3 erlittener Schaden pro Stufe."},
	"ac_beacon": {"name": "Leuchtfeuer", "max": 10, "type": "magic_aoe", "element": 6, "mod": [160, 24], "sp": [25, 2], "radius": 2, "cast": [1.0, 0.05], "delay": 1.0, "range": 8, "evil_bonus": 50, "req": {"ac_purge": 3}, "desc": "Lichtsäule auf ein Gebiet (184–400%, Heilig)."},
	"ac_cleanse": {"name": "Reinigung", "max": 1, "type": "heal", "target": "self", "sp": [12, 0], "cure": true, "heal_fixed": 0, "req": {"ac_heal": 1}, "desc": "Entfernt Gift, Blindheit, Stille, Fluch, Betäubung und Frost."},
	# priest
	"pr_sanctuary": {"name": "Lichtquelle", "max": 10, "type": "buff", "sp": [30, 2], "dur": [15, 0], "buff": {"regen": [0, 8]}, "desc": "Eine Quelle aus Licht heilt dich 15 s lang jede Sekunde um 8 HP pro Stufe."},
	"pr_shield": {"name": "Lichtschild", "max": 5, "type": "buff", "sp": [30, 3], "dur": [30, 0], "buff": {"barrier": [8, 3]}, "desc": "Schild, der 11–23% der max. HP an Schaden schluckt."},
	"pr_verdict": {"name": "Richtspruch", "max": 10, "type": "magic_aoe", "element": 6, "mod": [280, 50], "sp": [35, 2], "radius": 2, "cast": [1.5, 0.05], "delay": 1.3, "range": 9, "evil_bonus": 50, "charge_use": 25, "desc": "Heiliges Urteil auf ein Gebiet (330–780%). Entlädt Andacht: +25% je Andacht."},
	"pr_renewal": {"name": "Erneuerung", "max": 5, "type": "heal", "sp": [30, 4], "heal_mult": [1.4, 0.3], "desc": "Kräftige Heilung (170–290% einer Heilung)."},
	"pr_mace": {"name": "Kolbenweihe", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "hit": [0, 1], "weapon": ["mace"]}, "desc": "+3 ATK und +1 Treffer pro Stufe mit Streitkolben."},
	"pr_glow": {"name": "Heiliger Glanz", "max": 5, "type": "buff", "sp": [25, 2], "dur": [60, 24], "buff": {"welem": 6, "matk_pct": [0, 2]}, "desc": "Waffe wird heilig (Heilig), MATK +2% pro Stufe, 84–180 s."},
	"pr_circle": {"name": "Schutzkreis", "max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"def": [0, 3], "mdef": [0, 3]}, "desc": "DEF +3 und MDEF +3 pro Stufe für 72–120 s."},
	# highpriest
	"hp_radiance": {"name": "Strahlenkranz", "max": 5, "type": "buff", "sp": [60, 4], "dur": [30, 6], "buff": {"def": [0, 6], "mdef": [0, 6]}, "desc": "DEF +6 und MDEF +6 pro Stufe für 36–60 s."},
	"hp_judgment": {"name": "Sonnengericht", "max": 10, "type": "magic", "element": 6, "mod": [285, 51], "sp": [40, 3], "cast": [1.2, 0.0], "delay": 1.2, "range": 9, "evil_bonus": 50, "charge_use": 35, "desc": "Gleißendes Gericht (336–795%, Heilig). Entlädt Andacht: +35% je Andacht."},
	"hp_grace": {"name": "Gnadenstrom", "max": 5, "type": "heal", "sp": [45, 5], "heal_mult": [2.4, 0.4], "desc": "Starke Heilung (280–440% einer Heilung)."},
	"hp_halo": {"name": "Heiligenschein", "max": 5, "type": "passive", "passive": {"sp_pct": [0, 3], "spregen": [0, 2]}, "desc": "Max. SP +3% und SP-Regeneration +2 pro Stufe."},
	"hp_dawnray": {"name": "Morgenstrahl", "max": 10, "type": "magic_aoe", "element": 6, "mod": [215, 41], "sp": [55, 3], "radius": 3, "cast": [2.5, 0.0], "delay": 1.6, "range": 9, "evil_bonus": 50, "desc": "Ein Strahl der Morgensonne (256–625%, Heilig, großes Gebiet)."},
	# monk
	"mo_breath": {"name": "Tiefer Atem", "max": 5, "type": "special", "sp": [8, 0], "charge_gain": 1, "charge_cap_lv": true, "heal_pct": 2, "delay": 0.6, "desc": "Sammelt 1 Atem (höchstens so viele wie die Stufe) und heilt 2% HP. Jeder Atem: ATK +3."},
	"mo_fist": {"name": "Eisenfaust", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["knuckle", "fist"]}, "desc": "+3 ATK pro Stufe mit Schlagringen oder bloßen Fäusten."},
	"mo_flurry": {"name": "Wirbelfäuste", "max": 10, "type": "passive", "passive": {"proc": {"chance": [18, 1], "hits": 3, "mod": [80, 15], "weapon": ["knuckle", "fist", "mace"], "label": "Wirbelfäuste!"}}, "desc": "Grundangriffe werden mit 19–28% Chance zu drei Schlägen (je 95–230%)."},
	"mo_push": {"name": "Atemstoß", "max": 10, "type": "melee", "mod": [60, 10], "sp": [12, 1], "spheres": 1, "pierce": true, "req": {"mo_breath": 1}, "delay": 0.8, "desc": "Stoß, der jede Rüstung durchdringt (70–160%). Verbraucht 1 Atem."},
	"mo_spiritwave": {"name": "Geistwelle", "max": 5, "type": "melee", "mod": [30, 6], "range": 7, "sp": [15, 1], "charge_use": 80, "charge_need": 1, "req": {"mo_breath": 2}, "delay": 1.0, "desc": "Schleudert allen Atem auf ein Ziel bis 7 Felder (36–60%, +80% je Atem)."},
	"mo_calm": {"name": "Innere Ruhe", "max": 5, "type": "buff", "sp": [20, 2], "dur": [30, 6], "buff": {"def": [0, 5], "flee": [0, 2], "spregen": [0, 1]}, "desc": "DEF +5, FLEE +2 und SP-Regeneration +1 pro Stufe für 36–60 s."},
	"mo_windstep": {"name": "Windschritt", "max": 10, "type": "passive", "passive": {"flee": [0, 2]}, "desc": "FLEE +2 pro Stufe."},
	# champion
	"ch_stormbreath": {"name": "Sturmatem", "max": 1, "type": "special", "sp": [20, 0], "charge_fill": true, "delay": 1.0, "desc": "Füllt allen Atem auf einen Schlag."},
	"ch_thunder": {"name": "Donnerschlag", "max": 10, "type": "melee", "mod": [195, 35], "sp": [30, 2], "spheres": 2, "hp_cost_pct": 8, "pierce": true, "element": 4, "delay": 1.4, "desc": "Verheerender Schlag (230–545%, Wind), durchdringt Rüstung. Kostet 8% HP und 2 Atem."},
	"ch_chain": {"name": "Donnerkette", "max": 10, "type": "melee", "mod": [40, 9], "hits": 4, "sp": [20, 2], "spheres": 1, "split": 4, "delay": 1.0, "desc": "Vier blitzschnelle Schläge (je 49–130%). Verbraucht 1 Atem."},
	"ch_rumble": {"name": "Donnergrollen", "max": 5, "type": "aoe_self", "mod": [170, 28], "sp": [25, 2], "radius": 2, "status": "stun", "chance": [20, 5], "delay": 1.2, "desc": "Erschütterung um dich (198–310%), betäubt mit 25–45%."},
	"ch_steel": {"name": "Stahlkörper", "max": 5, "type": "passive", "passive": {"hp_pct": [0, 2], "def": [0, 2]}, "desc": "Max. HP +2% und DEF +2 pro Stufe."},
	# thief
	"th_shadowstep": {"name": "Schattenschritt", "max": 10, "type": "passive", "passive": {"flee": [0, 3]}, "desc": "FLEE +3 pro Stufe."},
	"th_twin": {"name": "Zwillingsstich", "max": 10, "type": "passive", "passive": {"proc": {"chance": [0, 4], "hits": 1, "mod": [100, 0], "weapon": ["dagger"], "label": "Zwilling!"}, "hit": [0, 1]}, "desc": "Mit Dolch: 4% pro Stufe Chance auf einen zweiten Stich, Treffer +1 pro Stufe."},
	"th_steal": {"name": "Langfinger", "max": 10, "type": "special", "sp": [10, 0], "range": 1, "desc": "Stiehlt einem Monster einen Gegenstand (einmal pro Monster). Chance steigt mit Stufe und DEX."},
	"th_ambush": {"name": "Hinterhalt", "max": 10, "type": "melee", "mod": [320, 44], "sp": [10, 1], "crit_bonus": 20, "charge_use": 35, "delay": 0.7, "desc": "Stich aus dem Verborgenen (364–760%, +20 Kritisch). Entlädt Schatten: +35% je Schatten."},
	"th_dust": {"name": "Staubwurf", "max": 5, "type": "melee", "mod": [220, 20], "sp": [9, 0], "element": 2, "status": "blind", "chance": [15, 5], "range": 3, "delay": 0.7, "desc": "Wirft Staub ins Gesicht (240–320%, Erde), blendet mit 20–40%."},
	"th_smoke": {"name": "Rauchwolke", "max": 5, "type": "buff", "sp": [15, 1], "dur": [10, 2], "buff": {"flee": [0, 5], "move": [0, 5]}, "desc": "FLEE +5 und Lauftempo +5% pro Stufe für 12–20 s."},
	"th_venom": {"name": "Giftklinge", "max": 5, "type": "buff", "sp": [15, 1], "dur": [60, 12], "buff": {"welem": 5, "atk": [0, 2]}, "desc": "Klinge wird giftig (Gift), ATK +2 pro Stufe für 72–120 s."},
	# assassin
	"as_pair": {"name": "Klingenpaar", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "crit": [0, 1], "weapon": ["katar"]}, "desc": "+3 ATK und Kritisch +1 pro Stufe mit Kristallklingen (Katar)."},
	"as_duskwhirl": {"name": "Dämmerwirbel", "max": 10, "type": "melee", "mod": [45, 11], "hits": 6, "sp": [16, 2], "need": ["katar"], "split": 6, "charge_use": 25, "delay": 1.0, "desc": "Sechs wirbelnde Hiebe (je 56–155%). Entlädt Schatten: +25% je Schatten."},
	"as_shadewalk": {"name": "Schattengang", "max": 5, "type": "buff", "sp": [20, 2], "dur": [15, 3], "buff": {"flee": [0, 6], "crit": [0, 2]}, "desc": "FLEE +6 und Kritisch +2 pro Stufe für 18–30 s."},
	"as_fog": {"name": "Dunstwolke", "max": 5, "type": "aoe_target", "mod": [60, 10], "sp": [20, 2], "radius": 1, "range": 6, "element": 5, "status": "poison", "chance": [30, 6], "delay": 1.0, "desc": "Giftwolke auf ein Gebiet (70–110%, Gift), vergiftet mit 36–60%."},
	"as_throw": {"name": "Klingenwurf", "max": 10, "type": "melee", "mod": [220, 34], "sp": [12, 1], "range": 6, "delay": 0.8, "desc": "Wirft eine Klinge bis 6 Felder (254–560%)."},
	"as_dusk": {"name": "Dämmerung", "max": 10, "type": "passive", "passive": {"dmg": [0, 1]}, "desc": "Schaden +1% pro Stufe."},
	# rogue
	"rg_snatcher": {"name": "Gelegenheit", "max": 10, "type": "passive", "passive": {"proc_steal": [1, 1]}, "desc": "Grundangriffe stehlen mit 2–11% Chance nebenbei."},
	"rg_disarm": {"name": "Entwaffnen", "max": 5, "type": "special", "status_skill": "stripw", "sp": [15, 2], "range": 1, "desc": "Nimmt dem Ziel die Waffe: Angriff −25% für 20 s."},
	"rg_rend": {"name": "Rüstungsriss", "max": 5, "type": "special", "status_skill": "stripa", "sp": [15, 2], "range": 1, "desc": "Reißt die Rüstung auf: DEF und VIT halbiert für 20 s."},
	"rg_backknife": {"name": "Messer im Rücken", "max": 10, "type": "melee", "mod": [170, 25], "sp": [16, 1], "crit_bonus": 30, "charge_use": 30, "delay": 0.9, "desc": "Gemeiner Stich (195–420%, +30 Kritisch). Entlädt Schatten: +30% je Schatten."},
	"rg_tripwire": {"name": "Stolperdraht", "max": 5, "type": "magic_aoe", "trap": true, "trap_mult": 0.31, "sp": [12, 0], "radius": 1, "range": 4, "status": "stun", "chance": [30, 8], "desc": "Draht lässt Gegner stolpern (38–70% Betäubung)."},
	"rg_feint": {"name": "Finte", "max": 5, "type": "buff", "sp": [15, 1], "dur": [30, 6], "buff": {"flee": [0, 4], "hit": [0, 2]}, "desc": "FLEE +4 und Treffer +2 pro Stufe für 36–60 s."},
	"rg_saber": {"name": "Säbelkunst", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["dagger", "sword"]}, "desc": "+3 ATK pro Stufe mit Dolch und Schwert."},
	# assassincross
	"ax_reap": {"name": "Nachternte", "max": 10, "type": "melee", "mod": [45, 12], "hits": 3, "sp": [30, 2], "need": ["katar"], "split": 3, "charge_use": 40, "delay": 1.2, "desc": "Drei Sichelhiebe (je 57–165%). Entlädt Schatten: +40% je Schatten."},
	"ax_shroud": {"name": "Nachtschleier", "max": 5, "type": "buff", "sp": [30, 2], "hp_cost_pct": 5, "dur": [20, 4], "buff": {"dmg": [0, 4], "flee": [0, 4]}, "desc": "Kostet 5% HP: Schaden +4% und FLEE +4 pro Stufe für 24–40 s."},
	"ax_moon": {"name": "Sichelmond", "max": 10, "type": "aoe_self", "mod": [60, 12], "sp": [35, 2], "radius": 2, "element": 7, "delay": 1.3, "desc": "Dunkle Sichel um dich (72–180%, Schatten)."},
	"ax_deathbane": {"name": "Todesgift", "max": 5, "type": "buff", "sp": [40, 2], "dur": [30, 6], "buff": {"welem": 5, "dmg": [0, 5]}, "desc": "Klinge mit Todesgift (Gift): Schaden +5% pro Stufe für 36–60 s."},
	"ax_master": {"name": "Sichelmeister", "max": 5, "type": "passive", "passive": {"crit": [0, 2], "weapon": ["katar"]}, "desc": "Kritisch +2 pro Stufe mit Kristallklingen."},
	# stalker
	"st_foxpath": {"name": "Fuchspfad", "max": 5, "type": "buff", "sp": [30, 2], "dur": [20, 4], "buff": {"move": [0, 6], "flee": [0, 5], "crit": [0, 2]}, "desc": "Lauftempo +6%, FLEE +5 und Kritisch +2 pro Stufe für 24–40 s."},
	"st_clearcut": {"name": "Kahlschlag", "max": 5, "type": "special", "status_skill": "stripall", "sp": [30, 2], "range": 1, "desc": "Nimmt dem Ziel Waffe und Rüstung zugleich."},
	"st_foxbite": {"name": "Fuchsbiss", "max": 10, "type": "melee", "mod": [210, 35], "sp": [28, 2], "pierce": true, "charge_use": 30, "delay": 1.0, "desc": "Biss aus dem Hinterhalt (245–560%), durchdringt Rüstung. Entlädt Schatten: +30% je Schatten."},
	"st_shadowdart": {"name": "Schattenpfeil", "max": 10, "type": "melee", "mod": [130, 25], "sp": [20, 2], "range": 8, "element": 7, "delay": 0.9, "desc": "Schattengeschoss bis 8 Felder (155–380%, Schatten)."},
	"st_instinct": {"name": "Fuchsinstinkt", "max": 5, "type": "passive", "passive": {"flee": [0, 3], "pdodge": [0, 1]}, "desc": "FLEE +3 und perfektes Ausweichen +1 pro Stufe."},
	# merchant
	"mc_enlarge": {"name": "Packesel", "max": 10, "type": "passive", "desc": "+200 Tragkraft pro Stufe."},
	"mc_discount": {"name": "Feilschen", "max": 10, "type": "passive", "desc": "Einkaufspreise bei Händlern 7–25% günstiger."},
	"mc_overcharge": {"name": "Marktschreier", "max": 10, "type": "passive", "desc": "Verkaufspreise 7–25% höher."},
	"mc_pushcart": {"name": "Handkarren", "max": 10, "type": "passive", "desc": "Erlaubt einen Handkarren (bei Lia mieten): 100 Plätze, 8000 Gewicht. Tempo 55–100%."},
	"mc_vending": {"name": "Marktstand", "max": 10, "type": "vending", "sp": [30, 0], "req": {"mc_pushcart": 3}, "desc": "Eröffnet einen Marktstand mit Waren aus dem Handkarren (Stufe+2 Warenarten)."},
	"mc_coin": {"name": "Münzwurf", "max": 10, "type": "melee", "mod": [110, 29], "sp": [5, 0], "gold": [20, 20], "range": 6, "charge_use": 20, "delay": 0.7, "desc": "Wirft schwere Münzen bis 6 Felder (139–400%). Kostet 40–220 Gold. Entlädt Schwung: +20% je Schwung."},
	"mc_cartswing": {"name": "Karrenschwung", "max": 10, "type": "aoe_self", "mod": [110, 16], "sp": [12, 1], "radius": 1, "need_cart": true, "charge_gain": 1, "delay": 0.9, "desc": "Schwingt den Handkarren um dich (126–270%), sammelt 1 Schwung."},
	"mc_goodmood": {"name": "Goldene Laune", "max": 5, "type": "buff", "sp": [15, 1], "dur": [60, 12], "buff": {"atk": [0, 3], "luk": [0, 1]}, "desc": "ATK +3 und LUK +1 pro Stufe für 72–120 s."},
	# blacksmith
	"bs_weaponry": {"name": "Waffenkenntnis", "max": 10, "type": "passive", "passive": {"mastery": [0, 2], "hit": [0, 2]}, "desc": "+2 ATK und +2 Treffer pro Stufe; verbessert das Schmieden."},
	"bs_anvil": {"name": "Ambossschlag", "max": 10, "type": "aoe_self", "mod": [200, 30], "sp": [15, 1], "radius": 1, "status": "stun", "chance": [15, 4], "charge_gain": 1, "delay": 1.0, "desc": "Schlag auf den Boden (230–500%), betäubt mit 19–55%, sammelt 1 Schwung."},
	"bs_glowrush": {"name": "Glutrausch", "max": 5, "type": "buff", "sp": [25, 2], "dur": [60, 12], "buff": {"aspd": [0, 3], "atk": [0, 2]}, "desc": "Angriffstempo +3% und ATK +2 pro Stufe für 72–120 s."},
	"bs_hardskin": {"name": "Gehärtete Haut", "max": 5, "type": "passive", "passive": {"def": [0, 2], "mdef": [0, 1]}, "desc": "DEF +2 und MDEF +1 pro Stufe."},
	"bs_greed": {"name": "Sammeltrieb", "max": 1, "type": "special", "sp": [10, 0], "desc": "Hebt alle Gegenstände im Umkreis von 2 Feldern auf einmal auf."},
	"bs_forge": {"name": "Esse", "max": 1, "type": "craft", "craft": "forge", "desc": "Öffnet die Esse: Eisen, Stahl und Waffen schmieden – mit Elementstein und Sternenstaub."},
	"bs_irontemper": {"name": "Eisenguss", "max": 5, "type": "passive", "req": {"bs_forge": 1}, "desc": "Erlaubt Eisen aus Eisenerz. +5% Erfolg pro Stufe."},
	"bs_steeltemper": {"name": "Stahlguss", "max": 5, "type": "passive", "req": {"bs_irontemper": 1}, "desc": "Erlaubt Stahl aus Eisen und Kohle. +5% Erfolg pro Stufe."},
	"bs_smith_dagger": {"name": "Dolchschmiede", "max": 3, "type": "passive", "req": {"bs_forge": 1}, "desc": "Dolche schmieden. +10% Erfolg pro Stufe."},
	"bs_smith_sword": {"name": "Schwertschmiede", "max": 3, "type": "passive", "req": {"bs_smith_dagger": 1}, "desc": "Schwerter schmieden. +10% Erfolg pro Stufe."},
	"bs_smith_axe": {"name": "Axtschmiede", "max": 3, "type": "passive", "req": {"bs_forge": 1}, "desc": "Äxte schmieden. +10% Erfolg pro Stufe."},
	"bs_smith_mace": {"name": "Kolbenschmiede", "max": 3, "type": "passive", "req": {"bs_forge": 1}, "desc": "Streitkolben schmieden. +10% Erfolg pro Stufe."},
	"bs_smith_spear": {"name": "Speerschmiede", "max": 3, "type": "passive", "req": {"bs_smith_dagger": 1}, "desc": "Speere schmieden. +10% Erfolg pro Stufe."},
	# alchemist
	"al_pharmacy": {"name": "Elixierkunde", "max": 10, "type": "craft", "craft": "brew", "desc": "Braut Tränke, Ätz- und Brandphiolen aus Kräutern (braucht eine Mixschale)."},
	"al_learning": {"name": "Mischkunst", "max": 10, "type": "passive", "passive": {"pot_bonus": [0, 5]}, "desc": "Tränke heilen 5% mehr pro Stufe; erhöht die Brau-Chance."},
	"al_acid": {"name": "Ätzphiole", "max": 10, "type": "melee", "mod": [205, 29], "sp": [15, 1], "range": 7, "pierce": true, "item_cost": "al_acidbottle", "delay": 0.9, "desc": "Säure frisst sich durch jede Rüstung (234–495%). Verbraucht eine Ätzphiole."},
	"al_firevial": {"name": "Brandphiole", "max": 10, "type": "aoe_target", "mod": [95, 16], "sp": [15, 1], "radius": 1, "range": 7, "element": 3, "item_cost": "al_firebottle", "delay": 0.9, "desc": "Brennende Phiole auf ein Gebiet (111–255%, Feuer). Verbraucht eine Brandphiole."},
	"al_toss": {"name": "Trankwurf", "max": 5, "type": "heal", "target": "self", "heal_pot": true, "sp": [1, 0], "desc": "Trinkt einen verstärkten Trank (Stufe 1 Rot … 4 Weiß, 5 Blau für SP)."},
	"al_axe": {"name": "Beilkunde", "max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["axe", "sword"]}, "desc": "+3 ATK pro Stufe mit Axt und Schwert."},
	"al_lacquer": {"name": "Schutzlack", "max": 5, "type": "buff", "sp": [20, 2], "dur": [60, 12], "buff": {"def": [0, 4]}, "desc": "DEF +4 pro Stufe für 72–120 s."},
	# whitesmith
	"ws_masterforge": {"name": "Sternenesse", "max": 5, "type": "passive", "passive": {"mastery": [0, 4], "hit": [0, 2]}, "desc": "+4 ATK und +2 Treffer pro Stufe; Schmieden gelingt 5% öfter pro Stufe."},
	"ws_skyanvil": {"name": "Himmelsamboss", "max": 10, "type": "melee", "mod": [360, 78], "sp": [20, 2], "gold": [100, 50], "charge_use": 30, "delay": 1.2, "desc": "Ein Amboss stürzt herab (438–1140%). Kostet 150–600 Gold. Entlädt Schwung: +30% je Schwung."},
	"ws_glowblade": {"name": "Glutklinge", "max": 5, "type": "buff", "sp": [40, 2], "dur": [30, 6], "buff": {"dmg": [0, 3], "atk": [0, 5]}, "desc": "Schaden +3% und ATK +5 pro Stufe für 36–60 s."},
	"ws_sparks": {"name": "Funkenschlag", "max": 10, "type": "aoe_self", "mod": [215, 36], "sp": [30, 2], "radius": 2, "element": 3, "delay": 1.2, "desc": "Funken sprühen um dich (251–575%, Feuer)."},
	"ws_stardust": {"name": "Sternenstaubhaut", "max": 5, "type": "passive", "passive": {"hp_pct": [0, 2], "mdef": [0, 2]}, "desc": "Max. HP +2% und MDEF +2 pro Stufe."},
	# creator
	"ct_plant": {"name": "Kräutergarten", "max": 5, "type": "special", "sp": [10, 0], "desc": "Zieht 1–5 Kräuter (Rot, Gelb, Weiß, Blau)."},
	"ct_bomb": {"name": "Essenzbombe", "max": 10, "type": "aoe_target", "mod": [370, 74], "sp": [30, 2], "radius": 2, "range": 7, "pierce": true, "item_cost": "al_acidbottle", "delay": 1.2, "desc": "Explodierende Essenz (444–1110%), durchdringt Rüstung. Verbraucht eine Ätzphiole."},
	"ct_armor": {"name": "Essenzpanzer", "max": 5, "type": "buff", "sp": [40, 2], "dur": [60, 12], "buff": {"def": [0, 6], "mdef": [0, 6]}, "desc": "DEF +6 und MDEF +6 pro Stufe für 72–120 s."},
	"ct_mist": {"name": "Heilnebel", "max": 5, "type": "heal", "target": "self", "sp": [30, 3], "heal_mult": [1.0, 0.3], "desc": "Ein Nebel aus Essenzen heilt dich (130–250% einer Heilung)."},
	"ct_lore": {"name": "Essenzkunde", "max": 5, "type": "passive", "passive": {"pot_bonus": [0, 5], "int": [0, 1]}, "desc": "Tränke wirken 5% stärker und INT +1 pro Stufe."},
}

# ---------------------------------------------------------------- Items
# type: use, etc, weapon, armor, card
var ITEMS = {
	"gold": {"name": "Gold", "type": "etc", "icon": "coin", "price": 1, "weight": 0},
	"pot_red": {"name": "Roter Trank", "type": "use", "icon": "pot_red", "price": 50, "weight": 7,
		"heal": [45, 65], "desc": "Heilt 45–65 HP."},
	"pot_orange": {"name": "Orangener Trank", "type": "use", "icon": "pot_orange", "price": 200, "weight": 10,
		"heal": [105, 145], "desc": "Heilt 105–145 HP."},
	"pot_yellow": {"name": "Gelber Trank", "type": "use", "icon": "pot_yellow", "price": 550, "weight": 13,
		"heal": [175, 235], "desc": "Heilt 175–235 HP."},
	"pot_white": {"name": "Weißer Trank", "type": "use", "icon": "pot_white", "price": 1200, "weight": 15,
		"heal": [325, 405], "desc": "Heilt 325–405 HP."},
	"pot_blue": {"name": "Blauer Trank", "type": "use", "icon": "pot_blue", "price": 1500, "weight": 15,
		"sp": [40, 60], "desc": "Stellt 40–60 SP wieder her."},
	"pot_green": {"name": "Grüner Trank", "type": "use", "icon": "pot_green", "price": 40, "weight": 7,
		"cure": true, "desc": "Heilt Gift, Blindheit, Stille, Fluch, Betäubung und Erstarrung."},
	"wing_return": {"name": "Heimkehrflügel", "type": "use", "icon": "m_wing", "price": 300, "weight": 5,
		"warp": "save", "desc": "Bringt dich zu deinem Speicherpunkt."},
	"feather_tp": {"name": "Sprungfeder", "type": "use", "icon": "m_feather", "price": 60, "weight": 5,
		"warp": "random", "desc": "Teleportiert dich an einen zufälligen Ort der Karte."},
	"ore": {"name": "Lumenerz", "type": "etc", "icon": "m_ore", "price": 400, "weight": 10,
		"desc": "Seltenes Erz. Der Schmied braucht es zum Verfeinern."},
	# Materialien
	"m_jelly": {"name": "Glibber", "type": "etc", "icon": "m_jelly", "price": 6, "weight": 1},
	"m_fur": {"name": "Weiches Fell", "type": "etc", "icon": "m_fur", "price": 10, "weight": 1},
	"m_spore": {"name": "Pilzsporen", "type": "etc", "icon": "m_spore", "price": 16, "weight": 1},
	"m_shell": {"name": "Käferpanzer", "type": "etc", "icon": "m_shell", "price": 24, "weight": 1},
	"m_petal": {"name": "Dornblüte", "type": "etc", "icon": "m_petal", "price": 30, "weight": 1},
	"m_wolffur": {"name": "Wolfspelz", "type": "etc", "icon": "m_wolffur", "price": 48, "weight": 1},
	"m_stinger": {"name": "Bienenstachel", "type": "etc", "icon": "m_stinger", "price": 56, "weight": 1},
	"m_club": {"name": "Koboldknüppel", "type": "etc", "icon": "m_club", "price": 70, "weight": 3},
	"m_moss": {"name": "Uraltes Moos", "type": "etc", "icon": "m_moss", "price": 90, "weight": 1},
	"m_claw": {"name": "Skorpionschere", "type": "etc", "icon": "m_claw", "price": 110, "weight": 1},
	"m_bone": {"name": "Alter Knochen", "type": "etc", "icon": "m_bone", "price": 130, "weight": 1},
	"m_ember": {"name": "Glutkern", "type": "etc", "icon": "m_ember", "price": 160, "weight": 1},
	"m_scale": {"name": "Echsenschuppe", "type": "etc", "icon": "m_scale", "price": 180, "weight": 1},
	"m_batwing": {"name": "Fledermausflügel", "type": "etc", "icon": "m_batwing", "price": 210, "weight": 1},
	"m_ecto": {"name": "Geisterhauch", "type": "etc", "icon": "m_ecto", "price": 260, "weight": 1},
	"m_shadow": {"name": "Schattensplitter", "type": "etc", "icon": "m_shadow", "price": 300, "weight": 1},
	"m_crystal": {"name": "Lichtkristall", "type": "etc", "icon": "m_crystal", "price": 400, "weight": 2},
	"m_wyrmscale": {"name": "Wyrmschuppe", "type": "etc", "icon": "m_wyrmscale", "price": 5000, "weight": 5},
	# Waffen: wtype, atk, lv, slots, (matk)
	# Pfeile (Munition wie in RO): ATK wird zur Bogen-ATK addiert, das Element ersetzt das Waffenelement
	"am_arrow": {"name": "Pfeil", "type": "ammo", "icon": "am_arrow", "atk": 25, "element": 0, "price": 1, "weight": 0, "desc": "Einfacher Pfeil. ATK 25, Neutral."},
	"am_firearrow": {"name": "Feuerpfeil", "type": "ammo", "icon": "am_firearrow", "atk": 30, "element": 3, "price": 3, "weight": 0, "desc": "Brennender Pfeil. ATK 30, Feuer."},
	"am_icearrow": {"name": "Kristallpfeil", "type": "ammo", "icon": "am_icearrow", "atk": 30, "element": 1, "price": 3, "weight": 0, "desc": "Eiskalter Pfeil. ATK 30, Wasser."},
	"am_windarrow": {"name": "Sturmpfeil", "type": "ammo", "icon": "am_windarrow", "atk": 30, "element": 4, "price": 3, "weight": 0, "desc": "Pfeil mit Windfedern. ATK 30, Wind."},
	"am_stonearrow": {"name": "Steinpfeil", "type": "ammo", "icon": "am_stonearrow", "atk": 30, "element": 2, "price": 3, "weight": 0, "desc": "Pfeil mit Steinspitze. ATK 30, Erde."},
	"am_silverarrow": {"name": "Silberpfeil", "type": "ammo", "icon": "am_silverarrow", "atk": 30, "element": 6, "price": 3, "weight": 0, "desc": "Geweihter Silberpfeil. ATK 30, Heilig – ideal gegen Untote."},
	"am_shadowarrow": {"name": "Schattenpfeil", "type": "ammo", "icon": "am_shadowarrow", "atk": 30, "element": 7, "price": 4, "weight": 0, "desc": "Pfeil aus Schattenholz. ATK 30, Schatten."},
	"wp_knife": {"name": "Messer", "type": "weapon", "wtype": "dagger", "icon": "w_dagger", "atk": 17, "lv": 1, "slots": 3, "price": 50, "weight": 40},
	"wp_stiletto": {"name": "Stilett", "type": "weapon", "wtype": "dagger", "icon": "w_dagger", "atk": 39, "lv": 12, "slots": 2, "price": 1200, "weight": 50},
	"wp_kris": {"name": "Wellendolch", "type": "weapon", "wtype": "dagger", "icon": "w_dagger", "atk": 70, "lv": 24, "slots": 1, "price": 6000, "weight": 50},
	"wp_moondagger": {"name": "Mondsicheldolch", "type": "weapon", "wtype": "dagger", "icon": "w_dagger", "atk": 105, "lv": 40, "slots": 1, "matk": 15, "price": 20000, "weight": 50},
	"wp_shortsword": {"name": "Kurzschwert", "type": "weapon", "wtype": "sword", "icon": "w_sword", "atk": 25, "lv": 2, "slots": 3, "price": 100, "weight": 50},
	"wp_saber": {"name": "Krummsäbel", "type": "weapon", "wtype": "sword", "icon": "w_sword", "atk": 49, "lv": 2, "slots": 2, "price": 1500, "weight": 60},
	"wp_broadsword": {"name": "Breitschwert", "type": "weapon", "wtype": "sword", "icon": "w_sword", "atk": 85, "lv": 18, "slots": 2, "price": 7000, "weight": 80},
	"wp_runesword": {"name": "Runenschwert", "type": "weapon", "wtype": "sword", "icon": "w_sword", "atk": 120, "lv": 33, "slots": 1, "price": 18000, "weight": 90},
	"wp_greatsword": {"name": "Bihänder", "type": "weapon", "wtype": "2hsword", "icon": "w_bigsword", "atk": 130, "lv": 18, "slots": 2, "price": 10000, "weight": 150},
	"wp_flamberge": {"name": "Flammenklinge", "type": "weapon", "wtype": "2hsword", "icon": "w_bigsword", "atk": 180, "lv": 33, "slots": 1, "element": 3, "price": 32000, "weight": 200},
	"wp_spear": {"name": "Speer", "type": "weapon", "wtype": "spear", "icon": "w_spear", "atk": 44, "lv": 4, "slots": 3, "price": 800, "weight": 70},
	"wp_glaive": {"name": "Glefe", "type": "weapon", "wtype": "spear", "icon": "w_spear", "atk": 99, "lv": 18, "slots": 2, "price": 8000, "weight": 120},
	"wp_partisan": {"name": "Partisane", "type": "weapon", "wtype": "spear", "icon": "w_spear", "atk": 128, "lv": 33, "slots": 1, "price": 16000, "weight": 140},
	"wp_club": {"name": "Keule", "type": "weapon", "wtype": "mace", "icon": "w_mace", "atk": 23, "lv": 2, "slots": 3, "price": 100, "weight": 70},
	"wp_mace": {"name": "Streitkolben", "type": "weapon", "wtype": "mace", "icon": "w_mace", "atk": 54, "lv": 14, "slots": 2, "price": 2400, "weight": 80},
	"wp_morningstar": {"name": "Morgenstern", "type": "weapon", "wtype": "mace", "icon": "w_mace", "atk": 110, "lv": 27, "slots": 1, "price": 15000, "weight": 150},
	"wp_hatchet": {"name": "Beil", "type": "weapon", "wtype": "axe", "icon": "w_axe", "atk": 38, "lv": 3, "slots": 3, "price": 500, "weight": 80},
	"wp_battleaxe": {"name": "Streitaxt", "type": "weapon", "wtype": "axe", "icon": "w_axe", "atk": 80, "lv": 14, "slots": 2, "price": 5400, "weight": 110},
	"wp_doubleaxe": {"name": "Doppelaxt", "type": "weapon", "wtype": "axe", "icon": "w_axe", "atk": 155, "lv": 28, "slots": 1, "price": 22000, "weight": 200},
	"wp_rod": {"name": "Holzstab", "type": "weapon", "wtype": "rod", "icon": "w_rod", "atk": 15, "matk": 15, "lv": 1, "slots": 3, "price": 50, "weight": 40},
	"wp_wand": {"name": "Zauberstab", "type": "weapon", "wtype": "rod", "icon": "w_rod", "atk": 25, "matk": 35, "lv": 12, "slots": 2, "int": 1, "price": 3000, "weight": 40},
	"wp_arcane": {"name": "Arkanstab", "type": "weapon", "wtype": "rod", "icon": "w_staff", "atk": 40, "matk": 70, "lv": 30, "slots": 1, "int": 3, "price": 15000, "weight": 60},
	"wp_crystalstaff": {"name": "Kristallstab", "type": "weapon", "wtype": "rod", "icon": "w_staff", "atk": 60, "matk": 120, "lv": 50, "slots": 1, "int": 4, "price": 40000, "weight": 70},
	"wp_bow": {"name": "Kurzbogen", "type": "weapon", "wtype": "bow", "icon": "w_bow", "atk": 15, "lv": 1, "slots": 3, "price": 400, "weight": 50},
	"wp_compbow": {"name": "Kompositbogen", "type": "weapon", "wtype": "bow", "icon": "w_bow", "atk": 29, "lv": 4, "slots": 3, "price": 2500, "weight": 60},
	"wp_longbow": {"name": "Langbogen", "type": "weapon", "wtype": "bow", "icon": "w_bow", "atk": 50, "lv": 18, "slots": 2, "price": 6000, "weight": 100},
	"wp_crossbow": {"name": "Armbrust", "type": "weapon", "wtype": "bow", "icon": "w_bow", "atk": 65, "lv": 18, "slots": 1, "price": 9000, "weight": 90},
	"wp_warbow": {"name": "Kriegsbogen", "type": "weapon", "wtype": "bow", "icon": "w_bow", "atk": 90, "lv": 33, "slots": 1, "price": 18000, "weight": 120},
	"wp_jur": {"name": "Klingenfaust", "type": "weapon", "wtype": "katar", "icon": "w_katar", "atk": 125, "lv": 33, "slots": 2, "price": 15000, "weight": 140},
	"wp_clawkatar": {"name": "Klauenkatar", "type": "weapon", "wtype": "katar", "icon": "w_katar", "atk": 148, "lv": 44, "slots": 1, "price": 28000, "weight": 150},
	"wp_stormkatar": {"name": "Sturmkatar", "type": "weapon", "wtype": "katar", "icon": "w_katar", "atk": 180, "lv": 60, "slots": 1, "element": 4, "price": 60000, "weight": 160},
	# Spätere Waffenstufen (Lv 55–95): Ziel für wiedergeborene Helden bis Level 150
	"wp_starshard": {"name": "Sternsplitter", "type": "weapon", "wtype": "dagger", "icon": "w_dagger", "sprite": "wp_moondagger", "atk": 140, "lv": 55, "slots": 1, "price": 82500, "weight": 50},
	"wp_zeniththorn": {"name": "Zenitdorn", "type": "weapon", "wtype": "dagger", "icon": "w_dagger", "sprite": "wp_moondagger", "atk": 185, "lv": 80, "slots": 1, "price": 240000, "weight": 60},
	"wp_dawnblade": {"name": "Morgenklinge", "type": "weapon", "wtype": "sword", "icon": "w_sword", "sprite": "wp_runesword", "atk": 165, "lv": 55, "slots": 1, "price": 82500, "weight": 100},
	"wp_skyedge": {"name": "Himmelsschneide", "type": "weapon", "wtype": "sword", "icon": "w_sword", "sprite": "wp_runesword", "atk": 215, "lv": 80, "slots": 1, "price": 240000, "weight": 110},
	"wp_glacierbreaker": {"name": "Gletscherbrecher", "type": "weapon", "wtype": "2hsword", "icon": "w_bigsword", "sprite": "wp_flamberge", "atk": 240, "lv": 55, "slots": 1, "price": 82500, "weight": 200},
	"wp_sunfall": {"name": "Sonnenfall", "type": "weapon", "wtype": "2hsword", "icon": "w_bigsword", "sprite": "wp_flamberge", "atk": 310, "lv": 80, "slots": 1, "price": 240000, "weight": 220},
	"wp_stormlance": {"name": "Sturmlanze", "type": "weapon", "wtype": "spear", "icon": "w_spear", "sprite": "wp_partisan", "atk": 175, "lv": 55, "slots": 1, "price": 82500, "weight": 160},
	"wp_cometpike": {"name": "Kometenspieß", "type": "weapon", "wtype": "spear", "icon": "w_spear", "sprite": "wp_partisan", "atk": 230, "lv": 80, "slots": 1, "price": 240000, "weight": 180},
	"wp_bellmace": {"name": "Glockenkeule", "type": "weapon", "wtype": "mace", "icon": "w_mace", "sprite": "wp_morningstar", "atk": 150, "lv": 55, "slots": 1, "price": 82500, "weight": 120},
	"wp_starmaul": {"name": "Sternhammer", "type": "weapon", "wtype": "mace", "icon": "w_mace", "sprite": "wp_morningstar", "atk": 200, "lv": 80, "slots": 1, "price": 240000, "weight": 140},
	"wp_basaltaxe": {"name": "Basaltaxt", "type": "weapon", "wtype": "axe", "icon": "w_axe", "sprite": "wp_doubleaxe", "atk": 205, "lv": 55, "slots": 1, "price": 82500, "weight": 200},
	"wp_volcanocleaver": {"name": "Vulkanspalter", "type": "weapon", "wtype": "axe", "icon": "w_axe", "sprite": "wp_doubleaxe", "atk": 265, "lv": 80, "slots": 1, "price": 240000, "weight": 220},
	"wp_mistbow": {"name": "Nebelbogen", "type": "weapon", "wtype": "bow", "icon": "w_bow", "sprite": "wp_warbow", "atk": 125, "lv": 55, "slots": 1, "price": 82500, "weight": 110},
	"wp_polarbow": {"name": "Polarbogen", "type": "weapon", "wtype": "bow", "icon": "w_bow", "sprite": "wp_warbow", "atk": 165, "lv": 80, "slots": 1, "price": 240000, "weight": 120},
	"wp_twilightclaw": {"name": "Zwielichtkralle", "type": "weapon", "wtype": "katar", "icon": "w_katar", "sprite": "wp_stormkatar", "atk": 195, "lv": 75, "slots": 1, "price": 112500, "weight": 160},
	"wp_nighthawk": {"name": "Nachtfalke", "type": "weapon", "wtype": "katar", "icon": "w_katar", "sprite": "wp_stormkatar", "atk": 225, "lv": 95, "slots": 1, "price": 285000, "weight": 170},
	"wp_anvilfist": {"name": "Ambossfaust", "type": "weapon", "wtype": "knuckle", "icon": "w_knuckle", "sprite": "wp_claw", "atk": 155, "lv": 55, "slots": 1, "price": 82500, "weight": 80},
	"wp_titangrip": {"name": "Titanenpranke", "type": "weapon", "wtype": "knuckle", "icon": "w_knuckle", "sprite": "wp_claw", "atk": 205, "lv": 80, "slots": 1, "price": 240000, "weight": 90},
	"wp_windharp": {"name": "Windharfe", "type": "weapon", "wtype": "instrument", "icon": "w_instrument", "sprite": "wp_harp", "atk": 145, "lv": 55, "slots": 1, "price": 82500, "weight": 90},
	"wp_spherelute": {"name": "Sphärenlaute", "type": "weapon", "wtype": "instrument", "icon": "w_instrument", "sprite": "wp_harp", "atk": 190, "lv": 80, "slots": 1, "price": 240000, "weight": 100},
	"wp_silvercord": {"name": "Silberschnur", "type": "weapon", "wtype": "whip", "icon": "w_whip", "sprite": "wp_wire", "atk": 145, "lv": 55, "slots": 1, "price": 82500, "weight": 60},
	"wp_comettail": {"name": "Kometenschweif", "type": "weapon", "wtype": "whip", "icon": "w_whip", "sprite": "wp_wire", "atk": 190, "lv": 80, "slots": 1, "price": 240000, "weight": 70},
	"wp_moonstaff": {"name": "Mondstab", "type": "weapon", "wtype": "rod", "icon": "w_staff", "sprite": "wp_crystalstaff", "atk": 75, "matk": 160, "lv": 70, "slots": 1, "int": 5, "price": 105000, "weight": 75},
	"wp_aeonstaff": {"name": "Äonenstab", "type": "weapon", "wtype": "rod", "icon": "w_staff", "sprite": "wp_crystalstaff", "atk": 90, "matk": 210, "lv": 90, "slots": 1, "int": 7, "price": 270000, "weight": 80},
	"wp_staratlas": {"name": "Sternenatlas", "type": "weapon", "wtype": "book", "icon": "w_book", "sprite": "wp_grimoire", "atk": 160, "matk": 60, "lv": 55, "slots": 1, "price": 82500, "weight": 70},
	"wp_tidecodex": {"name": "Codex der Gezeiten", "type": "weapon", "wtype": "book", "icon": "w_book", "sprite": "wp_grimoire", "atk": 210, "matk": 80, "lv": 80, "slots": 1, "price": 240000, "weight": 80},
	# Rüstungen: slot, def, mdef, lv, slots, jobs (optional Liste erlaubter Jobs)
	"ar_shirt": {"name": "Baumwollhemd", "type": "armor", "slot": "armor", "icon": "a_cloth", "def": 1, "lv": 1, "slots": 1, "price": 30, "weight": 10},
	"ar_jacket": {"name": "Wams", "type": "armor", "slot": "armor", "icon": "a_leather", "def": 2, "lv": 1, "slots": 1, "price": 200, "weight": 30},
	"ar_adventurer": {"name": "Abenteurerkluft", "type": "armor", "slot": "armor", "icon": "a_cloth", "def": 3, "lv": 1, "slots": 1, "price": 1000, "weight": 50},
	"ar_leather": {"name": "Lederrüstung", "type": "armor", "slot": "armor", "icon": "a_leather", "def": 5, "lv": 10, "slots": 1, "price": 4000, "weight": 80},
	"ar_chain": {"name": "Kettenhemd", "type": "armor", "slot": "armor", "icon": "a_plate", "def": 8, "lv": 30, "slots": 1, "price": 12000, "weight": 330,
		"jobs": ["swordman", "merchant", "acolyte", "knight", "blacksmith", "priest"]},
	"ar_plate": {"name": "Vollplatte", "type": "armor", "slot": "armor", "icon": "a_plate", "def": 10, "lv": 40, "slots": 1, "price": 25000, "weight": 450,
		"jobs": ["swordman", "knight", "blacksmith"]},
	"ar_silkrobe": {"name": "Seidenrobe", "type": "armor", "slot": "armor", "icon": "a_robe", "def": 3, "mdef": 10, "lv": 10, "slots": 1, "price": 5000, "weight": 40},
	"ar_holyrobe": {"name": "Weihrobe", "type": "armor", "slot": "armor", "icon": "a_holyrobe", "def": 6, "mdef": 5, "lv": 40, "slots": 1, "price": 20000, "weight": 60,
		"jobs": ["acolyte", "priest"]},
	"ar_shadowcoat": {"name": "Schattenmantel", "type": "armor", "slot": "armor", "icon": "a_leather", "def": 5, "flee": 10, "lv": 30, "slots": 1, "price": 16000, "weight": 60,
		"jobs": ["thief", "assassin", "archer", "hunter"]},
	"sh_guard": {"name": "Faustschild", "type": "armor", "slot": "shield", "icon": "a_shield", "def": 3, "lv": 1, "slots": 1, "price": 500, "weight": 30},
	"sh_buckler": {"name": "Rundschild", "type": "armor", "slot": "shield", "icon": "a_shield", "def": 4, "lv": 14, "slots": 1, "price": 14000, "weight": 60},
	"sh_tower": {"name": "Turmschild", "type": "armor", "slot": "shield", "icon": "a_ironshield", "def": 6, "lv": 30, "slots": 1, "price": 30000, "weight": 200,
		"jobs": ["swordman", "knight", "merchant", "blacksmith", "acolyte", "priest"]},
	# Neue Waffentypen (Mönch, Weiser, Barde, Tänzerin)
	"wp_waghnak": {"name": "Tigerkralle", "type": "weapon", "wtype": "knuckle", "icon": "w_knuckle", "atk": 30, "lv": 1, "slots": 3, "price": 1000, "weight": 10},
	"wp_knuckle": {"name": "Schlagring", "type": "weapon", "wtype": "knuckle", "icon": "w_knuckle", "atk": 50, "lv": 12, "slots": 2, "price": 3500, "weight": 15},
	"wp_studded": {"name": "Nietenfaust", "type": "weapon", "wtype": "knuckle", "icon": "w_knuckle", "atk": 85, "lv": 24, "slots": 1, "price": 12000, "weight": 20},
	"wp_claw": {"name": "Drachenklaue", "type": "weapon", "wtype": "knuckle", "icon": "w_knuckle", "atk": 115, "lv": 40, "slots": 1, "price": 30000, "weight": 30},
	"wp_book": {"name": "Zauberbuch", "type": "weapon", "wtype": "book", "icon": "w_book", "atk": 45, "matk": 10, "lv": 1, "slots": 3, "price": 1000, "weight": 50},
	"wp_tome": {"name": "Foliant", "type": "weapon", "wtype": "book", "icon": "w_book", "atk": 85, "matk": 25, "lv": 15, "slots": 2, "int": 1, "price": 9000, "weight": 70},
	"wp_grimoire": {"name": "Grimoire", "type": "weapon", "wtype": "book", "icon": "w_book", "atk": 120, "matk": 45, "lv": 35, "slots": 1, "int": 2, "price": 28000, "weight": 80},
	"wp_violin": {"name": "Fiedel", "type": "weapon", "wtype": "instrument", "icon": "w_instrument", "atk": 50, "lv": 1, "slots": 3, "price": 1200, "weight": 40},
	"wp_lute": {"name": "Laute", "type": "weapon", "wtype": "instrument", "icon": "w_instrument", "atk": 70, "lv": 14, "slots": 2, "dex": 1, "price": 8000, "weight": 50},
	"wp_harp": {"name": "Harfe", "type": "weapon", "wtype": "instrument", "icon": "w_instrument", "atk": 105, "lv": 32, "slots": 1, "int": 2, "price": 25000, "weight": 60},
	"wp_rope": {"name": "Seilpeitsche", "type": "weapon", "wtype": "whip", "icon": "w_whip", "atk": 45, "lv": 1, "slots": 3, "price": 1200, "weight": 30},
	"wp_lariat": {"name": "Lasso", "type": "weapon", "wtype": "whip", "icon": "w_whip", "atk": 70, "lv": 14, "slots": 2, "agi": 1, "price": 8000, "weight": 40},
	"wp_wire": {"name": "Drahtpeitsche", "type": "weapon", "wtype": "whip", "icon": "w_whip", "atk": 105, "lv": 32, "slots": 1, "luk": 2, "price": 25000, "weight": 50},
	# Kopfbedeckungen Mitte und unten (wie die drei Kopfplätze in RO)
	"hd_glasses": {"name": "Brille", "type": "armor", "slot": "head_mid", "icon": "a_glasses", "int": 1, "lv": 1, "slots": 0, "price": 3000, "weight": 10},
	"hd_eyepatch": {"name": "Augenklappe", "type": "armor", "slot": "head_mid", "icon": "a_eyepatch", "hit": 3, "lv": 10, "slots": 0, "price": 6000, "weight": 10, "desc": "HIT +3"},
	"hd_shades": {"name": "Sonnenbrille", "type": "armor", "slot": "head_mid", "icon": "a_shades", "lv": 20, "slots": 1, "price": 15000, "weight": 10,
		"fx": {"imm_blind": 1}, "desc": "Immun gegen Blindheit."},
	"hd_monocle": {"name": "Monokel", "type": "armor", "slot": "head_mid", "icon": "a_monocle", "int": 1, "dex": 1, "lv": 30, "slots": 0, "price": 20000, "weight": 10},
	"hd_pipe": {"name": "Pfeife", "type": "armor", "slot": "head_low", "icon": "a_pipe", "luk": 1, "lv": 1, "slots": 0, "price": 2000, "weight": 10},
	"hd_rose": {"name": "Rose im Mund", "type": "armor", "slot": "head_low", "icon": "a_rose", "luk": 2, "lv": 10, "slots": 0, "price": 8000, "weight": 5},
	"hd_ironmask": {"name": "Eiserne Maske", "type": "armor", "slot": "head_low", "icon": "a_mask", "def": 2, "lv": 20, "slots": 1, "price": 14000, "weight": 30},
	"hd_gasmask": {"name": "Atemmaske", "type": "armor", "slot": "head_low", "icon": "a_gasmask", "def": 1, "lv": 30, "slots": 0, "price": 22000, "weight": 30,
		"fx": {"imm_poison": 1}, "desc": "Immun gegen Gift."},
	"hd_ribbon": {"name": "Schleife", "type": "armor", "slot": "head", "icon": "a_ribbon", "def": 1, "int": 1, "mdef": 3, "lv": 15, "slots": 1, "price": 9000, "weight": 10},
	# Schmiedematerial
	"m_ironore": {"name": "Eisenerz", "type": "etc", "icon": "m_ironore", "price": 50, "weight": 15, "desc": "Rohes Erz. Ein Schmied härtet daraus Eisen."},
	"m_iron": {"name": "Eisen", "type": "etc", "icon": "m_iron", "price": 200, "weight": 10, "desc": "Gehärtetes Eisen – Grundstoff für Waffen."},
	"m_coal": {"name": "Kohle", "type": "etc", "icon": "m_coal", "price": 150, "weight": 5, "desc": "Brennstoff für die Stahlhärtung."},
	"m_steel": {"name": "Stahl", "type": "etc", "icon": "m_steel", "price": 800, "weight": 10, "desc": "Edler Stahl für bessere Waffen."},
	"m_starcrumb": {"name": "Sternenstaub", "type": "etc", "icon": "m_starcrumb", "price": 500, "weight": 1, "desc": "Funkelnder Staub. Jedes Korn macht eine geschmiedete Waffe stärker."},
	"m_flameheart": {"name": "Flammenherz", "type": "etc", "icon": "m_flameheart", "price": 1500, "weight": 30, "desc": "Elementstein Feuer – zum Schmieden von Feuerwaffen."},
	"m_icyheart": {"name": "Frostherz", "type": "etc", "icon": "m_icyheart", "price": 1500, "weight": 30, "desc": "Elementstein Wasser – zum Schmieden von Wasserwaffen."},
	"m_windheart": {"name": "Windherz", "type": "etc", "icon": "m_windheart", "price": 1500, "weight": 30, "desc": "Elementstein Wind – zum Schmieden von Windwaffen."},
	"m_earthheart": {"name": "Erdherz", "type": "etc", "icon": "m_earthheart", "price": 1500, "weight": 30, "desc": "Elementstein Erde – zum Schmieden von Erdwaffen."},
	# Brauzutaten
	"m_redherb": {"name": "Rotes Kraut", "type": "etc", "icon": "m_redherb", "price": 18, "weight": 3, "desc": "Heilkraut für Rote Tränke."},
	"m_yellowherb": {"name": "Gelbes Kraut", "type": "etc", "icon": "m_yellowherb", "price": 40, "weight": 3, "desc": "Heilkraut für Gelbe Tränke."},
	"m_whiteherb": {"name": "Weißes Kraut", "type": "etc", "icon": "m_whiteherb", "price": 90, "weight": 3, "desc": "Starkes Heilkraut für Weiße Tränke."},
	"m_blueherb": {"name": "Blaues Kraut", "type": "etc", "icon": "m_blueherb", "price": 150, "weight": 3, "desc": "Geistkraut für Blaue Tränke."},
	"m_bottle": {"name": "Leere Flasche", "type": "etc", "icon": "m_bottle", "price": 10, "weight": 2, "desc": "Für Tränke und Flaschen der Alchemisten."},
	"m_bowl": {"name": "Mischschale", "type": "etc", "icon": "m_bowl", "price": 8, "weight": 1, "desc": "Wird bei jedem Brauversuch verbraucht."},
	"al_acidbottle": {"name": "Säureflasche", "type": "etc", "icon": "al_acidbottle", "price": 250, "weight": 10, "desc": "Für Säureterror und Säuredemonstration."},
	"al_firebottle": {"name": "Brandflasche", "type": "etc", "icon": "al_firebottle", "price": 250, "weight": 10, "desc": "Für den Skill Brandflasche."},
	"hd_band": {"name": "Stirnband", "type": "armor", "slot": "head", "icon": "a_band", "def": 1, "lv": 1, "slots": 0, "price": 400, "weight": 10},
	"hd_cap": {"name": "Lederkappe", "type": "armor", "slot": "head", "icon": "a_hat", "def": 3, "lv": 10, "slots": 1, "price": 3000, "weight": 30},
	"hd_helm": {"name": "Eisenhelm", "type": "armor", "slot": "head", "icon": "a_helm", "def": 6, "lv": 30, "slots": 1, "price": 22000, "weight": 80},
	"hd_wizhat": {"name": "Spitzhut", "type": "armor", "slot": "head", "icon": "a_hat", "def": 2, "int": 2, "mdef": 3, "lv": 20, "slots": 1, "price": 15000, "weight": 30,
		"jobs": ["mage", "wizard"]},
	"gm_hood": {"name": "Kapuze", "type": "armor", "slot": "garment", "icon": "a_cape", "def": 1, "lv": 1, "slots": 1, "price": 1000, "weight": 20},
	"gm_muffler": {"name": "Wollumhang", "type": "armor", "slot": "garment", "icon": "a_cape", "def": 2, "lv": 10, "slots": 1, "price": 5000, "weight": 40},
	"gm_riding": {"name": "Reitermantel", "type": "armor", "slot": "garment", "icon": "a_redcape", "def": 4, "flee": 5, "lv": 30, "slots": 1, "price": 20000, "weight": 60},
	"sh_sandals": {"name": "Sandalen", "type": "armor", "slot": "shoes", "icon": "a_shoes", "def": 1, "lv": 1, "slots": 1, "price": 400, "weight": 20},
	"sh_boots": {"name": "Stiefel", "type": "armor", "slot": "shoes", "icon": "a_boots", "def": 4, "lv": 20, "slots": 1, "price": 18000, "weight": 60},
	"sh_featherboots": {"name": "Federstiefel", "type": "armor", "slot": "shoes", "icon": "a_boots", "def": 3, "agi": 2, "lv": 35, "slots": 1, "price": 30000, "weight": 40},
	"ac_strring": {"name": "Kraftring", "type": "armor", "slot": "acc", "icon": "a_ring", "str": 2, "lv": 20, "slots": 0, "price": 20000, "weight": 10},
	"ac_intring": {"name": "Weisheitsring", "type": "armor", "slot": "acc", "icon": "a_ringblue", "int": 2, "lv": 20, "slots": 0, "price": 20000, "weight": 10},
	"ac_clip": {"name": "Klammer", "type": "armor", "slot": "acc", "icon": "a_ring", "lv": 1, "slots": 1, "sp": 10, "price": 8000, "weight": 10},
	"ac_luckbrooch": {"name": "Glücksbrosche", "type": "armor", "slot": "acc", "icon": "a_ringblue", "luk": 3, "lv": 25, "slots": 0, "price": 18000, "weight": 10},
}

# ---------------------------------------------------------------- Haustiere (wie in RO)
# tame: Köder, rate: Grund-Zähmungschance in %, food: Lieblingsfutter, bonus ab Treue "Herzlich"
var PETS = {
	"gelblob": {"tame": "tm_apple", "rate": 50, "food": "pf_juice", "bonus": {"luk": 2, "crit": 1}, "text": "LUK +2, Krit +1",
		"talk": ["Blubb!", "*wabbel*", "Blubb blubb ♥"]},
	"wiesenhase": {"tame": "tm_carrot", "rate": 45, "food": "pf_feed", "bonus": {"agi": 1, "flee": 3}, "text": "AGI +1, FLEE +3",
		"talk": ["*mümmel*", "*hoppel*", "*schnupper*"]},
	"pilzling": {"tame": "tm_spore", "rate": 40, "food": "pf_nectar", "bonus": {"vit": 1, "hp": 60}, "text": "VIT +1, Max. HP +60",
		"talk": ["Pff!", "*staub*", "Pilz-pilz!"]},
	"panzerkaefer": {"tame": "tm_leaf", "rate": 35, "food": "pf_nectar", "bonus": {"def": 3}, "text": "DEF +3",
		"talk": ["*klack*", "*krabbel*", "Zzz..."]},
	"waldwolf": {"tame": "tm_bone", "rate": 25, "food": "pf_meat", "bonus": {"atk": 10}, "text": "ATK +10",
		"talk": ["Wuff!", "Auuuuh!", "*hechel*"]},
	"stachelbiene": {"tame": "tm_honey", "rate": 25, "food": "pf_nectar", "bonus": {"hit": 6, "crit": 2}, "text": "HIT +6, Krit +2",
		"talk": ["Bzzz!", "Summ summ", "*brumm*"]},
	"feuerimp": {"tame": "tm_ember", "rate": 15, "food": "pf_ether", "bonus": {"int": 2, "mdef": 3}, "text": "INT +2, MDEF +3",
		"talk": ["Hehehe!", "*knister*", "Feuer! Feuer!"]},
	"irrlicht": {"tame": "tm_lantern", "rate": 12, "food": "pf_ether", "bonus": {"int": 1, "sp": 50}, "text": "INT +1, Max. SP +50",
		"talk": ["...", "*flacker*", "Huuu~"]},
	"hoehlenfledermaus": {"tame": "tm_fruit", "rate": 15, "food": "pf_meat", "bonus": {"agi": 2, "lifesteal": 1}, "text": "AGI +2, 1% Lebensraub",
		"talk": ["Kiii!", "*flatter*", "Kikiki!"]},
}
const PET_TAME_ITEMS := {
	"tm_apple": ["Unreifer Apfel", 300], "tm_carrot": ["Zarte Karotte", 300], "tm_spore": ["Leuchtpilz", 400],
	"tm_leaf": ["Tautropfenblatt", 500], "tm_bone": ["Saftiger Knochen", 1200], "tm_honey": ["Honigwabe", 1200],
	"tm_ember": ["Glutkohle", 3000], "tm_lantern": ["Seelenlaterne", 3500], "tm_fruit": ["Nachtfrucht", 3000],
}
const PET_FOODS := {
	"pf_juice": ["Apfelsaft", 60], "pf_feed": ["Tierfutter", 80], "pf_nectar": ["Blütennektar", 120],
	"pf_meat": ["Frisches Fleisch", 150], "pf_ether": ["Ätherelixier", 300],
}
const SHOP_PET := ["tm_apple", "tm_carrot", "tm_spore", "tm_leaf", "tm_bone", "tm_honey", "tm_ember", "tm_lantern", "tm_fruit",
	"pf_juice", "pf_feed", "pf_nectar", "pf_meat", "pf_ether"]
const PET_INTIMACY := [[0, "Abweisend"], [100, "Scheu"], [250, "Neutral"], [750, "Herzlich"], [910, "Treu"]]


func _init() -> void:
	# Waffen je Beruf wie in RO (aus der ASPD-Tabelle: nur Waffen mit eigenem Tempo sind erlaubt)
	for j in JOBS:
		if RO.JOBS.has(j):
			var ws: Array = []
			for k in RO.JOBS[j].aspd:
				if k != "fist" and not ws.has(k):
					ws.append(k)
			JOBS[j].weapons = ws
	for mid in PETS:
		var pd: Dictionary = PETS[mid]
		var t: Array = PET_TAME_ITEMS[pd.tame]
		ITEMS[pd.tame] = {"name": t[0], "type": "use", "icon": pd.tame, "price": t[1], "weight": 5, "tame": mid,
			"desc": "Zähmungsköder für %s. Benutzen und das Monster anklicken – je schwächer es ist, desto eher klappt es." % MOBS[mid].name}
		ITEMS["egg_" + mid] = {"name": MOBS[mid].name + "-Ei", "type": "egg", "icon": "egg_" + mid, "price": 20, "weight": 10,
			"egg": mid, "desc": "Ein Haustier-Ei. Benutzen, um dein %s auszubrüten. Treue-Bonus: %s" % [MOBS[mid].name, pd.text]}
	for fid in PET_FOODS:
		var f: Array = PET_FOODS[fid]
		var who: Array = []
		for mid in PETS:
			if PETS[mid].food == fid:
				who.append(MOBS[mid].name)
		ITEMS[fid] = {"name": f[0], "type": "use", "icon": fid, "price": f[1], "weight": 3, "petfood": true,
			"desc": "Haustierfutter. Lieblingsfutter von: " + ", ".join(who)}


func intimacy_name(v: int) -> String:
	var n: String = PET_INTIMACY[0][1]
	for e in PET_INTIMACY:
		if v >= int(e[0]):
			n = e[1]
	return n


# Karten: slot (weapon, armor, shield, head, garment, shoes, acc) + Effekte
var CARDS = {
	# Waffenkarten: Rasse / Größe / Element des Ziels, Statuseffekte beim Angriff
	"pilzling": {"slot": "weapon", "fx": {"sa_poison": 5, "atk": 5}},
	"waldwolf": {"slot": "weapon", "fx": {"race_tier": 20}},
	"stachelbiene": {"slot": "weapon", "fx": {"size_0": 15, "atk": 5}},
	"holzkobold": {"slot": "weapon", "fx": {"size_1": 15, "atk": 5}},
	"skelettkrieger": {"slot": "weapon", "fx": {"size_2": 15, "atk": 5}},
	"sandskorpion": {"slot": "weapon", "fx": {"ele_2": 20, "str": 1}},
	"hoehlenfledermaus": {"slot": "weapon", "fx": {"sa_blind": 5, "hit": 3}},
	# Rüstungskarten: Status, Rüstungselement
	"gelblob": {"slot": "armor", "fx": {"luk": 2, "pdodge": 1}},
	"moosgolem": {"slot": "armor", "fx": {"armor_el": 2, "def": 1}},
	"kristallwyrm": {"slot": "armor", "fx": {"armor_el": 1, "hp_pct": 20, "imm_freeze": 1}, "mvp": true},
	# Schilde: weniger Schaden von einer Rasse
	"panzerkaefer": {"slot": "shield", "fx": {"rres_tier": 25, "def": 1}},
	"kristallgolem": {"slot": "shield", "fx": {"rres_drache": 30, "def": 2}},
	# Umhänge: weniger Schaden von einem Element
	"wuestenechse": {"slot": "garment", "fx": {"eres_0": 20}},
	"feuerimp": {"slot": "garment", "fx": {"eres_3": 30, "mdef": 2}},
	# Kopf: Immunität gegen Zustände
	"dornling": {"slot": "head", "fx": {"imm_sleep": 1, "agi": 1}},
	"irrlicht": {"slot": "head", "fx": {"imm_silence": 1, "sp_pct": 10}},
	# Schuhe und Accessoires
	"wiesenhase": {"slot": "shoes", "fx": {"agi": 1, "flee": 5}},
	"schattenkobold": {"slot": "acc", "fx": {"agi": 2, "dex": 2, "imm_blind": 1}},
}

# ---------------------------------------------------------------- Kartensets (wie die Karten-Kombos in RO)
var CARD_SETS = [
	{"name": "Wiesenfreunde", "cards": ["gelblob", "wiesenhase", "pilzling"], "fx": {"hp": 300, "sp": 40, "luk": 3}},
	{"name": "Rudeljagd", "cards": ["waldwolf", "stachelbiene"], "fx": {"atk": 15, "crit": 5}},
	{"name": "Golempanzer", "cards": ["moosgolem", "kristallgolem"], "fx": {"def": 5, "mdef": 5, "rres_formlos": 15}},
	{"name": "Schattenbund", "cards": ["schattenkobold", "hoehlenfledermaus"], "fx": {"flee": 12, "crit": 7}},
	{"name": "Wüstenwind", "cards": ["sandskorpion", "wuestenechse"], "fx": {"str": 3, "agi": 3, "eres_2": 15}},
	{"name": "Geisterwelt", "cards": ["irrlicht", "feuerimp"], "fx": {"int": 3, "matk_pct": 10}},
	{"name": "Kriegerbund", "cards": ["holzkobold", "skelettkrieger", "dornling"], "fx": {"atk": 25, "hit": 15, "imm_stun": 1}},
	{"name": "Kristallhort", "cards": ["kristallwyrm", "kristallgolem"], "fx": {"str": 3, "agi": 3, "vit": 3, "int": 3, "dex": 3, "luk": 3}},
]

# ---------------------------------------------------------------- Schmieden & Brauen
## Rezepte: Material, Skill, Basis-Erfolg. Geschmiedete Waffen haben keine Slots, dafür Element und Sternenstaub (+5 ATK je Korn).
var FORGE = {
	"m_iron": {"skill": "bs_irontemper", "mats": [["m_ironore", 1]], "base": 40, "n": 1},
	"m_steel": {"skill": "bs_steeltemper", "mats": [["m_iron", 5], ["m_coal", 1]], "base": 30, "n": 1},
	"wp_knife": {"skill": "bs_smith_dagger", "mats": [["m_iron", 1]], "base": 55},
	"wp_stiletto": {"skill": "bs_smith_dagger", "mats": [["m_iron", 3], ["m_steel", 1]], "base": 40},
	"wp_kris": {"skill": "bs_smith_dagger", "mats": [["m_steel", 3], ["ore", 1]], "base": 20},
	"wp_shortsword": {"skill": "bs_smith_sword", "mats": [["m_iron", 2]], "base": 50},
	"wp_saber": {"skill": "bs_smith_sword", "mats": [["m_iron", 4], ["m_steel", 1]], "base": 38},
	"wp_broadsword": {"skill": "bs_smith_sword", "mats": [["m_steel", 4], ["ore", 1]], "base": 20},
	"wp_hatchet": {"skill": "bs_smith_axe", "mats": [["m_iron", 3]], "base": 48},
	"wp_battleaxe": {"skill": "bs_smith_axe", "mats": [["m_steel", 2], ["m_iron", 3]], "base": 35},
	"wp_club": {"skill": "bs_smith_mace", "mats": [["m_iron", 2]], "base": 52},
	"wp_mace": {"skill": "bs_smith_mace", "mats": [["m_iron", 3], ["m_steel", 1]], "base": 38},
	"wp_morningstar": {"skill": "bs_smith_mace", "mats": [["m_steel", 4], ["ore", 1]], "base": 18},
	"wp_spear": {"skill": "bs_smith_spear", "mats": [["m_iron", 3]], "base": 48},
	"wp_glaive": {"skill": "bs_smith_spear", "mats": [["m_steel", 2], ["m_iron", 4]], "base": 32},
}
const FORGE_STONES := {"m_flameheart": 3, "m_icyheart": 1, "m_windheart": 4, "m_earthheart": 2}
var BREW = {
	"pot_red": {"mats": [["m_redherb", 1], ["m_bottle", 1]], "base": 30},
	"pot_yellow": {"mats": [["m_yellowherb", 1], ["m_bottle", 1]], "base": 20},
	"pot_white": {"mats": [["m_whiteherb", 1], ["m_bottle", 1]], "base": 10},
	"pot_blue": {"mats": [["m_blueherb", 1], ["m_bottle", 1]], "base": 0},
	"pot_green": {"mats": [["m_spore", 1], ["m_redherb", 1], ["m_bottle", 1]], "base": 25},
	"al_acidbottle": {"mats": [["m_spore", 2], ["m_bottle", 1]], "base": 20},
	"al_firebottle": {"mats": [["m_coal", 1], ["m_jelly", 1], ["m_bottle", 1]], "base": 20},
}

const STATUS_NAMES := {"poison": "Gift", "stun": "Betäubung", "freeze": "Frost", "blind": "Blindheit",
	"silence": "Stille", "sleep": "Schlaf", "curse": "Fluch"}
const FX_NAMES := {"str": "STR", "agi": "AGI", "vit": "VIT", "int": "INT", "dex": "DEX", "luk": "LUK",
	"hp": "Max. HP", "sp": "Max. SP", "atk": "ATK", "matk": "MATK", "def": "DEF", "mdef": "MDEF",
	"flee": "FLEE", "hit": "HIT", "crit": "Krit", "pdodge": "Perfektes Ausweichen", "aspd": "ASPD"}


func fx_text(fx: Dictionary) -> String:
	## Klartext für Karten-/Haustier-/Ausrüstungseffekte wie in RO-Kartenbeschreibungen
	var out: Array[String] = []
	for k in fx:
		var v = fx[k]
		var ks: String = str(k)
		if FX_NAMES.has(ks):
			out.append("%s %+d" % [FX_NAMES[ks], int(v)])
		elif ks == "hp_pct":
			out.append("Max. HP %+d%%" % int(v))
		elif ks == "sp_pct":
			out.append("Max. SP %+d%%" % int(v))
		elif ks == "dmg":
			out.append("Schaden %+d%%" % int(v))
		elif ks == "lifesteal":
			out.append("%d%% des Schadens als HP" % int(v))
		elif ks == "armor_el":
			out.append("Rüstungselement: " + ELEMENTS[int(v)])
		elif ks == "welem":
			out.append("Waffenelement: " + ELEMENTS[int(v)])
		elif ks.begins_with("race_"):
			out.append("+%d%% Schaden gegen %s" % [int(v), RACES.get(ks.substr(5), ks.substr(5))])
		elif ks.begins_with("size_"):
			out.append("+%d%% Schaden gegen %s" % [int(v), ["kleine", "mittelgroße", "große"][int(ks.substr(5))] + " Monster"])
		elif ks.begins_with("ele_"):
			out.append("+%d%% Schaden gegen Element %s" % [int(v), ELEMENTS[int(ks.substr(4))]])
		elif ks.begins_with("rres_"):
			out.append("−%d%% Schaden von %s" % [int(v), RACES.get(ks.substr(5), ks.substr(5))])
		elif ks.begins_with("eres_"):
			out.append("−%d%% Schaden vom Element %s" % [int(v), ELEMENTS[int(ks.substr(5))]])
		elif ks.begins_with("sa_"):
			out.append("%d%% Chance auf %s beim Angriff" % [int(v), STATUS_NAMES.get(ks.substr(3), ks.substr(3))])
		elif ks.begins_with("imm_"):
			out.append("Immun gegen " + STATUS_NAMES.get(ks.substr(4), ks.substr(4)))
		elif ks == "boss":
			out.append("+%d%% Schaden gegen MVPs" % int(v))
	return "\n".join(out)

# ---------------------------------------------------------------- Monster
# Werte, die fehlen, werden in mob() aus dem Level berechnet.
var MOBS = {
	"gelblob": {"looter": true, "snd": "blob", "name": "Gelblob", "lv": 1, "el_lv": 1, "prof": "blob", "el": 1, "race": "pflanze", "size": 1, "speed": 55, "hpm": 1.0,
		"drops": [["m_jelly", 70], ["pot_red", 8], ["wp_knife", 1], ["m_bottle", 20], ["m_redherb", 25], ["m_yellowherb", 18], ["m_redherb", 15], ["m_ironore", 12], ["m_redherb", 30], ["m_whiteherb", 6], ["hd_pipe", 2], ["m_windheart", 3], ["m_yellowherb", 15], ["m_ironore", 20], ["m_coal", 10], ["hd_eyepatch", 2], ["m_earthheart", 4], ["m_whiteherb", 10], ["m_ironore", 15], ["m_flameheart", 2], ["hd_glasses", 3], ["m_ironore", 22], ["m_iron", 8], ["hd_ironmask", 1], ["wp_knuckle", 1], ["m_coal", 25], ["m_flameheart", 5], ["wp_violin", 1], ["wp_book", 1], ["m_steel", 3], ["wp_rope", 1], ["hd_shades", 1], ["m_blueherb", 10], ["m_starcrumb", 4], ["hd_rose", 1], ["m_starcrumb", 8], ["m_blueherb", 12], ["wp_tome", 1], ["hd_monocle", 1], ["m_steel", 6], ["wp_studded", 1], ["wp_lariat", 1], ["hd_gasmask", 1], ["m_icyheart", 6], ["m_steel", 8], ["wp_harp", 1], ["wp_grimoire", 1], ["hd_ribbon", 1], ["m_starcrumb", 50], ["wp_claw", 10], ["wp_wire", 10]]},
	"wiesenhase": {"ai": [{"id": "teleport", "hp": 0.3, "chance": 40, "cd": 8, "name": "Flucht"}], "snd": "beast", "name": "Wiesenhase", "lv": 3, "el_lv": 1, "prof": "swift", "el": 0, "race": "tier", "size": 0, "speed": 80,
		"drops": [["m_fur", 60], ["pot_red", 10], ["feather_tp", 4]]},
	"pilzling": {"ai": [{"id": "heal", "hp": 0.5, "pct": 20, "chance": 25, "cd": 10, "name": "Sporenheilung"}], "snd": "plant", "inflict": ["poison", 5, 10.0], "name": "Pilzling", "lv": 5, "el_lv": 1, "prof": "balanced", "el": 2, "race": "pflanze", "size": 0, "speed": 50,
		"drops": [["m_spore", 60], ["pot_red", 10], ["pot_green", 10], ["hd_band", 1]]},
	"panzerkaefer": {"ai": [{"id": "guard", "hp": 0.5, "dur": 8, "chance": 40, "cd": 15, "name": "Panzer schließen"}], "snd": "insect", "name": "Panzerkäfer", "lv": 7, "el_lv": 1, "prof": "tank", "el": 2, "race": "insekt", "size": 0, "speed": 60, "def": 15,
		"drops": [["m_shell", 55], ["pot_orange", 4], ["sh_sandals", 2]]},
	"dornling": {"ai": [{"id": "bolt", "el": 2, "mult": 1.3, "cast": 1.0, "range": 6, "chance": 25, "cd": 5, "name": "Dornenschuss"}], "snd": "plant", "inflict": ["sleep", 4, 5.0], "name": "Dornling", "lv": 9, "el_lv": 1, "prof": "archer", "el": 2, "race": "pflanze", "size": 1, "speed": 0, "range": 3,
		"drops": [["m_petal", 60], ["pot_blue", 2], ["wp_rod", 3]], "ranged": true},
	"waldwolf": {"assist": true, "ai": [{"id": "bash", "mult": 2.0, "chance": 20, "cd": 6, "name": "Reißender Biss"}], "snd": "beast", "name": "Waldwolf", "lv": 13, "el_lv": 1, "prof": "swift", "el": 2, "race": "tier", "size": 1, "speed": 110, "aggro": true,
		"drops": [["m_wolffur", 55], ["pot_orange", 6], ["wp_stiletto", 1], ["gm_hood", 2]]},
	"stachelbiene": {"assist": true, "ai": [{"id": "bash", "mult": 1.6, "status": "poison", "chance": 15, "cd": 6, "name": "Giftstachel"}], "snd": "insect", "name": "Stachelbiene", "lv": 16, "el_lv": 1, "prof": "swift", "el": 4, "race": "insekt", "size": 0, "speed": 100, "aggro": true,
		"drops": [["m_stinger", 55], ["pot_orange", 6], ["wp_compbow", 1]]},
	"holzkobold": {"looter": true, "ai": [{"id": "rage", "hp": 0.35, "dur": 12, "chance": 50, "cd": 20, "name": "Wutanfall"}], "snd": "humanoid", "name": "Holzkobold", "lv": 19, "el_lv": 1, "prof": "brute", "el": 0, "race": "mensch", "size": 1, "speed": 85,
		"drops": [["m_club", 50], ["pot_orange", 8], ["ore", 3], ["wp_hatchet", 2], ["ar_leather", 1]]},
	"moosgolem": {"ai": [{"id": "stomp", "el": 2, "mult": 1.4, "radius": 2, "chance": 20, "cd": 8, "name": "Erdstampfer"}], "snd": "golem", "inflict": ["stun", 6, 1.5], "name": "Moosgolem", "lv": 23, "el_lv": 3, "prof": "tank", "el": 2, "race": "formlos", "size": 2, "speed": 45, "def": 30, "hpm": 1.6,
		"drops": [["m_moss", 55], ["pot_yellow", 4], ["ore", 5], ["sh_guard", 2]]},
	"sandskorpion": {"assist": true, "ai": [{"id": "bash", "mult": 1.8, "status": "poison", "chance": 20, "cd": 6, "name": "Giftstachel"}], "snd": "insect", "name": "Sandskorpion", "lv": 26, "el_lv": 1, "prof": "brute", "el": 3, "race": "insekt", "size": 0, "speed": 95, "aggro": true,
		"drops": [["m_claw", 55], ["pot_yellow", 5], ["wp_kris", 1]]},
	"skelettkrieger": {"assist": true, "ai": [{"id": "bash", "mult": 2.5, "chance": 20, "cd": 7, "name": "Knochenhieb"}, {"id": "rage", "hp": 0.3, "dur": 10, "chance": 40, "cd": 20, "name": "Totenzorn"}], "snd": "undead", "name": "Skelettkrieger", "lv": 30, "el_lv": 1, "prof": "brute", "el": 9, "race": "untot", "size": 1, "speed": 80, "aggro": true,
		"drops": [["m_bone", 55], ["pot_yellow", 6], ["ore", 6], ["wp_broadsword", 1], ["hd_cap", 1]]},
	"feuerimp": {"ai": [{"id": "bolt", "el": 3, "mult": 1.6, "cast": 1.2, "range": 6, "chance": 35, "cd": 4, "name": "Feuerpfeil"}, {"id": "teleport", "hp": 0.25, "chance": 30, "cd": 10, "name": "Teleport"}], "snd": "demon", "atk_el": 3, "name": "Feuerimp", "lv": 33, "el_lv": 2, "prof": "caster", "el": 3, "race": "daemon", "size": 0, "speed": 105, "ranged": true, "range": 4,
		"drops": [["m_ember", 55], ["pot_blue", 4], ["wp_wand", 1], ["ar_silkrobe", 1]]},
	"wuestenechse": {"ai": [{"id": "stomp", "el": 2, "mult": 1.2, "radius": 1, "chance": 20, "cd": 7, "name": "Schwanzschlag"}, {"id": "rage", "hp": 0.3, "dur": 12, "chance": 40, "cd": 20, "name": "Wutanfall"}], "snd": "beast", "name": "Wüstenechse", "lv": 36, "el_lv": 2, "prof": "balanced", "el": 2, "race": "tier", "size": 1, "speed": 90, "hpm": 1.2,
		"drops": [["m_scale", 55], ["pot_yellow", 6], ["ore", 6], ["wp_glaive", 1], ["gm_muffler", 2]]},
	"hoehlenfledermaus": {"assist": true, "looter": true, "snd": "bat", "inflict": ["blind", 6, 8.0], "name": "Höhlenfledermaus", "lv": 39, "el_lv": 1, "prof": "swift", "el": 7, "race": "tier", "size": 0, "speed": 130, "aggro": true,
		"drops": [["m_batwing", 55], ["pot_white", 3], ["wp_longbow", 1]]},
	"irrlicht": {"ai": [{"id": "bolt", "el": 8, "mult": 1.5, "cast": 1.0, "range": 6, "chance": 35, "cd": 4, "name": "Geistergeschoss"}, {"id": "teleport", "hp": 0.4, "chance": 25, "cd": 8, "name": "Verblassen"}], "snd": "ghost", "atk_el": 8, "inflict": ["silence", 8, 6.0], "name": "Irrlicht", "lv": 43, "el_lv": 2, "prof": "caster", "el": 8, "race": "daemon", "size": 0, "speed": 70, "ranged": true, "range": 4,
		"drops": [["m_ecto", 55], ["pot_blue", 6], ["wp_arcane", 1], ["ac_clip", 1]]},
	"schattenkobold": {"ai": [{"id": "blink", "chance": 30, "cd": 8, "name": "Schattensprung"}, {"id": "bash", "mult": 2.2, "chance": 20, "cd": 6, "name": "Meuchelstich"}], "snd": "humanoid", "atk_el": 7, "inflict": ["curse", 5, 8.0], "name": "Schattenkobold", "lv": 47, "el_lv": 2, "prof": "swift", "el": 7, "race": "mensch", "size": 1, "speed": 100, "aggro": true,
		"drops": [["m_shadow", 50], ["pot_white", 5], ["ore", 8], ["wp_jur", 1], ["ar_shadowcoat", 1], ["ac_strring", 1]]},
	"kristallgolem": {"ai": [{"id": "stomp", "el": 1, "mult": 1.6, "radius": 2, "status": "freeze", "chance": 20, "cd": 8, "name": "Frostbeben"}, {"id": "heal", "hp": 0.4, "pct": 15, "chance": 30, "cd": 15, "name": "Kristallheilung"}], "snd": "golem", "name": "Kristallgolem", "lv": 53, "el_lv": 3, "prof": "tank", "el": 1, "race": "formlos", "size": 2, "speed": 50, "def": 35, "hpm": 2.0,
		"drops": [["m_crystal", 55], ["pot_white", 6], ["ore", 12], ["hd_helm", 1], ["sh_tower", 1], ["ac_intring", 1], ["wp_starshard", 1], ["wp_dawnblade", 1], ["wp_glacierbreaker", 1], ["wp_stormlance", 1], ["wp_bellmace", 1], ["wp_basaltaxe", 1], ["wp_mistbow", 1], ["wp_anvilfist", 1], ["wp_windharp", 1], ["wp_silvercord", 1], ["wp_staratlas", 1]]},
	"kristallwyrm": {"ai": [{"id": "summon", "mob": "hoehlenfledermaus", "n": 3, "max": 6, "hp": 0.9, "chance": 40, "cd": 20, "name": "Ruf der Tiefe"}, {"id": "bolt", "el": 1, "mult": 1.8, "cast": 1.5, "range": 8, "chance": 30, "cd": 5, "name": "Kristallsplitter"}, {"id": "stomp", "el": 1, "mult": 1.5, "radius": 3, "status": "freeze", "chance": 20, "cd": 10, "name": "Eisbeben"}, {"id": "heal", "hp": 0.3, "pct": 8, "chance": 25, "cd": 25, "name": "Kristallregeneration"}, {"id": "rage", "hp": 0.25, "dur": 20, "chance": 60, "cd": 40, "name": "Urzorn"}], "snd": "dragon", "atk_el": 1, "inflict": ["stun", 6, 1.5], "name": "Kristallwyrm", "lv": 70, "el_lv": 4, "prof": "caster", "el": 1, "race": "drache", "size": 2, "speed": 70, "def": 40, "mdef": 40,
		"hpm": 10.0, "atkm": 1.8, "mvp": true, "aggro": true, "range": 2, "expm": 25.0,
		"drops": [["m_wyrmscale", 100], ["wp_crystalstaff", 15], ["wp_stormkatar", 10], ["wp_flamberge", 12],
			["sh_featherboots", 15], ["ac_luckbrooch", 20], ["gm_riding", 20], ["pot_white", 100],
			["wp_twilightclaw", 6], ["wp_moonstaff", 6], ["wp_zeniththorn", 3], ["wp_skyedge", 3], ["wp_sunfall", 3], ["wp_cometpike", 3], ["wp_starmaul", 3],
			["wp_volcanocleaver", 3], ["wp_polarbow", 3], ["wp_nighthawk", 2], ["wp_titangrip", 3], ["wp_spherelute", 3], ["wp_comettail", 3], ["wp_aeonstaff", 2], ["wp_tidecodex", 3]], "card_rate": 5.0},
}

# ---------------------------------------------------------------- Karten (Maps)
var MAPS = {
	"stadt": {"name": "Lumora", "music": "town", "amb": "town", "env": "town", "w": 46, "h": 38, "kind": "town",
		"exits": [{"side": "e", "to": "wiese"}, {"side": "s", "to": "wueste"}], "spawns": []},
	"wiese": {"name": "Lumora-Wiesen", "music": "field", "amb": "field", "env": "field", "w": 64, "h": 48, "kind": "field",
		"exits": [{"side": "w", "to": "stadt"}, {"side": "e", "to": "wald"}],
		"spawns": [["gelblob", 14], ["wiesenhase", 10], ["pilzling", 9], ["panzerkaefer", 7], ["dornling", 6]]},
	"wald": {"name": "Flüsterwald", "music": "forest", "amb": "forest", "env": "forest", "w": 64, "h": 50, "kind": "forest",
		"exits": [{"side": "w", "to": "wiese"}],
		"spawns": [["waldwolf", 10], ["stachelbiene", 8], ["holzkobold", 10], ["moosgolem", 7]]},
	"wueste": {"name": "Glutsandwüste", "music": "desert", "amb": "desert", "env": "desert", "w": 64, "h": 48, "kind": "desert",
		"exits": [{"side": "n", "to": "stadt"}, {"side": "e", "to": "hoehle1"}],
		"spawns": [["sandskorpion", 10], ["skelettkrieger", 9], ["feuerimp", 7], ["wuestenechse", 9]]},
	"hoehle1": {"name": "Kristallhöhle 1", "music": "cave", "amb": "cave", "env": "cave", "w": 56, "h": 46, "kind": "cave",
		"exits": [{"side": "w", "to": "wueste"}, {"side": "e", "to": "hoehle2"}],
		"spawns": [["hoehlenfledermaus", 12], ["irrlicht", 9], ["schattenkobold", 8]]},
	"hoehle2": {"name": "Kristallhöhle 2", "music": "cave", "amb": "crystal", "env": "crystal", "w": 50, "h": 44, "kind": "crystal",
		"exits": [{"side": "w", "to": "hoehle1"}],
		"spawns": [["kristallgolem", 10], ["schattenkobold", 6], ["irrlicht", 6], ["kristallwyrm", 1]]},
}

const SHOP_TOOLS := ["pot_red", "pot_orange", "pot_yellow", "pot_blue", "pot_green", "wing_return", "feather_tp", "m_bottle", "m_bowl",
	"am_arrow", "am_firearrow", "am_icearrow", "am_windarrow", "am_stonearrow", "am_silverarrow", "am_shadowarrow"]
const SHOP_SMITH := ["wp_knife", "wp_shortsword", "wp_club", "wp_hatchet", "wp_rod", "wp_bow", "wp_spear",
	"wp_saber", "wp_mace", "wp_wand", "wp_compbow", "wp_battleaxe", "wp_greatsword",
	"ar_shirt", "ar_jacket", "ar_adventurer", "ar_leather", "ar_silkrobe", "sh_guard", "sh_buckler",
	"hd_band", "hd_cap", "gm_hood", "gm_muffler", "sh_sandals",
	"wp_waghnak", "wp_knuckle", "wp_book", "wp_tome", "wp_violin", "wp_lute", "wp_rope", "wp_lariat", "hd_glasses", "hd_pipe"]
const SHOP_MATERIAL := ["m_ironore", "m_coal", "m_redherb", "m_yellowherb", "m_bottle", "m_bowl"]


# ---------------------------------------------------------------- Formeln
func mob_exp(L: float) -> int:
	return int(round(4.0 * pow(L, 1.6) + 2.0))


func base_need(lv: int) -> int:
	if lv >= 150:
		return 0
	var need := mob_exp(lv) * (3.0 + lv * 0.8)
	# Nach Level 99 (nur wiedergeboren) wird jeder Schritt spürbar teurer
	if lv >= 99:
		need *= 1.0 + (lv - 98) * 0.04
	return int(need)


func job_need(jl: int, tier: int) -> int:
	var eq = float(jl)
	match tier:
		1: eq = 8.0 + jl * 0.9
		2: eq = 50.0 + jl * 0.9
		3: eq = 55.0 + jl * 0.9
	return int(mob_exp(eq) * (3.0 + eq * 0.8) * (1.0 if tier < 2 else (1.25 if tier == 2 else 1.6)))


func skill_val(arr, lv: int) -> float:
	if arr == null:
		return 0.0
	if arr is Array:
		return float(arr[0]) + float(arr[1]) * lv
	return float(arr)


func skill_sp(id: String, lv: int) -> int:
	var s: Dictionary = SKILLS[id]
	if s.has("sp_hi") and lv > 5:
		return int(s.sp_hi)
	return int(max(1.0, skill_val(s.get("sp"), lv)))


var _mob_cache = {}


func mob(id: String) -> Dictionary:
	if _mob_cache.has(id):
		return _mob_cache[id]
	var d: Dictionary = MOBS[id].duplicate(true)
	var L = float(d.lv)
	d["id"] = id
	# Ausbalanciert an Ragnarok (Pre-Renewal): gleichstarke Monster fallen nach ~5–10 Treffern,
	# ihre Treffer kosten einen nicht auf VIT ausgelegten Charakter ~6–12% HP.
	d["hp"] = int(round((30.0 + pow(L, 1.65) * 2.6) * d.get("hpm", 1.0)))
	var atk = (2.0 + L * 0.8 + pow(L, 1.5) * 0.16) * d.get("atkm", 1.0)
	d["atk1"] = int(atk)
	d["atk2"] = int(atk * 1.3)
	d["def"] = d.get("def", int(L * 0.3))
	d["mdef"] = d.get("mdef", int(min(70.0, L * 0.5)))  # höhere Monster widerstehen Magie stärker (wie in RO)
	d["el_lv"] = int(d.get("el_lv", 1))
	var prof: Dictionary = MOB_PROFILES.get(str(d.get("prof", "balanced")), MOB_PROFILES.balanced)
	for st in ["str", "agi", "vit", "int", "dex", "luk"]:
		d[st] = d.get(st, max(1, int((L * 0.7 + 1) * prof[st])))
	if d.has("ranged") or d.get("range", 1) > 1:
		d["dex"] = int(d.dex * 1.3)
	d["range"] = d.get("range", 1)
	d["exp"] = int(mob_exp(L) * d.get("expm", 1.0))
	d["jexp"] = int(d.exp * 0.75)
	d["delay"] = d.get("delay", int(1800 - min(L, 40.0) * 10) if not d.get("mvp", false) else 1100)
	d["aggro"] = d.get("aggro", false)
	_mob_cache[id] = d
	return d


func elem(atk_el: int, def_el: int, def_lv: int = 1) -> int:
	## Elementmodifikator in % wie in RO – abhängig von der Elementstufe (1–4) des Verteidigers
	var r: int = RO.ELEMENT[clamp(def_lv, 1, 4) - 1][clamp(atk_el, 0, 9)][clamp(def_el, 0, 9)]
	return r


func elem_name(el: int, lv: int = 1) -> String:
	return "%s %d" % [ELEMENTS[clamp(el, 0, 9)], clamp(lv, 1, 4)]


func weapon_level(id: String) -> int:
	## Waffenstufe 1–4 wie in RO (bestimmt Streuung und Verfeinerungsbonus)
	var it: Dictionary = item(id)
	if it.has("wlv"):
		return int(it.wlv)
	var l := int(it.get("lv", 1))
	return 1 if l < 10 else (2 if l < 24 else (3 if l < 40 else 4))


const REFINE_ATK := [0, 2, 3, 5, 7]
const REFINE_SAFE := [4, 7, 6, 5, 4]   # sichere Verfeinerung je Waffenstufe (Rüstung: 4)
const REFINE_OVER := [0, 3, 5, 8, 13]  # Überverfeinerungs-Bonus je Stufe über der sicheren Grenze
# Erfolgschance (%) für +1 → +10 wie in RO (Pre-Renewal, rAthena refine.yml); Index 0 = Rüstung
const REFINE_RATE := [
	[100, 100, 100, 100, 60, 40, 40, 20, 20, 10],
	[100, 100, 100, 100, 100, 100, 100, 60, 40, 20],
	[100, 100, 100, 100, 100, 100, 60, 40, 20, 20],
	[100, 100, 100, 100, 100, 60, 50, 20, 20, 20],
	[100, 100, 100, 100, 60, 40, 40, 20, 20, 10],
]


func refine_group(id: String) -> int:
	## 0 = Rüstung, 1–4 = Waffenstufe
	return weapon_level(id) if item(id).type == "weapon" else 0


func refine_rate(id: String, cur: int) -> int:
	return int(REFINE_RATE[refine_group(id)][clamp(cur, 0, 9)])



## Symbol eines Gegenstands; Waffen haben eigene Bilder (tools/weapons/icons.py)
func icon_path(id: String) -> String:
	var w := "res://assets/icons/weapons/%s.png" % id
	return w if id.begins_with("wp_") and ResourceLoader.exists(w) else "res://assets/icons/%s.png" % item(id).icon


func item(id: String) -> Dictionary:
	if ITEMS.has(id):
		return ITEMS[id]
	if id.begins_with("card_"):
		var mid = id.substr(5)
		var c: Dictionary = CARDS[mid]
		return {"name": MOBS[mid].name + "-Karte", "type": "card", "icon": "card", "price": 10,
			"weight": 1, "slot": c.slot, "fx": c.fx, "desc": fx_text(c.fx)}
	return {"name": id, "type": "etc", "icon": "card", "price": 0, "weight": 0}


func item_desc(id: String) -> String:
	var it = item(id)
	var lines: Array[String] = []
	if it.has("desc"):
		lines.append(it.desc)
	match it.type:
		"weapon":
			lines.append("Typ: %s   ATK: %d" % [WEAPON_NAMES[it.wtype], it.atk])
			if it.has("matk"):
				lines.append("MATK: +%d" % it.matk)
			if it.has("element"):
				lines.append("Element: " + ELEMENTS[it.element])
		"armor":
			var slotn: String = "Accessoire" if it.slot == "acc" else SLOT_NAMES[it.slot]
			lines.append("Platz: %s   DEF: %d" % [slotn, it.get("def", 0)])
			if it.has("mdef"):
				lines.append("MDEF: %d" % it.mdef)
		"card":
			var sl: String = "Accessoire" if it.slot == "acc" else SLOT_NAMES[it.slot]
			lines.append("Einsetzbar in: " + sl)
	for st in ["str", "agi", "vit", "int", "dex", "luk"]:
		if it.has(st) and it.type != "card":
			lines.append("%s +%d" % [st.to_upper(), it[st]])
	if it.has("flee") and it.type != "card":
		lines.append("FLEE +%d" % it.flee)
	if it.type in ["weapon", "armor"]:
		lines.append("Benötigt Base Lv %d   Slots: %d" % [it.get("lv", 1), it.get("slots", 0)])
		if it.has("jobs"):
			var names: Array[String] = []
			for j in it.jobs:
				names.append(JOBS[j].name)
			lines.append("Nur: " + ", ".join(names))
	lines.append("Gewicht: %d" % it.get("weight", 0))
	return "\n".join(lines)
