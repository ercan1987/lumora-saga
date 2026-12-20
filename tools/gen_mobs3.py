#!/usr/bin/env python3
"""Monster v3: Pixelart in der Detailstufe der Figuren (1 Pixel = 1 Bildpunkt im Spiel).
Körper aus plastisch beleuchteten Formen (Licht oben links, Farbrampen mit Farbton-Verschiebung,
Dithering), farbige Konturen, Glanzlichter, Augen mit Lichtpunkt. 2 Animationsbilder je Monster,
Blick nach links (wird im Spiel gespiegelt)."""
import colorsys, math, os
import numpy as np
from PIL import Image

OUT = "assets/mobs"
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
LIGHT = np.array([-0.55, -0.65, 0.52])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def ramp(rgb, n=5):
    """Farbrampe: Schatten kühler/violetter, Lichter wärmer/heller."""
    h, s, v = colorsys.rgb_to_hsv(*[c / 255 for c in rgb])
    out = []
    for i in range(n):
        t = i / (n - 1)  # 0 dunkel .. 1 hell
        hh = (h + (0.06 * (0.5 - t)) * (1 if h < 0.6 else -1)) % 1.0
        ss = min(1, max(0, s * (1.15 - 0.45 * t) + (0.1 if t < 0.3 else 0)))
        vv = min(1, v * (0.42 + 0.78 * t))
        r, g, b = colorsys.hsv_to_rgb(hh, ss, vv)
        out.append((int(r * 255), int(g * 255), int(b * 255)))
    return out


