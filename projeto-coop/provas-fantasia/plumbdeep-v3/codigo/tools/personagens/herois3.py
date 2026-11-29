# Arqueira, Maga e Clérigo da Guilda do Prumo (v3b), no mesmo corpo contínuo do Cavaleiro (herois2.py).
# Arquétipos clássicos estilizados; cada um com 2-3 ganchos de silhueta que leem da câmera alta, paleta própria de
# figurino e a cor do jogador só no acento (material 'acento').
import math
import numpy as np
import bmesh
from mathutils import Vector, Matrix
import sdf as S
from construtor import *
from corpo import *
from malha import loft, tube, mk, place, xform
from herois2 import base_mats, lanterna_cinto, cinto
from cabelo import tufo_sup, tufo_livre, bezier, cunha, massa_sup, massa_livre

F = np.float32

def V(a):
    return Vector([float(x) for x in a])

def rampa(co, p0, d, L, a, b):
    """peso que vai de 'a' para 'b' ao longo de d (a partir de p0, comprimento L)."""
    k = float(np.clip((np.asarray(co, F) - p0) @ d / L, 0, 1))
    k = k * k * (3 - 2 * k)
    return {a: 1 - k, b: k} if a != b else {a: 1.0}

def capuz_sdf(cab, folga=0.022, abertura=(0.142, 0.15, 0.172), ab_z=-0.045, ponta=None, esp=0.016):
    """capuz em torno da cabeça (frame local da cabeça), abertura oval no rosto, ponta caída nas costas."""
    c0 = A(cab.c); R = cab.R
    def fn(P):
        q = (P - c0) @ R
        out = S.d_supere(q, (0, 0.012, 0.008), (0.185 + folga, 0.172 + folga, 0.18 + folga), 2.3)
        # dobras do pano: ondas largas que descem da ponta
        ang = np.arctan2(q[:, 0], q[:, 1])
        out = out - 0.006 * np.sin(ang * 7.0 + q[:, 2] * 18) * np.clip((0.1 - q[:, 2]) / 0.2, 0, 1)
        if ponta is not None:
            a, b, ra, rb = ponta
            out = S.smin(out, S.d_roundcone(q, a, b, ra, rb), 0.05)
        inn = S.d_supere(q, (0, 0.012, 0.008), (0.185 + folga - esp, 0.172 + folga - esp, 0.18 + folga - esp), 2.3)
        d = np.maximum(out, -inn)
        d = np.maximum(d, -S.d_ellipsoid(q, (0, -0.2, ab_z), abertura))
        # corta embaixo (pescoço): a gola cobre a junção
        d = np.maximum(d, -(q[:, 2] + 0.15 - 0.06 * np.clip(q[:, 1] / 0.2, 0, 1)))
        return d
    return fn

def gola(B, z, rx, ry, r, mat, yo=0.0, nu=24):
    bm = toro(1.0, r / max(rx, ry), nu=nu, nv=8)
    for v in bm.verts:
        v.co.x *= rx; v.co.y = v.co.y * ry + yo; v.co.z = v.co.z * max(rx, ry) + z
    B.peca(bm, mat, 'transfere', contorno=0.8, nome='gola')

def barra(bm, zcut, amp=0.014, freq=9.0, ph=0.0):
    for v in bm.verts:
        if v.co.z < zcut:
            a = math.atan2(v.co.x, v.co.y)
            v.co.z -= amp * (0.5 + 0.5 * math.sin(a * freq + ph)) + amp * 0.35 * math.sin(a * freq * 2.7 + 1.3)

