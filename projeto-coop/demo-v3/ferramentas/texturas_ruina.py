# v4 (props): texturas da Ruína de Thessimor, pintadas por código (numpy + PIL), repetíveis sem emenda.
#   cen_laje   laje v2 (chão pintado da ruína, do ninho e do pouso: chao.gdshader): 3 fileiras de altura variável,
#              pedras de 0,6 a 1,4 fileira, variação FORTE entre pedras, 15% trincadas, 7% faltando (terra e musgo).
#              RGBA: R valor (0,5 neutro), G cavidade (1 aberto), B máscara (rejunte/buraco -> musgo), A altura;
#              cen_laje_n: normal de tangente.
#   cen_runa   atlas 4x4 de glifos de Thessimor (placas, canaletas, selos): R = traço, G = brilho (traço borrado).
# A demo só leva as versões _m (512). Uso: python3 ferramentas/texturas_ruina.py [pasta do projeto]
# Os helpers (ruído espectral periódico, Voronoi embrulhado, blur, normal) vêm de
# provas-fantasia/plumbdeep-v3/codigo/tools/texturas_cenario.py.
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

PROJ = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(PROJ, 'assets', 'tex')
os.makedirs(OUT, exist_ok=True)

def freq(N, M=None):
    M = M or N
    fy = np.fft.fftfreq(N) * N; fx = np.fft.fftfreq(M) * M
    return fx[None, :], fy[:, None]

def ruido(shape, f0, f1, beta=1.0, seed=0, aniso=(1.0, 1.0)):
    """ruído periódico de banda limitada (f0..f1 ciclos por tile), espectro ~ k^-beta."""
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
    a = a - a.min(); return a / (a.max() + 1e-9)

def blur(a, r):
    N, M = a.shape
    fx, fy = freq(N, M)
    g = np.exp(-2 * (np.pi * r) ** 2 * ((fx / M) ** 2 + (fy / N) ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))

def voronoi(shape, cells, seed, jitter=0.85, warp=None):
    N, M = shape
    cy, cx = cells
    r = np.random.default_rng(seed)
    P = r.random((cy, cx, 2)) * jitter + (1 - jitter) / 2
    y, x = np.mgrid[0:N, 0:M].astype(np.float64)
    gy = y / N * cy; gx = x / M * cx
    if warp is not None:
        gy = gy + warp[0]; gx = gx + warp[1]
    iy = np.floor(gy).astype(int); ix = np.floor(gx).astype(int)
    fy = gy - iy; fx = gx - ix
    d1 = np.full(shape, 9.0); d2 = np.full(shape, 9.0)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            jy = (iy + oy) % cy; jx = (ix + ox) % cx
            py = oy + P[jy, jx, 0] - fy; px = ox + P[jy, jx, 1] - fx
            d = np.sqrt(px * px + py * py)
            m1 = d < d1
            m2 = (~m1) & (d < d2)
            d2 = np.where(m1, d1, np.where(m2, d, d2))
            d1 = np.where(m1, d, d1)
    return d1, d2

