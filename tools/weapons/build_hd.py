#!/usr/bin/env python3
"""Vierfach vergrößerte Waffenbilder (Scale2x zweimal, kantenerhaltend) nach assets/weapons_hd/.
Frei gedrehte Waffen werden daraus abgetastet: So bleiben Klingen beim Drehen glatt statt zackig.
Aufruf im Projektordner: python3 tools/weapons/build_hd.py"""
import glob, os
import numpy as np
from PIL import Image


def scale2x(a):
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), "edge")
    e, b, h, d, f = p[1:-1, 1:-1], p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    eq = lambda x, y: (x == y).all(-1)
    ok = ~eq(b, h) & ~eq(d, f)
    o = np.repeat(np.repeat(a, 2, 0), 2, 1)
    for (yy, xx, m, src) in [(0, 0, eq(d, b), d), (0, 1, eq(b, f), f), (1, 0, eq(d, h), d), (1, 1, eq(h, f), f)]:
        s = o[yy::2, xx::2]
        c = ok & m
        s[c] = src[c]
    return o


def clean(a):
    """Lose Einzelpixel (Schmutz in alten Waffenbildern) entfernen."""
    s = np.pad(a[..., 3] > 0, 2)
    lab = np.zeros(s.shape, int)
    n = 0
    for y, x in zip(*np.nonzero(s)):
        if lab[y, x]:
            continue
        n += 1
        st = [(y, x)]
        lab[y, x] = n
        while st:
            cy, cx = st.pop()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    q = (cy + dy, cx + dx)
                    if s[q] and not lab[q]:
                        lab[q] = n
                        st.append(q)
    for i in range(1, n + 1):
        if (lab == i).sum() < 6:
            a[(lab == i)[2:-2, 2:-2]] = 0
    return a


os.makedirs("assets/weapons_hd", exist_ok=True)
for f in sorted(glob.glob("assets/weapons/wp_*.png")):
    a = np.array(Image.open(f).convert("RGBA"))
    a[a[..., 3] < 128] = 0
    a[a[..., 3] >= 128, 3] = 255
    Image.fromarray(scale2x(scale2x(clean(a)))).save("assets/weapons_hd/" + os.path.basename(f))
print("fertig")
