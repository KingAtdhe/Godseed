"""compare_sheet.py <out.png> <hi_dir> <lo_dir> pairs...  where each pair is hiName=loName.
Row per asset: high 3/4 | low front | low 3/4 | low back."""
import sys
from PIL import Image, ImageDraw
out, hd, ld, pairs = sys.argv[1], sys.argv[2], sys.argv[3], [p.split('=') for p in sys.argv[4:]]
W = 300
sheet = Image.new('RGB', (W * 4, (W + 22) * len(pairs)), (28, 28, 28)); d = ImageDraw.Draw(sheet)
for r, (h, l) in enumerate(pairs):
    y = r * (W + 22)
    d.text((6, y + 5), f'{l}   (left: original high-poly  |  right: game-ready low-poly front / 3/4 / back)', fill=(240, 240, 240))
    ims = [f'{hd}/{h}_34.png', f'{ld}/{l}_front.png', f'{ld}/{l}_34.png', f'{ld}/{l}_back.png']
    for c, p in enumerate(ims):
        sheet.paste(Image.open(p).convert('RGB').resize((W, W)), (c * W, y + 22))
sheet.save(out)
