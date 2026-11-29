# A VISTA DO MIRANTE (v3): prova de "mundo aberto" dentro de um andar do abismo (Mata de Lume).
# Um mirante numa beira de terraço (balcão velho de Thessimor que a guilda virou posto), uma enseada que despenca
# à frente, a parede da direita com o caminho em ZIGUE-ZAGUE talhado na rocha até a cabeça de uma PONTE DE CORDA,
# que cruza para uma agulha de pedra; dali a REDE DE LANTERNAS da guilda desce ao vale e segue para longe até o
# DENTE (o destino, aceso). Marcos em profundidades diferentes: a cascata de 900 m (esquerda, ~1 km), a Pendura
# de Baixo (povoado pendurado na parede da direita, ~700 m), a Coluna do Meio-Dia, o Dente (~1,5 km) e a capital
# tombada de Thessimor no fundo (~2,3 km). Tudo por código. Coordenadas do Blender: z para cima, a câmera olha +y.
# Uso: python3 vista.py ../proj   (gera assets/glb/vista_*.glb e assets/vista.json)
import sys, os, math, json, random, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix, noise
import cenario as CE
from cenario import fbm, smooth, blur, grid, faces_grid, mesh_obj, export, paint_terrain, fluxo, builder_export, catenaria, lin
from malha import Builder, loft, place, mk, xform, tube
import rochas as RO

PROJ = sys.argv[1] if len(sys.argv) > 1 else '../proj'
GLB = os.path.join(PROJ, 'assets', 'glb')
T0 = time.time()

# ================================================================== layout autoral
# a parede da direita: pé da parede (no fundo da enseada) e crista descendo para a frente
TAN = math.tan(math.radians(66))
def x_pe(y):            # linha do pé da parede da direita (x), no fundo da enseada
    return 4.0 + 0.10 * y
def z_fundo(y):         # fundo da enseada: desce devagar e despenca para o vale sob a ponte
    return -96.0 - 0.06 * np.maximum(y - 20, 0) - 90.0 * smooth((y - 112) / 30.0)
def z_crista(y):        # crista da parede: nível do mirante até y=10, depois desce para a frente
    return 1.5 - 0.42 * np.maximum(y - 12, 0)

# zigue-zague: pernas que atravessam a face da parede (y ida e volta), descendo. (y, z) dos vértices.
ZZ = [(10.0, 0.0), (60.0, -10.0), (24.0, -20.0), (76.0, -31.0), (40.0, -41.0), (102.0, -52.0), (114.0, -54.0)]
PONTE_A = None   # cabeça da ponte (fim do caminho), calculada
AGULHA = (-4.0, 126.0)      # agulha de pedra onde a ponte chega
Z_PONTE = -54.0
MIRANTE_BORDA = 6.0
# a LÍNGUA do mirante: um balcão de pedra que avança sobre a enseada (os heróis ficam na ponta)
LINGUA = dict(x=-8.0, y0=4.0, y1=27.0, w=6.0)

def x_face(y, z):
    """x da face da parede da direita na altura z (a face sobe do pé com 56 graus)."""
    return x_pe(y) + (z - z_fundo(y)) / TAN

def zz_pontos(passo=1.0):
    """o caminho em 3D (x, y, z), com a curva das voltas (as voltas ficam num patamar)."""
    P = []
    for (y0, z0), (y1, z1) in zip(ZZ[:-1], ZZ[1:]):
        n = max(2, int(abs(y1 - y0) / passo))
        for i in range(n):
            t = i / n
            y = y0 + (y1 - y0) * t; z = z0 + (z1 - z0) * t
            P.append((float(x_face(y, z)) - 1.6, y, z))
    y, z = ZZ[-1]
    P.append((float(x_face(y, z)) - 1.6, y, z))
    return P

# ================================================================== terreno perto (mirante, enseada, parede e agulha)
def h_perto(X, Y):
    n1 = fbm(X * 0.04, Y * 0.04, 3, seed=61)
    n2 = fbm(X * 0.15, Y * 0.15, 2, seed=62)
    # mirante: platô em z=0 com leve abaulado; borda recortada que despenca para a enseada
    borda = MIRANTE_BORDA + 4.0 * n1 + 1.2 * n2 + 0.10 * np.maximum(-X - 10, 0)
    Z = 0.25 * fbm(X * 0.12, Y * 0.12, 3, seed=63) + 0.35 * n2 * 0.3
    t = Y - borda
    fundo = z_fundo(Y)
    Z = Z * (1 - smooth(t / 3.0)) + fundo * smooth(t / 3.0)
    # beira lascada: um degrau antes do penhasco
    Z -= 1.2 * smooth((t + 1.5) / 0.6) * (1 - smooth(t / 3.0))
    # a língua: avança sobre o vazio, cai 1 m até a ponta, borda recortada
    Lg = LINGUA
    cx = Lg['x'] + 0.12 * (Y - Lg['y0']) + 1.0 * n2
    wl = Lg['w'] * (1 - 0.55 * smooth((Y - Lg['y1'] + 8) / 8)) + 1.0 * n1
    dl = np.maximum(np.abs(X - cx) - wl, Y - Lg['y1'] - 1.5 * n2)
    kl = 1 - smooth((dl + 0.5) / 2.5)
    zl = 0.15 * fbm(X * 0.2, Y * 0.2, 2, seed=65) - 0.045 * np.maximum(Y - Lg['y0'], 0)
    Z = Z * (1 - kl) + zl * kl
    # a língua tem um ventre de rocha (não é uma folha): abaixo da borda ela engrossa para dentro
    kv = (1 - smooth((dl - 1.0) / 10.0)) * (dl > 0)
    Z = np.where(dl > 0, np.maximum(Z, zl - 2.0 - dl * 6.0), Z) * 1.0 + 0.0 * kv
    # parede da esquerda (moldura): sobe para x < -32
    Z += 30.0 * smooth((-X - 32 + 6 * n1) / 14.0) * (1 + 0.3 * n2)
    # a parede da direita: face de 56° do fundo até a crista, que desce para a frente
    xp = x_pe(Y) + 3.0 * n1
    zf = fundo + (X - xp) * TAN
    zc = z_crista(Y) + 2.0 * n2 + 5.0 * smooth((X - 40.0) / 20.0)
    zw = np.minimum(zf, zc)
    Z = np.where(X > xp - 2.0, np.maximum(Z, zw), Z)
    # junto ao mirante, a parede da direita se funde ao platô
    junto = smooth((13.0 - Y) / 3.0) * smooth((X - 10.0) / 4.0)
    Z = Z * (1 - junto) + np.maximum(Z, 0.4 + 0.1 * X * 0.0) * junto
    # a agulha de pedra onde a ponte chega: topo plano em Z_PONTE, flanco quase vertical
    r = np.hypot(X - AGULHA[0], (Y - AGULHA[1]) * 1.15)
    za = Z_PONTE - np.maximum(r - 6.5, 0) * 5.0 + 1.5 * n2
    Z = np.maximum(Z, np.where(r < 22, za, -1e9))
    # o caminho: patamar de 1,8 m talhado na face (corte para dentro, aterro para fora)
    return Z

