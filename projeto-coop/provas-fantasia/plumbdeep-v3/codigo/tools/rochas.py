# Rochas desenhadas (v3): casco convexo de pontos sobre um elipsoide deformado (planos lascados de verdade),
# cortes de lasca grandes, ESTRATOS inclinados (camadas duras saltam, moles recuam, com degrau nítido), chanfro
# fino nas arestas vivas marcado como "aresta" (o shader pinta o desgaste claro ali) e casca invertida de contorno.
# Exporta por vértice: cor (tom da pedra), alfa = aptidão a musgo assada (face de cima + abrigo), UV1 = (aresta,
# coordenada de estrato), UV2 = (oclusão, curvatura). Materiais: 'rocha' e 'contorno'.
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

def _lin(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]

FORMAS = {
    # forma: (escala x, y, z do elipsoide, nº de pontos, nº de estratos, recuo das camadas, cortes de lasca)
    'bloco':    ((1.0, 0.8, 0.62), 26, 4, 0.05, 5),
    'laje':     ((1.1, 0.9, 0.32), 22, 2, 0.04, 4),
    'pilar':    ((0.75, 0.62, 1.5), 32, 6, 0.05, 5),
    'penhasco': ((1.6, 0.9, 1.5), 40, 7, 0.045, 6),
    'agulha':   ((0.6, 0.52, 2.6), 30, 8, 0.05, 4),
}

def rocha_bm(seed, forma='bloco'):
    rr = random.Random(seed)
    (sx, sy, sz), npts, nest, recuo, ncortes = FORMAS[forma]
    off = Vector((rr.random() * 50, rr.random() * 50, rr.random() * 50))
    bm = bmesh.new()
    pts = []
    for i in range(npts):
        # pontos quase uniformes na esfera (espiral de Fibonacci com tremor), deformados por ruído de baixa freq.
        k = i + 0.5
        z = 1 - 2 * k / npts
        r = math.sqrt(max(0.0, 1 - z * z))
        a = k * 2.39996 + rr.uniform(-0.25, 0.25)
        d = Vector((r * math.cos(a), r * math.sin(a), z))
        m = 1 + 0.32 * noise.noise(d * 1.4 + off) + rr.uniform(-0.1, 0.1)
        p = Vector((d.x * sx, d.y * sy, d.z * sz)) * m
        if forma in ('pilar', 'penhasco', 'agulha') and p.z < 0:
            p.z *= 0.6       # pé mais plano: apoia no chão
        pts.append(bm.verts.new(p))
    res = bmesh.ops.convex_hull(bm, input=pts)
    bmesh.ops.delete(bm, geom=list(set(res.get('geom_interior', []) + res.get('geom_unused', []))), context='VERTS')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # cortes de lasca: planos grandes que arrancam uma fatia (fica uma face plana e limpa)
    for c in range(ncortes):
        a = rr.uniform(0, 6.283); el = rr.uniform(-0.3, 0.75)
        nrm = Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el)))
        ext = max(abs(nrm.x) * sx, abs(nrm.y) * sy, abs(nrm.z) * sz)
        co = nrm * ext * rr.uniform(0.55, 0.78)
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=nrm, clear_outer=True)
        bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
    # triangula faces de buraco grandes antes de estratificar
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    # estratos: planos inclinados (mergulho de 4 a 16°); cada camada tem dureza própria (salta ou recua)
    dip = math.radians(rr.uniform(4, 16)); az = rr.uniform(0, 6.283)
    ns = Vector((math.sin(dip) * math.cos(az), math.sin(dip) * math.sin(az), math.cos(dip)))
    zs = [v.co.dot(ns) for v in bm.verts]
    z0, z1 = min(zs), max(zs)
    # camadas de espessura desigual (fina, grossa, fina...), como sedimento de verdade
    th = [rr.uniform(0.45, 1.6) for _ in range(nest)]
    tot = sum(th)
    B = [z0]
    for t in th:
        B.append(B[-1] + (z1 - z0) * t / tot)
    h = (z1 - z0) / nest
    dur = [rr.uniform(0.0, 1.0) for _ in range(nest + 2)]
    eps = h * 0.06
    for b in range(1, nest):
        for o in (0.0, eps):
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
            bmesh.ops.bisect_plane(bm, geom=geom, plane_co=ns * (B[b] + o), plane_no=ns)
    def camada(z):
        for b in range(nest):
            if z < B[b + 1] - 1e-6 or b == nest - 1:
                return b, (z - B[b]) / max(B[b + 1] - B[b], 1e-6)
        return nest - 1, 1.0
    for v in bm.verts:
        b, f = camada(v.co.dot(ns))
        f = min(max(f, 0.0), 1.0)
        tf = eps / max(B[b + 1] - B[b], 1e-6)
        if b > 0 and f < tf + 1e-4:
            t = min(f / tf, 1.0)
            d = dur[b - 1] * (1 - t) + dur[b] * t
        else:
            d = dur[b]
        k = (d - 0.5) * 2 * recuo - 0.3 * recuo * f       # camada dura salta; o topo da camada afunila
        rad = Vector((v.co.x, v.co.y, 0))
        L = rad.length
        if L > 1e-4:
            v.co += rad / L * k * max(sx, sy) * min(1.0, L / (0.4 * max(sx, sy)))
        v.co += Vector((0.02 * noise.noise(v.co * 6 + off), 0.02 * noise.noise(v.co * 6 + off + Vector((3, 1, 0))), 0.0)) * max(sx, sy)
    bm.normal_update()
    # chanfro fino nas arestas vivas (ângulo diedro > 38°): o desgaste claro é pintado ali
    vivas = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(38)]
    aresta_faces = set()
    if vivas:
        try:
            r = bmesh.ops.bevel(bm, geom=vivas, offset=0.011 * max(sx, sy, sz), offset_type='OFFSET', segments=1, profile=0.5,
                                affect='EDGES', clamp_overlap=True)
            aresta_faces = set(r['faces'])
        except Exception as ex:
            print('  chanfro falhou', ex)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.normal_update()
    # coordenada de estrato depois do chanfro
    est = {}
    for v in bm.verts:
        b, f = camada(v.co.dot(ns))
        est[v] = b + min(max(f, 0.0), 0.999)
    return bm, aresta_faces, est, (z0, z1, h, ns)

