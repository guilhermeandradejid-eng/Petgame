# Rodada 2 (cenário): texturas de detalhe do cenário, pintadas por código (numpy), TODAS repetíveis sem emenda
# (ruído espectral periódico e Voronoi com distância embrulhada). Cada material sai em dois arquivos:
#   cen_<nome>.png   RGBA: R = variação de valor do albedo (0,5 = neutro), G = cavidade (1 = aberto, 0 = vão fundo),
#                    B = máscara do material (desgaste nas quinas, seixo, rejunte ou nó, conforme o material),
#                    A = altura
#   cen_<nome>_n.png normal de tangente (x à direita, y para cima)
# PC usa 1024 (madeira 512x1024); o iPhone usa a metade (_m). Uso: python3 texturas_cenario.py ../proj
import sys, os
import numpy as np
from PIL import Image

PROJ = sys.argv[1] if len(sys.argv) > 1 else '../proj'
OUT = os.path.join(PROJ, 'assets', 'tex')
os.makedirs(OUT, exist_ok=True)

def freq(N, M=None):
    M = M or N
    fy = np.fft.fftfreq(N) * N; fx = np.fft.fftfreq(M) * M
    return fx[None, :], fy[:, None]

def ruido(shape, f0, f1, beta=1.0, seed=0, aniso=(1.0, 1.0)):
    """ruído periódico de banda limitada (f0..f1 ciclos por tile), espectro ~ k^-beta; aniso estica a forma."""
    N, M = shape
    r = np.random.default_rng(seed)
    w = r.standard_normal((N, M))
    fx, fy = freq(N, M)
    k = np.sqrt((fx * aniso[0]) ** 2 + (fy * aniso[1]) ** 2)
    k[0, 0] = 1e-6
    amp = k ** (-beta) if True else 0
    with np.errstate(over='ignore'): amp = k ** (-beta) * (1.0 / (1.0 + np.exp(-(k - f0) * 2.0))) * (1.0 / (1.0 + np.exp((k - f1) * 0.6)))
    amp[0, 0] = 0
    o = np.real(np.fft.ifft2(np.fft.fft2(w) * amp))
    o = (o - o.mean()) / (o.std() + 1e-9)
    return o

def n01(a):
    a = a - a.min(); return a / (a.max() + 1e-9)

def blur(a, r):
    """borrão gaussiano periódico (FFT)."""
    N, M = a.shape
    fx, fy = freq(N, M)
    g = np.exp(-2 * (np.pi * r) ** 2 * ((fx / M) ** 2 + (fy / N) ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))

def voronoi(shape, cells, seed, jitter=0.85, warp=None):
    """F1, F2 e id da célula com distância embrulhada (repete sem emenda). cells = (cy, cx) por tile."""
    N, M = shape
    cy, cx = cells
    r = np.random.default_rng(seed)
    P = r.random((cy, cx, 2)) * jitter + (1 - jitter) / 2
    ID = r.random((cy, cx))
    y, x = np.mgrid[0:N, 0:M].astype(np.float64)
    gy = y / N * cy; gx = x / M * cx
    if warp is not None:
        gy = gy + warp[0]; gx = gx + warp[1]
    iy = np.floor(gy).astype(int); ix = np.floor(gx).astype(int)
    fy = gy - iy; fx = gx - ix
    d1 = np.full(shape, 9.0); d2 = np.full(shape, 9.0); idc = np.zeros(shape); c1x = np.zeros(shape); c1y = np.zeros(shape)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            jy = (iy + oy) % cy; jx = (ix + ox) % cx
            py = oy + P[jy, jx, 0] - fy; px = ox + P[jy, jx, 1] - fx
            d = np.sqrt(px * px + py * py)
            m1 = d < d1
            m2 = (~m1) & (d < d2)
            d2 = np.where(m1, d1, np.where(m2, d, d2))
            idc = np.where(m1, ID[jy, jx], idc)
            c1x = np.where(m1, px, c1x); c1y = np.where(m1, py, c1y)
            d1 = np.where(m1, d, d1)
    return d1, d2, idc, c1x, c1y

