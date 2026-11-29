# Rodada 2 (cenário): grama estilo anime, flora, fauna ambiente e madeira de verdade, tudo por código (bpy + numpy).
#   grama0..2  touceiras de 14 a 30 lâminas curvas com ponta afilada (PC); grama_m: touceira econômica (iPhone e LOD)
#   samambaia  leque de 6 frondes com folíolos; pendente_musgo / pendente_raiz: fios que pendem da beira do penhasco
#   cogu0..2   cachos de cogumelos bioluminescentes (fino e alto, chapéu largo, enxame miúdo); flor: flores luminosas
#   mariposa, morcego, sapo, besouro: fauna (o movimento é no shader, por instância)
#   poste2, guincho2: postes e guincho da guilda com vigas de madeira com UV ao longo do veio (material 'madeira')
#   flora.json: posições por máscara do terreno (umidade, trilha, musgo, beira), com a zona de combate mais baixa.
# Convenções de vértice (lidas pelos shaders; o glTF inverte o V, então guardo 1 - v):
#   UV.y = 0 na raiz e 1 na ponta (grama, flora, cogumelo); UV.x = posição através da lâmina (0..1)
#   Col.rgb = (sorteio por lâmina/peça, sorteio 2, altura relativa da lâmina) ou a cor pintada, conforme o material
# Uso: python3 cenario_r2.py ../proj
import sys, os, math, json, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
from mathutils import Vector, Matrix
import cenario as C
import montar as MT
from malha import Builder, mk, place, xform, tube, hexc

GLB = C.GLB
PROJ = C.PROJ

class Malha:
    """acumula triângulos com atributos por vértice (V, Col RGBA, UV, UV2)."""
    def __init__(self):
        self.V = []; self.C = []; self.U = []; self.U2 = []; self.F = []
    def v(self, p, c, uv, uv2=(1.0, 0.0)):
        self.V.append(tuple(p)); self.C.append(tuple(c) if len(c) == 4 else tuple(c) + (1.0,))
        self.U.append((uv[0], 1.0 - uv[1])); self.U2.append((uv2[0], 1.0 - uv2[1]))
        return len(self.V) - 1
    def t(self, a, b, c):
        self.F.append((a, b, c))
    def q(self, a, b, c, d):
        self.F.append((a, b, c)); self.F.append((a, c, d))
    def obj(self, nome, mat):
        return C.mesh_obj(nome, np.array(self.V), np.array(self.F), np.array(self.C), np.array(self.U2), UV1=np.array(self.U), mat=mat)

def exportar(m, nome, mat):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob = m.obj(nome, mat)
    C.export([ob], nome)
    print('  %s: %d tris' % (nome, len(m.F)))

# ------------------------------------------------------------------ GRAMA: touceira de lâminas curvas
def lamina(m, base, ang, h, lean, w0, segs, rnd, droop=0.0, twist=0.3, hrel=1.0, cen=0.0):
    d = Vector((math.cos(ang), math.sin(ang), 0.0))
    side0 = Vector((-d.y, d.x, 0.0))
    rows = []
    for i in range(segs + 1):
        t = i / segs
        # curva: sobe e verga para fora (mais na ponta), com queda na ponta das altas
        p = base + d * (lean * h * t ** 1.7) + Vector((0, 0, h * (t - droop * t ** 2.2)))
        a = twist * t
        side = side0 * math.cos(a) + Vector((0, 0, 1)) * math.sin(a) * 0.2
        w = w0 * (1.0 - t) ** 0.85 * (1.0 + 0.35 * math.sin(t * math.pi))
        rows.append((p, side.normalized() * w, t))
    col = (rnd[0], rnd[1], hrel, 1.0)
    idx = []
    for (p, s, t) in rows[:-1]:
        idx.append((m.v(p - s, col, (0.0, t), (cen, t)), m.v(p + s, col, (1.0, t), (cen, t))))
    tip = m.v(rows[-1][0], col, (0.5, 1.0), (cen, 1.0))
    for k in range(len(idx) - 1):
        m.q(idx[k][0], idx[k][1], idx[k + 1][1], idx[k + 1][0])
    m.t(idx[-1][0], idx[-1][1], tip)

def touceira(seed, n, h0, h1, spread, w0, segs, droop=0.25):
    rr = random.Random(seed)
    m = Malha()
    for k in range(n):
        a = rr.uniform(0, 2 * math.pi)
        r = spread * math.sqrt(rr.random())
        base = Vector((math.cos(a) * r, math.sin(a) * r, 0.0))
        # lâminas do miolo mais altas e retas; as de fora mais baixas e abertas
        cen = 1.0 - r / max(spread, 1e-3)
        h = rr.uniform(h0, h1) * (0.75 + 0.35 * cen)
        ang = a + rr.uniform(-0.6, 0.6) if r > spread * 0.2 else rr.uniform(0, 2 * math.pi)
        lean = rr.uniform(0.15, 0.45) * (1.3 - 0.6 * cen)
        lamina(m, base, ang, h, lean, w0 * rr.uniform(0.8, 1.2), segs, (rr.random(), rr.random()),
               droop=droop * rr.uniform(0.3, 1.2) * (h / h1), twist=rr.uniform(-0.6, 0.6), hrel=h / h1, cen=cen)
    return m

