# Ações v3b dos heróis clássicos e dos inimigos. Rotação em graus nos eixos do esqueleto (X = esquerda do boneco,
# Y = costas, Z = cima): +rx dobra a coluna para a frente; no braço, -rx levanta para a frente; +rz vira para a esquerda.
# Pés por IK (espaço da raiz): pés plantados não deslizam; o corpo anda pelo quadril. Armas por 'emp.L'/'emp.R'
# (pegada e direção da arma; o braço resolve por IK e a mão gira com a arma), arco por 'arco' (puxa, flex).
# Regra da casa: antecipação proporcional ao peso; o contato é um quadro só, com o corpo achatado; a recuperação
# mostra o esforço. Cada golpe sai com uma ficha (antecipação, ativo, contato, recuperação, cancelamento, hit-stop,
# tremor, knockback) que o motor lê para que tudo aconteça no mesmo quadro.
import math
from mathutils import Vector, Quaternion, Matrix, Euler
from animar2 import *

def nv(*a):
    return tuple(Vector(a).normalized())

def K(*parts):
    d = {}
    for p in parts:
        for k, v in p.items():
            d[k] = dict(v)
    return d

def pes(B, dl=(0, 0, 0), dr=(0, 0, 0), rl=(0, 0, 0), rr=(0, 0, 0), larg=1.0):
    out = {}
    for s, d, r in (('L', dl, rl), ('R', dr, rr)):
        a = B.J('shin.' + s)[1]
        out['pe.' + s] = {'l': (a.x * larg + d[0], a.y + d[1], a.z + d[2]), 'r': r}
    return out

def emp(osso, p, d, up=(0, 0, 1), polo=None, rel='chest', w=1.0, reto=False, c=(0.0, 0.0, 0.36)):
    o = {'osso': osso, 'p': tuple(p), 'd': nv(*d), 'up': tuple(up), 'w': w, 'c': c}
    if polo:
        o['polo'] = tuple(polo)
    if rel:
        o['rel'] = rel
    if reto:
        o['reto'] = True
    return o

def ficha(ant, ativo, contato, rec, cancel, hitstop, tremor, peso, knock=0.0, reacao='dano', avanco=0.0, arma_osso='prop', ponta=0.2,
          zoom=0.0, lento=0, smear=None, raio=0.0, projetil=None, cor='ffd890'):
    f = {'antecipacao': list(ant), 'ativo': list(ativo), 'contato': contato, 'recuperacao': list(rec), 'cancelamento': cancel,
         'hitstop': hitstop, 'tremor': tremor, 'peso': peso, 'knockback': knock, 'reacao': reacao, 'avanco': avanco,
         'arma_osso': arma_osso, 'ponta': ponta, 'zoom': zoom, 'camera_lenta': lento, 'smear': list(smear) if smear else [], 'raio': raio,
         'cor': cor}
    if projetil:
        f['projetil'] = projetil
    return f

# ------------------------------------------------------------------ ciclos procedurais (andar e correr) com IK
def ciclo(B, base, N, S, h, bob, sway=0.012, fs=0.55, braco=0.0, incl=0.0, giro=6.0, larg=1.0, achata=0.0, extra=None, cabeca=0.5,
          dedo=22.0, atraso=None, quica=0.0):
    frames = []
    for f in range(N + 1):
        p = (f % N) / N
        pose = M(base)
        for s, off in (('L', 0.0), ('R', 0.5)):
            q = (p + off) % 1.0
            a = B.J('shin.' + s)[1]
            bl = base.get('pe.' + s, {}).get('l', (a.x, a.y, a.z))
            if q < fs:
                u = q / fs
                y = -S / 2 + S * u
                z = a.z + 0.03 * max(0.0, (u - 0.72) / 0.28) ** 1.5
                pr = -8 * max(0.0, 1 - u / 0.15) + dedo * max(0.0, (u - 0.7) / 0.3) ** 1.3
            else:
                u = (q - fs) / (1 - fs)
                e = 3 * u * u - 2 * u * u * u
                y = S / 2 - S * e
                z = a.z + 0.03 * (1 - u) ** 3 + h * math.sin(math.pi * min(1.0, u * 1.1))
                pr = dedo * (1 - u) ** 2 - 12 * math.sin(math.pi * u) * 0.5 - 8 * max(0.0, (u - 0.8) / 0.2)
            pose['pe.' + s] = {'l': (a.x * larg, a.y + y, z), 'r': (pr, 0, 0)}
        if fs >= 0.5:
            hz = -bob * 0.5 * (1 - math.cos(4 * math.pi * (p - 0.29)))
            lowk = max(0.0, math.cos(4 * math.pi * (p - 0.04)))
        else:
            hz = -bob * 0.5 * (1 + math.cos(4 * math.pi * (p - fs / 2)))
            lowk = max(0.0, math.cos(4 * math.pi * (p - fs / 2)))
        hx = sway * math.sin(2 * math.pi * p)
        rot = -giro * math.cos(2 * math.pi * p)
        pose = M(pose, hips={'l': (hx, 0, hz), 'r': (0, -sway * 120 * math.sin(2 * math.pi * p) * 0.3, rot)},
                 spine={'r': (incl, 0, -rot * 0.5), 's': (1 + achata * lowk * 0.5, 1 + achata * lowk * 0.5, 1 - achata * lowk)},
                 chest={'r': (0, 0, -rot * 0.6)}, head={'r': (-incl * cabeca, 0, rot * 0.4)},
                 upperarm_L={'r': (braco * math.cos(2 * math.pi * p), 0, 0)}, upperarm_R={'r': (-braco * math.cos(2 * math.pi * p), 0, 0)},
                 forearm_L={'r': (-braco * 0.5 * max(0, -math.cos(2 * math.pi * p)), 0, 0)}, forearm_R={'r': (-braco * 0.5 * max(0, math.cos(2 * math.pi * p)), 0, 0)})
        if extra:
            pose = extra(pose, p, lowk)
        frames.append((f, pose))
    if atraso:
        fr2 = []
        for f, pose in frames:
            pose = dict(pose)
            for b, d in atraso.items():
                pf = frames[(f - d) % N][1]
                if b in pf:
                    pose[b] = pf[b]
            fr2.append((f, pose))
        frames = fr2
    v = S * 60.0 / (fs * N)
    return {'frames': frames, 'loop': True, 'ficha': {'velocidade': round(v, 3), 'passo': S, 'ciclo': N}}

def respira(base, N=150, amp=0.03, cabeca=2.5, extra_keys=None, atraso=None):
    a = M(base, chest={'s': (1 + amp * 0.5, 1 + amp * 0.4, 1 + amp)}, spine={'r': (-1.5, 0, 0)}, head={'r': (-cabeca, 0, 0)},
          shoulder_L={'l': (0, 0, 0.006)}, shoulder_R={'l': (0, 0, 0.006)}, hips={'l': (0, 0, 0.004)})
    b = M(base, spine={'r': (1.5, 0, 0)}, head={'r': (cabeca * 0.5, 0, 1.0)}, hips={'l': (0, 0, -0.004)})
    keys = extra_keys or [(0, base, 'io'), (N * 0.42, a, 'io'), (N * 0.85, b, 'io'), (N, base, 'lin')]
    return seq(keys, atraso=atraso or {'head': 4}, loop=True)

def emp_off(pose, s, dp=(0, 0, 0), dd=None):
    """desloca a pegada (e opcionalmente a direção) de uma empunhadura existente."""
    k = 'emp.' + s
    if k not in pose:
        return pose
    e = dict(pose[k])
    e['p'] = tuple(Vector(e['p']) + Vector(dp))
    if dd is not None:
        e['d'] = nv(*(Vector(e['d']) + Vector(dd)))
    pose = dict(pose); pose[k] = e
    return pose


def norel(pose):
    out = {}
    for k, v in pose.items():
        v = dict(v)
        if k.startswith('emp.'):
            v.pop('rel', None)
        out[k] = v
    return out

def desloca(pose, dy, dx=0.0):
    """translada a pose no chão (avanço do golpe): quadril, pés e pegadas sem 'rel'."""
    out = {k: dict(v) for k, v in pose.items()}
    h = out.setdefault('hips', {})
    l = h.get('l', (0, 0, 0)); h['l'] = (l[0] + dx, l[1] + dy, l[2])
    for s in ('L', 'R'):
        if 'pe.' + s in out:
            l = out['pe.' + s]['l']; out['pe.' + s]['l'] = (l[0] + dx, l[1] + dy, l[2])
        e = out.get('emp.' + s)
        if e and not e.get('rel'):
            p_ = e['p']; e['p'] = (p_[0] + dx, p_[1] + dy, p_[2])
            if 'c' in e:
                c_ = e['c']; e['c'] = (c_[0] + dx, c_[1] + dy, c_[2])
    return out


def pe_m(pose, s, dy=0.0, dz=0.0, r=None, dx=0.0):
    """r1: move um pé (passo do golpe): dy < 0 = para a frente; dz = altura (pé no ar)."""
    out = {k: dict(v) for k, v in pose.items()}
    l = out['pe.' + s]['l']; out['pe.' + s]['l'] = (l[0] + dx, l[1] + dy, l[2] + dz)
    if r is not None:
        out['pe.' + s]['r'] = r
    return out

def quadril(pose, dl=(0, 0, 0), dr=None):
    out = {k: dict(v) for k, v in pose.items()}
    h = out.setdefault('hips', {})
    l = h.get('l', (0, 0, 0)); h['l'] = (l[0] + dl[0], l[1] + dl[1], l[2] + dl[2])
    if dr is not None:
        h['r'] = dr
    return out

# r1: o golpe nasce no quadril e nos pés: o quadril amostra a linha do tempo 4 quadros À FRENTE, a coluna 3, o peito
# (ombro) 2; a arma chega no tempo da chave (o pulso por último) e a cabeça atrasa 2. Sobreposição de verdade.
LIDERA = {'hips': -4, 'pe.L': -3, 'pe.R': -3, 'spine': -3, 'chest': -2, 'head': 2}

def uph(d, s=1.0):
    """eixo horizontal perpendicular à direção d (para o fio da lâmina num corte horizontal)."""
    v = Vector((0, 0, 1)).cross(Vector(d))
    if v.length < 1e-4:
        v = Vector((1, 0, 0))
    return tuple(v.normalized() * s)

def treme(pose, k=0.004):
    return M(pose, hips={'l': (k, 0, k * 0.5)}, chest={'r': (0, 0, 1.2)})

def dano(B, BASE, forte=1.0, extra=None):
    """reação: tranco para trás em 2 quadros (cabeça chicoteia, corpo achata), volta com sobra."""
    t1 = M(BASE, hips={'l': (0, 0.03 * forte, -0.02)}, spine={'r': (-14 * forte, 0, 6), 's': (1.06, 1.06, 0.9)}, chest={'r': (-8 * forte, 0, 4)},
           head={'r': (-16 * forte, 0, -10)}, upperarm_L={'r': (10, 0, 0)}, upperarm_R={'r': (10, 0, 0)})
    t2 = M(BASE, hips={'l': (0, 0.012 * forte, -0.012)}, spine={'r': (6, 0, -2)}, head={'r': (8, 0, 4)})
    if extra:
        t1 = extra(t1)
    return seq([(0, BASE, 'out'), (3, t1, 'lin'), (7, t1, 'out'), (16, t2, 'io'), (30, BASE, 'lin')], atraso={'head': 2})

