#!/usr/bin/env python3
"""Erzeugt die komplette Pixelgrafik für Lumora Saga (eigene Designs).
Alles wird auf kleiner Leinwand gezeichnet, automatisch umrandet und 2x hochskaliert."""
import os, math, random, json
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets")
OUTLINE = (28, 20, 34, 255)
SCALE = 2


def rgba(c, a=255):
    return (c[0], c[1], c[2], a) if len(c) == 3 else c


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def mix(a, b, t):
    return tuple(int(a[i] * (1 - t) + b[i] * t) for i in range(3)) + (255,)


class C:
    def __init__(s, w, h):
        s.w, s.h = w, h
        s.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        s.p = s.im.load()

    def px(s, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < s.w and 0 <= y < s.h and c is not None:
            s.p[x, y] = rgba(c)

    def get(s, x, y):
        if 0 <= x < s.w and 0 <= y < s.h:
            return s.p[x, y]
        return (0, 0, 0, 0)

    def rect(s, x0, y0, x1, y1, c):
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                s.px(x, y, c)

    def hline(s, x0, x1, y, c):
        s.rect(x0, y, x1, y, c)

    def vline(s, x, y0, y1, c):
        s.rect(x, y0, x, y1, c)

    def blob(s, cx, cy, rx, ry, c, light=True):
        """Gefüllte Ellipse mit Licht oben links."""
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                d = dx * dx + dy * dy
                if d <= 1.0:
                    if light:
                        l = -dx * 0.45 - dy * 0.6
                        f = 1.0 + 0.28 * l
                        if d > 0.72 and (dx + dy) > 0.3:
                            f *= 0.82
                        s.px(x, y, shade(c, f))
                    else:
                        s.px(x, y, c)

    def line(s, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n + 1):
            t = i / max(1, n)
            s.px(round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), c)

    def outline(s, col=OUTLINE):
        src = s.im.copy().load()
        for y in range(s.h):
            for x in range(s.w):
                if src[x, y][3] == 0:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        xx, yy = x + dx, y + dy
                        if 0 <= xx < s.w and 0 <= yy < s.h and src[xx, yy][3] > 0 and src[xx, yy] != col:
                            s.p[x, y] = col
                            break
        return s

    def mirror(s):
        n = C(s.w, s.h)
        n.im = s.im.transpose(Image.FLIP_LEFT_RIGHT)
        n.p = n.im.load()
        return n

    def scaled(s, k=SCALE):
        return s.im.resize((s.w * k, s.h * k), Image.NEAREST)


