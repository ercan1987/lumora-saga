#!/usr/bin/env python3
"""Charakter-Sprites v2: doppelte Auflösung (40x56 Kunstpixel, 2x skaliert), Chibi-Stil,
schattierte Kleidung, Anime-Augen, Haarsträhnen, farbige Konturen. Gleiche Bogen-Struktur wie v1:
5 Spalten (idle, walk1, walk2, attack, sit) x 3 Zeilen (unten, links, oben)."""
import os, sys, math
sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image
from gen_art import C, shade, save, sheet, JOBS, NPCS

FW, FH = 40, 56
SKIN = (252, 220, 190)
SKIN_S = (232, 184, 156)
EYE_D = (40, 30, 60)
IRIS = (70, 130, 210)
IRIS_L = (150, 200, 250)
BOOT = (86, 60, 46)


def selout(c: C):
    """Farbige Kontur: transparentes Pixel neben Farbe -> dunkle Variante der Nachbarfarbe."""
    src = c.im.copy().load()
    for y in range(c.h):
        for x in range(c.w):
            if src[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < c.w and 0 <= yy < c.h and src[xx, yy][3] > 0:
                    r, g, b, a = src[xx, yy]
                    c.p[x, y] = (int(r * 0.32 + 10), int(g * 0.28 + 8), int(b * 0.34 + 16), 255)
                    break
    return c


def tri(c, a, b, d, col):
    xs = [a[0], b[0], d[0]]
    ys = [a[1], b[1], d[1]]
    for y in range(int(min(ys)), int(max(ys)) + 1):
        for x in range(int(min(xs)), int(max(xs)) + 1):
            px, py = x + 0.5, y + 0.5
            d1 = (px - b[0]) * (a[1] - b[1]) - (a[0] - b[0]) * (py - b[1])
            d2 = (px - d[0]) * (b[1] - d[1]) - (b[0] - d[0]) * (py - d[1])
            d3 = (px - a[0]) * (d[1] - a[1]) - (d[0] - a[0]) * (py - a[1])
            neg = d1 < 0 or d2 < 0 or d3 < 0
            pos = d1 > 0 or d2 > 0 or d3 > 0
            if not (neg and pos):
                c.px(x, y, col)


def rrect(c, x0, y0, x1, y1, col, light=True, r=2):
    """Abgerundetes, schattiertes Rechteck (Stoff)."""
    w = x1 - x0
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if (x - x0 < r and y - y0 < r and (x0 + r - x) ** 2 + (y0 + r - y) ** 2 > r * r) or \
               (x1 - x < r and y - y0 < r and (x - x1 + r) ** 2 + (y0 + r - y) ** 2 > r * r):
                continue
            f = 1.0
            if light:
                t = (x - x0) / max(1, w)
                f = 1.12 - 0.32 * t
                if y > y1 - 2:
                    f *= 0.85
            c.px(x, y, shade(col, f))


def limb(c, x0, y0, x1, y1, w, col):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        t = i / n
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t
        for dx in range(-(w // 2), w - w // 2):
            f = 1.1 if dx < 0 else 0.86
            c.px(round(x + dx), round(y), shade(col, f))


# ------------------------------------------------------------------ Waffen (groß)
def weapon(c, kind, hx, hy, pose, sx=1):
    M = (200, 208, 222); MD = (140, 148, 168); W = (132, 88, 52); G = (236, 196, 80)
    if kind is None:
        return
    if kind in ("sword", "bigsword", "knife", "dagger"):
        L = {"sword": 13, "bigsword": 17, "knife": 7, "dagger": 8}[kind]
        if pose == "swing":
            for i in range(L):
                x = hx + sx * (2 + i)
                y = hy - 3 - i * 0.55
                c.px(x, y, M); c.px(x, y + 1, MD)
            c.rect(min(hx, hx + sx * 2), hy - 3, max(hx, hx + sx * 2), hy - 1, G)
        else:
            for i in range(L):
                c.px(hx, hy - 2 - i, M); c.px(hx + 1, hy - 2 - i, MD)
            c.hline(hx - 2, hx + 3, hy - 1, G)
            c.vline(hx, hy, hy + 2, W)
    elif kind in ("rod", "staff"):
        top = (120, 210, 255) if kind == "staff" else G
        if pose == "swing":
            c.line(hx, hy + 3, hx + sx * 9, hy - 12, W)
            c.blob(hx + sx * 9.5, hy - 13, 2.6, 2.6, top)
        else:
            c.vline(hx, hy - 16, hy + 5, W)
            c.vline(hx + 1, hy - 16, hy + 5, shade(W, 0.8))
            c.blob(hx + 0.5, hy - 18, 2.8, 2.8, top)
    elif kind in ("bow", "bigbow"):
        hgt = 9 if kind == "bow" else 12
        for i in range(-hgt, hgt + 1):
            off = int(round(3.2 * math.cos(i / hgt * 1.45)))
            c.px(hx + sx * (1 + off), hy + i, W); c.px(hx + sx * (2 + off), hy + i, shade(W, 0.8))
        c.vline(hx + sx, hy - hgt + 1, hy + hgt - 1, (235, 235, 235))
        if pose == "swing":
            c.hline(min(hx, hx + sx * 11), max(hx, hx + sx * 11), hy, (210, 200, 170))
    elif kind in ("mace", "hammer", "axe"):
        if pose == "swing":
            c.line(hx, hy, hx + sx * 7, hy - 8, W)
            hx2, hy2 = hx + sx * 8, hy - 10
        else:
            c.vline(hx, hy - 9, hy + 3, W)
            hx2, hy2 = hx, hy - 11
        if kind == "mace":
            c.blob(hx2 + 0.5, hy2, 3.2, 3.2, G)
            for a in range(6):
                c.px(hx2 + round(math.cos(a) * 4), hy2 + round(math.sin(a) * 4), M)
        elif kind == "hammer":
            c.rect(hx2 - 3, hy2 - 2, hx2 + 4, hy2 + 2, M)
            c.hline(hx2 - 3, hx2 + 4, hy2 - 2, (230, 235, 245))
        else:
            c.blob(hx2 + sx * 2.5, hy2, 3.5, 4, M)
            c.vline(hx2, hy2 - 3, hy2 + 3, W)
    elif kind == "katar":
        if pose == "swing":
            tri(c, (hx, hy - 2), (hx, hy + 2), (hx + sx * 11, hy), M)
        else:
            tri(c, (hx - 2, hy + 1), (hx + 2, hy + 1), (hx, hy + 10), M)
        c.rect(hx - 1, hy - 1, hx + 1, hy + 1, (120, 40, 50))
    elif kind == "spear":
        c.vline(hx, hy - 20, hy + 8, W)
        tri(c, (hx - 2, hy - 20), (hx + 3, hy - 20), (hx, hy - 26), M)


# ------------------------------------------------------------------ Hüte
def hat(c, kind, dirn, cx, top, colors):
    main, sec, acc = colors[0], colors[1], colors[2]
    sx = -1 if dirn == "left" else 1
    if kind in (None, "none"):
        return
    if kind == "band":
        c.rect(cx - 10, top + 6, cx + 10, top + 7, acc)
        if dirn == "up":
            c.rect(cx - 1, top + 8, cx + 1, top + 13, acc)
    elif kind in ("pointy", "tallhat"):
        col = main if kind == "pointy" else sec
        c.blob(cx, top + 5, 13, 2.6, shade(col, 0.9))
        H = 14 if kind == "pointy" else 18
        tip = cx + (3 if dirn != "left" else -3)
        tri(c, (cx - 8, top + 4), (cx + 8, top + 4), (tip + sx * 2, top + 4 - H), col)
        tri(c, (cx - 8, top + 4), (cx - 1, top + 4), (tip + sx * 2, top + 4 - H), shade(col, 1.15))
        c.rect(cx - 8, top + 2, cx + 8, top + 3, acc)
    elif kind == "feather":
        c.blob(cx, top + 4, 10.5, 4, sec)
        c.blob(cx, top + 6, 12, 1.8, shade(sec, 0.85))
        for i in range(8):
            c.px(cx + 6 + i // 2, top + 2 - i, (240, 80, 70)); c.px(cx + 7 + i // 2, top + 2 - i, (250, 140, 120))
    elif kind == "cap":
        c.blob(cx, top + 4, 9.5, 4.5, sec)
        c.rect(cx - 1, top + 1, cx + 1, top + 5, acc)
        c.rect(cx - 3, top + 2, cx + 3, top + 3, acc)
    elif kind == "bandana":
        c.blob(cx, top + 5, 11, 4.5, acc)
        if dirn != "left":
            tri(c, (cx + 8, top + 6), (cx + 10, top + 7), (cx + 14, top + 13), shade(acc, 0.85))
    elif kind == "merchcap":
        c.blob(cx, top + 4, 10.5, 4.5, acc)
        if dirn == "down":
            c.rect(cx - 11, top + 7, cx + 11, top + 8, sec)
        elif dirn == "left":
            c.rect(cx - 14, top + 7, cx - 2, top + 8, sec)
    elif kind == "helm":
        c.blob(cx, top + 8, 12, 9, (182, 188, 204))
        c.blob(cx - 3, top + 5, 5, 3, (222, 226, 238))
        if dirn == "down":
            c.rect(cx - 9, top + 12, cx + 9, top + 13, (120, 126, 142))
            c.rect(cx - 7, top + 14, cx + 7, top + 15, (60, 60, 75))
        elif dirn == "left":
            c.rect(cx - 12, top + 12, cx - 2, top + 13, (120, 126, 142))
        tri(c, (cx - 1, top), (cx + 2, top), (cx + 1 + sx * 4, top - 7), acc)
    elif kind == "hunterhat":
        c.blob(cx, top + 6, 14, 2.6, sec)
        c.blob(cx, top + 3, 9, 4.5, shade(sec, 1.08))
        for i in range(9):
            c.px(cx - 6 - i // 2, top + 1 - i, acc)
    elif kind == "mitre":
        tri(c, (cx - 7, top + 6), (cx + 7, top + 6), (cx, top - 9), main)
        c.rect(cx - 7, top + 3, cx + 7, top + 6, main)
        c.rect(cx - 1, top - 5, cx + 1, top + 6, acc)
        c.rect(cx - 4, top - 1, cx + 4, top + 1, acc)
    elif kind == "mask":
        if dirn == "down":
            c.rect(cx - 8, top + 18, cx + 8, top + 22, sec)
        elif dirn == "left":
            c.rect(cx - 10, top + 18, cx + 1, top + 22, sec)
        c.blob(cx, top + 5, 11, 5, shade(sec, 0.8))
    elif kind == "goggles":
        c.rect(cx - 10, top + 8, cx + 10, top + 9, (70, 56, 44))
        if dirn == "down":
            for gx in (cx - 5, cx + 5):
                c.blob(gx, top + 8.5, 3, 2.6, (130, 210, 240))
                c.px(gx - 1, top + 7, (240, 255, 255))
        elif dirn == "left":
            c.blob(cx - 7, top + 8.5, 3, 2.6, (130, 210, 240))


# ------------------------------------------------------------------ Figur
def draw(colors, dirn, frame, layer):
    main, sec, acc, hatk, wpn, robe = colors
    c = C(FW, FH)
    sit = frame == "sit"
    attack = frame == "attack"
    step = {"walk1": 1, "walk2": -1}.get(frame, 0)
    bob = -1 if step else 0
    low = 7 if sit else 0
    cx = 20
    head_y = 16 + bob + low
    top = head_y - 10  # Oberkante Kopf
    if layer == "body":
        # --- Umhang hinten (Ritter, Zauberer)
        if hatk in ("helm", "tallhat") and dirn != "down":
            c.rect(cx - 9, 27 + bob + low, cx + 9, 46 + bob, shade(sec, 0.85))
        # --- Beine
        if not sit:
            if dirn in ("down", "up"):
                for lx, s in ((cx - 3, step), (cx + 3, -step)):
                    ly = 41 + bob
                    if not robe:
                        limb(c, lx, ly, lx + s * 0.5, 50 - abs(s), 5, sec)
                    c.rect(lx - 3, 50 - abs(s), lx + 2, 53 - abs(s), BOOT)
                    c.hline(lx - 2, lx + 1, 50 - abs(s), shade(BOOT, 1.3))
            else:
                for lx, s in ((cx + 1, step), (cx - 1, -step)):
                    ly = 41 + bob
                    if not robe:
                        limb(c, lx, ly, lx - s * 3, 50, 5, sec)
                    c.rect(lx - s * 3 - 4, 50, lx - s * 3 + 1, 53, BOOT)
        else:
            if dirn == "up":
                c.rect(cx - 8, 50, cx + 8, 53, BOOT)
            else:
                c.rect(cx - 9, 46, cx + 9, 50, sec if not robe else main)
                c.rect(cx - 10, 50, cx - 4, 53, BOOT)
                c.rect(cx + 4, 50, cx + 10, 53, BOOT)
        # --- Rumpf
        ty = 27 + bob + low
        if dirn in ("down", "up"):
            if robe:
                for y in range(ty, 52 if not sit else 50):
                    wdt = 7 + (y - ty) * 0.33
                    for x in range(int(cx - wdt), int(cx + wdt) + 1):
                        t = (x - (cx - wdt)) / (2 * wdt)
                        c.px(x, y, shade(main, 1.12 - 0.3 * t))
                c.hline(int(cx - 7 - (51 - ty) * 0.33), int(cx + 7 + (51 - ty) * 0.33), 51 if not sit else 49, acc)
                if dirn == "down":
                    c.rect(cx - 1, ty + 1, cx + 1, 50, acc)
            else:
                rrect(c, cx - 7, ty, cx + 7, ty + 14, main)
                c.rect(cx - 7, ty + 11, cx + 7, ty + 12, sec)
                if dirn == "down":
                    c.rect(cx - 1, ty + 11, cx + 1, ty + 12, acc)
            if dirn == "down":
                tri(c, (cx - 4, ty), (cx + 4, ty), (cx, ty + 4), acc if robe else shade(main, 1.25))
                c.rect(cx - 1, ty, cx + 1, ty + 1, SKIN)
            # Schulterpanzer
            if hatk == "helm":
                c.blob(cx - 8, ty + 2, 3.5, 3, (182, 188, 204)); c.blob(cx + 8, ty + 2, 3.5, 3, (160, 166, 182))
        else:
            if robe:
                for y in range(ty, 52 if not sit else 50):
                    wdt = 5 + (y - ty) * 0.25
                    for x in range(int(cx - wdt), int(cx + wdt) + 1):
                        c.px(x, y, shade(main, 1.05 - 0.25 * (x - cx + wdt) / (2 * wdt)))
                c.hline(int(cx - 5 - (51 - ty) * 0.25), int(cx + 5 + (51 - ty) * 0.25), 51 if not sit else 49, acc)
            else:
                rrect(c, cx - 5, ty, cx + 5, ty + 14, main)
                c.rect(cx - 5, ty + 11, cx + 5, ty + 12, sec)
            if hatk == "helm":
                c.blob(cx, ty + 2, 4, 3, (182, 188, 204))
        # --- Arme
        ay = ty + 1
        sw = -step * 2
        if dirn in ("down", "up"):
            limb(c, cx - 9, ay, cx - 10, ay + 9 + sw, 4, shade(main, 0.92))
            c.blob(cx - 10, ay + 10.5 + sw, 2, 2, SKIN)
            if attack and dirn == "down":
                limb(c, cx + 9, ay, cx + 14, ay + 4, 4, shade(main, 0.92))
                c.blob(cx + 15, ay + 4, 2, 2, SKIN)
                hand = (cx + 15, ay + 4)
            else:
                limb(c, cx + 9, ay, cx + 10, ay + 9 - sw, 4, shade(main, 0.88))
                c.blob(cx + 10, ay + 10.5 - sw, 2, 2, SKIN)
                hand = (cx + 10, ay + 10 - sw)
        else:
            if attack:
                limb(c, cx, ay + 1, cx - 9, ay + 4, 4, shade(main, 0.92))
                c.blob(cx - 10, ay + 4, 2, 2, SKIN)
                hand = (cx - 10, ay + 4)
            else:
                limb(c, cx, ay, cx + sw, ay + 9, 4, shade(main, 0.92))
                c.blob(cx + sw, ay + 10.5, 2, 2, SKIN)
                hand = (cx + sw, ay + 10)
        # --- Kopf
        c.blob(cx, head_y + 1, 9.5, 9.2, SKIN)
        c.blob(cx, head_y + 4, 8, 6.5, SKIN)
        if dirn == "down":
            for ex in (cx - 5, cx + 4):
                c.rect(ex - 1, head_y + 2, ex + 1, head_y + 2, EYE_D)
                c.rect(ex - 1, head_y + 3, ex + 1, head_y + 6, IRIS)
                c.rect(ex - 1, head_y + 5, ex + 1, head_y + 6, IRIS_L)
                c.px(ex - 1, head_y + 3, (255, 255, 255))
                c.px(ex, head_y + 3, EYE_D)
            c.px(cx - 8, head_y + 6, (250, 170, 170)); c.px(cx - 7, head_y + 6, (250, 170, 170))
            c.px(cx + 6, head_y + 6, (250, 170, 170)); c.px(cx + 7, head_y + 6, (250, 170, 170))
            c.hline(cx - 1, cx, head_y + 8, (190, 100, 96))
        elif dirn == "left":
            ex = cx - 6
            c.rect(ex - 1, head_y + 2, ex + 1, head_y + 2, EYE_D)
            c.rect(ex - 1, head_y + 3, ex + 1, head_y + 6, IRIS)
            c.rect(ex - 1, head_y + 5, ex + 1, head_y + 6, IRIS_L)
            c.px(ex - 1, head_y + 3, (255, 255, 255))
            c.px(cx - 9, head_y + 5, SKIN_S)
            c.px(cx - 8, head_y + 8, (190, 100, 96))
        if wpn and dirn != "up":
            weapon(c, wpn, hand[0], hand[1], "swing" if attack else "hold", -1 if dirn == "left" else 1)
    elif layer == "hair":
        H = (236, 236, 240); HM = (200, 200, 208); HD = (160, 160, 172); HL = (255, 255, 255)
        if dirn == "down":
            c.blob(cx, head_y - 4, 11, 6.5, H)
            c.blob(cx, head_y - 6, 9, 4, HL if False else H)
            for sxp in (-9, 9):
                c.rect(cx + sxp - 1, head_y - 3, cx + sxp + 1, head_y + 8, HM if sxp < 0 else HD)
                c.px(cx + sxp, head_y + 9, HM if sxp < 0 else HD)
            for i, (bx, ln) in enumerate(((-7, 4), (-4, 5), (-1, 3), (2, 5), (5, 4), (8, 3))):
                tri(c, (bx + cx - 2, head_y - 2), (bx + cx + 2, head_y - 2), (bx + cx + (1 if i % 2 else -1), head_y - 2 + ln), H)
            c.hline(cx - 6, cx + 2, head_y - 8, HL)
            c.hline(cx - 4, cx, head_y - 9, HL)
        elif dirn == "up":
            c.blob(cx, head_y + 1, 11, 10.5, H)
            c.blob(cx, head_y + 5, 10, 6, HM)
            for bx in range(-8, 9, 3):
                tri(c, (cx + bx - 2, head_y + 6), (cx + bx + 2, head_y + 6), (cx + bx, head_y + 11), HD)
            c.hline(cx - 5, cx + 3, head_y - 7, HL)
        else:
            c.blob(cx + 1, head_y - 4, 10.5, 6.5, H)
            c.blob(cx + 5, head_y + 2, 6, 7.5, HM)
            for i, (bx, ln) in enumerate(((-8, 4), (-5, 5), (-2, 3))):
                tri(c, (cx + bx - 2, head_y - 2), (cx + bx + 2, head_y - 2), (cx + bx - 1, head_y - 2 + ln), H)
            for bx in (4, 7, 10):
                tri(c, (cx + bx - 2, head_y + 6), (cx + bx + 2, head_y + 6), (cx + bx + 1, head_y + 12), HD)
            c.hline(cx - 3, cx + 4, head_y - 8, HL)
    elif layer == "hat":
        hat(c, hatk, dirn, cx, top, colors)
    return c


def char_sheet(colors, layer):
    frames = []
    for dirn in ("down", "left", "up"):
        for fr in ("idle", "walk1", "walk2", "attack", "sit"):
            c = draw(colors, dirn, fr, layer)
            if c.im.getbbox():
                selout(c)
            frames.append(c.scaled(2))
    return sheet(frames, 5)


if __name__ == "__main__":
    for name, col in list(JOBS.items()) + list(NPCS.items()):
        save(char_sheet(col, "body"), "chars", f"{name}.png")
        if col[3] not in (None, "none"):
            save(char_sheet(col, "hat"), "chars", f"{name}_hat.png")
    save(char_sheet(JOBS["novice"], "hair"), "chars", "hair.png")
    print("Charaktere v2 erzeugt.")
