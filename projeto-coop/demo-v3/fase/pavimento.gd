extends RefCounted
# PAVIMENTO DA RUÍNA DE THESSIMOR (v4, props): a praça de lajes de pedra encaixadas, feita por código (geo.gd).
# Aparelho em fileiras de 0,9 a 1,1 m (junta corrida, girado 0,14 rad como as lajes pintadas do chão), lajes de
# 0,8 a 1,5 m com rejunte de 6 cm; a praça fica inteira no miolo e se desfaz para as bordas: lajes que faltam,
# afundadas, inclinadas, levantadas por raiz, partidas em 2 ou 3 pedaços, e lascas soltas. Tudo numa malha só (1
# chamada). As canaletas de luz das placas (até o cofre) correm em sulcos de pedra entre as lajes.
# A grade de ocupação (10 cm) diz onde há pedra: a grama e o musgo só nascem nas juntas e nos buracos.
const G = preload("res://fase/geo.gd")
const D = preload("res://fase/dados.gd")
const Terreno = preload("res://fase/terreno.gd")

const RC := Vector2(-27.0, -45.5)       # centro da praça
const RAIOS := Vector2(10.5, 7.8)
const GIRO := 0.14
const JUNTA := 0.06
const RES := 0.1
const PEDRA := Color(0.132, 0.128, 0.12)
const MUSGO := Color(0.075, 0.1, 0.055)

var pecas: Array = []           # [{poly (relativo a c), c: Vector2, xf: Transform3D, cor: Color, alto}]
var lascas: Array = []
var canais: Array = []          # polilinhas (Array de Vector3 no chão) das canaletas, uma por placa
var o0 := Vector2()
var nx := 0
var nz := 0
var ocup := PackedByteArray()
var _rng := RandomNumberGenerator.new()
var _rn := FastNoiseLite.new()

func _init() -> void:
	o0 = RC - RAIOS - Vector2(2.5, 2.5)
	nx = int((RAIOS.x * 2.0 + 5.0) / RES) + 1
	nz = int((RAIOS.y * 2.0 + 5.0) / RES) + 1
	ocup.resize(nx * nz)
	ocup.fill(0)
	_rn.seed = 31; _rn.frequency = 0.12

# referencial do aparelho (u ao longo das fileiras, w através)
static func para_mundo(u: float, w: float) -> Vector2:
	return RC + Vector2(u, w).rotated(GIRO)

static func k_praca(p: Vector2) -> float:
	return ((p - RC) / RAIOS).length()

# ------------------------------------------------------------------ ocupação (onde há pedra)
func sobre_laje(p: Vector3) -> bool:
	var i := int((p.x - o0.x) / RES); var j := int((p.z - o0.y) / RES)
	if i < 0 or j < 0 or i >= nx or j >= nz:
		return false
	return ocup[j * nx + i] != 0

# altura extra do piso (as lajes ficam 3-7 cm acima do terreno): média da ocupação em volta, então a altura sobe
# suave da junta para a pedra. fase.altura() soma isto: os pés pisam a laje e as marcas de chão (telegrafias,
# áreas, efeitos) ficam por cima dela em vez de escondidas embaixo
const ELEVA := 0.075
const _ELEVA_AM := [Vector2(0, 0), Vector2(0.18, 0), Vector2(-0.18, 0), Vector2(0, 0.18), Vector2(0, -0.18)]
func elevacao(p: Vector3) -> float:
	var n := 0
	for d in _ELEVA_AM:
		if sobre_laje(Vector3(p.x + d.x, 0.0, p.z + d.y)):
			n += 1
	return ELEVA * float(n) / 5.0

# polígono convexo (mundo, anti-horário) varrido por linha da grade
func marcar_poli(poly: PackedVector2Array) -> void:
	var lo := Vector2(1e9, 1e9); var hi := -lo
	for q in poly:
		lo = lo.min(q); hi = hi.max(q)
	var j0 := maxi(int((lo.y - o0.y) / RES), 0); var j1 := mini(int((hi.y - o0.y) / RES), nz - 1)
	for j in range(j0, j1 + 1):
		var z := o0.y + (j + 0.5) * RES
		var xa := 1e9; var xb := -1e9
		for e in poly.size():
			var a := poly[e]; var b := poly[(e + 1) % poly.size()]
			if (a.y - z) * (b.y - z) <= 0.0 and absf(b.y - a.y) > 1e-6:
				var x := a.x + (z - a.y) / (b.y - a.y) * (b.x - a.x)
				xa = minf(xa, x); xb = maxf(xb, x)
		if xa > xb:
			continue
		var i0 := maxi(int(ceil((xa - o0.x) / RES - 0.5)), 0); var i1 := mini(int(floor((xb - o0.x) / RES - 0.5)), nx - 1)
		for i in range(i0, i1 + 1):
			ocup[j * nx + i] = 1

