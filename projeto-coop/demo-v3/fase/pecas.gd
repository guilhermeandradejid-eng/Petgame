extends RefCounted
# Peças da fase: leitura dos GLB (os do cenário em res://assets/glb e os novos em res://fase/glb) com os mesmos
# materiais do mundo (mini, rocha, cogumelo, grama, planta, tufo, emis, madeira, bicho), cartões de luz pintada e
# instâncias em MultiMesh. Mesmas convenções de mundo.gd (cor de vértice + oclusão/curvatura em UV2).
const _U = preload("res://util.gd")
static var sh_cache := {}
static var tex_cache := {}
static var malha_cache := {}
static var nivel_pc := false

static func sh(n: String) -> Shader:
	if not sh_cache.has(n):
		sh_cache[n] = load("res://shaders/%s.gdshader" % n)
	return sh_cache[n]

static func tex_cen(nome: String) -> Texture2D:
	var path := "res://assets/tex/cen_%s%s.png" % [nome, "" if nivel_pc else "_m"]
	if nome == "caustica":
		path = "res://assets/tex/cen_caustica.png"
	elif not ResourceLoader.exists(path) and not FileAccess.file_exists(_U.gp(path)):
		path = "res://assets/tex/cen_%s_m.png" % nome      # a demo web só leva a versão de 512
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
		"emis":
			m.shader = sh("emis")
		"metal":
			m.shader = sh("mini"); m.set_shader_parameter("metal", 1.0); m.set_shader_parameter("luz_cen", 1.0)
		"mini", "cor":
			m.shader = sh("mini"); m.set_shader_parameter("luz_cen", 1.0)    # v4: props recebem a luz pintada
		"resina":
			m.shader = sh("resina"); m.set_shader_parameter("energia", 0.8); m.set_shader_parameter("dessat", 0.35)
		"tufo":
			m.shader = sh("tufo")
		"rocha":
			m.shader = sh("rocha"); texturas(m, ["pedra", "caustica"])
		"chao":
			m.shader = sh("chao"); texturas(m, ["pedra", "terra", "laje", "caustica"])
		"contorno":
			m.shader = sh("contorno"); m.set_shader_parameter("px", 1.4)
			return m
		_:
			m.shader = sh("terreno")
	if mn in ["mini", "cor", "metal"]:
		if extra.get("tex_k", 0.0) > 0.0:
			texturas(m, ["pedra"])
		if extra.get("madeira_k", 0.0) > 0.0:
			texturas(m, ["madeira"])
	for k in extra:
		if mn == "emis" and k in ["tom", "lavagem", "tex_k", "tex_esc", "esc", "curv_k", "luz_cen", "contato", "madeira_k", "madeira_eixo"]:
			continue
		if mn == "resina" and k in ["luz_cen", "contato", "madeira_k", "madeira_eixo"]:
			continue
		m.set_shader_parameter(k, extra[k])
	return m

static func caminho_glb(n: String) -> String:
	if FileAccess.file_exists("res://fase/glb/%s.glb" % n) or FileAccess.file_exists(_U.gp("res://fase/glb/%s.glb" % n)):
		return "res://fase/glb/%s.glb" % n
	return "res://assets/glb/%s.glb" % n

static func malha(n: String, extra := {}, forcar := "") -> ArrayMesh:
	var chave := n + str(extra) + forcar
	if malha_cache.has(chave):
		return malha_cache[chave]
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(_U.gp(caminho_glb(n)), st) != OK:
		push_error("FASE: glb " + n)
		return ArrayMesh.new()
	var sc := doc.generate_scene(st) as Node3D
	var mis := sc.find_children("*", "MeshInstance3D", true, false)
	var mi: MeshInstance3D = mis[0]
	var m: ArrayMesh = mi.mesh.duplicate()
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
	malha_cache[chave] = m
	return m

