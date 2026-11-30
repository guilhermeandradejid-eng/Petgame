extends RefCounted
# v4: COMPOSIÇÃO das bordas. Duas partes:
#  enriquecer() — pré-passo antes de montar_espalho: põe peças nas categorias que já existem no espalho (sem
#    chamada de desenho nova): pedregulhos grandes cravados no pé dos paredões e na crista norte (quebram a
#    silhueta lisa), montes de pedra da guilda nas pontas dos caminhos (marcos de rota), entulho na Trilha do
#    Desabamento, colônias de cogumelos em volta dos fungos médios (viram poças de luz fria sozinhas) e mais fios
#    pendentes na beira do abismo junto da ponte.
#  montar() — peças novas: grupos de CRISTAIS (acento de cor com luz fria pintada) e ESTALAGMITES facetadas ao
#    norte, e a Mata e a Trilha (fase/mata_proc.gd: troncos caídos, raízes, rachas do desabamento).
# Regra da casa: alto ao norte (fundo da tela), baixo ao sul; nada nas trilhas nem no miolo das arenas.
const D = preload("res://fase/dados.gd")
const O = preload("res://fase/organico.gd")
const P = preload("res://fase/pecas.gd")
const MataProc = preload("res://fase/mata_proc.gd")

static func _item(ter, E: Dictionary, cat: String, p: Vector2, yaw: float, s: float, dy := 0.0, colide := 0.0) -> void:
	if not E.has(cat):
		E[cat] = []
	E[cat].append([p.x, float(ter.h(p)) + dy, p.y, yaw, s, int(ter.area_de(p)), colide])

static func _longe(lst: Array, p: Vector2, r: float) -> bool:
	for q in lst:
		if (q as Vector2).distance_to(p) < r:
			return false
	return true

