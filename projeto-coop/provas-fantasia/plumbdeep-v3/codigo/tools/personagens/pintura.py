# Pintura por código do atlas de cada personagem: rasteriza a malha (pose de ligação) no espaço UV, assa por texel
# posição, normal, oclusão (AO), cavidade e curvatura, decide o material de cada texel (peça, primitiva mais
# próxima do corpo e volumes de pintura) e compõe, como um pintor de miniatura: cor base com variação de pincel,
# degradê de luz de cima para baixo, sujeira nas cavidades, desgaste claro nas arestas, padrões de cada material
# (trama e costura de tecido, grão e rachadura de couro, risco, polido e ferrugem de metal, veio de madeira, mecha
# de cabelo, torção de corda, blush e sardas na pele) e um mapa de altura que vira normal map.
# Saídas (PNG): albedo (sRGB), orm (R oclusão, G rugosidade, B metal), mascara (R cor do jogador, G pele/SSS,
# B brilho de tecido, A emissão) e normal (tangente, convenção OpenGL/glTF).
import numpy as np, math, time
from PIL import Image
import sdf as S

F = np.float32

def hx(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], F)

def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def lum(c):
    return c @ np.array([0.2126, 0.7152, 0.0722], F)

# ------------------------------------------------------------------ assados por vértice
def assar_vertices(me, ao_dist=0.22, nray=20, seed=3):
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    V = np.array([v.co[:] for v in me.vertices], F)
    Nn = np.array([v.normal[:] for v in me.vertices], F)
    olho = [p.vertices[:] for p in me.polygons if p.material_index == 1]
    polys = [p.vertices[:] for p in me.polygons if p.material_index == 0]
    bvh = BVHTree.FromPolygons([Vector(v) for v in V], polys)
    rng = np.random.default_rng(seed)
    H = []
    for i in range(nray):
        u, v = (i + rng.random()) / nray, rng.random()
        r = math.sqrt(u); t = 2 * math.pi * v
        H.append((r * math.cos(t), r * math.sin(t), math.sqrt(max(0.0, 1 - u))))
    H = np.array(H, F)
    ao = np.ones(len(V), F); cav = np.ones(len(V), F)
    for i in range(len(V)):
        n = Nn[i]
        tt = np.cross(n, [0, 0, 1] if abs(n[2]) < 0.9 else [0, 1, 0]); tt /= np.linalg.norm(tt) + 1e-9
        bb = np.cross(n, tt)
        o = Vector((V[i] + n * 0.0015).tolist())
        occ = 0.0; oc2 = 0.0
        for d in H:
            w = tt * d[0] + bb * d[1] + n * d[2]
            hit = bvh.ray_cast(o, Vector(w.tolist()), ao_dist)
            if hit[0] is not None:
                occ += 1.0 - 0.6 * (hit[3] / ao_dist)
                if hit[3] < 0.025:
                    oc2 += 1.0 - hit[3] / 0.025
        ao[i] = 1.0 - occ / nray
        cav[i] = 1.0 - oc2 / nray
    # curvatura média com sinal (positivo = convexo)
    s = np.zeros(len(V), F); q = np.zeros(len(V), F)
    E = np.array([e.vertices[:] for e in me.edges])
    d = V[E[:, 0]] - V[E[:, 1]]
    np.add.at(s, E[:, 0], np.einsum('ij,ij->i', Nn[E[:, 0]], d)); np.add.at(q, E[:, 0], (d * d).sum(1))
    np.add.at(s, E[:, 1], np.einsum('ij,ij->i', Nn[E[:, 1]], -d)); np.add.at(q, E[:, 1], (d * d).sum(1))
    curv = np.where(q > 1e-12, 2 * s / np.maximum(q, 1e-12), 0).astype(F)
    return V, Nn, ao, cav, curv