def queda(B, BASE, extra=None):
    """tropeça, cai de costas, quica e fica deitado."""
    st = M(BASE, hips={'l': (0, 0.04, -0.03)}, spine={'r': (-18, 0, 8)}, head={'r': (-20, 0, 0)})
    st = K(st, pes(B, (0.0, 0.02, 0), (0.0, 0.08, 0.04), rl=(0, 0, 10), rr=(-20, 0, -10)))
    hz = -(B.J('hips')[0].z - 0.075)
    ar = M(BASE, hips={'l': (0, 0.16, hz + 0.05), 'r': (-70, 0, 6)}, spine={'r': (-6, 0, 0)}, head={'r': (10, 0, 0)},
           upperarm_L={'r': (30, 40, 0)}, upperarm_R={'r': (30, -40, 0)})
    ar = K(ar, pes(B, (0.02, -0.04, 0.12), (-0.02, -0.08, 0.18), rl=(-60, 0, 10), rr=(-70, 0, -10)))
    ch = M(BASE, hips={'l': (0, 0.2, hz), 'r': (-86, 0, 4)}, spine={'r': (-4, 0, 0)}, head={'r': (4, 0, 8)},
           upperarm_L={'r': (40, 60, 0)}, upperarm_R={'r': (40, -60, 0)})
    ch = K(ch, pes(B, (0.03, -0.02, 0.03), (-0.03, -0.04, 0.05), rl=(-80, 0, 20), rr=(-84, 0, -20)))
    qk = M(ch, hips={'l': (0, 0, 0.03)}, spine={'r': (-6, 0, 0)}, head={'r': (-10, 0, 0)})
    if extra:
        ar, ch, qk = extra(ar), extra(ch), extra(qk)
    return seq([(0, BASE, 'out'), (6, st, 'io'), (16, ar, 'in2'), (22, ch, 'out'), (27, qk, 'out'), (34, ch, 'io'), (60, M(ch, head={'r': (0, 0, -6)}), 'lin')],
               atraso={'head': 3})


def recepcao(B, B0, estica, crava, D=0.05, ficha_kw=None):
    """recepção do Prumo: guarda, olha para cima, estica, pega (congela 4 q), crava (achata), gira de volta."""
    r_olha = M(B0, hips={'l': (0, 0.01, -0.03)}, spine={'r': (-6, 0, 0), 's': (1.03, 1.03, 0.95)}, head={'r': (-24, 0, 0)})
    r_pega = M(estica, spine={'s': (1.02, 1.02, 0.98)})
    r_gira = M(desloca(B0, -D), hips={'r': (0, 0, 28)}, spine={'r': (0, 0, 18)}, head={'r': (-8, 0, -18)})
    KR = [(0, B0, 'io'), (8, r_olha, 'io'), (14, estica, 'out'), (16, r_pega, 'lin'), (20, r_pega, 'in'), (22, crava, 'lin'), (30, crava, 'out'),
          (40, r_gira, 'io'), (56, desloca(B0, -D), 'lin')]
    kw = dict(knock=0.9, reacao='dano_pesado', avanco=D, ponta=0.3, zoom=0.03, smear=(20, 22), raio=0.8)
    kw.update(ficha_kw or {})
    return seq(KR, atraso={'head': 2}, ficha=ficha((0, 20), (20, 23), 22, (23, 56), 40, 6, 0.45, 'pesado', **kw))

def estica_pes(B, B0, extra):
    return K(M(B0, hips={'l': (0, -0.01, 0.025)}, spine={'r': (-12, 0, 0), 's': (0.95, 0.95, 1.08)}, head={'r': (-26, 0, 0)}),
             pes(B, (0.006, -0.03, 0.015), (-0.006, 0.035, 0.015), rl=(18, 0, 10), rr=(18, 0, -16)), extra)

# ================================================================== CAVALEIRO
def base_cavaleiro(B):
    return K(pes(B, (0.012, -0.03, 0), (-0.008, 0.035, 0), rl=(0, 0, 12), rr=(0, 0, -16)),
             {'hips': {'l': (0, 0, -0.016), 'r': (0, 0, -8)}, 'spine': {'r': (4, 0, 2)}, 'chest': {'r': (2, 0, 4)}, 'head': {'r': (-5, 0, 2)},
              'emp.L': emp('escudo', (0.15, -0.11, 0.3), (0.3, -0.93, 0.1), (0.0, 0.15, 1.0), polo=(0.9, 0.3, -0.5)),
              'emp.R': emp('espada', (-0.17, -0.07, 0.24), (-0.3, 0.12, 0.95), (1.0, 0.0, 0.3), polo=(-0.9, 0.4, -0.4))})

