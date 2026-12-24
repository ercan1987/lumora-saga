#!/usr/bin/env python3
"""Baut die 8-Richtungen-Figuren aus den PixelLab-Exporten.

Rohdaten: tools/chars8/raw/<set>/rotations/<richtung>.png (64er Bild) und
          tools/chars8/raw/<set>/<walk|attack>/<richtung>/frame_###.png (größer, gleich zentriert)
Ergebnis: assets/chars8/<set>.png (21 Spalten x 8 Richtungen) + assets/chars8/sets.json
Handanker für Waffen: tools/chars8/anchors.py
Aufruf im Projektordner: python3 tools/chars8/build.py
"""
import glob, json, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from anchors import SETS, SIDE, compute  # noqa: E402

RAW = os.path.join(os.path.dirname(__file__), "raw")
OUT = "assets/chars8"
DIRS = ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]
SHORT = ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
MIRROR = {"north-west": "north-east", "west": "east", "south-west": "south-east"}
CELL, FOOT = 112, 86          # Zelle; Fußlinie = Bildmitte + 30
COLS, WALK, ATK, SIT = 21, 2, 11, 20


def load(p):
    im = np.array(Image.open(p).convert("RGBA"))
    # Halbtransparente Reste der KI hart machen, einzelne lose Pixel entfernen
    a = im[..., 3]
    im[a < 128] = 0
    im[a >= 128, 3] = 255
    solid = im[..., 3] > 0
    n = sum(np.roll(np.roll(np.pad(solid, 1), dy, 0), dx, 1)[1:-1, 1:-1].astype(int)
            for dy in (-1, 0, 1) for dx in (-1, 0, 1)) - 1
    im[solid & (n <= 1)] = 0
    return im


def cell(im, dx=0, dy=0):
    """Bild mittig in die Zelle setzen."""
    c = np.zeros((CELL, CELL, 4), np.uint8)
    h, w = im.shape[:2]
    x0, y0 = (CELL - w) // 2 + dx, (CELL - h) // 2 + dy
    sx0, sy0 = max(0, -x0), max(0, -y0)
    ex, ey = min(w, CELL - x0), min(h, CELL - y0)
    c[y0 + sy0:y0 + ey, x0 + sx0:x0 + ex] = im[sy0:ey, sx0:ex]
    return c


def breathe(c):
    """Zweites Standbild: Oberkörper senkt sich um 1 Pixel (eine Zeile in Hüfthöhe entfällt)."""
    y = FOOT - 24
    o = c.copy()
    o[1:y + 1] = c[:y]
    o[0] = 0
    return o


def sit(c):
    """Sitzen/Reiten: Figur 13 Pixel tiefer, Beine unter der Fußlinie entfallen."""
    o = np.zeros_like(c)
    o[13:] = c[:-13]
    o[FOOT + 1:] = 0
    return o


def lean(c, k):
    """Ersatz-Angriff ohne eigene Bilder: Oberkörper in Blickrichtung neigen (k Pixel am Kopf)."""
    o = np.zeros_like(c)
    for y in range(CELL):
        s = int(round(k * max(0, FOOT - y) / 60.0))
        o[y] = np.roll(c[y], s, 0)
    return o


def graft(idle, walk, cut):
    """Gespiegelter Gang: Oberkörper aus dem Standbild (richtige Seite der Schulterplatte),
    darunter die laufenden Beine; der Kopf wippt wie im gespiegelten Bild mit."""
    top = lambda c: int(np.argmax(c[..., 3].any(1)))
    base = min(top(w) for w in walk)
    out = []
    for i, w in enumerate(walk):
        bob = top(w) - base + (1 if i % 3 == 1 else 0)
        y = FOOT - cut
        o = w.copy()
        o[:y] = 0
        o[bob:y] = idle[:y - bob]
        out.append(o)
    return out


def fist(c, x, y):
    """Nur die Faust (Finger) rund um den Handanker: liegt im Spiel über dem Waffengriff."""
    o = np.zeros_like(c)
    cx, cy = CELL // 2 + x, FOOT + y
    for dy in range(-3, 4):
        for dx in range(-3, 4):
            if dx * dx + dy * dy <= 8 and 0 <= cy + dy < CELL and 0 <= cx + dx < CELL:
                o[cy + dy, cx + dx] = c[cy + dy, cx + dx]
    return o