# ------------------------------------------------------------------ SAMAMBAIA: leque de frondes com folíolos
def samambaia(seed):
    rr = random.Random(seed)
    m = Malha()
    nf = 7
    for f in range(nf):
        a = 2 * math.pi * f / nf + rr.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0))
        L = rr.uniform(0.32, 0.5)
        up = rr.uniform(0.9, 1.3)
        rnd = (rr.random(), rr.random(), 0.0, 1.0)
        def P(t):
            return d * (L * t) + Vector((0, 0, L * up * (t * 0.9 - t * t * 0.75)))
        npar = 11
        # ráquis (fita fina)
        side = Vector((-d.y, d.x, 0))
        prev = None
        for i in range(npar + 1):
            t = i / npar
            p = P(t)
            w = 0.006 * (1 - t) + 0.001
            a0 = m.v(p - side * w, rnd, (0.0, t)); a1 = m.v(p + side * w, rnd, (1.0, t))
            if prev:
                m.q(prev[0], prev[1], a1, a0)
            prev = (a0, a1)
        # folíolos: pares alternados que diminuem para a ponta, inclinados para a frente
        for i in range(1, npar):
            t = i / npar
            p = P(t)
            tg = (P(min(t + 0.02, 1)) - P(max(t - 0.02, 0))).normalized()
            for sgn in (-1, 1):
                ln = 0.11 * (1 - t) ** 0.8 + 0.02
                dirf = (side * sgn * 0.85 + tg * 0.5 + Vector((0, 0, -0.15))).normalized()
                q0 = p; q2 = p + dirf * ln
                nrm = tg.cross(dirf).normalized()
                wv = tg * 0.018 * (1 - t * 0.5)
                c = (rnd[0], rnd[1], 1.0, 1.0)
                i0 = m.v(q0 - wv * 0.5, c, (0.0, t)); i1 = m.v(q0 + wv, c, (1.0, t))
                i2 = m.v(q0 + dirf * ln * 0.5 + wv * 0.9 - Vector((0, 0, 0.01)), c, (1.0, min(t + 0.04, 1)))
                i3 = m.v(q2, c, (0.5, min(t + 0.08, 1)))
                i4 = m.v(q0 + dirf * ln * 0.5 - wv * 0.4, c, (0.0, min(t + 0.04, 1)))
                m.q(i0, i1, i2, i4); m.t(i4, i2, i3)
    return m

# ------------------------------------------------------------------ FIOS PENDENTES: musgo barba-de-velho e raízes
def pendente(seed, kind):
    rr = random.Random(seed)
    m = Malha()
    n = 7 if kind == 'musgo' else 5
    for k in range(n):
        x0 = rr.uniform(-0.45, 0.45); y0 = rr.uniform(-0.12, 0.12)
        L = rr.uniform(0.5, 1.4) if kind == 'musgo' else rr.uniform(0.7, 1.8)
        w0 = (0.05 if kind == 'musgo' else 0.018) * rr.uniform(0.7, 1.3)
        segs = 9
        rnd = (rr.random(), rr.random(), L / 1.8, 1.0)
        ph = rr.uniform(0, 6.28)
        for cruz in (0, 1):     # dois planos cruzados: lê de qualquer ângulo
            ax = Vector((1, 0, 0)) if cruz == 0 else Vector((0, 1, 0))
            prev = None
            for i in range(segs + 1):
                t = i / segs
                p = Vector((x0 + 0.05 * math.sin(t * 5 + ph), y0 + 0.04 * math.cos(t * 4 + ph), -L * t))
                if kind == 'raiz':
                    p.x += 0.12 * math.sin(t * 2.2 + ph) * t
                w = w0 * ((1 - t) ** 0.6 if kind == 'raiz' else (0.6 + 0.4 * math.sin(t * 9 + ph) ** 2) * (1 - t * 0.7))
                a0 = m.v(p - ax * w, rnd, (0.0, t)); a1 = m.v(p + ax * w, rnd, (1.0, t))
                if prev:
                    m.q(prev[0], prev[1], a1, a0)
                prev = (a0, a1)
    return m