def cavaleiro(B):
    A = {}
    BASE = base_cavaleiro(B)
    A['idle'] = respira(BASE, 150, 0.035, 3.0)
    def ext(pose, p, lowk):
        return emp_off(pose, 'R', (0, -0.015 * math.sin(2 * math.pi * p), 0.01 * lowk))
    A['anda'] = ciclo(B, BASE, 44, 0.26, 0.05, 0.02, sway=0.014, fs=0.56, incl=6, giro=8, achata=0.04, extra=ext, atraso={'head': 3})
    RUN = M(BASE, spine={'r': (12, 0, 0)})
    RUN = emp_off(RUN, 'L', (0.0, -0.02, 0.02))
    A['corre'] = ciclo(B, RUN, 28, 0.42, 0.09, 0.038, sway=0.02, fs=0.38, incl=14, giro=10, achata=0.08, extra=ext, atraso={'head': 3})

    # -------------------------------------------------------------- combo de espada: corte, revés, golpe descendente
    B0 = norel(BASE)
    ESC_GUARDA = emp('escudo', (0.13, -0.13, 0.3), (0.25, -0.95, 0.12), (0.0, 0.15, 1.0), polo=(0.9, 0.3, -0.5), rel=None)
    # r1: PESO. Cada golpe: antecipação SEGURADA (4 / 3 / 10 quadros) com o peso no pé de trás e o quadril recuado e
    # baixo; passo de avanço do pé da frente no quadro ativo (o corpo avança 0,24 / 0,2 / 0,36 m, a raiz assume o
    # avanço no fim); contato com o corpo achatado e os pés plantados; recuperação em que o pé de trás vem arrastado
    # (levanta e assenta, nunca desliza). Ritmo curto-curto-LONGO: contato no q13, q10 e q26.
    # 1) CORTE da direita para a esquerda
    D1 = 0.24
    d = (-0.55, 0.62, 0.4)
    a1_ant = K(B0, pes(B, (0.012, -0.03, 0), (-0.01, 0.07, 0), rl=(0, 0, 18), rr=(-8, 0, -24)),
               {'hips': {'l': (-0.01, 0.05, -0.045), 'r': (0, 0, -32)}, 'spine': {'r': (17, 0, -14)}, 'chest': {'r': (2, 0, -12), 's': (1.0, 1.0, 1.04)},
                'head': {'r': (-6, 0, 22)}, 'emp.R': emp('espada', (-0.2, 0.07, 0.36), d, uph(d, -1), polo=(-0.9, 0.3, -0.3), rel=None),
                'emp.L': ESC_GUARDA})
    a1_hold = M(a1_ant, hips={'l': (0, 0.008, -0.006), 'r': (0, 0, -4)}, spine={'r': (0, 0, -4)}, chest={'r': (0, 0, -3)})
    d = (-0.85, -0.5, 0.05)
    a1_smear = K(B0, pes(B, (0.012, -0.03 - D1 * 0.7, 0.035), (-0.01, 0.07, 0), rl=(-12, 0, 10), rr=(16, 0, -16)),
                 {'hips': {'l': (0.0, -D1 * 0.45, -0.04), 'r': (0, 0, 26)}, 'spine': {'r': (16, 0, -2)}, 'chest': {'r': (4, 0, -2)}, 'head': {'r': (-4, 0, 6)},
                  'emp.R': emp('espada', (-0.17, -0.15 - D1 * 0.5, 0.3), d, uph(d, -1), polo=(-0.9, 0.3, -0.3), rel=None), 'espada': {'sl': (1.0, 1.2, 1.0)},
                  'emp.L': ESC_GUARDA})
    d = (0.45, -0.88, -0.1)
    a1_cont = K(B0, pes(B, (0.012, -0.03 - D1, 0), (-0.01, 0.07, 0), rl=(0, 0, 10), rr=(22, 0, -8)),
                {'hips': {'l': (0.006, -D1 * 0.72, -0.07), 'r': (0, 0, 40)}, 'spine': {'r': (19, 0, 4), 's': (1.07, 1.07, 0.88)}, 'chest': {'r': (6, 0, 6)},
                 'head': {'r': (-2, 0, -6)}, 'emp.R': emp('espada', (-0.03, -0.22 - D1 * 0.72, 0.29), d, uph(d, -1), polo=(-0.9, 0.0, -0.5), rel=None),
                 'emp.L': emp('escudo', (0.17, -0.06 - D1 * 0.6, 0.29), (0.6, -0.75, 0.1), (0, 0.1, 1), polo=(0.9, 0.3, -0.5), rel=None)})
    d = (0.95, -0.05, -0.3)
    a1_seg = K(B0, pes(B, (0.012, -0.03 - D1, 0), (-0.01, 0.07, 0.0), rl=(0, 0, 10), rr=(26, 0, 4)),
               {'hips': {'l': (0.012, -D1 * 0.8, -0.06), 'r': (0, 0, 44)}, 'spine': {'r': (16, 0, 22)}, 'chest': {'r': (4, 0, 14)}, 'head': {'r': (0, 0, -16)},
                'emp.R': emp('espada', (0.1, -0.16 - D1 * 0.78, 0.27), d, uph(d, -1), polo=(-0.9, -0.2, -0.6), rel=None),
                'emp.L': emp('escudo', (0.19, -0.0 - D1 * 0.7, 0.28), (0.75, -0.5, 0.1), (0, 0.1, 1), polo=(0.9, 0.3, -0.5), rel=None)})
    fim1 = desloca(B0, -D1)
    a1_puxa = pe_m(M(fim1, hips={'l': (0, 0.01, -0.02)}), 'R', dy=D1 * 0.5, dz=0.03, r=(14, 0, -16))
    K1 = [(0, B0, 'io'), (6, a1_ant, 'out2'), (11, a1_hold, 'in'), (12, a1_smear, 'lin'), (13, a1_cont, 'out'), (24, a1_seg, 'io'),
          (31, a1_puxa, 'io'), (42, fim1, 'lin')]
    A['ataque1'] = seq(K1, atraso=LIDERA, ficha=ficha((0, 12), (12, 14), 13, (14, 42), 22, 4, 0.3, 'leve', knock=0.3, reacao='dano',
                       avanco=D1, arma_osso='espada', ponta=0.62, zoom=0.015, smear=(11, 13)))
    # 2) REVÉS da esquerda para a direita, subindo: o pé de trás (direito) vem à frente num passo largo
    D2 = 0.2
    p0 = desloca(amostra(K1, 22), D1)
    d = (0.7, 0.45, 0.45)
    a2_ant = K(p0, {'hips': {'l': (0.012, 0.035, -0.05), 'r': (0, 0, 34)}, 'spine': {'r': (16, 0, 22)}, 'chest': {'r': (2, 0, 12)}, 'head': {'r': (-6, 0, -22)},
                    'emp.R': emp('espada', (0.14, -0.08, 0.34), d, uph(d, 1), polo=(-0.6, -0.4, -0.6), rel=None),
                    'emp.L': emp('escudo', (0.2, 0.0, 0.3), (0.8, -0.45, 0.1), (0, 0.1, 1), polo=(0.9, 0.3, -0.5), rel=None)})
    a2_ant = K(a2_ant, pes(B, (0.012, -0.03, 0), (-0.01, 0.07 + D1, 0), rl=(0, 0, 14), rr=(-6, 0, -16)))
    a2_hold = M(a2_ant, hips={'l': (0, 0.006, -0.004), 'r': (0, 0, 3)}, spine={'r': (0, 0, 3)})
    d = (0.6, -0.8, 0.1)
    a2_smear = K(p0, pes(B, (0.012, -0.03, 0), (-0.01, 0.07 - D2 * 0.6, 0.04), rl=(10, 0, 14), rr=(-14, 0, -10)),
                 {'hips': {'l': (0.0, -D2 * 0.4, -0.05), 'r': (0, 0, -20)}, 'spine': {'r': (14, 0, 10)}, 'chest': {'r': (2, 0, 6)}, 'head': {'r': (-4, 0, -4)},
                  'emp.R': emp('espada', (0.04, -0.2 - D2 * 0.4, 0.31), d, uph(d, 1), polo=(-0.7, -0.2, -0.6), rel=None), 'espada': {'sl': (1.0, 1.2, 1.0)},
                  'emp.L': ESC_GUARDA})
    d = (-0.55, -0.8, 0.25)
    a2_cont = K(p0, pes(B, (0.012, -0.03, 0), (-0.01, 0.07 - D2 - 0.06, 0), rl=(14, 0, 8), rr=(0, 0, -10)),
                {'hips': {'l': (-0.006, -D2 * 0.7, -0.065), 'r': (0, 0, -38)}, 'spine': {'r': (18, 0, -6), 's': (1.07, 1.07, 0.88)}, 'chest': {'r': (2, 0, -6)},
                 'head': {'r': (-2, 0, 8)}, 'emp.R': emp('espada', (-0.1, -0.2 - D2 * 0.7, 0.33), d, uph(d, 1), polo=(-0.9, 0.1, -0.5), rel=None),
                 'emp.L': emp('escudo', (0.13, -0.13 - D2 * 0.6, 0.3), (0.25, -0.95, 0.12), (0.0, 0.15, 1.0), polo=(0.9, 0.3, -0.5), rel=None)})
    d = (-0.9, 0.1, 0.42)
    a2_seg = K(a2_cont, {'hips': {'l': (-0.01, -D2 * 0.78, -0.055), 'r': (0, 0, -42)}, 'spine': {'r': (14, 0, -20)}, 'chest': {'r': (2, 0, -12)}, 'head': {'r': (-4, 0, 14)},
                         'emp.R': emp('espada', (-0.2, -0.08 - D2 * 0.75, 0.36), d, uph(d, 1), polo=(-0.9, 0.3, -0.3), rel=None)})
    fim2 = desloca(B0, -D2)
    a2_puxa = pe_m(M(fim2, hips={'l': (0, 0.0, -0.02)}), 'L', dy=D2 * 0.5 + 0.03, dz=0.03, r=(14, 0, 12))
    K2 = [(0, p0, 'io'), (5, a2_ant, 'out2'), (8, a2_hold, 'in'), (9, a2_smear, 'lin'), (10, a2_cont, 'out'), (20, a2_seg, 'io'),
          (28, a2_puxa, 'io'), (38, fim2, 'lin')]
    A['ataque2'] = seq(K2, atraso=LIDERA, ficha=ficha((0, 9), (9, 11), 10, (11, 38), 18, 4, 0.32, 'leve', knock=0.35, reacao='dano',
                       avanco=D2, arma_osso='espada', ponta=0.62, zoom=0.015, smear=(8, 10)))
    # 3) GOLPE DESCENDENTE pesado: ergue ao lado da cabeça, SEGURA 10 quadros no alto tremendo (peso no pé de trás,
    #    quadril alto e recuado), passo enorme com o pé da frente, desce e crava; segura o tranco; arranca
    D3 = 0.36
    p0 = desloca(amostra(K2, 18), D2)
    d = (-0.2, 0.5, 0.84)
    a3_ergue = K(B0, pes(B, (0.015, -0.02, 0), (-0.01, 0.08, 0), rl=(0, 0, 14), rr=(-6, 0, -18)),
                 {'hips': {'l': (0.0, 0.04, 0.0), 'r': (0, 0, -12)}, 'spine': {'r': (-12, 0, -8), 's': (0.96, 0.96, 1.06)}, 'chest': {'r': (-10, 0, -6)},
                  'head': {'r': (-12, 0, 6)}, 'emp.R': emp('espada', (-0.25, 0.02, 0.5), d, (1, 0, 0), polo=(-1.0, 0.3, -0.1), rel=None, reto=True),
                  'emp.L': emp('escudo', (0.18, -0.12, 0.33), (0.35, -0.9, 0.2), (0, 0.15, 1), polo=(0.9, 0.3, -0.5), rel=None)})
    a3_topo = K(a3_ergue, pes(B, (0.015, -0.02, 0.0), (-0.01, 0.08, 0.0), rl=(0, 0, 14), rr=(-10, 0, -18)),
                {'hips': {'l': (0.0, 0.05, 0.008)}, 'spine': {'r': (-16, 0, -8), 's': (0.95, 0.95, 1.08)}, 'chest': {'r': (-12, 0, -6)}, 'head': {'r': (-15, 0, 6)},
                 'emp.R': emp('espada', (-0.25, 0.05, 0.52), (-0.25, 0.7, 0.67), (1, 0, 0), polo=(-1.0, 0.3, -0.1), rel=None, reto=True)})
    a3_topo2 = M(a3_topo, hips={'l': (0, 0.008, 0.004)}, spine={'r': (-3, 0, 0)}, chest={'r': (-2, 0, 0)})
    d = (-0.05, -0.85, 0.5)
    a3_smear = K(B0, pes(B, (0.03, -0.02 - D3 * 0.75, 0.04), (-0.01, 0.08, 0), rl=(-14, 0, 8), rr=(18, 0, -14)),
                 {'hips': {'l': (0.0, -D3 * 0.45, -0.035), 'r': (0, 0, 0)}, 'spine': {'r': (14, 0, 0)}, 'chest': {'r': (6, 0, 0)}, 'head': {'r': (-6, 0, 0)},
                  'emp.R': emp('espada', (-0.13, -0.18 - D3 * 0.5, 0.46), d, (1, 0, 0), polo=(-0.9, 0.2, -0.4), rel=None, reto=True), 'espada': {'sl': (1.0, 1.25, 1.0)},
                  'emp.L': emp('escudo', (0.2, -0.04 - D3 * 0.4, 0.3), (0.8, -0.5, 0.1), (0, 0.1, 1), polo=(0.9, 0.3, -0.5), rel=None)})
    d = (0.0, -0.8, -0.6)
    a3_cont = K(B0, pes(B, (0.035, -0.02 - D3, 0), (-0.01, 0.08, 0), rl=(0, 0, 10), rr=(26, 0, -12)),
                {'hips': {'l': (0.0, -D3 * 0.7, -0.11), 'r': (0, 0, 2)}, 'spine': {'r': (34, 0, 0), 's': (1.12, 1.12, 0.8)}, 'chest': {'r': (12, 0, 0), 's': (1.05, 1.05, 0.92)},
                 'head': {'r': (6, 0, 0)}, 'emp.R': emp('espada', (-0.08, -0.26 - D3 * 0.7, 0.3), d, (1, 0, 0), polo=(-0.9, 0.0, -0.6), rel=None, reto=True),
                 'emp.L': emp('escudo', (0.22, -0.02 - D3 * 0.6, 0.26), (0.9, -0.35, -0.1), (0, 0.1, 1), polo=(0.9, 0.3, -0.5), rel=None)})
    a3_tranco = M(a3_cont, hips={'l': (0, 0.004, 0.012)}, spine={'r': (-4, 0, 0), 's': (0.97, 0.97, 1.06)})
    a3_segura = M(a3_cont, hips={'l': (0, 0.0, 0.016)}, spine={'r': (-6, 0, 0)}, head={'r': (-12, 0, 4)})
    d = (-0.3, -0.5, 0.82)
    a3_arranca = K(a3_segura, {'hips': {'l': (0.0, -D3 * 0.8, -0.05)}, 'spine': {'r': (4, 0, -6)}, 'chest': {'r': (-4, 0, -8)}, 'head': {'r': (-6, 0, 10)},
                               'emp.R': emp('espada', (-0.19, -0.1 - D3 * 0.8, 0.32), d, (1, 0, 0), polo=(-0.9, 0.3, -0.4), rel=None, reto=True)})
    fim3 = desloca(B0, -D3)
    a3_puxa = pe_m(M(fim3, hips={'l': (0, 0.012, -0.025)}), 'R', dy=D3 * 0.5, dz=0.035, r=(16, 0, -16))
    K3 = [(0, p0, 'io'), (11, a3_ergue, 'out'), (14, a3_topo, 'io'), (17, treme(a3_topo), 'lin'), (19, a3_topo2, 'lin'), (21, treme(a3_topo2, 0.005), 'lin'),
          (24, a3_topo2, 'in'), (25, a3_smear, 'lin'), (26, a3_cont, 'lin'), (29, a3_tranco, 'out'), (38, a3_segura, 'io'), (48, a3_arranca, 'io'),
          (56, a3_puxa, 'io'), (66, fim3, 'lin')]
    A['ataque3'] = seq(K3, atraso=LIDERA, ficha=ficha((0, 25), (25, 27), 26, (27, 66), 50, 9, 0.62, 'pesado', knock=1.1, reacao='dano_pesado',
                       avanco=D3, arma_osso='espada', ponta=0.62, zoom=0.05, lento=14, smear=(24, 26), raio=0.9))
    # -------------------------------------------------------------- PANCADA DE ESCUDO com investida (0,5 m)
    DE = 0.5
    e_ant = K(B0, pes(B, (0.012, 0.0, 0), (-0.01, 0.08, 0), rl=(0, 0, 20), rr=(-8, 0, -24)),
              {'hips': {'l': (0.0, 0.05, -0.055), 'r': (0, 0, 20)}, 'spine': {'r': (16, 0, 16), 's': (1.04, 1.04, 0.92)}, 'chest': {'r': (4, 0, 9)},
               'head': {'r': (-10, 0, -14)}, 'emp.L': emp('escudo', (0.1, -0.06, 0.28), (0.5, -0.85, 0.1), (0, 0.15, 1), polo=(0.9, 0.3, -0.5), rel=None),
               'emp.R': emp('espada', (-0.18, 0.04, 0.3), (-0.4, 0.5, 0.75), (1, 0, 0), polo=(-0.9, 0.4, -0.3), rel=None)})
    e_hold = M(e_ant, hips={'l': (0, 0.006, -0.006)}, spine={'r': (2, 0, 2)})
    e_voa = K(B0, pes(B, (0.02, -DE * 0.7, 0.05), (-0.01, -DE * 0.2, 0.03), rl=(-10, 0, 0), rr=(24, 0, -10)),
              {'hips': {'l': (0.0, -DE * 0.6, -0.02), 'r': (0, 0, -16)}, 'spine': {'r': (14, 0, -12), 's': (0.96, 0.96, 1.06)}, 'chest': {'r': (4, 0, -8)},
               'head': {'r': (-6, 0, 6)}, 'emp.L': emp('escudo', (0.06, -0.2 - DE * 0.6, 0.3), (0.05, -1.0, 0.05), (0, 0.1, 1), polo=(0.9, 0.0, -0.5), rel=None),
               'emp.R': emp('espada', (-0.2, -DE * 0.5, 0.28), (-0.5, 0.4, 0.75), (1, 0, 0), polo=(-0.9, 0.4, -0.3), rel=None)})
    e_cont = K(B0, pes(B, (0.02, -DE - 0.04, 0.0), (-0.01, -DE + 0.12, 0.0), rl=(0, 0, 0), rr=(18, 0, -10)),
               {'hips': {'l': (0.0, -DE * 0.85, -0.065), 'r': (0, 0, -22)}, 'spine': {'r': (18, 0, -16), 's': (1.08, 1.08, 0.88)}, 'chest': {'r': (6, 0, -10)},
                'head': {'r': (-2, 0, 8)}, 'emp.L': emp('escudo', (0.04, -0.3 - DE * 0.85, 0.3), (-0.05, -1.0, 0.05), (0, 0.1, 1), polo=(0.9, -0.2, -0.5), rel=None),
                'emp.R': emp('espada', (-0.2, -DE * 0.85, 0.27), (-0.55, 0.4, 0.72), (1, 0, 0), polo=(-0.9, 0.4, -0.3), rel=None)})
    e_rec = M(e_cont, hips={'l': (0, 0.015, 0.02)}, spine={'r': (-6, 0, 4)})
    fimE = desloca(B0, -DE)
    KE = [(0, B0, 'io'), (7, e_ant, 'out2'), (10, e_hold, 'in'), (13, e_voa, 'lin'), (14, e_cont, 'out'), (24, e_rec, 'io'), (42, fimE, 'lin')]
    A['escudo'] = seq(KE, atraso={'hips': -2, 'spine': -1, 'head': 2}, ficha=ficha((0, 10), (11, 15), 14, (15, 42), 30, 6, 0.45, 'medio', knock=1.6, reacao='dano_pesado',
                      avanco=DE, arma_osso='escudo', ponta=0.0, zoom=0.03, smear=(11, 14)))
    # -------------------------------------------------------------- BLOQUEIO (sobe o escudo e segura) e tranco no escudo
    b_sobe = K(B0, pes(B, (0.02, -0.04, 0), (-0.01, 0.07, 0), rl=(0, 0, 14), rr=(0, 0, -22)),
               {'hips': {'l': (0, 0.015, -0.045), 'r': (0, 0, -6)}, 'spine': {'r': (10, 0, -4), 's': (1.02, 1.02, 0.96)}, 'chest': {'r': (4, 0, -4)},
                'head': {'r': (4, 0, 4)}, 'emp.L': emp('escudo', (0.08, -0.25, 0.31), (-0.05, -1.0, 0.12), (0, 0.15, 1), polo=(1.0, 0.0, -0.5), rel=None),
                'emp.R': emp('espada', (-0.17, 0.0, 0.3), (-0.3, 0.35, 0.88), (1, 0, 0), polo=(-0.9, 0.4, -0.3), rel=None)})
    b_resp = M(b_sobe, hips={'l': (0, 0, -0.006)}, chest={'s': (1.01, 1.01, 1.02)})
    A['bloqueio'] = seq([(0, B0, 'out'), (5, M(b_sobe, hips={'l': (0, 0, -0.012)}), 'mola'), (12, b_sobe, 'io'), (36, b_resp, 'io'), (60, b_sobe, 'lin')],
                        atraso={'head': 2}, ficha={'bloqueio': [5, 60]})
    b_choque = M(b_sobe, hips={'l': (0, 0.05, -0.02)}, spine={'r': (-8, 0, 2), 's': (1.06, 1.06, 0.9)}, head={'r': (-8, 0, 0)})
    b_choque = emp_off(b_choque, 'L', (0, 0.05, 0.0))
    A['bloqueio_choque'] = seq([(0, b_sobe, 'out'), (2, b_choque, 'lin'), (6, b_choque, 'out'), (20, b_sobe, 'lin')], atraso={'head': 2},
                               ficha=ficha((0, 0), (0, 2), 2, (2, 20), 12, 5, 0.3, 'medio'))
    # -------------------------------------------------------------- RECEPÇÃO do Prumo: guarda, olha, estica, pega (congela), crava, gira
    r_olha = M(B0, hips={'l': (0, 0.01, -0.03)}, spine={'r': (-6, 0, 0), 's': (1.03, 1.03, 0.95)}, head={'r': (-24, 0, 0)})
    r_estica = K(M(B0, hips={'l': (0, -0.01, 0.025)}, spine={'r': (-12, 0, 0), 's': (0.95, 0.95, 1.08)}, head={'r': (-26, 0, 0)}),
                 pes(B, (0.012, -0.03, 0.015), (-0.008, 0.035, 0.015), rl=(18, 0, 12), rr=(18, 0, -16)),
                 {'emp.L': emp('escudo', (0.18, -0.08, 0.4), (0.4, -0.8, 0.45), (0, 0.4, 1), polo=(0.9, 0.3, -0.4), rel=None),
                  'emp.R': emp('espada', (-0.21, -0.17, 0.5), (-0.2, -0.2, 0.96), (1, 0, 0), polo=(-1.0, 0.1, -0.1), rel=None)})
    r_pega = M(r_estica, spine={'s': (1.02, 1.02, 0.98)})
    d = (0.0, -0.7, -0.71)
    r_crava = K(B0, pes(B, (0.03, -0.1, 0), (-0.01, 0.06, 0), rl=(0, 0, 10), rr=(16, 0, -12)),
                {'hips': {'l': (0, -0.05, -0.08)}, 'spine': {'r': (26, 0, 0), 's': (1.1, 1.1, 0.8)}, 'chest': {'r': (10, 0, 0)}, 'head': {'r': (4, 0, 0)},
                 'emp.R': emp('espada', (-0.06, -0.24, 0.22), d, (1, 0, 0), polo=(-0.9, 0.0, -0.6), rel=None, reto=True),
                 'emp.L': emp('escudo', (0.2, -0.06, 0.28), (0.8, -0.5, 0.0), (0, 0.1, 1), polo=(0.9, 0.3, -0.5), rel=None)})
    r_gira = M(desloca(B0, -0.06), hips={'r': (0, 0, 30)}, spine={'r': (0, 0, 20)}, head={'r': (-8, 0, -20)})
    KR = [(0, B0, 'io'), (8, r_olha, 'io'), (14, r_estica, 'out'), (16, r_pega, 'lin'), (20, r_pega, 'in'), (22, r_crava, 'lin'), (30, r_crava, 'out'),
          (40, r_gira, 'io'), (56, desloca(B0, -0.06), 'lin')]
    A['recepcao'] = seq(KR, atraso={'head': 2}, ficha=ficha((0, 20), (20, 23), 22, (23, 56), 40, 6, 0.45, 'pesado', knock=0.9, reacao='dano_pesado',
                        avanco=0.06, arma_osso='espada', ponta=0.45, zoom=0.03, smear=(20, 22), raio=0.8))
    A['dano'] = dano(B, B0)
    A['queda'] = queda(B, B0)
    return A

