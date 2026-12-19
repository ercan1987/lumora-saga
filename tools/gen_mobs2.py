#!/usr/bin/env python3
"""Monster-Sprites v2: dieselben Designs, in doppelter Auflösung gezeichnet (weichere Schattierung),
mit farbigen Konturen und Bodenschattierung."""
import os, sys, json
sys.path.insert(0, os.path.dirname(__file__))
import gen_art as G
from gen_chars2 import selout

K = 2


class SC(G.C):
    """Zeichnet in K-facher Auflösung: Koordinaten werden skaliert, Rundungen bleiben glatt."""
    raw = False

    def px(s, x, y, c):
        if s.raw:
            return G.C.px(s, x, y, c)
        for dy in range(K):
            for dx in range(K):
                G.C.px(s, int(x) * K + dx, int(y) * K + dy, c)

    def _base(s, fn, *a):
        s.raw = True
        try:
            fn(s, *a)
        finally:
            s.raw = False

    def rect(s, x0, y0, x1, y1, c):
        s._base(G.C.rect, int(x0) * K, int(y0) * K, int(x1) * K + K - 1, int(y1) * K + K - 1, c)

    def hline(s, x0, x1, y, c):
        s.rect(x0, y, x1, y, c)

    def vline(s, x, y0, y1, c):
        s.rect(x, y0, x, y1, c)

    def blob(s, cx, cy, rx, ry, c, light=True):
        s._base(G.C.blob, cx * K, cy * K, rx * K, ry * K, c, light)

    def line(s, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * K) + 1
        s.raw = True
        for i in range(n + 1):
            t = i / max(1, n)
            x = (x0 + (x1 - x0) * t) * K
            y = (y0 + (y1 - y0) * t) * K
            for dx in range(K):
                for dy in range(K):
                    G.C.px(s, round(x) + dx, round(y) + dy, c)
        s.raw = False


def gen():
    for name, (w, h, fn) in G.MOBS.items():
        frames = []
        for f in (0, 1):
            inner = SC(w * K, h * K)
            fn(inner, f)
            c = G.C(w * K + 4, h * K + 4)
            c.im.paste(inner.im, (2, 2), inner.im)
            c.p = c.im.load()
            selout(c)
            frames.append(c.scaled(2))
        G.save(G.sheet(frames, 2), "mobs", f"{name}.png")
    print("Monster v2 erzeugt.")


if __name__ == "__main__":
    gen()