func marcar_disco(c: Vector2, r: float) -> void:
	var poly := PackedVector2Array()
	for k in 12:
		poly.append(c + Vector2(cos(TAU * k / 12.0), sin(TAU * k / 12.0)) * r)
	marcar_poli(G.ccw(poly))

# ------------------------------------------------------------------ canaletas: das placas até a frente do cofre
static func rota_canais() -> Array:
	var cofre := Vector2.ZERO
	for b in D.BAUS:
		if b.has("placas"):
			cofre = b["p"]
	var r := []
	for pl in D.PLACAS:
		var p: Vector2 = pl["p"]
		var lado := signf(p.x - cofre.x)
		var fim := cofre + Vector2(lado * 0.55, 0.85)          # entra pela frente do estrado
		var meio := p + Vector2(-lado * 2.2, 0.0)              # sai reto da placa e vira em diagonal (entalhe)
		var ini := p + Vector2(-lado * 0.95, 0.0)
		r.append([ini, meio, fim])
	return r

static func _dist_poli(p: Vector2, pts: Array) -> float:
	var d := 1e9
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		d = minf(d, (p - (a + ab * t)).length())
	return d

# ------------------------------------------------------------------ planejamento (antes da grama e do espalho)
# reservas: Array de [Vector2 centro, raio] onde não entra laje (colunas, placas, estrado do cofre, sacos)
func planejar(ter: Terreno, reservas: Array, seed_ := 31) -> void:
	_rng.seed = seed_
	pecas = []; lascas = []
	var rotas := rota_canais()
	# fileiras no referencial girado
	var w := -RAIOS.y - 1.6
	var fil := 0
	while w < RAIOS.y + 1.6:
		var fw := _rng.randf_range(0.72, 1.15)
		var u := -RAIOS.x - 1.8 - _rng.randf() * 1.2
		while u < RAIOS.x + 1.8:
			var lw := _rng.randf_range(0.6, 1.55)
			if _rng.randf() < 0.15:
				lw *= 0.55     # tira estreita de vez em quando (o aparelho não é perfeito)
			_laje(ter, u, w, lw, fw, reservas, rotas, fil)
			u += lw
		w += fw
		fil += 1
	# lascas soltas na beira da praça e no caminho do segredo
	for k in 34:
		var a := _rng.randf() * TAU
		var kk := _rng.randf_range(0.8, 1.12)
		var p := RC + Vector2(cos(a) * RAIOS.x, sin(a) * RAIOS.y) * kk
		if ter.d_andavel(p) > -0.3 or _reservado(p, reservas, 0.3) or _dist_canal(p, rotas) < 0.35:
			continue
		_lasca(ter, p)
	# canaletas: o caminho (com a altura do chão) e o sulco ocupado
	canais = []
	for rt in rotas:
		var pts := []
		for i in rt.size() - 1:
			var a: Vector2 = rt[i]; var b: Vector2 = rt[i + 1]
			var n := maxi(int(ceil((b - a).length() / 0.25)), 1)
			for k in n + (1 if i == rt.size() - 2 else 0):
				var q := a.lerp(b, float(k) / n)
				pts.append(Vector3(q.x, ter.h(q), q.y))
		canais.append(pts)
		for i in rt.size() - 1:
			var a2: Vector2 = rt[i]; var b2: Vector2 = rt[i + 1]
			var d := (b2 - a2).normalized(); var nn := Vector2(-d.y, d.x) * 0.24
			marcar_poli(G.ccw(PackedVector2Array([a2 - nn - d * 0.1, b2 - nn + d * 0.1, b2 + nn + d * 0.1, a2 + nn - d * 0.1])))
	for rv in reservas:
		if float(rv[1]) > 0.0 and rv.size() > 2 and rv[2]:
			marcar_disco(rv[0], float(rv[1]) - 0.1)

func _reservado(p: Vector2, reservas: Array, folga: float) -> bool:
	for rv in reservas:
		if (p - rv[0]).length() < float(rv[1]) + folga:
			return true
	return false

