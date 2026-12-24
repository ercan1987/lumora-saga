"""Handanker der 8-Richtungen-Figuren: "<richtung>_<spalte>": [x, y ab Fußpunkt, Winkel, hinter dem Körper].

Von Hand gesetzt sind nur die Hände im Standbild (IDLE) und, bei gezeichneten Angriffen, je Bild (ATTACK).
Beim Gehen wird die Hand automatisch verfolgt (Bildausschnitt rund um die Hand wiederfinden).
Der Winkel ist nur noch Notiz: Die Waffe rechnet scripts/weapon_rig.gd selbst.
"""
import numpy as np

SETS = {"knight_f": {"walk_from": 1, "attack_order": {"west": [0, 1, 2, 2, 3, 4, 4, 3, 1]}}, "knight_m": {"graft": 20}, "npc_captain": {}, "npc_fencer": {"dy": -4}}
SHORT = ["s", "se", "e", "ne", "n", "nw", "w", "sw"]

# Hand im Standbild: x, y, Winkel, hinten
IDLE = {
    "knight_f": {"s": (-17, -18, -38, 0), "se": (16, -21, 48, 0), "e": (7, -19, 62, 1), "ne": (13, -17, 40, 0),
                 "n": (17, -19, 35, 0), "nw": (-14, -18, -35, 0), "w": (1, -20, -62, 0), "sw": (-14, -20, -40, 0)},
    "knight_m": {"s": (-16, -18, -38, 0), "se": (-11, -17, -52, 0), "e": (-3, -16, 62, 0), "ne": (13, -19, 40, 0),
                 "n": (17, -19, 35, 1), "nw": (-11, -17, 30, 0), "w": (-8, -18, -62, 1), "sw": (-13, -18, -40, 0)},
}
# Welche Hand führt die Waffe: 1 = rechte, -1 = linke (die KI-Bilder wechseln je Richtung)
SIDE = {
    "knight_m": {"nw": -1},
    "knight_f": {"s": 1, "se": -1, "e": -1, "ne": 1, "n": 1, "nw": -1, "w": -1, "sw": 1},
}
# Klingenwinkel im Angriff ohne eigene Bilder (8 Bilder: ausholen, zuschlagen, zurück)
SWING = {
    "s": [-38, 10, 25, -20, -95, -140, -120, -50], "se": [-52, -60, -45, 40, 100, 135, 120, 20],
    "e": [62, -40, -65, 20, 85, 120, 110, 70], "ne": [40, -30, -55, 0, 55, 95, 80, 45],
    "n": [35, 80, 70, 25, -25, -60, -45, 20], "nw": [30, 40, 60, 0, -50, -90, -75, 0],
    "w": [-62, 40, 65, -20, -85, -120, -110, -70], "sw": [-40, 50, 40, -40, -100, -135, -120, -45],
}
# Gezeichnete Angriffe: Hand und Klingenwinkel je Bild (0 Start, 1-4 ausholen, 5-7 Schlag, 8 zurück)
ATTACK = {"knight_f": {
    "s": [(-17, -18, -38, 0), (-18, -19, -20, 0), (-21, -21, 10, 0), (-10, -27, 35, 0), (-16, -29, 30, 0), (-14, -27, -40, 0), (-6, -26, -115, 0), (-16, -31, -120, 0), (-21, -22, -65, 0)],
    "se": [(16, -21, 48, 0), (20, -23, 40, 0), (22, -26, 10, 0), (23, -34, -30, 0), (17, -35, -50, 0), (16, -33, 50, 0), (19, -30, 115, 0), (18, -26, 125, 0), (16, -25, 80, 0)],
    "e": [(7, -19, 62, 1), (8, -20, 40, 1), (11, -25, 0, 1), (18, -39, -45, 0), (21, -37, -60, 0), (24, -26, 80, 0), (25, -27, 115, 0), (20, -27, 115, 0), (14, -28, 80, 0)],
    "ne": [(13, -17, 40, 0), (16, -20, 25, 0), (20, -31, 5, 0), (25, -38, -30, 0), (15, -34, 20, 1), (15, -34, 65, 1), (15, -34, 95, 1), (16, -40, 60, 0), (17, -30, 45, 0)],
    "n": [(17, -19, 35, 0), (18, -20, 45, 0), (18, -21, 60, 0), (17, -39, 40, 0), (23, -23, 25, 0), (14, -27, -15, 0), (-11, -24, -70, 0), (18, -34, 10, 0), (18, -19, 35, 0)],
    "nw": [(-14, -18, -35, 0), (-14, -18, -25, 0), (-17, -23, 0, 0), (-15, -37, 30, 0), (-18, -40, 45, 0), (-15, -40, 0, 0), (-16, -34, -70, 0), (-21, -30, -110, 0), (-19, -22, -60, 0)],
    "w": [(1, -20, -62, 0), (-2, -19, -30, 0), (-9, -18, 10, 0), (-9, -18, 45, 0), (-18, -24, -40, 0), (-20, -29, -95, 0), (-20, -29, -120, 0), (-18, -24, -110, 0), (-2, -19, -70, 0)],
    "sw": [(-14, -20, -40, 0), (-17, -21, -30, 0), (-22, -31, 0, 0), (-19, -36, 30, 0), (-17, -37, 45, 0), (-18, -36, -20, 0), (-20, -35, -85, 0), (-20, -30, -120, 0), (-18, -22, -60, 0)],
}}


def track(ref, img, x, y, r=4, rng=8):
    """Ausschnitt rund um (x, y) aus ref in img wiederfinden (nahe der alten Stelle)."""
    p = ref[y - r:y + r + 1, x - r:x + r + 1].astype(np.int32)
    best, bp = None, (x, y)
    for dy in range(-rng, rng + 1):
        for dx in range(-rng, rng + 1):
            q = img[y + dy - r:y + dy + r + 1, x + dx - r:x + dx + r + 1].astype(np.int32)
            if q.shape != p.shape:
                continue
            e = np.abs(p - q).sum() + 260 * (abs(dx) + abs(dy))
            if best is None or e < best:
                best, bp = e, (x + dx, y + dy)
    return bp


def compute(name, cells, nwalk, natk, moves, cell, foot, WALK, ATK, SIT):
    """cells[(zeile, spalte)] = Bild; moves[(zeile, i)] = Verschiebungsfunktion für erzeugte Angriffe."""
    out = {}
    if name not in IDLE:
        return out
    c0 = cell // 2
    for r, d in enumerate(SHORT):
        x, y, a, back = IDLE[name][d]
        out["%s_0" % d] = [x, y, a, back]
        out["%s_1" % d] = [x, y, a, back]
        out["%s_%d" % (d, SIT)] = [x, min(-6, y + 13), a, back]
        for i in range(nwalk):
            if back:
                hx, hy = x + [0, 1, 1, 0, -1, -1, 0, 1, 1][i], y - (i % 3 == 1)
            else:
                px, py = track(cells[(r, 0)], cells[(r, WALK + i)], c0 + x, foot + y)
                hx, hy = px - c0, py - foot
            out["%s_%d" % (d, WALK + i)] = [hx, hy, a, back]
        man = ATTACK.get(name, {}).get(d)
        for i in range(natk):
            if man:
                out["%s_%d" % (d, ATK + i)] = list(man[i])
            else:
                hx, hy = moves[(r, i)](x, y)
                lift = [0, -6, -10, -12, -4, 0, 0, 0][i % 8]
                out["%s_%d" % (d, ATK + i)] = [hx, hy + lift, SWING[d][i % 8], back]
    return out
