extends RefCounted
# v4: a MATA DOS COGUMELOS e a TRILHA DO DESABAMENTO ganham objetos que contam história: troncos caídos com musgo
# (meio fora do andável, nas bordas norte, com a ponta quebrada em lascas e tocos de galho), raízes grossas que
# saem da crista e mergulham no chão, e na Trilha as marcas do desabamento: rachas no chão com o brilho quente
# do abismo lá embaixo e postes da guilda tombados. Uma malha 'organico' por área (1 chamada) e as rachas acesas
# (1 chamada, só na Trilha).
const D = preload("res://fase/dados.gd")
const O = preload("res://fase/organico.gd")
const P = preload("res://fase/pecas.gd")

static func _livre_de_jogo(p: Vector2, r: float) -> bool:
	for b in D.BAUS:
		if (p - b["p"]).length() < r + 1.8: return false
	for s in D.SACOS:
		if (p - s["p"]).length() < r + 1.2: return false
	for e in D.ENCONTROS:
		for s in e["spawns"]:
			if (p - s).length() < r + 1.0: return false
		var g: Dictionary = e["gatilho"]
		if g.has("p") and (p - g["p"]).length() < r * 0.5: return false
	if (p - D.ESCOMBROS["p"]).length() < r + float(D.ESCOMBROS["r"]) + 0.5: return false
	return true

# a peça em p (raio r) deixa >= folga até todo obstáculo que já existe? (senão fecha um bolsão com fungos/colunas)
static func _folga(fase, p: Vector2, r: float, folga := 1.1) -> bool:
	for ko in fase.obstaculos:
		var ob: Array = fase.obstaculos[ko]
		if p.distance_to(ob[0]) < float(ob[1]) + r + folga:
			return false
	return true

