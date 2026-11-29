# folha.py pasta_celulas saida.png titulo : monta a folha 9 x 3 (antecipação, pico, decaimento) com rótulos
import sys, os
from PIL import Image, ImageDraw, ImageFont
pasta, out, titulo = sys.argv[1], sys.argv[2], sys.argv[3]
LINHAS = [("corrente", "a  Corrente: poça eletrificada", [-6, 2, 34]),
          ("visgo", "b  Visgo: flecha de resina no aliado e choque isolado", [-6, 3, 76]),
          ("espada", "c1 Cavaleiro: golpe descendente (3º do combo)", [-5, 0, 9]),
          ("escudo", "c2 Cavaleiro: pancada de escudo", [-2, 1, 14]),
          ("flecha", "c3 Arqueira: tiro carregado", [-14, 0, 9]),
          ("estalo", "c4 Maga: raio do cristal do cajado", [-6, 1, 12]),
          ("maca", "c5 Clérigo: maça esmagadora", [-4, 1, 16]),
          ("bencao", "c6 Clérigo: bênção, cura e chão consagrado", [-10, 3, 44]),
          ("prumo", "d  Prumo voando e recepção", [-12, 0, 12]),
          ("esporos", "e  esporos / Respiração do abismo", [-30, 8, 90]),
          ("chama", "f  vela/lanterna + geodo aceso", [-8, 3, 40]),
          ("goteira", "g  goteira: jorro, respingo, névoa", [-12, 3, 50]),
          ("morte", "h  morte: tinta e fuligem", [0, 30, 70])]
COLS = ["antecipação", "pico", "decaimento"]
ex = Image.open(os.path.join(pasta, "corrente_2.png")); W, H = ex.size
LW, TH = 300, 110
F = Image.new("RGB", (LW + W * 3, TH + H * len(LINHAS)), (14, 16, 22))
d = ImageDraw.Draw(F)
try:
    I = "/usr/share/fonts/opentype/inter/"; fb = ImageFont.truetype(I + "Inter-SemiBold.otf", 34); fs = ImageFont.truetype(I + "Inter-Medium.otf", 24); ft = ImageFont.truetype(I + "Inter-Regular.otf", 21)
except Exception:
    fb = fs = ft = ImageFont.load_default()
d.text((20, 18), titulo, fill=(230, 232, 240), font=fb)
for j, c in enumerate(COLS):
    d.text((LW + j * W + 16, 66), c, fill=(200, 205, 215), font=fs)
for i, (n, rot, ks) in enumerate(LINHAS):
    y = TH + i * H
    d.text((16, y + 20), rot, fill=(225, 228, 235), font=ft) if len(rot) < 22 else None
    if len(rot) >= 22:
        a, b = rot.split(" ", 2)[0:2], rot.split(" ", 2)[2]
        d.text((16, y + 20), " ".join(a), fill=(225, 228, 235), font=fs)
        words = b.split(" "); line = ""; yy = y + 58
        for w in words:
            if len(line + " " + w) > 22:
                d.text((16, yy), line.strip(), fill=(190, 195, 205), font=ft); yy += 28; line = ""
            line += " " + w
        d.text((16, yy), line.strip(), fill=(190, 195, 205), font=ft)
    for j, k in enumerate(ks):
        p = os.path.join(pasta, f"{n}_{k}.png")
        if os.path.exists(p):
            F.paste(Image.open(p).convert("RGB"), (LW + j * W, y))
        d.text((LW + j * W + 10, y + H - 34), f"k = {k:+d}", fill=(240, 240, 240), font=ft)
F.save(out)
print(out, F.size)
