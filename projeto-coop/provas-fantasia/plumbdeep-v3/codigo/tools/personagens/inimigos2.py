# Inimigos v3b (dark fantasy reconhecível, mesmo padrão de acabamento dos heróis): corpo contínuo com skinning,
# atlas pintado, magenta só como sinal de perigo (olhos, isca, fenda do elmo).
#  - carnical: Afogado de Thessimor (comum) — morto-vivo do reino engolido, curvado, braços compridos de garras,
#    mandíbula caída, trapos com a faixa do reino.
#  - isca: Lanterneiro Cego (suporte) — criatura cega da caverna que anda de quatro, boca larga de agulhas e uma
#    haste na testa com a isca de luz (atrai heróis e dá fôlego aos aliados).
#  - guarda: Guarda Afundado (elite blindado) — cavaleiro morto do reino, armadura enferrujada pesada, elmo de balde
#    com fenda acesa, cutelo de duas mãos, tabardo e capa em farrapos.
import math
import numpy as np
import bmesh
from mathutils import Vector, Matrix
import sdf as S
from construtor import *
from corpo import *
from malha import loft, tube, mk, place, xform
from herois3 import V, barra, gola, capuz_sdf
from herois2 import cinto

F = np.float32
MAG = '#ff3cae'

def mats_comuns(B):
    B.mat('olho', tipo='liso', cor='#101010')
    B.mat('sobrancelha', tipo='cabelo', cor='#202020', costura=False, desgaste=0.0)
    B.mat('boca', tipo='boca', cor='#2a0e18', costura=False, sujeira=0.0, desgaste=0.0)
    B.mat('acento', tipo='acento', cor='#d6d2cc', trama=0.0018)
    B.mat('perigo', tipo='emissivo', cor=MAG, forca=1.0, costura=False, sujeira=0.0, desgaste=0.0)
    B.mat('dente', tipo='liso', cor='#d8ccb0', rough=0.5, costura=False)

def cabeca_frame(c, tilt):
    R = S.rot(tilt, 0, 0)
    def L(p):
        return A(c) + R @ A(p)
    return R, L