static func inst(pai: Node, mesh: Mesh, pos: Vector3, rot := 0.0, s := 1.0, sombra := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot
	mi.scale = Vector3.ONE * s
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	return mi

# itens: Array de [x, y, z, yaw, s, ...] ou de Transform3D
static func multi(pai: Node, mesh: Mesh, itens: Array, escala := 1.0, sombra := false, deitar := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = itens.size()
	var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
	for i in itens.size():
		var xf: Transform3D
		if itens[i] is Transform3D:
			xf = itens[i]
		else:
			var p: Array = itens[i]
			var b := Basis(Vector3.UP, float(p[3])).scaled(Vector3.ONE * float(p[4]) * escala)
			if deitar:
				b = Basis(Vector3.UP, float(p[3])) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.IDENTITY.scaled(Vector3.ONE * float(p[4]) * escala)
			xf = Transform3D(b, Vector3(p[0], p[1], p[2]))
		mm.set_instance_transform(i, xf)
		lo = lo.min(xf.origin); hi = hi.max(xf.origin)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if itens.size() > 0:
		mmi.custom_aabb = AABB(lo - Vector3(4, 4, 4), hi - lo + Vector3(8, 12, 8))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mmi)
	return mmi

static func luz_cartao(pai: Node, p: Vector3, c: Color, tam: float, forca: float, bb := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(tam, tam)
	mi.mesh = q
	var m := ShaderMaterial.new(); m.shader = sh("halo")
	m.set_shader_parameter("cor", c); m.set_shader_parameter("forca", forca); m.set_shader_parameter("billboard", 1.0 if bb else 0.0)
	mi.material_override = m
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	return mi

static func halos(pai: Node, pts: Array, c: Color, tam: float, forca: float, nucleo := 0.5) -> MultiMeshInstance3D:
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	var m := ShaderMaterial.new(); m.shader = sh("halo")
	m.set_shader_parameter("cor", c); m.set_shader_parameter("forca", forca); m.set_shader_parameter("nucleo", nucleo)
	q.material = m
	var its := []
	for p in pts:
		its.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * tam), p))
	return multi(pai, q, its)

static func cartao_nevoa(pai: Node, p: Vector3, tam: Vector2, dens: float, esc: float, horizontal := true, cor = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = tam
	mi.mesh = q
	var m := ShaderMaterial.new(); m.shader = sh("nevoa")
	m.set_shader_parameter("densidade", dens); m.set_shader_parameter("escala", esc)
	if cor != null:
		m.set_shader_parameter("cor", cor)
	mi.material_override = m
	mi.position = p
	if horizontal:
		mi.rotation_degrees.x = -90.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	return mi

static func cartoes(pai: Node, sh_nome: String, pts: Array, params: Dictionary, seed_ := 7) -> MultiMeshInstance3D:
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	var m := ShaderMaterial.new(); m.shader = sh(sh_nome)
	for k in params:
		m.set_shader_parameter(k, params[k])
	q.material = m
	var rr := RandomNumberGenerator.new(); rr.seed = seed_
	var its := []
	for e in pts:
		var p: Vector3 = e if e is Vector3 else e[0]
		var s: float = 1.0 if e is Vector3 else float(e[1])
		var b := Basis(Vector3.UP, rr.randf() * TAU).scaled(Vector3.ONE * s)
		if not (e is Vector3) and e.size() > 2:
			var dv: Vector3 = e[2]
			b = Basis(dv, Vector3.UP, dv.cross(Vector3.UP)).scaled(Vector3.ONE * s)
		its.append(Transform3D(b, p))
	return multi(pai, q, its)

# corda/cabo: cilindro fino entre dois pontos (malha própria, material mini cor de corda)
static func corda(pai: Node, a: Vector3, b: Vector3, r := 0.03, cor := Color(0.66, 0.54, 0.34)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 1.0; cm.radial_segments = 6; cm.rings = 1
	cm.cap_top = false; cm.cap_bottom = false
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = cor; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	pai.add_child(mi)
	esticar(mi, a, b)
	return mi

static func esticar(mi: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var L := d.length()
	if L < 1e-4:
		return
	var y := d / L
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.transform = Transform3D(Basis(x, y * L, z), (a + b) * 0.5)