static func montar(fase, ter, pc: bool) -> Dictionary:
	var rr := RandomNumberGenerator.new(); rr.seed = 31
	var obs := {}
	var chao := func(x: float, z: float) -> float: return ter.h(Vector2(x, z))
	var mat := O.mat_organico({"musgo_k": 1.0, "esc_casca": Vector2(1.1, 0.4), "oclui": 1.0})
	for cfg in [["mata", 3, 4], ["volta", 2, 2]]:
		var an: String = cfg[0]
		var m := O.Malha.new()
		m.chao = chao
		m.contato = 0.3
		var A: Dictionary = D.AREAS[an]
		var c: Vector2 = A["c"]; var r: Vector2 = A["r"]
		# ---- troncos caídos na beira norte
		var feitos := []
		for k in 1500:
			if feitos.size() >= int(cfg[1]):
				break
			var p := c + Vector2(rr.randf_range(-r.x * 1.2, r.x * 1.2), rr.randf_range(-r.y * 1.3, r.y * 0.4))
			if D.ORDEM_AREAS[ter.area_de(p)] != an:
				continue
			var d: float = ter.d_andavel(p)
			if d < -0.9 or d > 0.5:
				continue
			var g: Vector2 = ter.grad(p)
			if g.y > -0.3 or ter.dist_trilha(p) < 3.0 or not _livre_de_jogo(p, 2.5):
				continue
			var longe := true
			for q in feitos:
				if (q as Vector2).distance_to(p) < 7.0:
					longe = false
			if not longe:
				continue
			feitos.append(p)
			var tg := Vector2(-g.y, g.x).rotated(rr.randf_range(-0.35, 0.35))
			var L := rr.randf_range(3.6, 5.2)
			var rad := rr.randf_range(0.26, 0.36)
			_tronco(m, ter, p, tg, L, rad, rr)
			# colisão: círculos ao longo do eixo, só no trecho que fica dentro do andável
			for i in 4:
				var q: Vector2 = p + tg * L * (float(i) / 3.0 - 0.5)
				if ter.d_andavel(q) < 0.2:
					obs["tronco_%s_%d_%d" % [an, feitos.size(), i]] = [q, rad + 0.12]
		# ---- raízes: saem da crista norte e mergulham no chão, em feixes de 2 ou 3
		var feixes := 0
		for k in 1500:
			if feixes >= int(cfg[2]):
				break
			var p := c + Vector2(rr.randf_range(-r.x * 1.2, r.x * 1.2), rr.randf_range(-r.y * 1.4, r.y * 0.3))
			if D.ORDEM_AREAS[ter.area_de(p)] != an:
				continue
			var d: float = ter.d_andavel(p)
			if d < 1.3 or d > 2.6 or float(ter.h(p)) < 0.6:
				continue
			var g: Vector2 = ter.grad(p)
			if g.y > -0.3:
				continue
			var dentro := p - g * (d + rr.randf_range(0.6, 1.4))
			if ter.dist_trilha(dentro) < 2.2 or not _livre_de_jogo(dentro, 1.0):
				continue
			feixes += 1
			for j in rr.randi_range(2, 3):
				var lado := Vector2(-g.y, g.x) * rr.randf_range(-0.9, 0.9)
				var a3 := Vector3(p.x + lado.x * 0.5, float(ter.h(p)) + rr.randf_range(0.1, 0.5), p.y + lado.y * 0.5)
				var fim2 := dentro + lado + Vector2(-g.y, g.x) * rr.randf_range(-0.6, 0.6)
				var d3 := Vector3(fim2.x, float(ter.h(fim2)) - 0.08, fim2.y)
				var meio2 := (p + fim2) * 0.5
				var b3 := a3.lerp(d3, 0.33) + Vector3(0, 0.35, 0)
				var c3 := Vector3(meio2.x, float(ter.h(meio2)) + rr.randf_range(0.15, 0.35), meio2.y).lerp(d3, 0.3)
				var pts := O.amostrar_bezier(a3 - Vector3(-g.x, 0, -g.y) * 0.4 + Vector3(0, -0.2, 0), b3, c3, d3, 8)
				var cor := Color(0.11, 0.07, 0.04, O.CASCA).lerp(Color(0.16, 0.11, 0.07, O.CASCA), rr.randf())
				m.tubo(pts, O.raios_afinando(8, rr.randf_range(0.09, 0.14), 0.025, 0.8), 6 if pc else 5, cor, null, true, false, 0.15, float(k))
		# ---- a Trilha do Desabamento: rachas no chão e postes da guilda tombados
		var mb := O.Malha.new()
		if an == "volta":
			var volta: Array = D.CAMINHOS[4]["pts"]
			for k in 7:
				var i := rr.randi_range(0, volta.size() - 2)
				var a: Vector2 = volta[i]; var b: Vector2 = volta[i + 1]
				var dv := (b - a).normalized()
				var nrm := Vector2(-dv.y, dv.x)
				var s := 1.0 if k % 2 == 0 else -1.0
				var ini: Vector2 = a.lerp(b, rr.randf_range(0.15, 0.85)) + nrm * s * rr.randf_range(0.2, 1.4)
				_racha(m, mb, ter, ini, (nrm * s + dv * rr.randf_range(-0.6, 0.6)).normalized(), rr.randf_range(1.6, 3.2), rr)
			# postes da guilda tombados (os que o desabamento arrancou), fora do caminho: na mesma malha (sem chamada)
			for k in 2:
				var i := 1 + k * 2
				var a: Vector2 = volta[i]; var b: Vector2 = volta[i + 1]
				var dv := (b - a).normalized()
				var q: Vector2 = a.lerp(b, 0.45) + Vector2(-dv.y, dv.x) * (2.3 if k == 0 else -2.2)
				if ter.d_andavel(q) > 0.8:
					continue
				_poste_caido(m, ter, q, atan2(dv.x, dv.y) + 0.6 + 0.9 * float(k), rr)
		# ---- peças que contam história DENTRO do chão de jogo, perto da trilha (o que o jogador vê ao passar):
		# troncos caídos, tocos com raízes, os restos de um aventureiro e, na Trilha, a carga da guilda espalhada
		var hist := _pontos_historia(ter, an, rr, 5 if an == "mata" else 3)
		for i in hist.size():
			var p: Vector2 = hist[i]
			var tipo: String = (["aventureiro", "tronco", "toco", "toco", "tronco"] if an == "mata" else ["carga", "tronco", "toco"])[i]
			match tipo:
				"tronco":
					# deitado PARALELO à trilha (o eixo é perpendicular ao gradiente da distância até a trilha) e curto:
					# dá para contornar e não fecha a passagem entre a trilha e o miolo da área (o piloto e a IA andam
					# em linha reta). Se não couber, fica um toco no lugar.
					var gx: float = ter.dist_trilha(p + Vector2(0.3, 0)) - ter.dist_trilha(p - Vector2(0.3, 0))
					var gz: float = ter.dist_trilha(p + Vector2(0, 0.3)) - ter.dist_trilha(p - Vector2(0, 0.3))
					var tg := Vector2(-gz, gx).normalized() if Vector2(gx, gz).length() > 0.01 else Vector2.RIGHT
					var L := rr.randf_range(1.9, 2.4)
					var rad := rr.randf_range(0.28, 0.34)
					var e0: Vector2 = p - tg * L * 0.5
					var e1: Vector2 = p + tg * L * 0.5
					# e deixa passagem (>= 1,1 m) até qualquer obstáculo que já existe (fungos, colunas...): encostado
					# num fungo o tronco fecha um bolsão onde o herói e a IA ficam presos
					var folga_ok := true
					for j in 4:
						if not _folga(fase, p + tg * L * (float(j) / 3.0 - 0.5), rad):
							folga_ok = false
					if not folga_ok or not (ter.dist_trilha(e0) > 1.8 and ter.dist_trilha(e1) > 1.8 and ter.d_andavel(e0) < 0.6 and ter.d_andavel(e1) < 0.6):
						if _folga(fase, p, 0.45):
							_toco(m, ter, p, rr)
							obs["toco_%s_%d" % [an, i]] = [p, 0.45]
						continue
					_tronco(m, ter, p, tg, L, rad, rr)
					for j in 4:
						var q: Vector2 = p + tg * L * (float(j) / 3.0 - 0.5)
						obs["tronco_h_%s_%d_%d" % [an, i, j]] = [q, rad + 0.1]
				"toco":
					if _folga(fase, p, 0.45):
						_toco(m, ter, p, rr)
						obs["toco_%s_%d" % [an, i]] = [p, 0.45]
				"aventureiro":
					_aventureiro(m, ter, p, rr)
				"carga":
					_carga(m, ter, p, rr)
					obs["carga_%s" % an] = [p, 0.6]
		var mi := MeshInstance3D.new()
		mi.name = "mata_proc"
		mi.mesh = m.gerar(mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pc else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fase.no_de(an).add_child(mi)
		if not mb.vazia():
			var em := ShaderMaterial.new(); em.shader = P.sh("emis")
			em.set_shader_parameter("energia", 0.9)
			var me := MeshInstance3D.new()
			me.name = "rachas_acesas"
			me.mesh = mb.gerar(em)
			me.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fase.no_de(an).add_child(me)
	return {"obstaculos": obs}

# lugares para as peças de história: dentro do andável, ao lado da trilha (2,3 a 4,5 m dela), longe dos baús,
# sacos e pontos de entrada dos inimigos, e longe uns dos outros
const PREFERIDOS := {"mata": [Vector2(-22.0, -9.6)]}

static func _pontos_historia(ter, an: String, rr: RandomNumberGenerator, n: int) -> Array:
	# amostra ao lado das trilhas da área (barato: poucas tentativas, sem varrer a área inteira)
	var segs := []
	for t in D.TRILHAS + D.CAMINHOS.map(func(c): return c["pts"] if not c.get("ponte", false) else []):
		for i in (t as Array).size() - 1:
			var a: Vector2 = t[i]; var b: Vector2 = t[i + 1]
			if D.ORDEM_AREAS[ter.area_de((a + b) * 0.5)] == an:
				segs.append([a, b])
	var res := []
	if segs.is_empty():
		return res
	# o primeiro lugar é escolhido a dedo (a entrada da Mata pela trilha do Pouso: o primeiro aviso do perigo)
	for q in PREFERIDOS.get(an, []):
		if ter.d_andavel(q) < -1.0 and _livre_de_jogo(q, 1.8):
			res.append(q)
	for k in 400:
		if res.size() >= n:
			break
		var sg: Array = segs[rr.randi() % segs.size()]
		var a: Vector2 = sg[0]; var b: Vector2 = sg[1]
		var dv := (b - a).normalized()
		var p: Vector2 = a.lerp(b, rr.randf()) + Vector2(-dv.y, dv.x) * rr.randf_range(2.6, 4.4) * (1.0 if rr.randf() < 0.5 else -1.0)
		if D.ORDEM_AREAS[ter.area_de(p)] != an or ter.d_andavel(p) > -1.4:
			continue
		var dt: float = ter.dist_trilha(p)
		if dt < 2.4 or dt > 4.5 or not _livre_de_jogo(p, 1.8):
			continue
		var ok := true
		for q in res:
			if (q as Vector2).distance_to(p) < 6.5:
				ok = false
		if ok:
			res.append(p)
	return res

# toco de árvore velha: torno com casca, o topo cortado com anéis e as raízes que se abrem e entram no chão
static func _toco(m, ter, p: Vector2, rr: RandomNumberGenerator) -> void:
	var y0: float = ter.h(p)
	var r0 := rr.randf_range(0.26, 0.34)
	var alt := rr.randf_range(0.35, 0.6)
	var xf0: Transform3D = m.xf
	m.xf = Transform3D(Basis(Vector3.UP, rr.randf() * TAU), Vector3(p.x, y0 - 0.05, p.y))
	var cor := Color(0.13, 0.085, 0.05, O.CASCA)
	var topo := Color(0.3, 0.22, 0.13, O.MADEIRA)
	m.torno([Vector2(r0 * 1.35, 0.0), Vector2(r0 * 1.08, 0.12), Vector2(r0, alt * 0.6), Vector2(r0 * 0.97, alt)], 12, cor,
		func(i, j, q): return topo if i >= 3 else cor, func(i, j, a): return 1.0 + 0.07 * sin(a * 5.0 + 1.3), true, false)
	m.xf = xf0
	for k in 5:
		var a := TAU * float(k) / 5.0 + rr.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var a3 := Vector3(p.x, y0 + alt * 0.35, p.y) + d * r0 * 0.8
		var d3 := Vector3(p.x, y0, p.y) + d * (r0 + rr.randf_range(0.6, 1.0))
		d3.y = float(ter.h(Vector2(d3.x, d3.z))) - 0.06
		var b3 := a3 + d * 0.25 + Vector3(0, 0.03, 0)
		var c3 := d3.lerp(a3, 0.35) + Vector3(0, 0.08, 0)
		m.tubo(O.amostrar_bezier(a3, b3, c3, d3, 6), O.raios_afinando(6, r0 * 0.38, 0.025, 0.9), 6, cor, null, true, false, 0.12, float(k))

# os restos de um aventureiro que não voltou: crânio, costelas, ossos, a espada enferrujada, a mochila e a lanterna
static func _aventureiro(m, ter, p: Vector2, rr: RandomNumberGenerator) -> void:
	var y0: float = ter.h(p)
	var yaw := rr.randf() * TAU
	var b := Basis(Vector3.UP, yaw)
	var c := Vector3(p.x, y0, p.y)
	var osso := Color(0.48, 0.43, 0.33, O.TINTA)
	# mochila encostada (o aventureiro sentou e não levantou)
	m.esfera(c + b * Vector3(0, 0.2, -0.35), Vector3(0.24, 0.24, 0.17), 6, 10, Color(0.24, 0.17, 0.1, O.TINTA))
	m.esfera(c + b * Vector3(0, 0.42, -0.36), Vector3(0.2, 0.08, 0.14), 4, 8, Color(0.29, 0.21, 0.12, O.TINTA))
	m.tubo(PackedVector3Array([c + b * Vector3(-0.28, 0.42, -0.3), c + b * Vector3(-0.3, 0.12, -0.25), c + b * Vector3(-0.15, 0.02, 0.1)]), PackedFloat32Array([0.022, 0.022, 0.022]), 4, Color(0.42, 0.33, 0.2, O.TINTA), null, false, false)
	# crânio caído de lado, costelas e ossos
	O.cranio(m, c + b * Vector3(0.12, 0.1, -0.05), 0.12, yaw + 2.4, osso, 0.6, 8, 10)
	for k in 4:
		O.costela(m, c + b * Vector3(-0.15 + 0.09 * float(k), -0.02, 0.2), b * Vector3(0.15, 0, 1).normalized(), 0.3, 0.13, 0.014, osso)
	O.osso_longo(m, c + b * Vector3(0.35, 0.03, 0.35), c + b * Vector3(0.75, 0.03, 0.6), 0.024, osso, 5)
	O.osso_longo(m, c + b * Vector3(-0.3, 0.03, 0.45), c + b * Vector3(-0.55, 0.03, 0.85), 0.022, osso, 5)
	# espada enferrujada caída
	var e0 := c + b * Vector3(0.55, 0.03, -0.1)
	var eb := Basis(Vector3.UP, yaw + 0.7)
	m.caixa(e0 + eb * Vector3(0.42, 0, 0), eb * Basis.from_scale(Vector3(0.38, 0.012, 0.03)), Color(0.24, 0.2, 0.17, O.METAL), 1.0, 0.5)
	m.caixa(e0 + eb * Vector3(0.02, 0.01, 0), eb * Basis.from_scale(Vector3(0.018, 0.02, 0.1)), Color(0.3, 0.24, 0.12, O.METAL), 1.0, 0.5)
	m.caixa(e0 + eb * Vector3(-0.1, 0.01, 0), eb * Basis.from_scale(Vector3(0.1, 0.018, 0.018)), Color(0.2, 0.12, 0.07, O.TINTA), 1.0, 0.2)
	# a lanterna apagada tombada
	var lt := c + b * Vector3(-0.45, 0.0, -0.05)
	m.xf = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI * 0.45), lt + Vector3(0, 0.08, 0))
	m.torno([Vector2(0.06, -0.1), Vector2(0.07, -0.08), Vector2(0.07, 0.08), Vector2(0.03, 0.12)], 8, Color(0.18, 0.18, 0.2, O.METAL), Callable(), Callable(), true, true)
	m.xf = Transform3D.IDENTITY

