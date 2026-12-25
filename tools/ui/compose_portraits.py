#!/usr/bin/env python3
"""Frames the renders of tools/ui/render_subjects.gd for the interface:
  art/ui/portraits/<id>.png   heads and shoulders cut out, 192 px (rows, buttons, badges)
  art/ui/cards/<id>.webp      waist up in the domain's hall, 288x360, opaque (galleries, the god's page)
  art/ui/figures/<id>.webp    the whole body cut out, up to 640x880 (champion and god pages, cards that open)
  art/ui/buildings/<id>.webp  a building cut out, 288 px
python3 tools/ui/compose_portraits.py <folder of renders> [ids ...]   (gods in later stages: Flameborn@3, Flameborn@4)"""
import glob, json, os, sys
import numpy as np
from PIL import Image, ImageFilter, ImageEnhance
from scipy import ndimage as nd

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
UI = os.path.join(ROOT, "art/ui")
RAW = sys.argv[1]
IDS = sys.argv[2:]
RIM = {"ember": (255, 120, 40), "tide": (90, 220, 255), "verdant": (170, 255, 90), "umbra": (176, 104, 255), "aurum": (255, 212, 100),
       "hollow": (90, 210, 255), "": (255, 176, 96)}
# id: [centre x, centre y, side] of the bust, as shares of the figure's own box (what no skeleton tells)
BUST = {"Leviathan": [0.52, 0.22, 0.52], "Tempest": [0.5, 0.2, 0.42], "Rotroot": [0.5, 0.3, 0.7], "Tidelord": [0.5, 0.25, 0.5], "Dreamweaver": [0.5, 0.25, 0.55],
        "Rotwing": [0.5, 0.45, 0.9], "Outrider": [0.53, 0.675, 0.40]}
WHOLE = {"Ram", "Catapult", "Trebuchet", "SiegeTower", "TitanEngine", "Stonegrub", "Huntmother"}
# taller cuts for hats, crowns and heads that lean
MORE = {"Pip": 1.25, "Edda": 1.15, "Elderwood": 1.5, "Kilnwalker": 1.25, "Rootbreaker": 1.4, "PassGuardian": 1.3, "GildedTyrant": 1.25,
        "Ashborn": 1.1, "Benedikt": 1.0}


def load(name):
    im = Image.open(os.path.join(RAW, name + ".png")).convert("RGBA")
    return im, json.load(open(os.path.join(RAW, name + ".json")))


def finish(im, sharp=70):
    """Unsharp on the colours only, straight alpha kept clean."""
    r, g, b, a = im.split()
    rgb = Image.merge("RGB", (r, g, b)).filter(ImageFilter.UnsharpMask(1.1, sharp, 2))
    return Image.merge("RGBA", (*rgb.split(), a))


def spread(im):
    """The edge colours carried outwards, so that shrinking and filtering bring in no black."""
    a = np.asarray(im).copy()
    solid = a[..., 3] > 40
    if solid.any():
        i = nd.distance_transform_edt(~solid, return_distances=False, return_indices=True)
        a[..., :3] = a[i[0], i[1], :3]
    return Image.fromarray(a, "RGBA")


def crop(im, x0, y0, w, h, size):
    """A window that may reach outside the picture."""
    c = Image.new("RGBA", (int(round(w)), int(round(h))), (0, 0, 0, 0))
    c.paste(im, (int(round(-x0)), int(round(-y0))))
    pm = np.asarray(c, float)
    k = pm[..., 3:] / 255
    pm = Image.fromarray(np.dstack([pm[..., :3] * k, pm[..., 3:]]).round().astype(np.uint8), "RGBA").resize(size, Image.LANCZOS)
    p = np.asarray(pm, float)
    al = np.maximum(p[..., 3:] / 255, 1e-3)
    return spread(Image.fromarray(np.dstack([np.clip(p[..., :3] / al, 0, 255), p[..., 3:]]).round().astype(np.uint8), "RGBA"))


def frame_of(name, im, info):
    """[centre x, top y, side] of the bust in pixels."""
    id_ = name.split("@")[0]
    bx, by, bw, bh = info["box"]
    if id_ in BUST:
        cx, cy, k = BUST[id_]
        s = k * max(bw, bh)
        return bx + cx * bw, by + cy * bh - s / 2, s
    if "head" not in info or id_ in WHOLE:
        s = max(bw, bh) * 1.02
        return bx + bw / 2, by + bh / 2 - s / 2, s
    hx, hy = info["head"]
    low = by + bh - hy                       # the body below the skull's root
    al = np.asarray(im)[..., 3]
    r = int(0.05 * low)
    col = al[max(0, int(hy - 0.5 * low)):int(hy), int(hx) - r:int(hx) + r].max(1) > 60 if hy > 4 else np.array([True])
    top = hy
    i = len(col) - 1
    while i >= 0 and col[i]:
        i -= 1
    top = hy - (len(col) - 1 - i)
    side = max(0.40 * low, (hy - top) * 2.1) * MORE.get(id_, 1.0)
    if info["box"][2] > 0 and id_ in RIDERS:
        side = max(side, 0.62 * low)
    return hx, top - 0.05 * side, side


