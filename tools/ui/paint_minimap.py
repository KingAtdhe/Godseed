#!/usr/bin/env python3
"""Tones the render of tools/ui/render_minimap.gd for the small map: clearer lands, a deep calm sea, a bright shore line.
python3 tools/ui/paint_minimap.py <minimap_raw.png> [art/ui/skin/minimap.png]"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd
im = Image.open(sys.argv[1]).convert("RGB")
s = min(im.size)
im = im.crop(((im.width - s) // 2, (im.height - s) // 2, (im.width + s) // 2, (im.height + s) // 2)).resize((768, 768), Image.LANCZOS)
a = np.asarray(im, float) / 255
water = (a[..., 2] > a[..., 0] * 1.18) & (a[..., 2] > 0.18)
lab, n = nd.label(nd.binary_opening(~water, iterations=3))
isle = nd.binary_dilation(lab == lab[384 + 150, 384], iterations=3)      # the island is what the ring road stands on; clouds and rocks are sea
isle = nd.binary_fill_holes(isle)
sea = nd.gaussian_filter((~isle).astype(float), 1.0)
land = np.clip(nd.gaussian_filter(a, (0.8, 0.8, 0)), 0, 1) ** 0.88
l = land.mean(-1, keepdims=True)
land = np.clip(l + (land - l) * 1.08, 0, 1)
land = np.clip((land - 0.02) * 1.12, 0, 1)
d = nd.distance_transform_edt(sea > 0.5)
deep = np.array([0.055, 0.165, 0.255])
shoal = np.array([0.17, 0.42, 0.50])
k = np.exp(-d / 26.0)[..., None]
water = deep * (1 - k) + shoal * k
out = land * (1 - sea[..., None]) + water * sea[..., None]
edge = np.exp(-((d - 2.0) / 1.8) ** 2) * (d > 0)
out = out * (1 - 0.5 * edge[..., None]) + np.array([0.86, 0.86, 0.74]) * 0.5 * edge[..., None]
o = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).resize((384, 384), Image.LANCZOS)
o.save(sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "../../art/ui/skin/minimap.png"))