func _dist_canal(p: Vector2, rotas: Array) -> float:
	var d := 1e9
	for rt in rotas:
		d = minf(d, _dist_poli(p, rt))
	return d

func _laje(ter: Terreno, u: float, w: float, lw: float, fw: float, reservas: Array, rotas: Array, fil: int) -> void:
	var j := JUNTA * 0.5
	var cs := [Vector2(u + j, w + j), Vector2(u + lw - j, w + j), Vector2(u + lw - j, w + fw - j), Vector2(u + j, w + fw - j)]
	var poly := PackedVector2Array()
	for q in cs:
		# cantos talhados à mão: nada é perfeitamente reto
		poly.append(para_mundo(q.x + _rng.randf_range(-0.018, 0.018), q.y + _rng.randf_range(-0.018, 0.018)))
	poly = G.ccw(poly)
	var c := (poly[0] + poly[1] + poly[2] + poly[3]) * 0.25
	var k := k_praca(c) + 0.16 * _rn.get_noise_2d(c.x * 3.0, c.y * 3.0)
	if k > 1.02:
		return
	# fora do chão de jogo (crista, abismo) não tem laje (no miolo da praça o chão é todo andável)
	if k > 0.55 or ter.d_andavel(c) > -1.5:
		for q in poly:
			if ter.d_andavel(q) > -0.25:
				return
	for rv in reservas:
		var rr := float(rv[1])
		var dcen: float = (c - rv[0]).length()
		if dcen > rr + 1.2:
			continue                       # longe: nenhum canto alcança
		if dcen < rr + 0.45:
			return
		for q in poly:
			if (q - rv[0]).length() < rr:
				return
	# sulco das canaletas: as lajes abrem caminho
	var dc := _dist_canal(c, rotas)
	if dc < 0.75:
		var corta := dc < 0.3
		for q in poly:
			if _dist_canal(q, rotas) < 0.26:
				corta = true
		if corta:
			if dc > 0.35 and _rng.randf() < 0.5:
				_lasca(ter, c)
			return
	var falta := 0.06 + 0.6 * smoothstep(0.5, 1.0, k)
	if _rng.randf() < falta:
		# buraco: terra com lascas
		if _rng.randf() < 0.3:
			for n in _rng.randi_range(1, 2):
				_lasca(ter, c + Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3)))
		return
	# cor da laje: tom lento (vizinhas parecidas) + sorte; algumas puxam para o musgo, outras para o frio
	var lento := 0.5 + 0.5 * _rn.get_noise_2d(c.x * 0.7 + 30.0, c.y * 0.7)
	var cor := G.tom(PEDRA, lerpf(0.8, 1.12, lento) * _rng.randf_range(0.86, 1.14))
	var sorte := _rng.randf()
	if sorte < 0.16:
		cor = cor.lerp(MUSGO, _rng.randf_range(0.25, 0.42))
	elif sorte < 0.27:
		cor = Color(cor.r * 0.9, cor.g * 0.95, cor.b * 1.07)
	cor = G.tom(cor, lerpf(1.0, 0.86, smoothstep(0.6, 1.0, k)))      # na beira, mais suja
	var estrago := smoothstep(0.45, 1.0, k)
	var rel := PackedVector2Array()
	for q in poly:
		rel.append(q - c)
	# canto lascado (a quina partiu e sumiu)
	if _rng.randf() < 0.3 + 0.3 * estrago:
		var ci := _rng.randi_range(0, rel.size() - 1)
		var cq := rel[ci]
		var corte := _rng.randf_range(0.1, 0.24)
		var dirc := (Vector2.ZERO - cq).normalized()
		var dv0 := _cortar(rel, cq + dirc * corte, Vector2(-dirc.y, dirc.x))
		if dv0.size() == 2:
			rel = dv0[0] if absf(G.area2(dv0[0])) > absf(G.area2(dv0[1])) else dv0[1]
			rel = G.ccw(rel)
	var partes := [rel]
	if _rng.randf() < 0.13 + 0.18 * estrago:
		# partida em 2 (às vezes 3): corte reto perto do meio, fresta de 3 cm
		var ang := _rng.randf() * PI
		var dirc := Vector2(cos(ang), sin(ang))
		var dv := _cortar(rel, Vector2(_rng.randf_range(-0.15, 0.15), _rng.randf_range(-0.15, 0.15)), dirc)
		partes = dv
		if _rng.randf() < 0.35 and partes.size() == 2:
			var maior: int = 0 if absf(G.area2(partes[0])) > absf(G.area2(partes[1])) else 1
			var cc2 := Vector2.ZERO
			for q in partes[maior]:
				cc2 += q
			cc2 /= partes[maior].size()
			var a2 := ang + PI * 0.5 + _rng.randf_range(-0.4, 0.4)
			var dv2 := _cortar(partes[maior], cc2, Vector2(cos(a2), sin(a2)))
			if dv2.size() == 2:
				partes = [partes[1 - maior], dv2[0], dv2[1]]
	var levanta := _rng.randf() < 0.06 + 0.08 * estrago
	for pi in partes.size():
		var pp: PackedVector2Array = partes[pi]
		if pp.size() < 3:
			continue
		if partes.size() > 1:
			pp = G.encolher(G.ccw(pp), 0.016)
		var cp := Vector2.ZERO
		for q in pp:
			cp += q
		cp /= pp.size()
		var loc := PackedVector2Array()
		for q in pp:
			loc.append(q - cp)
		var cw := c + cp
		var dy := 0.045 + _rng.randf_range(-0.014, 0.016) - 0.03 * estrago * _rng.randf()
		var tilt := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * (0.02 + 0.035 * estrago)
		if partes.size() > 1 and pi > 0:
			dy -= _rng.randf_range(0.0, 0.03)
			tilt += Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.035
		var ext := 0.0
		for q in loc:
			ext = maxf(ext, q.length())
		if levanta and pi == 0:
			var ax := _rng.randf() * TAU
			var t := _rng.randf_range(0.09, 0.15)
			tilt = Vector2(cos(ax), sin(ax)) * t
			dy += t * ext * 0.55
		_peca(ter, cw, loc, dy, tilt, cor.lerp(cor * 1.06, float(pi) * 0.5), ext)

