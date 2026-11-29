# Construtor v3b dos personagens de Plumbdeep: corpo contínuo (SDF -> marching cubes -> dizimação adaptativa),
# pesos suaves de 2 a 4 ossos por vértice (distância aos segmentos dos ossos do grupo + suavização laplaciana na
# superfície), ossos auxiliares de volume (cotovelo, joelho, ombro, quadril, torção do antebraço), roupas e adereços
# como peças com pesos transferidos do corpo (sem fresta), blend shapes de rosto e corretivas, UV por projeção
# inteligente num atlas único. A textura pintada sai de pintura.py.
import bpy, bmesh, math, time
import numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
import sdf as S
from malha import mk, place, xform, seg, loft, tube, se, bend

def V3(v):
    return Vector((float(v[0]), float(v[1]), float(v[2])))

# ------------------------------------------------------------------ formas auxiliares (bmesh)
def shell(rows, a0, a1, thick=0.012, seg=10):
    """casca aberta (capa, saia, capuz): rows = [(z, raio_x, raio_y, desloc_y)], arco de a0 a a1 graus (0 = costas)."""
    bm = bmesh.new(); R = []
    for row in rows:
        z, rx, ry, yo = row[:4]
        xo = row[4] if len(row) > 4 else 0.0
        ring = []
        for j in range(seg + 1):
            t = math.radians(a0 + (a1 - a0) * j / seg)
            ring.append(bm.verts.new((xo + rx * math.sin(t), yo + ry * math.cos(t), z)))
        R.append(ring)
    for i in range(len(R) - 1):
        for j in range(seg):
            bm.faces.new([R[i][j], R[i + 1][j], R[i + 1][j + 1], R[i][j + 1]])
    bm.normal_update()
    out = sum(f.normal.dot(Vector((f.calc_center_median().x, f.calc_center_median().y, 0))) for f in bm.faces)
    if out < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=-thick)
    return bm

def caixa(c, s, rot=(0, 0, 0), bev=0.0, bseg=1):
    bm = mk('cube')
    if bev:
        bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=bev / max(min(s), 1e-3), segments=bseg, affect='EDGES')
    return place(bm, c, s, rot)

