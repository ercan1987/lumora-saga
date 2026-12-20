#!/usr/bin/env python3
"""Berufs-Kostüme als eigene Pixelart-Ebene über dem Basis-Sheet: Hüte, Helme, Kapuzen,
Roben, Umhänge, Rüstteile, Schürzen, Köcher, Masken. Die Position kommt pro Frame aus
Kopf-/Körper-Markern (Haar- und Körpermaske), dadurch sitzen die Teile in jeder Animation."""
import json
import numpy as np
from PIL import Image, ImageDraw

D = "assets/chars_hd/"
OL = (38, 26, 30, 255)
meta = json.load(open(D + "base.json"))
FW, FH = meta["frame_w"], meta["frame_h"]
COLS, ROWS = len(meta["cols"]), len(meta["rows"])
base = np.asarray(Image.open(D + "base.png"))
hair = np.asarray(Image.open(D + "base_hair.png"))
cloth = np.asarray(Image.open(D + "base_cloth.png"))
body_a = (base[..., 3] > 0) | (hair[..., 3] > 0) | (cloth[..., 3] > 0)
hair_a = hair[..., 3] > 0


def P(c, k):
    """Farbe heller/dunkler."""
    return tuple(int(max(0, min(255, v * k))) for v in c)


def pal(c):
    return [P(c, 1.25), c, P(c, 0.78), P(c, 0.58)]


def marks(r, ci):
    sl = (slice(r * FH, (r + 1) * FH), slice(ci * FW, (ci + 1) * FW))
    B = body_a[sl]
    H = hair_a[sl]
    ys, xs = np.nonzero(B)
    hy, hx = np.nonzero(H)
    if len(hy) == 0:
        hy, hx = ys[ys < ys.min() + 28], xs[ys < ys.min() + 28]
    y0, y1 = ys.min(), ys.max()
    hh = hy.max() - hy.min()
    L = {"hx0": hx.min(), "hx1": hx.max(), "hy0": hy.min(), "hy1": hy.max(), "hh": hh,
         "hw": hx.max() - hx.min(), "hc": (hx.min() + hx.max()) / 2, "y0": y0, "y1": y1}
    L["neck"] = hy.max() + 1
    L["waist"] = int(L["neck"] + (y1 - L["neck"]) * 0.42)
    L["knee"] = int(L["neck"] + (y1 - L["neck"]) * 0.75)
    row = B[min(FH - 1, L["neck"] + 6)]
    xs2 = np.nonzero(row)[0]
    L["cx"] = xs2.mean() if len(xs2) else L["hc"]
    L["row"] = r
    return L


class Layer:
    def __init__(s):
        s.img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        s.d = ImageDraw.Draw(s.img)

    def shape(s, kind, pts, c, shade=True):
        """Form zeichnen und mit Licht oben links schattieren."""
        m = Image.new("L", (FW, FH), 0)
        dm = ImageDraw.Draw(m)
        if kind == "poly":
            dm.polygon([tuple(map(float, p)) for p in pts], fill=255)
        else:
            dm.ellipse([float(v) for v in pts], fill=255)
        a = np.asarray(m) > 0
        if not a.any():
            return
        ys, xs = np.nonzero(a)
        x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
        p = pal(c)
        arr = np.array(s.img)
        for y, x in zip(ys, xs):
            t = (x - x0) / max(1, x1 - x0) * 0.85 + (y - y0) / max(1, y1 - y0) * 0.15
            t += (((x + y) % 2) - 0.5) * 0.04
            k = 0 if t < 0.2 else 1 if t < 0.62 else 2 if t < 0.88 else 3
            if not shade:
                k = 1
            arr[y, x] = (*p[k], 255)
        s.img = Image.fromarray(arr)
        s.d = ImageDraw.Draw(s.img)

    def clear(s, kind, pts):
        m = Image.new("L", (FW, FH), 0)
        dm = ImageDraw.Draw(m)
        if kind == "poly":
            dm.polygon([tuple(map(float, p)) for p in pts], fill=255)
        else:
            dm.ellipse([float(v) for v in pts], fill=255)
        arr = np.array(s.img)
        arr[np.asarray(m) > 0] = 0
        s.img = Image.fromarray(arr)
        s.d = ImageDraw.Draw(s.img)

    def line(s, pts, c, w=1):
        s.d.line([tuple(map(float, p)) for p in pts], fill=(*c, 255), width=w)

    def px(s, x, y, c):
        if 0 <= x < FW and 0 <= y < FH:
            s.img.putpixel((int(x), int(y)), (*c, 255))

    def outline(s):
        a = np.array(s.img)
        m = a[..., 3] > 0
        o = np.zeros_like(m)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            o |= np.roll(np.roll(m, dy, 0), dx, 1)
        o &= ~m
        a[o] = OL
        s.img = Image.fromarray(a)


