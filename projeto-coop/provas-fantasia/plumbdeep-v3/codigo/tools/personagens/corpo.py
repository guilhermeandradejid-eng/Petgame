# Partes comuns do corpo contínuo (SDF): tronco, pescoço, cabeça talhada, braços, mãos com polegar (punho de
# empunhadura, mão aberta, mão de gancho), pernas e botas. E o rosto: olhos de botão (quad com o shader 'olho'),
# sobrancelhas e boca como peças com blend shapes (brava, triste, ergue, grito, dor, alegre).
import math
import numpy as np
import bmesh
from mathutils import Vector, Matrix
import sdf as S
from construtor import *
from malha import loft, tube, mk, place, xform

F = np.float32
def A(v):
    return np.asarray(v, F)

# ------------------------------------------------------------------ mão
def quadro_mao(B, s):
    """origem no pulso; a = direção da mão; g = eixo da empunhadura (frente); p = lado da palma."""
    w, t = B.J('hand.' + s)
    a = (t - w).normalized()
    fw = Vector((0, -1, 0))
    g = (fw - a * a.dot(fw)).normalized()
    sx = 1 if s == 'L' else -1
    p = a.cross(g) * sx
    return w, a, g, p

def mao(B, s, mat, pose='punho', k=1.0, grupo=None):
    """mão de 3 dedos e polegar, contínua com o antebraço (mesmo campo, união suave pequena para manter os vincos)."""
    w, a, g, p = quadro_mao(B, s)
    gr = grupo or ('mao.' + s)
    W = lambda *c: A(w + a * c[0] * k + g * c[1] * k + p * c[2] * k)
    R = np.column_stack([A(g), A(p), A(a)])   # colunas: eixos locais x=g, y=p, z=a
    # palma
    B.p(lambda P, c=W(0.032, 0, 0.002), R=R: S.d_box(P, c, (0.034 * k, 0.019 * k, 0.03 * k), R, 0.016 * k), gr, mat, 0.012)
    if pose == 'punho':
        hole = w + a * 0.05 * k + p * 0.026 * k
        B.info['empunhadura.' + s] = (hole, g)
        for i, o in enumerate((-0.0235, 0.0, 0.0235)):
            r = 0.0118 * k
            k0 = W(0.058, o, 0.004); k1 = W(0.074, o, 0.022); k2 = W(0.066, o, 0.045); k3 = W(0.05, o * 0.95, 0.05)
            for a0, b0 in ((k0, k1), (k1, k2), (k2, k3)):
                B.p(lambda P, a0=a0, b0=b0, r=r: S.d_roundcone(P, a0, b0, r, r * 0.95), gr, mat, 0.004)
        # polegar: sai da base da palma, cruza por cima dos dedos
        t0 = W(0.022, -0.03, 0.012); t1 = W(0.04, -0.034, 0.036); t2 = W(0.058, -0.016, 0.052)
        B.p(lambda P, a0=t0, b0=t1: S.d_roundcone(P, a0, b0, 0.016 * k, 0.014 * k), gr, mat, 0.008)
        B.p(lambda P, a0=t1, b0=t2: S.d_roundcone(P, a0, b0, 0.014 * k, 0.0125 * k), gr, mat, 0.004)
    elif pose == 'aberta':
        B.info['empunhadura.' + s] = (w + a * 0.05 * k + p * 0.026 * k, g)
        for i, (o, ang) in enumerate(((-0.024, -10), (0.0, 0), (0.024, 10))):
            r = 0.012 * k
            sp = math.radians(ang)
            d = a * math.cos(sp) + g * math.sin(sp)
            k0 = W(0.058, o, 0.0)
            k1 = A(Vector(k0.tolist()) + d * 0.03 * k - p * 0.004 * k)
            k2 = A(Vector(k1.tolist()) + d * 0.026 * k + p * 0.008 * k)
            B.p(lambda P, a0=k0, b0=k1, r=r: S.d_roundcone(P, a0, b0, r, r * 0.95), gr, mat, 0.004)
            B.p(lambda P, a0=k1, b0=k2, r=r: S.d_roundcone(P, a0, b0, r * 0.95, r * 0.85), gr, mat, 0.004)
        t0 = W(0.02, -0.03, 0.01); t1 = W(0.035, -0.052, 0.02); t2 = W(0.05, -0.066, 0.016)
        B.p(lambda P, a0=t0, b0=t1: S.d_roundcone(P, a0, b0, 0.016 * k, 0.013 * k), gr, mat, 0.008)
        B.p(lambda P, a0=t1, b0=t2: S.d_roundcone(P, a0, b0, 0.013 * k, 0.011 * k), gr, mat, 0.004)
    return w, a, g, p

