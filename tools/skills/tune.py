#!/usr/bin/env python3
"""Feinabstimmung des Skillsystems -> tools/skills/tuning.py (Faktoren je Skill auf "mod"/"trap_mult").

  python3 tools/skills/tune.py static          Skills je Stufe auf ein Schadensbudget (%/s bei Maximalstufe) bringen
  python3 tools/skills/tune.py class LOG [d]    Berufe anhand der Simulation (autotest_balance) auf ihr Rollenziel ziehen
                                                d = Dämpfung (0..1, Anteil der Korrektur, Standard 0.8)
Danach: python3 tools/skills/build.py
"""
import os, re, sys, json
sys.path.insert(0, os.path.dirname(__file__))
import design  # noqa: E402

HERE = os.path.dirname(__file__)
TUNE_PY = os.path.join(HERE, "tuning.py")
DMG = ("melee", "ranged", "magic", "bolt", "aoe_self", "aoe_target", "magic_aoe")
AOE = ("aoe_self", "aoe_target", "magic_aoe")

# Schadensbudget in % pro Sekunde (Skillwert × Treffer / (Zauberzeit bei DEX 75 + Nachwirkzeit))
BUDGET = {1: {"main": 320, "side": 240, "aoe": 170},
          2: {"main": 450, "side": 330, "aoe": 230},
          3: {"main": 600, "side": 450, "aoe": 300}}

# Rollenziel: Anteil am Referenzwert (Dauer-DPS gegen ein Ziel)
ROLE = {
    "swordman": 1.0, "mage": 1.0, "archer": 1.0, "thief": 1.0, "merchant": 1.0, "acolyte": 0.6,
    "knight": 1.1, "wizard": 0.9, "hunter": 1.0, "assassin": 1.2, "blacksmith": 1.0, "priest": 0.55,
    "crusader": 0.8, "sage": 0.9, "bard": 0.65, "dancer": 0.65, "monk": 1.05, "rogue": 0.95, "alchemist": 0.85,
    "lordknight": 1.1, "highwizard": 0.9, "sniper": 1.0, "highpriest": 0.6, "assassincross": 1.3, "whitesmith": 1.0,
    "paladin": 0.8, "professor": 0.9, "clown": 0.6, "gypsy": 0.6, "champion": 1.05, "stalker": 0.95, "creator": 0.85,
}


def load():
    if os.path.exists(TUNE_PY):
        ns = {}
        exec(open(TUNE_PY).read(), ns)
        return dict(ns.get("TUNE", {}))
    return {}


def save(t):
    with open(TUNE_PY, "w") as f:
        f.write('"""Automatisch erzeugt von tools/skills/tune.py – Faktoren auf "mod" bzw. "trap_mult" je Skill."""\n')
        f.write("TUNE = {\n")
        for k in sorted(t):
            f.write("    %r: %.3f,\n" % (k, t[k]))
        f.write("}\n")


def tiers():
    src = open("scripts/data.gd", encoding="utf-8").read()
    t = {j: int(n) for j, n in re.findall(r'\n\t"(\w+)": \{[^\n]*?"tier": (\d)', src)}
    t["novice"] = 0
    return t


def v(x, L):
    return x[0] + x[1] * L if isinstance(x, list) else (x or 0)


def eff(f):
    L = f["max"]
    hits = f.get("hits", 1)
    if f.get("hits_lv2"):
        hits = L // 2 + 1
    if f["type"] == "bolt":
        hits = L
    t = v(f.get("cast"), L) * 0.5 + max(0.3, v(f.get("delay", 0.5), L))
    return v(f.get("mod"), L) * hits / t


def static():
    T = tiers()
    tune = {}
    by_job = {}
    for s in design.SKILLS:
        f = s["f"]
        if f["type"] in DMG and isinstance(f.get("mod"), list) and v(f["mod"], f["max"]) >= 120:
            by_job.setdefault(s["job"], []).append(s)
    for job, ss in by_job.items():
        b = BUDGET[max(1, T.get(job, 1))]
        singles = sorted([s for s in ss if s["f"]["type"] not in AOE], key=lambda s: -eff(s["f"]))
        for i, s in enumerate(singles):
            tgt = b["main"] if i == 0 else b["side"]
            tune[s["id"]] = round(tgt / eff(s["f"]), 3)
        for s in ss:
            if s["f"]["type"] in AOE:
                tune[s["id"]] = round(b["aoe"] / eff(s["f"]), 3)
    # Skills, deren Wirkung vor allem aus der Ladung kommt, bleiben unverändert
    for s in design.SKILLS:
        if s["id"] in tune and int(s["f"].get("charge_use", 0)) >= 50:
            tune.pop(s["id"])
    save(tune)
    for k in sorted(tune, key=lambda k: tune[k]):
        print("%-16s ×%.2f" % (k, tune[k]))


def parse(log):
    rows = {}
    for line in open(log):
        if line.startswith("BAL "):
            parts = line[4:].split(" | ")
            job, L = parts[0].split()
            m = re.search(r"DPS1=(\d+) DPS3=(\d+) DPSO=(\d+)", parts[3])
            rows.setdefault(job, {})[int(L)] = (int(m.group(1)), int(m.group(2)), int(m.group(3)))
    return rows


def classpass(log, damp=0.8):
    T = tiers()
    rows = parse(log)
    tune = load()
    # Referenz je Stufe: Median der Berufe mit Rollenziel 1.0 (bereinigt um ihr Ziel)
    ref_lv = {1: 40, 2: 80, 3: 125}
    own = {}
    for s in design.SKILLS:
        f = s["f"]
        if f["type"] in DMG and ((isinstance(f.get("mod"), list) and v(f["mod"], f["max"]) >= 120) or f.get("trap")):
            own.setdefault(s["job"], []).append(s["id"])
    for tier in (1, 2, 3):
        L = ref_lv[tier]
        js = [j for j in rows if T.get(j) == tier and L in rows[j]]
        if not js:
            continue
        # Maßstab: Dauer-DPS nur mit den eigenen Skills des Berufs (+ Grundangriff), damit geerbte Skills
        # die eigenen nicht "wegtunen"
        norm = sorted(rows[j][L][2] / ROLE[j] for j in js)
        ref = norm[len(norm) // 2]
        print("Stufe %d (Lv %d): Referenz-DPS %d" % (tier, L, ref))
        for j in sorted(js):
            d = rows[j][L][2]
            want = ref * ROLE[j]
            k = (want / max(1, d)) ** damp
            k = max(0.6, min(1.6, k))
            print("  %-14s DPS %6d Ziel %6d -> ×%.2f auf %s" % (j, d, want, k, ", ".join(own.get(j, []))))
            for sid in own.get(j, []):
                tune[sid] = round(max(0.3, min(2.0, tune.get(sid, 1.0) * k)), 3)
    save(tune)


if __name__ == "__main__":
    if sys.argv[1] == "static":
        static()
    else:
        classpass(sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 0.8)
