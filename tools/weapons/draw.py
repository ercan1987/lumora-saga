#!/usr/bin/env python3
"""Zeichnet alle Waffen als hochaufgelöste, konturlose Bilder (assets/weapons_hd/) + weapons.json.

Einheit = 1 Bildpixel im Spiel, RES Texturpixel je Einheit. x = quer (Schneide links), y = vom Griff
(Hand = 0) zur Spitze. Das Drehen, Glätten und die dunkle Kontur übernimmt der Shader (weapon_draw.gd).
Aufruf im Projektordner: python3 tools/weapons/draw.py [vorschau.png]
"""
import json, math, os, sys
import cairocffi as cairo
import numpy as np
from PIL import Image

RES = 8
OUT = "assets/weapons_hd"

# Paletten: (Glanz, hell, mittel, dunkel)
STEEL = ("#e6edf4", "#b4c1d1", "#7f8fa9", "#4d5a78")
DARKSTEEL = ("#c3cbdc", "#8590a8", "#5a6480", "#353c56")
IRON = ("#cfd3d8", "#9aa1ab", "#6b727e", "#434955")
GOLD = ("#ffe9a0", "#e8b445", "#b27a24", "#6e4418")
SILVER = ("#f2f6fa", "#c6d0dc", "#93a0b4", "#5d6880")
WOOD = ("#c99763", "#96653a", "#6b4326", "#442818")
DARKWOOD = ("#9a7050", "#6d4830", "#4b2f20", "#2e1c16")
PALE = ("#efdcb4", "#cfae78", "#a07e4e", "#6c5232")
LEATHER = ("#b5734a", "#844a2e", "#5c3020", "#3a1d16")
NAVY = ("#7d8fd0", "#4a5aa6", "#323d7c", "#212850")
RED = ("#ff9a80", "#d8483c", "#9c2630", "#5e1524")
RUNE = ("#e2f6ff", "#93cdf0", "#5c8fd0", "#3a5496")
VIOLET = ("#e3c2ff", "#a86fe0", "#7343b0", "#472878")
FIRE = ("#ffe08a", "#ff9a3c", "#e0502a", "#8f2424")
ICE = ("#f0feff", "#a6e6f6", "#5fb4e0", "#3a74b4")
MOON = ("#f4f2ff", "#c2c8f0", "#8a8fd0", "#555796")
DAWN = ("#fff3c8", "#ffcf7a", "#e8935a", "#a4543e")
SKY = ("#f2fdff", "#b2ecf4", "#6cc0dc", "#3d7ba8")
NIGHT = ("#b9a8e8", "#6f5cae", "#473a80", "#2a2250")
STAR = ("#fffbe0", "#f0dc8c", "#bfa4d8", "#6a5a9c")
STORM = ("#eaffc8", "#b8e060", "#6fa850", "#3d6a48")
LAVA = ("#ffd070", "#f07030", "#8a3030", "#3c2028")
STONE = ("#c9c4bc", "#96908c", "#67626a", "#413e4a")
TEAL = ("#d0fff0", "#74d8c0", "#3c9c98", "#24606c")
BRASS = ("#ffe7a8", "#d9a650", "#9f6c30", "#5e3a20")
BONE = ("#fff8e4", "#e2d3ae", "#b09a78", "#75614c")


def rgb(h, a=1.0):
    return (int(h[1:3], 16) / 255, int(h[3:5], 16) / 255, int(h[5:7], 16) / 255, a)