# a carga da guilda que caiu da trilha: um caixote tombado, outro aberto e tábuas soltas
static func _carga(m, ter, p: Vector2, rr: RandomNumberGenerator) -> void:
	var A = load("res://fase/acampamento.gd")
	var y0: float = ter.h(p)
	A._caixote(m, Vector3(p.x, y0 - 0.03, p.y), rr.randf() * TAU, 0.48, rr)
	var q := p + Vector2(0.75, 0.35)
	var yq: float = ter.h(q)
	m.xf = Transform3D(Basis(Vector3.UP, rr.randf() * TAU) * Basis(Vector3.RIGHT, 0.5), Vector3(q.x, yq - 0.06, q.y))
	A._caixote(m, Vector3.ZERO, 0.0, 0.42, rr)
	m.xf = Transform3D.IDENTITY
	for k in 4:
		var a := rr.randf() * TAU
		var t := p + Vector2(cos(a), sin(a)) * rr.randf_range(0.6, 1.3)
		var bt := Basis(Vector3.UP, rr.randf() * TAU) * Basis(Vector3.RIGHT, rr.randf_range(-0.12, 0.12))
		m.caixa(Vector3(t.x, float(ter.h(t)) + 0.02, t.y), bt * Basis.from_scale(Vector3(0.38, 0.015, 0.07)), Color(0.33, 0.22, 0.12, O.MADEIRA), 1.0, 0.35)

