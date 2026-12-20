#!/usr/bin/env python3
"""Skill-Icons (32x32 Pixelart) im Stil der Ragnarok-Skillfenster: Motiv je Skill auf
farbigem Grund, dunkle Kontur, Lichtkante. Ausgabe: assets/icons/skills/<id>.png"""
import math, os, re
import numpy as np
from PIL import Image, ImageDraw

OUT = "assets/icons/skills"
S = 32
OL = (30, 22, 30, 255)


def shade(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c[:3]) + (255,)


class Icon:
    def __init__(s, bg):
        s.im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        s.fg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        s.d = ImageDraw.Draw(s.fg)
        # Hintergrund: abgerundetes Feld mit Verlauf
        bgd = ImageDraw.Draw(s.im)
        for y in range(S):
            k = 1.15 - 0.45 * y / S
            bgd.line([(1, y), (S - 2, y)], fill=shade(bg, k))
        a = np.array(s.im)
        for (x, y) in [(1, 0), (0, 1), (S - 2, 0), (S - 1, 1), (1, S - 1), (0, S - 2), (S - 2, S - 1), (S - 1, S - 2), (0, 0), (S - 1, 0), (0, S - 1), (S - 1, S - 1)]:
            a[y, x] = 0
        s.im = Image.fromarray(a)
        ImageDraw.Draw(s.im).rectangle([0, 0, S - 1, S - 1], outline=shade(bg, 0.45))
        ImageDraw.Draw(s.im).line([(2, 1), (S - 3, 1)], fill=shade(bg, 1.45))

    def poly(s, pts, c, light=True):
        s.d.polygon(pts, fill=c[:3] + (255,))
        if light and len(pts) > 2:
            s.d.line([pts[0], pts[1]], fill=shade(c, 1.35), width=1)

    def ell(s, box, c, hi=True):
        s.d.ellipse(box, fill=c[:3] + (255,))
        if hi:
            x0, y0, x1, y1 = box
            s.d.ellipse([x0 + (x1 - x0) * 0.2, y0 + (y1 - y0) * 0.15, x0 + (x1 - x0) * 0.45, y0 + (y1 - y0) * 0.4], fill=shade(c, 1.4))

    def line(s, pts, c, w=2):
        s.d.line(pts, fill=c[:3] + (255,), width=w)

    def save(s, path):
        a = np.array(s.fg)
        m = a[..., 3] > 0
        o = np.zeros_like(m)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            o |= np.roll(np.roll(m, dy, 0), dx, 1)
        o &= ~m
        a[o] = OL
        s.im.alpha_composite(Image.fromarray(a))
        s.im.save(path)


STEEL = (200, 208, 222)
GOLD = (240, 196, 80)
WOOD = (150, 100, 60)


def sword(i, ang=-45, col=STEEL, big=False):
    L = 22 if big else 18
    c, sn = math.cos(math.radians(ang)), math.sin(math.radians(ang))
    cx, cy = 16 + 3, 16 + 3
    tip = (cx + c * L * 0.65, cy + sn * L * 0.65)
    base = (cx - c * L * 0.2, cy - sn * L * 0.2)
    w = 2.6 if big else 2
    px, py = -sn * w, c * w
    i.poly([(base[0] + px, base[1] + py), (tip[0], tip[1]), (base[0] - px, base[1] - py)], col)
    i.line([(base[0] + px * 2.4, base[1] + py * 2.4), (base[0] - px * 2.4, base[1] - py * 2.4)], GOLD, 3)
    i.line([base, (base[0] - c * 6, base[1] - sn * 6)], WOOD, 3)


def flame(i, cx=16, cy=17, k=1.0, cols=((200, 50, 30), (250, 140, 40), (255, 230, 120))):
    for n, c in enumerate(cols):
        r = (10 - n * 3) * k
        i.poly([(cx - r, cy + r * 0.6), (cx - r * 0.5, cy - r * 0.6), (cx - r * 0.1, cy - r * 1.5), (cx + r * 0.4, cy - r * 0.5), (cx + r, cy + r * 0.6), (cx, cy + r)], c, False)


def bolt_arrow(i, col):
    i.poly([(5, 25), (20, 10), (23, 13), (8, 28)], col)
    i.poly([(20, 6), (27, 5), (26, 12)], shade(col, 1.2))


