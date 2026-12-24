#!/usr/bin/env python3
"""Inventar-Symbole (28x28) aus den Waffenbildern: schräg gelegt, eingepasst, mit 1 px Kontur.
Aufruf im Projektordner nach draw.py: python3 tools/weapons/icons.py [vorschau.png]"""
import glob, json, os, sys
import numpy as np
from PIL import Image, ImageDraw
S = 28
os.makedirs("assets/icons/weapons", exist_ok=True)
meta = json.load(open("assets/weapons_hd/weapons.json"))["items"]
UP = ("book", "tome", "grimoire", "staratlas", "tidecodex", "claw", "waghnak", "knuckle", "studded", "anvilfist", "titangrip", "harp", "windharp")
out = []
for name in meta:
    im = Image.open(f"assets/weapons_hd/{name}.png")
    m = meta[name]
    if "bow" in m:
        h, x0 = m["bow"]
        pad = Image.new("RGBA", (im.width + 80, im.height)); pad.paste(im, (0, 0)); im = pad
        ImageDraw.Draw(im).line([(m["piv"][0] + x0 * 8, m["piv"][1] - h * 8), (m["piv"][0] + x0 * 8, m["piv"][1] + h * 8)], (238, 230, 204, 255), 9)
    if name[3:] in ("rope", "lariat", "wire", "silvercord", "comettail"):
        # Peitsche: aufgerollte Schnur in ihren eigenen Farben, Griff schräg davor
        src = np.array(im); px = int(m["piv"][0]); mid = src[int(m["piv"][1] - 20 * 8)]
        cols = [tuple(int(v) for v in mid[px + d][:3]) for d in (-5, 0, 4)]
        k = Image.new("RGBA", (224, 224)); d = ImageDraw.Draw(k)
        for r, cy in ((78, 104), (56, 112), (36, 106)):
            for w, c, o in ((26, cols[2], 0), (17, cols[1], -2), (7, cols[0], -5)):
                d.ellipse([112 - r + o - 13, cy - r + o - 13, 112 + r + o + 13, cy + r + o + 13], outline=c + (255,), width=w)
        g = im.crop((0, int(m["piv"][1] - 3.6 * 8), im.width, im.height)).resize((im.width * 2, int((im.height - m["piv"][1] + 3.6 * 8) * 1.9)), Image.LANCZOS).rotate(-45, Image.BICUBIC, expand=True)
        k.alpha_composite(g, (-0, max(0, 224 - g.height)))
        im = k; m = dict(m, tail=0, coil=True)
    a = np.array(im)
    # lange Schäfte kürzen, damit die Klinge im Symbol erkennbar bleibt
    top = int(m["piv"][1] + 8 * 8)
    if m["tail"] > 14:
        a = a[:top]
    im = Image.fromarray(a)
    if name[3:] not in UP and "coil" not in m:
        p = Image.new("RGBA", im.size); p.paste(im, (0, 0))
        im = im.rotate(-45, Image.BICUBIC, expand=True)
    im = im.crop(im.getbbox())
    f = min((S - 3) / im.width, (S - 3) / im.height, 0.24)
    w, h = max(1, round(im.width * f)), max(1, round(im.height * f))
    pm = np.array(im).astype(float); pm[..., :3] *= pm[..., 3:] / 255
    chans = [np.array(Image.fromarray(pm[..., i].astype(np.float32)).resize((w, h), Image.BOX)) for i in range(4)]
    al = chans[3]; rgb = np.stack(chans[:3], -1) / np.maximum(al, 1)[..., None] * 255
    c = np.zeros((S, S, 4), np.uint8); y0, x0 = (S - h) // 2, (S - w) // 2
    on = al > 105
    c[y0:y0 + h, x0:x0 + w][on] = np.dstack([np.clip(rgb, 0, 255), np.full(al.shape, 255)])[on].astype(np.uint8)
    solid = c[..., 3] > 0; o = c.copy()
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        sh = np.roll(solid, (dy, dx), (0, 1)); col = np.roll(c, (dy, dx), (0, 1))
        k = sh & (o[..., 3] == 0)
        o[k] = np.dstack([col[..., :3] * 0.2, np.full((S, S), 255)])[k].astype(np.uint8)
    Image.fromarray(o).save(f"assets/icons/weapons/{name}.png"); out.append(o)
if len(sys.argv) > 1:
    v = Image.new("RGB", (14 * 30, 5 * 30), (24, 30, 56))
    for i, o in enumerate(out):
        im = Image.fromarray(o); v.paste(im, ((i % 14) * 30 + 1, (i // 14) * 30 + 1), im)
    v.resize((v.width * 4, v.height * 4), 0).save(sys.argv[1])
print(len(out), "Symbole")
