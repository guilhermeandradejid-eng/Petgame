extends Node3D
# Juice de golpe da v3 (cena de teste dos personagens): tudo acontece NO quadro de contato que a ficha do golpe
# (assets/fichas.json) define: hit-stop, flash branco no alvo, achatamento, tremor de tela direcional com
# decaimento (trauma²), soco de zoom, anel de impacto, faíscas, detritos com gravidade, poeira do knockback,
# clarão de luz no entorno, câmera lenta no golpe final e rastro (smear) da arma. Partículas são malhas simples
# atualizadas a 60 Hz fixo (iguais no Forward+ e no Compatibility).
var trauma := 0.0
var trauma_dir := Vector3.ZERO
var zoom_k := 0.0
var parts: Array = []          # [{n: MeshInstance3D, v: Vector3, vida, t, g, gira, tipo}]
var luz: OmniLight3D
var luz_t := 0
var rng := RandomNumberGenerator.new()
var mat_faisca: ShaderMaterial
var mat_poeira: ShaderMaterial
var mat_anel: ShaderMaterial
var mat_detrito: StandardMaterial3D
var mat_rastro: ShaderMaterial
var rastros := {}              # id -> {mi, pts: Array}

func _ready() -> void:
	rng.seed = 7
	mat_faisca = ShaderMaterial.new()
	mat_faisca.shader = load("res://shaders/fagulha.gdshader")
	mat_faisca.set_shader_parameter("tipo", 0)
	mat_poeira = ShaderMaterial.new()
	mat_poeira.shader = load("res://shaders/fagulha.gdshader")
	mat_poeira.set_shader_parameter("tipo", 1)
	mat_detrito = StandardMaterial3D.new()
	mat_detrito.albedo_color = Color(0.3, 0.29, 0.3)
	mat_detrito.roughness = 1.0
	mat_anel = ShaderMaterial.new()
	mat_anel.shader = load("res://shaders/anel_golpe.gdshader")
	mat_rastro = ShaderMaterial.new()
	mat_rastro.shader = load("res://shaders/rastro.gdshader")
	luz = OmniLight3D.new()
	luz.light_energy = 0.0
	luz.omni_range = 4.0
	luz.shadow_enabled = false
	add_child(luz)

func golpe(pos: Vector3, dir: Vector3, ficha: Dictionary, cor := Color(1.0, 0.82, 0.5)) -> void:
	var peso: float = ficha.get("tremor", 0.3)
	trauma = clampf(trauma + peso, 0.0, 1.0)
	trauma_dir = dir.normalized()
	zoom_k = max(zoom_k, float(ficha.get("zoom", 0.03)) + 0.02)
	luz.global_position = pos + Vector3(0, 0.3, 0)
	luz.light_color = cor
	luz.light_energy = 2.0 + 4.0 * peso
	luz.omni_range = 2.5 + 3.0 * peso
	luz_t = 6
	var mf := mat_faisca.duplicate() as ShaderMaterial
	mf.set_shader_parameter("tipo", 2)
	var fl := _quad(0.5 + 0.9 * peso, mf, cor)
	add_child(fl); fl.global_position = pos
	parts.append({"n": fl, "v": Vector3.ZERO, "vida": 5 + int(4 * peso), "t": 0, "g": 0.0, "tipo": 4, "s0": 1.0})
	# anel de impacto, em pé, virado para a direção do golpe, e um no chão nos golpes pesados
	anel(pos, dir, 0.25 + 0.6 * peso, 10 + int(6 * peso), cor, false)
	if peso > 0.5:
		anel(Vector3(pos.x, 0.03, pos.z), Vector3.UP, 0.5 + 0.7 * peso, 18, Color(0.5, 0.42, 0.32), true)
	# faíscas: rápidas, curtas, puxadas pela direção do golpe
	var n := 8 + int(22 * peso)
	for i in n:
		var v := (dir * rng.randf_range(1.5, 5.0) + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 2.2), rng.randf_range(-1, 1)) * rng.randf_range(1.0, 3.5)) * (0.7 + peso)
		faisca(pos, v, rng.randi_range(8, 18), cor.lerp(Color(1.0, 0.55, 0.2), rng.randf() * 0.6))
	# detritos com gravidade (lascas de pedra e osso)
	for i in int(3 + 10 * peso):
		var v2 := (dir * rng.randf_range(0.5, 2.0) + Vector3(rng.randf_range(-1, 1), rng.randf_range(1.5, 4.0), rng.randf_range(-1, 1))) * (0.6 + peso * 0.8)
		detrito(pos + Vector3(0, -0.1, 0), v2, rng.randi_range(30, 60))

