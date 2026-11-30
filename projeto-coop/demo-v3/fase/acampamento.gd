extends RefCounted
# v4: o POUSO ganha vida (a primeira tela do jogo): o acampamento da guilda ao pé da corda — fogueira com pedras,
# lenha e brasas (luz quente pintada), sacos de dormir, caixotes e barris de mantimento, rolo de corda, a placa da
# guilda com as setas para a Mata e a Trilha — e o CESTO DE VIME da subida (no lugar da gaiola de arame).
# Tudo numa malha 'organico' (1 chamada, pedras da fogueira incluídas), mais a chama (1) e as brasas (1). Nada no
# caminho da descida (os heróis pousam em ponto_inicio) nem no raio do guincho de mão.
const O = preload("res://fase/organico.gd")
const D = preload("res://fase/dados.gd")

# posições (no plano do chão) — fora das trilhas e do pouso da corda
const FOGO := Vector2(-2.6, 2.3)
const CAIXOTES := Vector2(3.3, 1.0)
const PLACA := Vector2(-4.3, -0.2)
const ROLO := Vector2(-1.9, -4.7)
const SACOS_DORMIR := [[Vector2(-3.9, 3.4), 0.5], [Vector2(-1.2, 3.7), -0.35]]

# lugares que a grama e o espalho não devem ocupar: [centro, raio]
static func ocupado() -> Array:
	return [[FOGO, 1.3], [CAIXOTES, 1.5], [PLACA, 0.5], [ROLO, 0.6], [SACOS_DORMIR[0][0], 1.0], [SACOS_DORMIR[1][0], 1.0]]