# ------------------------------------------------------------------ rasterização no UV
def rasterizar(me, res, attrs):
    """attrs: dict nome -> array por vértice (N, k). Devolve dict nome -> imagem (res, res, k), cobertura, peça, tri."""
    uvl = me.uv_layers['UVMap'].data
    peca = me.attributes['peca'].data
    out = {k: np.zeros((res, res, a.shape[1]), F) for k, a in attrs.items()}
    cov = np.zeros((res, res), bool)
    pmap = np.full((res, res), -1, np.int32)
    for p in me.polygons:
        if p.material_index != 0:
            continue
        li = list(p.loop_indices); vi = list(p.vertices)
        for k in range(1, len(li) - 1):
            L = [li[0], li[k], li[k + 1]]; Vt = [vi[0], vi[k], vi[k + 1]]
            uv = np.array([uvl[l].uv[:] for l in L], F)
            px = uv[:, 0] * res - 0.5; py = (1 - uv[:, 1]) * res - 0.5
            x0 = max(int(np.floor(px.min())) - 1, 0); x1 = min(int(np.ceil(px.max())) + 1, res - 1)
            y0 = max(int(np.floor(py.min())) - 1, 0); y1 = min(int(np.ceil(py.max())) + 1, res - 1)
            if x1 < x0 or y1 < y0:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1, dtype=F), np.arange(y0, y1 + 1, dtype=F))
            den = (py[1] - py[2]) * (px[0] - px[2]) + (px[2] - px[1]) * (py[0] - py[2])
            if abs(den) < 1e-9:
                continue
            w0 = ((py[1] - py[2]) * (gx - px[2]) + (px[2] - px[1]) * (gy - py[2])) / den
            w1 = ((py[2] - py[0]) * (gx - px[2]) + (px[0] - px[2]) * (gy - py[2])) / den
            w2 = 1 - w0 - w1
            e = -0.02
            m = (w0 >= e) & (w1 >= e) & (w2 >= e)
            if not m.any():
                continue
            ys, xs = np.nonzero(m)
            ys = ys + y0; xs = xs + x0
            W = np.stack([w0[m], w1[m], w2[m]], 1)
            for kname, a in attrs.items():
                out[kname][ys, xs] = W @ a[Vt]
            cov[ys, xs] = True
            pmap[ys, xs] = peca[p.index].value
    return out, cov, pmap

def dilatar(img, cov, n=None):
    from scipy import ndimage
    _, (iy, ix) = ndimage.distance_transform_edt(~cov, return_indices=True)
    return img[iy, ix]

# ------------------------------------------------------------------ materiais
def _base_var(P, cor, k=0.08, f=18.0, seed=0, cor2=None):
    """variação de pincel: valor e matiz flutuam em manchas presas ao modelo."""
    n1 = S.fbm3(P, f, 3, seed); n2 = S.fbm3(P, f * 3.1, 2, seed + 9)
    c = np.tile(cor, (len(P), 1))
    if cor2 is not None:
        c = c + (cor2 - cor) * sstep(0.35, 0.75, n1)[:, None]
    v = 1.0 + k * (n1 - 0.5) * 2 + k * 0.5 * (n2 - 0.5) * 2
    return c * v[:, None]

def m_tecido(T, sp):
    P = T['P']; uvp = T['uvm']
    c = _base_var(P, hx(sp['cor']), 0.07, 14, sp.get('seed', 1), hx(sp['cor2']) if 'cor2' in sp else None)
    f = 1.0 / sp.get('trama', 0.0022)
    u = uvp[:, 0] * f; v = uvp[:, 1] * f
    a = np.sin(u * math.pi * 2); b = np.sin(v * math.pi * 2)
    par = (np.floor(u) + np.floor(v)) % 2
    h = np.where(par > 0, a * 0.5 + 0.5, b * 0.5 + 0.5) * 0.35
    c *= (0.94 + 0.08 * h / 0.35)[:, None]
    # fibras / fiapos
    fib = S.vnoise3(P, 260, sp.get('seed', 1) + 3)
    c *= (0.96 + 0.06 * fib)[:, None]
    if sp.get('acolchoado'):
        n, eixo = sp['acolchoado'], sp.get('eixo_ac', (0, 0, 1))
        th = np.arctan2(P[:, 0], -P[:, 1])
        q = np.abs(np.sin(th * n * 0.5))
        lin = 1 - sstep(0.0, 0.18, q)
        h = h + (1 - lin) * 1.4 - lin * 0.6
        c *= (1 - 0.32 * lin)[:, None]
        # pontos de costura na linha do acolchoado
        dash = (np.sin(P[:, 2] * 900) > 0.2) & (lin > 0.6)
        c = np.where(dash[:, None], c * 0.75 + hx(sp.get('linha', '#d8c8a0')) * 0.25, c)
    return c, np.full(len(P), sp.get('rough', 0.95), F), h * 0.6, 0.0

