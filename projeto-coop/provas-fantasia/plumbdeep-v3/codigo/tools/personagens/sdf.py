# Modelagem por campo de distância (SDF) em numpy: o corpo inteiro do personagem (tronco, pescoço, cabeça, braços,
# mãos com polegar, pernas, botas) é UMA superfície contínua, com junções arredondadas (união suave), extraída por
# marching cubes. Cada primitiva tem rótulo de grupo (para os pesos) e material (para a textura pintada).
# Eixos do Blender: frente = -Y, cima = +Z, esquerda do boneco = +X.
import numpy as np, math

F = np.float32

def rot(rx=0.0, ry=0.0, rz=0.0):
    """matriz de rotação XYZ em graus (Blender Euler XYZ)."""
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    Rx = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    Ry = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    Rz = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return (Rz @ Ry @ Rx).astype(F)

def align(d):
    """rotação que leva +Z na direção d."""
    d = np.asarray(d, F); d = d / np.linalg.norm(d)
    z = np.array([0, 0, 1], F)
    v = np.cross(z, d); c = float(np.dot(z, d))
    if np.linalg.norm(v) < 1e-6:
        return np.eye(3, dtype=F) if c > 0 else np.diag([1, -1, -1]).astype(F)
    vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]], F)
    return (np.eye(3) + vx + vx @ vx * (1 / (1 + c))).astype(F)

# ------------------------------------------------------------------ primitivas (P: (N,3))
def d_sphere(P, c, r):
    return np.linalg.norm(P - np.asarray(c, F), axis=1) - r

def d_ellipsoid(P, c, r, R=None):
    q = P - np.asarray(c, F)
    if R is not None:
        q = q @ R          # R: colunas = eixos locais
    r = np.asarray(r, F)
    k0 = np.linalg.norm(q / r, axis=1)
    k1 = np.linalg.norm(q / (r * r), axis=1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)

def d_roundcone(P, a, b, ra, rb):
    """cápsula cônica (iq): segmento a-b com raios ra e rb."""
    a = np.asarray(a, F); b = np.asarray(b, F)
    ba = b - a
    l2 = float(ba @ ba); rr = ra - rb; a2 = l2 - rr * rr; il2 = 1.0 / l2
    pa = P - a
    y = pa @ ba
    z = y - l2
    xv = pa * l2 - np.outer(y, ba)
    x2 = np.einsum('ij,ij->i', xv, xv)
    y2 = y * y * l2
    z2 = z * z * l2
    k = np.sign(rr) * rr * rr * x2
    out = (np.sqrt(x2 * a2 * il2) + y * rr) * il2 - ra
    m1 = np.sign(z) * a2 * z2 > k
    m2 = np.sign(y) * a2 * y2 < k
    out = np.where(m1, np.sqrt(x2 + z2) * il2 - rb, out)
    out = np.where(m2, np.sqrt(x2 + y2) * il2 - ra, out)
    return out

def d_box(P, c, h, R=None, r=0.0):
    q = P - np.asarray(c, F)
    if R is not None:
        q = q @ R
    q = np.abs(q) - (np.asarray(h, F) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(np.max(q, axis=1), 0) - r

def d_torus(P, c, R0, r, Rm=None):
    q = P - np.asarray(c, F)
    if Rm is not None:
        q = q @ Rm
    qx = np.sqrt(q[:, 0] ** 2 + q[:, 1] ** 2) - R0
    return np.sqrt(qx * qx + q[:, 2] ** 2) - r

def d_supere(P, c, r, n=3.0, R=None):
    """superelipsoide (cabeças e torsos 'quadrados arredondados'): |x/a|^n + |y/b|^n + |z/c|^n = 1 (distância aprox.)."""
    q = P - np.asarray(c, F)
    if R is not None:
        q = q @ R
    r = np.asarray(r, F)
    s = (np.abs(q / r) ** n).sum(axis=1) ** (1.0 / n)
    return (s - 1.0) * float(np.min(r)) * 0.95

def d_cyl(P, a, b, r, rr=0.0):
    a = np.asarray(a, F); b = np.asarray(b, F)
    ba = b - a; L = float(np.linalg.norm(ba)); u = ba / L
    pa = P - a
    y = pa @ u - L * 0.5
    x = np.linalg.norm(pa - np.outer(pa @ u, u), axis=1)
    dx = np.abs(x) - (r - rr); dy = np.abs(y) - (L * 0.5 - rr)
    return np.minimum(np.maximum(dx, dy), 0) + np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dy, 0) ** 2) - rr

def d_plane(P, n, o):
    n = np.asarray(n, F); n = n / np.linalg.norm(n)
    return (P - np.asarray(o, F)) @ n

# ------------------------------------------------------------------ operações
def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)

def smax(a, b, k):
    return -smin(-a, -b, k)

class Prim:
    """primitiva com rótulo de grupo (pesos), material (textura) e modo (união, subtração, interseção com a anterior)."""
    def __init__(self, fn, grupo, mat, k=0.02, modo='u', nome=''):
        self.fn = fn; self.grupo = grupo; self.mat = mat; self.k = k; self.modo = modo; self.nome = nome

def campo(prims, P, devolve_todas=False):
    d = np.full(len(P), 1e3, F)
    todas = []
    for p in prims:
        di = p.fn(P).astype(F)
        if p.modo == 'u':
            d = smin(d, di, p.k)
        elif p.modo == 's':
            d = smax(d, -di, p.k)
        if devolve_todas:
            todas.append(di)
    return (d, todas) if devolve_todas else d

