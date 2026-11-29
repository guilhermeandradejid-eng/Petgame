# r1: TESTE AUTOMÁTICO DE DEFORMAÇÃO. Para cada ação e quadro amostrado, avalia a malha deformada (depsgraph) e mede
# autointerseções entre grupos que não podem se cruzar (braço x cabeça, saia/tabardo x coxa, braço x tronco) com
# BVHTree.overlap. Lista os quadros que falham. Uso: python3 teste_deformacao.py PROJ nome... > relatório
import sys, os, json
import bpy, bmesh
from mathutils.bvhtree import BVHTree

PROJ = sys.argv[1]; nomes = sys.argv[2:]
CAB = {'head', 'neck', 'pluma', 'barba', 'capuz', 'chapeu1', 'chapeu2', 'chapeu3', 'tranca', 'elmo'}
def braco(s): return {'upperarm.' + s, 'forearm.' + s, 'hand.' + s, 'cotovelo.' + s, 'antebraco_tw.' + s}
COXA = {'thigh.L', 'thigh.R', 'shin.L', 'shin.R', 'joelho.L', 'joelho.R'}
SAIA = {'tabardo', 'manto'}
TRONCO = {'chest', 'spine'}
PARES = [('braco.L x cabeca', braco('L'), CAB), ('braco.R x cabeca', braco('R'), CAB), ('saia x coxa', SAIA, COXA),
         ('braco.L x tronco', {'forearm.L', 'hand.L'}, TRONCO), ('braco.R x tronco', {'forearm.R', 'hand.R'}, TRONCO)]
out = {}
for nome in nomes:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(PROJ, 'assets', 'glb', nome + '.glb'))
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    ob = [o for o in bpy.data.objects if o.type == 'MESH' and o.find_armature() == arm][0]
    me = ob.data
    vg = {g.index: g.name for g in ob.vertex_groups}
    dom = []
    for v in me.vertices:
        best = max(v.groups, key=lambda g: g.weight, default=None)
        dom.append(vg[best.group] if best else '')
    # só faces do corpo (material 0); as faces do olho ficam de fora
    tris_por = {}
    for p in me.polygons:
        if p.material_index != 0:
            continue
        ossos = {dom[i] for i in p.vertices}
        if len(ossos) == 1:
            tris_por.setdefault(next(iter(ossos)), []).append(list(p.vertices))
    res = {}
    for act in bpy.data.actions:
        if arm.animation_data is None:
            arm.animation_data_create()
        arm.animation_data.action = act
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        falhas = []
        for f in range(f0, f1 + 1, 3):
            bpy.context.scene.frame_set(f)
            dg = bpy.context.evaluated_depsgraph_get()
            ev = ob.evaluated_get(dg)
            m2 = ev.to_mesh()
            co = [ob.matrix_world @ v.co for v in m2.vertices]
            for rot, A, Bset in PARES:
                ta = [t for b in A for t in tris_por.get(b, [])]
                tb = [t for b in Bset for t in tris_por.get(b, [])]
                if not ta or not tb:
                    continue
                ba = BVHTree.FromPolygons(co, ta); bb = BVHTree.FromPolygons(co, tb)
                n = len(ba.overlap(bb))
                if n > 6:
                    falhas.append((f, rot, n))
            ev.to_mesh_clear()
        if falhas:
            res[act.name] = falhas
        print(nome, act.name, 'quadros', f1 - f0 + 1, 'falhas', len(falhas), falhas[:4], flush=True)
    out[nome] = res
json.dump(out, open(os.path.join(PROJ, '..', 'out', os.environ.get('RODADA', 'r1'), 'deformacao_' + '_'.join(nomes) + '.json'), 'w'), indent=1)