# devolve [[centro, raio]] ocupados no chão (a grama não nasce ali)
static func enriquecer(ter, E: Dictionary) -> Array:
	var rr := RandomNumberGenerator.new(); rr.seed = 4242
	var ocup := []
	# ---- (a) pedregulhos grandes no pé dos paredões e na crista norte
	var pedras := []
	var tent := 0
	while pedras.size() < 34 and tent < 6000:
		tent += 1
		var p := Vector2(rr.randf_range(-54, 60), rr.randf_range(-72, 12))
		var s := rr.randf_range(1.8, 3.4)
		var d: float = ter.d_andavel(p)
		var hh: float = ter.h(p)
		if d < 0.5 + 0.62 * s or d > 4.0 + s or hh < 0.6 or hh > 9.0:
			continue
		var g: Vector2 = ter.grad(p)
		if g.y > 0.25:               # só onde a beira olha para o norte ou para os lados (o sul é o abismo)
			continue
		if not _longe(pedras, p, 2.6 + s * 0.6):
			continue
		pedras.append(p)
		_item(ter, E, "rocha%d" % rr.randi_range(0, 2), p, rr.randf() * TAU, s, -0.35 * s)
		# 1 ou 2 menores encostadas (o grupo lê como desmoronamento, não como peça solta)
		for k in rr.randi_range(1, 2):
			var a := rr.randf() * TAU
			var q := p + Vector2(cos(a), sin(a)) * s * rr.randf_range(0.7, 1.0)
			if ter.d_andavel(q) > 0.6 + 0.6 * s * 0.5:
				_item(ter, E, "rocha%d" % rr.randi_range(0, 2), q, rr.randf() * TAU, s * rr.randf_range(0.35, 0.55), -0.25 * s * 0.45)
	# ---- (b) montes de pedra da guilda nas pontas dos caminhos (ao lado da trilha, colidem)
	for c in D.CAMINHOS:
		if c.get("ponte", false) or c["id"] == "segredo":
			continue
		var pts: Array = c["pts"]
		for e in [[pts[0], pts[1]], [pts[-1], pts[-2]]]:
			var a: Vector2 = e[0]; var b: Vector2 = e[1]
			var dv := (b - a).normalized()
			var lado := Vector2(-dv.y, dv.x) * (float(c["r"]) + 0.45) * (1.0 if rr.randf() < 0.5 else -1.0)
			var q := a + dv * 1.2 + lado
			if ter.d_andavel(q) > -0.4:
				q = a + dv * 1.2 - lado
			if ter.d_andavel(q) > -0.4:
				continue
			var y := 0.0
			var s := 0.34
			var yaw := rr.randf() * TAU
			for k in rr.randi_range(3, 5):
				_item(ter, E, "rocha1", q + Vector2(rr.randf_range(-0.04, 0.04), rr.randf_range(-0.04, 0.04)), yaw + k * 1.3, s, y - 0.04, 1.0 if k == 0 else 0.0)
				y += s * 0.78
				s *= 0.74
			ocup.append([q, 0.6])
	# ---- (c) entulho na Trilha do Desabamento (beiras do caminho e em volta dos escombros)
	var volta: Array = D.CAMINHOS[4]["pts"]
	for k in 260:
		var i := rr.randi_range(0, volta.size() - 2)
		var u := rr.randf()
		var a: Vector2 = volta[i]; var b: Vector2 = volta[i + 1]
		var dv := (b - a).normalized()
		var p: Vector2 = a.lerp(b, u) + Vector2(-dv.y, dv.x) * rr.randf_range(1.3, 2.6) * (1.0 if rr.randf() < 0.5 else -1.0)
		var perto_esc: float = (p - D.ESCOMBROS["p"]).length()
		if ter.d_andavel(p) > 0.3 or (rr.randf() > 0.12 and perto_esc > 6.0):
			continue
		if perto_esc < float(D.ESCOMBROS["r"]) + 0.5:
			continue
		_item(ter, E, "pedrisco", p, rr.randf() * TAU, rr.randf_range(0.16, 0.34), -0.03)
		ocup.append([p, 0.3])
	# ---- (d) colônias de cogumelos em volta dos fungos médios
	var feitas := 0
	for cat in ["fungo_med0", "fungo_med1", "fungo_med2"]:
		for it in E.get(cat, []):
			if feitas >= 12:
				break
			var c := Vector2(it[0], it[2])
			var n := rr.randi_range(5, 8)
			var cor := rr.randi_range(0, 2)
			for k in n:
				var a := rr.randf() * TAU
				var q := c + Vector2(cos(a), sin(a)) * rr.randf_range(0.55, 1.3)
				if ter.d_andavel(q) > -0.2 or ter.dist_trilha(q) < 1.1:
					continue
				_item(ter, E, "cogu%d" % (cor if rr.randf() < 0.7 else rr.randi_range(0, 2)), q, rr.randf() * TAU, rr.randf_range(0.6, 1.15))
			feitas += 1
	# ---- (e) pendentes extras na beira do abismo perto das cabeceiras da ponte
	var ponte: Array = D.CAMINHOS[3]["pts"]
	var n_pend := 0
	for k in 900:
		if n_pend >= 26:
			break
		var base: Vector2 = ponte[0] if k % 2 == 0 else ponte[-1]
		var p := base + Vector2(rr.randf_range(-7, 7), rr.randf_range(-7, 7))
		var d: float = ter.d_andavel(p)
		var hh: float = ter.h(p)
		if d < 0.5 or d > 1.7 or hh > -0.2 or hh < -3.2:
			continue
		var g: Vector2 = ter.grad(p)
		_item(ter, E, "pendente%d" % (k % 2), p, atan2(g.x, g.y), rr.randf_range(0.9, 1.6), 0.05)
		n_pend += 1
	return ocup

# ================================================================== cristais e estalagmites (+ Mata e Trilha)
const GRUPOS_CRISTAL := {
	"poca": {"cor": Color(0.35, 0.85, 0.9), "n": 4, "global": true},
	"ruina": {"cor": Color(0.62, 0.55, 0.95), "n": 3, "global": false},
	"ninho": {"cor": Color(0.35, 0.85, 0.9), "n": 2, "global": true},
}

# poças de luz pintada no chão com cor própria: cartões aditivos deitados (o shader halo sem billboard), numa
# MultiMesh só (1 chamada por área)
static func _luz_no_chao(pai: Node, pts: Array, cor: Color, tam: float, forca: float) -> void:
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	var m := ShaderMaterial.new(); m.shader = P.sh("halo")
	m.set_shader_parameter("cor", cor); m.set_shader_parameter("forca", forca)
	m.set_shader_parameter("nucleo", 0.15); m.set_shader_parameter("billboard", 0.0); m.set_shader_parameter("tremer", 0.0)
	q.material = m
	var its := []
	for p in pts:
		its.append(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * tam), p))
	P.multi(pai, q, its)

# pontos na beira norte (fora do andável, encostados no pé da crista) de uma área
static func _beira_norte(ter, an: String, n: int, rr: RandomNumberGenerator, dmin := 0.25, dmax := 1.4, longe := 3.0, evitar := []) -> Array:
	var A: Dictionary = D.AREAS[an]
	var c: Vector2 = A["c"]; var r: Vector2 = A["r"]
	var r_out := []
	for k in 1500:
		if r_out.size() >= n:
			break
		var p := c + Vector2(rr.randf_range(-r.x * 1.25, r.x * 1.25), rr.randf_range(-r.y * 1.3, r.y * 0.2))
		var d: float = ter.d_andavel(p)
		if d < dmin or d > dmax:
			continue
		if D.ORDEM_AREAS[ter.area_de(p)] != an:
			continue
		var g: Vector2 = ter.grad(p)
		if g.y > -0.35:
			continue
		if not _longe(r_out, p, longe) or not _longe(evitar, p, longe):
			continue
		if ter.dist_trilha(p) < 2.5:
			continue
		r_out.append(p)
	return r_out

