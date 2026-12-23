"""Lumora-Skillsystem – einzige Quelle für alle Skills.

Erzeugt daraus (tools/skills/build.py):
  * den SKILLS-Block in scripts/data.gd
  * die Skill-Listen der Berufe
  * deutsche/englische Texte (tools/i18n/skills_en.tsv)
  * Icon-Motive (assets/icons/skills/<id>.png)

Grundidee: Jede Berufslinie hat eine eigene Ladung (Glut, Resonanz, Fokus, Andacht, Atem,
Schatten, Schwung). Grundangriffe, Zauber oder Heilungen laden sie auf; starke Skills
entladen sie für Zusatzwirkung (charge_use = % pro Ladung).

Werte: [Basis, pro Stufe] – Wert bei Stufe L = Basis + pro_Stufe × L.
Elemente: 0 neutral, 1 Wasser, 2 Erde, 3 Feuer, 4 Wind, 5 Gift, 6 Heilig, 7 Schatten, 8 Geist, 9 Untot.
"""

# Ladung je Berufslinie: Name, Maximum, Aufladen (hit = % je Grundangriffstreffer, cast = je Zauber,
# support = je Heilung/Stärkung, dodge/crit = je Ausweichen/kritischem Treffer), ATK je Ladung
CHARGES = {
    "swordman": {"de": "Glut", "en": "Ember", "max": 5, "hit": 25, "atk_per": 0, "col": [1.0, 0.55, 0.25]},
    "mage": {"de": "Resonanz", "en": "Resonance", "max": 5, "cast": 100, "atk_per": 0, "col": [0.6, 0.7, 1.0]},
    "archer": {"de": "Fokus", "en": "Focus", "max": 5, "hit": 30, "atk_per": 0, "col": [0.7, 1.0, 0.6]},
    "acolyte": {"de": "Andacht", "en": "Devotion", "max": 5, "support": 100, "atk_per": 0, "col": [1.0, 0.95, 0.6]},
    "monk": {"de": "Atem", "en": "Breath", "max": 5, "hit": 20, "atk_per": 3, "col": [0.6, 0.85, 1.0]},
    "thief": {"de": "Schatten", "en": "Shadow", "max": 5, "dodge": 100, "crit": 100, "atk_per": 0, "col": [0.65, 0.5, 0.9]},
    "merchant": {"de": "Schwung", "en": "Momentum", "max": 5, "hit": 25, "atk_per": 0, "col": [1.0, 0.85, 0.35]},
}
# Beruf -> Linie mit eigener Ladung (Geistfaust/Donnerfaust haben "Atem" statt "Andacht")
CHARGE_OF = {
    "swordman": "swordman", "knight": "swordman", "crusader": "swordman", "lordknight": "swordman", "paladin": "swordman",
    "mage": "mage", "wizard": "mage", "sage": "mage", "highwizard": "mage", "professor": "mage",
    "archer": "archer", "hunter": "archer", "bard": "archer", "dancer": "archer", "sniper": "archer", "clown": "archer", "gypsy": "archer",
    "acolyte": "acolyte", "priest": "acolyte", "highpriest": "acolyte", "monk": "monk", "champion": "monk",
    "thief": "thief", "assassin": "thief", "rogue": "thief", "assassincross": "thief", "stalker": "thief",
    "merchant": "merchant", "blacksmith": "merchant", "alchemist": "merchant", "whitesmith": "merchant", "creator": "merchant",
}

SWORDS = ["dagger", "sword", "2hsword"]
BLADES = ["dagger", "sword"]

# Jeder Eintrag: id, Beruf, Name DE, Name EN, Felder für die Spieldaten, Beschreibung DE, Beschreibung EN, Icon-Motiv
SKILLS = []


def S(job, sid, de, en, fields, desc_de, desc_en, motif="star"):
    SKILLS.append({"job": job, "id": sid, "de": de, "en": en, "f": fields, "dde": desc_de, "den": desc_en, "motif": motif})


# ============================================================ Spross
S("novice", "nv_basic", "Grundausbildung", "Basic Training", {"max": 9, "type": "passive"},
  "Grundlagen des Abenteurerlebens. Ab Lv 3: Sitzen (X). Lv 9 nötig für den Berufswechsel.",
  "Basics of adventuring. From Lv 3: sit (X). Lv 9 is needed for a job change.", "book")
S("novice", "nv_firstaid", "Erste Hilfe", "First Aid", {"max": 1, "type": "heal", "granted": True, "sp": [3, 0], "target": "self", "heal_fixed": 12},
  "Verbindet kleine Wunden: heilt 12 HP.", "Binds small wounds: heals 12 HP.", "heart")
S("novice", "nv_dash", "Spurt", "Dash", {"max": 1, "type": "buff", "granted": True, "sp": [6, 0], "dur": [6, 0], "buff": {"move": [25, 0]}},
  "Kurzer Antritt: 6 s lang 25% schneller.", "Short burst: 25% faster for 6 s.", "boot")

# ============================================================ Wächter (Glut)
S("swordman", "sw_mastery", "Klingenführung", "Blade Handling", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "hit": [0, 1], "weapon": SWORDS}},
  "+3 ATK und +1 Treffer pro Stufe mit Dolch, Schwert und Zweihänder.", "+3 ATK and +1 hit per level with dagger, sword and two-hander.", "sword")
S("swordman", "sw_heart", "Glutherz", "Ember Heart", {"max": 5, "type": "passive", "passive": {"hpregen": [0, 2], "charge_gain_pct": [0, 5]}},
  "HP-Regeneration +2 und Glut-Chance +5% pro Stufe.", "HP regeneration +2 and ember chance +5% per level.", "heart")
S("swordman", "sw_strike", "Glutschlag", "Ember Strike", {"max": 10, "type": "melee", "mod": [130, 15], "sp": [7, 1], "hit_bonus": 3, "charge_use": 25, "delay": 0.6},
  "Wuchtiger Hieb (145–280%). Entlädt alle Glut: +25% Schaden je Glut.", "Mighty blow (145–280%). Releases all embers: +25% damage per ember.", "flame_sword")
S("swordman", "sw_cleave", "Bogenhieb", "Arc Cleave", {"max": 10, "type": "aoe_self", "mod": [80, 12], "sp": [12, 1], "radius": 1, "charge_gain": 1, "req": {"sw_strike": 3}, "delay": 0.9},
  "Weiter Schwung um dich herum (92–200%), sammelt 1 Glut.", "Wide swing around you (92–200%), gathers 1 ember.", "arc")
S("swordman", "sw_iron", "Eisenhaut", "Iron Skin", {"max": 5, "type": "buff", "sp": [14, 2], "dur": [20, 4], "buff": {"def": [0, 3], "mdef": [0, 2], "hpregen": [0, 2]}, "req": {"sw_heart": 1}},
  "DEF +3, MDEF +2 und HP-Regeneration +2 pro Stufe für 24–40 s.", "DEF +3, MDEF +2 and HP regeneration +2 per level for 24–40 s.", "shield")
S("swordman", "sw_warcry", "Kampfruf", "War Cry", {"max": 5, "type": "buff", "sp": [10, 1], "dur": [20, 4], "buff": {"atk": [0, 4]}, "taunt": 3, "charge_gain": 2, "req": {"sw_iron": 1}},
  "Lockt Gegner im Umkreis von 3 Feldern an, ATK +4 pro Stufe, sammelt 2 Glut.", "Draws enemies within 3 cells, ATK +4 per level, gathers 2 embers.", "shout")
S("swordman", "sw_rush", "Sturmlauf", "Onrush", {"max": 5, "type": "melee", "mod": [100, 20], "sp": [10, 1], "range": 5, "dash": True, "push": True, "charge_gain": 1, "req": {"sw_strike": 1}, "delay": 1.0},
  "Stürmt auf ein Ziel bis 5 Felder entfernt (120–200%), stößt es zurück, sammelt 1 Glut.", "Charges a target up to 5 cells away (120–200%), knocks it back, gathers 1 ember.", "boot")

# ============================================================ Sonnenklinge
S("knight", "kn_spear", "Lanzenführung", "Lance Handling", {"max": 10, "type": "passive", "passive": {"mastery": [0, 4], "weapon": ["spear"]}},
  "+4 ATK pro Stufe mit Speeren.", "+4 ATK per level with spears.", "spear")
S("knight", "kn_sunthrust", "Sonnenstoß", "Sun Thrust", {"max": 10, "type": "melee", "mod": [150, 25], "sp": [12, 1], "element": 3, "charge_use": 30, "need": ["spear", "2hsword"], "delay": 0.8},
  "Glühender Stoß (175–400%, Feuer). Entlädt Glut: +30% je Glut. Speer oder Zweihänder.", "Glowing thrust (175–400%, fire). Releases embers: +30% each. Spear or two-hander.", "sun_spear")
S("knight", "kn_sunwheel", "Sonnenrad", "Sun Wheel", {"max": 10, "type": "aoe_self", "mod": [110, 20], "sp": [20, 1], "radius": 2, "element": 3, "push": True, "charge_gain": 1, "req": {"kn_sunthrust": 3}, "delay": 1.2},
  "Feuerrad um dich herum (130–310%, Feuer), stößt zurück, sammelt 1 Glut.", "Wheel of fire around you (130–310%, fire), knocks back, gathers 1 ember.", "sun")
S("knight", "kn_banner", "Sonnenbanner", "Sun Banner", {"max": 5, "type": "buff", "sp": [24, 2], "dur": [30, 6], "buff": {"atk": [0, 5], "hit": [0, 2]}},
  "ATK +5 und Treffer +2 pro Stufe für 36–60 s.", "ATK +5 and hit +2 per level for 36–60 s.", "banner")
S("knight", "kn_riding", "Federrossreiten", "Plumesteed Riding", {"max": 1, "type": "passive"},
  "Erlaubt das Reiten eines Federrosses (Stall der Stadtwache): +25% Tempo, +1000 Tragkraft.", "Allows riding a plumesteed (town guard stable): +25% speed, +1000 carrying capacity.", "wing")
S("knight", "kn_cavalier", "Reitkunst", "Horsemanship", {"max": 5, "type": "passive", "passive": {"dmg": [0, 2]}, "req": {"kn_riding": 1}},
  "Senkt den Tempo-Nachteil beim Reiten (0 bei Stufe 5), Schaden +2% pro Stufe.", "Reduces the attack speed penalty while riding (none at Lv 5), damage +2% per level.", "wing")
