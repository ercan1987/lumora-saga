#!/usr/bin/env python3
"""Handgemachte Pixelart-Texturen (128x128, kachelbar) im Stil liebevoller Pixel-JRPGs.

Statt Rauschen arbeiten alle Texturen mit klaren Formen: Grasbüschel mit Licht und Schatten,
abgerundete Pflastersteine mit Lichtkante, Kieselsteine mit Schlagschatten, Dachziegel in
Schuppenform, Blattbüschel mit Konturen. Begrenzte Paletten, kein flächiges Dithering.
Gleiche Dateinamen wie zuvor (assets/tex3d), doppelte Kantenlänge bei halber UV-Skalierung:
gleiche Pixeldichte wie die Figuren, aber viermal größere Kachel = keine sichtbare Wiederholung.
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

OUT = "assets/tex3d"
N = 128


def R(seed):
    return np.random.default_rng(seed)


def noise(seed, sigma, n=N):
    f = ndimage.gaussian_filter(R(seed).random((n, n)), sigma, mode="wrap")
    return (f - f.min()) / (f.max() - f.min() + 1e-9)


def poster(f, cols, cuts=None, seed=0, rough=0.05):
    """Weiche Werte in klare Farbflächen aufteilen; leicht aufgeraute Kanten statt Dithering."""
    f = f + (noise(seed + 999, 0.7) - 0.5) * rough
    k = len(cols)
    if cuts is None:
        cuts = [(i + 1) / k for i in range(k - 1)]
    idx = np.digitize(f, cuts)
    return np.array(cols, np.uint8)[idx].astype(np.int32)


def put(a, x, y, c):
    a[int(y) % a.shape[0], int(x) % a.shape[1]] = c


def save(name, a, hs=1.6, height=None):
    a = np.clip(a, 0, 255).astype(np.uint8)
    Image.fromarray(a, "RGB").save(os.path.join(OUT, name + ".png"))
    lum = (a.astype(float).mean(2) / 255.0) if height is None else height
    gx = (np.roll(lum, -1, 1) - np.roll(lum, 1, 1)) * hs
    gy = (np.roll(lum, -1, 0) - np.roll(lum, 1, 0)) * hs
    n = np.dstack([-gx, gy, np.ones_like(lum)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_n.png"))


def mix(c1, c2, t):
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))


def voronoi(pts, n=N, sx=1.0, sy=1.0):
    """Abstand zum nächsten / zweitnächsten Punkt (kachelbar) und Zellindex."""
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    d1 = np.full((n, n), 1e9)
    d2 = np.full((n, n), 1e9)
    cell = np.zeros((n, n), int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(xx - px)
        dx = np.minimum(dx, n - dx) * sx
        dy = np.abs(yy - py)
        dy = np.minimum(dy, n - dy) * sy
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        cell = np.where(closer, i, cell)
        d1 = np.where(closer, d, d1)
    return d1, d2, cell


def rel(pts, cell, n=N):
    """Pixelposition relativ zum Zellmittelpunkt (kachelbar)."""
    yy, xx = np.mgrid[0:n, 0:n].astype(float)
    cx = pts[cell, 0]
    cy = pts[cell, 1]
    dx = (xx - cx + n / 2) % n - n / 2
    dy = (yy - cy + n / 2) % n - n / 2
    return dx, dy


# ================================================================== Gras & Waldboden
def grass(name, base, clump, flowers=(), seed=1, clumps=150, n_flower=12, leaves=(), n_leaves=0, twigs=0):
    """base: 3 Grundtöne (dunkel→hell) für große, weiche Flächen.
    clump: (Schatten, Halm dunkel, Halm hell, Spitze) für die Büschel."""
    f = noise(seed, 11) * 0.65 + noise(seed + 1, 4) * 0.35
    a = poster(f, base, [0.36, 0.64], seed)
    r = R(seed + 7)
    sh, d, l, hi = clump
    light = f
    for _ in range(clumps):
        x, y = r.integers(0, N, 2)
        lit = light[y, x] > 0.5
        w = int(r.integers(2, 4))
        # Schatten unter dem Büschel
        for dx in range(-w - 1, w + 2):
            put(a, x + dx, y + 1, sh)
        for b in range(-w, w + 1):
            hgt = int(r.integers(3, 6)) - abs(b) + (1 if lit else 0)
            lean = 1 if b > 0 else (-1 if b < 0 else 0)
            for k in range(max(2, hgt)):
                px = x + b + (lean if k >= hgt - 2 else 0)
                c = hi if k == hgt - 1 else (l if k >= hgt // 2 else d)
                if not lit and c == hi:
                    c = l
                put(a, px, y - k, c)
    for _ in range(n_flower if flowers else 0):
        x, y = r.integers(0, N, 2)
        c = flowers[r.integers(0, len(flowers))]
        put(a, x, y + 1, sh)
        put(a, x + 1, y + 1, sh)
        for dx, dy in ((0, 0), (1, 0), (0, -1), (1, -1), (-1, -1), (0, -2), (2, -1), (1, -2)):
            if r.random() < 0.85:
                put(a, x + dx, y + dy, c)
        put(a, x + 0.5, y - 1, (255, 246, 200))
    for _ in range(n_leaves):
        x, y = r.integers(0, N, 2)
        c = leaves[r.integers(0, len(leaves))]
        dark = mix(c, (20, 16, 10), 0.45)
        horiz = r.random() < 0.5
        for k in range(4):
            put(a, x + (k if horiz else k // 2), y + (0 if horiz else k), c)
        put(a, x + (1 if horiz else 0), y + 1, dark)
    for _ in range(twigs):
        x, y = r.integers(0, N, 2)
        ln = int(r.integers(4, 9))
        dy = r.choice([-1, 0, 1])
        for k in range(ln):
            put(a, x + k, y + (k * dy) // 3, (88, 62, 40))
            put(a, x + k, y + (k * dy) // 3 + 1, (40, 30, 24))
    save(name, a, 1.4)


# ================================================================== Erde, Sand, Kruste
def dirt(name, base, peb, seed=10, pebbles=40, cracks=6, sprigs=0, sprig_cols=None):
    f = noise(seed, 9) * 0.6 + noise(seed + 2, 3) * 0.4
    a = poster(f, base, [0.3, 0.55, 0.78], seed)
    r = R(seed + 3)
    # feine Körnung, nur einzelne Pixel
    for _ in range(260):
        x, y = r.integers(0, N, 2)
        put(a, x, y, base[0] if r.random() < 0.55 else base[-1])
    hi, mid, lo, shadow = peb
    for _ in range(pebbles):
        x, y = r.integers(0, N, 2)
        w = int(r.integers(2, 5))
        h = max(1, w - int(r.integers(0, 2)))
        for dy in range(h):
            for dx in range(w):
                if (dx in (0, w - 1)) and (dy in (0, h - 1)) and w > 2:
                    continue
                put(a, x + dx, y + dy, hi if dy == 0 else (mid if dy < h - 1 else lo))
        for dx in range(1, w + 1):
            put(a, x + dx, y + h, shadow)
    for _ in range(cracks):
        x, y = r.integers(0, N, 2)
        for k in range(int(r.integers(6, 14))):
            put(a, x, y, shadow)
            x += r.integers(0, 2)
            y += r.choice([-1, 0, 1])
    for _ in range(sprigs):
        x, y = r.integers(0, N, 2)
        put(a, x, y + 1, shadow)
        put(a, x + 1, y + 1, shadow)
        put(a, x, y, sprig_cols[0])
        put(a, x + 1, y - 1, sprig_cols[1])
        put(a, x - 1, y - 1, sprig_cols[1])
        put(a, x, y - 2, sprig_cols[1])
    save(name, a, 1.5)


def sand(name, cols, seed=30, shells=8):
    f = noise(seed, 12) * 0.7 + noise(seed + 1, 5) * 0.3
    a = poster(f, cols[1:4], [0.4, 0.68], seed)
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    warp = noise(seed + 2, 7) * 10.0
    ph = (yy + warp + 3 * np.sin(xx / N * 2 * np.pi * 2)) / N * 2 * np.pi * 7
    s = np.sin(ph)
    patch = noise(seed + 3, 14) > 0.42
    crest = (s > 0.93) & patch
    trough = (np.roll(s, -1, 0) > 0.93) & ~crest & patch
    a[crest] = cols[4]
    a[trough] = cols[0]
    r = R(seed + 5)
    for _ in range(140):
        x, y = r.integers(0, N, 2)
        put(a, x, y, cols[0] if r.random() < 0.5 else cols[4])
    for _ in range(shells):
        x, y = r.integers(0, N, 2)
        put(a, x, y, (250, 236, 220))
        put(a, x + 1, y, (236, 200, 180))
        put(a, x, y + 1, mix(cols[0], (90, 60, 40), 0.4))
    save(name, a, 1.2)


def hardpan(name, cols, line, seed=11):
    r = R(seed)
    pts = r.random((26, 2)) * N
    d1, d2, cell = voronoi(pts)
    tone = r.random(len(pts))
    f = tone[cell] * 0.5 + noise(seed + 1, 6) * 0.5
    a = poster(f, cols[1:4], [0.38, 0.66], seed)
    edge = (d2 - d1) < 1.3
    a[edge] = line
    below = np.roll(edge, 1, 0) & ~edge
    a[below] = cols[0]
    above = np.roll(edge, -1, 0) & ~edge
    a[above] = cols[4]
    for _ in range(90):
        x, y = r.integers(0, N, 2)
        put(a, x, y, cols[0] if r.random() < 0.5 else cols[4])
    save(name, a, 1.8)


# ================================================================== Steine
def cobble(name, stone_cols, mortar, moss, hi, lo, seed=20, rows=8):
    r = R(seed)
    pts = []
    rh = N / rows
    for row in range(rows):
        x = r.random() * 8
        while x < N - 4:
            w = r.uniform(13, 21)
            pts.append(((x + w / 2) % N, (row + 0.5) * rh + r.uniform(-2.5, 2.5)))
            x += w
    pts = np.array(pts)
    d1, d2, cell = voronoi(pts, sx=1.0, sy=1.15)
    e = d2 - d1
    dx, dy = rel(pts, cell)
    tone = r.integers(0, len(stone_cols) - 1, len(pts))
    a = np.array(stone_cols, np.int32)[tone[cell]]
    # leichte Wölbung: Mitte etwas heller
    rr = np.sqrt(dx * dx + dy * dy)
    a = np.where((rr < 3.5)[..., None], np.minimum(a + 10, 255), a)
    # Lichtkante oben/links, Schatten unten/rechts
    edge_zone = e < 3.2
    a = np.where((edge_zone & (dy < -1) & (e >= 1.6))[..., None], np.array(hi), a)
    a = np.where((edge_zone & (dy > 1) & (e >= 1.6))[..., None], np.array(lo), a)
    a = np.where((edge_zone & (dx > 2) & (dy >= -1) & (e >= 1.6))[..., None], np.array(mix(lo, stone_cols[0], 0.5)), a)
    mort = e < 1.6
    a[mort] = mortar
    m = mort & (noise(seed + 4, 3) > 0.62)
    a[m] = moss
    # Sprenkel
    for _ in range(220):
        x, y = r.integers(0, N, 2)
        if not mort[y, x]:
            put(a, x, y, mix(tuple(a[y, x]), lo, 0.35))
    h = np.clip(e / 4.0, 0, 1)
    save(name, a, 2.4, height=h)


def cave_ground(name, cols, crack, glow=None, seed=21, slabs=30):
    r = R(seed)
    pts = r.random((slabs, 2)) * N
    d1, d2, cell = voronoi(pts)
    dx, dy = rel(pts, cell)
    e = d2 - d1
    tone = r.random(len(pts))
    f = tone[cell] * 0.6 + noise(seed + 1, 5) * 0.4
    a = poster(f, cols[1:4], [0.4, 0.7], seed)
    a = np.where(((e < 2.4) & (e >= 1.0) & (dy < 0))[..., None], np.array(cols[4]), a)
    a = np.where(((e < 2.6) & (e >= 1.0) & (dy > 0))[..., None], np.array(cols[0]), a)
    a[e < 1.0] = crack
    for _ in range(160):
        x, y = r.integers(0, N, 2)
        put(a, x, y, cols[0] if r.random() < 0.6 else cols[4])
    if glow:
        for _ in range(22):
            x, y = r.integers(0, N, 2)
            put(a, x, y, glow)
            put(a, x + 1, y, mix(glow, cols[2], 0.5))
            put(a, x, y + 1, mix(glow, cols[2], 0.5))
    save(name, a, 1.8, height=np.clip(e / 4, 0, 1))


def rockface(name, cols, outline, light, seed=45, rows=5, squash=1.9):
    """Klippenwand: geschichtete, kantige Felsbrocken mit Oberlicht und Schattenfuge."""
    r = R(seed)
    pts = []
    rh = N / rows
    for row in range(rows):
        x = r.random() * 10
        while x < N - 4:
            w = r.uniform(18, 34)
            pts.append(((x + w / 2) % N, (row + 0.5) * rh + r.uniform(-3, 3)))
            x += w
    pts = np.array(pts)
    d1, d2, cell = voronoi(pts, sx=1.0 / squash * 1.6, sy=1.0)
    dx, dy = rel(pts, cell)
    e = d2 - d1
    tone = r.random(len(pts))
    # oben heller, unten dunkler je Brocken
    v = tone[cell] * 0.35 + np.clip(0.5 - dy / rh, 0, 1) * 0.5 + noise(seed + 1, 2) * 0.15
    a = poster(v, cols[0:4], [0.32, 0.55, 0.75], seed, 0.08)
    a = np.where(((e < 2.6) & (e >= 1.2) & (dy < -2))[..., None], np.array(light), a)
    a = np.where(((e < 3.4) & (e >= 1.2) & (dy > 2))[..., None], np.array(mix(cols[0], outline, 0.5)), a)
    a[e < 1.2] = outline
    # Risse
    for _ in range(14):
        x, y = r.integers(0, N, 2)
        for k in range(int(r.integers(3, 8))):
            put(a, x, y, outline)
            y += 1
            x += r.choice([-1, 0, 0, 1])
    # ein paar Moos-/Sandsprenkel oben auf den Brocken
    save(name, a, 2.6, height=np.clip(e / 5, 0, 1) * 0.6 + np.clip(-dy / rh + 0.5, 0, 1) * 0.4)


def bricks(name, cols, mortar, hi, lo, rows=8, seed=50):
    r = R(seed)
    a = np.zeros((N, N, 3), np.int32)
    rh = N // rows
    for row in range(rows):
        off = (row % 2) * 8 + int(r.integers(0, 3))
        x = -off
        while x < N:
            w = int(r.integers(14, 20))
            c = np.array(cols[int(r.integers(0, len(cols)))])
            for yy in range(row * rh, row * rh + rh):
                for xx in range(x, x + w):
                    a[yy % N, xx % N] = c
            for xx in range(x + 1, x + w - 1):
                put(a, xx, row * rh + 1, hi)
                put(a, xx, row * rh + rh - 2, lo)
            for yy in range(row * rh, row * rh + rh):
                put(a, x, yy, mortar)
            x += w
        for xx in range(N):
            put(a, xx, row * rh, mortar)
    for _ in range(200):
        x, y = r.integers(0, N, 2)
        if tuple(a[y, x]) != tuple(mortar):
            put(a, x, y, mix(tuple(a[y, x]), lo, 0.3))
    save(name, a, 2.0)


def plaster(name, cols, crack, brick, seed=60):
    f = noise(seed, 14) * 0.6 + noise(seed + 1, 5) * 0.4
    a = poster(f, cols, [0.25, 0.55, 0.8], seed, 0.04)
    r = R(seed + 2)
    for _ in range(2):
        # abgeplatzter Putz mit Ziegeln darunter
        x, y = r.integers(0, N, 2)
        for k in range(3):
            for xx in range(x + k * 6, x + k * 6 + 5):
                for yy in range(y + (k % 2) * 3, y + (k % 2) * 3 + 3):
                    put(a, xx, yy, brick)
        for xx in range(x - 1, x + 18):
            put(a, xx, y - 1, crack)
    for _ in range(5):
        x, y = r.integers(0, N, 2)
        for k in range(int(r.integers(5, 12))):
            put(a, x, y, crack)
            x += r.choice([-1, 0, 1])
            y += 1
    for _ in range(120):
        x, y = r.integers(0, N, 2)
        put(a, x, y, cols[0] if r.random() < 0.5 else cols[-1])
    save(name, a, 0.9)


def roof(name, cols, line, hi, seed=70, tw=16, th=8):
    """Schuppen-/Biberschwanzziegel: helle Oberkante, dunkler Rundbogen unten, leichte Farbvarianz."""
    r = R(seed)
    a = np.zeros((N, N, 3), np.int32)
    rows = N // th
    for row in range(rows):
        off = (row % 2) * (tw // 2)
        for col in range(N // tw + 1):
            x0 = col * tw - off
            c = cols[int(r.integers(1, len(cols) - 1))] if r.random() < 0.85 else cols[0]
            for yy in range(th):
                for xx in range(tw):
                    # Rundbogen unten
                    cx = xx - (tw - 1) / 2
                    bottom = th - 1 - int(round((cx * cx) / ((tw / 2) ** 2) * 3))
                    if yy > bottom:
                        continue
                    k = c
                    if yy == 0 or yy == 1:
                        k = mix(c, hi, 0.55 if yy == 0 else 0.25)
                    if yy >= bottom - 1:
                        k = line if yy == bottom else mix(c, line, 0.45)
                    if xx == 0:
                        k = mix(k, line, 0.5)
                    put(a, x0 + xx, row * th + yy + th // 2, k)
    # Zeilen ohne Füllung (Lücken) mit dunkler Farbe
    blank = a.sum(2) == 0
    a[blank] = line
    for _ in range(40):
        x, y = r.integers(0, N, 2)
        put(a, x, y, mix(tuple(a[y, x]), line, 0.3))
    save(name, a, 2.2)


def planks(name, cols, line, seed=90, board=11, vertical=False):
    r = R(seed)
    a = np.zeros((N, N, 3), np.int32)
    for b in range(N // board + 1):
        c = cols[int(r.integers(1, len(cols)))]
        grain = noise(seed + b, 1.2)[:, 0]
        for i in range(board):
            for j in range(N):
                v = grain[(j * 3 + i * 7) % N]
                k = c if v > 0.38 else mix(c, cols[0], 0.6)
                if i == 1:
                    k = mix(c, (255, 240, 220), 0.18)
                if i == board - 1:
                    k = line
                y, x = (j, b * board + i) if vertical else (b * board + i, j)
                put(a, x, y, k)
        # Stoß der Bretter
        cut = int(r.integers(0, N))
        for i in range(board - 1):
            y, x = (cut, b * board + i) if vertical else (b * board + i, cut)
            put(a, x, y, line)
        # Astloch und Nägel
        kx = int(r.integers(0, N))
        y, x = (kx, b * board + board // 2) if vertical else (b * board + board // 2, kx)
        put(a, x, y, line)
        put(a, x + 1, y, mix(c, line, 0.5))
        for nx in (cut + 3, cut - 4):
            y, x = (nx, b * board + 2) if vertical else (b * board + 2, nx)
            put(a, x, y, (70, 64, 62))
    save(name, a, 1.6)


def bark(name, cols, line, seed=80):
    r = R(seed)
    f = np.tile(noise(seed, 1.5)[:1, :], (N, 1)) * 0.7 + noise(seed + 1, 3) * 0.3
    yy, xx = np.mgrid[0:N, 0:N]
    warp = (noise(seed + 2, 6) - 0.5) * 6
    f = noise(seed, 1.2)[0][(xx + warp.astype(int)) % N] * 0.75 + noise(seed + 1, 4) * 0.25
    a = poster(f, cols, [0.3, 0.55, 0.78], seed, 0.03)
    a[f < 0.18] = line
    for _ in range(10):
        x, y = r.integers(0, N, 2)
        for k in range(4):
            put(a, x + k - 1, y, line)
        put(a, x, y - 1, cols[-1])
    save(name, a, 2.0)


def foliage(name, cols, outline, hi, seed=100, blobs=170, rmin=4, rmax=8):
    """Blattbüschel: viele runde Klumpen mit dunkler Unterseite, heller Oberkante und Glanzpunkten."""
    r = R(seed)
    a = np.zeros((N, N, 3), np.int32) + np.array(outline)
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    order = sorted([(r.random(), i) for i in range(blobs)])
    for _, i in order:
        cx, cy = r.random() * N, r.random() * N
        rad = r.uniform(rmin, rmax)
        dx = (xx - cx + N / 2) % N - N / 2
        dy = (yy - cy + N / 2) % N - N / 2
        d = np.sqrt(dx * dx + (dy * 1.1) ** 2)
        inside = d < rad
        # Licht von oben links
        lv = (-dx - dy * 1.3) / (rad * 2.0) + 0.5
        ci = np.select([lv > 0.78, lv > 0.55, lv > 0.3], [3, 2, 1], 0)
        c = np.array(cols, np.int32)[ci]
        edge = inside & (d > rad - 1.2) & (dy > 0)
        a = np.where(inside[..., None], c, a)
        a = np.where(edge[..., None], np.array(outline), a)
    for _ in range(70):
        x, y = r.integers(0, N, 2)
        if tuple(a[y, x]) == tuple(cols[3]):
            put(a, x, y, hi)
    save(name, a, 2.0)


def cloth(name, cols, seed=110, stripes=None):
    f = noise(seed, 8)
    a = poster(f, cols, [0.3, 0.6, 0.85], seed, 0.03)
    yy, xx = np.mgrid[0:N, 0:N]
    a[(xx + yy) % 4 == 0] = np.maximum(a[(xx + yy) % 4 == 0] - 10, 0)
    if stripes:
        band = (xx // 16) % 2 == 0
        a[band] = poster(f, stripes, [0.3, 0.6, 0.85], seed, 0.03)[band]
    save(name, a, 0.7)


def cactus(name, cols, spine, seed=120):
    r = R(seed)
    yy, xx = np.mgrid[0:N, 0:N]
    rib = (np.sin(xx / N * 2 * np.pi * 12) + 1) / 2
    f = rib * 0.75 + noise(seed, 3) * 0.25
    a = poster(f, cols, [0.25, 0.5, 0.78], seed, 0.04)
    for _ in range(160):
        x, y = r.integers(0, N, 2)
        x = (x // 11) * 11 + 5
        put(a, x, y, spine)
        put(a, x + 1, y - 1, spine)
    save(name, a, 1.8)


def hay(name, cols, line, seed=85):
    r = R(seed)
    a = poster(noise(seed, 5), cols[1:3], [0.5], seed)
    for _ in range(700):
        x, y = r.integers(0, N, 2)
        ln = int(r.integers(4, 10))
        dx = r.choice([-1, 1])
        c = cols[int(r.integers(0, len(cols)))]
        for k in range(ln):
            put(a, x + (k * dx) // 2, y + k, c)
        put(a, x + (ln * dx) // 2, y + ln, line)
    save(name, a, 1.8)


def main():
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]

    def want(n):
        return not only or n in only

    GS = (34, 70, 46)
    if want("grass"):
        grass("grass", [(62, 118, 58), (78, 140, 62), (98, 160, 68)], (GS, (52, 104, 54), (104, 168, 72), (150, 204, 92)),
              flowers=[(255, 230, 110), (255, 255, 240)], seed=1, n_flower=10)
    if want("meadow"):
        grass("meadow", [(70, 128, 60), (90, 150, 64), (114, 172, 74)], (GS, (60, 114, 56), (118, 180, 78), (170, 216, 104)),
              flowers=[(255, 214, 90), (246, 126, 160), (255, 255, 240), (176, 146, 246), (255, 160, 90)], seed=2, n_flower=46)
    if want("forest"):
        grass("forest", [(38, 80, 52), (48, 96, 56), (62, 112, 60)], ((24, 48, 40), (40, 84, 50), (70, 124, 62), (104, 156, 76)),
              flowers=[(230, 240, 255)], seed=3, clumps=120, n_flower=6,
              leaves=[(150, 110, 54), (120, 90, 50), (90, 120, 50)], n_leaves=40, twigs=5)
    if want("leafbed"):
        grass("leafbed", [(108, 84, 50), (128, 98, 54), (148, 114, 60)], ((70, 52, 36), (96, 110, 52), (130, 140, 62), (170, 170, 80)),
              seed=4, clumps=40, leaves=[(206, 112, 48), (226, 160, 60), (176, 72, 42), (160, 128, 56)], n_leaves=260, twigs=10)
    if want("dirt"):
        dirt("dirt", [(126, 88, 58), (146, 104, 66), (166, 122, 78), (184, 140, 92)],
             ((222, 200, 164), (180, 158, 128), (130, 110, 94), (92, 64, 46)), seed=10, sprigs=8, sprig_cols=((60, 110, 54), (110, 170, 76)))
    if want("hardpan"):
        hardpan("hardpan", [(150, 106, 70), (178, 128, 84), (198, 148, 98), (214, 166, 114), (232, 192, 140)], (118, 82, 58), seed=11)
    if want("cobble"):
        cobble("cobble", [(150, 140, 132), (162, 150, 138), (172, 160, 146), (184, 172, 156)], (92, 82, 80), (90, 120, 70),
               (214, 204, 186), (112, 100, 96), seed=20)
    if want("sand"):
        sand("sand", [(190, 144, 94), (208, 164, 110), (220, 180, 124), (230, 196, 142), (244, 220, 176)], seed=30)
    if want("cavefloor"):
        cave_ground("cavefloor", [(42, 38, 58), (54, 50, 72), (58, 54, 77), (63, 59, 83), (80, 76, 104)], (30, 26, 42), seed=21, slabs=16)
    if want("cavegravel"):
        cave_ground("cavegravel", [(50, 44, 60), (62, 56, 72), (68, 62, 78), (74, 68, 84), (96, 90, 108)], (36, 32, 46), seed=23, slabs=40)
    if want("crystalfloor"):
        cave_ground("crystalfloor", [(32, 40, 70), (40, 50, 84), (44, 56, 92), (50, 62, 100), (74, 96, 140)], (22, 28, 54),
                    glow=(170, 236, 255), seed=22, slabs=18)
    if want("cliff"):
        rockface("cliff", [(86, 76, 84), (108, 96, 102), (130, 118, 118), (152, 140, 134)], (50, 42, 54), (190, 178, 164), seed=40)
    if want("cavewall"):
        rockface("cavewall", [(38, 34, 56), (50, 46, 70), (62, 58, 84), (78, 74, 102)], (20, 18, 32), (116, 110, 146), seed=41)
    if want("sandstone"):
        rockface("sandstone", [(160, 108, 72), (186, 132, 88), (206, 152, 100), (222, 174, 120)], (108, 70, 52), (244, 214, 166), seed=42,
                 rows=7, squash=2.6)
    if want("bricks"):
        bricks("bricks", [(170, 164, 172), (182, 176, 184), (194, 188, 194), (204, 200, 206)], (98, 92, 106), (226, 222, 228), (138, 132, 146), seed=50)
    if want("plaster"):
        plaster("plaster", [(206, 190, 158), (220, 206, 174), (232, 220, 190), (242, 234, 208)], (170, 150, 122), (176, 110, 86), seed=60)
    if want("roof"):
        roof("roof", [(150, 140, 138), (182, 172, 168), (198, 190, 184), (214, 206, 200), (228, 222, 216)], (86, 76, 80), (250, 246, 240), seed=70)
    if want("planks"):
        planks("planks", [(110, 74, 46), (150, 104, 66), (166, 118, 74), (180, 132, 86), (192, 146, 98)], (72, 48, 34), seed=90)
    if want("bark"):
        bark("bark", [(70, 50, 40), (92, 66, 48), (114, 84, 58), (136, 104, 70)], (46, 32, 28), seed=80)
    if want("hay"):
        hay("hay", [(180, 136, 60), (206, 164, 78), (228, 190, 98), (246, 220, 132)], (140, 100, 50), seed=85)
    if want("foliage"):
        foliage("foliage", [(40, 86, 54), (62, 120, 60), (96, 156, 70), (138, 192, 86)], (24, 54, 42), (200, 236, 130), seed=100)
    if want("foliage_autumn"):
        foliage("foliage_autumn", [(128, 56, 36), (172, 84, 42), (210, 124, 50), (238, 170, 72)], (82, 36, 30), (255, 222, 140), seed=101)
    if want("pine"):
        foliage("pine", [(28, 64, 56), (38, 86, 64), (56, 110, 72), (86, 138, 82)], (16, 40, 38), (150, 196, 120), seed=102, blobs=240, rmin=3, rmax=6)
    if want("cloth_red"):
        cloth("cloth_red", [(168, 48, 46), (184, 56, 50), (198, 66, 56), (214, 80, 64)], seed=110)
    if want("cloth_tan"):
        cloth("cloth_tan", [(196, 170, 126), (214, 190, 146), (230, 208, 166), (242, 224, 188)], seed=111)
    if want("cloth_stripe"):
        cloth("cloth_stripe", [(172, 50, 48), (186, 58, 52), (198, 66, 56), (210, 78, 62)], seed=112,
              stripes=[(226, 218, 200), (234, 226, 210), (242, 236, 222), (248, 244, 232)])
    if want("cactus"):
        cactus("cactus", [(40, 86, 54), (54, 110, 60), (72, 136, 66), (100, 164, 78)], (240, 234, 196), seed=120)
    print("Texturen (128px) erzeugt")


if __name__ == "__main__":
    main()
