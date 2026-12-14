#!/usr/bin/env python3
"""Tame shiny metal on city models. The Mobile renderer has no reflection probes in the city, so a smooth, fully
metallic surface (Tripo's gold domes) mirrors the dark sky and reads as a black blob. This softens metal in the ORM
map inside the GLB: metallic scaled down, roughness raised where there was metal. The 1024 px source ORM
(art/city/<b>/textures/T_*_ORM.png) is never changed; the result is written at 512 px (the in-GLB ORM size).

    python3 tools/textures/tame_metal.py art/city/academy/SM_CityAcademyGrand.glb [...]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from colour_match import write_into_glb  # noqa: E402

METAL_K = 0.35     # metallic multiplier
ROUGH_MIN = 0.55   # roughness floor on metal texels
SIZE = 512


def tame(glb: Path) -> None:
    name = "T_" + glb.stem[3:] + "_ORM"
    src = glb.parent / "textures" / (name + ".png")
    a = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255.0
    metal = a[..., 2]
    w = np.clip(metal * 2.0, 0.0, 1.0)  # how much of a metal texel this is
    a[..., 1] = a[..., 1] * (1 - w) + np.maximum(a[..., 1], ROUGH_MIN) * w
    a[..., 2] = metal * METAL_K
    im = Image.fromarray((a * 255 + 0.5).astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS)
    print(glb, "tamed" if write_into_glb(glb, name, im) else "NO ORM IMAGE FOUND")


if __name__ == "__main__":
    for p in sys.argv[1:]:
        tame(Path(p))