def carvar_caminho(X, Y, Z, res):
    P = np.array(zz_pontos(0.5))
    from scipy.spatial import cKDTree
    tr = cKDTree(P[:, :2])
    pts = np.stack([X.ravel(), Y.ravel()], -1)
    d, i = tr.query(pts, distance_upper_bound=4.0)
    d = d.reshape(X.shape); i = np.minimum(i, len(P) - 1).reshape(X.shape)
    zc = P[i, 2]
    w = 1.0
    banco = smooth((w + 0.4 - d) / 0.5)
    Zn = Z * (1 - banco) + (zc - 0.05) * banco
    # mureta de pedra do lado de fora (aterro com lábio)
    lab = smooth((w + 1.0 - d) / 0.25) * (1 - smooth((w + 0.5 - d) / 0.25)) * (X < np.interp(Y, P[:, 1], P[:, 0]))
    Zn = np.where(d < 3.0, np.maximum(Zn, (zc + 0.25) * lab + Zn * (1 - lab)), Zn)
    caminho = smooth((w + 0.1 - d) / 0.4)
    return Zn, caminho, P

def trilha_mirante(X, Y):
    # trilha batida no mirante: vem de trás da câmera, passa pelo posto da guilda e entra no zigue-zague
    pts = [(-6.0, -40.0), (-3.0, -20.0), (-1.0, -8.0), (-7.0, 4.0), (-9.0, 16.0)]
    pts2 = [(-1.0, -8.0), (6.0, 2.0), (12.0, 6.0), (float(x_face(10.0, 0.0)) - 1.6, 10.0)]
    d = np.full(X.shape, 1e9)
    for (ax, ay), (bx, by) in list(zip(pts[:-1], pts[1:])) + list(zip(pts2[:-1], pts2[1:])):
        vx, vy = bx - ax, by - ay
        L2 = vx * vx + vy * vy
        t = np.clip(((X - ax) * vx + (Y - ay) * vy) / L2, 0, 1)
        d = np.minimum(d, np.hypot(X - ax - t * vx, Y - ay - t * vy))
    return d, pts

def build_perto():
    res = 0.7
    X, Y = grid(-115, 95, -40, 170, res)
    Z = h_perto(X, Y)
    Z, caminho, P = carvar_caminho(X, Y, Z, res)
    dtr, trpts = trilha_mirante(X, Y)
    plat = (Z > -3.0) & (Y < 30)
    Z -= 0.05 * smooth((0.9 - dtr) / 0.4) * plat
    C, ao, curv = paint_terrain(X, Y, Z, res)
    gy, gx = np.gradient(Z, res)
    slope = np.sqrt(gx ** 2 + gy ** 2)
    acc = fluxo(Z)
    rego = smooth((np.log(acc) - math.log(40)) / (math.log(1500) - math.log(40))) * smooth((1.2 - slope) / 0.6)
    k1 = max(1, int(round(1.5 / res)))
    conc = np.clip((blur(Z, k1) - Z) * 6.0, -1, 1)
    n = fbm(X * 0.3, Y * 0.3, 3, seed=64)
    flat = smooth((0.75 - slope) / 0.5)
    trilha = np.maximum(smooth((0.55 - dtr) / 0.3) * plat, caminho * 0.95)
    umido = np.clip(rego + smooth((Z + 92) / -4.0) * 0.6, 0, 1)
    # musgo: platô úmido e côncavo, pé da parede, fundo da enseada; nunca na trilha
    musgo = smooth((np.maximum(conc, 0) * 1.4 + n * 0.5 + umido * 0.5 + 0.25 * (Z < -80) + 0.12 * plat - 0.16) / 0.25) * flat * (1 - trilha)
    # ruína: o piso velho do balcão de Thessimor no mirante
    rui = smooth((3.5 - np.hypot((X + 8.0) * 1.0, (Y - 19.0) * 0.8)) / 2.0) * plat * 0.7
    lomba = smooth((-conc - 0.1) / 0.3) * (1 - umido)
    masks = dict(musgo=musgo, umido=umido, trilha=trilha, rego=rego, lomba=lomba, ruina=rui)
    Mk, UV1 = CE.mascaras(masks, X, Y, Z, res)
    V = np.stack([X, Y, Z], -1).reshape(-1, 3)
    F = faces_grid(*X.shape)
    ob = mesh_obj('vista_perto', V, F, Mk, np.stack([ao, curv], -1).reshape(-1, 2), UV1=UV1, mat='chao')
    export([ob], 'vista_perto')
    return dict(X=X, Y=Y, Z=Z, res=res, musgo=musgo, trilha=trilha, P=P, trpts=trpts, slope=slope, umido=umido)

# ================================================================== o vale (longe) e as paredes da caverna
DENTE = (260.0, 1450.0, -560.0)
CASCATA = (-470.0, 980.0)
PENDURA = (440.0, 470.0)
THESSIMOR = (-90.0, 2250.0, -620.0)
COLUNA = (370.0, 850.0)

