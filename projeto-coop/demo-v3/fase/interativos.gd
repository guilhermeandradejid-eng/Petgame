extends RefCounted
# v4: PROPS INTERATIVOS que variam a luta (resposta à 'gameplay repetitiva'):
#  URNAS de barro na Ruína e no Ninho: quebram com qualquer golpe que as alcance (combo, golpe carregado e
#    habilidades avisam fase.golpe_em) e soltam ouro, com cacos voando.
#  ESTALACTITES na Poça: durante a luta da arena, o teto molhado solta pedras. Aviso de 1,3 s (sombra que cresce
#    com o anel magenta do perigo), a pedra cai em 0,3 s e fere QUEM estiver embaixo — herói e inimigo. A fase só
#    decide e anima: emite perigo_ambiente(pos, raio, dano) e a expedição aplica (heróis: dano; inimigos: dano x 3).
#    Atrair os Afogados para a sombra é jogo.
const D = preload("res://fase/dados.gd")
const O = preload("res://fase/organico.gd")
const P = preload("res://fase/pecas.gd")

const URNAS := {"ruina": 4, "ninho": 2}
const RAIO_URNA := 0.3
const AVISO_S := 1.3
const QUEDA_S := 0.32
const RAIO_QUEDA := 1.15

var fase                     # o nó fase.gd
var ter
var urnas: Array = []        # {p: Vector3, mm: MultiMesh, i: int, viva: bool, ouro: int, xf: Transform3D}
var quedas: Array = []       # {p: Vector3, t: float, no: Node3D, sombra: MeshInstance3D, pedra: MeshInstance3D, mat, bateu}
var prox_queda := 3.0
var rr := RandomNumberGenerator.new()
var _malha_caco: ArrayMesh
var _malha_estalactite: ArrayMesh
var _sh_perigo: Shader

func montar(f, ter_, pc: bool) -> Dictionary:
	fase = f
	ter = ter_
	rr.seed = 9090
	var obs := {}
	var mat := O.mat_organico()
	var urna := _malha_urna(mat)
	for an in URNAS:
		var pts := _lugares(an, int(URNAS[an]))
		if pts.is_empty():
			continue
		var its := []
		for p in pts:
			var xf := Transform3D(Basis(Vector3.UP, rr.randf() * TAU).scaled(Vector3.ONE * rr.randf_range(0.85, 1.1)), Vector3(p.x, float(ter.h(p)) - 0.02, p.y))
			its.append(xf)
		var mmi: MultiMeshInstance3D = P.multi(fase.no_de(an), urna, its, 1.0, pc)
		mmi.name = "urnas"
		for i in its.size():
			var xf: Transform3D = its[i]
			urnas.append({"p": xf.origin, "mm": mmi.multimesh, "i": i, "viva": true, "ouro": rr.randi_range(6, 14), "xf": xf, "area": an})
			obs["urna_%s_%d" % [an, i]] = [Vector2(xf.origin.x, xf.origin.z), RAIO_URNA]
	# cacos (para os pedaços que voam) e a estalactite que cai
	var mc := O.Malha.new()
	mc.esfera(Vector3.ZERO, Vector3(0.09, 0.025, 0.07), 3, 5, Color(0.42, 0.2, 0.1, O.TINTA))
	_malha_caco = mc.gerar(mat)
	var me := O.Malha.new()
	var perfil := []
	for k in 6:
		var u := float(k) / 5.0
		perfil.append(Vector2(0.3 * pow(u, 0.8) * (1.0 + 0.1 * sin(u * 11.0)), -1.5 + 1.5 * u))
	me.torno(perfil, 7, Color(0.16, 0.16, 0.17, O.TINTA), Callable(), func(i, j, a): return 1.0 + 0.14 * sin(a * 3.0 + float(i) * 1.7), true, false)
	_malha_estalactite = me.gerar(O.mat_organico({"tom": 0.9}))
	_sh_perigo = load("res://shaders/perigo_chao.gdshader")
	return obs