S("knight", "kn_lancecharge", "Lanzenansturm", "Lance Charge", {"max": 5, "type": "melee", "mod": [200, 50], "sp": [18, 2], "range": 6, "dash": True, "push": True, "need_mount": True, "need": ["spear"], "req": {"kn_cavalier": 1}, "delay": 1.2},
  "Vom Federross auf ein Ziel bis 6 Felder (250–450%). Nur beritten, mit Speer.", "From the plumesteed onto a target up to 6 cells away (250–450%). Mounted, with a spear.", "spear")
S("knight", "kn_embers", "Glutsammler", "Ember Gatherer", {"max": 5, "type": "passive", "passive": {"charge_gain_pct": [0, 4], "crit": [0, 1]}},
  "Glut-Chance +4% und Kritisch +1 pro Stufe.", "Ember chance +4% and crit +1 per level.", "flame")

# ============================================================ Morgenschild
S("crusader", "cr_faith", "Morgenglaube", "Dawn Faith", {"max": 10, "type": "passive", "passive": {"hp_pct": [0, 2], "mdef": [0, 1]}},
  "Max. HP +2% und MDEF +1 pro Stufe.", "Max HP +2% and MDEF +1 per level.", "sun")
S("crusader", "cr_wall", "Schildwall", "Shield Wall", {"max": 10, "type": "passive", "passive": {"block": [0, 3], "shield": True}},
  "Blockt 3% pro Stufe der Nahkampftreffer. Benötigt einen Schild.", "Blocks 3% of melee hits per level. Requires a shield.", "shield")
S("crusader", "cr_bash", "Schildstoß", "Shield Bash", {"max": 10, "type": "melee", "mod": [120, 15], "sp": [10, 1], "status": "stun", "chance": [8, 3], "push": True, "need_shield": True, "charge_gain": 1, "delay": 0.8},
  "Stößt mit dem Schild (135–270%), betäubt (11–38%), sammelt 1 Glut.", "Strikes with the shield (135–270%), stuns (11–38%), gathers 1 ember.", "shield")
S("crusader", "cr_dawn", "Morgenröte", "Dawnbreak", {"max": 10, "type": "aoe_self", "mod": [100, 20], "sp": [20, 2], "radius": 2, "element": 6, "evil_bonus": 50, "charge_use": 20, "req": {"cr_faith": 3}, "delay": 1.2},
  "Heiliges Licht um dich (120–300%, +50% gegen Untote und Dämonen). Entlädt Glut: +20% je Glut.", "Holy light around you (120–300%, +50% against undead and demons). Releases embers: +20% each.", "sun")
S("crusader", "cr_vow", "Schutzgelübde", "Guardian Vow", {"max": 5, "type": "buff", "sp": [20, 2], "dur": [30, 6], "buff": {"def": [0, 4], "rng_res": [0, 6]}, "req": {"cr_wall": 3}},
  "DEF +4 und −6% Fernschaden pro Stufe für 36–60 s.", "DEF +4 and −6% ranged damage per level for 36–60 s.", "shield")
S("crusader", "cr_throw", "Schildwurf", "Shield Throw", {"max": 5, "type": "melee", "mod": [110, 25], "sp": [12, 1], "range": 6, "need_shield": True, "req": {"cr_bash": 3}, "delay": 0.9},
  "Wirft den Schild auf ein Ziel bis 6 Felder (135–235%).", "Throws the shield at a target up to 6 cells away (135–235%).", "shield")
S("crusader", "cr_offering", "Glutopfer", "Ember Offering", {"max": 5, "type": "heal", "target": "self", "sp": [12, 2], "heal_charge_pct": [2, 1], "charge_need": 1, "req": {"cr_faith": 5}},
  "Verbrennt alle Glut und heilt 3–7% der max. HP je Glut.", "Burns all embers and heals 3–7% of max HP per ember.", "heart")

# ============================================================ Zenitklinge
S("lordknight", "lk_zenith", "Zenitschlag", "Zenith Strike", {"max": 10, "type": "melee", "mod": [280, 40], "sp": [25, 2], "element": 3, "charge_use": 40, "delay": 1.0},
  "Schlag aus der Mittagssonne (320–680%, Feuer). Entlädt Glut: +40% je Glut.", "Strike of the noon sun (320–680%, fire). Releases embers: +40% each.", "sun")
S("lordknight", "lk_wrath", "Sonnenzorn", "Solar Wrath", {"max": 5, "type": "buff", "sp": [40, 0], "hp_cost_pct": 10, "dur": [20, 4], "buff": {"dmg": [0, 8], "aspd": [0, 4], "def": [0, -4]}},
  "Kostet 10% HP: Schaden +8%, Tempo +4% pro Stufe, DEF −4 pro Stufe für 24–40 s.", "Costs 10% HP: damage +8%, speed +4% per level, DEF −4 per level for 24–40 s.", "flame")
S("lordknight", "lk_parry", "Klingenparade", "Blade Parry", {"max": 10, "type": "passive", "passive": {"block": [0, 2], "weapon": ["2hsword", "spear"]}},
  "Pariert 2% pro Stufe der Nahkampftreffer mit Zweihänder oder Speer.", "Parries 2% of melee hits per level with a two-hander or spear.", "sword")
S("lordknight", "lk_spiral", "Sonnenspirale", "Sun Spiral", {"max": 5, "type": "melee", "mod": [80, 20], "hits": 5, "sp": [30, 2], "need": ["spear", "2hsword"], "split": 5, "req": {"lk_zenith": 3}, "delay": 1.4},
  "Fünf kreisende Stöße (je 100–180%).", "Five circling thrusts (100–180% each).", "sun_spear")
S("lordknight", "lk_dominion", "Glutherrschaft", "Ember Dominion", {"max": 5, "type": "passive", "passive": {"charge_gain_pct": [0, 6], "charge_atk": [0, 2]}},
  "Glut-Chance +6% pro Stufe; jede Glut gibt ATK +2 pro Stufe.", "Ember chance +6% per level; each ember grants ATK +2 per level.", "flame")

# ============================================================ Bastion
S("paladin", "pa_aegis", "Lichtaegis", "Aegis of Light", {"max": 5, "type": "buff", "sp": [40, 4], "dur": [30, 0], "buff": {"barrier": [8, 4], "def": [0, 3]}},
  "Lichtschild, der 12–28% der max. HP an Schaden schluckt, DEF +3 pro Stufe.", "Shield of light absorbing 12–28% of max HP in damage, DEF +3 per level.", "shield")
S("paladin", "pa_verdict", "Strahlengericht", "Radiant Verdict", {"max": 10, "type": "aoe_target", "mod": [180, 35], "sp": [30, 2], "radius": 2, "range": 7, "element": 6, "evil_bonus": 50, "charge_use": 25, "delay": 1.3},
  "Lichtsäule bis 7 Felder (215–530%, Heilig). Entlädt Glut: +25% je Glut.", "Pillar of light up to 7 cells (215–530%, holy). Releases embers: +25% each.", "sun")
S("paladin", "pa_bulwark", "Bollwerk", "Bulwark", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [20, 4], "buff": {"block": [0, 5], "move": [-20, 0]}, "need_shield": True},
  "Blockt zusätzlich 5% pro Stufe, aber 20% langsamer.", "Blocks an extra 5% per level, but 20% slower.", "shield")
S("paladin", "pa_cascade", "Schildkaskade", "Shield Cascade", {"max": 5, "type": "melee", "mod": [120, 25], "hits": 3, "sp": [28, 2], "range": 7, "need_shield": True, "split": 3, "delay": 1.3},
  "Der Schild prallt dreimal ab (je 145–245%).", "The shield bounces three times (145–245% each).", "shield")
S("paladin", "pa_resolve", "Unbeugsam", "Unbending", {"max": 5, "type": "passive", "passive": {"hp_pct": [0, 3], "hpregen": [0, 3]}},
  "Max. HP +3% und HP-Regeneration +3 pro Stufe.", "Max HP +3% and HP regeneration +3 per level.", "heart")

# ============================================================ Funkenwirker (Resonanz)
S("mage", "mg_ember", "Glimmfunke", "Glimmer Spark", {"max": 10, "type": "magic", "element": 3, "mod": [100, 20], "sp": [10, 2], "cast": [0.4, 0.06], "delay": [0.6, 0.05], "range": 9},
  "Feuerfunke (120–300%, Feuer).", "Spark of fire (120–300%, fire).", "flame")
S("mage", "mg_frost", "Reifsplitter", "Rime Shard", {"max": 10, "type": "magic", "element": 1, "mod": [80, 15], "sp": [13, 2], "cast": [0.5, 0.05], "delay": [0.7, 0.05], "range": 9, "status": "freeze", "chance": [4, 2]},
  "Eissplitter (95–230%, Wasser), friert mit 6–24% ein.", "Ice shard (95–230%, water), freezes with 6–24% chance.", "ice")
S("mage", "mg_gale", "Windnadel", "Gale Needle", {"max": 10, "type": "magic", "element": 4, "mod": [50, 10], "hits": 2, "sp": [11, 2], "cast": [0.2, 0.02], "delay": [0.5, 0.03], "range": 9},
  "Zwei schnelle Windnadeln (je 60–150%, Wind).", "Two quick wind needles (60–150% each, wind).", "lightning")
S("mage", "mg_pebble", "Kieselschlag", "Pebble Strike", {"max": 10, "type": "magic", "element": 2, "mod": [110, 18], "sp": [13, 2], "cast": [0.6, 0.06], "delay": [0.7, 0.05], "range": 9, "status": "stun", "chance": [2, 1]},
  "Steinschlag (128–290%, Erde), betäubt mit 3–12%.", "Stone strike (128–290%, earth), stuns with 3–12% chance.", "rocks")
S("mage", "mg_release", "Entladung", "Discharge", {"max": 5, "type": "magic", "element": 8, "mod": [150, 40], "sp": [32, 5], "cast": [0.5, 0.1], "delay": 1.0, "range": 9, "charge_use": 60, "charge_need": 1, "req": {"mg_ember": 3}},
  "Entlädt alle Resonanz in einem Geiststrahl (190–350%, +60% je Resonanz).", "Releases all resonance as a ghost beam (190–350%, +60% per resonance).", "ghost")
S("mage", "mg_rain", "Funkenregen", "Spark Rain", {"max": 10, "type": "magic_aoe", "element": 0, "mod": [60, 10], "hits": 2, "sp": [32, 3], "radius": 2, "cast": [1.2, 0.1], "delay": 1.0, "range": 9, "req": {"mg_gale": 3}},
  "Funken regnen auf ein Gebiet (2 × 70–160%).", "Sparks rain down on an area (2 × 70–160%).", "rain")
