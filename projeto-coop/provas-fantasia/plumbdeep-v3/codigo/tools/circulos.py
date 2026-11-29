# Rodada 2b (efeitos): atlas dos CÍRCULOS MÁGICOS, gerado por código (PIL + scipy), como CAMPO DE DISTÂNCIA (SDF).
# Cada estilo vira um PNG 2048x2048 RGB; cada canal é uma camada que gira sozinha no shader (fx/fx_circulo.gdshader):
#   R = anel externo (aros finos + faixa de glifos + marcas)
#   G = geometria interna (estrela/polígonos, aros, nós)
#   B = linhas finas (raios, anel interno de glifos pequenos, miolo)
# O valor guardado é a distância até o traço em texels de 2048, dividida por FAIXA (64): o shader desenha o traço
# com espessura constante NA TELA (fwidth da UV) e o brilho sai da mesma distância (núcleo claro, borda colorida).
# Os glifos são originais: hastes e galhos sorteados numa grade de 3x5 nós (nada copiado de jogo nenhum).
# Uso: python3 tools/circulos.py proj
import sys, os, math, random
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

N = 4096                     # desenha em 4096 e reduz para 2048 (distância com meio texel de precisão)
SAIDA = 2048
FAIXA = 64.0                 # texels (em 2048) cobertos pelo campo
C = N / 2.0
RU = N / 2.0 * 0.985         # raio 1.0 da UV polar em pixels de desenho
LW = 3                       # traço do esqueleto (px em 4096)


def P(r, a):
    return (C + math.cos(a) * r * RU, C - math.sin(a) * r * RU)


class Camada:
    def __init__(self):
        self.im = Image.new('L', (N, N), 0)
        self.d = ImageDraw.Draw(self.im)

    def circ(self, r, w=LW):
        R = r * RU
        self.d.ellipse((C - R, C - R, C + R, C + R), outline=255, width=w)

    def arco(self, r, a0, a1, w=LW, passos=None):
        passos = passos or max(8, int(abs(a1 - a0) * r * 160))
        pts = [P(r, a0 + (a1 - a0) * i / passos) for i in range(passos + 1)]
        self.d.line(pts, fill=255, width=w, joint='curve')

    def lin(self, a, b, w=LW):
        self.d.line([a, b], fill=255, width=w)

    def poli(self, pts, w=LW, fechado=True):
        q = list(pts) + ([pts[0]] if fechado else [])
        self.d.line(q, fill=255, width=w, joint='curve')

    def ponto(self, p, r):
        self.d.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), outline=255, width=LW)

    def campo(self):
        m = np.asarray(self.im) > 127
        dist = ndimage.distance_transform_edt(~m).astype(np.float32)
        # reduz para 2048: média 2x2 e distância em texels de 2048
        dist = dist.reshape(SAIDA, 2, SAIDA, 2).mean(axis=(1, 3)) * (SAIDA / N)
        return np.clip(dist / FAIXA, 0.0, 1.0)


def glifo(cam, centro, ang, alto, largo, rng):
    # glifo numa caixa local (u ao longo do anel, v radial), 3x5 nós, haste + 2-3 galhos + às vezes um olho/ponto
    cx, cy = centro
    tu = (-math.sin(ang), -math.cos(ang))      # tangente na tela (sentido horário visto de cima)
    tv = (math.cos(ang), -math.sin(ang))       # radial para fora
    def L(u, v):
        return (cx + tu[0] * u * largo + tv[0] * v * alto, cy + tu[1] * u * largo + tv[1] * v * alto)
    us = [-0.5, 0.0, 0.5]; vs = [-0.5, -0.25, 0.0, 0.25, 0.5]
    hu = rng.choice([0, 1, 1, 2])
    cam.lin(L(us[hu], -0.5), L(us[hu], 0.5))
    for _ in range(rng.randint(2, 3)):
        a = (us[hu], rng.choice(vs))
        b = (rng.choice([u for u in us if u != us[hu]]), rng.choice(vs))
        if rng.random() < 0.35:
            m = ((a[0] + b[0]) / 2, a[1])
            cam.d.line([L(*a), L(*m), L(*b)], fill=255, width=LW, joint='curve')
        else:
            cam.lin(L(*a), L(*b))
    r = rng.random()
    if r < 0.22:
        cam.ponto(L(rng.choice([-0.5, 0.5]), rng.choice([-0.3, 0.3])), alto * 0.09)
    elif r < 0.4:
        v = rng.choice([-0.5, 0.5])
        cam.lin(L(-0.35, v), L(0.35, v))


def faixa_glifos(cam, r_meio, n, alto, largo, rng, fase=0.0, marcas=True):
    for i in range(n):
        a = fase + i / n * math.tau
        glifo(cam, P(r_meio, a), a, alto * RU, largo * RU, rng)
        if marcas:
            am = a + math.pi / n
            cam.lin(P(r_meio - alto * 0.22, am), P(r_meio + alto * 0.22, am))


def estrela(cam, r, n, pulo, fase=0.0, w=LW):
    pts = [P(r, fase + i / n * math.tau) for i in range(n)]
    vis = set()
    for i in range(n):
        if i in vis:
            continue
        ciclo = []
        j = i
        while j not in vis:
            vis.add(j); ciclo.append(pts[j]); j = (j + pulo) % n
        cam.poli(ciclo, w)