# ================================================================== ARQUEIRA
def arqueira():
    B = Boneco('arqueira', 2202)
    S_ = dict(hip=0.222, waist=0.286, chest=0.352, neck=0.423, headb=0.444, headt=0.82, shz=0.398, shw=0.138, ua=0.1, fa=0.09, hl=0.056,
              legx=0.07, knee=0.12, ankle=0.045, braco_ang=48)
    esqueleto(B, S_)
    B.info['altura'] = 0.92
    base_mats(B, '#d6a07a', cabelo='#8a3c1c', sobr='#6a2a14')
    B.mat('la', tipo='tecido', cor='#3d5655', cor2='#2c403f', trama=0.0026, remendos=1)          # lã cinza-azulada do capuz
    B.mat('linho', tipo='tecido', cor='#cbb994', cor2='#b09c76', trama=0.0018)
    B.mat('gibao', tipo='couro', cor='#7a4a2a', cor2='#5e3820', grao=0.0032)
    B.mat('calca', tipo='tecido', cor='#4e4034', cor2='#3c3128', trama=0.002)
    B.mat('bota', tipo='couro', cor='#3e2a1c', cor2='#2c1d14', grao=0.003)
    B.mat('couro', tipo='couro', cor='#8a3a26', cor2='#6a2a1c', grao=0.003)       # couro de boi tingido (aljava, braçadeira)
    B.mat('latao', tipo='metal', cor='#b8893e', ferrugem=0.2, rough=0.34, cor_ferrugem='#4a5a3a')
    B.mat('aco', tipo='metal', cor='#7a808a', ferrugem=0.25, rough=0.36)
    B.mat('arco', tipo='madeira', cor='#8a5630', cor2='#4e2e18', eixo=(0, 0, 1), aneis=220)
    B.mat('chifre', tipo='liso', cor='#e0d2b4', rough=0.5)
    B.mat('corda', tipo='corda', cor='#d8ccaa', passo=900)
    B.mat('haste', tipo='madeira', cor='#b8925e', cor2='#8a6a40', aneis=400)
    B.mat('cabelo', tipo='cabelo', cor='#8a3c1c', cor2='#5a2410', eixo=(0, 0.2, -1))
    # ---- corpo contínuo (esguio)
    tronco(B, S_, 'linho', larg=0.96, prof=0.95, barriga=0.92, ombro=0.95)
    pescoco(B, S_, 'pele', r=0.046)
    for s in ('L', 'R'):
        braco(B, S_, s, 'linho', 'linho', r=0.95)
        mao(B, s, 'pele', 'punho', k=1.0)
        perna(B, S_, s, 'calca', 'bota', r=0.95, bota_k=1.0, cano=0.17)
    # gibão de couro curto sem mangas (volume de pintura no tronco) e braçadeira no antebraço do arco
    B.pinta(lambda P: np.maximum(S.d_ellipsoid(P, (0, 0.0, 0.31), (0.2, 0.17, 0.13)), -(P[:, 2] - 0.235)), 'gibao', 3, so=['linho'])
    el, wr = B.J('forearm.L')
    B.pinta(lambda P, a=A(el), b=A(wr): S.d_roundcone(P, a + (b - a) * 0.25, b - (b - a) * 0.05, 0.06, 0.055), 'couro', 4, so=['linho'])
    el, wr = B.J('forearm.R')
    B.pinta(lambda P, w=A(wr): np.linalg.norm(P - w, axis=1) - 0.03, 'couro', 4, so=['linho', 'pele'])
    cab = Cabeca(B, S_, 'pele', tilt=-11, larg=0.98, alt=1.0, queixo=0.9, mandibula=0.92, nariz='gota', orelha=0.9, bochecha=1.02)
    pm, nm, up = rosto(B, cab, '#d6a07a', olho_x=0.068, olho_z=-0.008, olho_w=0.064, olho_h=0.074, boca_z=-0.106, boca_w=0.036,
                       sobr_k=0.95, sobr_ang=7, boca_base='reta')
    B.mats['pele']['rubor'] = [(A(cab.L((sx * 0.1, -0.15, -0.065))), 0.05, 0.45) for sx in (-1, 1)] + [(A(cab.L((0, -0.2, -0.035))), 0.03, 0.35)]
    B.marcas.append(('sardas', A(cab.L((0, -0.17, -0.05))), 0.085, '#8a4a2a', 0.22))
    # franja ruiva que escapa do capuz: 6 tufos-cunha que caem de lado sobre a testa (r1, geometria talhada)
    # r2b: 4 MASSAS grandes (seção em lente, raiz escura -> ponta clara pintada), no lugar de 6 cunhas
    for ctrl, w in (([(-40, 42, 0.0), (-52, 24, 0.004), (-62, 6, 0.012)], 0.05), ([(-14, 46, 0.0), (-24, 30, 0.004), (-34, 14, 0.01)], 0.056),
                    ([(12, 46, 0.0), (6, 33, 0.004), (0, 19, 0.01)], 0.05), ([(36, 42, 0.0), (45, 24, 0.004), (56, 6, 0.012)], 0.046)):
        massa_sup(B, cab, ctrl, w=w, esp=0.02, lift=0.005, n=14, mat='cabelo', nome='franja', torce=0.25)
    # aba enrolada do capuz em volta do rosto
    rim = []
    for i in range(25):
        t = math.pi * (0.06 + 0.88 * i / 24)
        rim.append(V(cab.L((math.cos(t) * -0.16, -0.155 - 0.02 * math.sin(t), -0.04 + math.sin(t) * 0.175))))
    B.peca(tube(rim, [0.016] * len(rim), seg_n=7), 'acento', 'head', contorno=0.8, nome='aba_capuz')
    # ---- CAPUZ curto com ponta caída (mola 'capuz') e capinha de ombros com barra recortada
    pa = (0, 0.12, 0.17); pb_ = (0.05, 0.45, -0.1)       # r1: ponta do capuz 1,3x, caída para o lado
    fn = capuz_sdf(cab, folga=0.034, abertura=(0.15, 0.17, 0.172), ab_z=-0.035, ponta=(pa, pb_, 0.095, 0.024), esp=0.02)
    lo = cab.c - Vector((0.3, 0.3, 0.35)); hi = cab.c + Vector((0.3, 0.55, 0.3))
    pa_w = A(cab.L(pa)); pd = A(cab.L(pb_)) - pa_w; Lp = float(np.linalg.norm(pd)); pd = pd / Lp
    B.osso('capuz', V(cab.L(pa)), V(cab.L(pb_)), 'head')
    def peso_capuz(co, tr, p0=pa_w, d=pd, L=Lp):
        k = float(np.clip((np.asarray(co, F) - p0) @ d / L, 0, 1)) if (np.asarray(co, F) - p0) @ d > 0 else 0.0
        return {'head': 1 - k, 'capuz': k}
    B.peca(sdf_bm(fn, lo, hi, 0.0035, 3200), 'la', peso_capuz, contorno=1.0, nome='capuz')
    gola(B, S_['neck'] + 0.004, 0.085, 0.075, 0.03, 'la', yo=0.008)
    top = S_['shz'] + 0.035
    rows = [(top, 0.1, 0.085, 0.006), (top - 0.04, 0.16, 0.13, 0.008), (top - 0.09, 0.2, 0.158, 0.012), (top - 0.13, 0.215, 0.17, 0.016)]
    cp = shell(rows, -180, 180, thick=0.012, seg=28)
    bmesh.ops.remove_doubles(cp, verts=cp.verts, dist=1e-5)
    barra(cp, top - 0.1, 0.02, 7.0)
    def peso_capa(co, tr):
        o = {'chest': 0.55}
        for b, w in tr.items():
            o[b] = o.get(b, 0) + w * 0.45
        return o
    B.peca(cp, 'la', peso_capa, contorno=1.0, nome='capinha')
    B.marcas.append(('rebite', (0.0, -0.098, S_['neck'] - 0.01), 0.012, '#c09040'))   # broche
    # ---- TRANÇA ruiva que sai da nuca (mola 'tranca')
    t0 = V(cab.L((0.0, 0.14, -0.13)))
    tp = [t0, t0 + Vector((0.0, 0.035, -0.06)), t0 + Vector((0.004, 0.045, -0.13)), t0 + Vector((0.008, 0.04, -0.2))]
    B.osso('tranca', tp[0], tp[-1], 'head')
    for i in range(6):
        u = i / 5.0
        c = tp[0].lerp(tp[1], min(1, u * 2)) if u < 0.5 else tp[1].lerp(tp[3], (u - 0.5) * 2)
        r = 0.026 - 0.011 * u
        B.peca(place(mk('sphere', u=10, v=7), c, (r, r * 0.85, r * 1.25)), 'cabelo',
               (lambda k: {'head': 1 - k, 'tranca': k})(min(1.0, u * 1.4)), contorno=0.7, nome='tranca')
    B.peca(place(toro(1.0, 0.35, nu=12, nv=6), tp[3] + Vector((0, 0, 0.012)), (0.014, 0.014, 0.012)), 'acento', 'tranca', contorno=0.6, nome='fita')
    # ---- cinto com bolsa e faca, lanterna à esquerda
    cinto(B, 0.262, 0.13, 0.106, 'gibao', 0.014, 'latao')
    B.peca(caixa((0.1, -0.085, 0.24), (0.034, 0.022, 0.03), bev=0.008, bseg=2), 'couro', 'transfere', contorno=0.8, nome='bolsa')
    lanterna_cinto(B, (0.125, -0.06, 0.255), 'hips', k=0.92)
    # ---- ALJAVA nas costas (mola 'aljava'), boca perto do ombro direito, com flechas e penas (acento)
    q0 = Vector((0.07, 0.13, 0.2)); q1 = Vector((-0.085, 0.15, 0.47))
    B.osso('aljava', q0, q1, 'chest')
    qd = (q1 - q0).normalized()
    alj = lambda P, a=A(q0), b=A(q1): S.d_roundcone(P, a, b, 0.044, 0.05)
    B.peca(sdf_bm(lambda P: np.maximum(alj(P), -S.d_roundcone(P, A(q0 + qd * 0.05), A(q1 + qd * 0.05), 0.036, 0.042)),
                  A(q0) - 0.12, A(q1) + 0.12, 0.003, 1800), 'couro', 'aljava', contorno=1.0, nome='aljava')
    for z in (0.3, 0.75):
        c = q0.lerp(q1, z)
        bm = toro(1.0, 0.18, nu=16, nv=6); xform(bm, Matrix.Translation(c) @ Vector((0, 0, 1)).rotation_difference(qd).to_matrix().to_4x4() @ Matrix.Diagonal((0.05, 0.05, 0.05, 1)))
        B.peca(bm, 'gibao', 'aljava', contorno=0.6, nome='aro_aljava')
    side = qd.cross(Vector((0, 1, 0))).normalized(); bk = qd.cross(side).normalized()
    for i in range(6):
        a = i / 6 * 2 * math.pi + 0.4
        o = side * math.cos(a) * 0.022 + bk * math.sin(a) * 0.022
        b0 = q1 + o - qd * 0.05; b1 = q1 + o + qd * (0.1 + 0.02 * (i % 3))
        B.peca(tube([b0, b1], [0.0055, 0.0055], seg_n=5), 'haste', 'aljava', contorno=0.5, nome='haste')
        # penas: duas aletas cruzadas, tingidas pela cor do jogador
        for ang in (0.0, 90.0):
            rr = Matrix.Rotation(math.radians(ang + i * 20), 3, qd)
            w = rr @ side
            pts = [b1 - qd * 0.065, b1 - qd * 0.03, b1 - qd * 0.004]
            pen = tube(pts, [0.006, 0.016, 0.01], seg_n=6, flat=0.18)
            # achata no plano (qd, w)
            B.peca(pen, 'acento', 'aljava', contorno=0.5, nome='pena')
    # correia diagonal da aljava sobre o peito (do ombro direito ao quadril esquerdo)
    pts = []
    for i in range(13):
        t = i / 12
        a = math.pi * (t - 0.5) * 2.0
        z = 0.44 + (0.25 - 0.44) * t
        x = -0.11 + 0.22 * t
        r = 0.135
        pts.append(Vector((x * 0.9, -r * math.cos(a) * 0.95 if abs(a) < math.pi / 2 else -r * math.cos(a) * 0.95, z)))
    path = [Vector((-0.1, -0.06, 0.43)), Vector((-0.06, -0.112, 0.39)), Vector((0.0, -0.122, 0.34)), Vector((0.06, -0.118, 0.295)), Vector((0.11, -0.09, 0.265))]
    B.peca(tube(path, [0.012] * len(path), seg_n=6, flat=0.32), 'couro', 'transfere', contorno=0.6, nome='correia')
    # ---- ARCO LONGO (maior que ela) na mão esquerda; ossos: arco, arco_sup, arco_inf, corda (puxada), flecha
    hole, g = B.info['empunhadura.L']
    w, a, gg, p = quadro_mao(B, 'L')
    L = 0.47
    def bp(u):     # ponto do arco: u em [-1, 1] ao longo de g; curva para o lado da arqueira (-a) com pontas recurvas
        v = -0.075 * u * u + 0.03 * abs(u) ** 9
        return hole + g * (u * L) + a * v
    tip_s, tip_i = bp(1.0), bp(-1.0)
    B.osso('arco', hole, hole + g * 0.08, 'hand.L')
    B.info['eixo.arco'] = tuple(a)
    B.osso('arco_sup', hole + g * 0.06, tip_s, 'arco')
    B.osso('arco_inf', hole - g * 0.06, tip_i, 'arco')
    sc = (tip_s + tip_i) * 0.5
    B.osso('corda', sc, sc + a * 0.06, 'arco')
    B.osso('flecha', sc, sc + a * 0.1, 'corda')
    B.info['arco'] = dict(hole=tuple(hole), g=tuple(g), a=tuple(a), p=tuple(p), L=L, sc=tuple(sc))
    holeR, gR = B.info['empunhadura.R']
    B.osso('prop', holeR, holeR + gR * 0.1, 'hand.R')
    us = np.linspace(-1, 1, 41)
    path = [bp(u) for u in us]
    rad = [0.008 + 0.011 * (1 - abs(u)) ** 1.3 + (0.008 if abs(u) < 0.1 else 0.0) for u in us]
    def peso_arco(co, tr, h=A(hole), g=A(g)):
        u = float((np.asarray(co, F) - h) @ g) / L
        k = float(np.clip((abs(u) - 0.1) / 0.3, 0, 1))
        return {'arco': 1 - k, ('arco_sup' if u > 0 else 'arco_inf'): k}
    def mat_arco(P, h=A(hole), g=A(g)):
        u = ((P - h) @ g) / L
        return np.where(np.abs(u) < 0.11, 'couro', np.where(np.abs(u) > 0.93, 'chifre', 'arco'))
    B.peca(tube(path, rad, seg_n=8, flat=0.75), mat_arco, peso_arco, contorno=1.0, nome='arco')
    # fita de acento amarrada no braço de cima do arco
    f0 = bp(0.72)
    B.peca(tube([f0 + p * 0.012, f0 + p * 0.02 - g * 0.04 + a * 0.01, f0 + p * 0.016 - g * 0.09 + a * 0.02], [0.012, 0.011, 0.006], seg_n=6, flat=0.25),
           'acento', 'arco_sup', contorno=0.6, nome='fita_arco')
    # corda: das pontas ao centro (osso 'corda' no meio)
    cpath = [tip_s.lerp(tip_i, t) for t in np.linspace(0, 1, 21)]
    def peso_corda(co, tr, ts=A(tip_s), ti=A(tip_i), c=A(sc)):
        co = np.asarray(co, F)
        ds, di = np.linalg.norm(co - ts), np.linalg.norm(co - ti)
        half = float(np.linalg.norm(ts - c))
        if ds < di:
            k = 1 - ds / half
            return {'arco_sup': 1 - k, 'corda': k}
        k = 1 - di / half
        return {'arco_inf': 1 - k, 'corda': k}
    B.peca(tube(cpath, [0.0026] * len(cpath), seg_n=5), 'corda', peso_corda, contorno=0.35, nome='corda')
    # flecha encaixada (o motor mostra/esconde pela escala do osso)
    fl0 = sc - a * 0.005; fl1 = sc + a * 0.47
    B.peca(tube([fl0, fl1], [0.0055, 0.0055], seg_n=5), 'haste', 'flecha', contorno=0.5, nome='flecha')
    ponta = loft([(0.0, 0.012, 0.004, 0, 2.0), (0.035, 0.0, 0.0, 0, 2.0)], seg_n=4)
    xform(ponta, Matrix.Translation(fl1) @ Vector((0, 0, 1)).rotation_difference(a).to_matrix().to_4x4())
    B.peca(ponta, 'aco', 'flecha', contorno=0.6, nome='ponta')
    for ang in (0, 90):
        pts = [fl0 + a * 0.01, fl0 + a * 0.04, fl0 + a * 0.075]
        B.peca(tube(pts, [0.006, 0.016, 0.008], seg_n=6, flat=0.2), 'acento', 'flecha', contorno=0.4, nome='pena')
    corretivas(B)
    B.S = S_
    return B

