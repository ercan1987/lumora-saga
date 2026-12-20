#!/usr/bin/env python3
"""Waffen-Sprites im Stil der Charaktere (Pixelart, erdige Palette, dunkle Kontur).
Jede Waffe hat ein eigenes Bild: assets/weapons/<item_id>.png, Spitze zeigt nach OBEN,
Griff unten. weapons.json speichert den Drehpunkt (Hand) und die Halteart.

Eigene Waffen einfügen: PNG nach assets/weapons/<item_id>.png legen (Spitze nach oben,
1 Kunstpixel = 2 Bildpixel) und in weapons.json "px","py" (Griffpunkt in Bildpixeln) und
"hold" (blade, pole, bow, katar) eintragen. Ohne Eintrag gilt: Griff unten in der Mitte."""
import json, os
import numpy as np
from PIL import Image

OUT = "assets/weapons"
OL = (38, 28, 30)

STEEL = [(236, 240, 246), (196, 204, 216), (146, 154, 170), (98, 104, 120)]
DSTEEL = [(170, 176, 190), (120, 126, 142), (84, 88, 104), (56, 58, 72)]
WOOD = [(176, 124, 78), (140, 96, 58), (104, 70, 42), (74, 48, 30)]
DWOOD = [(118, 84, 60), (90, 62, 44), (66, 44, 32), (46, 30, 22)]
GOLD = [(252, 226, 130), (226, 182, 78), (180, 132, 48), (128, 88, 34)]
LEATH = [(150, 92, 58), (120, 70, 44), (90, 52, 34), (64, 36, 24)]
RED = [(250, 140, 90), (226, 82, 56), (170, 46, 40), (110, 28, 30)]
BLUE = [(190, 236, 255), (120, 196, 250), (70, 130, 220), (40, 76, 160)]
VIOLET = [(230, 190, 255), (180, 120, 240), (120, 70, 190), (76, 40, 130)]
GREEN = [(200, 250, 180), (120, 210, 110), (60, 150, 70), (30, 96, 46)]