S("mage", "mg_spregen", "Stille Quelle", "Still Spring", {"max": 10, "type": "passive", "passive": {"spregen": [0, 3]}},
  "SP-Regeneration +3 pro Stufe.", "SP regeneration +3 per level.", "drop_blue")
S("mage", "mg_memory", "Funkengedächtnis", "Spark Memory", {"max": 10, "type": "passive", "passive": {"cast_red": [0, 3]}},
  "Zauberzeit −3% pro Stufe.", "Cast time −3% per level.", "book")

# ============================================================ Sternenrufer
S("wizard", "wz_starfire", "Sternenfeuer", "Starfire", {"max": 10, "type": "magic_aoe", "element": 3, "mod": [90, 15], "hits": 3, "sp": [40, 3], "radius": 2, "cast": [2.2, 0.15], "delay": 1.5, "range": 9},
  "Brennende Sterne auf ein Gebiet (3 × 105–240%, Feuer).", "Burning stars on an area (3 × 105–240%, fire).", "meteor")
S("wizard", "wz_whirl", "Eiswirbel", "Frost Whirl", {"max": 10, "type": "magic_aoe", "element": 1, "mod": [60, 10], "hits": 4, "sp": [45, 3], "radius": 3, "cast": [3.0, 0.15], "delay": 1.8, "range": 9, "status": "freeze", "chance": [10, 3]},
  "Eissturm (4 × 70–160%, Wasser), friert mit 13–40% ein.", "Ice storm (4 × 70–160%, water), freezes with 13–40% chance.", "ice")
S("wizard", "wz_orb", "Kugelblitz", "Ball Lightning", {"max": 10, "type": "magic", "element": 4, "mod": [90, 15], "hits_lv2": True, "sp": [20, 2], "cast": [0.8, 0.1], "delay": 0.8, "range": 9},
  "Kugelblitz mit 1–6 Treffern (je 105–240%, Wind).", "Ball lightning with 1–6 hits (105–240% each, wind).", "lightning")
S("wizard", "wz_rift", "Erdbruch", "Earth Rift", {"max": 10, "type": "magic_aoe", "element": 2, "mod": [100, 20], "hits": 2, "sp": [30, 2], "radius": 2, "cast": [1.6, 0.1], "delay": 1.2, "range": 9, "status": "stun", "chance": [5, 2]},
  "Der Boden bricht auf (2 × 120–300%, Erde), betäubt mit 7–25%.", "The ground splits (2 × 120–300%, earth), stuns with 7–25% chance.", "rocks")
S("wizard", "wz_comet", "Komet", "Comet", {"max": 5, "type": "magic_aoe", "element": 0, "mod": [300, 60], "sp": [70, 5], "radius": 3, "cast": [4.0, 0.0], "delay": 2.0, "range": 9, "charge_use": 40, "req": {"wz_starfire": 5}},
  "Ein Komet schlägt ein (360–600%). Entlädt Resonanz: +40% je Resonanz.", "A comet strikes (360–600%). Releases resonance: +40% each.", "meteor")
S("wizard", "wz_focus", "Sternenfokus", "Star Focus", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [30, 6], "buff": {"matk_pct": [0, 3]}},
  "MATK +3% pro Stufe für 36–60 s.", "MATK +3% per level for 36–60 s.", "star")
S("wizard", "wz_lore", "Sternenkunde", "Star Lore", {"max": 10, "type": "passive", "passive": {"matk_pct": [0, 1]}},
  "MATK +1% pro Stufe.", "MATK +1% per level.", "book")

# ============================================================ Runengelehrter
S("sage", "sa_flamerune", "Glutrune", "Ember Rune", {"max": 5, "type": "buff", "sp": [30, 0], "dur": [60, 30], "buff": {"welem": 3, "atk": [0, 2]}},
  "Waffe wird feurig (Feuer), ATK +2 pro Stufe, 90–210 s.", "Weapon turns fiery (fire), ATK +2 per level, 90–210 s.", "flame")
S("sage", "sa_frostrune", "Frostrune", "Frost Rune", {"max": 5, "type": "buff", "sp": [30, 0], "dur": [60, 30], "buff": {"welem": 1, "atk": [0, 2]}},
  "Waffe wird eisig (Wasser), ATK +2 pro Stufe, 90–210 s.", "Weapon turns icy (water), ATK +2 per level, 90–210 s.", "ice")
S("sage", "sa_stormrune", "Sturmrune", "Storm Rune", {"max": 5, "type": "buff", "sp": [30, 0], "dur": [60, 30], "buff": {"welem": 4, "atk": [0, 2]}},
  "Waffe wird stürmisch (Wind), ATK +2 pro Stufe, 90–210 s.", "Weapon turns stormy (wind), ATK +2 per level, 90–210 s.", "lightning")
S("sage", "sa_rockrune", "Felsrune", "Rock Rune", {"max": 5, "type": "buff", "sp": [30, 0], "dur": [60, 30], "buff": {"welem": 2, "atk": [0, 2]}},
  "Waffe wird steinern (Erde), ATK +2 pro Stufe, 90–210 s.", "Weapon turns stony (earth), ATK +2 per level, 90–210 s.", "rocks")
S("sage", "sa_tome", "Buchkunde", "Tome Lore", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "cast_red": [0, 1], "weapon": ["book"]}},
  "+3 ATK und Zauberzeit −1% pro Stufe mit Büchern.", "+3 ATK and cast time −1% per level with books.", "book")
S("sage", "sa_counter", "Gegenrune", "Counter Rune", {"max": 5, "type": "buff", "sp": [25, 2], "dur": [30, 6], "buff": {"mdef": [0, 4], "rng_res": [0, 4]}},
  "MDEF +4 und −4% Fernschaden pro Stufe für 36–60 s.", "MDEF +4 and −4% ranged damage per level for 36–60 s.", "shield")
S("sage", "sa_circle", "Runenkreis", "Rune Circle", {"max": 10, "type": "magic_aoe", "element": 8, "mod": [70, 14], "hits": 2, "sp": [25, 2], "radius": 2, "cast": [1.4, 0.1], "delay": 1.2, "range": 8},
  "Leuchtender Runenkreis (2 × 84–210%, Geist).", "Glowing rune circle (2 × 84–210%, ghost).", "ring")
S("sage", "sa_dart", "Runenpfeil", "Rune Dart", {"max": 10, "type": "magic", "element": 0, "mod": [55, 10], "hits": 3, "sp": [12, 1], "cast": [0.3, 0.02], "delay": 0.7, "range": 9},
  "Drei schnelle Runenpfeile (je 65–155%).", "Three quick rune darts (65–155% each).", "arrows")

# ============================================================ Novarufer
S("highwizard", "hw_nova", "Supernova", "Supernova", {"max": 5, "type": "magic_aoe", "element": 0, "mod": [400, 80], "sp": [90, 6], "radius": 3, "cast": [5.0, 0.0], "delay": 2.5, "range": 9, "charge_use": 50},
  "Ein Stern birst (480–800%). Entlädt Resonanz: +50% je Resonanz.", "A star bursts (480–800%). Releases resonance: +50% each.", "sun")
S("highwizard", "hw_chain", "Sternenkette", "Star Chain", {"max": 10, "type": "magic", "element": 4, "mod": [70, 15], "hits": 5, "sp": [35, 3], "cast": [1.2, 0.1], "delay": 1.0, "range": 9},
  "Fünf verkettete Blitze (je 85–220%, Wind).", "Five chained lightning bolts (85–220% each, wind).", "lightning")
S("highwizard", "hw_timewarp", "Zeitfaden", "Time Thread", {"max": 5, "type": "buff", "sp": [40, 2], "dur": [30, 6], "buff": {"cast_red": [0, 8]}},
  "Zauberzeit −8% pro Stufe für 36–60 s.", "Cast time −8% per level for 36–60 s.", "star")
S("highwizard", "hw_well", "Astralquelle", "Astral Well", {"max": 5, "type": "passive", "passive": {"sp_pct": [0, 2], "spregen": [0, 2]}},
  "Max. SP +2% und SP-Regeneration +2 pro Stufe.", "Max SP +2% and SP regeneration +2 per level.", "drop_blue")
S("highwizard", "hw_echo", "Echozauber", "Echo Spell", {"max": 5, "type": "passive", "passive": {"doublecast": [10, 6]}},
  "Einzelzauber werden mit 16–40% Chance ein zweites Mal gewirkt.", "Single-target spells are cast a second time with 16–40% chance.", "star")

# ============================================================ Runenweiser
S("professor", "pf_chain", "Runenkette", "Rune Chain", {"max": 5, "type": "passive", "passive": {"doublecast": [15, 5]}},
  "Einzelzauber werden mit 20–40% Chance ein zweites Mal gewirkt.", "Single-target spells are cast a second time with 20–40% chance.", "ring")
S("professor", "pf_break", "Bannbruch", "Ward Break", {"max": 10, "type": "magic", "element": 8, "mod": [200, 40], "sp": [30, 2], "cast": [1.0, 0.05], "delay": 1.0, "range": 9, "status": "curse", "chance": [10, 5]},
  "Bricht Schutzzauber (240–600%, Geist), verflucht mit 15–60%.", "Breaks protective wards (240–600%, ghost), curses with 15–60% chance.", "ghost")
S("professor", "pf_soul", "Seelenzapfen", "Soul Tap", {"max": 5, "type": "magic", "element": 8, "mod": [150, 30], "hits": 2, "sp": [25, 2], "cast": [0.8, 0.0], "delay": 1.0, "range": 9, "charge_gain": 2},
  "Zapft das Ziel an (2 × 180–300%, Geist) und sammelt 2 Resonanz.", "Taps the target (2 × 180–300%, ghost) and gathers 2 resonance.", "ghost")
S("professor", "pf_ward", "Runenwall", "Rune Ward", {"max": 5, "type": "buff", "sp": [35, 2], "dur": [30, 6], "buff": {"rng_res": [0, 8], "mdef": [0, 5]}},
  "−8% Fernschaden und MDEF +5 pro Stufe für 36–60 s.", "−8% ranged damage and MDEF +5 per level for 36–60 s.", "shield")
S("professor", "pf_mind", "Gelehrtengeist", "Scholar's Mind", {"max": 10, "type": "passive", "passive": {"matk_pct": [0, 2]}},
  "MATK +2% pro Stufe.", "MATK +2% per level.", "book")

# ============================================================ Späher (Fokus)
S("archer", "ar_eye", "Adlerblick", "Eagle Sight", {"max": 5, "type": "passive", "passive": {"range": [0, 1], "hit": [0, 2], "weapon": ["bow"]}},
  "Reichweite +1 und Treffer +2 pro Stufe mit Bogen.", "Range +1 and hit +2 per level with a bow.", "eye")