# ================================================================== MAGA
def maga():
    B = Boneco('maga', 2303)
    S_ = dict(hip=0.22, waist=0.285, chest=0.352, neck=0.424, headb=0.445, headt=0.82, shz=0.398, shw=0.136, ua=0.098, fa=0.09, hl=0.056,
              legx=0.068, knee=0.12, ankle=0.045, braco_ang=46)
    esqueleto(B, S_)
    B.info['altura'] = 1.05
    base_mats(B, '#6a4636', cabelo='#7d6f86', sobr='#5e4e66')
    B.mat('manto', tipo='tecido', cor='#3a2c52', cor2='#2a1f3c', trama=0.0024, remendos=1)       # lã índigo-berinjela
    B.mat('forro', tipo='tecido', cor='#7a2e2a', cor2='#5a2020', trama=0.002)                    # forro vinho
    B.mat('bordado', tipo='tecido', cor='#c49a3a', cor2='#9a7428', trama=0.0012)                 # barra bordada de ouro velho
    B.mat('chapeu', tipo='tecido', cor='#332846', cor2='#241c34', trama=0.003)
    B.mat('couro', tipo='couro', cor='#6a4026', cor2='#4e2c1a', grao=0.003)
    B.mat('bota', tipo='couro', cor='#3a2618', grao=0.003)
    B.mat('latao', tipo='metal', cor='#b8893e', ferrugem=0.25, rough=0.34, cor_ferrugem='#4a5a3a')
    B.mat('ferro', tipo='metal', cor='#4a4c52', ferrugem=0.5, rough=0.45)
    B.mat('cajado', tipo='madeira', cor='#5e4030', cor2='#3a261a', eixo=(0, 0, 1), aneis=160)
    B.mat('cristal', tipo='emissivo', cor='#bff4ff', forca=1.0, costura=False, sujeira=0.0, desgaste=0.0)
    B.mat('pergaminho', tipo='tecido', cor='#d8c69a', cor2='#b8a274', trama=0.003, costura=False)
    B.mat('cabelo', tipo='cabelo', cor='#7d6f86', cor2='#4e3a62', eixo=(0, 0.3, -1))     # r2b: valor 0,45, sombra lilás saturada     # r1: cinza-lilás quente (valor 0,6), longe do metal
    B.mat('calca', tipo='tecido', cor='#2a2430', trama=0.002)
    # ---- corpo (o manto longo cobre as pernas)
    tronco(B, S_, 'manto', larg=0.95, prof=0.95, barriga=0.95, ombro=0.92)
    pescoco(B, S_, 'pele', r=0.045)
    for s in ('L', 'R'):
        braco(B, S_, s, 'manto', 'manto', r=0.95)
        mao(B, s, 'pele', 'punho', k=0.98)
        perna(B, S_, s, 'calca', 'bota', r=0.92, bota_k=0.95, cano=0.1)
    cab = Cabeca(B, S_, 'pele', tilt=-11, larg=0.97, alt=1.02, queixo=0.95, mandibula=0.9, nariz='fino', orelha=0.95, bochecha=0.98)
    pm, nm, up = rosto(B, cab, '#6a4636', olho_x=0.067, olho_z=-0.01, olho_w=0.06, olho_h=0.07, boca_z=-0.104, boca_w=0.034,
                       sobr_k=1.0, sobr_ang=-4, boca_base='reta')
    B.mats['pele'].update(blush='#9a4a3a')
    B.mats['pele']['rubor'] = [(A(cab.L((sx * 0.1, -0.15, -0.065))), 0.05, 0.35) for sx in (-1, 1)]
    # cabelo prateado: franja lateral e coque baixo (some sob o chapéu) + mecha comprida pela frente do ombro
    # cabelo prateado pintado na cabeça (risca no meio, desce pelas têmporas) — o chapéu cobre o alto
    def cab_cabelo(P, c0=A(cab.c), R=cab.R):
        q = (P - c0) @ R
        linha = 0.07 - 0.05 * np.clip(np.abs(q[:, 0]) / 0.18, 0, 1) ** 2 + 0.03 * np.clip(q[:, 1] / 0.15, 0, 1)
        return np.where(q[:, 1] > -0.02, -1.0, linha - q[:, 2])
    B.pinta(cab_cabelo, 'cabelo', 5, so=['pele'])
    # r1: mechas em tufos-cunha que emolduram o rosto saindo de baixo da aba (lado esquerdo mais longo, assimétrico)
    # r2b: 4 MASSAS grandes que emolduram o rosto (esquerda mais longa), no lugar de 6 cunhas
    for ctrl, w in (([(-12, 42, 0.0), (-38, 14, 0.008), (-58, -24, 0.016)], 0.06), ([(-48, 38, 0.0), (-66, 4, 0.01), (-82, -38, 0.018)], 0.055),
                    ([(18, 42, 0.0), (40, 14, 0.008), (58, -14, 0.014)], 0.055), ([(50, 36, 0.0), (70, 8, 0.01), (84, -24, 0.016)], 0.05)):
        massa_sup(B, cab, ctrl, w=w, esp=0.024, lift=0.007, n=14, mat='cabelo', nome='mecha', torce=0.3)
    # rabo de cavalo prateado baixo, preso por anel de latão, caindo nas costas
    t0 = V(cab.L((0.0, 0.16, -0.06)))
    tp = [t0, t0 + Vector((0.0, 0.05, -0.05)), t0 + Vector((0.005, 0.06, -0.14)), t0 + Vector((0.01, 0.05, -0.22))]
    B.osso('tranca', tp[0], tp[-1], 'head')
    B.peca(place(mk('sphere', u=12, v=8), t0, (0.07, 0.055, 0.06)), 'cabelo', 'head', contorno=0.8, nome='coque')
    def peso_rabo(co, tr, a=A(tp[0]), b=A(tp[-1])):
        k = float(np.clip((np.asarray(co, F) - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1))
        return {'head': 1 - k, 'tranca': k}
    pr = bezier(tp[0], tp[1] + Vector((0, 0.02, 0.0)), tp[3], 7)
    nrr = [Vector((0, 1, 0.2)).normalized()] * 7
    tufo_livre(B, pr, nrr, w=0.045, esp=0.03, mat='cabelo', peso=peso_rabo, nome='rabo', contorno=0.8, torce=0.6)
    B.peca(place(toro(1.0, 0.3, nu=14, nv=6), tp[1] + Vector((0, 0, 0.0)), (0.042, 0.042, 0.03), (40, 0, 0)), 'latao', peso_rabo, contorno=0.6, nome='anel')
    # ---- CHAPÉU PONTUDO LARGO de ponta quebrada (molas chapeu1, chapeu2), fita de acento
    c0 = A(cab.c); R = cab.R
    aba_z = 0.115
    def aba(P):
        q = (P - c0) @ R
        r = np.hypot(q[:, 0], q[:, 1] - 0.01)
        ond = 0.008 * np.sin(np.arctan2(q[:, 0], q[:, 1]) * 5)
        zc = aba_z + 0.034 * (r / 0.4) ** 2 - 0.02 + ond
        d = np.maximum(np.abs(q[:, 2] - zc) - 0.008, r - 0.4)
        return d
    lo = cab.c - Vector((0.46, 0.46, 0.1)); hi = cab.c + Vector((0.46, 0.46, 0.2))
    B.peca(sdf_bm(aba, lo, hi, 0.0035, 2600), 'chapeu', 'head', contorno=1.0, nome='aba')
    # copa em três trechos (o 2º e o 3º caem para trás e para o lado)
    base = V(cab.L((0, 0.01, aba_z - 0.01)))
    k1 = V(cab.L((0.0, 0.03, aba_z + 0.19)))          # r1: copa 1,3x, quebrada: o 3º trecho cai de lado
    k2 = V(cab.L((0.04, 0.12, aba_z + 0.35)))
    k3 = V(cab.L((0.17, 0.24, aba_z + 0.27)))
    B.osso('chapeu1', base, k1, 'head'); B.osso('chapeu2', k1, k2, 'chapeu1'); B.osso('chapeu3', k2, k3, 'chapeu2')
    pts = [base, base.lerp(k1, 0.5), k1, k1.lerp(k2, 0.5), k2, k2.lerp(k3, 0.6), k3]
    rad = [0.2, 0.15, 0.1, 0.07, 0.05, 0.028, 0.007]
    bm = tube(pts, rad, seg_n=16, n=2.2)
    for v in bm.verts:
        v.co += Vector((0.006 * math.sin(v.co.z * 90), 0.006 * math.cos(v.co.x * 70), 0.0))
    def peso_chapeu(co, tr, P0=A(base), P1=A(k1), P2=A(k2), P3=A(k3)):
        co = np.asarray(co, F)
        def t(a, b):
            d = b - a; return float(np.clip((co - a) @ d / (d @ d), 0, 1))
        t1, t2, t3 = t(P0, P1), t(P1, P2), t(P2, P3)
        if t3 > 0.05:
            return {'chapeu2': 1 - t3 * 0.7, 'chapeu3': t3 * 0.7}
        if t2 > 0.05:
            return {'chapeu1': 1 - t2, 'chapeu2': t2}
        return {'head': 1 - t1 * 0.8, 'chapeu1': t1 * 0.8}
    B.peca(bm, 'chapeu', peso_chapeu, contorno=1.0, nome='copa')
    fita = toro(1.0, 0.13, nu=24, nv=6)
    xform(fita, Matrix.Translation(V(cab.L((0, 0.012, aba_z + 0.025)))) @ Matrix(R.tolist()).to_4x4() @ Matrix.Diagonal((0.178, 0.17, 0.2, 1)))
    B.peca(fita, 'acento', 'head', contorno=0.7, nome='fita')
    B.marcas.append(('rebite', A(cab.L((0.15, -0.09, aba_z + 0.03))), 0.016, '#d0a040'))   # fivela da fita
    # ---- MANTO longo com barra bordada e forro vinho, faixa (acento) na cintura
    rows = [(S_['waist'] + 0.02, 0.15, 0.125, 0.004), (S_['hip'], 0.175, 0.15, 0.006), (0.14, 0.2, 0.17, 0.01), (0.07, 0.225, 0.19, 0.012), (0.02, 0.24, 0.2, 0.014)]
    sk = shell(rows, -180, 180, thick=0.012, seg=30)
    bmesh.ops.remove_doubles(sk, verts=sk.verts, dist=1e-5)
    barra(sk, 0.06, 0.014, 6.0)
    B.osso('manto', Vector((0, 0.02, S_['hip'])), Vector((0, 0.06, 0.03)), 'hips')
    def peso_saia(co, tr):
        k = float(np.clip((S_['hip'] + 0.02 - co[2]) / 0.2, 0, 1))
        side = 'L' if co[0] > 0 else 'R'
        lat = float(np.clip(abs(co[0]) / 0.18, 0, 1))
        frente = float(np.clip(-co[1] / 0.15, 0, 1))
        o = {'hips': 1 - k}
        o['thigh.' + side] = k * (0.35 + 0.25 * frente) * (0.4 + 0.6 * lat)
        o['manto'] = k - o['thigh.' + side]
        return o
    def mat_saia(P):
        return np.where(P[:, 2] < 0.075 + 0.01 * np.sin(np.arctan2(P[:, 0], P[:, 1]) * 6), 'bordado', 'manto')
    B.peca(sk, mat_saia, peso_saia, contorno=1.0, nome='saia')
    # faixa de acento larga com pontas caídas
    cinto(B, S_['waist'] - 0.005, 0.15, 0.124, 'acento', 0.02, 'latao')
    for dx, L2 in ((0.03, 0.12), (0.055, 0.09)):
        pts = [Vector((0.08 + dx * 0.3, -0.115, S_['waist'] - 0.01)), Vector((0.09 + dx * 0.5, -0.135, S_['waist'] - 0.06)), Vector((0.1 + dx, -0.14, S_['waist'] - L2))]
        B.peca(tube(pts, [0.02, 0.019, 0.016], seg_n=6, flat=0.25), 'acento', 'transfere', contorno=0.6, nome='faixa')
    # gola alta e mangas largas (sino) com o forro aparecendo
    gola(B, S_['neck'] - 0.005, 0.088, 0.08, 0.032, 'manto', yo=0.006)
    for s, sx in (('L', 1), ('R', -1)):
        el, wr = B.J('forearm.' + s)
        d = (wr - el).normalized()
        ext = loft([(0.0, 0.05, 0.05, 0, 2.0), (0.04, 0.062, 0.062, 0, 2.0), (0.075, 0.074, 0.074, 0, 2.0), (0.082, 0.074, 0.074, 0, 2.0)],
                   seg_n=14, cap_bot=False, cap_top=False)
        bmesh.ops.solidify(ext, geom=ext.faces[:], thickness=0.008)
        xform(ext, Matrix.Translation(el + d * 0.012) @ Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4())
        def mat_manga(P, e=A(el), dd=A(d)):
            return np.where((P - e) @ dd > 0.078, 'bordado', 'forro')
        B.peca(ext, 'manto', {'forearm.' + s: 0.8, 'antebraco_tw.' + s: 0.2}, contorno=1.0, nome='manga')
    # pergaminhos enrolados no cinto e amuleto (mola)
    for i, (x, z) in enumerate(((0.12, 0.25), (0.138, 0.22))):
        B.peca(tube([Vector((x, -0.07 + i * 0.02, z + 0.05)), Vector((x + 0.01, -0.09 + i * 0.02, z - 0.04))], [0.015, 0.015], seg_n=8),
               'pergaminho', 'hips', contorno=0.7, nome='pergaminho')
    am0 = Vector((0, -0.1, S_['neck'] - 0.02)); am1 = Vector((0, -0.13, S_['neck'] - 0.1))
    B.osso('amuleto', am0, am1, 'chest')
    B.peca(place(mk('sphere', u=10, v=7), am1, (0.022, 0.012, 0.026)), 'latao', 'amuleto', contorno=0.7, nome='amuleto')
    lanterna_cinto(B, (-0.13, -0.06, S_['waist'] - 0.02), 'hips', k=0.85)
    # ---- CAJADO retorcido com garras de ferro e CRISTAL aceso (osso 'cristal' para a luz)
    hole, g = B.info['empunhadura.R']
    w, a, gg, p = quadro_mao(B, 'R')
    B.osso('cajado', hole, hole + g * 0.12, 'hand.R')
    B.info['eixo.cajado'] = tuple(a)
    B.osso('prop', hole, hole + g * 0.1, 'hand.R')
    Lb, Lt = 0.32, 0.6
    us = np.linspace(-Lb, Lt, 30)
    path = [hole + g * u + p * (0.012 * math.sin(u * 14)) + a * (0.01 * math.sin(u * 9 + 1)) for u in us]
    rad = [0.014 + 0.004 * math.sin(u * 30) ** 2 + (0.006 if u > Lt - 0.08 else 0) for u in us]
    def mat_caj(P, h=A(hole), gx=A(g)):
        u = (P - h) @ gx
        return np.where((np.abs(u) < 0.055) | ((u > 0.2) & (u < 0.23)), 'couro', 'cajado')
    B.peca(tube(path, rad, seg_n=8), mat_caj, 'cajado', contorno=1.0, nome='cajado')
    top = hole + g * (Lt + 0.07)
    B.osso('cristal', top, top + g * 0.08, 'cajado')
    def cristal(P, c=A(top), gx=A(g), px=A(p), ax=A(a)):
        q = np.stack([(P - c) @ px, (P - c) @ ax, (P - c) @ gx], 1)
        th = np.arctan2(q[:, 1], q[:, 0]); r = np.hypot(q[:, 0], q[:, 1])
        sec = np.round(th / (math.pi / 3)) * (math.pi / 3)
        rh = r * np.cos(th - sec)                      # prisma hexagonal
        z = q[:, 2]
        larg = 0.036 * np.clip(1 - np.maximum(z - 0.03, 0) / 0.075, 0, 1) * np.clip(1 + np.minimum(z + 0.02, 0) / 0.05, 0, 1)
        d = np.maximum(rh - larg, np.abs(z - 0.02) - 0.085) * 0.7
        # lascas menores ao lado
        for k, (ox, oz, rr) in enumerate(((0.03, -0.01, 0.016), (-0.026, 0.0, 0.013))):
            d = np.minimum(d, S.d_roundcone(q, (ox * 0.4, 0, oz - 0.02), (ox, 0.01, oz + 0.04), rr, 0.002))
        return d
    cr = sdf_bm(cristal, A(top) - 0.15, A(top) + 0.15, 0.0022, 900)
    B.peca(cr, 'cristal', 'cajado', contorno=0.6, nome='cristal')
    for i in range(3):
        an = i / 3 * 2 * math.pi
        o = p * math.cos(an) + a * math.sin(an)
        pts = [hole + g * (Lt - 0.02) + o * 0.016, hole + g * (Lt + 0.04) + o * 0.042, hole + g * (Lt + 0.1) + o * 0.022]
        B.peca(tube(pts, [0.006, 0.0055, 0.003], seg_n=5), 'ferro', 'cajado', contorno=0.6, nome='garra')
    B.info['cristal'] = top
    corretivas(B)
    B.S = S_
    return B

# ================================================================== CLÉRIGO
def clerigo():
    B = Boneco('clerigo', 2404)
    S_ = dict(hip=0.22, waist=0.285, chest=0.356, neck=0.425, headb=0.446, headt=0.82, shz=0.402, shw=0.15, ua=0.1, fa=0.092, hl=0.06,
              legx=0.08, knee=0.118, ankle=0.045, braco_ang=50)
    esqueleto(B, S_)
    B.info['altura'] = 0.88
    base_mats(B, '#b98262', cabelo='#3a2a20', sobr='#3a2a20')
    B.mat('habito', tipo='tecido', cor='#5a4232', cor2='#46322a', trama=0.0028, remendos=1)        # hábito de lã parda
    B.mat('tabardo', tipo='tecido', cor='#d6ccb4', cor2='#bcae92', trama=0.0024)                  # tabardo creme
    B.mat('sigilo', tipo='tecido', cor='#8a2a22', cor2='#6a1e18', trama=0.0018)                   # sigilo vermelho-ferrugem
    B.mat('malha', tipo='metal', cor='#7a7e86', ferrugem=0.35, rough=0.5, martelo=0.004)          # cota de malha
    B.mat('couro', tipo='couro', cor='#6a4228', cor2='#4e2e1c', grao=0.003)
    B.mat('bota', tipo='couro', cor='#3a281a', grao=0.003)
    B.mat('latao', tipo='metal', cor='#c09040', ferrugem=0.2, rough=0.3, cor_ferrugem='#4a5a3a')
    B.mat('ferro', tipo='metal', cor='#55585e', ferrugem=0.45, rough=0.42)
    B.mat('cabo', tipo='madeira', cor='#6a4226', cor2='#40261a', aneis=200)
    B.mat('vidro', tipo='emissivo', cor='#ffd88a', forca=1.0, costura=False, sujeira=0.0, desgaste=0.0)
    B.mat('barba', tipo='cabelo', cor='#4a3424', cor2='#2e2018', eixo=(0, -0.3, -1))
    B.mat('calca', tipo='tecido', cor='#3a3230', trama=0.002)
    # ---- corpo atarracado e barrigudo
    tronco(B, S_, 'habito', larg=1.12, prof=1.1, barriga=1.14, ombro=1.0)
    pescoco(B, S_, 'pele', r=0.054)
    for s in ('L', 'R'):
        braco(B, S_, s, 'malha', 'malha', r=1.08)
        mao(B, s, 'pele', 'punho', k=1.08)
        perna(B, S_, s, 'calca', 'bota', r=1.08, bota_k=1.1, cano=0.13)
    for s in ('L', 'R'):
        el, wr = B.J('forearm.' + s)
        B.pinta(lambda P, a=A(el), b=A(wr): S.d_roundcone(P, a + (b - a) * 0.35, b, 0.06, 0.055), 'couro', 4, so=['malha'])
    cab = Cabeca(B, S_, 'pele', tilt=-11, larg=1.03, alt=0.98, queixo=1.05, mandibula=1.1, nariz='batata', orelha=1.1, bochecha=1.08)
    pm, nm, up = rosto(B, cab, '#b98262', olho_x=0.066, olho_z=0.0, olho_w=0.056, olho_h=0.064, boca_z=-0.1, boca_w=0.04,
                       sobr_k=1.35, sobr_ang=-10, boca_base='sorriso')
    B.mats['pele']['rubor'] = [(A(cab.L((sx * 0.1, -0.15, -0.06))), 0.055, 0.55) for sx in (-1, 1)] + [(A(cab.L((0, -0.2, -0.04))), 0.035, 0.6)] + \
        [(A(cab.L((0, -0.05, 0.17))), 0.12, 0.25)]
    # tonsura: coroa de cabelo curto em volta (careca no alto)
    c0 = A(cab.c); R = cab.R
    def coroa(P):
        q = (P - c0) @ R
        out = S.d_supere(q, (0, 0.01, 0.0), (0.19, 0.178, 0.185), 2.45)
        inn = S.d_supere(q, (0, 0.01, 0.0), (0.175, 0.163, 0.17), 2.45)
        d = np.maximum(out, -inn)
        d = np.maximum(d, q[:, 2] - 0.08 + 0.03 * np.clip(-q[:, 1] / 0.2, 0, 1))      # só a faixa baixa
        d = np.maximum(d, -(q[:, 2] + 0.06 - 0.12 * np.clip(q[:, 1] / 0.18, 0, 1)))
        d = np.maximum(d, -S.d_ellipsoid(q, (0, -0.2, -0.05), (0.15, 0.15, 0.2)))
        return d
    # r1: coroa da tonsura em 9 tufos curtos e talhados (de uma têmpora à outra pela nuca)
    # r2b: 6 massas curtas (no lugar de 9 cunhas)
    for i in range(6):
        az = 62 + i * (236 / 5)
        massa_sup(B, cab, [(az, 10 + 3 * math.sin(i * 1.7), 0.0), (az + 3, -3, 0.001), (az + 6 * math.sin(i), -16, 0.002)], w=0.075, esp=0.013,
                  lift=0.002, n=10, mat='barba', nome='tonsura', torce=0.2, pico=0.35)
    # BARBA cheia em LEQUE de tufos-cunha (osso 'barba', mola leve) e bigode em cunhas
    b0 = V(cab.L((0, -0.13, -0.1))); b1 = V(cab.L((0, -0.17, -0.3)))
    B.osso('barba', b0, b1, 'head')
    def peso_barba(co, tr, p0=A(b0), p1=A(b1)):
        d = p1 - p0
        k = float(np.clip((np.asarray(co, F) - p0) @ d / (d @ d), 0, 1))
        return {'head': 1 - k * 0.8, 'barba': k * 0.8}
    fwd = Vector((R @ A((0, -1, 0))).tolist())
    # r2b: barba em 5 MASSAS grandes (seção em lente, raiz escura -> ponta clara, AO entre elas), no lugar de 9 cunhas
    for i in range(5):
        u = (i - 2) / 2.0
        raiz = V(cab.L((u * 0.15, -0.105 - 0.05 * (1 - abs(u)), -0.075 - 0.05 * (1 - u * u))))
        meio = V(cab.L((u * 0.135, -0.175 - 0.03 * (1 - abs(u)), -0.17 - 0.03 * (1 - abs(u)))))
        ponta = V(cab.L((u * 0.07, -0.165 - 0.02 * (1 - abs(u)), -0.27 - 0.05 * (1 - abs(u)) + 0.012 * (i % 2))))
        nrm = [(fwd + Vector((u * 0.5, 0, 0))).normalized()] * 3
        massa_livre(B, [raiz, meio, ponta], nrm, w=0.062 - 0.012 * abs(u), esp=0.03, n=14, mat='barba', peso=peso_barba, nome='barba',
                    contorno=0.9, torce=0.35 * u, w0k=0.9)
    for sx in (-1, 1):
        a0 = pm + up * 0.02 + nm * 0.012
        for dx, dz, w in ((0.035, -0.01, 0.014), (0.06, -0.03, 0.01)):
            pts = bezier(a0 + Vector((sx * 0.004, 0, 0)), a0 + Vector((sx * dx * 0.6, -0.008, dz * 0.2)), a0 + Vector((sx * dx, -0.004, dz)), 4)
            tufo_livre(B, pts, [nm] * 4, w=w, esp=0.01, mat='barba', nome='bigode', contorno=0.6, w0k=0.9)
    # ---- TABARDO creme por cima do hábito (frente e costas), sigilo do prumo, barra com franja de acento
    def tabardo(P, sinal):
        out = S.d_supere(P, (0, 0.0, 0.3), (0.165, 0.14, 0.17), 2.6)
        inn = S.d_supere(P, (0, 0.0, 0.3), (0.152, 0.127, 0.157), 2.6)
        d = np.maximum(out, -inn)
        d = np.maximum(d, np.abs(P[:, 0]) - 0.105)
        d = np.maximum(d, sinal * P[:, 1])
        d = np.maximum(d, P[:, 2] - 0.44)
        return d
    rows_t = None
    for sinal, nome in ((1, 'tab_frente'), (-1, 'tab_costas')):
        B.peca(sdf_bm(lambda P, s_=sinal: tabardo(P, s_), (-0.2, -0.2, 0.12), (0.2, 0.2, 0.47), 0.0032, 1500), 'tabardo', 'transfere', contorno=1.0, nome=nome)
    # aba que desce até o joelho (mola 'tabardo'), na frente
    B.osso('tabardo', Vector((0, -0.14, S_['hip'])), Vector((0, -0.16, 0.08)), 'hips')
    aba_ = shell([(0.2, 0.17, 0.155, -0.004), (0.15, 0.18, 0.165, -0.008), (0.09, 0.185, 0.17, -0.012)], 145, 215, thick=0.01, seg=8)
    barra(aba_, 0.11, 0.012, 9)
    B.peca(aba_, 'tabardo', lambda co, tr: (lambda k: {'hips': 1 - k, 'tabardo': k})(float(np.clip((0.2 - co[2]) / 0.1, 0, 1))), contorno=1.0, nome='aba_tab')
    def sigilo(P, N, alb, rough, metal, hgt, acc, emis, Mi, mid):
        m = (Mi == mid['tabardo']) & (P[:, 1] < -0.1)
        x, z = P[:, 0], P[:, 2]
        from pintura import sstep
        e = 0.0016
        gota = sstep(e, -e, S.d_roundcone(np.c_[x, np.zeros_like(x), z], (0, 0, 0.3), (0, 0, 0.2), 0.045, 0.01))
        fio = sstep(0.006 + e, 0.006 - e, np.abs(x)) * sstep(0.3 - e, 0.3 + e, z) * sstep(0.42 + e, 0.42 - e, z)
        trav = sstep(0.007 + e, 0.007 - e, np.abs(z - 0.38)) * sstep(0.045 + e, 0.045 - e, np.abs(x))
        lasca = sstep(0.28, 0.33, S.fbm3(P, 150, 3, 41))
        mm = (m * np.maximum(np.maximum(gota, fio), trav) * lasca)[:, None]
        alb[:] = alb * (1 - mm * 0.85) + A((0.52, 0.16, 0.13)) * mm * 0.85
        hgt += 0.4 * mm[:, 0]
        # barra de acento (faixa tingida pela cor do jogador) na borda inferior da frente
        b = (Mi == mid['tabardo']) & (P[:, 2] < 0.125) & (P[:, 1] < -0.05)
        acc[b] = 1.0
    B.marcas.append(('fn', sigilo))
    # estola de acento sobre os ombros
    path = [Vector((0.075, -0.07, 0.3)), Vector((0.085, -0.1, 0.38)), Vector((0.06, -0.06, 0.435)), Vector((0.0, 0.06, 0.44)),
            Vector((-0.06, -0.06, 0.435)), Vector((-0.085, -0.1, 0.38)), Vector((-0.075, -0.07, 0.3))]
    B.peca(tube(path, [0.022] * len(path), seg_n=6, flat=0.25), 'acento', 'transfere', contorno=0.7, nome='estola')
    cinto(B, S_['waist'] - 0.01, 0.17, 0.15, 'couro', 0.018, 'latao')
    # contas de oração pendendo do cinto
    for i in range(7):
        t = i / 6
        c = Vector((-0.09 - 0.02 * math.sin(t * 3), -0.15 - 0.005 * t, S_['waist'] - 0.03 - 0.09 * t))
        B.peca(place(mk('sphere', u=8, v=6), c, (0.011, 0.011, 0.011)), 'cabo', 'transfere', contorno=0.5, nome='conta')
    # ---- MAÇA DE GUERRA flangeada na mão direita (osso 'maca_cabeca' atrasa por inércia)
    hole, g = B.info['empunhadura.R']
    w, a, gg, p = quadro_mao(B, 'R')
    B.osso('maca', hole, hole + g * 0.12, 'hand.R')
    B.info['eixo.maca'] = tuple(a)
    B.osso('prop', hole, hole + g * 0.1, 'hand.R')
    Lc = 0.48                                # r1: cabo 1,2x
    ch = hole + g * Lc
    B.osso('maca_cabeca', hole + g * (Lc - 0.08), ch + g * 0.08, 'maca')
    cabo = tube([hole - g * 0.07, hole + g * (Lc - 0.03)], [0.014, 0.013], seg_n=8)
    def mat_cabo(P, h=A(hole), gx=A(g)):
        u = (P - h) @ gx
        return np.where(np.abs(u) < 0.05, 'couro', 'cabo')
    B.peca(cabo, mat_cabo, 'maca', contorno=1.0, nome='cabo')
    B.peca(place(mk('sphere', u=10, v=7), hole - g * 0.075, (0.022, 0.022, 0.022)), 'latao', 'maca', contorno=0.8, nome='pomo')
    def cabeca_maca(P, c=A(ch), gx=A(g), px=A(p), ax=A(a)):
        q = np.stack([(P - c) @ px, (P - c) @ ax, (P - c) @ gx], 1) / 1.2      # r1: cabeça 1,2x
        d = S.d_ellipsoid(q, (0, 0, 0), (0.05, 0.05, 0.068))
        th = np.arctan2(q[:, 1], q[:, 0])
        fl = np.abs(np.sin(th * 3)) * 0.0       # flanges
        r = np.hypot(q[:, 0], q[:, 1])
        sec = (np.round(th / (math.pi / 3)) * (math.pi / 3))
        qx = np.cos(sec) * q[:, 0] + np.sin(sec) * q[:, 1]
        qy = -np.sin(sec) * q[:, 0] + np.cos(sec) * q[:, 1]
        flange = S.d_box(np.c_[qx, qy, q[:, 2]], (0.058, 0, 0), (0.04, 0.009, 0.062), None, 0.006)
        d = S.smin(d, flange, 0.006)
        d = S.smin(d, S.d_cyl(q, (0, 0, -0.085), (0, 0, -0.05), 0.022, 0.004), 0.004)
        d = S.smin(d, S.d_roundcone(q, (0, 0, 0.05), (0, 0, 0.085), 0.02, 0.006), 0.004)
        return d * 1.2
    B.peca(sdf_bm(cabeca_maca, A(ch) - 0.17, A(ch) + 0.17, 0.0025, 2000), 'ferro', 'maca_cabeca', contorno=1.0, nome='cabeca_maca')
    # ---- LANTERNA SAGRADA erguida na mão esquerda, pendurada numa corrente curta (osso 'lanterna', mola)
    holeL, gL = B.info['empunhadura.L']
    wL, aL, gL2, pL = quadro_mao(B, 'L')
    top = holeL + gL * 0.03
    lb = top - Vector((0, 0, 0.17))
    B.osso('lanterna', top, lb, 'hand.L')
    B.info['eixo.lanterna'] = tuple(aL)
    for i in range(5):
        c = top.lerp(top - Vector((0, 0, 0.06)), i / 4)
        B.peca(place(toro(1.0, 0.3, nu=10, nv=5), c, (0.01, 0.01, 0.012), (0, 90 * (i % 2), 0)), 'ferro', 'lanterna', contorno=0.4, nome='corrente')
    k = 1.6                               # r1: lanterna sagrada 1,6x (ícone do Clérigo)
    c = top - Vector((0, 0, 0.07 + 0.045 * k))
    B.peca(place(mk('cyl', seg=12), c, (0.032 * k, 0.032 * k, 0.04 * k)), 'vidro', 'lanterna', contorno=0.6, nome='vidro')
    B.peca(place(mk('cyl', seg=12, r2=0.35), c + Vector((0, 0, 0.055 * k)), (0.044 * k, 0.044 * k, 0.022 * k)), 'latao', 'lanterna', contorno=0.8, nome='tampa')
    B.peca(place(mk('cyl', seg=12), c - Vector((0, 0, 0.046 * k)), (0.04 * k, 0.04 * k, 0.009 * k)), 'latao', 'lanterna', contorno=0.8, nome='base')
    B.peca(place(mk('cyl', seg=12, r2=0.2), c - Vector((0, 0, 0.065 * k)), (0.026 * k, 0.026 * k, 0.015 * k)), 'latao', 'lanterna', contorno=0.8, nome='gota')
    for an in range(6):
        t = math.radians(30 + 60 * an)
        o = Vector((math.cos(t), math.sin(t), 0)) * 0.034 * k
        B.peca(tube([c + o - Vector((0, 0, 0.042 * k)), c + o + Vector((0, 0, 0.042 * k))], [0.004 * k] * 2, seg_n=5), 'latao', 'lanterna', contorno=0.5, nome='grade')
    # sol da guilda (aro de raios) no topo da lanterna
    B.peca(place(toro(1.0, 0.16, nu=18, nv=5), c + Vector((0, 0, 0.09 * k)), (0.03 * k, 0.03 * k, 0.03 * k), (90, 0, 0)), 'latao', 'lanterna', contorno=0.6, nome='sol')
    B.info['lanterna'] = c
    corretivas(B)
    B.S = S_
    return B

HEROIS3 = {'arqueira': arqueira, 'maga': maga, 'clerigo': clerigo}