static func montar(fase, ter, pc: bool) -> Dictionary:
	var rr := RandomNumberGenerator.new(); rr.seed = 777
	var obs := {}
	var pf := []
	var usados := []
	# ---- cristais: um MeshInstance por área (shader 'cristal') + halos + poça de luz fria pintada
	for an in GRUPOS_CRISTAL:
		var g: Dictionary = GRUPOS_CRISTAL[an]
		var cor: Color = g["cor"]
		var pts := _beira_norte(ter, an, int(g["n"]), rr, 0.2, 1.3, 4.0)
		if an == "ruina":
			pts.append(Vector2(-47.2, -41.6))         # o nicho do segredo (o brilho chama o curioso)
		if pts.is_empty():
			continue
		var m := O.Malha.new()
		var halos := []
		var chao_luz := []
		for p in pts:
			var gr: Vector2 = ter.grad(p)
			var y0: float = ter.h(p)
			_grupo_cristal(m, Vector3(p.x, y0, p.y), Vector3(gr.x, 0, gr.y), rr, pc)
			halos.append(Vector3(p.x, y0 + 0.55, p.y))
			# a luz fria pintada do chão: os ciano entram nas poças frias globais (lb0..lb3, mesma cor); os de cor
			# própria (violeta) levam a poça deles num cartão deitado, sem mexer no global compartilhado
			if bool(g["global"]):
				pf.append(Vector4(p.x, y0 + 0.1, p.y, 1.7))
			else:
				chao_luz.append(Vector3(p.x, y0 + 0.04, p.y))
			usados.append(p)
		var mi := MeshInstance3D.new()
		mi.name = "cristais"
		mi.mesh = m.gerar(O.mat_cristal(cor))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fase.no_de(an).add_child(mi)
		P.halos(fase.no_de(an), halos, cor, 2.2, 0.55 if pc else 0.42)
		if not chao_luz.is_empty():
			_luz_no_chao(fase.no_de(an), chao_luz, cor, 3.4, 0.2 if pc else 0.17)
	# ---- estalagmites facetadas (material rocha), em grupos de 2 a 4, só ao norte e fora do andável
	var mat_r := P.mat_para("rocha", {"tom": 0.85, "caustica_k": 0.0, "tex_esc": 0.3})
	for an in ["mata", "ruina", "poca", "ninho", "volta"]:
		var pts := _beira_norte(ter, an, 3 if an != "volta" else 2, rr, 0.9, 3.2, 5.0, usados)
		if pts.is_empty():
			continue
		var m := O.Malha.new()
		for p in pts:
			var gr: Vector2 = ter.grad(p)
			var n := rr.randi_range(2, 4)
			for k in n:
				var a := rr.randf() * TAU
				var q: Vector2 = p + Vector2(cos(a), sin(a)) * (0.0 if k == 0 else rr.randf_range(0.5, 1.1)) + gr * 0.3 * float(k)
				var alt := rr.randf_range(1.4, 2.6) * (1.0 if k == 0 else rr.randf_range(0.35, 0.65))
				_estalagmite(m, Vector3(q.x, float(ter.h(q)) - 0.15, q.y), alt, alt * rr.randf_range(0.2, 0.28), rr)
		var mi := MeshInstance3D.new()
		mi.name = "estalagmites"
		mi.mesh = m.gerar(mat_r)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pc else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fase.no_de(an).add_child(mi)
	# ---- Mata e Trilha: troncos caídos, raízes e as marcas do desabamento
	var mr: Dictionary = MataProc.montar(fase, ter, pc)
	obs.merge(mr.get("obstaculos", {}))
	return {"obstaculos": obs, "pocas_frias": pf}

# grupo de 5 a 9 cristais hexagonais com ponta, inclinados para fora do centro e para longe da parede
static func _grupo_cristal(m, c: Vector3, fora: Vector3, rr: RandomNumberGenerator, pc: bool) -> void:
	var n := rr.randi_range(5, 9)
	for k in n:
		var a := rr.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else rr.randf_range(0.1, 0.42))
		var inc := (Vector3.UP * 1.6 + off.normalized() * 0.9 * (0.0 if k == 0 else 1.0) - fora * 0.35).normalized()
		var L := rr.randf_range(0.75, 1.3) * (1.0 if k == 0 else rr.randf_range(0.4, 0.8))
		var r := L * rr.randf_range(0.13, 0.18)
		_cristal(m, c + off + Vector3(0, -0.12, 0), inc, L, r, rr.randf() * TAU, rr.randf())

