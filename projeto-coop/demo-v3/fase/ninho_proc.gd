extends RefCounted
# v4: o NINHO DO CARRASCO procedural (no lugar do ninho.glb de gravetos chapados). Um anel trançado de galhos
# curvos com casca, deitados na tangente do anel e cruzados entre si, mais alto ao norte (fundo da tela) e baixo
# ao sul (não tapa a luta), com gravetos finos espetados para fora e as pontas compridas só no setor norte
# (silhueta). Dentro: ossos longos e costelas meio enterradas junto da borda, crânios chibi em estacas na borda
# norte (os troféus do Carrasco), um crânio de fera com chifres e o cepo com o machado cravado e manchas escuras.
# O miolo (2,3 m) fica livre para a luta. Tudo numa malha só, material 'organico' (1 chamada).
const O = preload("res://fase/organico.gd")
const D = preload("res://fase/dados.gd")

const R_IN := 2.5          # borda de dentro do anel (m)
const R_PICO := 3.2        # onde o anel é mais alto
const R_OUT := 4.1         # borda de fora

# o anel não é um círculo: ondula (2 e 3 lóbulos) e fica mais estreito e baixo ao sul (perto da câmera)
static func _wob(th: float) -> float:
	return 0.22 * sin(2.0 * th + 0.7) + 0.14 * sin(3.0 * th + 2.1) + 0.06 * sin(7.0 * th)

static func _norte(th: float) -> float:
	return smoothstep(0.35, -0.75, sin(th))

# raio do pico do anel na direção th
static func pico(th: float) -> float:
	return R_PICO + _wob(th)

# as entradas pisadas do ninho (o anel colide; ali não): as duas de chegada — a da ponte (oeste) e a da Trilha do
# Desabamento (sul-sudoeste) — e as do que o jogo precisa alcançar do lado de fora: o berço do Badalo (nordeste),
# o baú do chefe (noroeste, junto da ponte), o saco de ouro (leste) e os pontos de entrada dos inimigos do chefe.
# Pontos vizinhos se juntam num vão só. 0 = no vão, 1 = anel inteiro.
const VAO_ABERTO := 0.14       # rad: chão pisado e livre
const VAO_PAREDE := 0.34       # rad: daqui para fora o anel tem altura cheia e colide
static var _ang_entradas := []
static func entradas(c: Vector2) -> Array:
	var pts := [D.CAMINHOS[3]["pts"][-1], D.CAMINHOS[4]["pts"][0], D.PESADO["p"]]
	for b in D.BAUS:
		if b["area"] == "ninho": pts.append(b["p"])
	for s in D.SACOS:
		if s["area"] == "ninho": pts.append(s["p"])
	for e in D.ENCONTROS:
		if e["id"] == "ninho_carrasco":
			pts.append_array(e["spawns"])
	var r := []
	for p in pts:
		if ((p as Vector2) - c).length() < 9.0:
			r.append(atan2((p as Vector2).y - c.y, (p as Vector2).x - c.x))
	return r

static func vao(th: float) -> float:
	var g := 1.0
	for a in _ang_entradas:
		var da := absf(wrapf(th - float(a), -PI, PI))
		g *= smoothstep(VAO_ABERTO, VAO_PAREDE, da)
	return g

# altura do anel em (rho, ângulo th): pico no meio do anel, mais alto e largo ao norte (z-), baixo nas entradas
static func altura_anel(rho: float, th: float) -> float:
	var nk := _norte(th)
	var larg := lerpf(0.7, 1.0, nk)
	var x := (rho - pico(th)) / larg
	var hmax := lerpf(0.28, 0.95, nk) * lerpf(0.15, 1.0, vao(th))
	return hmax * smoothstep(-(R_PICO - R_IN + 0.25), 0.0, x) * (1.0 - smoothstep(0.1, R_OUT - R_PICO, x))

static func _largura(th: float) -> float:
	return lerpf(0.7, 1.0, _norte(th))

# a borda de dentro do anel na direção th (onde o chão da arena começa)
static func borda_dentro(th: float) -> float:
	return pico(th) - (R_PICO - R_IN) * _largura(th)

