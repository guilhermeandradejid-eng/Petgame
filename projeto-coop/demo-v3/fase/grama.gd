extends RefCounted
# GRAMADOS DA FASE (v4). A grama nasce do mapa do chão assado no cache (terreno.gd gerar_mapa / espalhar_grama) em
# três tipos de mancha procedural, todas MultiMesh por área (1 chamada de desenho por tipo por área):
#   tapete   mancha de ~0,55 m de raio com 52 lâminas de 1 triângulo (13 a 28 cm): o gramado em si;
#   touceira 14 lâminas curvas de 2 segmentos (25 a 42 cm) no miolo dos gramados;
#   alta     10 lâminas de 3 segmentos (50 a 85 cm), pontas caídas, na beira norte/lados e em volta de fungos,
#            colunas e rochas.
# A face das lâminas olha para a câmera de jogo (+z, giro de ±55°): o dobro de área visível por triângulo e nada
# de lâmina de perfil serrilhando (msaa desligado). A raiz de cada lâmina vai em COLOR.ba (o shader balança e
# encolhe a lâmina pela raiz). O chão embaixo é pintado pelo mesmo mapa (leito, chao.gdshader).
# Memória: uma textura RG8 na grade do mapa guarda o código de tempo da última PISADA (R) e do último CORTE (G);
# o shader deita a grama por ~5 s e a corta por ~12 s. A camada 'tapete2' (o dobro de tapete) liga na qualidade
# média (definir_qualidade) e no pc=1.
const P = preload("res://fase/pecas.gd")
const D = preload("res://fase/dados.gd")
const T = preload("res://fase/terreno.gd")

const FIM_IPHONE := 34.0              # a grama termina de encolher no leito a esta distância da câmera
const FIM_PC := 60.0
const PIS_PASSO := 0.15               # s entre carimbos das pisadas
const COD_MIN := 150.0                # o código de tempo fica entre 150 e 250 (0 = nunca); 0,1 s por código

var fase = null
var ter = null
var tex_mapa: ImageTexture = null
var mats := {}                        # tipo -> ShaderMaterial
var nos := {}                         # tipo -> [MultiMeshInstance3D]
var alta_pts: Array = []              # [Vector3, área] (vagalumes)
var contagem := {}                    # área -> {tipo: [instâncias, triângulos]}
# memória das pisadas e dos cortes
var pis := PackedByteArray()
var img_pis: Image = null
var tex_pis: ImageTexture = null
var t := 0.0
var t_base := 0.0
var acc := 0.0
var sujo := false
var marcados := {}                    # índice do texel -> true (para o rebase do código)
var ultimo := {}                      # herói -> Vector2 do último carimbo
var extra_on := false

# ================================================================== malhas procedurais
# uma lâmina: raiz (local), meia largura (vetor), inclinação total (xz), altura, segmentos, queda da ponta
static func _lamina(st: SurfaceTool, ib: Array, raiz: Vector3, w: Vector3, lean: Vector2, alt: float, seg: int, queda: float, cor: Color, ao: float) -> void:
	var base: int = ib[0]
	var nv := 0
	for i in seg:
		var tt := float(i) / seg
		var c := raiz + Vector3(lean.x, 0, lean.y) * tt * tt + Vector3.UP * alt * (tt - queda * tt * tt)
		var ww := w * (1.0 - 0.85 * tt)
		for lado in 2:
			st.set_color(cor); st.set_uv(Vector2(float(lado), tt)); st.set_uv2(Vector2(ao, 0.0)); st.set_normal(Vector3.UP)
			st.add_vertex(c + ww * (1.0 if lado == 1 else -1.0))
			nv += 1
	st.set_color(cor); st.set_uv(Vector2(0.5, 1.0)); st.set_uv2(Vector2(ao, 0.0)); st.set_normal(Vector3.UP)
	st.add_vertex(raiz + Vector3(lean.x, 0, lean.y) + Vector3.UP * alt * (1.0 - queda))
	nv += 1
	for i in seg - 1:
		var a := base + i * 2
		st.add_index(a); st.add_index(a + 1); st.add_index(a + 3)
		st.add_index(a); st.add_index(a + 3); st.add_index(a + 2)
	var a2 := base + (seg - 1) * 2
	st.add_index(a2); st.add_index(a2 + 1); st.add_index(a2 + 2)
	ib[0] = base + nv

