# v4 (cenário orgânico): textura de CASCA pintada por código (numpy), repetível sem emenda, no mesmo formato das
# texturas de detalhe do cenário (tools/texturas_cenario.py da prova v3):
#   cen_casca_m.png   RGBA: R = variação de valor (0,5 = neutro), G = cavidade (1 = aberto, 0 = sulco fundo),
#                     B = máscara de líquen (manchas claras e esverdeadas), A = altura
#   cen_casca_n_m.png normal de tangente (x à direita, y para cima)
# Eixos: u (largura, 256 px) = em volta do galho; v (altura, 512 px) = ao longo do veio. Os galhos, raízes e o
# cepo procedurais (fase/organico.gd) usam UV em metros, como o shader madeira.
# Uso: python3 ferramentas/texturas_organicas.py   (de dentro de projeto-coop/demo-v3; depois rode o --import do Godot)
import sys, os
import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(AQUI, '..', 'assets', 'tex')


def freq(N, M):
    fy = np.fft.fftfreq(N) * N
    fx = np.fft.fftfreq(M) * M
    return fx[None, :], fy[:, None]


def ruido(shape, f0, f1, beta=1.0, seed=0, aniso=(1.0, 1.0)):
    """ruído periódico de banda limitada (f0..f1 ciclos por tile); aniso estica a forma (x, y)."""
    N, M = shape
    r = np.random.default_rng(seed)
    w = r.standard_normal((N, M))
    fx, fy = freq(N, M)
    k = np.sqrt((fx * aniso[0]) ** 2 + (fy * aniso[1]) ** 2)
    k[0, 0] = 1e-6
    with np.errstate(over='ignore'):
        amp = k ** (-beta) * (1.0 / (1.0 + np.exp(-(k - f0) * 2.0))) * (1.0 / (1.0 + np.exp((k - f1) * 0.6)))
    amp[0, 0] = 0
    o = np.real(np.fft.ifft2(np.fft.fft2(w) * amp))
    return (o - o.mean()) / (o.std() + 1e-9)


def n01(a):
    a = a - a.min()
    return a / (a.max() + 1e-9)


