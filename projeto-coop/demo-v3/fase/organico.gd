extends RefCounted
# v4 (cenário orgânico): GEOMETRIA PROCEDURAL do que não é pedra talhada: galhos e raízes (tubos curvos com casca),
# ossos, crânios, chifres, cepo e machado, caixotes, barris, vime trançado, cristais e estalagmites. Sem Blender:
# tudo sai de PackedArrays (bem mais rápido que SurfaceTool no wasm) com as convenções do material 'organico':
#   COLOR.rgb = cor de base (linear); COLOR.a = matéria (CASCA, MADEIRA, METAL ou TINTA, constantes abaixo)
#   UV   = metros (u em volta, v ao longo do veio); topos cortados levam UV.y > 40 (anéis no shader)
#   UV2  = (oclusão: 1 = aberto, aresta: 1 = quina viva clara)
# As estalagmites usam as convenções do shader 'rocha' (UV.x = aresta, UV.y = 1 - altura, UV2 = (oclusão, 1 - curv.)).
# A oclusão de contato (o pé escuro onde a peça toca o chão) sai do gerador: passe 'chao' (Callable(x, z) -> y do
# chão, em coordenadas do mundo) e monte a malha já em coordenadas do mundo.
const CASCA := 1.0
const MADEIRA := 0.72
const METAL := 0.47
const TINTA := 0.15

static var _sh_org: Shader
static var _sh_cristal: Shader