# ================================================================== CARNIÇAL (Afogado de Thessimor)
def carnical():
    B = Boneco('carnical', 3101)
    S_ = dict(hip=0.25, waist=0.31, chest=0.39, neck=0.455, headb=0.47, headt=0.8, shz=0.44, shw=0.13, ua=0.13, fa=0.125, hl=0.07,
              legx=0.072, knee=0.135, ankle=0.045, braco_ang=40)
    esqueleto(B, S_)
    B.info['altura'] = 0.95
    mats_comuns(B)
    B.mat('pele', tipo='pele', cor='#6a7470', blush='#4a3a48', rubor=[], rough=0.75)
    B.mat('pele_esc', tipo='pele', cor='#3a4240', rough=0.8)
    B.mat('trapo', tipo='tecido', cor='#3a4446', cor2='#2a3234', trama=0.003, remendos=0)
    B.mat('faixa', tipo='tecido', cor='#6a5a2a', cor2='#4a3e1c', trama=0.0024)
    B.mat('ferro', tipo='metal', cor='#4a4440', ferrugem=0.85, rough=0.6, cor_ferrugem='#7a3e22')
    B.mat('fungo', tipo='emissivo', cor='#6ad8c4', forca=0.35, costura=False, sujeira=0.0, desgaste=0.0)
    B.mat('unha', tipo='liso', cor='#2a2420', rough=0.5)
    B.mat('cabelo', tipo='cabelo', cor='#2a2a26', cor2='#141412')
    # corpo magro, costelas, barriga funda
    hip, wz, cz = S_['hip'], S_['waist'], S_['chest']
    B.p(lambda P: S.d_supere(P, (0, 0.01, cz), (0.12, 0.09, 0.085), 2.4), 'tronco', 'pele', 0.03)
    B.p(lambda P: S.d_ellipsoid(P, (0, 0.006, wz - 0.01), (0.085, 0.07, 0.08)), 'tronco', 'pele', 0.04)
    B.p(lambda P: S.d_ellipsoid(P, (0, 0.01, hip + 0.005), (0.1, 0.08, 0.055)), 'tronco', 'trapo', 0.04)
    pescoco(B, S_, 'pele', r=0.034)
    for s in ('L', 'R'):
        braco(B, S_, s, 'pele', 'pele', r=0.72)
        mao(B, s, 'pele', 'aberta', k=1.25)
        perna(B, S_, s, 'trapo', 'pele_esc', r=0.75, bota_k=0.85, cano=0.06)
    # garras: unhas compridas nos dedos
    for s in ('L', 'R'):
        w, a, g, p = quadro_mao(B, s)
        for o, ang in ((-0.03, -10), (0.0, 0), (0.03, 10)):
            sp = math.radians(ang)
            d = a * math.cos(sp) + g * math.sin(sp)
            b0 = w + a * 0.125 + g * o * 1.25 + d * 0.0
            pts = [b0, b0 + d * 0.035 + p * 0.01, b0 + d * 0.06 + p * 0.03]
            B.peca(tube(pts, [0.009, 0.006, 0.0015], seg_n=6), 'unha', 'hand.' + s, contorno=0.6, nome='garra')
    # cabeça de caveira afogada: crânio, órbitas fundas, maçãs, mandíbula caída (osso 'mandibula')
    c = Vector((0, -0.02, S_['headb'] + 0.155))
    R, L = cabeca_frame(c, -8)
    g = 'cabeca'
    B.p(lambda P: S.d_supere(P, L((0, 0.01, 0.02)), (0.165, 0.155, 0.15), 2.3, R), g, 'pele', 0.0)
    B.p(lambda P: S.d_ellipsoid(P, L((0, -0.06, -0.06)), (0.12, 0.1, 0.09), R), g, 'pele', 0.04)
    for sx in (-1, 1):
        B.p(lambda P, sx=sx: S.d_ellipsoid(P, L((sx * 0.07, -0.13, -0.035)), (0.048, 0.03, 0.03), R), g, 'pele', 0.02)       # maçãs
        B.p(lambda P, sx=sx: S.d_ellipsoid(P, L((sx * 0.062, -0.155, 0.03)), (0.045, 0.05, 0.042), R), g, 'pele_esc', 0.025, modo='s')  # órbitas
        B.p(lambda P, sx=sx: S.d_ellipsoid(P, L((sx * 0.155, 0.01, 0.0)), (0.02, 0.03, 0.042), R), g, 'pele', 0.01)       # orelhas
    B.p(lambda P: S.d_ellipsoid(P, L((0, -0.165, -0.0)), (0.02, 0.025, 0.03), R), g, 'pele', 0.01)                         # nariz
    B.pinta(lambda P: S.d_ellipsoid(P, L((0, -0.11, 0.035)), (0.11, 0.07, 0.04), R), 'pele_esc', 3, so=['pele'])
    # olhos: pontos magenta no fundo das órbitas
    for sx in (-1, 1):
        B.peca(place(mk('sphere', u=8, v=6), V(L((sx * 0.06, -0.128, 0.03))), (0.024, 0.012, 0.02)), 'perigo', 'head', contorno=0.0, nome='olho')   # r1: olhos 1,7x
    # mandíbula caída com dentes
    j0 = V(L((0, -0.02, -0.06))); j1 = V(L((0, -0.12, -0.15)))
    B.osso('mandibula', j0, j1, 'head')
    jaw = lambda P: np.maximum(S.d_ellipsoid(P, L((0, -0.085, -0.13)), (0.095, 0.07, 0.04), R), -S.d_ellipsoid(P, L((0, -0.09, -0.11)), (0.075, 0.055, 0.03), R))
    B.peca(sdf_bm(jaw, A(c) - 0.25, A(c) + 0.25, 0.003, 1200), 'pele', 'mandibula', contorno=1.0, nome='mandibula')
    for i in range(7):
        t = (i - 3) / 3
        for up_, z in ((1, -0.105), (-1, -0.115)):
            tp = V(L((t * 0.06, -0.15 + abs(t) * 0.035, z)))
            tb = tp + Vector((0, 0, -0.022 * up_)) if up_ > 0 else tp + Vector((0, 0, 0.018))
            B.peca(tube([tp, tb], [0.008, 0.002], seg_n=5), 'dente', 'head' if up_ > 0 else 'mandibula', contorno=0.4, nome='dente')
    # cabelo ralo molhado
    for k in range(6):
        a0 = -0.9 + k * 0.36
        p0 = V(L((math.sin(a0) * 0.12, math.cos(a0) * 0.06 + 0.04, 0.15)))
        p1 = V(L((math.sin(a0) * 0.17, math.cos(a0) * 0.1 + 0.06, 0.0)))
        p2 = V(L((math.sin(a0) * 0.16, math.cos(a0) * 0.09 + 0.08, -0.12)))
        B.peca(tube([p0, p1, p2], [0.01, 0.009, 0.003], seg_n=5, flat=0.5), 'cabelo', 'head', contorno=0.5, nome='cabelo')
    # trapos: túnica rasgada do reino com faixa, gola de ferro com elo de corrente, fungo no ombro
    rows = [(S_['chest'] + 0.06, 0.12, 0.1, 0.008), (S_['waist'], 0.12, 0.1, 0.008), (S_['hip'] - 0.02, 0.135, 0.11, 0.01), (0.14, 0.14, 0.115, 0.012)]
    tr = shell(rows, -180, 180, thick=0.009, seg=26)
    bmesh.ops.remove_doubles(tr, verts=tr.verts, dist=1e-5)
    barra(tr, 0.2, 0.035, 5.0, 0.7)
    for v in tr.verts:      # rasgo na frente
        if v.co.y < -0.08 and abs(v.co.x) < 0.04 and v.co.z > S_['waist']:
            v.co.y -= 0.0
    B.osso('trapo', Vector((0, 0.08, S_['hip'])), Vector((0, 0.1, 0.12)), 'hips')
    def peso_trapo(co, tr_):
        k = float(np.clip((S_['hip'] - co[2]) / 0.12, 0, 1))
        o = {}
        for b, w in tr_.items():
            o[b] = w * (1 - k)
        side = 'L' if co[0] > 0 else 'R'
        o['thigh.' + side] = o.get('thigh.' + side, 0) + k * 0.5
        o['trapo'] = k * 0.5
        return o
    def mat_trapo(P):
        return np.where(np.abs(P[:, 2] - (S_['waist'] + 0.03) - P[:, 0] * 0.4) < 0.025, 'faixa', 'trapo')
    B.peca(tr, mat_trapo, peso_trapo, contorno=1.0, nome='tunica')
    gola(B, S_['neck'] - 0.01, 0.07, 0.065, 0.018, 'ferro', yo=0.005)
    for i in range(4):
        cc = Vector((0.03 - i * 0.006, -0.08 - i * 0.004, S_['neck'] - 0.03 - i * 0.025))
        B.peca(place(toro(1.0, 0.3, nu=10, nv=5), cc, (0.014, 0.014, 0.017), (0, 90 * (i % 2), 0)), 'ferro', 'transfere', contorno=0.5, nome='elo')
    sh, _ = B.J('upperarm.L')
    for i, (dx, dy, dz, r) in enumerate(((0.0, 0.0, 0.05, 0.026), (0.03, 0.02, 0.035, 0.02), (-0.02, 0.025, 0.04, 0.017), (0.01, 0.04, 0.02, 0.014))):
        cc = sh + Vector((dx, dy, dz))
        B.peca(place(mk('sphere', u=10, v=6), cc + Vector((0, 0, 0.012)), (r, r, r * 0.45)), 'fungo', 'transfere', contorno=0.6, nome='fungo')
        B.peca(tube([cc + Vector((0, 0, -0.01)), cc + Vector((0, 0, 0.012))], [r * 0.35, r * 0.3], seg_n=6), 'pele_esc', 'transfere', contorno=0.4, nome='pe_fungo')
    B.marcas.append(('fn', costelas(S_)))
    corretivas(B)
    B.S = S_
    return B