def toro(R, r, nu=20, nv=8, flat=1.0):
    bm = bmesh.new(); Vv = []
    for i in range(nu):
        a = 2 * math.pi * i / nu; ring = []
        for j in range(nv):
            b = 2 * math.pi * j / nv
            ring.append(bm.verts.new(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b) * flat)))
        Vv.append(ring)
    for i in range(nu):
        for j in range(nv):
            bm.faces.new([Vv[i][j], Vv[(i + 1) % nu][j], Vv[(i + 1) % nu][(j + 1) % nv], Vv[i][(j + 1) % nv]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm

def rotm(rx=0, ry=0, rz=0):
    from mathutils import Euler
    return Euler((math.radians(rx), math.radians(ry), math.radians(rz)), 'XYZ').to_matrix().to_4x4()

def alinhar(bm, a, b, roll=0.0):
    """leva o eixo +Z da peça para a->b (a peça é modelada em pé a partir da origem)."""
    a, b = Vector(a), Vector(b)
    q = Vector((0, 0, 1)).rotation_difference((b - a).normalized())
    M = Matrix.Translation(a) @ q.to_matrix().to_4x4() @ Matrix.Rotation(math.radians(roll), 4, 'Z')
    return xform(bm, M)

# ------------------------------------------------------------------ o boneco
class Peca:
    def __init__(self, bm, mat, peso, contorno, sup, formas, nome, uvfn, suave):
        self.bm = bm; self.mat = mat; self.peso = peso; self.contorno = contorno; self.sup = sup
        self.formas = formas or {}; self.nome = nome; self.uvfn = uvfn; self.suave = suave

class Boneco:
    def __init__(self, nome, seed=1):
        self.nome = nome; self.seed = seed
        self.prims = []; self.pecas = []; self.ossos = []; self.mats = {}; self.pinturas = []
        self.grupos = {}; self.lo = (-0.4, -0.35, -0.01); self.hi = (0.4, 0.35, 1.0); self.h = 0.0035
        self.alvo = 15000; self.formas_corpo = {}; self.auxiliares = []; self.info = {}
        self.marcas = []   # marcas pintadas: (tipo, centro, raio, mat/param) -> rebites, emblemas, sardas
        self.rng = np.random.default_rng(seed)

    # --- definição
    def mat(self, nome, **spec):
        spec.setdefault('tipo', 'tecido')
        self.mats[nome] = spec
        return nome

    def p(self, fn, grupo, mat, k=0.015, modo='u', nome=''):
        self.prims.append(S.Prim(fn, grupo, mat, k, modo, nome))

    def osso(self, n, h, t, pai):
        self.ossos.append((n, tuple(map(float, h)), tuple(map(float, t)), pai))

    def J(self, n):
        for bn, h, t, p in self.ossos:
            if bn == n:
                return Vector(h), Vector(t)
        raise KeyError(n)

    def grupo(self, nome, ossos, rigido=None, fator=None, suave=True):
        self.grupos[nome] = dict(ossos=ossos, rigido=rigido, fator=fator or {}, suave=suave)

    def peca(self, bm, mat, peso='transfere', contorno=1.0, sup='corpo', formas=None, nome='', uvfn=None, suave=True):
        self.pecas.append(Peca(bm, mat, peso, contorno, sup, formas, nome, uvfn, suave))
        return len(self.pecas) - 1

    def pinta(self, fn, mat, prio=1, so=None):
        """volume de pintura sobre o corpo: texels com fn(P) < 0 recebem 'mat' (so = só nesses materiais de base)."""
        self.pinturas.append((fn, mat, prio, so))

    # --- superfície do campo (colocar olhos, boca, botões)
    def campo(self, P):
        return S.campo(self.prims, np.asarray(P, np.float32).reshape(-1, 3))

    def sup(self, origem, d, prims=None):
        pr = prims or self.prims
        o = np.asarray(origem, np.float32); d = np.asarray(d, np.float32); d = d / np.linalg.norm(d)
        t = 0.0
        for _ in range(200):
            p = o + d * t
            v = float(S.campo(pr, p[None])[0])
            if v < 2e-4:
                break
            t += max(v * 0.8, 2e-4)
        p = o + d * t
        e = 1e-3
        g = np.array([float(S.campo(pr, (p + np.eye(3)[i] * e)[None])[0] - S.campo(pr, (p - np.eye(3)[i] * e)[None])[0]) for i in range(3)])
        n = g / max(np.linalg.norm(g), 1e-9)
        return Vector(p.tolist()), Vector(n.tolist())

    # --- montagem ------------------------------------------------------------------------------------------
    def montar(self, log=print):
        t0 = time.time()
        v, f = S.malha(self.prims, self.lo, self.hi, self.h)
        log('  mc', len(v), len(f), round(time.time() - t0, 1), 's')
        me = bpy.data.meshes.new(self.nome + '_corpo'); me.from_pydata(v.tolist(), [], f.tolist()); me.update()
        ob = bpy.data.objects.new(self.nome + '_corpo', me); bpy.context.scene.collection.objects.link(ob)
        bm = bmesh.new(); bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-7)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        bpy.context.view_layer.objects.active = ob
        mod = ob.modifiers.new('dz', 'DECIMATE'); mod.decimate_type = 'COLLAPSE'
        mod.ratio = min(1.0, self.alvo / max(1, len(me.polygons)))
        bpy.ops.object.modifier_apply(modifier='dz')
        # suaviza levemente (tira o serrilhado do marching cubes) sem perder volume
        bm = bmesh.new(); bm.from_mesh(me)
        for _ in range(2):
            bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.35, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(me); bm.free()
        log('  corpo', len(me.vertices), 'v', len(me.polygons), 't', round(time.time() - t0, 1), 's')
        self.corpo_ob = ob
        self._pesos_corpo()
        log('  pesos', round(time.time() - t0, 1), 's')
        final = self._juntar()
        log('  junta', len(final.data.vertices), 'v', round(time.time() - t0, 1), 's')
        self._uv(final)
        log('  uv', round(time.time() - t0, 1), 's')
        self.ob = final
        return final

    def _segs(self):
        d = {}
        for n, h, t, p in self.ossos:
            d[n] = (np.array(h, np.float32), np.array(t, np.float32))
        return d

    def _pesos_corpo(self):
        me = self.corpo_ob.data
        V = np.array([v.co[:] for v in me.vertices], np.float32)
        N = len(V)
        # grupo por primitiva mais próxima (só uniões)
        un = [p for p in self.prims if p.modo == 'u' and p.grupo]
        D = np.stack([p.fn(V) for p in un], 1)
        lab = np.array([un[i].grupo for i in np.argmin(D, 1)])
        self.corpo_V = V; self.corpo_lab = lab
        segs = self._segs()
        nomes = [o[0] for o in self.ossos]
        idx = {n: i for i, n in enumerate(nomes)}
        W = np.zeros((N, len(nomes)), np.float32)
        livre = np.ones(N, bool)
        for g, spec in self.grupos.items():
            m = lab == g
            if not m.any():
                continue
            if spec['rigido']:
                if callable(spec['rigido']):
                    for i in np.where(m)[0]:
                        for b, w in spec['rigido'](V[i]).items():
                            W[i, idx[b]] = w
                else:
                    W[m, idx[spec['rigido']]] = 1.0
                livre[m] = spec['suave']
                continue
            P = V[m]
            ws = []
            for b in spec['ossos']:
                a, c = segs[b]
                if b in self.auxiliares_pt:
                    a = c = self.auxiliares_pt[b]
                ab = c - a; L2 = float(ab @ ab)
                t = np.clip(((P - a) @ ab) / max(L2, 1e-9), 0, 1) if L2 > 1e-9 else np.zeros(len(P), np.float32)
                d = np.linalg.norm(P - (a + np.outer(t, ab)), axis=1)
                ws.append(spec['fator'].get(b, 1.0) / (d + 0.006) ** 5)
            ws = np.stack(ws, 1); ws /= ws.sum(1, keepdims=True)
            for j, b in enumerate(spec['ossos']):
                W[m, idx[b]] = ws[:, j]
        # suavização laplaciana na superfície (vizinhança por aresta)
        import scipy.sparse as sp
        E = np.array([e.vertices[:] for e in me.edges])
        A = sp.coo_matrix((np.ones(len(E) * 2), (np.r_[E[:, 0], E[:, 1]], np.r_[E[:, 1], E[:, 0]])), shape=(N, N)).tocsr()
        deg = np.asarray(A.sum(1)).ravel(); deg[deg == 0] = 1
        Dinv = sp.diags(1.0 / deg)
        Lm = Dinv @ A
        fixo = ~livre
        W0 = W.copy()
        for _ in range(10):
            W = 0.5 * W + 0.5 * (Lm @ W)
            W[fixo] = W0[fixo]
        W = self._top4(W)
        self.corpo_W = W; self.nomes = nomes

    @staticmethod
    def _top4(W, k=4, minw=0.02):
        W = W.copy()
        if W.shape[1] > k:
            part = np.argpartition(-W, k, axis=1)[:, k:]
            np.put_along_axis(W, part, 0.0, axis=1)
        W[W < minw] = 0.0
        s = W.sum(1, keepdims=True); s[s == 0] = 1
        return W / s

    def _transfere(self, P):
        """pesos do corpo no ponto mais próximo da superfície (interpolação baricêntrica)."""
        if not hasattr(self, '_bvh'):
            me = self.corpo_ob.data
            self._tris = np.array([p.vertices[:] for p in me.polygons])
            self._bvh = BVHTree.FromPolygons([V3(v) for v in self.corpo_V], self._tris.tolist())
        out = np.zeros((len(P), self.corpo_W.shape[1]), np.float32)
        from mathutils.geometry import barycentric_transform
        for i, p in enumerate(P):
            loc, nrm, fi, dist = self._bvh.find_nearest(V3(p))
            tri = self._tris[fi]
            a, b, c = (V3(self.corpo_V[j]) for j in tri)
            # baricêntricas
            v0, v1, v2 = b - a, c - a, loc - a
            d00, d01, d11 = v0.dot(v0), v0.dot(v1), v1.dot(v1)
            d20, d21 = v2.dot(v0), v2.dot(v1)
            den = d00 * d11 - d01 * d01
            if abs(den) < 1e-14:
                bw = (1 / 3, 1 / 3, 1 / 3)
            else:
                vv = (d11 * d20 - d01 * d21) / den; ww = (d00 * d21 - d01 * d20) / den
                bw = (1 - vv - ww, vv, ww)
            out[i] = sum(self.corpo_W[j] * max(0.0, w) for j, w in zip(tri, bw))
        s = out.sum(1, keepdims=True); s[s == 0] = 1
        return out / s

    def _juntar(self):
        nomes = self.nomes; idx = {n: i for i, n in enumerate(nomes)}
        bm = bmesh.new()
        dl = bm.verts.layers.deform.verify()
        col = bm.loops.layers.float_color.new('Col')
        uv = bm.loops.layers.uv.new('UVMap')
        pl = bm.faces.layers.int.new('peca')
        # corpo
        me = self.corpo_ob.data
        vm = []
        for i, v in enumerate(me.vertices):
            nv = bm.verts.new(v.co)
            for j in np.nonzero(self.corpo_W[i])[0]:
                nv[dl][int(j)] = float(self.corpo_W[i, j])
            vm.append(nv)
        for p in me.polygons:
            f = bm.faces.new([vm[j] for j in p.vertices])
            f[pl] = 0; f.smooth = True; f.material_index = 0
            for lo in f.loops:
                lo[col] = (1, 1, 1, 1)
        self.n_corpo = len(vm)
        self.vert_peca = [0] * len(vm)
        FW = [self.corpo_W]
        # peças
        self.formas_idx = {}   # forma -> [(índice do vértice final, nova posição)]
        for pi, pc in enumerate(self.pecas):
            tmp = pc.bm
            bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:]) if pc.sup != 'olho' else None
            P = np.array([v.co[:] for v in tmp.verts], np.float32)
            if isinstance(pc.peso, str) and pc.peso == 'transfere':
                Wp = self._transfere(P)
            elif isinstance(pc.peso, str):
                Wp = np.zeros((len(P), len(nomes)), np.float32); Wp[:, idx[pc.peso]] = 1.0
            elif isinstance(pc.peso, dict):
                Wp = np.zeros((len(P), len(nomes)), np.float32)
                for b, w in pc.peso.items():
                    Wp[:, idx[b]] = w
            else:   # função (co, pesos_transferidos) -> dict
                Wt = self._transfere(P)
                Wp = np.zeros((len(P), len(nomes)), np.float32)
                for i in range(len(P)):
                    tr = {nomes[j]: float(Wt[i, j]) for j in np.nonzero(Wt[i])[0]}
                    for b, w in pc.peso(P[i], tr).items():
                        Wp[i, idx[b]] += w
            Wp = self._top4(Wp)
            FW.append(Wp)
            mapa = {}
            for k, v in enumerate(tmp.verts):
                nv = bm.verts.new(v.co)
                for j in np.nonzero(Wp[k])[0]:
                    nv[dl][int(j)] = float(Wp[k, j])
                mapa[v] = nv
                self.vert_peca.append(pi + 1)
            uvv = {v: pc.uvfn(v.co) for v in tmp.verts} if pc.uvfn else None
            inv = {nv: v for v, nv in mapa.items()}
            l_fio = tmp.verts.layers.float.get('fio'); l_lado = tmp.verts.layers.float.get('lado')
            for fc in tmp.faces:
                try:
                    nf = bm.faces.new([mapa[v] for v in fc.verts])
                except ValueError:
                    continue
                nf[pl] = pi + 1; nf.smooth = pc.suave; nf.material_index = 1 if pc.sup == 'olho' else 0
                for lo in nf.loops:
                    if l_fio is not None:   # r2: mecha de cabelo (R=0 marca, G=fio raiz->ponta, B=lado)
                        ov = inv[lo.vert]
                        lo[col] = (0, ov[l_fio], ov[l_lado] * 0.5 + 0.5, pc.contorno)
                    else:
                        lo[col] = (1, 1, 1, pc.contorno)
                    if uvv:
                        lo[uv].uv = uvv[inv[lo.vert]]
            for fn_nome, fn in pc.formas.items():
                lst = self.formas_idx.setdefault(fn_nome, [])
                for v in tmp.verts:
                    lst.append((mapa[v], fn(Vector(v.co))))
            tmp.free()
        bm.verts.index_update()
        self.final_W = np.concatenate(FW, 0)
        formas = {k: [(v.index, p) for v, p in lst] for k, lst in self.formas_idx.items()}
        bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method='BEAUTY', ngon_method='BEAUTY')
        me2 = bpy.data.meshes.new(self.nome)
        bm.to_mesh(me2); bm.free()
        for mn in ('corpo', 'olho'):
            m = bpy.data.materials.get(self.nome + '_' + mn) or bpy.data.materials.new(self.nome + '_' + mn)
            me2.materials.append(m)
        ob = bpy.data.objects.new(self.nome, me2)
        bpy.context.scene.collection.objects.link(ob)
        for n in nomes:
            ob.vertex_groups.new(name=n)
        # limpa o objeto do corpo
        bpy.data.objects.remove(self.corpo_ob)
        self.formas_v = formas
        return ob

    def _uv(self, ob):
        me = ob.data
        bpy.context.view_layer.objects.active = ob
        for o in bpy.context.scene.objects:
            o.select_set(o == ob)
        bpy.ops.object.mode_set(mode='EDIT')
        bm = bmesh.from_edit_mesh(me)
        for fc in bm.faces:
            fc.select_set(fc.material_index == 0)
        bmesh.update_edit_mesh(me)
        import numpy as _np
        _co = _np.array([v.co[:] for v in bm.verts])
        if not _np.isfinite(_co).all():
            print('  AVISO: vértices NaN', int((~_np.isfinite(_co)).any(1).sum()))
        bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
        try:
            bpy.ops.uv.pack_islands(udim_source='CLOSEST_UDIM', rotate=True, margin=0.005, shape_method='CONCAVE')
        except Exception as e:
            print('  pack', e)
            bpy.ops.uv.pack_islands(rotate=True, margin=0.0035)
        bpy.ops.object.mode_set(mode='OBJECT')

    # --- blend shapes ----------------------------------------------------------------------------------
    def formas(self):
        ob = self.ob; me = ob.data
        ob.shape_key_add(name='Basis', from_mix=False)
        for nome, lst in self.formas_v.items():
            sk = ob.shape_key_add(name=nome, from_mix=False)
            for i, p in lst:
                sk.data[i].co = p
        V = np.array([v.co[:] for v in me.vertices], np.float32)
        Nn = np.array([v.normal[:] for v in me.vertices], np.float32)
        for nome, fn in self.formas_corpo.items():
            dlt = fn(V, Nn)
            sk = ob.shape_key_add(name=nome, from_mix=False)
            nz = np.nonzero(np.abs(dlt).sum(1) > 1e-6)[0]
            for i in nz:
                sk.data[int(i)].co = V3(V[i] + dlt[i])

    # --- armadura ------------------------------------------------------------------------------------------
    def armadura(self):
        ad = bpy.data.armatures.new(self.nome + '_rig')
        arm = bpy.data.objects.new(self.nome + '_rig', ad)
        bpy.context.scene.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode='EDIT')
        eb = {}
        for bn, h, t, p in self.ossos:
            b = ad.edit_bones.new(bn)
            h, t = Vector(h), Vector(t)
            if (t - h).length < 1e-4:
                t = h + Vector((0, 0, 0.03))
            b.head, b.tail = h, t
            if p:
                b.parent = eb[p]; b.use_connect = False
            eb[bn] = b
        # rolo coerente: eixo X do osso o mais próximo possível do X do esqueleto
        for b in ad.edit_bones:
            b.align_roll(Vector((0, -1, 0)) if abs(((b.tail - b.head).normalized()).y) < 0.9 else Vector((0, 0, 1)))
        bpy.ops.object.mode_set(mode='OBJECT')
        self.ob.parent = arm
        mod = self.ob.modifiers.new('Armature', 'ARMATURE'); mod.object = arm
        for pb in arm.pose.bones:
            pb.rotation_mode = 'QUATERNION'
        self.arm = arm
        return arm

