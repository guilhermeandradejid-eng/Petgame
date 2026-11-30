extends RefCounted
# Terreno da Fase da Expedição: campo de distância do chão andável (áreas + caminhos), altura (beira norte sobe em
# crista de pedra, beira sul cai no abismo, massas ao longe), máscaras do chão do shader 'chao' (musgo, úmido,
# trilha, ruína; lombada/tom em UV; oclusão/curvatura em UV2), malhas em blocos de 16 m (streaming por distância)
# e o espalhamento das peças (rochas de beira, fungos, cogumelos, grama, ruína, postes...).
# Tudo é gerado uma vez e guardado em res://fase/cache/terreno.res (o jogo só carrega).
const D = preload("res://fase/dados.gd")

const X0 := -56.0
const Z0 := -74.0
const X1 := 62.0
const Z1 := 16.0
const RES := 0.5            # grade do campo de distância e da altura (colisão)
const RES_M := 0.8          # grade da malha
const BLOCO := 16.0

var nx := 0
var nz := 0
var sdf := PackedFloat32Array()       # andável (inclui ponte e o nicho do segredo)
var alt := PackedFloat32Array()       # altura do terreno
var area := PackedByteArray()         # índice da área (D.ORDEM_AREAS) mais perto
var blocos: Array = []                # [{"mesh": ArrayMesh, "c": Vector3, "area": int}]
var espalho := {}                     # categoria -> Array de [x, y, z, yaw, s, area, extra]
var rn := FastNoiseLite.new()
var rn2 := FastNoiseLite.new()

func _init() -> void:
	rn.seed = 77; rn.frequency = 0.11; rn.fractal_octaves = 2
	rn2.seed = 13; rn2.frequency = 0.03; rn2.fractal_octaves = 3

# ================================================================== campo de distância
static func sd_elipse(p: Vector2, r: Vector2) -> float:
	var k0 := (p / r).length()
	var k1 := (p / (r * r)).length()
	if k1 < 1e-5:
		return -minf(r.x, r.y)
	return k0 * (k0 - 1.0) / k1

static func sd_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var pa := p - a; var ba := b - a
	var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * h).length()

static func sd_poli(p: Vector2, pts: Array) -> float:
	var d := 1e9
	for i in pts.size() - 1:
		d = minf(d, sd_seg(p, pts[i], pts[i + 1]))
	return d

static func smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)

# devolve [distância, área] ; com_ponte=false: forma do terreno (a ponte fica sobre o vazio)
func sdf_formas(p: Vector2, com_ponte: bool) -> Array:
	var d := 1e9
	var best := 1e9
	var ai := 0
	var wob := 0.9 * rn.get_noise_2d(p.x, p.y)
	for k in D.ORDEM_AREAS.size():
		var A: Dictionary = D.AREAS[D.ORDEM_AREAS[k]]
		var dk := sd_elipse(p - A["c"], A["r"]) + wob
		if dk < best:
			best = dk; ai = k
		d = smin(d, dk, 2.5)
	for c in D.CAMINHOS:
		if c.get("ponte", false) and not com_ponte:
			continue
		var dk := sd_poli(p, c["pts"]) - float(c["r"])
		if not c.get("ponte", false):
			dk += 0.35 * wob
		if dk < best:
			best = dk; ai = D.ORDEM_AREAS.find(c["area"])
		d = smin(d, dk, 1.5) if not c.get("ponte", false) else minf(d, dk)
	for e in D.EXTRAS:
		var dk := sd_elipse(p - e["c"], e["r"]) + 0.4 * wob
		if dk < best:
			best = dk; ai = D.ORDEM_AREAS.find(e["area"])
		d = smin(d, dk, 1.2)
	return [d, ai]

func dist_trilha(p: Vector2) -> float:
	var d := 1e9
	for t in D.TRILHAS:
		d = minf(d, sd_poli(p, t))
	for c in D.CAMINHOS:
		if not c.get("ponte", false) and c["id"] != "segredo":
			d = minf(d, sd_poli(p, c["pts"]))
	return d

# ================================================================== altura
func altura_bruta(p: Vector2, d: float, n: Vector2) -> float:
	# dentro: chão quase plano (ondula pouco), a bacia da poça afunda; fora: crista ao norte, abismo ao sul
	var ond := 0.16 * rn2.get_noise_2d(p.x * 2.0, p.y * 2.0) + 0.06 * rn.get_noise_2d(p.x * 3.0, p.y * 3.0)
	var pa: Dictionary = D.POCA_AGUA
	var kp: float = ((p - pa["c"]) / pa["r"]).length()
	var bacia := -0.5 * smoothstep(1.15, 0.55, kp)
	if d <= 0.0:
		return ond * smoothstep(0.0, -1.5, d) + bacia
	# fora do andável
	var norte := smoothstep(-0.2, -0.75, n.y)          # a beira olha para o norte (z-): crista estreita de pedra
	norte = clampf(norte + 0.25 * rn.get_noise_2d(p.x * 0.6 + 40.0, p.y * 0.6), 0.0, 1.0)
	var hw := 1.4 + 2.0 * (0.5 + 0.5 * rn2.get_noise_2d(p.x * 3.0 + 9.0, p.y * 3.0))
	var crista := hw * smoothstep(0.2, 1.3, d) * (1.0 - smoothstep(1.9, 3.2, d))
	var queda := D.ABISMO * smoothstep(0.15, 4.2, d)
	var e := lerpf(queda, crista + D.ABISMO * smoothstep(2.6, 7.0, d), norte)
	# massas ao longe (penhasco do Posto, paredões, agulhas)
	var hm := -1e9
	for m in D.MASSAS:
		var dm: float = (p - m[0]).length() + 1.6 * rn.get_noise_2d(p.x * 1.5, p.y * 1.5)
		var r: float = m[1]
		var k := smoothstep(r, r * 0.55, dm)
		if k > 0.0:
			hm = maxf(hm, lerpf(D.ABISMO, float(m[2]) * (0.85 + 0.15 * rn2.get_noise_2d(p.x * 5.0, p.y * 5.0)), k))
	if hm > -1e8:
		e = maxf(e, lerpf(e, hm, smoothstep(0.5, 2.5, d)))
	return e + ond * 0.5