# rel = ponto - centro do ninho: está sobre o anel de galhos? (filtro da grama)
static func no_anel(rel: Vector2) -> bool:
	var rho2 := rel.length_squared()
	if rho2 < 4.0 or rho2 > 22.0:
		return false
	var th := atan2(rel.y, rel.x)
	var rho := sqrt(rho2)
	return rho > borda_dentro(th) - 0.15 and rho < pico(th) + (R_OUT - R_PICO + 0.1) * _largura(th)

# devolve {"obstaculos": {id: [Vector2, raio]}, "cepo": Vector2}
static func construir(pai: Node3D, ter, c: Vector2, pc: bool, semente := 41) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var rr := RandomNumberGenerator.new(); rr.seed = semente
	_ang_entradas = entradas(c)
	var hc: float = ter.h(c)
	var chao := func(x: float, z: float) -> float: return ter.h(Vector2(x, z))
	var m := O.Malha.new()
	m.chao = chao
	m.contato = 0.45
	var lados := 6 if pc else 5
	var cores_galho := [Color(0.1, 0.062, 0.034), Color(0.125, 0.075, 0.04), Color(0.085, 0.055, 0.032), Color(0.15, 0.092, 0.05)]
	var seco := Color(0.22, 0.2, 0.17)
	# ---- 0) o leito: um anel de galhada socada (casca com o veio na tangente) que tapa o chão entre os galhos
	_leito(m, ter, c, rr)
	# ---- 1) galhos do anel: grossos por baixo, médios cruzados por cima, deitados na tangente (desvio de até 30°)
	for k in 104:
		var grosso := k < 56
		var th := rr.randf() * TAU
		if rr.randf() > vao(th) + 0.08:
			th += PI * 0.5           # no vão da entrada o galho vai para outro lugar do anel
		var rho := pico(th) + clampf(rr.randfn(0.0, 0.36), -0.7, 0.65) * _largura(th)
		var dirr := Vector2(cos(th), sin(th))
		var tg := Vector2(-dirr.y, dirr.x) * (1.0 if rr.randf() < 0.5 else -1.0)
		tg = tg.rotated(rr.randf_range(-0.52, 0.52) * (1.0 if grosso else 1.6))
		var L := rr.randf_range(1.4, 2.8) if grosso else rr.randf_range(0.9, 1.8)
		var seg := 7 if grosso else 5
		for _i in 3:
			var e0 := c + dirr * rho - tg * L * 0.5
			var e1 := e0 + tg * L
			if minf(vao(atan2(e0.y - c.y, e0.x - c.x)), vao(atan2(e1.y - c.y, e1.x - c.x))) > 0.35:
				break
			L *= 0.6
		var a2 := c + dirr * rho - tg * L * 0.5
		var b2 := a2 + tg * L
		var perp := Vector2(-tg.y, tg.x)
		var c1 := a2 + tg * L * 0.33 + perp * rr.randf_range(-0.25, 0.25) * L
		var c2 := a2 + tg * L * 0.66 + perp * rr.randf_range(-0.25, 0.25) * L
		var camada := rr.randf_range(0.55, 1.0) if grosso else rr.randf_range(0.85, 1.2)
		var r0 := rr.randf_range(0.055, 0.105) if grosso else rr.randf_range(0.024, 0.045)
		var pts := PackedVector3Array()
		for i in seg:
			var u := float(i) / float(seg - 1)
			var q2 := O.bezier(Vector3(a2.x, 0, a2.y), Vector3(c1.x, 0, c1.y), Vector3(c2.x, 0, c2.y), Vector3(b2.x, 0, b2.y), u)
			var q := Vector2(q2.x, q2.z)
			var rel := q - c
			var rq := rel.length()
			var hh := altura_anel(rq, atan2(rel.y, rel.x)) * camada
			# arco suave ao longo do galho (os galhos se apoiam uns nos outros)
			hh += sin(u * PI) * 0.05
			pts.append(Vector3(q.x, ter.h(q) + maxf(hh, 0.0) + r0 * 0.3, q.y))
		var cor: Color = cores_galho[rr.randi() % cores_galho.size()]
		if rr.randf() < 0.16:
			cor = seco
		cor.a = O.CASCA
		var cor_b := cor.lerp(Color(0.06, 0.04, 0.025, O.CASCA), 0.3)
		m.tubo(pts, O.raios_afinando(seg, r0, r0 * 0.45, 0.9), lados if grosso else 5, cor, cor_b, true, grosso and rr.randf() < 0.6, 0.12, rr.randf() * 9.0)
	# ---- 2) forro de gravetos finos deitados na beira de dentro (a transição do chão da arena para o anel)
	for k in 34:
		var th := rr.randf() * TAU
		var rho := pico(th) - (R_PICO - R_IN + rr.randf_range(-0.3, 0.35)) * _largura(th)
		var dirr := Vector2(cos(th), sin(th))
		var tg := Vector2(-dirr.y, dirr.x).rotated(rr.randf_range(-0.9, 0.9))
		var L := rr.randf_range(0.5, 1.0)
		var a2 := c + dirr * rho - tg * L * 0.5
		var pts := PackedVector3Array()
		for i in 4:
			var q := a2 + tg * L * float(i) / 3.0 + Vector2(-tg.y, tg.x) * sin(float(i) * 1.3 + th) * 0.05
			pts.append(Vector3(q.x, ter.h(q) + 0.02 + rr.randf() * 0.04, q.y))
		var cor := seco if rr.randf() < 0.4 else Color(0.22, 0.14, 0.07)
		cor.a = O.CASCA
		m.tubo(pts, O.raios_afinando(4, 0.018, 0.009), 4, cor, null, true, false)
	# ---- 3) gravetos espetados para fora (todo o anel) e as pontas compridas ao norte (silhueta)
	for k in 46:
		var norte_k := k < 14
		var th := rr.randf() * TAU
		if norte_k:
			th = -PI * 0.5 + rr.randf_range(-1.25, 1.25)        # z- = norte
		var dirr := Vector2(cos(th), sin(th))
		var rho := pico(th) + rr.randf_range(-0.2, 0.5) * _largura(th)
		var q0 := c + dirr * rho
		var hq := altura_anel(rho, th)
		var base := Vector3(q0.x, ter.h(q0) + hq * rr.randf_range(0.5, 0.95), q0.y)
		var sai := Vector3(dirr.x, 0, dirr.y).rotated(Vector3.UP, rr.randf_range(-0.5, 0.5))
		var L := rr.randf_range(1.6, 2.5) if norte_k else rr.randf_range(0.6, 1.3)
		var sobe := rr.randf_range(0.35, 0.75) if norte_k else rr.randf_range(0.0, 0.45)
		var dv := (sai + Vector3.UP * sobe).normalized()
		var fim := base + dv * L
		fim.y = maxf(fim.y, ter.h(Vector2(fim.x, fim.z)) + 0.05)
		var meio := base.lerp(fim, 0.5) + Vector3(0, -0.06 * L, 0) + sai.cross(Vector3.UP) * rr.randf_range(-0.12, 0.12) * L
		var r0 := rr.randf_range(0.035, 0.055) if norte_k else rr.randf_range(0.016, 0.03)
		var cor := seco if rr.randf() < 0.35 else Color(0.19, 0.115, 0.06)
		cor.a = O.CASCA
		# começa por dentro do anel (a ponta enfiada no trançado)
		var ini := base - dv * 0.4
		m.tubo(O.amostrar_bezier(ini, base, meio, fim, 6), O.raios_afinando(6, r0, 0.012), 5 if norte_k else 4, cor, cor * Color(0.7, 0.7, 0.7, 1.0), true, false, 0.08, float(k))
	# ---- 4) ossos: longos e costelas junto da borda de dentro, alguns presos no trançado
	var osso := Color(0.5, 0.44, 0.33, O.TINTA)
	var osso_sujo := Color(0.33, 0.29, 0.22, O.TINTA)
	for k in 9:
		var th := rr.randf() * TAU
		var dirr := Vector2(cos(th), sin(th))
		var preso := k < 5
		var rho := (pico(th) + rr.randf_range(-0.45, 0.05)) if preso else (borda_dentro(th) - rr.randf_range(0.0, 0.45))
		var q0 := c + dirr * rho
		var tg := Vector2(-dirr.y, dirr.x).rotated(rr.randf_range(-0.8, 0.8))
		var L := rr.randf_range(0.45, 0.75)
		var hq := (altura_anel(rho, th) * rr.randf_range(0.7, 1.0)) if preso else 0.0
		var a := Vector3(q0.x - tg.x * L * 0.5, 0, q0.y - tg.y * L * 0.5)
		var b := Vector3(q0.x + tg.x * L * 0.5, 0, q0.y + tg.y * L * 0.5)
		a.y = ter.h(Vector2(a.x, a.z)) + hq + 0.035 + rr.randf_range(-0.03, 0.08)
		b.y = ter.h(Vector2(b.x, b.z)) + hq + 0.035 + rr.randf_range(-0.03, 0.08)
		O.osso_longo(m, a, b, rr.randf_range(0.026, 0.036), osso if rr.randf() < 0.6 else osso_sujo, 6 if pc else 5)
	for g in 3:
		var th := rr.randf() * TAU
		var dirr := Vector2(cos(th), sin(th))
		var q0 := c + dirr * (borda_dentro(th) + rr.randf_range(-0.25, 0.2))
		var tg := Vector2(-dirr.y, dirr.x)
		var nn := rr.randi_range(4, 6)
		for i in nn:
			var q := q0 + tg * (float(i) - nn * 0.5) * 0.11
			var base := Vector3(q.x, ter.h(q) - 0.02, q.y)
			var dv := Vector3(-dirr.x, 0, -dirr.y).rotated(Vector3.UP, rr.randf_range(-0.15, 0.15))
			O.costela(m, base, dv, rr.randf_range(0.35, 0.5) * (1.0 - absf(float(i) - nn * 0.5) / nn * 0.6), rr.randf_range(0.16, 0.24), 0.016, osso)
	# ---- 5) crânios: 3 em estacas na borda norte (no trecho de parede, longe dos vãos), 3 caídos meio enterrados
	for k in 3:
		var th := deg_to_rad(-110.0 + 15.0 * float(k)) + rr.randf_range(-0.05, 0.05)
		var dirr := Vector2(cos(th), sin(th))
		var q := c + dirr * (borda_dentro(th) + rr.randf_range(0.0, 0.2))
		var y0: float = ter.h(q)
		var alt := rr.randf_range(1.05, 1.35)
		var inc := Vector3(rr.randf_range(-0.08, 0.08), 0, rr.randf_range(-0.08, 0.08))
		var topo := Vector3(q.x, y0 + alt, q.y) + inc * alt
		var est := Color(0.2, 0.13, 0.07, O.CASCA)
		m.tubo(PackedVector3Array([Vector3(q.x, y0 - 0.15, q.y), Vector3(q.x, y0, q.y) + inc * 0.15, topo]), PackedFloat32Array([0.045, 0.042, 0.03]), 5, est, est, false, false, 0.1, float(k))
		# o crânio olha para o miolo do ninho (para a câmera, de leve)
		var yaw := atan2(-dirr.x, -dirr.y) + rr.randf_range(-0.3, 0.3)
		O.cranio(m, topo + Vector3(0, 0.1, 0), 0.15, yaw, osso, rr.randf_range(-0.15, 0.2), 9, 12 if pc else 10)
	for k in 3:
		var th := rr.randf() * TAU
		var dirr := Vector2(cos(th), sin(th))
		var q := c + dirr * (borda_dentro(th) + rr.randf_range(-0.3, 0.3))
		O.cranio(m, Vector3(q.x, ter.h(q) + 0.07, q.y), rr.randf_range(0.11, 0.14), rr.randf() * TAU, osso_sujo if k == 0 else osso, rr.randf_range(0.2, 0.6), 8, 10)
	# crânio de fera com chifres, tombado no anel a sudoeste: o troféu que recebe quem chega pela ponte
	var thf := deg_to_rad(160.0)
	var dirf := Vector2(cos(thf), sin(thf))
	var qf := c + dirf * (pico(thf) - 0.15)
	var cf := Vector3(qf.x, ter.h(qf) + 0.22, qf.y)
	var yawf := atan2(-dirf.x, -dirf.y) + 0.4
	O.cranio(m, cf, 0.3, yawf, Color(0.46, 0.41, 0.31, O.TINTA), 0.25, 10, 14 if pc else 12, 1.75)
	var bf := Basis(Vector3.UP, yawf)
	for s in [-1.0, 1.0]:
		var hb := cf + bf * Vector3(0.22 * s, 0.17, -0.12)
		O.chifre(m, hb, (bf * Vector3(s, 0.1, -0.45)).normalized(), 1.05, 0.085, Color(0.26, 0.22, 0.17, O.TINTA), (bf * Vector3(0, 0.8, -0.3)).normalized())
	# ---- 6) o cepo do Carrasco: tora com casca, topo cortado com anéis e manchas, o machado cravado
	var qc := c + Vector2.from_angle(deg_to_rad(-95.0)) * 1.65
	var yc: float = ter.h(qc)
	var m_cepo := O.Malha.new()
	m_cepo.chao = chao
	m_cepo.contato = 0.25
	m_cepo.xf = Transform3D(Basis(Vector3.UP, 0.4), Vector3(qc.x, yc - 0.05, qc.y))
	var perfil := [Vector2(0.52, 0.0), Vector2(0.47, 0.08), Vector2(0.44, 0.3), Vector2(0.43, 0.55), Vector2(0.42, 0.62)]
	var casca_c := Color(0.19, 0.12, 0.065, O.CASCA)
	var mancha := func(i: int, j: int, p: Vector3) -> Color:
		if i >= 4:
			return Color(0.34, 0.24, 0.15, O.MADEIRA)
		return casca_c
	m_cepo.torno(perfil, 14 if pc else 11, casca_c, mancha, func(i, j, a): return 1.0 + 0.05 * sin(a * 5.0 + float(i)), true, false, 1.0, 1.0)
	# manchas escuras no topo (o que o machado deixou) e escorridas pela casca
	for k in 4:
		var a := rr.randf() * TAU
		var r := rr.randf_range(0.0, 0.25)
		var mc := Vector3(cos(a) * r, 0.625, sin(a) * r)
		_mancha(m_cepo, mc, rr.randf_range(0.08, 0.15), rr)
	# machado: cabo de madeira inclinado e a lâmina cravada no topo
	var lam_c := Vector3(0.05, 0.6, 0.02)
	var ba := Basis(Vector3.UP, 0.9) * Basis(Vector3.FORWARD, 0.35)
	# a lâmina (caixa fina, meio enterrada no topo) e o fio claro
	m_cepo.caixa(lam_c + ba * Vector3(0.02, 0.06, 0), ba * Basis.from_scale(Vector3(0.16, 0.13, 0.018)), Color(0.28, 0.3, 0.34, O.METAL), 1.0, 0.6)
	m_cepo.caixa(lam_c + ba * Vector3(0.17, 0.06, 0), ba * Basis.from_scale(Vector3(0.012, 0.135, 0.02)), Color(0.55, 0.57, 0.6, O.METAL), 1.0, 0.9)
	var cabo0 := lam_c + ba * Vector3(-0.12, 0.08, 0)
	var cabo1 := lam_c + ba * Vector3(-0.85, 0.42, 0)
	m_cepo.tubo(PackedVector3Array([cabo0, cabo0.lerp(cabo1, 0.5) + Vector3(0, 0.02, 0), cabo1]), PackedFloat32Array([0.028, 0.026, 0.024]), 6, Color(0.3, 0.19, 0.1, O.MADEIRA), Color(0.24, 0.15, 0.08, O.MADEIRA), false, true)
	var mat := O.mat_organico({"oclui": 1.0, "esc_casca": Vector2(1.4, 0.6)})
	var mesh := m.gerar(mat)
	m_cepo.gerar(mat, mesh)
	var mi := MeshInstance3D.new()
	mi.name = "ninho_proc"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pc else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	print("FASE v4 ninho: %d vértices, %d triângulos, %d ms" % [m.V.size() + m_cepo.V.size(), (m.I.size() + m_cepo.I.size()) / 3, (Time.get_ticks_usec() - t0) / 1000])
	var obs := {"ninho_cepo": [qc, 0.6]}
	obs.merge(colisao_anel(c))
	return {"obstaculos": obs, "cepo": qc}

