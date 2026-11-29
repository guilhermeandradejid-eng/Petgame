# Rodada 1: monta closes.png, cores.png, texturas.png e deformacao.png a partir dos renders de folhas_r1.sh.
import sys, os, json, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw
from pagina import pagina, F3

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
F = os.path.join(R, 'out', 'r1', 'f')
E = os.path.join(R, 'entrega')
A = os.path.join(E, 'antes-r1')
TX = os.path.join(R, 'proj', 'assets', 'tex')

def lado(ims, W=2240, h=None):
    ims = [Image.open(i).convert('RGB') if isinstance(i, str) else i for i in ims]
    w = W // len(ims)
    h = h or int(ims[0].height * w / ims[0].width)
    out = Image.new('RGB', (W, h), (35, 38, 46))
    for k, im in enumerate(ims):
        out.paste(im.resize((w, h), Image.LANCZOS), (k * w, 0))
    return out

HER = ['Cavaleiro', 'Arqueira', 'Maga', 'Clérigo']
# ---------------------------------------------------------------- closes
antes = Image.open(os.path.join(A, 'closes.png')).convert('RGB')
fat_antes = antes.crop((0, 130, 2240, 668))       # a faixa "DEPOIS (v3c)" da entrega anterior
depois = lado([os.path.join(F, 'close_%d.png' % i) for i in range(4)], 2240, 560)
tres = Image.open(os.path.join(F, 'close3m.png')).convert('RGB')
pagina('Rosto e busto em luz de caverna (fria de cima + quente da lanterna): rodada 1 contra a v3c',
       'Render do motor, Forward+ (SSAO, sombra, OmniLight da lanterna do cinto, cristal e lanterna sagrada). Mesma luz da folha anterior; câmera um pouco mais próxima.',
       [(depois, 'DEPOIS (r1): cabeças de cera TALHADA (planos desenhados: testa, maçãs, mandíbula em cunha, nariz em cunha), sobrancelhas em placa, olho com pálpebra e formato por classe (Cavaleiro estreito, Arqueira amendoado, Maga caído, Clérigo fundo), cabelo e barba em TUFOS-CUNHA de geometria com brilho pintado (sem especular), pele sem normal fino e com teto de 0,9 na luz', HER),
        (fat_antes, 'ANTES (v3c): cabeças-bola lisas, olhos de adesivo iguais, cabelo da Maga de papel-alumínio, barba de bloco brilhante, sobrancelhas-salsicha, careca estourando', HER),
        (tres, 'A 3 m, na luz das lanternas: a mesma leitura no plano de jogo próximo (ícones exagerados: nasal e crista, ponta do capuz caída, chapéu quebrado, lanterna sagrada 1,6x). Da esquerda: Cavaleiro, Arqueira, Maga, Clérigo', None)],
       os.path.join(E, 'closes.png'), W=2240)

# ---------------------------------------------------------------- cores
fx = []
for w, n in zip(['cavaleiro', 'arqueira', 'maga', 'clerigo'], HER):
    fx.append((os.path.join(F, 'cores_%s.png' % w), '%s com as 4 cores de jogador (âmbar, cobalto, ciano, giz): o figurino não muda, só o acento (pluma, penas, fita, estola) e o anel' % n, None))
fx.append((os.path.join(F, 'cores_jogo.png'), 'Câmera de jogo: dois jogadores da MESMA classe lado a lado continuam distinguíveis (acento + anel com padrão de forma: sólido, tracejado, pontilhado, duplo). O verde virou ciano (seguro para deuteranopia)', None))
pagina('Cores de jogador (r1): estilo independente da cor', 'A identidade de cada herói vem do figurino (paleta própria, materiais, silhueta); a cor do jogador entra só no acento.', fx, os.path.join(E, 'cores.png'))

# ---------------------------------------------------------------- texturas
def mini(p, s=560):
    return Image.open(p).convert('RGB').resize((s, s), Image.LANCZOS)
alb = lado([mini(os.path.join(TX, '%s_albedo.png' % n)) for n in ['cavaleiro', 'arqueira', 'maga', 'clerigo']], 2240)
mapas = lado([mini(os.path.join(TX, 'cavaleiro_orm.png')), mini(os.path.join(TX, 'cavaleiro_normal.png')),
              mini(os.path.join(TX, 'clerigo_albedo.png').replace('clerigo_albedo', 'guarda_albedo')), mini(os.path.join(TX, 'isca_albedo.png'))], 2240)