# ------------------------------------------------------------------ Kopfbedeckungen
def pointy(l, L, col, band, H=26, brim=0.8, tall=False):
    hc, hy0, hw, hh = L["hc"], L["hy0"], L["hw"], L["hh"]
    by = hy0 + hh * 0.34
    tilt = {0: 5, 1: 9, 2: -5}[L["row"]]
    if tall:
        H += 8
    l.shape("poly", [(hc - hw * 0.4, by), (hc + hw * 0.4, by), (hc + tilt * 1.6, by - H * 0.55), (hc + tilt * 2.4, by - H), (hc + tilt * 0.6, by - H * 0.5)], col)
    l.shape("ellipse", [hc - hw * brim, by - 3, hc + hw * brim, by + 3], P(col, 0.92))
    l.shape("poly", [(hc - hw * 0.4, by - 1), (hc + hw * 0.4, by - 1), (hc + hw * 0.36, by - 4), (hc - hw * 0.36, by - 4)], band, shade=False)


def helmet(l, L, metal, plume):
    hc, hy0, hw, hh, r = L["hc"], L["hy0"], L["hw"], L["hh"], L["row"]
    l.shape("ellipse", [hc - hw * 0.56, hy0 - 3, hc + hw * 0.56, hy0 + hh * 0.78], metal)
    if r == 0:
        l.clear("poly", [(hc - hw * 0.3, hy0 + hh * 0.42), (hc + hw * 0.3, hy0 + hh * 0.42), (hc + hw * 0.3, hy0 + hh * 1.0), (hc - hw * 0.3, hy0 + hh * 1.0)])
        l.shape("poly", [(hc - hw * 0.56, hy0 + hh * 0.4), (hc - hw * 0.34, hy0 + hh * 0.4), (hc - hw * 0.34, hy0 + hh * 0.92), (hc - hw * 0.5, hy0 + hh * 0.86)], P(metal, 0.9))
        l.shape("poly", [(hc + hw * 0.34, hy0 + hh * 0.4), (hc + hw * 0.56, hy0 + hh * 0.4), (hc + hw * 0.5, hy0 + hh * 0.86), (hc + hw * 0.34, hy0 + hh * 0.92)], P(metal, 0.8))
        l.line([(hc - hw * 0.3, hy0 + hh * 0.42), (hc + hw * 0.3, hy0 + hh * 0.42)], P(metal, 0.55), 2)
    elif r == 1:
        l.clear("poly", [(hc - hw * 0.6, hy0 + hh * 0.42), (hc - hw * 0.05, hy0 + hh * 0.42), (hc - hw * 0.05, hy0 + hh * 1.0), (hc - hw * 0.6, hy0 + hh * 1.0)])
        l.shape("poly", [(hc - hw * 0.05, hy0 + hh * 0.4), (hc + hw * 0.56, hy0 + hh * 0.4), (hc + hw * 0.5, hy0 + hh * 0.95), (hc, hy0 + hh * 0.9)], P(metal, 0.85))
    l.shape("ellipse", [hc - 3 + (4 if r == 1 else 0), hy0 - 9, hc + 3 + (4 if r == 1 else 0), hy0 + 1], plume)
    l.shape("poly", [(hc + (4 if r == 1 else 0), hy0 - 8), (hc + 9 + (8 if r == 1 else 0), hy0 - 2), (hc + 6 + (8 if r == 1 else 0), hy0 + 2)], P(plume, 0.85))


def hood(l, L, col, drape=True):
    hc, hy0, hw, hh, r = L["hc"], L["hy0"], L["hw"], L["hh"], L["row"]
    l.shape("ellipse", [hc - hw * 0.62, hy0 - 4, hc + hw * 0.62, hy0 + hh * 1.02], col)
    if drape:
        l.shape("poly", [(hc - hw * 0.6, hy0 + hh * 0.75), (hc + hw * 0.6, hy0 + hh * 0.75), (hc + hw * 0.72, L["neck"] + 7), (hc - hw * 0.72, L["neck"] + 7)], P(col, 0.9))
    if r == 0:
        l.clear("ellipse", [hc - hw * 0.36, hy0 + hh * 0.3, hc + hw * 0.36, hy0 + hh * 1.08])
    elif r == 1:
        l.clear("ellipse", [hc - hw * 0.68, hy0 + hh * 0.3, hc + hw * 0.0, hy0 + hh * 1.08])