def m_couro(T, sp):
    P = T['P']
    c = _base_var(P, hx(sp['cor']), 0.1, 10, sp.get('seed', 2), hx(sp['cor2']) if 'cor2' in sp else None)
    d1, d21 = S.celulas(P, 1.0 / sp.get('grao', 0.004), sp.get('seed', 2))
    g = sstep(0.0, 0.12, d21)
    c *= (0.9 + 0.1 * g)[:, None]
    # rachaduras finas e vincos
    cr = S.fbm3(P * np.array([1, 1, 3], F), 70, 3, sp.get('seed', 2) + 5)
    rach = 1 - sstep(0.0, 0.02, np.abs(cr - 0.5))
    c *= (1 - 0.25 * rach)[:, None]
    h = g * 0.25 - rach * 0.5
    r = sp.get('rough', 0.62) + 0.12 * (1 - g)
    return c, r, h, 0.0

def m_metal(T, sp):
    """r2: aço pintado sem crateras: 2 degradês grandes por peça (valor de baixa frequência + de cima para baixo),
    6 a 10 riscos LINEARES, desgaste claro de borda pela curvatura assada (feito na composição), martelado só no
    normal e fraco (0,15). Rugosidade 0,6-0,85."""
    P = T['P']
    seed = sp.get('seed', 3)
    c = np.tile(hx(sp['cor']), (len(P), 1))
    g1 = S.fbm3(P, 2.2, 2, seed + 7)
    g2 = S.fbm3(P, 4.0, 2, seed + 13)
    c *= (0.84 + 0.3 * g1 + 0.1 * (g2 - 0.5))[:, None]
    rng = np.random.default_rng(seed)
    risco = np.zeros(len(P), F)
    for i in range(int(rng.integers(6, 11))):
        d = rng.normal(size=3); d /= np.linalg.norm(d)
        e = rng.normal(size=3); e -= d * (e @ d); e /= np.linalg.norm(e)
        o = P[int(rng.integers(len(P)))] if len(P) else np.zeros(3, F)
        q = P - o
        lin = np.abs(q @ d)
        ao_longo = q @ e
        L = rng.uniform(0.02, 0.06)
        r_ = (1 - sstep(0.0003, 0.0009, lin)) * (1 - sstep(L * 0.6, L, np.abs(ao_longo)))
        risco = np.maximum(risco, r_ * rng.uniform(0.6, 1.0))
    c = c * (1 + 0.5 * risco)[:, None]
    # r2b: amassados 3x maiores e ESPARSOS (só alguns por placa), relevo fraco (0,12): nada de "gotas d'água"
    d1, _ = S.celulas(P, 1.0 / (sp.get('martelo', 0.012) * 3.0), seed + 1)
    esparso = S.vnoise3(P, 1.0 / (sp.get('martelo', 0.012) * 3.0), seed + 29) > 0.62
    amass = (1 - sstep(0.0, 0.55, d1)) * esparso
    h = -risco * 0.5 - amass * 0.12
    fer = sp.get('ferrugem', 0.4)
    rr = sstep(0.6, 0.9, (1 - T['ao']) * 0.8 + (1 - T['cav']) * 1.2 + S.fbm3(P, 30, 3, 77) * 0.5) * fer
    cr = hx(sp.get('cor_ferrugem', '#7a4a2a'))
    c = c * (1 - rr[:, None]) + cr * rr[:, None] * (0.85 + 0.3 * S.vnoise3(P, 40, 5))[:, None]
    rough = 0.6 + 0.2 * S.fbm3(P, 6, 2, seed + 11) + 0.08 * rr - 0.15 * risco
    metal = np.clip(1 - rr * 1.2, 0, 1)
    return c, rough, h, metal