# monta o acampamento; devolve {"obstaculos": {...}, "luz": Vector3 (poça pintada), "halo": Vector3, "chama": ShaderMaterial}
static func construir(pai: Node3D, ter, pc: bool) -> Dictionary:
	var rr := RandomNumberGenerator.new(); rr.seed = 1701
	var m := O.Malha.new()
	m.chao = func(x: float, z: float) -> float: return ter.h(Vector2(x, z))
	m.contato = 0.25
	var y_de := func(q: Vector2) -> float: return float(ter.h(q))
	# ---- fogueira: lenha cruzada com as pontas queimadas e cinza no meio
	var yf: float = y_de.call(FOGO)
	var cinza := Color(0.09, 0.085, 0.08, O.TINTA)
	m.xf = Transform3D(Basis.IDENTITY, Vector3(FOGO.x, yf + 0.015, FOGO.y))
	_disco(m, Vector3.ZERO, 0.5, cinza, rr)
	m.xf = Transform3D.IDENTITY
	for k in 4:
		var a := TAU * float(k) / 4.0 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var fora := Vector3(FOGO.x, yf, FOGO.y) + d * 0.55 + Vector3(0, 0.06, 0)
		var dentro := Vector3(FOGO.x, yf, FOGO.y) + d * 0.06 + Vector3(0, 0.22, 0)
		var lenha := Color(0.16, 0.1, 0.055, O.CASCA)
		m.tubo(PackedVector3Array([fora, fora.lerp(dentro, 0.5) + Vector3(0, 0.02, 0), dentro]), PackedFloat32Array([0.055, 0.05, 0.04]), 6, lenha, Color(0.02, 0.015, 0.012, O.TINTA), true, true, 0.1, float(k))
	# ---- pedras da fogueira: anel de pedras escuras, chatas e encaroçadas, com fuligem do lado do fogo
	for k in 9:
		var a := TAU * float(k) / 9.0 + rr.randf_range(-0.12, 0.12)
		var q := FOGO + Vector2(cos(a), sin(a)) * rr.randf_range(0.58, 0.66)
		var cp := Vector3(q.x, float(y_de.call(q)) + 0.03, q.y)
		var fuligem := Vector3(-cos(a), 0, -sin(a))
		var ton := rr.randf_range(0.8, 1.15)
		var pedra := func(d: Vector3) -> Array:
			var f := 1.0 + 0.12 * sin(d.x * 7.0 + float(k)) * sin(d.z * 6.0 + float(k) * 2.0) - 0.15 * maxf(-d.y, 0.0)
			var c := Color(0.075 * ton, 0.072 * ton, 0.07 * ton, O.TINTA).lerp(Color(0.025, 0.02, 0.018, O.TINTA), smoothstep(0.2, 0.8, d.dot(fuligem)) * 0.8)
			return [f, c]
		m.esfera(cp, Vector3(0.16, 0.1, 0.12) * rr.randf_range(0.85, 1.15), 5, 8, Color(0.07, 0.07, 0.07, O.TINTA), pedra)
	# ---- sacos de dormir: um aberto (colchonete, cobertor dobrado com o forro à mostra e o travesseiro) e um
	# enrolado e amarrado, com a mochila de cabeceira
	var cobertor := [Color(0.2, 0.085, 0.06, O.TINTA), Color(0.07, 0.085, 0.11, O.TINTA)]
	var forro := Color(0.3, 0.26, 0.19, O.TINTA)
	for i in SACOS_DORMIR.size():
		var q: Vector2 = SACOS_DORMIR[i][0]
		var yaw: float = SACOS_DORMIR[i][1]
		var y0: float = y_de.call(q)
		var cor: Color = cobertor[i % 2]
		m.xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(q.x, y0, q.y))
		if i == 0:
			# colchonete (couro escuro) por baixo, rente ao chão
			m.caixa(Vector3(0, 0.02, 0), Basis.from_scale(Vector3(0.52, 0.02, 0.23)), Color(0.09, 0.065, 0.045, O.TINTA), 0.8, 0.15)
			# o cobertor cobre os pés e dois terços do corpo; a ponta de cima dobrada mostra o forro claro
			m.caixa(Vector3(-0.12, 0.055, 0), Basis.from_scale(Vector3(0.38, 0.022, 0.24)), cor, 1.0, 0.25)
			m.tubo(PackedVector3Array([Vector3(0.26, 0.06, -0.24), Vector3(0.27, 0.065, 0.0), Vector3(0.26, 0.06, 0.24)]), PackedFloat32Array([0.035, 0.04, 0.035]), 6, forro, null, false, true)
			m.caixa(Vector3(0.31, 0.04, 0), Basis.from_scale(Vector3(0.05, 0.012, 0.23)), forro, 1.0, 0.2)
			# travesseiro (saco de pano estufado) na cabeceira
			var trav := func(d: Vector3) -> Array:
				return [1.0 / pow(pow(absf(d.x), 3.0) + pow(absf(d.y), 3.0) + pow(absf(d.z), 3.0), 1.0 / 3.0), Color(0.24, 0.22, 0.18, O.TINTA)]
			m.esfera(Vector3(0.44, 0.07, 0), Vector3(0.09, 0.055, 0.17), 5, 10, Color(0.24, 0.22, 0.18, O.TINTA), trav)
		else:
			# enrolado: rolo com a espiral nas pontas e duas tiras de couro; a mochila encostada
			var e0 := Vector3(0, 0.12, -0.3)
			var e1 := Vector3(0, 0.12, 0.3)
			m.tubo(PackedVector3Array([e0, e0.lerp(e1, 0.5), e1]), PackedFloat32Array([0.12, 0.125, 0.12]), 10, cor, null, false, true)
			m.tubo(PackedVector3Array([e1, e1 - Vector3(0, 0, 0.001)]), PackedFloat32Array([0.12, 0.12]), 10, cor, null, false, true)
			for z in [-0.16, 0.16]:
				var pts := PackedVector3Array()
				var rs := PackedFloat32Array()
				for k in 11:
					var a := TAU * float(k) / 10.0
					pts.append(Vector3(cos(a) * 0.13, 0.12 + sin(a) * 0.13, z))
					rs.append(0.014)
				m.tubo(pts, rs, 4, Color(0.18, 0.11, 0.06, O.TINTA), null, false, false)
			m.esfera(Vector3(0.3, 0.17, 0.05), Vector3(0.15, 0.17, 0.12), 6, 10, Color(0.17, 0.12, 0.075, O.TINTA))
			m.esfera(Vector3(0.3, 0.34, 0.05), Vector3(0.12, 0.05, 0.1), 4, 8, Color(0.2, 0.14, 0.085, O.TINTA))
		m.xf = Transform3D.IDENTITY
	# ---- caixotes e barris de mantimento
	var yc: float = y_de.call(CAIXOTES)
	_caixote(m, Vector3(CAIXOTES.x - 0.25, yc, CAIXOTES.y + 0.2), 0.25, 0.4, rr)
	_caixote(m, Vector3(CAIXOTES.x + 0.32, yc, CAIXOTES.y - 0.16), -0.15, 0.36, rr)
	_caixote(m, Vector3(CAIXOTES.x - 0.12, yc + 0.4, CAIXOTES.y + 0.12), 0.6, 0.32, rr)
	_barril(m, Vector3(CAIXOTES.x + 0.62, y_de.call(CAIXOTES + Vector2(0.62, 0.5)), CAIXOTES.y + 0.5), rr, pc)
	_barril(m, Vector3(CAIXOTES.x - 0.85, y_de.call(CAIXOTES + Vector2(-0.85, -0.35)), CAIXOTES.y - 0.35), rr, pc)
	# ---- rolo de corda (espiral de tubo) perto da estaca
	var yr: float = y_de.call(ROLO)
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	for i in 46:
		var u := float(i) / 45.0
		var a := u * TAU * 3.6
		var raio := 0.34 - 0.1 * floorf(u * 3.6) / 3.6
		pts.append(Vector3(ROLO.x + cos(a) * raio, yr + 0.04 + u * 0.14, ROLO.y + sin(a) * raio))
		rs.append(0.035)
	m.tubo(pts, rs, 5, Color(0.42, 0.33, 0.2, O.TINTA), Color(0.36, 0.28, 0.17, O.TINTA), false, false)
	# ---- a placa da guilda: poste com duas tábuas em seta (Mata a noroeste, Trilha a leste)
	var yp: float = y_de.call(PLACA)
	var madeira := Color(0.3, 0.2, 0.11, O.MADEIRA)
	m.tubo(PackedVector3Array([Vector3(PLACA.x, yp - 0.2, PLACA.y), Vector3(PLACA.x, yp + 1.5, PLACA.y)]), PackedFloat32Array([0.05, 0.045]), 6, madeira, null, false, false)
	var alvo_mata: Vector2 = D.CAMINHOS[0]["pts"][2]
	var alvo_trilha: Vector2 = D.CAMINHOS[4]["pts"][-1]
	_seta(m, Vector3(PLACA.x, yp + 1.28, PLACA.y), alvo_mata - PLACA, Color(0.36, 0.25, 0.13, O.MADEIRA), Color(0.2, 0.62, 0.6, O.TINTA))
	_seta(m, Vector3(PLACA.x, yp + 1.0, PLACA.y), alvo_trilha - PLACA, Color(0.32, 0.22, 0.12, O.MADEIRA), Color(0.75, 0.62, 0.38, O.TINTA))
	var mat := O.mat_organico({"esc_casca": Vector2(1.6, 0.6), "tom": 0.62})
	var mesh := m.gerar(mat)
	var mi := MeshInstance3D.new()
	mi.name = "acampamento"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pc else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	# ---- brasas (emissivo) e a chama desenhada
	var mb := O.Malha.new()
	for k in 9:
		var a := rr.randf() * TAU
		var r := rr.randf_range(0.0, 0.3)
		var cb := Color(1.0, 0.42, 0.1).lerp(Color(1.0, 0.75, 0.3), rr.randf())
		mb.esfera(Vector3(FOGO.x + cos(a) * r, yf + 0.05, FOGO.y + sin(a) * r), Vector3(0.07, 0.04, 0.06) * rr.randf_range(0.8, 1.3), 3, 5, cb)
	var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/emis.gdshader")
	bm.set_shader_parameter("energia", 1.3)
	var bmi := MeshInstance3D.new(); bmi.mesh = mb.gerar(bm); bmi.name = "brasas"
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(bmi)
	var ch := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(1.0, 1.0)
	ch.mesh = q
	var cm := ShaderMaterial.new(); cm.shader = load("res://fx/fx_chama.gdshader")
	cm.set_shader_parameter("semente", 0.37)
	ch.material_override = cm
	ch.position = Vector3(FOGO.x, yf + 0.08, FOGO.y)
	ch.scale = Vector3.ONE * 0.75
	ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ch.name = "chama"
	pai.add_child(ch)
	# a poça de luz pintada fica contida: o ponto da luz sobe 1,45 m (a poça do chão encolhe para ~1,3 m de raio e
	# só o degrau fraco); o halo fica sobre as chamas
	var luz := Vector3(FOGO.x, yf + 1.45, FOGO.y)
	var obs := {"fogueira": [FOGO, 0.65], "caixotes": [CAIXOTES, 0.65], "barril_a": [CAIXOTES + Vector2(0.62, 0.5), 0.28],
		"barril_b": [CAIXOTES + Vector2(-0.85, -0.35), 0.28], "placa_guilda": [PLACA, 0.22]}
	return {"obstaculos": obs, "luz": luz, "halo": Vector3(FOGO.x, yf + 0.42, FOGO.y), "chama": cm}

