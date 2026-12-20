#!/usr/bin/env python3
"""Kleine Tiere für das Dorfleben (Pixelart, 1 Pixel = 1 Bildpunkt im Spiel)."""
import numpy as np
from PIL import Image

OL = (40, 30, 34, 255)


def canvas(w, h):
    return np.zeros((h, w, 4), np.uint8)


def put(a, x, y, c):
    if 0 <= y < a.shape[0] and 0 <= x < a.shape[1]:
        a[y, x] = (*c, 255) if len(c) == 3 else c


def ellipse(a, cx, cy, rx, ry, cols):
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if d <= 1.0:
                l = (x - cx) / rx + (y - cy) / ry
                put(a, x, y, cols[0] if l < -0.6 else cols[1] if l < 0.5 else cols[2])


def outline(a):
    m = a[..., 3] > 0
    o = np.zeros_like(m)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        o |= np.roll(np.roll(m, dy, 0), dx, 1)
    o &= ~m
    a[o] = OL
    return a


def chicken(frame):
    a = canvas(20, 18)
    W = [(255, 255, 250), (236, 232, 226), (196, 190, 196)]
    peck = frame == 2
    bx, by = 10, 10
    ellipse(a, bx, by, 5.5, 4.2, W)
    # Schwanz
    for k in range(3):
        put(a, bx + 5 + k // 2, by - 3 - k, W[1])
        put(a, bx + 6, by - 2 - k, W[2])
    hx, hy = (bx - 5, by + 1) if peck else (bx - 4, by - 4)
    ellipse(a, hx, hy, 2.6, 2.6, W)
    put(a, hx - 1, hy - 3, (220, 50, 50)); put(a, hx, hy - 3, (230, 60, 60)); put(a, hx, hy - 4, (200, 40, 40))
    put(a, hx - 3, hy, (240, 160, 40)); put(a, hx - 4, hy, (230, 140, 30))
    put(a, hx - 1, hy - 1, (30, 20, 20))
    put(a, hx - 1, hy + 2, (220, 60, 60))
    # Flügel
    for x in range(bx - 1, bx + 4):
        put(a, x, by - 1 + (x - bx) // 3, W[2])
    legs = [(bx - 1, bx + 2), (bx - 2, bx + 2), (bx - 1, bx + 2), (bx, bx + 2)][frame]
    for lx in legs:
        for y in range(by + 4, by + 7):
            put(a, lx, y, (230, 150, 40))
        put(a, lx - 1, by + 6, (230, 150, 40))
    return outline(a)


def butterfly(frame, col):
    a = canvas(9, 7)
    c1 = col
    c2 = tuple(int(v * 0.7) for v in col)
    if frame == 0:
        for x, y in [(1, 1), (2, 1), (1, 2), (2, 2), (3, 2), (2, 3), (6, 1), (7, 1), (5, 2), (6, 2), (7, 2), (6, 3)]:
            put(a, x, y, c1)
        for x, y in [(2, 4), (3, 4), (5, 4), (6, 4)]:
            put(a, x, y, c2)
    else:
        for x, y in [(2, 2), (3, 2), (3, 3), (5, 2), (6, 2), (5, 3)]:
            put(a, x, y, c1)
    for y in range(1, 5):
        put(a, 4, y, (50, 36, 40))
    return a


def sheet(frames):
    h = max(f.shape[0] for f in frames)
    w = max(f.shape[1] for f in frames)
    out = np.zeros((h, w * len(frames), 4), np.uint8)
    for i, f in enumerate(frames):
        out[h - f.shape[0]:, i * w:i * w + f.shape[1]] = f
    return Image.fromarray(out, "RGBA")


sheet([chicken(i) for i in range(4)]).save("assets/critters/chicken.png")
for name, col in [("bfly_yellow", (250, 220, 90)), ("bfly_blue", (120, 180, 250)), ("bfly_pink", (250, 150, 200)), ("bfly_white", (250, 250, 240))]:
    sheet([butterfly(0, col), butterfly(1, col)]).save("assets/critters/%s.png" % name)
print("Tiere erzeugt")