def m_madeira(T, sp):
    P = T['P']
    ax = np.asarray(sp.get('eixo', (0, 0, 1)), F); ax /= np.linalg.norm(ax)
    o = np.asarray(sp.get('origem', (0, 0, 0)), F)
    q = P - o
    al = q @ ax
    rad = np.linalg.norm(q - np.outer(al, ax), axis=1)
    warp = S.fbm3(P * np.array([1, 1, 1], F) + np.outer(al, ax) * -0.8, 8, 3, sp.get('seed', 4))
    anel = np.sin((rad * sp.get('aneis', 260) + warp * 6 + al * 4) * math.pi)
    veio = sstep(0.3, 1.0, anel)
    c0 = hx(sp['cor']); c1 = hx(sp.get('cor2', '#5a3a24'))
    c = c0 + (c1 - c0) * veio[:, None] * 0.7
    c = c * (0.92 + 0.16 * S.vnoise3(P, 60, 9))[:, None]
    fibra = S.vnoise3(np.c_[P @ ax * 6, P[:, 0] * 300, P[:, 1] * 300].astype(F), 1.0, 3)
    c *= (0.94 + 0.08 * fibra)[:, None]
    h = -veio * 0.35 + fibra * 0.15
    return c, np.full(len(P), sp.get('rough', 0.75), F), h, 0.0

def m_cabelo(T, sp):
    """r2: cabelo em MASSAS pintadas como miniatura: degradê raiz->ponta (raiz escura e fria, ponta quente e clara) pelo
    parâmetro da mecha, 2 ou 3 riscos LARGOS de brilho presos à mecha (faixa em ~30% do comprimento, quebrada pelo
    lado), fios só como variação baixa. Sem mecha (sobrancelha, cabelo pintado na cabeça): tons pela normal."""
    P = T['P']; N = T['N']; FLm = T['fl']
    c0 = hx(sp['cor']); c1 = hx(sp.get('cor2', sp['cor']))
    var = S.fbm3(P, 9, 2, sp.get('seed', 5))
    c = c0 + (c1 - c0) * (0.2 * var)[:, None]
    tem = FLm[:, 0] > 0.5
    u = np.clip(FLm[:, 1], 0, 1); lado = np.clip(FLm[:, 2], -1, 1)
    # raiz -> ponta
    raiz = 1 - sstep(0.0, 0.35, u)
    ponta = sstep(0.55, 1.0, u)
    g = np.where(tem, 1.0, 0.0)
    c = c * (1 - 0.34 * raiz * g)[:, None] + (c1 * np.array([0.82, 0.86, 1.08], F)) * (0.2 * raiz * g)[:, None]
    c = c + (np.minimum(c * 1.18 + 0.03, 1.0) - c) * (0.5 * ponta * g)[:, None]
    # fios: listras finas ao longo da mecha, contraste baixo
    fio = np.sin(lado * 9.0 + S.vnoise3(P, 60, 3) * 3.0)
    c *= (1 + 0.05 * fio * g)[:, None]
    # riscos largos de brilho (2-3 por mecha), presos à mecha
    seed = sp.get('seed', 5)
    ph = S.vnoise3(P, 6, seed + 2) * 6.28
    faixa = sstep(0.12, 0.24, u) * (1 - sstep(0.36, 0.52, u))
    riscos = sstep(0.25, 0.75, np.sin(lado * 7.5 + ph) * 0.5 + 0.5) * (1 - sstep(0.7, 0.95, np.abs(lado)))
    cima = N @ np.array([0.0, -0.3, 0.95], F)
    alto = faixa * riscos * sstep(-0.2, 0.5, cima) * g
    c = c + (np.minimum(c * 1.6 + 0.08, 1.0) - c) * (0.55 * alto)[:, None]
    # sem mecha: tons pela normal
    sombra = sstep(0.1, -0.5, cima) * (1 - g)
    c = c * (1 - 0.3 * sombra[:, None])
    h = 0.15 * fio * g - 0.4 * raiz * g * sstep(0.85, 1.0, np.abs(lado))
    return c, np.full(len(P), sp.get('rough', 0.92), F), h, 0.0