# ================================================================== ARQUEIRA
def base_arqueira(B):
    return K(pes(B, (0.006, -0.035, 0), (-0.004, 0.04, 0), rl=(0, 0, 10), rr=(0, 0, -20)),
             {'hips': {'l': (0.006, 0, -0.008), 'r': (0, 0, -10)}, 'spine': {'r': (2, 0, 4)}, 'chest': {'r': (0, 0, 4)}, 'head': {'r': (-4, 0, 4)},
              'emp.L': emp('arco', (0.245, -0.11, 0.29), (0.36, -0.7, 0.6), (0.4, 0.5, 0.75), polo=(1.0, 0.3, -0.4)),
              'upperarm.R': {'r': (-6, -42, 0)}, 'forearm.R': {'r': (-22, 0, 0)}, 'hand.R': {'r': (0, 0, 10)},
              'flecha': {'s': (0.001, 0.001, 0.001)}})

def arqueira(B):
    A = {}
    BASE = base_arqueira(B)
    A['idle'] = respira(BASE, 140, 0.03, 3.0)
    A['anda'] = ciclo(B, BASE, 40, 0.27, 0.06, 0.02, sway=0.012, fs=0.56, incl=5, giro=7, braco=14, atraso={'head': 3})
    RUN = M(BASE, spine={'r': (12, 0, 0)})
    A['corre'] = ciclo(B, RUN, 26, 0.44, 0.1, 0.036, sway=0.016, fs=0.38, incl=14, giro=10, braco=30, atraso={'head': 3})

    B0 = norel(BASE)
    ARCO_MIRA = (0.02, -0.285, 0.41)
    def mira(dz=0.0, dy=0.0, tilt=(0.12, -0.04, 0.99), w=1.0):
        return emp('arco', (ARCO_MIRA[0], ARCO_MIRA[1] + dy, ARCO_MIRA[2] + dz), tilt, (0, -1, 0), polo=(0.9, 0.2, -0.5), rel=None, w=w, reto=True)
    def maoR(l, polo=(-0.5, 1.0, 0.2), w=1.0):
        return {'l': tuple(l), 'w': w, 'polo': polo}
    VIRA = {'hips': {'l': (0.0, 0.005, -0.02), 'r': (0, 0, -42)}, 'spine': {'r': (4, 0, -8)}, 'chest': {'r': (-2, 0, -4)}, 'head': {'r': (-4, 0, 46)}}
    PES_TIRO = pes(B, (0.02, -0.05, 0), (-0.02, 0.06, 0), rl=(0, 0, -20), rr=(0, 0, -60))
    def tiro(rapido=True):
        n_lev, n_pux, n_seg, n_sol = (5, 11, 13, 14) if rapido else (8, 26, 38, 38)
        lev = K(B0, PES_TIRO, VIRA, {'emp.L': mira(-0.03, 0.03), 'mao.R': maoR((0.02, -0.25, 0.41)), 'arco': {'puxa': 1.0, 'flex': 0.0},
                                     'flecha': {'s': (1, 1, 1)}})
        pux = K(lev, {'emp.L': mira(), 'mao.R': maoR((0.03, -0.07, 0.42)), 'arco': {'puxa': 1.0, 'flex': 16.0 if rapido else 26.0},
                      'chest': {'r': (-4, 0, -6), 's': (1.03, 1.03, 1.04)}, 'spine': {'r': (0, 0, -10)}, 'hips': {'l': (0.0, 0.012, -0.024), 'r': (0, 0, -44)}})
        if not rapido:
            pux = K(pux, pes(B, (0.03, -0.07, 0), (-0.03, 0.08, 0), rl=(0, 0, -20), rr=(0, 0, -64)),
                    {'hips': {'l': (0.0, 0.02, -0.04), 'r': (0, 0, -46)}, 'spine': {'r': (-6, 0, -12), 's': (1.0, 1.0, 1.04)}, 'chest': {'r': (-6, 0, -6), 's': (1.05, 1.05, 1.05)}})
        sol = K(pux, {'emp.L': mira(0.02, -0.015, (0.2, -0.35, 0.92)), 'mao.R': maoR((-0.05, 0.0, 0.44)), 'arco': {'puxa': 0.0, 'flex': -4.0},
                      'flecha': {'s': (0.001, 0.001, 0.001)}, 'chest': {'r': (-8, 0, -4), 's': (1.0, 1.0, 1.0)}, 'head': {'r': (-10, 0, 44)},
                      'hips': {'l': (0.0, 0.02 if rapido else 0.05, -0.02), 'r': (0, 0, -40)}})
        vib = K(sol, {'arco': {'puxa': 0.0, 'flex': 3.0}, 'emp.L': mira(0.01, -0.01, (0.16, -0.2, 0.96))})
        fim = K(sol, {'emp.L': mira(-0.01, 0.0), 'mao.R': maoR((-0.04, -0.05, 0.36), w=0.6), 'arco': {'puxa': 0.0, 'flex': 0.0}, 'head': {'r': (-4, 0, 40)}})
        keys = [(0, B0, 'io'), (n_lev, lev, 'io'), (n_pux, pux, 'out')]
        if rapido:
            keys += [(n_seg, M(pux, chest={'s': (1.01, 1.01, 1.01)}), 'lin'), (n_sol, sol, 'out'), (n_sol + 3, vib, 'mola'), (n_sol + 10, fim, 'io'), (n_sol + 24, B0, 'lin')]
        else:
            # pausa no pico com tremor (o arco range), solta com recuo grande e um passo atrás
            for i, f in enumerate(range(n_pux + 2, n_seg, 2)):
                keys.append((f, treme(pux, 0.003 * (1 if i % 2 else -1)), 'lin'))
            keys += [(n_sol, sol, 'out'), (n_sol + 4, vib, 'mola'), (n_sol + 14, M(fim, hips={'l': (0, 0.02, -0.01)}), 'io'), (n_sol + 30, B0, 'lin')]
        return keys
    K1 = tiro(True)
    A['ataque1'] = seq(K1, atraso={'head': 2}, ficha=ficha((0, 13), (13, 15), 14, (15, 38), 22, 2, 0.12, 'leve', knock=0.25, reacao='dano',
                       arma_osso='arco', ponta=0.0, projetil={'tipo': 'flecha', 'vel': 14.0, 'materia': 'resina'}, smear=None))
    K2 = [(f, p_, e) for (f, p_, e) in tiro(True)]
    # 2º tiro: mais curto e com meio passo para o lado (ritmo curto-curto-longo)
    K2 = [(0, B0, 'io'), (4, desloca(K2[1][1], 0.0, -0.03), 'io'), (9, desloca(K2[2][1], 0.0, -0.03), 'out'), (10, desloca(K2[3][1], 0.0, -0.03), 'lin'),
          (11, desloca(K2[4][1], 0.0, -0.03), 'out'), (14, desloca(K2[5][1], 0.0, -0.03), 'mola'), (21, desloca(K2[6][1], 0.0, -0.03), 'io'), (34, B0, 'lin')]
    A['ataque2'] = seq(K2, atraso={'head': 2}, ficha=ficha((0, 10), (10, 12), 11, (12, 34), 18, 2, 0.12, 'leve', knock=0.25, reacao='dano',
                       arma_osso='arco', ponta=0.0, projetil={'tipo': 'flecha', 'vel': 14.0, 'materia': 'agua'}))
    K3 = tiro(False)
    A['ataque3'] = seq(K3, atraso={'head': 2}, ficha=ficha((0, 38), (38, 40), 38, (40, 68), 54, 6, 0.5, 'pesado', knock=1.4, reacao='dano_pesado',
                       arma_osso='arco', ponta=0.0, zoom=0.04, lento=10, projetil={'tipo': 'flecha_carregada', 'vel': 22.0, 'materia': 'resina', 'carga': [8, 38]}))
    A['tiro_carregado'] = A['ataque3']
    est = estica_pes(B, B0, {'mao.R': maoR((-0.08, -0.12, 0.6), polo=(-0.8, 0.3, -0.3)), 'emp.L': emp('arco', (0.18, -0.06, 0.3), (0.3, -0.7, 0.65), (0.4, 0.5, 0.75), polo=(0.9, 0.4, -0.4), rel=None)})
    cr = K(B0, pes(B, (0.03, -0.1, 0), (-0.01, 0.06, 0), rl=(0, 0, 10), rr=(16, 0, -12)),
           {'hips': {'l': (0, -0.05, -0.08)}, 'spine': {'r': (24, 0, 0), 's': (1.1, 1.1, 0.82)}, 'chest': {'r': (10, 0, 0)}, 'head': {'r': (4, 0, 0)},
            'mao.R': maoR((-0.06, -0.24, 0.12), polo=(-0.8, 0.3, -0.6)),
            'emp.L': emp('arco', (0.2, -0.04, 0.3), (0.6, -0.5, 0.62), (0.4, 0.5, 0.75), polo=(0.9, 0.4, -0.4), rel=None)})
    A['recepcao'] = recepcao(B, B0, est, cr, ficha_kw={'arma_osso': 'prop'})
    A['dano'] = dano(B, B0)
    A['queda'] = queda(B, B0)
    return A