# mancha de lâminas: n lâminas em disco de raio 'raio' (2 ou 3 sub-tufos), altura em domo, inclinadas para fora
static func malha_mancha(semente: int, n: int, raio: float, h0: float, h1: float, larg: float, seg: int, queda: float, abre: Vector2) -> ArrayMesh:
	var rr := RandomNumberGenerator.new(); rr.seed = semente
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var subs := []
	for k in rr.randi_range(2, 3):
		var a := rr.randf() * TAU
		subs.append(Vector2(cos(a), sin(a)) * raio * rr.randf_range(0.25, 0.5))
	var ib := [0]
	for b in n:
		var c: Vector2 = subs[b % subs.size()] if rr.randf() < 0.65 else Vector2.ZERO
		var a := rr.randf() * TAU
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * raio * 0.6 * sqrt(rr.randf())
		if p.length() > raio:
			p = p.normalized() * raio
		var rn := p.length() / raio
		var alt := rr.randf_range(h0, h1) * (1.0 - 0.35 * rn)
		var fora := p.normalized() if p.length() > 0.02 else Vector2.from_angle(rr.randf() * TAU)
		var lean := fora * alt * rr.randf_range(abre.x, abre.y) + Vector2(rr.randf_range(-1, 1), rr.randf_range(-1, 1)) * alt * 0.08
		var giro := rr.randf_range(-0.96, 0.96)                 # ±55°: a face olha para a câmera (+z)
		var w := Vector3(cos(giro), 0.0, sin(giro)) * larg * rr.randf_range(0.8, 1.2) * 0.5
		var cor := Color(rr.randf(), rr.randf(), clampf(p.x / 1.6 + 0.5, 0.0, 1.0), clampf(p.y / 1.6 + 0.5, 0.0, 1.0))
		_lamina(st, ib, Vector3(p.x, 0.0, p.y), w, lean, alt, seg, queda * rr.randf_range(0.6, 1.2), cor, clampf(1.0 - rn, 0.0, 1.0))
	return st.commit()

static func malha_tapete(semente := 11, n := 52) -> ArrayMesh:
	return malha_mancha(semente, n, 0.55, 0.13, 0.28, 0.072, 1, 0.0, Vector2(0.1, 0.35))

static func malha_touceira(semente := 23) -> ArrayMesh:
	return malha_mancha(semente, 14, 0.22, 0.25, 0.42, 0.07, 2, 0.12, Vector2(0.2, 0.45))

static func malha_alta(semente := 37) -> ArrayMesh:
	return malha_mancha(semente, 10, 0.3, 0.5, 0.85, 0.08, 3, 0.3, Vector2(0.3, 0.6))

# samambaia procedural (v4, 119 triângulos no lugar dos 574 da GLB): 7 frondes em roseta, cada uma uma espinha que
# sobe e cai com 8 pares de folíolos de 1 triângulo, menores na ponta. Atributos do planta.gdshader: UV.y da base à
# ponta, UV.x através (0,5 na espinha = nervura clara), COLOR.r aleatório por fronde, COLOR.g para a mancha.
static func malha_samambaia(semente := 5) -> ArrayMesh:
	var rr := RandomNumberGenerator.new(); rr.seed = semente
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nf := 7
	var a0 := rr.randf() * TAU
	for f in nf:
		var a := a0 + TAU * f / nf + rr.randf_range(-0.25, 0.25)
		var dv := Vector3(cos(a), 0.0, sin(a))
		var lado := Vector3(-dv.z, 0.0, dv.x)
		var comp := rr.randf_range(0.3, 0.4)
		var alt := rr.randf_range(0.09, 0.14)
		var cor := Color(rr.randf(), rr.randf(), 0.0, 1.0)
		var esp := func(tt: float) -> Vector3:
			return dv * comp * tt + Vector3.UP * alt * sin(PI * minf(tt * 0.62, 1.0)) * (1.0 - 0.35 * tt * tt)
		var npar := 8
		for k in npar:
			var t0 := (k + 0.15) / (npar + 0.6)
			var t1 := t0 + 0.09
			var w := 0.095 * (1.0 - 0.65 * t0) * rr.randf_range(0.85, 1.15)
			for s in [-1.0, 1.0]:
				var ponta: Vector3 = esp.call(t0 + 0.07) + lado * w * s - Vector3.UP * 0.012
				var vs: Array = [esp.call(t0), esp.call(t1), ponta]
				var us := [Vector2(0.5, t0), Vector2(0.5, t1), Vector2(0.5 - 0.5 * s, t0 + 0.07)]
				for i in 3:
					st.set_color(cor); st.set_uv(us[i]); st.set_normal(Vector3.UP)
					st.add_vertex(vs[i])
		# ponta da fronde
		var tf := (npar + 0.15) / (npar + 0.6)
		var vp: Array = [esp.call(tf) - lado * 0.012, esp.call(tf) + lado * 0.012, esp.call(1.0)]
		var up := [Vector2(0.0, tf), Vector2(1.0, tf), Vector2(0.5, 1.0)]
		for i in 3:
			st.set_color(cor); st.set_uv(up[i]); st.set_normal(Vector3.UP)
			st.add_vertex(vp[i])
	return st.commit()