def h_vale(X, Y):
    n = fbm(X * 0.006, Y * 0.006, 4, seed=71)
    n2 = fbm(X * 0.02, Y * 0.02, 2, seed=72)
    # o vale desce em degraus largos (terraços de fungo) até a capital tombada
    base = -160.0 - 0.26 * np.maximum(Y - 150, 0)
    deg = 14.0 * np.round(fbm(X * 0.004, Y * 0.004, 2, seed=73) * 3) * (Y > 300)
    Z = base + 22.0 * n + deg + 4 * n2
    # o rio: sai do lago da cascata e serpenteia até o centro
    rx = CASCATA[0] + (Y - CASCATA[1]) * 0.28 + 70 * np.sin((Y - 900) * 0.004)
    rio = smooth((40.0 - np.abs(X - rx)) / 25.0) * (Y > CASCATA[1] - 60)
    Z -= 14.0 * rio
    lago = smooth((110.0 - np.hypot(X - CASCATA[0] - 20, (Y - CASCATA[1]) * 1.3)) / 40.0)
    Z = Z * (1 - lago) + (-440.0) * lago
    # paredes da caverna: esquerda (com a cascata), direita (com a Pendura), fundo
    xl = -520.0 + 40 * n2
    Z = np.maximum(Z, -500 + (xl - X) * 3.2 + 50 * n)
    xr = 330.0 + 30 * n2 + 0.06 * (Y - 450)
    Z = np.maximum(Z, -500 + (X - xr) * 3.0 + 40 * n)
    Z = np.maximum(Z, -800 + (Y - 2800) * 3.6 + 50 * n)
    # o platô inclinado da capital: um bloco de rocha tombado (a cidade escorregou junto)
    dx, dy = X - THESSIMOR[0], Y - THESSIMOR[1]
    rr_ = np.hypot(dx / 260.0, dy / 170.0)
    tilt = THESSIMOR[2] + 0.30 * dx + 0.08 * dy
    borda = smooth((1.0 - rr_) / 0.12)
    Z = Z * (1 - borda) + (tilt - 3.0) * borda
    # junto da enseada: o vale encosta na queda do terraço
    Z = np.minimum(Z, 900.0)
    return Z

def build_vale():
    res = 9.0
    X, Y = grid(-900, 900, 120, 3200, res)
    Z = h_vale(X, Y)
    # não invadir o terreno de perto (o vale começa abaixo da enseada)
    perto = (np.abs(X) < 75) & (Y < 165)
    Z = np.where(perto, np.minimum(Z, -170.0), Z)
    C, ao, curv = paint_terrain(X, Y, Z, res)
    gy, gx = np.gradient(Z, res)
    slope = np.sqrt(gx ** 2 + gy ** 2)
    n = fbm(X * 0.01, Y * 0.01, 2, seed=74)
    rx = CASCATA[0] + (Y - CASCATA[1]) * 0.28 + 70 * np.sin((Y - 900) * 0.004)
    rio = smooth((32.0 - np.abs(X - rx)) / 14.0) * (Y > CASCATA[1] - 60)
    mus = smooth((0.6 - slope) / 0.35) * smooth(n + 0.45)
    masks = dict(musgo=mus, umido=rio, rego=np.zeros_like(Z), trilha=np.zeros_like(Z), ruina=np.zeros_like(Z), lomba=smooth(-n) * 0.4)
    Mk, UV1 = CE.mascaras(masks, X * 6, Y * 6, Z, res)
    V = np.stack([X, Y, Z], -1).reshape(-1, 3)
    F = faces_grid(*X.shape)
    ob = mesh_obj('vista_vale', V, F, Mk, np.stack([ao, curv], -1).reshape(-1, 2), UV1=UV1, mat='chao')
    export([ob], 'vista_vale')
    # o teto: casca escura com estalactites, aberta onde desce a Coluna do Meio-Dia
    res2 = 30.0
    X2, Y2 = grid(-1000, 1000, -200, 3200, res2)
    n3 = fbm(X2 * 0.004, Y2 * 0.004, 3, seed=75)
    Zt = 430.0 + 60 * n3 - 0.04 * np.maximum(Y2 - 1500, 0)
    st = fbm(X2 * 0.03, Y2 * 0.03, 2, seed=76)
    Zt -= 90.0 * smooth((st - 0.25) / 0.2)
    Zt += 300.0 * smooth((60.0 - np.hypot(X2 - COLUNA[0], Y2 - COLUNA[1])) / 30.0)
    V = np.stack([X2, Y2, Zt], -1).reshape(-1, 3)
    F = faces_grid(*X2.shape)[:, ::-1]
    C2 = np.zeros((len(V), 4)); C2[:, 3] = 0.0
    ao2 = np.full(X2.shape, 0.5); cv2 = np.zeros_like(X2)
    ob2 = mesh_obj('vista_teto', V, F, C2, np.stack([ao2, cv2], -1).reshape(-1, 2), UV1=np.zeros((len(V), 2)), mat='chao')
    export([ob2], 'vista_teto')
    return dict(X=X, Y=Y, Z=Z, res=res)

def hv(V, x, y):
    ix = int(round((x + 900) / V['res'])); iy = int(round((y - 120) / V['res']))
    ix = min(max(ix, 0), V['X'].shape[1] - 1); iy = min(max(iy, 0), V['X'].shape[0] - 1)
    return float(V['Z'][iy, ix])

def hp(Pd, x, y):
    ix = int(round((x + 115) / Pd['res'])); iy = int(round((y + 40) / Pd['res']))
    ix = min(max(ix, 0), Pd['X'].shape[1] - 1); iy = min(max(iy, 0), Pd['X'].shape[0] - 1)
    return float(Pd['Z'][iy, ix])

