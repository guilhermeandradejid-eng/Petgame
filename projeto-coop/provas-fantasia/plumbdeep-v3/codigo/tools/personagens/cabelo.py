# r1: cabelo, barba, bigode e sobrancelhas como GEOMETRIA talhada (tufos-cunha), não pintura sobre uma bola.
# Cada tufo é uma cunha de seção pentagonal assimétrica (crista em cima, base chata embaixo) que afina até a ponta,
# com sombreamento por faces (planos de cera talhada) e o próprio contorno de casca, preso ao osso da cabeça (ou a
# um osso de pano/mola). Os tufos se sobrepõem: o contorno de cada um desenha a separação entre as mechas.
import math
import numpy as np
import bmesh
from mathutils import Vector

F = np.float32

# seção (lado, normal): pentágono com crista deslocada (torção leve, ar de faca de escultor)
_CANTOS = [(1.0, 0.0), (0.38, 0.95), (-0.42, 0.85), (-1.0, 0.0), (0.05, -0.55)]

def chanfro(cantos, t=0.14):
    """cada canto vira dois vértices próximos: com normais suaves, as faces ficam planas e a quina, estreita e macia
    (planos de cera talhada sem quebrar a casca do contorno)."""
    out = []
    n = len(cantos)
    for i in range(n):
        p = np.array(cantos[i]); a = np.array(cantos[i - 1]); b = np.array(cantos[(i + 1) % n])
        out.append(tuple(p + (a - p) * t)); out.append(tuple(p + (b - p) * t))
    return out

SECAO = chanfro(_CANTOS)

