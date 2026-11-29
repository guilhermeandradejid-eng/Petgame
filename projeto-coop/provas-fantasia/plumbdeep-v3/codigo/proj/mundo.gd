extends Node3D
const _U = preload("res://util.gd")
# A Mata de Lume vista do terraço da Poça: terreno contínuo (terraço, degraus, floresta de fungos, Poço, parede
# distante), rochas, lajes, musgo e grama em MultiMesh, fungos acesos, a coluna de pedra com a estaca da guilda,
# os fios de lanternas, o acampamento rival, a Cascata, a Coluna do Meio-Dia, o Sino pela fenda e as 3 lâminas.
const A := "res://assets/"
static var sh_cache := {}
static var tex_cache := {}
static var nivel_pc := false      # r2: texturas de 1024 no PC, 512 no iPhone
var pc := false
var lite := false
var dados := {}
var agua_mat: ShaderMaterial
var laminas := []
var feixe: MeshInstance3D
var fogs := []
const COLUNA := Vector3(6.0, 0.0, -118.0)
const POCA := Vector3(0.3, -0.07, 0.2)

static func sh(n: String) -> Shader:
	if not sh_cache.has(n):
		sh_cache[n] = load("res://shaders/%s.gdshader" % n)
	return sh_cache[n]

static func bl(p: Array) -> Vector3:
	return Vector3(p[0], p[2], -p[1])

# r2 (cenário): texturas de detalhe pintadas por código (tools/texturas_cenario.py), com mipmaps; no PC 1024 e
# no iPhone a metade (_m). Importadas pelo Godot (VRAM S3TC/BPTC no PC, ETC2/ASTC na web) quando existir o .import.
static func tex_cen(nome: String) -> Texture2D:
	var path := "res://assets/tex/cen_%s%s.png" % [nome, "" if nivel_pc else "_m"]
	if nome == "caustica":
		path = "res://assets/tex/cen_caustica.png"
	if tex_cache.has(path):
		return tex_cache[path]
	var t2: Texture2D = null
	if ResourceLoader.exists(path):
		t2 = load(path)
	else:
		var img := Image.load_from_file(_U.gp(path))
		img.generate_mipmaps()
		t2 = ImageTexture.create_from_image(img)
	tex_cache[path] = t2
	return t2

static func texturas(m: ShaderMaterial, nomes: Array) -> void:
	for n in nomes:
		m.set_shader_parameter("tex_" + n, tex_cen(n))
		if n != "caustica":
			m.set_shader_parameter("tex_" + n + "_n", tex_cen(n + "_n"))

