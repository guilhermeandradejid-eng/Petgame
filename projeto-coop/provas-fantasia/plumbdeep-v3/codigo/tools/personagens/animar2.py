# Animação por poses-chave com IK assada (v3b: + empunhadura por arma, arco, ossos auxiliares de volume assados). Cada chave é uma pose: osso -> {'r': graus nos eixos do esqueleto
# (X = esquerda do boneco, Y = costas, Z = cima), 'q': Quaternion (alternativa a 'r'), 'l': metros, 's': escala nos
# eixos do esqueleto, 'sl': escala local do osso (esticar a arma ao longo dela no quadro de smear)}.
# Canais especiais de IK (resolvidos quadro a quadro no Blender e assados como rotação FK):
#   'pe.L'/'pe.R'  : {'l': tornozelo no espaço da raiz, 'r': (pitch, roll, yaw) do pé}  -> pés plantados, sem deslizar
#   'mao.L'/'mao.R': {'osso': arma, 'g': distância ao longo da arma, 'w': peso} ou {'l': ponto, 'w': peso}
#   'seg.<osso>'   : {'osso': pai virtual, 'w': peso}: a arma acompanha rigidamente o peito (viga na canga)
# Entre chaves: slerp/lerp com curva de aceleração por chave; atraso por osso (sobreposição: cabeça, chapéu, mão
# livre chegam 1-4 quadros depois). Tudo sai em chaves CONSTANT a 60 fps: o espaçamento é decidido aqui.
import bpy, math
from mathutils import Vector, Matrix, Euler, Quaternion
from bpy_extras.anim_utils import action_get_channelbag_for_slot

def q_arm(rx=0, ry=0, rz=0):
    return Euler((math.radians(rx), math.radians(ry), math.radians(rz)), 'XYZ').to_quaternion()

def ease(t, kind):
    if kind == 'lin': return t
    if kind == 'in': return t * t * t                 # sai devagar, chega rápido
    if kind == 'in2': return t * t
    if kind == 'out': return 1 - (1 - t) ** 3          # sai rápido, chega devagar
    if kind == 'out2': return 1 - (1 - t) ** 2
    if kind == 'io': return 3 * t * t - 2 * t * t * t
    if kind == 'snap': return t ** 5                   # quase tudo no fim: golpe
    if kind == 'hold': return 0.0
    if kind == 'back':                                 # passa do ponto e volta (overshoot)
        c = 1.9; return 1 + (c + 1) * (t - 1) ** 3 + c * (t - 1) ** 2
    if kind == 'mola':                                 # assenta com uma oscilação amortecida
        return 1 - math.exp(-6 * t) * math.cos(9 * t)
    return t

def norm(pose):
    out = {}
    for k, v in pose.items():
        k = k.replace('_L', '.L').replace('_R', '.R')
        out[k] = v
    return out

def P(base=None, **over):
    d = {}
    if base:
        for k, v in base.items():
            d[k] = dict(v)
    for k, v in norm(over).items():
        d[k] = dict(v)
    return d

def M(base, **over):
    """mistura: copia base; r/q compõem, l soma, s multiplica; canais de IK são substituídos."""
    d = {k: dict(v) for k, v in base.items()}
    for k, v in norm(over).items():
        if k.startswith('pe.') or k.startswith('mao.') or k.startswith('seg.') or k.startswith('emp.') or k == 'arco':
            cur = d.setdefault(k, {})
            cur.update(v)
            continue
        cur = d.setdefault(k, {})
        if 'r' in v or 'q' in v:
            q0 = cur['q'] if 'q' in cur else q_arm(*cur.get('r', (0, 0, 0)))
            q1 = v['q'] if 'q' in v else q_arm(*v['r'])
            cur.pop('r', None)
            cur['q'] = q1 @ q0
        if 'l' in v:
            l0 = cur.get('l', (0, 0, 0))
            cur['l'] = tuple(a + b for a, b in zip(l0, v['l']))
        if 's' in v:
            s0 = cur.get('s', (1, 1, 1))
            cur['s'] = tuple(a * b for a, b in zip(s0, v['s']))
        if 'sl' in v:
            s0 = cur.get('sl', (1, 1, 1))
            cur['sl'] = tuple(a * b for a, b in zip(s0, v['sl']))
    return d