def cunha(pts, normais, larg, esp, secao=SECAO, ponta=True, torce=0.0):
    """pts: caminho (raiz -> ponta); normais: 'para fora' em cada ponto; larg/esp: meia largura e espessura por ponto."""
    bm = bmesh.new()
    pts = [Vector(p) for p in pts]; normais = [Vector(n).normalized() for n in normais]
    R = []
    n_p = len(pts)
    for i, p in enumerate(pts):
        tg = (pts[min(i + 1, n_p - 1)] - pts[max(i - 1, 0)]).normalized()
        nn = normais[i] - tg * normais[i].dot(tg)
        if nn.length < 1e-3:
            ref = Vector((0, 0, 1)) if abs(tg.z) < 0.9 else Vector((0, -1, 0))
            nn = ref - tg * ref.dot(tg)
        nn.normalize()
        sd = tg.cross(nn).normalized()
        a = torce * i / max(n_p - 1, 1)
        ring = []
        for (x, y) in secao:
            xr = x * math.cos(a) - y * math.sin(a) * 0.3
            ring.append(bm.verts.new(p + sd * xr * larg[i] + nn * y * esp[i]))
        R.append(ring)
    m = len(secao)
    for i in range(n_p - 1):
        for j in range(m):
            bm.faces.new([R[i][j], R[i][(j + 1) % m], R[i + 1][(j + 1) % m], R[i + 1][j]])
    # tampa da raiz (afundada no couro cabeludo) e ponta fechada
    c0 = bm.verts.new(sum((v.co for v in R[0]), Vector()) / m)
    for j in range(m):
        bm.faces.new([c0, R[0][(j + 1) % m], R[0][j]])
    c1 = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * (0.004 if ponta else 0.0))
    for j in range(m):
        bm.faces.new([c1, R[-1][j], R[-1][(j + 1) % m]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm

def perfil(n, w0, w1, wp, forma=1.0):
    """largura ao longo do tufo: sai de w0, incha até w1 no primeiro terço, afina até wp na ponta."""
    out = []
    for i in range(n):
        u = i / (n - 1)
        if u < 0.3:
            out.append(w0 + (w1 - w0) * math.sin(u / 0.3 * math.pi / 2))
        else:
            out.append(wp + (w1 - wp) * (1 - ((u - 0.3) / 0.7) ** forma))
    return out

def dir_local(cab, az, el):
    """direção no quadro da cabeça: az 0 = frente, +90 = esquerda do boneco; el 0 = equador, 90 = topo."""
    a, e = math.radians(az), math.radians(el)
    d = np.array([math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)], F)
    return Vector((cab.R @ d).tolist())

def ponto_sup(B, cab, az, el, prims=None):
    d = dir_local(cab, az, el)
    o = cab.c + d * 0.5
    return B.sup(o, -d, prims)

def tufo_sup(B, cab, az0, el0, az1, el1, w=0.03, esp=0.018, lift=0.008, sai=0.0, n=6, mat='cabelo', peso='head',
             nome='tufo', contorno=0.9, prims=None, torce=0.0, forma=1.4, curva=0.0):
    """tufo deitado sobre a cabeça, da raiz (az0, el0) até a ponta (az1, el1); 'sai' afasta a ponta da superfície
    (mecha que se solta); 'curva' enrola a ponta para fora/dentro."""
    pts, nrm = [], []
    for i in range(n):
        u = i / (n - 1)
        az = az0 + (az1 - az0) * u; el = el0 + (el1 - el0) * u
        p, nn = ponto_sup(B, cab, az, el, prims)
        lf = lift * (1.0 - 0.6 * u) + sai * u * u + curva * math.sin(u * math.pi)
        pts.append(p + nn * lf); nrm.append(nn)
    larg = perfil(n, w * 0.8, w, w * 0.08, forma)
    es = perfil(n, esp * 0.9, esp, esp * 0.15, forma)
    B.peca(cunha(pts, nrm, larg, es, torce=torce), mat, peso, contorno=contorno, nome=nome, suave=True)

def tufo_livre(B, pts, nrm, w=0.03, esp=0.02, mat='cabelo', peso='head', nome='tufo', contorno=0.9, torce=0.0, forma=1.3, w0k=0.8):
    """tufo de pontos livres (barba que pende no ar, rabo de cavalo)."""
    n = len(pts)
    larg = perfil(n, w * w0k, w, w * 0.08, forma)
    es = perfil(n, esp * 0.9, esp, esp * 0.15, forma)
    B.peca(cunha(pts, nrm, larg, es, torce=torce), mat, peso, contorno=contorno, nome=nome, suave=True)

def bezier(a, b, c, n):
    a, b, c = Vector(a), Vector(b), Vector(c)
    return [a * (1 - t) ** 2 + b * 2 * t * (1 - t) + c * t * t for t in (i / (n - 1) for i in range(n))]

# ------------------------------------------------------------------ r2: MASSAS de cabelo
# A crítica 2 pediu 3 a 5 massas grandes (não um leque de cunhas): seção em LENTE (como o bevel 'OBJECT' de uma curva
# com perfil em lente), afinando pela curva de taper até a ponta, resolução alta e shade_smooth. Cada vértice leva o
# parâmetro ao longo da mecha (raiz 0 -> ponta 1) e o lado na largura (-1..1) numa camada 'fio'/'lado' do bmesh; o
# construtor grava isso na cor de vértice (R=0 marca mecha, G=fio, B=lado) e a pintura faz o degradê raiz->ponta e os
# riscos largos de brilho presos à mecha.
def secao_lente(n=14, cima=0.62, baixo=0.22, quina=0.18):
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x = math.cos(t); s = math.sin(t)
        # lente: barriga alta em cima, base quase chata, quinas laterais macias (não pontudas)
        y = s * (cima if s > 0 else baixo) * (1 - quina * abs(x) ** 6)
        out.append((x, y))
    return out

LENTE = secao_lente()

def massa_bm(pts, normais, larg, esp, secao=LENTE, torce=0.0):
    bm = bmesh.new()
    fl = bm.verts.layers.float.new('fio'); ld = bm.verts.layers.float.new('lado')
    pts = [Vector(p) for p in pts]; normais = [Vector(n).normalized() for n in normais]
    n_p = len(pts); m = len(secao)
    R = []
    for i, p in enumerate(pts):
        tg = (pts[min(i + 1, n_p - 1)] - pts[max(i - 1, 0)]).normalized()
        nn = normais[i] - tg * normais[i].dot(tg)
        if nn.length < 1e-3:
            ref = Vector((0, 0, 1)) if abs(tg.z) < 0.9 else Vector((0, -1, 0))
            nn = ref - tg * ref.dot(tg)
        nn.normalize()
        sd = tg.cross(nn).normalized()
        a = torce * i / max(n_p - 1, 1)
        ca, sa = math.cos(a), math.sin(a)
        sdr = sd * ca + nn * sa; nnr = nn * ca - sd * sa
        ring = []
        u = i / (n_p - 1)
        for (x, y) in secao:
            v = bm.verts.new(p + sdr * x * larg[i] + nnr * y * esp[i])
            v[fl] = u; v[ld] = x
            ring.append(v)
        R.append(ring)
    for i in range(n_p - 1):
        for j in range(m):
            bm.faces.new([R[i][j], R[i][(j + 1) % m], R[i + 1][(j + 1) % m], R[i + 1][j]])
    c0 = bm.verts.new(sum((v.co for v in R[0]), Vector()) / m); c0[fl] = 0.0; c0[ld] = 0.0
    for j in range(m):
        bm.faces.new([c0, R[0][(j + 1) % m], R[0][j]])
    c1 = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * 0.003); c1[fl] = 1.0; c1[ld] = 0.0
    for j in range(m):
        bm.faces.new([c1, R[-1][j], R[-1][(j + 1) % m]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm

def taper(n, w0, w1, wp=0.06, pico=0.28, forma=1.6):
    """curva de taper: sai da raiz com w0, incha até w1 em 'pico' e afina numa ponta macia (forma > 1 = barriga longa)."""
    out = []
    for i in range(n):
        u = i / (n - 1)
        if u < pico:
            out.append(w0 + (w1 - w0) * math.sin(u / pico * math.pi / 2))
        else:
            k = (u - pico) / (1 - pico)
            out.append(wp * w1 + (w1 - wp * w1) * (1 - k ** forma) ** 0.8)
    return out

def catmull(ctrl, n):
    """curva suave pelos pontos de controle (Catmull-Rom centrípeta simples), n amostras."""
    C = [Vector(c) for c in ctrl]
    C = [C[0] + (C[0] - C[1])] + C + [C[-1] + (C[-1] - C[-2])]
    seg = len(C) - 3
    out = []
    for k in range(n):
        t = k / (n - 1) * seg
        i = min(int(t), seg - 1); f = t - i
        p0, p1, p2, p3 = C[i], C[i + 1], C[i + 2], C[i + 3]
        f2, f3 = f * f, f * f * f
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f2 + (-p0 + 3 * p1 - 3 * p2 + p3) * f3))
    return out

