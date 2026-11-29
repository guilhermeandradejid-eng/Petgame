# Rodada 1: monta efeitos.png / efeitos_compat.png (quadros do motor com os heróis v3 e as armas reais),
# ataques.png (poses-chave + fichas, a partir dos quadros de ataques.mp4 e dos contatos registrados no log) e
# clip_folha.png (quadros-chave do clipe).
import sys, os, re, json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'personagens'))
from PIL import Image, ImageDraw
from pagina import pagina, F3

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
O = os.path.join(R, 'out', 'r1')
E = os.path.join(R, 'entrega')

def grade(ims, cols, W=2400, rot=None):
    w = W // cols
    h = int(w * 9 / 16)
    rows = (len(ims) + cols - 1) // cols
    out = Image.new('RGB', (W, rows * h), (35, 38, 46))
    for i, im in enumerate(ims):
        im = Image.open(im).convert('RGB') if isinstance(im, str) else im
        out.paste(im.resize((w, h), Image.LANCZOS), ((i % cols) * w, (i // cols) * h))
    return out

NOMES = ['visgo', 'corrente', 'descendente', 'escudo', 'estalo', 'flecha', 'esmagamento', 'bencao', 'prumo', 'morte']
ROT = {'visgo': 'Visgo: casca de resina translúcida (a Maga aparece dentro)', 'corrente': 'A Corrente na poça (pico)',
       'descendente': 'Golpe descendente: contato na lâmina real, rastro do osso', 'escudo': 'Pancada de escudo: o Guarda desmonta',
       'estalo': 'Faísca (Maga): o cristal do cajado', 'flecha': 'Tiro carregado (Arqueira)', 'esmagamento': 'Esmagamento (Clérigo): anel sob a maça',
       'bencao': 'Bênção: runas em sequência e pilares', 'prumo': 'O Prumo passado de mão em mão', 'morte': 'Morte do Guarda: tinta e erosão'}
for modo, saida, tit in (('fplus', 'efeitos.png', 'PC (Forward+)'), ('compat', 'efeitos_compat.png', 'iPhone (Compatibility)')):
    fs = []
    for i, n in enumerate(NOMES):
        p = os.path.join(O, 'ef', '%s_%d_%s.png' % (modo, i, n))
        if os.path.exists(p):
            fs.append((p, ROT[n]))
    if not fs:
        continue
    faixas = []
    for k in range(0, len(fs), 2):
        par = fs[k:k + 2]
        faixas.append((grade([p for p, _ in par], 2), '  |  '.join(t for _, t in par), None))
    pagina('Efeitos v3, rodada 1, %s: os heróis novos com as armas reais, no quadro de contato' % tit,
           'Fumaça curta e iluminada (no máximo 8 sopros, 18-24 quadros), bênção aditiva com runas, pilares de cone com fresnel, cascatas em fita, flash que guarda a forma; quadros tirados da arena e da cena de ataques no motor.',
           faixas, os.path.join(E, saida))

# ---------------------------------------------------------------- ataques.png
fichas = json.load(open(os.path.join(R, 'proj', 'assets', 'fichas3.json')))
log = open(os.path.join(O, 'atq_run.log')).read() if os.path.exists(os.path.join(O, 'atq_run.log')) else ''
cont = [(int(a), int(b), c, d) for a, b, c, d in re.findall(r'CONTATO real=(\d+) historia=(\d+) (\w+) (\w+)', log)]
Q = os.path.join(O, 'atq')
def q(i):
    i = max(0, min(i, len([f for f in os.listdir(Q) if f.endswith('.png')]) - 1))
    return os.path.join(Q, 'q%08d.png' % i)
def tabela(nome, acoes):
    linhas = []
    for a in acoes:
        f = fichas.get(nome, {}).get(a)
        if not f:
            continue
        linhas.append('%-14s antecipação %2d  ·  ativo %d-%d  ·  contato q%d  ·  hit-stop %d  ·  cancelamento q%d  ·  câmera lenta %d  ·  tremor %.2f (%s)  ·  avanço %.2f m'
                      % (a, f['antecipacao'][1], f['ativo'][0], f['ativo'][1], f['contato'], f['hitstop'], f['cancelamento'], f['camera_lenta'], f['tremor'], f['peso'], f.get('avanco', 0)))
    im = Image.new('RGB', (2400, 12 + 26 * len(linhas)), (35, 38, 46))
    d = ImageDraw.Draw(im)
    for i, l in enumerate(linhas):
        d.text((20, 6 + 26 * i), l, font=F3, fill=(214, 206, 192))
    return im
faixas = []
def por(heroi):
    return [c for c in cont if c[2] == heroi]
cav = por('cavaleiro'); arq = por('arqueira'); mag = por('maga'); cle = por('clerigo')
if cav:
    fr = [cav[0][0] - 6, cav[0][0], cav[2][0] - 8, cav[2][0], cav[3][0] - 3, cav[3][0] + 1, cav[3][0] + 20, cav[3][0] + 40]
    faixas.append((grade([q(i) for i in fr], 4), 'CAVALEIRO: antecipação segurada com o peso atrás, passo de avanço, contato no corpo do alvo; golpe descendente com 10 quadros no alto; pancada de escudo com investida de 0,5 m', None))
    faixas.append((tabela('cavaleiro', ['ataque1', 'ataque2', 'ataque3', 'escudo']), None, None))
if arq:
    fr = [arq[-1][0] - 60, arq[-1][0] - 40, arq[-1][0] - 22, arq[-1][0] - 2]
    faixas.append((grade([q(i) for i in fr], 4), 'ARQUEIRA: tiro carregado com a câmera sobre o ombro na carga (corta para a câmera de jogo na soltura)', None))
    faixas.append((tabela('arqueira', ['ataque2', 'ataque1', 'tiro_carregado']), None, None))
if mag:
    fr = [mag[0][0] - 5, mag[0][0] + 1, mag[-1][0] - 20, mag[-1][0] + 4]
    faixas.append((grade([q(i) for i in fr], 4), 'MAGA: faísca e revés saindo do cristal do cajado (a Corrente na poça está no efeitos.png e no clipe)', None))
    faixas.append((tabela('maga', ['ataque1', 'ataque2', 'ataque3']), None, None))
if cle:
    fr = [cle[0][0] - 8, cle[0][0], cle[2][0] - 10, cle[2][0] + 1]
    faixas.append((grade([q(i) for i in fr], 4), 'CLÉRIGO: maçada com 5 quadros no alto e passo; esmagamento com a carga segurada 10 quadros e a cabeça da maça no alvo', None))
    faixas.append((tabela('clerigo', ['ataque1', 'ataque2', 'ataque3', 'bencao']), None, None))
if faixas:
    pagina('Ataques v3, rodada 1: peso (quadril lidera, passo, antecipação segurada) e contato de verdade',
           'Quadros de ataques.mp4 (Forward+, 60 fps). Contatos registrados no log da cena: %d. O quadro de contato, o hit-stop, o flash, a faísca, o tremor e a reação aditiva do alvo saem juntos.' % len(cont),
           faixas, os.path.join(E, 'ataques.png'))

# ---------------------------------------------------------------- clip_folha.png
QC = os.path.join(O, 'clip')
clog = open(os.path.join(O, 'clip_run.log')).read() if os.path.exists(os.path.join(O, 'clip_run.log')) else ''
cc = [int(a) for a, b in re.findall(r'CONTATO real=(\d+) historia=(\d+) cavaleiro', clog)]
sel = [58, 80, 112]
if len(cc) >= 3:
    sel += [cc[0] - 6, cc[2] - 10, cc[2] + 2]
sel += [306, 312, 334, 352, 400, 440]
labs = ['Visgo', 'Visgo: Maga dentro', 'a Corrente', 'corte: antecipação', 'descendente: no alto', 'descendente: contato', 'pancada de escudo',
        'o elmo voa', 'bênção', 'o Prumo', 'câmera de jogo', 'tiro na isca']
ims = [os.path.join(QC, 'q%08d.png' % i) for i in sel if os.path.exists(os.path.join(QC, 'q%08d.png' % i))]
if ims:
    g = grade(ims, 6, W=2560)
    pagina('Clipe-assinatura, rodada 1: quadros-chave', 'A Poça sob a Cascata (Forward+, 1280x720, 60 fps).', [(g, '  ·  '.join(labs[:len(ims)]), None)],
           os.path.join(E, 'clip_folha.png'), W=2560)