def ice(i):
    for a in range(3):
        ang = a * math.pi / 3
        c, s_ = math.cos(ang), math.sin(ang)
        i.line([(16 - c * 11, 16 - s_ * 11), (16 + c * 11, 16 + s_ * 11)], (200, 240, 255), 3)
    i.ell([12, 12, 20, 20], (150, 210, 255))


def lightning(i, col=(255, 240, 120)):
    i.poly([(18, 3), (8, 17), (15, 17), (11, 29), (24, 13), (17, 13), (21, 3)], col)


def ghost(i, col=(200, 180, 255)):
    i.ell([8, 5, 24, 21], col)
    i.poly([(8, 13), (24, 13), (24, 27), (20, 24), (16, 28), (12, 24), (8, 27)], col, False)
    i.ell([11, 10, 14, 14], (40, 30, 60), False)
    i.ell([18, 10, 21, 14], (40, 30, 60), False)


def cross(i, col=(110, 220, 120)):
    i.poly([(13, 5), (19, 5), (19, 13), (27, 13), (27, 19), (19, 19), (19, 27), (13, 27), (13, 19), (5, 19), (5, 13), (13, 13)], col)


def shield(i, col=(120, 160, 230)):
    i.poly([(6, 6), (26, 6), (25, 18), (16, 28), (7, 18)], col)
    i.poly([(13, 10), (19, 10), (19, 21), (16, 24), (13, 21)], GOLD, False)


def heart(i, col=(240, 80, 100)):
    i.ell([5, 7, 17, 19], col)
    i.ell([15, 7, 27, 19], col)
    i.poly([(6, 15), (26, 15), (16, 27)], col, False)


def eye(i, col=(120, 200, 120)):
    i.poly([(3, 16), (16, 7), (29, 16), (16, 25)], (245, 245, 240), False)
    i.ell([10, 10, 22, 22], col)
    i.ell([13, 13, 19, 19], (20, 20, 30), False)


def arrow_up(i, col=(250, 220, 90)):
    i.poly([(16, 4), (27, 15), (20, 15), (20, 28), (12, 28), (12, 15), (5, 15)], col)


def arrows(i, n=2):
    for k in range(n):
        o = k * 5 - (n - 1) * 2.5
        i.line([(6 + o, 26 - o), (24 + o, 8 - o)], WOOD, 2)
        i.poly([(24 + o, 4 - o), (28 + o, 8 - o), (21 + o, 11 - o)], STEEL)
        i.poly([(5 + o, 24 - o), (9 + o, 28 - o), (4 + o, 29 - o)], (230, 80, 60), False)


def rain(i):
    for (x, y) in [(6, 6), (14, 4), (22, 7), (9, 15), (18, 14), (26, 16)]:
        i.line([(x, y), (x + 3, y + 9)], WOOD, 2)
        i.poly([(x + 2, y + 9), (x + 6, y + 10), (x + 3, y + 13)], STEEL, False)


def coin(i):
    i.ell([5, 5, 27, 27], GOLD)
    i.ell([10, 10, 22, 22], shade(GOLD, 0.8), False)
    i.line([(16, 11), (16, 21)], shade(GOLD, 1.3), 2)


def bag(i):
    i.ell([6, 10, 26, 28], (170, 120, 70))
    i.poly([(11, 6), (21, 6), (19, 12), (13, 12)], (140, 96, 56))
    i.line([(12, 12), (20, 12)], GOLD, 2)


def cart(i):
    i.poly([(4, 12), (24, 12), (22, 22), (6, 22)], (170, 120, 70))
    i.line([(24, 13), (30, 8)], (120, 84, 50), 2)
    i.ell([7, 19, 15, 27], (90, 70, 50))
    i.ell([15, 19, 23, 27], (90, 70, 50))
    i.ell([8, 6, 16, 14], (220, 200, 150))
    i.ell([14, 7, 21, 13], (200, 170, 110))


def stall(i):
    i.poly([(3, 12), (16, 4), (29, 12)], (220, 80, 70))
    i.poly([(5, 12), (27, 12), (27, 26), (5, 26)], (170, 120, 70))
    i.ell([10, 15, 20, 25], GOLD)
    i.line([(15, 17), (15, 23)], (250, 240, 180), 2)


