"""Makes the app icon files in art/ui/app_icon from a cut-out render of the Ember Seed (tests/probes/app_icon_probe.gd).
python3 tools/textures/app_icon.py seed.png"""
import sys
import numpy as np
from PIL import Image, ImageFilter

OUT = "art/ui/app_icon/"
S = 1296   # 3x the 432 px adaptive layers; phones show the middle 2/3 of them, cut to a circle or a rounded square


def background():
    y, x = np.mgrid[0:S, 0:S] / (S - 1) - 0.5
    d = np.hypot(x, y - 0.02)
    stops = [0, 0.14, 0.27, 0.40, 0.75]
    cols = np.array([(120, 190, 215), (62, 130, 170), (30, 76, 118), (18, 40, 76), (9, 18, 40)], float)
    img = np.stack([np.interp(d, stops, cols[:, i]) for i in range(3)], -1)
    a = np.arctan2(y - 0.02, x)
    img *= (1 + 0.10 * np.cos(a * 14) * np.clip((d - 0.08) * 5, 0, 1))[..., None]   # faint rays
    return Image.fromarray(np.clip(img, 0, 255).astype("uint8"))


seed = Image.open(sys.argv[1]).convert("RGBA")
seed = seed.crop(seed.getbbox())
k = S * 0.53 / max(seed.size)
seed = seed.resize((round(seed.width * k), round(seed.height * k)), Image.LANCZOS)
fg = Image.new("RGBA", (S, S))
at = ((S - seed.width) // 2, (S - seed.height) // 2 - round(S * 0.012))
mask = Image.new("L", (S, S))
mask.paste(seed.getchannel("A"), at)
dark = mask.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(16)).point(lambda v: int(v * 0.75))
fg.paste((24, 8, 10, 255), (0, 0), dark)
fg.alpha_composite(seed, at)
bg = background()
bg.resize((432, 432), Image.LANCZOS).save(OUT + "icon_bg.png")
fg.resize((432, 432), Image.LANCZOS).save(OUT + "icon_fg.png")
full = bg.convert("RGBA")
full.alpha_composite(fg)
m = S // 6
full = full.crop((m, m, S - m, S - m)).convert("RGB")
full.resize((192, 192), Image.LANCZOS).save(OUT + "icon_192.png")
full.resize((512, 512), Image.LANCZOS).save(OUT + "icon.png")   # the project's icon; also the size stores ask for