func poeira(pos: Vector3, dir: Vector3, k := 1.0, n := 8) -> void:
	for i in n:
		var v := (-dir * rng.randf_range(0.2, 0.9) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.15, 0.6), rng.randf_range(-0.6, 0.6))) * k
		var mp := mat_poeira.duplicate() as ShaderMaterial
		mp.set_shader_parameter("semente", rng.randf())
		var mi := _quad(0.16 * k + rng.randf_range(0.0, 0.12), mp, Color(0.36, 0.34, 0.36, 0.7))
		add_child(mi); mi.global_position = pos + Vector3(rng.randf_range(-0.1, 0.1), 0.05, rng.randf_range(-0.1, 0.1))
		parts.append({"n": mi, "v": v, "vida": rng.randi_range(18, 34), "t": 0, "g": -0.4, "tipo": 1, "s0": mi.scale.x})

func faisca(pos: Vector3, v: Vector3, vida: int, cor: Color) -> void:
	var mi := _quad(0.07, mat_faisca, cor)
	add_child(mi); mi.global_position = pos
	parts.append({"n": mi, "v": v, "vida": vida, "t": 0, "g": 6.0, "tipo": 0, "s0": 1.0})

func detrito(pos: Vector3, v: Vector3, vida: int) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); var s := rng.randf_range(0.025, 0.06); bm.size = Vector3(s, s * 0.7, s * 1.2)
	mi.mesh = bm; mi.material_override = mat_detrito
	add_child(mi); mi.global_position = pos
	parts.append({"n": mi, "v": v, "vida": vida, "t": 0, "g": 9.8, "tipo": 2, "gira": Vector3(rng.randf_range(-15, 15), rng.randf_range(-15, 15), 0), "s0": 1.0})

func anel(pos: Vector3, nrm: Vector3, raio: float, vida: int, cor: Color, chao: bool) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(2, 2); mi.mesh = q
	var m := mat_anel.duplicate() as ShaderMaterial
	m.set_shader_parameter("cor", cor)
	mi.material_override = m
	add_child(mi)
	mi.global_position = pos
	if chao:
		mi.rotation_degrees = Vector3(-90, 0, 0)
	else:
		var b := Basis.looking_at(-nrm if nrm.length() > 0.01 else Vector3.FORWARD, Vector3.UP if absf(nrm.y) < 0.9 else Vector3.FORWARD)
		mi.global_basis = b
	mi.scale = Vector3.ONE * 0.01
	parts.append({"n": mi, "v": Vector3.ZERO, "vida": vida, "t": 0, "g": 0.0, "tipo": 3, "raio": raio, "m": m})

