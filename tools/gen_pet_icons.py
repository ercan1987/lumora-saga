"""Erzeugt Icons für das Haustiersystem: Zähmungsköder, Futter und Eier (28x28 Pixelart)."""
import json
import os
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "assets", "icons")
S = 28
OUTLINE = (34, 24, 38, 255)


def canvas():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def outline(im):
    """Dunkle 1px-Kontur um alle sichtbaren Pixel (wie bei den anderen Icons)."""
    src = im.copy()
    px = src.load()
    out = im.load()
    for y in range(S):
        for x in range(S):
            if px[x, y][3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < S and 0 <= ny < S and px[nx, ny][3] > 0:
                    out[x, y] = OUTLINE
                    break
    return im


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def blob(d, cx, cy, rx, ry, base):
    """Ellipse mit Licht oben links und Schatten unten rechts."""
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=shade(base, 0.72))
    d.ellipse((cx - rx, cy - ry, cx + rx - 1, cy + ry - 1), fill=base)
    d.ellipse((cx - rx + 1, cy - ry + 1, cx + rx * 0.3, cy - ry * 0.1), fill=shade(base, 1.18))
    d.point((int(cx - rx * 0.45), int(cy - ry * 0.55)), fill=(255, 255, 255, 255))


def save(im, name):
    outline(im).save(os.path.join(OUT, name + ".png"))


# ----------------------------------------------------------- Köder
def apple(color, leaf=True):
    im = canvas()
    d = ImageDraw.Draw(im)
    blob(d, 14, 16, 8, 8, color)
    d.line((14, 8, 15, 4), fill=(110, 70, 40, 255), width=2)
    if leaf:
        d.polygon([(15, 6), (21, 3), (19, 7)], fill=(90, 170, 70, 255))
    return im