S("archer", "ar_steady", "Ruhige Hand", "Steady Hand", {"max": 10, "type": "passive", "passive": {"dex": [0, 1], "crit": [0, 0.5]}},
  "DEX +1 und Kritisch +0,5 pro Stufe.", "DEX +1 and crit +0.5 per level.", "hand")
S("archer", "ar_bowlore", "Bogenkunde", "Bow Lore", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["bow"]}},
  "+3 ATK pro Stufe mit Bögen.", "+3 ATK per level with bows.", "arrows")
S("archer", "ar_needle", "Nadelschuss", "Needle Shot", {"max": 10, "type": "ranged", "mod": [150, 20], "sp": [9, 1], "crit_bonus": 10, "charge_use": 30, "need": ["bow"], "delay": 0.6},
  "Präziser Schuss (170–350%, +10 Kritisch). Entlädt Fokus: +30% je Fokus.", "Precise shot (170–350%, +10 crit). Releases focus: +30% each.", "arrow")
S("archer", "ar_fan", "Fächerschuss", "Fan Shot", {"max": 10, "type": "aoe_target", "ranged": True, "mod": [70, 12], "sp": [15, 1], "radius": 1, "need": ["bow"], "req": {"ar_needle": 3}, "delay": 0.9},
  "Pfeilfächer auf ein Gebiet (82–190%).", "Fan of arrows on an area (82–190%).", "arrows")
S("archer", "ar_mark", "Zielmarke", "Target Mark", {"max": 5, "type": "special", "sp": [10, 1], "mark": [8, 3], "mark_dur": 15, "charge_gain": 2, "range": 12},
  "Markiert ein Ziel 15 s: es erleidet 11–23% mehr Schaden. Sammelt 2 Fokus.", "Marks a target for 15 s: it takes 11–23% more damage. Gathers 2 focus.", "eye")
S("archer", "ar_retreat", "Rückzugsschuss", "Parting Shot", {"max": 5, "type": "ranged", "mod": [120, 15], "sp": [10, 1], "push": True, "need": ["bow"], "req": {"ar_needle": 1}, "delay": 0.7},
  "Schuss, der das Ziel zurückwirft (135–195%).", "Shot that knocks the target back (135–195%).", "arrow")

# ============================================================ Falkner
S("hunter", "hu_falcon", "Falkenbund", "Falcon Bond", {"max": 5, "type": "passive", "passive": {"falcon_chance": [2, 2]}},
  "Dein Falke greift bei Bogentreffern mit 4–12% Chance (+LUK/5) mit an.", "Your falcon joins bow hits with 4–12% chance (+LUK/5).", "hawk")
S("hunter", "hu_talons", "Krallenschärfe", "Sharp Talons", {"max": 10, "type": "passive", "passive": {"falcon_atk": [0, 8]}, "req": {"hu_falcon": 1}},
  "Falkenschaden +8 pro Stufe.", "Falcon damage +8 per level.", "hawk")
S("hunter", "hu_dive", "Sturzflug", "Stoop Dive", {"max": 5, "type": "magic", "falcon": True, "falcon_mult": [1.0, 0.4], "sp": [18, 2], "delay": 1.0, "range": 12, "req": {"hu_falcon": 3}},
  "Der Falke stößt herab (140–300% Falkenschaden), trifft immer.", "The falcon dives down (140–300% falcon damage), never misses.", "hawk")
S("hunter", "hu_rootsnare", "Wurzelfalle", "Root Snare", {"max": 5, "type": "magic_aoe", "trap": True, "trap_mult": 0.2, "sp": [12, 0], "radius": 1, "status": "freeze", "chance": [40, 10], "range": 4, "delay": 1.0},
  "Wurzeln halten Gegner fest (50–90%) bei geringem Schaden.", "Roots hold enemies in place (50–90%) with little damage.", "trap")
S("hunter", "hu_embertrap", "Glutfalle", "Ember Trap", {"max": 5, "type": "magic_aoe", "trap": True, "element": 3, "sp": [16, 3], "radius": 2, "range": 4, "delay": 1.5, "req": {"hu_rootsnare": 1}},
  "Explodierende Falle (Feuer), Schaden nach DEX und INT.", "Exploding trap (fire), damage by DEX and INT.", "trap")
S("hunter", "hu_beast", "Wildkunde", "Wild Lore", {"max": 10, "type": "passive", "passive": {"post_race": {"races": ["tier", "insekt"], "val": [0, 4]}}},
  "+4 Schaden pro Stufe gegen Tiere und Insekten.", "+4 damage per level against brutes and insects.", "paw")
S("hunter", "hu_hawkeye", "Falkenauge", "Hawk Eye", {"max": 5, "type": "buff", "sp": [20, 2], "dur": [40, 8], "buff": {"hit": [0, 3], "crit": [0, 1]}},
  "Treffer +3 und Kritisch +1 pro Stufe für 48–80 s.", "Hit +3 and crit +1 per level for 48–80 s.", "eye")

# ============================================================ Liedweber
S("bard", "ba_strings", "Saitenspiel", "String Play", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["instrument"]}},
  "+3 ATK pro Stufe mit Instrumenten.", "+3 ATK per level with instruments.", "wave")
S("bard", "ba_wave", "Klangwelle", "Sound Wave", {"max": 10, "type": "ranged", "mod": [130, 18], "sp": [10, 1], "range": 7, "need": ["instrument"], "delay": 0.7},
  "Klangwelle auf ein Ziel bis 7 Felder (148–310%).", "Sound wave at a target up to 7 cells (148–310%).", "wave")
S("bard", "ba_vigor", "Lied der Ausdauer", "Song of Vigor", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"hp_pct": [0, 3], "hpregen": [0, 2]}},
  "Max. HP +3% und HP-Regeneration +2 pro Stufe für 72–120 s.", "Max HP +3% and HP regeneration +2 per level for 72–120 s.", "heart")
S("bard", "ba_wind", "Lied des Windes", "Song of the Wind", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"aspd": [0, 2], "move": [0, 3]}},
  "Angriffstempo +2% und Lauftempo +3% pro Stufe für 72–120 s.", "Attack speed +2% and move speed +3% per level for 72–120 s.", "wing")
S("bard", "ba_clarity", "Lied der Klarheit", "Song of Clarity", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"cast_red": [0, 3], "spregen": [0, 1]}},
  "Zauberzeit −3% und SP-Regeneration +1 pro Stufe für 72–120 s.", "Cast time −3% and SP regeneration +1 per level for 72–120 s.", "book")
S("bard", "ba_discord", "Missklang", "Discord", {"max": 10, "type": "aoe_self", "mod": [80, 15], "hits": 2, "sp": [20, 2], "radius": 2, "need": ["instrument"], "split": 2, "delay": 1.0},
  "Schrille Töne um dich (2 × 95–230%).", "Shrill tones around you (2 × 95–230%).", "wave")
S("bard", "ba_lullaby", "Schlummerweise", "Slumber Tune", {"max": 5, "type": "aoe_self", "mod": [30, 0], "sp": [20, 2], "radius": 2, "status": "sleep", "chance": [20, 6], "delay": 1.0},
  "Leise Melodie: schläfert Gegner um dich ein (26–50%).", "Soft melody: puts enemies around you to sleep (26–50%).", "wave")

# ============================================================ Schleiertänzer
S("dancer", "da_veils", "Schleierkunst", "Veil Craft", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["whip"]}},
  "+3 ATK pro Stufe mit Peitschen.", "+3 ATK per level with whips.", "wave")
S("dancer", "da_lash", "Peitschenschnalzer", "Whip Crack", {"max": 10, "type": "melee", "mod": [140, 18], "sp": [10, 1], "range": 4, "need": ["whip"], "delay": 0.7},
  "Peitschenhieb bis 4 Felder (158–320%).", "Whip strike up to 4 cells (158–320%).", "wave")
S("dancer", "da_grace", "Schleier der Anmut", "Veil of Grace", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"flee": [0, 3], "pdodge": [0, 1]}},
  "FLEE +3 und perfektes Ausweichen +1 pro Stufe für 72–120 s.", "FLEE +3 and perfect dodge +1 per level for 72–120 s.", "wing")
S("dancer", "da_fortune", "Glücksschleier", "Veil of Fortune", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"crit": [0, 2], "luk": [0, 1]}},
  "Kritisch +2 und LUK +1 pro Stufe für 72–120 s.", "Crit +2 and LUK +1 per level for 72–120 s.", "star")
S("dancer", "da_ember", "Glutschleier", "Veil of Embers", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"atk": [0, 4]}},
  "ATK +4 pro Stufe für 72–120 s.", "ATK +4 per level for 72–120 s.", "flame")
S("dancer", "da_whirl", "Wirbeltanz", "Whirl Dance", {"max": 10, "type": "aoe_self", "mod": [50, 10], "hits": 3, "sp": [20, 2], "radius": 1, "split": 3, "delay": 1.0},
  "Drehung mit drei Treffern um dich (je 60–150%).", "A spin with three hits around you (60–150% each).", "arc")
S("dancer", "da_daze", "Taumelblick", "Dazing Gaze", {"max": 5, "type": "melee", "mod": [50, 0], "sp": [15, 1], "range": 5, "status": "blind", "chance": [20, 6], "delay": 0.8},
  "Ein Blick, der blendet (26–50%).", "A gaze that blinds (26–50%).", "eye")

# ============================================================ Gaukler
S("clown", "cl_dice", "Schicksalswürfel", "Dice of Fate", {"max": 5, "type": "special", "dice": True, "sp": [40, 0], "range": 9, "delay": 1.5},
  "Wirft einen Würfel auf das Ziel: von hohem Schaden über Schlaf bis zum Pech für dich.", "Rolls a die at the target: anything from heavy damage to sleep to bad luck for you.", "star")
S("clown", "cl_knives", "Messerregen", "Knife Rain", {"max": 10, "type": "aoe_target", "ranged": True, "mod": [60, 15], "hits": 4, "sp": [30, 2], "radius": 1, "range": 9, "delay": 1.2},
  "Wurfmesser auf ein Gebiet (4 × 75–210%).", "Throwing knives on an area (4 × 75–210%).", "arrows")
S("clown", "cl_heroes", "Echo der Helden", "Echo of Heroes", {"max": 5, "type": "buff", "sp": [40, 2], "dur": [60, 12], "buff": {"atk": [0, 3], "matk_pct": [0, 2]}},
  "ATK +3 und MATK +2% pro Stufe für 72–120 s.", "ATK +3 and MATK +2% per level for 72–120 s.", "wave")
