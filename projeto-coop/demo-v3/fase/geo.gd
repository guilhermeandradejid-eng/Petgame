extends RefCounted
# GEO (v4, props): malhas procedurais "duras" (pedra talhada, lajes, tambores, elos) com as MESMAS convenções das
# peças do Blender, para o mini.gdshader pintar igual:
#   COLOR = cor de base (linear), UV.x = pincelada (variação fosca 0..1), UV.y = 1 - altura na peça (0 = pé),
#   UV2.x = oclusão (1 = aberto; ~0,45 no pé enterrado = lavagem escura), UV2.y = 1 - curvatura (quina viva ~0,2:
#   aparece a aresta clara; vão > 1).
# Escreve direto em PackedArrays (bem mais rápido que SurfaceTool no wasm do iPhone). Facetas com normal por face
# (pedra chapada); o torno é liso em volta e duro no perfil. Giro do Godot: triângulo de frente = horário visto de
# fora; as funções orientam sozinhas pelo normal pedido.
const LUZ := Vector3(0.35, 1.0, 0.3)          # a mesma chave dos shaders do cenário (de cima, à direita e à frente)

class Malha:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var I := PackedInt32Array()

	func v(p: Vector3, n: Vector3, cor: Color, ao := 1.0, cv := 0.0, hgt := 1.0, pinc := 0.5) -> int:
		V.append(p); N.append(n); C.append(cor)
		U.append(Vector2(pinc, 1.0 - hgt)); U2.append(Vector2(ao, 1.0 - cv))
		return V.size() - 1

	# triângulo virado para 'n' (troca a ordem se precisar)
	func tri(a: int, b: int, c: int, n: Vector3) -> void:
		if (V[c] - V[a]).cross(V[b] - V[a]).dot(n) < 0.0:
			I.append(a); I.append(c); I.append(b)
		else:
			I.append(a); I.append(b); I.append(c)

	func quad(a: int, b: int, c: int, d: int, n: Vector3) -> void:
		tri(a, b, c, n); tri(a, c, d, n)

	# polígono convexo em leque
	func leque(ids: PackedInt32Array, n: Vector3) -> void:
		for k in range(1, ids.size() - 1):
			tri(ids[0], ids[k], ids[k + 1], n)

	func vazia() -> bool:
		return I.is_empty()

	func n_tris() -> int:
		return I.size() / 3

	# copia outra malha para dentro desta (com transformação rígida + escala uniforme)
	func juntar(o: Malha, xf := Transform3D.IDENTITY) -> void:
		var base := V.size()
		var b := xf.basis.orthonormalized()
		for k in o.V.size():
			V.append(xf * o.V[k]); N.append((b * o.N[k]).normalized())
		C.append_array(o.C); U.append_array(o.U); U2.append_array(o.U2)
		for k in o.I:
			I.append(k + base)

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C
		a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_INDEX] = I
		return a

	# põe a malha como superfície nova de 'm' (cria a ArrayMesh se vier nula)
	func commit(m: ArrayMesh = null, mat: Material = null) -> ArrayMesh:
		if m == null:
			m = ArrayMesh.new()
		if I.is_empty():
			return m
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
		if mat != null:
			m.surface_set_material(m.get_surface_count() - 1, mat)
		return m

# ------------------------------------------------------------------ cor pintada
# luz lateral assada na cor (a chave vem da direita e da frente): o mini só tem a zenital, então os lados de uma
# coluna ou de um bloco precisam do degradê na tinta para lerem como volume
static func luz(cor: Color, n: Vector3, k := 0.14) -> Color:
	var h := Vector2(n.x, n.z)
	var lat := 0.0
	if h.length() > 0.05:
		lat = h.normalized().dot(Vector2(LUZ.x, LUZ.z).normalized()) * minf(h.length() * 1.4, 1.0)
	var f := 1.0 + k * lat
	return Color(cor.r * f, cor.g * f, cor.b * f, cor.a)

static func tom(cor: Color, f: float) -> Color:
	return Color(cor.r * f, cor.g * f, cor.b * f, cor.a)

static func mistura(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, t)