# ------------------------------------------------------------------ COGUMELOS: cachos bioluminescentes
def cogumelos(seed, kind):
    rr = random.Random(seed)
    m = Malha()
    n = {'fino': 6, 'largo': 4, 'miudo': 11}[kind]
    for k in range(n):
        a = rr.uniform(0, 6.28); r = rr.uniform(0, 0.12 if kind != 'miudo' else 0.1)
        b = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        if kind == 'fino':
            hs = rr.uniform(0.08, 0.22); rc = rr.uniform(0.025, 0.045); rs = rc * 0.28; ch = rc * 1.1
        elif kind == 'largo':
            hs = rr.uniform(0.05, 0.12); rc = rr.uniform(0.05, 0.09); rs = rc * 0.22; ch = rc * 0.45
        else:
            hs = rr.uniform(0.02, 0.06); rc = rr.uniform(0.012, 0.025); rs = rc * 0.35; ch = rc * 0.8
        lean = Vector((rr.uniform(-1, 1), rr.uniform(-1, 1), 0)) * hs * 0.25
        ph = rr.random()
        seg = 7
        # haste
        for i in range(seg):
            a0 = 2 * math.pi * i / seg; a1 = 2 * math.pi * (i + 1) / seg
            pts = []
            for (aa, z) in ((a0, 0.0), (a1, 0.0), (a1, 1.0), (a0, 1.0)):
                rad = rs * (1.25 - 0.3 * z)
                pts.append(b + lean * z * z + Vector((math.cos(aa) * rad, math.sin(aa) * rad, hs * z)))
            ids = [m.v(p, (0.25, ph, 0.0, 1.0), (i / seg, (p.z) / (hs + ch))) for p in pts]
            m.q(*ids)
        # chapéu: cúpula com borda, lamelas por baixo (acesas)
        top = b + lean + Vector((0, 0, hs))
        rings = [(1.0, -0.12, 1.0), (1.0, 0.0, 0.85), (0.85, 0.45, 0.4), (0.5, 0.85, 0.15), (0.0, 1.0, 0.1)]
        for i in range(seg):
            a0 = 2 * math.pi * i / seg; a1 = 2 * math.pi * (i + 1) / seg
            for j in range(len(rings) - 1):
                (r0, z0, g0), (r1, z1, g1) = rings[j], rings[j + 1]
                pts = [(a0, r0, z0, g0), (a1, r0, z0, g0), (a1, r1, z1, g1), (a0, r1, z1, g1)]
                ids = [m.v(top + Vector((math.cos(aa) * rc * rr_, math.sin(aa) * rc * rr_, ch * zz)), (gg, ph, 1.0, 1.0), (i / seg, (hs + ch * max(zz, 0)) / (hs + ch))) for (aa, rr_, zz, gg) in pts]
                m.q(*ids)
            # lamelas (disco de baixo)
            c = m.v(top + Vector((0, 0, -0.02 * ch)), (1.0, ph, 1.0, 1.0), (0.5, hs / (hs + ch)))
            i0 = m.v(top + Vector((math.cos(a1) * rc, math.sin(a1) * rc, -0.12 * ch)), (1.0, ph, 1.0, 1.0), (0.0, hs / (hs + ch)))
            i1 = m.v(top + Vector((math.cos(a0) * rc, math.sin(a0) * rc, -0.12 * ch)), (1.0, ph, 1.0, 1.0), (1.0, hs / (hs + ch)))
            m.t(c, i0, i1)
    return m

def flores(seed):
    rr = random.Random(seed)
    m = Malha()
    for k in range(5):
        a = rr.uniform(0, 6.28); r = rr.uniform(0, 0.09)
        b = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        h = rr.uniform(0.06, 0.16)
        ph = rr.random()
        tilt = Vector((rr.uniform(-1, 1), rr.uniform(-1, 1), 0)) * 0.03
        top = b + tilt + Vector((0, 0, h))
        # haste fina (fita)
        s = Vector((0.003, 0, 0))
        i0 = m.v(b - s, (0.0, ph, 0.0, 1.0), (0, 0)); i1 = m.v(b + s, (0.0, ph, 0.0, 1.0), (1, 0))
        i2 = m.v(top + s, (0.0, ph, 0.0, 1.0), (1, 0.85)); i3 = m.v(top - s, (0.0, ph, 0.0, 1.0), (0, 0.85))
        m.q(i0, i1, i2, i3)
        # 5 pétalas em estrela, levemente em taça
        rp = rr.uniform(0.018, 0.03)
        c = m.v(top + Vector((0, 0, 0.004)), (1.0, ph, 1.0, 1.0), (0.5, 1.0))
        for p in range(5):
            a0 = 2 * math.pi * p / 5 + a
            tip = top + Vector((math.cos(a0) * rp, math.sin(a0) * rp, rp * 0.45))
            l = top + Vector((math.cos(a0 - 0.45) * rp * 0.45, math.sin(a0 - 0.45) * rp * 0.45, rp * 0.15))
            rgt = top + Vector((math.cos(a0 + 0.45) * rp * 0.45, math.sin(a0 + 0.45) * rp * 0.45, rp * 0.15))
            j0 = m.v(l, (0.85, ph, 1.0, 1.0), (0.2, 0.95)); j1 = m.v(tip, (0.6, ph, 1.0, 1.0), (0.5, 1.0)); j2 = m.v(rgt, (0.85, ph, 1.0, 1.0), (0.8, 0.95))
            m.t(c, j0, j1); m.t(c, j1, j2)
    return m

# ------------------------------------------------------------------ FAUNA
def esfera(m, c, r, col, uvy=0.5, seg=8, rings=5):
    for j in range(rings):
        t0 = math.pi * j / rings; t1 = math.pi * (j + 1) / rings
        for i in range(seg):
            a0 = 2 * math.pi * i / seg; a1 = 2 * math.pi * (i + 1) / seg
            P = lambda a, t: c + Vector((math.sin(t) * math.cos(a) * r[0], math.sin(t) * math.sin(a) * r[1], math.cos(t) * r[2]))
            ids = [m.v(P(a, t), col, (0.5, uvy)) for (a, t) in ((a0, t0), (a1, t0), (a1, t1), (a0, t1))]
            m.q(ids[0], ids[3], ids[2], ids[1])

