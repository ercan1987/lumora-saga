#!/usr/bin/env python3
"""Erzeugt nahtlos kachelbare Materialtexturen (Albedo + Normal) für die 3D-Welt."""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "tex3d")
os.makedirs(OUT, exist_ok=True)
N = 256
rng = np.random.default_rng(3)


def fnoise(n=N, scale=8.0, octaves=5, persistence=0.5, seed=None):
    """Periodische fraktale Rauschtextur über FFT-Filterung (kachelbar)."""
    r = np.random.default_rng(seed) if seed is not None else rng
    fx = np.fft.fftfreq(n)[:, None]
    fy = np.fft.fftfreq(n)[None, :]
    f = np.sqrt(fx ** 2 + fy ** 2) * n
    out = np.zeros((n, n))
    amp = 1.0
    for o in range(octaves):
        s = scale * (2 ** o)
        white = r.standard_normal((n, n))
        spec = np.fft.fft2(white) * np.exp(-((f / s) ** 2))
        layer = np.real(np.fft.ifft2(spec))
        layer /= layer.std() + 1e-9
        out += layer * amp
        amp *= persistence
    out = (out - out.min()) / (out.max() - out.min())
    return out


def voronoi(n=N, points=40, seed=1):
    """Kachelbares Voronoi: Abstand zum nächsten Punkt + Zellen-ID."""
    r = np.random.default_rng(seed)
    pts = r.random((points, 2)) * n
    yy, xx = np.mgrid[0:n, 0:n]
    d1 = np.full((n, n), 1e9)
    d2 = np.full((n, n), 1e9)
    cid = np.zeros((n, n), int)
    for i, (px, py) in enumerate(pts):
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d = np.hypot(xx - px - ox, yy - py - oy)
                closer = d < d1
                d2 = np.where(closer, d1, np.minimum(d2, d))
                cid = np.where(closer, i, cid)
                d1 = np.where(closer, d, d1)
    return d1, d2, cid


def colorize(t, stops):
    """t in 0..1 -> Farbe über Farbverlauf [(pos, (r,g,b)), ...]"""
    out = np.zeros(t.shape + (3,))
    ps = [s[0] for s in stops]
    cs = np.array([s[1] for s in stops], float)
    for c in range(3):
        out[..., c] = np.interp(t, ps, cs[:, c])
    return out


def normal_from_height(h, strength=4.0):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h)
    l = np.sqrt(dx * dx + dy * dy + nz * nz)
    nrm = np.stack([-dx / l, dy / l, nz / l], -1)
    return ((nrm * 0.5 + 0.5) * 255).astype(np.uint8)


def save(name, albedo, height, strength=4.0):
    a = np.clip(albedo, 0, 255).astype(np.uint8)
    Image.fromarray(a, "RGB").save(os.path.join(OUT, f"{name}.png"))
    Image.fromarray(normal_from_height(height, strength), "RGB").save(os.path.join(OUT, f"{name}_n.png"))


def strokes(n, count, length, angle_spread, seed):
    """Kachelbare Grashalm-Striche als Höhenfeld."""
    r = np.random.default_rng(seed)
    h = np.zeros((n, n))
    for _ in range(count):
        x, y = r.random(2) * n
        a = -np.pi / 2 + r.uniform(-angle_spread, angle_spread)
        L = r.uniform(length * 0.5, length)
        for s in np.linspace(0, 1, int(L * 2)):
            px = int(x + np.cos(a) * L * s) % n
            py = int(y + np.sin(a) * L * s) % n
            h[py, px] = max(h[py, px], 1 - s * 0.6)
    return h


def grass(name, base, tip, dark, flowers=False, seed=0):
    big = fnoise(scale=3, seed=seed)
    mid = fnoise(scale=14, seed=seed + 1)
    blades = strokes(N, 2600, 7, 0.5, seed + 2)
    blades = np.maximum(blades, np.roll(blades, 1, 1) * 0.7)
    h = blades * 0.7 + mid * 0.3
    t = np.clip(0.35 + (big - 0.5) * 0.6 + blades * 0.45 + (mid - 0.5) * 0.25, 0, 1)
    col = colorize(t, [(0, dark), (0.5, base), (1, tip)])
    if flowers:
        r = np.random.default_rng(seed + 9)
        for _ in range(70):
            x, y = r.integers(0, N, 2)
            c = [(250, 240, 130), (250, 170, 200), (255, 255, 255), (190, 170, 250)][r.integers(0, 4)]
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if abs(dx) + abs(dy) < 2:
                        col[(y + dy) % N, (x + dx) % N] = c
                        h[(y + dy) % N, (x + dx) % N] = 1.0
    save(name, col, h, 3.0)