static func mat_para(mn: String, extra := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	match mn:
		"madeira":
			m.shader = sh("madeira"); texturas(m, ["madeira"])
		"grama":
			m.shader = sh("grama")
		"planta":
			m.shader = sh("planta")
		"cogumelo":
			m.shader = sh("cogumelo")
		"bicho":
			m.shader = sh("bicho")
		"resina":
			m.shader = sh("resina")
		"emis":
			m.shader = sh("emis")
		"metal":
			m.shader = sh("mini"); m.set_shader_parameter("metal", 1.0)
		"mini":
			m.shader = sh("mini")
		"rocha":
			m.shader = sh("rocha"); texturas(m, ["pedra", "caustica"])
		"contorno":
			m.shader = sh("contorno"); m.set_shader_parameter("px", 1.4)
			return m
		"chao":
			m.shader = sh("chao"); texturas(m, ["pedra", "terra", "laje", "caustica"])
		_:
			m.shader = sh("terreno")
	if mn == "mini" and extra.get("tex_k", 0.0) > 0.0:
		texturas(m, ["pedra"])
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	return m

static func malha(n: String, extra := {}, forcar := "") -> ArrayMesh:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(_U.gp(A + "glb/" + n + ".glb"), st)
	var sc := doc.generate_scene(st) as Node3D
	var mis := sc.find_children("*", "MeshInstance3D", true, false)
	var mi: MeshInstance3D = mis[0]
	var m: ArrayMesh = mi.mesh.duplicate()
	# r2: GLB com mais de um objeto (poste2/guincho2: ferragens + vigas de madeira) vira uma malha só
	for j in range(1, mis.size()):
		var outra: MeshInstance3D = mis[j]
		var xf := mi.transform.affine_inverse() * outra.transform
		for si in outra.mesh.get_surface_count():
			var arr := outra.mesh.surface_get_arrays(si)
			if not xf.is_equal_approx(Transform3D.IDENTITY):
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for vi in vs.size():
					vs[vi] = xf * vs[vi]
				arr[Mesh.ARRAY_VERTEX] = vs
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			m.surface_set_material(m.get_surface_count() - 1, outra.mesh.surface_get_material(si))
	for i in m.get_surface_count():
		var mn: String = m.surface_get_material(i).resource_name if m.surface_get_material(i) else "cor"
		if forcar != "" and mn == "cor":
			mn = forcar
		m.surface_set_material(i, mat_para(mn, extra))
	sc.free()
	return m

func inst(mesh: Mesh, pos: Vector3, rot := 0.0, s := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot
	mi.scale = Vector3.ONE * s
	mi.extra_cull_margin = 2000.0
	add_child(mi)
	return mi

func multi(mesh: Mesh, pts: Array, escala := 1.0, cast := true, filtro := -1) -> MultiMeshInstance3D:
	var sel := []
	for p in pts:
		if filtro < 0 or int(p[5]) == filtro:
			sel.append(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = sel.size()
	for i in sel.size():
		var p: Array = sel[i]
		var b := Basis(Vector3.UP, p[3]).scaled(Vector3.ONE * p[4] * escala)
		mm.set_instance_transform(i, Transform3D(b, bl(p)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-2000, -2000, -2000), Vector3(4000, 4000, 4000))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (cast and pc) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

func construir(opts := {}) -> void:
	pc = opts.get("pc", false)
	lite = opts.get("lite", false)
	nivel_pc = pc
	dados = JSON.parse_string(FileAccess.get_file_as_string(A + "mundo.json"))
	inst(malha("terraco", {"esc": 1.0, "tom": 0.8, "placas": 0.0, "curv_k": 1.0, "caustica_k": 1.0}), Vector3.ZERO)
	inst(malha("abismo", {"esc": 0.06, "curv_k": 2.5, "tom": 1.0}), Vector3.ZERO)
	for k in 3:
		multi(malha("rocha%d" % k, {"esc": 1.2, "curv_k": 3.0, "tom": 0.8, "caustica_k": 1.0, "tex_esc": 0.26}), dados["pedra"], 1.0, true, k)
		multi2(malha("ladrilho%d" % k, {"tom": 0.6, "lavagem": 0.85, "tex_k": 1.0, "tex_esc": 0.45}, "mini"), dados["ruina"], k)
		multi2(malha("fungo%d" % k, {"esc": 2.0, "energia": 0.85, "dessat": 0.38, "base_acesa": 0.45, "reage": 1.0, "reage_alt": 0.9, "pulsa": 1.0}, "mini"), dados["fungo_peq"], k)
		multi(malha("fungo%d" % k, {"esc": 0.3, "energia": 1.3, "base_acesa": 0.5, "nevoa_k": 0.45, "dessat": 0.3, "pulsa": 1.0}, "mini"), dados["fungo_gig"], 1.0, false, k)
	multi2(malha("coluna_ruina", {"tom": 0.58, "lavagem": 0.85, "tex_k": 1.0, "tex_esc": 0.35}, "mini"), dados["colunas"], 0, true)
	marcos()
	multi(malha("musgo", {"altura": 0.08, "vento_k": 0.3, "tom": 0.5}, "tufo"), dados["musgo"], 0.8, false)
	# r2: a grama de maquete (3 lâminas) deu lugar à grama estilizada em touceiras, flora, fauna e clima
	flora()
	fauna()
	clima()
	# o Sino de Thessimor, 500 m abaixo, visto pela fenda (a escala é a do Sino, a distância a da fenda)
	var sino := inst(malha("sino", {}, "mini"), Vector3(7.2, -46.0, -16.0), 0.0, 7.0)
	sino.set_surface_override_material(0, null)
	var smat := ShaderMaterial.new(); smat.shader = sh("emis"); smat.set_shader_parameter("energia", 1.4)
	smat.set_shader_parameter("apagado", Color(0.5, 0.3, 0.12))
	for i in sino.mesh.get_surface_count():
		sino.set_surface_override_material(i, smat)
	luz_cartao(Vector3(7.2, -48.0, -16.0), Color(0.85, 0.55, 0.22), 18.0, 0.55)
	# a poça
	var ag := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(10.0, 7.0)
	ag.mesh = pm
	ag.position = POCA
	agua_mat = ShaderMaterial.new(); agua_mat.shader = load("res://fx/fx_agua.gdshader")
	agua_mat.set_shader_parameter("centro", POCA)
	agua_mat.set_shader_parameter("tex_caustica", tex_cen("caustica"))
	agua_mat.set_shader_parameter("caustica_k", 1.0)
	ag.material_override = agua_mat
	add_child(ag)
	lanternas()
	cascata()
	goteiras()
	coluna_luz()
	laminas_nevoa()
	if pc:
		# [PC] névoa volumétrica de altura nos degraus e no penhasco (abaixo e atrás do plano de jogo)
		for d in [[Vector3(0, -7.0, -16.0), Vector3(70, 12, 18), 0.06], [Vector3(-8, -3.5, -9.5), Vector3(40, 4, 6), 0.035], [Vector3(14, -10.0, -30.0), Vector3(60, 16, 20), 0.05]]:
			var fv := FogVolume.new()
			fv.size = d[1]
			fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			var fm := FogMaterial.new(); fm.density = d[2]; fm.albedo = Color(0.45, 0.52, 0.62); fm.emission = Color(0.015, 0.025, 0.035)
			fm.height_falloff = 0.08
			fv.material = fm
			fv.position = d[0]
			add_child(fv)

func multi2(mesh: Mesh, pts: Array, filtro := -1, altura := false) -> MultiMeshInstance3D:
	# instâncias com inclinação: [x, y, z, yaw, s, k, eixo_x, eixo_z, ângulo] (eixo no plano do chão, Godot)
	var sel := []
	for p in pts:
		if filtro < 0 or int(p[5]) == filtro:
			sel.append(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = sel.size()
	for i in sel.size():
		var p: Array = sel[i]
		var sc := Vector3.ONE * float(p[4])
		if altura:
			sc = Vector3(1.0, float(p[4]), 1.0)
		var b := Basis(Vector3.UP, p[3]).scaled(sc)
		var ax := Vector3(float(p[6]), 0.0, float(p[7]))
		if ax.length() > 0.01 and absf(float(p[8])) > 0.0:
			b = Basis(ax.normalized(), float(p[8])) * b
		mm.set_instance_transform(i, Transform3D(b, bl(p)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-2000, -2000, -2000), Vector3(4000, 4000, 4000))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pc else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

var postes := []
var halos_postes := []     # v3: os halos das lanternas dos postes (a cena balança e tremula no choque)
var cortinas := []
func marcos() -> void:
	# ponte de tronco sobre a fenda, guincho da guilda na beira, postes de lanterna nas trilhas, o Dente e o povoado
	var p: Array = dados["ponte"]
	inst(malha("tronco", {"tom": 0.7, "lavagem": 0.8}, "mini"), bl(p), -float(p[3]))
	var g: Array = dados["guincho"]
	inst(malha("guincho2", {}, "mini"), bl(g), -float(g[3]))
	var pm := malha("poste2", {}, "mini")
	for q in dados["postes"]:
		inst(pm, bl(q), float(q[3]))
		var lp := bl(q) + Basis(Vector3.UP, float(q[3])) * Vector3(0.33, 1.36, 0.0)
		postes.append(lp)
		halos_postes.append(luz_cartao(lp, Color(1.0, 0.62, 0.25), 1.1, 0.9 if pc else 0.6))
	postes.append(bl(g) + Basis(Vector3.UP, -float(g[3])) * Vector3(0.0, 2.45, -1.6))
	luz_cartao(postes[-1], Color(1.0, 0.62, 0.25), 1.2, 0.9 if pc else 0.6)
	var dn: Array = dados["dente"]
	inst(malha("dente", {"esc": 0.03, "curv_k": 2.0, "tom": 0.9}), bl(dn), 0.3)
	# o povoado da parede distante: janelas em cachos (retângulos com caixilho, não pontos)
	var J: Array = dados["janelas"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new(); q.size = Vector2(1, 1.5)
	var m := ShaderMaterial.new(); m.shader = sh("janela")
	m.set_shader_parameter("forca", 2.4 if pc else 1.8)
	m.render_priority = -2
	q.material = m
	mm.mesh = q
	mm.instance_count = J.size()
	for i in J.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 8.0 * float(J[i][3])), bl(J[i])))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-2000, -2000, -2000), Vector3(4000, 4000, 4000))
	add_child(mmi)
	for c in [[Vector3(-150, -110, -810), 70.0], [Vector3(30, -40, -820), 80.0], [Vector3(210, -190, -800), 60.0]]:
		luz_cartao(c[0], Color(1.0, 0.58, 0.22), c[1], 0.35 if pc else 0.25)
	luz_cartao(bl(dn) + Vector3(0, 260, 0), Color(1.0, 0.6, 0.25), 90.0, 0.18)
	# névoa que sobe do abismo pela beira do penhasco: volumes cel em pé, bordas recortadas
	for k in 4:
		var nv := cartao_nevoa(Vector3(-24.0 + k * 16.0, -6.0, -12.5 - k * 1.5), Vector2(26, 14), 0.55, 0.09, false)
		nv.material_override.set_shader_parameter("deriva", Vector2(0.4, -1.2))
		nv.material_override.set_shader_parameter("vertical", 1.0)

