# Monta entrega/modelo.png (folha de modelo v3c) a partir das faixas renderizadas no motor (out3/folha/).
import sys
from PIL import Image, ImageDraw, ImageFont
D = sys.argv[1]; OUT = sys.argv[2]

def fonte(s, bold=True, serif=True):
    nome = ('DejaVuSerif-Bold' if serif else 'DejaVuSans-Bold') if bold else 'DejaVuSans'
    return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/%s.ttf' % nome, s)

F1, F2, F3 = fonte(34), fonte(20, serif=False), fonte(18, False, False)
W = 2400
BG = (35, 38, 46); FAIXA = (58, 46, 72); TXT = (236, 228, 214)

linhas = [
    ('a', 'CAVALEIRO (tanque): elmo de viseira erguida com NASAL, crista alta e pluma, rosto de cera talhada, gibão vinho acolchoado sob peitoral e ombreiras, espada larga 1,35x, '
          'escudo redondo de carvalho com aro de ferro, cravos e o prumo da guilda  |  ARQUEIRA (distância): capuz curto de ponta caída 1,3x com franja ruiva em massas, capinha de lã, '
          'trança ruiva, sardas, arco longo maior que ela, aljava de couro de boi',
     ['frente', '3/4', 'perfil', 'frente', '3/4', 'perfil']),
    ('b', 'MAGA (controle, Estalo): chapéu pontudo largo de ponta QUEBRADA 1,3x, mechas cinza-lilás em massas (valor 0,45), olho caído, manto índigo com barra bordada de ouro velho, '
          'cajado retorcido com cristal aceso preso por garras  |  CLÉRIGO (suporte): tonsura e barba em massas grandes, olho fundo, hábito pardo, tabardo creme com o sigilo '
          'do prumo, cota de malha, maça flangeada 1,2x e lanterna sagrada 1,6x erguida',
     ['frente', '3/4', 'perfil', 'frente', '3/4', 'perfil']),
    ('c', 'INIMIGOS (magenta = perigo): AFOGADO DE THESSIMOR (comum, morto-vivo do reino engolido)  |  LANTERNEIRO CEGO (cinza-carne com veias magenta; anda de quatro, '
          'isca de luz que atrai heróis)  |  GUARDA AFUNDADO (elite blindado, 1,35 m, cutelo de duas mãos; o elmo e a ombreira se soltam na morte)',
     ['frente', '3/4', 'frente', '3/4', 'frente', '3/4']),
    ('d', 'Costas e vista alta: aljava, capuz, chapéu e escudo leem de cima', ['costas', 'cima'] * 4),
    ('j', 'Recorte da câmera de jogo (46°, 16 m): heróis e inimigos à luz da caverna, com a lanterna de cada herói acesa',
     ['Cavaleiro', 'Arqueira', 'Maga', 'Clérigo', 'Afogado', 'Lanterneiro', 'Guarda']),
    ('e', 'Poses-chave de locomoção (60 fps): respira, andar (contato, passagem), corrida (voo)',
     ['respira', 'contato', 'passagem', 'corrida', 'respira', 'contato', 'passagem', 'corrida', 'passagem', 'corrida']),
    ('f', 'Clérigo andando; bloqueio (Cavaleiro); recepção do Prumo (pega no alto, congela 4 q); bênção; reações (dano, queda)',
     ['contato', 'passagem', 'corrida', 'bloqueio', 'recepção', 'recepção', 'recepção', 'bênção', 'dano', 'queda']),
    ('g', 'Inimigos: andar, telegrafia (garras e mandíbula, isca inflada, cutelo erguido) e ataque; o Guarda DESMONTA (cai de joelhos)',
     ['manca', 'telegrafia', 'bote', 'rasteja', 'telegrafia', 'mordida', 'telegrafia', 'cutelada', 'morte']),
]

blocos = []
for k, t, labs in linhas:
    im = Image.open('%s/%s.png' % (D, k)).convert('RGB')
    if im.width != W:
        im = im.resize((W, int(im.height * W / im.width)), Image.LANCZOS)
    blocos.append((im, t, labs))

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

# silhueta: preto chapado na câmera de jogo (o fundo branco vira cinza claro)
s = Image.open('%s/s.png' % D).convert('L')
s = s.resize((W, int(s.height * W / s.width)))
s = s.point(lambda v: 30 if v < 128 else 222).convert('RGB')

tmp = ImageDraw.Draw(Image.new('RGB', (10, 10)))
H = 90
for im, t, labs in blocos:
    H += 14 + 30 * len(quebra(tmp, t, F2, W - 40)) + im.height + 34
H += 14 + 30 + s.height + 34 + 20
out = Image.new('RGB', (W, H), BG)
d = ImageDraw.Draw(out)
d.text((24, 22), 'Plumbdeep v3: a Guilda do Prumo e o que mora no abismo  ·  folha de modelo, rodada 2b (motor, Forward+)', font=F1, fill=TXT)
d.text((24, 64), 'Corpo contínuo com skinning (pesos suaves 2-4 ossos, ossos de volume, blend shapes de rosto), atlas pintado por herói, '
       'contorno de casca invertida, cor do jogador só no acento', font=F3, fill=(190, 184, 176))
y = 90
for im, t, labs in blocos + [(s, 'Teste de silhueta: preto chapado na câmera de jogo — escudo redondo, arco longo, chapéu pontudo, maça e lanterna; '
                                   'curvado de garras, rastejante de isca, blindado de cutelo', None)]:
    ls = quebra(d, t, F2, W - 40)
    d.rectangle([0, y, W, y + 14 + 30 * len(ls)], fill=FAIXA)
    for i, l in enumerate(ls):
        d.text((20, y + 8 + 30 * i), l, font=F2, fill=TXT)
    y += 14 + 30 * len(ls)
    out.paste(im, (0, y))
    if labs:
        n = len(labs)
        for i, l in enumerate(labs):
            cx = (i + 0.5) * W / n
            d.text((cx - d.textlength(l, font=F3) / 2, y + im.height + 6), l, font=F3, fill=(214, 206, 192))
    y += im.height + 34
out = out.crop((0, 0, W, y + 10))
out.save(OUT, optimize=True)
print(OUT, out.size)