# ================================================================== peças novas
def ponte_corda(a, b, sag=2.6):
    """ponte de corda da guilda: tábuas sobre duas cordas-mestras em catenária, corrimãos, tirantes, estacas nas
    cabeças e três lanternas penduradas. Coordenadas locais: a em (0,0,0), b em (L,0,dz)."""
    B = Builder(91, ['root'], outline=0.0); B.wash = 'lavagem'
    rr = random.Random(91)
    a, b = Vector(a), Vector(b)
    L = (b - a).length
    N = int(L / 0.42)
    def cat(t):
        return a + (b - a) * t + Vector((0, 0, -sag * 4 * t * (1 - t)))
    d = (b - a).normalized()
    side = Vector((-d.y, d.x, 0)).normalized()
    for i in range(N + 1):
        t = i / N
        p = cat(t)
        if rr.random() < 0.06 and 0.1 < t < 0.9:
            continue          # tábua que caiu
        w = 0.62 + rr.uniform(-0.04, 0.04)
        q = Vector((0, 0, 1)).rotation_difference(d)
        bm = mk('cube', bevel=0.12, bseg=1)
        tw = rr.uniform(-0.08, 0.08)
        xform(bm, Matrix.Translation(p) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, 'Z') @ Matrix.Rotation(tw, 4, 'X') @ Matrix.Diagonal((0.17, w, 0.025, 1)))
        B.piece(bm, paint=rr.choice(['madeira', 'madeira_clara', 'madeira']), bone='root', hull=False, sub=False)
    for s in (-1, 1):
        base = [cat(i / 30) + side * s * 0.6 + Vector((0, 0, -0.02)) for i in range(31)]
        B.piece(tube(base, [0.035] * 31, seg_n=5), paint='corda', bone='root', hull=False)
        cor = [cat(i / 30) + side * s * 0.72 + Vector((0, 0, 1.05 - 0.4 * 4 * (i / 30) * (1 - i / 30))) for i in range(31)]
        B.piece(tube(cor, [0.03] * 31, seg_n=5), paint='corda', bone='root', hull=False)
        for i in range(1, 20):
            t = i / 20
            p0 = cat(t) + side * s * 0.6
            p1 = cat(t) + side * s * 0.72 + Vector((0, 0, 1.05 - 0.4 * 4 * t * (1 - t)))
            B.piece(tube([p0, p1], [0.012, 0.012], seg_n=4), paint='corda_esc', bone='root', hull=False)
        for t, p in ((0.0, a), (1.0, b)):
            B.piece(place(mk('cyl', seg=6), p + side * s * 0.75 + Vector((0, 0, 0.6)), (0.09, 0.09, 0.9)), paint='madeira', bone='root', hull=False, sub=False)
    # lanternas penduradas no corrimão (o halo vem do Godot)
    for t in (0.25, 0.5, 0.75):
        p = cat(t) + side * 0.72 + Vector((0, 0, 1.05 - 0.4 * 4 * t * (1 - t)))
        B.piece(tube([p, p + Vector((0, 0, -0.35))], [0.01, 0.01], seg_n=4), paint='ferro', bone='root', hull=False)
        B.piece(place(mk('cyl', seg=6), p + Vector((0, 0, -0.47)), (0.08, 0.08, 0.11)), paint='geodo', bone='root', mat='emis', hull=False, sub=False)
    return B

def casa(B, rr, o, frente, w, h, d, pendurada=True):
    """casa de tábua da Pendura: caixa, telhado de duas águas de ardósia, varanda, janelas (cor), cordas ao teto."""
    fx, fy = frente
    ang = math.atan2(fy, fx)
    R = Matrix.Translation(o) @ Matrix.Rotation(ang - math.pi / 2, 4, 'Z')
    def P(bm):
        return xform(bm, R)
    B.piece(P(place(mk('cube', bevel=0.05, bseg=1), (0, 0, h / 2), (w / 2, d / 2, h / 2))), paint=rr.choice(['madeira', 'lona_esc', 'madeira_clara']), bone='root', hull=False, sub=False)
    # telhado
    bm = bmesh.new()
    v = [bm.verts.new(c) for c in [(-w / 2 - 0.6, -d / 2 - 0.6, h), (w / 2 + 0.6, -d / 2 - 0.6, h), (w / 2 + 0.6, 0, h + w * 0.45),
                                   (-w / 2 - 0.6, 0, h + w * 0.45), (-w / 2 - 0.6, d / 2 + 0.6, h), (w / 2 + 0.6, d / 2 + 0.6, h)]]
    bm.faces.new([v[0], v[1], v[2], v[3]]); bm.faces.new([v[3], v[2], v[5], v[4]])
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.35)
    B.piece(P(bm), paint=rr.choice(['ardosia', 'ardosia_funda', 'terra']), bone='root', hull=False, sub=False)
    # varanda e esteios
    B.piece(P(place(mk('cube'), (0, -d / 2 - 1.0, 0.2), (w / 2, 1.0, 0.12))), paint='madeira', bone='root', hull=False, sub=False)
    for sx in (-1, 1):
        B.piece(P(tube([(sx * w * 0.45, -d / 2, 0.0), (sx * w * 0.45, d / 2 + 2.0, -h * 0.9)], [0.18, 0.14], seg_n=5)), paint='madeira', bone='root', hull=False)
    if pendurada:
        for sx in (-1, 1):
            B.piece(P(tube([(sx * w * 0.5, 0, h), (sx * w * 0.3, d * 0.5, h + 26.0)], [0.08, 0.08], seg_n=4)), paint='corda', bone='root', hull=False)

