extends RefCounted
# COLUNATA DE THESSIMOR (v4, props): as colunas da ruína feitas por código (geo.gd), no lugar dos tocos octogonais.
# Coluna dórica de pedra: plinto chanfrado, molduras da base, fuste com êntase e caneluras (alterna o raio, a lavagem
# escurece os sulcos e a aresta clara marca as cristas), juntas de tambor, capitel (equino + ábaco). Variantes pela
# câmera (ela olha para -z): ao norte, inteiras de ~3,6 m ligadas por arquitraves (um pórtico emoldura o cofre); no
# meio, quebradas de 1,5 a 2,4 m com o topo partido; ao sul, tocos baixos que não tapam a luta. As 'coluna_caida' do
# cache viram fileiras de tambores tombados com o capitel. Também as peças avulsas de pedra da ruína: a parede do
# segredo (alvenaria rachada), as placas de runa redondas e o estrado do cofre com velas.
# Lê as posições de ter.espalho (o cache não muda). Tudo numa malha mini (1 chamada).
const G = preload("res://fase/geo.gd")
const D = preload("res://fase/dados.gd")
const Terreno = preload("res://fase/terreno.gd")
const Pav = preload("res://fase/pavimento.gd")

const PEDRA := Color(0.148, 0.142, 0.132)
const FRESCA := Color(0.185, 0.175, 0.158)     # quebra recente: mais clara e mais quente
const MUSGO := Color(0.07, 0.095, 0.05)
const R_FUSTE := 0.32

var colunas: Array = []          # {p: Vector2, y, tipo, alt, yaw}
var caidas: Array = []           # {p: Vector2, yaw, n}
var arquitraves: Array = []      # {a: int, b: int}
var pedacos: Array = []          # arquitrave despencada: {xf, tam}
var obst: Array = []             # [id, Vector2, raio]
var rng := RandomNumberGenerator.new()
var _ter: Terreno = null

func planejar(ter: Terreno, seed_ := 17) -> void:
	rng.seed = seed_
	_ter = ter
	colunas = []; caidas = []; arquitraves = []; pedacos = []; obst = []
	var rc := Pav.RC
	var pts := []
	for it in ter.espalho.get("coluna", []):
		pts.append(Vector2(it[0], it[2]))
	# pórtico atrás do cofre (emoldura o objetivo da ruína)
	var cofre := Vector2(-27.0, -51.6)
	for b in D.BAUS:
		if b.has("placas"):
			cofre = b["p"]
	for dx in [-2.3, 2.3]:
		var q: Vector2 = cofre + Vector2(dx, -1.85)
		for k in 6:
			if ter.d_andavel(q) < -0.55:
				break
			q = q.lerp(rc, 0.08)
		pts.append(q)
	for q in pts:
		var dz: float = q.y - rc.y
		var tipo := "inteira" if dz < -2.0 else ("quebrada" if dz < 2.5 else "toco")
		var alt := 0.0
		match tipo:
			"inteira": alt = rng.randf_range(3.5, 3.8)
			"quebrada": alt = rng.randf_range(1.5, 2.4)
			"toco": alt = rng.randf_range(0.55, 1.1)
		colunas.append({"p": q, "y": ter.h(q), "tipo": tipo, "alt": alt, "yaw": Pav.GIRO + rng.randf_range(-0.05, 0.05)})
	# a mais a leste do norte fica quebrada alta (variação na silhueta); as outras inteiras pegam arquitrave
	var norte := []
	for i in colunas.size():
		if colunas[i]["tipo"] == "inteira":
			norte.append(i)
	norte.sort_custom(func(a, b): return colunas[a]["p"].x < colunas[b]["p"].x)
	if norte.size() >= 4:
		var u: int = norte[norte.size() - 1]
		colunas[u]["tipo"] = "quebrada"; colunas[u]["alt"] = rng.randf_range(2.5, 2.9)
		norte.remove_at(norte.size() - 1)
	# arquitraves entre vizinhas inteiras (até 5,2 m); a primeira (a oeste) despencou
	for k in norte.size() - 1:
		var a: int = norte[k]; var b: int = norte[k + 1]
		var L: float = colunas[a]["p"].distance_to(colunas[b]["p"])
		if L > 5.3:
			continue
		if k == 0 and norte.size() > 2:
			_despencada(ter, colunas[a], colunas[b])
		else:
			arquitraves.append({"a": a, "b": b})
	# colunas caídas: fileira de tambores fora do sulco das canaletas
	var rotas := Pav.rota_canais()
	for it in ter.espalho.get("coluna_caida", []):
		var p := Vector2(it[0], it[2])
		var yaw := float(it[3])
		var perto := false
		for rt in rotas:
			if Pav._dist_poli(p, rt) < 2.2:
				perto = true
		if perto:
			# caiu em cima do sulco das canaletas (e da rota placa -> cofre): vira os tambores do toco mais perto,
			# deitados ao pé dele, para dentro da praça e ao longo do anel
			var melhor := -1; var dm := 1e9
			for i in colunas.size():
				if colunas[i]["tipo"] == "toco" and colunas[i]["p"].distance_to(p) < dm:
					dm = colunas[i]["p"].distance_to(p); melhor = i
			if melhor >= 0:
				var tp: Vector2 = colunas[melhor]["p"]
				var dentro := (rc - tp).normalized()
				p = tp + dentro * 1.5
				yaw = atan2(dentro.x, -dentro.y)
		caidas.append({"p": p, "yaw": yaw, "n": 3})
	# colisão
	for i in colunas.size():
		obst.append(["coluna_%d" % i, colunas[i]["p"], 0.5])
	for i in caidas.size():
		var c: Dictionary = caidas[i]
		var d := Vector2(cos(c["yaw"]), sin(c["yaw"]))
		for k in 3:
			obst.append(["caida_%d_%d" % [i, k], c["p"] + d * (k - 1) * 0.8, 0.42])
		obst.append(["caida_%d_cap" % i, c["p"] + d * 1.75 + Vector2(-d.y, d.x) * 0.25, 0.45])