def hand(i):
    i.poly([(9, 28), (8, 15), (10, 8), (13, 8), (13, 15), (15, 5), (18, 5), (18, 15), (20, 7), (23, 7), (23, 17), (26, 13), (28, 15), (22, 28)], (240, 196, 160))


def drop(i, col):
    i.poly([(16, 4), (25, 18), (22, 25), (16, 28), (10, 25), (7, 18)], col)


def star(i, col=(250, 220, 90)):
    pts = []
    for k in range(10):
        r = 12 if k % 2 == 0 else 5
        a = -math.pi / 2 + k * math.pi / 5
        pts.append((16 + math.cos(a) * r, 16 + math.sin(a) * r))
    i.poly(pts, col)


def wing(i, col=(250, 250, 240)):
    i.poly([(16, 16), (4, 6), (6, 12), (3, 14), (7, 18), (5, 22), (16, 20)], col)
    i.poly([(16, 16), (28, 6), (26, 12), (29, 14), (25, 18), (27, 22), (16, 20)], shade(col, 0.9))


def boot(i):
    i.poly([(10, 4), (18, 4), (18, 20), (27, 22), (27, 28), (8, 28)], (160, 110, 70))
    wing(i)


def hawk(i):
    i.poly([(4, 14), (16, 8), (28, 14), (22, 16), (16, 22), (10, 16)], (170, 120, 70))
    i.ell([13, 6, 19, 12], (230, 220, 200))
    i.poly([(16, 10), (19, 11), (16, 13)], GOLD, False)


def paw(i):
    i.ell([9, 14, 23, 26], (170, 130, 90))
    for (x, y) in [(7, 8), (13, 5), (19, 5), (25, 8)]:
        i.ell([x - 3, y - 3, x + 3, y + 4], (170, 130, 90), False)


def trap(i):
    i.ell([5, 12, 27, 24], (120, 120, 130))
    for x in range(7, 26, 4):
        i.poly([(x, 16), (x + 2, 8), (x + 4, 16)], STEEL, False)
    flame(i, 16, 20, 0.5)


def hammer(i):
    i.line([(8, 27), (20, 12)], WOOD, 3)
    i.poly([(14, 4), (26, 10), (22, 18), (10, 12)], STEEL)


def spear(i):
    i.line([(5, 28), (24, 9)], WOOD, 3)
    i.poly([(22, 4), (29, 3), (28, 10), (24, 12), (20, 8)], STEEL)


def katar(i):
    i.poly([(16, 2), (21, 16), (11, 16)], STEEL)
    i.line([(9, 17), (23, 17)], GOLD, 3)
    i.line([(11, 18), (11, 28)], GOLD, 2)
    i.line([(21, 18), (21, 28)], GOLD, 2)


def wave(i, col):
    for k in range(3):
        y = 9 + k * 7
        pts = [(4 + x, y + math.sin(x / 3.5 + k) * 3) for x in range(0, 25, 2)]
        i.line(pts, shade(col, 1 + 0.1 * k), 3)


def ring(i, col):
    i.d.ellipse([4, 4, 28, 28], outline=col[:3] + (255,), width=4)
    flame(i, 16, 18, 0.55)


def book(i, col=(120, 90, 200)):
    i.poly([(6, 6), (16, 9), (16, 28), (6, 25)], col)
    i.poly([(16, 9), (26, 6), (26, 25), (16, 28)], shade(col, 0.85))
    i.line([(16, 9), (16, 28)], GOLD, 1)


def skull(i, col=(200, 230, 160)):
    i.ell([7, 4, 25, 22], col)
    i.poly([(11, 18), (21, 18), (20, 27), (12, 27)], col, False)
    i.ell([10, 10, 15, 15], (30, 40, 20), False)
    i.ell([17, 10, 22, 15], (30, 40, 20), False)


def rocks(i):
    for (x, y) in [(5, 22), (13, 14), (21, 20)]:
        i.poly([(x, y + 6), (x + 3, y - 6), (x + 6, y + 6)], (170, 140, 100))


def meteor(i):
    i.line([(4, 4), (18, 18)], (250, 170, 70), 4)
    i.ell([14, 14, 28, 28], (200, 90, 50))