# ------------------------------------------------------------------ polígonos 2D (no plano xz local)
static func area2(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		var a := poly[i]; var b := poly[(i + 1) % poly.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5

# anti-horário no plano (x, z) da matemática (o normal de fora de cada aresta fica em (e.y, -e.x))
static func ccw(poly: PackedVector2Array) -> PackedVector2Array:
	if area2(poly) < 0.0:
		var r := PackedVector2Array()
		for i in range(poly.size() - 1, -1, -1):
			r.append(poly[i])
		return r
	return poly

static func fora(a: Vector2, b: Vector2) -> Vector2:
	var e := (b - a).normalized()
	return Vector2(e.y, -e.x)

# encolhe um polígono convexo anti-horário (offset das arestas e interseção das vizinhas)
static func encolher(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var n := poly.size()
	var r := PackedVector2Array()
	r.resize(n)
	for i in n:
		var a := poly[(i - 1 + n) % n]; var b := poly[i]; var c := poly[(i + 1) % n]
		var n1 := fora(a, b); var n2 := fora(b, c)
		var s := n1 + n2
		var den := 1.0 + n1.dot(n2)
		if den < 0.05:
			r[i] = b - n1 * d
		else:
			r[i] = b - s * (d / den)
	return r

# corta os cantos (quinas verticais chanfradas): devolve o polígono e quais arestas são os cortes
static func cortar_cantos(poly: PackedVector2Array, c: float) -> Array:
	var n := poly.size()
	var r := PackedVector2Array()
	var cortes := []
	for i in n:
		var a := poly[(i - 1 + n) % n]; var b := poly[i]; var nx := poly[(i + 1) % n]
		var ca := minf(c, (a - b).length() * 0.3); var cb := minf(c, (nx - b).length() * 0.3)
		r.append(b + (a - b).normalized() * ca)
		cortes.append(r.size() - 1)        # a aresta que sai deste vértice é o corte
		r.append(b + (nx - b).normalized() * cb)
	return [r, cortes]

static func retangulo(sx: float, sz: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-sx, -sz) * 0.5, Vector2(sx, -sz) * 0.5, Vector2(sx, sz) * 0.5, Vector2(-sx, sz) * 0.5])

static func dentro(poly: PackedVector2Array, p: Vector2) -> bool:
	# convexo anti-horário: à esquerda de todas as arestas
	for i in poly.size():
		var a := poly[i]; var b := poly[(i + 1) % poly.size()]
		if (b - a).cross(p - a) < 0.0:
			return false
	return true

# ------------------------------------------------------------------ PRISMA CHANFRADO (lajes, blocos, degraus)
# Polígono convexo no plano xz local, de y0 (pé) a y1 (topo). Topo encolhido pelo chanfro (a faixa inclinada leva a
# curvatura: aresta clara); lados descem até o pé com a oclusão caindo (lavagem escura = rejunte e contato).
# o: ao_pe (0,45), cv_ch (0,8), cv_topo (0), ch_baixo (0: sem fundo), fundo (false), cortes (arestas de quina
#    vertical: curvatura 0,55), pinc (0,5), cor_topo, cor_lado, luz_k (0,14), hgt0/hgt1 (altura pintada no pé/topo)
static func prisma(m: Malha, xf: Transform3D, poly_in: PackedVector2Array, y0: float, y1: float, ch: float, cor: Color, o := {}) -> void:
	var poly := ccw(poly_in)
	var n := poly.size()
	if n < 3:
		return
	var ao_pe: float = o.get("ao_pe", 0.45)
	var cv_ch: float = o.get("cv_ch", 0.8)
	var cv_topo: float = o.get("cv_topo", 0.0)
	var pinc: float = o.get("pinc", 0.5)
	var luz_k: float = o.get("luz_k", 0.14)
	var cortes: Array = o.get("cortes", [])
	var chb: float = o.get("ch_baixo", 0.0)
	var cor_topo: Color = o.get("cor_topo", cor)
	var cor_lado: Color = o.get("cor_lado", cor)
	var h0: float = o.get("hgt0", 0.0); var h1: float = o.get("hgt1", 1.0)
	var ch_ := minf(ch, (y1 - y0) * 0.45)
	var topo := encolher(poly, ch_) if ch_ > 0.0 else poly
	var b := xf.basis
	var bn := b.inverse().transposed()
	var up := (bn * Vector3.UP).normalized()
	# topo (var_topo: cada canto com um tom um pouco diferente: desgaste e sujeira em degradê pela face)
	var ids := PackedInt32Array()
	var ct := luz(cor_topo, up, luz_k)
	var vt: float = o.get("var_topo", 0.0)
	for q in topo:
		var pw := xf * Vector3(q.x, y1, q.y)
		var cq := ct
		if vt > 0.0:
			cq = tom(ct, 1.0 + vt * (fposmod(sin(pw.x * 12.9898 + pw.z * 78.233) * 43758.5453, 1.0) - 0.5) * 2.0)
		if o.has("cor_canto"):
			cq = (o["cor_canto"] as Callable).call(pw, cq)
		ids.append(m.v(pw, up, cq, 1.0, cv_topo, h1, pinc))
	m.leque(ids, up)
	var ys := y1 - ch_
	var yb := y0 + chb
	var hys := lerpf(h0, h1, clampf((ys - y0) / maxf(y1 - y0, 1e-4), 0.0, 1.0))
	var hyb := lerpf(h0, h1, clampf((yb - y0) / maxf(y1 - y0, 1e-4), 0.0, 1.0))
	var bot := encolher(poly, chb) if chb > 0.0 else poly
	for i in n:
		var j := (i + 1) % n
		var f2 := fora(poly[i], poly[j])
		var fo := (bn * Vector3(f2.x, 0.0, f2.y)).normalized()
		var eh_corte := cortes.has(i)
		# faixa do chanfro (inclinada a 45°)
		if ch_ > 0.0:
			var nc := (bn * Vector3(f2.x, 1.0, f2.y)).normalized()
			var cc := luz(cor_topo, nc, luz_k)
			var a1 := m.v(xf * Vector3(topo[i].x, y1, topo[i].y), nc, cc, 1.0, cv_ch, h1, pinc)
			var a2 := m.v(xf * Vector3(topo[j].x, y1, topo[j].y), nc, cc, 1.0, cv_ch, h1, pinc)
			var a3 := m.v(xf * Vector3(poly[j].x, ys, poly[j].y), nc, cc, 1.0, cv_ch, hys, pinc)
			var a4 := m.v(xf * Vector3(poly[i].x, ys, poly[i].y), nc, cc, 1.0, cv_ch, hys, pinc)
			m.quad(a1, a2, a3, a4, nc)
		# lado
		var cl := luz(cor_lado, fo, luz_k)
		var cvl := 0.55 if eh_corte else 0.0
		var s1 := m.v(xf * Vector3(poly[i].x, ys, poly[i].y), fo, cl, 0.92, cvl, hys, pinc)
		var s2 := m.v(xf * Vector3(poly[j].x, ys, poly[j].y), fo, cl, 0.92, cvl, hys, pinc)
		var s3 := m.v(xf * Vector3(poly[j].x, yb, poly[j].y), fo, cl, ao_pe, cvl, hyb, pinc)
		var s4 := m.v(xf * Vector3(poly[i].x, yb, poly[i].y), fo, cl, ao_pe, cvl, hyb, pinc)
		m.quad(s1, s2, s3, s4, fo)
		if chb > 0.0:
			var nb := (bn * Vector3(f2.x, -1.0, f2.y)).normalized()
			var e1 := m.v(xf * Vector3(poly[i].x, yb, poly[i].y), nb, cl, ao_pe, 0.5, h0, pinc)
			var e2 := m.v(xf * Vector3(poly[j].x, yb, poly[j].y), nb, cl, ao_pe, 0.5, h0, pinc)
			var e3 := m.v(xf * Vector3(bot[j].x, y0, bot[j].y), nb, cl, ao_pe, 0.5, h0, pinc)
			var e4 := m.v(xf * Vector3(bot[i].x, y0, bot[i].y), nb, cl, ao_pe, 0.5, h0, pinc)
			m.quad(e1, e2, e3, e4, nb)
	if o.get("fundo", false) or chb > 0.0:
		var dn := -up
		var idb := PackedInt32Array()
		for q in bot:
			idb.append(m.v(xf * Vector3(q.x, y0, q.y), dn, cor_lado, ao_pe, 0.0, h0, pinc))
		m.leque(idb, dn)

# caixa centrada na origem do xf (y de -tam.y/2 a +tam.y/2), quinas verticais cortadas, chanfro em cima e embaixo
static func caixa(m: Malha, xf: Transform3D, tam: Vector3, ch: float, cor: Color, o := {}) -> void:
	var cc := cortar_cantos(retangulo(tam.x, tam.z), ch * 1.1)
	var o2 := o.duplicate()
	o2["cortes"] = cc[1]
	if not o2.has("ch_baixo"):
		o2["ch_baixo"] = ch * 0.7
	if not o2.has("ao_pe"):
		o2["ao_pe"] = 0.7
	prisma(m, xf, cc[0], -tam.y * 0.5, tam.y * 0.5, ch, cor, o2)

# ------------------------------------------------------------------ TORNO (colunas, tambores, velas, urnas)
# perfil: Array de [r, y, ao, cv] do pé ao topo. o: lados, estrias (n de caneluras; alterna r e r*(1-estria_k)),
# estria_k, tampa (fecha o topo), fundo (fecha o pé), luz_k, pinc, a0 (giro inicial),
# gasto (semente: escorridos verticais mais escuros e musgo subindo do pé, pintados na cor), musgo (Color),
# cor_fn (Callable(ang, y, cor) -> cor; mais lento, só para peças pequenas)
# Rápido: senos, cossenos e o desgaste de cada lado vêm prontos; o giro dos triângulos é testado uma vez por faixa.
static func torno(m: Malha, xf: Transform3D, perfil: Array, cor: Color, o := {}) -> void:
	var lados: int = o.get("lados", 16)
	var estrias: int = o.get("estrias", 0)
	var ek: float = o.get("estria_k", 0.07)
	var cfn: Callable = o.get("cor_fn", Callable())
	var luz_k: float = o.get("luz_k", 0.16)
	var pinc: float = o.get("pinc", 0.5)
	var a0: float = o.get("a0", 0.0)
	var gasto: float = o.get("gasto", -1.0)
	var musgo: Color = o.get("musgo", Color(0.07, 0.095, 0.05))
	var ymin: float = perfil[0][1]; var ymax: float = perfil[perfil.size() - 1][1]
	for pp in perfil:
		ymin = minf(ymin, float(pp[1])); ymax = maxf(ymax, float(pp[1]))
	var dyy := maxf(ymax - ymin, 1e-4)
	var bn := xf.basis.inverse().transposed()
	var Lh := Vector2(LUZ.x, LUZ.z).normalized()
	var cs := PackedFloat32Array(); var sn := PackedFloat32Array(); var mr := PackedFloat32Array()
	var es := PackedFloat32Array(); var mg := PackedFloat32Array()
	cs.resize(lados); sn.resize(lados); mr.resize(lados); es.resize(lados); mg.resize(lados)
	for k in lados:
		var a := a0 + TAU * k / lados
		cs[k] = cos(a); sn[k] = sin(a)
		mr[k] = (1.0 - ek) if (estrias > 0 and k % 2 == 1) else 1.0
		if gasto >= 0.0:
			var e := 0.5 + 0.5 * sin(a * 3.0 + gasto * 7.0) * cos(a * 5.0 + gasto * 3.0)
			es[k] = 0.16 * smoothstep(0.55, 0.9, e)
			mg[k] = 0.5 + 0.5 * sin(a * 2.0 + gasto * 11.0)
	for s in perfil.size() - 1:
		var pa: Array = perfil[s]; var pb: Array = perfil[s + 1]
		var dr := float(pb[0]) - float(pa[0]); var dy := float(pb[1]) - float(pa[1])
		var L := sqrt(dr * dr + dy * dy)
		if L < 1e-5:
			continue
		var nr := dy / L; var ny := -dr / L
		var lateral := absf(nr) > 0.5
		var base := m.V.size()
		for e in 2:
			var pp: Array = pa if e == 0 else pb
			var r0 := float(pp[0]); var y := float(pp[1])
			var ao0 := float(pp[2]); var cv0 := float(pp[3])
			var hg := (y - ymin) / dyy
			var fy := smoothstep(3.6, 1.2, y)
			var my := smoothstep(0.75, 0.05, y) * 0.55
			for k in lados:
				var r := r0 * mr[k]
				var nw := (bn * Vector3(cs[k] * nr, ny, sn[k] * nr)).normalized()
				var ao := ao0; var cv := cv0
				if estrias > 0 and lateral:
					if k % 2 == 1:
						ao *= 0.74; cv -= 0.35
					else:
						cv += 0.3
				var c := cor
				if gasto >= 0.0:
					var f := 1.0 - es[k] * fy
					c = Color(c.r * f, c.g * f, c.b * f).lerp(musgo, mg[k] * my)
				elif cfn.is_valid():
					c = cfn.call(a0 + TAU * k / lados, y, cor)
				# luz lateral pintada (o mesmo que luz(), em linha)
				var hl := Vector2(nw.x, nw.z)
				var hlen := hl.length()
				if hlen > 0.05 and luz_k > 0.0:
					var fl := 1.0 + luz_k * (hl / hlen).dot(Lh) * minf(hlen * 1.4, 1.0)
					c = Color(c.r * fl, c.g * fl, c.b * fl)
				m.v(xf * Vector3(cs[k] * r, y, sn[k] * r), nw, c, ao, cv, hg, pinc)
		# giro: testa a primeira face da faixa e repete
		var nq0 := (m.N[base] + m.N[base + 1] + m.N[base + lados] + m.N[base + lados + 1]).normalized()
		var pA0 := m.V[base]; var pA1 := m.V[base + 1]; var pB0 := m.V[base + lados]; var pB1 := m.V[base + lados + 1]
		# soma das duas metades: vale mesmo quando um dos anéis fecha num ponto (r = 0)
		var vt := (pB1 - pA0).cross(pA1 - pA0) + (pB0 - pA0).cross(pB1 - pA0)
		var inv := vt.dot(nq0) < 0.0
		for k in lados:
			var k2 := (k + 1) % lados
			var A0 := base + k; var A1 := base + k2; var B0 := base + lados + k; var B1 := base + lados + k2
			if inv:
				m.I.append_array(PackedInt32Array([A0, B1, A1, A0, B0, B1]))
			else:
				m.I.append_array(PackedInt32Array([A0, A1, B1, A0, B1, B0]))
	for e in 2:
		var chave := "tampa" if e == 1 else "fundo"
		if not o.get(chave, false):
			continue
		var pp: Array = perfil[perfil.size() - 1] if e == 1 else perfil[0]
		var nn := (bn * (Vector3.UP if e == 1 else Vector3.DOWN)).normalized()
		var y := float(pp[1])
		var ids := PackedInt32Array()
		var cc: Color = cor if not cfn.is_valid() else cfn.call(0.0, y, cor)
		ids.append(m.v(xf * Vector3(0, y, 0), nn, cc, float(pp[2]), 0.0, 1.0 if e == 1 else 0.0, pinc))
		var aro := PackedInt32Array()
		for k in lados:
			var r := float(pp[0]) * mr[k]
			aro.append(m.v(xf * Vector3(cs[k] * r, y, sn[k] * r), nn, cc, float(pp[2]), 0.45, 1.0 if e == 1 else 0.0, pinc))
		for k in lados:
			m.tri(ids[0], aro[k], aro[(k + 1) % lados], nn)

# ------------------------------------------------------------------ CONE FACETADO (espinhos de pedra, cristais)
# anéis com ruído (lascado), facetas chapadas (cada face com o seu normal), ponta única. o: torcao, lasca (ruído do
# raio), inclina (Vector2 da ponta), cv_quina
static func cone(m: Malha, xf: Transform3D, r0: float, h: float, lados: int, aneis: int, cor: Color, rng: RandomNumberGenerator, o := {}) -> void:
	var lasca: float = o.get("lasca", 0.18)
	var torcao: float = o.get("torcao", 0.3)
	var incl: Vector2 = o.get("inclina", Vector2.ZERO)
	var luz_k: float = o.get("luz_k", 0.22)
	var pinc := rng.randf()
	var b := xf.basis
	var bn := b.inverse().transposed()
	var pts := []
	for j in aneis:
		var t := float(j) / aneis
		var linha := []
		var rr := r0 * pow(1.0 - t, 0.85)
		for k in lados:
			var a := TAU * k / lados + t * torcao
			var r := rr * (1.0 + rng.randf_range(-lasca, lasca))
			linha.append(Vector3(cos(a) * r + incl.x * t * h, t * h, sin(a) * r + incl.y * t * h))
		pts.append(linha)
	var ponta := Vector3(incl.x * h, h, incl.y * h)
	for j in aneis:
		var A: Array = pts[j]
		for k in lados:
			var k2 := (k + 1) % lados
			var p1: Vector3 = A[k]; var p2: Vector3 = A[k2]
			var p3: Vector3; var p4: Vector3
			var t0 := float(j) / aneis; var t1 := float(j + 1) / aneis
			if j + 1 < aneis:
				p3 = pts[j + 1][k2]; p4 = pts[j + 1][k]
			else:
				p3 = ponta; p4 = ponta
			var c := (p1 + p2 + p3 + p4) * 0.25
			var nl := (p2 - p1).cross(p4 - p1).normalized()
			if nl.dot(Vector3(c.x, 0, c.z)) < 0.0:
				nl = -nl
			var nw := (bn * nl).normalized()
			var cc := luz(cor, nw, luz_k)
			var ao0 := lerpf(0.5, 0.95, t0); var ao1 := lerpf(0.5, 0.95, t1)
			var i1 := m.v(xf * p1, nw, cc, ao0, 0.15, t0, pinc)
			var i2 := m.v(xf * p2, nw, cc, ao0, 0.15, t0, pinc)
			var i3 := m.v(xf * p3, nw, cc, ao1, 0.5 if j + 1 == aneis else 0.15, t1, pinc)
			if j + 1 < aneis:
				var i4 := m.v(xf * p4, nw, cc, ao1, 0.15, t1, pinc)
				m.quad(i1, i2, i3, i4, nw)
			else:
				m.tri(i1, i2, i3, nw)

# ------------------------------------------------------------------ ELOS E CORRENTES
# elo de corrente: toro achatado (8 em volta x 4 no tubo), comprido em y
static func elo(r := 0.05, esp := 0.013, cor := Color(0.16, 0.17, 0.22)) -> Malha:
	var m := Malha.new()
	var na := 8; var nt := 4
	var rx := r * 0.62; var ry := r
	var aneis := []
	for i in na:
		var a := TAU * i / na
		var c := Vector3(cos(a) * rx, sin(a) * ry, 0.0)
		var tg := Vector3(-sin(a) * rx, cos(a) * ry, 0.0).normalized()
		var rad := Vector3(tg.y, -tg.x, 0.0)
		var linha := PackedInt32Array()
		for j in nt:
			var b := TAU * j / nt + PI * 0.25
			var nn := (rad * cos(b) + Vector3(0, 0, 1) * sin(b)).normalized()
			linha.append(m.v(c + nn * esp, nn, luz(cor, nn, 0.2), 0.85 + 0.15 * cos(b), 0.6 * maxf(cos(b), 0.0), 0.5 + 0.5 * sin(a), 0.5))
		aneis.append(linha)
	for i in na:
		var A: PackedInt32Array = aneis[i]; var B: PackedInt32Array = aneis[(i + 1) % na]
		for j in nt:
			var j2 := (j + 1) % nt
			var nq := (m.N[A[j]] + m.N[A[j2]] + m.N[B[j]] + m.N[B[j2]]).normalized()
			m.quad(A[j], A[j2], B[j2], B[j], nq)
	return m

# pontos de uma corrente de 'a' a 'b' com barriga (m): transformações de cada elo, alternando 90° no eixo
static func pontos_corrente(a: Vector3, b: Vector3, barriga: float, passo := 0.085) -> Array:
	var r := []
	var L := a.distance_to(b)
	var n := maxi(int(L / maxf(passo, 0.08)), 2)
	var ant := a
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t) + Vector3(0, -4.0 * barriga * t * (1.0 - t), 0)
		var t2 := minf(t + 1.0 / n, 1.0)
		var q := a.lerp(b, t2) + Vector3(0, -4.0 * barriga * t2 * (1.0 - t2), 0)
		var d := (q - p).normalized() if i < n else (p - ant).normalized()
		ant = p
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var z := x.cross(d)
		var bs := Basis(x, d, z)
		if i % 2 == 1:
			bs = bs * Basis(Vector3.UP, PI * 0.5)
		r.append(Transform3D(bs, p))
	return r