S("clown", "cl_juggle", "Jonglage", "Juggling", {"max": 5, "type": "passive", "passive": {"aspd": [0, 2], "dex": [0, 1]}},
  "Angriffstempo +2% und DEX +1 pro Stufe.", "Attack speed +2% and DEX +1 per level.", "star")
S("clown", "cl_brave", "Lied der Tapferen", "Song of the Brave", {"max": 5, "type": "buff", "sp": [35, 2], "dur": [60, 12], "buff": {"def": [0, 3], "mdef": [0, 2]}},
  "DEF +3 und MDEF +2 pro Stufe für 72–120 s.", "DEF +3 and MDEF +2 per level for 72–120 s.", "shield")

# ============================================================ Mondtänzer
S("gypsy", "gy_moonveil", "Mondschleier", "Moon Veil", {"max": 5, "type": "buff", "sp": [40, 2], "dur": [60, 12], "buff": {"flee": [0, 4], "matk_pct": [0, 3]}},
  "FLEE +4 und MATK +3% pro Stufe für 72–120 s.", "FLEE +4 and MATK +3% per level for 72–120 s.", "sun")
S("gypsy", "gy_charm", "Bezauberung", "Enchantment", {"max": 5, "type": "magic", "mod": [40, 0], "sp": [25, 2], "range": 8, "status": "sleep", "chance": [30, 8], "cast": [0.6, 0.0], "delay": 1.0},
  "Ein Blick, der einschläfert (38–70%).", "A gaze that puts to sleep (38–70%).", "eye")
S("gypsy", "gy_crescent", "Sichelmondtanz", "Crescent Dance", {"max": 10, "type": "aoe_self", "mod": [70, 15], "hits": 3, "sp": [30, 2], "radius": 2, "split": 3, "delay": 1.2},
  "Mondsicheltanz mit drei Treffern um dich (je 85–220%).", "Crescent dance with three hits around you (85–220% each).", "arc")
S("gypsy", "gy_blessing", "Mondsegen", "Moon Blessing", {"max": 5, "type": "heal", "target": "self", "sp": [30, 3], "heal_mult": [0.8, 0.2]},
  "Mondlicht heilt dich (100–180% einer Heilung).", "Moonlight heals you (100–180% of a heal).", "heart")
S("gypsy", "gy_lunar", "Mondlicht", "Moonlight", {"max": 5, "type": "passive", "passive": {"spregen": [0, 2], "cast_red": [0, 2]}},
  "SP-Regeneration +2 und Zauberzeit −2% pro Stufe.", "SP regeneration +2 and cast time −2% per level.", "sun")

# ============================================================ Fernauge
S("sniper", "sn_farshot", "Weitschuss", "Far Shot", {"max": 10, "type": "ranged", "mod": [250, 35], "sp": [24, 2], "crit_bonus": 20, "pierce": True, "charge_use": 35, "need": ["bow"], "delay": 1.0},
  "Schuss aus größter Ferne (285–600%), durchschlägt Rüstung, +20 Kritisch. Entlädt Fokus: +35% je Fokus.", "Shot from the farthest distance (285–600%), pierces armor, +20 crit. Releases focus: +35% each.", "arrow")
S("sniper", "sn_storm", "Falkensturm", "Falcon Storm", {"max": 5, "type": "magic", "falcon": True, "falcon_mult": [2.0, 0.6], "sp": [35, 3], "delay": 1.5, "range": 12},
  "Der Falke stößt mehrfach herab (260–500% Falkenschaden).", "The falcon dives again and again (260–500% falcon damage).", "hawk")
S("sniper", "sn_sight", "Scharfblick", "Keen Sight", {"max": 10, "type": "passive", "passive": {"crit": [0, 1], "hit": [0, 3], "mastery": [0, 2], "weapon": ["bow"]}},
  "Kritisch +1, Treffer +3 und ATK +2 pro Stufe mit Bogen.", "Crit +1, hit +3 and ATK +2 per level with a bow.", "eye")
S("sniper", "sn_wind", "Windläufer", "Windrunner", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"move": [0, 5], "flee": [0, 2]}},
  "Lauftempo +5% und FLEE +2 pro Stufe für 72–120 s.", "Move speed +5% and FLEE +2 per level for 72–120 s.", "wing")
S("sniper", "sn_volley", "Pfeilhagel", "Arrow Hail", {"max": 10, "type": "aoe_target", "ranged": True, "mod": [90, 18], "hits": 3, "sp": [35, 2], "radius": 2, "need": ["bow"], "delay": 1.3},
  "Hagel aus Pfeilen auf ein Gebiet (3 × 108–270%).", "A hail of arrows on an area (3 × 108–270%).", "rain")

# ============================================================ Kerzenträger (Andacht)
S("acolyte", "ac_heal", "Kerzenschein", "Candlelight", {"max": 10, "type": "heal", "sp": [10, 3]},
  "Heilt dich oder ein Ziel; schadet Untoten (Heilig). Sammelt 1 Andacht.", "Heals you or a target; hurts the undead (holy). Gathers 1 devotion.", "heart")
S("acolyte", "ac_warmth", "Kerzenwärme", "Candle Warmth", {"max": 10, "type": "buff", "sp": [16, 2], "dur": [120, 12], "buff": {"hpregen": [0, 2], "spregen": [0, 1], "def": [0, 1]}},
  "HP-Regeneration +2, SP-Regeneration +1 und DEF +1 pro Stufe für 132–240 s.", "HP regeneration +2, SP regeneration +1 and DEF +1 per level for 132–240 s.", "flame_gold")
S("acolyte", "ac_swift", "Flinkes Licht", "Swift Light", {"max": 10, "type": "buff", "sp": [16, 2], "dur": [120, 12], "buff": {"move": [0, 3], "flee": [0, 2]}},
  "Lauftempo +3% und FLEE +2 pro Stufe für 132–240 s.", "Move speed +3% and FLEE +2 per level for 132–240 s.", "wing")
S("acolyte", "ac_purge", "Läuterung", "Purge", {"max": 10, "type": "magic", "element": 6, "mod": [110, 20], "sp": [12, 2], "cast": [0.6, 0.04], "delay": 0.8, "range": 9, "evil_bonus": 50, "charge_use": 30, "req": {"ac_heal": 2}},
  "Heiliger Strahl (130–310%, +50% gegen Untote und Dämonen). Entlädt Andacht: +30% je Andacht.", "Holy beam (130–310%, +50% against undead and demons). Releases devotion: +30% each.", "sun")
S("acolyte", "ac_ward", "Lichtbann", "Light Ward", {"max": 10, "type": "passive", "passive": {"post_race": {"races": ["untot", "daemon"], "val": [0, 3]}, "def_race": {"races": ["untot", "daemon"], "val": [0, 3]}}},
  "Gegen Untote und Dämonen: +3 Schaden und −3 erlittener Schaden pro Stufe.", "Against undead and demons: +3 damage and −3 damage taken per level.", "cross")
S("acolyte", "ac_beacon", "Leuchtfeuer", "Beacon", {"max": 10, "type": "magic_aoe", "element": 6, "mod": [80, 12], "sp": [25, 2], "radius": 2, "cast": [1.0, 0.05], "delay": 1.0, "range": 8, "evil_bonus": 50, "req": {"ac_purge": 3}},
  "Lichtsäule auf ein Gebiet (92–200%, Heilig).", "Pillar of light on an area (92–200%, holy).", "sun")
S("acolyte", "ac_cleanse", "Reinigung", "Cleanse", {"max": 1, "type": "heal", "target": "self", "sp": [12, 0], "cure": True, "heal_fixed": 0, "req": {"ac_heal": 1}},
  "Entfernt Gift, Blindheit, Stille, Fluch, Betäubung und Frost.", "Removes poison, blindness, silence, curse, stun and frost.", "drop_green")

# ============================================================ Lichtgeweihter
S("priest", "pr_sanctuary", "Lichtquelle", "Wellspring of Light", {"max": 10, "type": "buff", "sp": [30, 2], "dur": [15, 0], "buff": {"regen": [0, 8]}},
  "Eine Quelle aus Licht heilt dich 15 s lang jede Sekunde um 8 HP pro Stufe.", "A spring of light heals you by 8 HP per level every second for 15 s.", "drop_gold")
S("priest", "pr_shield", "Lichtschild", "Light Shield", {"max": 5, "type": "buff", "sp": [30, 3], "dur": [30, 0], "buff": {"barrier": [8, 3]}},
  "Schild, der 11–23% der max. HP an Schaden schluckt.", "Shield absorbing 11–23% of max HP in damage.", "shield")
S("priest", "pr_verdict", "Richtspruch", "Verdict", {"max": 10, "type": "magic_aoe", "element": 6, "mod": [140, 25], "sp": [35, 2], "radius": 2, "cast": [1.5, 0.05], "delay": 1.3, "range": 9, "evil_bonus": 50, "charge_use": 25},
  "Heiliges Urteil auf ein Gebiet (165–390%). Entlädt Andacht: +25% je Andacht.", "Holy judgment on an area (165–390%). Releases devotion: +25% each.", "sun")
S("priest", "pr_renewal", "Erneuerung", "Renewal", {"max": 5, "type": "heal", "sp": [30, 4], "heal_mult": [1.4, 0.3]},
  "Kräftige Heilung (170–290% einer Heilung).", "Strong heal (170–290% of a heal).", "heart")
S("priest", "pr_mace", "Kolbenweihe", "Mace Consecration", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "hit": [0, 1], "weapon": ["mace"]}},
  "+3 ATK und +1 Treffer pro Stufe mit Streitkolben.", "+3 ATK and +1 hit per level with maces.", "hammer")
S("priest", "pr_glow", "Heiliger Glanz", "Holy Glow", {"max": 5, "type": "buff", "sp": [25, 2], "dur": [60, 24], "buff": {"welem": 6, "matk_pct": [0, 2]}},
  "Waffe wird heilig (Heilig), MATK +2% pro Stufe, 84–180 s.", "Weapon becomes holy (holy), MATK +2% per level, 84–180 s.", "sun")
S("priest", "pr_circle", "Schutzkreis", "Circle of Warding", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [60, 12], "buff": {"def": [0, 3], "mdef": [0, 3]}},
  "DEF +3 und MDEF +3 pro Stufe für 72–120 s.", "DEF +3 and MDEF +3 per level for 72–120 s.", "ring")

