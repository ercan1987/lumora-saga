#!/usr/bin/env python3
"""Item-Icons (28x28 Pixelart, dunkle Kontur) für neue Waffen, Kopfbedeckungen, Schmiede- und Braumaterial."""
import os
import numpy as np
from PIL import Image, ImageDraw

OUT = "assets/icons"
S = 28
OL = (26, 20, 28, 255)


def sh(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c[:3]) + (255,)


class I:
    def __init__(s):
        s.im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        s.d = ImageDraw.Draw(s.im)

    def ell(s, b, c, hi=True):
        s.d.ellipse(b, fill=sh(c, 1))
        if hi:
            x0, y0, x1, y1 = b
            s.d.ellipse([x0 + (x1 - x0) * 0.2, y0 + (y1 - y0) * 0.15, x0 + (x1 - x0) * 0.45, y0 + (y1 - y0) * 0.4], fill=sh(c, 1.35))

    def poly(s, pts, c):
        s.d.polygon(pts, fill=sh(c, 1))

    def rect(s, b, c):
        s.d.rectangle(b, fill=sh(c, 1))

    def line(s, pts, c, w=1):
        s.d.line(pts, fill=sh(c, 1), width=w)

    def save(s, name):
        a = np.array(s.im)
        m = a[..., 3] > 0
        o = np.zeros_like(m)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            o |= np.roll(np.roll(m, dy, 0), dx, 1)
        o &= ~m
        a[o] = OL
        # Schatten unten rechts
        Image.fromarray(a).save(os.path.join(OUT, name + ".png"))