def sst(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def normal_de(H, forca):
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * 0.5
    gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) * 0.5
    n = np.stack([-gx * forca, gy * forca, np.ones_like(H)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n

def cavidade_e_quina(H, r1=2.0, r2=7.0):
    b1 = blur(H, r1); b2 = blur(H, r2)
    return (b1 - H) * 1.0 + (b2 - H) * 0.5, (H - b1) * 1.0 + (H - b2) * 0.4

def salvar_m(nome, R, G, B, A, H, forca_n):
    """grava só as versões de 512 (_m), reduzindo do tamanho de trabalho."""
    rgba = np.stack([R, G, B, A], -1)
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')
    img.resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, 'cen_%s_m.png' % nome))
    n = normal_de(H, forca_n)
    ni = Image.fromarray((np.clip(n * 0.5 + 0.5, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGB')
    ni.resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, 'cen_%s_n_m.png' % nome))
    print('textura', nome, flush=True)

# ------------------------------------------------------------------ LAJE v2
def laje(N=1024):
    S = (N, N)
    y, x = np.mgrid[0:N, 0:N] / N
    r = np.random.default_rng(181)
    # 4 fileiras de alturas diferentes (somam 1 e repetem)
    hs = np.array([0.27, 0.21, 0.29, 0.23])
    bordas = np.concatenate([[0], np.cumsum(hs)])
    wv = ruido(S, 2, 10, 1.0, 182) * 0.004
    yy = (y + wv) % 1.0
    row = np.clip(np.searchsorted(bordas, yy, side='right') - 1, 0, len(hs) - 1)
    y0 = bordas[row]; y1 = bordas[row + 1]
    fy = (yy - y0) / (y1 - y0)
    dy = np.minimum(yy - y0, y1 - yy) / hs.mean()
    stone_id = np.zeros(S); fx_edge = np.zeros(S); rown = np.zeros(S)
    xx = (x + ruido(S, 2, 10, 1.0, 183) * 0.004)
    cuts = []
    for i in range(len(hs)):
        # pedras de 0,6 a 1,4 da altura da fileira (em unidades do tile)
        ws = []
        tot = 0.0
        while tot < 1.0:
            w = hs.mean() * r.uniform(0.75, 1.7)
            ws.append(w); tot += w
        ws = np.array(ws) / tot
        cuts.append(np.concatenate([[0], np.cumsum(ws)]) + r.random() * 0.5)
    nst = 0
    for i in range(len(hs)):
        m = row == i
        c = cuts[i]
        xi = (xx - c[0]) % 1.0 + c[0]
        k = np.clip(np.searchsorted(c, xi) - 1, 0, len(c) - 2)
        lo = c[k]; hi = c[k + 1]
        d = np.minimum(xi - lo, hi - xi) / hs.mean()
        sid = ((i * 13 + k) * 0.6180339 + 0.05) % 1.0
        stone_id = np.where(m, sid, stone_id)
        nst += len(c) - 1
        fx_edge = np.where(m, d, fx_edge)
        rown = np.where(m, i, rown)
    dmin = np.minimum(fx_edge, dy)
    er = ruido(S, 10, 60, 0.8, 184) * 0.01 + ruido(S, 3, 12, 1.0, 185) * 0.014
    e = dmin + er
    rej = sst(0.022, 0.007, e)
    chanfro = sst(0.006, 0.07, e)
    # sorte por pedra: trincada (~15%), faltando (~7%: uma por tile), afundada/inclinada
    h1 = (stone_id * 7.31) % 1.0; h2 = (stone_id * 3.77 + 0.13) % 1.0
    ordem = np.sort(np.unique(np.round(h1, 6)))
    lim_f = ordem[max(int(len(ordem) * 0.07), 1) - 1] + 1e-6
    lim_t = ordem[min(max(int(len(ordem) * 0.22), 2), len(ordem) - 1)] + 1e-6
    faltando = (h1 <= lim_f).astype(float)
    trincada = ((h1 > lim_f) & (h1 <= lim_t)).astype(float)
    print('pedras', nst, 'faltando', int(round(len(ordem) * 0.07)), flush=True)
    tilt = (h2 - 0.5) * 0.05
    sup = ruido(S, 4, 30, 1.0, 186) * 0.012 + ruido(S, 30, 150, 0.6, 187) * 0.004
    # trincas: Voronoi fino só dentro das pedras trincadas
    # 1 ou 2 trincas tortas por pedra: arestas de um Voronoi graúdo, entortado por ruído
    v1, v2 = voronoi(S, (3, 3), 188, warp=(ruido(S, 2, 7, 1.2, 192) * 0.09 + ruido(S, 20, 60, 1.0, 194) * 0.006, ruido(S, 2, 7, 1.2, 193) * 0.09))
    trinca = sst(0.035, 0.0, v2 - v1) * trincada * sst(0.02, 0.08, e)
    H = chanfro * (0.08 + tilt * (fy - 0.5)) + sup - rej * 0.02 - trinca * 0.03
    # buraco da pedra que falta: terra baixa e irregular
    buraco = faltando * sst(0.0, 0.05, e)
    H = H * (1 - buraco) + buraco * (ruido(S, 8, 40, 1.0, 189) * 0.01 - 0.04)
    cav, conv = cavidade_e_quina(H, 1.5, 5.0)
    G = np.clip(1.0 - cav * 12.0 - rej * 0.7 - trinca * 0.6, 0, 1)
    G = G * (1 - buraco) + buraco * 0.2
    mancha = sst(0.3, 1.2, ruido(S, 1, 5, 1.2, 190)) * 0.6
    R = 0.5 + (stone_id - 0.5) * 0.40 + ruido(S, 20, 120, 0.6, 191) * 0.05 - mancha * 0.12 + np.clip(conv * 12, 0, 1) * 0.08
    R = R * (1 - buraco) + buraco * 0.3
    B = np.clip(rej + (1 - chanfro) * 0.4 + trinca * 0.5, 0, 1)
    B = np.maximum(B, buraco)
    salvar_m('laje', np.clip(R, 0, 1), G, B, n01(H), H * 300.0, 1.0)

# ------------------------------------------------------------------ RUNAS (atlas 4x4)
def runa(N=1024):
    cel = N // 4
    img = Image.new('L', (N, N), 0)
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(7)
    w = int(cel * 0.075)
    def linha(p, q, cx, cy):
        d.line([(cx + p[0] * cel, cy + p[1] * cel), (cx + q[0] * cel, cy + q[1] * cel)], fill=255, width=w)
        for e in (p, q):
            d.ellipse([cx + e[0] * cel - w / 2, cy + e[1] * cel - w / 2, cx + e[0] * cel + w / 2, cy + e[1] * cel + w / 2], fill=255)
    def arco(c, r, a0, a1, cx, cy):
        d.arc([cx + (c[0] - r) * cel, cy + (c[1] - r) * cel, cx + (c[0] + r) * cel, cy + (c[1] + r) * cel], a0, a1, fill=255, width=w)
    for gi in range(16):
        cx = (gi % 4) * cel; cy = (gi // 4) * cel
        # moldura comum: anel fino (a runa vive dentro do círculo da placa)
        arco((0.5, 0.5), 0.42, 0, 360, cx, cy)
        tipo = gi % 8
        if tipo == 0:      # o Badalo: sino estilizado
            arco((0.5, 0.42), 0.15, 180, 360, cx, cy)
            linha((0.35, 0.42), (0.3, 0.64), cx, cy); linha((0.65, 0.42), (0.7, 0.64), cx, cy)
            linha((0.27, 0.64), (0.73, 0.64), cx, cy); linha((0.5, 0.66), (0.5, 0.74), cx, cy)
        elif tipo == 1:    # olho / poço
            arco((0.5, 0.5), 0.17, 200, 340, cx, cy); arco((0.5, 0.5), 0.17, 20, 160, cx, cy)
            d.ellipse([cx + 0.45 * cel, cy + 0.45 * cel, cx + 0.55 * cel, cy + 0.55 * cel], fill=255)
        elif tipo == 2:    # chave dupla (as duas placas)
            linha((0.32, 0.3), (0.32, 0.7), cx, cy); linha((0.68, 0.3), (0.68, 0.7), cx, cy)
            linha((0.32, 0.5), (0.68, 0.5), cx, cy); linha((0.32, 0.3), (0.42, 0.22), cx, cy); linha((0.68, 0.3), (0.58, 0.22), cx, cy)
        elif tipo == 3:    # triângulo com ponto (descida)
            linha((0.5, 0.25), (0.28, 0.66), cx, cy); linha((0.28, 0.66), (0.72, 0.66), cx, cy); linha((0.72, 0.66), (0.5, 0.25), cx, cy)
            d.ellipse([cx + 0.46 * cel, cy + 0.5 * cel, cx + 0.54 * cel, cy + 0.58 * cel], fill=255)
        elif tipo == 4:    # espiral
            for k in range(3):
                arco((0.5, 0.5), 0.08 + k * 0.08, 90 * k, 90 * k + 270, cx, cy)
        elif tipo == 5:    # flecha para cima (subida) com travessas
            linha((0.5, 0.75), (0.5, 0.25), cx, cy); linha((0.5, 0.25), (0.36, 0.4), cx, cy); linha((0.5, 0.25), (0.64, 0.4), cx, cy)
            linha((0.38, 0.55), (0.62, 0.55), cx, cy); linha((0.4, 0.66), (0.6, 0.66), cx, cy)
        elif tipo == 6:    # cruz quebrada
            linha((0.5, 0.25), (0.5, 0.45), cx, cy); linha((0.5, 0.55), (0.5, 0.75), cx, cy)
            linha((0.25, 0.5), (0.45, 0.5), cx, cy); linha((0.55, 0.5), (0.75, 0.5), cx, cy)
            arco((0.5, 0.5), 0.1, 0, 360, cx, cy)
        else:              # onda (água)
            for k in range(3):
                yk = 0.38 + k * 0.12
                arco((0.38, yk), 0.08, 180, 360, cx, cy); arco((0.54, yk), 0.08, 0, 180, cx, cy)
        # entalhes aleatórios em volta (variação dentro do tipo)
        for k in range(int(rng.integers(2, 5))):
            a = rng.uniform(0, 2 * np.pi)
            p = (0.5 + np.cos(a) * 0.36, 0.5 + np.sin(a) * 0.36); q = (0.5 + np.cos(a) * 0.3, 0.5 + np.sin(a) * 0.3)
            linha(p, q, cx, cy)
    tr = np.asarray(img).astype(np.float64) / 255.0
    bl = np.asarray(img.filter(ImageFilter.GaussianBlur(cel * 0.06))).astype(np.float64) / 255.0
    G = np.clip(bl * 2.2, 0, 1)
    rgb = np.stack([tr, G, np.zeros_like(tr)], -1)
    im = Image.fromarray((rgb * 255 + 0.5).astype(np.uint8), 'RGB')
    im.resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, 'cen_runa_m.png'))
    print('textura runa', flush=True)

if __name__ == '__main__':
    laje()
    runa()
