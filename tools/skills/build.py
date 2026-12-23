#!/usr/bin/env python3
"""Baut das Skillsystem aus tools/skills/design.py in das Spiel:
   scripts/data.gd (SKILLS, CHARGES, CHARGE_OF, Skill-Listen der Berufe),
   tools/i18n/skills_en.tsv (Deutsch -> Englisch), assets/icons/skills/<id>.png
Aufruf im Projektordner: python3 tools/skills/build.py"""
import json, os, re, sys

sys.path.insert(0, os.path.dirname(__file__))
sys.path.insert(0, "tools")
import design  # noqa: E402

DATA = "scripts/data.gd"


def gd(v):
    """Python-Wert -> GDScript-Literal (JSON ist gültiges GDScript)."""
    return json.dumps(v, ensure_ascii=False)


try:
    import tuning
    TUNE = tuning.TUNE
except ImportError:
    TUNE = {}
WARN = []


def apply_tuning(s):
    """Faktor aus tools/skills/tuning.py auf "mod" (bzw. "trap_mult") anwenden, Beschreibungen nachziehen."""
    k = TUNE.get(s["id"])
    if not k or abs(k - 1.0) < 0.005:
        return s
    s = dict(s)
    f = dict(s["f"])
    if f.get("trap"):
        f["trap_mult"] = round(float(f.get("trap_mult", 1.0)) * k, 2)
    elif isinstance(f.get("mod"), list):
        b, p = f["mod"]
        L = f["max"]
        nb = int(round(b * k / 5.0) * 5)
        np_ = max(1, int(round(p * k))) if p else 0
        f["mod"] = [nb, np_]
        old, new = "%d–%d%%" % (b + p, b + p * L), "%d–%d%%" % (nb + np_, nb + np_ * L)
        for key in ("dde", "den"):
            if old in s[key]:
                s[key] = s[key].replace(old, new)
            elif b + p != b + p * L:
                WARN.append("%s: Bereich %s nicht in Beschreibung" % (s["id"], old))
    s["f"] = f
    return s


def build_skills_block():
    lines = ["var SKILLS = {"]
    cur_job = None
    for s in design.SKILLS:
        if s["job"] != cur_job:
            cur_job = s["job"]
            lines.append("\t# %s" % cur_job)
        f = dict(s["f"])
        entry = {"name": s["de"], "max": f.pop("max"), "type": f.pop("type")}
        entry.update(f)
        entry["desc"] = s["dde"]
        lines.append("\t%s: %s," % (gd(s["id"]), gd(entry)))
    lines.append("}")
    return "\n".join(lines)


def main():
    design.SKILLS[:] = [apply_tuning(s) for s in design.SKILLS]
    for w in WARN:
        print("WARNUNG:", w)
    src = open(DATA, encoding="utf-8").read()
    # 1) SKILLS-Block ersetzen
    i = src.index("var SKILLS = {")
    j = src.index("\n}\n", i) + 2
    src = src[:i] + build_skills_block() + src[j:]
    # 2) Ladungen
    charges = "const CHARGES = %s\nconst CHARGE_OF = %s\n" % (gd(design.CHARGES), gd(design.CHARGE_OF))
    if "const CHARGES = " in src:
        src = re.sub(r"const CHARGES = .*\nconst CHARGE_OF = .*\n", lambda m: charges, src)
    else:
        src = src.replace("var SKILLS = {", charges + "\n\nvar SKILLS = {", 1)
    # 3) Skill-Listen der Berufe
    by_job = {}
    for s in design.SKILLS:
        by_job.setdefault(s["job"], []).append(s["id"])
    for job, ids in by_job.items():
        pat = re.compile(r'(\n\t"%s": \{[^\n]*(?:\n\t\t[^\n]*)*?"skills": )\[[^\]]*\]' % re.escape(job))
        src, n = pat.subn(lambda m: m.group(1) + gd(ids), src, count=1)
        if n != 1:
            print("WARNUNG: Skill-Liste für", job, "nicht gefunden")
    open(DATA, "w", encoding="utf-8").write(src)
    # 4) Englische Texte
    rows = []
    for s in design.SKILLS:
        rows.append((s["de"], s["en"]))
        rows.append((s["dde"], s["den"]))
    for c in design.CHARGES.values():
        rows.append((c["de"], c["en"]))
    with open("tools/i18n/skills_en.tsv", "w", encoding="utf-8") as f:
        for de, en in rows:
            if de != en:
                f.write(de.replace("\n", "\\n") + "\t" + en.replace("\n", "\\n") + "\n")
    # 5) Icons
    make_icons()
    n_by_job = {k: len(v) for k, v in by_job.items()}
    print("%d Skills für %d Berufe" % (len(design.SKILLS), len(by_job)))
    print(n_by_job)


