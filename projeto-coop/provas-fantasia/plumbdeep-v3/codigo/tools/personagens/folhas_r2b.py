# Rodada 2b: monta closes.png, cores.png, texturas.png e deformacao.png a partir dos renders de folhas_r2b.sh (out/r2b/f).
import sys, os, json, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw
from pagina import pagina, F3

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
F = os.path.join(R, 'out', 'r2b', 'f')
E = os.path.join(R, 'entrega')
A = os.path.join(E, 'antes-r2b')
WICK = os.path.join(R, '..', 'provas-fantasia3', 'caravana', 'entrega', 'modelo.png')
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
fat_antes = antes.crop((0, 172, 2240, 732))       # a faixa "DEPOIS" da entrega anterior (mesmo enquadramento)
depois = lado([os.path.join(F, 'close_%d.png' % i) for i in range(4)], 2240, 560)
tres = Image.open(os.path.join(F, 'close3m.png')).convert('RGB')
faixas = [(depois, 'DEPOIS (r2b): pele sem luz nem oclusão assadas na textura (a forma vem da rampa de 3 tons do shader), rubor pequeno e definido nas maçãs; cabelo e barba em MASSAS grandes (seção em lente, raiz escura -> ponta clara, oclusão entre as massas) sem brilho de borda nem especular; aço com amassados grandes e esparsos (relevo 0,12) e desgaste claro nas quinas; Maga com cabelo de valor 0,45 e sombra lilás', HER),
          (fat_antes, 'ANTES (r2): manchas laranja e rosadas borradas no rosto, aço que lia como gotas d\'água, barba e cabelo em cunhas com brilho de borda (madeira envernizada), cabelo da Maga quase branco sob o cristal', HER)]
if os.path.exists(WICK):
    wk = Image.open(WICK).convert('RGB')
    w0 = wk.crop((0, 100, 2400, 880))
    faixas.append((w0.resize((2240, int(780 * 2240 / 2400)), Image.LANCZOS), 'REFERÊNCIA (Wickwain, que o usuário aprovou): o padrão de acabamento que buscamos (cera talhada, olhos de botão, materiais pintados e foscos)', None))
faixas.append((tres, 'A 3 m, na luz das lanternas (câmera de jogo próxima). Da esquerda: Cavaleiro, Arqueira, Maga, Clérigo', None))
pagina('Rosto e busto em luz de caverna (fria de cima + quente da lanterna): rodada 2b contra a rodada 2',
       'Render do motor, Forward+ (SSAO, sombra, OmniLight da lanterna do cinto, cristal e lanterna sagrada). Mesma luz e mesmo enquadramento da folha anterior. Pescoço largo e rosto quadrado ficaram para depois (pedido do usuário).',
       faixas, os.path.join(E, 'closes.png'), W=2240)

# ---------------------------------------------------------------- cores
fx = []
for w, n in zip(['cavaleiro', 'arqueira', 'maga', 'clerigo'], HER):
    fx.append((os.path.join(F, 'cores_%s.png' % w), '%s com as 4 cores de jogador (âmbar, cobalto, ciano, carmim): o figurino não muda, só o acento (pluma, penas, fita, estola) e o anel' % n, None))
fx.append((os.path.join(F, 'cores_jogo.png'), 'Câmera de jogo: dois jogadores da MESMA classe lado a lado continuam distinguíveis pelo acento (nesta folha sem o anel; em jogo, o anel contínuo e fino com cunha de direção e sinal pequeno de forma, ver stress.png e beauty.png). O giz virou CARMIM (#c8323c): ΔE mínimo entre jogadores de 0,209 a 0,247 nos três modos (normal, deuteranopia, protanopia)', None))
pagina('Cores de jogador (r2b): estilo independente da cor', 'A identidade de cada herói vem do figurino (paleta própria, materiais, silhueta); a cor do jogador entra só no acento.', fx, os.path.join(E, 'cores.png'))

# ---------------------------------------------------------------- texturas
def mini(p, s=560):
    return Image.open(p).convert('RGB').resize((s, s), Image.LANCZOS)
alb = lado([mini(os.path.join(TX, '%s_albedo.png' % n)) for n in ['cavaleiro', 'arqueira', 'maga', 'clerigo']], 2240)
mapas = lado([mini(os.path.join(TX, 'cavaleiro_orm.png')), mini(os.path.join(TX, 'cavaleiro_normal.png')),
              mini(os.path.join(TX, 'clerigo_albedo.png').replace('clerigo_albedo', 'guarda_albedo')), mini(os.path.join(TX, 'isca_albedo.png'))], 2240)
closes = lado([os.path.join(F, 'tex_escudo.png'), os.path.join(F, 'tex_aco.png'), os.path.join(F, 'tex_barba.png')], 2240)
pagina('Texturas de personagem (r2b): atlas pintado por código (2048 px)',
       'r2b: pele LIMPA (sem AO larga nem luz assada; só cavidade fina e rubor pequeno), cabelo em massas com degradê raiz->ponta, aço com amassados grandes e esparsos (relevo 0,12), desgaste claro nas quinas pela curvatura e sujeira nas cavidades; luz assada só como toque leve no pano e no couro. UV por projeção inteligente, AO/cavidade/curvatura assadas, normal map.',
       [(alb, 'Albedo de cada herói', HER),
        (mapas, 'Cavaleiro: ORM (R oclusão, G rugosidade, B metal) e normal; albedo do Guarda Afundado (ferrugem) e do Lanterneiro (cinza-carne com veias magenta)', ['ORM', 'normal', 'Guarda: albedo', 'Lanterneiro: albedo']),
        (closes, 'Close no motor: madeira do escudo com tinta lascada contínua e cravos | aço fosco com amassados esparsos e quinas gastas | barba e tonsura em massas grandes', ['escudo', 'aço', 'barba em massas'])],
       os.path.join(E, 'texturas.png'), W=2240)

# ---------------------------------------------------------------- deformação
rel = []
for f in ['teste_def.log']:
    p = os.path.join(R, 'out', 'r2b', f)
    if os.path.exists(p):
        for l in open(p):
            m = re.match(r'(\w+) (\w+) quadros (\d+) falhas (\d+)', l)
            if m:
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
pagina('Deformação (r2b): corpo contínuo com skinning e teste automático de interseção',
       'Argila sem textura. Pesos suaves de 2 a 4 ossos, ossos de volume assados e corretivas por ângulo. Na r2b o braço do arco abriu 9° na pose de base e os golpes do Cavaleiro ganharam rotação de quadril (25-35° contra na antecipação, 40° no contato); o teste mostra o que ainda cruza.',
       [(os.path.join(F, 'def_a.png'), 'Cotovelo ~130° e ombro (Arqueira puxando) | estocada com joelhos a 90-110° (Cavaleiro, golpe descendente) | braços erguidos (recepção) | agachamento fundo (Clérigo, esmagamento)', ['arqueira: puxada', 'cavaleiro: estocada', 'cavaleiro: braços erguidos', 'clérigo: agachamento']),
        (os.path.join(F, 'def_b.png'), 'Lanterna sagrada erguida (fora da cabeça) | bloqueio com escudo alto | Maga na carga | Arqueira na soltura', ['clérigo: bênção', 'cavaleiro: bloqueio', 'maga: carga', 'arqueira: soltura']),
        (juntas, 'Closes de junta: cotovelo, joelho da frente na estocada, ombro erguido, quadril no agachamento', ['cotovelo', 'joelho', 'ombro', 'quadril']),
        (tab, 'Resultado do teste por ação (ação falhas/quadros amostrados)', None)],
       os.path.join(E, 'deformacao.png'))