def cap(l, L, col, brim=None):
    hc, hy0, hw, hh, r = L["hc"], L["hy0"], L["hw"], L["hh"], L["row"]
    l.shape("ellipse", [hc - hw * 0.55, hy0 - 3, hc + hw * 0.55, hy0 + hh * 0.42], col)
    if brim:
        if r == 0:
            l.shape("ellipse", [hc - hw * 0.5, hy0 + hh * 0.3, hc + hw * 0.5, hy0 + hh * 0.42], brim, shade=False)
        elif r == 1:
            l.shape("poly", [(hc - hw * 0.75, hy0 + hh * 0.3), (hc - hw * 0.1, hy0 + hh * 0.28), (hc - hw * 0.1, hy0 + hh * 0.4), (hc - hw * 0.75, hy0 + hh * 0.4)], brim, shade=False)


def band(l, L, col, tails=False, top=False):
    hc, hy0, hw, hh, r = L["hc"], L["hy0"], L["hw"], L["hh"], L["row"]
    if top:
        l.shape("ellipse", [hc - hw * 0.56, hy0 - 3, hc + hw * 0.56, hy0 + hh * 0.5], col)
    y = hy0 + hh * 0.36
    l.shape("poly", [(hc - hw * 0.55, y), (hc + hw * 0.55, y), (hc + hw * 0.55, y + 4), (hc - hw * 0.55, y + 4)], col)
    if tails:
        sx = hc + hw * 0.5 if r != 2 else hc - hw * 0.1
        if r == 2:
            sx = hc
        l.shape("poly", [(sx, y + 1), (sx + 4, y + 2), (sx + 9, y + 12), (sx + 5, y + 13)], P(col, 0.9))


def mitre(l, L, col, gold):
    hc, hy0, hw, hh = L["hc"], L["hy0"], L["hw"], L["hh"]
    by = hy0 + hh * 0.38
    l.shape("poly", [(hc - hw * 0.45, by), (hc + hw * 0.45, by), (hc + hw * 0.42, by - 16), (hc, by - 26), (hc - hw * 0.42, by - 16)], col)
    l.line([(hc, by - 22), (hc, by)], gold, 2)
    l.line([(hc - 5, by - 13), (hc + 5, by - 13)], gold, 2)
    l.line([(hc - hw * 0.45, by - 1), (hc + hw * 0.45, by - 1)], gold, 2)


def goggles(l, L, strap, lens):
    hc, hy0, hw, hh, r = L["hc"], L["hy0"], L["hw"], L["hh"], L["row"]
    y = hy0 + hh * 0.3
    l.shape("poly", [(hc - hw * 0.55, y), (hc + hw * 0.55, y), (hc + hw * 0.55, y + 3), (hc - hw * 0.55, y + 3)], strap, shade=False)
    for ox in ([-0.24, 0.24] if r == 0 else ([-0.4] if r == 1 else [])):
        l.shape("ellipse", [hc + hw * ox - 4, y - 3, hc + hw * ox + 4, y + 5], (120, 110, 100))
        l.shape("ellipse", [hc + hw * ox - 2.5, y - 1.5, hc + hw * ox + 2.5, y + 3.5], lens)
        l.px(hc + hw * ox - 1, y - 1, (255, 255, 255))


def mask(l, L, col):
    hc, hy1, hw, r = L["hc"], L["hy1"], L["hw"], L["row"]
    if r == 0:
        l.shape("poly", [(hc - hw * 0.36, hy1 - 9), (hc + hw * 0.36, hy1 - 9), (hc + hw * 0.32, hy1 + 1), (hc - hw * 0.32, hy1 + 1)], col)
    elif r == 1:
        l.shape("poly", [(hc - hw * 0.62, hy1 - 9), (hc + hw * 0.05, hy1 - 9), (hc + hw * 0.05, hy1 + 1), (hc - hw * 0.55, hy1 + 1)], col)


def feather_cap(l, L, col, feather):
    cap(l, L, col, P(col, 0.8))
    hc, hy0, hw, r = L["hc"], L["hy0"], L["hw"], L["row"]
    fx = hc + hw * (0.35 if r != 1 else 0.3)
    l.shape("poly", [(fx, hy0 + 2), (fx + 3, hy0), (fx + 10, hy0 - 12), (fx + 7, hy0 - 12)], feather)