def O(base, **over):
    """sobrepõe: como P mas partindo de base (substitui o canal inteiro do osso)."""
    d = {k: dict(v) for k, v in base.items()}
    for k, v in norm(over).items():
        d[k] = dict(v)
    return d

def _q(v):
    if 'q' in v:
        return v['q'].copy()
    return q_arm(*v.get('r', (0, 0, 0)))

def qlerp(q0, q1, t):
    if 0.0 <= t <= 1.0:
        return q0.slerp(q1, t)
    d = q0.rotation_difference(q1)
    ax, ang = d.to_axis_angle()
    return q0 @ Quaternion(ax, ang * t)

def mix_pose(p0, p1, t):
    out = {}
    for b in set(p0.keys()) | set(p1.keys()):
        a = p0.get(b, {}); c = p1.get(b, {})
        if b.startswith('mao.'):
            o = {}
            o['w'] = a.get('w', 0.0) * (1 - t) + c.get('w', 0.0) * t
            if 'osso' in a or 'osso' in c:
                o['osso'] = c.get('osso', a.get('osso'))
                o['g'] = a.get('g', c.get('g', 0.0)) * (1 - t) + c.get('g', a.get('g', 0.0)) * t
                o['off'] = tuple(x * (1 - t) + y * t for x, y in zip(a.get('off', (0, 0, 0)), c.get('off', (0, 0, 0))))
            if 'l' in a or 'l' in c:
                la = Vector(a.get('l', c.get('l', (0, 0, 0)))); lc = Vector(c.get('l', a.get('l', (0, 0, 0))))
                o['l'] = tuple(la.lerp(lc, t))
                if 'osso' in o and ('osso' not in c):
                    pass
            if 'polo' in a or 'polo' in c:
                o['polo'] = tuple(Vector(a.get('polo', c.get('polo'))).lerp(Vector(c.get('polo', a.get('polo'))), t))
            out[b] = o
            continue
        if b.startswith('seg.'):
            out[b] = {'osso': c.get('osso', a.get('osso')), 'w': a.get('w', 0.0) * (1 - t) + c.get('w', 0.0) * t}
            continue
        if b.startswith('emp.'):
            out[b] = mix_emp(a, c, t)
            continue
        if b == 'arco':
            out[b] = {k2: a.get(k2, 0.0) * (1 - t) + c.get(k2, 0.0) * t for k2 in set(a) | set(c)}
            continue
        q0, q1 = _q(a), _q(c)
        if q0.dot(q1) < 0:
            q1 = -q1
        o = {'q': qlerp(q0, q1, t)}
        l0 = Vector(a.get('l', (0, 0, 0))); l1 = Vector(c.get('l', (0, 0, 0)))
        o['l'] = tuple(l0.lerp(l1, t))
        s0 = Vector(a.get('s', (1, 1, 1))); s1 = Vector(c.get('s', (1, 1, 1)))
        o['s'] = tuple(s0.lerp(s1, t))
        if 'sl' in a or 'sl' in c:
            s0 = Vector(a.get('sl', (1, 1, 1))); s1 = Vector(c.get('sl', (1, 1, 1)))
            o['sl'] = tuple(s0.lerp(s1, t))
        if b.startswith('pe.'):
            o['r'] = tuple(x * (1 - t) + y * t for x, y in zip(a.get('r', (0, 0, 0)), c.get('r', (0, 0, 0))))
            o.pop('q')
        out[b] = o
    return out

def _cil(p, c):
    d = Vector(p) - Vector(c)
    return math.atan2(d.y, d.x), math.hypot(d.x, d.y), d.z

def _slerp_v(a, b, t):
    a = Vector(a).normalized(); b = Vector(b).normalized()
    if a.dot(b) > 0.9999:
        return a.lerp(b, t).normalized()
    if a.dot(b) < -0.9999:
        b = (b + Vector((0.0, 0.0, 1e-3))).normalized()
    q = a.rotation_difference(b)
    ax, ang = q.to_axis_angle()
    return (Quaternion(ax, ang * t) @ a).normalized()