# almofada de musgo procedural (v4, 18 triângulos no lugar dos 324 da GLB, para ~4 px na tela): 3 calombos baixos
# com a cor de vértice em gradiente para o tufo.gdshader (mais claro no topo)
static func malha_almofada(semente := 9) -> ArrayMesh:
	var rr := RandomNumberGenerator.new(); rr.seed = semente
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var topo := Color(0.08, 0.14, 0.05); var pe := Color(0.03, 0.06, 0.03)
	var base := 0
	for k in 3:
		var c := Vector3(cos(TAU * k / 3.0 + 0.5), 0.0, sin(TAU * k / 3.0 + 0.5)) * 0.028 * (1.0 if k > 0 else 0.4)
		var r := rr.randf_range(0.032, 0.042) * (1.25 if k == 0 else 1.0)
		st.set_color(topo); st.set_normal(Vector3.UP); st.add_vertex(c + Vector3.UP * r * rr.randf_range(1.0, 1.3))
		for i in 6:
			var a := TAU * i / 6.0 + k
			st.set_color(pe); st.set_normal(Vector3.UP)
			st.add_vertex(c + Vector3(cos(a), 0.0, sin(a)) * r * rr.randf_range(0.85, 1.15) - Vector3.UP * 0.005)
		for i in 6:
			st.add_index(base); st.add_index(base + 1 + i); st.add_index(base + 1 + (i + 1) % 6)
		base += 7
	return st.commit()

static func com_material(m: ArrayMesh, mat: Material) -> ArrayMesh:
	m.surface_set_material(0, mat)
	return m

# ================================================================== montagem
# prepara o mapa (com as zonas que as outras frentes registraram em chao_livre apagadas do gramado) e a memória
func preparar(fase_) -> void:
	fase = fase_
	ter = fase.ter
	if ter.mapa.is_empty():
		return
	var mapa: PackedByteArray = ter.mapa.duplicate()
	if not fase.filtros_chao.is_empty():
		for j in ter.nz:
			for i in ter.nx:
				var k: int = (j * ter.nx + i) * 4
				if mapa[k] < 8:
					continue
				var x: float = T.X0 + i * T.RES; var z: float = T.Z0 + j * T.RES
				if not fase.chao_livre(Vector3(x, ter.alt[j * ter.nx + i], z)):
					mapa[k] = 0
	tex_mapa = ImageTexture.create_from_image(Image.create_from_data(ter.nx, ter.nz, false, Image.FORMAT_RGBA8, mapa))
	pis = PackedByteArray(); pis.resize(ter.nx * ter.nz * 2)
	img_pis = Image.create_from_data(ter.nx, ter.nz, false, Image.FORMAT_RG8, pis)
	tex_pis = ImageTexture.create_from_image(img_pis)

func mapa_ret() -> Vector4:
	return Vector4(T.X0 - T.RES * 0.5, T.Z0 - T.RES * 0.5, 1.0 / (ter.nx * T.RES), 1.0 / (ter.nz * T.RES))

# os parâmetros do mapa num material (chão e grama)
func ligar_mapa(m: ShaderMaterial) -> void:
	if tex_mapa == null:
		return
	m.set_shader_parameter("tex_mapa", tex_mapa)
	m.set_shader_parameter("mapa_ret", mapa_ret())
	m.set_shader_parameter("usa_mapa", 1.0)