# ------------------------------------------------------------------ peças
static func _disco(m, c: Vector3, r: float, cor: Color, rr: RandomNumberGenerator) -> void:
	var vc: int = m.vert(c, Vector3.UP, cor, Vector2.ZERO, 0.6, 0.0)
	var ini: int = m.V.size()
	var n := 10
	for j in n + 1:
		var a := TAU * float(j % n) / float(n)
		var k := 1.0 + 0.15 * sin(a * 3.0 + 1.0)
		m.vert(c + Vector3(cos(a) * r * k, -0.01, sin(a) * r * k), Vector3.UP, cor * Color(1.3, 1.3, 1.3, 1.0), Vector2.ZERO, 0.9, 0.0)
	for j in n:
		m.tri(vc, ini + j, ini + j + 1)

# caixote: miolo escuro + tábuas que saltam um pouco em cada face + travessas nas quinas
static func _caixote(m, base: Vector3, yaw: float, lado: float, rr: RandomNumberGenerator) -> void:
	var h := lado * 0.5
	var b := Basis(Vector3.UP, yaw)
	var c := base + Vector3(0, h, 0)
	m.caixa(c, b * Basis.from_scale(Vector3(h * 0.96, h * 0.96, h * 0.96)), Color(0.08, 0.05, 0.03, O.MADEIRA), 0.5, 0.0)
	var tons := [Color(0.34, 0.22, 0.12, O.MADEIRA), Color(0.29, 0.19, 0.1, O.MADEIRA), Color(0.38, 0.25, 0.13, O.MADEIRA)]
	# 4 lados com 3 tábuas deitadas cada
	for f in 4:
		var bf := b * Basis(Vector3.UP, PI * 0.5 * f)
		for t in 3:
			var y := -h + h * (1.0 / 3.0) * (2.0 * t + 1.0)
			m.caixa(c + bf * Vector3(0, y, h * 0.97), bf * Basis.from_scale(Vector3(h * 0.92, h / 3.0 * 0.82, 0.018)), tons[(t + f) % 3], 1.0, 0.35)
		# travessa vertical na quina
		m.caixa(c + bf * Vector3(h * 0.96, 0, h * 0.96), bf * Basis.from_scale(Vector3(0.035, h * 1.02, 0.035)), Color(0.22, 0.14, 0.08, O.MADEIRA), 1.0, 0.6)
	# tampa com 3 tábuas
	for t in 3:
		var x := -h + h * (1.0 / 3.0) * (2.0 * t + 1.0)
		m.caixa(c + b * Vector3(x, h * 0.98, 0), b * Basis.from_scale(Vector3(h / 3.0 * 0.85, 0.02, h * 0.95)), tons[(t + 1) % 3], 1.0, 0.4)