def pendura(V):
    """a Pendura de Baixo: ~30 casas presas à parede da direita em 4 cachos, passarelas e fios de lanterna."""
    B = Builder(93, ['root'], outline=0.0); B.wash = 'lavagem'
    rr = random.Random(93)
    janelas, fios = [], []
    cachos = [(PENDURA[0], PENDURA[1] - 90, -150.0, 9), (PENDURA[0], PENDURA[1] + 40, -110.0, 11),
              (PENDURA[0], PENDURA[1] + 170, -170.0, 7), (PENDURA[0], PENDURA[1] - 10, -215.0, 6)]
    for (cx, cy, cz, n) in cachos:
        prev = None
        for k in range(n):
            y = cy + rr.uniform(-55, 55); z = cz + rr.uniform(-28, 28)
            # encosta a casa na parede (procura o x da parede na altura z)
            x = cx + 300
            for _ in range(400):
                if hv(V, x - 6, y) < z:
                    break
                x -= 2.0
            w, h, d = rr.uniform(9, 14), rr.uniform(7, 11), rr.uniform(7, 10)
            o = Vector((x - d * 0.2, y, z))
            casa(B, rr, o, (-1.0, rr.uniform(-0.2, 0.2)), w, h, d)
            for j in range(rr.randint(1, 3)):
                janelas.append([round(o.x - d / 2 - 0.4, 1), round(o.y + rr.uniform(-w * 0.3, w * 0.3), 1), round(o.z + h * rr.uniform(0.35, 0.6), 1), round(rr.uniform(0.8, 1.2), 2)])
            if prev is not None and (prev - o).length < 60:
                pts = [prev + (o - prev) * (i / 12) + Vector((-1.5, 0, -3.0 * 4 * (i / 12) * (1 - i / 12))) for i in range(13)]
                B.piece(tube(pts, [0.25] * 13, seg_n=4), paint='madeira', bone='root', hull=False)
                fios.append([[p.x - 1.0, p.y, p.z + 1.5] for p in pts[1:-1:2]])
            prev = o
    return B, janelas, fios

def thessimor():
    """a capital tombada: muralha, torres, cúpulas e a nave da catedral sobre um bloco inclinado (18°)."""
    B = Builder(94, ['root'], outline=0.0); B.wash = 'azul_negro'
    rr = random.Random(94)
    jan = []
    pecas = []
    def tor(x, y, r, h, telhado='cone'):
        B.piece(place(loft([(0, r, r, 0, 2.0), (h * 0.9, r * 0.92, r * 0.92, 0, 2.0), (h, r * 1.15, r * 1.15, 0, 2.0)], seg_n=8), (x, y, 0)), paint=rr.choice(['#5E5A54', '#55524E', '#66615A']), bone='root', hull=False, sub=False)
        if telhado == 'cone':
            B.piece(place(loft([(0, r * 1.2, r * 1.2, 0, 2.0), (r * 2.6, 0.0, 0.0, 0, 2.0)], seg_n=8), (x, y, h)), paint='#3A3E48', bone='root', hull=False, sub=False)
        elif telhado == 'cupula':
            B.piece(place(mk('sphere', u=10, v=6), (x, y, h), (r * 1.1, r * 1.1, r * 1.0)), paint='#5A5040', bone='root', hull=False, sub=False)
        elif telhado == 'quebrada':
            B.piece(place(loft([(0, r * 1.15, r * 1.15, 0, 2.0), (r * 0.8, r * 0.7, r * 0.5, 0, 2.0)], seg_n=8), (x, y, h)), paint='#55524E', bone='root', hull=False, sub=False)
        for k in range(rr.randint(1, 4)):
            jan.append((x - r * 1.02, y + rr.uniform(-r * 0.5, r * 0.5), rr.uniform(0.3, 0.85) * h))
    # muralha (anel quebrado)
    for k in range(28):
        a0 = k / 28 * 2 * math.pi; a1 = (k + 1) / 28 * 2 * math.pi
        if k in (5, 6, 17, 22):
            continue
        p0 = Vector((math.cos(a0) * 200, math.sin(a0) * 120, 0)); p1 = Vector((math.cos(a1) * 200, math.sin(a1) * 120, 0))
        hgt = rr.uniform(18, 30) * (0.4 if k in (4, 7, 16) else 1.0)
        c = (p0 + p1) / 2; dd = p1 - p0
        bm = mk('cube'); xform(bm, Matrix.Translation(c + Vector((0, 0, hgt / 2))) @ Matrix.Rotation(math.atan2(dd.y, dd.x), 4, 'Z') @ Matrix.Diagonal((dd.length / 2 + 2, 4, hgt / 2, 1)))
        B.piece(bm, paint='#4E4C4A', bone='root', hull=False, sub=False)
        if k % 3 == 0:
            tor(p0.x, p0.y, 9, hgt + 14, 'cone' if k % 2 else 'quebrada')
    # casario em quadras
    for i in range(120):
        x = rr.uniform(-170, 170); y = rr.uniform(-95, 95)
        if (x / 190) ** 2 + (y / 110) ** 2 > 1: continue
        w, d, h = rr.uniform(10, 22), rr.uniform(10, 20), rr.uniform(10, 34)
        a = rr.choice([0, 0.05, -0.05, 1.57])
        bm = mk('cube'); xform(bm, Matrix.Translation((x, y, h / 2)) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Diagonal((w / 2, d / 2, h / 2, 1)))
        B.piece(bm, paint=rr.choice(['#5A5650', '#4E4A46', '#625C54']), bone='root', hull=False, sub=False)
        bm = bmesh.new()
        v = [bm.verts.new(c) for c in [(-w / 2, -d / 2, h), (w / 2, -d / 2, h), (w / 2, 0, h + w * 0.35), (-w / 2, 0, h + w * 0.35), (-w / 2, d / 2, h), (w / 2, d / 2, h)]]
        bm.faces.new([v[0], v[1], v[2], v[3]]); bm.faces.new([v[3], v[2], v[5], v[4]])
        bm.faces.new([v[0], v[3], v[4]]); bm.faces.new([v[1], v[5], v[2]])
        xform(bm, Matrix.Translation((x, y, 0)) @ Matrix.Rotation(a, 4, 'Z'))
        B.piece(bm, paint=rr.choice(['#3A3E48', '#463A34', '#3A3E48']), bone='root', hull=False, sub=False)
        if rr.random() < 0.25:
            jan.append((x - w / 2 - 0.5, y, h * 0.6))
    # a catedral do Sino (nave longa, cúpula grande) e a torre do Sino partida
    bm = mk('cube'); place(bm, (10, 0, 25), (60, 18, 25)); B.piece(bm, paint='#66615A', bone='root', hull=False, sub=False)
    tor(-55, 0, 22, 70, 'cupula')
    tor(75, 0, 12, 120, 'quebrada')
    tor(40, -60, 9, 90, 'cone'); tor(-110, 50, 10, 80, 'cone'); tor(120, 55, 8, 70, 'cone'); tor(-20, -75, 7, 65, 'quebrada')
    tor(-140, -40, 8, 60, 'cupula')
    return B, jan