def mix_emp(a, c, t):
    """empunhadura: posição da pegada interpolada em arco (cilíndrico em torno do peito), direção da arma por slerp."""
    if not a:
        a = dict(c, w=0.0)
    if not c:
        c = dict(a, w=0.0)
    o = {'osso': c.get('osso', a.get('osso')), 'w': a.get('w', 1.0) * (1 - t) + c.get('w', 1.0) * t}
    cc = c.get('c', a.get('c', (0.0, 0.0, 0.36)))
    a0, r0, z0 = _cil(a['p'], cc); a1, r1, z1 = _cil(c['p'], cc)
    if c.get('reto') or a.get('reto'):
        o['p'] = tuple(Vector(a['p']).lerp(Vector(c['p']), t))
    else:
        da = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        an = a0 + da * t; r = r0 + (r1 - r0) * t; z = z0 + (z1 - z0) * t
        o['p'] = (cc[0] + math.cos(an) * r, cc[1] + math.sin(an) * r, cc[2] + z)
    o['d'] = tuple(_slerp_v(a['d'], c['d'], t))
    o['up'] = tuple(_slerp_v(a.get('up', (0, 0, 1)), c.get('up', (0, 0, 1)), t))
    o['polo'] = tuple(Vector(a.get('polo', c.get('polo', (0, 0.5, -0.6)))).lerp(Vector(c.get('polo', a.get('polo', (0, 0.5, -0.6)))), t))
    o['c'] = cc
    if c.get('rel') or a.get('rel'):
        o['rel'] = c.get('rel', a.get('rel'))
    return o

def amostra(keys, f):
    """pose (formato de chave) no quadro f, interpolada entre as chaves."""
    if f <= keys[0][0]:
        return keys[0][1]
    for i in range(len(keys) - 1):
        f0, p0, e = keys[i]
        f1, p1, _ = keys[i + 1]
        if f0 <= f <= f1:
            ek = e if not isinstance(e, tuple) else e[0]
            t = ease((f - f0) / max(1e-6, (f1 - f0)), ek)
            return mix_pose(p0, p1, t)
    return keys[-1][1]

def seq(keys, atraso=None, loop=False, ficha=None, n=None):
    """keys: [(quadro, pose, ease)] -> clipe {'frames': [(f, pose)], 'loop', 'ficha'} a 1 quadro por pose (60 fps).
    atraso: {osso: quadros} — o osso amostra a linha do tempo atrasado (sobreposição e continuidade)."""
    atraso = atraso or {}
    fl = int(round(keys[-1][0]))
    n = n or fl
    out = []
    for f in range(0, fl + 1):
        p = amostra(keys, f)
        if atraso:
            p = dict(p)
            for b, d in atraso.items():
                ff = f - d
                if loop:
                    ff = ff % fl
                else:
                    ff = max(0, ff)
                pd = amostra(keys, ff)
                if b in pd:
                    p[b] = pd[b]
        out.append((f, p))
    return {'frames': out, 'loop': loop, 'ficha': ficha, 'keys': keys}

# ------------------------------------------------------------------ solucionador (Blender)
def _rest(arm, b):
    return arm.data.bones[b].matrix_local.copy()

def _rel(arm, b):
    bone = arm.data.bones[b]
    if bone.parent is None:
        return bone.matrix_local.copy()
    return bone.parent.matrix_local.inverted() @ bone.matrix_local

def _set_from_pose(arm, b, D, Ppar):
    """atribui ao osso b a matriz de pose D (espaço do esqueleto), dado o pai com matriz de pose Ppar."""
    basis = _rel(arm, b).inverted() @ (Ppar.inverted() @ D if Ppar is not None else D)
    loc, rot, sca = basis.decompose()
    pb = arm.pose.bones[b]
    pb.location = loc; pb.rotation_quaternion = rot; pb.scale = sca

def _frame_rot(a1, a2, b1, b2):
    """rotação que leva o par ortonormal (a1, a2) em (b1, b2)."""
    a3 = a1.cross(a2); b3 = b1.cross(b2)
    A = Matrix((a1, a2, a3)).transposed(); Bm = Matrix((b1, b2, b3)).transposed()
    return Bm @ A.transposed()

