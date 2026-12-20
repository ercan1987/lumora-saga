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
	"novice": {"name": "Novize", "tier": 0, "job_max": 10, "hp": [5, 0.0], "sp": 1.0, "aspd": 146,
		"weapons": ["dagger", "sword", "mace", "axe", "rod"], "skills": ["nv_basic", "nv_firstaid"],
		"bonus": [], "next": ["swordman", "mage", "archer", "acolyte", "thief", "merchant"],
		"desc": "Jeder Abenteurer beginnt als Novize."},
	"swordman": {"name": "Schwertkämpfer", "tier": 1, "job_max": 50, "hp": [5, 0.7], "sp": 2.0, "aspd": 152,
		"weapons": ["dagger", "sword", "2hsword", "spear", "mace", "axe"],
		"skills": ["sw_mastery", "sw_2hmastery", "sw_regen", "sw_bash", "sw_flame", "sw_endure", "sw_hpup", "sw_provoke"],
		"bonus": [0, 2, 4, 0, 2, 1, 5, 0, 2, 4], "next": ["knight", "crusader"],
		"desc": "Robuster Nahkämpfer mit viel HP. Stark mit Schwertern."},
	"mage": {"name": "Magier", "tier": 1, "job_max": 50, "hp": [5, 0.15], "sp": 6.0, "aspd": 140,
		"weapons": ["dagger", "rod"],
		"skills": ["mg_firebolt", "mg_coldbolt", "mg_lightning", "mg_soul", "mg_frostdiver", "mg_napalm", "mg_spregen", "mg_thunder", "mg_firewall"],
		"bonus": [3, 4, 3, 1, 4, 3, 1, 4, 3, 2], "next": ["wizard", "sage"],
		"desc": "Zaubert Elementarmagie aus der Ferne. Wenig HP, viel SP."},
	"archer": {"name": "Bogenschütze", "tier": 1, "job_max": 50, "hp": [5, 0.3], "sp": 2.0, "aspd": 148,
		"weapons": ["dagger", "bow"],
		"skills": ["ar_owl", "ar_vulture", "ar_double", "ar_shower", "ar_concentrate", "ar_improve", "ar_aim", "ar_repel"],
		"bonus": [4, 1, 4, 4, 5, 1, 0, 4, 1, 3], "next": ["hunter", "bard", "dancer"],
		"desc": "Fernkämpfer mit Bogen. Setzt auf Geschick (DEX)."},
	"acolyte": {"name": "Akolyth", "tier": 1, "job_max": 50, "hp": [5, 0.4], "sp": 5.0, "aspd": 145,
		"weapons": ["mace", "rod"],
		"skills": ["ac_heal", "ac_divprot", "ac_demonbane", "ac_blessing", "ac_agiup", "ac_increase", "ac_angelus", "ac_signum"],
		"bonus": [5, 3, 2, 3, 5, 1, 4, 0, 3, 5], "next": ["priest", "monk"],
		"desc": "Heiler und Unterstützer. Stark gegen Untote."},
	"thief": {"name": "Dieb", "tier": 1, "job_max": 50, "hp": [5, 0.45], "sp": 2.0, "aspd": 156,
		"weapons": ["dagger", "sword", "bow"],
		"skills": ["th_double", "th_flee", "th_steal", "th_envenom", "th_mastery", "th_sand", "th_vital", "th_crit"],
		"bonus": [1, 4, 1, 0, 4, 5, 1, 0, 4, 1], "next": ["assassin", "rogue"],
		"desc": "Flink und ausweichend. Stiehlt Items von Monstern."},
	"merchant": {"name": "Händler", "tier": 1, "job_max": 50, "hp": [5, 0.55], "sp": 3.0, "aspd": 146,
		"weapons": ["dagger", "sword", "mace", "axe"],
		"skills": ["mc_enlarge", "mc_discount", "mc_overcharge", "mc_mammonite", "mc_shout", "mc_pushcart", "mc_vending"],
		"bonus": [2, 4, 0, 2, 4, 5, 0, 2, 4, 1], "next": ["blacksmith", "alchemist"],
		"desc": "Handelt günstiger, trägt mehr und schlägt mit Gold zu."},
	"knight": {"name": "Ritter", "tier": 2, "job_max": 50, "hp": [5, 1.4], "sp": 3.0, "aspd": 155,
		"weapons": ["dagger", "sword", "2hsword", "spear", "mace", "axe"],
		"skills": ["kn_spear", "kn_pierce", "kn_bowling", "kn_quicken", "kn_brandish", "kn_counter", "kn_riding", "kn_cavalier", "kn_aura"],
		"bonus": [0, 2, 0, 4, 1, 0, 2, 5, 0, 4, 2, 0], "next": [],
		"desc": "Gepanzerter Elitekrieger."},
	"wizard": {"name": "Zauberer", "tier": 2, "job_max": 50, "hp": [5, 0.4], "sp": 9.0, "aspd": 142,
		"weapons": ["dagger", "rod"],
		"skills": ["wz_jupiter", "wz_heaven", "wz_storm", "wz_meteor", "wz_frostnova", "wz_firepillar", "wz_earthspike", "wz_sightrasher", "wz_amp"],
		"bonus": [3, 4, 3, 4, 1, 3, 4, 2, 3, 4, 1, 3], "next": [],
		"desc": "Meister der Flächenzauber."},
	"hunter": {"name": "Jäger", "tier": 2, "job_max": 50, "hp": [5, 0.75], "sp": 4.0, "aspd": 152,
		"weapons": ["dagger", "bow"],
		"skills": ["hu_falcon", "hu_beast", "hu_sharp", "hu_trap", "hu_blitz", "hu_steelcrow", "hu_landmine", "hu_ankle"],
		"bonus": [4, 1, 4, 5, 4, 1, 3, 4, 0, 4, 1, 3], "next": [],
		"desc": "Bogenmeister mit Falken und Fallen."},
	"priest": {"name": "Priester", "tier": 2, "job_max": 50, "hp": [5, 0.75], "sp": 8.0, "aspd": 147,
		"weapons": ["mace", "rod"],
		"skills": ["pr_holylight", "pr_kyrie", "pr_impositio", "pr_sanctuary", "pr_magnus", "pr_mace", "pr_aspersio", "pr_turnundead", "pr_gloria"],
		"bonus": [3, 4, 5, 2, 3, 4, 1, 5, 3, 2, 4, 0], "next": [],
		"desc": "Heilige Magie, Schutz und Vernichtung des Bösen."},
	"assassin": {"name": "Assassine", "tier": 2, "job_max": 50, "hp": [5, 1.1], "sp": 4.0, "aspd": 160,
		"weapons": ["dagger", "katar", "sword"],
		"skills": ["as_katar", "as_sonic", "as_grimtooth", "as_venom", "as_enchant", "as_crit", "as_sonicacc", "as_cloak"],
		"bonus": [1, 0, 4, 1, 5, 0, 1, 4, 0, 1, 5, 2], "next": [],
		"desc": "Tödlicher Schattenkrieger mit Katar."},
	"blacksmith": {"name": "Schmied", "tier": 2, "job_max": 50, "hp": [5, 0.9], "sp": 4.0, "aspd": 150,
		"weapons": ["dagger", "sword", "mace", "axe"],
		"skills": ["bs_weaponry", "bs_hammer", "bs_adrenaline", "bs_overthrust", "bs_skin", "bs_maxpower", "bs_perfect", "bs_greed", "bs_hilt",
			"bs_forge", "bs_irontemper", "bs_steeltemper", "bs_smith_dagger", "bs_smith_sword", "bs_smith_axe", "bs_smith_mace", "bs_smith_spear"],
		"bonus": [0, 4, 2, 5, 0, 2, 4, 1, 0, 5, 2, 4], "next": [],
		"desc": "Waffenexperte mit mächtigen Buffs."},
	"crusader": {"name": "Kreuzritter", "tier": 2, "job_max": 50, "hp": [5, 1.2], "sp": 4.0, "aspd": 152,
		"weapons": [], "skills": ["cr_faith", "cr_spear", "cr_guard", "cr_smite", "cr_boomerang", "cr_holycross", "cr_grandcross", "cr_defender"],
		"bonus": [], "next": [], "desc": "Heiliger Schildträger: blockt Angriffe, kämpft mit Schild und heiligem Licht."},
	"sage": {"name": "Weiser", "tier": 2, "job_max": 50, "hp": [5, 0.4], "sp": 7.0, "aspd": 146,
		"weapons": [], "skills": ["sa_study", "sa_fireendow", "sa_waterendow", "sa_windendow", "sa_earthendow", "sa_spike", "sa_quake"],
		"bonus": [], "next": [], "desc": "Gelehrter Kampfmagier: verzaubert Waffen mit Elementen und kämpft mit Büchern."},
	"bard": {"name": "Barde", "tier": 2, "job_max": 50, "hp": [5, 0.75], "sp": 4.5, "aspd": 150,
		"weapons": [], "skills": ["ba_lesson", "ba_strike", "ba_whistle", "ba_sunset", "ba_bragi", "ba_apple", "ba_frostjoke", "ba_dissonance"],
		"bonus": [], "next": [], "desc": "Spielt Lieder, die stärken, und schlägt mit Klangwellen aus der Ferne zu."},
	"dancer": {"name": "Tänzerin", "tier": 2, "job_max": 50, "hp": [5, 0.75], "sp": 4.5, "aspd": 150,
		"weapons": [], "skills": ["da_lesson", "da_sling", "da_humming", "da_fortune", "da_service", "da_scream", "da_dontforget"],
		"bonus": [], "next": [], "desc": "Tanzt Zauber der Ermutigung und schwingt die Peitsche."},
	"monk": {"name": "Mönch", "tier": 2, "job_max": 50, "hp": [5, 0.9], "sp": 4.5, "aspd": 154,
		"weapons": [], "skills": ["mo_ironfist", "mo_spirits", "mo_dodge", "mo_triple", "mo_occult", "mo_finger", "mo_steel", "mo_asura"],
		"bonus": [], "next": [], "desc": "Faustkämpfer mit Geistkugeln, Dreifachschlag und dem gefürchteten Asura-Schlag."},
	"rogue": {"name": "Schurke", "tier": 2, "job_max": 50, "hp": [5, 0.85], "sp": 3.5, "aspd": 156,
		"weapons": [], "skills": ["rg_sword", "rg_backstab", "rg_snatcher", "rg_stripw", "rg_stripa", "rg_raid", "rg_intimidate"],
		"bonus": [], "next": [], "desc": "Gerissener Dieb: stiehlt nebenbei, entwaffnet Gegner und sticht in den Rücken."},
	"alchemist": {"name": "Alchemist", "tier": 2, "job_max": 50, "hp": [5, 0.9], "sp": 4.5, "aspd": 150,
		"weapons": [], "skills": ["al_axe", "al_learning", "al_pharmacy", "al_acid", "al_demo", "al_pitcher"],
		"bonus": [], "next": [], "desc": "Braut Tränke und Säuren, wirft Brandflaschen und heilt mit Trankwürfen."},
	# Transzendente Berufe (nach der Wiedergeburt, wie die Rebirth-Klassen in RO)
	"lordknight": {"name": "Lordritter", "tier": 3, "base": "knight", "job_max": 70, "hp": [5, 1.6], "sp": 3.5, "aspd": 157,
		"weapons": ["dagger", "sword", "2hsword", "spear", "mace", "axe"],
		"skills": ["lk_berserk", "lk_spiral", "lk_parry", "lk_concentrate"],
		"bonus": [0, 2, 0, 4, 1, 0, 2, 5, 0, 4, 2, 0, 1, 0, 3, 5], "next": [],
		"desc": "Legendärer Ritter: Raserei, Spiralstich und Parade."},
	"highwizard": {"name": "Hochzauberer", "tier": 3, "base": "wizard", "job_max": 70, "hp": [5, 0.5], "sp": 10.5, "aspd": 144,
		"weapons": ["dagger", "rod"],
		"skills": ["hw_mystic", "hw_gravity", "hw_vulcan", "hw_soul"],
		"bonus": [3, 4, 3, 4, 1, 3, 4, 2, 3, 4, 1, 3, 3, 4, 3, 4],  "next": [],
		"desc": "Meister der arkanen Kräfte: Schwerefeld und Geistervulkan."},
	"sniper": {"name": "Scharfschütze", "tier": 3, "base": "hunter", "job_max": 70, "hp": [5, 0.85], "sp": 4.5, "aspd": 154,
		"weapons": ["dagger", "bow"],
		"skills": ["sn_falcon", "sn_sight", "sn_windwalk", "sn_sharpshoot"],
		"bonus": [4, 1, 4, 5, 4, 1, 3, 4, 0, 4, 1, 3, 4, 1, 4, 5], "next": [],
		"desc": "Unfehlbarer Schütze mit Falkensturm und Durchschuss."},
	"highpriest": {"name": "Hohepriester", "tier": 3, "base": "priest", "job_max": 70, "hp": [5, 0.85], "sp": 9.0, "aspd": 149,
		"weapons": ["mace", "rod"],
		"skills": ["hp_assumptio", "hp_meditatio", "hp_judex", "hp_basilica"],
		"bonus": [3, 4, 5, 2, 3, 4, 1, 5, 3, 2, 4, 0, 3, 4, 5, 2], "next": [],
		"desc": "Heiliger Schutzherr: Assumptio und Lichturteil."},
	"assassincross": {"name": "Assassinenkreuz", "tier": 3, "base": "assassin", "job_max": 70, "hp": [5, 1.25], "sp": 4.5, "aspd": 162,
		"weapons": ["dagger", "katar", "sword"],
		"skills": ["ax_edp", "ax_meteor", "ax_soulbreaker", "ax_advkatar"],
		"bonus": [1, 0, 4, 1, 5, 0, 1, 4, 0, 1, 5, 2, 1, 0, 4, 1], "next": [],
		"desc": "Schatten des Todes: Tödliches Gift und Meteorschlag."},
	"whitesmith": {"name": "Weißschmied", "tier": 3, "base": "blacksmith", "job_max": 70, "hp": [5, 1.0], "sp": 4.5, "aspd": 152,
		"weapons": ["dagger", "sword", "mace", "axe"],
		"skills": ["ws_cartboost", "ws_meltdown", "ws_cartterm", "ws_masterforge"],
		"bonus": [0, 4, 2, 5, 0, 2, 4, 1, 0, 5, 2, 4, 0, 4, 2, 5], "next": [],
		"desc": "Großmeister der Schmiede: Karrenschlag und Schmelze."},
	"paladin": {"name": "Paladin", "tier": 3, "base": "crusader", "job_max": 70, "hp": [5, 1.4], "sp": 4.5, "aspd": 154,
		"weapons": [], "skills": ["pa_gloria", "pa_pressure", "pa_martyr", "pa_shieldchain"],
		"bonus": [], "next": [], "desc": "Heiliger Rächer: Gloria Domini, Druck und Schildkette."},
	"professor": {"name": "Professor", "tier": 3, "base": "sage", "job_max": 70, "hp": [5, 0.5], "sp": 8.0, "aspd": 148,
		"weapons": [], "skills": ["pf_doublecast", "pf_mindbreaker", "pf_memorize", "pf_soulburn"],
		"bonus": [], "next": [], "desc": "Meister der Lehre: Doppelzauber, Geistbrecher und Seelenbrand."},
	"clown": {"name": "Clown", "tier": 3, "base": "bard", "job_max": 70, "hp": [5, 0.85], "sp": 5.0, "aspd": 152,
		"weapons": [], "skills": ["cl_vulcan", "cl_tarot", "cl_reverb", "cl_moonlit"],
		"bonus": [], "next": [], "desc": "Narr des Schicksals: Pfeilvulkan und Tarot des Schicksals."},
	"gypsy": {"name": "Zigeunerin", "tier": 3, "base": "dancer", "job_max": 70, "hp": [5, 0.85], "sp": 5.0, "aspd": 152,
		"weapons": [], "skills": ["gy_vulcan", "gy_tarot", "gy_wink", "gy_lovesong"],
		"bonus": [], "next": [], "desc": "Tänzerin des Schicksals: Pfeilvulkan, Zauberblick und Liebeslied."},
	"champion": {"name": "Champion", "tier": 3, "base": "monk", "job_max": 70, "hp": [5, 1.05], "sp": 5.0, "aspd": 156,
		"weapons": [], "skills": ["ch_zen", "ch_palm", "ch_tiger", "ch_chain"],
		"bonus": [], "next": [], "desc": "Großmeister der Faust: Zen, Palmstoß und Tigerkanone."},
	"stalker": {"name": "Pirscher", "tier": 3, "base": "rogue", "job_max": 70, "hp": [5, 1.0], "sp": 4.0, "aspd": 158,
		"weapons": [], "skills": ["st_chase", "st_fullstrip", "st_reject", "st_shadowstab"],
		"bonus": [], "next": [], "desc": "Schatten unter Schatten: Schattenlauf und völlige Entwaffnung."},
	"creator": {"name": "Kreator", "tier": 3, "base": "alchemist", "job_max": 70, "hp": [5, 1.0], "sp": 5.0, "aspd": 152,
		"weapons": [], "skills": ["ct_acidbomb", "ct_protect", "ct_slim", "ct_plant"],
		"bonus": [], "next": [], "desc": "Meister der Alchemie: Säuredemonstration und chemischer Vollschutz."},
}
const TRANS := {"knight": "lordknight", "wizard": "highwizard", "hunter": "sniper", "priest": "highpriest",
	"assassin": "assassincross", "blacksmith": "whitesmith", "crusader": "paladin", "sage": "professor", "bard": "clown",
	"dancer": "gypsy", "monk": "champion", "rogue": "stalker", "alchemist": "creator"}