def mariposa():
    m = Malha()
    esfera(m, Vector((0, 0, 0)), (0.004, 0.012, 0.004), (0.0, 0.0, 0.0, 1.0), seg=5, rings=3)
    for sgn in (-1, 1):
        # asa dianteira e traseira (o shader bate pelo |x|)
        pts = [Vector((0, 0.008, 0)), Vector((sgn * 0.028, 0.012, 0)), Vector((sgn * 0.032, -0.002, 0)), Vector((sgn * 0.012, -0.004, 0))]
        ids = [m.v(p, (1.0, 0.0, 0.0, 1.0), (0.5 + 0.5 * sgn * abs(p.x) / 0.032, 0.5)) for p in pts]
        m.q(*ids) if sgn > 0 else m.q(ids[0], ids[3], ids[2], ids[1])
        pts = [Vector((0, -0.002, 0)), Vector((sgn * 0.02, -0.006, 0)), Vector((sgn * 0.014, -0.02, 0)), Vector((0, -0.012, 0))]
        ids = [m.v(p, (1.0, 0.3, 0.0, 1.0), (0.5 + 0.5 * sgn * abs(p.x) / 0.032, 0.5)) for p in pts]
        m.q(*ids) if sgn > 0 else m.q(ids[0], ids[3], ids[2], ids[1])
    return m

def morcego():
    m = Malha()
    esfera(m, Vector((0, 0, 0)), (0.035, 0.07, 0.035), (0.0, 0.0, 0.0, 1.0), seg=6, rings=4)
    esfera(m, Vector((0, 0.07, 0.01)), (0.028, 0.028, 0.028), (0.0, 0.0, 0.0, 1.0), seg=6, rings=3)
    for sgn in (-1, 1):
        # orelhas
        e0 = m.v(Vector((sgn * 0.012, 0.075, 0.03)), (0.0, 0, 0, 1), (0.5, 0.5)); e1 = m.v(Vector((sgn * 0.026, 0.07, 0.03)), (0.0, 0, 0, 1), (0.5, 0.5)); e2 = m.v(Vector((sgn * 0.022, 0.08, 0.07)), (0.0, 0, 0, 1), (0.5, 0.5))
        m.t(e0, e1, e2)
        # asa: membrana com 3 dedos e borda recortada
        pts = [(0.0, 0.04), (0.12, 0.07), (0.24, 0.05), (0.34, 0.0), (0.27, -0.03), (0.22, -0.08), (0.14, -0.04), (0.09, -0.09), (0.03, -0.05)]
        c = m.v(Vector((sgn * 0.01, 0.0, 0)), (1.0, 0, 0, 1), (0.5, 0.5))
        ids = [m.v(Vector((sgn * x, y, 0)), (1.0, 0, 0, 1), (0.5 + 0.5 * sgn * x / 0.34, 0.5)) for (x, y) in pts]
        for k in range(len(ids) - 1):
            m.t(c, ids[k], ids[k + 1]) if sgn > 0 else m.t(c, ids[k + 1], ids[k])
    return m

def sapo():
    m = Malha()
    esfera(m, Vector((0, 0, 0.025)), (0.035, 0.045, 0.026), (0.0, 0.2, 0.0, 1.0), seg=8, rings=5)
    esfera(m, Vector((0, 0.035, 0.032)), (0.026, 0.02, 0.018), (0.0, 0.2, 0.0, 1.0), seg=7, rings=4)
    for sgn in (-1, 1):
        esfera(m, Vector((sgn * 0.016, 0.036, 0.05)), (0.009, 0.009, 0.009), (0.6, 0.9, 0.0, 1.0), seg=6, rings=3)     # olhos
        esfera(m, Vector((sgn * 0.033, -0.012, 0.012)), (0.014, 0.024, 0.012), (0.0, 0.2, 0.0, 1.0), seg=6, rings=3)   # coxas
    esfera(m, Vector((0, 0.042, 0.014)), (0.016, 0.014, 0.012), (1.0, 0.5, 0.0, 1.0), seg=7, rings=4)                  # papo aceso
    return m

def besouro():
    m = Malha()
    esfera(m, Vector((0, 0, 0.008)), (0.012, 0.018, 0.009), (0.0, 0.8, 1.0, 1.0), seg=8, rings=4)
    esfera(m, Vector((0, 0.019, 0.006)), (0.007, 0.006, 0.005), (0.0, 0.1, 0.0, 1.0), seg=6, rings=3)
    for sgn in (-1, 1):
        for k in range(3):
            y = -0.008 + k * 0.009
            a = m.v(Vector((sgn * 0.008, y, 0.004)), (0.0, 0.1, 0.0, 1), (0.5, 0.5)); b = m.v(Vector((sgn * 0.02, y + 0.004 * (k - 1), 0.0)), (0.0, 0.1, 0.0, 1), (0.5, 0.5)); c = m.v(Vector((sgn * 0.008, y + 0.003, 0.004)), (0.0, 0.1, 0.0, 1), (0.5, 0.5))
            m.t(a, b, c)
    return m