def massa_sup(B, cab, ctrl, w=0.06, esp=0.03, lift=0.006, n=16, mat='cabelo', peso='head', nome='massa', contorno=0.9,
              torce=0.0, pico=0.25, forma=1.6, w0k=0.75, prims=None, sai=None):
    """massa deitada sobre a cabeça: ctrl = [(az, el, afasta_extra), ...] em graus no quadro da cabeça."""
    pts, nrm = [], []
    for i in range(n):
        u = i / (n - 1) * (len(ctrl) - 1)
        k = min(int(u), len(ctrl) - 2); f = u - k
        a = ctrl[k]; b = ctrl[k + 1]
        f = f * f * (3 - 2 * f) if len(ctrl) == 2 else f
        az = a[0] + (b[0] - a[0]) * f; el = a[1] + (b[1] - a[1]) * f
        ex = (a[2] if len(a) > 2 else 0.0) + ((b[2] if len(b) > 2 else 0.0) - (a[2] if len(a) > 2 else 0.0)) * f
        p, nn = ponto_sup(B, cab, az, el, prims)
        pts.append(p + nn * (lift + ex)); nrm.append(nn)
    pts = catmull(pts[::3] + ([pts[-1]] if (n - 1) % 3 else []), n)
    larg = taper(n, w * w0k, w, 0.06, pico, forma)
    es = taper(n, esp * 0.85, esp, 0.12, pico, forma)
    B.peca(massa_bm(pts, nrm, larg, es, torce=torce), mat, peso, contorno=contorno, nome=nome, suave=True)

def massa_livre(B, ctrl, normais, w=0.05, esp=0.03, n=16, mat='cabelo', peso='head', nome='massa', contorno=0.9, torce=0.0,
                pico=0.25, forma=1.6, w0k=0.8, wp=0.06):
    pts = catmull(ctrl, n)
    if len(normais) != n:
        nn = [Vector(x) for x in normais]
        normais = [nn[min(int(i / (n - 1) * (len(nn) - 1) + 0.5), len(nn) - 1)] for i in range(n)]
    larg = taper(n, w * w0k, w, wp, pico, forma)
    es = taper(n, esp * 0.85, esp, 0.12, pico, forma)
    B.peca(massa_bm(pts, normais, larg, es, torce=torce), mat, peso, contorno=contorno, nome=nome, suave=True)
