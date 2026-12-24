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
sea = (a[..., 2] > a[..., 0] * 1.18) & (a[..., 2] > 0.18)
sea = nd.binary_opening(sea, iterations=2)
lab, n = nd.label(sea)
keep = set(np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])) - {0}
sea = nd.gaussian_filter(np.isin(lab, list(keep)).astype(float), 1.0)
land = np.clip(a, 0, 1) ** 0.80
l = land.mean(-1, keepdims=True)
land = np.clip(l + (land - l) * 1.35, 0, 1)
land = np.clip((land - 0.10) * 1.18, 0, 1)
d = nd.distance_transform_edt(sea > 0.5)
deep = np.array([0.055, 0.165, 0.255])
shoal = np.array([0.17, 0.42, 0.50])
k = np.exp(-d / 26.0)[..., None]
water = deep * (1 - k) + shoal * k
out = land * (1 - sea[..., None]) + water * sea[..., None]
edge = np.exp(-((d - 2.0) / 1.8) ** 2) * (d > 0)
out = out * (1 - 0.5 * edge[..., None]) + np.array([0.86, 0.86, 0.74]) * 0.5 * edge[..., None]
o = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.UnsharpMask(2, 80, 1)).resize((384, 384), Image.LANCZOS)
o.save(sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "../../art/ui/skin/minimap.png"))