class Pen:
    """Leinwand in Spieleinheiten, y nach oben."""
    W, UP, DOWN = 40, 74, 30

    def __init__(self):
        self.s = cairo.ImageSurface(cairo.FORMAT_ARGB32, self.W * RES, (self.UP + self.DOWN) * RES)
        c = self.c = cairo.Context(self.s)
        c.scale(RES, RES)
        c.translate(self.W / 2, self.UP)
        c.scale(1, -1)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.set_line_join(cairo.LINE_JOIN_ROUND)

    def path(self, pts, close=True):
        self.c.new_path()
        for i, p in enumerate(pts):
            (self.c.move_to if i == 0 else self.c.line_to)(*p)
        if close:
            self.c.close_path()

    def poly(self, pts, col, a=1.0):
        self.path(pts)
        self.c.set_source_rgba(*rgb(col, a))
        self.c.fill()

    def line(self, pts, col, w, a=1.0):
        self.path(pts, False)
        self.c.set_source_rgba(*rgb(col, a))
        self.c.set_line_width(w)
        self.c.stroke()

    def disc(self, x, y, r, col, a=1.0):
        self.c.new_path()
        self.c.arc(x, y, r, 0, math.tau)
        self.c.set_source_rgba(*rgb(col, a))
        self.c.fill()

    def ball(self, x, y, r, pal):
        self.disc(x, y, r, pal[3])
        self.disc(x - r * .12, y + r * .12, r * .84, pal[2])
        self.disc(x - r * .22, y + r * .24, r * .6, pal[1])
        self.disc(x - r * .32, y + r * .38, r * .28, pal[0])

    def rod(self, x, y0, y1, w, pal):
        """Rundstab: Licht von links."""
        h = w / 2
        for a, b, c in [(-h, h, pal[3]), (-h, h * .55, pal[2]), (-h, h * .05, pal[1]), (-h * .75, -h * .3, pal[0])]:
            self.poly([(x + a, y0), (x + b, y0), (x + b, y1), (x + a, y1)], c)

    def wrap(self, y0, y1, w, pal, step=1.7):
        """Griff mit schräger Lederwicklung."""
        self.rod(0, y0, y1, w, pal)
        y = y0 + .5
        while y < y1 - .3:
            self.line([(-w / 2, y), (w / 2, y + .8)], pal[3], .55)
            y += step

    def band(self, y, w, h, pal, x=0):
        self.poly([(x - w / 2, y - h / 2), (x + w / 2, y - h / 2), (x + w / 2, y + h / 2), (x - w / 2, y + h / 2)], pal[2])
        self.poly([(x - w / 2, y), (x + w * .2, y), (x + w * .2, y + h / 2), (x - w / 2, y + h / 2)], pal[1])
        self.line([(x - w / 2 + .3, y + h / 2 - .2), (x, y + h / 2 - .2)], pal[0], .4)


def blade(p, y0, y1, half, pal, cx=lambda t: 0.0, tip=.2, fuller=None, groove=None, ridge=True):
    """Klinge: linke Fläche hell, rechte im Schatten, Grat bzw. Hohlkehle in der Mitte, blanke Schneide."""
    n = 60
    L, M, R = [], [], []
    for i in range(n + 1):
        t = i / n
        y = y0 + (y1 - y0) * t
        w = half(t) if callable(half) else half
        if t > 1 - tip:
            u = (t - (1 - tip)) / tip
            w *= math.sqrt(max(0.0, 1 - u ** 1.7))
        c = cx(t)
        L.append((c - w, y)); M.append((c, y)); R.append((c + w, y))
    p.poly(L + R[::-1], pal[2])
    p.poly(L + M[::-1], pal[1])
    k = n + 1
    p.poly(L + [(l[0] + (m[0] - l[0]) * .42, l[1]) for l, m in zip(L, M)][::-1], pal[0])          # Schneide
    p.poly([(m[0] + (r[0] - m[0]) * .55, r[1]) for m, r in zip(M, R)] + R[::-1], pal[3], .85)      # Schattenkante
    if fuller:
        a, b = int(k * fuller[0]), int(k * fuller[1])
        g = groove or pal[3]
        p.line([(m[0] + .1, m[1]) for m in M[a:b]], g, .95)
        p.line([(m[0] - .55, m[1]) for m in M[a:b]], pal[0], .35, .8)
    elif ridge:
        p.line(M[:int(k * .9)], pal[0], .4, .9)


def guard(p, y, w, pal, droop=0.0, h=1.7, gem=None):
    pts = lambda o, hh: [(-w / 2, y - droop + o - hh / 2), (0, y + o - hh / 2), (w / 2, y - droop + o - hh / 2),
                         (w / 2, y - droop + o + hh / 2), (0, y + o + hh / 2 + .3), (-w / 2, y - droop + o + hh / 2)]
    p.poly(pts(0, h), pal[3])
    p.poly(pts(.15, h * .75), pal[2])
    p.poly(pts(.35, h * .4), pal[1])
    p.line([(-w / 2 + .4, y - droop + h * .35), (-.6, y + h * .38)], pal[0], .4)
    for s in (-1, 1):
        p.ball(s * w / 2, y - droop, h * .62, pal)
    if gem:
        p.ball(0, y + .1, 1.35, gem)


def sword(L, w, pal, hilt=GOLD, grip=LEATHER, gw=9, gem=None, tip=.2, curve=0.0, wavy=0.0, fuller=(.04, .7), groove=None, g=5.0, droop=0.0, taper=.12, pommel=None, belly=0.0):
    def d(p):
        y0 = 3.2
        cx = lambda t: curve * t * t + wavy * math.sin(t * math.pi * 5.2) * (1 - t * .5)
        blade(p, y0, y0 + L, lambda t: w / 2 * (1 - taper * t + belly * math.sin(max(0, t - .45) * 5.7)), pal, cx, tip, fuller, groove)
        p.wrap(-g + .4, y0 - .6, 2.0, grip)
        p.ball(0, -g - .4, 1.55, pommel or hilt)
        guard(p, y0 - .3, gw, hilt, droop, 1.7, gem)
    return d