def _ortho(v, axis):
    v = v - axis * v.dot(axis)
    return v.normalized() if v.length > 1e-6 else None

def _two_bone(arm, ub, lb, Ppar, alvo, polo, ref_x, estica=1.0):
    """IK de dois ossos: ub (coxa/braço) e lb (canela/antebraço) até 'alvo'; joelho/cotovelo para o lado de 'polo'."""
    Ru = _rest(arm, ub); Rl = _rest(arm, lb)
    L1 = arm.data.bones[ub].length; L2 = arm.data.bones[lb].length
    H = (Ppar @ _rel(arm, ub)).translation
    d = alvo - H
    dist = d.length
    maxr = (L1 + L2) * 0.999
    k = 1.0
    if dist > maxr:
        k = min(estica, dist / maxr)          # estica o membro (cartoon) até o limite, depois para
        L1 *= k; L2 *= k
        maxr = (L1 + L2) * 0.999
        if dist > maxr:
            alvo = H + d.normalized() * maxr; d = alvo - H; dist = maxr
    dist = max(dist, abs(L1 - L2) + 1e-4)
    u = d.normalized()
    a = (L1 * L1 - L2 * L2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(0.0, L1 * L1 - a * a))
    w = _ortho(polo, u) or _ortho(Vector((0, -1, 0)), u)
    K = H + u * a + w * h
    yu = (K - H).normalized(); yl = (alvo - K).normalized()
    n = yu.cross(yl)
    if n.length < 1e-5:
        n = ref_x.copy()
    n.normalize()
    if n.dot(ref_x) < 0:
        n = -n
    # referência X do repouso: eixo X do esqueleto projetado
    ru_y = Ru.to_3x3().col[1].normalized(); rl_y = Rl.to_3x3().col[1].normalized()
    rx_u = _ortho(Vector((1, 0, 0)), ru_y); rx_l = _ortho(Vector((1, 0, 0)), rl_y)
    Rot_u = _frame_rot(ru_y, rx_u, yu, _ortho(n, yu) or n)
    Rot_l = _frame_rot(rl_y, rx_l, yl, _ortho(n, yl) or n)
    Du = (Rot_u @ Ru.to_3x3()).to_4x4(); Du.translation = H
    Dl = (Rot_l @ Rl.to_3x3()).to_4x4(); Dl.translation = K
    if k != 1.0:
        Du = Du @ Matrix.Diagonal((1, k, 1, 1)); Dl = Dl @ Matrix.Diagonal((1, k, 1, 1))
    _set_from_pose(arm, ub, Du, Ppar)
    _set_from_pose(arm, lb, Dl, Du)
    return Du, Dl

def apply_fk(arm, fr):
    for pb in arm.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0); pb.scale = (1, 1, 1)
    for bn, v in fr.items():
        if bn not in arm.pose.bones:
            continue
        pb = arm.pose.bones[bn]
        b = arm.data.bones[bn]
        q = _q(v)
        Bq = b.matrix_local.to_quaternion()
        pb.rotation_quaternion = Bq.inverted() @ q @ Bq
        pb.location = b.matrix_local.to_3x3().inverted() @ Vector(v.get('l', (0, 0, 0)))
        s = v.get('s', (1, 1, 1))
        R = b.matrix_local.to_3x3()
        sl = []
        for i in range(3):
            ax = R.col[i]
            sl.append(ax.x * ax.x * s[0] + ax.y * ax.y * s[1] + ax.z * ax.z * s[2])
        if 'sl' in v:
            sl = [a * c for a, c in zip(sl, v['sl'])]
        pb.scale = sl