# ============================================================ Strahlenhüter
S("highpriest", "hp_radiance", "Strahlenkranz", "Radiant Wreath", {"max": 5, "type": "buff", "sp": [60, 4], "dur": [30, 6], "buff": {"def": [0, 6], "mdef": [0, 6]}},
  "DEF +6 und MDEF +6 pro Stufe für 36–60 s.", "DEF +6 and MDEF +6 per level for 36–60 s.", "sun")
S("highpriest", "hp_judgment", "Sonnengericht", "Sun Judgment", {"max": 10, "type": "magic", "element": 6, "mod": [280, 50], "sp": [40, 3], "cast": [1.2, 0.0], "delay": 1.2, "range": 9, "evil_bonus": 50, "charge_use": 35},
  "Gleißendes Gericht (330–780%, Heilig). Entlädt Andacht: +35% je Andacht.", "Blazing judgment (330–780%, holy). Releases devotion: +35% each.", "sun")
S("highpriest", "hp_grace", "Gnadenstrom", "Stream of Grace", {"max": 5, "type": "heal", "sp": [45, 5], "heal_mult": [2.4, 0.4]},
  "Starke Heilung (280–440% einer Heilung).", "Powerful heal (280–440% of a heal).", "heart")
S("highpriest", "hp_halo", "Heiligenschein", "Halo", {"max": 5, "type": "passive", "passive": {"sp_pct": [0, 3], "spregen": [0, 2]}},
  "Max. SP +3% und SP-Regeneration +2 pro Stufe.", "Max SP +3% and SP regeneration +2 per level.", "ring")
S("highpriest", "hp_dawnray", "Morgenstrahl", "Dawn Ray", {"max": 10, "type": "magic_aoe", "element": 6, "mod": [180, 35], "sp": [55, 3], "radius": 3, "cast": [2.5, 0.0], "delay": 1.6, "range": 9, "evil_bonus": 50},
  "Ein Strahl der Morgensonne (215–530%, Heilig, großes Gebiet).", "A ray of morning sun (215–530%, holy, large area).", "sun")

# ============================================================ Geistfaust (Atem)
S("monk", "mo_breath", "Tiefer Atem", "Deep Breath", {"max": 5, "type": "special", "sp": [8, 0], "charge_gain": 1, "charge_cap_lv": True, "heal_pct": 2, "delay": 0.6},
  "Sammelt 1 Atem (höchstens so viele wie die Stufe) und heilt 2% HP. Jeder Atem: ATK +3.", "Gathers 1 breath (up to the skill level) and heals 2% HP. Each breath: ATK +3.", "sun_blue")
S("monk", "mo_fist", "Eisenfaust", "Iron Fist", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["knuckle", "fist"]}},
  "+3 ATK pro Stufe mit Schlagringen oder bloßen Fäusten.", "+3 ATK per level with knuckles or bare fists.", "fist")
S("monk", "mo_flurry", "Wirbelfäuste", "Whirling Fists", {"max": 10, "type": "passive", "passive": {"proc": {"chance": [18, 1], "hits": 3, "mod": [80, 15], "weapon": ["knuckle", "fist", "mace"], "label": "Wirbelfäuste!"}}},
  "Grundangriffe werden mit 19–28% Chance zu drei Schlägen (je 95–230%).", "Normal attacks become three blows with 19–28% chance (95–230% each).", "fist")
S("monk", "mo_push", "Atemstoß", "Breath Push", {"max": 10, "type": "melee", "mod": [200, 35], "sp": [12, 1], "spheres": 1, "pierce": True, "req": {"mo_breath": 1}, "delay": 0.8},
  "Stoß, der jede Rüstung durchdringt (235–550%). Verbraucht 1 Atem.", "A push that pierces any armor (235–550%). Uses 1 breath.", "hand")
S("monk", "mo_spiritwave", "Geistwelle", "Spirit Wave", {"max": 5, "type": "melee", "mod": [100, 20], "range": 7, "sp": [15, 1], "charge_use": 80, "charge_need": 1, "req": {"mo_breath": 2}, "delay": 1.0},
  "Schleudert allen Atem auf ein Ziel bis 7 Felder (120–200%, +80% je Atem).", "Hurls all breath at a target up to 7 cells (120–200%, +80% per breath).", "sun_blue")
S("monk", "mo_calm", "Innere Ruhe", "Inner Calm", {"max": 5, "type": "buff", "sp": [20, 2], "dur": [30, 6], "buff": {"def": [0, 5], "flee": [0, 2], "spregen": [0, 1]}},
  "DEF +5, FLEE +2 und SP-Regeneration +1 pro Stufe für 36–60 s.", "DEF +5, FLEE +2 and SP regeneration +1 per level for 36–60 s.", "ring")
S("monk", "mo_windstep", "Windschritt", "Wind Step", {"max": 10, "type": "passive", "passive": {"flee": [0, 2]}},
  "FLEE +2 pro Stufe.", "FLEE +2 per level.", "boot")

# ============================================================ Donnerfaust
S("champion", "ch_stormbreath", "Sturmatem", "Storm Breath", {"max": 1, "type": "special", "sp": [20, 0], "charge_fill": True, "delay": 1.0},
  "Füllt allen Atem auf einen Schlag.", "Fills all breath at once.", "sun_blue")
S("champion", "ch_thunder", "Donnerschlag", "Thunderclap", {"max": 10, "type": "melee", "mod": [450, 80], "sp": [30, 2], "spheres": 2, "hp_cost_pct": 8, "pierce": True, "element": 4, "delay": 1.4},
  "Verheerender Schlag (530–1250%, Wind), durchdringt Rüstung. Kostet 8% HP und 2 Atem.", "Devastating blow (530–1250%, wind), pierces armor. Costs 8% HP and 2 breath.", "fist")
S("champion", "ch_chain", "Donnerkette", "Thunder Chain", {"max": 10, "type": "melee", "mod": [90, 20], "hits": 4, "sp": [20, 2], "spheres": 1, "split": 4, "delay": 1.0},
  "Vier blitzschnelle Schläge (je 110–290%). Verbraucht 1 Atem.", "Four lightning-fast blows (110–290% each). Uses 1 breath.", "fist")
S("champion", "ch_rumble", "Donnergrollen", "Rumble", {"max": 5, "type": "aoe_self", "mod": [120, 20], "sp": [25, 2], "radius": 2, "status": "stun", "chance": [20, 5], "delay": 1.2},
  "Erschütterung um dich (140–220%), betäubt mit 25–45%.", "Shockwave around you (140–220%), stuns with 25–45% chance.", "rocks")
S("champion", "ch_steel", "Stahlkörper", "Steel Body", {"max": 5, "type": "passive", "passive": {"hp_pct": [0, 2], "def": [0, 2]}},
  "Max. HP +2% und DEF +2 pro Stufe.", "Max HP +2% and DEF +2 per level.", "shield")

# ============================================================ Schleicher (Schatten)
S("thief", "th_shadowstep", "Schattenschritt", "Shadowstep", {"max": 10, "type": "passive", "passive": {"flee": [0, 3]}},
  "FLEE +3 pro Stufe.", "FLEE +3 per level.", "boot")
S("thief", "th_twin", "Zwillingsstich", "Twin Stab", {"max": 10, "type": "passive", "passive": {"proc": {"chance": [0, 4], "hits": 1, "mod": [100, 0], "weapon": ["dagger"], "label": "Zwilling!"}, "hit": [0, 1]}},
  "Mit Dolch: 4% pro Stufe Chance auf einen zweiten Stich, Treffer +1 pro Stufe.", "With a dagger: 4% per level chance of a second stab, hit +1 per level.", "katar")
S("thief", "th_steal", "Langfinger", "Light Fingers", {"max": 10, "type": "special", "sp": [10, 0], "range": 1},
  "Stiehlt einem Monster einen Gegenstand (einmal pro Monster). Chance steigt mit Stufe und DEX.", "Steals an item from a monster (once per monster). Chance rises with level and DEX.", "hand")
S("thief", "th_ambush", "Hinterhalt", "Ambush", {"max": 10, "type": "melee", "mod": [160, 22], "sp": [10, 1], "crit_bonus": 20, "charge_use": 35, "delay": 0.7},
  "Stich aus dem Verborgenen (182–380%, +20 Kritisch). Entlädt Schatten: +35% je Schatten.", "Stab from hiding (182–380%, +20 crit). Releases shadows: +35% each.", "katar")
S("thief", "th_dust", "Staubwurf", "Dust Throw", {"max": 5, "type": "melee", "mod": [110, 10], "sp": [9, 0], "element": 2, "status": "blind", "chance": [15, 5], "range": 3, "delay": 0.7},
  "Wirft Staub ins Gesicht (120–160%, Erde), blendet mit 20–40%.", "Throws dust in the face (120–160%, earth), blinds with 20–40% chance.", "rocks")
S("thief", "th_smoke", "Rauchwolke", "Smoke Cloud", {"max": 5, "type": "buff", "sp": [15, 1], "dur": [10, 2], "buff": {"flee": [0, 5], "move": [0, 5]}},
  "FLEE +5 und Lauftempo +5% pro Stufe für 12–20 s.", "FLEE +5 and move speed +5% per level for 12–20 s.", "ghost")
S("thief", "th_venom", "Giftklinge", "Venom Blade", {"max": 5, "type": "buff", "sp": [15, 1], "dur": [60, 12], "buff": {"welem": 5, "atk": [0, 2]}},
  "Klinge wird giftig (Gift), ATK +2 pro Stufe für 72–120 s.", "Blade turns poisonous (poison), ATK +2 per level for 72–120 s.", "drop_green")

# ============================================================ Dämmerklinge
S("assassin", "as_pair", "Klingenpaar", "Blade Pair", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "crit": [0, 1], "weapon": ["katar"]}},
  "+3 ATK und Kritisch +1 pro Stufe mit Kristallklingen (Katar).", "+3 ATK and crit +1 per level with crystal blades (katar).", "katar")
S("assassin", "as_duskwhirl", "Dämmerwirbel", "Dusk Whirl", {"max": 10, "type": "melee", "mod": [40, 10], "hits": 6, "sp": [16, 2], "need": ["katar"], "split": 6, "charge_use": 25, "delay": 1.0},
  "Sechs wirbelnde Hiebe (je 50–140%). Entlädt Schatten: +25% je Schatten.", "Six whirling cuts (50–140% each). Releases shadows: +25% each.", "katar")
S("assassin", "as_shadewalk", "Schattengang", "Shade Walk", {"max": 5, "type": "buff", "sp": [20, 2], "dur": [15, 3], "buff": {"flee": [0, 6], "crit": [0, 2]}},
  "FLEE +6 und Kritisch +2 pro Stufe für 18–30 s.", "FLEE +6 and crit +2 per level for 18–30 s.", "ghost")