# onde não entra laje: [centro, raio, marca ocupado]
func reservas() -> Array:
	var r := []
	for c in colunas:
		r.append([c["p"], 0.62, true])
	for c in caidas:
		var d := Vector2(cos(c["yaw"]), sin(c["yaw"]))
		for k in 4:
			r.append([c["p"] + d * (k - 1.5) * 0.75, 0.42, true])
	for pd in pedacos:
		r.append([Vector2(pd["xf"].origin.x, pd["xf"].origin.z), 0.5, true])
	return r

func _despencada(ter: Terreno, a: Dictionary, b: Dictionary) -> void:
	# a arquitrave caiu: um bloco deitado no chão e outro escorado na coluna de leste
	var pa: Vector2 = a["p"]; var pb: Vector2 = b["p"]
	var d := (pb - pa).normalized()
	var L := pa.distance_to(pb)
	var nrm := Vector2(-d.y, d.x)
	var c1 := pa + d * L * 0.3 + nrm * 0.75
	var y1 := ter.h(c1) + 0.2
	var b1 := Basis(Vector3.UP, -atan2(d.y, d.x) + 0.22) * Basis(Vector3.RIGHT, 0.06)
	pedacos.append({"xf": Transform3D(b1, Vector3(c1.x, y1, c1.y)), "tam": Vector3(L * 0.42, 0.44, 0.55)})
	obst.append(["arq_caida_0", c1, 0.55])
	# escorado: pé no chão perto do meio, cabeça encostada no fuste da coluna b
	var pe := pa.lerp(pb, 0.55) - nrm * 0.35
	var topo3 := Vector3(pb.x - d.x * 0.45, ter.h(pb) + 1.55, pb.y - d.y * 0.45)
	var pe3 := Vector3(pe.x, ter.h(pe) + 0.18, pe.y)
	var eixo := (topo3 - pe3)
	var Lb := eixo.length()
	var xd := eixo / Lb
	var yd := xd.cross(Vector3(-nrm.x, 0, -nrm.y)).normalized()
	if yd.y < 0.0:
		yd = -yd
	var zd := xd.cross(yd)
	pedacos.append({"xf": Transform3D(Basis(xd, yd, zd), (pe3 + topo3) * 0.5), "tam": Vector3(Lb, 0.44, 0.55)})
	obst.append(["arq_caida_1", pe.lerp(pb, 0.3), 0.45])

# ------------------------------------------------------------------ malha da colunata
func malha() -> ArrayMesh:
	var m := G.Malha.new()
	preencher(m)
	return m.commit()