def carrot():
    im = canvas()
    d = ImageDraw.Draw(im)
    d.polygon([(9, 9), (19, 9), (15, 25), (13, 25)], fill=(232, 128, 40, 255))
    d.polygon([(9, 9), (13, 9), (13, 25)], fill=(250, 160, 70, 255))
    for y in (13, 17, 21):
        d.line((11 + (y - 13) // 6, y, 14, y), fill=(190, 95, 30, 255))
    for a in ((10, 2), (14, 1), (18, 3)):
        d.line((14, 9, a[0], a[1]), fill=(80, 170, 70, 255), width=2)
    return im


def mushroom():
    im = canvas()
    d = ImageDraw.Draw(im)
    d.rectangle((11, 14, 16, 24), fill=(236, 226, 200, 255))
    d.rectangle((11, 14, 12, 24), fill=(255, 248, 228, 255))
    d.pieslice((4, 4, 24, 22), 180, 360, fill=(120, 190, 230, 255))
    d.pieslice((4, 4, 22, 20), 180, 360, fill=(160, 220, 250, 255))
    for p in ((9, 9), (16, 8), (19, 11)):
        d.ellipse((p[0] - 1, p[1] - 1, p[0] + 1, p[1] + 1), fill=(240, 255, 255, 255))
    return im


def leaf():
    im = canvas()
    d = ImageDraw.Draw(im)
    d.polygon([(5, 22), (10, 8), (22, 4), (19, 17)], fill=(70, 150, 70, 255))
    d.polygon([(5, 22), (10, 8), (22, 4)], fill=(100, 190, 90, 255))
    d.line((6, 21, 21, 5), fill=(50, 110, 50, 255))
    blob(d, 15, 15, 3, 3, (150, 210, 255, 255))
    return im


def bone():
    im = canvas()
    d = ImageDraw.Draw(im)
    d.line((8, 20, 20, 8), fill=(240, 232, 210, 255), width=4)
    for c in ((6, 19), (9, 22), (19, 6), (22, 9)):
        d.ellipse((c[0] - 3, c[1] - 3, c[0] + 3, c[1] + 3), fill=(240, 232, 210, 255))
    d.line((9, 18, 18, 9), fill=(255, 252, 240, 255))
    d.ellipse((15, 15, 21, 21), fill=(200, 70, 70, 255))
    return im


def honeycomb():
    im = canvas()
    d = ImageDraw.Draw(im)
    for (cx, cy) in ((9, 10), (17, 10), (13, 17), (21, 17), (5, 17), (13, 24)):
        pts = [(cx - 4, cy), (cx - 2, cy - 4), (cx + 2, cy - 4), (cx + 4, cy), (cx + 2, cy + 4), (cx - 2, cy + 4)]
        d.polygon(pts, fill=(240, 180, 40, 255), outline=(190, 120, 20, 255))
        d.point((cx - 1, cy - 2), fill=(255, 235, 150, 255))
    return im


def ember():
    im = canvas()
    d = ImageDraw.Draw(im)
    blob(d, 14, 17, 8, 7, (80, 60, 70, 255))
    for (x, y) in ((10, 15), (16, 14), (13, 19), (18, 19)):
        d.rectangle((x, y, x + 2, y + 1), fill=(255, 140, 40, 255))
    d.polygon([(10, 12), (14, 2), (18, 12)], fill=(255, 120, 40, 255))
    d.polygon([(12, 12), (14, 6), (16, 12)], fill=(255, 230, 120, 255))
    return im


def lantern():
    im = canvas()
    d = ImageDraw.Draw(im)
    d.arc((9, 1, 19, 10), 180, 360, fill=(120, 110, 140, 255), width=2)
    d.rectangle((8, 7, 20, 9), fill=(90, 80, 110, 255))
    d.rectangle((9, 10, 19, 22), fill=(150, 230, 255, 255))
    blob(d, 14, 16, 3, 4, (230, 255, 255, 255))
    d.rectangle((8, 23, 20, 25), fill=(90, 80, 110, 255))
    d.line((9, 10, 9, 22), fill=(110, 100, 130, 255))
    d.line((19, 10, 19, 22), fill=(110, 100, 130, 255))
    return im


def nightfruit():
    im = apple((120, 60, 160, 255), leaf=True)
    d = ImageDraw.Draw(im)
    d.point((17, 18), fill=(220, 180, 255, 255))
    d.point((11, 20), fill=(220, 180, 255, 255))
    return im


# ----------------------------------------------------------- Futter
def bottle(liquid):
    im = canvas()
    d = ImageDraw.Draw(im)
    d.rectangle((12, 3, 16, 9), fill=(200, 225, 235, 255))
    d.rectangle((11, 2, 17, 4), fill=(150, 100, 60, 255))
    d.rounded_rectangle((7, 9, 21, 25), 4, fill=(200, 225, 235, 255))
    d.rounded_rectangle((8, 13, 20, 24), 3, fill=liquid)
    d.rectangle((9, 14, 10, 22), fill=shade(liquid, 1.25))
    return im


def meat():
    im = canvas()
    d = ImageDraw.Draw(im)
    blob(d, 12, 13, 9, 8, (190, 80, 70, 255))
    d.ellipse((7, 9, 15, 16), fill=(230, 140, 120, 255))
    d.line((18, 18, 24, 24), fill=(240, 232, 210, 255), width=3)
    d.ellipse((21, 21, 26, 26), fill=(240, 232, 210, 255))
    return im


def feedbag():
    im = canvas()
    d = ImageDraw.Draw(im)
    d.polygon([(6, 25), (5, 11), (9, 6), (19, 6), (23, 11), (22, 25)], fill=(196, 160, 110, 255))
    d.polygon([(6, 25), (5, 11), (9, 6), (12, 6), (10, 25)], fill=(220, 186, 136, 255))
    d.line((8, 8, 20, 8), fill=(120, 90, 60, 255), width=2)
    blob(d, 14, 17, 4, 3, (220, 90, 90, 255))
    d.polygon([(10, 16), (14, 21), (18, 16)], fill=(220, 90, 90, 255))
    return im


# ----------------------------------------------------------- Eier
def mob_colors(mob):
    """Häufigste kräftige Farben aus dem Monstersprite."""
    im = Image.open(os.path.join(ROOT, "assets", "mobs", mob + ".png")).convert("RGBA")
    cols = {}
    for p in im.getdata():
        if p[3] < 200:
            continue
        r, g, b = p[:3]
        if max(r, g, b) < 60 or (max(r, g, b) - min(r, g, b)) < 25:
            continue
        k = (r // 24 * 24, g // 24 * 24, b // 24 * 24)
        cols[k] = cols.get(k, 0) + 1
    best = sorted(cols.items(), key=lambda kv: -kv[1])
    if not best:
        return (200, 200, 200, 255), (150, 150, 150, 255)
    a = best[0][0] + (255,)
    b = best[min(3, len(best) - 1)][0] + (255,)
    return a, b


def egg(mob):
    im = canvas()
    d = ImageDraw.Draw(im)
    c1, c2 = mob_colors(mob)
    shell = (250, 244, 228, 255)
    d.ellipse((6, 3, 22, 26), fill=shade(shell, 0.82))
    d.ellipse((6, 3, 21, 25), fill=shell)
    d.ellipse((8, 5, 13, 11), fill=(255, 255, 255, 255))
    # Flecken in Monsterfarben
    for (x, y, r, c) in ((15, 9, 3, c1), (10, 16, 3, c2), (17, 18, 2, c1), (12, 22, 2, c1), (18, 13, 1, c2)):
        d.ellipse((x - r, y - r, x + r, y + r), fill=c)
        d.point((x - r + 1, y - r + 1), fill=shade(c, 1.3))
    return im


TAME = {
    "tm_apple": apple((140, 200, 80, 255)),
    "tm_carrot": carrot(),
    "tm_spore": mushroom(),
    "tm_leaf": leaf(),
    "tm_bone": bone(),
    "tm_honey": honeycomb(),
    "tm_ember": ember(),
    "tm_lantern": lantern(),
    "tm_fruit": nightfruit(),
}
FOOD = {
    "pf_juice": bottle((250, 200, 70, 255)),
    "pf_meat": meat(),
    "pf_feed": feedbag(),
    "pf_nectar": bottle((240, 120, 200, 255)),
    "pf_ether": bottle((120, 220, 255, 255)),
}
PET_MOBS = ["gelblob", "wiesenhase", "pilzling", "panzerkaefer", "waldwolf", "stachelbiene", "feuerimp", "irrlicht", "hoehlenfledermaus"]

if __name__ == "__main__":
    for k, im in {**TAME, **FOOD}.items():
        save(im, k)
    for m in PET_MOBS:
        save(egg(m), "egg_" + m)
    print("%d Icons erzeugt" % (len(TAME) + len(FOOD) + len(PET_MOBS)))