func _material(altura: float, passo_r: float, passo_k: float) -> ShaderMaterial:
	var m := P.mat_para("grama", {"altura": altura, "leito_k": 1.0, "fim": FIM_PC if fase.pc else FIM_IPHONE,
		"passo_r": passo_r, "passo_k": passo_k, "nervura": 1.0 if fase.pc else 0.0, "usa_pis": 1.0,
		"meio_a": Vector3(0.048, 0.104, 0.038), "ponta_a": Vector3(0.175, 0.275, 0.080),
		"meio_b": Vector3(0.030, 0.092, 0.066), "ponta_b": Vector3(0.105, 0.255, 0.165)})
	ligar_mapa(m)
	m.set_shader_parameter("tex_pis", tex_pis)
	m.set_shader_parameter("pis_agora", _cod() / 255.0)
	return m

func montar(fase_) -> void:
	if fase == null:
		preparar(fase_)
	var G: Dictionary = ter.grama
	if G.is_empty() or tex_mapa == null:
		return
	var defs := {
		"tapete": [malha_tapete(11), 0.2, 0.55, 1.0],
		"tapete2": [malha_tapete(53), 0.2, 0.55, 1.0],
		"touceira": [malha_touceira(), 0.4, 0.6, 1.0],
		"alta": [malha_alta(), 0.7, 0.8, 1.5],
	}
	var fim := FIM_PC if fase.pc else FIM_IPHONE
	var tri_total := 0
	for tipo in defs:
		if not G.has(tipo):
			continue
		var df: Array = defs[tipo]
		var malha: ArrayMesh = df[0]
		var m := _material(df[1], df[2], df[3])
		mats[tipo] = m
		malha.surface_set_material(0, m)
		var ntri: int = malha.surface_get_array_index_len(0) / 3
		var arr: PackedFloat32Array = G[tipo]
		var por := {}
		var passo: int = T.GRAMA_PASSO
		for q in arr.size() / passo:
			var o := q * passo
			var pos := Vector3(arr[o], arr[o + 1], arr[o + 2])
			if fase.lite and int(pos.x * 7.0 + pos.z * 3.0) % 2 != 0:
				continue
			if not fase.chao_livre(pos):
				continue
			var an: String = fase.area_nome(int(arr[o + 6]))
			if not por.has(an):
				por[an] = []
			# assenta no chão (inclina com o declive), espelha em x e gira pouco (a face segue olhando a câmera)
			var p2 := Vector2(pos.x, pos.z)
			var nrm := Vector3(ter.h(p2 - Vector2(0.3, 0)) - ter.h(p2 + Vector2(0.3, 0)), 0.6, ter.h(p2 - Vector2(0, 0.3)) - ter.h(p2 + Vector2(0, 0.3))).normalized()
			var tilt := Basis(Quaternion(Vector3.UP, Vector3.UP.slerp(nrm, 0.7)))
			var s: float = arr[o + 4]
			var b := tilt * Basis(Vector3.UP, arr[o + 3]) * Basis.from_scale(Vector3(s, absf(s) * arr[o + 5], absf(s)))
			por[an].append(Transform3D(b, pos))
			if tipo == "alta":
				alta_pts.append([pos, an])
		nos[tipo] = []
		for an in por:
			var mmi := P.multi(fase.no_de(an), malha, por[an])
			mmi.visibility_range_end = fim
			mmi.visibility_range_end_margin = 4.0
			if tipo == "tapete2":
				mmi.visible = extra_on
			nos[tipo].append(mmi)
			var n: int = por[an].size()
			if not contagem.has(an):
				contagem[an] = {}
			contagem[an][tipo] = [n, n * ntri]
			if tipo != "tapete2":
				tri_total += n * ntri
	for an in contagem:
		var linha := "GRAMA %s" % an
		for tipo in contagem[an]:
			linha += "  %s %d inst %d tri" % [tipo, contagem[an][tipo][0], contagem[an][tipo][1]]
		print(linha)
	print("GRAMA total (sem a camada extra) %d triângulos" % tri_total)