def shaft(p, y0, y1, pal, w=2.0, ferr=None):
    p.rod(0, y0, y1, w, pal)
    if ferr:
        p.band(y0 + 1, w + .7, 2, ferr)
    for y in (-2.6, 2.6):
        p.band(y, w + .3, .8, LEATHER)


def axe(L, head, pal, handle=WOOD, trim=GOLD, double=False, spike=False, wd=7.5):
    def d(p):
        shaft(p, -8, L, handle, 2.1, trim)
        yc = L - head * .52
        for s in ([-1, 1] if double else [-1]):
            q = lambda pts: [(x * -s, y) for x, y in pts]
            arc = [(-wd - 1.4 * math.cos(a) , yc + math.sin(a) * head * .62) for a in np.linspace(-1.25, 1.25, 18)]
            body = [(-.8, yc - head * .2)] + arc + [(-.8, yc + head * .2)]
            sh = pal if s < 0 else (pal[1], pal[2], pal[3], pal[3])
            p.poly(q(body), sh[2])
            p.poly(q([(-.8, yc)] + arc[9:] + [(-.8, yc + head * .2)]), sh[1])
            p.line(q([(x + .55, y) for x, y in arc]), sh[0], 1.15)
            p.line(q([(-2.2, yc - head * .16), (-2.2, yc + head * .16)]), sh[3], .8)
        if not double:
            p.poly([(.8, yc - 1.6), (3.6, yc - .8), (3.6, yc + 1.2), (.8, yc + 1.6)], pal[2])
        p.band(yc + head * .24, 3.1, 1.2, trim)
        p.band(yc - head * .24, 3.1, 1.2, trim)
        if spike:
            blade(p, L - .5, L + 5, 1.2, pal, tip=.9)
        else:
            p.ball(0, L + .3, 1.3, trim)
    return d


def mace(L, r, pal, handle=WOOD, kind="flange", trim=GOLD):
    def d(p):
        shaft(p, -7, L - r, handle, 2.1, trim)
        y = L
        if kind == "club":
            p.poly([(-1.3, 3), (1.3, 3), (r, L - 3), (r * .8, L + 2), (0, L + 3), (-r * .8, L + 2), (-r, L - 3)], pal[2])
            p.poly([(-1.3, 3), (0, 3), (.2, L + 2.6), (-r * .8, L + 2), (-r, L - 3)], pal[1])
            p.line([(-r * .7, L - 4), (-r * .55, L + 1)], pal[0], .7)
            for yy in (8, L - 5):
                p.line([(-1.2 - (yy > 9) * 1.4, yy), (1.2 + (yy > 9) * 1.4, yy + .6)], trim[1], 1.0)
            return
        if kind == "spike":
            for a in np.arange(0, math.tau, math.pi / 4):
                b = (math.cos(a), math.sin(a)); n = (-b[1], b[0])
                p.poly([(b[0] * r * .8 + n[0], y + b[1] * r * .8 + n[1]), (b[0] * (r + 3), y + b[1] * (r + 3)), (b[0] * r * .8 - n[0], y + b[1] * r * .8 - n[1])], pal[1] if b[0] < .3 else pal[2])
            p.ball(0, y, r, pal)
        elif kind == "bell":
            p.poly([(-r * .55, y + r), (r * .55, y + r), (r * .75, y - r * .3), (r * 1.15, y - r), (-r * 1.15, y - r), (-r * .75, y - r * .3)], pal[2])
            p.poly([(-r * .55, y + r), (0, y + r), (0, y - r), (-r * 1.15, y - r), (-r * .75, y - r * .3)], pal[1])
            p.line([(-r * .45, y + r * .7), (-r * .8, y - r * .6)], pal[0], .8)
            p.line([(-r * 1.1, y - r * .75), (r * 1.1, y - r * .75)], pal[3], .7)
        elif kind == "maul":
            p.poly([(-r * 1.5, y - r * .8), (r * 1.5, y - r * .8), (r * 1.5, y + r * .8), (-r * 1.5, y + r * .8)], pal[2])
            p.poly([(-r * 1.5, y), (r * 1.2, y), (r * 1.2, y + r * .8), (-r * 1.5, y + r * .8)], pal[1])
            for s in (-1, 1):
                p.band(y, 1.6, r * 1.9, trim, s * r * 1.15)
            p.ball(0, y, 1.6, STAR)
        else:
            for x, c in [(-r, 1), (r, 3), (-r * .5, 0), (r * .5, 2)]:
                p.poly([(0, y - r * 1.1), (x, y - r * .5), (x, y + r * .4), (0, y + r * 1.1)], pal[c])
            p.line([(0, y - r), (0, y + r)], pal[3], .7)
        p.ball(0, y + r + .8, 1.2, trim)
        p.band(y - r - .4, 3.4, 1.4, trim)
    return d


