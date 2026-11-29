# Gera os personagens v3b, pinta o atlas, anima e exporta GLB (60 fps).
# Uso: python3 exportar2.py PROJ [--tex 2048] [--sem-anim] nome ...
import sys, os, time, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
import herois2 as H
import pintura as PT
import herois3 as H3
try:
    import inimigos2 as I
    TODOS = dict(H.HEROIS); TODOS.update(H3.HEROIS3); TODOS.update(I.INIMIGOS)
except ImportError:
    TODOS = dict(H.HEROIS); TODOS.update(H3.HEROIS3)
args = sys.argv[1:]
PROJ = args.pop(0)
TEX = 2048
ANIM = True
nomes = []
while args:
    a = args.pop(0)
    if a == '--tex': TEX = int(args.pop(0))
    elif a == '--sem-anim': ANIM = False
    else: nomes.append(a)
GLB = os.path.join(PROJ, 'assets', 'glb'); TXD = os.path.join(PROJ, 'assets', 'tex')
os.makedirs(GLB, exist_ok=True); os.makedirs(TXD, exist_ok=True)
stats = {}; fichas = {}
for nome in nomes or list(TODOS):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 60
    t0 = time.time()
    print('==', nome, flush=True)
    B = TODOS[nome]()
    ob = B.montar()
    B.formas()
    PT.pintar(B, ob.data, TEX, os.path.join(TXD, nome))
    arm = B.armadura()
    acts = []
    if ANIM:
        import poses2 as PS
        import animar2 as A2
        if nome in PS.ACOES:
            for an, clip in PS.ACOES[nome](B).items():
                t1 = time.time()
                acts.append(A2.key_action(arm, an, clip, B))
                print('  ', an, len(clip['frames']), 'q', round(time.time() - t1, 1), 's', flush=True)
                if clip.get('ficha'):
                    fichas.setdefault(nome, {})[an] = clip['ficha']
            A2.finish_actions(arm, acts)
    bpy.context.scene.frame_set(0)
    path = os.path.join(GLB, nome + '.glb')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_animations=bool(acts), export_animation_mode='ACTIONS',
                              export_force_sampling=False, export_vertex_color='NAME', export_vertex_color_name='Col', export_all_vertex_colors=True,
                              export_texcoords=True, export_tangents=True, export_normals=True, export_materials='EXPORT',
                              export_yup=True, export_skins=True, export_morph=True, export_morph_normal=False, export_morph_tangent=False,
                              export_optimize_animation_size=False, export_def_bones=False)
    # r1: peças que se soltam na morte (elmo, ombreira): uma cópia rígida em pose de ligação, mesma UV do atlas
    for chave, ossos in B.info.get('soltas', {}).items():
        idxs = [i + 1 for i, pc in enumerate(B.pecas) if pc.nome in (chave, chave + '_L')]
        if not idxs:
            continue
        import bmesh as _bm
        bm = _bm.new(); bm.from_mesh(ob.data)
        pl = bm.faces.layers.int.get('peca')
        _bm.ops.delete(bm, geom=[f for f in bm.faces if f[pl] not in idxs], context='FACES')
        me2 = bpy.data.meshes.new(nome + '_' + chave); bm.to_mesh(me2); bm.free()
        if me2.shape_keys:
            pass
        o2 = bpy.data.objects.new(nome + '_' + chave, me2); bpy.context.scene.collection.objects.link(o2)
        for o in bpy.context.scene.objects:
            o.select_set(o == o2)
        bpy.context.view_layer.objects.active = o2
        bpy.ops.export_scene.gltf(filepath=os.path.join(GLB, nome + '_' + chave + '.glb'), export_format='GLB', use_selection=True,
                                  export_animations=False, export_skins=False, export_morph=False, export_materials='NONE', export_yup=True)
        print('  solta', chave, len(me2.vertices), 'v', flush=True)
    me = ob.data
    stats[nome] = dict(verts=len(me.vertices), tris=sum(len(p.vertices) - 2 for p in me.polygons), ossos=len(arm.data.bones),
                       formas=len(me.shape_keys.key_blocks) - 1 if me.shape_keys else 0, acoes=len(acts), t=round(time.time() - t0, 1),
                       kb=round(os.path.getsize(path) / 1024, 1), luz=[round(x, 4) for x in B.info.get('lanterna', (0, 0, 0))])
    print(nome, stats[nome], flush=True)
p = os.path.join(GLB, 'stats3.json')
prev = json.load(open(p)) if os.path.exists(p) else {}
prev.update(stats); json.dump(prev, open(p, 'w'), indent=1, ensure_ascii=False)
if fichas:
    p = os.path.join(PROJ, 'assets', 'fichas3.json')
    prev = json.load(open(p)) if os.path.exists(p) else {}
    prev.update(fichas); json.dump(prev, open(p, 'w'), indent=1, ensure_ascii=False)
