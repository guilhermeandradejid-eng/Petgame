# Página de entrega: título + faixas (imagem, legenda, rótulos sob cada figura). Uso como módulo.
from PIL import Image, ImageDraw, ImageFont
def fonte(s, bold=True, serif=True):
    nome = ('DejaVuSerif-Bold' if serif else 'DejaVuSans-Bold') if bold else 'DejaVuSans'
    return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/%s.ttf' % nome, s)
F1, F2, F3 = fonte(34), fonte(20, serif=False), fonte(18, False, False)
BG = (35, 38, 46); FAIXA = (58, 46, 72); TXT = (236, 228, 214)

def quebra(d, t, f, larg):
    out, cur = [], ''
    for w in t.split(' '):
        n = (cur + ' ' + w).strip()
        if d.textlength(n, font=f) > larg:
            out.append(cur); cur = w
        else:
            cur = n
    out.append(cur)
    return out

def pagina(titulo, sub, faixas, out_path, W=2400):
    tmp = ImageDraw.Draw(Image.new('RGB', (10, 10)))
    fx = []
    for im, t, labs in faixas:
        if isinstance(im, str):
            im = Image.open(im).convert('RGB')
        if im.width != W:
            im = im.resize((W, int(im.height * W / im.width)), Image.LANCZOS)
        fx.append((im, t, labs))
    H = 100 + sum((14 + 30 * len(quebra(tmp, t, F2, W - 40)) if t else 0) + im.height + (34 if labs else 8) for im, t, labs in fx)
    H += 24 * 6
    out = Image.new('RGB', (W, H), BG)
    d = ImageDraw.Draw(out)
    d.text((24, 22), titulo, font=F1, fill=TXT)
    ss = quebra(d, sub, F3, W - 48)
    for i, l in enumerate(ss):
        d.text((24, 66 + 24 * i), l, font=F3, fill=(190, 184, 176))
    y = 100 + 24 * (len(ss) - 1)
    for im, t, labs in fx:
        ls = quebra(d, t, F2, W - 40) if t else []
        if ls:
            d.rectangle([0, y, W, y + 14 + 30 * len(ls)], fill=FAIXA)
        for i, l in enumerate(ls):
            d.text((20, y + 8 + 30 * i), l, font=F2, fill=TXT)
        y += (14 + 30 * len(ls)) if ls else 0
        out.paste(im, (0, y))
        if labs:
            n = len(labs)
            for i, l in enumerate(labs):
                cx = (i + 0.5) * W / n
                d.text((cx - d.textlength(l, font=F3) / 2, y + im.height + 6), l, font=F3, fill=(214, 206, 192))
        y += im.height + (34 if labs else 8)
    out = out.crop((0, 0, W, y + 6))
    out.save(out_path, optimize=True)
    print(out_path, out.size)
    return out