def sun(i, col=(255, 240, 160)):
    for k in range(8):
        a = k * math.pi / 4
        i.line([(16 + math.cos(a) * 8, 16 + math.sin(a) * 8), (16 + math.cos(a) * 14, 16 + math.sin(a) * 14)], col, 2)
    i.ell([9, 9, 23, 23], col)


def fist(i):
    i.ell([7, 9, 25, 27], (240, 196, 160))
    for x in (9, 14, 19):
        i.line([(x, 12), (x + 3, 12)], (190, 140, 110), 1)
    i.poly([(20, 4), (28, 4), (26, 10)], (250, 220, 90))


BG = {"passive": (90, 96, 120), "melee": (150, 70, 52), "ranged": (110, 120, 60), "aoe_target": (140, 80, 50), "aoe_self": (150, 70, 52),
      "bolt": (70, 80, 140), "magic": (70, 80, 140), "magic_aoe": (80, 60, 130), "heal": (50, 120, 80), "buff": (150, 120, 50), "special": (100, 70, 130), "craft": (120, 90, 60)}
ELEM = {1: (60, 110, 170), 2: (130, 100, 60), 3: (160, 60, 40), 4: (140, 120, 40), 6: (170, 150, 90), 7: (60, 40, 80), 8: (90, 70, 140)}

