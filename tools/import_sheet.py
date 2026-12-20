#!/usr/bin/env python3
"""Importiert ein Charakter-Spritesheet im Lumora-Layout (wie novice_sheet.jpg):
Zeile 1: Idle (vorne x2, Seite x2, hinten x2, Seite x2), Zeilen 2-4: Laufen vorne/Seite/hinten (je 6),
Zeile 5: Angriff (Seite, 6). Hintergrund wird entfernt, Waffen (Stahl-Pixel) werden herausgelöst
und ihre Griffposition/-richtung als Hand-Anker gespeichert, damit beliebige Waffen-Sprites
eingesetzt werden können."""
import sys, json, math
import numpy as np
from PIL import Image
from scipy import ndimage

SRC_W = 2576.0


def cells(w):
    s = w / SRC_W
    rows = [(215, 440), (445, 665), (670, 890), (895, 1115), (1120, 1345)]
    out = {}
    # Idle: 8 Figuren ohne Zellgitter
    x0, x1 = 575, 2295
    out["idle"] = [((x0 + (x1 - x0) * i / 8) * s, rows[0][0] * s, (x0 + (x1 - x0) * (i + 1) / 8) * s, rows[0][1] * s) for i in range(8)]
    bx = [575, 862, 1150, 1438, 1726, 2014, 2295]
    for name, r in zip(["walk_down", "walk_side", "walk_up", "attack"], rows[1:]):
        out[name] = [(bx[i] * s + 4, r[0] * s + 4, bx[i + 1] * s - 4, r[1] * s - 4) for i in range(6)]
    return out


def cut(img, box):
    a = np.asarray(img.crop(tuple(int(round(v)) for v in box)).convert("RGB")).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = a.max(2)
    # Hintergrund: dunkles Blaugrau, mit dem Rand verbunden
    bgish = (mx < 62) & (b >= r - 4)
    lab, n = ndimage.label(bgish)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    # Rahmenlinien des Rasters
    grid = (b > r + 8) & (mx < 110) & (mx > 40)
    fg = ~bg & ~grid
    fg = ndimage.binary_opening(fg, iterations=1)
    lab2, n2 = ndimage.label(fg)
    if n2 == 0:
        return None
    sizes = ndimage.sum(fg, lab2, range(1, n2 + 1))
    keep = np.zeros_like(fg)
    big = sizes.max()
    for i, sz in enumerate(sizes):
        if sz > big * 0.02:
            keep |= lab2 == (i + 1)
    return a, keep


def steel_mask(a, keep, top):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = a.max(2); mn = a.min(2)
    sat = (mx - mn) / np.maximum(mx, 1)
    steel = keep & (((b >= r - 6) & (mx > 95) & (sat < 0.35)) | ((b > r + 25) & (g > r) & (mx > 120)))
    steel[:top, :] = False  # Augen nicht entfernen
    lab, n = ndimage.label(ndimage.binary_dilation(steel, iterations=1) & keep)
    out = np.zeros_like(steel)
    for i in range(1, n + 1):
        m = lab == i
        if (m & steel).sum() >= 25:
            out |= m
    return out