# prisma hexagonal com ponta (faces chapadas: cada face com os próprios vértices). COLOR.r = altura relativa,
# COLOR.g = semente (pulso por cristal), COLOR.b = 1 na ponta
static func _cristal(m, base: Vector3, eixo: Vector3, L: float, r: float, giro: float, sem: float) -> void:
	var t := eixo.normalized()
	var ref := Vector3.RIGHT if absf(t.x) < 0.9 else Vector3.FORWARD
	var u := (ref - t * ref.dot(t)).normalized().rotated(t, giro)
	var v := t.cross(u)
	var lados := 6
	var h_corpo := L * 0.72
	var anel0 := []
	var anel1 := []
	for j in lados:
		var a := TAU * float(j) / float(lados)
		var d := u * cos(a) + v * sin(a)
		anel0.append(base + d * r * 0.85)
		anel1.append(base + t * h_corpo + d * r)
	var ponta := base + t * L
	for j in lados:
		var j1 := (j + 1) % lados
		var a0: Vector3 = anel0[j]; var a1: Vector3 = anel0[j1]
		var b0: Vector3 = anel1[j]; var b1: Vector3 = anel1[j1]
		var n := (a1 - a0).cross(b0 - a0).normalized()
		var mid := (a0 + a1) * 0.5 - base
		if n.dot(mid) < 0.0:
			n = -n
		var ia: int = m.vert(a0, n, Color(0.0, sem, 0.0), Vector2.ZERO)
		var ib: int = m.vert(a1, n, Color(0.0, sem, 0.0), Vector2.ZERO)
		var ic: int = m.vert(b1, n, Color(0.72, sem, 0.0), Vector2.ZERO)
		var id: int = m.vert(b0, n, Color(0.72, sem, 0.0), Vector2.ZERO)
		m.quad(ia, ib, ic, id)
		var nt := (b1 - b0).cross(ponta - b0).normalized()
		if nt.dot((b0 + b1) * 0.5 - (base + t * h_corpo)) < 0.0:
			nt = -nt
		var j0p: int = m.vert(b0, nt, Color(0.72, sem, 0.0), Vector2.ZERO)
		var j1p: int = m.vert(b1, nt, Color(0.72, sem, 0.0), Vector2.ZERO)
		var jp: int = m.vert(ponta, nt, Color(1.0, sem, 1.0), Vector2.ZERO)
		m.tri(j0p, j1p, jp)

# estalagmite: cone facetado de 8 lados em 5 anéis com ruído e cintura (convenções do shader rocha:
# COLOR = pedra + alfa de musgo, UV.x = aresta, UV.y = 1 - altura, UV2 = (oclusão, 1 - curvatura))
static func _estalagmite(m, base: Vector3, alt: float, r0: float, rr: RandomNumberGenerator) -> void:
	var lados := 8
	var aneis := 5
	var ini: int = m.V.size()
	var fase := rr.randf() * 9.0
	var inc := Vector3(rr.randf_range(-0.12, 0.12), 0, rr.randf_range(-0.12, 0.12))
	var cor := Color(0.1, 0.105, 0.115, 0.0)
	for i in aneis + 1:
		var u := float(i) / float(aneis)
		var rad := r0 * pow(1.0 - u, 1.15) * (1.0 + 0.12 * sin(u * 9.0 + fase))
		var cy := base + Vector3(0, alt * u, 0) + inc * alt * u * u
		for j in lados + 1:
			var a := TAU * float(j % lados) / float(lados)
			var k := 1.0 + 0.16 * sin(a * 3.0 + fase + u * 4.0) + 0.08 * sin(a * 5.0 - fase)
			var d := Vector3(cos(a), 0, sin(a))
			var p := cy + d * rad * k
			var n := (d + Vector3(0, 0.35, 0)).normalized()
			var c := cor
			c.a = 0.35 * (1.0 - u) * smoothstep(0.0, 0.3, u)
			m.vert(p, n, c, Vector2(0.15 + 0.5 * absf(sin(a * 4.0 + fase)), 1.0 - u), lerpf(0.55, 1.0, smoothstep(0.0, 0.35, u)), 1.0 - 0.4 * absf(sin(a * 4.0)))
	for i in aneis:
		for j in lados:
			var a := ini + i * (lados + 1) + j
			var b := a + lados + 1
			m.quad(a, a + 1, b + 1, b)