MOTIF = {
    "lk_berserk": lambda i: (flame(i, 16, 17, 1.1, ((150, 20, 20), (230, 60, 40), (255, 180, 120))), sword(i, -45)),
    "lk_spiral": lambda i: (wave(i, (230, 230, 255)), spear(i)), "lk_parry": lambda i: (sword(i, -45, STEEL, True), shield(i, (200, 200, 230))),
    "lk_concentrate": lambda i: (spear(i), star(i)),
    "hw_mystic": lambda i: (book(i, (160, 60, 200)), star(i, (230, 180, 255))), "hw_gravity": lambda i: (ring(i, (90, 70, 150)), ring(i, (160, 140, 220))),
    "hw_vulcan": lambda i: (ghost(i), flame(i, 22, 10, 0.5, ((90, 60, 160), (160, 120, 230), (230, 210, 255)))), "hw_soul": lambda i: (drop(i, (140, 110, 230)),),
    "sn_falcon": lambda i: (hawk(i), star(i, (255, 250, 200))), "sn_sight": lambda i: (eye(i, (120, 220, 255)),),
    "sn_windwalk": lambda i: (boot(i), wave(i, (200, 240, 220))), "sn_sharpshoot": lambda i: (arrows(i, 1), star(i, (255, 230, 150))),
    "hp_assumptio": lambda i: (shield(i, (250, 240, 200)), wing(i)), "hp_meditatio": lambda i: (book(i, (230, 220, 160)), drop(i, (140, 190, 255))),
    "hp_judex": lambda i: (cross(i, (255, 250, 210)), sun(i)), "hp_basilica": lambda i: (ring(i, (250, 230, 150)), cross(i, (255, 255, 230))),
    "ax_edp": lambda i: (katar(i), drop(i, (120, 230, 80))), "ax_meteor": lambda i: (meteor(i), katar(i)),
    "ax_soulbreaker": lambda i: (ghost(i, (230, 120, 140)), katar(i)), "ax_advkatar": lambda i: (katar(i), arrow_up(i, (230, 90, 90))),
    "ws_cartboost": lambda i: (cart(i), arrow_up(i)), "ws_meltdown": lambda i: (hammer(i), flame(i, 22, 10, 0.55)),
    "ws_cartterm": lambda i: (cart(i), star(i, (255, 200, 90))), "ws_masterforge": lambda i: (hammer(i), star(i, (255, 255, 220))),
    "sw_endure": lambda i: (shield(i, (200, 170, 120)),), "sw_hpup": lambda i: (heart(i), arrow_up(i, (120, 230, 120))),
    "sw_provoke": lambda i: (fist(i), flame(i, 22, 9, 0.45)),
    "mg_thunder": lambda i: (rain(i), lightning(i)), "mg_firewall": lambda i: (flame(i, 9, 18, 0.6), flame(i, 16, 16, 0.7), flame(i, 23, 18, 0.6)),
    "ar_improve": lambda i: (arrows(i, 2),), "ar_aim": lambda i: (eye(i, (230, 200, 90)),), "ar_repel": lambda i: (arrows(i, 1), wave(i, (230, 230, 250))),
    "ac_increase": lambda i: (book(i, (120, 160, 230)), drop(i, (120, 170, 255))), "ac_angelus": lambda i: (shield(i, (240, 240, 250)), wing(i)),
    "ac_signum": lambda i: (ring(i, (250, 240, 170)), cross(i, (255, 250, 220))),
    "th_mastery": lambda i: sword(i, -45, (210, 220, 235)), "th_sand": lambda i: rocks(i), "th_vital": lambda i: (heart(i, (200, 120, 200)), shield(i, (120, 120, 160))),
    "th_crit": lambda i: (eye(i, (220, 80, 80)),),
    "kn_brandish": lambda i: (spear(i), ring(i, (230, 230, 250))), "kn_counter": lambda i: (shield(i), sword(i, 45)), "kn_riding": lambda i: (hawk(i), boot(i)) if False else hawk(i),
    "kn_cavalier": lambda i: (boot(i), hawk(i)), "kn_aura": lambda i: (sun(i, (200, 230, 255)), sword(i, -45, (230, 240, 255))),
    "wz_frostnova": lambda i: (ring(i, (160, 220, 255)), ice(i)), "wz_firepillar": lambda i: (flame(i, 16, 16, 1.2),),
    "wz_earthspike": lambda i: (rocks(i), arrow_up(i, (200, 170, 120))), "wz_sightrasher": lambda i: (ring(i, (250, 120, 40)), flame(i, 16, 17, 0.5)),
    "wz_amp": lambda i: (book(i), star(i, (200, 160, 255))),
    "hu_blitz": lambda i: (hawk(i), lightning(i, (230, 240, 255))), "hu_steelcrow": lambda i: (hawk(i), sword(i, -45)),
    "hu_landmine": lambda i: (trap(i), rocks(i)), "hu_ankle": lambda i: trap(i),
    "pr_mace": lambda i: hammer(i), "pr_aspersio": lambda i: (drop(i, (180, 220, 255)), cross(i, (250, 250, 230))),
    "pr_turnundead": lambda i: (skull(i), sun(i, (255, 250, 200))), "pr_gloria": lambda i: (star(i, (255, 230, 140)), wing(i)),
    "as_enchant": lambda i: (katar(i), drop(i, (140, 220, 90))), "as_crit": lambda i: (katar(i), eye(i, (230, 80, 80))),
    "as_sonicacc": lambda i: (wave(i, (210, 210, 240)), arrow_up(i)), "as_cloak": lambda i: (ghost(i, (120, 110, 160)),),
    "bs_skin": lambda i: (shield(i, (200, 120, 80)),), "bs_maxpower": lambda i: (hammer(i), star(i, (255, 120, 60))),
    "bs_perfect": lambda i: (sword(i, -45, (255, 230, 150)), star(i)), "bs_greed": lambda i: (hand(i), coin(i)) if False else (bag(i), hand(i)),
    "bs_hilt": lambda i: (sword(i, -45, (230, 200, 130), True),),
    "nv_basic": lambda i: star(i), "nv_firstaid": lambda i: cross(i, (240, 240, 240)),
    "sw_mastery": lambda i: sword(i), "sw_2hmastery": lambda i: sword(i, -45, STEEL, True), "sw_regen": lambda i: heart(i),
    "sw_bash": lambda i: (sword(i, -60), star(i, (255, 230, 120))), "sw_flame": lambda i: ring(i, (250, 140, 40)),
    "mg_firebolt": lambda i: (bolt_arrow(i, (250, 120, 40)), flame(i, 22, 10, 0.5)), "mg_coldbolt": lambda i: (bolt_arrow(i, (150, 210, 255)), ice(i)),
    "mg_lightning": lambda i: lightning(i), "mg_soul": lambda i: ghost(i), "mg_frostdiver": lambda i: ice(i),
    "mg_napalm": lambda i: wave(i, (190, 160, 255)), "mg_spregen": lambda i: drop(i, (100, 160, 255)),
    "ar_owl": lambda i: eye(i, (120, 200, 120)), "ar_vulture": lambda i: eye(i, (230, 180, 80)), "ar_double": lambda i: arrows(i, 2),
    "ar_shower": lambda i: rain(i), "ar_concentrate": lambda i: (eye(i, (240, 120, 80)), arrow_up(i, (255, 230, 120))),
    "ac_heal": lambda i: cross(i), "ac_divprot": lambda i: shield(i), "ac_demonbane": lambda i: (sun(i), cross(i, (250, 250, 230))),
    "ac_blessing": lambda i: wing(i), "ac_agiup": lambda i: boot(i),
    "th_double": lambda i: (sword(i, -30), sword(i, -70)), "th_flee": lambda i: boot(i), "th_steal": lambda i: (bag(i), hand(i)) if False else hand(i),
    "th_envenom": lambda i: (sword(i, -45, (150, 220, 110)), drop(i, (120, 200, 80))) if False else (drop(i, (120, 200, 80)), sword(i, -45, (170, 230, 140))),
    "mc_enlarge": lambda i: bag(i), "mc_discount": lambda i: coin(i), "mc_overcharge": lambda i: (coin(i), arrow_up(i, (120, 230, 120))),
    "mc_mammonite": lambda i: (coin(i), sword(i, -50)), "mc_shout": lambda i: fist(i),
    "mc_pushcart": lambda i: cart(i), "mc_vending": lambda i: stall(i),
    "kn_spear": lambda i: spear(i), "kn_pierce": lambda i: (spear(i), star(i, (255, 230, 120))), "kn_bowling": lambda i: (sword(i, -10, STEEL, True), wave(i, (230, 230, 240))),
    "kn_quicken": lambda i: (sword(i, -45), arrow_up(i)),
    "wz_jupiter": lambda i: (sun(i, (200, 220, 255)), lightning(i)), "wz_heaven": lambda i: rocks(i), "wz_storm": lambda i: (ice(i), wave(i, (200, 240, 255))),
    "wz_meteor": lambda i: meteor(i), "hu_falcon": lambda i: hawk(i), "hu_beast": lambda i: paw(i), "hu_sharp": lambda i: arrows(i, 1), "hu_trap": lambda i: trap(i),
    "pr_holylight": lambda i: sun(i), "pr_kyrie": lambda i: (shield(i, (230, 230, 250)),), "pr_impositio": lambda i: (sword(i, -45, (250, 240, 200)), wing(i)),
    "pr_sanctuary": lambda i: (cross(i, (250, 250, 230)), ring(i, (250, 240, 160))) if False else (sun(i, (250, 250, 200)), cross(i, (120, 230, 140))),
    "pr_magnus": lambda i: (cross(i, (255, 255, 230)), sun(i)) if False else (sun(i), cross(i, (255, 250, 220))),
    "as_katar": lambda i: katar(i), "as_sonic": lambda i: (katar(i), wave(i, (230, 230, 250))) if False else (wave(i, (210, 210, 240)), katar(i)),
    "as_grimtooth": lambda i: (katar(i), rocks(i)) if False else (rocks(i), katar(i)), "as_venom": lambda i: skull(i),
    "bs_weaponry": lambda i: (book(i), hammer(i)) if False else hammer(i), "bs_hammer": lambda i: (hammer(i), star(i)) if False else (star(i, (255, 220, 120)), hammer(i)),
    "bs_adrenaline": lambda i: (heart(i, (240, 120, 60)), arrow_up(i)) if False else (heart(i, (240, 120, 60)),), "bs_overthrust": lambda i: (hammer(i), arrow_up(i, (255, 150, 80))),
    # Neue Berufe
    "cr_faith": lambda i: (cross(i, (250, 240, 210)), heart(i, (240, 200, 120))), "cr_spear": lambda i: spear(i),
    "cr_guard": lambda i: (shield(i, (230, 230, 245)), cross(i, (220, 60, 60))), "cr_smite": lambda i: (shield(i, (210, 210, 230)), star(i)),
    "cr_boomerang": lambda i: (wave(i, (230, 230, 250)), shield(i, (210, 210, 230))), "cr_holycross": lambda i: (cross(i, (255, 250, 220)), sword(i, -45)),
    "cr_grandcross": lambda i: (sun(i, (255, 240, 170)), cross(i, (255, 255, 235))), "cr_defender": lambda i: (shield(i, (180, 190, 230)), arrows(i, 1)),
    "pa_gloria": lambda i: (spear(i), sun(i, (255, 250, 210))), "pa_pressure": lambda i: (cross(i, (255, 230, 160)), arrow_up(i, (255, 200, 90))),
    "pa_martyr": lambda i: (heart(i, (220, 60, 70)), sword(i, -45)), "pa_shieldchain": lambda i: (shield(i), star(i, (255, 230, 150))),
    "sa_study": lambda i: book(i, (90, 140, 110)), "sa_fireendow": lambda i: (sword(i, -45), flame(i, 22, 10, 0.55)),
    "sa_waterendow": lambda i: (sword(i, -45), drop(i, (120, 190, 255))), "sa_windendow": lambda i: (sword(i, -45), wave(i, (200, 250, 200))),
    "sa_earthendow": lambda i: (sword(i, -45), rocks(i)), "sa_spike": lambda i: (rocks(i), arrow_up(i, (200, 170, 120))), "sa_quake": lambda i: (rocks(i), wave(i, (210, 180, 130))),
    "pf_doublecast": lambda i: (bolt_arrow(i, (250, 120, 40)), bolt_arrow(i, (150, 210, 255))), "pf_mindbreaker": lambda i: (book(i, (150, 70, 160)), star(i, (240, 120, 200))),
    "pf_memorize": lambda i: (book(i, (230, 210, 150)), eye(i, (180, 160, 255))), "pf_soulburn": lambda i: (ghost(i, (230, 140, 230)), flame(i, 22, 10, 0.5)),
    "ba_lesson": lambda i: (book(i, (60, 130, 140)), star(i)), "ba_strike": lambda i: (wave(i, (230, 230, 160)), arrows(i, 1)),
    "ba_whistle": lambda i: (wave(i, (200, 240, 255)),), "ba_sunset": lambda i: (sun(i, (255, 160, 90)), arrow_up(i)), "ba_bragi": lambda i: (book(i, (200, 170, 90)), wave(i, (240, 230, 190))),
    "ba_apple": lambda i: (heart(i, (220, 60, 50)), star(i, (200, 255, 160))), "ba_frostjoke": lambda i: (ice(i), star(i, (255, 255, 200))), "ba_dissonance": lambda i: (wave(i, (230, 120, 160)),),
    "da_lesson": lambda i: (book(i, (220, 100, 140)), star(i)), "da_sling": lambda i: (wave(i, (230, 200, 160)), arrows(i, 1)), "da_humming": lambda i: (wave(i, (250, 210, 230)),),
    "da_fortune": lambda i: (heart(i, (250, 120, 170)), star(i)), "da_service": lambda i: (heart(i, (160, 180, 255)), drop(i, (120, 170, 255))),
    "da_scream": lambda i: (wave(i, (255, 230, 120)), star(i, (255, 120, 80))), "da_dontforget": lambda i: (heart(i, (180, 120, 220)), boot(i)),
    "cl_vulcan": lambda i: (arrows(i, 2), rain(i)), "cl_tarot": lambda i: (book(i, (180, 60, 90)), star(i, (255, 220, 120))),
    "cl_reverb": lambda i: (ring(i, (230, 200, 255)), wave(i, (230, 200, 255))), "cl_moonlit": lambda i: (sun(i, (220, 230, 255)), star(i, (230, 240, 255))),
    "gy_vulcan": lambda i: (arrows(i, 2), rain(i)), "gy_tarot": lambda i: (book(i, (120, 60, 160)), star(i, (255, 220, 120))),
    "gy_wink": lambda i: (eye(i, (250, 130, 180)), star(i, (255, 240, 200))), "gy_lovesong": lambda i: (heart(i, (250, 90, 140)), wave(i, (255, 200, 220))),
    "mo_ironfist": lambda i: fist(i), "mo_spirits": lambda i: (sun(i, (170, 220, 255)),), "mo_dodge": lambda i: (boot(i), wave(i, (230, 230, 250))),
    "mo_triple": lambda i: (fist(i), star(i, (255, 220, 120))), "mo_occult": lambda i: (fist(i), arrow_up(i, (200, 230, 255))), "mo_finger": lambda i: (sun(i, (170, 220, 255)), arrows(i, 1)),
    "mo_steel": lambda i: (shield(i, (170, 180, 200)), fist(i)), "mo_asura": lambda i: (fist(i), flame(i, 16, 17, 1.0, ((120, 30, 160), (200, 80, 220), (250, 200, 255)))),
    "ch_zen": lambda i: (sun(i, (190, 230, 255)), star(i, (255, 255, 230))), "ch_palm": lambda i: (hand(i), wave(i, (220, 230, 255))),
    "ch_tiger": lambda i: (fist(i), flame(i, 22, 10, 0.6)), "ch_chain": lambda i: (fist(i), arrows(i, 2)),
    "rg_sword": lambda i: (sword(i, -45, (200, 210, 230)),), "rg_backstab": lambda i: (katar(i), eye(i, (220, 80, 80))), "rg_snatcher": lambda i: (hand(i), coin(i)),
    "rg_stripw": lambda i: (sword(i, -45), hand(i)), "rg_stripa": lambda i: (shield(i, (180, 170, 150)), hand(i)), "rg_raid": lambda i: (ghost(i, (130, 120, 150)), katar(i)),
    "rg_intimidate": lambda i: (skull(i, (220, 200, 200)),),
    "st_chase": lambda i: (ghost(i, (110, 100, 150)), boot(i)), "st_fullstrip": lambda i: (hand(i), star(i, (255, 220, 150))), "st_reject": lambda i: (shield(i, (150, 150, 180)), sword(i, 45)),
    "st_shadowstab": lambda i: (ghost(i, (90, 80, 120)), katar(i)),
    "al_axe": lambda i: hammer(i), "al_learning": lambda i: (book(i, (200, 230, 200)), drop(i, (220, 80, 80))), "al_pharmacy": lambda i: (drop(i, (120, 220, 120)), star(i)),
    "al_acid": lambda i: (drop(i, (150, 230, 90)), skull(i, (200, 240, 160))), "al_demo": lambda i: (drop(i, (250, 120, 50)), flame(i, 22, 10, 0.55)), "al_pitcher": lambda i: (drop(i, (230, 70, 70)), arrow_up(i, (120, 230, 120))),
    "ct_acidbomb": lambda i: (drop(i, (150, 230, 90)), meteor(i)), "ct_protect": lambda i: (shield(i, (180, 230, 200)), drop(i, (150, 230, 160))),
    "ct_slim": lambda i: (drop(i, (240, 240, 240)), heart(i)), "ct_plant": lambda i: (drop(i, (90, 200, 90)), arrow_up(i, (150, 230, 120))),
    "bs_forge": lambda i: (hammer(i), flame(i, 22, 10, 0.55)), "bs_irontemper": lambda i: (rocks(i), flame(i, 22, 10, 0.45)),
    "bs_steeltemper": lambda i: (hammer(i), star(i, (220, 230, 255))), "bs_smith_dagger": lambda i: (sword(i, -45, (230, 230, 240)), hammer(i)),
    "bs_smith_sword": lambda i: (sword(i, -45, STEEL, True), hammer(i)), "bs_smith_axe": lambda i: (hammer(i), star(i, (255, 200, 120))),
    "bs_smith_mace": lambda i: (hammer(i), arrow_up(i)), "bs_smith_spear": lambda i: (spear(i), hammer(i)),
}



def main():
    os.makedirs(OUT, exist_ok=True)
    src = open("scripts/data.gd").read()
    n = 0
    for m in re.finditer(r'^\t"([a-z]{2}_[a-z0-9_]+)": \{"name": "([^"]+)", "max": (\d+), "type": "([a-z_]+)"(.*)$', src, re.M):
        sid, typ = m.group(1), m.group(4)
        el = re.search(r'"element": (\d+)', m.group(5))
        bg = ELEM.get(int(el.group(1)), BG.get(typ)) if el else BG.get(typ, (90, 96, 120))
        ic = Icon(bg)
        MOTIF.get(sid, lambda i: star(i))(ic)
        ic.save(os.path.join(OUT, sid + ".png"))
        n += 1
    print(n, "Skill-Icons erzeugt")


if __name__ == "__main__":
    main()
