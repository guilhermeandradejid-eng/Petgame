# junta_linhas.py pasta saida.png linha1,linha2,...  : contato rápido das células (3 por linha)
import sys, glob, re, os
from PIL import Image
pasta, out, rows = sys.argv[1], sys.argv[2], sys.argv[3].split(",")
fs = {r: sorted(glob.glob(os.path.join(pasta, r + "_*.png")), key=lambda x: int(re.findall(r"_(-?\d+)\.png", x)[0])) for r in rows}
W, H = Image.open(fs[rows[0]][0]).size
im = Image.new("RGB", (W * 3, H * len(rows)))
for i, r in enumerate(rows):
    for j, f in enumerate(fs[r][:3]):
        im.paste(Image.open(f).convert("RGB"), (j * W, i * H))
im.save(out)