def malha(prims, lo, hi, h=0.0035, grossa=4):
    """marching cubes do campo na caixa [lo, hi] com passo h. Avalia primeiro numa grade grossa e só refina a faixa
    perto da superfície (o resto vem interpolado: o sinal basta longe dela). Devolve (verts, faces)."""
    from skimage import measure
    from scipy import ndimage
    lo = np.asarray(lo, F); hi = np.asarray(hi, F)
    n = np.ceil((hi - lo) / h).astype(int) + 1
    hc = h * grossa
    nc = np.ceil((hi - lo) / hc).astype(int) + 2
    xc = [lo[i] + np.arange(nc[i], dtype=F) * hc for i in range(3)]
    G = np.stack(np.meshgrid(*xc, indexing='ij'), -1).reshape(-1, 3)
    vc = campo(prims, G).reshape(nc)
    # interpola para a grade fina
    xs = [lo[i] + np.arange(n[i], dtype=F) * h for i in range(3)]
    coords = np.meshgrid(*[(xs[i] - lo[i]) / hc for i in range(3)], indexing='ij')
    vol = ndimage.map_coordinates(vc, [c.ravel() for c in coords], order=1, mode='nearest').reshape(n).astype(F)
    banda = np.abs(vol) < hc * 1.9
    idx = np.nonzero(banda.ravel())[0]
    P = np.stack([coords[i].ravel()[idx] * hc + lo[i] for i in range(3)], 1).astype(F)
    out = np.empty(len(idx), F)
    for i0 in range(0, len(idx), 1500000):
        out[i0:i0 + 1500000] = campo(prims, P[i0:i0 + 1500000])
    vf = vol.ravel(); vf[idx] = out; vol = vf.reshape(n)
    v, f, nn, _ = measure.marching_cubes(vol, level=0.0, spacing=(h, h, h))
    v = v + lo
    return v.astype(F), f

# ------------------------------------------------------------------ ruído (pintura e detalhes)
def _hash3(ix, iy, iz, seed=0):
    h = (ix * 374761393 + iy * 668265263 + iz * 2147483647 + seed * 144665) & 0xFFFFFFFF
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    h = h ^ (h >> 16)
    return (h & 0xFFFF).astype(F) / 65535.0

def vnoise3(P, f=1.0, seed=0):
    q = P * f
    i = np.floor(q).astype(np.int64); t = (q - i).astype(F)
    t = t * t * (3 - 2 * t)
    out = np.zeros(len(P), F)
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[:, 0] if dx else 1 - t[:, 0]) * (t[:, 1] if dy else 1 - t[:, 1]) * (t[:, 2] if dz else 1 - t[:, 2])
                out += w * _hash3(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return out

def fbm3(P, f=1.0, oct=4, seed=0, g=0.5):
    s = np.zeros(len(P), F); a = 1.0; tot = 0.0
    for o in range(oct):
        s += a * vnoise3(P, f * (2.03 ** o), seed + o * 17)
        tot += a; a *= g
    return s / tot

def celulas(P, f=1.0, seed=0):
    """distância F1 e F2-F1 de Worley (grão de couro, escamas, manchas)."""
    q = P * f
    i = np.floor(q).astype(np.int64)
    d1 = np.full(len(P), 9.0, F); d2 = np.full(len(P), 9.0, F)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i + np.array([dx, dy, dz])
                o = np.stack([_hash3(c[:, 0], c[:, 1], c[:, 2], seed + k) for k in (1, 2, 3)], 1)
                d = np.linalg.norm(c + o - q, axis=1).astype(F)
                d2 = np.where(d < d1, d1, np.minimum(d2, d))
                d1 = np.minimum(d1, d)
    return d1, d2 - d1

# ------------------------------------------------------------------ r1: cera talhada (planos)
def fib_normais(n, seed=0, jitter=0.0):
    """n direções quase uniformes na esfera (Fibonacci), com tremor opcional (planos irregulares, à mão)."""
    i = np.arange(n, dtype=np.float64) + 0.5
    phi = np.arccos(1 - 2 * i / n); th = math.pi * (1 + 5 ** 0.5) * i
    N = np.stack([np.cos(th) * np.sin(phi), np.sin(th) * np.sin(phi), np.cos(phi)], 1)
    if jitter:
        rng = np.random.default_rng(seed)
        N = N + rng.normal(size=N.shape) * jitter
        N /= np.linalg.norm(N, axis=1, keepdims=True)
    return N.astype(F)

def d_facetas(P, c, r, R=None, normais=None, n=28, seed=0, jitter=0.2, k=0.003, escala=1.0):
    """poliedro convexo circunscrito ao elipsoide (c, r): cada plano tangente ao elipsoide na direção da sua normal.
    k = raio de arredondamento das quinas (max suave). Dá o 'rosto de cera talhada': planos com quinas macias."""
    q = P - np.asarray(c, F)
    if R is not None:
        q = q @ R
    if normais is not None:
        N = np.asarray(normais, F)
    else:
        # simétrico em X (rosto de frente igual dos dois lados): metade sorteada + espelho
        N = fib_normais(n, seed, jitter)
        Nm = N.copy(); Nm[:, 0] *= -1
        N = np.concatenate([N, Nm], 0)
    N = N / np.linalg.norm(N, axis=1, keepdims=True)
    r = np.asarray(r, F) * escala
    h = np.sqrt(((N * r[None, :]) ** 2).sum(1))
    v = q @ N.T - h[None, :]
    m = v.max(1)
    if k <= 0:
        return m
    return m + k * np.log(np.exp((v - m[:, None]) / k).sum(1))