# barril: aduelas (raio e tom alternados), barriga, dois aros de metal e a tampa com anéis
static func _barril(m, base: Vector3, rr: RandomNumberGenerator, pc: bool) -> void:
	var lados := 14 if pc else 12
	var perfil := []
	for i in 7:
		var u := float(i) / 6.0
		perfil.append(Vector2(0.18 + 0.035 * sin(u * PI), u * 0.56))
	var tons := [Color(0.3, 0.19, 0.1, O.MADEIRA), Color(0.25, 0.16, 0.085, O.MADEIRA)]
	m.xf = Transform3D(Basis(Vector3.UP, rr.randf() * TAU), base)
	m.torno(perfil, lados, tons[0], func(i, j, p): return tons[j % 2], func(i, j, a): return 1.0 + 0.012 * float(j % 2), true, false)
	for yy in [0.11, 0.45]:
		var r := 0.18 + 0.035 * sin(yy / 0.56 * PI) + 0.007
		m.torno([Vector2(r, yy - 0.03), Vector2(r + 0.006, yy), Vector2(r, yy + 0.03)], lados, Color(0.2, 0.21, 0.24, O.METAL), Callable(), Callable(), false, false)
	m.xf = Transform3D.IDENTITY

# seta pintada: tábua com ponta, apontada para 'dirv' (no plano), com a faixa de cor da rota
static func _seta(m, c: Vector3, dirv: Vector2, cor: Color, faixa: Color) -> void:
	var yaw := atan2(-dirv.y, dirv.x)
	var b := Basis(Vector3.UP, yaw)
	m.caixa(c + b * Vector3(0.34, 0, 0), b * Basis.from_scale(Vector3(0.32, 0.1, 0.028)), cor, 1.0, 0.45)
	# ponta da seta (tábua girada 45°) e a faixa pintada da rota nas duas faces
	m.caixa(c + b * Vector3(0.64, 0, 0), b * Basis(Vector3.BACK, PI * 0.25) * Basis.from_scale(Vector3(0.075, 0.075, 0.026)), cor, 1.0, 0.45)
	m.caixa(c + b * Vector3(0.36, 0, 0.0), b * Basis.from_scale(Vector3(0.22, 0.045, 0.034)), faixa, 1.0, 0.2)