# ------------------------------------------------------------------ esqueleto humanoide comum
def esqueleto(B, S_):
    """S_: proporções. Pose de ligação em 'A' (braços a ~45°) para deformar bem nos dois sentidos."""
    hip, wz, cz, nz, hb, ht = S_['hip'], S_['waist'], S_['chest'], S_['neck'], S_['headb'], S_['headt']
    B.osso('root', (0, 0, 0), (0, 0, 0.08), None)
    B.osso('hips', (0, 0, hip), (0, 0, wz), 'root')
    B.osso('spine', (0, 0, wz), (0, 0, cz), 'hips')
    B.osso('chest', (0, 0, cz), (0, 0, nz), 'spine')
    B.osso('neck', (0, 0, nz), (0, 0, hb), 'chest')
    B.osso('head', (0, 0, hb), (0, 0, ht), 'neck')
    B.auxiliares_pt = {}
    ang = math.radians(S_.get('braco_ang', 48))
    for s, sx in (('L', 1), ('R', -1)):
        sh = Vector((sx * S_['shw'], S_.get('shy', 0.0), S_['shz']))
        d = Vector((sx * math.sin(ang), 0, -math.cos(ang)))
        el = sh + d * S_['ua'] + Vector((0, -0.005, 0))
        d2 = (d + Vector((0, -0.12, 0))).normalized()
        wr = el + d2 * S_['fa']
        hd = wr + d2 * S_['hl']
        B.osso('shoulder.' + s, (sx * 0.035, S_.get('shy', 0.0), S_['shz'] - 0.005), sh, 'chest')
        B.osso('upperarm.' + s, sh, el, 'shoulder.' + s)
        B.osso('forearm.' + s, el, wr, 'upperarm.' + s)
        B.osso('hand.' + s, wr, hd, 'forearm.' + s)
        # auxiliares: mesma orientação do osso filho (giram metade dele)
        B.osso('ombro_aux.' + s, sh, sh + d * 0.03, 'shoulder.' + s)
        B.osso('cotovelo.' + s, el, el + d2 * 0.03, 'upperarm.' + s)
        mid = el + d2 * (S_['fa'] * 0.5)
        B.osso('antebraco_tw.' + s, mid, wr, 'forearm.' + s)
        B.auxiliares_pt['ombro_aux.' + s] = np.array(sh[:], np.float32)
        B.auxiliares_pt['cotovelo.' + s] = np.array(el[:], np.float32)
        lx = sx * S_['legx']
        th = Vector((lx, 0, hip)); kn = Vector((lx, -0.006, S_['knee'])); an = Vector((lx, 0.0, S_['ankle']))
        B.osso('thigh.' + s, th, kn, 'hips')
        B.osso('shin.' + s, kn, an, 'thigh.' + s)
        B.osso('foot.' + s, an, an + Vector((0, -S_.get('foot', 0.09), -S_['ankle'] + 0.012)), 'shin.' + s)
        B.osso('quadril_aux.' + s, th, th + (kn - th).normalized() * 0.03, 'hips')
        B.osso('joelho.' + s, kn, kn + (an - kn).normalized() * 0.03, 'thigh.' + s)
        B.auxiliares_pt['quadril_aux.' + s] = np.array(th[:], np.float32)
        B.auxiliares_pt['joelho.' + s] = np.array(kn[:], np.float32)
    # grupos de pesos
    B.grupo('tronco', ['hips', 'spine', 'chest', 'shoulder.L', 'shoulder.R', 'neck', 'quadril_aux.L', 'quadril_aux.R'],
            fator={'shoulder.L': 0.5, 'shoulder.R': 0.5, 'neck': 0.6, 'quadril_aux.L': 0.35, 'quadril_aux.R': 0.35})
    B.grupo('pescoco', ['chest', 'neck', 'head'], fator={'head': 0.5})
    def cab(co, hb=hb):
        k = min(1.0, max(0.0, (co[2] - hb + 0.005) / 0.045))
        return {'head': k, 'neck': 1 - k} if k < 1 else {'head': 1.0}
    B.grupo('cabeca', [], rigido=cab, suave=False)
    for s in ('L', 'R'):
        B.grupo('braco.' + s, ['chest', 'shoulder.' + s, 'ombro_aux.' + s, 'upperarm.' + s, 'cotovelo.' + s, 'forearm.' + s, 'antebraco_tw.' + s, 'hand.' + s],
                fator={'chest': 0.4, 'ombro_aux.' + s: 0.7, 'cotovelo.' + s: 0.75, 'hand.' + s: 0.6})
        B.grupo('mao.' + s, ['antebraco_tw.' + s, 'hand.' + s], fator={'antebraco_tw.' + s: 0.3})
        B.grupo('perna.' + s, ['hips', 'quadril_aux.' + s, 'thigh.' + s, 'joelho.' + s, 'shin.' + s, 'foot.' + s],
                fator={'hips': 0.6, 'quadril_aux.' + s: 0.7, 'joelho.' + s: 0.75, 'foot.' + s: 0.7})
        B.grupo('pe.' + s, ['shin.' + s, 'foot.' + s], fator={'shin.' + s: 0.5})


def sdf_bm(fn, lo, hi, h=0.003, alvo=None, suav=1):
    """peça rígida modelada por campo (capacete, escudo, ombreira): marching cubes + dizimação. Devolve bmesh."""
    v, f = S.malha([S.Prim(fn, '', '', 0.0)], lo, hi, h)
    me = bpy.data.meshes.new('tmp_sdf'); me.from_pydata(v.tolist(), [], f.tolist()); me.update()
    ob = bpy.data.objects.new('tmp_sdf', me); bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    if alvo and len(me.polygons) > alvo:
        bpy.context.view_layer.objects.active = ob
        mod = ob.modifiers.new('dz', 'DECIMATE'); mod.decimate_type = 'COLLAPSE'; mod.ratio = alvo / len(me.polygons)
        bpy.ops.object.modifier_apply(modifier='dz')
    bm = bmesh.new(); bm.from_mesh(me)
    for _ in range(suav):
        bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.3, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
    return bm
