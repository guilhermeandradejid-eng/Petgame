# Os 4 heróis clássicos da Guilda do Prumo (v3b): Cavaleiro, Arqueira, Maga e Clérigo. Arquétipos conhecidos,
# estilizados: 2,25 cabeças, rosto talhado com olhos de botão, corpo contínuo com deformação de verdade, figurino de
# paleta própria (a cor do jogador entra só no acento: pluma, lenço, penas da flecha, fita do chapéu, fita da
# lanterna), lanterna da guilda no cinto, fuligem, remendos.
import math
import numpy as np
import bmesh
from mathutils import Vector, Matrix
import sdf as S
from construtor import *
from corpo import *
from malha import loft, tube, mk, place, xform

F = np.float32

def base_mats(B, pele, cabelo='#4a3020', sobr=None):
    B.mat('pele', tipo='pele', cor=pele, rubor=[], sujeira=0.3)   # r1: pele sem manchas de sujeira nas quinas do rosto talhado
    B.mat('olho', tipo='liso', cor='#101010')
    B.mat('sobrancelha', tipo='cabelo', cor=sobr or cabelo, cor2='#1a120c', eixo=(1, 0, 0.2), costura=False, desgaste=0.0)
    B.mat('boca', tipo='boca', cor='#4a1a1e', costura=False, sujeira=0.0, desgaste=0.0)
    B.mat('acento', tipo='acento', cor='#d6d2cc', cor2='#bcb6ae', trama=0.0018, costura=True)
    B.mat('vidro', tipo='emissivo', cor='#ffd27a', forca=1.0, costura=False, sujeira=0.0, desgaste=0.0)

def lanterna_cinto(B, pos, osso_pai='hips', k=1.0, lado=1):
    """lanterna de guilda pendurada no cinto (osso com mola): armação de latão, vidro aceso, alça."""
    p = Vector(pos)
    B.osso('lanterna', p + Vector((0, 0, 0.012)), p + Vector((0, 0, -0.06)), osso_pai)
    top = p + Vector((0, 0, -0.012))
    c = top + Vector((0, 0, -0.04 * k))
    B.peca(place(mk('cyl', seg=10), c, (0.022 * k, 0.022 * k, 0.026 * k)), 'vidro', 'lanterna', contorno=0.6)
    B.peca(place(mk('cyl', seg=10, r2=0.55), c + Vector((0, 0, 0.032 * k)), (0.03 * k, 0.03 * k, 0.012 * k)), 'latao', 'lanterna', contorno=0.8)
    B.peca(place(mk('cyl', seg=10), c - Vector((0, 0, 0.031 * k)), (0.028 * k, 0.028 * k, 0.007 * k)), 'latao', 'lanterna', contorno=0.8)
    for a in range(4):
        t = math.radians(45 + 90 * a)
        o = Vector((math.cos(t), math.sin(t), 0)) * 0.024 * k
        B.peca(tube([c + o - Vector((0, 0, 0.028 * k)), c + o + Vector((0, 0, 0.028 * k))], [0.0035 * k] * 2, seg_n=5), 'latao', 'lanterna', contorno=0.5)
    B.peca(tube([c + Vector((0.016 * k, 0, 0.042 * k)), c + Vector((0, 0, 0.062 * k)), c + Vector((-0.016 * k, 0, 0.042 * k))], [0.003 * k] * 3, seg_n=5), 'latao', 'lanterna', contorno=0.5)
    B.info['lanterna'] = c

def cinto(B, z, rx, ry, mat='couro', larg=0.022, fivela='latao', yo=0.0):
    bm = toro(1.0, larg / max(rx, ry) * 1.0, nu=28, nv=6, flat=1.0)
    for v in bm.verts:
        v.co.x *= rx; v.co.y = v.co.y * ry + yo; v.co.z = v.co.z * max(rx, ry) * 0.9 + z
    B.peca(bm, mat, 'transfere', contorno=0.7, nome='cinto')
    B.peca(caixa((0, yo - ry - 0.008, z), (0.026, 0.008, 0.022), bev=0.004), fivela, 'transfere', contorno=0.7)
    B.marcas.append(('rebite', (0, yo - ry - 0.017, z), 0.005, '#d8b060'))