# ================================================================== o cesto de vime da subida
# vime trançado (fileiras de fibra que passam por cima e por baixo das varas, em tijolo), aro de corda, fundo de
# tábuas e 4 cordas até a argola em y = 2,25 (onde a corda da subida prende). Coordenadas locais do nó do cesto.
static func cesto(pc: bool) -> ArrayMesh:
	var m := O.Malha.new()
	var lados := 26 if pc else 22
	var fileiras := 12
	var h := 0.9
	var palha := [Color(0.42, 0.3, 0.15, O.TINTA), Color(0.34, 0.235, 0.11, O.TINTA)]
	var r_de := func(y: float) -> float: return lerpf(0.56, 0.63, y / h)
	for i in fileiras:
		var y0 := h * float(i) / float(fileiras)
		var y1 := h * float(i + 1) / float(fileiras)
		var desloc := 0.5 if i % 2 == 1 else 0.0
		for j in lados:
			var a0 := TAU * (float(j) + desloc) / float(lados)
			var a1 := TAU * (float(j) + 1.0 + desloc) / float(lados)
			var am := (a0 + a1) * 0.5
			# a fibra passa por cima da vara (sai para fora) e por baixo (entra): xadrez em tijolo
			var sobre := (j + i) % 2 == 0
			var bump := 0.018 if sobre else -0.004
			var cor: Color = palha[0] if sobre else palha[1]
			cor = cor * Color(1.0 + 0.08 * sin(float(j * 7 + i * 3)), 1.0, 1.0, 1.0)
			var q := []
			for s in [[a0, y0, -1.0], [a1, y0, -1.0], [a1, y1, 1.0], [a0, y1, 1.0]]:
				var a: float = s[0]; var y: float = s[1]
				var r: float = r_de.call(y) + bump * (0.45 + 0.55 * cos((a - am) * float(lados) * 0.5))
				var d := Vector3(cos(a), 0, sin(a))
				# a fibra é redonda: a normal vira para cima na borda de cima da fileira e para baixo na de baixo
				var n := (d + Vector3(0, float(s[2]) * 0.55, 0) + (Vector3(-sin(a), 0, cos(a)) * signf(a - am) * 0.35)).normalized()
				q.append(m.vert(Vector3(cos(a) * r, y, sin(a) * r), n, cor, Vector2(a * r, y), 0.55 + 0.45 * smoothstep(0.0, 0.3, y), 0.25 if sobre else 0.0))
			m.quad(q[0], q[1], q[2], q[3])
	# por dentro: parede escura simples (o vão do cesto)
	var ini := m.V.size()
	for j in lados + 1:
		var a := TAU * float(j % lados) / float(lados)
		var d := Vector3(cos(a), 0, sin(a))
		m.vert(d * 0.55 + Vector3(0, 0.04, 0), -d, Color(0.1, 0.07, 0.035, O.TINTA), Vector2.ZERO, 0.3, 0.0)
		m.vert(d * 0.6 + Vector3(0, h - 0.02, 0), -d, Color(0.16, 0.11, 0.055, O.TINTA), Vector2.ZERO, 0.8, 0.0)
	for j in lados:
		var a := ini + j * 2
		m.quad(a, a + 2, a + 3, a + 1)
	# fundo de tábuas
	for t in 5:
		var x := -0.44 + 0.22 * float(t)
		var meia := sqrt(maxf(0.56 * 0.56 - x * x, 0.04)) * 0.95
		m.caixa(Vector3(x, 0.04, 0), Basis.from_scale(Vector3(0.1, 0.025, meia)), Color(0.24, 0.15, 0.08, O.MADEIRA), 0.6, 0.3)
	# aros de corda (em cima e no pé)
	for e in [[h + 0.01, 0.64, 0.035], [0.03, 0.57, 0.03]]:
		var pts := PackedVector3Array()
		var rs := PackedFloat32Array()
		for k in lados + 1:
			var a := TAU * float(k) / float(lados)
			pts.append(Vector3(cos(a) * float(e[1]), float(e[0]), sin(a) * float(e[1])))
			rs.append(float(e[2]))
		m.tubo(pts, rs, 6, Color(0.46, 0.36, 0.22, O.TINTA), null, false, false)
	# 4 cordas do aro até a argola
	var argola := Vector3(0, 2.25, 0)
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI * 0.25
		var p0 := Vector3(cos(a) * 0.63, h + 0.02, sin(a) * 0.63)
		m.tubo(PackedVector3Array([p0, p0.lerp(argola, 0.5), argola + Vector3(cos(a), 0, sin(a)) * 0.04]), PackedFloat32Array([0.016, 0.015, 0.014]), 4, Color(0.5, 0.4, 0.25, O.TINTA), null, false, false)
	var pts2 := PackedVector3Array()
	var rs2 := PackedFloat32Array()
	for k in 11:
		var a := TAU * float(k) / 10.0
		pts2.append(argola + Vector3(cos(a) * 0.07, 0.04 + sin(a) * 0.07, 0))
		rs2.append(0.014)
	m.tubo(pts2, rs2, 5, Color(0.22, 0.23, 0.26, O.METAL), null, false, false)
	return m.gerar(O.mat_organico())