def frames(name, kind, d):
    fs = sorted(glob.glob(os.path.join(RAW, name, kind, d, "frame_*.png")))
    return [load(f) for f in fs]


def main():
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    for name, cfg in SETS.items():
        sheet = np.zeros((CELL * 8, CELL * COLS, 4), np.uint8)
        nwalk = natk = 1
        cells, moves = {}, {}
        strip = os.path.join(RAW, name, "strip.png")
        if os.path.exists(strip):
            # Einzelne Bildreihe (SpriteCook): gleiche Bilder für alle Richtungen
            im = Image.open(strip)
            w = im.height
            fr = []
            for i in range(im.width // w):
                im.crop((i * w, 0, i * w + w, w)).save("/tmp/_c8.png")
                fr.append(cell(load("/tmp/_c8.png"), 0, cfg.get("dy", 0)))
            for r in range(8):
                for c, f in {0: fr[0], 1: breathe(fr[0]), SIT: sit(fr[0]), WALK: fr[0], **{ATK + i: f for i, f in enumerate(fr[:9])}}.items():
                    sheet[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = f
            Image.fromarray(sheet).save(os.path.join(OUT, name + ".png"))
            meta[name] = {"cell": [CELL, CELL], "foot": FOOT, "walk": 1, "attack": min(9, len(fr)), "anchors": {}}
            print(name, "Bildreihe", len(fr))
            continue
        for r, d in enumerate(DIRS):
            idle = cell(load(os.path.join(RAW, name, "rotations", d + ".png")))
            cols = {0: idle, 1: breathe(idle), SIT: sit(idle)}
            walk = frames(name, "walk", d)
            mirrored = False
            if not walk and d in MIRROR:
                walk = [f[:, ::-1] for f in frames(name, "walk", MIRROR[d])]
                mirrored = True
            walk = [cell(f) for f in walk][cfg.get("walk_from", 0):] or [idle]
            if mirrored and "graft" in cfg:
                walk = graft(idle, walk, cfg["graft"])
            atk = [cell(f) for f in frames(name, "attack", d)]
            if atk and d in cfg.get("attack_order", {}):
                atk = [atk[i] for i in cfg["attack_order"][d]]
            if not atk:
                sx = [0, .7, 1, .7, 0, -.7, -1, -.7][r]
                sy = [1, .7, 0, -.7, -1, -.7, 0, .7][r]
                for i, (k, m) in enumerate([(0, 0), (-5, -2), (-7, -3), (6, 4), (9, 7), (7, 6), (4, 3), (0, 0)]):
                    vy, vx = int(round(sy * m * .5)), int(round(sx * m))
                    atk.append(np.roll(lean(idle, sx * k), (vy, vx), (0, 1)))
                    moves[(r, i)] = lambda x, y, k=k * sx, vx=vx, vy=vy: (x + int(round(k * -y / 60.0)) + vx, y + vy)
            nwalk, natk = len(walk), len(atk)
            for i, f in enumerate(walk):
                cols[WALK + i] = f
            for i, f in enumerate(atk):
                cols[ATK + i] = f
            for c, f in cols.items():
                cells[(r, c)] = f
                sheet[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = f
        Image.fromarray(sheet).save(os.path.join(OUT, name + ".png"))
        an = compute(name, cells, nwalk, natk, moves, CELL, FOOT, WALK, ATK, SIT)
        meta[name] = {"cell": [CELL, CELL], "foot": FOOT, "walk": nwalk, "attack": natk, "anchors": an,
                      "side": [SIDE.get(name, {}).get(d, 1) for d in SHORT]}
        if an:
            fs = np.zeros_like(sheet)
            for key, (x, y, _a, back) in an.items():
                d, c = key.split("_")
                r, c = SHORT.index(d), int(c)
                if not back:
                    fs[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = fist(cells[(r, c)], x, y)
            Image.fromarray(fs).save(os.path.join(OUT, name + "_fist.png"))
        print(name, "Gehen", nwalk, "Angriff", natk, "Anker", len(meta[name]["anchors"]))
    json.dump(meta, open(os.path.join(OUT, "sets.json"), "w"), indent=0)


if __name__ == "__main__":
    main()