def main(src, name, out_dir="assets/chars_hd", scale=1 / 2.6):
    img = Image.open(src)
    W = img.size[0]
    cs = cells(W)
    frames = {}
    for key, boxes in cs.items():
        for i, box in enumerate(boxes):
            res = cut(img, box)
            if res is None:
                continue
            a, keep = res
            ys, xs = np.nonzero(keep)
            top = ys.min() + int((ys.max() - ys.min()) * 0.33)
            st = steel_mask(a, keep, top)
            body = keep & ~ndimage.binary_dilation(st, iterations=1)
            anchor = None
            if st.sum() > 40:
                sy, sx = np.nonzero(st)
                pts = np.stack([sx, sy], 1).astype(float)
                c = pts.mean(0)
                # Hauptachse der Klinge
                u, s_, vt = np.linalg.svd(pts - c, full_matrices=False)
                d = vt[0]
                proj = (pts - c) @ d
                e1 = c + d * proj.min(); e2 = c + d * proj.max()
                # Griffende = näher am Körperschwerpunkt
                by, bx_ = np.nonzero(body)
                bc = np.array([bx_.mean(), by.mean()])
                if np.linalg.norm(e1 - bc) < np.linalg.norm(e2 - bc):
                    grip, tip = e1, e2
                else:
                    grip, tip = e2, e1
                v = tip - grip
                # Griff sitzt ein Stück weiter in der Hand
                grip = grip - v / (np.linalg.norm(v) + 1e-6) * 10
                ang = math.degrees(math.atan2(v[0], -v[1]))  # 0 = nach oben, im Uhrzeigersinn
                anchor = [float(grip[0]), float(grip[1]), ang, float(np.linalg.norm(v))]
            frames[f"{key}{i}"] = (a, body, anchor)
    # einheitliche Ausrichtung: Füße unten, Rumpf-Mitte horizontal
    H = 0; Wd = 0
    info = {}
    for k, (a, m, anc) in frames.items():
        ys, xs = np.nonzero(m)
        foot = ys.max()
        mid = ys.min() + (ys.max() - ys.min()) * 0.55
        band = m[int(mid) - 6:int(mid) + 6]
        cx = np.nonzero(band)[1].mean() if band.any() else xs.mean()
        info[k] = (foot, cx, ys.min(), xs.min(), xs.max())
        H = max(H, foot - ys.min()); Wd = max(Wd, max(cx - xs.min(), xs.max() - cx))
    CW = int((Wd * 2 + 80) * scale) // 2 * 2 + 4
    CH = int((H + 50) * scale) // 2 * 2 + 4
    FOOT = CH - int(8 * scale) - 2
    return frames, info, CW, CH, FOOT, scale


if __name__ == "__main__" and len(sys.argv) == 2:
    fr, info, CW, CH, FOOT, sc = main(sys.argv[1], "x")
    print(len(fr), CW, CH, FOOT)
    for k in sorted(fr):
        print(k, "anchor" if fr[k][2] else "-", fr[k][2])


# ---------------------------------------------------------------------------------- Ausgabe
COLS = ["idle0", "idle1", "w0", "w1", "w2", "w3", "w4", "w5", "a0", "a1", "a2", "a3", "a4", "a5", "sit", "hurt"]
ROWS = ["down", "left", "up"]