func preencher(m: G.Malha) -> void:
	for i in colunas.size():
		_coluna(m, colunas[i])
	for ar in arquitraves:
		var a: Dictionary = colunas[ar["a"]]; var b: Dictionary = colunas[ar["b"]]
		var ya: float = a["y"] + a["alt"]; var yb: float = b["y"] + b["alt"]
		var pa := Vector3(a["p"].x, ya, a["p"].y); var pb := Vector3(b["p"].x, yb, b["p"].y)
		var d := pb - pa
		var L := Vector2(d.x, d.z).length()
		var bs := Basis(Vector3.UP, -atan2(d.z, d.x))
		var inc := atan2(d.y, L)
		bs = bs * Basis(Vector3.BACK, inc)
		var mid := (pa + pb) * 0.5
		G.caixa(m, Transform3D(bs, mid + Vector3(0, 0.24, 0)), Vector3(L + 0.7, 0.46, 0.62), 0.04, G.tom(PEDRA, rng.randf_range(0.92, 1.05)), {"pinc": rng.randf(), "ao_pe": 0.6})
		# cornija: faixa mais fina e mais larga por cima (lê como entablamento)
		G.caixa(m, Transform3D(bs, mid + Vector3(0, 0.55, 0)), Vector3(L + 0.85, 0.16, 0.74), 0.03, G.tom(PEDRA, 1.08), {"pinc": rng.randf(), "ao_pe": 0.55})
	for pd in pedacos:
		var tam: Vector3 = pd["tam"]
		var L := tam.x * 0.5; var d := tam.z * 0.5
		var poly := PackedVector2Array([Vector2(-L, -d), Vector2(L - 0.28, -d), Vector2(L, 0.08), Vector2(L - 0.12, d),
			Vector2(-L + 0.18, d), Vector2(-L, d - 0.22)])
		G.prisma(m, pd["xf"], poly, -tam.y * 0.5, tam.y * 0.5, 0.04, G.tom(PEDRA, 0.86), {"pinc": rng.randf(), "ao_pe": 0.5, "ch_baixo": 0.03, "luz_k": 0.2})
	for c in caidas:
		_caida(m, c)

# um tambor solto (escombros da Trilha do Desabamento): eixo em y, do pé (0) ao topo (L)
static func malha_tambor(L := 0.7, seed_ := 3) -> G.Malha:
	var m := G.Malha.new()
	var r := R_FUSTE
	var perf := [[r * 0.94, 0.0, 0.7, 0.5], [r, 0.03, 0.9, 0.2], [r * 0.99, L - 0.03, 0.9, 0.2], [r * 0.94, L, 0.7, 0.5]]
	G.torno(m, Transform3D.IDENTITY, perf, G.tom(PEDRA, 0.92), {"lados": 16, "estrias": 8, "estria_k": 0.08, "tampa": true, "fundo": true, "pinc": 0.3 + 0.1 * seed_})
	return m

func _coluna(m: G.Malha, c: Dictionary) -> void:
	var p: Vector2 = c["p"]
	var y0: float = c["y"]
	var alt: float = c["alt"]
	var tipo: String = c["tipo"]
	var xf := Transform3D(Basis(Vector3.UP, c["yaw"]), Vector3(p.x, y0, p.y))
	var sem := rng.randf()
	var cor := G.tom(PEDRA, rng.randf_range(0.9, 1.06))
	# plinto quadrado (meio enterrado) e molduras da base
	G.prisma(m, xf, G.cortar_cantos(G.retangulo(0.98, 0.98), 0.05)[0], -0.12, 0.24, 0.04, G.tom(cor, 0.94),
		{"ao_pe": 0.4, "cv_ch": 0.8, "pinc": sem, "luz_k": 0.16, "cortes": G.cortar_cantos(G.retangulo(0.98, 0.98), 0.05)[1]})
	var r := R_FUSTE * rng.randf_range(0.96, 1.04)
	var base := [[0.44, 0.24, 0.55, 0.0], [0.455, 0.29, 0.85, 0.75], [0.43, 0.34, 0.9, 0.3], [0.39, 0.36, 0.6, -0.4],
		[0.375, 0.4, 0.8, 0.2], [r + 0.025, 0.43, 0.9, 0.6], [r + 0.01, 0.47, 0.8, 0.0]]
	G.torno(m, xf, base, cor, {"lados": 16, "gasto": sem, "musgo": MUSGO, "pinc": sem})
	# fuste com êntase e juntas de tambor
	var topo_fuste := alt - 0.58 if tipo == "inteira" else alt
	var fuste := []
	var y := 0.47
	# êntase: o fuste incha de leve no terço de baixo e afina 13% até o topo
	var rf := func(yy: float) -> float:
		var tt := clampf((yy - 0.47) / 3.0, 0.0, 1.0)
		return r * (1.0 - 0.13 * tt + 0.04 * sin(tt * PI))
	fuste.append([rf.call(y), y, 0.75, 0.0])
	var tamb := rng.randf_range(0.85, 1.05)
	var yj := y + tamb
	var fim := topo_fuste - (0.0 if tipo == "inteira" else 0.28)
	while yj < fim - 0.25:
		fuste.append([rf.call(yj - 0.03), yj - 0.03, 0.95, 0.25])
		fuste.append([rf.call(yj) * 0.955, yj, 0.55, -0.5])
		fuste.append([rf.call(yj + 0.03), yj + 0.03, 0.95, 0.25])
		yj += tamb
	fuste.append([rf.call(fim), fim, 1.0, 0.1])
	G.torno(m, xf, fuste, cor, {"lados": 16, "estrias": 8, "estria_k": 0.08, "gasto": sem, "musgo": MUSGO, "pinc": sem})
	if tipo == "inteira":
		# capitel: colarinho, equino que abre, ábaco quadrado
		var rt: float = rf.call(fim)
		var cap := [[rt, fim, 1.0, 0.1], [rt + 0.015, fim + 0.04, 0.9, 0.6], [rt - 0.005, fim + 0.07, 0.6, -0.4],
			[rt + 0.02, fim + 0.1, 0.85, 0.1], [rt + 0.1, fim + 0.2, 0.95, 0.2], [0.44, fim + 0.3, 1.0, 0.85], [0.44, fim + 0.33, 1.0, 0.3]]
		G.torno(m, xf, cap, G.tom(cor, 1.04), {"lados": 16, "pinc": sem})
		var xa := xf.translated_local(Vector3(0, fim + 0.33 + 0.12, 0))
		G.caixa(m, xa, Vector3(0.98, 0.24, 0.98), 0.035, G.tom(cor, 1.06), {"pinc": sem, "ao_pe": 0.55})
	else:
		_topo_partido(m, xf, rf.call(fim), fim, cor, sem)

