#!/usr/bin/env python3
"""Cuts the ElevenLabs skin sheets (tools/textures/source/ui) into the game's UI skin, icons, paintings, effect
sprites, ground circles and material tiles.

    python3 tools/textures/cut_ui.py            everything
    python3 tools/textures/cut_ui.py skin fx    only these parts

  art/ui/skin/*.png      panels, button plates, bars, ribbon, frame, logo (cut at 1920x1080-canvas scale)
  art/ui/icons/*.png     menu and action icons, 128 px
  art/ui/scenes/*.jpg    title and opening paintings, god-card backdrops, panel header banners
  art/fx/sprites/*.png   effect sprites and ground circles: white, brightness turned into alpha (tinted in code)
  art/textures/T_*.png   material tiles (run make_normals.py after)
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_tileable import seamless  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "source", "ui")
ART = os.path.join(HERE, "..", "..", "art")


def src(n):
    im = Image.open(os.path.join(SRC, n + ".webp"))
    return im.convert("RGBA" if "A" in im.getbands() else "RGB")


def save(im, *path, **kw):
    p = os.path.join(ART, *path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p, **kw)


def pieces(im, cols, rows):
    """The grid's pieces, each as the bounding box of the alpha components whose centre lies in its cell."""
    a = np.asarray(im)[..., 3] > 40
    lab, n = ndimage.label(ndimage.binary_dilation(a, iterations=3))
    boxes = ndimage.find_objects(lab)
    sizes = ndimage.sum(a, lab, range(1, n + 1))
    cells = {}
    for k, b in enumerate(boxes):
        if sizes[k] < 60:
            continue
        cy, cx = (b[0].start + b[0].stop) / 2, (b[1].start + b[1].stop) / 2
        key = (min(rows - 1, int(cy * rows / im.height)), min(cols - 1, int(cx * cols / im.width)))
        cells.setdefault(key, []).append(k)
    arr = np.asarray(im)
    out = {}
    for key, ks in cells.items():
        y0 = min(boxes[k][0].start for k in ks)
        y1 = max(boxes[k][0].stop for k in ks)
        x0 = min(boxes[k][1].start for k in ks)
        x1 = max(boxes[k][1].stop for k in ks)
        own = np.isin(lab[y0:y1, x0:x1], [k + 1 for k in ks])
        c = arr[y0:y1, x0:x1].copy()
        c[..., 3] = np.where(own, c[..., 3], 0)
        out[key] = Image.fromarray(c)
    return out


def tight(im):
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 30 else 0).getbbox())


def bleed(im):
    """Colours the transparent pixels like their nearest opaque neighbour: no dark fringe when filtered."""
    a = np.asarray(im.convert("RGBA")).copy()
    idx = ndimage.distance_transform_edt(a[..., 3] < 128, return_distances=False, return_indices=True)
    a[..., :3] = a[idx[0], idx[1], :3]
    return Image.fromarray(a)


def scale(im, k):
    w, h = max(1, round(im.width * k)), max(1, round(im.height * k))
    pm = np.asarray(im).astype(np.float32)
    al = pm[..., 3:] / 255.0
    ch = [Image.fromarray(pm[..., i] * al[..., 0]).resize((w, h), Image.LANCZOS) for i in range(3)]
    a = np.clip(np.asarray(Image.fromarray(pm[..., 3]).resize((w, h), Image.LANCZOS)), 0, 255)
    rgb = np.stack([np.asarray(c) for c in ch], -1) / np.maximum(a[..., None] / 255.0, 1e-3)
    return bleed(Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a]).astype(np.uint8)))


def skin():
    f = pieces(src("frames"), 2, 1)
    save(scale(tight(f[(0, 0)]), 0.6), "ui", "skin", "panel.png")
    save(scale(tight(f[(0, 1)]), 0.6), "ui", "skin", "panel_grand.png")
    map_frame(Image.open(os.path.join(ART, "ui", "skin", "frame.png")))
    for n in ("panel", "panel_grand"):
        open_middle(n)
    names = [["button", "button_pressed", "button_disabled"], ["tab", "square", "ribbon"],
             ["bar", "bar_gold", "bar_blue"], ["plaque", "knob", "frame"]]
    ks = {"square": 0.6, "knob": 0.18, "frame": 0.85, "ribbon": 0.8, "bar": 0.5, "bar_gold": 0.5, "bar_blue": 0.5,
          "plaque": 0.6}
    p = pieces(src("plates"), 3, 4)
    for (r, c), im in p.items():
        n = names[r][c]
        save(scale(tight(im), ks.get(n, 0.62)), "ui", "skin", n + ".png")
    save(scale(tight(src("logo")), 0.55), "ui", "skin", "logo.png")
    # parts that code tints: a white bar fill, the map plaque's rim and its face, the march medal's rim and face
    g = np.asarray(scale(tight(p[(2, 1)]), 0.5)).astype(np.float32)
    lum = g[..., :3].max(-1)
    lum = np.clip(lum / np.percentile(lum[g[..., 3] > 200], 92), 0, 1) * 255
    save(Image.fromarray(np.dstack([lum, lum, lum, g[..., 3]]).astype(np.uint8)), "ui", "skin", "bar_white.png")
    split(scale(tight(p[(3, 0)]), 0.6), "plaque", None)
    split(scale(tight(p[(3, 1)]), 0.3), "medal", 0.74)
    save(scale(tight(f[(0, 0)]), 0.6).crop((60, 380, 460, 501)), "ui", "skin", "topbar.png")