# grama baixa nas juntas das lajes da Ruína (o piso procedural sorteia os pontos e põe no espalho como
# 'grama_junta': [x, y, z, yaw, escala, área, ...]); usa a touceira com o mesmo material dos gramados
func montar_juntas(its: Array) -> void:
	if its.is_empty() or not mats.has("touceira"):
		return
	var malha := malha_touceira(29)
	malha.surface_set_material(0, mats["touceira"])
	var por := {}
	for it in its:
		var an: String = fase.area_nome(int(it[5]))
		if not por.has(an):
			por[an] = []
		var s: float = float(it[4]) * 0.8
		por[an].append(Transform3D(Basis(Vector3.UP, float(it[3])).scaled(Vector3(s, s * 0.85, s)), Vector3(it[0], it[1], it[2])))
	for an in por:
		var mmi := P.multi(fase.no_de(an), malha, por[an])
		mmi.visibility_range_end = FIM_PC if fase.pc else FIM_IPHONE
		mmi.visibility_range_end_margin = 4.0

# camada extra (o dobro de tapete): qualidade média e pc=1
func extra(on: bool) -> void:
	extra_on = on
	for mmi in nos.get("tapete2", []):
		mmi.visible = on

func pontos_alta() -> Array:
	return alta_pts

# ================================================================== pisadas e cortes
func _cod() -> float:
	return COD_MIN + (t - t_base) * 10.0

func _carimbo(p: Vector2, r: float, canal: int) -> void:
	if pis.is_empty():
		return
	var cod := int(_cod())
	var i0 := maxi(int(floor((p.x - r - T.X0) / T.RES)), 0); var i1 := mini(int(ceil((p.x + r - T.X0) / T.RES)), ter.nx - 1)
	var j0 := maxi(int(floor((p.y - r - T.Z0) / T.RES)), 0); var j1 := mini(int(ceil((p.y + r - T.Z0) / T.RES)), ter.nz - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var d := (Vector2(T.X0 + i * T.RES, T.Z0 + j * T.RES) - p).length()
			if d > r + T.RES * 0.5:
				continue
			var k: int = j * ter.nx + i
			# a borda do carimbo fica 'mais velha' (o rastro tem o miolo mais deitado)
			var c := cod - int(12.0 * smoothstep(r * 0.5, r + T.RES * 0.5, d))
			if c > pis[k * 2 + canal]:
				pis[k * 2 + canal] = clampi(c, 1, 255)
				marcados[k] = true
				sujo = true

# deita a grama num disco (pisada; o gancho da telegrafia pode usar também)
func pisar(p: Vector3, r: float) -> void:
	_carimbo(Vector2(p.x, p.z), r, 0)

# corta a grama num disco (golpes e habilidades): rebrota em ~12 s
func cortar(p: Vector3, r: float) -> void:
	_carimbo(Vector2(p.x, p.z), r, 1)
	_carimbo(Vector2(p.x, p.z), r * 0.8, 0)

func passo(dt: float, herois: Array) -> void:
	if tex_pis == null:
		return
	t += dt
	acc += dt
	if acc < PIS_PASSO:
		return
	acc = 0.0
	# rebase do código: mantém o 'agora' entre 150 e 250 (o 0 continua sendo 'faz muito tempo')
	if _cod() > 250.0:
		t_base += 10.0
		for k in marcados.keys():
			var vivo := false
			for c in 2:
				var v: int = pis[k * 2 + c]
				if v > 0:
					v = maxi(v - 100, 0)
					pis[k * 2 + c] = v
					vivo = vivo or v > 0
			if not vivo:
				marcados.erase(k)
		sujo = true
	for hr in herois:
		if hr == null or not is_instance_valid(hr) or not hr.visible:
			continue
		var p := Vector2(hr.global_position.x, hr.global_position.z)
		var u: Vector2 = ultimo.get(hr, Vector2(1e9, 1e9))
		if (p - u).length() < 0.3:
			continue
		ultimo[hr] = p
		if ter.mapa_em(p).r < 0.12:
			continue
		_carimbo(p, 0.55, 0)
	var ag := _cod() / 255.0
	for tipo in mats:
		mats[tipo].set_shader_parameter("pis_agora", ag)
	if sujo:
		sujo = false
		img_pis.set_data(ter.nx, ter.nz, false, Image.FORMAT_RG8, pis)
		tex_pis.update(img_pis)