def _ao_curv(bm, ao_dist, n=20, seed=3):
    rng = random.Random(seed)
    H = []
    for i in range(n):
        u, v = (i + rng.random()) / n, rng.random()
        r = math.sqrt(u); t = 2 * math.pi * v
        H.append(Vector((r * math.cos(t), r * math.sin(t), math.sqrt(max(0.0, 1 - u)))))
    bvh = BVHTree.FromBMesh(bm)
    ao, cv = {}, {}
    for v in bm.verts:
        nn = v.normal
        tt = nn.orthogonal().normalized(); bb = nn.cross(tt)
        occ = 0.0
        o = v.co + nn * 0.004
        for d in H:
            w = (tt * d.x + bb * d.y + nn * d.z).normalized()
            hit = bvh.ray_cast(o, w, ao_dist)
            if hit[0] is not None:
                occ += 1.0 - 0.5 * (hit[3] / ao_dist)
        # o chão também ocupa: pés das pedras escurecem
        if v.co.z < 0.05 * ao_dist:
            occ += n * 0.25 * (1 - max(v.co.z, -0.2) / (0.05 * ao_dist + 0.2))
        ao[v] = max(0.0, 1.0 - occ / n)
        s, q = 0.0, 0.0
        for e in v.link_edges:
            d = v.co - e.other_vert(v).co
            s += nn.dot(d); q += d.length_squared
        cv[v] = (2.0 * s / q) if q > 1e-12 else 0.0
    return ao, cv