RIDERS = {"Outrider", "Lancers", "Knights", "DreadRiders", "Paragons", "Stormriders"}


def backdrop(dm, w, h, big=False):
    if dm in ("ember", "tide", "verdant", "umbra", "aurum"):
        s = Image.open(os.path.join(UI, "scenes/card_%s.jpg" % dm)).convert("RGB")
        k = s.width / w
        s = s.crop((0, 60, s.width, int(60 + h * k)))
    else:
        s = Image.open(os.path.join(UI, "scenes/head_%s.jpg" % ("lair" if dm == "hollow" else "yard"))).convert("RGB")
        cw = int(s.height * w / h)
        x = int((s.width - cw) * (0.72 if dm == "hollow" else 0.30))
        s = s.crop((x, 0, x + cw, s.height))
    s = s.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(w / 130))
    return ImageEnhance.Brightness(ImageEnhance.Color(s).enhance(0.9)).enhance(0.78 if dm != "aurum" else 0.62)


def card(name, im, info, fr):
    W, H = 288, 360
    cx, top, side = fr
    dm = info.get("domain", "")
    id_ = name.split("@")[0]
    if id_ in WHOLE or ("head" not in info and id_ not in BUST) or name.startswith("seed_"):
        bx, by, bw, bh = info["box"]
        w = max(bw * 1.08, bh * 1.12 * W / H)
        h = w * H / W
        x0, y0 = bx + bw / 2 - w / 2, by + bh - h * 0.94
    else:
        w = side * (1.42 if id_ not in RIDERS else 1.5)
        if "@4" in name or "@3" in name:
            w *= 1.35
        h = w * H / W
        x0, y0 = cx - w / 2, top - h * 0.085
    fig = finish(crop(im, x0, y0, w, h, (W * 2, H * 2)))
    bg = backdrop(dm, W * 2, H * 2)
    a = fig.split()[3]
    c = RIM.get(dm, RIM[""])
    halo = a.filter(ImageFilter.GaussianBlur(26))
    glow = Image.new("RGB", bg.size, c)
    bg = Image.composite(Image.blend(bg, glow, 0.62), bg, halo.point(lambda v: int(v * 0.62)))
    shadow = a.filter(ImageFilter.GaussianBlur(7))
    bg = Image.composite(Image.blend(bg, Image.new("RGB", bg.size, (8, 5, 6)), 0.7), bg, shadow.point(lambda v: int(v * 0.55)))
    bg = bg.convert("RGBA")
    bg.alpha_composite(fig)
    arr = np.asarray(bg.convert("RGB"), float)
    v = np.linspace(0, 1, H * 2)[:, None, None]
    u = np.linspace(-1, 1, W * 2)[None, :, None]
    foot = 1 - 0.80 * np.clip((v - 0.62) / 0.38, 0, 1) ** 1.25          # the name and the stars stand here
    vig = 1 - 0.30 * np.clip(np.abs(u) - 0.55, 0, 1) - 0.18 * np.clip(0.12 - v, 0, 1) / 0.12
    arr = arr * foot * vig
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).resize((W, H), Image.LANCZOS)


def main():
    for d in ("portraits", "cards", "figures", "buildings"):
        os.makedirs(os.path.join(UI, d), exist_ok=True)
    names = IDS or sorted(os.path.basename(f)[:-4] for f in glob.glob(RAW + "/*.png"))
    for name in names:
        im, info = load(name)
        bx, by, bw, bh = info["box"]
        if name.startswith("b_"):
            s = max(bw, bh) * 1.03
            b = finish(crop(im, bx + bw / 2 - s / 2, by + bh / 2 - s / 2, s, s, (288, 288)), 60)
            b.save(os.path.join(UI, "buildings", name[2:] + ".webp"), quality=90, method=6)
            continue
        fr = frame_of(name, im, info)
        cx, top, side = fr
        fn = name.replace("@", "_")
        finish(crop(im, cx - side / 2, top, side, side, (192, 192))).save(os.path.join(UI, "portraits", fn + ".png"), optimize=True)
        card(name, im, info, fr).save(os.path.join(UI, "cards", fn + ".webp"), quality=88, method=6)
        if info.get("domain", "") not in ("", "hollow") or name in ("Husk",):
            k = min(640 / bw, 880 / bh, 1.0)
            finish(crop(im, bx, by, bw, bh, (int(bw * k), int(bh * k))), 60).save(os.path.join(UI, "figures", fn + ".webp"), quality=88, method=6)
        print(name, end=" ", flush=True)
    print()


main()
