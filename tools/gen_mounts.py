#!/usr/bin/env python3
"""Peco (Reittier der Ritter) und Jägerfalke als Pixelart im Stil der Monster v3.

Peco: Bogen mit 6 Spalten (idle0, idle1, lauf0-3) x 3 Zeilen (unten, links, oben) – rechts = gespiegelt.
Zwei Ebenen: peco_back.png (hinter dem Reiter) und peco_front.png (vor dem Reiter, z.B. Hals/Kopf).
Falke: falcon.png, 2 Bilder (Flügel oben/unten), Blick nach links."""
import json, math, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from gen_mobs3 import Pic, ramp, P  # noqa: E402

OUT = "assets/mounts"
FW, FH = 120, 112
GROUND = 106
SEAT = {"down": (60, 50), "left": (66, 47), "up": (60, 50)}  # Sitzpunkt des Reiters

YEL = ramp((246, 202, 72))
YEL_D = ramp((214, 160, 50))
CREAM = ramp((250, 236, 190))
ORANGE = ramp((236, 132, 40))
RED = ramp((196, 46, 44))
GOLD = ramp((236, 196, 80))
LEATHER = ramp((130, 82, 48))
STEEL = ramp((180, 190, 210))


def legs_side(p, f, walk, hip_x, hip_y):
    # zwei lange Laufvogelbeine, hinteres dunkler
    ph = [0, 1, 0, -1][f] if walk else 0
    for i, (dx, rmp) in enumerate(((5, ORANGE[:2] + ORANGE[1:4]), (-3, ORANGE))):
        sw = (ph if i == 0 else -ph) * 7
        kx, ky = hip_x + dx + sw * 0.4 + 4, hip_y + 14
        fx, fy = hip_x + dx + sw - 2, GROUND - 2 - (2 if walk and ((f + i) % 2 == 0) and ph != 0 else 0)
        p.limb(hip_x + dx, hip_y, kx, ky, 5.0, 3.4, YEL_D if i == 0 else YEL)
        p.limb(kx, ky, fx, fy, 2.8, 2.0, rmp)
        p.limb(fx, fy, fx - 7, fy + 1, 1.6, 1.2, rmp)
        p.limb(fx, fy, fx + 3, fy + 1, 1.3, 1.0, rmp)


def saddle_side(p, cx, cy):
    p.poly([(cx - 14, cy - 2), (cx + 13, cy - 3), (cx + 16, cy + 16), (cx - 16, cy + 17)], RED, base=0.6)
    for x in range(cx - 15, cx + 16):
        p.px(x, cy + 16, GOLD[3])
        p.px(x, cy + 15, GOLD[2])
    p.ball(cx, cy - 2, 10, 4, LEATHER, 0.35, False)
    p.limb(cx - 8, cy - 4, cx - 9, cy - 8, 1.5, 1.5, LEATHER)
    p.limb(cx + 2, cy + 4, cx + 2, cy + 22, 0.9, 0.9, LEATHER)
    p.ball(cx + 2, cy + 23, 2.5, 2, STEEL, 0.4, False)


def peco_left(back, front, f, walk):
    bob = [0, 1, 0, 1][f] if walk else (f % 2)
    by = 58 + bob
    # Schwanzfedern (hinten rechts)
    for k, (dx, dy) in enumerate(((22, -14), (26, -6), (24, 2))):
        back.limb(82, by - 4, 82 + dx, by + dy - 6, 4.5, 2.5, CREAM if k == 1 else YEL)
    legs_side(back, f, walk, 64, by + 14)
    back.ball(64, by, 28, 19, YEL, 0.28)
    back.ball(56, by + 8, 19, 9, CREAM, 0.45, False)
    # Flügel angelegt
    back.ball(70, by - 1, 13, 8, YEL_D, 0.3, False, -0.2)
    for i in range(3):
        back.limb(64 + i * 5, by + 3, 76 + i * 5, by + 6 - i, 1.4, 1.0, YEL_D[:1] + YEL_D[:4])
    saddle_side(back, 66, by - 12)
    # Hals + Kopf vor dem Reiter
    nk = by - 8
    front.limb(46, nk, 34, nk - 26 - bob, 7.5, 5.5, YEL)
    front.limb(43, nk + 2, 32, nk - 22 - bob, 3.5, 2.5, CREAM)
    hy = nk - 34 - bob
    front.ball(31, hy, 10, 8.5, YEL, 0.3)
    front.poly([(24, hy - 2), (9, hy + 3), (24, hy + 6)], ORANGE, base=0.55)
    front.poly([(22, hy + 3), (11, hy + 4), (22, hy + 7)], ORANGE[:3], base=0.4)
    front.eye(28, hy - 2, 1.9, (40, 30, 40))
    for k, (ex, ey) in enumerate(((40, hy - 12), (44, hy - 6), (37, hy - 16))):
        front.limb(34, hy - 5, ex + (f % 2), ey, 2.4, 1.2, ORANGE if k != 1 else YEL_D)
    # Zügel
    for t in np.linspace(0, 1, 14):
        x = 25 + (60 - 25) * t
        y = hy + 4 + (by - 14 - hy - 4) * t + math.sin(t * math.pi) * 6
        front.px(x, y, (90, 50, 30))