def capital_xform():
    # inclinação do bloco: 17° para a direita (rola em y) e 5° para a frente
    return Matrix.Translation(THESSIMOR) @ Matrix.Rotation(math.radians(-16.7), 4, 'Y') @ Matrix.Rotation(math.radians(4.5), 4, 'X') @ Matrix.Rotation(math.radians(-8), 4, 'Z')

def balaustrada():
    """o balcão velho de Thessimor no mirante: balaústres em fila (alguns caídos), corrimão partido, dois pedestais."""
    B = Builder(95, ['root'], outline=0.0); B.wash = 'azul_negro'
    rr = random.Random(95)
    for i in range(22):
        if i in (6, 7, 13, 17, 18, 19): continue
        x = i * 0.55
        prof = [(0, 0.12, 0.12, 0, 2.0), (0.08, 0.12, 0.12, 0, 2.0), (0.12, 0.07, 0.07, 0, 2.0), (0.35, 0.11, 0.11, 0, 2.0), (0.55, 0.06, 0.06, 0, 2.0), (0.68, 0.09, 0.09, 0, 2.0), (0.75, 0.09, 0.09, 0, 2.0)]
        bm = loft(prof, seg_n=8)
        if rr.random() < 0.15:
            xform(bm, Matrix.Rotation(rr.uniform(0.6, 1.4), 4, 'X'))
        B.piece(place(bm, (x, 0, 0)), paint=rr.choice(['#8A8880', '#7E7A72']), bone='root', hull=False, sub=False)
    for (x0, x1) in ((-0.2, 3.1), (4.2, 6.9), (7.6, 9.0)):
        B.piece(place(mk('cube', bevel=0.3, bseg=1), ((x0 + x1) / 2, 0, 0.8), ((x1 - x0) / 2, 0.16, 0.06)), paint='#8E8A82', bone='root', hull=False, sub=False)
    for x in (-0.6, 12.2):
        B.piece(place(mk('cube', bevel=0.1, bseg=1), (x, 0, 0.55), (0.28, 0.28, 0.6)), paint='#7E7A72', bone='root', hull=False, sub=False)
    # base contínua (o parapeito assenta nela)
    B.piece(place(mk('cube', bevel=0.2, bseg=1), (5.8, 0, -0.05), (6.7, 0.24, 0.1)), paint='#6E6A64', bone='root', hull=False, sub=False)
    return B

def corda_mestra():
    """a corda-mestra da guilda: desce do rasgo do teto até o guincho do mirante (é por ela que a Guilda chega)."""
    B = Builder(96, ['root'], outline=0.0); B.wash = 'lavagem'
    pts = [(0.0, 0.0, 0.0 + k * 6.0) for k in range(60)]
    pts = [(math.sin(k * 0.05) * 0.4, 0.0, z) for k, (_, _, z) in enumerate(pts)]
    B.piece(tube(pts, [0.06] * len(pts), seg_n=5), paint='corda', bone='root', hull=False)
    return B