def place(a, m, foot, cx, CWs, CHs, FOOTs, flip=False, squash=None):
    """Körper in Vollauflösung auf eine Leinwand setzen (Füße auf FOOTs, Mitte auf CWs/2)."""
    rgba = np.zeros((CHs, CWs, 4), np.uint8)
    h, w = m.shape
    src = np.dstack([a.clip(0, 255).astype(np.uint8), (m * 255).astype(np.uint8)])
    if flip:
        src = src[:, ::-1]
        cx = w - 1 - cx
    if squash is not None:
        ys = np.nonzero(m.any(1))[0]
        top, bot = ys.min(), ys.max()
        cut = int(top + (bot - top) * squash[0])
        upper = src[:cut]
        lower = src[cut:bot + 1]
        nl = max(1, int(lower.shape[0] * squash[1]))
        lower = np.asarray(Image.fromarray(lower).resize((w, nl), Image.NEAREST))
        src = np.concatenate([upper, lower], 0)
        foot = src.shape[0] - 1
    oy = int(round(FOOTs - foot)); ox = int(round(CWs / 2 - cx))
    y0, x0 = max(0, oy), max(0, ox)
    y1, x1 = min(CHs, oy + src.shape[0]), min(CWs, ox + src.shape[1])
    rgba[y0:y1, x0:x1] = src[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
    return rgba, ox, oy


def build(src, out_dir="assets/chars_hd", scale=1 / 2.6, name="base"):
    import os
    os.makedirs(out_dir, exist_ok=True)
    frames, info, CW, CH, FOOT, sc = main(src, name, out_dir, scale)
    CWs, CHs = int(CW / sc), int(CH / sc)
    FOOTs = int(FOOT / sc)
    full = {}
    anchors = {}

    def rel_anchor(k, flip=False):
        a, m, anc = frames[k]
        foot, cx = info[k][0], info[k][1]
        if anc is None:
            return None
        x = anc[0] - cx; y = anc[1] - foot; ang = anc[2]
        if flip:
            x = -x; ang = -ang
        return [x, y, ang]

    def get(k, flip=False, squash=None):
        a, m, _ = frames[k]
        rgba, ox, oy = place(a, m, info[k][0], info[k][1], CWs, CHs, FOOTs, flip, squash)
        return rgba

    def bob(k):
        return info[k][2] - info["idle0"][2]

    # Standard-Anker je Richtung (Waffenhand = rechte Hand der Figur)
    a_down = rel_anchor("idle0")
    a_up = rel_anchor("walk_up0")
    side = [rel_anchor("walk_side%d" % i) for i in range(6)]
    a_side = list(np.mean([s for s in side if s], 0))

    for ri, row in enumerate(ROWS):
        flip = row == "left"  # Quelle schaut nach rechts
        for ci, col in enumerate(COLS):
            anc = None; behind = False
            if row == "down":
                key = {"idle0": "idle0", "idle1": "idle1", "sit": "idle0", "hurt": "idle1"}.get(col)
                if col.startswith("w"):
                    key = "walk_down" + col[1]
                if col.startswith("a"):
                    key = "idle0" if col in ("a0", "a1", "a5") else "idle1"
                b = bob(key)
                anc = [a_down[0], a_down[1] + b, a_down[2]]
                if col.startswith("a"):
                    i = int(col[1])
                    # Ausholen über den Kopf, Hieb schräg nach unten, zurück
                    anc = [a_down[0] + [2, -6, 0, 18, 26, 6][i], a_down[1] - [4, 40, 50, 30, 12, 2][i],
                           [-60, -25, 15, 120, 150, -100][i]]
            elif row == "up":
                key = {"idle0": "idle4", "idle1": "idle5", "sit": "idle4", "hurt": "idle5"}.get(col)
                if col.startswith("w"):
                    key = "walk_up" + col[1]
                if col.startswith("a"):
                    key = "idle4"
                b = info[key][2] - info["idle4"][2]
                anc = [a_up[0], a_up[1] + b, a_up[2]]
                behind = False
                if col.startswith("a"):
                    i = int(col[1])
                    anc = [a_up[0] - [-2, -6, 0, 18, 26, 6][i], a_up[1] - [4, 40, 50, 30, 12, 2][i], [60, 25, -15, -120, -150, 100][i]]
                    behind = True
            else:
                key = {"idle0": "idle2", "idle1": "idle3", "sit": "idle2", "hurt": "idle3"}.get(col)
                if col.startswith("w"):
                    key = "walk_side" + col[1]
                if col.startswith("a"):
                    key = "attack" + col[1]
                anc = rel_anchor(key, flip)
                if anc is None:
                    b = info[key][2] - info["walk_side0"][2]
                    anc = [(-a_side[0] if flip else a_side[0]), a_side[1] + b, (-a_side[2] if flip else a_side[2])]
            squash = (0.62, 0.55) if col == "sit" else None
            img = get(key, flip, squash)
            if col == "sit":
                anc = [anc[0], anc[1] + 30, anc[2]]
            if col == "hurt":
                img = np.roll(img, 6 if row != "left" else -6, axis=1)
            full[(ri, ci)] = img
            anchors["%s_%s" % (row, col)] = {"x": round(anc[0] * sc, 2), "y": round(anc[1] * sc, 2), "a": round(anc[2], 1), "back": behind}
    # Herunterskalieren und Palette vereinheitlichen
    CWo, CHo = CW, CH
    tiles = {}
    for k, im in full.items():
        p = Image.fromarray(im, "RGBA")
        # Farben vormultipliziert skalieren, damit Ränder nicht ausfransen
        arr = np.asarray(p).astype(float)
        al = arr[..., 3:4] / 255.0
        pm = np.dstack([arr[..., :3] * al, arr[..., 3:4]])
        sm = np.asarray(Image.fromarray(pm.clip(0, 255).astype(np.uint8), "RGBA").resize((CWo, CHo), Image.BOX)).astype(float)
        a2 = sm[..., 3:4] / 255.0
        col = np.where(a2 > 0.01, sm[..., :3] / np.maximum(a2, 0.01), 0)
        tiles[k] = (col, a2[..., 0])
    pix = np.concatenate([tiles[k][0][tiles[k][1] > 0.5] for k in tiles])
    from scipy.cluster.vq import kmeans2
    rng = np.random.default_rng(1)
    sample = pix[rng.choice(len(pix), min(40000, len(pix)), replace=False)]
    pal, _ = kmeans2(sample, 30, seed=1, minit="++", iter=30)
    sheet = Image.new("RGBA", (CWo * len(COLS), CHo * len(ROWS)), (0, 0, 0, 0))
    for (ri, ci), (col, al) in tiles.items():
        d = ((col[..., None, :] - pal[None, None]) ** 2).sum(-1)
        q = pal[d.argmin(-1)]
        m = al > 0.5
        lab, n = ndimage.label(m)
        if n > 1:
            sz = ndimage.sum(m, lab, range(1, n + 1))
            for i, z in enumerate(sz):
                if z < 30:
                    m[lab == i + 1] = False
        out = np.dstack([q, np.where(m, 255, 0)]).clip(0, 255).astype(np.uint8)
        sheet.paste(Image.fromarray(out, "RGBA"), (ci * CWo, ri * CHo))
    meta = {"frame_w": CWo, "frame_h": CHo, "foot_y": FOOT, "cols": COLS, "rows": ROWS, "anchors": anchors}
    return sheet, meta


def split_layers(sheet, meta):
    """Trennt Haare und Kleidung als Graustufen-Ebenen ab (für Haarfarbe und Berufsfarben)."""
    a = np.asarray(sheet).astype(float)
    rgb = a[..., :3] / 255.0
    mx = rgb.max(2); mn = rgb.min(2)
    v = mx; s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = np.zeros_like(mx)
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    op = a[..., 3] > 0
    FW, FH = meta["frame_w"], meta["frame_h"]
    yy = np.arange(a.shape[0])[:, None] % FH
    # Kopfbereich pro Frame: oberes Drittel der Figur
    head = np.zeros(op.shape, bool)
    for ri in range(a.shape[0] // FH):
        for ci in range(a.shape[1] // FW):
            sub = op[ri * FH:(ri + 1) * FH, ci * FW:(ci + 1) * FW]
            ys = np.nonzero(sub.any(1))[0]
            if len(ys) == 0:
                continue
            lim = ys.min() + (ys.max() - ys.min()) * 0.42
            head[ri * FH:ri * FH + int(lim), ci * FW:(ci + 1) * FW] = True
    hair = op & head & (hue > 8) & (hue < 40) & (s > 0.5) & (v > 0.38)
    skin = op & (hue > 10) & (hue < 40) & (s < 0.5) & (v > 0.6)
    hair &= ~skin
    lab, n = ndimage.label(hair)
    if n:
        sz = ndimage.sum(hair, lab, range(1, n + 1))
        for i, z in enumerate(sz):
            if z < 30:
                hair[lab == i + 1] = False
    cloth = op & (hue >= 26) & (hue < 48) & (s > 0.3) & (s < 0.5) & (v > 0.3) & (v < 0.72)
    cloth &= ~hair

    def gray(mask, norm):
        lum = (0.3 * r + 0.59 * g + 0.11 * b)
        l = np.clip(lum / norm, 0, 1)
        out = np.zeros_like(a)
        out[..., 0] = out[..., 1] = out[..., 2] = l * 255
        out[..., 3] = mask * 255
        return Image.fromarray(out.astype(np.uint8), "RGBA")
    lum = 0.3 * r + 0.59 * g + 0.11 * b
    hn = np.percentile(lum[hair], 97) if hair.any() else 1
    cn = np.percentile(lum[cloth], 97) if cloth.any() else 1
    hair_img = gray(hair, hn)
    cloth_img = gray(cloth, cn)
    base = a.copy()
    base[hair | cloth, 3] = 0
    return Image.fromarray(base.astype(np.uint8), "RGBA"), hair_img, cloth_img, sheet


if __name__ == "__main__" and len(sys.argv) > 2 and sys.argv[2] == "build":
    sheet, meta = build(sys.argv[1])
    base, hair, cloth, full = split_layers(sheet, meta)
    full.save("assets/chars_hd/novice_full.png")
    base.save("assets/chars_hd/base.png")
    hair.save("assets/chars_hd/base_hair.png")
    cloth.save("assets/chars_hd/base_cloth.png")
    json.dump(meta, open("assets/chars_hd/base.json", "w"), indent=1)
    print("Sheet", sheet.size, meta["frame_w"], meta["frame_h"])