def dirt(name, light, mid_c, dark, pebbles=120, seed=10):
    big = fnoise(scale=4, seed=seed)
    fine = fnoise(scale=40, octaves=3, seed=seed + 1)
    h = big * 0.5 + fine * 0.5
    col = colorize(np.clip(h, 0, 1), [(0, dark), (0.5, mid_c), (1, light)])
    r = np.random.default_rng(seed + 2)
    yy, xx = np.mgrid[0:N, 0:N]
    for _ in range(pebbles):
        x, y = r.random(2) * N
        rad = r.uniform(1.5, 4.5)
        d = np.hypot((xx - x + N / 2) % N - N / 2, (yy - y + N / 2) % N - N / 2)
        m = d < rad
        bump = np.clip(1 - d / rad, 0, 1)
        h = np.maximum(h, bump * 1.2 * m + h * (~m))
        shade = r.uniform(0.75, 1.15)
        col[m] = col[m] * 0.4 + np.array(mid_c) * shade * 0.6 * (0.8 + 0.4 * bump[m, None])
    save(name, col, h, 5.0)


def cobble(name, stone, mortar, seed=20, points=36):
    d1, d2, cid = voronoi(points=points, seed=seed)
    edge = d2 - d1
    stone_mask = np.clip((edge - 2.0) / 4.0, 0, 1)
    fine = fnoise(scale=30, octaves=3, seed=seed)
    r = np.random.default_rng(seed)
    tint = r.uniform(0.82, 1.12, points)[cid]
    dome = np.clip(edge / 14.0, 0, 1) ** 0.5
    h = stone_mask * (0.6 + 0.4 * dome) + fine * 0.15
    col = np.array(stone, float)[None, None] * tint[..., None] * (0.85 + 0.3 * fine[..., None])
    col = col * stone_mask[..., None] + np.array(mortar, float) * (1 - stone_mask[..., None])
    col *= (0.75 + 0.25 * dome)[..., None]
    save(name, col, h, 3.0)


def sand(name, light, dark, ripples=True, seed=30):
    big = fnoise(scale=3, seed=seed)
    fine = fnoise(scale=60, octaves=2, seed=seed + 1)
    yy, xx = np.mgrid[0:N, 0:N] / N
    warp = fnoise(scale=4, seed=seed + 2)
    rip = (np.sin((yy * 10 + warp * 1.5 + xx * 2) * 2 * np.pi) * 0.5 + 0.5) if ripples else np.zeros((N, N))
    h = rip * 0.6 + big * 0.3 + fine * 0.1
    col = colorize(np.clip(0.3 + rip * 0.35 + (big - 0.5) * 0.5 + fine * 0.2, 0, 1), [(0, dark), (1, light)])
    save(name, col, h, 3.0)


def rock(name, light, dark, strata=True, seed=40, crack=True):
    big = fnoise(scale=4, seed=seed)
    mid = fnoise(scale=12, seed=seed + 1)
    fine = fnoise(scale=50, octaves=2, seed=seed + 2)
    yy = np.mgrid[0:N, 0:N][0] / N
    st = (np.sin((yy * 6 + big * 0.8) * 2 * np.pi) * 0.5 + 0.5) if strata else 0
    h = big * 0.4 + mid * 0.35 + fine * 0.15 + st * 0.2
    if crack:
        d1, d2, _ = voronoi(points=18, seed=seed)
        cr = np.clip((d2 - d1) / 3.0, 0, 1)
        h = h * (0.6 + 0.4 * cr)
    col = colorize(np.clip(h, 0, 1), [(0, dark), (0.55, tuple((np.array(dark) + np.array(light)) / 2)), (1, light)])
    save(name, col, h, 6.0)