def flower(l, L, col):
    hc, hy0, hw, hh = L["hc"], L["hy0"], L["hw"], L["hh"]
    fx = hc + hw * 0.4 if L["row"] != 1 else hc + hw * 0.1
    fy = hy0 + hh * 0.3
    for dx, dy in ((-2, 0), (2, 0), (0, -2), (0, 2)):
        l.shape("ellipse", [fx + dx - 2, fy + dy - 2, fx + dx + 2, fy + dy + 2], col)
    l.shape("ellipse", [fx - 1, fy - 1, fx + 1, fy + 1], (250, 220, 90), shade=False)


# ------------------------------------------------------------------ Körper
def robe(l, L, col, trim, flare=7):
    cx, w, y1, r = L["cx"], L["waist"], L["y1"], L["row"]
    tw = 10 if r != 1 else 8
    if r == 1:
        pts = [(cx - tw, w - 2), (cx + tw, w - 2), (cx + tw + flare + 3, y1 - 3), (cx - tw - flare + 2, y1 - 3)]
    else:
        pts = [(cx - tw, w - 2), (cx + tw, w - 2), (cx + tw + flare, y1 - 3), (cx - tw - flare, y1 - 3)]
    l.shape("poly", pts, col)
    for f in (-0.45, 0.4):
        l.line([(cx + tw * f, w + 2), (cx + (tw + flare) * f * 1.1, y1 - 5)], P(col, 0.8), 1)
    l.line([pts[3], pts[2]], trim, 2)
    if r == 0:
        l.line([(cx, w - 1), (cx, y1 - 4)], trim, 2)
    # Kragen / Oberteil
    l.shape("poly", [(cx - tw - 1, L["neck"] + 1), (cx + tw + 1, L["neck"] + 1), (cx + tw, w), (cx - tw, w)], P(col, 1.05))
    if r == 0:
        l.shape("poly", [(cx - 4, L["neck"] + 1), (cx + 4, L["neck"] + 1), (cx, L["neck"] + 7)], trim, shade=False)
    l.line([(cx - tw, w - 1), (cx + tw, w - 1)], trim, 2)


def cape(l, L, col):
    cx, n, k, r = L["cx"], L["neck"], L["knee"], L["row"]
    if r == 2:
        l.shape("poly", [(cx - 13, n + 1), (cx + 13, n + 1), (cx + 17, k + 6), (cx + 6, k + 9), (cx - 6, k + 9), (cx - 17, k + 6)], col)
    elif r == 1:
        l.shape("poly", [(cx + 3, n + 1), (cx + 9, n + 2), (cx + 20, k + 6), (cx + 6, k + 8)], col)
    else:
        for sx in (-1, 1):
            l.shape("poly", [(cx + sx * 12, n + 1), (cx + sx * 15, n + 2), (cx + sx * 17, k + 2), (cx + sx * 13, k + 1)], P(col, 0.8))


def pauldrons(l, L, metal):
    cx, n, r = L["cx"], L["neck"], L["row"]
    if r == 1:
        l.shape("ellipse", [cx - 5, n, cx + 6, n + 8], metal)
    else:
        for sx in (-1, 1):
            l.shape("ellipse", [cx + sx * 12 - 6, n, cx + sx * 12 + 6, n + 8], metal)


def chest(l, L, metal, accent=None):
    cx, n, w, r = L["cx"], L["neck"], L["waist"], L["row"]
    tw = 9 if r != 1 else 6
    l.shape("poly", [(cx - tw, n + 2), (cx + tw, n + 2), (cx + tw - 1, w + 1), (cx - tw + 1, w + 1)], metal)
    if accent and r == 0:
        l.line([(cx, n + 4), (cx, w - 1)], accent, 2)
        l.line([(cx - 4, n + 8), (cx + 4, n + 8)], accent, 2)


def apron(l, L, col, strap):
    cx, n, w, k, r = L["cx"], L["neck"], L["waist"], L["knee"], L["row"]
    if r == 0:
        l.shape("poly", [(cx - 8, n + 6), (cx + 8, n + 6), (cx + 9, k + 3), (cx - 9, k + 3)], col)
        l.line([(cx - 8, n + 6), (cx - 6, n)], strap, 1)
        l.line([(cx + 8, n + 6), (cx + 6, n)], strap, 1)
        l.shape("poly", [(cx - 4, w + 2), (cx + 4, w + 2), (cx + 4, w + 7), (cx - 4, w + 7)], P(col, 0.8))
    elif r == 2:
        l.line([(cx - 8, n + 2), (cx + 8, w)], strap, 2)
        l.line([(cx + 8, n + 2), (cx - 8, w)], strap, 2)