# ================================================================== instâncias
def instancias(Pd, V):
    rr = random.Random(66)
    d = {}
    X, Y, Z = Pd['X'], Pd['Y'], Pd['Z']
    P = Pd['P']
    def na_trilha(x, y, m=1.4):
        dt, _ = trilha_mirante(np.array([[x]]), np.array([[y]]))
        dz = np.min(np.hypot(P[:, 0] - x, P[:, 1] - y))
        return float(dt[0, 0]) < m or dz < m + 0.6
    # rochas (5 formas): moldura da esquerda, pé e face da parede da direita, beira do mirante, flanco da agulha
    roc = {f: [] for f in ['bloco', 'laje', 'pilar', 'penhasco', 'agulha']}
    def rocha(f, x, y, z, s, yaw=None, tilt=0.0):
        a2 = rr.uniform(0, 6.28)
        roc[f].append([round(x, 2), round(y, 2), round(z, 2), round(rr.uniform(0, 6.28) if yaw is None else yaw, 3), round(s, 2), 0,
                       round(math.cos(a2), 3), round(math.sin(a2), 3), round(tilt, 3)])
    # beira do mirante: blocos lascados na borda (sem tampar a vista dos heróis)
    for i in range(26):
        x = rr.uniform(-30, 10);
        yb = MIRANTE_BORDA + 4.0 * float(fbm(np.array([[x * 0.04]]), np.array([[MIRANTE_BORDA * 0.04]]), 3, seed=61)[0, 0])
        y = yb + rr.uniform(-1.5, 1.0)
        if -18 < x < 3: continue
        if na_trilha(x, y): continue
        rocha(rr.choice(['bloco', 'bloco', 'laje']), x, y, hp(Pd, x, y), rr.uniform(0.7, 2.2))
    # moldura da esquerda: penhascos grandes empilhados
    for i in range(30):
        y = rr.uniform(-30, 140); x = -33 - rr.uniform(0, 20) - 0.05 * y
        z = hp(Pd, x, y)
        rocha(rr.choice(['penhasco', 'penhasco', 'pilar']), x, y, z - 2, rr.uniform(5, 11))
    # face da parede da direita: penhascos encaixados entre as pernas do caminho (os estratos do paredão)
    for i in range(55):
        y = rr.uniform(14, 130)
        z = rr.uniform(float(z_fundo(y)), float(z_crista(y)) - 2)
        sc = rr.uniform(3.0, 7.0)
        x = float(x_face(y, z)) + 0.5 * sc
        if na_trilha(x - 0.5 * sc - 1.0, y, 2.4): continue
        rocha(rr.choice(['penhasco', 'penhasco', 'bloco']), x, y, z - 0.6 * sc, sc, yaw=rr.uniform(-0.4, 0.4) + 1.57)
    # crista da parede da direita
    for i in range(14):
        y = rr.uniform(15, 150); x = float(x_face(y, float(z_crista(y)))) + rr.uniform(2, 18)
        sc = rr.uniform(4, 9)
        rocha(rr.choice(['penhasco', 'bloco', 'penhasco']), x, y, hp(Pd, x, y) - 0.35 * sc, sc)
    # fundo da enseada: blocos caídos
    for i in range(36):
        x = rr.uniform(-25, 15); y = rr.uniform(25, 140)
        z = hp(Pd, x, y)
        if z > -80: continue
        rocha(rr.choice(['bloco', 'penhasco', 'laje']), x, y, z, rr.uniform(2.5, 8))
    # agulha da ponte: estratos grandes no flanco
    for i in range(14):
        a = rr.uniform(0, 6.28); r = rr.uniform(6.0, 9.0)
        x = AGULHA[0] + math.cos(a) * r; y = AGULHA[1] + math.sin(a) * r
        sc = rr.uniform(4, 7)
        rocha(rr.choice(['pilar', 'penhasco']), x, y, hp(Pd, x, y) - 0.4 * sc, sc)
    # vale: agulhas e penhascos que marcam a profundidade (silhuetas na névoa)
    for i in range(38):
        x = rr.uniform(-480, 420); y = rr.uniform(200, 2400)
        if abs(x - DENTE[0]) < 90 and abs(y - DENTE[1]) < 90: continue
        f = rr.choice(['agulha', 'agulha', 'pilar', 'penhasco'])
        if 0 < x < 200 and y < 700: continue          # corredor livre entre a ponte e a Coluna
        sc = rr.uniform(14, 40)
        rocha(f, x, y, hv(V, x, y) - 0.3 * sc, sc)
    # estalactites penduradas no teto (moldura de cima), de cabeça para baixo
    est = []
    for (x, y, z, s_) in [(-230, 330, 260, 55), (-320, 620, 330, 70), (300, 420, 300, 60), (420, 900, 360, 66), (-140, 200, 230, 40)]:
        est.append([x, y, z, round(rr.uniform(0, 6.28), 2), s_, 0, 1.0, 0.0, 3.1416])
    d['rochas'] = roc
    d['estalactites'] = est
    # fungos: colônias no mirante (perto da parede da esquerda e na ruína) e na enseada; floresta gigante no vale
    peq = []
    def col(cx, cy, n_med, n_peq, big):
        def f(x, y, s, k):
            if na_trilha(x, y, 1.0 + 0.2 * s): return
            z = hp(Pd, x, y)
            if z < -3 and cy < 20: return
            peq.append([round(x, 2), round(y, 2), round(z, 2), round(rr.uniform(0, 6.28), 2), round(s, 2), k, 0.0, 0.0, 0.0])
        f(cx, cy, big, rr.randint(0, 1))
        for m in range(n_med):
            a = rr.uniform(0, 6.28); r = rr.uniform(1.0, 2.6)
            f(cx + math.cos(a) * r, cy + math.sin(a) * r, rr.uniform(0.9, 1.7), rr.choice([0, 0, 1, 2]))
        for m in range(n_peq):
            a = rr.uniform(0, 6.28); r = rr.uniform(0.5, 3.2)
            f(cx + math.cos(a) * r, cy + math.sin(a) * r, rr.uniform(0.18, 0.5), rr.choice([0, 0, 1, 2]))
    for (cx, cy, nm, npq, big) in [(-24, -6, 4, 14, 3.6), (-17, 4, 3, 10, 2.6), (-28, 8, 3, 8, 3.0), (-12, -16, 2, 10, 2.2), (12, -12, 3, 12, 3.2), (16, 2, 2, 8, 2.4),
                                   (-13.5, 12.0, 3, 12, 2.4), (-1.5, 9.0, 2, 10, 1.8), (-6.0, 2.0, 2, 9, 1.5)]:
        col(cx, cy, nm, npq, big)
    for (cx, cy) in [(-12, 60), (2, 90), (-18, 105), (8, 130), (-4, 45)]:
        for m in range(7):
            x = cx + rr.uniform(-8, 8); y = cy + rr.uniform(-8, 8)
            peq.append([round(x, 2), round(y, 2), round(hp(Pd, x, y), 2), round(rr.uniform(0, 6.28), 2), round(rr.uniform(2.0, 6.0), 2), rr.randint(0, 2), 0.0, 0.0, 0.0])
    d['fungo_peq'] = peq
    gig = []
    centros = [(rr.uniform(-450, 400), rr.uniform(260, 2100)) for _ in range(30)] + [(-380, 1100), (-300, 1300), (-200, 1600), (100, 600), (180, 900), (-60, 400)]
    for i in range(260):
        cx, cy = centros[i % len(centros)]
        x = cx + rr.gauss(0, 30); y = cy + rr.gauss(0, 30)
        if abs(x - DENTE[0]) < 80 and abs(y - DENTE[1]) < 80: continue
        if abs(x) < 80 and y < 220: continue
        z = hv(V, x, y)
        if z > -100: continue
        gig.append([round(x, 1), round(y, 1), round(z, 1), round(rr.uniform(0, 6.28), 2), round(rr.uniform(14, 34), 1), rr.choice([0, 0, 1, 2])])
    d['fungo_gig'] = gig
    # musgo e grama no mirante
    mus, gra = [], []
    for i in range(9000):
        x = rr.uniform(-34, 22); y = rr.uniform(-34, 14)
        z = hp(Pd, x, y)
        if z < -2.0: continue
        ix = int(round((x + 115) / Pd['res'])); iy = int(round((y + 40) / Pd['res']))
        m = float(Pd['musgo'][iy, ix]); tr = float(Pd['trilha'][iy, ix])
        g = [round(x, 2), round(y, 2), round(z, 3), round(rr.uniform(0, 6.28), 2), round(rr.uniform(0.8, 1.8), 2)]
        if rr.random() < m * 0.6:
            mus.append(g)
        elif tr < 0.2 and rr.random() < 0.18:
            gra.append(g)
    d['musgo'] = mus; d['grama'] = gra
    # postes da guilda: no mirante, nas voltas e no meio das pernas do zigue-zague, e na cabeça da ponte
    postes = [[-4.5, -3.0, hp(Pd, -4.5, -3.0), 0.4], [-11.6, 17.0, hp(Pd, -11.6, 17.0), 2.6], [12.0, 8.5, hp(Pd, 12.0, 8.5), 2.6]]
    for k, (y, z) in enumerate(ZZ):
        x = float(x_face(y, z)) - 2.4
        postes.append([round(x, 2), y, z, 1.57 if k % 2 else -1.57])
    for (y0, z0), (y1, z1) in zip(ZZ[:-2], ZZ[1:-1]):
        y = (y0 + y1) / 2; z = (z0 + z1) / 2
        postes.append([round(float(x_face(y, z)) - 2.5, 2), y, z, 3.14])
    d['postes'] = postes
    # a rede de lanternas para longe: da agulha desce ao vale e segue até o Dente (pontos a cada ~35 m)
    rede = []
    caminho = [(AGULHA[0], AGULHA[1] + 4, Z_PONTE), (AGULHA[0] - 10, AGULHA[1] + 40, -140.0), (10, 300, hv(V, 10, 300) + 14),
               (60, 520, hv(V, 60, 520) + 14), (40, 760, hv(V, 40, 760) + 14), (120, 1000, hv(V, 120, 1000) + 14), (190, 1250, hv(V, 190, 1250) + 14),
               (DENTE[0] - 40, DENTE[1] - 40, DENTE[2] + 30)]
    for (a, b) in zip(caminho[:-1], caminho[1:]):
        a = np.array(a); b = np.array(b)
        L = np.linalg.norm(b - a)
        n = max(2, int(L / 32))
        for i in range(n):
            p = a + (b - a) * (i / n)
            if i > 0 and abs(b[2] - a[2]) < 60:
                p[2] = hv(V, p[0], p[1]) + 14.0
            rede.append([round(float(p[0]), 1), round(float(p[1]), 1), round(float(p[2]), 1)])
    d['rede'] = rede
    # fios de lanterna em catenária entre a agulha e o fundo da enseada, e no Dente
    fios = []
    fios += catenaria((AGULHA[0] + 2, AGULHA[1] - 4, Z_PONTE + 2), (-20.0, 70.0, hp(Pd, -20, 70) + 6), 6.0, 12)
    fios += catenaria((AGULHA[0] - 3, AGULHA[1] + 6, Z_PONTE + 2), (AGULHA[0] - 10, AGULHA[1] + 40, -138.0), 3.0, 8)
    d['fios'] = fios
    return d