# ================================================================== CAVALEIRO
def cavaleiro():
    B = Boneco('cavaleiro', 2101)
    S_ = dict(hip=0.225, waist=0.29, chest=0.36, neck=0.43, headb=0.452, headt=0.83, shz=0.405, shw=0.152, ua=0.104, fa=0.094, hl=0.06,
              legx=0.08, knee=0.122, ankle=0.045, braco_ang=50)
    esqueleto(B, S_)
    B.info['altura'] = 0.95
    base_mats(B, '#d9a07c', cabelo='#5a3622')
    B.mat('gibao', tipo='tecido', cor='#6e2c30', cor2='#57212a', acolchoado=22, trama=0.0024, linha='#c8a878', remendos=1)
    B.mat('calca', tipo='tecido', cor='#3a3940', cor2='#2c2c33', trama=0.002)
    B.mat('couro', tipo='couro', cor='#6e4228', cor2='#5a321e', grao=0.0035)
    B.mat('bota', tipo='couro', cor='#3e2619', cor2='#2e1c12', grao=0.003)
    B.mat('aco', tipo='metal', cor='#6a717c', ferrugem=0.35, rough=0.34, cor_ferrugem='#6e4a30')
    B.mat('aco_esc', tipo='metal', cor='#4a4f58', ferrugem=0.5, rough=0.4)
    B.mat('latao', tipo='metal', cor='#b8893e', ferrugem=0.2, rough=0.3, cor_ferrugem='#4a5a3a')
    B.mat('ferro', tipo='metal', cor='#45474c', ferrugem=0.6, rough=0.45)
    B.mat('madeira', tipo='madeira', cor='#9a6a3e', cor2='#5e3a20', eixo=(0, 0, 1), aneis=180)
    B.mat('cabo', tipo='couro', cor='#4a2c1c', grao=0.002)
    B.mat('cabelo', tipo='cabelo', cor='#5a3622', cor2='#3a2214', eixo=(0, 0.3, -1))
    # ---- corpo contínuo
    tronco(B, S_, 'gibao', larg=1.12, prof=1.05, barriga=1.05)
    pescoco(B, S_, 'pele', r=0.052)
    for s in ('L', 'R'):
        braco(B, S_, s, 'gibao', 'aco', r=1.1)
        mao(B, s, 'couro', 'punho', k=1.08)
        perna(B, S_, s, 'calca', 'bota', r=1.08, bota_k=1.12, cano=0.15)
    # manopla: punho de couro com placa até o meio do antebraço
    for s in ('L', 'R'):
        el, wr = B.J('forearm.' + s)
        B.pinta(lambda P, w=A(wr): np.linalg.norm(P - w, axis=1) - 0.032, 'couro', 4, so=['aco'])
    cab = Cabeca(B, S_, 'pele', tilt=-11, larg=1.0, alt=1.0, queixo=1.15, mandibula=1.2, nariz='quebrado', orelha=1.0)
    # ---- rosto: sobrancelha grossa, boca reta, barba rala, cicatriz
    pm, nm, up = rosto(B, cab, '#d9a07c', olho_x=0.07, olho_z=-0.005, olho_w=0.058, olho_h=0.064, boca_z=-0.108, boca_w=0.04, sobr_k=1.2, sobr_ang=-6)
    B.mats['pele']['rubor'] = [(A(cab.L((sx * 0.1, -0.15, -0.07))), 0.05, 0.55) for sx in (-1, 1)] + [(A(cab.L((0, -0.2, -0.035))), 0.03, 0.5)] + \
        [(A(cab.L((sx * 0.185, 0.01, -0.01))), 0.04, 0.6) for sx in (-1, 1)]
    jaw_c = A(cab.L((0, -0.07, -0.12)))
    B.mats['pele']['barba_rala'] = lambda P, c=jaw_c: np.maximum(S.d_ellipsoid(P, c, (0.13, 0.11, 0.08)), -(P[:, 2] - (c[2] - 0.08)))
    # bigode curto e grosso: duas cunhas por lado (r1, geometria talhada)
    from cabelo import tufo_sup, tufo_livre, bezier
    for sx in (-1, 1):
        a0 = pm + up * 0.017 + nm * 0.008
        for j, (dx, dz, w) in enumerate(((0.03, -0.006, 0.011), (0.05, -0.02, 0.008))):
            pts = bezier(a0 + Vector((sx * 0.004, 0, 0.002)), a0 + Vector((sx * dx * 0.6, -0.006, dz * 0.2)), a0 + Vector((sx * dx, -0.002, dz)), 4)
            tufo_livre(B, pts, [nm] * 4, w=w, esp=0.008, mat='cabelo', nome='bigode', contorno=0.6, w0k=0.9)
    # mechas castanhas escapando por baixo da viseira, sobre a testa
    for az0, az1, el0, el1 in ((-26, -40, 34, 16), (-6, -14, 36, 18), (14, 24, 35, 17)):
        tufo_sup(B, cab, az0, el0, az1, el1, w=0.03, esp=0.014, lift=0.004, sai=0.006, n=5, mat='cabelo', nome='mecha', torce=0.3)
    # cicatriz na sobrancelha esquerda (marca pintada)
    cz = A(cab.L((-0.07, -0.17, 0.07)))
    def cicatriz(P, N, alb, rough, metal, hgt, acc, emis, M, mid, c=cz):
        d = np.abs((P - c) @ A((0.85, 0, 0.5)))
        m = (d < 0.003) & (np.linalg.norm(P - c, axis=1) < 0.035) & (M == mid['pele'])
        alb[m] = alb[m] * 0.75 + A((0.85, 0.55, 0.5)) * 0.25; hgt[m] += 0.8
    B.marcas.append(('fn', cicatriz))
    # ---- elmo de viseira erguida com crista e pluma (rígido na cabeça)
    c0 = A(cab.c); R = cab.R
    def elmo(P):
        q = (P - c0) @ R
        out = S.d_supere(q, (0, 0.004, 0.012), (0.205, 0.19, 0.2), 2.4)
        inn = S.d_supere(q, (0, 0.004, 0.012), (0.19, 0.175, 0.185), 2.4)
        d = np.maximum(out, -inn)
        # abertura do rosto e corte da nuca
        face = S.d_box(q, (0, -0.2, -0.075), (0.128, 0.12, 0.158), None, 0.045)
        d = np.maximum(d, -face)
        d = np.maximum(d, -(q[:, 2] + 0.05))
        # aba da nuca levemente aberta + crista
        crista = S.d_box(q, (0, 0.03, 0.212), (0.015, 0.165, 0.045), None, 0.012)    # r1: crista 1,3x
        return S.smin(d, crista, 0.01)
    lo = cab.c - Vector((0.26, 0.26, 0.2)); hi = cab.c + Vector((0.26, 0.26, 0.28))
    B.peca(sdf_bm(elmo, lo, hi, 0.004, 3000), 'aco', 'head', contorno=1.0, nome='elmo')
    # viseira erguida (concha sobre a testa, presa por rebites nas têmporas)
    def viseira(P):
        q = (P - c0) @ R
        q2 = q.copy(); q2[:, 2] -= 0.12
        out = S.d_supere(q2, (0, 0.0, 0.0), (0.215, 0.205, 0.13), 2.2)
        inn = S.d_supere(q2, (0, 0.0, 0.0), (0.2, 0.19, 0.115), 2.2)
        d = np.maximum(out, -inn)
        d = np.maximum(d, q[:, 1] + 0.05)          # só a frente
        d = np.maximum(d, -(q[:, 2] - 0.112))       # só acima da testa
        return d
    B.peca(sdf_bm(viseira, lo, hi, 0.004, 1600), 'aco_esc', 'head', contorno=1.0, nome='viseira')
    # r1: NASAL (barra de aço que desce da testa do elmo e cobre a ponte do nariz) — ícone de cavaleiro lido de cima
    from cabelo import cunha
    npts = [Vector(cab.L((0, -0.196, 0.15))), Vector(cab.L((0, -0.214, 0.075))), Vector(cab.L((0, -0.226, 0.01))), Vector(cab.L((0, -0.228, -0.02)))]
    nn_ = Vector((R @ A((0, -1, 0.2))).tolist())
    B.peca(cunha(npts, [nn_] * 4, [0.016, 0.014, 0.013, 0.015], [0.007, 0.007, 0.007, 0.006], ponta=False), 'aco_esc', 'head', contorno=1.0, nome='nasal')
    B.marcas.append(('rebite', A(cab.L((0, -0.205, 0.12))), 0.008, '#c89848'))
    for sx in (-1, 1):
        B.marcas.append(('rebite', A(cab.L((sx * 0.205, -0.03, 0.09))), 0.011, '#c89848'))
    for i in range(7):
        t = (i - 3) / 3.0
        B.marcas.append(('rebite', A(cab.L((t * 0.12, -0.19 + abs(t) * 0.04, 0.1 + abs(t) ** 2 * 0.01))), 0.0055, '#8a8e96'))
    # pluma (acento, mola): tufo ao longo de um arco da crista para trás
    pb = cab.L((0, 0.0, 0.215)); pe = cab.L((0, 0.2, 0.25))
    B.osso('pluma', Vector(pb.tolist()), Vector(pe.tolist()), 'head')
    path = [Vector(cab.L((0, -0.05 + 0.13 * t, 0.235 + 0.1 * math.sin(t * 2.2) - 0.03 * t))) for t in np.linspace(0, 2.2, 9)]
    rad = [r * 1.25 for r in (0.025, 0.045, 0.058, 0.062, 0.06, 0.052, 0.04, 0.026, 0.008)]   # r1: pluma 1,25x
    bm = tube(path, rad, seg_n=10, flat=0.55)
    pl0 = A(pb)
    B.peca(bm, 'acento', lambda co, tr, p0=pl0: (lambda k: {'head': 1 - k, 'pluma': k})(float(np.clip(np.linalg.norm(co - p0) / 0.12, 0, 1))),
           contorno=1.0, nome='pluma')
    B.mats['acento'].update(tipo='acento', trama=0.0016)
    # ---- peitoral, ombreiras, saiote de placas
    def peitoral(P):
        out = S.d_supere(P, (0, 0.004, 0.335), (0.182, 0.148, 0.118), 2.4)
        inn = S.d_supere(P, (0, 0.004, 0.335), (0.168, 0.134, 0.104), 2.4)
        d = np.maximum(out, -inn)
        d = np.maximum(d, P[:, 1] - 0.0)                     # só a frente
        d = np.maximum(d, P[:, 2] - 0.43)
        d = np.maximum(d, -(P[:, 2] - 0.262))
        # gola em V
        d = np.maximum(d, -S.d_box(P, (0, -0.15, 0.45), (0.05, 0.1, 0.05), S.rot(0, 45, 0), 0.01))
        return d
    B.peca(sdf_bm(peitoral, (-0.22, -0.2, 0.2), (0.22, 0.06, 0.48), 0.0035, 2600), 'aco', 'transfere', contorno=1.0, nome='peitoral')
    for i, z in enumerate((0.3, 0.34, 0.38)):
        for sx in (-1, 1):
            B.marcas.append(('rebite', (sx * 0.13, -0.085 - 0.012 * (i == 1), z), 0.006, '#c89848'))
    # ombreira grande no lado do escudo (esquerdo) e pequena no da espada
    for s, sx, k in (('L', 1, 1.25), ('R', -1, 0.95)):
        sh, el = B.J('upperarm.' + s)
        cc = A(sh) + A((sx * 0.01, 0.0, 0.03))
        Rm = S.align(A((sx * 0.5, 0, 1.0)))
        def omb(P, cc=cc, Rm=Rm, k=k):
            q = (P - cc) @ Rm
            out = S.d_ellipsoid(q, (0, 0, 0), (0.085 * k, 0.08 * k, 0.07 * k))
            inn = S.d_ellipsoid(q, (0, 0, -0.008), (0.073 * k, 0.068 * k, 0.06 * k))
            d = np.maximum(out, -inn)
            d = np.maximum(d, -(q[:, 2] + 0.01))
            lam = S.d_ellipsoid(q, (0, 0, -0.03 * k), (0.09 * k, 0.085 * k, 0.05 * k))
            lam = np.maximum(lam, -S.d_ellipsoid(q, (0, 0, -0.036 * k), (0.08 * k, 0.075 * k, 0.045 * k)))
            lam = np.maximum(lam, -(q[:, 2] + 0.055 * k))
            lam = np.maximum(lam, q[:, 2] + 0.02 * k)
            return np.minimum(d, lam)
        lo_ = cc - 0.13 * k; hi_ = cc + 0.13 * k
        ws = {'shoulder.' + s: 0.45, 'upperarm.' + s: 0.25, 'ombro_aux.' + s: 0.3}
        B.peca(sdf_bm(omb, lo_, hi_, 0.0032, 1400), 'aco', ws, contorno=1.0, nome='ombreira')
        top = cc + Rm @ A((0, 0, 0.07 * k))
        for a in range(5):
            t = math.radians(a * 72)
            B.marcas.append(('rebite', cc + Rm @ A((math.cos(t) * 0.055 * k, math.sin(t) * 0.05 * k, 0.042 * k)), 0.0055, '#c89848'))
    def saiote(P):
        out = S.d_ellipsoid(P, (0, 0.005, 0.25), (0.158, 0.128, 0.12))
        inn = S.d_ellipsoid(P, (0, 0.005, 0.25), (0.146, 0.116, 0.11))
        d = np.maximum(out, -inn)
        d = np.maximum(d, P[:, 2] - 0.27)
        d = np.maximum(d, -(P[:, 2] - 0.16))
        d = np.maximum(d, P[:, 1] - 0.03)
        # fenda central (as duas placas da frente)
        d = np.maximum(d, -S.d_box(P, (0, -0.15, 0.17), (0.012, 0.05, 0.05), None, 0.004))
        return d
    def peso_saiote(co, tr):
        k = float(np.clip((0.27 - co[2]) / 0.1, 0, 1))
        o = {'hips': 1 - 0.55 * k}
        side = 'L' if co[0] > 0 else 'R'
        o['thigh.' + side] = 0.55 * k
        return o
    B.peca(sdf_bm(saiote, (-0.2, -0.17, 0.13), (0.2, 0.06, 0.3), 0.0032, 1600), 'aco_esc', peso_saiote, contorno=1.0, nome='saiote')
    for sx in (-1, 1):
        for z in (0.24, 0.2):
            B.marcas.append(('rebite', (sx * 0.06, -0.132 + (0.24 - z) * 0.1, z), 0.005, '#c89848'))
    cinto(B, 0.275, 0.152, 0.123, 'couro', 0.016, 'latao')
    # joelheiras
    for s, sx in (('L', 1), ('R', -1)):
        th, kn = B.J('thigh.' + s)
        cc = A(kn) + A((0, -0.045, 0.005))
        def jo(P, cc=cc):
            out = S.d_ellipsoid(P, cc, (0.048, 0.03, 0.045))
            return np.maximum(out, -S.d_ellipsoid(P, cc + A((0, 0.012, 0)), (0.04, 0.026, 0.04)))
        B.peca(sdf_bm(jo, cc - 0.07, cc + 0.07, 0.0025, 500), 'aco', {'joelho.' + s: 0.5, 'shin.' + s: 0.3, 'thigh.' + s: 0.2}, contorno=1.0)
        B.marcas.append(('rebite', cc + A((0, -0.03, 0)), 0.007, '#c89848'))
    # lenço da guilda (acento) no pescoço, com ponta caída
    bm = toro(1.0, 0.24, nu=22, nv=7)
    for v in bm.verts:
        v.co.x *= 0.072; v.co.y = v.co.y * 0.066 - 0.008; v.co.z = v.co.z * 0.07 + 0.435
    B.peca(bm, 'acento', 'transfere', contorno=0.8, nome='lenco')
    lanterna_cinto(B, (-0.13, -0.085, 0.262), 'hips', k=1.0)
    # ---- ESPADA (lâmina larga) na mão direita e ESCUDO redondo na esquerda
    hole, g = B.info['empunhadura.R']
    w, a, gg, p = quadro_mao(B, 'R')
    B.osso('espada', hole, hole + g * 0.12, 'hand.R')
    B.info['eixo.espada'] = tuple(a)
    B.osso('prop', hole, hole + g * 0.1, 'hand.R')
    def lam(P, h0=A(hole), g=A(g), a=A(a), p=A(p)):
        q = np.stack([(P - h0) @ a, (P - h0) @ p, (P - h0) @ g], 1)
        z = q[:, 2]
        # r1: lâmina 1,35x (0,58 m) e um pouco mais larga; guarda mais larga
        t = np.clip((z - 0.06) / 0.57, 0, 1)
        larg = 0.052 * (1 - t ** 3) + 0.005
        lamina = np.maximum(np.maximum(np.abs(q[:, 0]) - larg, np.abs(q[:, 1]) * 2.2 + np.abs(q[:, 0]) * 0.2 - 0.0105), np.maximum(0.06 - z, z - 0.64))
        guarda = S.d_box(q, (0, 0, 0.052), (0.072, 0.013, 0.01), None, 0.005)
        cabo = S.d_cyl(q, (0, 0, -0.05), (0, 0, 0.05), 0.0135, 0.003)
        pomo = S.d_sphere(q, (0, 0, -0.06), 0.02)
        return S.smin(S.smin(S.smin(lamina, guarda, 0.004), cabo, 0.003), pomo, 0.004)
    lo_ = A(hole) - 0.5; hi_ = A(hole) + 0.5
    def mat_espada(P, h0=A(hole), g=A(g)):
        z = (P - h0) @ g
        return np.where(z > 0.064, 'aco', np.where(z > 0.042, 'latao', np.where(z > -0.045, 'cabo', 'latao')))
    bm_esp = sdf_bm(lam, A(hole) - 0.1 + np.minimum(0, A(g) * 0.66), A(hole) + 0.1 + np.maximum(0, A(g) * 0.66), 0.0025, 3000)
    B.info['ponta_espada'] = 0.64
    B.peca(bm_esp, mat_espada, 'espada', contorno=1.0, nome='espada')
    B.mats['aco']['desgaste'] = 1.0
    # escudo: disco de tábuas de carvalho, aro de ferro, umbo de aço, cravos, emblema pintado (o prumo da guilda)
    holeL, gL = B.info['empunhadura.L']
    wL, aL, gL2, pL = quadro_mao(B, 'L')
    nrm = -pL
    C = A(holeL + nrm * 0.045)
    Rsh = S.align(A(nrm))      # z local = normal do escudo
    B.osso('escudo', holeL, holeL + nrm * 0.1, 'hand.L')
    RAIO = 0.235
    def esc_mad(P):
        q = (P - C) @ Rsh
        d = S.d_cyl(q, (0, 0, -0.012), (0, 0, 0.012), RAIO - 0.006, 0.006)
        # leve convexidade
        return d + 0.0 * q[:, 0]
    def esc_aro(P):
        q = (P - C) @ Rsh
        return S.d_torus(q, (0, 0, 0.0), RAIO - 0.006, 0.016)
    def esc_umbo(P):
        q = (P - C) @ Rsh
        d = S.d_ellipsoid(q, (0, 0, 0.012), (0.06, 0.06, 0.04))
        return np.maximum(d, -(q[:, 2] - 0.01))
    B.peca(sdf_bm(esc_mad, C - 0.25, C + 0.25, 0.0035, 2000), 'escudo_madeira', 'escudo', contorno=1.0, nome='escudo')
    B.peca(sdf_bm(esc_aro, C - 0.25, C + 0.25, 0.003, 2200), 'ferro', 'escudo', contorno=1.0, nome='aro')
    B.peca(sdf_bm(esc_umbo, C - 0.1, C + 0.1, 0.0025, 900), 'aco', 'escudo', contorno=1.0, nome='umbo')
    up_s = A(Vector((Rsh[:, 1]).tolist())); rt_s = A(Rsh[:, 0])
    B.info['eixo.escudo'] = tuple(float(x) for x in up_s)
    B.info['escudo'] = dict(C=tuple(float(x) for x in C), n=tuple(nrm), raio=RAIO)
    B.mat('escudo_madeira', tipo='madeira', cor='#8c5a32', cor2='#5a361c', eixo=tuple(up_s), origem=tuple(C), aneis=120)
    for i in range(12):
        t = 2 * math.pi * i / 12
        B.marcas.append(('rebite', C + (rt_s * math.cos(t) + up_s * math.sin(t)) * (RAIO - 0.006) + A(nrm) * 0.016, 0.0075, '#9a9ca2'))
    for i in range(6):
        t = 2 * math.pi * i / 6 + 0.3
        B.marcas.append(('rebite', C + (rt_s * math.cos(t) + up_s * math.sin(t)) * 0.072 + A(nrm) * 0.012, 0.006, '#c89848'))
    def emblema(P, N, alb, rough, metal, hgt, acc, emis, Mi, mid, C=C, Rsh=Rsh):
        q = (P - C) @ Rsh
        m = (Mi == mid['escudo_madeira']) & (q[:, 2] > 0.005)
        x, y = q[:, 0], q[:, 1]
        # tábuas: frestas verticais (r1: máscaras CONTÍNUAS com borda de ~1,5 texel, nada de serrilhado)
        from pintura import sstep
        fx_ = np.abs(((x + 0.2) % 0.066) - 0.033)
        fresta = sstep(0.0298, 0.0312, fx_) * m
        alb *= (1 - 0.45 * fresta)[:, None]; hgt -= 1.2 * fresta
        # emblema: o prumo (gota invertida com fio), creme lascado sobre faixa vinho
        e = 0.0016
        faixa = sstep(0.05 + e, 0.05 - e, np.abs(x)) * sstep(0.2 + e, 0.2 - e, np.abs(y))
        gd = S.d_roundcone(np.c_[x, y, np.zeros_like(x)], (0, -0.03, 0), (0, -0.13, 0), 0.05, 0.012)
        gota = sstep(e, -e, gd)
        fio = sstep(0.006 + e, 0.006 - e, np.abs(x)) * sstep(-0.03 - e, -0.03 + e, y) * sstep(0.15 + e, 0.15 - e, y)
        anel = sstep(0.009 + e, 0.009 - e, np.abs(np.hypot(x, y) - 0.165))
        lasca = sstep(0.36, 0.41, S.fbm3(P, 160, 3, 33))
        cream = A((0.88, 0.8, 0.62)); vinho = A((0.42, 0.14, 0.15))
        mf = (m * faixa * lasca * (1 - gota))[:, None]
        alb[:] = alb * (1 - mf * 0.75) + vinho * mf * 0.75
        mg = m * np.maximum(np.maximum(gota, fio), anel) * lasca
        alb[:] = alb * (1 - mg[:, None] * 0.8) + cream * mg[:, None] * 0.8
        hgt += 0.35 * (mg + mf[:, 0])
        rough[:] = rough * (1 - mg) + 0.7 * mg
    B.marcas.append(('fn', emblema))
    corretivas(B)
    B.S = S_
    return B

HEROIS = {'cavaleiro': cavaleiro}