def sst(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def normal_de(H, forca):
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * 0.5
    gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) * 0.5
    n = np.stack([-gx * forca, gy * forca, np.ones_like(H)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n

def salvar(nome, R, G, B, A, H, forca_n):
    rgba = np.stack([R, G, B, A], -1)
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')
    img.save(os.path.join(OUT, 'cen_%s.png' % nome))
    img.resize((img.width // 2, img.height // 2), Image.LANCZOS).save(os.path.join(OUT, 'cen_%s_m.png' % nome))
    n = normal_de(H, forca_n)
    ni = Image.fromarray((np.clip(n * 0.5 + 0.5, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGB')
    ni.save(os.path.join(OUT, 'cen_%s_n.png' % nome))
    # no iPhone o normal sai da altura reduzida (mesma forma, metade da resolução)
    ni.resize((ni.width // 2, ni.height // 2), Image.LANCZOS).save(os.path.join(OUT, 'cen_%s_n_m.png' % nome))
    print('textura', nome, img.size, flush=True)

def cavidade_e_quina(H, r1=2.0, r2=7.0):
    b1 = blur(H, r1); b2 = blur(H, r2)
    cav = (b1 - H) * 1.0 + (b2 - H) * 0.5          # positivo = vão
    conv = (H - b1) * 1.0 + (H - b2) * 0.4          # positivo = quina
    return cav, conv

# ------------------------------------------------------------------ PEDRA: estratos, fissuras, lascas, poros
def pedra(N=1024):
    S = (N, N)
    y, x = np.mgrid[0:N, 0:N] / N
    warp = ruido(S, 1, 3, 1.2, 11, aniso=(3.0, 1.0)) * 0.35 + ruido(S, 2, 8, 1.0, 13, aniso=(3.0, 1.0)) * 0.06 + ruido(S, 4, 16, 1.0, 12) * 0.02
    nb = 7
    s = y * nb + warp
    fb = s - np.floor(s); kb = np.floor(s)
    rb = np.random.default_rng(3).random(64)
    tint = rb[(kb.astype(int)) % 64]
    junta = sst(0.07, 0.0, fb) + sst(0.93, 1.0, fb) * 0.4         # sulco na base de cada camada
    labio = sst(0.78, 0.93, fb) * (1 - sst(0.93, 0.99, fb))          # lábio gasto no topo da camada
    camada = fb * 0.25                                               # cada camada é uma placa que sobe
    # fissuras: rede de Voronoi fina só onde o ruído deixa, com ramificação secundária
    wv = (ruido(S, 2, 8, 1.0, 21) * 0.08, ruido(S, 2, 8, 1.0, 22) * 0.08)
    d1, d2, idc, _, _ = voronoi(S, (6, 6), 5, warp=wv)
    fis_m = sst(0.15, 0.6, ruido(S, 1, 4, 1.0, 23))
    fis = sst(0.03, 0.0, d2 - d1) * fis_m
    e1, e2, _, _, _ = voronoi(S, (17, 17), 6, warp=(wv[0] * 2, wv[1] * 2))
    fis2 = sst(0.035, 0.0, e2 - e1) * sst(0.4, 0.9, ruido(S, 2, 8, 1.0, 24)) * 0.7
    # lascas: placas que saltaram (células grandes, borda viva)
    c1, c2, cid, _, _ = voronoi(S, (9, 9), 8, warp=(ruido(S, 3, 12, 1.0, 25) * 0.12, ruido(S, 3, 12, 1.0, 26) * 0.12))
    lasca = (cid > 0.72).astype(float) * sst(0.0, 0.05, c2 - c1)
    lasca = blur(lasca, 0.8)
    # grão e poros
    grao = ruido(S, 40, 200, 0.6, 31)
    poros_d, poros_d2, pid, _, _ = voronoi(S, (64, 64), 9)
    poro = sst(0.18, 0.08, poros_d) * (pid > 0.8)
    rug = ruido(S, 8, 40, 1.0, 32)
    H = (camada * 1.4 + labio * 0.08 - junta * 0.3 - fis * 0.35 - fis2 * 0.15 - lasca * 0.12 + rug * 0.025 + grao * 0.005
         - poro * 0.03 + ruido(S, 1, 6, 1.4, 33) * 0.05)
    cav, conv = cavidade_e_quina(H, 1.2, 3.0)
    G = np.clip(1.0 - cav * 14.0 - fis * 0.6 - poro * 0.4, 0, 1)
    B = np.clip(conv * 14.0 + labio * 0.35 + sst(0.0, 0.02, lasca) * (1 - lasca) * 0.0, 0, 1)
    # borda clara da lasca (a rocha nova é mais clara que a pátina)
    borda_lasca = np.clip(lasca * (1 - blur(lasca, 3.0)) * 3.0, 0, 1)
    B = np.clip(B + borda_lasca * 0.6, 0, 1)
    veio = sst(0.02, 0.0, np.abs(ruido(S, 2, 6, 1.0, 34))) * sst(0.2, 0.7, ruido(S, 1, 4, 1.0, 35)) * 0.5
    R = 0.5 + (tint - 0.5) * 0.16 + grao * 0.05 + rug * 0.04 + veio * 0.22 + lasca * 0.1 - poro * 0.12 + labio * 0.05
    salvar('pedra', np.clip(R, 0, 1), G, B, n01(H), H * 260.0, 1.0)

# ------------------------------------------------------------------ TERRA: seixos, pedriscos, raízes, terra rachada
def terra(N=1024):
    S = (N, N)
    base = ruido(S, 2, 16, 1.0, 41)
    fino = ruido(S, 30, 200, 0.5, 42)
    H = base * 0.02 + fino * 0.006
    R = 0.5 + base * 0.05 + fino * 0.05
    Bm = np.zeros(S)
    for (cells, keep, rmin, rmax, alt, sd) in [((11, 11), 0.5, 0.22, 0.42, 0.09, 51), ((26, 26), 0.45, 0.25, 0.42, 0.04, 52), ((60, 60), 0.4, 0.2, 0.4, 0.015, 53)]:
        d1, d2, idc, px, py = voronoi(S, cells, sd, jitter=0.6)
        r = rmin + (rmax - rmin) * ((idc * 7.31) % 1.0)
        # seixo achatado e irregular: raio deformado pelo ângulo
        ang = np.arctan2(py, px)
        rr = r * (1 + 0.09 * np.sin(ang * 2 + idc * 40) + 0.05 * np.sin(ang * 3 + idc * 13))
        k = np.clip(1 - (d1 / rr) ** 2, 0, 1)
        dome = np.sqrt(k) * (idc < keep)
        H = np.maximum(H, dome * alt * (0.6 + 0.6 * ((idc * 3.7) % 1.0)) - 0.005)
        Bm = np.maximum(Bm, sst(0.0, 0.15, dome))
        R = np.where(dome > 0.02, 0.5 + ((idc * 5.3) % 1.0 - 0.5) * 0.45 + dome * 0.12, R)
    # raízes: veios finos e sinuosos, levantados
    raiz = np.zeros(S)
    for sd in (61, 62, 63):
        rn = ruido(S, 1, 5, 1.2, sd)
        raiz = np.maximum(raiz, sst(0.06, 0.0, np.abs(rn)) * sst(0.0, 0.8, ruido(S, 1, 3, 1.0, sd + 10)))
    H = H + raiz * 0.03
    R = np.where(raiz > 0.3, 0.34 + raiz * 0.08, R)
    # terra rachada (barro seco) bem fraca
    d1, d2, _, _, _ = voronoi(S, (14, 14), 71, warp=(ruido(S, 2, 8, 1.0, 72) * 0.1, ruido(S, 2, 8, 1.0, 73) * 0.1))
    racha = sst(0.025, 0.0, d2 - d1) * sst(0.1, 0.7, ruido(S, 1, 4, 1.0, 74))
    H = H - racha * 0.02 * (1 - Bm)
    cav, conv = cavidade_e_quina(H, 1.5, 5.0)
    G = np.clip(1.0 - cav * 25.0 - racha * 0.5, 0, 1)
    B = np.clip(Bm, 0, 1)
    R = R - racha * 0.08
    salvar('terra', np.clip(R, 0, 1), G, B, n01(H), H * 260.0, 1.0)

# ------------------------------------------------------------------ LAJE: pedras talhadas com rejunte, quinas gastas, manchas d'água
def laje(N=1024):
    S = (N, N)
    y, x = np.mgrid[0:N, 0:N] / N
    rows = 4
    r = np.random.default_rng(81)
    wv = ruido(S, 2, 10, 1.0, 82) * 0.004
    yy = (y + wv) * rows
    row = np.floor(yy).astype(int) % rows
    fy = yy - np.floor(yy)
    # cada fileira com 3 a 4 pedras de largura diferente (soma 1, repete)
    cuts = []
    for i in range(rows):
        n = r.integers(3, 5)
        w = r.random(n) + 0.6; w = w / w.sum()
        c = np.concatenate([[0], np.cumsum(w)]) + r.random() * 0.5
        cuts.append(c)
    stone_id = np.zeros(S); fx_edge = np.zeros(S)
    xx = (x + ruido(S, 2, 10, 1.0, 83) * 0.004)
    for i in range(rows):
        m = row == i
        c = cuts[i]
        xi = (xx - c[0]) % 1.0 + c[0]
        k = np.searchsorted(c, xi) - 1
        k = np.clip(k, 0, len(c) - 2)
        lo = c[k]; hi = c[k + 1]
        d = np.minimum(xi - lo, hi - xi) * N / (N / rows)      # em unidades de altura de fileira
        stone_id = np.where(m, (i * 7 + k) * 0.137 % 1.0, stone_id)
        fx_edge = np.where(m, d, fx_edge)
    dy = np.minimum(fy, 1 - fy)
    dmin = np.minimum(fx_edge, dy)
    # borda gasta e lascada: o recorte é erodido por ruído
    er = ruido(S, 10, 60, 0.8, 84) * 0.008 + ruido(S, 3, 12, 1.0, 85) * 0.012
    e = dmin + er
    rej = sst(0.018, 0.006, e)
    chanfro = sst(0.006, 0.06, e)
    tilt = (stone_id - 0.5) * 0.02
    sup = ruido(S, 4, 30, 1.0, 86) * 0.01 + ruido(S, 30, 150, 0.6, 87) * 0.003
    H = chanfro * (0.08 + tilt * (fy - 0.5)) + sup - rej * 0.02
    cav, conv = cavidade_e_quina(H, 1.5, 5.0)
    G = np.clip(1.0 - cav * 12.0 - rej * 0.7, 0, 1)
    mancha = sst(0.3, 1.2, ruido(S, 1, 5, 1.2, 88)) * 0.6
    R = 0.5 + (stone_id - 0.5) * 0.22 + ruido(S, 20, 120, 0.6, 89) * 0.04 - mancha * 0.12 + np.clip(conv * 12, 0, 1) * 0.08
    B = np.clip(rej + (1 - chanfro) * 0.4, 0, 1)
    salvar('laje', np.clip(R, 0, 1), G, B, n01(H), H * 300.0, 1.0)

# ------------------------------------------------------------------ MADEIRA: veio ao longo de v, nós, rachas, fibras
def madeira(N=1024, M=512):
    S = (N, M)   # N = ao longo da viga (v), M = em volta (u)
    y, x = np.mgrid[0:N, 0:M]
    u = x / M; v = y / N
    warp = ruido(S, 1, 4, 1.3, 91, aniso=(1.0, 6.0)) * 0.6 + ruido(S, 3, 12, 1.0, 92, aniso=(1.0, 4.0)) * 0.15
    # nós: deformam os anéis em volta de alguns pontos
    r = np.random.default_rng(93)
    nos = np.zeros(S); def_u = np.zeros(S)
    for k in range(5):
        cu, cv = r.random(), r.random()
        du = ((u - cu + 0.5) % 1.0 - 0.5); dv = ((v - cv + 0.5) % 1.0 - 0.5) * (N / M)
        d = np.sqrt(du ** 2 * 4.0 + dv ** 2 * 0.6)
        rad = 0.04 + r.random() * 0.03
        def_u += np.exp(-(d / (rad * 3.0)) ** 2) * np.sign(du + 1e-6) * 0.06
        nos = np.maximum(nos, sst(rad * 1.2, rad * 0.4, d))
    s = (u + def_u) * 9.0 + warp
    anel = s - np.floor(s)
    tardio = sst(0.55, 0.75, anel) * (1 - sst(0.85, 0.98, anel))        # lenho tardio: faixa escura
    fibra = ruido(S, 20, 300, 0.4, 94, aniso=(1.0, 12.0))
    racha = np.zeros(S)
    for sd in (95, 96, 97):
        rn = ruido(S, 1, 6, 1.2, sd, aniso=(1.0, 10.0))
        racha = np.maximum(racha, sst(0.035, 0.0, np.abs(rn)) * sst(0.3, 1.0, ruido(S, 1, 4, 1.0, sd + 5, aniso=(1.0, 3.0))))
    H = -tardio * 0.02 + fibra * 0.0015 - racha * 0.05 + nos * 0.01
    cav, conv = cavidade_e_quina(H, 1.2, 4.0)
    G = np.clip(1.0 - cav * 30.0 - racha * 0.7 - tardio * 0.15, 0, 1)
    R = 0.5 - tardio * 0.2 + fibra * 0.025 - nos * 0.3 + ruido(S, 1, 5, 1.0, 98, aniso=(1.0, 3.0)) * 0.05
    nosd = np.clip(nos, 0, 1)
    salvar('madeira', np.clip(R, 0, 1), G, nosd, n01(H), H * 260.0, 1.0)

# ------------------------------------------------------------------ CÁUSTICA: rede fina de luz da água (2 camadas no shader)
def caustica(N=512):
    S = (N, N)
    wv = (ruido(S, 1, 5, 1.0, 101) * 0.25, ruido(S, 1, 5, 1.0, 102) * 0.25)
    d1, d2, _, _, _ = voronoi(S, (7, 7), 103, warp=wv)
    c = sst(0.12, 0.0, d2 - d1) ** 1.5
    c = blur(c, 1.0)
    c = n01(c)
    img = Image.fromarray((c * 255).astype(np.uint8), 'L')
    img.save(os.path.join(OUT, 'cen_caustica.png'))
    print('textura caustica', img.size)

if __name__ == '__main__':
    import time
    t0 = time.time()
    pedra(); terra(); laje(); madeira(); caustica()
    print('pronto', round(time.time() - t0, 1), 's')