# lugares das urnas: dentro do andável, encostadas na borda (1,2 a 3 m da beira), fora das trilhas e longe dos
# baús, placas, sacos, spawns e do miolo das arenas
func _lugares(an: String, n: int) -> Array:
	var A: Dictionary = D.AREAS[an]
	var c: Vector2 = A["c"]; var r: Vector2 = A["r"]
	var res := []
	for k in 1500:
		if res.size() >= n:
			break
		var p := c + Vector2(rr.randf_range(-r.x, r.x), rr.randf_range(-r.y, r.y))
		var d: float = ter.d_andavel(p)
		if d > -1.2 or d < -3.0 or D.ORDEM_AREAS[ter.area_de(p)] != an:
			continue
		if ter.dist_trilha(p) < 2.0:
			continue
		var ok := true
		for b in D.BAUS:
			if (p - b["p"]).length() < 2.0: ok = false
		for b in D.PLACAS:
			if (p - b["p"]).length() < 2.0: ok = false
		for s in D.SACOS:
			if (p - s["p"]).length() < 1.5: ok = false
		for e in D.ENCONTROS:
			for s in e["spawns"]:
				if (p - s).length() < 1.3: ok = false
		if (p - D.PESADO["p"]).length() < 2.5 or (p - D.PAREDE_SEGREDO["p"]).length() < 3.0: ok = false
		if an == "ninho" and (p - D.NINHO_C).length() < 4.4: ok = false      # fora do anel do ninho
		for q in res:
			if (q as Vector2).distance_to(p) < 4.0: ok = false
		if ok:
			res.append(p)
	return res

# urna de barro: barriga, gargalo, boca com lábio, a faixa pintada e a tampa
func _malha_urna(mat: Material) -> ArrayMesh:
	var m := O.Malha.new()
	var barro := Color(0.4, 0.19, 0.09, O.TINTA)
	var faixa := Color(0.12, 0.07, 0.04, O.TINTA)
	var perfil := [Vector2(0.13, 0.0), Vector2(0.2, 0.06), Vector2(0.25, 0.2), Vector2(0.24, 0.34), Vector2(0.16, 0.46), Vector2(0.11, 0.52), Vector2(0.13, 0.58), Vector2(0.115, 0.6)]
	var cor_fn := func(i, j, p) -> Color:
		if i == 3:
			return faixa if (j % 3) != 0 else Color(0.55, 0.42, 0.22, O.TINTA)
		return barro
	m.torno(perfil, 12, barro, cor_fn, Callable(), true, false)
	return m.gerar(mat)

# chamado de fase.golpe_em (forca 1 = leve, 2 = médio, 3 = pesado): qualquer golpe quebra a urna
func golpe(p: Vector3, raio: float, forca: int) -> void:
	if forca < 1:
		return
	for u in urnas:
		if not u["viva"]:
			continue
		var up: Vector3 = u["p"]
		if Vector2(up.x - p.x, up.z - p.z).length() < raio + RAIO_URNA + 0.2:
			_quebrar(u)