# poste de lanterna da guilda arrancado: a haste deitada (a base quebrada ainda presa num toco), o braço e a
# lanterna apagada caída ao lado
static func _poste_caido(m, ter, q: Vector2, yaw: float, rr: RandomNumberGenerator) -> void:
	var d := Vector3(cos(yaw), 0, sin(yaw))
	var y0: float = ter.h(q)
	var madeira := Color(0.2, 0.12, 0.065, O.MADEIRA)
	var base := Vector3(q.x, y0 + 0.07, q.y)
	var topo := base + d * 1.7 + Vector3(0, 0.04, 0)
	m.tubo(PackedVector3Array([base, base.lerp(topo, 0.5), topo]), PackedFloat32Array([0.065, 0.06, 0.055]), 6, madeira, null, false, true)
	# o toco quebrado que ficou no chão
	var tq := base - d * 0.25
	m.tubo(PackedVector3Array([Vector3(tq.x, y0 - 0.1, tq.z), Vector3(tq.x, y0 + 0.22, tq.z)]), PackedFloat32Array([0.07, 0.065]), 6, madeira, Color(0.3, 0.22, 0.13, O.MADEIRA), true, false)
	# braço da lanterna (perpendicular, deitado) e a lanterna apagada
	var lado := d.cross(Vector3.UP).normalized()
	var b0 := topo - d * 0.08
	m.tubo(PackedVector3Array([b0, b0 + lado * 0.38 + Vector3(0, 0.01, 0)]), PackedFloat32Array([0.03, 0.028]), 5, madeira, null, false, true)
	m.xf = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI * 0.5), b0 + lado * 0.5 + Vector3(0, 0.07, 0))
	m.torno([Vector2(0.06, -0.1), Vector2(0.075, -0.07), Vector2(0.07, 0.08), Vector2(0.035, 0.13)], 8, Color(0.15, 0.15, 0.17, O.METAL), Callable(), Callable(), true, true)
	m.xf = Transform3D.IDENTITY