# ================================================================== geração
func gerar() -> void:
	nx = int((X1 - X0) / RES) + 1
	nz = int((Z1 - Z0) / RES) + 1
	sdf.resize(nx * nz); alt.resize(nx * nz); area.resize(nx * nz)
	var sdt := PackedFloat32Array(); sdt.resize(nx * nz)
	for j in nz:
		for i in nx:
			var p := Vector2(X0 + i * RES, Z0 + j * RES)
			var a := sdf_formas(p, true)
			var b := sdf_formas(p, false)
			sdf[j * nx + i] = a[0]
			sdt[j * nx + i] = b[0]
			area[j * nx + i] = a[1]
	for j in nz:
		for i in nx:
			var p := Vector2(X0 + i * RES, Z0 + j * RES)
			var d := sdt[j * nx + i]
			var i0 := clampi(i - 1, 0, nx - 1); var i1 := clampi(i + 1, 0, nx - 1)
			var j0 := clampi(j - 1, 0, nz - 1); var j1 := clampi(j + 1, 0, nz - 1)
			var g := Vector2(sdt[j * nx + i1] - sdt[j * nx + i0], sdt[j1 * nx + i] - sdt[j0 * nx + i])
			var n := g.normalized() if g.length() > 1e-4 else Vector2(0, 1)
			alt[j * nx + i] = altura_bruta(p, d, n)
	gerar_malhas()
	espalhar()
	gerar_mapa()
	espalhar_grama()

func amostra(arr: PackedFloat32Array, p: Vector2) -> float:
	var fx := clampf((p.x - X0) / RES, 0.0, nx - 1.001)
	var fz := clampf((p.y - Z0) / RES, 0.0, nz - 1.001)
	var i := int(fx); var j := int(fz)
	var u := fx - i; var v := fz - j
	var a := arr[j * nx + i]; var b := arr[j * nx + i + 1]
	var c := arr[(j + 1) * nx + i]; var e := arr[(j + 1) * nx + i + 1]
	return lerpf(lerpf(a, b, u), lerpf(c, e, u), v)

func h(p: Vector2) -> float:
	return amostra(alt, p)

func d_andavel(p: Vector2) -> float:
	if p.x < X0 or p.x > X1 or p.y < Z0 or p.y > Z1:
		return 99.0
	return amostra(sdf, p)

func grad(p: Vector2) -> Vector2:
	var e := RES
	var g := Vector2(d_andavel(p + Vector2(e, 0)) - d_andavel(p - Vector2(e, 0)), d_andavel(p + Vector2(0, e)) - d_andavel(p - Vector2(0, e)))
	return g.normalized() if g.length() > 1e-5 else Vector2.ZERO

func area_de(p: Vector2) -> int:
	var i := clampi(int(round((p.x - X0) / RES)), 0, nx - 1)
	var j := clampi(int(round((p.y - Z0) / RES)), 0, nz - 1)
	return area[j * nx + i]

# ------------------------------------------------------------------ malhas em blocos
func gerar_malhas() -> void:
	blocos = []
	var bx := int(ceil((X1 - X0) / BLOCO)); var bz := int(ceil((Z1 - Z0) / BLOCO))
	var n := int(BLOCO / RES_M)
	for bj in bz:
		for bi in bx:
			var ox := X0 + bi * BLOCO; var oz := Z0 + bj * BLOCO
			# pula blocos que são só abismo (o fundo é névoa)
			var tem := false
			var soma := Vector3.ZERO; var cnt := 0
			for j in n + 1:
				for i in n + 1:
					var p := Vector2(ox + i * RES_M, oz + j * RES_M)
					var hh := h(p)
					if hh > D.ABISMO + 2.0:
						tem = true
					if d_andavel(p) < 0.0:
						soma += Vector3(p.x, 0, p.y); cnt += 1
			if not tem:
				continue
			var m := malha_bloco(ox, oz, n)
			var c := Vector3(ox + BLOCO * 0.5, 0, oz + BLOCO * 0.5)
			var ai := area_de(Vector2(c.x, c.z)) if cnt == 0 else area_de(Vector2(soma.x / cnt, soma.z / cnt))
			blocos.append({"mesh": m, "c": c, "area": ai})