# colisão do anel: círculos que se sobrepõem ao longo do trecho de parede (o herói encosta nos primeiros galhos e
# não afunda no anel); nos vãos, nada. O herói (raio 0,35) para 0,1 m antes da borda de dentro: a arena não encolhe.
static func colisao_anel(c: Vector2) -> Dictionary:
	var obs := {}
	var th := -PI
	var i := 0
	while th < PI:
		var larg := _largura(th)
		var rc := 0.42 + 0.15 * larg
		var rho := borda_dentro(th) + 0.25 + rc
		if vao(th) > 0.999:
			obs["ninho_anel_%d" % i] = [c + Vector2.from_angle(th) * rho, rc]
			i += 1
		th += 0.6 / rho
	return obs

# mancha escura chapada (piche seco/sangue velho): disco de borda irregular, plano
static func _mancha(m, c: Vector3, r: float, rr: RandomNumberGenerator, no_chao := false) -> void:
	var cor := Color(0.04, 0.022, 0.016, O.TINTA)
	var vc: int = m.vert(c, Vector3.UP, cor, Vector2.ZERO, 0.7 if no_chao else 1.0, 0.0)
	var n := 9
	var ini: int = m.V.size()
	var fase := rr.randf() * 9.0
	for j in n + 1:
		var a := TAU * float(j % n) / float(n)
		var k := 1.0 + 0.35 * sin(a * 3.0 + fase) + 0.2 * sin(a * 5.0 + fase * 1.7)
		m.vert(c + Vector3(cos(a), 0, sin(a)) * r * k, Vector3.UP, cor, Vector2.ZERO, 0.85, 0.0)
	for j in n:
		m.tri(vc, ini + j, ini + j + 1)