def peco_down(back, front, f, walk):
    bob = [0, 1, 0, 1][f] if walk else (f % 2)
    by = 60 + bob
    ph = [0, 1, 0, -1][f] if walk else 0
    for i, x in enumerate((50, 70)):
        lift = (ph if i == 0 else -ph) * 3
        back.limb(x, by + 14, x + (-2 if i == 0 else 2), by + 28 - lift, 5.0, 3.6, YEL_D)
        back.limb(x + (-2 if i == 0 else 2), by + 28 - lift, x + (-2 if i == 0 else 2), GROUND - 2 - abs(lift), 2.8, 2.1, ORANGE)
        fx = x + (-2 if i == 0 else 2)
        back.limb(fx, GROUND - 2 - abs(lift), fx, GROUND + 2 - abs(lift), 2.0, 1.6, ORANGE)
        back.limb(fx, GROUND - 2 - abs(lift), fx - 4, GROUND + 1 - abs(lift), 1.3, 1.0, ORANGE)
        back.limb(fx, GROUND - 2 - abs(lift), fx + 4, GROUND + 1 - abs(lift), 1.3, 1.0, ORANGE)
    back.ball(60, by, 26, 21, YEL, 0.28)
    back.ball(60, by + 8, 15, 10, CREAM, 0.45, False)
    # Decke links/rechts
    for side in (-1, 1):
        x0 = 60 + side * 16
        back.poly([(x0 - 6, by - 10), (x0 + 6, by - 10), (x0 + 7 * side + 1, by + 10), (x0 - 7 + side, by + 10)], RED, base=0.6)
        for x in range(int(x0 - 7), int(x0 + 8)):
            back.px(x, by + 10, GOLD[3])
    back.ball(60, by - 10, 11, 5, LEATHER, 0.35, False)
    # Hals + Kopf vor dem Reiter
    front.ball(60, by - 4, 9, 8, CREAM, 0.4, False)
    front.limb(60, by - 8, 60, by - 30 - bob, 7.5, 6.0, YEL)
    front.limb(60, by - 8, 60, by - 28 - bob, 3.5, 3.0, CREAM)
    hy = by - 40 - bob
    front.ball(60, hy, 10, 9, YEL, 0.3)
    front.poly([(54, hy + 2), (66, hy + 2), (60, hy + 13)], ORANGE, base=0.55)
    front.eye(55, hy - 2, 1.8, (40, 30, 40))
    front.eye(65, hy - 2, 1.8, (40, 30, 40))
    for k, ex in enumerate((52, 60, 68)):
        front.limb(60, hy - 6, ex + (f % 2) * (1 if k else -1), hy - 17 + abs(k - 1) * 3, 2.3, 1.2, ORANGE if k == 1 else YEL_D)