# ------------------------------------------------------------------ MADEIRA: viga chanfrada com UV ao longo do veio
TINTAS = {'madeira': '#6E4E32', 'madeira_clara': '#8E6A44', 'madeira_esc': '#4E3826'}
def viga(m, a, b, r, tinta='madeira', seed=0):
    a, b = Vector(a), Vector(b)
    ax = b - a; L = ax.length; ax.normalize()
    ref = Vector((0, 0, 1)) if abs(ax.z) < 0.9 else Vector((1, 0, 0))
    e1 = ax.cross(ref).normalized(); e2 = ax.cross(e1)
    rr = random.Random(seed)
    c = hexc(TINTAS[tinta])
    k = rr.uniform(0.85, 1.12)
    col = (c[0] * k, c[1] * k, c[2] * k, 1.0)
    ch = 0.28       # chanfro
    prof = []
    for (x, y) in [(1, -1 + ch), (1, 1 - ch), (1 - ch, 1), (-1 + ch, 1), (-1, 1 - ch), (-1, -1 + ch), (-1 + ch, -1), (1 - ch, -1)]:
        prof.append((x * r, y * r))
    per = 0.0
    u0 = rr.uniform(0, 3); v0 = rr.uniform(0, 5)
    for i in range(8):
        p0 = prof[i]; p1 = prof[(i + 1) % 8]
        seglen = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
        chanfro = 1.0 if i % 2 == 1 else 0.0          # faces ímpares são os chanfros (quina gasta)
        q = []
        for (pp, uu) in ((p0, per), (p1, per + seglen)):
            for t in (0.0, L):
                q.append((a + ax * t + e1 * pp[0] + e2 * pp[1], uu, t))
        ids = [m.v(P, col, (u0 + uu, v0 + t), (1.0, chanfro)) for (P, uu, t) in (q[0], q[2], q[3], q[1])]
        m.q(ids[0], ids[1], ids[2], ids[3])
        per += seglen
    # tampas (topo da madeira: corte transversal)
    for (t, sgn) in ((0.0, -1), (L, 1)):
        ids = [m.v(a + ax * t + e1 * p[0] + e2 * p[1], col, (u0 + p[0] * 2, v0 + p[1] * 2 + 50.0), (1.0, 1.0)) for p in prof]
        cc = m.v(a + ax * t, col, (u0, v0 + 50.0), (1.0, 1.0))
        for i in range(8):
            if sgn > 0:
                m.t(cc, ids[i], ids[(i + 1) % 8])
            else:
                m.t(cc, ids[(i + 1) % 8], ids[i])

def export_com_madeira(B, nome, madeira, ao_dist=0.3):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    B.bones = [('root', (0, 0, 0), (0, 0, 0.1), None)]
    MT.assemble(B, nome, armature=False, bake_kw=dict(ao_dist=ao_dist, curv_scale=0.03))
    madeira.obj(nome + '_madeira', 'madeira')
    bpy.ops.export_scene.gltf(filepath=os.path.join(GLB, nome + '.glb'), export_format='GLB',
                              export_vertex_color='NAME', export_vertex_color_name='Col', export_all_vertex_colors=True, export_texcoords=True,
                              export_materials='EXPORT', export_yup=True, export_animations=False, export_skins=False)
    print('exportado', nome, '(madeira: %d tris)' % len(madeira.F), flush=True)

def poste2():
    B = Builder(82, ['root'], outline=0.0); B.wash = 'lavagem'
    W = Malha()
    viga(W, (0, 0, -0.05), (0.0, 0.0, 1.72), 0.055, 'madeira', 1)
    viga(W, (-0.06, 0, 1.62), (0.4, 0, 1.62), 0.032, 'madeira_clara', 2)
    viga(W, (0.0, 0, 1.3), (0.2, 0, 1.6), 0.02, 'madeira', 3)            # mão-francesa
    # ferragens: cinta de ferro, gancho, lanterna
    B.piece(place(mk('cyl', seg=8), (0, 0, 1.45), (0.062, 0.062, 0.025)), paint='ferro', bone='root', mat='metal', hull=False, sub=False)
    B.piece(tube([(0.33, 0, 1.6), (0.33, 0, 1.48)], [0.008, 0.008], seg_n=4), paint='ferro', bone='root', hull=False)
    B.piece(place(mk('cyl', seg=6, r2=0.6), (0.33, 0, 1.47), (0.07, 0.07, 0.02)), paint='ferro', bone='root', mat='metal', hull=False, sub=False)
    B.piece(place(mk('cyl', seg=6), (0.33, 0, 1.36), (0.06, 0.06, 0.09)), paint='geodo', bone='root', mat='emis', hull=False, sub=False)
    B.piece(place(mk('cyl', seg=6), (0.33, 0, 1.26), (0.07, 0.07, 0.015)), paint='ferro', bone='root', mat='metal', hull=False, sub=False)
    for k in range(4):     # 4 barras da gaiola da lanterna
        a = k * math.pi / 2 + 0.4
        B.piece(tube([(0.33 + math.cos(a) * 0.066, math.sin(a) * 0.066, 1.27), (0.33 + math.cos(a) * 0.066, math.sin(a) * 0.066, 1.46)], [0.005, 0.005], seg_n=4), paint='ferro', bone='root', hull=False)
    # fita de giz da guilda (marca de rota) e a corda enrolada no pé
    B.piece(place(mk('cube'), (0.0, -0.058, 1.2), (0.05, 0.004, 0.09)), paint='giz', bone='root', hull=False, sub=False)
    for k in range(3):
        B.piece(place(mk('cyl', seg=10), (0, 0, 0.32 + k * 0.035), (0.068, 0.068, 0.016)), paint='corda', bone='root', hull=False, sub=False)
    return B, W