class Malha:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var I := PackedInt32Array()
	var chao := Callable()          # (x, z) -> altura do chão (mundo); vazio = sem oclusão de contato
	var contato := 0.35             # m acima do chão em que a oclusão de contato some
	var xf := Transform3D.IDENTITY  # transformação aplicada em cada vértice (montar peças no lugar)

	func vert(p: Vector3, n: Vector3, c: Color, uv: Vector2, ao := 1.0, ar := 0.0) -> int:
		var q := xf * p
		var nn := (xf.basis * n).normalized()
		if chao.is_valid():
			var hh: float = q.y - float(chao.call(q.x, q.z))
			ao *= lerpf(0.4, 1.0, smoothstep(-0.05, contato, hh))
		V.append(q); N.append(nn); C.append(c); U.append(uv); U2.append(Vector2(ao, ar))
		return V.size() - 1

	# triângulo com a frente para o lado das normais (o Godot desenha a frente no sentido horário)
	func tri(a: int, b: int, c: int) -> void:
		var fn := (V[b] - V[a]).cross(V[c] - V[a])
		if fn.dot(N[a] + N[b] + N[c]) > 0.0:
			I.append(a); I.append(c); I.append(b)
		else:
			I.append(a); I.append(b); I.append(c)

	func quad(a: int, b: int, c: int, d: int) -> void:
		tri(a, b, c); tri(a, c, d)

	func vazia() -> bool:
		return V.is_empty()

	func gerar(mat: Material = null, m: ArrayMesh = null) -> ArrayMesh:
		if m == null:
			m = ArrayMesh.new()
		if V.is_empty():
			return m
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_COLOR] = C
		arr[Mesh.ARRAY_TEX_UV] = U
		arr[Mesh.ARRAY_TEX_UV2] = U2
		arr[Mesh.ARRAY_INDEX] = I
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if mat:
			m.surface_set_material(m.get_surface_count() - 1, mat)
		return m

	# ------------------------------------------------------------------ tubo (galho, raiz, costela, chifre, corda)
	# pts/raios ao longo da linha; o referencial é transportado em paralelo (sem torção). UV em metros: u em volta
	# (pelo raio local: a casca afina com o galho), v ao longo. 'ponta' fecha num bico; 'base' tampa o começo.
	# ruido: caroços da casca (fração do raio). cor_b: cor na ponta (degradê ao longo).
	func tubo(pts: PackedVector3Array, raios: PackedFloat32Array, lados: int, cor: Color, cor_b = null, ponta := true, base := false, ruido := 0.0, semente := 0.0, ao := 1.0) -> void:
		var n := pts.size()
		if n < 2:
			return
		var cb: Color = cor if cor_b == null else cor_b
		var t0 := (pts[1] - pts[0]).normalized()
		var ref := Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT
		var nrm := (ref - t0 * ref.dot(t0)).normalized()
		var vacc := 0.0
		var anel0 := -1
		for i in n:
			var tg: Vector3
			if i == 0:
				tg = t0
			elif i == n - 1:
				tg = (pts[i] - pts[i - 1]).normalized()
			else:
				tg = (pts[i + 1] - pts[i - 1]).normalized()
			nrm = (nrm - tg * nrm.dot(tg)).normalized()
			var bn := tg.cross(nrm)
			if i > 0:
				vacc += pts[i].distance_to(pts[i - 1])
			var r := raios[i]
			var dr := 0.0
			if i < n - 1:
				dr = (raios[i + 1] - r) / maxf(pts[i + 1].distance_to(pts[i]), 1e-4)
			var c := cor.lerp(cb, float(i) / float(n - 1))
			var ini := V.size()
			for j in lados + 1:
				var a := TAU * float(j % lados) / float(lados)
				var d := nrm * cos(a) + bn * sin(a)
				var rr := r
				if ruido > 0.0:
					rr *= 1.0 + ruido * (sin(a * 3.0 + vacc * 9.0 + semente) * 0.6 + sin(a * 5.0 - vacc * 17.0 + semente * 2.3) * 0.4)
				var nn := (d - tg * dr).normalized()
				vert(pts[i] + d * rr, nn, c, Vector2(float(j) / float(lados) * TAU * maxf(r, 0.02), vacc), ao)
			if anel0 >= 0:
				for j in lados:
					quad(anel0 + j, anel0 + j + 1, ini + j + 1, ini + j)
			anel0 = ini
		if ponta:
			var tg := (pts[n - 1] - pts[n - 2]).normalized()
			var p := pts[n - 1] + tg * raios[n - 1] * 1.6
			var vi := vert(p, tg, cb, Vector2(0.5, vacc + raios[n - 1] * 1.6), ao)
			for j in lados:
				tri(anel0 + j, anel0 + j + 1, vi)
		if base:
			var tg := (pts[1] - pts[0]).normalized()
			# tampa com anéis (corte de serra/quebra): UV.y > 40 marca o topo para o shader
			var vc := vert(pts[0], -tg, cor, Vector2(50, 50), ao, 0.4)
			var ini := V.size()
			var nrm0 := (ref - t0 * ref.dot(t0)).normalized()
			var bn0 := t0.cross(nrm0)
			for j in lados + 1:
				var a := TAU * float(j % lados) / float(lados)
				var d := nrm0 * cos(a) + bn0 * sin(a)
				vert(pts[0] + d * raios[0], -tg, cor, Vector2(50, 50) + Vector2(cos(a), sin(a)) * raios[0], ao, 0.8)
			for j in lados:
				tri(vc, ini + j, ini + j + 1)

	# ------------------------------------------------------------------ torno (cepo, barril, urna, cesto, crânio)
	# perfil: [Vector2(raio, y)] de baixo para cima. cor_fn (opcional): Callable(i_anel, j_lado, p) -> Color.
	# raio_fn (opcional): Callable(i_anel, j_lado, a) -> fator do raio (aduelas, vime). tampa: fecha em cima com anéis.
	func torno(perfil: Array, lados: int, cor: Color, cor_fn := Callable(), raio_fn := Callable(), tampa := false, fundo := false, ao := 1.0, uv_k := 1.0) -> void:
		var n := perfil.size()
		var ini0 := V.size()
		var vacc := 0.0
		for i in n:
			var pr: Vector2 = perfil[i]
			if i > 0:
				vacc += pr.distance_to(perfil[i - 1])
			# inclinação do perfil para a normal
			var a0: Vector2 = perfil[maxi(i - 1, 0)]
			var a1: Vector2 = perfil[mini(i + 1, n - 1)]
			var dp := (a1 - a0)
			var nr := Vector2(dp.y, -dp.x).normalized()         # (radial, y)
			if nr.x < 0.0:
				nr = -nr
			for j in lados + 1:
				var a := TAU * float(j % lados) / float(lados)
				var f := 1.0
				if raio_fn.is_valid():
					f = float(raio_fn.call(i, j % lados, a))
				var d := Vector3(cos(a), 0.0, sin(a))
				var p := d * pr.x * f + Vector3(0, pr.y, 0)
				var c := cor
				if cor_fn.is_valid():
					c = cor_fn.call(i, j % lados, p)
				vert(p, (d * nr.x + Vector3(0, nr.y, 0)).normalized(), c, Vector2(float(j) / float(lados) * TAU * pr.x * uv_k, vacc * uv_k), ao)
		for i in n - 1:
			for j in lados:
				var a := ini0 + i * (lados + 1) + j
				var b := a + lados + 1
				quad(a, a + 1, b + 1, b)
		if tampa:
			var pr: Vector2 = perfil[n - 1]
			var cc: Color = cor if not cor_fn.is_valid() else cor_fn.call(n - 1, 0, Vector3(0, pr.y, 0))
			var vc := vert(Vector3(0, pr.y, 0), Vector3.UP, cc, Vector2(50, 50), ao, 0.0)
			var ini := V.size()
			for j in lados + 1:
				var a := TAU * float(j % lados) / float(lados)
				var p := Vector3(cos(a) * pr.x, pr.y, sin(a) * pr.x)
				vert(p, Vector3.UP, cc, Vector2(50 + cos(a) * pr.x, 50 + sin(a) * pr.x), ao, 0.9)
			for j in lados:
				tri(vc, ini + j, ini + j + 1)
		if fundo:
			var pr: Vector2 = perfil[0]
			var vc := vert(Vector3(0, pr.y, 0), Vector3.DOWN, cor, Vector2(50, 50), ao * 0.5, 0.0)
			var ini := V.size()
			for j in lados + 1:
				var a := TAU * float(j % lados) / float(lados)
				vert(Vector3(cos(a) * pr.x, pr.y, sin(a) * pr.x), Vector3.DOWN, cor, Vector2(50, 50), ao * 0.5, 0.0)
			for j in lados:
				tri(vc, ini + j, ini + j + 1)

	# ------------------------------------------------------------------ esfera deformada (crânio, saco, brasas)
	# def_fn: Callable(d: Vector3 unitário) -> [deslocamento radial (fator), Color]
	func esfera(c: Vector3, r: Vector3, aneis: int, lados: int, cor: Color, def_fn := Callable(), ao := 1.0) -> void:
		var ini := V.size()
		for i in aneis + 1:
			var th := PI * float(i) / float(aneis)
			for j in lados + 1:
				var a := TAU * float(j % lados) / float(lados)
				var d := Vector3(sin(th) * cos(a), cos(th), sin(th) * sin(a))
				var f := 1.0
				var cc := cor
				if def_fn.is_valid():
					var rr: Array = def_fn.call(d)
					f = float(rr[0]); cc = rr[1]
				var p := c + d * r * f
				vert(p, (d / r).normalized(), cc, Vector2(float(j) / float(lados), float(i) / float(aneis)), ao, smoothstep(0.6, 1.0, d.y) * 0.4)
		for i in aneis:
			for j in lados:
				var a := ini + i * (lados + 1) + j
				var b := a + lados + 1
				quad(a, a + 1, b + 1, b)

	# ------------------------------------------------------------------ caixa (tábua, caixote, lâmina, placa)
	# caixa centrada em 'c' com eixos da base 'b' (meia-medida em cada eixo); faces chapadas e quinas claras
	func caixa(c: Vector3, b: Basis, cor: Color, ao := 1.0, ar := 0.35, cor_topo = null) -> void:
		var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
			[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
			[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
		for f in faces:
			var nl: Vector3 = f[0]; var u: Vector3 = f[1]; var v: Vector3 = f[2]
			var n := (b * nl).normalized()
			var cc := cor
			if cor_topo != null and n.y > 0.7:
				cc = cor_topo
			var q := []
			for s in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := c + b * (nl + u * float(s[0]) + v * float(s[1]))
				var ext := Vector2((b * (u * float(s[0]))).length(), (b * (v * float(s[1]))).length())
				q.append(vert(p, n, cc, Vector2(ext.x * float(s[0]), ext.y * float(s[1])) + Vector2(0.3, 0.3), ao if n.y > -0.5 else ao * 0.5, ar))
			quad(q[0], q[1], q[2], q[3])

# ================================================================== curvas
static func bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return a * u * u * u + b * 3.0 * u * u * t + c * 3.0 * u * t * t + d * t * t * t

static func amostrar_bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: int) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in n:
		r.append(bezier(a, b, c, d, float(i) / float(n - 1)))
	return r

static func raios_afinando(n: int, r0: float, r1: float, pot := 1.0) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	for i in n:
		r.append(lerpf(r0, r1, pow(float(i) / float(n - 1), pot)))
	return r

# ================================================================== materiais
# material das peças orgânicas (1 chamada por malha): casca e madeira com textura, metal e tinta pintados
static func mat_organico(extra := {}) -> ShaderMaterial:
	if _sh_org == null:
		_sh_org = load("res://shaders/organico.gdshader")
	var P = load("res://fase/pecas.gd")
	var m := ShaderMaterial.new()
	m.shader = _sh_org
	m.set_shader_parameter("tex_casca", P.tex_cen("casca"))
	m.set_shader_parameter("tex_casca_n", P.tex_cen("casca_n"))
	m.set_shader_parameter("tex_madeira", P.tex_cen("madeira"))
	m.set_shader_parameter("tex_madeira_n", P.tex_cen("madeira_n"))
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	return m

static func mat_cristal(cor: Color, extra := {}) -> ShaderMaterial:
	if _sh_cristal == null:
		_sh_cristal = load("res://shaders/cristal.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _sh_cristal
	m.set_shader_parameter("cor", cor)
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	return m

# ================================================================== peças prontas
# osso longo (fêmur): haste levemente curva, mais grossa nas pontas, com dois côndilos em cada ponta
static func osso_longo(m: Malha, a: Vector3, b: Vector3, r: float, cor: Color, lados := 6) -> void:
	var dirv := (b - a)
	var L := dirv.length()
	var t := dirv / L
	var lado := t.cross(Vector3.UP)
	if lado.length() < 0.1:
		lado = Vector3.RIGHT
	lado = lado.normalized()
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	for i in 7:
		var u := float(i) / 6.0
		pts.append(a.lerp(b, u) + Vector3.UP * sin(u * PI) * L * 0.04)
		rs.append(r * (1.0 + 0.55 * pow(absf(u - 0.5) * 2.0, 3.0)))
	m.tubo(pts, rs, lados, cor, cor, false, false)
	for e in [[a, -t], [b, t]]:
		var c: Vector3 = e[0]
		var tt: Vector3 = e[1]
		for s in [-1.0, 1.0]:
			m.esfera(c + lado * s * r * 0.75 + tt * r * 0.3, Vector3.ONE * r * 1.25, 3, 5, cor)

# costela: arco fino que sai do chão e volta (meio enterrada)
static func costela(m: Malha, base: Vector3, dirv: Vector3, L: float, alt: float, r: float, cor: Color) -> void:
	var pts := PackedVector3Array()
	var rs := PackedFloat32Array()
	for i in 7:
		var u := float(i) / 6.0
		pts.append(base + dirv * L * u + Vector3.UP * (sin(u * PI * 0.92) * alt - 0.05))
		rs.append(r * (1.0 - 0.45 * u))
	m.tubo(pts, rs, 5, cor, cor * Color(0.85, 0.82, 0.78, 1.0), true, false)

# crânio chibi: esfera achatada com o rosto em +z, órbitas fundas e escuras, nariz e a fileira de dentes
static func cranio(m: Malha, c: Vector3, r: float, yaw: float, cor: Color, inclina := 0.0, aneis := 9, lados := 12, alongar := 1.12) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, inclina)
	var olho := Color(0.03, 0.02, 0.015, TINTA)
	var xf0 := m.xf
	m.xf = xf0 * Transform3D(b, c)
	var def := func(d: Vector3) -> Array:
		var f := 1.0
		var cc := cor
		# órbitas
		for s in [-1.0, 1.0]:
			var o := Vector3(0.38 * s, 0.12, 0.88).normalized()
			var k := smoothstep(0.93, 0.985, d.dot(o))
			f -= k * 0.22
			cc = cc.lerp(olho, smoothstep(0.92, 0.97, d.dot(o)))
		# nariz
		var nz := Vector3(0.0, -0.22, 0.97).normalized()
		var kn := smoothstep(0.975, 0.995, d.dot(nz))
		f -= kn * 0.12
		cc = cc.lerp(olho, kn)
		# maxilar: a parte de baixo da frente se projeta e mostra os dentes
		if d.z > 0.3 and d.y < -0.25 and d.y > -0.62:
			f += 0.08
			var den := 0.5 + 0.5 * sin(atan2(d.x, d.z) * 26.0)
			if d.y > -0.42:
				cc = cc.lerp(Color(cor.r * 1.1, cor.g * 1.08, cor.b * 1.0, TINTA), den * 0.6)
			else:
				cc = cc.lerp(olho, 0.25)
		# nuca mais baixa, fundo achatado
		if d.y < -0.7:
			f *= 0.85
		return [f, cc]
	m.esfera(Vector3.ZERO, Vector3(r, r * 0.9, r * alongar), aneis, lados, cor, def)
	m.xf = xf0

# chifre curvo: tubo que afina, em arco para fora e para cima
static func chifre(m: Malha, base: Vector3, dirv: Vector3, L: float, r: float, cor: Color, curva := Vector3.UP) -> void:
	var a := base
	var d := base + dirv * L * 0.55 + curva * L * 0.75
	var b := base + dirv * L * 0.45
	var c := base + dirv * L * 0.8 + curva * L * 0.35
	m.tubo(amostrar_bezier(a, b, c, d, 7), raios_afinando(7, r, r * 0.12, 0.8), 6, cor, Color(0.12, 0.1, 0.08, TINTA), true, false)