def solve(arm, fr):
    """aplica FK, depois as armas que seguem o peito, pernas e mãos por IK."""
    apply_fk(arm, fr)
    bpy.context.view_layer.update()
    PB = arm.pose.bones
    pm = {pb.name: pb.matrix.copy() for pb in PB}
    root = (pm['root'] @ _rest(arm, 'root').inverted()) if 'root' in pm else Matrix.Identity(4)
    # armas que acompanham um osso (viga na canga): mistura rígida
    for k, v in fr.items():
        if not k.startswith('seg.'):
            continue
        b = k[4:]; w = v.get('w', 0.0); par = v.get('osso', 'chest')
        if b not in pm or w <= 1e-4:
            continue
        D0 = pm[b]
        Dr = pm[par] @ _rest(arm, par).inverted() @ D0
        q = qlerp(D0.to_quaternion(), Dr.to_quaternion(), min(1.0, max(0.0, w)))
        D = q.to_matrix().to_4x4(); D.translation = D0.translation.lerp(Dr.translation, w)
        D = D @ Matrix.Diagonal((*D0.to_scale(), 1))
        parent = arm.data.bones[b].parent
        _set_from_pose(arm, b, D, pm[parent.name] if parent else None)
        pm[b] = D
    # pernas
    if 'hips' in pm and 'thigh.L' in pm:
        hips = pm['hips']
        fwd = (hips.to_3x3() @ Vector((0, -1, 0))).normalized()
        hx = (hips.to_3x3() @ Vector((1, 0, 0))).normalized()
        for s, sx in (('L', 1), ('R', -1)):
            spec = fr.get('pe.' + s)
            if spec is None:
                continue
            alvo = root @ Vector(spec['l'])
            polo = fwd + hx * sx * 0.15 + Vector((0, 0, 0.0))
            Du, Dl = _two_bone(arm, 'thigh.' + s, 'shin.' + s, hips, alvo, polo, hx, estica=1.0)
            # pé: orientado pela raiz e pelo (pitch, roll, yaw) da chave; tornozelo no alvo
            fb = 'foot.' + s
            if fb in pm:
                pr, rl, yw = spec.get('r', (0, 0, 0))
                Rf = root.to_3x3() @ q_arm(pr, rl, yw).to_matrix()
                Df = (Rf @ _rest(arm, fb).to_3x3()).to_4x4()
                Df.translation = Dl @ Vector((0, arm.data.bones['shin.' + s].length, 0)) if False else (Dl.translation + (Dl.to_3x3() @ Vector((0, arm.data.bones['shin.' + s].length, 0))))
                _set_from_pose(arm, fb, Df, Dl)
    # mãos
    for s, sx in (('L', 1), ('R', -1)):
        spec = fr.get('mao.' + s)
        if not spec or spec.get('w', 0.0) <= 1e-3 or ('upperarm.' + s) not in pm:
            continue
        w = spec['w']
        if 'osso' in spec and spec['osso'] in pm:
            g = spec.get('g', 0.0)
            Dw = pm[spec['osso']]
            alvo = Dw @ Vector((0, g / max(1e-6, Dw.to_scale().y), 0)) + Vector(spec.get('off', (0, 0, 0)))
        else:
            alvo = root @ Vector(spec.get('l', (0, 0, 0)))
        sh = pm['shoulder.' + s] if ('shoulder.' + s) in pm else pm['chest']
        ch = pm['chest'].to_3x3()
        polo = ch @ Vector(spec.get('polo', (sx * 0.8, 0.5, -0.6)))
        cx = (ch @ Vector((1, 0, 0))).normalized()
        H = (sh @ _rel(arm, 'upperarm.' + s)).translation
        # o alvo é a mão: o pulso fica um pouco antes
        hand_len = arm.data.bones['hand.' + s].length * 0.6
        alvo_p = alvo - (alvo - H).normalized() * hand_len
        if w < 0.999:
            # mistura com o FK: guarda as rotações FK, resolve, faz slerp
            fk = {b: (PB[b].rotation_quaternion.copy(), PB[b].location.copy(), PB[b].scale.copy()) for b in ('upperarm.' + s, 'forearm.' + s)}
            _two_bone(arm, 'upperarm.' + s, 'forearm.' + s, sh, alvo_p, polo, cx, estica=1.12)
            for b, (q0, l0, s0) in fk.items():
                q1 = PB[b].rotation_quaternion.copy()
                if q0.dot(q1) < 0: q1 = -q1
                PB[b].rotation_quaternion = q0.slerp(q1, w)
                PB[b].location = l0.lerp(PB[b].location, w); PB[b].scale = s0.lerp(PB[b].scale, w)
        else:
            _two_bone(arm, 'upperarm.' + s, 'forearm.' + s, sh, alvo_p, polo, cx, estica=1.12)