def make_icons():
    import gen_skill_icons as G
    M = {
        "book": lambda i: G.book(i), "heart": lambda i: G.heart(i), "boot": lambda i: G.boot(i),
        "sword": lambda i: G.sword(i), "flame_sword": lambda i: (G.sword(i), G.flame(i, 22, 10, 0.55)),
        "arc": lambda i: (G.sword(i, -10), G.wave(i, (255, 220, 160))), "shield": lambda i: G.shield(i),
        "shout": lambda i: (G.wave(i, (255, 200, 120)), G.star(i, (255, 230, 150))),
        "sun_spear": lambda i: (G.spear(i), G.sun(i)), "sun": lambda i: G.sun(i), "banner": lambda i: (G.spear(i), G.star(i)),
        "wing": lambda i: G.wing(i), "flame": lambda i: G.flame(i), "ice": lambda i: G.ice(i),
        "lightning": lambda i: G.lightning(i), "rocks": lambda i: G.rocks(i), "ghost": lambda i: G.ghost(i),
        "rain": lambda i: G.rain(i), "drop_blue": lambda i: G.drop(i, (90, 140, 240)), "meteor": lambda i: G.meteor(i),
        "star": lambda i: G.star(i), "ring": lambda i: G.ring(i, (250, 230, 150)), "arrows": lambda i: G.arrows(i),
        "eye": lambda i: G.eye(i), "hand": lambda i: G.hand(i), "arrow": lambda i: G.arrows(i, 1), "hawk": lambda i: G.hawk(i),
        "trap": lambda i: G.trap(i), "paw": lambda i: G.paw(i), "wave": lambda i: G.wave(i, (200, 230, 255)),
        "fist": lambda i: G.fist(i), "katar": lambda i: G.katar(i), "coin": lambda i: G.coin(i), "bag": lambda i: G.bag(i),
        "cart": lambda i: G.cart(i), "stall": lambda i: G.stall(i), "hammer": lambda i: G.hammer(i),
        "hammer_fire": lambda i: (G.hammer(i), G.flame(i, 22, 10, 0.55)), "spear": lambda i: G.spear(i),
        "cross": lambda i: G.cross(i, (250, 240, 170)), "drop_green": lambda i: G.drop(i, (110, 220, 120)),
        "drop_gold": lambda i: G.drop(i, (250, 220, 110)), "drop_red": lambda i: G.drop(i, (230, 70, 70)),
        "flame_gold": lambda i: G.flame(i, 16, 17, 1.0, ((200, 140, 40), (250, 200, 80), (255, 245, 180))),
        "sun_blue": lambda i: G.sun(i, (170, 220, 255)),
    }
    os.makedirs(G.OUT, exist_ok=True)
    keep = set()
    for s in design.SKILLS:
        f = s["f"]
        el = f.get("element")
        bg = G.ELEM.get(el, G.BG.get(f["type"], (90, 96, 120))) if el is not None else G.BG.get(f["type"], (90, 96, 120))
        ic = G.Icon(bg)
        M.get(s["motif"], M["star"])(ic)
        ic.save(os.path.join(G.OUT, s["id"] + ".png"))
        keep.add(s["id"] + ".png")
    # Icons alter Skills entfernen (samt Import-Dateien)
    for fn in os.listdir(G.OUT):
        base = fn[:-7] if fn.endswith(".import") else fn
        if base.endswith(".png") and base not in keep:
            os.remove(os.path.join(G.OUT, fn))


if __name__ == "__main__":
    main()