# tronco caído: tora levemente torta com caroços, a base cortada (anéis), a ponta quebrada em lascas e tocos
static func _tronco(m, ter, p: Vector2, tg: Vector2, L: float, rad: float, rr: RandomNumberGenerator) -> bool:
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	var n := 9
	var curva := Vector2(-tg.y, tg.x) * rr.randf_range(-0.25, 0.25)
	for i in n:
		var u := float(i) / float(n - 1)
		var q: Vector2 = p + tg * L * (u - 0.5) + curva * sin(u * PI)
		var ri := rad * (1.08 - 0.25 * u) * (1.0 + 0.06 * sin(u * 17.0))
		pts.append(Vector3(q.x, float(ter.h(q)) + ri * 0.8, q.y))
		rs.append(ri)
	var cor := Color(0.13, 0.085, 0.05, O.CASCA)
	m.tubo(pts, rs, 10, cor, Color(0.1, 0.07, 0.045, O.CASCA), false, true, 0.1, rr.randf() * 9.0)
	# ponta quebrada: lascas (cones finos) saindo do fim
	var fim := pts[n - 1]
	var t := (pts[n - 1] - pts[n - 2]).normalized()
	var u3 := t.cross(Vector3.UP).normalized()
	var v3 := t.cross(u3)
	for k in 6:
		var a := TAU * float(k) / 6.0 + rr.randf() * 0.4
		var off := (u3 * cos(a) + v3 * sin(a)) * rs[n - 1] * 0.7
		var comp := rr.randf_range(0.15, 0.45)
		var b0 := fim + off - t * 0.05
		m.tubo(PackedVector3Array([b0, b0 + t * comp * 0.5 + off * 0.1, b0 + t * comp]), PackedFloat32Array([rs[n - 1] * 0.32, rs[n - 1] * 0.2, 0.01]), 4, Color(0.3, 0.22, 0.14, O.MADEIRA), null, true, false)
	# miolo da ponta quebrada (madeira clara exposta)
	m.esfera(fim + t * 0.02, Vector3.ONE * rs[n - 1] * 0.85, 3, 8, Color(0.36, 0.27, 0.17, O.MADEIRA))
	# tocos de galho
	for k in rr.randi_range(2, 3):
		var i := rr.randi_range(2, n - 3)
		var a := rr.randf_range(-1.2, 1.2) + (PI if rr.randf() < 0.5 else 0.0)
		var tt := (pts[i + 1] - pts[i - 1]).normalized()
		var uu := tt.cross(Vector3.UP).normalized()
		var dir3 := (uu * cos(a) + Vector3.UP * absf(sin(a)) * 0.8 + tt * 0.3).normalized()
		var b0 := pts[i] + dir3 * rs[i] * 0.7
		var comp := rr.randf_range(0.3, 0.7)
		m.tubo(PackedVector3Array([b0, b0 + dir3 * comp * 0.5, b0 + dir3 * comp]), PackedFloat32Array([rs[i] * 0.3, rs[i] * 0.24, rs[i] * 0.18]), 6, cor, null, false, true)
	return true