class Art:
    def __init__(s, w, h):
        s.w, s.h = w, h
        s.a = np.zeros((h, w, 4), np.uint8)

    def px(s, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < s.w and 0 <= y < s.h:
            s.a[y, x, :3] = c
            s.a[y, x, 3] = 255

    def rect(s, x0, y0, x1, y1, c):
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                s.px(x, y, c)

    def shaded_col(s, x0, x1, y, pal):
        """Waagrechte Linie mit Licht links, Schatten rechts."""
        n = x1 - x0
        for x in range(x0, x1 + 1):
            t = 0 if n == 0 else (x - x0) / n
            s.px(x, y, pal[min(3, int(t * 3.2))] if n > 0 else pal[1])

    def disc(s, cx, cy, r, pal):
        for y in range(int(cy - r - 1), int(cy + r + 2)):
            for x in range(int(cx - r - 1), int(cx + r + 2)):
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if d <= r:
                    l = ((x - cx) + (y - cy)) / (2 * r + 0.01)
                    s.px(x, y, pal[0] if l < -0.35 else pal[1] if l < 0.05 else pal[2] if l < 0.4 else pal[3])

    def outline(s):
        m = s.a[..., 3] > 0
        out = np.zeros_like(m)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            out |= np.roll(np.roll(m, dy, 0), dx, 1)
        out &= ~m
        s.a[out] = (*OL, 255)

    def save(s, name, pivot, hold, glow=None):
        s.outline()
        im = Image.fromarray(s.a, "RGBA").resize((s.w * 2, s.h * 2), Image.NEAREST)
        im.save(os.path.join(OUT, name + ".png"))
        META[name] = {"px": pivot[0] * 2 + 1, "py": pivot[1] * 2 + 1, "hold": hold}
        if glow:
            META[name]["glow"] = glow


META = {}


def blade(a, cx, y_tip, y_base, half, pal, wave=0.0, curve=0.0, fuller=True):
    L = y_base - y_tip
    for y in range(y_tip, y_base + 1):
        t = (y - y_tip) / max(1, L)
        w = half if t > 0.18 else max(0, half * t / 0.18)
        off = curve * (1 - t) ** 2 * L * 0.35 + wave * np.sin(t * 14)
        x0 = int(round(cx - w + off)); x1 = int(round(cx + w + off))
        a.shaded_col(x0, x1, y, pal)
        if fuller and half >= 1.5 and 0.25 < t < 0.95:
            a.px(round(cx + off), y, pal[0])


def grip(a, cx, y0, y1, pal=LEATH, half=0):
    for y in range(y0, y1 + 1):
        a.shaded_col(cx - half, cx + half, y, pal if (y % 2 == 0) else [pal[1], pal[2], pal[3], pal[3]])


# ------------------------------------------------------------------ Dolche
def dagger(name, L, half, pal=STEEL, guard=GOLD, wave=0.0, curve=0.0, gem=None, glow=None):
    W, H = 11, L + 9
    a = Art(W, H)
    cx = 5
    blade(a, cx, 1, L, half, pal, wave, curve)
    a.rect(cx - 2, L + 1, cx + 2, L + 1, guard[1]); a.px(cx - 2, L + 1, guard[0])
    grip(a, cx, L + 2, L + 5)
    a.disc(cx, L + 7, 1, gem or guard)
    a.save(name, (cx, L + 4), "blade", glow)


# ------------------------------------------------------------------ Schwerter
def sword(name, L, half, pal=STEEL, guard=GOLD, grip_len=4, wave=0.0, curve=0.0, gw=3, gem=None, glow=None, runes=None):
    W, H = 15, L + grip_len + 6
    a = Art(W, H)
    cx = 7
    blade(a, cx, 1, L, half, pal, wave, curve)
    if runes:
        for y in range(5, L - 2, 3):
            a.px(cx, y, runes)
    for x in range(cx - gw, cx + gw + 1):
        a.px(x, L + 1, guard[1 if abs(x - cx) < gw else 2]); a.px(x, L + 2, guard[2])
    a.px(cx - gw, L + 1, guard[0])
    grip(a, cx, L + 3, L + 2 + grip_len)
    a.disc(cx, L + 4 + grip_len, 1.2, gem or guard)
    a.save(name, (cx, L + 3 + grip_len // 2), "blade", glow)


# ------------------------------------------------------------------ Stangen
def spear(name, L, head="spear", pal=STEEL, shaft=WOOD):
    W, H = 15, L + 4
    a = Art(W, H)
    cx = 7
    for y in range(10, L + 2):
        a.shaded_col(cx, cx + 1, y, shaft)
    if head == "spear":
        blade(a, cx + 0.5, 1, 10, 1.6, pal, fuller=False)
    elif head == "glaive":
        blade(a, cx + 0.5, 1, 11, 2.2, pal, curve=1.2, fuller=False)
    else:  # partisan
        blade(a, cx + 0.5, 1, 9, 1.6, pal, fuller=False)
        for i in range(4):
            a.px(cx - 1 - i, 8 + i // 2, pal[1]); a.px(cx + 2 + i, 8 + i // 2, pal[2])
    a.rect(cx - 1, 10, cx + 2, 11, GOLD[2]); a.px(cx - 1, 10, GOLD[1])
    for y in (L - 6, L - 4):
        a.rect(cx, y, cx + 1, y, LEATH[1])
    a.save(name, (cx, L - 5), "pole")


def mace(name, kind):
    W, H = 15, 22
    a = Art(W, H)
    cx = 7
    if kind == "club":
        for y in range(2, 20):
            hw = 2.6 - y * 0.09
            a.shaded_col(int(cx - hw), int(cx + hw), y, WOOD)
        a.px(cx - 1, 5, WOOD[3]); a.px(cx + 1, 9, WOOD[3])
        a.save(name, (cx, 17), "blade")
        return
    for y in range(7, 21):
        a.shaded_col(cx, cx + 1, y, DWOOD)
    for y in (17, 19):
        a.rect(cx, y, cx + 1, y, LEATH[0])
    if kind == "mace":
        for y in range(1, 8):
            hw = 3 if 2 < y < 7 else 2
            a.shaded_col(cx - hw + 1, cx + hw, y, STEEL)
        for y in (2, 4, 6):
            a.px(cx - 3, y, STEEL[1]); a.px(cx + 4, y, STEEL[3])
    else:
        a.disc(cx + 0.5, 4, 3.2, DSTEEL)
        for dx, dy in ((0, -5), (-5, 0), (5, 0), (-4, -4), (4, -4), (-4, 3), (4, 3)):
            a.px(cx + 0.5 + dx, 4 + dy, STEEL[0])
    a.save(name, (cx, 18), "blade")


def axe(name, kind):
    W, H = 19, 26
    a = Art(W, H)
    cx = 9
    top = 3 if kind != "hatchet" else 7
    for y in range(top, 25):
        a.shaded_col(cx, cx + 1, y, WOOD)
    heads = [(-1, 1)] if kind != "doubleaxe" else [(-1, 1), (1, 1)]
    for side, _ in heads:
        ry = top + 4
        size = 4 if kind == "hatchet" else 6
        for i in range(size + 1):
            h = 2 + i * 0.9
            x = cx - 1 - i if side < 0 else cx + 2 + i
            for y in range(int(ry - h), int(ry + h) + 1):
                a.px(x, y, STEEL[0] if i == size else STEEL[1] if y < ry else STEEL[2])
    a.rect(cx, top + 2, cx + 1, top + 6, DSTEEL[2])
    a.rect(cx, 21, cx + 1, 22, LEATH[0])
    a.save(name, (cx, 21), "pole" if kind == "doubleaxe" else "blade")


def rod(name, L, top, gem=None, glow=None):
    W, H = 15, L + 3
    a = Art(W, H)
    cx = 7
    for y in range(6, L + 1):
        bend = int(np.sin(y * 0.4) * 0.6) if top == "branch" else 0
        a.shaded_col(cx + bend, cx + 1 + bend, y, WOOD if top in ("branch", "wand") else DWOOD)
    if top == "branch":
        a.disc(cx + 0.5, 4, 2.3, WOOD)
        a.px(cx - 2, 2, GREEN[1]); a.px(cx + 3, 3, GREEN[2]); a.px(cx - 1, 1, GREEN[0])
    elif top == "wand":
        a.rect(cx - 1, 5, cx + 2, 6, GOLD[1])
        a.disc(cx + 0.5, 3, 2.1, gem)
    elif top == "arcane":
        for i in range(5):
            a.px(cx - 2 - (i > 2), 6 - i, GOLD[1]); a.px(cx + 3 + (i > 2), 6 - i, GOLD[2])
        a.disc(cx + 0.5, 3, 1.8, gem)
    else:  # crystal
        for y in range(0, 8):
            hw = [0.5, 1, 1.5, 2, 2.2, 2, 1.5, 1][y]
            a.shaded_col(int(cx + 0.5 - hw), int(cx + 0.5 + hw), y, gem)
        a.rect(cx - 2, 8, cx + 3, 8, GOLD[1])
    a.rect(cx, L - 5, cx + 1, L - 3, LEATH[1])
    a.save(name, (cx, L - 4), "pole", glow)


def bow(name, H2, pal=WOOD, string=(232, 226, 210), recurve=False, metal=None):
    W, H = 13, H2 * 2 + 3
    a = Art(W, H)
    cy = H2 + 1
    for i in range(-H2, H2 + 1):
        t = i / H2
        x = 4 + int(round(3.2 * (1 - t * t)))
        if recurve and abs(t) > 0.8:
            x -= 1
        a.shaded_col(x, x + 1, cy + i, pal)
        if metal and abs(t) > 0.85:
            a.px(x, cy + i, metal[1])
    for i in range(-H2 + 1, H2):
        a.px(3, cy + i, string)
    a.rect(6, cy - 2, 8, cy + 2, LEATH[1])
    a.save(name, (7, cy), "bow")


def crossbow(name):
    W, H = 21, 24
    a = Art(W, H)
    cx = 10
    for y in range(4, 22):
        a.shaded_col(cx, cx + 1, y, DWOOD)
    for i in range(-8, 9):
        yy = 5 + abs(i) * 0.25
        a.px(cx + i, yy, STEEL[1] if i < 0 else STEEL[2]); a.px(cx + i, yy + 1, STEEL[3])
    for i in range(-7, 8):
        a.px(cx + i, 8, (230, 224, 210))
    a.rect(cx, 1, cx + 1, 4, STEEL[0])
    a.save(name, (cx, 17), "bow")


def katar(name, pal=STEEL, accent=GOLD, L=12, glow=None, claw=False):
    W, H = 13, L + 9
    a = Art(W, H)
    cx = 6
    if claw:
        for k in (-2, 0, 2):
            for y in range(1, L):
                a.px(cx + k + (1 if y < 4 else 0) * (k // 2), y + abs(k), pal[1 if k <= 0 else 2])
    else:
        blade(a, cx, 1, L, 2.2, pal)
    for y in range(L + 1, L + 8):
        a.px(cx - 3, y, accent[1]); a.px(cx + 3, y, accent[2])
    a.rect(cx - 3, L + 1, cx + 3, L + 1, accent[1])
    a.rect(cx - 2, L + 4, cx + 2, L + 4, LEATH[1])
    a.save(name, (cx, L + 4), "katar", glow)




def knuckle(name, pal=STEEL, accent=LEATH, claws=0, spikes=False, glow=None):
    """Schlagring/Kralle: Griffbügel mit Fingerplatte, optional Krallen nach oben."""
    W, H = 13, 16 + claws
    a = Art(W, H)
    cx = 6
    top = claws + 1
    for y in range(top, top + 4):
        a.shaded_col(cx - 4, cx + 4, y, pal)
    if spikes:
        for k in (-3, 0, 3):
            a.px(cx + k, top - 1, pal[0])
    for k in (-3, 0, 3):
        for y in range(1, claws + 1):
            a.px(cx + k + (1 if y < claws // 2 else 0), y, pal[1] if k <= 0 else pal[2])
    a.rect(cx - 4, top + 4, cx - 3, top + 10, accent[1]); a.rect(cx + 3, top + 4, cx + 4, top + 10, accent[2])
    a.rect(cx - 2, top + 7, cx + 2, top + 8, accent[1])
    a.save(name, (cx, top + 7), "katar", glow)


def tome(name, cover, page=(236, 228, 204), gem=None, glow=None):
    W, H = 13, 16
    a = Art(W, H)
    for y in range(2, 14):
        a.shaded_col(2, 10, y, cover)
    for y in range(3, 13):
        a.px(10, y, page); a.px(9, y, page)
    a.rect(2, 2, 2, 13, GOLD[2])
    a.rect(4, 5, 7, 5, GOLD[1]); a.rect(4, 10, 7, 10, GOLD[1])
    if gem:
        a.disc(5.5, 7.5, 1.4, gem)
    a.save(name, (6, 12), "katar", glow)


def instrument(name, body=WOOD, L=18, harp=False, glow=None):
    W, H = 13, L + 3
    a = Art(W, H)
    cx = 6
    if harp:
        for y in range(1, L):
            a.px(cx - 3 + int(2 * np.sin(y / L * 3.1)), y, GOLD[1])
        for y in range(3, L):
            a.px(cx + 3, y, GOLD[2])
        for k in range(4):
            a.rect(cx - 2 + k, 4 + k, cx - 2 + k, L - 2, (236, 232, 220))
        a.rect(cx - 3, L - 1, cx + 3, L, GOLD[2])
        a.save(name, (cx, L - 3), "blade", glow)
        return
    neck = L - 9
    for y in range(1, neck):
        a.px(cx, y, DWOOD[1]); a.px(cx + 1, y, DWOOD[2])
    a.rect(cx - 1, 0, cx + 2, 2, DWOOD[0])
    a.disc(cx + 0.5, neck + 4, 4.2, body)
    a.disc(cx + 0.5, neck + 4, 1.2, [(40, 26, 20)] * 4)
    for y in range(2, neck + 6):
        a.px(cx, y, (236, 232, 220))
    a.save(name, (cx, neck + 2), "blade", glow)


def whip(name, pal=LEATH, handle=DWOOD, L=20, metal=None):
    W, H = 13, L + 3
    a = Art(W, H)
    cx = 6
    for y in range(L - 6, L + 1):
        a.shaded_col(cx, cx + 1, y, handle)
    a.rect(cx - 1, L - 7, cx + 2, L - 7, GOLD[1] if metal is None else metal[1])
    for y in range(1, L - 7):
        x = cx + int(round(2.5 * np.sin(y * 0.55)))
        a.px(x, y, pal[1] if metal is None else metal[1]); a.px(x + 1, y, pal[2] if metal is None else metal[2])
    a.save(name, (cx, L - 3), "blade")


def main():
    os.makedirs(OUT, exist_ok=True)
    dagger("wp_knife", 7, 1.2)
    dagger("wp_stiletto", 10, 0.9, guard=DSTEEL)
    dagger("wp_kris", 10, 1.3, wave=0.7, guard=GOLD, gem=RED)
    dagger("wp_moondagger", 10, 1.4, pal=BLUE, curve=1.4, guard=VIOLET, gem=BLUE, glow=[0.5, 0.75, 1.0])
    sword("wp_shortsword", 12, 1.6)
    sword("wp_saber", 14, 1.4, curve=1.6, guard=GOLD, gw=2)
    sword("wp_broadsword", 15, 2.4, gw=4, guard=DSTEEL)
    sword("wp_runesword", 16, 2.0, guard=VIOLET, gem=VIOLET, runes=(160, 230, 255), glow=[0.55, 0.85, 1.0])
    sword("wp_greatsword", 21, 2.6, grip_len=6, gw=5)
    sword("wp_flamberge", 21, 2.2, pal=RED, grip_len=6, gw=5, wave=0.8, guard=GOLD, gem=RED, glow=[1.0, 0.5, 0.25])
    spear("wp_spear", 30, "spear")
    spear("wp_glaive", 31, "glaive")
    spear("wp_partisan", 32, "partisan", shaft=DWOOD)
    mace("wp_club", "club")
    mace("wp_mace", "mace")
    mace("wp_morningstar", "star")
    axe("wp_hatchet", "hatchet")
    axe("wp_battleaxe", "battleaxe")
    axe("wp_doubleaxe", "doubleaxe")
    rod("wp_rod", 22, "branch")
    rod("wp_wand", 18, "wand", gem=RED)
    rod("wp_arcane", 27, "arcane", gem=VIOLET, glow=[0.75, 0.5, 1.0])
    rod("wp_crystalstaff", 29, "crystal", gem=BLUE, glow=[0.55, 0.85, 1.0])
    bow("wp_bow", 9)
    bow("wp_compbow", 10, pal=DWOOD, recurve=True, metal=GOLD)
    bow("wp_longbow", 13)
    crossbow("wp_crossbow")
    bow("wp_warbow", 12, pal=DWOOD, recurve=True, metal=DSTEEL)
    katar("wp_jur")
    katar("wp_clawkatar", claw=True, accent=DSTEEL)
    katar("wp_stormkatar", pal=BLUE, accent=GOLD, glow=[0.6, 0.85, 1.0])
    knuckle("wp_waghnak", claws=5, pal=STEEL)
    knuckle("wp_knuckle", pal=DSTEEL)
    knuckle("wp_studded", pal=STEEL, spikes=True, accent=DWOOD)
    knuckle("wp_claw", claws=7, pal=RED, accent=GOLD, glow=[1.0, 0.5, 0.3])
    tome("wp_book", [(160, 70, 60), (130, 50, 46), (100, 36, 36), (70, 24, 26)])
    tome("wp_tome", [(70, 110, 170), (50, 84, 140), (36, 60, 110), (24, 40, 80)], gem=BLUE)
    tome("wp_grimoire", [(120, 70, 170), (94, 50, 140), (70, 34, 110), (48, 22, 80)], gem=VIOLET, glow=[0.75, 0.5, 1.0])
    instrument("wp_violin", L=17)
    instrument("wp_lute", body=[(220, 160, 90), (190, 130, 70), (150, 100, 52), (110, 70, 36)], L=20)
    instrument("wp_harp", L=20, harp=True, glow=[1.0, 0.9, 0.55])
    whip("wp_rope")
    whip("wp_lariat", pal=RED, L=22)
    whip("wp_wire", metal=STEEL, L=22)
    json.dump(META, open(os.path.join(OUT, "weapons.json"), "w"), indent=1)
    print(len(META), "Waffen erzeugt")


if __name__ == "__main__":
    main()