def save(img, *path):
    full = os.path.join(ROOT, *path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    img.save(full)


def sheet(frames, cols):
    fw, fh = frames[0].size
    rows = math.ceil(len(frames) / cols)
    im = Image.new("RGBA", (fw * cols, fh * rows), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        im.paste(f, ((i % cols) * fw, (i // cols) * fh))
    return im


# ---------------------------------------------------------------- Figuren
SKIN = (250, 214, 180)
SKIN_D = (222, 170, 140)
EYE = (40, 30, 60)
JOBS = {
    #            main            second          accent          hat         weapon   robe
    "novice":   ((214, 180, 120), (120, 86, 60), (240, 230, 200), None, "knife", False),
    "swordman": ((80, 110, 170), (150, 156, 170), (200, 60, 50), "band", "sword", False),
    "mage":     ((120, 70, 160), (80, 50, 110), (240, 200, 90), "pointy", "rod", True),
    "archer":   ((80, 140, 70), (130, 96, 60), (220, 200, 120), "feather", "bow", False),
    "acolyte":  ((230, 230, 240), (70, 100, 180), (240, 210, 90), "cap", "mace", True),
    "thief":    ((70, 64, 84), (46, 40, 56), (200, 50, 60), "bandana", "dagger", False),
    "merchant": ((196, 128, 64), (110, 76, 50), (240, 220, 140), "merchcap", "axe", False),
    "knight":   ((170, 176, 196), (50, 80, 160), (230, 200, 80), "helm", "bigsword", False),
    "wizard":   ((40, 54, 130), (24, 30, 80), (240, 200, 80), "tallhat", "staff", True),
    "hunter":   ((60, 110, 60), (150, 110, 70), (230, 230, 230), "hunterhat", "bigbow", False),
    "priest":   ((245, 245, 250), (200, 50, 60), (240, 200, 80), "mitre", "mace", True),
    "assassin": ((50, 40, 70), (130, 30, 50), (200, 200, 210), "mask", "katar", False),
    "blacksmith": ((140, 90, 60), (190, 60, 40), (120, 120, 130), "goggles", "hammer", False),
}
NPCS = {
    "npc_elder":  ((120, 60, 50), (200, 180, 120), (240, 220, 120), "none", "staff", True),
    "npc_shop":   ((60, 140, 140), (240, 230, 210), (200, 80, 80), "none", None, False),
    "npc_smith":  ((100, 70, 50), (60, 60, 70), (200, 120, 50), "none", "hammer", False),
    "npc_guide":  ((200, 70, 110), (250, 240, 245), (250, 200, 220), "none", None, True),
    "npc_guard":  ((160, 165, 180), (180, 50, 50), (230, 200, 80), "helm", "spear", False),
    "npc_healer": ((240, 240, 250), (90, 170, 120), (240, 200, 80), "none", "rod", True),
}

FW, FH = 22, 30  # Kunst-Frame


def draw_weapon(c, kind, x, y, pose, dirn):
    """Waffe an Handposition. pose: 'hold' oder 'swing'."""
    M = (190, 196, 210)
    W = (130, 86, 50)
    G = (230, 190, 70)
    if kind is None:
        return
    sx = 1 if dirn != "left" else -1
    if kind in ("knife", "dagger"):
        if pose == "swing":
            for i in range(4):
                c.px(x + sx * (1 + i), y - 1 + i // 2, M)
        else:
            c.vline(x, y + 1, y + 3, M)
        c.px(x, y, W)
    elif kind in ("sword", "bigsword"):
        L = 7 if kind == "sword" else 9
        if pose == "swing":
            for i in range(L):
                c.px(x + sx * (1 + i), y - 2 + i // 3, M)
                c.px(x + sx * (1 + i), y - 3 + i // 3, shade(M, 1.15))
            c.vline(x, y - 1, y + 1, G)
        else:
            c.vline(x, y - L + 1, y - 1, M)
            c.vline(x + 1, y - L + 2, y - 1, shade(M, 0.8))
            c.hline(x - 1, x + 2, y, G)
    elif kind in ("rod", "staff"):
        L = 10 if kind == "rod" else 12
        top = y - L + 3
        if pose == "swing":
            c.line(x, y + 2, x + sx * 6, y - 6, W)
            c.blob(x + sx * 6, y - 7, 1.6, 1.6, (120, 200, 255) if kind == "staff" else G)
        else:
            c.vline(x, top, y + 3, W)
            c.blob(x + 0.5, top - 1, 1.6, 1.6, (120, 200, 255) if kind == "staff" else G)
    elif kind in ("bow", "bigbow"):
        h = 5 if kind == "bow" else 7
        bx = x + sx * 1
        for i in range(-h, h + 1):
            off = int(round(2 * math.cos(i / h * 1.4)))
            c.px(bx + sx * off, y + i, W)
        c.vline(bx, y - h + 1, y + h - 1, (230, 230, 230))
        if pose == "swing":
            c.hline(min(bx, bx + sx * 6), max(bx, bx + sx * 6), y, (200, 190, 160))
    elif kind in ("mace", "hammer"):
        if pose == "swing":
            c.line(x, y, x + sx * 4, y - 4, W)
            c.rect(min(x + sx * 4, x + sx * 6), y - 7, max(x + sx * 4, x + sx * 6), y - 4, M if kind == "hammer" else G)
        else:
            c.vline(x, y - 4, y + 1, W)
            c.rect(x - 1, y - 7, x + 1 + (1 if kind == "hammer" else 0), y - 5, M if kind == "hammer" else G)
    elif kind == "axe":
        if pose == "swing":
            c.line(x, y, x + sx * 4, y - 4, W)
            c.rect(min(x + sx * 4, x + sx * 6), y - 7, max(x + sx * 4, x + sx * 6), y - 3, M)
        else:
            c.vline(x, y - 5, y + 1, W)
            c.rect(x + 1, y - 6, x + 3, y - 3, M)
    elif kind == "katar":
        if pose == "swing":
            c.rect(min(x, x + sx * 5), y - 1, max(x, x + sx * 5), y, M)
            c.px(x + sx * 6, y, M)
        else:
            c.vline(x, y + 1, y + 4, M)
            c.px(x, y + 5, M)
    elif kind == "spear":
        c.vline(x, y - 10, y + 4, W)
        c.vline(x, y - 13, y - 11, M)


def draw_hat(c, hat, dirn, hx, hy, colors):
    main, sec, acc = colors[0], colors[1], colors[2]
    if hat in (None, "none"):
        return
    if hat == "band":
        c.hline(hx + 0, hx + 11, hy + 4, acc)
        if dirn != "down":
            c.px(hx + (11 if dirn == "left" else 6), hy + 5, acc)
    elif hat == "pointy" or hat == "tallhat":
        tall = 7 if hat == "pointy" else 9
        col = main if hat == "pointy" else sec
        c.rect(hx - 1, hy + 2, hx + 12, hy + 3, shade(col, 0.9))
        for i in range(tall):
            w = max(0, 5 - i * 5 // tall)
            tip = 2 if dirn != "left" else -2
            cx = hx + 5.5 + (i * tip / tall)
            c.hline(int(cx - w), int(cx + w), hy + 1 - i, col)
        c.hline(hx + 1, hx + 10, hy + 2, acc)
    elif hat == "feather":
        c.rect(hx + 0, hy + 0, hx + 11, hy + 3, sec)
        c.line(hx + 9, hy + 1, hx + 13, hy - 4, (240, 70, 60))
        c.line(hx + 10, hy + 1, hx + 14, hy - 3, (250, 120, 100))
    elif hat == "cap":
        c.rect(hx + 1, hy + 0, hx + 10, hy + 2, sec)
        c.hline(hx + 2, hx + 9, hy - 1, sec)
        c.px(hx + 5, hy + 1, acc)
        c.px(hx + 6, hy + 1, acc)
    elif hat == "bandana":
        c.rect(hx + 0, hy + 0, hx + 11, hy + 3, acc)
        c.hline(hx + 1, hx + 10, hy - 1, acc)
        if dirn != "left":
            c.px(hx + 12, hy + 4, acc); c.px(hx + 13, hy + 5, acc)
    elif hat == "merchcap":
        c.rect(hx + 0, hy + 0, hx + 11, hy + 3, acc)
        c.hline(hx + 1, hx + 10, hy - 1, acc)
        if dirn == "down":
            c.hline(hx + 0, hx + 11, hy + 4, sec)
        elif dirn == "left":
            c.hline(hx - 2, hx + 4, hy + 4, sec)
    elif hat == "helm":
        c.rect(hx - 1, hy - 1, hx + 12, hy + 5, (180, 186, 200))
        c.hline(hx, hx + 11, hy - 2, (210, 214, 226))
        if dirn != "up":
            c.rect(hx + 1, hy + 6, hx + 10, hy + 6, (150, 156, 170))
        c.vline(hx + 5, hy - 4, hy - 2, acc)
        c.vline(hx + 6, hy - 4, hy - 2, acc)
    elif hat == "hunterhat":
        c.rect(hx - 1, hy + 2, hx + 12, hy + 3, sec)
        c.rect(hx + 1, hy - 1, hx + 10, hy + 1, sec)
        c.line(hx + 2, hy - 1, hx - 2, hy - 5, acc)
    elif hat == "mitre":
        c.rect(hx + 2, hy - 3, hx + 9, hy + 2, main)
        c.hline(hx + 3, hx + 8, hy - 4, main)
        c.vline(hx + 5, hy - 3, hy + 1, acc); c.vline(hx + 6, hy - 3, hy + 1, acc)
        c.hline(hx + 4, hx + 7, hy - 1, acc)
    elif hat == "mask":
        if dirn == "down":
            c.rect(hx + 1, hy + 9, hx + 10, hy + 11, sec)
        elif dirn == "left":
            c.rect(hx + 0, hy + 9, hx + 6, hy + 11, sec)
        c.hline(hx + 0, hx + 11, hy + 3, sec)
    elif hat == "goggles":
        c.hline(hx + 0, hx + 11, hy + 3, (60, 50, 40))
        if dirn == "down":
            c.rect(hx + 2, hy + 2, hx + 4, hy + 4, (120, 200, 230))
            c.rect(hx + 7, hy + 2, hx + 9, hy + 4, (120, 200, 230))
        elif dirn == "left":
            c.rect(hx + 1, hy + 2, hx + 3, hy + 4, (120, 200, 230))


def draw_char(colors, dirn, frame, layer):
    """layer: body | hair | hat. frame: idle, walk1, walk2, attack, sit"""
    main, sec, acc, hat, weapon, robe = colors
    c = C(FW, FH)
    sit = frame == "sit"
    by = 4 if sit else 0  # Absenken
    bob = -1 if frame in ("walk1", "walk2") else 0
    hx, hy = 5, 5 + by + bob  # Kopf oben links (12x11)
    if layer == "body":
        # Beine
        if not sit:
            if dirn in ("down", "up"):
                l_off = -1 if frame == "walk1" else 0
                r_off = -1 if frame == "walk2" else 0
                if not robe:
                    c.rect(8, 22 + l_off, 9, 26 + l_off, sec)
                    c.rect(12, 22 + r_off, 13, 26 + r_off, sec)
                c.rect(7, 27 + l_off, 9, 27 + l_off, (70, 50, 40))
                c.rect(12, 27 + r_off, 14, 27 + r_off, (70, 50, 40))
            else:
                if frame == "walk1":
                    legs = [(7, 0), (12, 0)]
                elif frame == "walk2":
                    legs = [(9, 0), (11, 0)]
                else:
                    legs = [(9, 0), (11, 0)]
                for lx, _ in legs:
                    if not robe:
                        c.rect(lx, 22, lx + 1, 26, sec)
                    c.rect(lx - 1, 27, lx + 1, 27, (70, 50, 40))
        else:
            if dirn == "up":
                c.rect(7, 26, 14, 27, (70, 50, 40))
            else:
                c.rect(6, 25, 15, 26, sec if not robe else main)
                c.rect(5, 27, 8, 27, (70, 50, 40))
                c.rect(13, 27, 16, 27, (70, 50, 40))
        # Torso
        ty = 15 + by + bob
        bottom = 24 + by + bob if robe else 21 + by + bob
        if sit and robe:
            bottom = 25
        if dirn in ("down", "up"):
            c.rect(7, ty, 14, bottom, main)
            c.rect(7, ty, 7, bottom, shade(main, 1.12))
            c.rect(14, ty, 14, bottom, shade(main, 0.8))
            if robe:
                c.hline(6, 15, bottom, shade(main, 0.75))
                if dirn == "down":
                    c.vline(10, ty + 1, bottom, acc)
                    c.vline(11, ty + 1, bottom, acc)
            else:
                c.hline(7, 14, 20 + by + bob, sec)
                if dirn == "down":
                    c.px(10, 20 + by + bob, acc); c.px(11, 20 + by + bob, acc)
            if dirn == "down":
                c.hline(9, 12, ty, acc)
        else:
            c.rect(8, ty, 13, bottom, main)
            c.rect(13, ty, 13, bottom, shade(main, 0.8))
            if robe:
                c.hline(7, 14, bottom, shade(main, 0.75))
            else:
                c.hline(8, 13, 20 + by + bob, sec)
        # Arme
        ay = 15 + by + bob
        attack = frame == "attack"
        if dirn in ("down", "up"):
            c.rect(5, ay, 6, ay + 4, shade(main, 0.9))
            c.px(5, ay + 5, SKIN); c.px(6, ay + 5, SKIN)
            if attack and dirn == "down":
                c.rect(15, ay + 1, 17, ay + 2, shade(main, 0.9))
                c.px(18, ay + 2, SKIN)
                hand = (18, ay + 2)
            else:
                c.rect(15, ay, 16, ay + 4, shade(main, 0.9))
                c.px(15, ay + 5, SKIN); c.px(16, ay + 5, SKIN)
                hand = (16, ay + 5)
        else:  # left
            if attack:
                c.rect(4, ay + 1, 9, ay + 2, shade(main, 0.9))
                c.px(3, ay + 2, SKIN)
                hand = (3, ay + 2)
            else:
                c.rect(10, ay, 11, ay + 4, shade(main, 0.9))
                c.px(10, ay + 5, SKIN); c.px(11, ay + 5, SKIN)
                hand = (10, ay + 5)
        # Kopf
        c.rect(hx + 1, hy, hx + 10, hy + 10, SKIN)
        c.rect(hx, hy + 1, hx + 11, hy + 9, SKIN)
        c.hline(hx + 1, hx + 10, hy + 10, SKIN_D)
        if dirn == "down":
            for ex in (hx + 2, hx + 8):
                c.rect(ex, hy + 5, ex + 1, hy + 7, EYE)
                c.px(ex, hy + 5, (255, 255, 255))
            c.px(hx + 1, hy + 8, (250, 170, 160)); c.px(hx + 10, hy + 8, (250, 170, 160))
            c.px(hx + 5, hy + 9, (180, 100, 90)); c.px(hx + 6, hy + 9, (180, 100, 90))
        elif dirn == "left":
            c.rect(hx + 1, hy + 5, hx + 2, hy + 7, EYE)
            c.px(hx + 1, hy + 5, (255, 255, 255))
            c.px(hx + 1, hy + 9, (180, 100, 90))
        if weapon and dirn != "up":
            draw_weapon(c, weapon, hand[0], hand[1], "swing" if attack else "hold", dirn)
        elif weapon and dirn == "up":
            # Waffe hinter dem Körper (nur Andeutung)
            pass
    elif layer == "hair":
        H = (235, 235, 235)
        HD = (190, 190, 196)
        HL = (255, 255, 255)
        c.rect(hx, hy - 1, hx + 11, hy + 3, H)
        c.hline(hx + 1, hx + 10, hy - 2, H)
        c.hline(hx + 2, hx + 6, hy - 1, HL)
        if dirn == "down":
            c.rect(hx - 1, hy + 1, hx, hy + 8, HD)
            c.rect(hx + 11, hy + 1, hx + 12, hy + 8, HD)
            for x in range(hx + 1, hx + 11):
                if x % 3 != 0:
                    c.px(x, hy + 4, H)
        elif dirn == "up":
            c.rect(hx - 1, hy, hx + 12, hy + 10, H)
            c.rect(hx - 1, hy + 7, hx + 12, hy + 10, HD)
        else:
            c.rect(hx + 5, hy, hx + 12, hy + 9, H)
            c.rect(hx + 9, hy + 6, hx + 12, hy + 10, HD)
            c.rect(hx, hy + 2, hx + 3, hy + 3, H)
    elif layer == "hat":
        draw_hat(c, hat, dirn, hx, hy, colors)
    return c


def char_sheet(colors, layer):
    frames = []
    for dirn in ("down", "left", "up"):
        for fr in ("idle", "walk1", "walk2", "attack", "sit"):
            c = draw_char(colors, dirn, fr, layer)
            if c.im.getbbox():
                c.outline()
            frames.append(c.scaled())
    return sheet(frames, 5)


def gen_chars():
    for name, col in list(JOBS.items()) + list(NPCS.items()):
        save(char_sheet(col, "body"), "chars", f"{name}.png")
        if col[3] not in (None, "none"):
            save(char_sheet(col, "hat"), "chars", f"{name}_hat.png")
    save(char_sheet(JOBS["novice"], "hair"), "chars", "hair.png")


# ---------------------------------------------------------------- Monster
def eyes(c, x1, x2, y, big=False, col=EYE):
    for x in (x1, x2):
        if big:
            c.rect(x, y, x + 1, y + 2, col)
            c.px(x, y, (255, 255, 255))
        else:
            c.rect(x, y, x, y + 1, col)


def m_gelblob(c, f):
    sq = 1 if f else 0
    c.blob(8, 10 + sq * 0.5, 6.5 + sq * 0.6, 5.5 - sq * 0.5, (170, 220, 80))
    c.blob(8, 5.5 + sq, 2, 2.5, (170, 220, 80))
    c.px(6, 7 + sq, (240, 255, 220)); c.px(5, 8 + sq, (240, 255, 220))
    eyes(c, 5, 10, 9 + sq, True)
    c.hline(7, 9, 13, (90, 120, 40))


def m_hase(c, f):
    b = (236, 222, 200)
    c.blob(8, 11, 5.5, 4.5 - f * 0.4, b)
    c.blob(8, 6.5 + f * 0.4, 4, 3.5, b)
    c.rect(5, 0 + f, 6, 4 + f, b); c.rect(10, 0 + f, 11, 4 + f, b)
    c.px(5, 1 + f, (250, 170, 180)); c.px(11, 1 + f, (250, 170, 180))
    eyes(c, 6, 10, 6 + f, False, (200, 40, 70))
    c.px(8, 8 + f, (230, 130, 150))
    c.rect(11, 14, 13, 14, b)


def m_pilz(c, f):
    c.rect(6, 10, 10, 15 - f, (240, 228, 200))
    c.blob(8, 7 + f * 0.3, 7, 4.2, (210, 60, 50))
    for x, y in ((5, 5), (10, 6), (8, 4), (3, 8), (12, 8)):
        c.px(x, y + f * 0.3, (255, 240, 230))
    eyes(c, 6, 10, 11, False)
    c.rect(5, 16 - f, 6, 16 - f, (120, 80, 60)); c.rect(10, 16, 11, 16, (120, 80, 60))


def m_kaefer(c, f):
    c.blob(9, 8, 7, 5, (60, 150, 90))
    c.vline(9, 4, 12, (30, 90, 60))
    c.blob(9, 2.8, 3, 2, (40, 60, 50))
    eyes(c, 7, 11, 2, False, (240, 220, 80))
    for i, x in enumerate((3, 6, 12, 15)):
        c.vline(x, 12, 13 + (f if i % 2 else 1 - f), (40, 50, 40))
    c.px(6, 6, (160, 230, 180)); c.px(5, 7, (160, 230, 180))


def m_dornling(c, f):
    c.vline(8, 10, 18, (70, 140, 60))
    c.rect(4, 14 - f, 7, 15 - f, (80, 170, 70)); c.rect(9, 13 + f, 12, 14 + f, (80, 170, 70))
    for a in range(6):
        ang = a / 6 * math.tau + f * 0.3
        c.blob(8 + math.cos(ang) * 4, 6 + math.sin(ang) * 4, 2.4, 2.4, (230, 110, 170))
    c.blob(8, 6, 2.8, 2.8, (250, 220, 90))
    eyes(c, 7, 9, 5, False)
    c.rect(6, 18, 10, 19, (110, 80, 50))


def m_wolf(c, f):
    g = (150, 150, 165)
    c.blob(11, 11, 8, 4.5, g)
    c.blob(4.5, 8 - f * 0.5, 4, 3.6, g)
    c.rect(0, 9 - f * 0.5, 2, 10 - f * 0.5, shade(g, 0.9))
    c.rect(2, 3 - f, 3, 5, g); c.rect(6, 3 - f, 7, 5, g)
    c.px(2, 7, (230, 60, 50)); c.px(5, 7, (230, 60, 50))
    for x, o in ((6, f), (9, 1 - f), (14, f), (17, 1 - f)):
        c.rect(x, 14, x + 1, 16 + o, shade(g, 0.85))
    c.line(19, 9, 22, 5 + f, g); c.line(19, 10, 22, 6 + f, shade(g, 1.1))
    c.rect(8, 13, 15, 13, (230, 230, 235))


def m_biene(c, f):
    c.blob(9, 9, 5, 4, (250, 200, 50))
    c.vline(8, 5, 13, (50, 40, 30)); c.vline(11, 6, 12, (50, 40, 30))
    c.blob(4, 8, 3, 3, (250, 200, 50))
    eyes(c, 3, 5, 7, False)
    c.blob(9, 3 + f, 3, 2, (210, 235, 255))
    c.blob(13, 3 + f, 3, 2, (210, 235, 255))
    c.line(14, 10, 16, 12, (50, 40, 30))


def m_kobold(c, f, skin=(130, 170, 80), cloth=(140, 90, 60)):
    c.rect(6, 16, 7, 20, shade(skin, 0.9)); c.rect(10, 16, 11, 20, shade(skin, 0.9))
    c.rect(5, 10, 12, 16, cloth)
    c.blob(8.5, 6.5, 5, 4.5, skin)
    c.line(3, 5, 0, 2, skin); c.line(14, 5, 17, 2, skin)
    eyes(c, 6, 10, 5, False, (250, 220, 60))
    c.hline(7, 10, 9, (60, 40, 30))
    c.px(7, 10, (250, 250, 240)); c.px(10, 10, (250, 250, 240))
    c.line(14, 13, 16 + f, 7 - f, (110, 80, 50))
    c.blob(16 + f, 6 - f, 1.8, 1.8, (110, 80, 50))


def m_golem(c, f, col=(110, 140, 100), moss=(90, 170, 70), gem=None):
    c.rect(5, 20, 9, 25, shade(col, 0.8)); c.rect(14, 20, 18, 25, shade(col, 0.8))
    c.blob(12, 14, 8, 7, col)
    c.blob(12, 6 + f * 0.5, 5, 4, col)
    c.blob(3, 13 + f, 3, 5, shade(col, 0.9)); c.blob(21, 13 + 1 - f, 3, 5, shade(col, 0.9))
    eyes(c, 10, 14, 5 + f * 0.5, False, (250, 240, 120))
    if moss:
        for x, y in ((7, 9), (8, 9), (9, 8), (15, 10), (16, 10), (12, 18), (13, 18)):
            c.px(x, y, moss)
        c.hline(9, 15, 2 + f * 0.5, moss)
    if gem:
        c.blob(12, 13, 2.2, 2.6, gem)


def m_skorpion(c, f):
    o = (220, 140, 60)
    c.blob(10, 10, 6, 3.5, o)
    c.blob(17, 10, 3, 2.5, o)
    c.blob(3, 9 - f, 2.5, 2, o); c.blob(3, 12 + f, 2.5, 2, o)
    for i in range(5):
        c.blob(18 + i * 0.6, 8 - i * 1.6, 1.6, 1.4, shade(o, 1 - i * 0.04))
    c.blob(18, 0.8, 1.4, 1.4, (60, 40, 40))
    eyes(c, 6, 8, 9, False)
    for x in (7, 10, 13):
        c.vline(x, 13, 14 + f, shade(o, 0.7))


def m_skelett(c, f):
    b = (236, 232, 214)
    c.vline(6, 17, 22, b); c.vline(11, 17, 22, b)
    c.rect(5, 23, 7, 23, b); c.rect(10, 23, 12, 23, b)
    c.rect(8, 10, 9, 17, b)
    for y in (11, 13, 15):
        c.hline(5, 12, y, b)
    c.blob(8.5, 5.5, 4.5, 4.5, b)
    c.rect(6, 5, 7, 6, (40, 30, 40)); c.rect(10, 5, 11, 6, (40, 30, 40))
    c.px(6, 5, (240, 80, 60))
    c.hline(7, 10, 9, (60, 50, 50))
    c.line(13, 13, 17, 13 - 6 + f * 2, (180, 186, 200))
    c.vline(4, 11, 15, b)


def m_imp(c, f):
    r = (220, 70, 50)
    c.blob(8, 12, 4.5, 5, r)
    c.blob(8, 6, 4.5, 4, r)
    c.line(4, 4, 3, 0, (250, 200, 80)); c.line(12, 4, 13, 0, (250, 200, 80))
    eyes(c, 6, 10, 5, False, (255, 240, 120))
    c.hline(6, 10, 8, (90, 20, 20))
    c.blob(2, 10 - f, 2, 3, (250, 150, 60)); c.blob(14, 10 - 1 + f, 2, 3, (250, 150, 60))
    c.line(10, 16, 14, 19, r)
    c.blob(8, 1.5 - f * 0.5, 1.5, 1.5, (255, 220, 80))


def m_echse(c, f):
    g = (120, 170, 100)
    c.blob(11, 9, 7, 3.6, g)
    c.blob(4, 8, 3.5, 2.8, g)
    c.line(17, 9, 23, 11 + f, g)
    eyes(c, 3, 5, 7, False)
    for x, o in ((7, f), (10, 1 - f), (14, f)):
        c.rect(x, 12, x + 1, 13 + o, shade(g, 0.8))
    for x in range(8, 16, 2):
        c.px(x, 6, (230, 200, 90))


def m_fledermaus(c, f):
    p = (110, 70, 140)
    c.blob(10, 7, 3.5, 3.5, p)
    if f:
        c.blob(4, 5, 4, 2, shade(p, 0.85)); c.blob(16, 5, 4, 2, shade(p, 0.85))
    else:
        c.blob(4, 9, 4, 3, shade(p, 0.85)); c.blob(16, 9, 4, 3, shade(p, 0.85))
    c.px(8, 3, p); c.px(12, 3, p)
    eyes(c, 9, 11, 6, False, (255, 80, 80))
    c.px(10, 9, (250, 250, 250))


def m_irrlicht(c, f):
    b = (140, 200, 255)
    c.blob(8, 8, 6, 6, b)
    for i in range(4):
        c.blob(4 + i * 3, 14 + (i + f) % 2, 1.6, 2.2, shade(b, 0.9))
    c.blob(7, 6, 2.5, 2.5, (220, 240, 255))
    eyes(c, 5, 10, 8, True, (30, 40, 90))


def m_wyrm(c, f):
    b = (90, 140, 220)
    d = (60, 90, 170)
    # Körper
    c.blob(30, 30, 16, 11, b)
    c.blob(30, 34, 11, 6, (180, 210, 240))
    # Flügel
    wy = -3 if f else 0
    for i in range(10):
        c.line(26 - i, 22, 10 - i, 6 + wy + i, d)
        c.line(34 + i, 22, 50 + i, 6 + wy + i, d)
    c.blob(14, 12 + wy, 5, 6, shade(d, 1.1)); c.blob(46, 12 + wy, 5, 6, shade(d, 1.1))
    # Hals/Kopf
    c.blob(30, 17, 6, 6, b)
    c.blob(30, 10, 8, 6, b)
    c.blob(30, 13, 5, 3, (180, 210, 240))
    c.line(24, 6, 20, 0, (220, 240, 255)); c.line(36, 6, 40, 0, (220, 240, 255))
    eyes(c, 26, 33, 8, True, (255, 80, 60))
    # Kristalle auf Rücken
    for x in (22, 30, 38):
        c.blob(x, 22, 1.8, 3, (200, 240, 255))
    # Beine + Schwanz
    for x in (18, 38):
        c.rect(x, 38, x + 4, 44, d)
        c.hline(x - 1, x + 5, 45, (230, 230, 240))
    c.line(44, 34, 54, 40 - f, b); c.line(44, 35, 54, 41 - f, b)


MOBS = {
    "gelblob": (16, 16, m_gelblob),
    "wiesenhase": (16, 16, m_hase),
    "pilzling": (16, 18, m_pilz),
    "panzerkaefer": (18, 15, m_kaefer),
    "dornling": (16, 20, m_dornling),
    "waldwolf": (24, 18, m_wolf),
    "stachelbiene": (18, 15, m_biene),
    "holzkobold": (18, 22, lambda c, f: m_kobold(c, f)),
    "moosgolem": (24, 26, lambda c, f: m_golem(c, f)),
    "sandskorpion": (24, 16, m_skorpion),
    "skelettkrieger": (18, 24, m_skelett),
    "feuerimp": (16, 20, m_imp),
    "wuestenechse": (24, 15, m_echse),
    "hoehlenfledermaus": (20, 13, m_fledermaus),
    "irrlicht": (16, 17, m_irrlicht),
    "schattenkobold": (18, 22, lambda c, f: m_kobold(c, f, (110, 90, 150), (50, 40, 70))),
    "kristallgolem": (24, 26, lambda c, f: m_golem(c, f, (140, 180, 230), None, (240, 250, 255))),
    "kristallwyrm": (60, 48, m_wyrm),
}


def gen_mobs():
    meta = {}
    for name, (w, h, fn) in MOBS.items():
        frames = []
        for f in (0, 1):
            c = C(w + 2, h + 2)
            inner = C(w, h)
            fn(inner, f)
            c.im.paste(inner.im, (1, 1), inner.im)
            c.p = c.im.load()
            c.outline()
            frames.append(c.scaled())
        save(sheet(frames, 2), "mobs", f"{name}.png")
        meta[name] = [(w + 2) * SCALE, (h + 2) * SCALE]
    with open(os.path.join(ROOT, "mobs", "meta.json"), "w") as fp:
        json.dump(meta, fp)


# ---------------------------------------------------------------- Kacheln
def noise_tile(base, var, seed, specks=()):
    rnd = random.Random(seed)
    c = C(16, 16)
    for y in range(16):
        for x in range(16):
            f = 1 + rnd.uniform(-var, var)
            c.px(x, y, shade(base, f))
    for col, n in specks:
        for _ in range(n):
            c.px(rnd.randrange(16), rnd.randrange(16), col)
    return c


TILE_NAMES = []


def gen_tiles():
    tiles = []

    def add(name, c):
        TILE_NAMES.append(name)
        tiles.append(c.scaled())

    G = (108, 176, 84)
    for i in range(3):
        c = noise_tile(G, 0.05, i, [((88, 150, 70), 10), ((140, 200, 100), 6)])
        rnd = random.Random(100 + i)
        for _ in range(4):
            x, y = rnd.randrange(1, 15), rnd.randrange(2, 15)
            c.px(x, y, (80, 140, 60)); c.px(x, y - 1, (130, 200, 100))
        add(f"grass{i}", c)
    c = noise_tile(G, 0.05, 7, [((88, 150, 70), 10)])
    for x, y, col in ((3, 4, (250, 240, 120)), (11, 6, (250, 150, 180)), (6, 11, (255, 255, 255)), (13, 13, (250, 240, 120))):
        c.px(x, y, col); c.px(x + 1, y, col); c.px(x, y + 1, col); c.px(x + 1, y + 1, shade(col, 0.8))
    add("flowers", c)
    add("dirt", noise_tile((176, 136, 92), 0.06, 11, [((150, 110, 70), 12), ((200, 160, 110), 8)]))
    c = noise_tile((150, 146, 140), 0.04, 12)
    for y in (0, 8):
        c.hline(0, 15, y, (110, 106, 104))
    for x, y in ((0, 0), (8, 8), (4, 0), (12, 8)):
        c.vline(x + (4 if y == 0 else 0), y, y + 7, (110, 106, 104))
    add("cobble", c)
    add("sand0", noise_tile((232, 206, 140), 0.04, 13, [((210, 180, 120), 10), ((246, 226, 170), 8)]))
    c = noise_tile((232, 206, 140), 0.04, 14, [((210, 180, 120), 6)])
    for x in range(0, 16):
        c.px(x, 5 + int(math.sin(x / 2.5) * 1.5), (206, 176, 116))
        c.px(x, 12 + int(math.sin(x / 2.5 + 1) * 1.5), (206, 176, 116))
    add("sand1", c)
    add("cave0", noise_tile((86, 80, 98), 0.06, 15, [((70, 64, 80), 14), ((106, 100, 120), 8)]))
    c = noise_tile((86, 80, 98), 0.06, 16, [((70, 64, 80), 10)])
    c.blob(10, 9, 2.5, 1.6, (110, 104, 124))
    add("cave1", c)
    c = noise_tile((70, 120, 200), 0.03, 17)
    for y in (3, 9, 14):
        c.hline(2 + y % 5, 7 + y % 5, y, (150, 200, 240))
    add("water", c)
    c = noise_tile((60, 54, 70), 0.08, 18, [((44, 40, 52), 20)])
    c.hline(0, 15, 0, (100, 94, 112)); c.hline(0, 15, 15, (34, 30, 40))
    add("rockwall", c)
    c = noise_tile((180, 170, 150), 0.04, 19)
    for y in (0, 5, 10, 15):
        c.hline(0, 15, y, (130, 122, 108))
    for y, off in ((0, 0), (5, 4), (10, 0)):
        for x in range(off, 16, 8):
            c.vline(x, y, y + 5, (130, 122, 108))
    add("townwall", c)
    c = noise_tile((166, 120, 80), 0.04, 20)
    for y in (3, 7, 11, 15):
        c.hline(0, 15, y, (130, 90, 60))
    add("wood", c)
    c = noise_tile((80, 140, 60), 0.05, 21, [((60, 110, 50), 16)])
    add("darkgrass", c)
    c = noise_tile((110, 150, 210), 0.05, 22, [((180, 220, 255), 6), ((80, 110, 170), 8)])
    add("crystalfloor", c)
    save(sheet(tiles, 8), "tiles.png")
    with open(os.path.join(ROOT, "tiles.json"), "w") as fp:
        json.dump(TILE_NAMES, fp)


# ---------------------------------------------------------------- Requisiten
def prop(name, w, h, fn):
    c = C(w, h)
    fn(c)
    c.outline()
    save(c.scaled(), "props", f"{name}.png")


def p_tree(c, col=(70, 150, 70)):
    c.rect(10, 28, 13, 40, (120, 80, 50))
    c.rect(10, 28, 10, 40, (150, 104, 66))
    c.blob(12, 22, 10, 8, shade(col, 0.85))
    c.blob(8, 16, 7, 6, col)
    c.blob(16, 15, 7, 6, col)
    c.blob(12, 9, 7, 6, shade(col, 1.08))
    c.blob(12, 41, 7, 1.6, (60, 100, 50), False)


def p_pine(c):
    c.rect(9, 34, 11, 40, (110, 74, 50))
    for i, (y, w) in enumerate(((30, 9), (23, 7.5), (16, 6), (9, 4))):
        for yy in range(int(y - 7), int(y + 1)):
            ww = int(w * (yy - (y - 7)) / 8) + 1
            c.hline(10 - ww, 10 + ww, yy, shade((50, 120, 80), 0.9 + 0.08 * i - (0.1 if yy > y - 2 else 0)))


def p_bush(c):
    c.blob(8, 8, 7, 5, (80, 160, 70))
    c.blob(5, 6, 3, 3, (100, 180, 80))
    c.px(10, 5, (240, 80, 80)); c.px(4, 9, (240, 80, 80))


def p_rock(c):
    c.blob(9, 8, 8, 6, (150, 146, 150))
    c.blob(6, 6, 3, 2, (180, 176, 180))


def p_cactus(c):
    c.rect(6, 4, 9, 24, (90, 160, 80))
    c.rect(6, 4, 6, 24, (120, 190, 100))
    c.rect(2, 10, 5, 12, (90, 160, 80)); c.rect(2, 6, 3, 12, (90, 160, 80))
    c.rect(10, 13, 13, 15, (90, 160, 80)); c.rect(12, 8, 13, 15, (90, 160, 80))


def p_crystal(c):
    for x, h, col in ((4, 16, (140, 200, 255)), (9, 22, (180, 230, 255)), (13, 13, (120, 170, 240))):
        for y in range(24 - h, 24):
            w = min(2, (y - (24 - h)) // 2)
            c.hline(x - w, x + w, y, col)
        c.vline(x - 1, 24 - h + 3, 22, shade(col, 1.15))


def p_deadtree(c):
    c.rect(8, 10, 10, 30, (110, 90, 80))
    c.line(9, 14, 3, 6, (110, 90, 80)); c.line(10, 12, 16, 4, (110, 90, 80)); c.line(9, 20, 15, 16, (110, 90, 80))


def p_bones(c):
    c.line(2, 8, 12, 4, (236, 232, 214)); c.line(3, 4, 12, 9, (236, 232, 214))
    c.blob(14, 7, 3, 3, (236, 232, 214)); c.px(13, 7, (40, 30, 40)); c.px(15, 7, (40, 30, 40))


def p_house(c, roof=(190, 80, 60)):
    W, H = c.w, c.h
    c.rect(6, 22, W - 7, H - 2, (230, 214, 180))
    c.rect(6, 22, 7, H - 2, (246, 236, 210))
    for y in range(4, 24):
        inset = max(0, 22 - y) * 0 + (24 - y) // 1
        x0 = 2 + max(0, (y - 4) * 0)
        c.hline(2, W - 3, y, shade(roof, 0.9 + 0.1 * ((y // 3) % 2)))
    for y in range(0, 6):
        c.hline(8 + (5 - y) * 2, W - 9 - (5 - y) * 2, y + 4, shade(roof, 1.1))
    c.hline(2, W - 3, 23, shade(roof, 0.6))
    dx = W // 2 - 4
    c.rect(dx, H - 14, dx + 7, H - 2, (120, 80, 50))
    c.px(dx + 6, H - 8, (240, 200, 80))
    c.rect(10, 28, 16, 34, (130, 190, 230)); c.hline(10, 16, 31, (230, 214, 180)); c.vline(13, 28, 34, (230, 214, 180))
    c.rect(W - 17, 28, W - 11, 34, (130, 190, 230)); c.hline(W - 17, W - 11, 31, (230, 214, 180)); c.vline(W - 14, 28, 34, (230, 214, 180))


def p_fountain(c):
    c.blob(16, 22, 15, 7, (170, 168, 176))
    c.blob(16, 21, 12, 5, (90, 150, 220))
    c.rect(14, 8, 17, 21, (190, 188, 196))
    c.blob(16, 8, 5, 2.5, (170, 168, 176))
    c.vline(15, 2, 7, (160, 210, 250)); c.vline(16, 1, 7, (200, 230, 255))
    for x in (11, 21):
        c.px(x, 6, (160, 210, 250)); c.px(x, 9, (160, 210, 250))


def p_stall(c):
    c.rect(2, 12, 29, 22, (160, 110, 70))
    for x in range(0, 32, 4):
        c.rect(x, 2, x + 1, 9, (220, 60, 60)); c.rect(x + 2, 2, x + 3, 9, (250, 240, 230))
    c.hline(0, 31, 10, (150, 40, 40))
    c.vline(3, 10, 26, (110, 80, 50)); c.vline(28, 10, 26, (110, 80, 50))
    for x, col in ((7, (230, 60, 60)), (11, (250, 160, 40)), (15, (70, 120, 230)), (19, (230, 60, 60)), (23, (250, 220, 70))):
        c.blob(x, 12, 1.6, 2, col)


def p_lamp(c):
    c.rect(5, 8, 6, 30, (60, 60, 70))
    c.rect(3, 2, 8, 8, (60, 60, 70))
    c.rect(4, 3, 7, 7, (255, 230, 140))
    c.rect(3, 30, 8, 31, (60, 60, 70))


def p_fence(c):
    c.hline(0, 15, 5, (150, 104, 66)); c.hline(0, 15, 9, (150, 104, 66))
    c.rect(2, 2, 3, 12, (170, 120, 80)); c.rect(12, 2, 13, 12, (170, 120, 80))


def p_stalagmite(c):
    for y in range(4, 26):
        w = (y - 4) // 4
        c.hline(7 - w, 7 + w, y, shade((100, 92, 110), 1.0 + (0.12 if y % 5 == 0 else 0)))


def p_tent(c):
    for y in range(4, 24):
        w = (y - 4)
        c.hline(14 - w, 14 + w, y, (200, 170, 110) if (y // 3) % 2 else (180, 150, 96))
    c.rect(12, 16, 16, 23, (80, 60, 40))


def p_altar(c):
    c.rect(2, 10, 21, 18, (200, 196, 210))
    c.rect(4, 6, 19, 9, (220, 216, 230))
    c.blob(12, 3, 2.5, 2.5, (250, 220, 120))


def gen_props():
    prop("tree", 24, 44, p_tree)
    prop("tree_autumn", 24, 44, lambda c: p_tree(c, (220, 140, 60)))
    prop("pine", 21, 42, p_pine)
    prop("bush", 16, 14, p_bush)
    prop("rock", 18, 15, p_rock)
    prop("cactus", 16, 26, p_cactus)
    prop("crystal", 18, 26, p_crystal)
    prop("deadtree", 18, 31, p_deadtree)
    prop("bones", 18, 12, p_bones)
    prop("house_red", 48, 48, p_house)
    prop("house_blue", 48, 48, lambda c: p_house(c, (70, 110, 190)))
    prop("house_green", 48, 48, lambda c: p_house(c, (80, 150, 90)))
    prop("fountain", 32, 30, p_fountain)
    prop("stall", 32, 28, p_stall)
    prop("lamp", 12, 33, p_lamp)
    prop("fence", 16, 14, p_fence)
    prop("stalagmite", 15, 27, p_stalagmite)
    prop("tent", 29, 25, p_tent)
    prop("altar", 24, 20, p_altar)


# ---------------------------------------------------------------- Icons
def icon(name, fn):
    c = C(14, 14)
    fn(c)
    c.outline()
    save(c.scaled(), "icons", f"{name}.png")


def i_potion(col):
    def f(c):
        c.rect(6, 2, 7, 4, (200, 190, 170))
        c.blob(6.5, 9, 4.5, 4.2, (230, 236, 245))
        c.blob(6.5, 9.8, 3.8, 3.3, col)
        c.px(5, 8, (255, 255, 255))
    return f


def i_mat(kind, col):
    def f(c):
        if kind == "blob":
            c.blob(7, 8, 5, 4, col); c.px(5, 6, (255, 255, 255))
        elif kind == "fur":
            for i in range(5):
                c.line(3 + i * 2, 11, 5 + i * 2, 3, shade(col, 0.9 + i * 0.04))
        elif kind == "shroom":
            c.rect(6, 7, 8, 12, (240, 230, 210)); c.blob(7, 6, 5, 3, col)
        elif kind == "shell":
            c.blob(7, 7, 5, 5, col); c.line(3, 7, 11, 7, shade(col, 0.7))
        elif kind == "stinger":
            c.line(3, 11, 11, 3, col); c.line(4, 11, 11, 4, shade(col, 0.8))
        elif kind == "bone":
            c.line(3, 10, 10, 3, col); c.blob(3, 11, 1.6, 1.6, col); c.blob(11, 3, 1.6, 1.6, col)
        elif kind == "gem":
            for y in range(3, 12):
                w = 4 - abs(y - 6) * 4 // 6
                c.hline(7 - w, 7 + w, y, shade(col, 1.1 if y < 6 else 0.9))
        elif kind == "ember":
            c.blob(7, 8, 4, 4.5, col); c.blob(7, 9, 2, 2.5, (255, 240, 150))
        elif kind == "wing":
            c.blob(7, 7, 5, 3, col); c.line(3, 9, 11, 5, shade(col, 0.8))
        elif kind == "feather":
            c.line(3, 12, 11, 2, (230, 230, 230)); c.blob(8, 6, 2, 4, col)
        elif kind == "ore":
            c.blob(7, 8, 5, 4, (130, 120, 120)); c.px(6, 7, col); c.px(8, 9, col); c.px(9, 6, col)
        elif kind == "leaf":
            c.blob(7, 7, 3, 5, col); c.line(7, 3, 7, 12, shade(col, 0.7))
        elif kind == "scale":
            c.blob(7, 7, 4, 5, col); c.hline(4, 10, 7, shade(col, 0.8))
    return f


def i_weapon(kind):
    M = (200, 206, 220); W = (130, 86, 50); G = (230, 190, 70)
    def f(c):
        if kind in ("sword", "bigsword"):
            c.line(3, 11, 11, 3, M); c.line(4, 11, 11, 4, shade(M, 0.8))
            c.line(2, 9, 5, 12, G); c.px(2, 12, W)
        elif kind == "dagger":
            c.line(5, 9, 10, 4, M); c.line(3, 8, 6, 11, G); c.px(3, 11, W)
        elif kind in ("rod", "staff"):
            c.line(3, 12, 10, 4, W); c.blob(11, 3, 2, 2, (120, 200, 255) if kind == "staff" else G)
        elif kind == "bow":
            for i in range(-5, 6):
                c.px(7 + int(2 * math.cos(i / 5 * 1.4)), 7 + i, W)
            c.vline(7, 2, 12, (230, 230, 230))
        elif kind == "mace":
            c.line(3, 12, 8, 6, W); c.blob(9.5, 4.5, 2.6, 2.6, G)
        elif kind == "axe":
            c.line(3, 12, 9, 3, W); c.blob(10, 4, 3, 2.5, M)
        elif kind == "katar":
            c.rect(4, 8, 7, 11, W); c.line(6, 8, 11, 2, M); c.line(7, 9, 12, 3, M)
        elif kind == "spear":
            c.line(2, 12, 10, 4, W); c.line(10, 4, 12, 2, M)
    return f


def i_armor(kind, col):
    def f(c):
        if kind == "armor":
            c.rect(3, 3, 10, 11, col); c.rect(1, 3, 2, 7, col); c.rect(11, 3, 12, 7, col); c.hline(5, 8, 3, (0, 0, 0, 0))
        elif kind == "robe":
            for y in range(3, 13):
                w = 3 + (y - 3) // 3
                c.hline(7 - w, 6 + w, y, col)
        elif kind == "shield":
            c.blob(7, 7, 5, 5.5, col); c.blob(7, 7, 2, 2, (230, 200, 80))
        elif kind == "helm":
            c.blob(7, 8, 5, 4.5, col); c.hline(2, 12, 10, shade(col, 0.7)); c.rect(2, 11, 12, 12, (0, 0, 0, 0))
        elif kind == "hat":
            c.rect(2, 9, 11, 10, col); c.rect(4, 4, 9, 8, col)
        elif kind == "shoes":
            c.rect(2, 7, 6, 11, col); c.rect(2, 11, 8, 12, col); c.rect(8, 6, 11, 10, col); c.rect(8, 10, 13, 11, col)
        elif kind == "cape":
            for y in range(2, 13):
                w = 2 + (y - 2) // 2
                c.hline(7 - w, 6 + w, y, col)
        elif kind == "ring":
            c.blob(7, 8, 4, 4, (230, 190, 70)); c.blob(7, 8, 2, 2, (0, 0, 0, 0), False); c.blob(7, 3.5, 1.8, 1.8, col)
    return f


def i_card(c):
    c.rect(3, 1, 10, 12, (240, 230, 200)); c.rect(4, 3, 9, 7, (150, 120, 200)); c.hline(4, 9, 9, (150, 140, 120)); c.hline(4, 8, 10, (150, 140, 120))


def i_coin(c):
    c.blob(7, 7, 5, 5, (240, 200, 70)); c.blob(7, 7, 3, 3, (250, 220, 110)); c.vline(7, 5, 9, (200, 150, 40))


def gen_icons():
    for n, col in (("pot_red", (220, 50, 50)), ("pot_orange", (240, 140, 40)), ("pot_yellow", (240, 220, 60)),
                   ("pot_white", (245, 245, 245)), ("pot_blue", (60, 110, 230)), ("pot_green", (70, 190, 90))):
        icon(n, i_potion(col))
    mats = {
        "m_jelly": ("blob", (170, 220, 80)), "m_fur": ("fur", (236, 222, 200)), "m_spore": ("shroom", (210, 60, 50)),
        "m_shell": ("shell", (60, 150, 90)), "m_petal": ("leaf", (230, 110, 170)), "m_wolffur": ("fur", (150, 150, 165)),
        "m_stinger": ("stinger", (250, 200, 50)), "m_club": ("bone", (130, 90, 60)), "m_moss": ("leaf", (90, 170, 70)),
        "m_claw": ("stinger", (220, 140, 60)), "m_bone": ("bone", (236, 232, 214)), "m_ember": ("ember", (240, 90, 40)),
        "m_scale": ("scale", (120, 170, 100)), "m_batwing": ("wing", (110, 70, 140)), "m_ecto": ("blob", (140, 200, 255)),
        "m_shadow": ("gem", (110, 90, 150)), "m_crystal": ("gem", (140, 200, 255)), "m_wyrmscale": ("scale", (90, 140, 220)),
        "m_ore": ("ore", (240, 200, 90)), "m_feather": ("feather", (240, 70, 60)), "m_wing": ("wing", (240, 240, 250)),
    }
    for n, (k, col) in mats.items():
        icon(n, i_mat(k, col))
    for k in ("sword", "bigsword", "dagger", "rod", "staff", "bow", "mace", "axe", "katar", "spear"):
        icon("w_" + k, i_weapon(k))
    arm = {"a_cloth": ("armor", (214, 180, 120)), "a_leather": ("armor", (150, 100, 60)), "a_plate": ("armor", (180, 186, 200)),
           "a_robe": ("robe", (120, 70, 160)), "a_holyrobe": ("robe", (240, 240, 250)), "a_shield": ("shield", (140, 100, 70)),
           "a_ironshield": ("shield", (170, 176, 196)), "a_helm": ("helm", (170, 176, 196)), "a_hat": ("hat", (120, 70, 160)),
           "a_band": ("hat", (200, 60, 50)), "a_shoes": ("shoes", (120, 80, 50)), "a_boots": ("shoes", (70, 60, 80)),
           "a_cape": ("cape", (60, 90, 170)), "a_redcape": ("cape", (190, 50, 50)), "a_ring": ("ring", (220, 60, 60)),
           "a_ringblue": ("ring", (70, 120, 230))}
    for n, (k, col) in arm.items():
        icon(n, i_armor(k, col))
    icon("card", i_card)
    icon("coin", i_coin)


if __name__ == "__main__":
    gen_chars(); gen_mobs(); gen_tiles(); gen_props(); gen_icons()
    print("Grafik erzeugt.")