def weapon_icon(name, src):
    im = Image.open("assets/weapons/%s.png" % src)
    im = im.resize((im.width // 2, im.height // 2), Image.NEAREST).rotate(-45, expand=True, resample=Image.NEAREST)
    bb = im.getbbox()
    im = im.crop(bb)
    k = min(1.0, 24 / max(im.size))
    if k < 1.0:
        im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.NEAREST)
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.alpha_composite(im, ((S - im.width) // 2, (S - im.height) // 2))
    out.save(os.path.join(OUT, name + ".png"))


def herb(name, col):
    i = I()
    i.line([(14, 25), (14, 12)], (70, 130, 60), 2)
    for (x, y, a) in [(8, 14, 1), (19, 12, 1), (10, 7, 1), (17, 6, 1)]:
        i.ell([x - 4, y - 3, x + 4, y + 3], col)
    i.ell([11, 3, 17, 9], sh(col, 1.15))
    i.save(name)


def heart(name, col):
    i = I()
    i.poly([(14, 25), (4, 13), (6, 6), (11, 5), (14, 9), (17, 5), (22, 6), (24, 13)], col)
    i.ell([7, 7, 12, 12], sh(col, 1.4), False)
    i.line([(14, 9), (14, 21)], sh(col, 0.75), 1)
    i.save(name)


def bottle(name, liquid=None, flame=False):
    i = I()
    i.rect([11, 3, 16, 9], (190, 200, 210))
    i.rect([10, 2, 17, 4], (150, 110, 70))
    i.ell([5, 8, 22, 25], (200, 220, 235))
    if liquid:
        i.ell([7, 14, 20, 24], liquid)
    if flame:
        i.poly([(14, 1), (18, 7), (14, 10), (10, 7)], (250, 150, 50))
        i.poly([(14, 4), (16, 7), (14, 9), (12, 7)], (255, 230, 120))
    i.save(name)


def ore(name, col, specks):
    i = I()
    i.poly([(4, 18), (8, 9), (16, 5), (23, 9), (25, 18), (18, 24), (9, 24)], col)
    i.poly([(8, 9), (16, 5), (14, 12)], sh(col, 1.3))
    for (x, y) in [(10, 15), (17, 12), (19, 18), (13, 20)]:
        i.rect([x, y, x + 1, y + 1], specks)
    i.save(name)


def ingot(name, col):
    i = I()
    i.poly([(3, 19), (8, 10), (25, 10), (25, 19), (20, 24), (3, 24)], sh(col, 0.85))
    i.poly([(8, 10), (25, 10), (20, 15), (3, 15)], sh(col, 1.25))
    i.poly([(3, 15), (20, 15), (20, 24), (3, 24)], col)
    i.line([(6, 18), (16, 18)], sh(col, 1.4), 1)
    i.save(name)


def glasses(name, frame, lens, single=False):
    i = I()
    for x in ([18] if single else [8, 19]):
        i.ell([x - 6, 9, x + 6, 20], frame, False)
        i.ell([x - 4, 11, x + 4, 18], lens)
    if not single:
        i.line([(13, 13), (14, 13)], frame, 2)
    else:
        i.line([(12, 15), (4, 25)], (230, 190, 90), 1)
    i.save(name)


def main():
    os.makedirs(OUT, exist_ok=True)
    weapon_icon("w_knuckle", "wp_knuckle")
    weapon_icon("w_book", "wp_tome")
    weapon_icon("w_instrument", "wp_lute")
    weapon_icon("w_whip", "wp_lariat")
    glasses("a_glasses", (70, 56, 50), (200, 230, 250))
    glasses("a_shades", (30, 30, 36), (50, 50, 80))
    glasses("a_monocle", (230, 190, 90), (210, 235, 250), True)
    i = I(); i.line([(2, 8), (26, 14)], (50, 40, 40), 2); i.ell([9, 9, 21, 19], (40, 34, 40)); i.save("a_eyepatch")
    i = I(); i.line([(4, 14), (18, 17)], (120, 76, 46), 3); i.ell([16, 8, 26, 20], (140, 90, 56)); i.ell([18, 9, 24, 13], (60, 40, 30), False); i.save("a_pipe")
    i = I(); i.line([(4, 24), (16, 12)], (70, 140, 60), 2); i.ell([6, 16, 11, 21], (90, 160, 70)); i.ell([12, 4, 24, 16], (220, 40, 64)); i.ell([15, 7, 20, 12], (250, 110, 130), False); i.save("a_rose")
    i = I(); i.poly([(3, 7), (25, 7), (23, 21), (5, 21)], (150, 152, 166)); i.rect([7, 11, 21, 12], (90, 92, 104)); i.rect([7, 15, 21, 16], (90, 92, 104)); i.save("a_mask")
    i = I(); i.poly([(5, 6), (23, 6), (21, 18), (7, 18)], (110, 118, 110)); i.ell([2, 14, 11, 23], (90, 96, 90)); i.ell([17, 14, 26, 23], (90, 96, 90)); i.save("a_gasmask")
    i = I(); i.poly([(14, 13), (3, 5), (3, 21)], (230, 60, 96)); i.poly([(14, 13), (25, 5), (25, 21)], (200, 46, 80)); i.ell([10, 9, 18, 17], (250, 110, 140)); i.save("a_ribbon")
    ore("m_ironore", (110, 100, 96), (200, 170, 150))
    ingot("m_iron", (150, 154, 166))
    ingot("m_steel", (190, 200, 220))
    ore("m_coal", (46, 42, 46), (90, 86, 96))
    i = I()
    for (x, y, r) in [(9, 10, 4), (18, 8, 3), (16, 18, 5), (7, 20, 2)]:
        i.poly([(x, y - r - 2), (x + 1, y - 1), (x + r + 2, y), (x + 1, y + 1), (x, y + r + 2), (x - 1, y + 1), (x - r - 2, y), (x - 1, y - 1)], (255, 236, 140))
    i.save("m_starcrumb")
    heart("m_flameheart", (226, 70, 46))
    heart("m_icyheart", (110, 190, 240))
    heart("m_windheart", (130, 210, 110))
    heart("m_earthheart", (190, 140, 80))
    herb("m_redherb", (220, 60, 60))
    herb("m_yellowherb", (240, 200, 60))
    herb("m_whiteherb", (240, 240, 236))
    herb("m_blueherb", (80, 120, 230))
    bottle("m_bottle")
    i = I(); i.ell([3, 12, 25, 25], (200, 190, 176)); i.ell([5, 11, 23, 17], (120, 100, 80), False); i.line([(17, 4), (21, 15)], (150, 120, 90), 3); i.save("m_bowl")
    bottle("al_acidbottle", (150, 230, 90))
    bottle("al_firebottle", (250, 120, 50), flame=True)
    print("Icons erzeugt")


if __name__ == "__main__":
    main()