def m_corda(T, sp):
    P = T['P']
    ax = np.asarray(sp.get('eixo', (0, 0, 1)), F); ax /= np.linalg.norm(ax)
    th = np.arctan2(P[:, 0], P[:, 1])
    tw = np.sin((P @ ax) * sp.get('passo', 420) + th * 3)
    c = _base_var(P, hx(sp['cor']), 0.08, 20, 6)
    c *= (0.8 + 0.25 * (tw * 0.5 + 0.5))[:, None]
    return c, np.full(len(P), 0.9, F), tw * 0.5, 0.0

def m_pele(T, sp):
    """r2: pele LIMPA (sem ruído de mancha de pincel): cor base com variação só de baixíssima frequência, rubor largo e
    macio (sem bordas), mosqueado finíssimo. A luz pintada (3 tons com hue-shift) entra na composição."""
    P = T['P']
    c = _base_var(P, hx(sp['cor']), 0.012, 4, sp.get('seed', 7))
    blush = hx(sp.get('blush', '#c46a5a'))
    k = np.zeros(len(P), F)
    for (ctr, r, a) in sp.get('rubor', []):
        d = np.linalg.norm(P - np.asarray(ctr, F), axis=1)
        # r2b: rubor PEQUENO e DEFINIDO nas maçãs (borda curta), nada de aquarela larga
        x = np.clip(1 - d / (r * 0.85), 0, 1)
        k = np.maximum(k, sstep(0.0, 0.35, x) * a * 0.5)
    c = c * (1 - k[:, None] * 0.5) + blush * k[:, None] * 0.5
    c *= (0.99 + 0.02 * S.vnoise3(P, 300, 8))[:, None]
    if sp.get('barba_rala'):
        fn = sp['barba_rala']
        m = np.clip(-fn(P) / 0.01, 0, 1)
        c = c * (1 - m[:, None] * 0.18)
        c = c + m[:, None] * hx('#2a3040') * 0.05
    return c, np.full(len(P), 1.0, F), np.zeros(len(P), F), 0.0

def m_liso(T, sp):
    P = T['P']
    c = _base_var(P, hx(sp['cor']), sp.get('var', 0.04), 12, 11)
    return c, np.full(len(P), sp.get('rough', 0.8), F), np.zeros(len(P), F), float(sp.get('metal', 0.0))

def m_pena(T, sp):
    P = T['P']
    ax = np.asarray(sp.get('eixo', (0, 0, 1)), F); ax /= np.linalg.norm(ax)
    q = P - (P @ ax)[:, None] * ax
    bar = np.sin(np.linalg.norm(q, axis=1) * 900 + (P @ ax) * 300)
    c = _base_var(P, hx(sp['cor']), 0.06, 14, 12)
    c *= (0.88 + 0.14 * (bar * 0.5 + 0.5))[:, None]
    return c, np.full(len(P), 0.85, F), bar * 0.3, 0.0

TIPOS = {'tecido': m_tecido, 'couro': m_couro, 'metal': m_metal, 'madeira': m_madeira, 'cabelo': m_cabelo,
         'corda': m_corda, 'pele': m_pele, 'liso': m_liso, 'pena': m_pena, 'emissivo': m_liso, 'acento': m_tecido, 'boca': m_liso}