def peco_up(back, front, f, walk):
    bob = [0, 1, 0, 1][f] if walk else (f % 2)
    by = 60 + bob
    ph = [0, 1, 0, -1][f] if walk else 0
    # Hals + Kopf hinter dem Reiter
    back.limb(60, by - 8, 60, by - 30 - bob, 7.5, 6.0, YEL)
    hy = by - 40 - bob
    back.ball(60, hy, 10, 9, YEL, 0.3)
    for k, ex in enumerate((52, 60, 68)):
        back.limb(60, hy - 4, ex + (f % 2) * (1 if k else -1), hy - 16 + abs(k - 1) * 3, 2.4, 1.3, ORANGE if k == 1 else YEL_D)
    for i, x in enumerate((50, 70)):
        lift = (ph if i == 0 else -ph) * 3
        fx = x + (-2 if i == 0 else 2)
        back.limb(x, by + 14, fx, by + 28 - lift, 5.0, 3.6, YEL_D)
        back.limb(fx, by + 28 - lift, fx, GROUND - 2 - abs(lift), 2.8, 2.1, ORANGE)
        back.limb(fx, GROUND - 2 - abs(lift), fx, GROUND + 1 - abs(lift), 2.0, 1.5, ORANGE)
    back.ball(60, by, 26, 21, YEL, 0.28)
    for side in (-1, 1):
        x0 = 60 + side * 16
        back.poly([(x0 - 6, by - 10), (x0 + 6, by - 10), (x0 + 7 * side + 1, by + 10), (x0 - 7 + side, by + 10)], RED, base=0.6)
        for x in range(int(x0 - 7), int(x0 + 8)):
            back.px(x, by + 10, GOLD[3])
    back.ball(60, by - 10, 11, 5, LEATHER, 0.35, False)
    # Schwanzbüschel vor dem Reiter (zum Betrachter)
    for k, (dx, dy, r) in enumerate(((-9, 6, 7), (9, 6, 7), (0, 9, 8), (-4, 14, 6), (5, 14, 6))):
        front.ball(60 + dx, by + dy, r, r * 0.8, CREAM if k % 2 else YEL, 0.35, False)


def sheet():
    os.makedirs(OUT, exist_ok=True)
    rows = [("down", peco_down), ("left", peco_left), ("up", peco_up)]
    cols = [(0, False), (1, False), (0, True), (1, True), (2, True), (3, True)]
    out = {"back": Image.new("RGBA", (FW * len(cols), FH * 3)), "front": Image.new("RGBA", (FW * len(cols), FH * 3))}
    for r, (name, fn) in enumerate(rows):
        for c, (f, walk) in enumerate(cols):
            back = Pic(FW, FH)
            front = Pic(FW, FH)
            fn(back, front, f, walk)
            back.outline()
            front.outline()
            out["back"].paste(back.img(), (c * FW, r * FH))
            out["front"].paste(front.img(), (c * FW, r * FH))
    out["back"].save(os.path.join(OUT, "peco_back.png"))
    out["front"].save(os.path.join(OUT, "peco_front.png"))
    json.dump({"fw": FW, "fh": FH, "ground": GROUND, "seat": SEAT, "cols": len(cols)}, open(os.path.join(OUT, "peco.json"), "w"))


def falcon():
    frames = []
    for f in (0, 1):
        p = Pic(34, 28)
        wing = ramp((150, 120, 90))
        body = ramp((176, 140, 100))
        # Schwanz
        p.poly([(22, 15), (32, 19), (31, 23), (21, 18)], ramp((120, 92, 70)), base=0.5)
        # hinterer Flügel
        if f == 0:
            p.poly([(16, 12), (26, 1), (29, 4), (21, 14)], ramp((120, 96, 72)), base=0.5)
        else:
            p.poly([(16, 14), (27, 21), (25, 24), (16, 17)], ramp((120, 96, 72)), base=0.5)
        p.ball(17, 15, 8, 5.5, body, 0.3)
        p.ball(15, 17, 5, 3, ramp((236, 226, 200)), 0.5, False)
        p.ball(9, 11, 5, 4.5, ramp((90, 80, 76)), 0.3)
        p.poly([(5, 11), (1, 13), (5, 14)], ramp((240, 196, 70)), base=0.6)
        p.eye(8, 10, 1.3, (30, 24, 20), white=False, glow=(250, 210, 80))
        # vorderer Flügel
        if f == 0:
            p.poly([(14, 13), (20, 0), (24, 2), (20, 15)], wing, base=0.6)
            for k in range(3):
                p.px(19 + k, 1 + k * 3, (90, 70, 56))
        else:
            p.poly([(13, 15), (22, 25), (19, 27), (12, 18)], wing, base=0.55)
        q = Pic(38, 32)
        q.a[2:30, 2:36] = p.a
        q.outline()
        frames.append(q.img())
    s = Image.new("RGBA", (76, 32))
    s.paste(frames[0], (0, 0))
    s.paste(frames[1], (38, 0))
    s.save(os.path.join(OUT, "falcon.png"))


if __name__ == "__main__":
    sheet()
    falcon()
    print("Peco und Falke erzeugt")