func luz_cartao(p: Vector3, c: Color, tam: float, forca: float, bb := true) -> MeshInstance3D:
	# brilho pintado num cartão aditivo (halo de lanterna, do Sino, da isca): igual nos dois renderers
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(tam, tam)
	mi.mesh = q
	var m := ShaderMaterial.new(); m.shader = sh("halo")
	m.set_shader_parameter("cor", c); m.set_shader_parameter("forca", forca); m.set_shader_parameter("billboard", 1.0 if bb else 0.0)
	mi.material_override = m
	mi.position = p
	mi.extra_cull_margin = 2000.0
	add_child(mi)
	return mi

func lanternas() -> void:
	var L: Array = dados["lanternas"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	var m := ShaderMaterial.new(); m.shader = sh("halo")
	m.set_shader_parameter("cor", Color(1.0, 0.6, 0.22)); m.set_shader_parameter("forca", 1.1 if pc else 0.45); m.set_shader_parameter("nucleo", 0.5)
	q.material = m
	mm.mesh = q
	mm.instance_count = L.size()
	for i in L.size():
		var p := bl(L[i])
		var s := 0.55 if p.y > -20.0 else 7.0
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-2000, -2000, -2000), Vector3(4000, 4000, 4000))
	add_child(mmi)
	# a corda que liga as lanternas perto
	for r in dados["rival"]:
		luz_cartao(bl(r), Color(0.6, 0.75, 1.0), 12.0, 0.5)