# topo partido: coroa serrilhada (com um setor que lascou mais fundo) e a superfície da quebra, mais clara
func _topo_partido(m: G.Malha, xf: Transform3D, r: float, y: float, cor: Color, sem: float) -> void:
	var lados := 16
	var bn := xf.basis
	var falta := rng.randi_range(0, lados - 1)
	var largo := rng.randi_range(2, 5)
	var hs := []
	for k in lados:
		var dk := absi(k - falta); dk = mini(dk, lados - dk)
		var h := y + 0.04 + rng.randf_range(0.0, 0.26)
		if dk < largo:
			h = y - 0.18 - rng.randf_range(0.0, 0.18) * (1.0 - float(dk) / largo)
		hs.append(h)
	var ring := []
	for k in lados:
		var a := TAU * k / lados
		var rr := r * (1.0 - (0.08 if k % 2 == 1 else 0.0))
		ring.append(Vector3(cos(a) * rr, 0, sin(a) * rr))
	var cf := G.tom(cor, 1.0)
	for k in lados:
		var k2 := (k + 1) % lados
		var a0: Vector3 = ring[k]; var a1: Vector3 = ring[k2]
		var nl := Vector3(a0.x + a1.x, 0, a0.z + a1.z).normalized()
		var nw := (bn * nl).normalized()
		var cc := G.luz(cf, nw, 0.16)
		var ylo := minf(y - 0.2, minf(float(hs[k]), float(hs[k2])) - 0.02)
		var i0 := m.v(xf * Vector3(a0.x, ylo, a0.z), nw, cc, 0.95, 0.1, 0.9, sem)
		var i1 := m.v(xf * Vector3(a1.x, ylo, a1.z), nw, cc, 0.95, 0.1, 0.9, sem)
		var i2 := m.v(xf * Vector3(a1.x, hs[k2], a1.z), nw, cc, 1.0, 0.75, 1.0, sem)
		var i3 := m.v(xf * Vector3(a0.x, hs[k], a0.z), nw, cc, 1.0, 0.75, 1.0, sem)
		m.quad(i0, i1, i2, i3, nw)
	# superfície da quebra: leque até um miolo mais baixo, facetas chapadas, pedra fresca
	var med := 0.0
	for h in hs:
		med += h
	med /= lados
	var miolo := Vector3(rng.randf_range(-0.06, 0.06), med - 0.06, rng.randf_range(-0.06, 0.06))
	for k in lados:
		var k2 := (k + 1) % lados
		var p0 := Vector3(ring[k].x * 0.97, hs[k], ring[k].z * 0.97)
		var p1 := Vector3(ring[k2].x * 0.97, hs[k2], ring[k2].z * 0.97)
		var nl := (p1 - p0).cross(miolo - p0).normalized()
		if nl.y < 0.0:
			nl = -nl
		var nw := (bn * nl).normalized()
		var cc := G.luz(G.tom(FRESCA, rng.randf_range(0.9, 1.05)), nw, 0.25)
		var j0 := m.v(xf * p0, nw, cc, 1.0, 0.6, 1.0, sem)
		var j1 := m.v(xf * p1, nw, cc, 1.0, 0.6, 1.0, sem)
		var j2 := m.v(xf * miolo, nw, cc, 0.8, -0.2, 1.0, sem)
		m.tri(j0, j1, j2, nw)