func malha_bloco(ox: float, oz: float, n: int) -> ArrayMesh:
	var V := PackedVector3Array(); var C := PackedColorArray(); var U := PackedVector2Array(); var U2 := PackedVector2Array()
	var I := PackedInt32Array()
	var pa: Dictionary = D.POCA_AGUA
	for j in n + 1:
		for i in n + 1:
			var p := Vector2(ox + i * RES_M, oz + j * RES_M)
			var hh := h(p)
			V.append(Vector3(p.x, hh, p.y))
			var d := d_andavel(p)
			var ai := area_de(p)
			var an: String = D.ORDEM_AREAS[ai]
			# máscaras com causa
			var dt := dist_trilha(p)
			var trilha := smoothstep(1.0, 0.3, dt) * (1.0 if d < 0.3 else 0.0)
			if an == "pouso":
				trilha = maxf(trilha, 0.55 * smoothstep(4.5, 1.5, (p - D.CORDA).length()))
			var musgo := 0.0
			match an:
				"mata": musgo = 0.48
				"volta": musgo = 0.44
				"ninho": musgo = 0.12
				"pouso": musgo = 0.36
				"poca": musgo = 0.4
				"ruina": musgo = 0.3
			musgo += 0.22 * rn2.get_noise_2d(p.x * 4.0 + 50.0, p.y * 4.0)
			musgo += 0.18 * smoothstep(-2.5, -0.3, d) * (1.0 if d < 0.5 else 0.0)        # musgo junto da beira
			musgo *= 1.0 - 0.8 * smoothstep(0.4, 1.5, hh)                                    # crista: pedra nua
			musgo *= 1.0 - trilha * 0.8
			var kp: float = ((p - pa["c"]) / pa["r"]).length()
			var umido := smoothstep(1.7, 0.95, kp)
			umido = maxf(umido, smoothstep(5.0, 1.0, absf(p.x - D.CASCATA["x"])) * smoothstep(-48.0, -60.0, p.y) * 0.9)
			var ruina := 0.0
			if an == "ruina":
				ruina = smoothstep(0.2, -2.5, d) * 0.95
			elif an == "ninho":
				ruina = 0.35 * smoothstep(0.2, -2.0, d)
			elif an == "pouso":
				ruina = 0.25 * smoothstep(5.5, 2.0, (p - D.CORDA).length())
			C.append(Color(clampf(musgo, 0, 1), umido, trilha, ruina))
			# oclusão e curvatura pela vizinhança (vale = escuro, lombada = clara)
			var viz := (h(p + Vector2(1.5, 0)) + h(p - Vector2(1.5, 0)) + h(p + Vector2(0, 1.5)) + h(p - Vector2(0, 1.5))) * 0.25
			var lap := viz - hh
			var ao := clampf(1.0 - maxf(lap, 0.0) * 0.35, 0.25, 1.0)
			var viz2 := (h(p + Vector2(4, 0)) + h(p - Vector2(4, 0)) + h(p + Vector2(0, 4)) + h(p - Vector2(0, 4))) * 0.25
			ao = minf(ao, clampf(1.0 - maxf(viz2 - hh - 0.4, 0.0) * 0.12, 0.35, 1.0))
			var cv := clampf(-lap * 1.2, -1.0, 1.0)
			U.append(Vector2(clampf(-lap * 2.0, 0.0, 1.0), 1.0 - (0.5 + 0.5 * rn2.get_noise_2d(p.x * 0.4, p.y * 0.4))))
			U2.append(Vector2(ao, 1.0 - cv))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + 1; var c := a + n + 1; var e := c + 1
			I.append_array([a, b, e, a, e, c])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in V.size():
		st.set_color(C[k]); st.set_uv(U[k]); st.set_uv2(U2[k])
		st.add_vertex(V[k])
	for k in I:
		st.add_index(k)
	st.generate_normals()
	return st.commit()

# ------------------------------------------------------------------ espalhamento
func _add(cat: String, p: Vector2, yaw: float, s: float, extra := 0.0, dy := 0.0) -> void:
	if not espalho.has(cat):
		espalho[cat] = []
	espalho[cat].append([p.x, h(p) + dy, p.y, yaw, s, area_de(p), extra])