def quiver(l, L, col, fletch):
    cx, n, w, r = L["cx"], L["neck"], L["waist"], L["row"]
    if r == 2:
        l.shape("poly", [(cx + 7, n - 8), (cx + 12, n - 6), (cx - 3, w + 2), (cx - 8, w)], col)
        for i in range(3):
            l.line([(cx + 8 + i * 2, n - 9 - i), (cx + 9 + i * 2, n - 13 - i)], fletch, 2)
    elif r == 1:
        l.shape("poly", [(cx + 4, n - 6), (cx + 9, n - 6), (cx + 11, w - 2), (cx + 6, w - 2)], col)
        for i in range(3):
            l.line([(cx + 4 + i * 2, n - 7), (cx + 3 + i * 2, n - 11)], fletch, 2)
    else:
        for i in range(3):
            l.line([(cx + 10 + i * 2, n - 2), (cx + 12 + i * 2, n - 7)], fletch, 2)


def backpack(l, L, col):
    cx, n, w, r = L["cx"], L["neck"], L["waist"], L["row"]
    if r == 2:
        l.shape("poly", [(cx - 10, n), (cx + 10, n), (cx + 11, w + 5), (cx - 11, w + 5)], col)
        l.shape("poly", [(cx - 10, n), (cx + 10, n), (cx + 10, n + 6), (cx - 10, n + 6)], P(col, 1.15))
        l.shape("ellipse", [cx - 2, n + 4, cx + 2, n + 8], (220, 190, 90), shade=False)
    elif r == 1:
        l.shape("poly", [(cx + 4, n), (cx + 13, n), (cx + 13, w + 4), (cx + 4, w + 4)], col)


def scarf(l, L, col):
    cx, n, r = L["cx"], L["neck"], L["row"]
    l.shape("ellipse", [cx - 10, n + 4, cx + 10, n + 10], col)
    if r == 1:
        l.shape("poly", [(cx + 6, n), (cx + 10, n + 1), (cx + 22, n + 10), (cx + 18, n + 12)], P(col, 0.9))
    elif r == 2:
        l.shape("poly", [(cx - 2, n + 2), (cx + 3, n + 2), (cx + 6, n + 18), (cx + 1, n + 19)], P(col, 0.9))




# ------------------------------------------------------------------ Gesicht (Kopf Mitte/unten)
def _eye(L):
    r = L["row"]
    if r == 0:
        return L["hy0"] + L["hh"] * 0.78
    return L["hy0"] + L["hh"] * 0.62


def glasses(l, L, frame, lens, single=False):
    hc, r = L["hc"], L["row"]
    y = _eye(L)
    if r == 0:
        xs = [hc + 5] if single else [hc - 5, hc + 5]
        for x in xs:
            l.shape("ellipse", [x - 3.5, y - 3, x + 3.5, y + 3], frame, shade=False)
            l.shape("ellipse", [x - 2, y - 1.5, x + 2, y + 1.5], lens, shade=False)
        if not single:
            l.line([(hc - 1.5, y), (hc + 1.5, y)], frame, 1)
    elif r == 1:
        x = hc - 9
        l.shape("ellipse", [x - 3, y - 3, x + 3, y + 3], frame, shade=False)
        l.shape("ellipse", [x - 1.5, y - 1.5, x + 1.5, y + 1.5], lens, shade=False)
        l.line([(x + 3, y), (hc + 4, y - 1)], frame, 1)


def eyepatch(l, L):
    hc, r, hw, hy0 = L["hc"], L["row"], L["hw"], L["hy0"]
    y = _eye(L)
    if r == 0:
        l.line([(hc - hw * 0.5, hy0 + 8), (hc + hw * 0.5, y - 2)], (40, 30, 30), 1)
        l.shape("ellipse", [hc + 2, y - 3, hc + 9, y + 3], (40, 34, 38))
    elif r == 1:
        l.line([(hc - 12, y - 2), (hc + 6, hy0 + 8)], (40, 30, 30), 1)
    else:
        l.line([(hc - hw * 0.5, hy0 + 9), (hc + hw * 0.5, hy0 + 11)], (40, 30, 30), 1)