# ================================================================== MAGA
def base_maga(B):
    return K(pes(B, (0.004, -0.015, 0), (-0.004, 0.02, 0), rl=(0, 0, 8), rr=(0, 0, -10)),
             {'hips': {'l': (0, 0, -0.006), 'r': (0, 0, 6)}, 'spine': {'r': (1, 0, -2)}, 'chest': {'r': (-2, 0, -4)}, 'head': {'r': (-4, 0, 6)},
              'emp.R': emp('cajado', (-0.17, -0.085, 0.26), (-0.06, -0.1, 0.99), (0, -1, 0), polo=(-0.9, 0.4, -0.5)),
              'upperarm.L': {'r': (-18, 26, 0)}, 'forearm.L': {'r': (-55, 0, 0)}, 'hand.L': {'r': (0, 20, 0)}})

def maga(B):
    A = {}
    BASE = base_maga(B)
    A['idle'] = respira(BASE, 160, 0.03, 2.5)
    A['anda'] = ciclo(B, BASE, 42, 0.24, 0.05, 0.016, sway=0.01, fs=0.56, incl=4, giro=6, atraso={'head': 3})
    RUN = M(BASE, spine={'r': (10, 0, 0)})
    A['corre'] = ciclo(B, RUN, 28, 0.4, 0.09, 0.034, sway=0.016, fs=0.38, incl=12, giro=8, atraso={'head': 3})

    B0 = norel(BASE)
    def caj(p_, d, up=(0, -1, 0), polo=(-0.9, 0.4, -0.5), reto=False):
        return emp('cajado', p_, d, up, polo=polo, rel=None, reto=reto)
    LIVRE = {'upperarm.L': {'r': (-18, 26, 0)}, 'forearm.L': {'r': (-55, 0, 0)}}
    # 1) ESTALO: recolhe o cajado (o cristal acende), estoca para a frente, recuo do corpo
    m1_ant = K(B0, pes(B, (0.006, -0.02, 0), (-0.006, 0.05, 0), rl=(0, 0, 10), rr=(0, 0, -20)),
               {'hips': {'l': (0, 0.02, -0.02), 'r': (0, 0, -16)}, 'spine': {'r': (-6, 0, -10)}, 'chest': {'r': (-6, 0, -8), 's': (1.03, 1.03, 1.03)},
                'head': {'r': (-6, 0, 14)}, 'emp.R': caj((-0.18, 0.04, 0.36), (-0.2, 0.55, 0.8)), 'upperarm.L': {'r': (-50, 20, 0)}, 'forearm.L': {'r': (-40, 0, 0)}})
    m1_sol = K(B0, pes(B, (0.006, -0.08, 0), (-0.006, 0.05, 0), rl=(0, 0, 10), rr=(10, 0, -16)),
               {'hips': {'l': (0, -0.04, -0.035), 'r': (0, 0, 10)}, 'spine': {'r': (12, 0, 8), 's': (1.05, 1.05, 0.92)}, 'chest': {'r': (4, 0, 4)},
                'head': {'r': (-2, 0, -6)}, 'emp.R': caj((-0.07, -0.25, 0.37), (0.02, -0.92, 0.38)), 'upperarm.L': {'r': (10, 30, 0)}, 'forearm.L': {'r': (-30, 0, 0)}})
    m1_rec = K(m1_sol, {'hips': {'l': (0, -0.02, -0.025)}, 'spine': {'r': (2, 0, 4)}, 'chest': {'r': (-4, 0, 2)}, 'head': {'r': (-8, 0, -4)},
                        'emp.R': caj((-0.11, -0.2, 0.42), (-0.05, -0.55, 0.83))})
    K1 = [(0, B0, 'io'), (8, m1_ant, 'in2'), (10, m1_sol, 'out'), (14, m1_rec, 'mola'), (32, desloca(B0, -0.04), 'lin')]
    A['ataque1'] = seq(K1, atraso={'head': 2}, ficha=ficha((0, 8), (8, 11), 10, (11, 32), 18, 3, 0.2, 'leve', knock=0.3, reacao='dano', avanco=0.04,
                       arma_osso='cristal', ponta=0.0, projetil={'tipo': 'estalo', 'vel': 18.0}, cor='9ee8ff'))
    # 2) VARREDURA do cajado da direita para a esquerda (arco largo), solta um leque de faíscas
    p0 = desloca(amostra(K1, 18), 0.04)
    m2_ant = K(p0, {'hips': {'l': (0, 0.0, -0.02), 'r': (0, 0, -22)}, 'spine': {'r': (2, 0, -18)}, 'chest': {'r': (-2, 0, -10)}, 'head': {'r': (-4, 0, 20)},
                    'emp.R': caj((-0.2, -0.02, 0.33), (-0.9, 0.2, 0.4), up=(0, 0, 1))})
    m2_sm = K(p0, {'hips': {'l': (0, -0.03, -0.03), 'r': (0, 0, 0)}, 'spine': {'r': (8, 0, 0)}, 'emp.R': caj((-0.12, -0.2, 0.33), (-0.5, -0.85, 0.15), up=(0, 0, 1)),
                   'cajado': {'sl': (1, 1.25, 1)}})
    m2_cont = K(p0, pes(B, (0.006, -0.06, 0), (-0.006, 0.0, 0), rl=(10, 0, 16), rr=(0, 0, -10)),
                {'hips': {'l': (0, -0.05, -0.04), 'r': (0, 0, 18)}, 'spine': {'r': (10, 0, 16), 's': (1.05, 1.05, 0.92)}, 'chest': {'r': (2, 0, 6)},
                 'head': {'r': (-2, 0, -12)}, 'emp.R': caj((0.02, -0.25, 0.32), (0.4, -0.9, 0.1), up=(0, 0, 1), polo=(-0.6, -0.4, -0.6))})
    m2_seg = K(m2_cont, {'hips': {'r': (0, 0, 26)}, 'spine': {'r': (8, 0, 22)}, 'emp.R': caj((0.08, -0.19, 0.33), (0.9, -0.3, 0.2), up=(0, 0, 1), polo=(-0.6, -0.4, -0.6))})
    K2 = [(0, p0, 'io'), (6, m2_ant, 'in2'), (7, m2_sm, 'lin'), (8, m2_cont, 'out'), (18, m2_seg, 'io'), (34, desloca(B0, -0.05), 'lin')]
    A['ataque2'] = seq(K2, atraso={'head': 2}, ficha=ficha((0, 6), (6, 9), 8, (9, 34), 18, 3, 0.22, 'leve', knock=0.35, reacao='dano', avanco=0.05,
                       arma_osso='cristal', ponta=0.0, smear=(6, 8), raio=0.6, cor='9ee8ff'))
    # 3) CONJURAÇÃO: ergue o cajado com as duas mãos (o manto infla, o chapéu sacode), segura no pico, crava à frente
    p0 = desloca(amostra(K2, 18), 0.05)
    m3_sobe = K(B0, pes(B, (0.02, -0.03, 0), (-0.02, 0.05, 0), rl=(0, 0, 12), rr=(0, 0, -14)),
                {'hips': {'l': (0, 0.015, 0.0)}, 'spine': {'r': (-12, 0, 0), 's': (0.96, 0.96, 1.06)}, 'chest': {'r': (-10, 0, 0), 's': (1.04, 1.04, 1.04)},
                 'head': {'r': (-16, 0, 0)}, 'emp.R': caj((-0.1, -0.07, 0.52), (0.05, 0.12, 0.99), reto=True, polo=(-0.9, 0.2, -0.2)),
                 'mao.L': {'osso': 'cajado', 'g': -0.06, 'w': 1.0, 'polo': (0.9, 0.2, -0.3)}, 'manto': {'s': (1.15, 1.15, 1.0)}})
    m3_pico = M(m3_sobe, hips={'l': (0, 0, 0.012)}, spine={'r': (-4, 0, 0)}, chest={'s': (1.02, 1.02, 1.03)}, manto={'s': (1.08, 1.08, 1.0)})
    m3_pico = K(m3_pico, pes(B, (0.02, -0.03, 0.012), (-0.02, 0.05, 0.012), rl=(16, 0, 12), rr=(16, 0, -14)))
    m3_sm = K(B0, pes(B, (0.02, -0.12, 0), (-0.02, 0.05, 0), rl=(0, 0, 10), rr=(0, 0, -14)),
              {'hips': {'l': (0, -0.06, -0.03)}, 'spine': {'r': (14, 0, 0)}, 'chest': {'r': (6, 0, 0)}, 'head': {'r': (-6, 0, 0)},
               'emp.R': caj((-0.08, -0.2, 0.44), (0.0, -0.8, 0.6), reto=True, polo=(-0.9, 0.2, -0.4)), 'cajado': {'sl': (1, 1.3, 1)},
               'mao.L': {'osso': 'cajado', 'g': -0.06, 'w': 1.0, 'polo': (0.9, 0.2, -0.4)}})
    m3_cont = K(B0, pes(B, (0.02, -0.15, 0), (-0.02, 0.06, 0), rl=(0, 0, 10), rr=(16, 0, -12)),
                {'hips': {'l': (0, -0.08, -0.075)}, 'spine': {'r': (26, 0, 0), 's': (1.1, 1.1, 0.85)}, 'chest': {'r': (10, 0, 0)}, 'head': {'r': (2, 0, 0)},
                 'emp.R': caj((-0.05, -0.27, 0.24), (0.02, -0.62, -0.78), reto=True, polo=(-0.9, 0.0, -0.6)),
                 'mao.L': {'osso': 'cajado', 'g': -0.06, 'w': 1.0, 'polo': (0.9, 0.0, -0.6)}, 'manto': {'s': (1.1, 1.1, 0.95)}})
    m3_seg = M(m3_cont, hips={'l': (0, 0, 0.015)}, spine={'r': (-5, 0, 0), 's': (0.97, 0.97, 1.05)}, head={'r': (-10, 0, 0)})
    m3_seg = K(m3_seg, {'mao.L': {'osso': 'cajado', 'g': -0.06, 'w': 0.0}})
    K3 = [(0, p0, 'io'), (20, m3_sobe, 'out'), (24, m3_pico, 'io')]
    for i, f in enumerate(range(26, 34, 2)):
        K3.append((f, treme(m3_pico, 0.003 * (1 if i % 2 else -1)), 'lin'))
    K3 += [(34, m3_pico, 'in'), (35, m3_sm, 'lin'), (36, m3_cont, 'lin'), (40, M(m3_cont, hips={'l': (0, 0, 0.008)}), 'out'), (50, m3_seg, 'io'), (66, desloca(B0, -0.1), 'lin')]
    A['ataque3'] = seq(K3, atraso={'head': 3, 'chest': 1}, ficha=ficha((0, 34), (34, 37), 36, (37, 66), 52, 8, 0.6, 'pesado', knock=1.4, reacao='dano_pesado',
                       avanco=0.1, arma_osso='cristal', ponta=0.0, zoom=0.05, lento=12, smear=(34, 36), raio=1.1, cor='9ee8ff',
                       projetil={'tipo': 'corrente', 'carga': [0, 34]}))
    est = estica_pes(B, B0, {'upperarm.L': {'r': (-120, 20, 0)}, 'forearm.L': {'r': (-20, 0, 0)}, 'emp.R': caj((-0.17, -0.08, 0.3), (-0.1, -0.2, 0.97))})
    cr = K(B0, pes(B, (0.03, -0.1, 0), (-0.01, 0.06, 0), rl=(0, 0, 10), rr=(16, 0, -12)),
           {'hips': {'l': (0, -0.05, -0.08)}, 'spine': {'r': (24, 0, 0), 's': (1.1, 1.1, 0.82)}, 'chest': {'r': (10, 0, 0)}, 'head': {'r': (4, 0, 0)},
            'emp.R': caj((-0.06, -0.25, 0.24), (0.02, -0.62, -0.78), reto=True, polo=(-0.9, 0.0, -0.6)), 'upperarm.L': {'r': (-10, 40, 0)}})
    A['recepcao'] = recepcao(B, B0, est, cr, ficha_kw={'arma_osso': 'cristal', 'cor': '9ee8ff'})
    A['dano'] = dano(B, B0)
    A['queda'] = queda(B, B0)
    return A