def spear(L, tail, pal, handle=WOOD, trim=GOLD, kind="leaf", tassel=None, bl=11, w=4.6):
    def d(p):
        shaft(p, -tail, L - bl + 1.5, handle, 1.9, trim)
        y = L - bl
        if tassel:
            for x, l in [(-1.6, 5), (-.4, 6.2), (1, 5.4)]:
                p.line([(0, y), (x, y - l)], tassel[1 if x < 0 else 2], 1.2)
        if kind == "glaive":
            blade(p, y, L + 3, lambda t: w / 2 * (.75 + .5 * math.sin(t * 2.6)), pal, lambda t: -1.2 * math.sin(t * 2.4) + 2.6 * t * t, .4, None)
            p.poly([(1.2, y + 3), (4, y + 5.2), (1.4, y + 5.2)], pal[2])
        else:
            blade(p, y, L, lambda t: w / 2 * (.62 + .75 * math.sin(min(1, t * 1.7) * math.pi) * (1 - t * .4)), pal, tip=.75)
            if kind == "partisan":
                for s in (-1, 1):
                    p.poly([(s * .8, y + .3), (s * 4.6, y + 4.6), (s * 3.4, y + 1), (s * 1, y - 1)], pal[1 if s < 0 else 3])
        p.band(y, 3.2, 1.8, trim)
    return d


def staff(L, tail, handle, orb, kind="orb", trim=GOLD, r=2.8):
    def d(p):
        shaft(p, -tail, L - r, handle, 2.0, trim)
        y = L + r * .4
        if kind == "orb":
            for s in (-1, 1):
                p.line([(0, L - r - 1.5), (s * (r + 1), y - .5), (s * (r + .4), y + r + .6)], trim[1 if s < 0 else 3], 1.2)
            p.ball(0, y, r, orb)
        elif kind == "crystal":
            for x, h, w in [(-2.3, 6, 1.4), (2.3, 5.4, 1.4), (0, 10, 2.0)]:
                p.poly([(x - w, L - 1), (x - w * .9, L + h * .55), (x, L + h), (x + w * .9, L + h * .55), (x + w, L - 1)], orb[2])
                p.poly([(x - w, L - 1), (x - w * .9, L + h * .55), (x, L + h), (x, L - 1)], orb[1])
                p.line([(x - w * .55, L), (x - w * .5, L + h * .55)], orb[0], .6)
            p.band(L - 1.2, 5, 2, trim)
        elif kind == "moon":
            p.c.new_path(); p.c.arc(0, y + 1, 5, math.radians(118), math.radians(422)); p.c.set_line_width(2.1)
            p.c.set_source_rgba(*rgb(trim[2])); p.c.stroke()
            p.c.new_path(); p.c.arc(-.2, y + 1.2, 5, math.radians(118), math.radians(300)); p.c.set_line_width(1.1)
            p.c.set_source_rgba(*rgb(trim[0])); p.c.stroke()
            p.ball(0, y + 1.4, 2.1, orb)
        elif kind == "ring":
            for q, wd in [(trim[3], 2.3), (trim[1], 1.3)]:
                p.c.new_path(); p.c.arc(0, y + 1.4, 4.6, 0, math.tau); p.c.set_line_width(wd); p.c.set_source_rgba(*rgb(q)); p.c.stroke()
            p.ball(0, y + 1.4, 2.0, orb)
            for a in (30, 150, 270):
                p.ball(4.6 * math.cos(math.radians(a)), y + 1.4 + 4.6 * math.sin(math.radians(a)), 1.1, orb)
        elif kind == "knot":
            p.ball(0, L, r, handle)
            p.line([(0, L), (-2.4, L + 3)], handle[1], 1.2)
            p.disc(-3, L + 3.4, 1.1, "#6fae4a"); p.disc(1.8, L + 2.2, 1.0, "#4d8a3c")
    return d


def bow(h, depth, pal, trim=GOLD, kind="short", grip=LEATHER):
    """Bogen: Bauch zeigt nach links (Schussrichtung); die Sehne zeichnet der Shader (Spannen!)."""
    def d(p):
        pts = []
        for i in range(61):
            t = i / 30 - 1
            x = -depth * (1 - t * t)
            if kind != "short":
                x = -depth * (1 - abs(t) ** 2.4) + (1.6 if kind == "recurve" else 2.6) * math.sin(max(0, abs(t) - .7) / .3 * 1.5) * -1 + 0
            pts.append((x + depth, t * h))
        for w, c, o in [(2.6, pal[3], 0), (2.0, pal[2], -.15), (1.2, pal[1], -.35), (.5, pal[0], -.6)]:
            p.line([(x + o, y) for x, y in pts], c, w)
        for s in (-1, 1):
            p.ball(pts[0 if s < 0 else -1][0], s * h, 1.1, trim)
            p.band(s * h * .45, 2.8, 1.1, trim, pts[30 + s * 13][0])
        p.rod(0, -2.8, 2.8, 2.9, grip)
        for y in (-2.9, 2.9):
            p.band(y, 3.2, .9, trim)
    d.bow = [h, depth + (0 if kind == "short" else -1.6 if kind == "recurve" else -2.6)]
    return d