def guincho2():
    B = Builder(81, ['root'], outline=0.0); B.wash = 'lavagem'
    W = Malha()
    sd = [10]
    def vg(a, b, r=0.07, paint='madeira'):
        if paint in TINTAS:
            sd[0] += 1
            viga(W, a, b, r, paint, sd[0])
        else:
            a, b = Vector(a), Vector(b)
            d = b - a
            q = Vector((0, 0, 1)).rotation_difference(d.normalized())
            bm = mk('cube', bevel=0.15, bseg=1)
            xform(bm, Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((r, r, d.length / 2, 1)))
            B.piece(bm, paint=paint, bone='root', hull=False, sub=False)
    for sx in (-1, 1):
        vg((sx * 0.9, -0.8, 0), (sx * 0.75, 0.0, 2.9)); vg((sx * 0.9, 0.8, 0), (sx * 0.75, 0.0, 2.9))
        vg((sx * 0.86, -0.6, 0.9), (sx * 0.86, 0.6, 0.9), 0.05, 'madeira_esc')
    vg((-0.85, 0, 2.9), (0.85, 0, 2.9), 0.08, 'madeira_esc')
    vg((0, -1.3, 2.75), (0, 3.6, 3.25), 0.09, 'madeira_clara')
    vg((0, 3.6, 3.25), (0, 2.0, 2.95), 0.04)
    B.piece(xform(C.MT_torus(0.32, 0.04, 16, 6), Matrix.Translation((0, 3.55, 3.15)) @ Matrix.Rotation(math.pi / 2, 4, 'Y')), paint='ferro', bone='root', mat='metal', hull=False)
    for k in range(4):
        a = k * math.pi / 4
        vg((0, 3.55 + math.cos(a) * 0.3, 3.15 + math.sin(a) * 0.3), (0, 3.55 - math.cos(a) * 0.3, 3.15 - math.sin(a) * 0.3), 0.02, 'ferro')
    B.piece(place(mk('cyl', seg=12), (0, 0, 0.9), (0.24, 0.24, 0.8), (0, 90, 0)), paint='corda_esc', bone='root', hull=False, sub=False)
    for sx in (-1, 1):
        vg((sx * 1.0, 0, 0.9), (sx * 1.0, 0, 0.55), 0.025, 'ferro'); vg((sx * 1.0, 0, 0.55), (sx * 1.18, 0, 0.55), 0.03, 'madeira_clara')
        # cintas de ferro nas pernas
        for z in (0.35, 2.5):
            B.piece(place(mk('cyl', seg=8), (sx * (0.9 - 0.15 * z / 2.9), 0.0, z), (0.09, 0.85 * (1 - z / 2.9) + 0.07, 0.02)), paint='ferro', bone='root', mat='metal', hull=False, sub=False)
    B.piece(tube([(0, 0.15, 1.05), (0, 3.4, 3.0)], [0.025, 0.025], seg_n=5), paint='corda', bone='root', hull=False)
    B.piece(tube([(0, 3.87, 3.15), (0, 3.87, -8.0)], [0.025, 0.025], seg_n=5), paint='corda', bone='root', hull=False)
    c = Vector((0, 3.87, -9.0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            vg(c + Vector((sx * 0.6, sy * 0.6, -0.8)), c + Vector((sx * 0.6, sy * 0.6, 0.8)), 0.035, 'ferro')
    for z in (-0.8, 0.8):
        for sx in (-1, 1):
            vg(c + Vector((sx * 0.6, -0.6, z)), c + Vector((sx * 0.6, 0.6, z)), 0.035, 'ferro')
            vg(c + Vector((-0.6, sx * 0.6, z)), c + Vector((0.6, sx * 0.6, z)), 0.035, 'ferro')
    for k in range(5):
        vg(c + Vector((-0.58, -0.48 + k * 0.24, -0.8)), c + Vector((0.58, -0.48 + k * 0.24, -0.8)), 0.04, 'madeira_esc')
    for sx in (-1, 1):
        vg(c + Vector((0, 0, 0.8)), c + Vector((sx * 0.6, sx * 0.6, 0.8)), 0.02, 'corda')
    B.piece(tube([(0, -1.25, 2.75), (0, -1.25, 1.5)], [0.02, 0.02], seg_n=4), paint='corda', bone='root', hull=False)
    B.piece(place(mk('cube', bevel=0.12, bseg=1), (0, -1.25, 1.25), (0.25, 0.25, 0.25)), paint='chumbo', bone='root', mat='metal', hull=False, sub=False)
    B.piece(tube([(0, 1.6, 3.0), (0, 1.6, 2.6)], [0.012, 0.012], seg_n=4), paint='ferro', bone='root', hull=False)
    B.piece(place(mk('cyl', seg=6), (0, 1.6, 2.45), (0.09, 0.09, 0.13)), paint='geodo', bone='root', mat='emis', hull=False, sub=False)
    return B, W

# ------------------------------------------------------------------ espalhamento por máscara do terreno
def espalhar():
    t0 = __import__('time').time()
    X, Y = C.grid(-40, 40, -16, 34, 0.25)
    Z = C.h_terraco(X, Y)
    Cc, ao, curv, masks = C.paint_terraco(X, Y, Z, 0.25)
    T = dict(X=X, Y=Y, Z=Z, res=0.25, **masks)
    gy, gx = np.gradient(Z, 0.25)
    T['slope'] = np.hypot(gx, gy)
    print('  máscaras', round(__import__('time').time() - t0, 1), 's', flush=True)
    def amostra(nome, x, y):
        ix = int(round((x + 40) / 0.25)); iy = int(round((y + 16) / 0.25))
        ix = min(max(ix, 0), X.shape[1] - 1); iy = min(max(iy, 0), X.shape[0] - 1)
        return float(T[nome][iy, ix])
    def Hf(x, y):
        # bilinear na grade (rápido)
        fx = (x + 40) / 0.25; fy = (y + 16) / 0.25
        ix = int(fx); iy = int(fy); ix = min(max(ix, 0), X.shape[1] - 2); iy = min(max(iy, 0), X.shape[0] - 2)
        u = fx - ix; v = fy - iy
        return float(Z[iy, ix] * (1 - u) * (1 - v) + Z[iy, ix + 1] * u * (1 - v) + Z[iy + 1, ix] * (1 - u) * v + Z[iy + 1, ix + 1] * u * v)
    def na_poca(x, y, m=1.0):
        return ((x - 0.3) / (4.6 * m)) ** 2 + ((y + 0.2) / (3.3 * m)) ** 2 < 1.0
    def na_fenda(x, y, m=0.0):
        return abs(x - 6.6 - 0.6 * math.sin(y * 0.5)) < 1.3 + m and y > -2
    R = C.RUINA
    def no_poco(x, y, m=0.3):
        return math.hypot(x - R['poco'][0], y - R['poco'][1]) < R['r'] + m
    def dtr(x, y):
        return float(C.dist_trilha(np.array([[x]]), np.array([[y]]))[0, 0])
    from mathutils import noise as N
    def mancha(x, y, s=0.22, sd=3.0):
        return N.noise(Vector((x * s, y * s, sd)))
    rr = random.Random(2026)
    # zona de combate (Blender): centro da arena; grama baixa e rala aqui para não esconder pés e telegrafias
    CX, CY = 1.0, -1.5
    graminha = [[], [], []]; gm = []
    pedras = json.load(open(os.path.join(PROJ, 'assets', 'mundo.json')))['pedra']
    for i in range(140000):
        x = rr.uniform(-24, 24); y = rr.uniform(-14, 9.0)
        if na_poca(x, y, 1.07) or na_fenda(x, y, 0.1) or no_poco(x, y, 0.5):
            continue
        z = Hf(x, y)
        if z < -3.4 or amostra('slope', x, y) > 1.1:
            continue
        d = dtr(x, y)
        if d < 0.55:
            continue
        um = amostra('umido', x, y); mu = amostra('musgo', x, y)
        borda_tr = math.exp(-((d - 0.95) / 0.35) ** 2)
        beira_poca = 1.0 if na_poca(x, y, 1.35) else 0.0
        perto_pedra = 0.0
        for p in pedras:
            dd = math.hypot(p[0] - x, p[1] - y) - p[4] * 0.55
            if dd < 0.9:
                perto_pedra = max(perto_pedra, 1.0 - max(dd, 0) / 0.9)
        man = mancha(x, y) * 0.7 + mancha(x, y, 0.9, 7.0) * 0.3
        # manchas com borda definida: a grama vem em MASSAS (canteiros), não espalhada como confete
        canteiro = min(1.0, max(0.0, (man + 0.02) / 0.18))
        w = 0.015 + 1.1 * canteiro + 0.55 * borda_tr * (0.3 + canteiro) + 0.6 * beira_poca + 0.8 * perto_pedra + 0.25 * um + 0.2 * mu
        dc = math.hypot((x - CX) / 1.25, y - CY)
        combate = math.exp(-(dc / 6.5) ** 2)
        w *= 1.0 - 0.55 * combate
        if rr.random() > w * 0.6:
            continue
        s = rr.uniform(0.75, 1.25)
        alto = canteiro * 0.8 + perto_pedra * 0.6 + um * 0.3 - combate * 0.9 + rr.uniform(-0.25, 0.25)
        k = 0 if alto < 0.15 else (1 if alto < 0.6 else 2)
        g = [round(x, 3), round(y, 3), round(z - 0.01, 3), round(rr.uniform(0, 6.28), 3), round(s, 3)]
        graminha[k].append(g)
        if rr.random() < (0.22 if canteiro > 0.3 or perto_pedra > 0.2 else 0.08):
            gm.append(g[:4] + [round(s * (1.1 + 0.25 * k), 3)])
    print('  grama PC', [len(g) for g in graminha], 'iPhone', len(gm), flush=True)
    # samambaias, cogumelos, flores: umidade, pé das pedras, colônias; fora do miolo do combate
    sam, cog, flo, sap, bes = [], [[], [], []], [], [], []
    for i in range(30000):
        x = rr.uniform(-24, 24); y = rr.uniform(-14, 8.5)
        if na_poca(x, y, 1.06) or na_fenda(x, y, 0.2) or no_poco(x, y, 0.6) or dtr(x, y) < 0.65:
            continue
        z = Hf(x, y)
        if z < -3.2 or amostra('slope', x, y) > 0.9:
            continue
        um = amostra('umido', x, y); mu = amostra('musgo', x, y)
        perto_pedra = 0.0
        for p in pedras:
            dd = math.hypot(p[0] - x, p[1] - y) - p[4] * 0.55
            if dd < 0.7:
                perto_pedra = max(perto_pedra, 1.0 - max(dd, 0) / 0.7)
        dc = math.hypot((x - CX) / 1.25, y - CY)
        fora = 1.0 - math.exp(-(dc / 5.5) ** 2)
        colonia = 0.0
        for (cx_, cy_, _) in C.COLONIAS:
            colonia = max(colonia, math.exp(-((x - cx_) ** 2 + (y - cy_) ** 2) / 6.0))
        r = rr.random()
        g = [round(x, 3), round(y, 3), round(z - 0.01, 3), round(rr.uniform(0, 6.28), 3)]
        if r < 0.012 * (um * 1.5 + perto_pedra * 2.0 + 0.1) * fora and len(sam) < 320:
            sam.append(g + [round(rr.uniform(0.8, 1.5), 3)])
        elif r < 0.05 and rr.random() < (colonia * 0.9 + perto_pedra * 0.35 + um * 0.2) * (0.3 + 0.7 * fora):
            cog[rr.choice([0, 0, 1, 2, 2])].append(g + [round(rr.uniform(0.8, 1.6), 3)])
        elif r < 0.1 and rr.random() < mu * 0.5 * (0.2 + 0.8 * fora):
            flo.append(g + [round(rr.uniform(0.8, 1.3), 3)])
        elif r < 0.103 and fora > 0.6 and (um > 0.3 or mu > 0.3) and len(sap) < 7:
            sap.append(g + [1.0])
        elif r < 0.108 and fora > 0.4 and len(bes) < 14:
            bes.append(g + [1.0])
    print('  samambaias', len(sam), 'cogumelos', [len(c) for c in cog], 'flores', len(flo), 'sapos', len(sap), 'besouros', len(bes), flush=True)
    # fios pendentes na beira do penhasco (onde o terreno despenca) e sob a ponte de tronco
    pen = [[], []]
    for i in range(20000):
        x = rr.uniform(-24, 24); y = rr.uniform(0.0, 12.0)
        z = Hf(x, y)
        if z > -0.6 or z < -14 or amostra('slope', x, y) < 1.5:
            continue
        # ancora no lábio: sobe a encosta até o topo
        yy = y
        while Hf(x, yy - 0.1) - Hf(x, yy) > 0.08 and yy > -3:
            yy -= 0.1
        za = Hf(x, yy)
        if za < -4.0:
            continue
        ok = all(math.hypot(p[0] - x, p[1] - yy) > 0.35 for p in pen[0] + pen[1])
        if not ok:
            continue
        k = 0 if rr.random() < 0.6 else 1
        pen[k].append([round(x, 3), round(yy + 0.05, 3), round(za + 0.02, 3), round(rr.uniform(-0.4, 0.4), 3), round(rr.uniform(0.8, 1.6), 3)])
        if len(pen[0]) + len(pen[1]) > 150:
            break
    P = C.PONTE
    for k in range(10):
        t = (k + 0.5) / 10
        x = P[0][0] + (P[1][0] - P[0][0]) * t; y = P[0][1] + (P[1][1] - P[0][1]) * t + rr.uniform(-0.3, 0.3)
        pen[k % 2].append([round(x, 3), round(y, 3), round(Hf(*P[0]) + 0.05, 3), round(rr.uniform(-0.4, 0.4), 3), round(rr.uniform(0.8, 1.4), 3)])
    print('  pendentes', [len(p) for p in pen], flush=True)
    d = dict(grama=graminha, grama_m=gm, samambaia=sam, cogumelo=cog, flor=flo, sapo=sap, besouro=bes, pendente=pen)
    json.dump(d, open(os.path.join(PROJ, 'assets', 'flora.json'), 'w'))

def main():
    t0 = __import__('time').time()
    exportar(touceira(701, 14, 0.10, 0.19, 0.05, 0.010, 4, 0.15), 'grama0', 'grama')
    exportar(touceira(702, 22, 0.16, 0.30, 0.07, 0.011, 5, 0.25), 'grama1', 'grama')
    exportar(touceira(703, 30, 0.24, 0.44, 0.09, 0.012, 6, 0.4), 'grama2', 'grama')
    exportar(touceira(704, 9, 0.14, 0.30, 0.07, 0.022, 3, 0.25), 'grama_m', 'grama')
    exportar(samambaia(711), 'samambaia', 'planta')
    exportar(pendente(712, 'musgo'), 'pendente_musgo', 'planta')
    exportar(pendente(713, 'raiz'), 'pendente_raiz', 'planta')
    exportar(cogumelos(721, 'fino'), 'cogu0', 'cogumelo')
    exportar(cogumelos(722, 'largo'), 'cogu1', 'cogumelo')
    exportar(cogumelos(723, 'miudo'), 'cogu2', 'cogumelo')
    exportar(flores(731), 'flor', 'cogumelo')
    exportar(mariposa(), 'mariposa', 'bicho')
    exportar(morcego(), 'morcego', 'bicho')
    exportar(sapo(), 'sapo', 'bicho')
    exportar(besouro(), 'besouro', 'bicho')
    B, W = poste2(); export_com_madeira(B, 'poste2', W, 0.2)
    B, W = guincho2(); export_com_madeira(B, 'guincho2', W, 0.6)
    if os.environ.get('SEM_ESPALHAR') != '1':
        espalhar()
    print('pronto', round(__import__('time').time() - t0, 1), 's')

if __name__ == '__main__':
    main()