# ================================================================== CLÉRIGO
def base_clerigo(B):
    return K(pes(B, (0.012, -0.02, 0), (-0.01, 0.03, 0), rl=(0, 0, 14), rr=(0, 0, -16)),
             {'hips': {'l': (0, 0, -0.014), 'r': (0, 0, -4)}, 'spine': {'r': (-3, 0, 2)}, 'chest': {'r': (-2, 0, 2)}, 'head': {'r': (-6, 0, -2)},
              'emp.R': emp('maca', (-0.16, -0.1, 0.27), (-0.12, -0.3, 0.95), (1, 0, 0), polo=(-0.9, 0.3, -0.6)),
              'emp.L': emp('lanterna', (0.15, -0.14, 0.33), (0, 0, -1), (0, -1, 0), polo=(0.9, 0.3, -0.6))})

def clerigo(B):
    A = {}
    BASE = base_clerigo(B)
    A['idle'] = respira(BASE, 150, 0.04, 2.5)
    A['anda'] = ciclo(B, BASE, 46, 0.24, 0.045, 0.022, sway=0.018, fs=0.56, incl=3, giro=8, achata=0.05, atraso={'head': 3})
    RUN = M(BASE, spine={'r': (10, 0, 0)})
    A['corre'] = ciclo(B, RUN, 30, 0.38, 0.08, 0.04, sway=0.022, fs=0.38, incl=12, giro=10, achata=0.08, atraso={'head': 3})

    B0 = norel(BASE)
    def mc(p_, d, up=(1, 0, 0), polo=(-0.9, 0.3, -0.5), reto=True):
        return emp('maca', p_, d, up, polo=polo, rel=None, reto=reto)
    def lt(p_, polo=(0.9, 0.3, -0.6)):
        return emp('lanterna', p_, (0, 0, -1), (0, -1, 0), polo=polo, rel=None)
    LT0 = lt((0.15, -0.14, 0.33))
    # 1) MARRETADA diagonal: maça sobe atrás do ombro (a cabeça atrasa por inércia), desce esmagando à frente
    c1_ant = K(B0, pes(B, (0.012, -0.02, 0), (-0.01, 0.06, 0), rl=(0, 0, 16), rr=(0, 0, -20)),
               {'hips': {'l': (0, 0.025, -0.02), 'r': (0, 0, -16)}, 'spine': {'r': (-8, 0, -12), 's': (0.98, 0.98, 1.04)}, 'chest': {'r': (-6, 0, -10)},
                'head': {'r': (-8, 0, 12)}, 'emp.R': mc((-0.17, 0.05, 0.46), (-0.25, 0.55, 0.8), polo=(-0.9, 0.3, -0.2)), 'emp.L': lt((0.17, -0.1, 0.36))})
    c1_topo = M(c1_ant, hips={'l': (0, 0.005, 0.006)}, spine={'r': (-3, 0, 0)})
    D1 = 0.2
    c1_ant = K(c1_ant, pes(B, (0.012, -0.02, 0), (-0.01, 0.08, 0), rl=(0, 0, 16), rr=(-8, 0, -20)), {'hips': {'l': (0, 0.045, -0.025), 'r': (0, 0, -18)}})
    c1_topo = M(c1_ant, hips={'l': (0, 0.008, 0.006)}, spine={'r': (-3, 0, -2)})
    c1_sm = K(B0, pes(B, (0.03, -0.02 - D1 * 0.75, 0.04), (-0.01, 0.08, 0), rl=(-12, 0, 10), rr=(16, 0, -16)),
              {'hips': {'l': (0, -D1 * 0.45, -0.04), 'r': (0, 0, 0)}, 'spine': {'r': (12, 0, 0)}, 'chest': {'r': (4, 0, 0)}, 'head': {'r': (-6, 0, 0)},
               'emp.R': mc((-0.12, -0.17, 0.44), (-0.05, -0.85, 0.5), polo=(-0.9, 0.2, -0.4)), 'maca': {'sl': (1, 1.25, 1)}, 'emp.L': lt((0.19, -0.04, 0.3))})
    c1_cont = K(B0, pes(B, (0.035, -0.02 - D1, 0), (-0.01, 0.08, 0), rl=(0, 0, 10), rr=(24, 0, -12)),
                {'hips': {'l': (0, -D1 * 0.72, -0.09), 'r': (0, 0, 8)}, 'spine': {'r': (26, 0, 6), 's': (1.1, 1.1, 0.85)}, 'chest': {'r': (10, 0, 4)},
                 'head': {'r': (4, 0, -4)}, 'emp.R': mc((-0.04, -0.27 - D1 * 0.72, 0.24), (0.15, -0.72, -0.68), polo=(-0.9, 0.0, -0.6)), 'emp.L': lt((0.2, -0.02 - D1 * 0.6, 0.28))})
    c1_seg = M(c1_cont, hips={'l': (0, 0, -0.008)}, spine={'r': (4, 0, 0)})
    c1_seg = K(c1_seg, {'emp.R': mc((0.0, -0.26 - D1 * 0.72, 0.2), (0.35, -0.55, -0.76), polo=(-0.9, 0.0, -0.6))})
    c1_ergue = K(c1_seg, {'hips': {'l': (0, -D1 * 0.8, -0.03), 'r': (0, 0, -4)}, 'spine': {'r': (4, 0, -4), 's': (1, 1, 1)}, 'chest': {'r': (-2, 0, -2)}, 'head': {'r': (-10, 0, 6)},
                          'emp.R': mc((-0.15, -0.14 - D1 * 0.8, 0.32), (-0.1, -0.3, 0.95), polo=(-0.9, 0.3, -0.5))})
    c1_puxa = pe_m(M(desloca(B0, -D1), hips={'l': (0, 0.01, -0.02)}), 'R', dy=D1 * 0.5, dz=0.03, r=(14, 0, -16))
    # r1: sobe em 9, SEGURA no alto 5 quadros (a cabeça da maça atrasa), passo e contato esmagador no q16
    K1 = [(0, B0, 'io'), (9, c1_ant, 'out2'), (14, c1_topo, 'in'), (15, c1_sm, 'lin'), (16, c1_cont, 'out'), (24, c1_seg, 'io'), (33, c1_ergue, 'io'),
          (40, c1_puxa, 'io'), (50, desloca(B0, -D1), 'lin')]
    A['ataque1'] = seq(K1, atraso=dict(LIDERA, head=3), ficha=ficha((0, 15), (15, 17), 16, (17, 50), 28, 7, 0.4, 'medio', knock=0.6, reacao='dano_pesado',
                       avanco=D1, arma_osso='maca_cabeca', ponta=0.1, zoom=0.025, smear=(14, 16)))
    # 2) REVÉS SUBINDO da esquerda baixa para a direita alta
    p0 = desloca(amostra(K1, 28), D1)
    c2_ant = K(p0, {'hips': {'l': (0, -0.02, -0.05), 'r': (0, 0, 24)}, 'spine': {'r': (16, 0, 20)}, 'chest': {'r': (6, 0, 10)}, 'head': {'r': (-4, 0, -16)},
                    'emp.R': mc((0.1, -0.16, 0.17), (0.7, -0.3, -0.65), polo=(-0.5, -0.5, -0.7), reto=False), 'emp.L': lt((0.2, 0.0, 0.3))})
    c2_sm = K(p0, {'hips': {'l': (0, -0.05, -0.03), 'r': (0, 0, 4)}, 'spine': {'r': (6, 0, 2)}, 'emp.R': mc((-0.02, -0.25, 0.28), (0.1, -0.95, 0.25), polo=(-0.8, -0.2, -0.6), reto=False),
                   'maca': {'sl': (1, 1.25, 1)}})
    c2_cont = K(p0, pes(B, (0.012, -0.03, 0), (-0.03, -0.06, 0), rl=(10, 0, 14), rr=(0, 0, -20)),
                {'hips': {'l': (-0.01, -0.07, -0.03), 'r': (0, 0, -18)}, 'spine': {'r': (-4, 0, -14), 's': (0.95, 0.95, 1.07)}, 'chest': {'r': (-6, 0, -8)},
                 'head': {'r': (-10, 0, 10)}, 'emp.R': mc((-0.14, -0.22, 0.4), (-0.45, -0.55, 0.7), polo=(-0.9, 0.2, -0.4), reto=False)})
    c2_seg = K(c2_cont, {'hips': {'r': (0, 0, -24)}, 'spine': {'r': (-6, 0, -18)}, 'emp.R': mc((-0.2, -0.08, 0.45), (-0.55, 0.2, 0.8), polo=(-0.9, 0.3, -0.3), reto=False)})
    D2 = 0.06
    c2_hold = M(c2_ant, hips={'l': (0, 0.006, -0.006)}, spine={'r': (2, 0, 3)})
    K2 = [(0, p0, 'io'), (6, c2_ant, 'out2'), (9, c2_hold, 'in'), (11, c2_sm, 'lin'), (12, c2_cont, 'out'), (20, c2_seg, 'io'), (38, desloca(B0, -D2), 'lin')]
    A['ataque2'] = seq(K2, atraso=dict(LIDERA, head=3), ficha=ficha((0, 11), (11, 13), 12, (13, 38), 22, 6, 0.38, 'medio', knock=0.6, reacao='dano_pesado',
                       avanco=D2, arma_osso='maca_cabeca', ponta=0.1, zoom=0.02, smear=(10, 12)))
    # 3) BÊNÇÃO + ESMAGAR: ergue a lanterna sagrada (luz), recolhe a maça, crava no chão e consagra
    p0 = desloca(amostra(K2, 22), D2)
    c3_ben = K(B0, pes(B, (0.015, -0.02, 0), (-0.012, 0.05, 0), rl=(0, 0, 14), rr=(0, 0, -16)),
               {'hips': {'l': (0, 0.01, 0.0)}, 'spine': {'r': (-10, 0, 4), 's': (0.97, 0.97, 1.05)}, 'chest': {'r': (-8, 0, 4), 's': (1.04, 1.04, 1.04)},
                'head': {'r': (-18, 0, -8)}, 'emp.L': lt((0.17, -0.15, 0.55), polo=(1.0, 0.1, -0.1)),
                'emp.R': mc((-0.17, -0.06, 0.3), (-0.2, -0.2, 0.96), polo=(-0.9, 0.3, -0.5))})
    c3_ben2 = M(c3_ben, hips={'l': (0, 0, 0.008)}, chest={'s': (1.02, 1.02, 1.02)})
    c3_carga = K(c3_ben2, {'hips': {'l': (0, 0.025, -0.01), 'r': (0, 0, -14)}, 'spine': {'r': (-10, 0, -10)}, 'chest': {'r': (-6, 0, -8)},
                           'emp.R': mc((-0.17, 0.06, 0.47), (-0.2, 0.6, 0.78), polo=(-0.9, 0.3, -0.2)), 'emp.L': lt((0.15, -0.12, 0.45))})
    c3_sm = K(c1_sm, {'emp.L': lt((0.2, -0.05, 0.35))})
    c3_cont = K(B0, pes(B, (0.035, -0.15, 0), (-0.015, 0.06, 0), rl=(0, 0, 10), rr=(18, 0, -12)),
                {'hips': {'l': (0, -0.09, -0.09), 'r': (0, 0, 2)}, 'spine': {'r': (30, 0, 0), 's': (1.12, 1.12, 0.82)}, 'chest': {'r': (12, 0, 0)},
                 'head': {'r': (6, 0, 0)}, 'emp.R': mc((-0.05, -0.26, 0.17), (0.05, -0.6, -0.8), polo=(-0.9, 0.0, -0.6)), 'emp.L': lt((0.21, -0.03, 0.3))})
    c3_tr = M(c3_cont, hips={'l': (0, 0, 0.012)}, spine={'r': (-4, 0, 0), 's': (0.97, 0.97, 1.05)})
    c3_seg = M(c3_cont, hips={'l': (0, 0, 0.02)}, spine={'r': (-8, 0, 0)}, head={'r': (-14, 0, 0)})
    D3 = 0.3
    c3_carga = K(c3_carga, pes(B, (0.015, -0.02, 0), (-0.012, 0.08, 0), rl=(0, 0, 14), rr=(-8, 0, -16)), {'hips': {'l': (0, 0.05, -0.005), 'r': (0, 0, -14)}})
    c3_sm = pe_m(quadril(c3_sm, (0, -D3 * 0.45 + 0.04, 0)), 'L', dy=-D3 * 0.75 + 0.1, dz=0.04)
    c3_cont = pe_m(quadril(c3_cont, (0, -D3 * 0.7 + 0.09, -0.01)), 'L', dy=-D3 + 0.15)
    c3_cont = emp_off(c3_cont, 'R', (0, -D3 * 0.7, 0.04)); c3_cont = emp_off(c3_cont, 'L', (0, -D3 * 0.6, 0))
    c3_tr = M(c3_cont, hips={'l': (0, 0, 0.012)}, spine={'r': (-4, 0, 0), 's': (0.97, 0.97, 1.05)})
    c3_seg = M(c3_cont, hips={'l': (0, 0, 0.02)}, spine={'r': (-8, 0, 0)}, head={'r': (-14, 0, 0)})
    c3_puxa = pe_m(M(desloca(B0, -D3), hips={'l': (0, 0.012, -0.025)}), 'R', dy=D3 * 0.5, dz=0.035, r=(16, 0, -16))
    # r1: a carga SEGURA 10 quadros no alto (luz sagrada crescendo), passo grande e esmaga no q34
    K3 = [(0, p0, 'io'), (12, c3_ben, 'out'), (18, c3_ben2, 'io'), (23, c3_carga, 'out'), (28, M(c3_carga, spine={'r': (-3, 0, 0)}), 'io'),
          (31, treme(M(c3_carga, spine={'r': (-3, 0, 0)}), 0.005), 'lin'), (32, M(c3_carga, spine={'r': (-2, 0, 0)}), 'in'), (33, c3_sm, 'lin'),
          (34, c3_cont, 'lin'), (37, c3_tr, 'out'), (48, c3_seg, 'io'), (58, c3_puxa, 'io'), (70, desloca(B0, -D3), 'lin')]
    A['ataque3'] = seq(K3, atraso=dict(LIDERA, head=3), ficha=ficha((0, 33), (33, 35), 34, (35, 70), 56, 9, 0.62, 'pesado', knock=1.2, reacao='dano_pesado',
                       avanco=D3, arma_osso='maca_cabeca', ponta=0.1, zoom=0.05, lento=14, smear=(32, 34), raio=1.2, cor='ffe4a0',
                       projetil={'tipo': 'consagra', 'bencao': [6, 24]}))
    A['bencao'] = seq([(0, B0, 'io'), (14, c3_ben, 'out'), (22, c3_ben2, 'io'), (30, c3_ben, 'io'), (44, B0, 'lin')], atraso={'head': 3},
                      ficha=ficha((0, 14), (14, 30), 16, (30, 44), 30, 0, 0.1, 'leve', reacao='cura', cor='ffe4a0'))
    est = estica_pes(B, B0, {'emp.L': lt((0.17, -0.15, 0.55), polo=(1.0, 0.1, -0.1)), 'emp.R': mc((-0.17, -0.06, 0.3), (-0.2, -0.2, 0.96), polo=(-0.9, 0.3, -0.5))})
    cr = K(c1_cont, {})
    A['recepcao'] = recepcao(B, B0, est, cr, ficha_kw={'arma_osso': 'maca_cabeca', 'cor': 'ffe4a0'})
    A['dano'] = dano(B, B0)
    A['queda'] = queda(B, B0)
    return A


