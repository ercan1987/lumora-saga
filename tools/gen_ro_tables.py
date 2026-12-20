#!/usr/bin/env python3
"""Erzeugt scripts/ro_tables.gd aus den offenen rAthena-Datenbanken (Pre-Renewal, GPL):
job_stats.yml, job_aspd.yml, attr_fix.yml. Aufruf: python3 tools/gen_ro_tables.py <ordner mit yml>"""
import sys, json, yaml

SRC = sys.argv[1] if len(sys.argv) > 1 else "/tmp/rath"
JOBMAP = {
    "novice": "Novice", "swordman": "Swordman", "mage": "Mage", "archer": "Archer", "acolyte": "Acolyte",
    "merchant": "Merchant", "thief": "Thief", "knight": "Knight", "wizard": "Wizard", "hunter": "Hunter",
    "priest": "Priest", "assassin": "Assassin", "blacksmith": "Blacksmith", "crusader": "Crusader", "sage": "Sage",
    "bard": "Bard", "dancer": "Dancer", "monk": "Monk", "rogue": "Rogue", "alchemist": "Alchemist",
    "lordknight": "Lord_Knight", "highwizard": "High_Wizard", "sniper": "Sniper", "highpriest": "High_Priest",
    "assassincross": "Assassin_Cross", "whitesmith": "Whitesmith", "paladin": "Paladin", "professor": "Professor",
    "clown": "Clown", "gypsy": "Gypsy", "champion": "Champion", "stalker": "Stalker", "creator": "Creator",
}
WMAP = {"Fist": "fist", "Dagger": "dagger", "1hSword": "sword", "2hSword": "2hsword", "1hSpear": "spear", "2hSpear": "spear",
        "1hAxe": "axe", "2hAxe": "axe", "Mace": "mace", "2hMace": "mace", "Staff": "rod", "2hStaff": "rod", "Bow": "bow",
        "Katar": "katar", "Knuckle": "knuckle", "Book": "book", "Musical": "instrument", "Whip": "whip"}
EL = ["Neutral", "Water", "Earth", "Fire", "Wind", "Poison", "Holy", "Dark", "Ghost", "Undead"]

js = yaml.safe_load(open(f"{SRC}/job_stats.yml"))["Body"]
ja = yaml.safe_load(open(f"{SRC}/job_aspd.yml"))["Body"]
af = yaml.safe_load(open(f"{SRC}/attr_fix.yml"))["Body"]

stats = {}
for e in js:
    for j in e["Jobs"]:
        d = stats.setdefault(j, {})
        for k, v in e.items():
            if k != "Jobs":
                d[k] = v
aspd = {}
for e in ja:
    for j in e["Jobs"]:
        d = aspd.setdefault(j, {})
        for k, v in e.get("BaseASPD", {}).items():
            d[k] = v

out = {}
for ours, ra in JOBMAP.items():
    s = stats.get(ra, {})
    a = {}
    for k, v in aspd.get(ra, {}).items():
        if k in WMAP and WMAP[k] not in a:
            a[WMAP[k]] = v / 10.0
    bonus = []
    for b in s.get("BonusStats", []):
        for k, v in b.items():
            if k != "Level":
                bonus.append([b["Level"], k.lower(), v])
    out[ours] = {"hp_factor": s.get("HpFactor", 0), "hp_inc": s.get("HpIncrease", 500), "sp_factor": s.get("SpFactor", 0),
                 "sp_inc": s.get("SpIncrease", 100), "max_weight": s.get("MaxWeight", 20000) // 10, "aspd": a, "bonus": bonus}
elem = []
for lv in af:
    t = []
    for atk in EL:
        t.append([lv[atk][d] for d in EL])
    elem.append(t)

with open("scripts/ro_tables.gd", "w") as f:
    f.write("extends RefCounted\nclass_name RO\n")
    f.write("## Spielmechanik-Tabellen nach Ragnarok Online (Pre-Renewal), abgeleitet aus den offenen rAthena-Datenbanken (GPL).\n")
    f.write("## Nur Zahlenwerte der Mechanik: Basis-ASPD je Beruf und Waffe, HP/SP-Wachstum, Tragkraft, Job-Bonusstatus, Elementtabelle (Stufe 1–4).\n")
    f.write("## Erzeugt mit tools/gen_ro_tables.py\n\n")
    f.write("const JOBS := " + json.dumps(out, ensure_ascii=False) + "\n")
    f.write("const ELEMENT := " + json.dumps(elem) + "\n")
print(len(out), "Berufe")
