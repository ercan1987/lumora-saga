#!/usr/bin/env python3
"""Verzierte JRPG-Rahmen (9-Slice) für Fenster, Knöpfe und Titelleisten: Nachtblau mit Goldkante,
Eckornamente mit kleinem Edelstein. Mit 4-fachem Supersampling gezeichnet."""
from PIL import Image, ImageDraw
import os
OUT = "assets/ui"
S = 4


def grad(d, box, c1, c2, r=0):
    x0, y0, x1, y1 = box
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0 - 1)
        c = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(len(c1)))
        d.line([(x0, y), (x1 - 1, y)], fill=c)


def rounded_mask(w, h, r):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, w - 1, h - 1], r, fill=255)
    return m


def layer(w, h, r, c1, c2):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    g = Image.new("RGBA", (w, h))
    grad(ImageDraw.Draw(g), (0, 0, w, h), c1, c2)
    im.paste(g, (0, 0), rounded_mask(w, h, r))
    return im


def frame(name, size=96, r=10, fill=((24, 32, 64, 246), (10, 14, 32, 246)), gold=((250, 226, 160, 255), (170, 124, 62, 255)), ornate=True):
    W = size * S
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    # Schatten/Kontur
    im.alpha_composite(layer(W, W, r * S, (6, 6, 14, 230), (6, 6, 14, 230)))
    # Gold
    o = 2 * S
    im.alpha_composite(layer(W - 2 * o, W - 2 * o, (r - 2) * S, gold[0], gold[1]), (o, o))
    # dunkle Innenlinie
    o2 = o + 3 * S
    im.alpha_composite(layer(W - 2 * o2, W - 2 * o2, (r - 4) * S, (20, 14, 10, 255), (20, 14, 10, 255)), (o2, o2))
    # Füllung
    o3 = o2 + S
    im.alpha_composite(layer(W - 2 * o3, W - 2 * o3, (r - 5) * S, fill[0], fill[1]), (o3, o3))
    d = ImageDraw.Draw(im)
    # feine helle Linie innen oben
    d.line([(o3 + 6 * S, o3 + S), (W - o3 - 6 * S, o3 + S)], fill=(120, 150, 220, 90), width=S)
    if ornate:
        for cx, cy in [(o + 5 * S, o + 5 * S), (W - o - 5 * S, o + 5 * S), (o + 5 * S, W - o - 5 * S), (W - o - 5 * S, W - o - 5 * S)]:
            k = 6 * S
            d.polygon([(cx, cy - k), (cx + k, cy), (cx, cy + k), (cx - k, cy)], fill=(70, 46, 22, 255))
            k2 = 5 * S
            d.polygon([(cx, cy - k2), (cx + k2, cy), (cx, cy + k2), (cx - k2, cy)], fill=gold[0])
            k3 = 2 * S + 2
            d.polygon([(cx, cy - k3), (cx + k3, cy), (cx, cy + k3), (cx - k3, cy)], fill=(90, 170, 255, 255))
            d.ellipse([cx - S, cy - S - 2, cx, cy - 2], fill=(220, 240, 255, 255))
        # Mitte oben/unten: kleine Zierspitze
        for cy, sgn in [(o + S, 1), (W - o - S, -1)]:
            cx = W // 2
            d.polygon([(cx - 7 * S, cy), (cx, cy + sgn * 4 * S), (cx + 7 * S, cy)], fill=gold[0])
    im = im.resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name + ".png"))


def button(name, c1, c2, border, top=(255, 255, 255, 40), w=48, h=32, r=8):
    W, H = w * S, h * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    im.alpha_composite(layer(W, H, r * S, (4, 4, 10, 200), (4, 4, 10, 200)))
    im.alpha_composite(layer(W - 2 * S, H - 2 * S, (r - 1) * S, border, border), (S, S))
    o = S + int(1.5 * S)
    im.alpha_composite(layer(W - 2 * o, H - 2 * o, (r - 2) * S, c1, c2), (o, o))
    d = ImageDraw.Draw(im)
    d.line([(o + 4 * S, o + S), (W - o - 4 * S, o + S)], fill=top, width=S)
    im = im.resize((w, h), Image.LANCZOS)
    im.save(os.path.join(OUT, name + ".png"))


def titlebar(name, w=64, h=30):
    W, H = w * S, h * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    im.alpha_composite(layer(W, H, 7 * S, (64, 84, 150, 255), (28, 38, 82, 255)))
    d = ImageDraw.Draw(im)
    d.line([(6 * S, H - 2 * S), (W - 6 * S, H - 2 * S)], fill=(232, 196, 120, 255), width=2 * S)
    d.line([(8 * S, 2 * S), (W - 8 * S, 2 * S)], fill=(160, 190, 255, 80), width=S)
    im = im.resize((w, h), Image.LANCZOS)
    im.save(os.path.join(OUT, name + ".png"))


def slot(name, w=44, sel=False):
    W = w * S
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    im.alpha_composite(layer(W, W, 6 * S, (4, 4, 10, 220), (4, 4, 10, 220)))
    bc = (236, 200, 120, 255) if sel else (70, 84, 128, 255)
    im.alpha_composite(layer(W - 2 * S, W - 2 * S, 5 * S, bc, bc), (S, S))
    o = 3 * S if sel else 2 * S
    im.alpha_composite(layer(W - 2 * o, W - 2 * o, 4 * S, (16, 20, 40, 240) if not sel else (60, 46, 18, 245), (8, 10, 22, 240) if not sel else (34, 26, 10, 245)), (o, o))
    d = ImageDraw.Draw(im)
    d.line([(o + 3 * S, W - o - 2 * S), (W - o - 3 * S, W - o - 2 * S)], fill=(0, 0, 0, 90), width=S)
    im = im.resize((w, w), Image.LANCZOS)
    im.save(os.path.join(OUT, name + ".png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    frame("frame")
    frame("frame_small", size=48, r=7, ornate=False)
    button("btn", (58, 74, 132, 250), (30, 40, 82, 250), (96, 118, 190, 255))
    button("btn_hover", (78, 98, 168, 255), (40, 54, 108, 255), (240, 206, 130, 255), top=(255, 240, 200, 70))
    button("btn_pressed", (22, 28, 58, 255), (38, 48, 92, 255), (240, 206, 130, 255), top=(255, 255, 255, 10))
    button("btn_disabled", (36, 38, 52, 170), (26, 28, 40, 170), (60, 64, 84, 170), top=(255, 255, 255, 10))
    button("btn_gold", (120, 92, 36, 255), (70, 50, 18, 255), (250, 222, 150, 255), top=(255, 240, 200, 90))
    titlebar("titlebar")
    slot("slot")
    slot("slot_sel", sel=True)
    print("UI-Rahmen erzeugt")