# ================================================================== INIMIGOS
def carnical(B):
    A = {}
    BASE = K(pes(B, (0.01, -0.02, 0), (-0.01, 0.04, 0), rl=(0, 0, 14), rr=(0, 0, -18)),
             {'hips': {'l': (0, 0.02, -0.035), 'r': (8, 0, -4)}, 'spine': {'r': (22, 0, 4)}, 'chest': {'r': (16, 0, 2)}, 'neck': {'r': (-10, 0, 0)},
              'head': {'r': (-26, 0, 8)}, 'mandibula': {'r': (10, 0, 0)},
              'upperarm.L': {'r': (-34, 16, 0)}, 'forearm.L': {'r': (-30, 0, 0)}, 'hand.L': {'r': (-10, 0, 0)},
              'upperarm.R': {'r': (-26, -16, 0)}, 'forearm.R': {'r': (-38, 0, 0)}, 'hand.R': {'r': (-10, 0, 0)}})
    a = M(BASE, chest={'s': (1.03, 1.03, 1.04)}, spine={'r': (-3, 0, 2)}, head={'r': (-4, 0, -6)}, mandibula={'r': (6, 0, 0)}, hips={'l': (0, 0, 0.006)})
    b = M(BASE, spine={'r': (3, 0, -2)}, head={'r': (6, 0, 10)}, mandibula={'r': (-4, 0, 0)}, hips={'l': (0, 0, -0.006)})
    tic = M(BASE, head={'r': (0, 14, -16)}, mandibula={'r': (14, 0, 0)})
    A['idle'] = seq([(0, BASE, 'io'), (36, a, 'io'), (60, b, 'io'), (66, tic, 'snap'), (70, b, 'out'), (96, BASE, 'lin')], atraso={'head': 4, 'mandibula': 3}, loop=True)
    def manca(pose, p, lowk):
        return M(pose, head={'r': (0, 8 * math.sin(2 * math.pi * p), 0)}, mandibula={'r': (6 * math.sin(4 * math.pi * p), 0, 0)})
    A['anda'] = ciclo(B, BASE, 52, 0.2, 0.04, 0.03, sway=0.022, fs=0.6, incl=6, giro=10, braco=12, achata=0.06, extra=manca, atraso={'head': 4, 'hand.L': 3, 'hand.R': 3})
    A['corre'] = ciclo(B, M(BASE, spine={'r': (12, 0, 0)}), 30, 0.36, 0.08, 0.04, sway=0.02, fs=0.4, incl=14, giro=10, braco=26, achata=0.08, atraso={'head': 3})
    tel = M(BASE, hips={'l': (0, 0.04, -0.01)}, spine={'r': (-26, 0, 0), 's': (0.96, 0.96, 1.06)}, chest={'r': (-12, 0, 0)}, head={'r': (-10, 0, 0)},
            mandibula={'r': (30, 0, 0)}, upperarm_L={'r': (-120, 30, 0)}, forearm_L={'r': (-40, 0, 0)}, upperarm_R={'r': (-120, -30, 0)}, forearm_R={'r': (-40, 0, 0)},
            hand_L={'r': (-30, 0, 0)}, hand_R={'r': (-30, 0, 0)})
    A['telegrafa'] = seq([(0, BASE, 'io'), (14, tel, 'out')] + [(f, treme(tel, 0.004 * (1 if i % 2 else -1)), 'lin') for i, f in enumerate(range(16, 26, 2))] + [(26, tel, 'lin')],
                         atraso={'head': 2}, ficha={'telegrafa': [0, 26]})
    D = 0.24
    sm = K(M(desloca(BASE, -D * 0.6), spine={'r': (14, 0, 0)}, chest={'r': (6, 0, 0)}, mandibula={'r': (28, 0, 0)},
             upperarm_L={'r': (-60, 20, 0)}, forearm_L={'r': (-20, 0, 0)}, upperarm_R={'r': (-60, -20, 0)}, forearm_R={'r': (-20, 0, 0)}),
           pes(B, (0.01, -D * 0.6 - 0.08, 0.04), (-0.01, 0.04 - D * 0.4, 0), rl=(-10, 0, 10), rr=(20, 0, -18)))
    ct = K(M(desloca(BASE, -D), hips={'l': (0, 0, -0.025)}, spine={'r': (20, 0, 0), 's': (1.08, 1.08, 0.88)}, chest={'r': (8, 0, 0)}, head={'r': (-14, 0, 0)},
             mandibula={'r': (24, 0, 0)}, upperarm_L={'r': (10, 30, 0)}, forearm_L={'r': (-10, 0, 0)}, upperarm_R={'r': (10, -30, 0)}, forearm_R={'r': (-10, 0, 0)}),
           pes(B, (0.01, -D - 0.06, 0), (-0.01, 0.04 - D * 0.7, 0), rl=(0, 0, 10), rr=(20, 0, -18)))
    A['ataque'] = seq([(0, tel, 'in'), (4, sm, 'lin'), (6, ct, 'out'), (16, M(ct, spine={'r': (-6, 0, 0)}, mandibula={'r': (-14, 0, 0)}), 'io'), (40, desloca(BASE, -D), 'lin')],
                      atraso={'head': 2}, ficha=ficha((0, 4), (4, 7), 6, (7, 40), 40, 4, 0.3, 'medio', knock=0.6, reacao='dano', avanco=D, arma_osso='hand.R', ponta=0.1, cor='ff3cae'))
    A['dano'] = dano(B, BASE, 1.3)
    A['morte'] = queda(B, BASE)
    return A