def crossbow(p):
    p.rod(0, -9, 15, 2.8, WOOD)
    pts = [(x, 13.5 - (x / 9) ** 2 * 4.5) for x in np.linspace(-9, 9, 30)]
    for w, c in [(2.6, IRON[3]), (1.8, IRON[2]), (.8, IRON[0])]:
        p.line(pts, c, w)
    p.line([(-9, 9), (0, 3.5), (9, 9)], "#e8e0cc", .6)
    p.rod(0, 3.5, 16, .9, PALE)
    p.poly([(-1.1, 15.5), (0, 18.6), (1.1, 15.5)], STEEL[1])
    p.band(13.4, 3.6, 2, GOLD)
    p.poly([(-1.4, -9), (1.4, -9), (2.2, -13), (-.6, -13)], WOOD[2])


def katar(L, pal, trim=GOLD, kind="blade", w=5.4):
    def d(p):
        for s in (-1, 1):
            p.rod(s * 2.9, -6, 4.2, 1.2, trim)
        p.rod(0, -1.1, 1.1, 5.6, LEATHER)
        if kind == "claw":
            for x, l in [(-3.2, L - 2), (0, L), (3.2, L - 2)]:
                blade(p, 4, 4 + l, 1.1, pal, lambda t, x=x: x - .8 * t * t * (1 if x <= 0 else -1), .6, ridge=False)
        elif kind == "fork":
            for s in (-1, 1):
                blade(p, 4, 4 + L * .72, 1.2, pal, lambda t, s=s: s * (3.4 + 1.0 * math.sin(t * 3)), .6, ridge=False)
            blade(p, 4, 4 + L, w * .36, pal, tip=.6)
        else:
            blade(p, 4, 4 + L, lambda t: w / 2 * (1 - .25 * t), pal, tip=.5, fuller=(.03, .6))
        p.band(4.2, 7.6, 2.0, trim)
    return d


def knuckle(pal, trim=GOLD, kind="ring", n=4):
    def d(p):
        p.rod(0, -3, -.8, 6.6, LEATHER)
        p.poly([(-4.4, -.6), (4.4, -.6), (4.6, 3), (-4.6, 3)], pal[2])
        p.poly([(-4.4, 1.2), (3.4, 1.2), (3.6, 3), (-4.6, 3)], pal[1])
        p.line([(-4, 2.6), (.4, 2.6)], pal[0], .5)
        for i in range(n):
            x = -3.6 + 7.2 * i / (n - 1)
            if kind == "claw":
                blade(p, 2.6, 10.5 - abs(i - 1.5), .95, pal, lambda t, x=x: x - 1.1 * t * t, .7, ridge=False)
            elif kind == "stud":
                p.poly([(x - 1, 2.8), (x, 6.2), (x + 1, 2.8)], pal[0 if i < 2 else 2])
            elif kind == "block":
                p.poly([(x - 1.1, 2.6), (x - 1.1, 5.4), (x + 1.1, 5.4), (x + 1.1, 2.6)], pal[1 if i < 2 else 2])
                p.line([(x - .8, 5), (x + .5, 5)], pal[0], .5)
            else:
                p.ball(x, 3.4, 1.35, pal)
        for s in (-1, 1):
            p.ball(s * 4.5, .8, 1.0, trim)
    return d


def book(pal, trim=GOLD, gem=RUNE, w=11, h=14):
    def d(p):
        x0, y0 = -w / 2, -2
        p.poly([(x0, y0), (x0 + w, y0), (x0 + w, y0 + h), (x0, y0 + h)], pal[3])
        p.poly([(x0 + w - 2, y0 + .8), (x0 + w - .5, y0 + .8), (x0 + w - .5, y0 + h - .8), (x0 + w - 2, y0 + h - .8)], BONE[1])
        for i in range(4):
            p.line([(x0 + w - 1.9, y0 + 2 + i * 3), (x0 + w - .6, y0 + 2 + i * 3)], BONE[3], .3)
        p.poly([(x0, y0 + .6), (x0 + w - 2, y0 + .6), (x0 + w - 2, y0 + h), (x0, y0 + h)], pal[2])
        p.poly([(x0 + .2, y0 + 4), (x0 + w - 4, y0 + h - .4), (x0 + .2, y0 + h - .4)], pal[1])
        p.rod(x0 + .9, y0 + .4, y0 + h, 1.9, pal)
        for yy in (y0 + 2.2, y0 + h - 2.2):
            p.band(yy, 2.2, 1.0, trim, x0 + 1)
        for x, y in [(x0 + w - 3.2, y0 + 1.8), (x0 + w - 3.2, y0 + h - 1.4)]:
            p.poly([(x - 1.2, y - 1.1), (x + 1.2, y - 1.1), (x + 1.2, y + 1.1), (x - 1.2, y + 1.1)], trim[1])
        cx, cy = x0 + w / 2 - .3, y0 + h / 2 + .3
        p.poly([(cx - 3, cy), (cx, cy + 3.4), (cx + 3, cy), (cx, cy - 3.4)], trim[2])
        p.ball(cx, cy, 1.9, gem)
    return d