# coluna caída: 3 tambores em fileira (cada um girado e meio afundado) e o capitel tombado na ponta
func _caida(m: G.Malha, c: Dictionary) -> void:
	var p: Vector2 = c["p"]
	var yaw: float = c["yaw"]
	var d := Vector3(cos(yaw), 0, sin(yaw))
	var sem := rng.randf()
	var cor := G.tom(PEDRA, rng.randf_range(0.86, 0.98))
	for k in 3:
		var L := rng.randf_range(0.6, 0.72)
		var off := (k - 1) * 0.8 + rng.randf_range(-0.08, 0.08)
		var cc := Vector3(p.x, 0, p.y) + d * off + Vector3(-d.z, 0, d.x) * rng.randf_range(-0.15, 0.15)
		var yaw_k := yaw + rng.randf_range(-0.18, 0.18)
		# eixo do tambor deitado ao longo de d: o y local do torno vira a horizontal
		var bs := Basis(Vector3.UP, -yaw_k) * Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, rng.randf() * TAU)
		var org := cc - (Basis(Vector3.UP, -yaw_k) * Vector3(L * 0.5, 0, 0))
		var h := _h_pav(Vector2(cc.x, cc.z))
		org.y = h + R_FUSTE * 0.82
		var r := R_FUSTE * rng.randf_range(0.92, 1.0)
		var perf := [[r * 0.94, 0.0, 0.7, 0.5], [r, 0.03, 0.9, 0.2], [r * 0.99, L - 0.03, 0.9, 0.2], [r * 0.94, L, 0.7, 0.5]]
		G.torno(m, Transform3D(bs, org), perf, cor, {"lados": 16, "estrias": 8, "estria_k": 0.08, "tampa": true, "fundo": true, "pinc": sem})
	# capitel tombado de lado na ponta da fileira
	var pc := Vector3(p.x, 0, p.y) + d * 1.75 + Vector3(-d.z, 0, d.x) * 0.25
	var h2 := _h_pav(Vector2(pc.x, pc.z))
	var bc := Basis(Vector3.UP, -yaw + 0.5) * Basis(Vector3.BACK, 1.25)
	var xf := Transform3D(bc, Vector3(pc.x, h2 + 0.36, pc.z))
	var cap := [[0.27, -0.12, 0.8, 0.4], [0.29, -0.08, 0.9, 0.3], [0.38, 0.02, 0.95, 0.2], [0.44, 0.12, 1.0, 0.85], [0.44, 0.15, 1.0, 0.3]]
	G.torno(m, xf, cap, G.tom(cor, 1.03), {"lados": 16, "fundo": true, "pinc": sem})
	G.caixa(m, xf.translated_local(Vector3(0, 0.27, 0)), Vector3(0.98, 0.24, 0.98), 0.035, G.tom(cor, 1.05), {"pinc": sem, "ao_pe": 0.55})

func _h_pav(p: Vector2) -> float:
	return _ter.h(p) if _ter != null else 0.0