func cascata() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(-72.0, 0.0, -205.0)
	var N := 16
	var y0 := -380.0; var y1 := 320.0
	for i in N:
		var a0 := deg_to_rad(-70.0 + 140.0 * i / N); var a1 := deg_to_rad(-70.0 + 140.0 * (i + 1) / N)
		var p0 := c + Vector3(sin(a0) * 16.0, 0, cos(a0) * 8.0)
		var p1 := c + Vector3(sin(a1) * 16.0, 0, cos(a1) * 8.0)
		var u0 := float(i) / N; var u1 := float(i + 1) / N
		for v in [[p0, u0, y0], [p1, u1, y0], [p1, u1, y1], [p0, u0, y0], [p1, u1, y1], [p0, u0, y1]]:
			st.set_uv(Vector2(v[1], 0)); st.add_vertex(Vector3(v[0].x, v[2], v[0].z + (v[2] - y1) * -0.02))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := ShaderMaterial.new(); m.shader = sh("cascata")
	mi.material_override = m
	mi.extra_cull_margin = 2000.0
	add_child(mi)
	# nuvem da base: cartões de névoa em pé
	for k in 5:
		var nv := cartao_nevoa(Vector3(-72.0 + (k - 2) * 20.0, -300.0 + k * 14.0, -198.0 + k * 4.0), Vector2(90, 70), 0.6, 0.05, false)
		nv.rotation_degrees.x = 0.0

func coluna_luz() -> void:
	feixe = MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 9.0; cm.bottom_radius = 12.0; cm.height = 420.0; cm.cap_top = false; cm.cap_bottom = false
	cm.radial_segments = 32
	feixe.mesh = cm
	feixe.position = COLUNA + Vector3(0, 80.0, 0)
	var m := ShaderMaterial.new(); m.shader = sh("feixe"); m.set_shader_parameter("forca", 0.12 if pc else 0.02)
	feixe.material_override = m
	feixe.extra_cull_margin = 2000.0
	add_child(feixe)
	# poça de luz no chão da floresta
	luz_cartao(COLUNA + Vector3(0, -128.0, 0), Color(1.0, 0.8, 0.45), 40.0, 0.2, false).rotation_degrees.x = -90.0