def blur(a, r):
    N, M = a.shape
    fx, fy = freq(N, M)
    g = np.exp(-2 * (np.pi * r) ** 2 * ((fx / M) ** 2 + (fy / N) ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def voronoi(shape, cells, seed, jitter=0.85, warp=None):
    """F1, F2 e id da célula com distância embrulhada. cells = (cy, cx) por tile; distância em unidades de célula."""
    N, M = shape
    cy, cx = cells
    r = np.random.default_rng(seed)
    P = r.random((cy, cx, 2)) * jitter + (1 - jitter) / 2
    ID = r.random((cy, cx))
    y, x = np.mgrid[0:N, 0:M].astype(np.float64)
    gy = y / N * cy
    gx = x / M * cx
    if warp is not None:
        gy = gy + warp[0]
        gx = gx + warp[1]
    iy = np.floor(gy).astype(int)
    ix = np.floor(gx).astype(int)
    fy = gy - iy
    fx = gx - ix
    d1 = np.full(shape, 9.0)
    d2 = np.full(shape, 9.0)
    idc = np.zeros(shape)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            jy = (iy + oy) % cy
            jx = (ix + ox) % cx
            py = oy + P[jy, jx, 0] - fy
            px = ox + P[jy, jx, 1] - fx
            d = np.sqrt(px * px + py * py)
            m1 = d < d1
            m2 = (~m1) & (d < d2)
            d2 = np.where(m1, d1, np.where(m2, d, d2))
            idc = np.where(m1, ID[jy, jx], idc)
            d1 = np.where(m1, d, d1)
    return d1, d2, idc


def sst(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normal_de(H, forca):
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * 0.5
    gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) * 0.5
    n = np.stack([-gx * forca, gy * forca, np.ones_like(H)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n


def cavidade_e_quina(H, r1=2.0, r2=7.0):
    b1 = blur(H, r1)
    b2 = blur(H, r2)
    cav = (b1 - H) * 1.0 + (b2 - H) * 0.5
    conv = (H - b1) * 1.0 + (H - b2) * 0.4
    return cav, conv


def salvar_m(nome, R, G, B, A, H, forca_n):
    """grava só a versão _m (a demo leva a de 512; pecas.tex_cen cai nela também no PC)."""
    rgba = np.stack([R, G, B, A], -1)
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')
    img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
    img.save(os.path.join(OUT, 'cen_%s_m.png' % nome))
    n = normal_de(H, forca_n)
    ni = Image.fromarray((np.clip(n * 0.5 + 0.5, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGB')
    ni.resize((ni.width // 2, ni.height // 2), Image.LANCZOS).save(os.path.join(OUT, 'cen_%s_n_m.png' % nome))
    print('textura', nome, img.size, flush=True)


# ------------------------------------------------------------------ CASCA: sulcos ao longo do veio, placas, líquen
def casca(N=1024, M=512):
    S = (N, M)                       # N = ao longo do galho (v), M = em volta (u)
    # sulcos: cristas compridas que ondulam e se bifurcam (ruído muito esticado ao longo do veio)
    warp_u = ruido(S, 1, 4, 1.2, 201, aniso=(1.0, 6.0)) * 0.05
    y, x = np.mgrid[0:N, 0:M]
    u = x / M + warp_u
    v = y / N
    # placas da casca: Voronoi esticado ao longo do veio (11 em volta x 5 ao longo, placas 5x mais compridas que
    # largas); as bordas formam a rede de losangos da casca velha, com a fenda funda entre as placas
    wv = (ruido(S, 2, 8, 1.0, 202, aniso=(1.0, 3.0)) * 0.12, ruido(S, 2, 8, 1.0, 203, aniso=(1.0, 3.0)) * 0.18)
    d1, d2, cid = voronoi(S, (5, 11), 204, jitter=0.95, warp=wv)
    borda = d2 - d1
    fenda = sst(0.22, 0.0, borda)                              # o vão entre as placas
    placa = sst(0.0, 0.45, borda)                               # o miolo da placa sobe
    # fibras finas ao longo do veio, dentro das placas
    fibra = ruido(S, 12, 160, 0.5, 205, aniso=(1.0, 14.0))
    # sulcos longos (casca de carvalho velho): faixas escuras que correm pelo galho e cortam as placas
    sul = np.zeros(S)
    for sd in (206, 207):
        rn = ruido(S, 2, 7, 1.1, sd, aniso=(1.0, 9.0))
        sul = np.maximum(sul, sst(0.18, 0.0, np.abs(rn)) * sst(-0.2, 0.8, ruido(S, 1, 4, 1.0, sd + 10, aniso=(1.0, 3.0))))
    # escamas pequenas soltas na borda das placas (casca que descasca)
    e1, e2, eid = voronoi(S, (40, 20), 208)
    escama = (eid > 0.7) * sst(0.0, 0.12, e2 - e1) * sst(0.05, 0.25, borda) * (1 - sst(0.25, 0.5, borda))
    H = placa * 0.06 - fenda * 0.05 - sul * 0.04 + fibra * 0.004 + escama * 0.012 + ruido(S, 1, 6, 1.3, 209) * 0.01
    cav, conv = cavidade_e_quina(H, 1.5, 5.0)
    G = np.clip(1.0 - cav * 16.0 - fenda * 0.55 - sul * 0.45, 0, 1)
    # líquen: manchas em almofada (só no alto das placas), 15% da área
    lq = ruido(S, 2, 10, 1.0, 210)
    lq = sst(1.0, 1.35, lq + ruido(S, 10, 40, 0.8, 211) * 0.25) * sst(0.05, 0.3, borda)
    tint = cid - 0.5
    R = (0.5 + tint * 0.16 + fibra * 0.03 + conv * 3.0 - fenda * 0.2 - sul * 0.12 + escama * 0.12
         + ruido(S, 1, 5, 1.0, 212, aniso=(1.0, 3.0)) * 0.05)
    salvar_m('casca', np.clip(R, 0, 1), G, np.clip(lq, 0, 1), n01(H), H * 300.0, 1.0)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    casca()