def costelas(S_):
    def fn(P, N, alb, rough, metal, hgt, acc, emis, Mi, mid):
        m = (Mi == mid['pele']) & (P[:, 1] < -0.03) & (P[:, 2] > S_['waist'] - 0.02) & (P[:, 2] < S_['chest'] + 0.07) & (np.abs(P[:, 0]) < 0.11)
        z = P[:, 2]
        rib = np.abs(np.sin((z - np.abs(P[:, 0]) * 0.35) * 150)) > 0.82
        rib &= np.abs(P[:, 0]) > 0.015
        alb[m & ~rib] *= 0.78
        alb[m & rib] = alb[m & rib] * 0.85 + A((0.62, 0.66, 0.6)) * 0.15
        hgt[m & rib] += 0.8
    return fn

# ================================================================== ISCA (Lanterneiro Cego)
def isca():
    B = Boneco('isca', 3202)
    # corpo de quatro: o esqueleto humanoide com braços compridos que servem de patas dianteiras
    S_ = dict(hip=0.26, waist=0.33, chest=0.42, neck=0.49, headb=0.505, headt=0.8, shz=0.47, shw=0.14, ua=0.16, fa=0.16, hl=0.08,
              legx=0.09, knee=0.14, ankle=0.045, braco_ang=30)
    esqueleto(B, S_)
    B.info['altura'] = 0.8
    mats_comuns(B)
    # r1: cinza-carne escuro e dessaturado (nada de rosa-chiclete): ameaça, não fofura
    B.mat('pele', tipo='pele', cor='#5a5250', blush='#4a2a34', rubor=[], rough=0.7)
    B.mat('pele_esc', tipo='pele', cor='#342e30', rough=0.6)
    B.mat('barriga', tipo='pele', cor='#7a6c66', rough=0.5)
    B.mat('unha', tipo='liso', cor='#2a2024', rough=0.45)
    B.mat('gengiva', tipo='pele', cor='#6a2a3e', rough=0.4)
    hip, wz, cz = S_['hip'], S_['waist'], S_['chest']
    B.p(lambda P: S.d_ellipsoid(P, (0, 0.02, cz), (0.15, 0.13, 0.11)), 'tronco', 'pele', 0.04)
    B.p(lambda P: S.d_ellipsoid(P, (0, 0.01, wz), (0.12, 0.11, 0.09)), 'tronco', 'pele', 0.05)
    B.p(lambda P: S.d_ellipsoid(P, (0, 0.01, hip), (0.12, 0.1, 0.07)), 'tronco', 'pele', 0.04)
    B.pinta(lambda P: S.d_ellipsoid(P, (0, -0.1, wz + 0.02), (0.1, 0.05, 0.12)), 'barriga', 2, so=['pele'])
    pescoco(B, S_, 'pele', r=0.06)
    for s in ('L', 'R'):
        braco(B, S_, s, 'pele', 'pele', r=0.95)
        mao(B, s, 'pele', 'aberta', k=1.35)
        perna(B, S_, s, 'pele', 'pele_esc', r=1.1, bota_k=1.0, cano=0.05)
    for s in ('L', 'R'):
        w, a, g, p = quadro_mao(B, s)
        for o in (-0.032, 0.0, 0.032):
            b0 = w + a * 0.14 + g * o
            B.peca(tube([b0, b0 + a * 0.035 + p * 0.012, b0 + a * 0.05 + p * 0.035], [0.01, 0.007, 0.0015], seg_n=6), 'unha', 'hand.' + s, contorno=0.6, nome='garra')
    # cabeça cega: sem olhos, testa lisa e funda, bocarra de orelha a orelha com agulhas
    c = Vector((0, -0.04, S_['headb'] + 0.13))
    R, L = cabeca_frame(c, -4)
    g = 'cabeca'
    B.p(lambda P: S.d_supere(P, L((0, 0.02, 0.03)), (0.15, 0.17, 0.1), 2.2, R), g, 'pele', 0.0)
    B.p(lambda P: S.d_ellipsoid(P, L((0, -0.08, -0.07)), (0.19, 0.14, 0.075), R), g, 'pele', 0.04)        # mandíbula larga saliente
    B.p(lambda P: S.d_ellipsoid(P, L((0, -0.12, 0.04)), (0.1, 0.06, 0.045), R), g, 'pele', 0.04)
    for sx in (-1, 1):
        B.p(lambda P, sx=sx: S.d_ellipsoid(P, L((sx * 0.13, 0.02, 0.06)), (0.04, 0.07, 0.035), R), g, 'pele_esc', 0.03)    # guelras
    for sx in (-1, 1):
        B.p(lambda P, sx=sx: S.d_ellipsoid(P, L((sx * 0.065, -0.15, 0.04)), (0.035, 0.02, 0.022), R), g, 'pele_esc', 0.015, modo='s')   # vestígio de olho
    B.p(lambda P: S.d_ellipsoid(P, L((0, -0.19, -0.055)), (0.17, 0.08, 0.034), R), g, 'gengiva', 0.012, modo='s')          # boca
    B.pinta(lambda P: S.d_ellipsoid(P, L((0, -0.18, -0.055)), (0.17, 0.08, 0.042), R), 'gengiva', 3, so=['pele'])
    for i in range(11):
        t = (i - 5) / 5
        x = t * 0.14
        y = -0.2 + (t * t) * 0.08
        for up_, z, Lt in ((1, -0.035, 0.03), (-1, -0.08, 0.045)):
            tp = V(L((x, y, z)))
            tb = tp + Vector((0, -0.01 * (up_ < 0), -Lt * up_ * (1.0 - 0.4 * abs(t))))
            B.peca(tube([tp, tb], [0.007, 0.0012], seg_n=5), 'dente', 'head', contorno=0.3, nome='dente')
    # crista de espinhos nas costas
    for i in range(6):
        t = i / 5
        p0 = Vector((0, 0.1 + 0.03 * math.sin(t * 3), S_['hip'] + 0.02 + t * 0.2))
        B.peca(tube([p0, p0 + Vector((0, 0.05 - 0.01 * t, 0.02))], [0.016, 0.002], seg_n=6), 'unha', 'transfere', contorno=0.6, nome='espinho')
    # HASTE com a ISCA de luz magenta (molas 'haste' e 'isca')
    h0 = V(L((0, -0.06, 0.14))); h1 = V(L((0, -0.12, 0.38))); h2 = V(L((0, -0.3, 0.42)))
    B.osso('haste', h0, h1, 'head')
    B.osso('isca', h1, h2, 'haste')
    pts = [h0, h0.lerp(h1, 0.5) + Vector((0, 0.02, 0)), h1, h1.lerp(h2, 0.5) + Vector((0, 0, 0.03)), h2]
    def peso_haste(co, tr, a=A(h0), b=A(h1), c2=A(h2)):
        co = np.asarray(co, F)
        t1 = float(np.clip((co - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1))
        t2 = float(np.clip((co - b) @ (c2 - b) / ((c2 - b) @ (c2 - b)), 0, 1))
        if t2 > 0.02:
            return {'haste': 1 - t2, 'isca': t2}
        return {'head': 1 - t1, 'haste': t1}
    B.peca(tube(pts, [0.02, 0.014, 0.011, 0.009, 0.007], seg_n=7), 'pele', peso_haste, contorno=0.9, nome='haste')
    B.peca(place(mk('sphere', u=12, v=9), h2 + Vector((0, 0, -0.03)), (0.042, 0.042, 0.05)), 'perigo', 'isca', contorno=0.5, nome='isca')
    B.peca(place(mk('cyl', seg=10, r2=0.5), h2 + Vector((0, 0, 0.012)), (0.026, 0.026, 0.014)), 'pele_esc', 'isca', contorno=0.6, nome='isca_tampa')
    B.info['isca'] = tuple(h2)
    B.marcas.append(('fn', manchas_isca()))
    corretivas(B)
    B.S = S_
    return B

def manchas_isca():
    def fn(P, N, alb, rough, metal, hgt, acc, emis, Mi, mid):
        m = (Mi == mid['pele']) & (P[:, 1] > -0.02)
        n = S.fbm3(P, 24, 3, 61)
        sp = m & (n > 0.6)
        alb[sp] = alb[sp] * 0.6 + A((0.33, 0.25, 0.3)) * 0.4
        # r1: veias magenta que brilham de leve (a luz da isca corre por dentro)
        from pintura import sstep
        mm = (Mi == mid['pele']) | (Mi == mid['barriga']) | (Mi == mid['pele_esc'])
        v = S.fbm3(P * np.array([1, 1, 2.5], F), 30, 3, 62)
        veia = mm * sstep(0.022, 0.008, np.abs(v - 0.5))
        alb[:] = alb * (1 - veia[:, None] * 0.75) + A((0.6, 0.1, 0.38)) * veia[:, None] * 0.75
        emis[:] = np.maximum(emis, veia * 0.35)
        hgt -= veia * 0.5
    return fn

# ================================================================== GUARDA AFUNDADO (elite blindado)
def guarda():
    B = Boneco('guarda', 3303)
    B.lo = (-0.6, -0.55, -0.01); B.hi = (0.6, 0.55, 1.6)
    k = 1.55
    S_ = dict(hip=0.22 * k, waist=0.29 * k, chest=0.37 * k, neck=0.445 * k, headb=0.46 * k, headt=0.78 * k, shz=0.425 * k, shw=0.175 * k,
              ua=0.12 * k, fa=0.11 * k, hl=0.065 * k, legx=0.095 * k, knee=0.12 * k, ankle=0.05 * k, braco_ang=40)
    esqueleto(B, S_)
    B.info['altura'] = 1.35
    B.h = 0.0045; B.alvo = 13000
    mats_comuns(B)
    B.mat('pele', tipo='pele', cor='#4a4648', rough=0.7)
    B.mat('aco', tipo='metal', cor='#45484d', ferrugem=1.0, rough=0.6, cor_ferrugem='#6a3a20')
    B.mat('aco_esc', tipo='metal', cor='#35373c', ferrugem=0.8, rough=0.55, cor_ferrugem='#6a3a20')
    B.mat('bronze', tipo='metal', cor='#7a6a40', ferrugem=0.6, rough=0.45, cor_ferrugem='#3e6a5a')
    B.mat('malha', tipo='metal', cor='#4a4c50', ferrugem=0.8, rough=0.6, martelo=0.004)
    B.mat('tabardo', tipo='tecido', cor='#2a2a36', cor2='#1c1c26', trama=0.003)
    B.mat('capa', tipo='tecido', cor='#3a2226', cor2='#28161a', trama=0.003)
    B.mat('heraldica', tipo='tecido', cor='#8a7a4a', cor2='#6a5c34', trama=0.002)
    B.mat('couro', tipo='couro', cor='#3a2a20', grao=0.004)
    hip, wz, cz = S_['hip'], S_['waist'], S_['chest']
    B.p(lambda P: S.d_supere(P, (0, 0.004, cz - 0.005), (0.19 * k, 0.14 * k, 0.12 * k), 2.6), 'tronco', 'malha', 0.03 * k)
    B.p(lambda P: S.d_ellipsoid(P, (0, -0.004, wz - 0.005), (0.17 * k, 0.135 * k, 0.1 * k)), 'tronco', 'malha', 0.05 * k)
    B.p(lambda P: S.d_ellipsoid(P, (0, 0.006, hip + 0.005), (0.16 * k, 0.125 * k, 0.075 * k)), 'tronco', 'malha', 0.04 * k)
    pescoco(B, S_, 'malha', r=0.06 * k)
    for s in ('L', 'R'):
        braco(B, S_, s, 'malha', 'aco', r=1.25 * k)
        mao(B, s, 'aco_esc', 'punho', k=1.25 * k)
        perna(B, S_, s, 'malha', 'aco', r=1.2 * k, bota_k=1.15 * k, cano=0.16 * k)
    # cabeça escondida no elmo de balde (fenda em cruz acesa por dentro)
    c = Vector((0, -0.005, S_['headb'] + 0.16 * k))
    R, L = cabeca_frame(c, -6)
    B.p(lambda P: S.d_supere(P, L((0, 0, 0)), (0.13 * k, 0.13 * k, 0.14 * k), 2.4, R), 'cabeca', 'pele', 0.0)
    def elmo(P):
        q = (P - A(c)) @ R
        out = S.d_supere(q, (0, 0, 0.005), (0.16 * k, 0.155 * k, 0.17 * k), 3.2)
        d = np.maximum(out, -S.d_supere(q, (0, 0, 0.005), (0.145 * k, 0.14 * k, 0.155 * k), 3.2))
        d = np.maximum(d, -(q[:, 2] + 0.15 * k))
        # fenda em cruz
        fh = S.d_box(q, (0, -0.16 * k, 0.03 * k), (0.11 * k, 0.05 * k, 0.012 * k), None, 0.004)
        fv = S.d_box(q, (0, -0.16 * k, -0.02 * k), (0.012 * k, 0.05 * k, 0.07 * k), None, 0.004)
        d = np.maximum(d, -np.minimum(fh, fv))
        # crista baixa e aro de reforço
        d = S.smin(d, S.d_box(q, (0, 0.0, 0.168 * k), (0.012 * k, 0.15 * k, 0.025 * k), None, 0.008), 0.01)
        d = np.minimum(d, np.maximum(S.d_supere(q, (0, 0, 0.09 * k), (0.168 * k, 0.163 * k, 0.02 * k), 3.2), -S.d_supere(q, (0, 0, 0.09 * k), (0.15 * k, 0.145 * k, 0.03 * k), 3.2)))
        return d
    # r1: o elmo tem osso próprio ('elmo'): na morte ele SALTA da cabeça (o motor esconde a peça no corpo e solta uma
    # cópia rígida, guarda_soltas.glb)
    B.osso('elmo', Vector(c.tolist()) if hasattr(c, 'tolist') else c, c + Vector((0, 0, 0.2)), 'head')
    B.peca(sdf_bm(elmo, A(c) - 0.4, A(c) + 0.4, 0.004, 4000), 'aco', 'elmo', contorno=1.0, nome='elmo')
    B.info.setdefault('soltas', {})['elmo'] = ['elmo']
    # brasa magenta por trás da fenda (r1: maior; fica na cabeça quando o elmo voa)
    for sx in (-1, 1):
        B.peca(place(mk('sphere', u=8, v=6), V(L((sx * 0.045 * k, -0.1 * k, 0.03 * k))), (0.03 * k, 0.012 * k, 0.02 * k)), 'perigo', 'head', contorno=0.0, nome='olho')
    for i in range(8):
        t = (i - 3.5) / 3.5
        B.marcas.append(('rebite', L((t * 0.14 * k, -0.155 * k + abs(t) ** 2 * 0.03, 0.09 * k)), 0.007 * k, '#6a5a40'))
    # peitoral pesado com gorjal, ombreiras enormes em camadas
    def peito(P):
        out = S.d_supere(P, (0, 0.0, cz - 0.01), (0.205 * k, 0.16 * k, 0.15 * k), 2.3)
        d = np.maximum(out, -S.d_supere(P, (0, 0.0, cz - 0.01), (0.19 * k, 0.145 * k, 0.135 * k), 2.3))
        d = np.maximum(d, -(P[:, 2] - (wz - 0.02 * k)))
        d = np.maximum(d, P[:, 2] - (S_['neck'] + 0.0))
        d = S.smin(d, S.d_box(P, (0, -0.15 * k, cz), (0.012 * k, 0.03 * k, 0.12 * k), None, 0.008), 0.01)     # quilha
        return d
    B.peca(sdf_bm(peito, (-0.45, -0.4, 0.25), (0.45, 0.4, 0.8), 0.004, 3500), 'aco', 'transfere', contorno=1.0, nome='peitoral')
    gola(B, S_['neck'] - 0.01, 0.1 * k, 0.095 * k, 0.03 * k, 'aco_esc', yo=0.004)
    for s, sx in (('L', 1), ('R', -1)):
        sh, el = B.J('upperarm.' + s)
        cc = A(sh) + A((sx * 0.01, 0.0, 0.03 * k))
        Rm = S.align(A((sx * 0.55, 0, 1.0)))
        def omb(P, cc=cc, Rm=Rm):
            q = (P - cc) @ Rm
            d = 1e3
            for j in range(3):
                zz = -0.035 * k * j
                rr = (0.11 + 0.01 * j) * k
                lam = S.d_ellipsoid(q, (0, 0, zz), (rr, rr * 0.95, 0.08 * k))
                lam = np.maximum(lam, -S.d_ellipsoid(q, (0, 0, zz - 0.012 * k), (rr - 0.012 * k, rr * 0.95 - 0.012 * k, 0.07 * k)))
                lam = np.maximum(lam, -(q[:, 2] - zz + 0.035 * k))
                d = np.minimum(d, lam)
            return d
        ws = {'shoulder.' + s: 0.45, 'upperarm.' + s: 0.25, 'ombro_aux.' + s: 0.3}
        if s == 'L':
            # r1: a ombreira esquerda também se solta na morte
            B.osso('ombreira_L', Vector(cc.tolist()), Vector(cc.tolist()) + Vector((0, 0, 0.15)), 'shoulder.L')
            ws = {'ombreira_L': 1.0}
            B.info.setdefault('soltas', {})['ombreira'] = ['ombreira_L']
        B.peca(sdf_bm(omb, cc - 0.25, cc + 0.25, 0.004, 2200), 'aco', ws, contorno=1.0, nome='ombreira' + ('_L' if s == 'L' else ''))
        for a_ in range(6):
            t = math.radians(a_ * 60)
            B.marcas.append(('rebite', cc + Rm @ A((math.cos(t) * 0.085 * k, math.sin(t) * 0.08 * k, 0.05 * k)), 0.008 * k, '#6a5a40'))
    # tabardo esfarrapado com o sol do reino desbotado; capa em farrapos (molas capa1, capa2)
    tb = shell([(wz + 0.02 * k, 0.19 * k, 0.16 * k, 0.0), (hip, 0.2 * k, 0.17 * k, 0.0), (0.12 * k, 0.21 * k, 0.18 * k, 0.0), (0.06 * k, 0.21 * k, 0.18 * k, 0.0)],
               135, 225, thick=0.012, seg=10)
    barra(tb, 0.1 * k, 0.04, 6, 1.0)
    B.osso('tabardo', Vector((0, -0.17 * k, hip)), Vector((0, -0.19 * k, 0.06 * k)), 'hips')
    B.peca(tb, 'tabardo', lambda co, tr: (lambda kk: {'hips': 1 - kk, 'tabardo': kk})(float(np.clip((hip - co[2]) / (0.15 * k), 0, 1))), contorno=1.0, nome='tabardo')
    top = S_['shz'] + 0.03 * k
    rows = [(top, 0.16 * k, 0.12 * k, 0.03 * k), (top - 0.1 * k, 0.2 * k, 0.15 * k, 0.05 * k), (top - 0.25 * k, 0.24 * k, 0.17 * k, 0.07 * k), (0.06 * k, 0.27 * k, 0.2 * k, 0.1 * k)]
    cp = shell(rows, -110, 110, thick=0.012, seg=14)
    barra(cp, 0.2 * k, 0.05, 5, 0.3)
    B.osso('capa1', Vector((0, 0.13 * k, top)), Vector((0, 0.17 * k, top - 0.2 * k)), 'chest')
    B.osso('capa2', Vector((0, 0.17 * k, top - 0.2 * k)), Vector((0, 0.22 * k, 0.06 * k)), 'capa1')
    def peso_capa(co, tr):
        t = (top - co[2]) / (top - 0.06 * k)
        if t < 0.15:
            return {'chest': 1.0}
        if t < 0.5:
            a = (t - 0.15) / 0.35; return {'chest': 1 - a, 'capa1': a}
        a = min(1.0, (t - 0.5) / 0.4); return {'capa1': 1 - a, 'capa2': a}
    B.peca(cp, 'capa', peso_capa, contorno=1.0, nome='capa')
    cinto(B, wz - 0.01 * k, 0.2 * k, 0.165 * k, 'couro', 0.02 * k, 'bronze')
    def sol(P, N, alb, rough, metal, hgt, acc, emis, Mi, mid):
        m = (Mi == mid['tabardo']) & (P[:, 1] < -0.1)
        x, z = P[:, 0], P[:, 2] - 0.2 * k
        r = np.hypot(x, z); th = np.arctan2(z, x)
        raio = (r < 0.06 * k) | ((r < 0.1 * k) & (np.abs(np.sin(th * 6)) > 0.7))
        lasca = S.fbm3(P, 90, 2, 71) > 0.45
        mm = m & raio & lasca
        alb[mm] = alb[mm] * 0.3 + A((0.45, 0.4, 0.25)) * 0.7
    B.marcas.append(('fn', sol))
    # CUTELO de duas mãos enferrujado
    hole, g = B.info['empunhadura.R']
    w, a, gg, p = quadro_mao(B, 'R')
    B.osso('cutelo', hole, hole + g * 0.15, 'hand.R')
    B.osso('prop', hole, hole + g * 0.1, 'hand.R')
    B.info['eixo.cutelo'] = tuple(a)
    def cutelo(P, h0=A(hole), g=A(g), a=A(a), p=A(p)):
        q = np.stack([(P - h0) @ a, (P - h0) @ p, (P - h0) @ g], 1)
        z = q[:, 2]
        t = np.clip((z - 0.12) / 0.6, 0, 1)
        larg = 0.05 + 0.045 * t
        xo = 0.02 * t
        lam = np.maximum(np.maximum(np.abs(q[:, 0] - xo) - larg, np.abs(q[:, 1]) * 2.0 + np.abs(q[:, 0] - xo) * 0.1 - 0.012), np.maximum(0.12 - z, z - 0.78))
        lam = np.maximum(lam, (z - 0.72) - (q[:, 0] - xo + larg) * 0.6)       # ponta chanfrada
        lam = np.maximum(lam, -S.d_sphere(q, (0.055, 0, 0.5), 0.014))        # furo
        guarda_ = S.d_box(q, (0, 0, 0.1), (0.09, 0.02, 0.014), None, 0.006)
        cabo = S.d_cyl(q, (0, 0, -0.15), (0, 0, 0.1), 0.02, 0.004)
        pomo = S.d_sphere(q, (0, 0, -0.16), 0.03)
        return S.smin(S.smin(S.smin(lam, guarda_, 0.005), cabo, 0.004), pomo, 0.005)
    def mat_cut(P, h0=A(hole), g=A(g)):
        z = (P - h0) @ g
        return np.where(z > 0.11, 'aco_esc', np.where(z > 0.085, 'bronze', np.where(z > -0.14, 'couro', 'bronze')))
    bm_c = sdf_bm(cutelo, A(hole) - 0.3 + np.minimum(0, A(g) * 0.9), A(hole) + 0.3 + np.maximum(0, A(g) * 0.9), 0.0035, 3000)
    B.peca(bm_c, mat_cut, 'cutelo', contorno=1.0, nome='cutelo')
    corretivas(B)
    B.S = S_
    return B

INIMIGOS = {'carnical': carnical, 'isca': isca, 'guarda': guarda}
