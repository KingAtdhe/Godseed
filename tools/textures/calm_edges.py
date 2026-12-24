#!/usr/bin/env python3
"""Worn edges that whisper (24 Dec 2026): round 48 painted a pale rub on every edge; on black armour, dark cloaks and grey tails it became
a drawing in white lines. This takes thin pale lines (narrower than --width texels, brighter than what lies round them and nearly
without colour) back towards their surroundings; gold trims, eyes, painted signs and broad light parts stay. Colour maps only.
  python3 tools/textures/calm_edges.py [--much .6] [--width 5] model.glb ..."""
import argparse, os, cv2, numpy as np
from reatlas import read_glb, write_glb, decode


def calm(im, much, width, gold=False):
    c = im[..., :3].astype(np.float32) / 255; L = c @ np.array([.11, .59, .30], 'f4'); k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (width * 2 + 1,) * 2)
    base = cv2.GaussianBlur(cv2.morphologyEx(L, cv2.MORPH_OPEN, k), (0, 0), width * .5); over = np.clip(L - base - .05, 0, 1); sat = (c.max(2) - c.min(2)) / np.maximum(c.max(2), .05)
    grey = np.clip((.34 - sat) / .16, 0, 1); dark = np.clip((.55 - base) / .3, 0.25, 1); L2 = L - over * much * grey * dark; out = c * (L2 / np.maximum(L, 1e-3))[..., None]
    
    if gold:      # cream trims become old gold
        yel = np.clip((c[..., 2] - c[..., 0]) / np.maximum(c[..., 2], .05) * 4 - .5, 0, 1) * np.clip((L - .5) / .2, 0, 1) * np.clip((c[..., 1] / np.maximum(c[..., 2], .05) - .72) / .1, 0, 1); out *= 1 - yel[..., None] * (1 - np.array([.20, .58, .82], 'f4'))
    r = im.copy(); r[..., :3] = np.round(np.clip(out, 0, 1) * 255); return r, float((over * grey * dark)[L > 0].mean())


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('--much', type=float, default=.6); ap.add_argument('--width', type=int, default=5); ap.add_argument('--gold', action='store_true'); ap.add_argument('--sheet'); ap.add_argument('glb', nargs='+'); a = ap.parse_args()
    for p in a.glb:
        j, b = read_glb(p); v = {}; s = []
        for m in j.get('materials', []):
            t = m.get('pbrMetallicRoughness', {}).get('baseColorTexture')
            if not t: continue
            bv, im = decode(j, b, t['index'])
            if im.ndim < 3 or bv in v: continue
            r, x = calm(im, a.much, max(2, round(a.width * im.shape[0] / 1024)), a.gold); v[bv] = cv2.imencode('.png', r, [cv2.IMWRITE_PNG_COMPRESSION, 7])[1].tobytes(); s.append(round(x * 100, 1))
            if a.sheet: cv2.imwrite(a.sheet, np.concatenate([im[..., :3], r[..., :3]], 1))
        write_glb(p + '.tmp', j, b, v, {}); os.replace(p + '.tmp', p); print(os.path.basename(p), s)