func espalhar() -> void:
	espalho = {}
	var rr := RandomNumberGenerator.new(); rr.seed = 2026
	var livre := func(p: Vector2, r: float) -> bool:
		for c in D.BAUS:
			if (p - c["p"]).length() < r + 1.4: return false
		for c in D.PLACAS:
			if (p - c["p"]).length() < r + 1.3: return false
		for c in D.SACOS:
			if (p - c["p"]).length() < r + 0.8: return false
		if (p - D.PESADO["p"]).length() < r + 1.8: return false
		if (p - D.CORDA).length() < r + 2.4 or (p - D.MANIVELA).length() < r + 1.6: return false
		if (p - D.ESCOMBROS["p"]).length() < r + D.ESCOMBROS["r"]: return false
		if (p - D.PAREDE_SEGREDO["p"]).length() < r + 2.0: return false
		return true
	# 1) rochas de beira: grandes na crista (norte), pequenas no lábio do abismo (sul)
	for k in 5200:
		var p := Vector2(rr.randf_range(X0 + 2, X1 - 2), rr.randf_range(Z0 + 2, Z1 - 2))
		var d := d_andavel(p)
		if d < 0.25 or d > 3.2:
			continue
		var hh := h(p)
		var e: float = rr.randf()
		if hh > 0.6 and d > 0.9 and e < 0.55:
			_add("rocha%d" % rr.randi_range(0, 2), p, rr.randf() * TAU, rr.randf_range(0.6, 1.35), 0.0, -0.3)
		elif hh < 0.2 and hh > -2.0 and d < 1.4 and e < 0.25:
			_add("rocha%d" % rr.randi_range(0, 2), p, rr.randf() * TAU, rr.randf_range(0.22, 0.5), 0.0, -0.1)
	# 2) pendentes: musgo e raiz caindo da beira do abismo (direção para fora)
	for k in 2600:
		var p := Vector2(rr.randf_range(X0 + 2, X1 - 2), rr.randf_range(Z0 + 2, Z1 - 2))
		var d := d_andavel(p)
		if d < 0.6 or d > 1.6 or h(p) > -0.3 or h(p) < -3.0:
			continue
		var g := grad(p)
		_add("pendente%d" % (k % 2), p, atan2(g.x, g.y), rr.randf_range(0.8, 1.4), 0.0, 0.05)
	# 3) chão andável: fungos gigantes, cogumelos, grama, samambaia, flores, musgo
	var n_amostras := 26000
	for k in n_amostras:
		var p := Vector2(rr.randf_range(X0 + 2, X1 - 2), rr.randf_range(Z0 + 2, Z1 - 2))
		var d := d_andavel(p)
		var an: String = D.ORDEM_AREAS[area_de(p)]
		var dt := dist_trilha(p)
		var na_agua := ((p - D.POCA_AGUA["c"]) / D.POCA_AGUA["r"]).length() < 1.08
		var naponte := false
		for c in D.CAMINHOS:
			if c.get("ponte", false) and sd_poli(p, c["pts"]) < 2.0:
				naponte = true
		if naponte or na_agua:
			continue
		var e: float = rr.randf()
		if d < 3.5 and d > -0.2:
			# beira: fungos gigantes (mata e volta) por fora do andável e cogumelos na borda
			var gg := grad(p)
			if (an == "mata" or an == "volta" or an == "poca") and d > 0.5 and gg.y < 0.15 and h(p) < 2.5 and (p - D.CORDA).length() > 11.0 and e < (0.12 if an == "mata" else 0.05):
				# fungos gigantes só ATRÁS do chão de jogo (ao norte ou dos lados): emolduram sem tapar a luta
				_add("fungo_gig%d" % rr.randi_range(0, 2), p, rr.randf() * TAU, rr.randf_range(0.7, 1.3) * (1.0 if gg.y < -0.3 else 0.7))
			elif e < 0.06 and h(p) > -0.6:
				_add("cogu%d" % rr.randi_range(0, 2), p, rr.randf() * TAU, rr.randf_range(0.8, 1.3))
			elif e < 0.22 and h(p) > -0.4 and h(p) < 2.5:
				_add("samambaia", p, rr.randf() * TAU, rr.randf_range(0.7, 1.2))
			continue
		if d > -0.2:
			continue
		# dentro do andável
		if (an == "mata" or an == "volta") and dt > 2.6 and d < -1.0 and e < (0.03 if an == "mata" else 0.012) and livre.call(p, 1.6):
			_add("fungo_med%d" % rr.randi_range(0, 2), p, rr.randf() * TAU, rr.randf_range(0.8, 1.2), 1.0)   # extra=1: colide
			continue
		if dt < 1.1 and an != "ruina":
			if e < 0.01:
				_add("pedrisco", p, rr.randf() * TAU, rr.randf_range(0.25, 0.45))
			continue
		var dens_grama := {"mata": 0.55, "volta": 0.5, "pouso": 0.35, "poca": 0.35, "ruina": 0.18, "ninho": 0.12}
		if e < 0.018 * (2.0 if an == "mata" else 0.8) and livre.call(p, 0.4):
			_add("cogu%d" % rr.randi_range(0, 2), p, rr.randf() * TAU, rr.randf_range(0.7, 1.2))
		elif e < 0.03 and an != "ninho" and livre.call(p, 0.3):
			_add("flor", p, rr.randf() * TAU, rr.randf_range(0.8, 1.2))
		elif e < 0.06 and livre.call(p, 0.3):
			_add("musgo", p, rr.randf() * TAU, rr.randf_range(0.7, 1.3))
		elif e < 0.06 + float(dens_grama[an]) * smoothstep(0.6, 1.8, dt) and livre.call(p, 0.2):
			# v4: a grama saiu daqui (gramados em espalhar_grama). Só gasta o RNG como antes: as peças seguintes
			# (rochas da poça, lajes, colunas, postes) ficam exatamente onde estavam
			if d <= -1.5:
				rr.randi_range(0, 2)
			rr.randf(); rr.randf_range(0.8, 1.25)
	# 3b) beira da poça: pedras meio afundadas, cogumelos e samambaias na linha d'água
	for k in 260:
		var a := rr.randf() * TAU
		var kp := rr.randf_range(0.95, 1.35)
		var p := D.POCA_AGUA["c"] + Vector2(cos(a) * D.POCA_AGUA["r"].x, sin(a) * D.POCA_AGUA["r"].y) * kp
		if d_andavel(p) > -0.3 or not livre.call(p, 0.4) or dist_trilha(p) < 1.0:
			continue
		var e2 := rr.randf()
		if e2 < 0.18:
			_add("rocha%d" % rr.randi_range(0, 2), p, rr.randf() * TAU, rr.randf_range(0.2, 0.42), 0.0, -0.12)
		elif e2 < 0.45:
			_add("cogu%d" % rr.randi_range(0, 2), p, rr.randf() * TAU, rr.randf_range(0.9, 1.4))
		elif e2 < 0.7:
			_add("samambaia", p, rr.randf() * TAU, rr.randf_range(0.8, 1.3))
	# 4) Ruína de Thessimor: lajes, anel de colunas (algumas tombadas), tambores caídos
	var rc := Vector2(-27.0, -45.5)
	for k in 130:
		var p := rc + Vector2(rr.randf_range(-11, 11), rr.randf_range(-8.5, 8.5))
		if d_andavel(p) > -0.6 or not livre.call(p, 0.5) or rr.randf() < 0.5 * smoothstep(4.0, 9.0, (p - rc).length()):
			continue
		_add("ladrilho%d" % rr.randi_range(0, 1), p, rr.randf_range(-0.2, 0.2), rr.randf_range(1.1, 1.6), 0.0, 0.02)
	for k in 10:
		var a := TAU * k / 10.0 + 0.2
		var p := rc + Vector2(cos(a) * 9.0, sin(a) * 6.8)
		if not livre.call(p, 0.8) or dist_trilha(p) < 1.5:
			continue
		if d_andavel(p) > -0.4:
			p = p.lerp(rc, 0.12)
		_add("coluna", p, rr.randf() * TAU, rr.randf_range(1.6, 2.3), 1.0)          # de pé (colide)
	for k in 4:
		var p := rc + Vector2(rr.randf_range(-8, 8), rr.randf_range(-5, 5))
		if not livre.call(p, 1.2) or dist_trilha(p) < 1.6:
			continue
		_add("coluna_caida", p, rr.randf() * TAU, rr.randf_range(1.5, 2.0), 1.0)
	# 5) postes de lanterna da guilda ao longo dos caminhos (marcam a rota), no lado de dentro da curva
	for c in D.CAMINHOS:
		if c.get("ponte", false) or c["id"] == "segredo":
			continue
		var pts: Array = c["pts"]
		var acc := 3.0
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
			var L := (b - a).length()
			var t := acc
			while t < L:
				var dirv := (b - a) / L
				var lado := Vector2(-dirv.y, dirv.x) * (float(c["r"]) - 0.5) * (1.0 if int(t) % 2 == 0 else -1.0)
				var p := a + dirv * t + lado
				if d_andavel(p) < -0.2:
					_add("poste", p, atan2(-lado.x, -lado.y) + PI * 0.5, 1.0, 0.0)
				t += 10.0
			acc = t - L
	for q in [Vector2(-3.8, -4.6), Vector2(4.6, -1.0), Vector2(-24.0, -20.0), Vector2(-21.5, -41.0), Vector2(-32.5, -41.0), Vector2(-1.0, -45.5), Vector2(13.0, -45.0), Vector2(36.5, -40.0), Vector2(45.5, -45.5)]:
		if d_andavel(q) < -0.3:
			_add("poste", q, rr.randf() * TAU, 1.0, 0.0)