# ------------------------------------------------------------------ tronco, braços, pernas
def tronco(B, S_, mat, larg=1.0, prof=1.0, barriga=1.0, ombro=1.0, mat_pelve=None):
    hip, wz, cz = S_['hip'], S_['waist'], S_['chest']
    B.p(lambda P: S.d_supere(P, (0, 0.004, cz - 0.005), (0.145 * larg * ombro, 0.108 * prof, 0.092), 2.7), 'tronco', mat, 0.03, nome='peito')
    B.p(lambda P: S.d_ellipsoid(P, (0, -0.004, wz - 0.005), (0.138 * larg * barriga, 0.112 * prof * barriga, 0.085)), 'tronco', mat, 0.05, nome='barriga')
    B.p(lambda P: S.d_ellipsoid(P, (0, 0.006, hip + 0.005), (0.128 * larg, 0.1 * prof, 0.06)), 'tronco', mat_pelve or mat, 0.04, nome='pelve')

def pescoco(B, S_, mat, r=0.048):
    B.p(lambda P: S.d_roundcone(P, (0, 0.006, S_['neck'] - 0.03), (0, 0.004, S_['headb'] + 0.03), r, r * 0.9), 'pescoco', mat, 0.03)

def braco(B, S_, s, mat_manga, mat_ante=None, r=1.0, ombreira=None):
    sh, el = B.J('upperarm.' + s); _, wr = B.J('forearm.' + s)
    B.p(lambda P, c=A(sh): S.d_sphere(P, c, 0.056 * r), 'braco.' + s, mat_manga, 0.035)
    B.p(lambda P, a=A(sh), b=A(el): S.d_roundcone(P, a, b, 0.049 * r, 0.041 * r), 'braco.' + s, mat_manga, 0.02)
    B.p(lambda P, a=A(el), b=A(wr): S.d_roundcone(P, a, b, 0.043 * r, 0.036 * r), 'braco.' + s, mat_ante or mat_manga, 0.02)

def perna(B, S_, s, mat_calca, mat_bota, r=1.0, bota_k=1.0, cano=0.13):
    th, kn = B.J('thigh.' + s); _, an = B.J('shin.' + s)
    th = th + Vector((0, 0, 0.015))
    B.p(lambda P, a=A(th), b=A(kn): S.d_roundcone(P, a, b, 0.064 * r, 0.05 * r), 'perna.' + s, mat_calca, 0.03)
    B.p(lambda P, a=A(kn), b=A(an + Vector((0, 0, 0.03))): S.d_roundcone(P, a, b, 0.05 * r, 0.043 * r), 'perna.' + s, mat_calca, 0.02)
    k = bota_k
    B.p(lambda P, c=A((an.x, an.y - 0.028 * k, 0.034 * k)): S.d_box(P, c, (0.052 * k, 0.088 * k, 0.034 * k), None, 0.028 * k), 'pe.' + s, mat_bota, 0.03)
    B.p(lambda P, a=A((an.x, an.y, 0.04)), b=A((an.x, an.y, cano)): S.d_roundcone(P, a, b, 0.05 * k, 0.054 * k), 'pe.' + s, mat_bota, 0.025)
    # pintura: bota até o cano
    B.pinta(lambda P, x=an.x, c=cano: np.maximum(P[:, 2] - c, -(P[:, 0] * np.sign(x) - 0.0)), mat_bota, 2, so=[mat_calca])