def _mat_rot(y, xhint):
    y = Vector(y).normalized()
    x = _ortho(Vector(xhint), y) or _ortho(Vector((1, 0, 0)), y) or _ortho(Vector((0, 1, 0)), y)
    z = x.cross(y)
    return Matrix((x, y, z)).transposed()

def empunha(arm, fr, pm):
    """'emp.L'/'emp.R': a arma (osso filho da mão) vai para a pegada 'p' (espaço da raiz) apontando em 'd' com o eixo X
    da arma perto de 'up'; o braço resolve por IK até o pulso e a mão assume a rotação que a arma exige."""
    PB = arm.pose.bones
    root = (pm['root'] @ _rest(arm, 'root').inverted()) if 'root' in pm else Matrix.Identity(4)
    for s, sx in (('L', 1), ('R', -1)):
        spec = fr.get('emp.' + s)
        if not spec or spec.get('w', 0.0) <= 1e-3:
            continue
        w = min(1.0, spec['w'])
        wb = spec['osso']; hb = 'hand.' + s
        W0 = _rest(arm, wb); H0 = _rest(arm, hb)
        rel = H0.inverted() @ W0
        R0w = W0.to_3x3()
        # rotação desejada da arma: leva o eixo Y0 do osso -> d e o eixo de referência e0 (fio da lâmina, alto do
        # escudo...) -> 'up'. Com rel='chest' a pegada e as direções seguem o peito (andar, correr).
        e0 = Vector(INFO.get('eixo.' + wb, R0w.col[0]))
        P = Vector(spec['p']); d = Vector(spec['d']); up = Vector(spec.get('up', (0, 0, 1)))
        if spec.get('rel'):
            Mr = pm[spec['rel']] @ _rest(arm, spec['rel']).inverted()
            P = Mr @ P; d = Mr.to_3x3() @ d; up = Mr.to_3x3() @ up
        Rd = root.to_3x3() @ _mat_rot(d, up)
        Dw = (Rd @ _mat_rot(R0w.col[1], e0).inverted() @ R0w).to_4x4()
        Dw.translation = root @ P
        Dh = Dw @ rel.inverted()
        sh = pm['shoulder.' + s] if ('shoulder.' + s) in pm else pm['chest']
        ch = pm['chest'].to_3x3()
        polo = ch @ Vector(spec.get('polo', (sx * 0.8, 0.5, -0.6)))
        cx = (ch @ Vector((1, 0, 0))).normalized()
        fk = {b: (PB[b].rotation_quaternion.copy(), PB[b].location.copy(), PB[b].scale.copy()) for b in ('upperarm.' + s, 'forearm.' + s, hb)}
        Du, Dl = _two_bone(arm, 'upperarm.' + s, 'forearm.' + s, sh, Dh.translation, polo, cx, estica=1.0)
        tip = Dl @ Vector((0, arm.data.bones['forearm.' + s].length / max(Dl.to_scale().y, 1e-6) * Dl.to_scale().y, 0)) if False else Dl.translation + Dl.to_3x3() @ Vector((0, arm.data.bones['forearm.' + s].length, 0))
        Dh2 = Dh.copy(); Dh2.translation = tip
        _set_from_pose(arm, hb, Dh2, Dl)
        if DEBUG:
            bpy.context.view_layer.update()
            print('EMP', wb, 'Dw.Y', tuple(round(x, 3) for x in Dw.to_3x3().col[1]), 'Dh.Y', tuple(round(x, 3) for x in Dh.to_3x3().col[1]), 'hand', tuple(round(x, 3) for x in PB[hb].matrix.to_3x3().col[1]), 'arma', tuple(round(x, 3) for x in PB[wb].matrix.to_3x3().col[1]))
        if w < 0.999:
            for b, (q0, l0, s0) in fk.items():
                q1 = PB[b].rotation_quaternion.copy()
                if q0.dot(q1) < 0: q1 = -q1
                PB[b].rotation_quaternion = q0.slerp(q1, w)
                PB[b].location = l0.lerp(PB[b].location, w); PB[b].scale = s0.lerp(PB[b].scale, w)