def bricks(name, c1, mortar, rows=8, cols=4, seed=50):
    yy, xx = np.mgrid[0:N, 0:N]
    rh = N / rows
    cw = N / cols
    row = (yy // rh).astype(int)
    off = (row % 2) * cw / 2
    bx = ((xx + off) % cw)
    by = yy % rh
    edge = np.minimum(np.minimum(bx, cw - bx), np.minimum(by, rh - by))
    m = np.clip((edge - 1.5) / 2.5, 0, 1)
    cell = (row * 17 + ((xx + off) // cw).astype(int) * 31) % 97
    r = np.random.default_rng(seed)
    tint = r.uniform(0.8, 1.15, 97)[cell]
    fine = fnoise(scale=40, octaves=3, seed=seed)
    h = m * (0.7 + 0.3 * fine)
    col = np.array(c1, float) * tint[..., None] * (0.85 + 0.3 * fine[..., None])
    col = col * m[..., None] + np.array(mortar, float) * (1 - m[..., None])
    save(name, col, h, 6.0)


def plaster(name, base, seed=60):
    f = fnoise(scale=10, seed=seed)
    fine = fnoise(scale=60, octaves=2, seed=seed + 1)
    h = f * 0.5 + fine * 0.5
    col = np.array(base, float) * (0.9 + 0.15 * h[..., None])
    # Fachwerk-Balken
    yy, xx = np.mgrid[0:N, 0:N]
    beam = (xx % 128 < 10) | (yy < 10) | (yy > N - 10)
    col[beam] = np.array((110, 74, 48)) * (0.85 + 0.25 * fine[beam, None])
    h[beam] = 1.0
    save(name, col, h, 3.0)


def roof(name, seed=70):
    yy, xx = np.mgrid[0:N, 0:N]
    rows = 8
    rh = N / rows
    row = (yy // rh).astype(int)
    off = (row % 2) * (N / 16)
    bx = (xx + off) % (N / 8)
    by = yy % rh
    shape = np.clip(1 - (by / rh) ** 1.5, 0, 1) * np.clip(np.minimum(bx, N / 8 - bx) / 3, 0, 1)
    fine = fnoise(scale=40, octaves=2, seed=seed)
    h = shape * 0.8 + fine * 0.2
    g = 140 + 100 * h
    col = np.stack([g, g, g], -1)
    save(name, col, h, 5.0)


def bark(name, seed=80):
    yy, xx = np.mgrid[0:N, 0:N] / N
    warp = fnoise(scale=6, seed=seed)
    lines = np.sin((xx * 14 + warp * 1.2) * 2 * np.pi) * 0.5 + 0.5
    fine = fnoise(scale=50, octaves=2, seed=seed + 1)
    h = lines * 0.7 + fine * 0.3
    col = colorize(h, [(0, (60, 40, 28)), (0.6, (110, 78, 52)), (1, (150, 112, 78))])
    save(name, col, h, 5.0)


def planks(name, seed=90):
    yy, xx = np.mgrid[0:N, 0:N]
    pw = N / 6
    idx = (xx // pw).astype(int)
    edge = np.minimum(xx % pw, pw - xx % pw)
    m = np.clip((edge - 1) / 2, 0, 1)
    grain = fnoise(scale=5, seed=seed)
    lines = np.sin((yy / N * 30 + grain * 3 + idx) * 2 * np.pi) * 0.5 + 0.5
    r = np.random.default_rng(seed)
    tint = r.uniform(0.85, 1.12, 8)[idx % 8]
    h = m * (0.7 + 0.3 * lines)
    col = colorize(lines * 0.6 + 0.2, [(0, (110, 72, 44)), (1, (170, 120, 78))]) * tint[..., None]
    col *= (0.5 + 0.5 * m)[..., None]
    save(name, col, h, 4.0)


def leaves(name, base, light, seed=100):
    big = fnoise(scale=5, seed=seed)
    d1, d2, cid = voronoi(points=90, seed=seed)
    leaf = np.clip(1 - d1 / 10, 0, 1)
    r = np.random.default_rng(seed)
    tint = r.uniform(0.75, 1.2, 90)[cid]
    h = leaf * 0.7 + big * 0.3
    col = colorize(np.clip(h, 0, 1), [(0, tuple(np.array(base) * 0.45)), (0.6, base), (1, light)]) * tint[..., None]
    save(name, col, h, 4.0)


def cloth(name, c1, c2, seed=110):
    yy, xx = np.mgrid[0:N, 0:N]
    stripe = ((xx // 32) % 2).astype(bool)
    fine = fnoise(scale=80, octaves=2, seed=seed)
    weave = ((xx + yy) % 4 < 2) * 0.05
    col = np.where(stripe[..., None], np.array(c1, float), np.array(c2, float)) * (0.9 + 0.15 * fine[..., None] + weave[..., None])
    save(name, col, fine * 0.3 + weave, 2.0)


if __name__ == "__main__":
    grass("grass", (96, 168, 64), (170, 220, 110), (40, 90, 36), seed=1)
    grass("meadow", (110, 176, 70), (190, 228, 120), (50, 100, 40), flowers=True, seed=2)
    grass("forest", (62, 120, 52), (120, 170, 80), (24, 56, 28), seed=3)
    leaves("leafbed", (110, 90, 40), (200, 150, 70), seed=4)
    dirt("dirt", (196, 160, 112), (150, 112, 74), (98, 70, 46))
    cobble("cobble", (150, 140, 128), (78, 72, 66), points=70)
    sand("sand", (240, 214, 156), (196, 160, 104))
    rock("hardpan", (200, 164, 120), (120, 90, 64), strata=False, seed=41)
    rock("cavefloor", (110, 104, 120), (48, 44, 56), strata=False, seed=42)
    rock("crystalfloor", (130, 160, 210), (50, 60, 96), strata=False, seed=43)
    rock("cliff", (150, 140, 128), (62, 56, 52), strata=True, seed=44)
    rock("cavewall", (98, 92, 112), (34, 30, 42), strata=True, seed=45)
    rock("sandstone", (220, 180, 130), (140, 100, 70), strata=True, seed=46)
    bricks("bricks", (180, 168, 150), (100, 94, 86))
    plaster("plaster", (236, 224, 196))
    roof("roof")
    bark("bark")
    planks("planks")
    leaves("foliage", (70, 140, 60), (150, 210, 100), seed=5)
    leaves("foliage_autumn", (200, 110, 40), (250, 190, 90), seed=6)
    leaves("pine", (40, 100, 70), (90, 160, 110), seed=7)
    cloth("cloth_red", (210, 60, 60), (245, 236, 226))
    cloth("cloth_tan", (200, 170, 112), (180, 150, 96))
    print("Texturen erzeugt.")
