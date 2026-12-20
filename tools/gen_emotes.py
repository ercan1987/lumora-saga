#!/usr/bin/env python3
"""Emote-Blasen wie in Ragnarok (/! /? /lv /ho ...), 26x24 Pixelart."""
import numpy as np
from PIL import Image, ImageDraw

OL = (40, 30, 40, 255)


def bubble():
    im = Image.new("RGBA", (26, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([1, 1, 24, 18], 5, fill=(255, 255, 252, 255), outline=OL)
    d.polygon([(8, 18), (13, 18), (8, 23)], fill=(255, 255, 252, 255))
    d.line([(8, 19), (8, 23), (13, 18)], fill=OL)
    d.line([(3, 3), (20, 3)], fill=(255, 255, 255, 255))
    return im, d


def make(name, fn):
    im, d = bubble()
    fn(d)
    im.save("assets/emotes/%s.png" % name)


R = (220, 50, 50, 255); B = (60, 90, 200, 255); K = (40, 30, 40, 255); Y = (240, 190, 50, 255); G = (60, 160, 70, 255)
E = {
    "!": lambda d: (d.rectangle([11, 4, 14, 12], fill=R), d.rectangle([11, 14, 14, 16], fill=R)),
    "?": lambda d: (d.arc([8, 3, 17, 11], 180, 90, fill=B, width=3), d.rectangle([12, 10, 14, 12], fill=B), d.rectangle([12, 14, 14, 16], fill=B)),
    "lv": lambda d: (d.ellipse([6, 5, 13, 12], fill=R), d.ellipse([12, 5, 19, 12], fill=R), d.polygon([(6, 9), (19, 9), (12.5, 16)], fill=R)),
    "ho": lambda d: (d.ellipse([7, 11, 12, 16], fill=K), d.ellipse([14, 9, 19, 14], fill=K), d.line([(11, 13), (11, 4), (18, 3), (18, 11)], fill=K, width=2)),
    "swt": lambda d: (d.polygon([(16, 3), (20, 11), (16, 15), (12, 11)], fill=(120, 190, 250, 255)), d.line([(15, 6), (14, 10)], fill=(255, 255, 255, 255))),
    "an": lambda d: [d.line(l, fill=R, width=2) for l in [[(7, 6), (11, 10)], [(18, 6), (14, 10)], [(7, 15), (11, 11)], [(18, 15), (14, 11)]]],
    "...": lambda d: [d.rectangle([x, 9, x + 2, 11], fill=K) for x in (6, 11, 16)],
    "zzz": lambda d: [d.line([(x, y), (x + s, y), (x, y + s), (x + s, y + s)], fill=B, width=1) for (x, y, s) in [(5, 10, 5), (11, 7, 4), (16, 4, 4)]],
    "heh": lambda d: (d.ellipse([5, 3, 20, 17], fill=Y, outline=OL), d.arc([8, 6, 17, 15], 20, 160, fill=K, width=2), d.point([(10, 8), (15, 8)], fill=K)),
    "thx": lambda d: [d.polygon([(x, y - 3), (x + 1, y - 1), (x + 3, y), (x + 1, y + 1), (x, y + 3), (x - 1, y + 1), (x - 3, y), (x - 1, y - 1)], fill=Y) for (x, y) in [(8, 7), (17, 6), (13, 13)]],
    "gg": lambda d: (d.rectangle([8, 9, 16, 16], fill=(240, 196, 160, 255), outline=OL), d.rectangle([11, 3, 14, 9], fill=(240, 196, 160, 255), outline=OL)),
    "$": lambda d: (d.ellipse([6, 3, 19, 16], fill=Y, outline=OL), d.line([(12, 5), (12, 14)], fill=(150, 100, 20, 255), width=2)),
}
NAMES = {"!": "ex", "?": "q", "lv": "lv", "ho": "ho", "swt": "swt", "an": "an", "...": "dots", "zzz": "zzz", "heh": "heh", "thx": "thx", "gg": "gg", "$": "money"}
for k, fn in E.items():
    make(NAMES[k], fn)
print(len(E), "Emotes")