# ================================================================== v4: mapa do chão e gramados
# MAPA DO CHÃO: máscara RGBA8 na mesma grade de sdf/alt (0,5 m), assada aqui e lida pela grama 3D, pelo leito
# pintado no chão e pelas transições (contrato em shaders/gramado.gdshaderinc). R = gramado (densidade e altura),
# G = secura (0 viçosa, 1 palha), B = detritos (lascas, gravetos), A = seixos. A grama nasce de R e o chão embaixo
# dela é pintado na mesma forma e na cor da raiz: o gramado tem causa e não flutua sobre a pedra.
# Botões de direção de arte: GRAMA_BASE (quanto gramado por área), GRAMA_SECO (paleta) e os passos das grades.
const GRAMA_BASE := {"mata": 0.62, "volta": 0.58, "poca": 0.55, "pouso": 0.5, "ruina": 0.34, "ninho": 0.15}
const GRAMA_SECO := {"mata": 0.05, "poca": 0.0, "volta": 0.25, "pouso": 0.35, "ruina": 0.55, "ninho": 0.85}
const GRAMA_PASSO := 7                 # [x, y, z, yaw, s (sinal = espelho), hk (escala da altura), área]
var mapa := PackedByteArray()          # nx * nz * 4 (RGBA8); vazio = cache antigo (sem gramados)
var grama := {}                        # "tapete" | "tapete2" | "touceira" | "alta" -> PackedFloat32Array
var _mr := PackedFloat32Array(); var _mg := PackedFloat32Array()
var _mb := PackedFloat32Array(); var _ma := PackedFloat32Array()