def arcano(rng):
    # Maga / Corrente / Faísca: aros duplos, 26 glifos, heptagrama, anel interno de glifos pequenos, raios finos
    R, G, B = Camada(), Camada(), Camada()
    R.circ(0.985); R.circ(0.965); R.circ(0.845); R.circ(0.832)
    faixa_glifos(R, 0.905, 26, 0.085, 0.05, rng, 0.07)
    for i in range(78):
        a = i / 78 * math.tau
        R.lin(P(0.985, a), P(0.965 + (0.0 if i % 3 else -0.012), a))
    estrela(G, 0.80, 7, 3, math.pi / 2)
    G.circ(0.80); G.circ(0.555)
    estrela(G, 0.555, 7, 2, math.pi / 2 + math.pi / 7)
    for i in range(7):
        a = math.pi / 2 + i / 7 * math.tau
        G.ponto(P(0.80, a), 0.028 * RU)
        G.ponto(P(0.80, a), 0.012 * RU)
    for i in range(36):
        a = i / 36 * math.tau
        B.lin(P(0.36, a), P(0.52 if i % 2 else 0.47, a), LW - 1)
    B.circ(0.35); B.circ(0.30)
    faixa_glifos(B, 0.255, 12, 0.055, 0.032, rng, 0.2, marcas=False)
    B.circ(0.205); B.circ(0.085); B.circ(0.05)
    for i in range(4):
        a = i / 4 * math.tau + math.pi / 4
        B.lin(P(0.0, a), P(0.2, a), LW - 1)
    return R, G, B


def sagrado(rng):
    # Clérigo / Bênção: coroa de raios de sol, 16 glifos, estrela de 8 (dois quadrados), miolo-sol
    R, G, B = Camada(), Camada(), Camada()
    R.circ(0.94); R.circ(0.925); R.circ(0.815)
    for i in range(32):
        a = i / 32 * math.tau
        lon = 0.06 if i % 2 == 0 else 0.03
        R.poli([P(0.94, a - 0.03), P(0.94 + lon, a), P(0.94, a + 0.03)], fechado=False)
    faixa_glifos(R, 0.87, 16, 0.07, 0.045, rng, 0.0)
    estrela(G, 0.77, 8, 3, math.pi / 8)
    G.poli([P(0.77, math.pi / 8 + i / 4 * math.tau) for i in range(4)])
    G.poli([P(0.77, math.pi / 8 + math.pi / 4 + i / 4 * math.tau) for i in range(4)])
    G.circ(0.545)
    for i in range(8):
        a = math.pi / 8 + i / 8 * math.tau
        G.ponto(P(0.77, a), 0.035 * RU)
    for i in range(48):
        a = i / 48 * math.tau
        B.lin(P(0.27, a), P(0.5 if i % 4 == 0 else (0.42 if i % 2 == 0 else 0.36), a), LW - 1)
    B.circ(0.25); B.circ(0.17)
    for i in range(8):
        a = i / 8 * math.tau
        B.poli([P(0.17, a - 0.18), P(0.24, a), P(0.17, a + 0.18)], fechado=False)
    B.circ(0.08)
    return R, G, B


def resina(rng):
    # Visgo isolante: corrente de hexágonos no anel, favo fino na geometria, miolo hexagonal com 6 raios
    R, G, B = Camada(), Camada(), Camada()
    R.circ(0.97); R.circ(0.83)
    n = 30
    for i in range(n):
        a = i / n * math.tau
        c = P(0.90, a); rr = 0.052 * RU
        R.poli([(c[0] + math.cos(a + k * math.pi / 3) * rr, c[1] - math.sin(a + k * math.pi / 3) * rr) for k in range(6)])
        if i % 3 == 0:
            R.ponto(c, rr * 0.3)
    # favo: hexágonos de aresta s recortados ao disco r < 0.74
    s = 0.12
    for q in range(-10, 11):
        for r_ in range(-10, 11):
            x = s * 1.5 * q
            y = s * math.sqrt(3) * (r_ + q / 2)
            if math.hypot(x, y) > 0.7 - s:
                continue
            pts = [(C + (x + math.cos(k * math.pi / 3) * s * 0.92) * RU, C - (y + math.sin(k * math.pi / 3) * s * 0.92) * RU) for k in range(6)]
            G.poli(pts, LW - 1)
    G.circ(0.74)
    B.poli([P(0.2, k * math.pi / 3) for k in range(6)])
    B.poli([P(0.12, k * math.pi / 3 + math.pi / 6) for k in range(6)])
    for k in range(6):
        B.lin(P(0.2, k * math.pi / 3), P(0.8, k * math.pi / 3), LW - 1)
    B.circ(0.78)
    return R, G, B


def main(proj):
    out = os.path.join(proj, 'assets', 'tex')
    os.makedirs(out, exist_ok=True)
    for nome, fn, sem in (('arcano', arcano, 7), ('sagrado', sagrado, 11), ('resina', resina, 5)):
        rng = random.Random(sem)
        cams = fn(rng)
        ch = [c.campo() for c in cams]
        rgb = (np.stack(ch, -1) * 255.0 + 0.5).astype(np.uint8)
        Image.fromarray(rgb, 'RGB').save(os.path.join(out, 'circ_%s.png' % nome), optimize=True)
        # prévia do traço (para a folha): branco onde a distância < 1.5 texel
        prev = (np.clip(1.0 - (np.min(np.stack(ch, -1), -1) * FAIXA - 1.0) / 1.0, 0, 1) * 255).astype(np.uint8)
        Image.fromarray(prev, 'L').resize((512, 512), Image.LANCZOS).save(os.path.join(proj, '..', 'out', 'circ_%s_prev.png' % nome))
        print(nome, 'ok')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else 'proj')