def map_frame(im, size=300, k=0.5):
    """map_frame.png: the square frame with a slimmer moulding, for the minimap. Corners, rails and the four middle
    gems are scaled down and laid round a bigger opening."""
    w, h = im.size
    gem = 34            # half the length of a middle gem along the rail
    c = 96              # corner block, clear of the gems
    def part(box, sz):
        return im.crop(box).resize(sz, Image.LANCZOS)
    o = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    q, g = round(c * k), round(gem * 2 * k)
    run = size - 2 * q
    for flip_x in (0, 1):
        for flip_y in (0, 1):
            x0, y0 = (w - c if flip_x else 0), (h - c if flip_y else 0)
            o.paste(part((x0, y0, x0 + c, y0 + c), (q, q)), (size - q if flip_x else 0, size - q if flip_y else 0))
    for far in (0, 1):
        y0 = h - c if far else 0
        x0 = w - c if far else 0
        at = size - q if far else 0
        o.paste(part((c, y0, w // 2 - gem - 4, y0 + c), (run, q)), (q, at))
        o.paste(part((w // 2 - gem, y0, w // 2 + gem, y0 + c), (g, q)), (size // 2 - g // 2, at))
        o.paste(part((x0, c, x0 + c, h // 2 - gem - 4), (q, run)), (at, q))
        o.paste(part((x0, h // 2 - gem, x0 + c, h // 2 + gem), (q, g)), (at, size // 2 - g // 2))
    save(bleed(o), "ui", "skin", "map_frame.png")


def open_middle(name):
    """<name>_rim.png: the frame cut down to its gold lines and corner pieces, to lay over a picture."""
    a = np.asarray(Image.open(os.path.join(ART, "ui", "skin", name + ".png"))).astype(np.float32)
    gold = ndimage.binary_opening(a[..., :3].max(-1) > 88, iterations=1)
    lab, n = ndimage.label(gold)
    size = ndimage.sum(gold, lab, range(1, n + 1))
    gold = np.isin(lab, [k + 1 for k in range(n) if size[k] > 300])   # the lines and ornaments, not the leather grain
    gold = ndimage.binary_dilation(ndimage.binary_closing(gold, iterations=4), iterations=2)
    gold |= gold[::-1] | gold[:, ::-1] | gold[::-1, ::-1]   # the four corners fill in for each other
    a[..., 3] *= ndimage.gaussian_filter(gold.astype(np.float32), 0.9)
    save(bleed(Image.fromarray(a.astype(np.uint8))), "ui", "skin", name + "_rim.png")


def split(im, name, disc):
    """<name>_rim.png (the gold edge) and <name>_face.png (the middle, light grey, to tint)."""
    a = np.asarray(im).astype(np.float32)
    h, w, _ = a.shape
    if disc:
        y, x = np.mgrid[0:h, 0:w]
        inner = np.hypot((x - w / 2 + .5) / (w / 2), (y - h / 2 + .5) / (h / 2)) < disc
    else:   # the dark field around the centre, inside the bright rim
        dark = (a[..., :3].max(-1) < 95) & (a[..., 3] > 200)
        dark = ndimage.binary_opening(dark, iterations=3)
        lab, _ = ndimage.label(dark)
        inner = ndimage.binary_fill_holes(ndimage.binary_dilation(lab == lab[h // 2, w // 2], iterations=3))
    soft = ndimage.gaussian_filter(inner.astype(np.float32), 0.8)
    rim = a.copy()
    rim[..., 3] *= 1.0 - soft
    save(bleed(Image.fromarray(rim.astype(np.uint8))), "ui", "skin", name + "_rim.png")
    lum = a[..., :3].mean(-1)
    med = np.median(lum[inner])
    g = np.clip(200 + (lum - med) * 2.2, 130, 235) if not disc else np.full_like(lum, 235)
    face = ndimage.binary_dilation(inner, iterations=1) & ndimage.binary_erosion(a[..., 3] > 200, iterations=3)
    save(Image.fromarray(np.dstack([g, g, g, np.where(face, 255, 0)]).astype(np.uint8)), "ui", "skin",
         name + "_face.png")


def icons():
    s1 = [["city", "rites", "mail", "event", "season"], ["god", "powers", "godwell", "map", "menu"],
          ["attack", "gather", "scout", "defend", "build"]]
    s2 = [["sigil", "relic", "codex", "horn", "train"], ["heal", "lock", "crown", "wait", "star"],
          ["banner", "march", "tower", "wounded", "check"]]
    for sheet, names in (("icons1", s1), ("icons2", s2)):
        for (r, c), im in pieces(src(sheet), 5, 3).items():
            im = tight(im)
            k = 120.0 / max(im.size)
            im = scale(im, k)
            o = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
            o.paste(im, ((128 - im.width) // 2, (128 - im.height) // 2))
            save(bleed(o), "ui", "icons", "ui_%s.png" % names[r][c])


def trim_black(im, inset=3):
    """Cuts the black guide lines off a panel's edges."""
    a = np.asarray(im.convert("L")).astype(np.float32)
    h, w = a.shape
    x0, x1, y0, y1 = 0, w, 0, h
    while a[y0:y1, x0].mean() < 14 and a[y0:y1, x0].max() < 70 and x0 < 14:
        x0 += 1
    while a[y0:y1, x1 - 1].mean() < 14 and a[y0:y1, x1 - 1].max() < 70 and w - x1 < 14:
        x1 -= 1
    while a[y0, x0:x1].max() < 70 and a[y0, x0:x1].mean() < 14 and y0 < 14:
        y0 += 1
    while a[y1 - 1, x0:x1].max() < 70 and a[y1 - 1, x0:x1].mean() < 14 and h - y1 < 14:
        y1 -= 1
    return im.crop((x0 + inset, y0 + inset, x1 - inset, y1 - inset))


def cuts(g, n, span, axis):
    """Where the dark guide lines between n panels run: the darkest line near each expected border."""
    prof = g.mean(axis=axis)
    out = [0]
    for i in range(1, n):
        c = int(span * i / n)
        lo = max(0, c - 45)
        out.append(lo + int(np.argmin(prof[lo:c + 45])))
    return out + [span]


def grid(im, cols, rows, inset=4):
    im = im.convert("RGB")
    g = np.asarray(im.convert("L")).astype(np.float32)
    xs = cuts(g, cols, im.width, 0)
    res = []
    for c in range(cols):   # the rows can sit a little differently in each column
        ys = cuts(g[:, xs[c]:xs[c + 1]], rows, im.height, 1)
        for r in range(rows):
            res.append(((r, c), trim_black(im.crop((xs[c], ys[r], xs[c + 1], ys[r + 1])).crop(
                (inset, inset, xs[c + 1] - xs[c] - inset, ys[r + 1] - ys[r] - inset)), 2)))
    return dict(res)


def scenes():
    for n in ("title", "intro1", "intro2", "intro3"):
        save(src(n).convert("RGB").resize((1920, 1080), Image.LANCZOS), "ui", "scenes", n + ".jpg", quality=88)
    for (_, c), im in grid(src("cards"), 5, 1).items():
        save(im, "ui", "scenes", "card_%s.jpg" % ["ember", "tide", "verdant", "umbra", "aurum"][c], quality=88)
    heads = {"headers1": [["rites", "gods"], ["mail", "powers"], ["event", "library"], ["season", "war"]],
             "headers2": [["victory", "lair"], ["defeat", "fields"], ["city", "ruins"], ["yard", "pass"]]}
    for s, names in heads.items():
        for (r, c), im in grid(src(s), 2, 4).items():
            save(im, "ui", "scenes", "head_%s.jpg" % names[r][c], quality=88)


def glow(im, size, low=255.0):
    """White picture on black -> sprite with the brightness as alpha, borders faded to nothing. `low` < 255 keeps some of
    the painting's shading in the colour too, so overlapping flames and carved circles do not melt into one flat shape."""
    g = np.asarray(im.convert("L").resize((size, size), Image.LANCZOS)).astype(np.float32)
    g = np.clip((g - 6.0) * 255.0 / 240.0, 0, 255)
    e = np.minimum(np.arange(size), np.arange(size)[::-1]) / (size * 0.04)
    g *= np.clip(e, 0, 1)[None, :] * np.clip(e, 0, 1)[:, None]
    a = np.full((size, size, 4), 255, np.uint8)
    if low < 255.0:
        a[..., :3] = (low + (255.0 - low) * (g / 255.0) ** 1.4)[..., None].astype(np.uint8)
        g = np.clip(g * 1.5, 0, 255)
    a[..., 3] = g.astype(np.uint8)
    return Image.fromarray(a)


def square_at(im, cx, cy, half):
    o = Image.new("RGB", (2 * half, 2 * half))
    o.paste(im.crop((cx - half, cy - half, cx + half, cy + half)))
    return o


def fx():
    im = src("fx").convert("RGB")
    names = [["smoke", "smoke2", "flame", "sparkle", "ember"], ["sparks", "slash", "dust", "splash", "bolt"],
             ["leaf", "mist", "rays", "snow", "smokering"]]
    cw, ch = im.width / 5, im.height / 3
    for r in range(3):
        for c in range(5):
            cell = im.crop((int(c * cw), int(r * ch), int((c + 1) * cw), int((r + 1) * ch)))
            g = np.asarray(cell.convert("L")).astype(np.float32)
            m = g > 18
            ys, xs = np.where(m)
            x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
            half = int(max(x1 - x0, y1 - y0) / 2 * 1.06) + 2
            save(glow(square_at(cell, (x0 + x1) // 2, (y0 + y1) // 2, half), 256 if names[r][c] in ("bolt", "smokering",
                      "slash", "splash") else 128, {"flame": 130.0, "dust": 120.0, "smoke": 175.0, "smoke2": 175.0}.get(
                      names[r][c], 255.0)), "fx", "sprites", names[r][c] + ".png")
    im = src("rings").convert("RGB")
    names = [["ring_select", "ring_target", "ring_move", "ring_shock"],
             ["circle_ember", "circle_tide", "circle_verdant", "circle_aurum"]]
    cw, ch = im.width / 4, im.height / 2
    for r in range(2):
        for c in range(4):
            cell = im.crop((int(c * cw), int(r * ch), int((c + 1) * cw), int((r + 1) * ch)))
            im2 = circle(cell, 256 if r == 0 else 512, 255.0 if r == 0 else 70.0)
            if names[r][c] == "ring_shock":   # the sheet's pointer mark under this ring came along in the square
                im2 = disc(im2, 0.80, 0.84)
            save(im2, "fx", "sprites", names[r][c] + ".png")
    umbra()


def circle(cell, size, low):
    """One ring or ground circle: cropped square round its own bright lines, then turned into a sprite."""
    g = np.asarray(cell.convert("L")).astype(np.float32)
    ys, xs = np.where(g > 60)
    cx, cy = (xs.min() + xs.max()) // 2, (ys.min() + ys.max()) // 2
    half = int(max(xs.max() - xs.min(), ys.max() - ys.min()) / 2 * 1.05) + 2
    return glow(square_at(cell, cx, cy, half), size, low)


def disc(im, inner, outer):
    """Fades a square sprite out between `inner` and `outer` of its half width (stray marks round a ring)."""
    a = np.asarray(im).astype(np.float32)
    n = a.shape[0]
    y, x = np.mgrid[0:n, 0:a.shape[1]]
    d = np.hypot(x - (a.shape[1] - 1) / 2, y - (n - 1) / 2) / (n / 2)
    k = np.clip((outer - d) / (outer - inner), 0.0, 1.0)
    if a.ndim == 3 and a.shape[2] == 4:
        a[:, :, 3] *= k
    elif a.ndim == 3:
        a *= k[:, :, None]
    else:
        a *= k
    return Image.fromarray(a.round().astype(np.uint8), im.mode)


def umbra():
    """Umbra's circle came later, as its own picture (crescent moons, ravens, briars)."""
    im = src("umbra").convert("L").point(lambda v: int(255 * (v / 255.0) ** 0.62))   # as bright as the other four
    save(circle(im.convert("RGB"), 512, 90.0), "fx", "sprites", "circle_umbra.png")


def mats():
    sheets = {"mats1": [["Gold", "BasaltSlab", "Parchment", "Cloth"], ["Paving", "Obsidian", "Road", "Sand"]],
              "mats2": [["Water", "Lava", "MarshWater", "Iron"], ["Bark", "Timber", "Soil", "Mosaic"]]}
    for s, names in sheets.items():
        for (r, c), im in grid(src(s), 4, 2, 5).items():
            if names[r][c] in ("Road", "Sand", "Iron"):
                continue   # spare tiles: in the sheet, not shipped until something uses them
            n = min(im.size)
            x, y = (im.width - n) // 2, (im.height - n) // 2
            t = im.crop((x, y, x + n, y + n)).resize((512, 512), Image.LANCZOS)
            # laid patterns keep their own edges (a cut reads as a joint; blending would ghost the stones)
            if names[r][c] not in ("Paving", "Timber"):
                t = seamless(t)
            save(t, "textures", "T_%s.png" % names[r][c])


PARTS = {"skin": skin, "icons": icons, "scenes": scenes, "fx": fx, "umbra": umbra, "mats": mats}
if __name__ == "__main__":
    for k in sys.argv[1:] or PARTS:
        PARTS[k]()
        print("cut", k)