# ================================================================== peças avulsas de pedra
# ------------------------------------------------------------------ parede do segredo (alvenaria rachada)
# Devolve {blocos: [{xf, tam, cor}], fenda: [Vector2 pontos no plano xy local], pilastras: [...]}. A parede fica no
# plano xy local (x através do caminho, y para cima), espessura em z; a fenda corre em zigue-zague pelo meio.
static func planejar_parede(seed_ := 5) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = seed_
	var blocos := []
	var larg := 3.3
	var y := 0.0
	var fiada := 0
	var alturas := [0.5, 0.44, 0.46, 0.4, 0.42]
	for h in alturas:
		var x := -larg * 0.5 - (0.0 if fiada % 2 == 0 else 0.38)
		while x < larg * 0.5 - 0.05:
			var w := r.randf_range(0.5, 0.92)
			var x1 := minf(x + w, larg * 0.5)
			var x0 := maxf(x, -larg * 0.5)
			# o topo desmorona em degraus para +x (o lado da câmera): a face e a fenda aparecem de cima
			var lim := lerpf(float(alturas.size()) + 0.3, 2.6, smoothstep(-0.9, 1.4, (x0 + x1) * 0.5)) + r.randf_range(-0.35, 0.35)
			if x1 - x0 > 0.18 and float(fiada) < lim:
				var topo := float(fiada) + 1.0 >= lim
				if not (topo and r.randf() < 0.25):
					var cor := G.tom(PEDRA, r.randf_range(0.82, 1.05))
					if r.randf() < 0.2:
						cor = cor.lerp(MUSGO, 0.35)
					var hh: float = h - 0.03 - (r.randf_range(0.0, 0.14) if topo else 0.0)
					var c := Vector3((x0 + x1) * 0.5, y + h * 0.5 - (h - 0.03 - hh) * 0.5, r.randf_range(-0.04, 0.04))
					var bs := Basis(Vector3.FORWARD, r.randf_range(-0.035, 0.035)) * Basis(Vector3.UP, r.randf_range(-0.04, 0.04))
					blocos.append({"xf": Transform3D(bs, c), "tam": Vector3(x1 - x0 - 0.03, hh, r.randf_range(0.42, 0.5)), "cor": cor, "pinc": r.randf()})
			x += w
		y += h
		fiada += 1
	# fenda em zigue-zague, de baixo até o topo (o topo de verdade naquela altura, que desmorona em degraus)
	var topo_em := func(xx: float) -> float:
		var tmax := 0.0
		for b in blocos:
			var o: Vector3 = (b["xf"] as Transform3D).origin
			var tb: Vector3 = b["tam"]
			if absf(xx - o.x) < tb.x * 0.5:
				tmax = maxf(tmax, o.y + tb.y * 0.5)
		return tmax
	var fenda := []
	var fx := r.randf_range(-0.35, 0.05)
	var fy := 0.1
	while fy < float(topo_em.call(fx)) - 0.12:
		fenda.append(Vector2(fx, fy))
		fy += r.randf_range(0.2, 0.34)
		fx += r.randf_range(-0.26, 0.22)
		fx = clampf(fx, -0.8, 0.4)
	var yt: float = topo_em.call(fx)
	fenda.append(Vector2(fx, yt + 0.01))
	return {"blocos": blocos, "fenda": fenda, "altura": y, "larg": larg, "topo_fenda": yt}

# desloc: tira do xf de cada bloco (o pedaço que voa gira em volta do próprio centro)
static func malha_blocos(blocos: Array, ids := [], desloc := Vector3.ZERO) -> ArrayMesh:
	var m := G.Malha.new()
	var lista: Array = ids if not ids.is_empty() else range(blocos.size())
	for i in lista:
		var b: Dictionary = blocos[i]
		var xf: Transform3D = b["xf"]
		G.caixa(m, Transform3D(xf.basis, xf.origin - desloc), b["tam"], 0.035, b["cor"], {"pinc": b["pinc"], "ao_pe": 0.62, "cv_ch": 0.8, "luz_k": 0.18})
	return m.commit()

# pilastras dos lados (ficam de pé quando a parede cai) e o entulho no pé (pedras soltas: a dica de que cede)
static func malha_moldura(par: Dictionary, seed_ := 6) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = seed_
	var m := G.Malha.new()
	var L: float = par["larg"]; var H: float = par["altura"]
	for lado in [-1.0, 1.0]:
		var x: float = lado * (L * 0.5 + 0.3)
		var hp := H + r.randf_range(0.15, 0.45) if lado < 0.0 else r.randf_range(1.0, 1.3)
		G.caixa(m, Transform3D(Basis.IDENTITY, Vector3(x, hp * 0.5 - 0.08, 0)), Vector3(0.6, hp + 0.16, 0.66), 0.04, G.tom(PEDRA, 0.95), {"pinc": r.randf(), "ao_pe": 0.45})
		G.caixa(m, Transform3D(Basis(Vector3.UP, 0.05 * lado), Vector3(x, hp + 0.08, 0)), Vector3(0.72, 0.16, 0.78), 0.03, G.tom(PEDRA, 1.05), {"pinc": r.randf(), "ao_pe": 0.6})
	for k in 7:
		var lp := Vector3(r.randf_range(-L * 0.45, L * 0.45), 0.0, r.randf_range(-0.6, -0.35) * (1.0 if k % 2 == 0 else -1.0))
		var poly := PackedVector2Array()
		var n := r.randi_range(4, 6); var rr := r.randf_range(0.07, 0.17)
		for j in n:
			var a := TAU * j / n + r.randf_range(-0.3, 0.3)
			poly.append(Vector2(cos(a), sin(a)) * rr * r.randf_range(0.7, 1.2))
		var bs := Basis(Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)).normalized(), r.randf_range(0.1, 0.4))
		G.prisma(m, Transform3D(bs, lp), G.ccw(poly), -0.05, r.randf_range(0.05, 0.1), 0.02, G.tom(FRESCA, r.randf_range(0.8, 0.95)), {"ao_pe": 0.45, "pinc": r.randf()})
	return m.commit()