# corta um polígono convexo pela reta (p0, dir): devolve as duas metades (ou a original)
static func _cortar(poly: PackedVector2Array, p0: Vector2, dir: Vector2) -> Array:
	var a := PackedVector2Array(); var b := PackedVector2Array()
	var n := Vector2(-dir.y, dir.x)
	for i in poly.size():
		var p := poly[i]; var q := poly[(i + 1) % poly.size()]
		var sp := (p - p0).dot(n); var sq := (q - p0).dot(n)
		if sp >= 0.0: a.append(p)
		else: b.append(p)
		if sp * sq < 0.0:
			var x := p + (q - p) * (sp / (sp - sq))
			a.append(x); b.append(x)
	if a.size() < 3 or b.size() < 3:
		return [poly]
	return [a, b]

func _peca(ter: Terreno, cw: Vector2, loc: PackedVector2Array, dy: float, tilt: Vector2, cor: Color, ext: float) -> void:
	# plano do chão sob a peça (pela altura em volta) + inclinação própria
	var e := maxf(ext * 0.7, 0.2)
	var gx := (ter.h(cw + Vector2(e, 0)) - ter.h(cw - Vector2(e, 0))) / (2.0 * e)
	var gz := (ter.h(cw + Vector2(0, e)) - ter.h(cw - Vector2(0, e))) / (2.0 * e)
	var up := Vector3(-gx + tilt.x, 1.0, -gz + tilt.y).normalized()
	var xa := (Vector3.RIGHT - up * up.x).normalized()
	var bs := Basis(xa, up, xa.cross(up))
	# a inclinação pega a luz pintada: virada para a chave clareia, de costas escurece
	var Ln := G.LUZ.normalized()
	cor = G.tom(cor, 1.0 + 3.0 * (up.dot(Ln) - Ln.y))
	var hmin := ter.h(cw)
	for q in loc:
		hmin = minf(hmin, ter.h(cw + q))
	var y := ter.h(cw) + dy
	var xf := Transform3D(bs, Vector3(cw.x, y, cw.y))
	pecas.append({"poly": loc, "xf": xf, "cor": cor, "fundo": y - hmin + 0.12, "pinc": _rng.randf(), "suja": _rng.randf() < 0.35 + 0.4 * smoothstep(0.4, 1.0, k_praca(cw))})
	# ocupação (a grama fica só nas juntas): a pedra menos 7 cm de cada lado
	var wpoly := PackedVector2Array()
	for q in G.encolher(G.ccw(loc), 0.07):
		wpoly.append(cw + q)
	marcar_poli(G.ccw(wpoly))