def main():
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    Pd = build_perto()
    print('perto', round(time.time() - t0, 1), flush=True)
    V = build_vale()
    print('vale', round(time.time() - t0, 1), flush=True)
    # rochas da vista (5 formas, tom de ardósia neutra)
    for i, f in enumerate(['bloco', 'laje', 'pilar', 'penhasco', 'agulha']):
        RO.exportar_rocha(800 + i, f, 'vrocha_' + f, GLB, tom=['#5A5E62', '#62605C', '#585C62', '#5C5E60', '#56595E'][i])
    # ponte de corda
    P = Pd['P']
    a = Vector((float(P[-1][0]) - 0.5, float(P[-1][1]) + 1.0, Z_PONTE + 0.15))
    b = Vector((AGULHA[0] + 5.0, AGULHA[1] - 1.0, Z_PONTE + 0.15))
    builder_export(ponte_corda(Vector((0, 0, 0)), b - a), 'vista_ponte', ao_dist=0.3)
    ponte = [round(a.x, 2), round(a.y, 2), round(a.z, 2)]
    builder_export(balaustrada(), 'vista_balaustrada', ao_dist=0.3)
    # Pendura de Baixo
    B, janelas, fios_p = pendura(V)
    builder_export(B, 'vista_pendura', ao_dist=3.0, curv_scale=0.3)
    # Thessimor (malha local; a inclinação vai como transformação do nó no Godot)
    B, jt = thessimor()
    builder_export(B, 'vista_thessimor', ao_dist=12.0, curv_scale=1.0)
    M = capital_xform()
    jt_w = [[round(c, 1) for c in (M @ Vector(j))] + [1.0] for j in jt]
    builder_export(corda_mestra(), 'vista_corda', ao_dist=0.1)
    print('pecas', round(time.time() - t0, 1), flush=True)
    d = instancias(Pd, V)
    d['ponte'] = ponte
    d['janelas'] = janelas
    d['janelas_capital'] = jt_w
    d['fios_pendura'] = [p for f in fios_p for p in f]
    d['caminho'] = [[round(float(c), 2) for c in p] for p in P[::4]]
    d['dente'] = list(DENTE); d['cascata'] = list(CASCATA); d['pendura'] = list(PENDURA); d['thessimor'] = list(THESSIMOR); d['coluna'] = list(COLUNA)
    d['capital_xf'] = [[round(M[i][j], 5) for j in range(4)] for i in range(3)]
    d['agulha'] = [AGULHA[0], AGULHA[1], Z_PONTE]
    xs = np.arange(-40, 30.01, 0.5); ys = np.arange(-40, 40.01, 0.5)
    XX, YY = np.meshgrid(xs, ys)
    ZZ_ = np.array([[hp(Pd, x, y) for x in xs] for y in ys])
    d['altura'] = dict(x0=-40, y0=-40, res=0.5, nx=len(xs), ny=len(ys), z=[round(float(v), 3) for v in ZZ_.ravel()])
    json.dump(d, open(os.path.join(PROJ, 'assets', 'vista.json'), 'w'))
    print('vista.json', {k: len(v) for k, v in d.items() if isinstance(v, list)}, round(time.time() - t0, 1), 's')

if __name__ == '__main__':
    main()