def arco(arm, fr, info):
    """'arco': {'puxa': 0..1 (o centro da corda vai até a pegada da mão direita), 'flex': graus (braços do arco dobram)}."""
    spec = fr.get('arco')
    if not spec or 'corda' not in arm.pose.bones:
        return
    bpy.context.view_layer.update()
    PB = arm.pose.bones
    Da = PB['arco'].matrix.copy()
    flex = spec.get('flex', 0.0)
    ai = info.get('arco')
    if ai and abs(flex) > 1e-3:
        pax = Vector(ai['p'])
        for b, sg in (('arco_sup', 1), ('arco_inf', -1)):
            # rotação no próprio quadro de repouso em torno do eixo 'p' do arco (dobra para o lado da corda)
            R0 = _rest(arm, b).to_3x3()
            ax_local = (R0.inverted() @ pax).normalized()
            PB[b].rotation_quaternion = Quaternion(ax_local, math.radians(flex) * sg)
        bpy.context.view_layer.update()
    puxa = spec.get('puxa', 0.0)
    if puxa > 1e-3:
        Hr = PB['hand.R'].matrix
        hole = Vector(info['empunhadura.R'][0])
        H0 = _rest(arm, 'hand.R')
        grip = Hr @ (H0.inverted() @ hole)
        C0 = Da @ _rel(arm, 'corda')
        alvo = C0.translation.lerp(grip, min(1.0, puxa))
        y = (Da.translation - alvo).normalized()
        R = _mat_rot(y, C0.to_3x3().col[0])
        D = R.to_4x4(); D.translation = alvo
        _set_from_pose(arm, 'corda', D, Da)

AUX = [('ombro_aux', 'upperarm'), ('cotovelo', 'forearm'), ('quadril_aux', 'thigh'), ('joelho', 'shin')]
def auxiliares(arm):
    """ossos de volume: giram metade da junta (ombro, cotovelo, quadril, joelho) e a torção do antebraço segue metade
    da torção da mão. Assados em cada quadro (o motor não precisa de restrições)."""
    PB = arm.pose.bones
    I = Quaternion()
    for s in ('L', 'R'):
        for aux, src in AUX:
            a, b = aux + '.' + s, src + '.' + s
            if a in PB and b in PB:
                q = PB[b].rotation_quaternion.copy()
                if q.w < 0: q = -q
                PB[a].rotation_quaternion = I.slerp(q, 0.5)
        tw, hb = 'antebraco_tw.' + s, 'hand.' + s
        if tw in PB and hb in PB:
            q = PB[hb].rotation_quaternion.copy()
            t = Quaternion((q.w, 0.0, q.y, 0.0))
            if t.magnitude > 1e-6:
                t.normalize()
                if t.w < 0: t = -t
                PB[tw].rotation_quaternion = I.slerp(t, 0.5)

INFO = {}
DEBUG = False
def key_action(arm, name, clip, B=None):
    global INFO
    if B is not None:
        INFO = B.info
    act = bpy.data.actions.new(name)
    if not arm.animation_data:
        arm.animation_data_create()
    arm.animation_data.action = act
    for f, fr in clip['frames']:
        solve(arm, fr)
        if any(k.startswith('emp.') for k in fr):
            bpy.context.view_layer.update()
            empunha(arm, fr, {pb.name: pb.matrix.copy() for pb in arm.pose.bones})
        if 'arco' in fr:
            arco(arm, fr, INFO)
        auxiliares(arm)
        for pb in arm.pose.bones:
            pb.keyframe_insert('rotation_quaternion', frame=f)
            pb.keyframe_insert('location', frame=f)
            pb.keyframe_insert('scale', frame=f)
    for slot in act.slots:
        cb = action_get_channelbag_for_slot(act, slot)
        for fc in cb.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = 'LINEAR'
    act.use_fake_user = True
    return act

def finish_actions(arm, acts):
    for act in acts:
        tr = arm.animation_data.nla_tracks.new(); tr.name = act.name
        tr.strips.new(act.name, 1, act)
    arm.animation_data.action = None