# a fenda de luz: fita em zigue-zague nas duas faces e no topo (material emis), um pouco à frente da pedra
static func malha_fenda(par: Dictionary, esp := 0.27) -> ArrayMesh:
	var m := G.Malha.new()
	var f: Array = par["fenda"]
	for face in [-1.0, 1.0]:
		var nz := Vector3(0, 0, face)
		# borda escura (a pedra rachada em volta) e o miolo de luz por cima
		for camada in 2:
			for i in f.size() - 1:
				var a: Vector2 = f[i]; var b: Vector2 = f[i + 1]
				var d := (b - a).normalized()
				var w := (0.035 + 0.025 * sin(i * 1.7)) * (1.0 if camada == 1 else 1.9) + (0.0 if camada == 1 else 0.012)
				var nn := Vector2(-d.y, d.x) * w
				var z: float = (esp + 0.004 * camada) * float(face)
				var cor := Color(0.5, 0.8, 1.0) if camada == 1 else Color(0.012, 0.012, 0.016)
				var ext := d * (0.0 if camada == 1 else 0.03)
				var i0 := m.v(Vector3(a.x - ext.x - nn.x, a.y - ext.y - nn.y, z), nz, cor)
				var i1 := m.v(Vector3(b.x + ext.x - nn.x, b.y + ext.y - nn.y, z), nz, cor)
				var i2 := m.v(Vector3(b.x + ext.x + nn.x, b.y + ext.y + nn.y, z), nz, cor)
				var i3 := m.v(Vector3(a.x - ext.x + nn.x, a.y - ext.y + nn.y, z), nz, cor)
				m.quad(i0, i1, i2, i3, nz)
	# no topo: um rasgo de luz atravessando a espessura
	var t: Vector2 = f[f.size() - 1]
	var y: float = float(par.get("topo_fenda", par["altura"])) + 0.012
	var j0 := m.v(Vector3(t.x - 0.06, y, -esp), Vector3.UP, Color(0.5, 0.8, 1.0))
	var j1 := m.v(Vector3(t.x + 0.05, y, -esp), Vector3.UP, Color(0.5, 0.8, 1.0))
	var j2 := m.v(Vector3(t.x + 0.03, y, esp), Vector3.UP, Color(0.5, 0.8, 1.0))
	var j3 := m.v(Vector3(t.x - 0.04, y, esp), Vector3.UP, Color(0.5, 0.8, 1.0))
	m.quad(j0, j1, j2, j3, Vector3.UP)
	return m.commit()

# ------------------------------------------------------------------ placa de runa redonda
# base: anel de pedra com 4 dentes (a placa assenta num aro), y de 0 a ~0,18
static func malha_placa_base() -> ArrayMesh:
	var m := G.Malha.new()
	var cor := G.tom(PEDRA, 0.95)
	var perf := [[0.8, -0.06, 0.45, 0.0], [0.8, 0.1, 0.85, 0.2], [0.77, 0.15, 1.0, 0.85], [0.71, 0.17, 1.0, 0.6], [0.62, 0.17, 1.0, 0.3], [0.59, 0.12, 0.6, -0.4], [0.57, 0.05, 0.4, -0.6]]
	G.torno(m, Transform3D.IDENTITY, perf, cor, {"lados": 24, "pinc": 0.3})
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var xf := Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.74, 0.17, sin(a) * 0.74))
		G.caixa(m, xf, Vector3(0.22, 0.1, 0.13), 0.025, G.tom(PEDRA, 1.08), {"pinc": 0.6, "ao_pe": 0.6})
	# chão do aro (escuro: a placa afunda nele)
	var ids := PackedInt32Array()
	for k in 16:
		var a := TAU * k / 16.0
		ids.append(m.v(Vector3(cos(a) * 0.58, 0.04, sin(a) * 0.58), Vector3.UP, Color(0.05, 0.05, 0.05), 0.3, 0.0, 0.2, 0.5))
	m.leque(ids, Vector3.UP)
	return m.commit()

# topo: disco de pedra (r 0,55) com o anel entalhado; a runa vem por cima (quad à parte, shader runa_fluxo)
static func malha_placa_topo() -> ArrayMesh:
	var m := G.Malha.new()
	var cor := G.tom(PEDRA, 1.06)
	var perf := [[0.54, -0.08, 0.6, 0.0], [0.54, 0.03, 0.9, 0.2], [0.52, 0.06, 1.0, 0.85], [0.47, 0.065, 1.0, 0.3],
		[0.45, 0.045, 0.55, -0.5], [0.42, 0.045, 0.55, -0.5], [0.4, 0.065, 1.0, 0.6], [0.0, 0.065, 1.0, 0.0]]
	G.torno(m, Transform3D.IDENTITY, perf, cor, {"lados": 24, "pinc": 0.4})
	return m.commit()