class Pic:
    def __init__(s, w, h):
        s.w, s.h = w, h
        s.a = np.zeros((h, w, 4), np.uint8)
        s.yy, s.xx = np.mgrid[0:h, 0:w]

    def _put(s, mask, idx, rmp):
        b = np.tile(BAYER, (s.h // 4 + 1, s.w // 4 + 1))[:s.h, :s.w]
        lv = np.clip(np.floor(idx * (len(rmp) - 1) + b * 0.9 - 0.45 + 0.5), 0, len(rmp) - 1).astype(int)
        cols = np.array(rmp, np.uint8)[lv]
        s.a[mask, :3] = cols[mask]
        s.a[mask, 3] = 255

    def ball(s, cx, cy, rx, ry, rmp, amb=0.18, spec=True, rot=0.0):
        """Plastisch beleuchtetes Ellipsoid."""
        dx = s.xx + 0.5 - cx
        dy = s.yy + 0.5 - cy
        if rot:
            c, sn = math.cos(rot), math.sin(rot)
            dx, dy = dx * c + dy * sn, -dx * sn + dy * c
        u = dx / rx
        v = dy / ry
        d = u * u + v * v
        m = d <= 1.0
        nz = np.sqrt(np.clip(1 - d, 0, 1))
        lam = np.clip(u * LIGHT[0] + v * LIGHT[1] + nz * LIGHT[2], 0, 1)
        idx = np.clip(amb + lam * (1 - amb) * 1.05, 0, 1)
        # Randlicht unten rechts (reflektiertes Licht)
        rim = (d > 0.72) & (u + v > 0.6)
        idx = np.where(rim, np.maximum(idx, 0.42), idx)
        s._put(m, idx, rmp)
        if spec:
            hm = ((u + 0.42) ** 2 + (v + 0.5) ** 2) < 0.035
            s.a[hm & m, :3] = (255, 255, 250)
        return m

    def poly(s, pts, rmp, light_dir=(-0.6, -0.8), base=0.55, spread=0.5):
        from matplotlib.path import Path
        p = Path(pts)
        inside = p.contains_points(np.stack([s.xx.ravel() + 0.5, s.yy.ravel() + 0.5], 1)).reshape(s.h, s.w)
        xs = [q[0] for q in pts]
        ys = [q[1] for q in pts]
        cx, cy = sum(xs) / len(xs), sum(ys) / len(ys)
        ext = max(max(xs) - min(xs), max(ys) - min(ys), 1)
        t = ((s.xx - cx) * light_dir[0] + (s.yy - cy) * light_dir[1]) / ext
        idx = np.clip(base + t * spread * 2, 0, 1)
        s._put(inside, idx, rmp)
        return inside

    def limb(s, x0, y0, x1, y1, r0, r1, rmp):
        """Zylinder/Kapsel mit runder Schattierung quer zur Achse."""
        ax, ay = x1 - x0, y1 - y0
        L2 = ax * ax + ay * ay + 1e-6
        px = s.xx + 0.5 - x0
        py = s.yy + 0.5 - y0
        t = np.clip((px * ax + py * ay) / L2, 0, 1)
        qx = px - t * ax
        qy = py - t * ay
        r = r0 + (r1 - r0) * t
        d = np.sqrt(qx * qx + qy * qy)
        m = d <= r
        nx = qx / np.maximum(r, 0.01)
        ny = qy / np.maximum(r, 0.01)
        nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
        lam = np.clip(nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2], 0, 1)
        s._put(m, np.clip(0.2 + lam * 0.85, 0, 1), rmp)
        return m

    def px(s, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < s.w and 0 <= y < s.h:
            s.a[y, x, :3] = c
            s.a[y, x, 3] = 255

    def eye(s, x, y, r=2.2, iris=(40, 30, 50), white=True, glow=None):
        if white:
            s.ball(x, y, r + 0.6, r + 0.9, [(200, 200, 215), (230, 230, 240), (250, 250, 255), (255, 255, 255), (255, 255, 255)], 0.6, False)
        col = glow or iris
        s.ball(x - 0.4, y + 0.3, r * 0.75, r, [P(col, 0.5), P(col, 0.75), col, P(col, 1.2), P(col, 1.4)], 0.4, False)
        s.px(x - 1, y - 1, (255, 255, 255))

    def glow(s, cx, cy, r, col):
        """Weicher, gedithertert Schein um magische Teile (halbtransparent)."""
        d = np.sqrt((s.xx + 0.5 - cx) ** 2 + (s.yy + 0.5 - cy) ** 2) / r
        b = np.tile(BAYER, (s.h // 4 + 1, s.w // 4 + 1))[:s.h, :s.w]
        m = (d < 1) & (s.a[..., 3] == 0) & ((1 - d) * 0.9 > b)
        s.a[m, :3] = col
        s.a[m, 3] = 150

    def outline(s):
        """Farbige Kontur: dunkle Version der angrenzenden Farbe."""
        a = s.a
        m = a[..., 3] == 255
        out = np.zeros(m.shape, bool)
        col = np.zeros(a.shape[:2] + (3,), float)
        cnt = np.zeros(m.shape, float)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sm = np.roll(np.roll(m, dy, 0), dx, 1)
            sc = np.roll(np.roll(a[..., :3].astype(float), dy, 0), dx, 1)
            out |= sm
            col += sc * sm[..., None]
            cnt += sm
        out &= ~m & (a[..., 3] == 0) | (~m & (a[..., 3] > 0) & (a[..., 3] < 255) & out)
        c = col / np.maximum(cnt, 1)[..., None]
        oc = c * np.array([0.3, 0.26, 0.34]) + np.array([12, 8, 18])
        a[out, :3] = oc[out].astype(np.uint8)
        a[out, 3] = 255

    def img(s):
        return Image.fromarray(s.a, "RGBA")


def P(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


# ================================================================== Monster
def gelblob(p, f):
    sq = 1.0 if f == 0 else 0.9
    cy = 21 + (0 if f == 0 else 1)
    p.ball(17, cy, 13 / sq ** 0.5, 10.5 * sq, ramp((120, 210, 110)), 0.3)
    p.ball(10, cy - 5 * sq, 3, 2, [(255, 255, 255)] * 5, 1.0, False)
    p.eye(12, cy - 1, 1.8, (30, 50, 40))
    p.eye(19, cy - 1, 1.8, (30, 50, 40))
    for x in range(14, 18):
        p.px(x, cy + 4, (60, 120, 70))
    p.limb(16, cy - 10 * sq, 18, cy - 14 * sq, 1, 0.8, ramp((110, 170, 80)))
    p.ball(20, cy - 14 * sq, 3, 1.6, ramp((120, 200, 90)), 0.3, False, 0.5)


def wiesenhase(p, f):
    by = 22 + f
    fur = ramp((236, 226, 212))
    p.ball(19, by, 9, 7, fur, 0.3, False)
    p.ball(27, by - 2, 3, 3, [(255, 255, 255)] * 5, 1, False)
    p.ball(11, by - 6, 7, 6, fur, 0.3, False)
    ear = ramp((226, 214, 200))
    p.limb(11, by - 10, 9 - f, by - 22 + f, 2.2, 1.6, ear)
    p.limb(14, by - 10, 15 + f, by - 21, 2.0, 1.4, ear)
    p.limb(9.5, by - 12, 9 - f, by - 19, 0.8, 0.6, ramp((240, 170, 180)))
    p.eye(8, by - 7, 1.6, (90, 40, 40), white=False)
    p.px(5, by - 5, (230, 120, 140))
    for x0 in (13, 22):
        p.ball(x0 + (f * 2 if x0 == 22 else 0), by + 6, 3, 1.8, fur, 0.3, False)


def pilzling(p, f):
    by = 30 + f
    stem = ramp((236, 214, 176))
    p.ball(16, by - 6, 6.5, 7.5, stem, 0.3, False)
    p.eye(13, by - 7, 1.5, (60, 30, 30))
    p.eye(18, by - 7, 1.5, (60, 30, 30))
    p.px(15, by - 3, (150, 80, 70)); p.px(16, by - 3, (150, 80, 70))
    cap = ramp((214, 56, 52))
    sq = 1 if f == 0 else 0.92
    p.ball(16, by - 15, 13, 8 * sq, cap, 0.25)
    for (x, y, r) in [(9, by - 17, 2.2), (17, by - 20, 2.6), (23, by - 15, 2.0), (13, by - 13, 1.6)]:
        p.ball(x, y, r, r * 0.8, ramp((250, 244, 230)), 0.5, False)
    p.ball(11 - f, by, 3, 2, stem, 0.3, False)
    p.ball(20 + f, by, 3, 2, stem, 0.3, False)


def panzerkaefer(p, f):
    by = 22 + (f % 2)
    leg = ramp((60, 50, 70))
    for i, x in enumerate((12, 18, 24)):
        o = (1 if (i + f) % 2 else -1)
        p.limb(x, by + 2, x - 3 + o, by + 7, 1.1, 0.8, leg)
    shell = ramp((70, 110, 190))
    p.ball(20, by - 2, 12, 8.5, shell, 0.25)
    p.limb(20.5, by - 10, 20.5, by + 5, 0.5, 0.5, ramp((40, 60, 120)))
    for (x, y) in [(15, by - 3), (24, by - 1), (17, by + 2)]:
        p.ball(x, y, 1.6, 1.4, ramp((240, 210, 90)), 0.5, False)
    p.ball(8, by + 0, 5.5, 4.5, ramp((50, 50, 64)), 0.3)
    p.limb(5, by - 1, 1, by - 7 - f, 1.4, 0.6, ramp((80, 76, 90)))
    p.eye(6, by - 1, 1.3, (230, 60, 50), white=False, glow=(240, 80, 60))


def dornling(p, f):
    by = 36 + f
    leaf = ramp((90, 170, 80))
    p.limb(16, by, 16, by - 14, 4, 3, ramp((80, 140, 70)))
    p.poly([(8, by - 10), (2, by - 16 - f), (10, by - 14)], leaf)
    p.poly([(24, by - 10), (30, by - 15 + f), (22, by - 14)], leaf)
    body = ramp((110, 186, 92))
    p.ball(16, by - 20, 9, 9, body, 0.25)
    thorn = ramp((240, 226, 180))
    for a in range(8):
        ang = a / 8 * math.tau + 0.3
        x0, y0 = 16 + math.cos(ang) * 8, by - 20 + math.sin(ang) * 8
        p.poly([(x0 - 1.2, y0), (x0 + 1.2, y0), (16 + math.cos(ang) * 12.5, by - 20 + math.sin(ang) * 12.5)], thorn)
    petal = ramp((240, 90, 130))
    for a in range(5):
        ang = a / 5 * math.tau
        p.ball(16 + math.cos(ang) * 3.6, by - 30 + math.sin(ang) * 2.2, 2.8, 2.2, petal, 0.35, False)
    p.ball(16, by - 30, 1.8, 1.6, ramp((250, 220, 80)), 0.5, False)
    p.eye(12, by - 20, 1.7, (40, 20, 30))
    p.eye(19, by - 20, 1.7, (40, 20, 30))
    for x in range(13, 19):
        p.px(x, by - 15 + (1 if x in (13, 18) else 0), (50, 80, 40))


def waldwolf(p, f):
    by = 26
    fur = ramp((126, 120, 132))
    dark = ramp((90, 84, 100))
    legs = [(14, 24), (30, 40)]
    for i, (a, b) in enumerate(legs):
        sw = 2 if (i + f) % 2 else -2
        p.limb(a, by + 2, a + sw, by + 10, 2.2, 1.6, dark)
        p.limb(b, by + 2, b - sw, by + 10, 2.2, 1.6, fur)
    p.limb(40, by - 3, 47, by - 9 + f * 2, 3.2, 1.8, fur)
    p.ball(28, by - 1, 15, 7.5, fur, 0.25, False)
    p.ball(26, by + 3, 11, 3.5, ramp((200, 196, 200)), 0.4, False)
    p.ball(11, by - 7, 7, 6, fur, 0.25, False)
    p.limb(8, by - 5, 1, by - 3, 3.4, 2.2, fur)
    p.px(1, by - 4, (30, 24, 30)); p.px(2, by - 4, (30, 24, 30))
    p.poly([(9, by - 12), (12, by - 20), (14, by - 11)], dark)
    p.poly([(13, by - 12), (17, by - 19), (18, by - 10)], fur)
    p.eye(8, by - 8, 1.4, (240, 190, 60), white=False, glow=(250, 200, 60))
    for x in range(2, 7):
        p.px(x, by - 1, (230, 230, 230)) if x % 2 == 0 else None


def stachelbiene(p, f):
    by = 18 + (1 if f else 0)
    wing = [(190, 220, 240), (210, 232, 248), (226, 240, 252), (240, 248, 255), (255, 255, 255)]
    wy = -6 if f == 0 else -3
    p.ball(22, by + wy - 4, 7, 4.5, wing, 0.6, False, -0.5)
    p.ball(16, by + wy - 3, 6, 4, wing, 0.6, False, 0.4)
    yel = ramp((246, 200, 60))
    m = p.ball(24, by + 2, 10, 7, yel, 0.25)
    for x0 in (21, 26, 31):
        sel = m & (p.xx >= x0) & (p.xx < x0 + 2)
        p.a[sel, :3] = (50, 36, 40)
    p.poly([(33, by + 2), (38, by + 5), (32, by + 5)], ramp((230, 220, 220)))
    p.ball(13, by + 1, 6, 5.5, ramp((70, 54, 56)), 0.3)
    p.ball(10, by - 1, 3, 3.4, ramp((60, 40, 120)), 0.5)
    p.px(9, by - 2, (255, 255, 255))
    p.limb(11, by - 4, 7, by - 10, 0.6, 0.5, ramp((60, 50, 50)))
    p.ball(7, by - 10, 1.3, 1.3, ramp((60, 50, 50)), 0.4, False)
    for x in (14, 20, 25):
        p.limb(x, by + 6, x - 2, by + 10 + f, 0.8, 0.6, ramp((50, 40, 40)))


def holzkobold(p, f):
    by = 42 + f
    bark = ramp((150, 104, 66))
    p.limb(14, by - 10, 12, by, 2.2, 2, bark)
    p.limb(22, by - 10, 24, by, 2.2, 2, bark)
    p.ball(18, by - 16, 9, 9, bark, 0.25, False)
    for y in range(by - 22, by - 9, 3):
        p.px(14, y, P(bark[1], 0.9)); p.px(21, y + 1, P(bark[1], 0.9))
    p.ball(18, by - 28, 8.5, 7.5, bark, 0.25, False)
    leaf = ramp((90, 160, 70))
    for (x, y, r) in [(11, by - 35, 4), (18, by - 37, 5), (25, by - 34, 4), (14, by - 39, 3)]:
        p.ball(x, y, r, r * 0.8, leaf, 0.3, False)
    p.eye(14, by - 28, 1.6, (250, 220, 90), white=False, glow=(255, 230, 100))
    p.eye(20, by - 28, 1.6, (250, 220, 90), white=False, glow=(255, 230, 100))
    for x in range(14, 21):
        p.px(x, by - 23, (60, 34, 24))
    arm = -4 if f else 0
    p.limb(10, by - 18, 5, by - 10 + arm, 1.8, 1.4, bark)
    p.limb(26, by - 18, 31, by - 26 + arm, 1.8, 1.4, bark)
    p.limb(31, by - 26 + arm, 33, by - 38 + arm, 2.2, 3.4, ramp((120, 84, 54)))


def moosgolem(p, f):
    by = 50 + f
    rock = ramp((132, 124, 120))
    moss = ramp((96, 156, 70))
    p.ball(15, by - 4, 6, 5, rock, 0.3, False)
    p.ball(33, by - 4, 6, 5, rock, 0.3, False)
    p.ball(24, by - 20, 15, 13, rock, 0.22, False)
    p.ball(24, by - 36, 9, 7.5, rock, 0.22, False)
    sw = 2 if f else -1
    p.ball(7, by - 20 + sw, 6, 9, rock, 0.25, False)
    p.ball(41, by - 20 - sw, 6, 9, rock, 0.25, False)
    for (x, y, rx, ry) in [(20, by - 30, 7, 3), (34, by - 26, 4, 3), (8, by - 27, 4, 2.5), (25, by - 42, 6, 2.5), (14, by - 14, 4, 2.5), (40, by - 27, 4, 2)]:
        p.ball(x, y, rx, ry, moss, 0.35, False)
    p.eye(20, by - 37, 1.6, (120, 250, 140), white=False, glow=(140, 255, 150))
    p.eye(28, by - 37, 1.6, (120, 250, 140), white=False, glow=(140, 255, 150))
    for (x, y) in [(18, by - 18), (30, by - 12), (24, by - 22)]:
        p.px(x, y, (70, 64, 70)); p.px(x + 1, y + 1, (70, 64, 70))


def sandskorpion(p, f):
    by = 24
    sh = ramp((222, 132, 62))
    for i, x in enumerate((16, 22, 28, 33)):
        o = 2 if (i + f) % 2 else -1
        p.limb(x, by + 1, x + o - 2, by + 7, 1, 0.8, ramp((180, 100, 50)))
    p.ball(26, by - 1, 12, 5.5, sh, 0.25)
    for x in (20, 25, 30):
        p.px(x, by - 5, sh[1]); p.px(x, by - 4, sh[1])
    tail = [(37, by - 2), (42, by - 8), (43, by - 15), (39, by - 20 - f), (33, by - 21 - f)]
    for i in range(len(tail) - 1):
        p.limb(*tail[i], *tail[i + 1], 3 - i * 0.4, 2.8 - i * 0.4, sh)
    p.poly([(33, by - 23 - f), (28, by - 19 - f), (33, by - 18 - f)], ramp((250, 230, 200)))
    p.ball(12, by - 1, 5, 4, sh, 0.25)
    for s_ in (-1, 1):
        cy = by - 1 + s_ * 4
        p.limb(10, cy, 4, cy + s_ * 2 - f, 1.8, 1.6, sh)
        p.ball(3, cy + s_ * 2 - f, 3.2, 2.4, sh, 0.25)
    p.eye(10, by - 3, 1.1, (30, 20, 20), white=False)


def skelettkrieger(p, f):
    by = 46 + f
    bone = ramp((232, 226, 206))
    p.limb(15, by - 14, 13, by, 1.5, 1.4, bone)
    p.limb(21, by - 14, 23, by, 1.5, 1.4, bone)
    p.ball(18, by - 15, 5.5, 2.5, bone, 0.3, False)
    p.limb(18, by - 16, 18, by - 28, 1.2, 1.2, bone)
    for i in range(4):
        y = by - 26 + i * 3
        p.limb(12 + i * 0.5, y, 24 - i * 0.5, y, 1.0, 1.0, bone)
    shield = ramp((130, 90, 60))
    p.ball(26, by - 20, 6, 8, shield, 0.25)
    p.ball(26, by - 20, 2, 2.4, ramp((200, 200, 210)), 0.4)
    p.ball(18, by - 35, 7, 6.5, bone, 0.25, False)
    p.limb(15, by - 31, 21, by - 31, 2.2, 2.2, bone)
    for x in (15, 21):
        p.ball(x, by - 35, 2, 2.2, [(20, 10, 20)] * 5, 1, False)
        p.px(x, by - 35, (250, 80, 60))
    for x in range(15, 22, 2):
        p.px(x, by - 30, (40, 30, 30))
    sw = -10 if f else 0
    p.limb(12, by - 26, 7, by - 20, 1.2, 1.1, bone)
    blade = ramp((170, 160, 150))
    p.limb(6, by - 20, 2 + (3 if f else 0), by - 40 - sw * 0.2, 1.6, 1.0, blade)
    p.limb(3, by - 21, 10, by - 21, 0.9, 0.9, ramp((120, 90, 50)))


def feuerimp(p, f):
    by = 37 + f
    red = ramp((214, 60, 46))
    flame = [(170, 40, 30), (230, 90, 30), (250, 160, 40), (255, 220, 90), (255, 250, 200)]
    p.glow(16, by - 14, 15, (255, 140, 40))
    p.limb(24, by - 8, 31, by - 14 - f * 2, 1.6, 1.0, red)
    p.ball(31, by - 16 - f * 2, 3, 4, flame, 0.5, False)
    p.limb(13, by - 6, 12, by, 1.8, 1.6, red)
    p.limb(19, by - 6, 20, by, 1.8, 1.6, red)
    p.ball(16, by - 12, 7, 7, red, 0.25)
    p.ball(16, by - 24, 7.5, 6.5, red, 0.25)
    p.poly([(10, by - 27), (7, by - 36), (13, by - 29)], ramp((60, 40, 40)))
    p.poly([(22, by - 27), (25, by - 36), (19, by - 29)], ramp((60, 40, 40)))
    for (x, h) in [(13, 8), (17, 11), (20, 7)]:
        p.poly([(x - 3, by - 28), (x + 3, by - 28), (x + (1 if f else -1), by - 28 - h)], flame)
    p.eye(13, by - 24, 1.6, (255, 230, 90), white=False, glow=(255, 240, 120))
    p.eye(19, by - 24, 1.6, (255, 230, 90), white=False, glow=(255, 240, 120))
    for x in range(13, 20):
        p.px(x, by - 20 + (1 if 14 < x < 18 else 0), (80, 20, 20))
    p.limb(10, by - 15, 5, by - 18 - f * 3, 1.4, 1.1, red)
    p.ball(4, by - 20 - f * 3, 2.6, 3.4, flame, 0.5, False)


def wuestenechse(p, f):
    by = 22
    sk = ramp((210, 160, 84))
    for i, x in enumerate((16, 30)):
        o = 2 if (i + f) % 2 else -2
        p.limb(x, by + 2, x + o, by + 8, 1.8, 1.4, sk)
        p.limb(x + 4, by + 2, x + 4 - o, by + 8, 1.8, 1.4, P(sk[2], 1) and ramp((180, 130, 70)))
    p.limb(36, by, 47, by + 3 - f * 2, 3.5, 1.2, sk)
    p.ball(24, by - 1, 13, 5.5, sk, 0.25, False)
    p.ball(23, by + 2, 10, 2.5, ramp((240, 214, 160)), 0.4, False)
    sp = ramp((200, 90, 60))
    for x in range(14, 36, 4):
        p.poly([(x - 1.5, by - 5), (x + 1.5, by - 5), (x, by - 9)], sp)
    p.ball(8, by - 3, 7, 4.5, sk, 0.25, False)
    p.px(1, by - 2, (60, 40, 30))
    p.eye(7, by - 5, 1.3, (60, 140, 60), white=False)
    for x in range(2, 9):
        p.px(x, by, (110, 70, 40))


def hoehlenfledermaus(p, f):
    by = 14 + (0 if f == 0 else 2)
    wing = ramp((110, 70, 140))
    up = f == 0
    for s_ in (-1, 1):
        tip = (20 + s_ * 19, by - (10 if up else -2))
        pts = [(20 + s_ * 4, by - 2), tip, (20 + s_ * 15, by + (2 if up else 8)), (20 + s_ * 10, by + 1), (20 + s_ * 6, by + 4)]
        p.poly(pts, wing, (-0.6, -0.8), 0.45)
        p.limb(20 + s_ * 4, by - 2, *tip, 0.8, 0.6, ramp((70, 44, 90)))
    p.ball(20, by + 1, 6, 6, ramp((90, 60, 110)), 0.3)
    p.poly([(15, by - 4), (16, by - 10), (18, by - 4)], ramp((90, 60, 110)))
    p.poly([(22, by - 4), (24, by - 10), (25, by - 4)], ramp((90, 60, 110)))
    p.eye(17.5, by, 1.2, (250, 70, 60), white=False, glow=(255, 90, 80))
    p.eye(22.5, by, 1.2, (250, 70, 60), white=False, glow=(255, 90, 80))
    p.px(19, by + 4, (250, 250, 250)); p.px(21, by + 4, (250, 250, 250))


def irrlicht(p, f):
    by = 18 + (1 if f else 0)
    p.glow(16, by, 16, (120, 220, 255))
    core = [(60, 140, 220), (100, 190, 245), (150, 225, 255), (210, 245, 255), (255, 255, 255)]
    p.poly([(9, by + 2), (23, by + 2), (18 + (3 if f else -3), by + 16), (16, by + 12), (13 + (2 if f else -2), by + 15)], core, (0, -1), 0.6)
    p.ball(16, by, 9, 9, core, 0.4)
    p.eye(13, by - 1, 1.4, (20, 60, 120), white=False)
    p.eye(19, by - 1, 1.4, (20, 60, 120), white=False)
    for x in range(14, 19):
        p.px(x, by + 4, (40, 100, 170))


def schattenkobold(p, f):
    by = 42 + f
    sh = ramp((76, 60, 110))
    p.glow(18, by - 18, 18, (90, 40, 140))
    p.limb(14, by - 10, 12, by, 2, 1.8, sh)
    p.limb(22, by - 10, 24, by, 2, 1.8, sh)
    p.poly([(8, by - 6), (28, by - 6), (24, by - 26), (12, by - 26)], sh)
    p.ball(18, by - 28, 9, 8, ramp((60, 46, 96)), 0.2, False)
    p.poly([(9, by - 30), (18, by - 44), (27, by - 30)], ramp((60, 46, 96)))
    p.ball(18, by - 27, 6, 5, [(10, 6, 16)] * 5, 1, False)
    p.eye(15.5, by - 27, 1.3, (250, 40, 60), white=False, glow=(255, 60, 70))
    p.eye(20.5, by - 27, 1.3, (250, 40, 60), white=False, glow=(255, 60, 70))
    sw = 5 if f else 0
    p.limb(10, by - 20, 4, by - 16 - sw, 1.5, 1.2, sh)
    p.limb(4, by - 16 - sw, 0 + sw * 0.4, by - 26 - sw, 1.4, 0.6, ramp((190, 190, 210)))
    for x in range(9, 28, 3):
        p.poly([(x - 1.5, by - 6), (x + 1.5, by - 6), (x, by - 2)], sh)


def kristallgolem(p, f):
    by = 50 + f
    cry = ramp((90, 170, 240))
    stone = ramp((80, 86, 120))
    p.glow(24, by - 24, 26, (110, 200, 255))
    p.ball(15, by - 4, 6, 5, stone, 0.3, False)
    p.ball(33, by - 4, 6, 5, stone, 0.3, False)
    p.ball(24, by - 19, 14, 12, stone, 0.22, False)
    p.ball(24, by - 35, 8, 7, stone, 0.22, False)
    sw = 2 if f else -1
    p.ball(8, by - 19 + sw, 6, 9, stone, 0.25, False)
    p.ball(40, by - 19 - sw, 6, 9, stone, 0.25, False)
    for (x, y, h, w_) in [(18, by - 26, 12, 3), (25, by - 28, 16, 3.5), (31, by - 24, 10, 3), (8, by - 26, 9, 2.5), (40, by - 26, 10, 2.5), (22, by - 41, 8, 2.2)]:
        p.poly([(x - w_, y), (x + w_, y), (x + w_ * 0.4, y - h), (x - w_ * 0.2, y - h - 2)], cry, (-0.7, -0.7), 0.6)
    p.ball(24, by - 18, 3.5, 3.5, ramp((160, 230, 255)), 0.5)
    p.eye(21, by - 35, 1.4, (150, 230, 255), white=False, glow=(170, 240, 255))
    p.eye(27, by - 35, 1.4, (150, 230, 255), white=False, glow=(170, 240, 255))


def kristallwyrm(p, f):
    by = 80 + f
    body = ramp((70, 96, 170))
    belly = ramp((150, 190, 240))
    cry = ramp((110, 200, 250))
    p.glow(60, 50, 58, (90, 160, 255))
    wy = -6 if f == 0 else 4
    for k, (sx, col) in enumerate(((48, (46, 60, 120)), (62, (66, 88, 160)))):
        sh = (sx, 50)
        tip = (sx + 30, 6 + wy - k * 4)
        f1 = (sx + 44, 22 + wy)
        f2 = (sx + 40, 40 + wy * 0.5)
        mem = ramp((col[0] + 40, col[1] + 50, col[2] + 70))
        p.poly([sh, tip, f1, (sx + 30, 34 + wy * 0.6), f2, (sx + 16, 52)], mem, (-0.5, -0.8), 0.5)
        bone = ramp(col)
        p.limb(*sh, *tip, 2.6, 1.4, bone)
        p.limb(tip[0], tip[1], f1[0], f1[1], 1.2, 0.8, bone)
        p.limb(tip[0] - 4, tip[1] + 4, f2[0], f2[1], 1.0, 0.7, bone)
    tail = [(78, by - 12), (92, by - 8), (104, by - 14), (112, by - 26 - f * 2), (116, by - 34 - f * 2)]
    for i in range(len(tail) - 1):
        p.limb(*tail[i], *tail[i + 1], 8 - i * 1.6, 6.5 - i * 1.6, body)
    for i, x in enumerate((40, 54, 68, 80)):
        p.limb(x, by - 14, x - 2 + (2 if (i + f) % 2 else -2), by, 4.5, 3.6, body)
    p.ball(60, by - 26, 26, 15, body, 0.2, False)
    p.ball(58, by - 18, 20, 6, belly, 0.35, False)
    neck = [(42, by - 34), (32, by - 46), (24, by - 56)]
    for i in range(len(neck) - 1):
        p.limb(*neck[i], *neck[i + 1], 8 - i, 7 - i, body)
    p.ball(18, by - 60, 12, 9, body, 0.22, False)
    p.limb(10, by - 58, 2, by - 55, 6, 4.5, body)
    for (x, y, h) in [(22, by - 68, 12), (28, by - 66, 10)]:
        p.poly([(x - 2, y), (x + 2, y), (x + 6, y - h)], cry, (-0.7, -0.7), 0.6)
    for x in range(40, 100, 8):
        yb = by - 40 + (abs(x - 60) * 0.18)
        p.poly([(x - 3, yb), (x + 3, yb), (x + 1, yb - 10 - (x % 16) * 0.4)], cry, (-0.7, -0.7), 0.6)
    p.eye(14, by - 62, 2.2, (250, 240, 120), white=False, glow=(255, 250, 150))
    for x in range(3, 14, 2):
        p.px(x, by - 53, (240, 240, 250))
    p.ball(30, by - 40, 3, 3, ramp((180, 240, 255)), 0.5)


MOBS = {
    "gelblob": (34, 34, gelblob), "wiesenhase": (34, 34, wiesenhase), "pilzling": (34, 38, pilzling),
    "panzerkaefer": (38, 32, panzerkaefer), "dornling": (34, 42, dornling), "waldwolf": (50, 38, waldwolf),
    "stachelbiene": (40, 32, stachelbiene), "holzkobold": (38, 46, holzkobold), "moosgolem": (50, 54, moosgolem),
    "sandskorpion": (50, 34, sandskorpion), "skelettkrieger": (38, 50, skelettkrieger), "feuerimp": (34, 42, feuerimp),
    "wuestenechse": (50, 32, wuestenechse), "hoehlenfledermaus": (42, 28, hoehlenfledermaus), "irrlicht": (34, 36, irrlicht),
    "schattenkobold": (38, 46, schattenkobold), "kristallgolem": (50, 54, kristallgolem), "kristallwyrm": (122, 98, kristallwyrm),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (w, h, fn) in MOBS.items():
        frames = []
        for f in (0, 1):
            p = Pic(w + 4, h + 4)
            # Zeichnen mit 2 Pixel Rand für die Kontur
            q = Pic(w, h)
            fn(q, f)
            p.a[2:2 + h, 2:2 + w] = q.a
            p.outline()
            frames.append(p.img())
        sheet = Image.new("RGBA", (frames[0].width * 2, frames[0].height), (0, 0, 0, 0))
        sheet.paste(frames[0], (0, 0))
        sheet.paste(frames[1], (frames[0].width, 0))
        sheet.save(os.path.join(OUT, name + ".png"))
    print(len(MOBS), "Monster v3 erzeugt")


if __name__ == "__main__":
    main()