def lute(pal, trim=GOLD, kind="lute"):
    def d(p):
        n = 26 if kind != "violin" else 20
        p.rod(0, 2, n, 1.9, DARKWOOD)
        c = p.c
        for k, (r, dy, col) in enumerate([(6.4, 0, pal[3]), (5.8, .25, pal[2]), (4.9, .7, pal[1])]):
            c.save(); c.translate(-k * .35, -5 + dy); c.scale(1, 1.18); c.new_path()
            c.arc(0, 0, r, 0, math.tau); c.set_source_rgba(*rgb(col)); c.fill(); c.restore()
            if kind == "violin":
                c.save(); c.translate(-k * .3, 2.5 + dy); c.new_path(); c.arc(0, 0, r * .74, 0, math.tau); c.set_source_rgba(*rgb(col)); c.fill(); c.restore()
        p.line([(-3.6, -2.6), (-4.2, -6)], pal[0], .8)
        p.disc(0, -2.6, 1.9, DARKWOOD[3])
        p.band(-9.2, 4.6, 1.1, trim)
        for x in (-.7, .1, .8):
            p.line([(x, -9), (x * .8, n - .5)], "#f4ecd2", .25)
        p.poly([(-1.4, n - .3), (1.4, n - .3), (2.2, n + 4), (-1.2, n + 4)], pal[2])
        for yy in (n + .8, n + 2.8):
            p.ball(-2, yy, .8, trim); p.ball(2.6, yy, .8, trim)
    return d


def harp(pal, trim=GOLD, string="#fdf6da"):
    def d(p):
        fr = [(4.6, -6), (5.2, 4), (5.0, 15), (1.5, 18.5), (-3, 17), (-6, 19.5)]
        for i, x in enumerate(np.linspace(-4.6, 3.4, 6)):
            p.line([(x, 17.4 + (1.2 if x > 0 else .3)), (x * .55 + 2.4, -5 + (4.4 - x) * .75)], string, .35)
        for w, c, o in [(3.0, pal[3], 0), (2.2, pal[2], -.2), (1.1, pal[1], -.6)]:
            p.line([(x + o, y) for x, y in fr], c, w)
            p.line([(-6 + o, 19), (-4.4 + o, 8), (4.4 + o, -6)], c, w * .9)
        p.ball(-6, 20, 1.6, trim); p.ball(4.8, -6.6, 1.5, trim); p.ball(5, 15.6, 1.2, trim)
    return d


def whip(L, pal, trim=GOLD, tip=None):
    """Peitsche: gerade gezeichnet, die Biegung macht der Shader aus dem Schwung."""
    def d(p):
        p.wrap(-6, 3, 2.3, LEATHER)
        p.ball(0, -6.6, 1.5, trim)
        p.band(3.2, 3.0, 1.3, trim)
        n = 40
        for i in range(n):
            t = i / n
            y = 4 + (L - 4) * t
            w = 1.9 * (1 - t * .62)
            p.line([(-w * .3, y), (w * .3, y + 1.0)], pal[1 if i % 2 else 2], w)
            p.line([(-w * .35, y + .3), (-w * .1, y + .6)], pal[0], w * .35)
        if tip:
            p.ball(0, L + .6, 1.4, tip)
    return d