# racha no chão: faixa escura em zigue-zague (pode bifurcar) com o fio quente do abismo no fundo
static func _racha(m, mb, ter, ini: Vector2, dirv: Vector2, L: float, rr: RandomNumberGenerator) -> void:
	var n := 9
	var pts := []
	var q := ini
	var d := dirv
	for i in n:
		pts.append(q)
		d = d.rotated(rr.randf_range(-0.55, 0.55)).lerp(dirv, 0.35).normalized()
		q += d * L / float(n - 1)
	var escuro := Color(0.012, 0.01, 0.01, O.TINTA)
	for i in n - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		var t := (b - a).normalized()
		var nn := Vector2(-t.y, t.x)
		var w0 := 0.09 * sin(PI * (float(i) + 0.5) / float(n)) + 0.015
		var w1 := 0.09 * sin(PI * (float(i) + 1.5) / float(n)) + 0.015
		var ya: float = ter.h(a) + 0.012
		var yb: float = ter.h(b) + 0.012
		var v0: int = m.vert(Vector3(a.x + nn.x * w0, ya, a.y + nn.y * w0), Vector3.UP, escuro, Vector2.ZERO, 0.3, 0.0)
		var v1: int = m.vert(Vector3(a.x - nn.x * w0, ya, a.y - nn.y * w0), Vector3.UP, escuro, Vector2.ZERO, 0.3, 0.0)
		var v2: int = m.vert(Vector3(b.x - nn.x * w1, yb, b.y - nn.y * w1), Vector3.UP, escuro, Vector2.ZERO, 0.3, 0.0)
		var v3: int = m.vert(Vector3(b.x + nn.x * w1, yb, b.y + nn.y * w1), Vector3.UP, escuro, Vector2.ZERO, 0.3, 0.0)
		m.quad(v0, v1, v2, v3)
		# o fio quente (emissivo) bem no meio da racha
		var f0 := w0 * 0.28
		var f1 := w1 * 0.28
		var quente := Color(0.55, 0.26, 0.09)
		var e0: int = mb.vert(Vector3(a.x + nn.x * f0, ya + 0.004, a.y + nn.y * f0), Vector3.UP, quente, Vector2.ZERO)
		var e1: int = mb.vert(Vector3(a.x - nn.x * f0, ya + 0.004, a.y - nn.y * f0), Vector3.UP, quente, Vector2.ZERO)
		var e2: int = mb.vert(Vector3(b.x - nn.x * f1, yb + 0.004, b.y - nn.y * f1), Vector3.UP, quente, Vector2.ZERO)
		var e3: int = mb.vert(Vector3(b.x + nn.x * f1, yb + 0.004, b.y + nn.y * f1), Vector3.UP, quente, Vector2.ZERO)
		mb.quad(e0, e1, e2, e3)
	# um galho da racha
	if rr.randf() < 0.7 and n > 4:
		var k := rr.randi_range(2, n - 3)
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var ramo := (b - a).normalized().rotated(rr.randf_range(0.6, 1.0) * (1.0 if rr.randf() < 0.5 else -1.0))
		if L > 1.2:
			_racha(m, mb, ter, a, ramo, L * 0.4, rr)