def exportar_rocha(seed, forma, nome, glb_dir, tom='#5A5E62', contorno=0.7, chao=0.12, escala_ao=0.6):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm, aresta, est, (z0, z1, h, ns) = rocha_bm(seed, forma)
    # assenta no chão: o pé da pedra fica um pouco enterrado
    zmin = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= zmin + chao * (z1 - z0) * 0.5
    bm.normal_update()
    sz = max((max(v.co[i] for v in bm.verts) - min(v.co[i] for v in bm.verts)) for i in range(3))
    ao, cv = _ao_curv(bm, escala_ao * sz)
    rr = random.Random(seed + 7)
    base = _lin(tom)
    off = Vector((seed * 1.7, 3.1, 0.4))
    col = bm.loops.layers.float_color.new('Col')
    uv1 = bm.loops.layers.uv.new('UVMap')
    uv2 = bm.loops.layers.uv.new('UV2')
    zmax = max(v.co.z for v in bm.verts)
    for f in bm.faces:
        ar = 1.0 if f in aresta else 0.0
        for lo in f.loops:
            v = lo.vert
            # tom: variação lenta por mancha mineral e camada (cada estrato tem um leve desvio de valor)
            b = math.floor(est[v])
            kb = 0.9 + 0.2 * ((b * 7919 + seed) % 11) / 10.0
            kn = 1 + 0.08 * noise.noise(v.co * 1.3 + off)
            c = [x * kb * kn for x in base]
            # aptidão a musgo: face de cima, abrigada (oclusão média), na metade de cima e onde o ruído deixa
            up = max(0.0, v.normal.z)
            mus = up ** 1.5 * (0.6 + 0.4 * (1 - ao[v])) * (0.5 + 0.5 * noise.noise(v.co * 2.2 + off + Vector((9, 0, 0)))) * 1.6
            mus = max(0.0, min(1.0, mus))
            lo[col] = (c[0], c[1], c[2], mus)
            lo[uv1].uv = (ar, est[v] / 10.0)
            lo[uv2].uv = (ao[v], max(-1.0, min(1.0, cv[v] * 0.08 * sz)))
    # casca invertida (contorno) com normais suaves: segunda malha, material 'contorno'
    me = bpy.data.meshes.new(nome)
    bm.to_mesh(me)
    bm.free()
    m_r = bpy.data.materials.new('rocha'); me.materials.append(m_r)
    ob = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(ob)
    objs = [ob]
    if contorno > 0:
        bh = bmesh.new(); bh.from_mesh(me)
        bmesh.ops.remove_doubles(bh, verts=bh.verts[:], dist=0.0001)
        bh.normal_update()
        for v in bh.verts:
            v.co += v.normal * 0.004 * sz
        cl = bh.loops.layers.float_color.get('Col')
        for f in bh.faces:
            for lo in f.loops:
                lo[cl] = (0.012, 0.014, 0.02, contorno)
        meh = bpy.data.meshes.new(nome + '_c'); bh.to_mesh(meh); bh.free()
        meh.materials.append(bpy.data.materials.new('contorno'))
        oh = bpy.data.objects.new(nome + '_c', meh)
        bpy.context.scene.collection.objects.link(oh)
        objs.append(oh)
    for o in bpy.context.scene.objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = ob
    if len(objs) > 1:
        bpy.ops.object.join()
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.data.color_attributes.active_color_name = 'Col'
    bpy.ops.export_scene.gltf(filepath=os.path.join(glb_dir, nome + '.glb'), export_format='GLB', use_selection=True,
                              export_vertex_color='NAME', export_vertex_color_name='Col', export_all_vertex_colors=True, export_texcoords=True,
                              export_materials='EXPORT', export_yup=True, export_animations=False, export_skins=False)
    ntri = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    print('rocha', nome, forma, 'tris', ntri, flush=True)
    return ntri

if __name__ == '__main__':
    import sys
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp/rochas'
    os.makedirs(out, exist_ok=True)
    for i, f in enumerate(['bloco', 'laje', 'pilar', 'penhasco', 'agulha']):
        exportar_rocha(700 + i, f, 'teste_' + f, out)