def isca(B):
    A = {}
    def maos(dl=(0, 0, 0), dr=(0, 0, 0), w=1.0):
        return {'mao.L': {'l': (0.13 + dl[0], -0.26 + dl[1], 0.03 + dl[2]), 'w': w, 'polo': (0.6, 0.8, 0.2)},
                'mao.R': {'l': (-0.13 + dr[0], -0.26 + dr[1], 0.03 + dr[2]), 'w': w, 'polo': (-0.6, 0.8, 0.2)}}
    BASE = K(pes(B, (0.02, 0.04, 0), (-0.02, 0.06, 0), rl=(0, 0, 16), rr=(0, 0, -16)), maos(),
             {'hips': {'l': (0, 0.05, -0.07), 'r': (30, 0, 0)}, 'spine': {'r': (30, 0, 0)}, 'chest': {'r': (14, 0, 0)}, 'neck': {'r': (-40, 0, 0)},
              'head': {'r': (-30, 0, 0)}})
    a = M(BASE, chest={'s': (1.04, 1.04, 1.04)}, head={'r': (-4, 0, 8)}, hips={'l': (0, 0, 0.008)})
    b = M(BASE, head={'r': (4, 0, -8)}, hips={'l': (0, 0, -0.006)}, haste={'r': (10, 0, 0)})
    A['idle'] = seq([(0, BASE, 'io'), (40, a, 'io'), (80, b, 'io'), (110, BASE, 'lin')], atraso={'head': 4}, loop=True)
    def rasteja(pose, p, lowk):
        o = dict(pose)
        for s, sx, ph in (('L', 1, 0.5), ('R', -1, 0.0)):
            q = (p + ph) % 1.0
            if q < 0.6:
                y = 0.06 - 0.12 * (q / 0.6); z = 0.0
            else:
                u = (q - 0.6) / 0.4
                y = -0.06 + 0.12 * (3 * u * u - 2 * u * u * u); z = 0.05 * math.sin(math.pi * u)
            o['mao.' + s] = {'l': (sx * 0.13, -0.26 - y, 0.03 + z), 'w': 1.0, 'polo': (sx * 0.6, 0.8, 0.2)}
        return o
    A['anda'] = ciclo(B, BASE, 40, 0.24, 0.05, 0.02, sway=0.02, fs=0.6, incl=0, giro=10, extra=rasteja, atraso={'head': 3})
    A['corre'] = ciclo(B, BASE, 26, 0.38, 0.07, 0.035, sway=0.02, fs=0.45, incl=0, giro=12, extra=rasteja, atraso={'head': 3})
    tel = K(BASE, maos((0.0, 0.08, 0.12), (0.0, 0.08, 0.12), w=0.7),
            {'hips': {'l': (0, 0.07, -0.04), 'r': (10, 0, 0)}, 'spine': {'r': (6, 0, 0), 's': (0.96, 0.96, 1.08)}, 'chest': {'r': (-6, 0, 0)},
             'neck': {'r': (-20, 0, 0)}, 'head': {'r': (-20, 0, 0)}, 'isca': {'s': (1.5, 1.5, 1.5)}, 'haste': {'r': (-20, 0, 0)}})
    A['telegrafa'] = seq([(0, BASE, 'io'), (16, tel, 'out')] + [(f, treme(tel, 0.004 * (1 if i % 2 else -1)), 'lin') for i, f in enumerate(range(18, 30, 2))] + [(30, tel, 'lin')],
                         atraso={'head': 2}, ficha={'telegrafa': [0, 30]})
    D = 0.3
    ct = K(desloca(BASE, -D), maos((0, -D - 0.06, 0.0), (0, -D - 0.06, 0.0)),
           {'hips': {'l': (0, 0.05 - D, -0.09), 'r': (40, 0, 0)}, 'spine': {'r': (36, 0, 0), 's': (1.1, 1.1, 0.86)}, 'neck': {'r': (-30, 0, 0)},
            'head': {'r': (-10, 0, 0)}})
    A['ataque'] = seq([(0, tel, 'in'), (6, ct, 'out'), (18, M(ct, head={'r': (-14, 0, 0)}), 'io'), (40, desloca(BASE, -D), 'lin')], atraso={'head': 2},
                      ficha=ficha((0, 5), (5, 7), 6, (7, 40), 40, 4, 0.3, 'medio', knock=0.7, reacao='dano', avanco=D, arma_osso='head', ponta=0.15, cor='ff3cae'))
    A['dano'] = dano(B, BASE, 1.2)
    A['morte'] = queda(B, BASE)
    return A

def guarda(B):
    A = {}
    def cut(p_, d, up=(1, 0, 0), polo=(-0.9, 0.3, -0.5), reto=True):
        return emp('cutelo', p_, d, up, polo=polo, rel=None, reto=reto)
    BASE = K(pes(B, (0.02, -0.03, 0), (-0.02, 0.05, 0), rl=(0, 0, 14), rr=(0, 0, -18)),
             {'hips': {'l': (0, 0.01, -0.03), 'r': (0, 0, -6)}, 'spine': {'r': (8, 0, 2)}, 'chest': {'r': (4, 0, 4)}, 'head': {'r': (-6, 0, 0)},
              'emp.R': cut((-0.3, -0.16, 0.48), (-0.2, -0.8, -0.55), up=(0, 0, 1)), 'upperarm.L': {'r': (-10, 30, 0)}, 'forearm.L': {'r': (-30, 0, 0)}})
    a = M(BASE, chest={'s': (1.05, 1.05, 1.04)}, head={'r': (-4, 0, 0)}, hips={'l': (0, 0, 0.008)})
    b = M(BASE, head={'r': (4, 0, 6)}, hips={'l': (0, 0, -0.008)})
    A['idle'] = seq([(0, BASE, 'io'), (50, a, 'io'), (95, b, 'io'), (130, BASE, 'lin')], atraso={'head': 5}, loop=True)
    A['anda'] = ciclo(B, BASE, 60, 0.34, 0.07, 0.035, sway=0.03, fs=0.58, incl=6, giro=8, achata=0.06, atraso={'head': 4})
    A['corre'] = ciclo(B, M(BASE, spine={'r': (10, 0, 0)}), 40, 0.5, 0.1, 0.05, sway=0.03, fs=0.42, incl=12, giro=8, achata=0.08, atraso={'head': 4})
    tel = K(BASE, pes(B, (0.03, -0.06, 0), (-0.03, 0.08, 0), rl=(0, 0, 14), rr=(0, 0, -18)),
            {'hips': {'l': (0, 0.03, -0.02), 'r': (0, 0, -10)}, 'spine': {'r': (-14, 0, -6), 's': (0.97, 0.97, 1.05)}, 'chest': {'r': (-8, 0, -4)},
             'head': {'r': (-10, 0, 6)}, 'emp.R': cut((-0.2, 0.02, 0.86), (-0.1, 0.55, 0.83), polo=(-0.9, 0.3, -0.1)),
             'mao.L': {'osso': 'cutelo', 'g': -0.07, 'w': 1.0, 'polo': (0.9, 0.3, -0.2)}})
    A['telegrafa'] = seq([(0, BASE, 'io'), (20, tel, 'out')] + [(f, treme(tel, 0.006 * (1 if i % 2 else -1)), 'lin') for i, f in enumerate(range(22, 36, 2))] + [(36, tel, 'lin')],
                         atraso={'head': 3}, ficha={'telegrafa': [0, 36]})
    D = 0.16
    sm = K(tel, {'hips': {'l': (0, -0.04, -0.04)}, 'spine': {'r': (10, 0, 0)}, 'emp.R': cut((-0.14, -0.3, 0.72), (0.0, -0.9, 0.4), polo=(-0.9, 0.2, -0.4)),
                 'cutelo': {'sl': (1, 1.3, 1)}})
    ct = K(BASE, pes(B, (0.04, -D - 0.08, 0), (-0.03, 0.07, 0), rl=(0, 0, 10), rr=(16, 0, -12)),
           {'hips': {'l': (0, -D * 0.6, -0.12), 'r': (0, 0, 0)}, 'spine': {'r': (30, 0, 0), 's': (1.1, 1.1, 0.85)}, 'chest': {'r': (12, 0, 0)}, 'head': {'r': (4, 0, 0)},
            'emp.R': cut((-0.08, -0.4, 0.3), (0.0, -0.6, -0.8), polo=(-0.9, 0.0, -0.6)), 'mao.L': {'osso': 'cutelo', 'g': -0.07, 'w': 1.0, 'polo': (0.9, 0.0, -0.6)}})
    seg = M(ct, hips={'l': (0, 0, 0.02)}, spine={'r': (-6, 0, 0)}, head={'r': (-10, 0, 0)})
    A['ataque'] = seq([(0, tel, 'in'), (5, sm, 'lin'), (6, ct, 'lin'), (9, M(ct, hips={'l': (0, 0, 0.01)}), 'out'), (24, seg, 'io'),
                       (36, K(seg, {'mao.L': {'osso': 'cutelo', 'g': -0.07, 'w': 0.0}}), 'io'), (62, desloca(BASE, -D), 'lin')],
                      atraso={'head': 3}, ficha=ficha((0, 5), (5, 7), 6, (7, 62), 62, 9, 0.7, 'pesado', knock=1.6, reacao='dano_pesado', avanco=D,
                                                      arma_osso='cutelo', ponta=0.7, zoom=0.05, smear=(4, 6), raio=1.3, cor='ff3cae'))
    A['dano'] = dano(B, BASE, 0.6)
    A['morte'] = queda(B, BASE)
    # r1: DESMONTA (morte do elite): tranco para trás, cambaleia, cai de JOELHOS em 20 quadros, a cabeça tomba (o elmo
    # voa no motor no quadro 6), o tronco desaba para a frente apoiado no cutelo
    hz = B.J('thigh.L')[0].z - B.J('shin.L')[0].z
    tr1 = M(BASE, hips={'l': (0, 0.05, -0.02)}, spine={'r': (-18, 0, 8), 's': (1.05, 1.05, 0.92)}, chest={'r': (-10, 0, 4)}, head={'r': (-26, 0, -12)})
    tr1 = K(tr1, pes(B, (0.02, -0.03, 0), (-0.02, 0.1, 0.02), rl=(0, 0, 14), rr=(-14, 0, -18)))
    camb = K(M(BASE, hips={'l': (0.02, 0.06, -0.06), 'r': (0, 8, -10)}, spine={'r': (-6, 6, 10)}, head={'r': (-10, 10, 14)}),
             pes(B, (0.04, -0.02, 0), (-0.02, 0.12, 0), rl=(0, 0, 20), rr=(-10, 0, -18)))
    joe = K(M(BASE, hips={'l': (0.0, 0.08, -hz * 0.95), 'r': (8, 0, -4)}, spine={'r': (18, 0, 4)}, chest={'r': (10, 0, 2)}, head={'r': (24, 0, 8)}),
            pes(B, (0.03, 0.16, 0.035), (-0.03, 0.2, 0.03), rl=(-72, 0, 14), rr=(-76, 0, -14)),
            {'emp.R': cut((-0.22, -0.3, 0.14), (-0.1, -0.6, -0.8), polo=(-0.9, 0.0, -0.6))})
    joe2 = M(joe, hips={'l': (0, 0, -0.01)}, spine={'r': (10, 0, 0)}, chest={'r': (8, 0, 0)}, head={'r': (16, 0, 6)})
    A['desmonta'] = seq([(0, BASE, 'out'), (3, tr1, 'lin'), (9, camb, 'io'), (18, joe, 'in2'), (20, M(joe, hips={'l': (0, 0, -0.012)}, spine={'s': (1.06, 1.06, 0.92)}), 'out'),
                         (26, joe, 'io'), (44, joe2, 'io'), (70, joe2, 'lin')], atraso={'head': 3, 'chest': 1},
                        ficha={'desmonta': [0, 70], 'elmo_voa': 6, 'joelhos': 20})
    return A

ACOES = {'cavaleiro': cavaleiro, 'arqueira': arqueira, 'maga': maga, 'clerigo': clerigo, 'carnical': carnical, 'isca': isca, 'guarda': guarda}