func cartao_nevoa(p: Vector3, tam: Vector2, dens: float, esc: float, horizontal := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = tam
	mi.mesh = q
	var m := ShaderMaterial.new(); m.shader = sh("nevoa")
	m.set_shader_parameter("densidade", dens); m.set_shader_parameter("escala", esc)
	if pc:
		m.set_shader_parameter("cor", Color(0.42, 0.48, 0.56))
	mi.material_override = m
	mi.position = p
	if horizontal:
		mi.rotation_degrees.x = -90.0
	mi.extra_cull_margin = 2000.0
	add_child(mi)
	return mi

# goteiras do teto: três rasgos no teto da caverna soltam cortinas de água e um fio de luz fria (no lugar da chuva)
const CORTINAS := [[Vector3(-7.4, 0.0, -1.9), 2.0], [Vector3(7.6, 0.0, 1.0), 1.4], [Vector3(-13.0, 0.0, 5.5), 2.6], [Vector3(2.5, 0.0, -9.5), 3.0]]
func goteiras() -> void:
	for c in CORTINAS:
		var pos: Vector3 = c[0]
		cortinas.append(c)
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(c[1], 40.0)
		mi.mesh = q
		var m := ShaderMaterial.new(); m.shader = sh("cortina")
		mi.material_override = m
		mi.position = pos + Vector3(0, 18.0, 0)
		mi.extra_cull_margin = 2000.0
		add_child(mi)
		# fio de luz fria que desce pelo rasgo
		var fx := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = c[1] * 0.35; cm.bottom_radius = c[1] * 0.9; cm.height = 40.0; cm.cap_top = false; cm.cap_bottom = false
		fx.mesh = cm
		var fm := ShaderMaterial.new(); fm.shader = sh("feixe")
		fm.set_shader_parameter("forca", 0.06 if pc else 0.03)
		fm.set_shader_parameter("cor", Color(0.55, 0.72, 0.85))
		fm.set_shader_parameter("y0", -1.0); fm.set_shader_parameter("y1", 40.0)
		fx.material_override = fm
		fx.position = pos + Vector3(0, 18.0, 0)
		fx.extra_cull_margin = 2000.0
		add_child(fx)

func laminas_nevoa() -> void:
	# 3 lâminas a 30, 120 e 400 m da câmera (todas abaixo e atrás do plano de jogo)
	var defs := [[Vector3(0, -14.0, -26.0), Vector2(140, 36), 0.45, 0.06], [Vector3(10, -80.0, -100.0), Vector2(520, 140), 0.5, 0.018], [Vector3(0, -250.0, -330.0), Vector2(1400, 500), 0.6, 0.006]]
	if lite:
		defs = [defs[0], defs[2]]
	for d in defs:
		var mi := cartao_nevoa(d[0], d[1], d[2], d[3])
		laminas.append(mi)

func passo(t: float) -> void:
	RenderingServer.global_shader_parameter_set("rajada", rajada_em(t))
	for i in 4:
		RenderingServer.global_shader_parameter_set("lb%d" % i, pocas_frias[i] if i < pocas_frias.size() else Vector4(0, -999, 0, 0))
	RenderingServer.global_shader_parameter_set("lb_cor", Vector4(COR_FRIA.r, COR_FRIA.g, COR_FRIA.b, 1.0))
	if agua_mat:
		agua_mat.set_shader_parameter("tempo", t)
	# poças de luz quente pintadas (iguais nos dois renderers): lq3..lq9 são os postes e o guincho
	# v3: lq0..lq3 ficam para as lanternas de cinto dos 4 heróis; os postes usam lq4..lq9
	for i in range(min(postes.size(), 6)):
		var lp: Vector3 = postes[i]
		var tremor := 1.0 + 0.04 * sin(t * 11.0 + i * 2.1) + 0.03 * sin(t * 17.0 + i)
		RenderingServer.global_shader_parameter_set("lq%d" % (i + 4), Vector4(lp.x, lp.y, lp.z, 2.7 * tremor))

# ======================================================================================== r2: cenário vivo
# Grama estilizada em touceiras (PC: 3 tamanhos em blocos de 8 m com LOD por distância; iPhone: a touceira
# econômica, 1 chamada), samambaias, fios pendentes, cogumelos e flores luminosas (tools/cenario_r2.py, flora.json),
# fauna ambiente (mariposas nas lanternas, morcegos no fundo, vagalumes e esporos-luz, sapos-luz, besouros, peixes
# na poça), névoa baixa que rasteja, feixes com volume (PC) e poças frias pintadas dos cogumelos.
var flora_d := {}
var pocas_frias: Array = []
const COR_FRIA := Color(0.16, 0.62, 0.66)

func lod_blocos(near: Mesh, far: Mesh, pts: Array, celula := 8.0, r_lod := 26.0, escala_far := 1.0) -> void:
	# [PC] blocos de 8 m: a touceira cheia até r_lod e a econômica depois (visibility_range com fade)
	var blocos := {}
	for p in pts:
		var q := bl(p)
		var k := Vector2i(floori(q.x / celula), floori(q.z / celula))
		if not blocos.has(k):
			blocos[k] = []
		blocos[k].append(p)
	for k in blocos:
		var a: MultiMeshInstance3D = multi(near, blocos[k], 1.0, false)
		var c := Vector3((k.x + 0.5) * celula, 0, (k.y + 0.5) * celula)
		a.custom_aabb = AABB(c - Vector3(celula, 3, celula) - a.position, Vector3(celula * 2, 6, celula * 2))
		a.visibility_range_end = r_lod
		a.visibility_range_end_margin = 4.0
		a.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if far:
			var b: MultiMeshInstance3D = multi(far, blocos[k], escala_far, false)
			b.custom_aabb = a.custom_aabb
			b.visibility_range_begin = r_lod
			b.visibility_range_begin_margin = 4.0

func flora() -> void:
	flora_d = JSON.parse_string(FileAccess.get_file_as_string(A + "flora.json"))
	var G: Array = flora_d["grama"]
	var gm_mesh := malha("grama_m", {"altura": 0.3})
	if pc:
		var mm := [malha("grama0", {"altura": 0.19}), malha("grama1", {"altura": 0.3}), malha("grama2", {"altura": 0.44})]
		for k in 3:
			lod_blocos(mm[k], gm_mesh if k > 0 else null, G[k], 8.0, 26.0)
	else:
		var gmi: Array = flora_d["grama_m"]
		if lite:
			gmi = gmi.slice(0, gmi.size() / 2)
		multi(gm_mesh, gmi, 1.0, false)
	multi(malha("samambaia", {"altura": 0.45, "base_cor": Vector3(0.010, 0.02, 0.016), "meio_cor": Vector3(0.03, 0.068, 0.045), "ponta_cor": Vector3(0.075, 0.15, 0.09)}), flora_d["samambaia"], 1.0, false)
	var P: Array = flora_d["pendente"]
	multi(malha("pendente_musgo", {"pendente": 1.0, "altura": 1.2, "base_cor": Vector3(0.02, 0.03, 0.02), "meio_cor": Vector3(0.05, 0.08, 0.045), "ponta_cor": Vector3(0.09, 0.13, 0.07)}), P[0], 1.0, false)
	multi(malha("pendente_raiz", {"pendente": 1.0, "altura": 1.6, "base_cor": Vector3(0.016, 0.011, 0.008), "meio_cor": Vector3(0.05, 0.035, 0.022), "ponta_cor": Vector3(0.075, 0.055, 0.035)}), P[1], 1.0, false)
	# cogumelos: três famílias de luz (ciano da mata, violeta-azulado, verde-limão) e flores âmbar-pálido
	var C: Array = flora_d["cogumelo"]
	var cores := [[Color(0.18, 0.78, 0.78), 1.0 if pc else 0.8], [Color(0.42, 0.36, 0.95), 0.9 if pc else 0.75], [Color(0.55, 0.95, 0.35), 0.8 if pc else 0.65]]
	for k in 3:
		var c: Color = cores[k][0]
		multi(malha("cogu%d" % k, {"cor_luz": Vector3(c.r, c.g, c.b), "energia": cores[k][1] * (1.35 if pc else 1.0), "altura": 0.2}), C[k], 1.0, false)
	multi(malha("flor", {"cor_luz": Vector3(0.95, 0.72, 0.42), "energia": 0.9 if pc else 0.7, "cor_base": Vector3(0.02, 0.035, 0.02), "altura": 0.15}), flora_d["flor"], 1.0, false)
	# poças frias pintadas nas 4 maiores aglomerações de cogumelos (a bioluminescência acende o chão)
	var soma := {}
	for k in 3:
		for p in C[k]:
			var q := bl(p)
			var cel := Vector2i(roundi(q.x / 2.5), roundi(q.z / 2.5))
			soma[cel] = soma.get(cel, []) + [q]
	var ord := soma.keys()
	ord.sort_custom(func(a, b): return soma[a].size() > soma[b].size())
	for i in mini(4, ord.size()):
		var lst: Array = soma[ord[i]]
		var cc := Vector3.ZERO
		for q in lst:
			cc += q
		cc /= lst.size()
		pocas_frias.append(Vector4(cc.x, cc.y + 0.1, cc.z, 1.6 + 0.25 * lst.size()))
		if pc:
			var l := OmniLight3D.new()
			l.light_color = COR_FRIA; l.omni_range = 2.6; l.light_energy = 0.7; l.omni_attenuation = 1.6
			l.light_volumetric_fog_energy = 0.6
			l.position = cc + Vector3(0, 0.25, 0)
			add_child(l)

func mm_pontos(mesh: Mesh, pts: Array, escala := 1.0) -> MultiMeshInstance3D:
	# instâncias por posição de Godot (Vector3) e escala; yaw sorteado
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = pts.size()
	var rr := RandomNumberGenerator.new(); rr.seed = pts.size() * 31 + 7
	for i in pts.size():
		var e = pts[i]
		var p: Vector3 = e if e is Vector3 else e[0]
		var s: float = escala if e is Vector3 else float(e[1]) * escala
		var b := Basis(Vector3.UP, rr.randf() * TAU).scaled(Vector3.ONE * s)
		if not (e is Vector3) and e.size() > 2:
			var dv: Vector3 = e[2]
			b = Basis(dv, Vector3.UP, dv.cross(Vector3.UP)).scaled(Vector3.ONE * s)
		mm.set_instance_transform(i, Transform3D(b, p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-2000, -2000, -2000), Vector3(4000, 4000, 4000))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

func cartoes(sh_nome: String, pts: Array, params: Dictionary) -> MultiMeshInstance3D:
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	var m := ShaderMaterial.new(); m.shader = sh(sh_nome)
	for k in params:
		m.set_shader_parameter(k, params[k])
	q.material = m
	return mm_pontos(q, pts)

func fauna() -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = 404
	# mariposas: 3 a 4 em volta de cada lanterna de poste (a origem é a lanterna)
	var mp := []
	for lp in postes:
		for k in rr.randi_range(3, 4):
			mp.append([lp + Vector3(0, -0.05, 0), rr.randf_range(1.2, 1.6)])
	var mt := malha("mariposa", {"tipo": 0, "cor": Vector3(0.06, 0.05, 0.04)})
	mm_pontos(mt, mp)
	# morcegos: cruzam o fundo (sobre o penhasco e a fenda), cada um no seu ciclo; eixo X = direção do voo
	var mb := []
	for k in 7:
		var o := Vector3(rr.randf_range(-10, 10), rr.randf_range(3.0, 9.0), rr.randf_range(-26.0, -12.0))
		var dir := Vector3(1.0 if k % 2 == 0 else -1.0, 0, rr.randf_range(-0.3, 0.3)).normalized()
		mb.append([o, rr.randf_range(1.8, 3.0), dir])
	var bt := malha("morcego", {"tipo": 1, "cor": Vector3(0.012, 0.012, 0.016), "vao": 46.0})
	mm_pontos(bt, mb)
	# sapos-luz e besouros (flora.json: fora do miolo do combate, na beira úmida e no musgo)
	var sp := []
	for p in flora_d.get("sapo", []):
		sp.append([bl(p), 1.4])
	mm_pontos(malha("sapo", {"tipo": 2, "cor": Vector3(0.022, 0.03, 0.02), "cor_luz": Vector3(0.75, 0.95, 0.3)}), sp)
	var be := []
	for p in flora_d.get("besouro", []):
		be.append([bl(p) + Vector3(0, 0.01, 0), 1.6])
	mm_pontos(malha("besouro", {"tipo": 3, "cor": Vector3(0.02, 0.02, 0.025)}), be)
	# vagalumes sobre as touceiras da borda e esporos-luz ciano perto das colônias de cogumelos
	var vg := []
	var G: Array = flora_d["grama"][2]
	for i in range(0, G.size(), maxi(1, G.size() / (70 if pc else 40))):
		vg.append(bl(G[i]) + Vector3(0, rr.randf_range(0.35, 1.3), 0))
	cartoes("vagalume", vg, {"cor": Vector3(0.85, 1.0, 0.45), "forca": 0.85 if pc else 0.7, "tam": 0.06, "raio": 1.3, "piscar": 1.0})
	var ep := []
	for p in pocas_frias:
		for k in 14:
			ep.append(Vector3(p.x + rr.randf_range(-1.6, 1.6), p.y + rr.randf_range(0.2, 1.4), p.z + rr.randf_range(-1.6, 1.6)))
	cartoes("vagalume", ep, {"cor": Vector3(0.35, 0.95, 0.9), "forca": 0.55, "tam": 0.045, "raio": 0.8, "piscar": 0.0})
	# peixes cegos na poça (cartões logo abaixo da superfície)
	var px := []
	for k in 7:
		px.append([POCA + Vector3(0, -0.03, 0), rr.randf_range(0.22, 0.34)])
	cartoes("peixe", px, {"cor": Vector3(0.3, 0.5, 0.55), "forca": 0.35 if pc else 0.3, "raio": Vector2(3.4, 2.2)})

func feixe_volume(topo: Vector3, altura: float, raio: float, dens: float, cor: Color) -> void:
	# [PC] volume de luz em cone com densidade de ruído (rola com o tempo pela cena), no lugar do cilindro chapado
	var fv := FogVolume.new()
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_CONE
	fv.size = Vector3(raio * 2.0, altura, raio * 2.0)
	var fm := FogMaterial.new()
	fm.density = dens
	fm.albedo = cor
	fm.emission = Color(cor.r * 0.08, cor.g * 0.08, cor.b * 0.08)
	fm.edge_fade = 0.6
	fm.density_texture = ruido3d(32)
	fv.material = fm
	fv.position = topo - Vector3(0, altura * 0.5, 0)
	add_child(fv)

static var _ruido3d: ImageTexture3D
static func ruido3d(N: int) -> ImageTexture3D:
	if _ruido3d:
		return _ruido3d
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.09
	fn.fractal_octaves = 3
	var imgs: Array[Image] = []
	for z in N:
		var im := Image.create(N, N, false, Image.FORMAT_L8)
		for y in N:
			for x in N:
				var v := fn.get_noise_3d(x * 1.0, y * 3.0, z * 1.0) * 0.5 + 0.5
				im.set_pixel(x, y, Color(v, v, v))
		imgs.append(im)
	_ruido3d = ImageTexture3D.new()
	_ruido3d.create(Image.FORMAT_L8, N, N, N, false, imgs)
	return _ruido3d

func clima() -> void:
	# névoa baixa rastejando: 3 camadas a poucos palmos do chão do terraço
	for d in [[0.08, 0.32, 0.0, 0.3], [0.25, 0.22, 3.7, 0.22], [0.5, 0.14, 8.1, 0.14]]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(46, 26)
		mi.mesh = q
		var m := ShaderMaterial.new(); m.shader = sh("nevoa_baixa")
		m.set_shader_parameter("densidade", d[3] * (1.0 if pc else 0.75))
		m.set_shader_parameter("escala", d[1])
		m.set_shader_parameter("fase", d[2])
		m.set_shader_parameter("prof_suave", 1.0 if pc else 0.0)
		m.set_shader_parameter("cor", Vector3(0.15, 0.19, 0.24) if pc else Vector3(0.13, 0.17, 0.22))
		mi.material_override = m
		mi.rotation_degrees.x = -90.0
		mi.position = Vector3(0.5, d[0], 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 200.0
		add_child(mi)
	if pc:
		for c in CORTINAS:
			feixe_volume(c[0] + Vector3(0, 16.0, 0), 18.0, float(c[1]) * 1.1, 0.35, Color(0.55, 0.7, 0.85))

# a respiração do abismo: a cada ~10 s uma rajada sobe do abismo (força 0..1), mais um sopro menor no meio
static func rajada_em(t: float) -> Vector4:
	var P := 10.0
	var u := fmod(t + 6.5, P)
	var env := smoothstep(0.0, 1.1, u) * exp(-maxf(u - 1.1, 0.0) / 2.2)
	var u2 := fmod(t + 1.5, P)
	env = maxf(env, 0.35 * smoothstep(0.0, 0.8, u2) * exp(-maxf(u2 - 0.8, 0.0) / 1.4))
	var dir := Vector2(0.25, -0.97).rotated(0.25 * sin(t * 0.13)).normalized()   # sobe do penhasco (z-) para o terraço
	return Vector4(env, u, -dir.x, -dir.y)