# ------------------------------------------------------------------ composição
def pintar(B, me, res=1024, saida=None, log=print):
    t0 = time.time()
    V, Nn, ao, cav, curv = assar_vertices(me)
    log('  assar', round(time.time() - t0, 1), 's')
    # r2: parâmetros de mecha (cor de vértice R=0 marca mecha, G=fio raiz->ponta, B=lado)
    FL = np.full((len(V), 3), -1.0, F)
    ca = me.color_attributes.get('Col')
    if ca is not None:
        for p in me.polygons:
            for li, vi in zip(p.loop_indices, p.vertices):
                c = ca.data[li].color
                if c[0] < 0.5:
                    FL[vi] = (1.0, c[1], c[2] * 2 - 1)
    attrs = {'P': V, 'N': Nn, 'ao': ao[:, None], 'cav': cav[:, None], 'curv': curv[:, None], 'fl': FL}
    R, cov, pmap = rasterizar(me, res, attrs)
    log('  raster', round(time.time() - t0, 1), 's', int(cov.sum()), 'texels')
    ys, xs = np.nonzero(cov)
    P = R['P'][ys, xs]; N = R['N'][ys, xs]
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    T_ao = R['ao'][ys, xs, 0]; T_cav = R['cav'][ys, xs, 0]; T_cv = R['curv'][ys, xs, 0]
    T_fl = R['fl'][ys, xs]
    pc = pmap[ys, xs]
    # material por texel
    nomes = list(B.mats.keys()); mid = {n: i for i, n in enumerate(nomes)}
    M = np.zeros(len(P), np.int32)
    corpo = pc == 0
    un = [p for p in B.prims if p.modo == 'u' and p.mat]
    D = np.stack([p.fn(P[corpo]) for p in un], 1)
    M[corpo] = np.array([mid[un[i].mat] for i in np.argmin(D, 1)])
    for fn, mat, prio, so in sorted(B.pinturas, key=lambda x: x[2]):
        sel = np.nonzero(corpo)[0]
        if so:
            sel = sel[np.isin(M[sel], [mid[s] for s in so])]
        if len(sel) == 0:
            continue
        d = fn(P[sel])
        M[sel[d < 0]] = mid[mat]
    for i, pcx in enumerate(B.pecas):
        m = pc == i + 1
        if not m.any():
            continue
        if callable(pcx.mat):
            names = pcx.mat(P[m])
            M[m] = np.array([mid[n] for n in names])
        else:
            M[m] = mid[pcx.mat]
    # escala do UV em metros (para padrões no espaço da textura)
    uvm = np.c_[xs, ys].astype(F) / res
    area_uv, area_3d = 0.0, 0.0
    for p in me.polygons:
        if p.material_index == 0:
            area_3d += p.area
    area_uv = cov.sum() / (res * res)
    k_m = math.sqrt(area_3d / max(area_uv, 1e-9))
    uvm *= k_m
    T = {'P': P, 'N': N, 'ao': T_ao, 'cav': T_cav, 'curv': T_cv, 'uvm': uvm, 'fl': T_fl}
    alb = np.zeros((len(P), 3), F); rough = np.ones(len(P), F); metal = np.zeros(len(P), F); hgt = np.zeros(len(P), F)
    acc = np.zeros(len(P), F); pele = np.zeros(len(P), F); sheen = np.zeros(len(P), F); emis = np.zeros(len(P), F)
    wear_k = np.zeros(len(P), F); dirt_k = np.zeros(len(P), F)
    for n, sp in B.mats.items():
        m = M == mid[n]
        if not m.any():
            continue
        sub = {k: v[m] for k, v in T.items()}
        c, r, h, mt = TIPOS[sp['tipo']](sub, sp)
        alb[m] = c; rough[m] = r; hgt[m] = h * sp.get('relevo', 1.0); metal[m] = mt
        if sp['tipo'] == 'acento':
            acc[m] = 1.0
        if sp['tipo'] == 'pele':
            pele[m] = 1.0
        if sp['tipo'] == 'cabelo':
            pele[m] = 0.5      # v3c: máscara G = 0.5 marca cabelo/barba (brilho anisotrópico em faixa no shader)
        if sp['tipo'] in ('tecido', 'acento', 'pena'):
            sheen[m] = 1.0
        if sp['tipo'] == 'emissivo':
            emis[m] = sp.get('forca', 1.0)
        wear_k[m] = sp.get('desgaste', {'metal': 1.0, 'couro': 0.8, 'madeira': 0.8, 'tecido': 0.35, 'pele': 0.0, 'cabelo': 0.2}.get(sp['tipo'], 0.3))
        dirt_k[m] = sp.get('sujeira', 0.0 if sp['tipo'] in ('emissivo', 'boca') else 1.0)
    # costuras nas fronteiras de material (corpo e peças), em pontilhado
    img_m = np.full((res, res), -1, np.int32); img_m[ys, xs] = M
    borda = np.zeros((res, res), bool)
    for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
        sh = np.roll(np.roll(img_m, dy, 0), dx, 1)
        borda |= (sh != img_m) & (sh >= 0) & (img_m >= 0)
    from scipy import ndimage
    dist = ndimage.distance_transform_edt(~borda)[ys, xs] * k_m / res   # metros até a fronteira
    costura_m = np.array([B.mats[nomes[i]].get('costura', B.mats[nomes[i]]['tipo'] in ('tecido', 'couro')) for i in M])
    d0 = 0.0045
    linha = (1 - sstep(0.0005, 0.0011, np.abs(dist - d0))) * costura_m
    dash = (np.sin((P[:, 0] * 1.3 + P[:, 1] * 0.7 + P[:, 2]) * 1100) > -0.2)
    pt = linha * dash
    alb = alb * (1 - 0.45 * pt[:, None]) + hx('#e8dcc0') * 0.0
    hgt += pt * 0.9 - (1 - sstep(0.0, 0.0012, dist)) * 0.9 * (costura_m > 0)
    alb *= (1 - 0.25 * (1 - sstep(0.0, 0.0015, dist)) * (costura_m > 0))[:, None]
    # marcas: rebites, sardas, emblemas, bordados
    for mk in B.marcas:
        tipo = mk[0]
        if tipo == 'rebite':
            _, ctr, r, cor = mk
            d = np.linalg.norm(P - np.asarray(ctr, F), axis=1)
            m = d < r * 1.25
            if m.any():
                k = np.sqrt(np.clip(1 - (d[m] / r) ** 2, 0, 1))
                alb[m] = hx(cor) * (0.7 + 0.5 * k)[:, None]; hgt[m] += k * 3.2 - (d[m] > r) * 1.0
                metal[m] = 1.0; rough[m] = 0.3; wear_k[m] = 1.0
        elif tipo == 'sardas':
            _, ctr, r, cor, dens = mk
            d = np.linalg.norm(P - np.asarray(ctr, F), axis=1)
            m = (d < r) & (S.vnoise3(P, 1400, 21) > 1 - dens) & (pele > 0)
            alb[m] = alb[m] * 0.6 + hx(cor) * 0.4
        elif tipo == 'fn':     # função livre: fn(P, alb, ...) altera arrays no lugar
            mk[1](P, N, alb, rough, metal, hgt, acc, emis, M, mid)
    # composição global
    cvn = np.clip(T_cv * 0.025, -1, 1)
    nz = S.fbm3(P, 45, 3, 91)
    wear = sstep(0.18, 0.55, cvn + (nz - 0.5) * 0.35) * wear_k
    # r2: no metal, borda clara estreita e nítida pela curvatura (limiar 0,6)
    e_met = metal > 0.5
    wear = np.where(e_met, sstep(0.55, 0.65, cvn + (nz - 0.5) * 0.15) * wear_k, wear)
    alb = alb + (np.minimum(alb * 1.55 + 0.04, 1.0) - alb) * wear[:, None] * 0.75
    rough = rough - wear * 0.12
    eh_pele = pele > 0.9
    dirt = (1 - sstep(0.35, 0.92, T_cav)) * 0.6 + (1 - sstep(0.25, 0.9, T_ao)) * 0.4
    # r2b: na pele só a CAVIDADE fina (cantos de olho, narina, boca), sem a oclusão larga que manchava o rosto
    dirt = np.where(eh_pele, (1 - sstep(0.55, 0.92, T_cav)) * 0.35, dirt)
    dirt = np.clip(dirt + (S.fbm3(P, 28, 3, 92) - 0.5) * 0.25, 0, 1) * dirt_k
    suja = hx('#2a2018')
    alb = alb * (1 - dirt[:, None] * 0.55) + suja * dirt[:, None] * 0.18
    # lama/fuligem de baixo para cima (botas, barras)
    zrel = np.clip(P[:, 2] / max(B.info.get('altura', 0.9), 0.1), 0, 1)
    lama = (1 - sstep(0.03, 0.14, zrel)) * (0.6 + 0.4 * S.fbm3(P, 30, 2, 93)) * dirt_k * (~eh_pele)
    alb = alb * (1 - lama[:, None] * 0.35) + hx('#3a3028') * lama[:, None] * 0.2
    # degradê de luz de cima (sutil, pintado) e oclusão assada multiplicada de leve
    grad = np.where(eh_pele, 1.0, 0.8 + 0.28 * sstep(0.0, 1.0, zrel))
    alb = alb * grad[:, None]
    # r2b: AO assada fora da pele; no cabelo ela fica (escurece ENTRE as massas)
    alb = alb * np.where(eh_pele, 1.0, 0.72 + 0.28 * T_ao)[:, None]
    # r2: LUZ PINTADA ASSADA no albedo (o equivalente a um bake DIFFUSE só direto de uma luz de 3/4 de cima, mas
    # quantizado em 3 tons com hue-shift: sombra roxo-fria, meio-tom, luz quente). A luz vem quase de cima (para o
    # herói poder girar), um pouco da frente e da esquerda. O shader só modula ±15% por cima disso na pele e no cabelo.
    Ld = np.array([-0.3, -0.42, 0.86], F); Ld /= np.linalg.norm(Ld)
    lam = N @ Ld
    occ = np.sqrt(np.clip(T_ao, 0, 1))
    x = (lam * 0.5 + 0.5) * (0.55 + 0.45 * occ)
    t_luz = sstep(0.6, 0.7, x); t_sombra = 1 - sstep(0.36, 0.46, x)
    k_luz = np.zeros(len(P), F)
    for n, sp in B.mats.items():
        # r2b: a luz vem do SHADER (rampa de 3 tons); pele, cabelo e metal sem luz assada; no resto, só um toque
        k_luz[M == mid[n]] = sp.get('luz_pintada', {'pele': 0.0, 'cabelo': 0.0, 'tecido': 0.3, 'acento': 0.25, 'couro': 0.3,
                                                     'madeira': 0.25, 'metal': 0.0, 'corda': 0.25, 'pena': 0.25, 'liso': 0.2}.get(sp['tipo'], 0.0))
    sombra_c = alb * np.array([0.66, 0.6, 0.78], F)
    luz_c = np.minimum(alb * np.array([1.12, 1.06, 0.96], F) + np.array([0.012, 0.006, 0.0], F), 1.0)
    alvo = alb + (sombra_c - alb) * t_sombra[:, None] + (luz_c - alb) * t_luz[:, None]
    alb = alb + (alvo - alb) * k_luz[:, None]
    alb = np.clip(alb, 0, 1)
    rough = np.clip(rough, 0.05, 1.0)
    # imagens
    def img(arr, k):
        im = np.zeros((res, res, k), F)
        im[ys, xs] = arr.reshape(len(P), k)
        return dilatar(im, cov)
    A = img(alb, 3)
    ORM = img(np.c_[T_ao, rough, metal], 3)
    MK = img(np.c_[acc, pele, sheen, emis], 4)
    Hm = img(hgt, 1)[:, :, 0]
    # normal map: gradiente da altura no espaço da textura (u para a direita, v para cima)
    Hs = ndimage.gaussian_filter(Hm, 0.6)
    k = B.info.get('relevo', 2.2) * res / 1024.0
    gx = (np.roll(Hs, -1, 1) - np.roll(Hs, 1, 1)) * 0.5 * k
    gy = (np.roll(Hs, 1, 0) - np.roll(Hs, -1, 0)) * 0.5 * k     # linha 0 = topo (v = 1)
    nrm = np.dstack([-gx, -gy, np.ones_like(gx)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    NM = nrm * 0.5 + 0.5
    if saida:
        def sv(a, nome, mode='RGB'):
            Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), mode).save(saida + '_' + nome + '.png', optimize=True)
        sv(A, 'albedo'); sv(ORM, 'orm'); sv(MK, 'mascara', 'RGBA'); sv(NM, 'normal')
    log('  pintura', round(time.time() - t0, 1), 's')
    return A, ORM, MK, NM