func _quad(s: float, mat: Material, cor := Color.WHITE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(s, s)
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var arr := q.get_mesh_arrays()
	var am := ArrayMesh.new()
	var cols := PackedColorArray()
	for i in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		cols.append(cor)
	arr[Mesh.ARRAY_COLOR] = cols
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	return mi

# ------------------------------------------------------------------ rastro (smear) da arma
func rastro_ponto(id: String, base: Vector3, ponta: Vector3, ativo: bool, cor := Color(1, 0.9, 0.7)) -> void:
	if not rastros.has(id):
		var mi := MeshInstance3D.new()
		mi.mesh = ImmediateMesh.new()
		var m := mat_rastro.duplicate() as ShaderMaterial
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		rastros[id] = {"mi": mi, "pts": [], "m": m}
	var r: Dictionary = rastros[id]
	(r["m"] as ShaderMaterial).set_shader_parameter("cor", cor)
	var pts: Array = r["pts"]
	if ativo:
		pts.append([base, ponta, 0])
	for p in pts:
		p[2] += 1
	while pts.size() > 0 and pts[0][2] > 9:
		pts.pop_front()
	var im: ImmediateMesh = (r["mi"] as MeshInstance3D).mesh
	im.clear_surfaces()
	if pts.size() >= 2:
		# entre amostras, a arma gira em volta da base: o rastro é um leque em arco, não uma fita reta
		var amostras: Array = []
		for i in pts.size() - 1:
			var p0: Array = pts[i]; var p1: Array = pts[i + 1]
			var b0: Vector3 = p0[0]; var b1: Vector3 = p1[0]
			var d0: Vector3 = (p0[1] as Vector3) - b0; var d1: Vector3 = (p1[1] as Vector3) - b1
			var sub := 8
			for k in sub:
				var t := float(k) / sub
				var bb := b0.lerp(b1, t)
				var dd := d0.slerp(d1, t) if d0.length() > 0.01 and d1.length() > 0.01 and d0.normalized().dot(d1.normalized()) > -0.95 else d0.lerp(d1, t)
				amostras.append([bb, bb + dd, lerpf(float(p0[2]), float(p1[2]), t)])
		amostras.append([pts[-1][0], pts[-1][1], float(pts[-1][2])])
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in amostras.size():
			var p: Array = amostras[i]
			var a := clampf(1.0 - float(p[2]) / 10.0, 0.0, 1.0)
			var u := float(i) / float(amostras.size() - 1)
			im.surface_set_color(Color(1, 1, 1, a * u))
			im.surface_set_uv(Vector2(u, 0.0))
			im.surface_add_vertex((p[0] as Vector3).lerp(p[1], 0.35))
			im.surface_set_color(Color(1, 1, 1, a * u))
			im.surface_set_uv(Vector2(u, 1.0))
			im.surface_add_vertex(p[1])
		im.surface_end()

func passo(congelado: bool) -> void:
	# os efeitos do golpe continuam durante o hit-stop (o corpo congela, o impacto explode); a poeira anda devagar
	if luz_t > 0:
		luz_t -= 1
		luz.light_energy *= 0.72
	else:
		luz.light_energy = 0.0
	var vivos: Array = []
	for p in parts:
		var n: Node3D = p["n"]
		if not congelado or p["tipo"] != 1:
			p["t"] += 1
			var dt := 1.0 / 60.0
			p["v"] += Vector3(0, -p["g"], 0) * dt
			if p["tipo"] == 0:
				p["v"] *= 0.9
			elif p["tipo"] == 1:
				p["v"] *= 0.93
			n.global_position += p["v"] * dt
			if p["tipo"] == 2 and n.global_position.y < 0.02:
				n.global_position.y = 0.02
				p["v"] = Vector3(p["v"].x * 0.5, -p["v"].y * 0.3, p["v"].z * 0.5)
				p["gira"] *= 0.5
			if p.has("gira"):
				n.rotation += p["gira"] * dt
		var k := float(p["t"]) / float(p["vida"])
		match int(p["tipo"]):
			0:
				n.scale = Vector3(1, 1, 1) * (1.0 - k) * 1.4
			1:
				n.scale = Vector3.ONE * (1.0 + k * 1.3)
				n.transparency = k * k
			3:
				var e := 1.0 - pow(1.0 - k, 3.0)
				n.scale = Vector3.ONE * max(0.01, p["raio"] * e)
				(p["m"] as ShaderMaterial).set_shader_parameter("k", k)
			4:
				n.scale = Vector3.ONE * (1.0 + k * 0.6) * (1.0 - k * k)
			2:
				if k > 0.8:
					n.scale = Vector3.ONE * (1.0 - (k - 0.8) * 5.0)
		if p["t"] >= p["vida"]:
			n.queue_free()
		else:
			vivos.append(p)
	parts = vivos
	trauma = max(0.0, trauma - (0.0 if congelado else 1.0 / 40.0))
	zoom_k *= 0.86 if not congelado else 0.97

func tremor(t: float) -> Dictionary:
	# deslocamento e rolagem da câmera: trauma², ruído suave, direcional (o golpe empurra a tela no sentido dele)
	var s := trauma * trauma
	var nx := sin(t * 47.0) * 0.6 + sin(t * 91.0 + 1.3) * 0.4
	var ny := sin(t * 53.0 + 2.1) * 0.6 + sin(t * 83.0) * 0.4
	var off := Vector3(nx, ny, 0) * 0.07 * s + trauma_dir * 0.05 * s * sin(t * 30.0)
	return {"off": off, "rol": sin(t * 41.0 + 0.7) * 2.5 * s}