func _quebrar(u: Dictionary) -> void:
	u["viva"] = false
	var mm: MultiMesh = u["mm"]
	var xf: Transform3D = u["xf"]
	mm.set_instance_transform(int(u["i"]), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), xf.origin + Vector3(0, -2, 0)))
	fase.obstaculos.erase("urna_%s_%d" % [u["area"], int(u["i"])])
	var p: Vector3 = xf.origin
	# cacos que voam e quicam
	var no := Node3D.new()
	fase.no_de(u["area"]).add_child(no)
	no.position = p
	var dirs := []
	for k in 8:
		var a := rr.randf() * TAU
		var mi := MeshInstance3D.new()
		mi.mesh = _malha_caco
		mi.position = Vector3(0, 0.3, 0)
		mi.rotation = Vector3(rr.randf() * TAU, rr.randf() * TAU, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.add_child(mi)
		dirs.append(Vector3(cos(a) * rr.randf_range(0.8, 2.0), rr.randf_range(1.5, 3.2), sin(a) * rr.randf_range(0.8, 2.0)))
	fase._anima(no, 1.4, func(k: float, n: Node3D):
		var tt := k * 1.4
		for i in n.get_child_count():
			var c: Node3D = n.get_child(i)
			var v: Vector3 = dirs[i]
			var tq := minf(tt, 0.7)
			var y := 0.3 + v.y * tq - 9.0 * tq * tq * 0.5
			c.position = Vector3(v.x * tq, maxf(y, 0.02), v.z * tq)
			c.rotation.x += 0.2 * (1.0 - k)
		if k >= 1.0: n.queue_free())
	var q := int(u["ouro"])
	fase.ouro += q
	fase._som("osso_quebra", p)
	fase.ouro_pego.emit(q, fase.ouro, p)

# ------------------------------------------------------------------ estalactites (só na luta da Poça)
func passo(dt: float) -> void:
	var t: float = fase.t
	var e: Dictionary = fase.encontros.get("poca_ondas", {})
	if e.get("st", "") == "ativo":
		prox_queda -= dt
		if prox_queda <= 0.0 and quedas.size() < 2:
			prox_queda = rr.randf_range(4.5, 7.5)
			_nova_queda()
	var resta := []
	for q in quedas:
		var dtq: float = t - float(q["t"])
		var no: Node3D = q["no"]
		var mat: ShaderMaterial = q["mat"]
		var pedra: Node3D = q["pedra"]
		if dtq < AVISO_S:
			mat.set_shader_parameter("k", dtq / AVISO_S)
		elif dtq < AVISO_S + QUEDA_S:
			var u := (dtq - AVISO_S) / QUEDA_S
			pedra.visible = true
			pedra.position.y = 9.0 * (1.0 - u * u) + 1.4
			mat.set_shader_parameter("k", 1.0)
		elif not q["bateu"]:
			q["bateu"] = true
			pedra.position.y = 1.0
			pedra.rotation = Vector3(rr.randf_range(-0.25, 0.25), rr.randf() * TAU, rr.randf_range(-0.25, 0.25))
			var p: Vector3 = no.position
			fase._som("aterrissagem_pesada", p)
			fase.perigo_ambiente.emit(p, RAIO_QUEDA, 2.0)
			mat.set_shader_parameter("k", 1.2)
		else:
			# fica cravada um pouco e afunda
			var f := (dtq - AVISO_S - QUEDA_S) / 2.6
			mat.set_shader_parameter("k", 1.2 + f)
			pedra.position.y = 1.0 - smoothstep(0.55, 1.0, f) * 1.6
			if f >= 1.0:
				no.queue_free()
				continue
		resta.append(q)
	quedas = resta

func _nova_queda() -> void:
	if fase.herois.is_empty():
		return
	var alvo: Node3D = fase.herois[rr.randi() % fase.herois.size()]
	var hp := alvo.global_position
	var p := Vector2(hp.x, hp.z) + Vector2.from_angle(rr.randf() * TAU) * rr.randf_range(0.6, 2.4)
	if ter.d_andavel(p) > -0.4:
		p = Vector2(hp.x, hp.z)
	var y: float = maxf(float(ter.h(p)), -0.1) if fase.na_agua(Vector3(p.x, 0, p.y)) else float(ter.h(p))
	var no := Node3D.new()
	no.name = "estalactite"
	fase.no_de("poca").add_child(no)
	no.position = Vector3(p.x, y, p.y)
	var sombra := MeshInstance3D.new()
	# o aviso acompanha o relevo (grade 10x10, como fx.marca): num quad plano o anel afundava nas margens
	# inclinadas da Poça e o golpe de 2 de vida chegava sem a telegrafia inteira
	sombra.mesh = _grade_aviso(p, y, RAIO_QUEDA * 1.2, 10)
	var mat := ShaderMaterial.new(); mat.shader = _sh_perigo
	mat.render_priority = 3
	sombra.material_override = mat
	sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_child(sombra)
	var pedra := MeshInstance3D.new()
	pedra.mesh = _malha_estalactite
	pedra.visible = false
	pedra.position = Vector3(0, 10.0, 0)
	pedra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_child(pedra)
	quedas.append({"t": fase.t, "no": no, "sombra": sombra, "pedra": pedra, "mat": mat, "bateu": false})
	fase._som("ui_cancelar", no.position)
	# deita a grama sob o aviso (volta sozinha em ~5 s): o tapete da Poça tampava o anel
	if fase.grama != null:
		fase.grama.pisar(no.position, RAIO_QUEDA + 0.25)

# grade do aviso no chão (relativa ao nó em (c, y0)), meia-largura S, UV 0..1 como o quad de antes; na água o
# chão do aviso é a superfície (a mesma regra do centro em _nova_queda)
func _grade_aviso(c: Vector2, y0: float, S: float, N: int) -> ArrayMesh:
	var vs := PackedVector3Array(); var uvs := PackedVector2Array(); var ix := PackedInt32Array()
	vs.resize((N + 1) * (N + 1)); uvs.resize((N + 1) * (N + 1))
	for j in N + 1:
		for i in N + 1:
			var u := float(i) / N; var w := float(j) / N
			var q := c + Vector2((u * 2.0 - 1.0) * S, (w * 2.0 - 1.0) * S)
			var hq := float(ter.h(q))
			if fase.na_agua(Vector3(q.x, 0, q.y)):
				hq = maxf(hq, -0.1)
			vs[j * (N + 1) + i] = Vector3(q.x - c.x, hq - y0 + 0.04, q.y - c.y)
			uvs[j * (N + 1) + i] = Vector2(u, w)
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			ix.append_array([a, a + 1, a + N + 2, a, a + N + 2, a + N + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_TEX_UV] = uvs; arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am