# quad da runa (UV de 0 a 1; a célula do atlas vem do material)
static func malha_runa(tam := 0.62, y := 0.068) -> ArrayMesh:
	var m := G.Malha.new()
	var h := tam * 0.5
	var c := Color(1, 1, 1)
	var i0 := m.v(Vector3(-h, y, -h), Vector3.UP, c, 1.0, 0.0, 0.0, 0.0)
	var i1 := m.v(Vector3(h, y, -h), Vector3.UP, c, 1.0, 0.0, 0.0, 1.0)
	var i2 := m.v(Vector3(h, y, h), Vector3.UP, c, 1.0, 0.0, 1.0, 1.0)
	var i3 := m.v(Vector3(-h, y, h), Vector3.UP, c, 1.0, 0.0, 1.0, 0.0)
	m.quad(i0, i1, i2, i3, Vector3.UP)
	# UV desta malha: UV = (u, v) direto (o v não passa pelo '1 - altura')
	for k in 4:
		var u := m.U[m.U.size() - 4 + k]
		m.U[m.U.size() - 4 + k] = Vector2(u.x, 1.0 - u.y)
	return m.commit()

# ------------------------------------------------------------------ estrado do cofre (2 degraus) e velas
# xf: no chão, no centro do cofre. Devolve as posições das chamas (para as luzes pintadas e o halo).
static func estrado(m: G.Malha, xf: Transform3D, seed_ := 9) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = seed_
	var cor := G.tom(PEDRA, 0.98)
	# raso na frente: o herói encosta para abrir o cofre (a colisão é o círculo de 0,6 do baú + os lados)
	G.prisma(m, xf, G.cortar_cantos(G.retangulo(2.3, 1.36), 0.05)[0], -0.15, 0.13, 0.035, cor, {"ao_pe": 0.4, "cortes": G.cortar_cantos(G.retangulo(2.3, 1.36), 0.05)[1], "pinc": 0.2})
	G.prisma(m, xf, G.cortar_cantos(G.retangulo(1.72, 1.14), 0.05)[0], 0.0, 0.25, 0.035, G.tom(cor, 1.05), {"ao_pe": 0.55, "cortes": G.cortar_cantos(G.retangulo(1.72, 1.14), 0.05)[1], "pinc": 0.7, "hgt0": 0.5})
	var chamas := []
	var cera := Color(0.62, 0.55, 0.42)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var base := Vector3(cx * 0.99, 0.13, cz * 0.52)
			# 2 ou 3 velas de alturas diferentes por canto, cera escorrida (base mais larga)
			for k in r.randi_range(1, 2):
				var o := base + Vector3(r.randf_range(-0.1, 0.1), 0, r.randf_range(-0.08, 0.08))
				var h := r.randf_range(0.12, 0.3)
				var rv := r.randf_range(0.03, 0.045)
				var pv := [[rv * 1.6, 0.0, 0.6, 0.0], [rv * 1.15, 0.03, 0.85, 0.2], [rv, 0.06, 0.9, 0.0], [rv, h, 1.0, 0.5], [rv * 0.7, h + 0.012, 1.0, 0.2]]
				G.torno(m, xf.translated_local(o), pv, G.tom(cera, r.randf_range(0.8, 1.05)), {"lados": 7, "tampa": true, "pinc": r.randf(), "luz_k": 0.2})
				chamas.append(xf * (o + Vector3(0, h + 0.06, 0)))
	return chamas

# chamas: losangos de 2 faces cruzadas (material emis), na ponta de cada vela
static func malha_chamas(pts: Array) -> ArrayMesh:
	var m := G.Malha.new()
	for p in pts:
		for k in 2:
			var a := PI * 0.5 * k + 0.4
			var d := Vector3(cos(a), 0, sin(a)) * 0.022
			var nz := Vector3(-d.z, 0, d.x).normalized()
			var c0 := Color(1.0, 0.62, 0.22); var c1 := Color(1.0, 0.9, 0.6)
			var i0 := m.v(p + Vector3(0, -0.035, 0), nz, c0)
			var i1 := m.v(p + d + Vector3(0, 0.0, 0), nz, c1)
			var i2 := m.v(p + Vector3(0, 0.06, 0), nz, c0)
			var i3 := m.v(p - d, nz, c1)
			m.quad(i0, i1, i2, i3, nz)
			m.quad(i0, i3, i2, i1, -nz)
	return m.commit()