def mouthpiece(l, L, kind):
    hc, r, hy1 = L["hc"], L["row"], L["hy1"]
    my = hy1 - (1 if r == 0 else 3)
    if r == 2:
        return
    sx = hc + 1 if r == 0 else hc - 11
    d = 1 if r == 0 else -1
    if kind == "pipe":
        l.line([(sx, my), (sx + d * 8, my + 2)], (110, 70, 44), 2)
        l.shape("ellipse", [sx + d * 8 - 2.5, my - 3, sx + d * 8 + 2.5, my + 3], (130, 84, 52))
    else:
        l.line([(sx, my), (sx + d * 7, my + 1)], (60, 130, 60), 1)
        l.shape("ellipse", [sx + d * 7 - 3, my - 3, sx + d * 7 + 3, my + 2], (220, 40, 60))


def ribbon(l, L, col):
    hc, hy0, hw, r = L["hc"], L["hy0"], L["hw"], L["row"]
    x = hc + hw * (0.28 if r != 1 else 0.05)
    y = hy0 + 3
    l.shape("poly", [(x, y), (x - 7, y - 5), (x - 7, y + 5)], col)
    l.shape("poly", [(x, y), (x + 7, y - 5), (x + 7, y + 5)], P(col, 0.85))
    l.shape("ellipse", [x - 2, y - 2, x + 2, y + 2], P(col, 1.2), shade=False)


def gasmask(l, L, col):
    mask(l, L, col)
    hc, hy1, r = L["hc"], L["hy1"], L["row"]
    if r == 0:
        for sx in (-6, 6):
            l.shape("ellipse", [hc + sx - 3, hy1 - 3, hc + sx + 3, hy1 + 3], (90, 96, 90))
    elif r == 1:
        l.shape("ellipse", [hc - 18, hy1 - 4, hc - 11, hy1 + 3], (90, 96, 90))


# ------------------------------------------------------------------ Körper (neue Berufe)
def skirt(l, L, col, trim):
    cx, w, k, r = L["cx"], L["waist"], L["knee"], L["row"]
    tw = 10 if r != 1 else 8
    l.shape("poly", [(cx - tw, w - 1), (cx + tw, w - 1), (cx + tw + 7, k - 2), (cx - tw - 7, k - 2)], col)
    l.line([(cx - tw - 7, k - 2), (cx + tw + 7, k - 2)], trim, 2)
    l.line([(cx - tw, w - 1), (cx + tw, w - 1)], trim, 2)


def beads(l, L, col):
    cx, n, r = L["cx"], L["neck"], L["row"]
    import math
    for i in range(9):
        a = math.pi * (0.1 + 0.8 * i / 8)
        x = cx + math.cos(a) * 10
        y = n + 2 + math.sin(a) * (9 if r != 2 else 4)
        l.shape("ellipse", [x - 2, y - 2, x + 2, y + 2], col)


def sash(l, L, col):
    cx, n, w, r = L["cx"], L["neck"], L["waist"], L["row"]
    if r == 1:
        l.shape("poly", [(cx - 6, w - 2), (cx + 7, w - 2), (cx + 7, w + 2), (cx - 6, w + 2)], col)
        return
    l.shape("poly", [(cx - 10, n + 2), (cx - 5, n + 2), (cx + 10, w), (cx + 5, w + 1)], col)
    l.shape("poly", [(cx - 11, w - 2), (cx + 11, w - 2), (cx + 11, w + 2), (cx - 11, w + 2)], P(col, 0.85))


def board(l, L, col, tassel):
    cap(l, L, col)
    hc, hy0, hw = L["hc"], L["hy0"], L["hw"]
    l.shape("poly", [(hc - hw * 0.55, hy0 - 2), (hc, hy0 - 7), (hc + hw * 0.55, hy0 - 2), (hc, hy0 + 3)], P(col, 0.9))
    l.line([(hc + hw * 0.35, hy0 - 2), (hc + hw * 0.45, hy0 + 9)], tassel, 1)

# ------------------------------------------------------------------ Berufe
STEEL = (176, 184, 200)
GOLD = (230, 186, 80)
LEATHER = (130, 84, 56)