# ------------------------------------------------------------------ cabeça
class Cabeca:
    def __init__(self, B, S_, mat_pele, tilt=-11.0, larg=1.0, alt=1.0, queixo=1.0, bochecha=1.0, nariz='gota', orelha=1.0, prof=1.0, mandibula=1.0):
        self.B = B
        hb = S_['headb']
        self.c = Vector((0, -0.004, hb + 0.185 * alt))
        self.R = S.rot(tilt, 0, 0)   # local -> mundo
        Rt = self.R
        c = A(self.c)
        def L(p):
            return A(c + Rt @ A(p))
        self.L = L
        def ell(P, cl, r):
            return S.d_ellipsoid(P, L(cl), r, Rt)
        g = 'cabeca'
        # r1: CERA TALHADA. O crânio é a superelipse cortada por planos (poliedro irregular circunscrito, quinas de
        # 3 mm): chanfros na testa, têmporas, maçãs e mandíbula. Bochechas, queixo, maçãs e arcada também são
        # blocos facetados (não bolas), unidos com raio pequeno para os planos não se fundirem.
        sd = B.seed
        rc = (0.185 * larg, 0.168 * prof, 0.178 * alt)
        def sim(lst):
            out = []
            for v in lst:
                out.append(v)
                if abs(v[0]) > 1e-6:
                    out.append((-v[0], v[1], v[2]))
            return np.array(out, F)
        # planos DESENHADOS (simétricos, sem sorteio): bloco de cera com chanfros na testa, têmporas, mandíbula e
        # queixo; a frente é um plano largo (o rosto), os lados descem em cunha até o queixo
        NC = sim([(0, -1, 0), (0.62, -0.78, 0.05), (1, 0, 0), (0.62, 0.78, 0), (0, 1, 0), (0, 0, 1), (0, -0.55, 0.83), (0.58, -0.1, 0.81),
                  (0, 0.6, 0.8), (0.48, -0.55, 0.68), (0, -0.62, -0.78), (0.6, -0.35, -0.72), (0.7, 0.2, -0.68), (0, 0.3, -0.95)])
        B.p(lambda P: np.maximum(S.d_supere(P, c, rc, 2.45, Rt), S.d_facetas(P, c, rc, Rt, normais=NC, k=0.0045, escala=1.0)),
            g, mat_pele, 0.0, nome='cranio')
        NB = sim([(0, -1, 0), (0.72, -0.69, 0), (1, 0, 0), (0, -0.7, -0.71), (0.55, -0.45, -0.7), (0, 0, -1), (0, 1, 0), (0, 0, 1), (0, -0.6, 0.8)])
        NQ = sim([(0, -1, 0), (0.75, -0.66, 0), (0, -0.6, -0.8), (0.6, -0.3, -0.74), (0, 0, -1), (1, 0, 0), (0, 1, 0), (0, 0, 1)])
        NT = sim([(0, -1, 0), (0.6, -0.8, 0), (0, -0.7, 0.71), (0, 0, 1), (0, 0, -1), (0, 1, 0), (1, 0, 0)])
        def fac(P, cl, r, N, kk=0.003):
            return S.d_facetas(P, L(cl), r, Rt, normais=N, k=kk)
        B.p(lambda P: fac(P, (0, -0.03, -0.07 * alt), (0.168 * larg * bochecha, 0.142 * prof, 0.115 * alt), NB, 0.004), g, mat_pele, 0.028, nome='bochechas')
        B.p(lambda P: fac(P, (0, -0.08, -0.12 * alt), (0.1 * larg * mandibula, 0.07 * queixo, 0.065 * queixo), NQ, 0.003), g, mat_pele, 0.02, nome='queixo')
        B.p(lambda P: fac(P, (0, -0.135, 0.035 * alt), (0.135 * larg, 0.04, 0.032), NT, 0.003), g, mat_pele, 0.02, nome='testa')
        for sx in (-1, 1):
            # maçã do rosto marcada: bloco em cunha que sobe para a têmpora
            NM = np.array([(0, -1, 0), (sx * 0.7, -0.7, 0.1), (-sx * 0.6, -0.8, 0), (0, -0.5, 0.86), (0, -0.4, -0.92), (sx * 0.5, -0.3, -0.81), (0, 1, 0), (sx, 0, 0), (-sx, 0, 0)], F)
            B.p(lambda P, sx=sx, NM=NM: fac(P, (sx * 0.085 * larg, -0.138, -0.048 * alt), (0.052, 0.036, 0.034), NM, 0.0025), g, mat_pele, 0.014, nome='macas')
            B.p(lambda P, sx=sx: ell(P, (sx * 0.182 * larg, 0.012, -0.015), (0.022 * orelha, 0.034 * orelha, 0.048 * orelha)), g, mat_pele, 0.012, nome='orelha')
        nz = {'gota': ((0, -0.18, -0.035), (0.036, 0.036, 0.038)), 'batata': ((0, -0.182, -0.042), (0.046, 0.04, 0.04)),
              'fino': ((0, -0.176, -0.028), (0.028, 0.036, 0.042)), 'quebrado': ((0.007, -0.18, -0.035), (0.038, 0.036, 0.042))}[nariz]
        # arcada da sobrancelha talhada (aba que faz sombra no olho)
        NA = sim([(0, -1, 0), (0.6, -0.8, 0), (0, -0.6, -0.8), (0, -0.5, 0.87), (0, 1, 0), (1, 0, 0), (0, 0, 1), (0, 0, -1)])
        B.p(lambda P: fac(P, (0, -0.15, 0.05), (0.125, 0.034, 0.022), NA, 0.0025), g, mat_pele, 0.02, nome='arcada')
        # nariz em CUNHA: dorso em quina, duas faces laterais, base chata e ponta cortada (nada de bolinha)
        NZ = np.array([(0.78, -0.55, 0.12), (-0.78, -0.55, 0.12), (0.0, -0.62, -0.78), (0.0, -0.45, 0.89), (0.0, 1.0, 0.0),
                       (0.5, -0.2, -0.84), (-0.5, -0.2, -0.84), (0.0, -0.95, -0.3), (0.95, 0.2, 0.2), (-0.95, 0.2, 0.2)], F)
        B.p(lambda P: S.d_facetas(P, L(nz[0]), (nz[1][0] * 1.05, nz[1][1], nz[1][2] * 1.1), Rt, normais=NZ, k=0.0022), g, mat_pele, 0.012, nome='nariz')
        self.alt = alt; self.larg = larg

    def ponto(self, x, z, prof=0.3):
        """ponto da superfície do rosto na coordenada local (x, z) olhando de frente (raio ao longo de -Y local)."""
        o = self.L((x, -0.45, z)); d = self.R @ A((0, 1, 0))
        return self.B.sup(o, d)