# rasteriza um disco num canal (só a caixa dele): modo 0 tira (folga), 1 põe o máximo
func _disco(canal: int, c: Vector2, r_in: float, r_out: float, v: float, modo: int) -> void:
	var i0 := maxi(int(floor((c.x - r_out - X0) / RES)), 0); var i1 := mini(int(ceil((c.x + r_out - X0) / RES)), nx - 1)
	var j0 := maxi(int(floor((c.y - r_out - Z0) / RES)), 0); var j1 := mini(int(ceil((c.y + r_out - Z0) / RES)), nz - 1)
	var arr: PackedFloat32Array = [_mr, _mg, _mb, _ma][canal]
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var f := v * smoothstep(r_out, r_in, (Vector2(X0 + i * RES, Z0 + j * RES) - c).length())
			var k := j * nx + i
			arr[k] = maxf(arr[k] - f, 0.0) if modo == 0 else maxf(arr[k], f)

func gerar_mapa() -> void:
	var rg := FastNoiseLite.new()
	rg.seed = 31; rg.noise_type = FastNoiseLite.TYPE_SIMPLEX; rg.frequency = 0.16; rg.fractal_octaves = 2
	var rw := FastNoiseLite.new()
	rw.seed = 57; rw.noise_type = FastNoiseLite.TYPE_SIMPLEX; rw.frequency = 0.18; rw.fractal_octaves = 1
	var n := nx * nz
	_mr = PackedFloat32Array(); _mr.resize(n); _mg = PackedFloat32Array(); _mg.resize(n)
	_mb = PackedFloat32Array(); _mb.resize(n); _ma = PackedFloat32Array(); _ma.resize(n)
	var pa: Dictionary = D.POCA_AGUA
	for j in nz:
		for i in nx:
			var k := j * nx + i
			var p := Vector2(X0 + i * RES, Z0 + j * RES)
			var an: String = D.ORDEM_AREAS[area[k]]
			_mg[k] = float(GRAMA_SECO[an]) + 0.15 * rg.get_noise_2d(p.x * 0.6 + 90.0, p.y * 0.6)
			var d := sdf[k]
			if d > 0.05:
				continue
			# manchas de 5 a 8 m com a borda distorcida, mais um grão de ~2 m
			var w := Vector2(rw.get_noise_2d(p.x, p.y), rw.get_noise_2d(p.x + 71.0, p.y - 13.0)) * 2.2
			var m := 0.65 * (0.5 + 0.5 * rg.get_noise_2d(p.x + w.x, p.y + w.y)) + 0.35 * (0.5 + 0.5 * rg.get_noise_2d(p.x * 2.8 + 40.0, p.y * 2.8 - 7.0))
			var dt := dist_trilha(p)
			var kp: float = ((p - pa["c"]) / pa["r"]).length()
			var r := m + float(GRAMA_BASE[an]) - 0.5
			r -= 0.9 * smoothstep(1.8, 0.7, dt)            # trilha batida limpa
			r -= 1.2 * smoothstep(1.25, 1.02, kp)          # água
			r -= 0.8 * smoothstep(0.4, 1.5, alt[k])        # crista: pedra nua
			if an == "pouso":
				r -= 0.7 * smoothstep(4.5, 2.0, (p - D.CORDA).length())   # chão pisado do acampamento
			_mr[k] = clampf(r, 0.0, 1.0) * smoothstep(0.05, -0.3, d)
			# seixos: faixa na borda da trilha
			_ma[k] = 0.75 * smoothstep(0.5, 1.0, dt) * (1.0 - smoothstep(1.1, 1.8, dt))
			if an == "ninho":
				_mb[k] = 0.6
	# folga em volta das peças de jogo (baús, placas, sacos, berço, corda, guincho, escombros, parede)
	for c in D.BAUS:
		_disco(0, c["p"], 1.0, 2.0, 1.0, 0)
	for c in D.PLACAS:
		_disco(0, c["p"], 1.1, 2.1, 1.0, 0)
	for c in D.SACOS:
		_disco(0, c["p"], 0.5, 1.3, 0.8, 0)
	_disco(0, D.PESADO["p"], 1.6, 2.8, 1.0, 0)
	_disco(0, D.CORDA, 1.8, 3.0, 1.0, 0)
	_disco(0, D.MANIVELA, 1.2, 2.2, 1.0, 0)
	_disco(0, D.ESCOMBROS["p"], D.ESCOMBROS["r"], D.ESCOMBROS["r"] + 1.2, 1.0, 0)
	_disco(0, D.PAREDE_SEGREDO["p"], 1.6, 2.6, 1.0, 0)
	# lajes da ruína: a grama fica nas frestas; detritos em volta dos fungos; seixos em volta de colunas/escombros
	for cat in ["ladrilho0", "ladrilho1"]:
		for it in espalho.get(cat, []):
			_disco(0, Vector2(it[0], it[2]), 0.45 * float(it[4]), 0.75 * float(it[4]), 0.9, 0)
	for cat in espalho:
		var fg: bool = cat.begins_with("fungo_")
		var col: bool = cat.begins_with("coluna")
		if not (fg or col):
			continue
		for it in espalho[cat]:
			var c := Vector2(it[0], it[2])
			if fg:
				_disco(2, c, 0.6, 2.5 * (1.6 if cat.begins_with("fungo_gig") else 1.0), 0.85, 1)
			else:
				_disco(3, c, 0.5, 1.6, 0.5, 1)
	_disco(3, D.ESCOMBROS["p"], D.ESCOMBROS["r"], D.ESCOMBROS["r"] + 1.5, 0.6, 1)
	# a secura passa suave de uma área para a outra pelos caminhos (3 borrões 3x3)
	for _passada in 3:
		var g2 := _mg.duplicate()
		for j in range(1, nz - 1):
			for i in range(1, nx - 1):
				var s := 0.0
				for dj in [-1, 0, 1]:
					for di in [-1, 0, 1]:
						s += _mg[(j + dj) * nx + i + di]
				g2[j * nx + i] = s / 9.0
		_mg = g2
	# seixos também na franja do gramado (a pedra solta onde a grama acaba)
	mapa = PackedByteArray(); mapa.resize(n * 4)
	for k in n:
		var fr := smoothstep(0.2, 0.36, _mr[k]) * (1.0 - smoothstep(0.42, 0.55, _mr[k])) * 0.45
		mapa[k * 4] = int(clampf(_mr[k], 0.0, 1.0) * 255.0)
		mapa[k * 4 + 1] = int(clampf(_mg[k], 0.0, 1.0) * 255.0)
		mapa[k * 4 + 2] = int(clampf(_mb[k], 0.0, 1.0) * 255.0)
		mapa[k * 4 + 3] = int(clampf(maxf(_ma[k], fr), 0.0, 1.0) * 255.0)
	_mr = PackedFloat32Array(); _mg = PackedFloat32Array(); _mb = PackedFloat32Array(); _ma = PackedFloat32Array()