func _lasca(ter: Terreno, p: Vector2) -> void:
	var n := _rng.randi_range(4, 6)
	var r := _rng.randf_range(0.08, 0.2)
	var poly := PackedVector2Array()
	for k in n:
		var a := TAU * k / n + _rng.randf_range(-0.3, 0.3)
		poly.append(Vector2(cos(a), sin(a)) * r * _rng.randf_range(0.7, 1.25))
	var up := Vector3(_rng.randf_range(-0.35, 0.35), 1.0, _rng.randf_range(-0.35, 0.35)).normalized()
	var xa := (Vector3.RIGHT - up * up.x).normalized()
	var bs := Basis(xa, up, xa.cross(up)) * Basis(Vector3.UP, _rng.randf() * TAU)
	var y := ter.h(p) + _rng.randf_range(0.01, 0.05)
	var cor := G.tom(PEDRA, _rng.randf_range(0.7, 0.95))
	lascas.append({"poly": G.ccw(poly), "xf": Transform3D(bs, Vector3(p.x, y, p.y)), "cor": cor, "alto": _rng.randf_range(0.04, 0.09)})

# ------------------------------------------------------------------ malha
func malha() -> ArrayMesh:
	var m := G.Malha.new()
	# terra e limo assentados nos cantos de parte das lajes (degradê pela face: a laje parece meio enterrada)
	var terra := Color(0.06, 0.052, 0.04)
	var suja := func(pw: Vector3, c: Color) -> Color:
		var hsh := fposmod(sin(pw.x * 7.13 + pw.z * 3.71) * 9187.31, 1.0)
		return c.lerp(terra, smoothstep(0.55, 1.0, hsh) * 0.75)
	for pc in pecas:
		var o := {"ao_pe": 0.42, "cv_ch": 0.78, "pinc": pc["pinc"], "luz_k": 0.1, "hgt0": 0.0, "hgt1": 1.0, "var_topo": 0.18,
			"cor_lado": G.tom(pc["cor"], 0.78)}
		if pc["suja"]:
			o["cor_canto"] = suja
		G.prisma(m, pc["xf"], pc["poly"], -float(pc["fundo"]), 0.0, 0.035, pc["cor"], o)
	for l in lascas:
		G.prisma(m, l["xf"], l["poly"], -0.06, float(l["alto"]), 0.02, l["cor"], {"ao_pe": 0.4, "cv_ch": 0.7, "pinc": _rng.randf(), "luz_k": 0.2})
	# guias de pedra das canaletas: blocos estreitos dos dois lados do sulco
	for pts in canais:
		_guias(m, pts)
	return m.commit()

func _guias(m: G.Malha, pts: Array) -> void:
	# blocos de ~0,5 m ao longo da polilinha, encostados no sulco (meia-largura 0,09)
	var i := 0
	while i < pts.size() - 1:
		var j := mini(i + 2, pts.size() - 1)
		var a: Vector3 = pts[i]; var b: Vector3 = pts[j]
		var d := Vector2(b.x - a.x, b.z - a.z)
		var L := d.length()
		if L < 0.05:
			i = j; continue
		d /= L
		var nrm := Vector2(-d.y, d.x)
		for lado in [-1.0, 1.0]:
			var c2: Vector2 = Vector2((a.x + b.x) * 0.5, (a.z + b.z) * 0.5) + nrm * float(lado) * 0.15
			var poly := PackedVector2Array([-d * (L * 0.5 - 0.012) - nrm * 0.055, d * (L * 0.5 - 0.012) - nrm * 0.055,
				d * (L * 0.5 - 0.012) + nrm * 0.055, -d * (L * 0.5 - 0.012) + nrm * 0.055])
			var y := (a.y + b.y) * 0.5 + 0.06 + _rng.randf_range(-0.008, 0.008)
			var cor := G.tom(PEDRA, _rng.randf_range(0.82, 0.98))
			G.prisma(m, Transform3D(Basis.IDENTITY, Vector3(c2.x, y, c2.y)), G.ccw(poly), -0.2, 0.0, 0.022, cor,
				{"ao_pe": 0.42, "cv_ch": 0.85, "pinc": _rng.randf(), "luz_k": 0.12})
		i = j