COSTUMES = {
    "swordman": [lambda l, L: band(l, L, (196, 58, 52), tails=True), lambda l, L: pauldrons(l, L, STEEL)],
    "knight": [lambda l, L: cape(l, L, (52, 80, 160)), lambda l, L: chest(l, L, STEEL, GOLD), lambda l, L: pauldrons(l, L, STEEL),
               lambda l, L: helmet(l, L, STEEL, (200, 50, 50))],
    "mage": [lambda l, L: robe(l, L, (110, 66, 160), GOLD), lambda l, L: pointy(l, L, (110, 66, 160), GOLD)],
    "wizard": [lambda l, L: cape(l, L, (34, 40, 92)), lambda l, L: robe(l, L, (48, 58, 140), GOLD, 9), lambda l, L: pointy(l, L, (40, 48, 120), GOLD, brim=0.95, tall=True)],
    "archer": [lambda l, L: quiver(l, L, LEATHER, (240, 240, 230)), lambda l, L: feather_cap(l, L, (80, 140, 70), (210, 60, 50))],
    "hunter": [lambda l, L: cape(l, L, (54, 96, 58)), lambda l, L: quiver(l, L, LEATHER, (240, 240, 230)), lambda l, L: hood(l, L, (60, 106, 62))],
    "acolyte": [lambda l, L: robe(l, L, (236, 236, 244), (70, 100, 180)), lambda l, L: cap(l, L, (236, 236, 244))],
    "priest": [lambda l, L: cape(l, L, (180, 50, 60)), lambda l, L: robe(l, L, (244, 244, 248), GOLD, 8), lambda l, L: mitre(l, L, (244, 244, 248), GOLD)],
    "thief": [lambda l, L: band(l, L, (150, 40, 46), tails=True, top=True), lambda l, L: mask(l, L, (60, 54, 70))],
    "assassin": [lambda l, L: scarf(l, L, (130, 30, 50)), lambda l, L: hood(l, L, (60, 48, 82)), lambda l, L: mask(l, L, (40, 34, 52))],
    "merchant": [lambda l, L: backpack(l, L, (150, 100, 62)), lambda l, L: apron(l, L, (214, 196, 150), LEATHER), lambda l, L: cap(l, L, (196, 128, 64), (150, 90, 50))],
    "blacksmith": [lambda l, L: apron(l, L, (110, 74, 52), (70, 50, 40)), lambda l, L: goggles(l, L, (70, 52, 42), (130, 210, 240))],
    "crusader": [lambda l, L: cape(l, L, (170, 40, 46)), lambda l, L: chest(l, L, (232, 232, 240), (200, 40, 46)), lambda l, L: pauldrons(l, L, GOLD),
                 lambda l, L: helmet(l, L, (232, 232, 240), (230, 196, 90))],
    "sage": [lambda l, L: robe(l, L, (66, 112, 86), GOLD, 6), lambda l, L: scarf(l, L, (200, 170, 90)), lambda l, L: board(l, L, (52, 82, 66), GOLD)],
    "bard": [lambda l, L: cape(l, L, (40, 110, 120)), lambda l, L: scarf(l, L, (230, 200, 90)), lambda l, L: feather_cap(l, L, (40, 110, 120), (240, 240, 230))],
    "dancer": [lambda l, L: skirt(l, L, (230, 90, 120), GOLD), lambda l, L: sash(l, L, (250, 200, 90)), lambda l, L: flower(l, L, (250, 90, 130))],
    "monk": [lambda l, L: sash(l, L, (220, 120, 50)), lambda l, L: beads(l, L, (120, 76, 50)), lambda l, L: band(l, L, (200, 60, 40), tails=True)],
    "rogue": [lambda l, L: cape(l, L, (52, 60, 54)), lambda l, L: scarf(l, L, (60, 70, 62)), lambda l, L: band(l, L, (150, 36, 40), tails=True, top=True)],
    "alchemist": [lambda l, L: robe(l, L, (226, 224, 214), (120, 90, 60), 4), lambda l, L: backpack(l, L, (120, 90, 60)),
                  lambda l, L: goggles(l, L, (90, 70, 50), (120, 240, 150))],
    "npc_elder": [lambda l, L: robe(l, L, (130, 62, 52), GOLD, 9), lambda l, L: hood(l, L, (110, 52, 46), drape=True)],
    "npc_healer": [lambda l, L: robe(l, L, (240, 240, 248), (90, 170, 120)), lambda l, L: cap(l, L, (240, 240, 248))],
    "npc_guard": [lambda l, L: chest(l, L, STEEL, (200, 60, 60)), lambda l, L: pauldrons(l, L, STEEL), lambda l, L: helmet(l, L, STEEL, (60, 90, 170))],
    "npc_smith": [lambda l, L: apron(l, L, (110, 74, 52), (70, 50, 40)), lambda l, L: goggles(l, L, (70, 52, 42), (240, 170, 80))],
    "npc_shop": [lambda l, L: apron(l, L, (240, 232, 214), (160, 120, 80)), lambda l, L: band(l, L, (60, 140, 140))],
    "npc_guide": [lambda l, L: scarf(l, L, (250, 200, 220)), lambda l, L: flower(l, L, (250, 120, 160))],
}