# lê o mapa (bilinear) num ponto: Color(R, G, B, A)
func mapa_em(p: Vector2) -> Color:
	if mapa.is_empty():
		return Color(0, 0, 0, 0)
	var fx := clampf((p.x - X0) / RES, 0.0, nx - 1.001)
	var fz := clampf((p.y - Z0) / RES, 0.0, nz - 1.001)
	var i := int(fx); var j := int(fz)
	var u := fx - i; var v := fz - j
	var r := Color()
	for c in 4:
		var a := mapa[(j * nx + i) * 4 + c]; var b := mapa[(j * nx + i + 1) * 4 + c]
		var e := mapa[((j + 1) * nx + i) * 4 + c]; var f := mapa[((j + 1) * nx + i + 1) * 4 + c]
		r[c] = lerpf(lerpf(a, b, u), lerpf(e, f, u), v) / 255.0
	return r

func textura_mapa() -> ImageTexture:
	if mapa.is_empty():
		return null
	return ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RGBA8, mapa))

# onde a grama não nasce (as mesmas folgas do espalho; a lambda de espalhar() fica como está)
func _livre(p: Vector2, r: float) -> bool:
	for c in D.BAUS:
		if (p - c["p"]).length() < r + 1.4: return false
	for c in D.PLACAS:
		if (p - c["p"]).length() < r + 1.3: return false
	for c in D.SACOS:
		if (p - c["p"]).length() < r + 0.8: return false
	if (p - D.PESADO["p"]).length() < r + 1.8: return false
	if (p - D.CORDA).length() < r + 2.4 or (p - D.MANIVELA).length() < r + 1.6: return false
	if (p - D.ESCOMBROS["p"]).length() < r + D.ESCOMBROS["r"]: return false
	if (p - D.PAREDE_SEGREDO["p"]).length() < r + 2.0: return false
	return true

func _grama_ok(p: Vector2, r: float) -> bool:
	if ((p - D.POCA_AGUA["c"]) / D.POCA_AGUA["r"]).length() < 1.08:
		return false
	for c in D.CAMINHOS:
		if c.get("ponte", false) and sd_poli(p, c["pts"]) < 2.0:
			return false
	return _livre(p, r)

func _add_grama(tipo: String, p: Vector2, yaw: float, s: float, hk: float) -> void:
	if not grama.has(tipo):
		grama[tipo] = PackedFloat32Array()
	grama[tipo].append_array(PackedFloat32Array([p.x, h(p) - 0.015, p.y, yaw, s, hk, float(area_de(p))]))

