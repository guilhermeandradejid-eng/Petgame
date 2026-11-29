# Rodada 2 (cenário): folha antes/depois (vista, arena e closes de grama, pedra, chão e madeira), 1920 de largura.
import sys, os
from PIL import Image, ImageDraw, ImageFont
R = sys.argv[1] if len(sys.argv) > 1 else '.'
E = os.path.join(R, 'entrega'); C = os.path.join(R, 'out', 'closes')
linhas = [('Vista do Mirante', os.path.join(E, 'antes-r2', 'vista.png'), os.path.join(E, 'vista.png')),
          ('Arena (beauty)', os.path.join(E, 'antes-r2', 'beauty.png'), os.path.join(E, 'beauty.png'))]
for k, t in [('grama', 'Close: grama e flora'), ('pedra', 'Close: pedra (rocha e coluna talhada)'), ('chao', 'Close: chão (trilha com seixos, ardósia)'), ('madeira', 'Close: madeira (guincho, poste)')]:
    linhas.append((t, os.path.join(C, k + '_antes.png'), os.path.join(C, k + '_depois.png')))
W, H, T = 960, 540, 34
try:
    f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 20)
    fs = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 16)
except Exception:
    f = fs = ImageFont.load_default()
img = Image.new('RGB', (W * 2, (H + T) * len(linhas) + 40), (18, 20, 26))
d = ImageDraw.Draw(img)
d.text((12, 10), 'Plumbdeep v3, rodada 2 (cenário): antes (esq.) e depois (dir.). Forward+ (nível PC), mesma câmera e mesmo quadro.', fill=(230, 230, 230), font=fs)
y = 40
for (t, a, b) in linhas:
    d.text((12, y + 7), t + '  |  antes', fill=(200, 200, 200), font=f)
    d.text((W + 12, y + 7), t + '  |  depois', fill=(240, 210, 150), font=f)
    for i, p in enumerate((a, b)):
        im = Image.open(p).convert('RGB').resize((W, H), Image.LANCZOS)
        img.paste(im, (i * W, y + T))
    y += H + T
out = os.path.join(E, 'cenario_antes_depois.png')
img.save(out)
print(out, img.size)