# ---------------------------------------------------------------- Skills
# Typen: passive, melee, ranged, bolt, magic, aoe_self, aoe_target, magic_aoe, heal, buff, special
# mod/hits/sp/cast als Arrays über die Level werden in skill_val() ausgewertet: [basis, pro_level]
var SKILLS = {
	"nv_basic": {"name": "Grundausbildung", "max": 9, "type": "passive",
		"desc": "Grundlagen des Abenteurerlebens. Ab Lv 3: Sitzen (X). Lv 9 nötig für den Jobwechsel."},
	"nv_firstaid": {"name": "Erste Hilfe", "max": 1, "type": "heal", "granted": true, "sp": [3, 0],
		"target": "self", "heal_fixed": 5, "desc": "Heilt 5 HP."},
	# Schwertkämpfer
	"sw_mastery": {"name": "Schwertkunst", "max": 10, "type": "passive", "desc": "+4 ATK pro Lv mit Dolch/Schwert."},
	"sw_2hmastery": {"name": "Zweihandkunst", "max": 10, "type": "passive", "req": {"sw_mastery": 1},
		"desc": "+4 ATK pro Lv mit Zweihandschwertern."},
	"sw_regen": {"name": "Zähigkeit", "max": 10, "type": "passive",
		"desc": "Regeneriert alle 10 s zusätzlich 5 HP + 0,2% max. HP pro Lv."},
	"sw_bash": {"name": "Wuchthieb", "max": 10, "type": "melee", "mod": [100, 30], "sp": [8, 0], "sp_hi": 15,
		"hit_bonus": 5, "desc": "Kraftvoller Schlag: 130–400% Schaden, mehr Trefferchance."},
	"sw_flame": {"name": "Flammenring", "max": 10, "type": "aoe_self", "mod": [100, 20], "sp": [30, 0],
		"element": 3, "radius": 2, "req": {"sw_bash": 5}, "delay": 1.0, "push": true,
		"desc": "Feuerexplosion um dich herum (Feuer, 120–300%)."},
	"sw_endure": {"name": "Standhaftigkeit", "max": 10, "type": "buff", "sp": [10, 0], "dur": [7, 3],
		"buff": {"mdef": [0, 1], "def": [2, 1]}, "req": {"sw_bash": 1}, "desc": "DEF +2–12 und MDEF +1–10 für 10–37 s."},
	"sw_hpup": {"name": "Lebenskraft", "max": 10, "type": "passive", "passive": {"hp_pct": [0, 2], "hpregen": [0, 1]},
		"req": {"sw_regen": 3}, "desc": "Max. HP +2% und HP-Regeneration +1 pro Lv."},
	"sw_provoke": {"name": "Herausforderung", "max": 10, "type": "buff", "sp": [4, 0], "dur": [30, 0],
		"buff": {"atk": [2, 3], "def": [0, -1]}, "desc": "ATK +5–32, DEF −1–10 für 30 s (Kampfwut)."},
	# Magier
	"mg_firebolt": {"name": "Feuerpfeil", "max": 10, "type": "bolt", "element": 3, "sp": [10, 2],
		"cast": [0.0, 0.7], "delay": [0.8, 0.2], "range": 9, "desc": "Feuerpfeile, 1 Treffer pro Lv (Feuer)."},
	"mg_coldbolt": {"name": "Frostpfeil", "max": 10, "type": "bolt", "element": 1, "sp": [10, 2],
		"cast": [0.0, 0.7], "delay": [0.8, 0.2], "range": 9, "desc": "Eispfeile, 1 Treffer pro Lv (Wasser)."},
	"mg_lightning": {"name": "Blitzpfeil", "max": 10, "type": "bolt", "element": 4, "sp": [10, 2],
		"cast": [0.0, 0.7], "delay": [0.8, 0.2], "range": 9, "desc": "Blitze, 1 Treffer pro Lv (Wind)."},
	"mg_soul": {"name": "Geistergeschoss", "max": 10, "type": "bolt", "element": 8, "sp": [18, 2],
		"cast": [0.5, 0.0], "delay": [1.0, 0.1], "range": 9, "hits_half": true, "undead_bonus": 5,
		"desc": "Geist-Geschosse, (Lv+1)/2 Treffer, +5% pro Lv gegen Untote."},
	"mg_frostdiver": {"name": "Eisfessel", "max": 10, "type": "magic", "element": 1, "mod": [100, 10],
		"sp": [26, -1], "cast": [0.8, 0], "delay": [1.5, 0], "range": 9, "status": "freeze",
		"chance": [35, 3], "req": {"mg_coldbolt": 1}, "desc": "Wasserzauber, friert das Ziel ein (38–65%)."},
	"mg_napalm": {"name": "Geisterwelle", "max": 10, "type": "magic_aoe", "element": 8, "mod": [70, 10],
		"sp": [9, 1], "cast": [1.0, -0.06], "delay": [1.0, 0], "range": 9, "radius": 1,
		"req": {"mg_soul": 4}, "desc": "Geist-Schaden auf das Ziel und Umgebung."},
	"mg_spregen": {"name": "Manafluss", "max": 10, "type": "passive", "desc": "+3 SP-Regeneration pro Lv."},
	"mg_thunder": {"name": "Donnersturm", "max": 10, "type": "magic_aoe", "element": 4, "mod": [80, 0],
		"hits": [0, 1], "sp": [24, 5], "cast": [1.0, 0], "delay": [1.0, 0], "range": 9, "radius": 2,
		"req": {"mg_lightning": 4}, "desc": "Blitze schlagen in einer Fläche ein: 1 Treffer (80%) pro Lv (Wind)."},
	"mg_firewall": {"name": "Feuerwand", "max": 10, "type": "magic_aoe", "element": 3, "mod": [50, 0],
		"hits": [2, 1], "sp": [40, 0], "cast": [2.0, -0.15], "delay": [1.0, 0], "range": 6, "radius": 1, "push": true,
		"req": {"mg_napalm": 1, "mg_firebolt": 4}, "desc": "Lodernde Flammen (3–12 Treffer à 50%), stoßen Gegner zurück (Feuer)."},
	# Bogenschütze
	"ar_owl": {"name": "Falkenauge", "max": 10, "type": "passive", "desc": "+1 DEX pro Lv."},
	"ar_vulture": {"name": "Weitblick", "max": 10, "type": "passive", "req": {"ar_owl": 3},
		"desc": "+1 HIT und +1 Reichweite (Bogen) pro Lv."},
	"ar_double": {"name": "Doppelschuss", "max": 10, "type": "ranged", "mod": [100, 10], "hits": 2,
		"sp": [12, 0], "need": ["bow"], "desc": "Zwei Pfeile, je 110–200% Schaden. Benötigt Bogen."},
	"ar_shower": {"name": "Pfeilhagel", "max": 10, "type": "aoe_target", "mod": [75, 5], "sp": [15, 0],
		"radius": 1, "need": ["bow"], "req": {"ar_double": 5}, "ranged": true,
		"desc": "Pfeilregen auf das Ziel und Umgebung."},
	"ar_concentrate": {"name": "Konzentration", "max": 10, "type": "buff", "sp": [25, 5], "dur": [60, 20],
		"buff": {"agi": [2, 1], "dex": [2, 1]}, "req": {"ar_vulture": 1},
		"desc": "Erhöht AGI und DEX um 3–12."},
	"ar_improve": {"name": "Bogenmeisterschaft", "max": 10, "type": "passive", "passive": {"atk": [0, 3], "weapon": ["bow"]},
		"req": {"ar_owl": 1}, "desc": "+3 ATK pro Lv mit Bögen."},
	"ar_aim": {"name": "Zielgenauigkeit", "max": 10, "type": "passive", "passive": {"crit": [0, 1], "hit": [0, 1], "weapon": ["bow"]},
		"req": {"ar_vulture": 3}, "desc": "Krit +1 und HIT +1 pro Lv mit Bögen."},
	"ar_repel": {"name": "Rückstoßpfeil", "max": 1, "type": "ranged", "mod": [150, 0], "sp": [15, 0], "need": ["bow"],
		"push": true, "req": {"ar_double": 1}, "desc": "Wuchtiger Pfeil (150%), schleudert das Ziel zurück."},
	# Akolyth
	"ac_heal": {"name": "Heilung", "max": 10, "type": "heal", "sp": [10, 3], "target": "any",
		"range": 9, "desc": "Heilt HP. Fügt Untoten Heilig-Schaden zu. Klick auf dich oder ein Ziel."},
	"ac_divprot": {"name": "Göttlicher Schutz", "max": 10, "type": "passive",
		"desc": "+3 DEF pro Lv gegen Untote und Dämonen."},
	"ac_demonbane": {"name": "Dämonenbann", "max": 10, "type": "passive", "req": {"ac_divprot": 3},
		"desc": "+3 ATK pro Lv gegen Untote und Dämonen."},
	"ac_blessing": {"name": "Segen", "max": 10, "type": "buff", "sp": [28, 4], "dur": [60, 20],
		"buff": {"str": [0, 1], "int": [0, 1], "dex": [0, 1]}, "desc": "Erhöht STR, INT und DEX um 1–10."},
	"ac_agiup": {"name": "Tempo", "max": 10, "type": "buff", "sp": [15, 3], "dur": [60, 20],
		"buff": {"agi": [2, 1], "move": [25, 0]}, "req": {"ac_heal": 3},
		"desc": "Erhöht AGI um 3–12 und Laufgeschwindigkeit um 25%."},
	"ac_increase": {"name": "Inneres Gebet", "max": 10, "type": "passive", "passive": {"spregen": [0, 2], "sp": [0, 6]},
		"desc": "SP-Regeneration +2 und Max. SP +6 pro Lv."},
	"ac_angelus": {"name": "Engelsschutz", "max": 10, "type": "buff", "sp": [20, 3], "dur": [30, 30],
		"buff": {"def": [0, 3]}, "req": {"ac_divprot": 3}, "desc": "DEF +3 pro Lv für 60–330 s."},
	"ac_signum": {"name": "Kreuzzeichen", "max": 10, "type": "magic_aoe", "element": 6, "mod": [60, 12], "sp": [35, 0],
		"cast": [0.5, 0], "delay": [2.0, 0], "range": 0, "radius": 3, "evil_bonus": 100, "self_center": true,
		"req": {"ac_demonbane": 3}, "desc": "Heiliges Zeichen um dich (72–180%), doppelter Schaden gegen Untote/Dämonen."},
	# Dieb
	"th_double": {"name": "Doppelstich", "max": 10, "type": "passive",
		"desc": "5% pro Lv Chance auf Doppeltreffer mit Dolchen. +1 HIT pro Lv."},
	"th_flee": {"name": "Gewandtheit", "max": 10, "type": "passive", "desc": "+3 FLEE pro Lv."},
	"th_steal": {"name": "Stehlen", "max": 10, "type": "special", "sp": [10, 0], "range": 1,
		"desc": "Stiehlt ein Item vom Monster (einmal pro Monster). Chance steigt mit Lv und DEX."},
	"th_envenom": {"name": "Giftstich", "max": 10, "type": "melee", "mod": [100, 0], "flat": [0, 15],
		"element": 5, "sp": [12, 0], "status": "poison", "chance": [10, 4],
		"desc": "Gift-Angriff (+15 ATK pro Lv), kann vergiften."},
	"th_mastery": {"name": "Dolchkunst", "max": 10, "type": "passive", "passive": {"atk": [0, 3], "weapon": ["dagger"]},
		"desc": "+3 ATK pro Lv mit Dolchen."},
	"th_sand": {"name": "Sandwurf", "max": 1, "type": "melee", "mod": [130, 0], "sp": [9, 0], "element": 2,
		"status": "stun", "chance": [25, 0], "req": {"th_steal": 3}, "desc": "Wirft Sand ins Gesicht (130%, Erde), kann betäuben."},
	"th_vital": {"name": "Überlebenskunst", "max": 10, "type": "passive", "passive": {"hp": [0, 15], "def": [0, 1]},
		"req": {"th_flee": 3}, "desc": "Max. HP +15 und DEF +1 pro Lv."},
	"th_crit": {"name": "Meucheln", "max": 10, "type": "passive", "passive": {"crit": [0, 1]},
		"req": {"th_double": 3}, "desc": "Kritische Trefferrate +1 pro Lv."},
	# Händler
	"mc_enlarge": {"name": "Packesel", "max": 10, "type": "passive", "desc": "+200 Tragkraft pro Lv."},
	"mc_discount": {"name": "Feilschen", "max": 10, "type": "passive", "desc": "Kaufpreise beim NPC 7–25% günstiger."},
	"mc_overcharge": {"name": "Verhandeln", "max": 10, "type": "passive", "desc": "Verkaufspreise 7–25% höher."},
	"mc_mammonite": {"name": "Goldhieb", "max": 10, "type": "melee", "mod": [100, 50], "sp": [5, 0],
		"gold": [0, 100], "desc": "Schlag mit 150–600% Schaden. Kostet 100 Gold pro Lv."},
	"mc_shout": {"name": "Kampfschrei", "max": 1, "type": "buff", "sp": [8, 0], "dur": [300, 0],
		"buff": {"str": [4, 0]}, "desc": "STR +4 für 5 Minuten."},
	"mc_pushcart": {"name": "Handwagen", "max": 10, "type": "passive", "req": {"mc_enlarge": 5},
		"desc": "Erlaubt einen Handwagen (bei Lia mieten): 100 Plätze, 8000 Gewicht. Tempo 55–100%."},
	"mc_vending": {"name": "Verkaufsstand", "max": 10, "type": "vending", "sp": [30, 0], "req": {"mc_pushcart": 3},
		"desc": "Eröffnet einen Verkaufsstand mit Waren aus dem Handwagen (Lv+2 Warenarten)."},
	# Ritter
	"kn_spear": {"name": "Lanzenkunst", "max": 10, "type": "passive", "desc": "+4 ATK pro Lv mit Speeren."},
	"kn_pierce": {"name": "Lanzenstoß", "max": 10, "type": "melee", "mod": [100, 10], "sp": [7, 0],
		"hits_size": [1, 2, 3], "range": 2, "desc": "Durchbohrt: 1/2/3 Treffer gegen kleine/mittlere/große Gegner."},
	"kn_bowling": {"name": "Wirbelklinge", "max": 10, "type": "aoe_target", "mod": [100, 40], "sp": [12, 1],
		"radius": 1, "push": true, "desc": "Wirbelnder Hieb (140–500%) trifft auch Umstehende."},
	"kn_quicken": {"name": "Kampfrausch", "max": 10, "type": "buff", "sp": [10, 4], "dur": [30, 30],
		"buff": {"aspd": [30, 0]}, "desc": "+30% Angriffsgeschwindigkeit."},
	# Zauberer
	"kn_brandish": {"name": "Lanzenwirbel", "max": 10, "type": "aoe_target", "mod": [100, 20], "sp": [12, 0],
		"radius": 2, "need": ["spear"], "req": {"kn_pierce": 3, "kn_riding": 1}, "range": 2,
		"desc": "Wirbelnder Lanzenschlag vom Peco (120–300%), trifft alle in der Nähe. Benötigt Speer + Peco."},
	"kn_counter": {"name": "Gegenwehr", "max": 5, "type": "buff", "sp": [3, 0], "dur": [8, 2],
		"buff": {"crit": [0, 10], "flee": [0, 4]}, "req": {"kn_spear": 1}, "desc": "Krit +10 und FLEE +4 pro Lv für 10–18 s."},
	"kn_riding": {"name": "Pecoreiten", "max": 1, "type": "passive", "req": {"sw_endure": 1},
		"desc": "Erlaubt das Reiten eines Peco (beim Stallmeister in der Stadtwache). +25% Tempo, +1000 Tragkraft."},
	"kn_cavalier": {"name": "Reitkunst", "max": 5, "type": "passive", "req": {"kn_riding": 1},
		"desc": "Mindert den Angriffstempo-Abzug beim Reiten (−50% → 0% auf Lv 5)."},
	"kn_aura": {"name": "Aurenklinge", "max": 5, "type": "buff", "sp": [18, 0], "dur": [40, 20],
		"buff": {"atk": [0, 20]}, "req": {"kn_bowling": 5}, "desc": "Klinge aus Licht: ATK +20 pro Lv (ignoriert DEF)."},
	# Zauberer
	"wz_jupiter": {"name": "Kugelblitz", "max": 10, "type": "magic", "element": 4, "mod": [100, 0],
		"hits": [2, 1], "sp": [17, 3], "cast": [2.0, 0.5], "delay": [0.5, 0], "range": 9, "push": true,
		"desc": "Blitzkugel mit 3–12 Treffern (Wind)."},
	"wz_heaven": {"name": "Erdspieße", "max": 5, "type": "magic_aoe", "element": 2, "mod": [125, 0],
		"hits": [0, 1], "sp": [24, 4], "cast": [0.0, 1.0], "delay": [1.0, 0], "range": 9, "radius": 2,
		"desc": "Erdspieße schießen aus dem Boden (Erde, Fläche)."},
	"wz_storm": {"name": "Eissturm", "max": 10, "type": "magic_aoe", "element": 1, "mod": [100, 40],
		"hits": [3, 0], "sp": [78, 0], "cast": [6.0, 0], "delay": [3.0, 0], "range": 9, "radius": 3,
		"status": "freeze", "chance": [30, 3], "req": {"wz_jupiter": 3},
		"desc": "Gewaltiger Eissturm, friert Gegner ein (Wasser, große Fläche)."},
	"wz_meteor": {"name": "Meteorregen", "max": 10, "type": "magic_aoe", "element": 3, "mod": [100, 25],
		"hits": [2, 0.4], "sp": [20, 4], "cast": [8.0, 0], "delay": [2.0, 0], "range": 9, "radius": 3,
		"status": "stun", "chance": [10, 2], "req": {"wz_heaven": 3},
		"desc": "Meteore fallen vom Himmel (Feuer, große Fläche, Betäubung)."},
	"wz_frostnova": {"name": "Frostnova", "max": 10, "type": "magic_aoe", "element": 1, "mod": [70, 7], "sp": [45, -2],
		"cast": [1.0, 0], "delay": [1.0, 0], "range": 0, "radius": 2, "self_center": true, "status": "freeze",
		"chance": [38, 4], "req": {"wz_storm": 1}, "desc": "Eiswelle um dich herum, friert ein (Wasser)."},
	"wz_firepillar": {"name": "Feuersäule", "max": 10, "type": "magic_aoe", "element": 3, "mod": [50, 0],
		"hits": [2, 1], "sp": [75, 0], "cast": [3.0, -0.2], "delay": [1.0, 0], "range": 6, "radius": 1,
		"req": {"wz_heaven": 1}, "desc": "Säule aus Flammen schießt aus dem Boden (3–12 Treffer, Feuer)."},
	"wz_earthspike": {"name": "Erdstachel", "max": 5, "type": "magic", "element": 2, "mod": [100, 0],
		"hits": [0, 1], "sp": [12, 2], "cast": [0.7, 0.7], "delay": [0.8, 0.2], "range": 9,
		"desc": "Steinstacheln, 1 Treffer pro Lv (Erde)."},
	"wz_sightrasher": {"name": "Flammenkranz", "max": 10, "type": "magic_aoe", "element": 3, "mod": [100, 20],
		"sp": [35, 2], "cast": [0.5, 0], "delay": [2.0, 0], "range": 0, "radius": 3, "self_center": true, "push": true,
		"req": {"wz_firepillar": 2}, "desc": "Feuerring um dich (120–300%), stößt alle zurück."},
	"wz_amp": {"name": "Zauberverstärkung", "max": 10, "type": "buff", "sp": [14, 2], "dur": [30, 0],
		"buff": {"matk_pct": [0, 5]}, "desc": "MATK +5% pro Lv für 30 s."},
	# Jäger
	"hu_falcon": {"name": "Falkenbund", "max": 5, "type": "passive",
		"desc": "Dein Falke greift bei Bogenangriffen zufällig an (Chance: LUK/3 %)."},
	"hu_beast": {"name": "Wildkunde", "max": 10, "type": "passive", "desc": "+4 ATK pro Lv gegen Tiere und Insekten."},
	"hu_sharp": {"name": "Scharfschuss", "max": 5, "type": "aoe_target", "mod": [200, 50], "sp": [15, 3],
		"radius": 1, "cast": [2.0, 0], "need": ["bow"], "crit_bonus": 20, "ranged": true,
		"desc": "Durchschlagender Schuss (250–450%), +20% kritisch."},
	"hu_trap": {"name": "Sprengfalle", "max": 5, "type": "magic_aoe", "element": 3, "trap": true,
		"sp": [10, 0], "range": 5, "radius": 1, "delay": [1.0, 0],
		"desc": "Explodierende Falle, Schaden basiert auf DEX und INT (Feuer)."},
	"hu_blitz": {"name": "Falkenschlag", "max": 5, "type": "magic", "element": 0, "falcon": true, "sp": [10, 3],
		"hits": [0, 1], "delay": [1.0, 0], "range": 9, "req": {"hu_falcon": 1},
		"desc": "Dein Falke stößt herab: 1 Treffer pro Lv, Schaden nach DEX und INT, ignoriert Ausweichen."},
	"hu_steelcrow": {"name": "Stahlkralle", "max": 10, "type": "passive", "req": {"hu_blitz": 5},
		"desc": "Falkenschaden +6 pro Lv."},
	"hu_landmine": {"name": "Landmine", "max": 5, "type": "magic_aoe", "element": 2, "trap": true, "sp": [10, 0],
		"range": 5, "radius": 1, "delay": [1.0, 0], "status": "stun", "chance": [35, 10],
		"desc": "Mine aus Erde, betäubt (Schaden nach DEX und INT)."},
	"hu_ankle": {"name": "Fußangel", "max": 5, "type": "magic_aoe", "element": 0, "trap": true, "trap_mult": 0.2, "sp": [12, 0],
		"range": 5, "radius": 1, "delay": [1.0, 0], "status": "freeze", "chance": [60, 8], "req": {"hu_landmine": 1},
		"desc": "Fangeisen hält Gegner fest (wenig Schaden, hohe Fesselchance)."},
	# Priester
	"pr_holylight": {"name": "Heiliges Licht", "max": 1, "type": "magic", "element": 6, "mod": [125, 0],
		"sp": [15, 0], "cast": [2.0, 0], "delay": [0.5, 0], "range": 9, "desc": "Heiliger Lichtstrahl (125%)."},
	"pr_kyrie": {"name": "Lichtschild", "max": 10, "type": "buff", "sp": [20, 3], "dur": [120, 0],
		"buff": {"barrier": [10, 2]}, "desc": "Schild absorbiert Schaden (12–30% der max. HP)."},
	"pr_impositio": {"name": "Göttliche Kraft", "max": 5, "type": "buff", "sp": [10, 3], "dur": [60, 0],
		"buff": {"atk": [0, 5]}, "desc": "Waffen-ATK +5 pro Lv."},
	"pr_sanctuary": {"name": "Heiliger Grund", "max": 10, "type": "buff", "sp": [15, 3], "dur": [10, 0],
		"buff": {"regen": [0, 25]}, "req": {"pr_kyrie": 1}, "desc": "Heilt 10 s lang jede Sekunde 25 HP pro Lv."},
	"pr_magnus": {"name": "Lichtgericht", "max": 10, "type": "magic_aoe", "element": 6, "mod": [100, 30],
		"sp": [40, 2], "cast": [5.0, 0], "delay": [2.0, 0], "range": 9, "radius": 3, "evil_bonus": 50,
		"req": {"pr_holylight": 1, "pr_sanctuary": 3}, "desc": "Heiliges Feld. +50% gegen Untote und Dämonen."},
	"pr_mace": {"name": "Streitkolbenkunst", "max": 10, "type": "passive", "passive": {"atk": [0, 3], "hit": [0, 1], "weapon": ["mace"]},
		"desc": "+3 ATK und +1 HIT pro Lv mit Streitkolben."},
	"pr_aspersio": {"name": "Weihwasser", "max": 5, "type": "buff", "sp": [14, 4], "dur": [30, 30],
		"buff": {"welem": [6, 0], "atk": [0, 2]}, "req": {"pr_impositio": 3}, "desc": "Deine Waffe wird heilig (Element Heilig) für 60–180 s."},
	"pr_turnundead": {"name": "Bannstrahl", "max": 10, "type": "magic", "element": 6, "mod": [150, 30], "sp": [20, 0],
		"cast": [1.0, 0], "delay": [2.0, 0], "range": 9, "evil_bonus": 100, "req": {"pr_holylight": 1},
		"desc": "Gleißender Strahl (180–450%), doppelter Schaden gegen Untote und Dämonen."},
	"pr_gloria": {"name": "Gloria", "max": 5, "type": "buff", "sp": [20, 0], "dur": [5, 5],
		"buff": {"luk": [0, 6]}, "req": {"pr_kyrie": 4}, "desc": "LUK +6 pro Lv für 10–30 s."},
	# Assassine
	"as_katar": {"name": "Katarkunst", "max": 10, "type": "passive", "desc": "+3 ATK pro Lv mit Katar."},
	"as_sonic": {"name": "Schallklingen", "max": 10, "type": "melee", "mod": [300, 50], "split": 8,
		"sp": [14, 2], "need": ["katar"], "status": "stun", "chance": [10, 2],
		"desc": "8 blitzschnelle Hiebe (350–800%). Benötigt Katar."},
	"as_grimtooth": {"name": "Schattenzahn", "max": 5, "type": "aoe_target", "mod": [100, 20], "sp": [3, 0],
		"range_lv": [2, 1], "radius": 1, "need": ["katar"], "req": {"as_sonic": 5},
		"desc": "Angriff aus der Distanz, trifft Gegner in der Umgebung."},
	"as_venom": {"name": "Giftnebel", "max": 10, "type": "aoe_target", "mod": [80, 10], "sp": [20, 0],
		"radius": 2, "element": 5, "status": "poison", "chance": [40, 4], "range": 6,
		"desc": "Giftwolke, vergiftet Gegner in der Fläche."},
	"as_enchant": {"name": "Giftklinge", "max": 10, "type": "buff", "sp": [20, 0], "dur": [30, 10],
		"buff": {"welem": [5, 0], "atk": [0, 3]}, "req": {"as_venom": 1}, "desc": "Klinge wird giftig (Element Gift), ATK +3 pro Lv."},
	"as_crit": {"name": "Tödliche Präzision", "max": 10, "type": "passive", "passive": {"crit": [0, 1], "weapon": ["katar"]},
		"req": {"as_katar": 3}, "desc": "Krit +1 pro Lv mit Katar (zählt doppelt)."},
	"as_sonicacc": {"name": "Schallbeschleunigung", "max": 5, "type": "passive", "passive": {"dmg": [0, 2], "hit": [0, 4]},
		"req": {"as_sonic": 3}, "desc": "Schaden +2% und HIT +4 pro Lv."},
	"as_cloak": {"name": "Schattenmantel", "max": 10, "type": "buff", "sp": [15, 0], "dur": [20, 4],
		"buff": {"flee": [0, 6], "move": [10, 2]}, "req": {"as_katar": 1}, "desc": "FLEE +6 pro Lv, schnelleres Laufen."},
	# Schmied
	"bs_weaponry": {"name": "Waffenforschung", "max": 10, "type": "passive", "desc": "+2 ATK und +2 HIT pro Lv."},
	"bs_hammer": {"name": "Hammerschlag", "max": 5, "type": "aoe_self", "mod": [100, 20], "sp": [12, 0],
		"radius": 2, "status": "stun", "chance": [20, 10], "desc": "Erschütterung um dich, betäubt Gegner."},
	"bs_adrenaline": {"name": "Adrenalin", "max": 5, "type": "buff", "sp": [17, 3], "dur": [30, 30],
		"buff": {"aspd": [30, 0]}, "desc": "+30% Angriffsgeschwindigkeit."},
	"bs_overthrust": {"name": "Überladung", "max": 5, "type": "buff", "sp": [18, 0], "dur": [20, 20],
		"buff": {"dmg": [0, 5]}, "req": {"bs_adrenaline": 2}, "desc": "Schaden +5% pro Lv."},
	"bs_skin": {"name": "Schmiedehaut", "max": 5, "type": "passive", "passive": {"def": [0, 2], "mdef": [0, 1]},
		"desc": "DEF +2 und MDEF +1 pro Lv."},
	"bs_maxpower": {"name": "Maximale Kraft", "max": 5, "type": "buff", "sp": [15, 0], "dur": [10, 4],
		"buff": {"dmg": [5, 5], "atk": [0, 10]}, "req": {"bs_overthrust": 3}, "desc": "Schaden +10–30% und ATK +10 pro Lv."},
	"bs_perfect": {"name": "Waffenperfektion", "max": 5, "type": "buff", "sp": [18, -2], "dur": [10, 10],
		"buff": {"hit": [0, 5], "atk": [0, 4]}, "req": {"bs_weaponry": 2}, "desc": "HIT +5 und ATK +4 pro Lv."},
	"bs_greed": {"name": "Gier", "max": 1, "type": "special", "sp": [10, 0], "req": {"bs_skin": 1},
		"desc": "Hebt alle Gegenstände im Umkreis von 2 Feldern auf einmal auf."},
	"bs_hilt": {"name": "Feste Bindung", "max": 1, "type": "passive", "passive": {"atk": [4, 0]},
		"desc": "Fester Griff: ATK +4."},
	# Lordritter
	"lk_berserk": {"name": "Raserei", "max": 1, "type": "buff", "sp": [200, 0], "dur": [60, 0],
		"buff": {"aspd": [30, 0], "dmg": [100, 0], "flee": [-30, 0], "def": [-20, 0]}, "desc": "Doppelter Schaden, +30% Angriffstempo – aber weniger DEF und FLEE."},
	"lk_spiral": {"name": "Spiralstich", "max": 5, "type": "melee", "mod": [200, 100], "hits": 5, "split": 5, "sp": [18, 2],
		"need": ["spear"], "range": 3, "desc": "Fünffacher Spiralstoß mit dem Speer (300–700% insgesamt)."},
	"lk_parry": {"name": "Parade", "max": 10, "type": "buff", "sp": [50, 0], "dur": [15, 5],
		"buff": {"flee": [10, 5], "def": [5, 1]}, "need": ["2hsword"], "desc": "Parieren mit dem Zweihänder: FLEE +15–60, DEF +6–15."},
	"lk_concentrate": {"name": "Lanzenkonzentration", "max": 5, "type": "buff", "sp": [14, 4], "dur": [30, 15],
		"buff": {"atk": [0, 15], "hit": [0, 5]}, "req": {"lk_spiral": 1}, "desc": "ATK +15 und HIT +5 pro Lv."},
	# Hochzauberer
	"hw_mystic": {"name": "Mystische Verstärkung", "max": 10, "type": "buff", "sp": [18, 4], "dur": [20, 0],
		"buff": {"matk_pct": [0, 5], "int": [0, 1]}, "desc": "MATK +5% und INT +1 pro Lv."},
	"hw_gravity": {"name": "Schwerefeld", "max": 5, "type": "magic_aoe", "element": 0, "mod": [100, 30], "hits": [3, 1],
		"sp": [30, 10], "cast": [5.0, 0], "delay": [2.0, 0], "range": 9, "radius": 2, "status": "stun", "chance": [10, 5],
		"desc": "Schwerkraftfeld (neutral), mehrere Treffer, kann betäuben."},
	"hw_vulcan": {"name": "Geistervulkan", "max": 5, "type": "magic_aoe", "element": 8, "mod": [100, 25], "hits": [0, 1],
		"sp": [10, 10], "cast": [1.0, 0], "delay": [1.0, 0], "range": 9, "radius": 1, "desc": "Geist-Explosionen, 1 Treffer pro Lv."},
	"hw_soul": {"name": "Seelenspeicher", "max": 10, "type": "passive", "passive": {"sp_pct": [0, 2], "spregen": [0, 1]},
		"desc": "Max. SP +2% und SP-Regeneration +1 pro Lv."},
	# Scharfschütze
	"sn_falcon": {"name": "Falkensturm", "max": 5, "type": "magic", "element": 0, "falcon": true, "falcon_mult": [1.5, 0.5],
		"hits": 1, "sp": [30, 4], "delay": [2.0, 0], "range": 9, "desc": "Mächtiger Sturzflug des Falken (200–400% Falkenschaden)."},
	"sn_sight": {"name": "Weitsicht", "max": 10, "type": "buff", "sp": [20, 2], "dur": [30, 0],
		"buff": {"crit": [0, 2], "hit": [0, 3], "atk": [0, 4]}, "desc": "Krit +2, HIT +3 und ATK +4 pro Lv."},
	"sn_windwalk": {"name": "Windläufer", "max": 10, "type": "buff", "sp": [44, 2], "dur": [130, 20],
		"buff": {"flee": [0, 1], "move": [0, 4]}, "desc": "Leichtfüßig: Tempo +4% und FLEE +1 pro Lv."},
	"sn_sharpshoot": {"name": "Durchschuss", "max": 5, "type": "aoe_target", "mod": [250, 50], "sp": [18, 2], "radius": 1,
		"cast": [2.0, 0], "need": ["bow"], "crit_bonus": 30, "ranged": true, "req": {"sn_sight": 1},
		"desc": "Pfeil durchbohrt alles (300–500%), +30% kritisch."},
	# Hohepriester
	"hp_assumptio": {"name": "Assumptio", "max": 5, "type": "buff", "sp": [20, 10], "dur": [20, 20],
		"buff": {"def": [0, 8], "mdef": [0, 8]}, "desc": "Göttlicher Schild: DEF und MDEF +8 pro Lv."},
	"hp_meditatio": {"name": "Meditation", "max": 10, "type": "passive", "passive": {"sp_pct": [0, 1], "spregen": [0, 3]},
		"desc": "SP-Regeneration +3 und Max. SP +1% pro Lv."},
	"hp_judex": {"name": "Lichturteil", "max": 10, "type": "magic_aoe", "element": 6, "mod": [140, 20], "sp": [12, 2],
		"cast": [0.8, 0], "delay": [1.0, 0], "range": 9, "radius": 1, "evil_bonus": 50, "desc": "Heiliges Kreuz (160–340%) auf das Ziel."},
	"hp_basilica": {"name": "Basilika", "max": 5, "type": "buff", "sp": [80, 0], "dur": [20, 0],
		"buff": {"regen": [0, 40], "def": [10, 2]}, "req": {"hp_assumptio": 3}, "desc": "Heiliger Bezirk: heilt jede Sekunde und schützt."},
	# Assassinenkreuz
	"ax_edp": {"name": "Tödliches Gift", "max": 5, "type": "buff", "sp": [60, 10], "dur": [30, 10],
		"buff": {"dmg": [50, 25], "welem": [5, 0]}, "desc": "Gift auf der Klinge: Schaden +75–175%."},
	"ax_meteor": {"name": "Meteorschlag", "max": 10, "type": "aoe_self", "mod": [100, 40], "sp": [10, 2], "radius": 2,
		"status": "stun", "chance": [10, 3], "delay": [0.6, 0], "desc": "Sprung mitten in die Gegner (140–500%), kann betäuben."},
	"ax_soulbreaker": {"name": "Seelenbrecher", "max": 10, "type": "aoe_target", "mod": [150, 50], "sp": [20, 0],
		"radius": 0, "range": 4, "delay": [0.8, 0], "desc": "Angriff auf Distanz aus Klinge und Seele (200–650%)."},
	"ax_advkatar": {"name": "Katarvollendung", "max": 5, "type": "passive", "passive": {"dmg": [0, 4], "weapon": ["katar"]},
		"desc": "Schaden mit Katar +4% pro Lv."},
	# Weißschmied
	"ws_cartboost": {"name": "Karrenschub", "max": 1, "type": "buff", "sp": [20, 0], "dur": [60, 0],
		"buff": {"move": [40, 0]}, "desc": "Mit dem Handwagen rasant unterwegs: Tempo +40%."},
	"ws_meltdown": {"name": "Schmelze", "max": 10, "type": "buff", "sp": [50, 5], "dur": [15, 5],
		"buff": {"atk": [0, 10], "dmg": [0, 2]}, "desc": "Glühende Waffe: ATK +10 und Schaden +2% pro Lv."},
	"ws_cartterm": {"name": "Karrenschlag", "max": 10, "type": "melee", "mod": [150, 80], "sp": [15, 0], "gold": [0, 80],
		"need_cart": true, "push": true, "desc": "Rammt das Ziel mit dem Handwagen (230–950%). Kostet Gold, braucht Handwagen."},
	"ws_masterforge": {"name": "Meisterschmiede", "max": 5, "type": "passive", "passive": {"atk": [0, 6], "hit": [0, 2]},
		"desc": "ATK +6 und HIT +2 pro Lv. Schmieden gelingt 5% öfter pro Lv."},
	# Schmied: Schmiedekunst wie in RO
	"bs_forge": {"name": "Schmieden", "max": 1, "type": "craft", "craft": "forge", "sp": [0, 0],
		"desc": "Öffnet die Schmiede: Eisen, Stahl und Waffen herstellen – mit Elementstein und Sternenstaub."},
	"bs_irontemper": {"name": "Eisenhärtung", "max": 5, "type": "passive", "req": {"bs_forge": 1}, "desc": "Erlaubt Eisen aus Eisenerz. +5% Erfolg pro Lv."},
	"bs_steeltemper": {"name": "Stahlhärtung", "max": 5, "type": "passive", "req": {"bs_irontemper": 1}, "desc": "Erlaubt Stahl aus Eisen und Kohle. +5% Erfolg pro Lv."},
	"bs_smith_dagger": {"name": "Dolchschmied", "max": 3, "type": "passive", "req": {"bs_forge": 1}, "desc": "Dolche schmieden. +10% Erfolg pro Lv."},
	"bs_smith_sword": {"name": "Schwertschmied", "max": 3, "type": "passive", "req": {"bs_smith_dagger": 1}, "desc": "Schwerter schmieden. +10% Erfolg pro Lv."},
	"bs_smith_axe": {"name": "Axtschmied", "max": 3, "type": "passive", "req": {"bs_smith_sword": 2}, "desc": "Äxte schmieden. +10% Erfolg pro Lv."},
	"bs_smith_mace": {"name": "Keulenschmied", "max": 3, "type": "passive", "req": {"bs_smith_dagger": 1}, "desc": "Keulen schmieden. +10% Erfolg pro Lv."},
	"bs_smith_spear": {"name": "Speerschmied", "max": 3, "type": "passive", "req": {"bs_smith_dagger": 1}, "desc": "Speere schmieden. +10% Erfolg pro Lv."},
	# Kreuzritter
	"cr_faith": {"name": "Glaube", "max": 10, "type": "passive", "passive": {"hp": [0, 200], "eres_6": [0, 5]}, "desc": "Max. HP +200 und −5% Heiligschaden pro Lv."},
	"cr_spear": {"name": "Speerkunst", "max": 10, "type": "passive", "passive": {"atk": [0, 4], "weapon": ["spear"]}, "desc": "+4 ATK pro Lv mit Speeren."},
	"cr_guard": {"name": "Wächterhaltung", "max": 10, "type": "buff", "sp": [12, 2], "dur": [300, 0], "need_shield": true,
		"buff": {"block": [5, 3]}, "desc": "Blockt 8–35% aller Nahkampftreffer. Benötigt einen Schild."},
	"cr_smite": {"name": "Schildstoß", "max": 5, "type": "melee", "mod": [100, 20], "sp": [10, 0], "need_shield": true,
		"status": "stun", "chance": [15, 5], "push": true, "req": {"cr_guard": 5}, "desc": "Rammt mit dem Schild (120–200%), betäubt und stößt zurück."},
	"cr_boomerang": {"name": "Schildbumerang", "max": 5, "type": "ranged", "mod": [100, 30], "sp": [12, 0], "range": 5, "need_shield": true,
		"req": {"cr_smite": 3}, "desc": "Wirft den Schild auf entfernte Gegner (130–250%)."},
	"cr_holycross": {"name": "Heiliges Kreuz", "max": 10, "type": "melee", "element": 6, "mod": [100, 35], "hits": 2, "split": 2, "sp": [11, 1],
		"status": "blind", "chance": [0, 3], "req": {"cr_faith": 7}, "desc": "Zwei heilige Hiebe (135–450%), kann blenden."},
	"cr_grandcross": {"name": "Großes Kreuz", "max": 10, "type": "magic_aoe", "self_center": true, "element": 6, "mod": [100, 40], "sp": [37, 3],
		"hp_cost_pct": 20, "cast": [2.0, 0], "delay": [1.5, 0], "radius": 2, "evil_bonus": 50, "req": {"cr_faith": 10, "cr_holycross": 6},
		"desc": "Heiliges Kreuz um dich (140–500%), kostet 20% deiner HP. +50% gegen Untote und Dämonen."},
	"cr_defender": {"name": "Verteidiger", "max": 5, "type": "buff", "sp": [30, 0], "dur": [180, 0], "need_shield": true,
		"buff": {"rng_res": [5, 15], "move": [-20, 0]}, "req": {"cr_guard": 3}, "desc": "−20–80% Schaden durch Fernangriffe, aber langsamer. Benötigt Schild."},
	# Weiser
	"sa_study": {"name": "Gelehrsamkeit", "max": 10, "type": "passive", "passive": {"atk": [0, 3], "aspd": [0, 0.5], "weapon": ["book"]},
		"desc": "+3 ATK und etwas Angriffstempo pro Lv mit Büchern."},
	"sa_fireendow": {"name": "Flammenweihe", "max": 5, "type": "buff", "element": 3, "sp": [40, 0], "dur": [60, 60], "buff": {"welem": [3, 0]},
		"req": {"sa_study": 1}, "desc": "Deine Waffe erhält das Element Feuer."},
	"sa_waterendow": {"name": "Frostweihe", "max": 5, "type": "buff", "element": 1, "sp": [40, 0], "dur": [60, 60], "buff": {"welem": [1, 0]},
		"req": {"sa_study": 1}, "desc": "Deine Waffe erhält das Element Wasser."},
	"sa_windendow": {"name": "Sturmweihe", "max": 5, "type": "buff", "element": 4, "sp": [40, 0], "dur": [60, 60], "buff": {"welem": [4, 0]},
		"req": {"sa_study": 1}, "desc": "Deine Waffe erhält das Element Wind."},
	"sa_earthendow": {"name": "Erdweihe", "max": 5, "type": "buff", "element": 2, "sp": [40, 0], "dur": [60, 60], "buff": {"welem": [2, 0]},
		"req": {"sa_study": 1}, "desc": "Deine Waffe erhält das Element Erde."},
	"sa_spike": {"name": "Erdstachel", "max": 5, "type": "bolt", "element": 2, "mod": [100, 0], "sp": [12, 2], "cast": [0.7, 0.7], "range": 9,
		"desc": "Lv Treffer Erdmagie (je 100%)."},
	"sa_quake": {"name": "Himmelsbeben", "max": 5, "type": "magic_aoe", "element": 2, "mod": [125, 0], "hits": [0, 1], "sp": [28, 4],
		"cast": [1.0, 0.5], "range": 9, "radius": 2, "req": {"sa_spike": 3}, "desc": "Erdbeben in einer Fläche (Lv Treffer je 125%)."},
	# Barde
	"ba_lesson": {"name": "Musikunterricht", "max": 10, "type": "passive", "passive": {"atk": [0, 3], "weapon": ["instrument"]}, "desc": "+3 ATK pro Lv mit Instrumenten."},
	"ba_strike": {"name": "Saitenhieb", "max": 5, "type": "ranged", "mod": [100, 40], "sp": [1, 2], "range": 9, "need": ["instrument"],
		"req": {"ba_lesson": 3}, "desc": "Schickt eine Klangwelle auf ein fernes Ziel (140–300%)."},
	"ba_whistle": {"name": "Pfeifen", "max": 10, "type": "buff", "sp": [22, 2], "dur": [60, 0], "buff": {"flee": [0, 1], "pdodge": [0, 1]},
		"req": {"ba_lesson": 1}, "desc": "Lied: FLEE und perfektes Ausweichen +1 pro Lv."},
	"ba_sunset": {"name": "Abendrot", "max": 10, "type": "buff", "sp": [36, 2], "dur": [60, 0], "buff": {"aspd": [10, 1]},
		"req": {"ba_whistle": 3}, "desc": "Lied: Angriffstempo +11–20%."},
	"ba_bragi": {"name": "Bragis Gedicht", "max": 10, "type": "buff", "sp": [36, 4], "dur": [120, 0], "buff": {"cast_red": [3, 3]},
		"req": {"ba_lesson": 3}, "desc": "Lied: Zauberzeit −6–33%."},
	"ba_apple": {"name": "Idunas Äpfel", "max": 10, "type": "buff", "sp": [40, 5], "dur": [120, 0], "buff": {"hp_pct": [5, 2], "hpregen": [0, 10]},
		"req": {"ba_lesson": 3}, "desc": "Lied: Max. HP +7–25% und mehr HP-Regeneration."},
	"ba_frostjoke": {"name": "Frostiger Witz", "max": 5, "type": "magic_aoe", "self_center": true, "element": 1, "mod": [50, 0], "sp": [12, 2],
		"radius": 3, "status": "freeze", "chance": [15, 5], "delay": [2.0, 0], "req": {"ba_lesson": 5}, "desc": "Ein eisiger Witz: friert Gegner in der Nähe ein (20–40%)."},
	"ba_dissonance": {"name": "Dissonanz", "max": 5, "type": "magic_aoe", "self_center": true, "element": 0, "mod": [60, 20], "sp": [18, 3],
		"radius": 2, "req": {"ba_lesson": 1}, "desc": "Schräge Töne schaden allen Gegnern in der Nähe (80–160%)."},
	# Tänzerin
	"da_lesson": {"name": "Tanzunterricht", "max": 10, "type": "passive", "passive": {"atk": [0, 3], "weapon": ["whip"]}, "desc": "+3 ATK pro Lv mit Peitschen."},
	"da_sling": {"name": "Peitschenknall", "max": 5, "type": "ranged", "mod": [100, 40], "sp": [1, 2], "range": 9, "need": ["whip"],
		"req": {"da_lesson": 3}, "desc": "Peitschenhieb auf ein fernes Ziel (140–300%)."},
	"da_humming": {"name": "Summen", "max": 10, "type": "buff", "sp": [22, 2], "dur": [60, 0], "buff": {"hit": [0, 2]}, "req": {"da_lesson": 1},
		"desc": "Tanz: HIT +2 pro Lv."},
	"da_fortune": {"name": "Fortunas Kuss", "max": 10, "type": "buff", "sp": [40, 3], "dur": [120, 0], "buff": {"crit": [10, 1]}, "req": {"da_humming": 3},
		"desc": "Tanz: Krit +11–20."},
	"da_service": {"name": "Für dich", "max": 10, "type": "buff", "sp": [40, 5], "dur": [120, 0], "buff": {"sp_pct": [10, 1], "spregen": [0, 2]},
		"req": {"da_lesson": 3}, "desc": "Tanz: Max. SP +11–20% und mehr SP-Regeneration."},
	"da_scream": {"name": "Schrei", "max": 5, "type": "magic_aoe", "self_center": true, "element": 0, "mod": [20, 0], "sp": [12, 2], "radius": 3,
		"status": "stun", "chance": [25, 5], "delay": [2.0, 0], "req": {"da_lesson": 5}, "desc": "Ein greller Schrei betäubt Gegner in der Nähe (30–50%)."},
	"da_dontforget": {"name": "Vergiss mich nicht", "max": 5, "type": "magic_aoe", "self_center": true, "element": 0, "mod": [30, 0], "sp": [28, 4],
		"radius": 3, "status": "curse", "chance": [20, 8], "req": {"da_lesson": 3}, "desc": "Lähmender Tanz: verflucht Gegner in der Nähe (langsamer, schwächer)."},
	# Mönch
	"mo_ironfist": {"name": "Eiserne Faust", "max": 10, "type": "passive", "passive": {"atk": [0, 3], "weapon": ["knuckle", "fist"]},
		"desc": "+3 ATK pro Lv mit Schlagringen oder bloßen Fäusten."},
	"mo_spirits": {"name": "Geistkugeln", "max": 5, "type": "special", "self": true, "sp": [8, 0], "delay": [0.5, 0],
		"desc": "Ruft eine Geistkugel (höchstens Lv Stück). Jede Kugel: ATK +3. Mönchsskills verbrauchen Kugeln."},
	"mo_dodge": {"name": "Ausweichkunst", "max": 10, "type": "passive", "passive": {"flee": [0, 1.5]}, "desc": "FLEE +1,5 pro Lv."},
	"mo_triple": {"name": "Dreifachschlag", "max": 10, "type": "passive", "req": {"mo_dodge": 5},
		"desc": "Normale Angriffe werden mit 29–20% Chance zum Dreifachschlag (120–300%)."},
	"mo_occult": {"name": "Durchdringende Faust", "max": 5, "type": "melee", "pierce": true, "mod": [175, 75], "sp": [10, 0], "spheres": 1,
		"req": {"mo_spirits": 5}, "desc": "Schlag, der jede Verteidigung durchdringt (250–550%). Verbraucht 1 Geistkugel."},
	"mo_finger": {"name": "Kugelwurf", "max": 5, "type": "ranged", "mod": [150, 50], "sp": [10, 0], "range": 9, "spheres_hits": true,
		"req": {"mo_spirits": 5}, "desc": "Schleudert alle Geistkugeln (je 200–400%)."},
	"mo_steel": {"name": "Stahlkörper", "max": 5, "type": "buff", "sp": [200, 0], "dur": [30, 30], "spheres": 5,
		"buff": {"def": [60, 0], "mdef": [60, 0], "move": [-25, 0], "aspd": [-25, 0]}, "req": {"mo_occult": 3},
		"desc": "Haut wie Stahl: DEF und MDEF +60, aber langsamer. Verbraucht 5 Geistkugeln."},
	"mo_asura": {"name": "Asura-Schlag", "max": 5, "type": "melee", "asura": true, "sp": [10, 0], "spheres": 5, "delay": [3.0, 0],
		"req": {"mo_occult": 3, "mo_finger": 3}, "desc": "Verbraucht alle SP und 5 Geistkugeln: ATK × (8 + SP/10) + 400–1000. Trifft immer."},
	# Schurke
	"rg_sword": {"name": "Klingenkunst", "max": 10, "type": "passive", "passive": {"atk": [0, 4], "weapon": ["dagger", "sword"]}, "desc": "+4 ATK pro Lv mit Dolch und Schwert."},
	"rg_backstab": {"name": "Rückenstich", "max": 10, "type": "melee", "mod": [300, 40], "hit_bonus": 20, "sp": [16, 0],
		"req": {"rg_sword": 1}, "desc": "Sticht in den Rücken (340–700%), trifft fast immer."},
	"rg_snatcher": {"name": "Gelegenheitsdieb", "max": 10, "type": "passive", "req": {"rg_sword": 1},
		"desc": "Normale Angriffe stehlen mit 2–11% Chance nebenbei ein Item."},
	"rg_stripw": {"name": "Entwaffnen", "max": 5, "type": "special", "sp": [17, 1], "status_skill": "stripw",
		"req": {"rg_snatcher": 3}, "desc": "Nimmt dem Ziel die Waffe ab: Angriff −25% für 20 s."},
	"rg_stripa": {"name": "Rüstung abnehmen", "max": 5, "type": "special", "sp": [17, 1], "status_skill": "stripa",
		"req": {"rg_stripw": 1}, "desc": "Nimmt dem Ziel die Rüstung ab: DEF und VIT halbiert für 20 s."},
	"rg_raid": {"name": "Überfall", "max": 5, "type": "aoe_self", "mod": [140, 40], "sp": [20, 0], "radius": 1,
		"status": "stun", "chance": [10, 3], "req": {"rg_backstab": 2}, "desc": "Überfällt alle Gegner ringsum (180–340%), kann betäuben."},
	"rg_intimidate": {"name": "Einschüchtern", "max": 5, "type": "melee", "mod": [130, 30], "sp": [13, 0], "push": true,
		"status": "curse", "chance": [10, 4], "req": {"rg_raid": 1}, "desc": "Wuchtiger Hieb (160–280%), schüchtert das Ziel ein."},
	# Alchemist
	"al_axe": {"name": "Axtkunst", "max": 10, "type": "passive", "passive": {"atk": [0, 3], "weapon": ["axe", "sword"]}, "desc": "+3 ATK pro Lv mit Axt und Schwert."},
	"al_learning": {"name": "Heilkunde", "max": 10, "type": "passive", "passive": {"pot_bonus": [0, 5]},
		"desc": "Tränke heilen 5% mehr pro Lv. Erhöht auch die Braurate."},
	"al_pharmacy": {"name": "Pharmazie", "max": 10, "type": "craft", "craft": "brew", "sp": [5, 0],
		"desc": "Braut Tränke, Säure- und Brandflaschen aus Kräutern (Mischschale nötig)."},
	"al_acid": {"name": "Säureterror", "max": 5, "type": "ranged", "pierce": true, "mod": [100, 40], "sp": [15, 0], "range": 9,
		"item_cost": "al_acidbottle", "req": {"al_pharmacy": 3}, "desc": "Säure zerfrisst jede Rüstung (140–300%, ignoriert DEF). Verbraucht eine Säureflasche."},
	"al_demo": {"name": "Brandflasche", "max": 5, "type": "magic_aoe", "element": 3, "mod": [120, 20], "sp": [10, 0], "range": 9, "radius": 1,
		"item_cost": "al_firebottle", "req": {"al_pharmacy": 2}, "desc": "Wirft eine brennende Flasche (Feuer, 140–220%). Verbraucht eine Brandflasche."},
	"al_pitcher": {"name": "Tränkewurf", "max": 5, "type": "heal", "target": "self", "heal_pot": "lv", "sp": [1, 0],
		"req": {"al_learning": 2}, "desc": "Trinkt einen verstärkten Trank (Lv 1 Rot … Lv 4 Weiß, Lv 5 Blau für SP)."},
	# Transzendente Berufe (II)
	"pa_gloria": {"name": "Gloria Domini", "max": 5, "type": "magic", "element": 6, "mod": [250, 150], "sp": [20, 5], "cast": [1.5, 0], "range": 9,
		"desc": "Heiliger Lichtspeer (400–1000%)."},
	"pa_pressure": {"name": "Druck", "max": 5, "type": "melee", "pierce": true, "mod": [300, 100], "sp": [30, 5], "range": 3,
		"desc": "Schlag, der jede Verteidigung durchdringt (400–800%)."},
	"pa_martyr": {"name": "Märtyrerschlag", "max": 10, "type": "melee", "pierce": true, "mod": [200, 40], "hp_cost_pct": 9, "sp": [10, 0],
		"desc": "Opfert 9% HP für einen Schlag, der DEF ignoriert (240–600%)."},
	"pa_shieldchain": {"name": "Schildkette", "max": 5, "type": "ranged", "mod": [300, 100], "hits": 5, "split": 5, "sp": [28, 3], "range": 4,
		"need_shield": true, "desc": "Fünffacher Schildwurf (400–800%). Benötigt Schild."},
	"pf_doublecast": {"name": "Doppelzauber", "max": 5, "type": "passive", "desc": "Bolzenzauber werden mit 30–70% Chance doppelt gewirkt."},
	"pf_mindbreaker": {"name": "Geistbrecher", "max": 5, "type": "buff", "sp": [12, 3], "dur": [60, 0], "buff": {"matk_pct": [0, 20]}, "desc": "MATK +20% pro Lv."},
	"pf_memorize": {"name": "Gedächtnis", "max": 5, "type": "buff", "sp": [1, 0], "dur": [60, 0], "buff": {"cast_red": [0, 12]}, "desc": "Zauberzeit −12% pro Lv."},
	"pf_soulburn": {"name": "Seelenbrand", "max": 5, "type": "magic", "element": 8, "mod": [400, 100], "sp": [70, 10], "cast": [2.0, 0], "range": 9,
		"desc": "Verbrennt die Seele des Ziels (Geist, 500–900%)."},
	"cl_vulcan": {"name": "Pfeilvulkan", "max": 10, "type": "ranged", "mod": [200, 100], "hits": 9, "split": 9, "sp": [12, 2], "range": 9,
		"need": ["bow", "instrument"], "desc": "Neunfacher Pfeil- bzw. Klanghagel (300–1200%)."},
	"cl_tarot": {"name": "Tarot des Schicksals", "max": 5, "type": "special", "sp": [40, 0], "tarot": true, "range": 9,
		"desc": "Zieht eine Karte für das Ziel: Schaden, Fluch, Schlaf, Betäubung, Entwaffnen – oder Pech für dich."},
	"cl_reverb": {"name": "Nachhall", "max": 5, "type": "magic_aoe", "element": 0, "mod": [300, 100], "sp": [18, 2], "cast": [1.0, 0], "range": 9, "radius": 2,
		"desc": "Schallexplosion an einer Stelle (400–800%)."},
	"cl_moonlit": {"name": "Mondlicht-Serenade", "max": 5, "type": "buff", "sp": [40, 5], "dur": [120, 0], "buff": {"matk_pct": [5, 5], "spregen": [0, 3]},
		"desc": "Lied: MATK +10–30% und mehr SP-Regeneration."},
	"gy_vulcan": {"name": "Pfeilvulkan", "max": 10, "type": "ranged", "mod": [200, 100], "hits": 9, "split": 9, "sp": [12, 2], "range": 9,
		"need": ["bow", "whip"], "desc": "Neunfacher Pfeil- bzw. Peitschenhagel (300–1200%)."},
	"gy_tarot": {"name": "Tarot des Schicksals", "max": 5, "type": "special", "sp": [40, 0], "tarot": true, "range": 9,
		"desc": "Zieht eine Karte für das Ziel: Schaden, Fluch, Schlaf, Betäubung, Entwaffnen – oder Pech für dich."},
	"gy_wink": {"name": "Zauberblick", "max": 5, "type": "magic", "element": 0, "mod": [50, 0], "sp": [20, 0], "range": 9, "status": "sleep",
		"chance": [30, 10], "desc": "Ein bezaubernder Blick lässt das Ziel einschlafen (40–80%)."},
	"gy_lovesong": {"name": "Liebeslied", "max": 5, "type": "buff", "sp": [40, 5], "dur": [120, 0], "buff": {"crit": [5, 3], "dmg": [0, 3]},
		"desc": "Tanz: Krit +8–20 und Schaden +3% pro Lv."},
	"ch_zen": {"name": "Zen", "max": 1, "type": "special", "self": true, "sp": [10, 0], "delay": [1.0, 0], "desc": "Ruft sofort 5 Geistkugeln."},
	"ch_palm": {"name": "Palmstoß", "max": 5, "type": "melee", "pierce": true, "mod": [300, 100], "sp": [10, 0], "spheres": 1, "push": true,
		"desc": "Innerer Stoß, der DEF ignoriert (400–800%). Verbraucht 1 Geistkugel."},
	"ch_tiger": {"name": "Tigerkanone", "max": 5, "type": "melee", "mod": [500, 200], "sp": [20, 5], "spheres": 2, "hp_cost_pct": 10,
		"desc": "Verheerender Fausthieb (700–1500%). Kostet 10% HP und 2 Geistkugeln."},
	"ch_chain": {"name": "Kettenkombo", "max": 5, "type": "melee", "mod": [200, 50], "hits": 4, "split": 4, "sp": [11, 1], "spheres": 1,
		"desc": "Vier blitzschnelle Schläge (250–450%). Verbraucht 1 Geistkugel."},
	"st_chase": {"name": "Schattenlauf", "max": 5, "type": "buff", "sp": [30, 0], "dur": [60, 30], "buff": {"move": [20, 5], "flee": [10, 3], "crit": [10, 0]},
		"desc": "Lautlos durch die Schatten: schneller, ausweichender, kritischer."},
	"st_fullstrip": {"name": "Völlige Entwaffnung", "max": 5, "type": "special", "sp": [22, 2], "status_skill": "full",
		"desc": "Nimmt dem Ziel Waffe und Rüstung zugleich ab."},
	"st_reject": {"name": "Klingenabwehr", "max": 5, "type": "buff", "sp": [10, 5], "dur": [300, 0], "buff": {"block": [5, 5], "def": [0, 3]},
		"desc": "Wehrt 10–30% der Nahkampftreffer ab (auch ohne Schild)."},
	"st_shadowstab": {"name": "Schattenstich", "max": 5, "type": "melee", "mod": [400, 100], "hit_bonus": 20, "sp": [20, 3],
		"desc": "Stich aus dem Schatten (500–900%), trifft fast immer."},
	"ct_acidbomb": {"name": "Säuredemonstration", "max": 10, "type": "ranged", "pierce": true, "mod": [100, 70], "hits": [0, 1], "sp": [30, 0], "range": 9,
		"item_cost": "al_acidbottle", "desc": "Säure und Feuer zugleich: Lv Treffer, die DEF ignorieren. Verbraucht eine Säureflasche."},
	"ct_protect": {"name": "Chemischer Vollschutz", "max": 5, "type": "buff", "sp": [40, 0], "dur": [120, 120], "buff": {"def": [10, 4], "mdef": [5, 2]},
		"desc": "Schützt die gesamte Ausrüstung chemisch: DEF und MDEF steigen."},
	"ct_slim": {"name": "Schlanker Tränkewurf", "max": 10, "type": "heal", "target": "self", "heal_pot": "pot_white", "heal_mult": [1.5, 0.15], "sp": [30, 0],
		"desc": "Trinkt einen Weißen Trank mit 165–300% Wirkung."},
	"ct_plant": {"name": "Pflanzenzucht", "max": 5, "type": "special", "self": true, "sp": [10, 0], "delay": [2.0, 0],
		"desc": "Zieht 1–5 Kräuter heran (Rot, Gelb, Weiß, Blau)."},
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
		"drops": [["m_crystal", 55], ["pot_white", 6], ["ore", 12], ["hd_helm", 1], ["sh_tower", 1], ["ac_intring", 1]]},
	"kristallwyrm": {"ai": [{"id": "summon", "mob": "hoehlenfledermaus", "n": 3, "max": 6, "hp": 0.9, "chance": 40, "cd": 20, "name": "Ruf der Tiefe"}, {"id": "bolt", "el": 1, "mult": 1.8, "cast": 1.5, "range": 8, "chance": 30, "cd": 5, "name": "Kristallsplitter"}, {"id": "stomp", "el": 1, "mult": 1.5, "radius": 3, "status": "freeze", "chance": 20, "cd": 10, "name": "Eisbeben"}, {"id": "heal", "hp": 0.3, "pct": 8, "chance": 25, "cd": 25, "name": "Kristallregeneration"}, {"id": "rage", "hp": 0.25, "dur": 20, "chance": 60, "cd": 40, "name": "Urzorn"}], "snd": "dragon", "atk_el": 1, "inflict": ["stun", 6, 1.5], "name": "Kristallwyrm", "lv": 70, "el_lv": 4, "prof": "caster", "el": 1, "race": "drache", "size": 2, "speed": 70, "def": 40, "mdef": 40,
		"hpm": 10.0, "atkm": 1.8, "mvp": true, "aggro": true, "range": 2, "expm": 25.0,
		"drops": [["m_wyrmscale", 100], ["wp_crystalstaff", 15], ["wp_stormkatar", 10], ["wp_flamberge", 12],
			["sh_featherboots", 15], ["ac_luckbrooch", 20], ["gm_riding", 20], ["pot_white", 100]], "card_rate": 5.0},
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
	if lv >= 99:
		return 0
	return int(mob_exp(lv) * (3.0 + lv * 0.8))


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
	d["mdef"] = d.get("mdef", int(L * 0.2))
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