W = {
    # Dolche
    "wp_knife": sword(12, 3.4, IRON, IRON, WOOD, 4.6, tip=.45, g=3.4, fuller=None),
    "wp_stiletto": sword(16, 2.3, STEEL, SILVER, DARKWOOD, 6.4, tip=.75, g=3.6, fuller=None),
    "wp_kris": sword(16, 3.3, STEEL, GOLD, DARKWOOD, 6, gem=RED, tip=.4, wavy=.95, g=3.6, fuller=None),
    "wp_moondagger": sword(16, 3.8, MOON, SILVER, NAVY, 6.4, gem=RUNE, tip=.55, curve=3.2, g=3.8, fuller=None),
    "wp_starshard": sword(17, 3.7, STAR, GOLD, NAVY, 6.8, gem=VIOLET, tip=.6, g=3.8, fuller=(.05, .55), groove="#8a6cc0"),
    "wp_zeniththorn": sword(19, 3.5, DAWN, GOLD, RED, 7.2, gem=ICE, tip=.8, wavy=.5, g=4, fuller=(.05, .5), groove="#b0503c"),
    # Schwerter
    "wp_shortsword": sword(21, 4.2, IRON, BRASS, LEATHER, 7.4, tip=.24, g=4.2),
    "wp_saber": sword(26, 4.0, STEEL, GOLD, NAVY, 6.8, tip=.42, curve=5.0, belly=.14, g=4.4, fuller=(.05, .55), droop=.6),
    "wp_broadsword": sword(27, 5.6, STEEL, SILVER, LEATHER, 10, tip=.2, g=4.8),
    "wp_runesword": sword(29, 5.0, RUNE, GOLD, NAVY, 10, gem=VIOLET, tip=.26, g=4.8, groove="#2f62d8", droop=.9),
    "wp_dawnblade": sword(30, 5.0, DAWN, GOLD, RED, 10.4, gem=ICE, tip=.3, g=4.8, groove="#c04a30", droop=-1.4),
    "wp_skyedge": sword(32, 4.8, SKY, SILVER, NAVY, 11, gem=GOLD, tip=.36, g=5, groove="#2f8fc0", droop=1.6, curve=1.2),
    # Zweihänder
    "wp_greatsword": sword(41, 6.4, STEEL, BRASS, LEATHER, 13, tip=.16, g=8, fuller=(.06, .8)),
    "wp_flamberge": sword(42, 5.6, FIRE, DARKSTEEL, RED, 13, gem=GOLD, tip=.24, wavy=1.3, g=8, fuller=None, droop=1.2),
    "wp_glacierbreaker": sword(43, 7.0, ICE, SILVER, NAVY, 13.5, gem=RUNE, tip=.22, g=8, groove="#3f86cc", droop=-1.2),
    "wp_sunfall": sword(44, 6.6, DAWN, GOLD, RED, 14, gem=FIRE, tip=.28, g=8, groove="#e0602c", droop=1.8),
    # Speere
    "wp_spear": spear(46, 17, STEEL, WOOD, IRON),
    "wp_glaive": spear(48, 17, STEEL, DARKWOOD, GOLD, "glaive", None, 14, 5.0),
    "wp_partisan": spear(50, 17, STEEL, RED, GOLD, "partisan", None, 14, 5.0),
    "wp_stormlance": spear(51, 17, STORM, DARKWOOD, SILVER, "leaf", TEAL, 15, 5.2),
    "wp_cometpike": spear(53, 17, STAR, NAVY, GOLD, "partisan", FIRE, 15, 5.0),
    # Keulen
    "wp_club": mace(21, 3.9, WOOD, WOOD, "club", IRON),
    "wp_mace": mace(24, 4.4, STEEL, WOOD, "flange", IRON),
    "wp_morningstar": mace(24, 3.9, DARKSTEEL, DARKWOOD, "spike", BRASS),
    "wp_bellmace": mace(25, 4.8, BRASS, NAVY, "bell", SILVER),
    "wp_starmaul": mace(25, 4.4, NIGHT, DARKWOOD, "maul", GOLD),
    # Äxte
    "wp_hatchet": axe(20, 9.5, IRON, WOOD, IRON, wd=6),
    "wp_battleaxe": axe(26, 13, STEEL, WOOD, BRASS, wd=7.5),
    "wp_doubleaxe": axe(31, 13, STEEL, DARKWOOD, GOLD, True, True, 7.6),
    "wp_basaltaxe": axe(31, 14, STONE, DARKWOOD, LAVA, True, False, 7.8),
    "wp_volcanocleaver": axe(32, 16, LAVA, DARKWOOD, GOLD, False, True, 9),
    # Stäbe
    "wp_rod": staff(28, 17, WOOD, STORM, "knot", IRON, 2.2),
    "wp_wand": staff(25, 9, DARKWOOD, RED, "orb", GOLD, 2.3),
    "wp_arcane": staff(38, 18, DARKWOOD, VIOLET, "orb", GOLD, 3.0),
    "wp_crystalstaff": staff(37, 18, NAVY, ICE, "crystal", SILVER),
    "wp_moonstaff": staff(37, 18, NAVY, RUNE, "moon", MOON),
    "wp_aeonstaff": staff(38, 18, DARKWOOD, FIRE, "ring", GOLD),
    # Bögen
    "wp_bow": bow(17, 5.4, WOOD, IRON),
    "wp_compbow": bow(18, 5.8, DARKWOOD, BONE, "recurve"),
    "wp_longbow": bow(24, 5.6, PALE, BRASS),
    "wp_warbow": bow(23, 6.4, RED, GOLD, "war"),
    "wp_mistbow": bow(23, 6.2, TEAL, SILVER, "recurve"),
    "wp_polarbow": bow(24, 6.4, ICE, GOLD, "war", NAVY),
    "wp_crossbow": crossbow,
    # Katare
    "wp_jur": katar(15, STEEL),
    "wp_clawkatar": katar(16, DARKSTEEL, BRASS, "claw"),
    "wp_stormkatar": katar(17, STORM, DARKSTEEL, "fork"),
    "wp_twilightclaw": katar(17, NIGHT, SILVER, "claw"),
    "wp_nighthawk": katar(18, VIOLET, GOLD, "fork"),
    # Schlagringe
    "wp_waghnak": knuckle(IRON, BRASS, "claw"),
    "wp_knuckle": knuckle(IRON, IRON),
    "wp_studded": knuckle(DARKSTEEL, IRON, "stud"),
    "wp_claw": knuckle(FIRE, GOLD, "claw"),
    "wp_anvilfist": knuckle(DARKSTEEL, BRASS, "block"),
    "wp_titangrip": knuckle(GOLD, RED, "claw"),
    # Bücher
    "wp_book": book(RED),
    "wp_tome": book(NAVY, SILVER, GOLD),
    "wp_grimoire": book(VIOLET, GOLD, STORM),
    "wp_staratlas": book(NIGHT, GOLD, STAR, 12, 15),
    "wp_tidecodex": book(TEAL, SILVER, ICE, 12, 15),
    # Instrumente
    "wp_violin": lute(BRASS, GOLD, "violin"),
    "wp_lute": lute(WOOD),
    "wp_harp": harp(GOLD),
    "wp_windharp": harp(TEAL, SILVER),
    "wp_spherelute": lute(NIGHT, SILVER),
    # Peitschen
    "wp_rope": whip(34, PALE, IRON),
    "wp_lariat": whip(38, LEATHER, BRASS),
    "wp_wire": whip(40, STEEL, IRON, IRON),
    "wp_silvercord": whip(42, SILVER, GOLD, RUNE),
    "wp_comettail": whip(44, FIRE, GOLD, STAR),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        os.remove(os.path.join(OUT, f)) if f.endswith(".png") and f[:-4] not in W else None
    meta, tiles = {}, []
    for name, fn in W.items():
        p = Pen()
        fn(p)
        a = np.ndarray((p.s.get_height(), p.s.get_width(), 4), np.uint8, bytes(p.s.get_data()))[..., [2, 1, 0, 3]].copy()
        al = a[..., 3:4].astype(float)
        a[..., :3] = np.where(al > 0, np.minimum(255, a[..., :3] * 255.0 / np.maximum(al, 1)), 0)
        ys, xs = np.nonzero(a[..., 3])
        m = RES
        y0, y1, x0, x1 = max(0, ys.min() - m), min(a.shape[0], ys.max() + m), max(0, xs.min() - m), min(a.shape[1], xs.max() + m)
        c = a[y0:y1, x0:x1]
        Image.fromarray(c).save(os.path.join(OUT, name + ".png"))
        piv = [Pen.W / 2 * RES - x0, Pen.UP * RES - y0]
        meta[name] = {"piv": [float(v) for v in piv], "tip": round(float(Pen.UP * RES - ys.min()) / RES, 1), "tail": round(float(ys.max() - Pen.UP * RES) / RES, 1), "half": round(float(max(piv[0], c.shape[1] - piv[0])) / RES, 1)}
        top = c[:max(8, int(c.shape[0] * .35))]
        col = top[top[..., 3] > 200][:, :3].astype(float)
        hi = col[col.sum(1) >= np.percentile(col.sum(1), 60)].mean(0) if len(col) else np.array([255, 255, 255])
        meta[name]["trail"] = "%02x%02x%02x" % tuple(int(255 - (255 - v) * .6) for v in hi)
        if hasattr(fn, "bow"):
            meta[name]["bow"] = fn.bow
        tiles.append((name, c))
    json.dump({"res": RES, "items": meta}, open(os.path.join(OUT, "weapons.json"), "w"), indent=0)
    print(len(meta), "Waffen")
    if len(sys.argv) > 1:
        k = 16
        o = Image.new("RGB", (k * 116, 5 * 300), (98, 128, 96))
        for i, (n, c) in enumerate(tiles):
            im = Image.fromarray(c); im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
            o.paste(im, ((i % k) * 116 + (116 - im.width) // 2, (i // k) * 300 + 290 - im.height), im)
        o.save(sys.argv[1])


main()