# a fita de luz das canaletas (shader runa_fluxo): UV.x = 0 na placa .. 1 no cofre, UV.y = através, COLOR.r = canal
func malha_canais() -> ArrayMesh:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray()
	var U := PackedVector2Array(); var I := PackedInt32Array()
	for ci in canais.size():
		var pts: Array = canais[ci]
		var tot := 0.0
		for i in pts.size() - 1:
			tot += (pts[i + 1] - pts[i]).length()
		var acc := 0.0
		for i in pts.size():
			var p: Vector3 = pts[i]
			var q: Vector3 = pts[mini(i + 1, pts.size() - 1)]
			var o: Vector3 = pts[maxi(i - 1, 0)]
			var d := Vector2(q.x - o.x, q.z - o.z).normalized()
			var nrm := Vector3(-d.y, 0, d.x) * 0.095
			if i > 0:
				acc += (p - pts[i - 1]).length()
			var y := p.y + 0.03
			for s in 2:
				V.append(Vector3(p.x, y, p.z) + nrm * (1.0 if s == 0 else -1.0))
				N.append(Vector3.UP)
				C.append(Color(float(ci), 0, 0, 1))
				U.append(Vector2(acc / maxf(tot, 0.01), float(s)))
			if i > 0:
				var b0 := V.size() - 4
				# horário visto de cima
				I.append_array([b0, b0 + 1, b0 + 2, b0 + 1, b0 + 3, b0 + 2])
	var m := ArrayMesh.new()
	if V.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_INDEX] = I
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

# ------------------------------------------------------------------ espalho: nada nasce em cima da pedra
# tira grama, musgo, flor, cogumelo e samambaia que caíram em cima de laje/coluna; os que ficam nas juntas e nos
# buracos fazem o "mato nas juntas". Põe tufos de musgo extras ao longo das juntas (mesma MultiMesh do musgo).
func limpar_espalho(ter: Terreno) -> void:
	var cats := ["musgo", "flor", "samambaia", "pedrisco", "ladrilho0", "ladrilho1", "ladrilho2"]
	for cat in ter.espalho:
		if cat.begins_with("grama") or cat.begins_with("cogu") or cat in cats:
			var L: Array = ter.espalho[cat]
			if cat.begins_with("ladrilho"):
				ter.espalho[cat] = []
				continue
			var r := []
			var lo := o0; var hi := o0 + Vector2(nx, nz) * RES
			for it in L:
				var x: float = it[0]; var z: float = it[2]
				if x < lo.x or x > hi.x or z < lo.y or z > hi.y:
					r.append(it)
					continue
				var p := Vector3(x, it[1], z)
				if sobre_laje(p):
					continue
				if cat == "samambaia" and k_praca(Vector2(p.x, p.z)) < 0.85:
					continue      # samambaia alta no meio da praça briga com as lajes
				r.append(it)
			ter.espalho[cat] = r
	# musgo e grama baixa nas juntas: sorteia pontos e fica com os que caem perto da pedra, mas fora dela
	var rr := RandomNumberGenerator.new(); rr.seed = 77
	var mus: Array = ter.espalho.get("musgo", [])
	var gra: Array = ter.espalho.get("grama_junta", [])
	var n := 0
	for k in 2400:
		if n >= 150:
			break
		var p := RC + Vector2(rr.randf_range(-RAIOS.x, RAIOS.x), rr.randf_range(-RAIOS.y, RAIOS.y))
		if k_praca(p) > 0.95 or ter.d_andavel(p) > -0.4:
			continue
		var p3 := Vector3(p.x, 0, p.y)
		if sobre_laje(p3):
			continue
		var perto := 0
		for dd in [Vector2(0.15, 0), Vector2(-0.15, 0), Vector2(0, 0.15), Vector2(0, -0.15)]:
			if sobre_laje(Vector3(p.x + dd.x, 0, p.y + dd.y)):
				perto += 1
		if perto < 2:
			continue
		if n % 5 != 0:          # o tufo de musgo pesa ~320 tris: 1 em 5; o resto é grama baixa (~45 tris)
			gra.append([p.x, ter.h(p), p.y, rr.randf() * TAU, rr.randf_range(0.55, 0.9), ter.area_de(p), 0.0])
		else:
			mus.append([p.x, ter.h(p) + 0.03, p.y, rr.randf() * TAU, rr.randf_range(0.5, 0.85), ter.area_de(p), 0.0])
		n += 1
	ter.espalho["musgo"] = mus
	ter.espalho["grama_junta"] = gra