# GRAMADOS: manchas de lâminas espalhadas pelo R do mapa (RNG próprio: não mexe no espalho das outras peças).
#   tapete: mancha de ~0,55 m de raio em grade de 0,7 m (o gramado em si); tapete2: a mesma grade deslocada
#   meia célula (camada extra da qualidade média); touceira: miolo dos gramados; alta: beira norte e lados
#   (nunca no lábio sul, entre a câmera e o herói) e em anel em volta de fungos, colunas e rochas.
func espalhar_grama() -> void:
	grama = {}
	if mapa.is_empty():
		return
	var rr := RandomNumberGenerator.new(); rr.seed = 4242
	for camada in 2:
		var sp := 0.7
		var off := 0.5 * sp * camada
		for jj in int((Z1 - Z0) / sp):
			for ii in int((X1 - X0) / sp):
				var p := Vector2(X0 + off + (ii + 0.5) * sp, Z0 + off + (jj + 0.5) * sp) + Vector2(rr.randf_range(-0.45, 0.45), rr.randf_range(-0.45, 0.45)) * sp
				var u := rr.randf()
				var yaw := rr.randf_range(-0.45, 0.45); var s := rr.randf_range(0.85, 1.15) * (1.0 if rr.randf() < 0.5 else -1.0)
				var mr := mapa_em(p).r
				if u >= smoothstep(0.3, 0.6, mr) or not _grama_ok(p, 0.25):
					continue
				_add_grama("tapete" if camada == 0 else "tapete2", p, yaw, s, lerpf(0.6, 1.0, smoothstep(0.35, 0.75, mr)))
	# touceiras no miolo
	for jj in int((Z1 - Z0) / 1.5):
		for ii in int((X1 - X0) / 1.5):
			var p := Vector2(X0 + (ii + 0.5) * 1.5, Z0 + (jj + 0.5) * 1.5) + Vector2(rr.randf_range(-0.6, 0.6), rr.randf_range(-0.6, 0.6))
			var u := rr.randf()
			var yaw := rr.randf_range(-0.4, 0.4); var s := rr.randf_range(0.8, 1.2) * (1.0 if rr.randf() < 0.5 else -1.0)
			var mr := mapa_em(p).r
			if mr < 0.62 or u > 0.55 or not _grama_ok(p, 0.3):
				continue
			_add_grama("touceira", p, yaw, s, lerpf(0.75, 1.0, smoothstep(0.62, 0.9, mr)))
	# alta na beira (norte e lados)
	for jj in int((Z1 - Z0) / 0.9):
		for ii in int((X1 - X0) / 0.9):
			var p := Vector2(X0 + (ii + 0.5) * 0.9, Z0 + (jj + 0.5) * 0.9) + Vector2(rr.randf_range(-0.4, 0.4), rr.randf_range(-0.4, 0.4))
			var u := rr.randf()
			var yaw := rr.randf_range(-0.4, 0.4); var s := rr.randf_range(0.8, 1.2) * (1.0 if rr.randf() < 0.5 else -1.0)
			var hk := rr.randf_range(0.75, 1.1)
			var d := d_andavel(p)
			if d < -1.4 or d > -0.25 or u > 0.6:
				continue
			if grad(p).y > 0.3 or mapa_em(p).r < 0.2 or not _grama_ok(p, 0.3):
				continue
			_add_grama("alta", p, yaw, s, hk)
	# alta em anel em volta de fungos, colunas e rochas (dentro do andável)
	for cat in espalho:
		var rb := 0.0
		if cat.begins_with("fungo_med"):
			rb = 0.55
		elif cat == "coluna":
			rb = 0.6
		elif cat.begins_with("rocha"):
			rb = 0.5
		else:
			continue
		for it in espalho[cat]:
			var c := Vector2(it[0], it[2])
			var rc := rb * float(it[4])
			if d_andavel(c) > 0.3 or grad(c).y > 0.5 and d_andavel(c) > -1.0:
				continue
			var nn := rr.randi_range(3, 6)
			var a0 := rr.randf() * TAU
			for q in nn:
				var a := a0 + TAU * q / nn + rr.randf_range(-0.4, 0.4)
				var p := c + Vector2(cos(a), sin(a)) * (rc + rr.randf_range(0.1, 0.45))
				var yaw := rr.randf_range(-0.4, 0.4); var s := rr.randf_range(0.75, 1.1) * (1.0 if rr.randf() < 0.5 else -1.0)
				if d_andavel(p) > -0.2 or mapa_em(p).r < 0.12 or not _grama_ok(p, 0.2):
					continue
				_add_grama("alta", p, yaw, s, rr.randf_range(0.6, 1.0))
	var msg := "GRAMA espalho:"
	for tipo in grama:
		msg += " %s=%d" % [tipo, grama[tipo].size() / GRAMA_PASSO]
	print(msg)

# ================================================================== cache
func salvar(path: String) -> void:
	var r := Resource.new()
	r.set_meta("versao", D.VERSAO)
	r.set_meta("nx", nx); r.set_meta("nz", nz)
	r.set_meta("sdf", sdf); r.set_meta("alt", alt); r.set_meta("area", area)
	var ms := []; var cs := []; var ars := []
	for b in blocos:
		ms.append(b["mesh"]); cs.append(b["c"]); ars.append(b["area"])
	r.set_meta("malhas", ms); r.set_meta("centros", cs); r.set_meta("areas_b", ars)
	r.set_meta("espalho", espalho)
	r.set_meta("mapa", mapa); r.set_meta("grama", grama)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var err := ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS)
	print("FASE cache salvo ", path, " err=", err)

func carregar(path: String) -> bool:
	if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
		return false
	var r: Resource = load(path)
	if r == null or int(r.get_meta("versao", -1)) != D.VERSAO:
		return false
	nx = r.get_meta("nx"); nz = r.get_meta("nz")
	sdf = r.get_meta("sdf"); alt = r.get_meta("alt"); area = r.get_meta("area")
	blocos = []
	var ms: Array = r.get_meta("malhas"); var cs: Array = r.get_meta("centros"); var ars: Array = r.get_meta("areas_b")
	for i in ms.size():
		blocos.append({"mesh": ms[i], "c": cs[i], "area": ars[i]})
	espalho = r.get_meta("espalho")
	mapa = r.get_meta("mapa", PackedByteArray()); grama = r.get_meta("grama", {})
	return true