# o leito do ninho: faixa em anel (rho de R_IN - 0,3 a R_OUT + 0,1) com a altura do anel x 0,72 e caroços; a casca
# corre na tangente (u = rho, v = arco), então lê como galhada socada. Tapa o chão entre os galhos de cima.
static func _leito(m, ter, c: Vector2, rr: RandomNumberGenerator) -> void:
	var na := 56
	var nr := 6
	var ini: int = m.V.size()
	var fase := rr.randf() * 9.0
	for j in na + 1:
		var th := TAU * float(j) / float(na)
		var dirr := Vector2(cos(th), sin(th))
		for i in nr + 1:
			var u := float(i) / float(nr)
			var rho := pico(th) + lerpf(R_IN - 0.3 - R_PICO, R_OUT + 0.1 - R_PICO, u) * _largura(th)
			rho += 0.12 * sin(th * 7.0 + fase) + 0.08 * sin(th * 13.0 + fase * 2.0)
			var q := c + dirr * rho
			var hh := altura_anel(rho, th) * 0.72
			hh *= 1.0 + 0.18 * sin(th * 11.0 + float(i) * 1.7 + fase) + 0.1 * sin(th * 23.0 - float(i))
			var y: float = ter.h(q) + hh - 0.03
			var p := Vector3(q.x, y, q.y)
			# normal aproximada pela inclinação do anel
			var h0 := altura_anel(rho - 0.15, th) * 0.72
			var h1 := altura_anel(rho + 0.15, th) * 0.72
			var nn := Vector3(-dirr.x * (h1 - h0) / 0.3, 1.0, -dirr.y * (h1 - h0) / 0.3).normalized()
			var cor := Color(0.075, 0.05, 0.03, O.CASCA).lerp(Color(0.11, 0.07, 0.04, O.CASCA), 0.5 + 0.5 * sin(th * 17.0 + float(i) * 2.3))
			m.vert(p, nn, cor, Vector2(rho * 1.3, th * rho), 0.55 + 0.45 * smoothstep(0.0, 0.5, hh), 0.0)
	for j in na:
		for i in nr:
			var a := ini + j * (nr + 1) + i
			var b := a + nr + 1
			m.quad(a, a + 1, b + 1, b)