S("assassin", "as_fog", "Dunstwolke", "Toxic Fog", {"max": 5, "type": "aoe_target", "mod": [60, 10], "sp": [20, 2], "radius": 1, "range": 6, "element": 5, "status": "poison", "chance": [30, 6], "delay": 1.0},
  "Giftwolke auf ein Gebiet (70–110%, Gift), vergiftet mit 36–60%.", "Poison cloud on an area (70–110%, poison), poisons with 36–60% chance.", "drop_green")
S("assassin", "as_throw", "Klingenwurf", "Blade Throw", {"max": 10, "type": "melee", "mod": [130, 20], "sp": [12, 1], "range": 6, "delay": 0.8},
  "Wirft eine Klinge bis 6 Felder (150–330%).", "Throws a blade up to 6 cells (150–330%).", "katar")
S("assassin", "as_dusk", "Dämmerung", "Gloaming", {"max": 10, "type": "passive", "passive": {"dmg": [0, 1]}},
  "Schaden +1% pro Stufe.", "Damage +1% per level.", "ghost")

# ============================================================ Halunke
S("rogue", "rg_snatcher", "Gelegenheit", "Opportunity", {"max": 10, "type": "passive", "passive": {"proc_steal": [1, 1]}},
  "Grundangriffe stehlen mit 2–11% Chance nebenbei.", "Normal attacks steal on the side with 2–11% chance.", "coin")
S("rogue", "rg_disarm", "Entwaffnen", "Disarm", {"max": 5, "type": "special", "status_skill": "stripw", "sp": [15, 2], "range": 1},
  "Nimmt dem Ziel die Waffe: Angriff −25% für 20 s.", "Takes the target's weapon: attack −25% for 20 s.", "hand")
S("rogue", "rg_rend", "Rüstungsriss", "Armor Rend", {"max": 5, "type": "special", "status_skill": "stripa", "sp": [15, 2], "range": 1},
  "Reißt die Rüstung auf: DEF und VIT halbiert für 20 s.", "Rips the armor open: DEF and VIT halved for 20 s.", "hand")
S("rogue", "rg_backknife", "Messer im Rücken", "Knife in the Back", {"max": 10, "type": "melee", "mod": [240, 35], "sp": [16, 1], "crit_bonus": 30, "charge_use": 30, "delay": 0.9},
  "Gemeiner Stich (275–590%, +30 Kritisch). Entlädt Schatten: +30% je Schatten.", "Nasty stab (275–590%, +30 crit). Releases shadows: +30% each.", "katar")
S("rogue", "rg_tripwire", "Stolperdraht", "Tripwire", {"max": 5, "type": "magic_aoe", "trap": True, "trap_mult": 0.3, "sp": [12, 0], "radius": 1, "range": 4, "status": "stun", "chance": [30, 8]},
  "Draht lässt Gegner stolpern (38–70% Betäubung).", "Wire trips enemies (38–70% stun).", "trap")
S("rogue", "rg_feint", "Finte", "Feint", {"max": 5, "type": "buff", "sp": [15, 1], "dur": [30, 6], "buff": {"flee": [0, 4], "hit": [0, 2]}},
  "FLEE +4 und Treffer +2 pro Stufe für 36–60 s.", "FLEE +4 and hit +2 per level for 36–60 s.", "ghost")
S("rogue", "rg_saber", "Säbelkunst", "Sabercraft", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": BLADES}},
  "+3 ATK pro Stufe mit Dolch und Schwert.", "+3 ATK per level with dagger and sword.", "sword")

# ============================================================ Nachtsichel
S("assassincross", "ax_reap", "Nachternte", "Night Reaping", {"max": 10, "type": "melee", "mod": [150, 40], "hits": 3, "sp": [30, 2], "need": ["katar"], "split": 3, "charge_use": 40, "delay": 1.2},
  "Drei Sichelhiebe (je 190–550%). Entlädt Schatten: +40% je Schatten.", "Three sickle cuts (190–550% each). Releases shadows: +40% each.", "katar")
S("assassincross", "ax_shroud", "Nachtschleier", "Night Shroud", {"max": 5, "type": "buff", "sp": [30, 2], "hp_cost_pct": 5, "dur": [20, 4], "buff": {"dmg": [0, 4], "flee": [0, 4]}},
  "Kostet 5% HP: Schaden +4% und FLEE +4 pro Stufe für 24–40 s.", "Costs 5% HP: damage +4% and FLEE +4 per level for 24–40 s.", "ghost")
S("assassincross", "ax_moon", "Sichelmond", "Sickle Moon", {"max": 10, "type": "aoe_self", "mod": [200, 40], "sp": [35, 2], "radius": 2, "element": 7, "delay": 1.3},
  "Dunkle Sichel um dich (240–600%, Schatten).", "Dark sickle around you (240–600%, shadow).", "katar")
S("assassincross", "ax_deathbane", "Todesgift", "Deathbane", {"max": 5, "type": "buff", "sp": [40, 2], "dur": [30, 6], "buff": {"welem": 5, "dmg": [0, 5]}},
  "Klinge mit Todesgift (Gift): Schaden +5% pro Stufe für 36–60 s.", "Blade coated in deathbane (poison): damage +5% per level for 36–60 s.", "drop_green")
S("assassincross", "ax_master", "Sichelmeister", "Sickle Master", {"max": 5, "type": "passive", "passive": {"crit": [0, 2], "weapon": ["katar"]}},
  "Kritisch +2 pro Stufe mit Kristallklingen.", "Crit +2 per level with crystal blades.", "katar")

# ============================================================ Schattenfuchs
S("stalker", "st_foxpath", "Fuchspfad", "Fox Path", {"max": 5, "type": "buff", "sp": [30, 2], "dur": [20, 4], "buff": {"move": [0, 6], "flee": [0, 5], "crit": [0, 2]}},
  "Lauftempo +6%, FLEE +5 und Kritisch +2 pro Stufe für 24–40 s.", "Move speed +6%, FLEE +5 and crit +2 per level for 24–40 s.", "ghost")
S("stalker", "st_clearcut", "Kahlschlag", "Clean Sweep", {"max": 5, "type": "special", "status_skill": "stripall", "sp": [30, 2], "range": 1},
  "Nimmt dem Ziel Waffe und Rüstung zugleich.", "Takes the target's weapon and armor at once.", "hand")
S("stalker", "st_foxbite", "Fuchsbiss", "Fox Bite", {"max": 10, "type": "melee", "mod": [300, 50], "sp": [28, 2], "pierce": True, "charge_use": 30, "delay": 1.0},
  "Biss aus dem Hinterhalt (350–800%), durchdringt Rüstung. Entlädt Schatten: +30% je Schatten.", "Bite from ambush (350–800%), pierces armor. Releases shadows: +30% each.", "paw")
S("stalker", "st_shadowdart", "Schattenpfeil", "Shadow Dart", {"max": 10, "type": "melee", "mod": [160, 30], "sp": [20, 2], "range": 8, "element": 7, "delay": 0.9},
  "Schattengeschoss bis 8 Felder (190–460%, Schatten).", "Shadow bolt up to 8 cells (190–460%, shadow).", "ghost")
S("stalker", "st_instinct", "Fuchsinstinkt", "Fox Instinct", {"max": 5, "type": "passive", "passive": {"flee": [0, 3], "pdodge": [0, 1]}},
  "FLEE +3 und perfektes Ausweichen +1 pro Stufe.", "FLEE +3 and perfect dodge +1 per level.", "boot")

# ============================================================ Krämer (Schwung)
S("merchant", "mc_enlarge", "Packesel", "Pack Mule", {"max": 10, "type": "passive"},
  "+200 Tragkraft pro Stufe.", "+200 carrying capacity per level.", "bag")
S("merchant", "mc_discount", "Feilschen", "Haggling", {"max": 10, "type": "passive"},
  "Einkaufspreise bei Händlern 7–25% günstiger.", "Shop purchase prices 7–25% cheaper.", "coin")
S("merchant", "mc_overcharge", "Marktschreier", "Hawker", {"max": 10, "type": "passive"},
  "Verkaufspreise 7–25% höher.", "Selling prices 7–25% higher.", "coin")
S("merchant", "mc_pushcart", "Handkarren", "Handcart", {"max": 10, "type": "passive"},
  "Erlaubt einen Handkarren (bei Lia mieten): 100 Plätze, 8000 Gewicht. Tempo 55–100%.", "Allows a handcart (rent from Lia): 100 slots, 8000 weight. Speed 55–100%.", "cart")
S("merchant", "mc_vending", "Marktstand", "Market Stall", {"max": 10, "type": "vending", "sp": [30, 0], "req": {"mc_pushcart": 3}},
  "Eröffnet einen Marktstand mit Waren aus dem Handkarren (Stufe+2 Warenarten).", "Opens a market stall with goods from the handcart (level+2 kinds of goods).", "stall")
S("merchant", "mc_coin", "Münzwurf", "Coin Toss", {"max": 10, "type": "melee", "mod": [150, 40], "sp": [5, 0], "gold": [20, 20], "range": 6, "charge_use": 20, "delay": 0.7},
  "Wirft schwere Münzen bis 6 Felder (190–550%). Kostet 40–220 Gold. Entlädt Schwung: +20% je Schwung.", "Hurls heavy coins up to 6 cells (190–550%). Costs 40–220 gold. Releases momentum: +20% each.", "coin")
S("merchant", "mc_cartswing", "Karrenschwung", "Cart Swing", {"max": 10, "type": "aoe_self", "mod": [100, 15], "sp": [12, 1], "radius": 1, "need_cart": True, "charge_gain": 1, "delay": 0.9},
  "Schwingt den Handkarren um dich (115–250%), sammelt 1 Schwung.", "Swings the handcart around you (115–250%), gathers 1 momentum.", "cart")
S("merchant", "mc_goodmood", "Goldene Laune", "Golden Mood", {"max": 5, "type": "buff", "sp": [15, 1], "dur": [60, 12], "buff": {"atk": [0, 3], "luk": [0, 1]}},
  "ATK +3 und LUK +1 pro Stufe für 72–120 s.", "ATK +3 and LUK +1 per level for 72–120 s.", "coin")

# ============================================================ Glutschmied
S("blacksmith", "bs_weaponry", "Waffenkenntnis", "Weapon Knowledge", {"max": 10, "type": "passive", "passive": {"mastery": [0, 2], "hit": [0, 2]}},
  "+2 ATK und +2 Treffer pro Stufe; verbessert das Schmieden.", "+2 ATK and +2 hit per level; improves forging.", "hammer")