def rosto(B, cab, pele_cor, olho_x=0.068, olho_z=0.0, olho_w=0.062, olho_h=0.07, boca_z=-0.1, boca_w=0.042,
          sobr_mat='sobrancelha', boca_mat='boca', sobr_ang=0.0, sobr_k=1.0, boca_base='reta'):
    """olhos de botão (quad), sobrancelhas e boca com blend shapes."""
    from corpo import olho_quad
    R = cab.R
    up = Vector((R @ A((0, 0, 1))).tolist()); fwd = Vector((R @ A((0, -1, 0))).tolist())
    for sx in (-1, 1):
        p, n = cab.ponto(sx * olho_x, olho_z)
        n = (n + fwd * 0.8).normalized()
        olho_quad(B, p, n, up, olho_w, olho_h, mirror=(sx > 0))
    # sobrancelhas: barras de pincel; blend shapes giram e sobem
    for sx in (-1, 1):
        p, n = cab.ponto(sx * olho_x, olho_z + olho_h * 0.78)
        side = up.cross(n).normalized() * -sx      # para fora do rosto
        L = 0.036 * sobr_k
        ang = math.radians(sobr_ang)
        def pts(rot_deg, dz):
            a = math.radians(rot_deg) + ang
            dvec = side * math.cos(a) + up * math.sin(a)
            c = p + up * dz + n * 0.006
            return [c - dvec * L, c - dvec * L * 0.3 + up * 0.003, c + dvec * L * 0.45 + up * 0.002, c + dvec * L]
        base = pts(0, 0)
        # r1: placa talhada (não salsicha): cunha chata, larga no meio, ponta de fora cortada
        from cabelo import cunha
        bm = cunha(base, [n] * 4, [0.0085 * sobr_k, 0.0108 * sobr_k, 0.0098 * sobr_k, 0.0055 * sobr_k],
                   [0.0042 * sobr_k, 0.005 * sobr_k, 0.0045 * sobr_k, 0.0025 * sobr_k], ponta=False)
        cen = sum(base, Vector()) / 4
        def forma(rot_deg, dz, cen=cen, side=side, n=n):
            ax = n.normalized()
            M = Matrix.Translation(cen + up * dz) @ Matrix.Rotation(math.radians(rot_deg), 4, ax) @ Matrix.Translation(-cen)
            return lambda co, M=M: M @ co
        # sinal: rot positivo levanta a ponta de fora (lado 'side')
        fr = {'sobr_brava': forma(-24 * 1, -0.006), 'sobr_triste': forma(20, 0.004), 'sobr_ergue': forma(-4, 0.014)}
        # o giro em torno de n tem sentido oposto nos dois lados
        if sx > 0:
            fr = {'sobr_brava': forma(24, -0.006), 'sobr_triste': forma(-20, 0.004), 'sobr_ergue': forma(4, 0.014)}
        B.peca(bm, sobr_mat, 'head', contorno=0.0, formas=fr, nome='sobrancelha')
    # boca: tira fina projetada no rosto; formas = contornos novos projetados de novo
    pm, nm = cab.ponto(0.0, boca_z)
    nm = (nm + fwd * 1.5).normalized()          # r1: rosto facetado: a normal do centro da boca puxa para a frente
    side = up.cross(nm).normalized() * -1
    NB = 10
    def contorno(kind):
        top, bot = [], []
        for i in range(NB + 1):
            u = i / NB * 2 - 1
            x = u * boca_w
            if kind == 'reta':
                yt, yb = 0.003 - 0.004 * u * u, -0.004 - 0.002 * (1 - u * u)
            elif kind == 'sorriso':
                yt, yb = 0.006 * u * u, -0.006 - 0.008 * (1 - u * u) + 0.006 * u * u
            elif kind == 'grito':
                x *= 0.85
                yt, yb = 0.016 * (1 - u * u) ** 0.5 + 0.004, -0.034 * (1 - u * u) ** 0.6 - 0.004
            elif kind == 'dor':
                x *= 1.15
                yt = 0.004 + 0.004 * math.sin(u * 7.0); yb = yt - 0.012 - 0.004 * (1 - u * u)
            elif kind == 'alegre':
                x *= 1.08
                yt, yb = 0.01 * u * u - 0.002, -0.004 - 0.024 * (1 - u * u) + 0.008 * u * u
            top.append((x, yt)); bot.append((x, yb))
        return top, bot
    def proj(x, y):
        o = pm + side * x + up * y + nm * 0.05
        p, n = B.sup(o, -nm)
        if (p - pm).length > 0.1:     # raio perdido: fica no plano da boca
            p, n = pm + side * x + up * y, nm
        return p + n * 0.0025
    t0, b0 = contorno(boca_base)
    bm = bmesh.new()
    TV = [bm.verts.new(proj(*q)) for q in t0]; BV = [bm.verts.new(proj(*q)) for q in b0]
    for i in range(NB):
        bm.faces.new([TV[i], TV[i + 1], BV[i + 1], BV[i]])
    bm.normal_update()
    if sum(f.normal.dot(nm) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    order = list(bm.verts)
    formas = {}
    for kind, nome in (('grito', 'boca_grito'), ('dor', 'boca_dor'), ('alegre', 'boca_alegre')):
        t1, b1 = contorno(kind)
        alvo = [proj(*q) for q in t1] + [proj(*q) for q in b1]
        lut = {tuple(round(c, 6) for c in v.co): alvo[i] for i, v in enumerate(order)}
        formas[nome] = lambda co, lut=lut: lut.get(tuple(round(c, 6) for c in co), co)
    B.peca(bm, boca_mat, 'head', contorno=0.0, formas=formas, nome='boca')
    return pm, nm, up

def olho_quad(B, center, nrm, up, w, h, mirror=False):
    bm = bmesh.new()
    xa = up.cross(nrm).normalized() * -1
    ya = nrm.cross(xa).normalized()
    if ya.dot(up) < 0:
        ya = -ya
    N = 4; vs = {}
    for i in range(N + 1):
        for j in range(N + 1):
            u, v = i / N, j / N
            bul = 0.28 * (1 - (2 * u - 1) ** 2) * (1 - (2 * v - 1) ** 2)
            vs[i, j] = bm.verts.new(center + xa * (u - 0.5) * w + ya * (v - 0.5) * h + nrm * (0.003 + bul * h * 0.22))
    for i in range(N):
        for j in range(N):
            bm.faces.new([vs[i, j], vs[i + 1, j], vs[i + 1, j + 1], vs[i, j + 1]])
    lut = {tuple(round(c, 6) for c in v.co): ((1 - i / N) if mirror else i / N, j / N) for (i, j), v in vs.items()}
    B.peca(bm, 'olho', 'head', contorno=0.0, sup='olho', uvfn=lambda co: lut.get(tuple(round(c, 6) for c in co), (0.5, 0.5)), nome='olho')

# ------------------------------------------------------------------ corretivas (volume nas juntas dobradas)
def corretivas(B):
    def junta(osso_a, osso_b, k=0.22, raio=0.055):
        _, pj = B.J(osso_a)
        h, t = B.J(osso_b)
        pj = A(pj); ax = A((t - h).normalized())
        def fn(V, Nn):
            ia = B.nomes.index(osso_a); ib = B.nomes.index(osso_b)
            d = np.linalg.norm(V - pj, axis=1)
            fall = np.clip(1 - d / raio, 0, 1) ** 2
            # só vértices do membro (com peso no par de ossos)
            W = B.final_W
            m = (W[:, ia] + W[:, ib]) > 0.3
            out = Nn * (fall * k * raio * m)[:, None]
            return out.astype(F)
        return fn
    for s in ('L', 'R'):
        B.formas_corpo['corr_cotovelo.' + s] = junta('upperarm.' + s, 'forearm.' + s, 0.22, 0.06)
        B.formas_corpo['corr_joelho.' + s] = junta('thigh.' + s, 'shin.' + s, 0.2, 0.07)
        B.formas_corpo['corr_ombro.' + s] = junta('shoulder.' + s, 'upperarm.' + s, 0.16, 0.07)
