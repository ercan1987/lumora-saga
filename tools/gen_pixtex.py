#!/usr/bin/env python3
"""Kachelbare Pixelart-Texturen (64x64) im Stil moderner Pixel-JRPGs:
begrenzte Paletten, Farbcluster, Dithering an Übergängen, Grasbüschel, Steine mit Kontur
und Lichtkante. Ersetzt die weichen Texturen in assets/tex3d (gleiche Dateinamen)."""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

OUT = "assets/tex3d"
N = 64
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def rng(seed):
    return np.random.default_rng(seed)


def noise(seed, sigma, n=N):
    r = rng(seed).random((n, n))
    f = ndimage.gaussian_filter(r, sigma, mode="wrap")
    f = (f - f.min()) / (f.max() - f.min() + 1e-9)
    return f


def dither_levels(f, levels):
    """Wert 0..1 auf Stufen abbilden, mit Bayer-Dithering an den Übergängen."""
    b = np.tile(BAYER, (f.shape[0] // 4, f.shape[1] // 4))
    v = f * (levels - 1) + (b - 0.5) * 0.55
    return np.clip(np.round(v), 0, levels - 1).astype(int)


def pal(img_idx, colors):
    c = np.array(colors, np.uint8)
    return c[img_idx]


def wrapset(a, x, y, col):
    a[y % a.shape[0], x % a.shape[1]] = col


def save(name, rgb, hstrength=1.5):
    Image.fromarray(rgb.astype(np.uint8), "RGB").save(os.path.join(OUT, name + ".png"))
    lum = rgb.astype(float).mean(2) / 255.0
    gx = (np.roll(lum, -1, 1) - np.roll(lum, 1, 1)) * hstrength
    gy = (np.roll(lum, -1, 0) - np.roll(lum, 1, 0)) * hstrength
    nz = np.ones_like(lum)
    n = np.dstack([-gx, gy, nz])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_n.png"))


# ------------------------------------------------------------------ Gras
def grass(name, cols, tuft_cols, flowers=None, seed=1, tufts=70, n_flower=10):
    f = noise(seed, 5) * 0.7 + noise(seed + 1, 2) * 0.3
    idx = dither_levels(f, len(cols))
    a = pal(idx, cols)
    r = rng(seed + 7)
    dark, light, hi = tuft_cols
    for _ in range(tufts):
        x, y = r.integers(0, N, 2)
        h = r.integers(2, 4)
        # Büschel: 3 Halme, Spitzen hell, Basis dunkel
        for dx, hh in ((-1, h - 1), (0, h), (1, h - 1)):
            for k in range(hh):
                c = hi if k == hh - 1 else light if k > 0 else dark
                wrapset(a, x + dx + (dx if k == hh - 1 else 0), y - k, c)
        wrapset(a, x - 1, y + 1, dark); wrapset(a, x, y + 1, dark); wrapset(a, x + 1, y + 1, dark)
    if flowers:
        for _ in range(n_flower):
            x, y = r.integers(0, N, 2)
            c = flowers[r.integers(0, len(flowers))]
            for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                wrapset(a, x + dx, y + dy, c)
            wrapset(a, x, y, (255, 250, 220))
            wrapset(a, x, y + 2, dark)
    save(name, a)


# ------------------------------------------------------------------ Erde / Sand
def dirt(name, cols, pebble, seed=10, pebbles=26):
    f = noise(seed, 4) * 0.6 + noise(seed + 2, 1.2) * 0.4
    a = pal(dither_levels(f, len(cols)), cols)
    r = rng(seed + 3)
    for _ in range(pebbles):
        x, y = r.integers(0, N, 2)
        s = r.integers(1, 3)
        for dy in range(s):
            for dx in range(s + 1):
                wrapset(a, x + dx, y + dy, pebble[1])
        wrapset(a, x, y, pebble[0])
        for dx in range(s + 1):
            wrapset(a, x + dx, y + s, pebble[2])
    save(name, a)


def sand(name, cols, seed=30):
    f = noise(seed, 6)
    yy = np.arange(N)[:, None]
    xx = np.arange(N)[None, :]
    # flache, unregelmäßige Windrippel – nur angedeutet, damit die Wiederholung nicht auffällt
    warp = noise(seed + 2, 4) * 6.0
    rip = (np.sin((yy + warp + 2 * np.sin(xx / N * 2 * np.pi * 2)) / N * 2 * np.pi * 5) + 1) / 2
    patch = noise(seed + 3, 9)
    v = f * 0.7 + rip * 0.18 * (patch > 0.45) + noise(seed + 4, 0.8) * 0.12
    a = pal(dither_levels(v, len(cols)), cols)
    r = rng(seed + 5)
    for _ in range(40):
        x, y = r.integers(0, N, 2)
        wrapset(a, x, y, cols[0] if r.random() < 0.6 else cols[-1])
    save(name, a)


# ------------------------------------------------------------------ Steine (Voronoi)
def stones(name, fill_cols, mortar, edge_light, edge_dark, points=22, seed=20, jitter=0.0):
    r = rng(seed)
    pts = r.random((points, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N]
    d1 = np.full((N, N), 1e9); d2 = np.full((N, N), 1e9); cell = np.zeros((N, N), int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(xx - px); dx = np.minimum(dx, N - dx)
        dy = np.abs(yy - py); dy = np.minimum(dy, N - dy)
        d = np.sqrt(dx * dx + dy * dy * (1.0 + jitter))
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        cell = np.where(closer, i, cell)
        d1 = np.where(closer, d, d1)
    edge = (d2 - d1) < 1.6
    tone = r.integers(0, len(fill_cols), points)
    sh = noise(seed + 5, 2)
    a = np.zeros((N, N, 3), np.uint8)
    for i in range(points):
        m = cell == i
        base = tone[i]
        lv = np.clip(base + (sh[m] > 0.62).astype(int) - (sh[m] < 0.3).astype(int), 0, len(fill_cols) - 1)
        a[m] = np.array(fill_cols)[lv]
    # Lichtkante oben/links, Schattenkante unten/rechts
    e_up = np.roll(edge, 1, 0) & ~edge
    e_left = np.roll(edge, 1, 1) & ~edge
    e_dn = np.roll(edge, -1, 0) & ~edge
    a[e_up | e_left] = edge_light
    a[e_dn] = edge_dark
    a[edge] = mortar
    save(name, a, 2.2)


def blocks(name, cols, outline, light, rows=4, seed=40, wobble=True):
    """Gestapelte Felsblöcke / Ziegel mit Kontur (für Klippen und Mauern)."""
    r = rng(seed)
    a = pal(dither_levels(noise(seed, 3), len(cols)), cols)
    h = N // rows
    for ry in range(rows):
        y0 = ry * h
        off = r.integers(0, N)
        xs = sorted(set([(off + int(v)) % N for v in np.cumsum(r.integers(10, 22, 8))]))
        for x in range(N):
            wy = int(round(np.sin((x + ry * 7) / 7.0) * 1.2)) if wobble else 0
            wrapset(a, x, y0 + wy, outline)
            wrapset(a, x, y0 + wy + 1, light)
        for x in xs:
            for y in range(y0 + 1, y0 + h):
                wrapset(a, x, y, outline)
                wrapset(a, x + 1, y, light)
    save(name, a, 2.0)


def rockface(name, cols, outline, light, seed=45, points=16, squash=2.2, strata=0):
    """Organische Felswand: abgeplattete Felsbrocken (Voronoi, waagrecht gestreckt),
    jeder mit Licht oben und Schatten unten, feine Körnung, Risse und optionale Gesteinsschichten."""
    r = rng(seed)
    pts = r.random((points, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N]
    d1 = np.full((N, N), 1e9); d2 = np.full((N, N), 1e9); cell = np.zeros((N, N), int)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(xx - px); dx = np.minimum(dx, N - dx)
        dy = np.abs(yy - py); dy = np.minimum(dy, N - dy)
        d = np.sqrt(dx * dx + (dy * squash) ** 2)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        cell = np.where(closer, i, cell)
        d1 = np.where(closer, d, d1)
    edge = (d2 - d1) < 1.4
    # Helligkeit je Brocken: oben heller (Licht von oben), Rand dunkler, dazu Körnung
    rel_y = np.zeros((N, N))
    for i, (px, py) in enumerate(pts):
        m = cell == i
        dy = (yy - py + N / 2) % N - N / 2
        rel_y[m] = dy[m]
    base = r.random(points)[cell] * 0.35
    f = base + np.clip(-rel_y / 10.0, -0.5, 0.5) * 0.6 + noise(seed + 3, 1.2) * 0.25 + noise(seed + 4, 4) * 0.2
    if strata:
        band = (np.sin(yy / N * np.pi * 2 * strata + noise(seed + 9, 6) * 3.0) * 0.5 + 0.5)
        f = f * 0.75 + band * 0.25
    f = (f - f.min()) / (f.max() - f.min() + 1e-9)
    a = pal(dither_levels(f, len(cols)), cols)
    e_top = np.roll(edge, 1, 0) & ~edge & ~np.roll(edge, 1, 1) & ~np.roll(edge, -1, 1)
    a[e_top] = light
    e_bot = np.roll(edge, -1, 0) & ~edge
    a[e_bot] = (np.array(outline) * 0.6 + np.array(cols[0]) * 0.4).astype(np.uint8)
    a[edge] = outline
    # ein paar feine Risse
    for _ in range(5):
        x, y = r.integers(0, N, 2)
        for k in range(r.integers(4, 10)):
            wrapset(a, x, y, outline)
            x += r.integers(-1, 2)
            y += 1
    save(name, a, 2.4)


def cactus(name, cols, spine, seed=120):
    """Kaktushaut: senkrechte Rippen mit Licht/Schatten, dazu helle Dornen-Pünktchen."""
    yy, xx = np.mgrid[0:N, 0:N]
    rib = (np.cos(xx / N * 2 * np.pi * 8) + 1) / 2
    f = rib * 0.75 + noise(seed, 3) * 0.25
    a = pal(dither_levels(f, len(cols)), cols)
    r = rng(seed + 1)
    for _ in range(70):
        x = (r.integers(0, 8) * 8 + 4) % N
        y = r.integers(0, N)
        wrapset(a, x, y, spine)
        wrapset(a, x + 1, y - 1, spine)
    save(name, a, 1.8)


def cave_ground(name, cols, crack, pebble, seed=130, glints=None):
    """Ruhiger Höhlenboden: weiche Felsflächen, wenige feine Risse, Kiesel – kein unruhiges Mosaik."""
    f = noise(seed, 6) * 0.55 + noise(seed + 1, 2) * 0.3 + noise(seed + 2, 0.8) * 0.15
    a = pal(dither_levels(f, len(cols)), cols)
    r = rng(seed + 3)
    for _ in range(7):
        x, y = r.integers(0, N, 2)
        for k in range(r.integers(6, 16)):
            wrapset(a, x, y, crack)
            if r.random() < 0.5:
                x += r.choice([-1, 1])
            else:
                y += r.choice([-1, 1])
    for _ in range(18):
        x, y = r.integers(0, N, 2)
        wrapset(a, x, y, pebble[0])
        wrapset(a, x + 1, y, pebble[1])
        wrapset(a, x, y + 1, pebble[2])
    if glints:
        for _ in range(10):
            x, y = r.integers(0, N, 2)
            wrapset(a, x, y, glints)
    save(name, a, 1.6)


def plaster(name, cols, crack, seed=60):
    a = pal(dither_levels(noise(seed, 6) * 0.8 + noise(seed + 1, 1) * 0.2, len(cols)), cols)
    r = rng(seed + 2)
    for _ in range(4):
        x, y = r.integers(0, N, 2)
        for k in range(r.integers(4, 9)):
            wrapset(a, x, y, crack)
            x += r.integers(-1, 2); y += 1
    save(name, a, 0.8)


def roof(name, cols, line, hi, seed=70):
    a = pal(dither_levels(noise(seed, 3), len(cols)), cols)
    rows = 8
    h = N // rows
    for ry in range(rows):
        y0 = ry * h
        off = (ry % 2) * 4
        for x in range(N):
            wrapset(a, x, y0 + h - 1, line)
            wrapset(a, x, y0, hi)
        for x in range(off, N, 8):
            for y in range(y0, y0 + h):
                wrapset(a, x, y, line)
            wrapset(a, x + 1, y0 + 1, hi)
    save(name, a, 2.0)


def planks(name, cols, line, seed=90, vertical=False):
    a = pal(dither_levels(noise(seed, (0.5, 6)) if not vertical else noise(seed, (6, 0.5)), len(cols)), cols)
    r = rng(seed)
    for k in range(0, N, 8):
        for t in range(N):
            if vertical:
                wrapset(a, k, t, line)
            else:
                wrapset(a, t, k, line)
        joint = r.integers(0, N)
        for t in range(8):
            if vertical:
                wrapset(a, k + t, joint, line)
            else:
                wrapset(a, joint, k + t, line)
    save(name, a, 1.6)


def foliage(name, cols, outline, seed=100, blobs=34):
    """Blätterbüschel: runde Cluster mit Lichtseite oben links und dunklem Rand."""
    a = np.zeros((N, N, 3), np.uint8)
    a[:] = cols[0]
    r = rng(seed)
    for _ in range(blobs):
        cx, cy = r.random(2) * N
        rad = r.uniform(3.5, 6.5)
        for y in range(int(cy - rad - 2), int(cy + rad + 2)):
            for x in range(int(cx - rad - 2), int(cx + rad + 2)):
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if d <= rad:
                    l = ((x - cx) + (y - cy)) / (2 * rad)
                    b = BAYER[y % 4, x % 4] - 0.5
                    lv = 3 if l + b * 0.3 < -0.3 else 2 if l + b * 0.3 < 0.05 else 1
                    wrapset(a, x, y, cols[lv])
                elif d <= rad + 1:
                    wrapset(a, x, y, outline)
    save(name, a, 1.8)


def bark(name, cols, line, seed=80):
    f = noise(seed, (8, 0.6))
    a = pal(dither_levels(f, len(cols)), cols)
    r = rng(seed)
    for _ in range(10):
        x = r.integers(0, N); y = r.integers(0, N)
        for k in range(r.integers(6, 14)):
            wrapset(a, x, y + k, line)
            if r.random() < 0.3:
                x += r.integers(-1, 2)
    save(name, a, 1.8)


def cloth(name, cols, seed=110):
    f = noise(seed, 3)
    a = pal(dither_levels(f, len(cols)), cols)
    for y in range(0, N, 4):
        for x in range(N):
            if (x + y) % 8 == 0:
                wrapset(a, x, y, cols[0])
    save(name, a, 0.6)


def main():
    G = [(40, 74, 54), (54, 98, 58), (76, 124, 60), (106, 150, 66)]
    T = ((34, 64, 50), (96, 142, 64), (156, 186, 80))
    grass("grass", G, T, flowers=[(250, 214, 80), (255, 240, 150)], seed=1, n_flower=6)
    grass("meadow", [(50, 92, 56), (70, 118, 60), (98, 144, 64), (132, 170, 72)], T,
          flowers=[(250, 214, 80), (240, 120, 150), (255, 255, 230), (170, 140, 240)], seed=2, n_flower=16)
    grass("forest", [(30, 62, 48), (42, 80, 52), (58, 100, 56), (80, 122, 60)], ((26, 52, 42), (76, 118, 58), (120, 150, 66)), seed=3, tufts=50)
    grass("leafbed", [(78, 66, 42), (100, 84, 48), (126, 100, 54), (154, 120, 60)], ((60, 50, 36), (160, 110, 50), (200, 150, 70)),
          flowers=[(190, 90, 40), (220, 150, 60)], seed=4, tufts=30, n_flower=18)
    dirt("dirt", [(110, 80, 56), (134, 100, 66), (160, 122, 80), (184, 146, 98)], ((214, 190, 150), (168, 146, 118), (96, 74, 56)), seed=10)
    dirt("hardpan", [(150, 112, 74), (170, 130, 84), (192, 150, 98), (208, 170, 116)], ((226, 204, 160), (184, 160, 124), (120, 92, 64)), seed=11, pebbles=12)
    stones("cobble", [(132, 120, 112), (142, 130, 120), (152, 140, 128), (162, 150, 136)], (96, 84, 82), (178, 166, 150), (112, 100, 96), points=48, seed=20)
    sand("sand", [(200, 160, 104), (216, 178, 118), (230, 196, 136), (242, 214, 160)], seed=30)
    cave_ground("cavefloor", [(50, 46, 66), (58, 54, 76), (66, 62, 86), (76, 72, 98)], (34, 30, 48), ((104, 100, 128), (84, 80, 106), (36, 32, 50)), seed=21)
    cave_ground("cavegravel", [(60, 54, 70), (70, 64, 80), (82, 74, 90), (94, 86, 100)], (40, 36, 50), ((124, 116, 130), (100, 92, 108), (42, 38, 52)), seed=23)
    cave_ground("crystalfloor", [(36, 48, 84), (44, 58, 100), (52, 70, 116), (62, 84, 134)], (24, 30, 60), ((120, 160, 220), (90, 120, 180), (26, 34, 66)), seed=22, glints=(170, 230, 255))
    rockface("cliff", [(78, 70, 80), (96, 86, 94), (114, 104, 108), (134, 122, 122), (156, 144, 138)], (50, 42, 54), (184, 172, 160), seed=40)
    rockface("cavewall", [(34, 30, 50), (44, 40, 62), (56, 52, 76), (70, 66, 92), (86, 82, 110)], (20, 18, 32), (110, 104, 138), seed=41, points=14)
    rockface("sandstone", [(150, 102, 70), (176, 126, 84), (196, 146, 96), (214, 166, 112), (230, 188, 136)], (110, 72, 52), (240, 212, 166), seed=42, points=12, squash=3.2, strata=3)
    blocks("bricks", [(156, 150, 160), (172, 166, 176), (188, 182, 190), (202, 198, 204)], (86, 80, 96), (222, 218, 224), rows=8, seed=50, wobble=False)
    plaster("plaster", [(196, 178, 146), (210, 194, 160), (222, 208, 176), (232, 220, 190)], (164, 144, 116), seed=60)
    bark("hay", [(170, 130, 60), (196, 154, 72), (220, 180, 90), (238, 206, 120)], (140, 100, 50), seed=85)
    roof("roof", [(170, 160, 156), (192, 182, 176), (214, 204, 196), (232, 224, 216)], (96, 84, 88), (250, 244, 236), seed=70)
    bark("bark", [(76, 54, 42), (96, 70, 50), (118, 88, 60), (136, 104, 70)], (54, 38, 32), seed=80)
    planks("planks", [(138, 96, 60), (156, 110, 68), (174, 126, 78), (190, 142, 90)], (86, 58, 40), seed=90)
    foliage("foliage", [(34, 70, 48), (52, 98, 54), (84, 136, 62), (132, 176, 74)], (24, 50, 40), seed=100)
    foliage("foliage_autumn", [(110, 52, 36), (150, 76, 40), (188, 110, 48), (218, 152, 66)], (78, 36, 30), seed=101)
    foliage("pine", [(24, 56, 50), (34, 76, 58), (52, 100, 66), (80, 128, 74)], (16, 40, 38), seed=102, blobs=44)
    cloth("cloth_red", [(170, 50, 46), (196, 66, 54), (222, 92, 66), (240, 120, 84)], seed=110)
    cloth("cloth_tan", [(196, 172, 128), (214, 192, 148), (230, 210, 168), (242, 226, 190)], seed=111)
    cactus("cactus", [(40, 84, 52), (52, 108, 58), (70, 134, 64), (96, 160, 74)], (236, 230, 190), seed=120)
    print("Pixeltexturen erzeugt")


if __name__ == "__main__":
    main()