S("blacksmith", "bs_anvil", "Ambossschlag", "Anvil Strike", {"max": 10, "type": "aoe_self", "mod": [100, 15], "sp": [15, 1], "radius": 1, "status": "stun", "chance": [15, 4], "charge_gain": 1, "delay": 1.0},
  "Schlag auf den Boden (115–250%), betäubt mit 19–55%, sammelt 1 Schwung.", "Strike on the ground (115–250%), stuns with 19–55%, gathers 1 momentum.", "hammer")
S("blacksmith", "bs_glowrush", "Glutrausch", "Glow Rush", {"max": 5, "type": "buff", "sp": [25, 2], "dur": [60, 12], "buff": {"aspd": [0, 3], "atk": [0, 2]}},
  "Angriffstempo +3% und ATK +2 pro Stufe für 72–120 s.", "Attack speed +3% and ATK +2 per level for 72–120 s.", "flame")
S("blacksmith", "bs_hardskin", "Gehärtete Haut", "Tempered Skin", {"max": 5, "type": "passive", "passive": {"def": [0, 2], "mdef": [0, 1]}},
  "DEF +2 und MDEF +1 pro Stufe.", "DEF +2 and MDEF +1 per level.", "shield")
S("blacksmith", "bs_greed", "Sammeltrieb", "Hoarder", {"max": 1, "type": "special", "sp": [10, 0]},
  "Hebt alle Gegenstände im Umkreis von 2 Feldern auf einmal auf.", "Picks up all items within 2 cells at once.", "bag")
S("blacksmith", "bs_forge", "Esse", "Forge", {"max": 1, "type": "craft", "craft": "forge"},
  "Öffnet die Esse: Eisen, Stahl und Waffen schmieden – mit Elementstein und Sternenstaub.", "Opens the forge: smelt iron and steel and forge weapons – with element stone and star crumbs.", "hammer_fire")
S("blacksmith", "bs_irontemper", "Eisenguss", "Iron Casting", {"max": 5, "type": "passive", "req": {"bs_forge": 1}},
  "Erlaubt Eisen aus Eisenerz. +5% Erfolg pro Stufe.", "Allows iron from iron ore. +5% success per level.", "rocks")
S("blacksmith", "bs_steeltemper", "Stahlguss", "Steel Casting", {"max": 5, "type": "passive", "req": {"bs_irontemper": 1}},
  "Erlaubt Stahl aus Eisen und Kohle. +5% Erfolg pro Stufe.", "Allows steel from iron and coal. +5% success per level.", "hammer")
S("blacksmith", "bs_smith_dagger", "Dolchschmiede", "Dagger Smithing", {"max": 3, "type": "passive", "req": {"bs_forge": 1}},
  "Dolche schmieden. +10% Erfolg pro Stufe.", "Forge daggers. +10% success per level.", "sword")
S("blacksmith", "bs_smith_sword", "Schwertschmiede", "Sword Smithing", {"max": 3, "type": "passive", "req": {"bs_smith_dagger": 1}},
  "Schwerter schmieden. +10% Erfolg pro Stufe.", "Forge swords. +10% success per level.", "sword")
S("blacksmith", "bs_smith_axe", "Axtschmiede", "Axe Smithing", {"max": 3, "type": "passive", "req": {"bs_forge": 1}},
  "Äxte schmieden. +10% Erfolg pro Stufe.", "Forge axes. +10% success per level.", "hammer")
S("blacksmith", "bs_smith_mace", "Kolbenschmiede", "Mace Smithing", {"max": 3, "type": "passive", "req": {"bs_forge": 1}},
  "Streitkolben schmieden. +10% Erfolg pro Stufe.", "Forge maces. +10% success per level.", "hammer")
S("blacksmith", "bs_smith_spear", "Speerschmiede", "Spear Smithing", {"max": 3, "type": "passive", "req": {"bs_smith_dagger": 1}},
  "Speere schmieden. +10% Erfolg pro Stufe.", "Forge spears. +10% success per level.", "spear")

# ============================================================ Elixiermischer
S("alchemist", "al_pharmacy", "Elixierkunde", "Elixir Craft", {"max": 10, "type": "craft", "craft": "brew"},
  "Braut Tränke, Ätz- und Brandphiolen aus Kräutern (braucht eine Mixschale).", "Brews potions, acid and fire vials from herbs (needs a mixing bowl).", "drop_green")
S("alchemist", "al_learning", "Mischkunst", "Mixing Art", {"max": 10, "type": "passive", "passive": {"pot_bonus": [0, 5]}},
  "Tränke heilen 5% mehr pro Stufe; erhöht die Brau-Chance.", "Potions heal 5% more per level; raises the brewing chance.", "book")
S("alchemist", "al_acid", "Ätzphiole", "Acid Vial", {"max": 10, "type": "melee", "mod": [140, 20], "sp": [15, 1], "range": 7, "pierce": True, "item_cost": "al_acidbottle", "delay": 0.9},
  "Säure frisst sich durch jede Rüstung (160–340%). Verbraucht eine Ätzphiole.", "Acid eats through any armor (160–340%). Uses an acid vial.", "drop_green")
S("alchemist", "al_firevial", "Brandphiole", "Fire Vial", {"max": 10, "type": "aoe_target", "mod": [120, 20], "sp": [15, 1], "radius": 1, "range": 7, "element": 3, "item_cost": "al_firebottle", "delay": 0.9},
  "Brennende Phiole auf ein Gebiet (140–320%, Feuer). Verbraucht eine Brandphiole.", "Burning vial on an area (140–320%, fire). Uses a fire vial.", "flame")
S("alchemist", "al_toss", "Trankwurf", "Potion Toss", {"max": 5, "type": "heal", "target": "self", "heal_pot": True, "sp": [1, 0]},
  "Trinkt einen verstärkten Trank (Stufe 1 Rot … 4 Weiß, 5 Blau für SP).", "Drinks an enhanced potion (Lv 1 red … 4 white, 5 blue for SP).", "drop_red")
S("alchemist", "al_axe", "Beilkunde", "Hatchet Lore", {"max": 10, "type": "passive", "passive": {"mastery": [0, 3], "weapon": ["axe", "sword"]}},
  "+3 ATK pro Stufe mit Axt und Schwert.", "+3 ATK per level with axe and sword.", "hammer")
S("alchemist", "al_lacquer", "Schutzlack", "Protective Lacquer", {"max": 5, "type": "buff", "sp": [20, 2], "dur": [60, 12], "buff": {"def": [0, 4]}},
  "DEF +4 pro Stufe für 72–120 s.", "DEF +4 per level for 72–120 s.", "shield")

# ============================================================ Sternenschmied
S("whitesmith", "ws_masterforge", "Sternenesse", "Star Forge", {"max": 5, "type": "passive", "passive": {"mastery": [0, 4], "hit": [0, 2]}},
  "+4 ATK und +2 Treffer pro Stufe; Schmieden gelingt 5% öfter pro Stufe.", "+4 ATK and +2 hit per level; forging succeeds 5% more often per level.", "hammer_fire")
S("whitesmith", "ws_skyanvil", "Himmelsamboss", "Sky Anvil", {"max": 10, "type": "melee", "mod": [280, 60], "sp": [20, 2], "gold": [100, 50], "charge_use": 30, "delay": 1.2},
  "Ein Amboss stürzt herab (340–880%). Kostet 150–600 Gold. Entlädt Schwung: +30% je Schwung.", "An anvil comes crashing down (340–880%). Costs 150–600 gold. Releases momentum: +30% each.", "hammer")
S("whitesmith", "ws_glowblade", "Glutklinge", "Glow Blade", {"max": 5, "type": "buff", "sp": [40, 2], "dur": [30, 6], "buff": {"dmg": [0, 3], "atk": [0, 5]}},
  "Schaden +3% und ATK +5 pro Stufe für 36–60 s.", "Damage +3% and ATK +5 per level for 36–60 s.", "flame")
S("whitesmith", "ws_sparks", "Funkenschlag", "Spark Strike", {"max": 10, "type": "aoe_self", "mod": [180, 30], "sp": [30, 2], "radius": 2, "element": 3, "delay": 1.2},
  "Funken sprühen um dich (210–480%, Feuer).", "Sparks fly around you (210–480%, fire).", "flame")
S("whitesmith", "ws_stardust", "Sternenstaubhaut", "Stardust Skin", {"max": 5, "type": "passive", "passive": {"hp_pct": [0, 2], "mdef": [0, 2]}},
  "Max. HP +2% und MDEF +2 pro Stufe.", "Max HP +2% and MDEF +2 per level.", "star")

# ============================================================ Essenzweber
S("creator", "ct_plant", "Kräutergarten", "Herb Garden", {"max": 5, "type": "special", "sp": [10, 0]},
  "Zieht 1–5 Kräuter (Rot, Gelb, Weiß, Blau).", "Grows 1–5 herbs (red, yellow, white, blue).", "drop_green")
S("creator", "ct_bomb", "Essenzbombe", "Essence Bomb", {"max": 10, "type": "aoe_target", "mod": [200, 40], "sp": [30, 2], "radius": 2, "range": 7, "pierce": True, "item_cost": "al_acidbottle", "delay": 1.2},
  "Explodierende Essenz (240–600%), durchdringt Rüstung. Verbraucht eine Ätzphiole.", "Exploding essence (240–600%), pierces armor. Uses an acid vial.", "meteor")
S("creator", "ct_armor", "Essenzpanzer", "Essence Armor", {"max": 5, "type": "buff", "sp": [40, 2], "dur": [60, 12], "buff": {"def": [0, 6], "mdef": [0, 6]}},
  "DEF +6 und MDEF +6 pro Stufe für 72–120 s.", "DEF +6 and MDEF +6 per level for 72–120 s.", "shield")
S("creator", "ct_mist", "Heilnebel", "Healing Mist", {"max": 5, "type": "heal", "target": "self", "sp": [30, 3], "heal_mult": [1.0, 0.3]},
  "Ein Nebel aus Essenzen heilt dich (130–250% einer Heilung).", "A mist of essences heals you (130–250% of a heal).", "drop_green")
S("creator", "ct_lore", "Essenzkunde", "Essence Lore", {"max": 5, "type": "passive", "passive": {"pot_bonus": [0, 5], "int": [0, 1]}},
  "Tränke wirken 5% stärker und INT +1 pro Stufe.", "Potions are 5% stronger and INT +1 per level.", "book")