HAT_FUNCS = {"pointy", "helmet", "hood", "cap", "band", "mitre", "goggles", "mask", "feather_cap", "flower", "board"}


def _is_hat(f):
    return any(n in HAT_FUNCS for n in f.__code__.co_names)


def shield_round(l, L, col, rim, big=False):
    cx, n, w, r = L["cx"], L["neck"], L["waist"], L["row"]
    rad = 9 if big else 7
    if r == 0:
        x, y = cx + 13, (n + w) / 2 + 3
    elif r == 1:
        x, y = cx - 6, (n + w) / 2 + 4
    else:
        x, y = cx - 13, (n + w) / 2 + 3
    if big:
        l.shape("poly", [(x - rad, y - rad - 2), (x + rad, y - rad - 2), (x + rad, y + rad - 2), (x, y + rad + 4), (x - rad, y + rad - 2)], col)
    else:
        l.shape("ellipse", [x - rad, y - rad, x + rad, y + rad], rim)
        l.shape("ellipse", [x - rad + 2, y - rad + 2, x + rad - 2, y + rad - 2], col)
    l.shape("ellipse", [x - 2, y - 2, x + 2, y + 2], GOLD)


EQUIP = {
    "hd_band": [lambda l, L: band(l, L, (220, 220, 230), tails=True)],
    "hd_cap": [lambda l, L: cap(l, L, (150, 100, 62), (120, 80, 50))],
    "hd_helm": [lambda l, L: helmet(l, L, STEEL, (90, 90, 100))],
    "hd_wizhat": [lambda l, L: pointy(l, L, (90, 60, 140), GOLD)],
    "gm_hood": [lambda l, L: cape(l, L, (120, 96, 70))],
    "hd_ribbon": [lambda l, L: ribbon(l, L, (230, 60, 90))],
    "hd_glasses": [lambda l, L: glasses(l, L, (60, 50, 50), (200, 230, 250))],
    "hd_shades": [lambda l, L: glasses(l, L, (30, 30, 34), (40, 40, 60))],
    "hd_monocle": [lambda l, L: glasses(l, L, (220, 180, 80), (210, 235, 250), single=True)],
    "hd_eyepatch": [lambda l, L: eyepatch(l, L)],
    "hd_pipe": [lambda l, L: mouthpiece(l, L, "pipe")],
    "hd_rose": [lambda l, L: mouthpiece(l, L, "rose")],
    "hd_ironmask": [lambda l, L: mask(l, L, (150, 152, 164))],
    "hd_gasmask": [lambda l, L: gasmask(l, L, (110, 116, 110))],
    "gm_muffler": [lambda l, L: scarf(l, L, (200, 60, 60)), lambda l, L: cape(l, L, (170, 50, 50))],
    "gm_riding": [lambda l, L: cape(l, L, (180, 40, 50))],
    "sh_guard": [lambda l, L: shield_round(l, L, (150, 110, 70), (90, 70, 50))],
    "sh_buckler": [lambda l, L: shield_round(l, L, (170, 180, 200), (110, 116, 130))],
    "sh_tower": [lambda l, L: shield_round(l, L, (90, 110, 170), STEEL, True)],
}


def build_layer(funcs, out):
    if not funcs:
        return
    sheet = Image.new("RGBA", (FW * COLS, FH * ROWS), (0, 0, 0, 0))
    for r in range(ROWS):
        for ci in range(COLS):
            L = marks(r, ci)
            l = Layer()
            for f in funcs:
                f(l, L)
            l.outline()
            sheet.paste(l.img, (ci * FW, r * FH))
    sheet.save(D + out)


def build(job):
    fs = COSTUMES[job]
    build_layer([f for f in fs if not _is_hat(f)], "costume_%s.png" % job)
    build_layer([f for f in fs if _is_hat(f)], "costume_%s_hat.png" % job)


if __name__ == "__main__":
    import os
    for f in os.listdir(D):
        if f.startswith("costume_"):
            os.remove(D + f)
    for j in COSTUMES:
        build(j)
    for k, fs in EQUIP.items():
        build_layer(fs, "equip_%s.png" % k)
    print(len(COSTUMES), "Kostüme,", len(EQUIP), "Ausrüstungsteile erzeugt")