closes = lado([os.path.join(F, 'tex_escudo.png'), os.path.join(F, 'tex_aco.png'), os.path.join(F, 'tex_barba.png')], 2240)
pagina('Texturas de personagem (r1): atlas pintado por código (2048 px)',
       'UV por projeção inteligente (ângulo 66°, margem 0,004, preenchimento por dilatação completa: sem degrau de costura no mip); AO, cavidade e curvatura assadas; lascas e emblemas por CAMPO CONTÍNUO com borda de ~1,5 texel (nada de serrilhado); normal mais forte em costuras, rebites e martelado; aço com rugosidade 0,55-0,8 em ruído médio (sem brilho molhado).',
       [(alb, 'Albedo de cada herói', HER),
        (mapas, 'Cavaleiro: ORM (R oclusão, G rugosidade, B metal) e normal; albedo do Guarda Afundado (ferrugem) e do Lanterneiro (cinza-carne com veias magenta)', ['ORM', 'normal', 'Guarda: albedo', 'Lanterneiro: albedo']),
        (closes, 'Close no motor: madeira do escudo com tinta lascada contínua e cravos | aço martelado fosco com brilho só nas quinas | barba e tonsura em tufos talhados', ['escudo', 'aço martelado', 'barba em tufos'])],
       os.path.join(E, 'texturas.png'), W=2240)

# ---------------------------------------------------------------- deformação
rel = []
for f in ['teste_def_c.log', 'teste_def_b.log']:
    p = os.path.join(R, 'out', 'r1', f)
    if os.path.exists(p):
        for l in open(p):
            m = re.match(r'(\w+) (\w+) quadros (\d+) falhas (\d+)', l)
            if m and not (f == 'teste_def_b.log' and m.group(1) == 'arqueira'):
                rel.append(m.groups())
tab = Image.new('RGB', (2400, 60 + 26 * 12), (35, 38, 46))
d = ImageDraw.Draw(tab)
d.text((20, 12), 'Teste automático (bpy: malha deformada pelo depsgraph, BVHTree.overlap entre grupos braço x cabeça, braço x tronco, saia x coxa; amostra a cada 3 quadros; falha = mais de 6 pares de triângulos cruzados)', font=F3, fill=(220, 214, 200))
por = {}
for n, a, q, fl in rel:
    por.setdefault(n, []).append('%s %s/%s' % (a, fl, q))
y = 44
for n, l in por.items():
    txt = '%s: ' % n + ', '.join(l)
    while txt:
        d.text((20, y), txt[:230], font=F3, fill=(200, 194, 182)); txt = txt[230:]; y += 24
tab = tab.crop((0, 0, 2400, y + 10))
juntas = lado([os.path.join(F, 'junta_%s.png' % k) for k in ['cot', 'joe', 'omb', 'agach']], 2400)
pagina('Deformação (r1): corpo contínuo com skinning e teste automático de interseção',
       'Argila sem textura. Pesos suaves de 2 a 4 ossos, ossos de volume assados e corretivas por ângulo. Na r1 as pegadas erguidas (lanterna sagrada, escudo no bloqueio, espada no alto, arco) saíram para fora da cabeça; o teste mostra o que ainda cruza.',
       [(os.path.join(F, 'def_a.png'), 'Cotovelo ~130° e ombro (Arqueira puxando) | estocada com joelhos a 90-110° (Cavaleiro, golpe descendente) | braços erguidos (recepção) | agachamento fundo (Clérigo, esmagamento)', ['arqueira: puxada', 'cavaleiro: estocada', 'cavaleiro: braços erguidos', 'clérigo: agachamento']),
        (os.path.join(F, 'def_b.png'), 'Lanterna sagrada erguida (fora da cabeça) | bloqueio com escudo alto | Maga na carga | Arqueira na soltura', ['clérigo: bênção', 'cavaleiro: bloqueio', 'maga: carga', 'arqueira: soltura']),
        (juntas, 'Closes de junta: cotovelo, joelho da frente na estocada, ombro erguido, quadril no agachamento', ['cotovelo', 'joelho', 'ombro', 'quadril']),
        (tab, 'Resultado do teste por ação (ação falhas/quadros amostrados)', None)],
       os.path.join(E, 'deformacao.png'))
