extends Node3D
const _U = preload("res://util.gd")
# Efeitos visuais v3 de Plumbdeep. Uma linguagem só: FORMAS DESENHADAS (SDF recortada), 2-3 tons chapados com a
# beirada escura do próprio tom, decaimento por EROSÃO (a forma se come) e não por alfa; brilho em degraus, nunca
# borrão gaussiano. Timing em três atos: antecipação (puxa, escurece, junta), pico curto (1-3 quadros de branco,
# clarão, luz no entorno) e decaimento longo com desaceleração.
#
# Tudo é função do quadro (determinista): o mesmo quadro sai igual no Compatibility e no Forward+, e a folha pode
# saltar direto para qualquer momento. Cada evento tem um quadro de PICO (f0): k = f - f0 é negativo na antecipação.
#
# Custo fixo de desenho: 3 MultiMesh de partículas (sólido, véu, aditivo) + 3 ImmediateMesh de fitas = 6 chamadas,
# mais 1 por marca de chão ativa e 1 por chama. Luz: 4 luzes de efeito PINTADAS (globais fxl/fxc, lidas por clarao()
# em todos os materiais) e, só no PC, 4 OmniLight3D sem sombra com névoa volumétrica, e distorção do ar.
#
# Uso:  fx.iniciar(pc, camera, altura_do_chao: Callable(x, z) -> float)
#       var e = fx.disparar("corrente", f_pico, {...})      (veja os PARAMETROS de cada efeito abaixo)
#       fx.passo(f)     uma vez por quadro, com o quadro da HISTÓRIA (o que para no hit-stop)

enum { FAISCA, ESTRELA, LASCA, SOPRO, GOTA, MOTE, TINTA, ANEL, ANEL_CHAO, HALO, RISCO, ANEL_PLANO, SOL, BRILHO, CRESCENTE, MAROLA }
enum { SOLIDO, VEU, ADD }
enum { D_RAIO, D_RASTRO, D_GOLPE, D_CORDA, D_FIO, D_LAMINA, D_AGUA, D_FEIXE, D_ONDA, D_RAIO2, D_RAIO_HALO, D_LAMINA2 }

const ELET := Color(0.45, 0.88, 1.0)
const ELET_LUZ := Color(0.42, 0.78, 1.0)
const GELO := Color(0.55, 0.86, 1.0)          # gelo (Flecha de Gelo, Casca de Gelo, congelado)
const GELO_CLARO := Color(0.9, 0.97, 1.0)
const GELO_FUNDO := Color(0.12, 0.3, 0.55)
const QUENTE := Color(1.0, 0.74, 0.36)
const MAGENTA := Color(0.94, 0.24, 0.62)
const POEIRA := Color(0.5, 0.46, 0.4)      # r1: tom do chão de ardósia e terra (a luz da cena escurece no shader)
const ROCHA := Color(0.34, 0.32, 0.3)
const ESPORO := Color(0.45, 1.0, 0.8)
const AGUA := Color(0.55, 0.7, 0.82)
const TINTA_COR := Color(0.13, 0.07, 0.15)
const ACO := Color(0.42, 0.52, 0.66)          # smear de lâmina (aço frio)
const FAGULHA := Color(1.0, 0.66, 0.26)       # faísca de metal
const LATAO := Color(0.85, 0.55, 0.22)         # smear da maça (latão)
const SAGRADO := Color(1.0, 0.82, 0.42)       # luz sagrada
const SAGRADO_LUZ := Color(1.0, 0.84, 0.55)
const MADEIRA := Color(0.5, 0.33, 0.18)
const PENA := Color(0.92, 0.9, 0.84)

const PADRAO := {
	"corrente": {"pre": 12, "dur": 130, "alcance": 3.8},
	"gelo": {"pre": 22, "dur": 220, "alt": 0.55, "dur_casca": 180},
	"espada": {"pre": 8, "dur": 60, "golpe": 1},
	"escudo": {"pre": 12, "dur": 90},
	"flecha": {"pre": 18, "dur": 80, "carga": 0.0, "tipo": "comum"},
	"estalo": {"pre": 16, "dur": 90},
	"maca": {"pre": 18, "dur": 130},
	"bencao": {"pre": 26, "dur": 170, "R": 2.2},
	"prumo": {"pre": 26, "dur": 64, "alt_arco": 1.1},
	"esporos": {"pre": 50, "dur": 300},
	"chama": {"pre": 14, "dur": 100000, "escala": 0.2},
	"geodo": {"pre": 22, "dur": 130},
	"goteira": {"pre": 30, "dur": 100000, "larg": 1.8, "topo": 9.0},
	"morte": {"pre": 0, "dur": 150, "altura": 1.0},
	"cb": {"pre": 0, "dur": 100000},
	# v3 combate
	"congela": {"pre": 0, "dur": 160, "dura": 120, "alt": 1.0},
	"estilhaco": {"pre": 0, "dur": 80, "R": 2.0},
	"vapor": {"pre": 0, "dur": 300, "R": 2.0},
	"gelo_chao": {"pre": 0, "dur": 400, "dura": 360, "R": 1.5},
	"investida": {"pre": 6, "dur": 50},
	"grito": {"pre": 10, "dur": 240, "R": 6.0},
	"chuva": {"pre": 14, "dur": 110, "R": 1.8},
	"cadeia": {"pre": 12, "dur": 60, "passo": 5},
	"lampejo": {"pre": 3, "dur": 80, "k_exp": 36, "R": 1.4},
	"martelo": {"pre": 60, "dur": 140, "R": 1.8},
	"rastro": {"pre": 0, "dur": 28},
	"perfeita": {"pre": 0, "dur": 40},
	"reliquia": {"pre": 0, "dur": 60},
	"provocado": {"pre": 0, "dur": 240, "alt": 1.2},
}

static var _registrado := false
static func registrar_globais() -> void:
	# chamar ANTES de carregar qualquer material que use comum.gdshaderinc (ou declarar em project.godot)
	if _registrado:
		return
	_registrado = true
	for i in 4:
		for n in ["fxl%d" % i, "fxc%d" % i]:
			RenderingServer.global_shader_parameter_add(n, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, -999, 0, 0))

static func hh(i: int, k: int) -> float:
	var x := sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453
	return x - floor(x)
static func eo(x: float) -> float:
	x = clampf(x, 0.0, 1.0); return 1.0 - (1.0 - x) * (1.0 - x) * (1.0 - x)
static func ei(x: float) -> float:
	x = clampf(x, 0.0, 1.0); return x * x * x
static func cl(x: float) -> float:
	return clampf(x, 0.0, 1.0)
static func arco(a: Vector3, b: Vector3, h: float, t: float) -> Vector3:
	return a.lerp(b, t) + Vector3(0, 4.0 * h * t * (1.0 - t), 0)

# ------------------------------------------------------------------ partículas (MultiMesh com buffer)
class Pool:
	var mm: MultiMesh
	var mmi: MultiMeshInstance3D
	var mat: ShaderMaterial
	var buf := PackedFloat32Array()
	var n := 0
	var cap := 0
	var pico := 0
	func _init(pai: Node3D, cap_: int, sh: Shader, prio: int) -> void:
		cap = cap_
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		var q := QuadMesh.new(); q.size = Vector2(1, 1)
		mm.mesh = q
		mm.instance_count = cap
		mm.visible_instance_count = 0
		mat = ShaderMaterial.new(); mat.shader = sh
		mat.render_priority = prio
		mmi = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pai.add_child(mmi)
		buf.resize(cap * 20)
	func add(p: Vector3, ax: Vector3, w: float, forma: int, idade: float, sem: float, rot: float, cor: Color) -> void:
		if n >= cap:
			return
		var o := n * 20
		buf[o] = ax.x; buf[o + 1] = w; buf[o + 2] = 0.0; buf[o + 3] = p.x
		buf[o + 4] = ax.y; buf[o + 5] = 0.0; buf[o + 6] = 0.0; buf[o + 7] = p.y
		buf[o + 8] = ax.z; buf[o + 9] = 0.0; buf[o + 10] = 1.0; buf[o + 11] = p.z
		buf[o + 12] = cor.r; buf[o + 13] = cor.g; buf[o + 14] = cor.b; buf[o + 15] = cor.a
		buf[o + 16] = float(forma); buf[o + 17] = idade; buf[o + 18] = sem; buf[o + 19] = rot
		n += 1
	func fim() -> void:
		pico = maxi(pico, n)
		mm.buffer = buf
		mm.visible_instance_count = n

var pools := []
var ims := []          # ImmediateMesh por modo (sólido, véu, aditivo)
var _fitas := [[], [], []]
var pc := false
var cam: Camera3D
var chao_h := Callable()
var eventos := []
var _id := 0
var f_atual := 0
# luzes
var _luzes := []
var omni := []
# marcas de chão, nós de apoio (frasco, prumo, chama, distorção) e alvos tocados
var _nos := {}
var _nos_usados := {}
var _toque := {}
var _mat_cache := {}
# estatística para a nota de custo
var est := {}
var _sem_arco := false     # v3 integração: o arco é do personagem (sem corda/flecha desenhadas na puxada)

func iniciar(_pc: bool, _cam: Camera3D, altura: Callable = Callable()) -> void:
	pc = _pc; cam = _cam; chao_h = altura
	registrar_globais()
	pools = [Pool.new(self, 2048, load("res://fx/fx_part_solido.gdshader"), 0),
		Pool.new(self, 512, load("res://fx/fx_part_veu.gdshader"), 2),
		Pool.new(self, 1024, load("res://fx/fx_part_add.gdshader"), 3)]
	pools[VEU].mat.set_shader_parameter("alfa_veu", 0.55)
	var shs := ["fx_fita_solido", "fx_fita_veu", "fx_fita_add"]
	for i in 3:
		var im := ImmediateMesh.new()
		var mi := MeshInstance3D.new(); mi.mesh = im
		var m := ShaderMaterial.new(); m.shader = load("res://fx/%s.gdshader" % shs[i])
		m.render_priority = [0, 2, 4][i]
		mi.material_override = m
		mi.extra_cull_margin = 16000.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		ims.append(im)
	if pc:
		for i in 4:
			var l := OmniLight3D.new()
			l.shadow_enabled = false
			l.light_volumetric_fog_energy = 1.6
			l.light_specular = 0.0
			l.visible = false
			add_child(l)
			omni.append(l)

func h(x: float, z: float) -> float:
	return chao_h.call(x, z) if chao_h.is_valid() else 0.0

func disparar(tipo: String, f_pico: int, d := {}) -> Dictionary:
	d["tipo"] = tipo; d["f0"] = f_pico; d["id"] = _id
	_id += 1
	d.merge(PADRAO.get(tipo, {}), false)
	# antecipação proporcional ao peso / ao tempo de voo
	if tipo == "espada":
		d["pre"] = 16 if int(d["golpe"]) == 3 else 8
	if tipo == "flecha" or tipo == "gelo":
		var para: Vector3 = _alvo_pos(d)
		var voo := maxi(3, int(round((para - Vector3(d["de"])).length() / 0.36)))
		d["voo"] = voo
		d["puxar"] = 9 + int(round(24.0 * float(d.get("carga", 0.0)))) if tipo == "flecha" else 9
		d["pre"] = voo + int(d["puxar"])
	eventos.append(d)
	return d

func _alvo_pos(d: Dictionary) -> Vector3:
	if d.has("para"):
		return d["para"]
	var a: Node3D = d.get("alvo")
	return a.global_position + Vector3(0, float(d.get("alt", 0.55)), 0) if a else Vector3.ZERO

func limpar() -> void:
	# tira todos os eventos e os nós de apoio (a folha usa isto para pular de um efeito para outro)
	eventos.clear()
	_id = 0
	for key in _nos:
		_nos[key].queue_free()
	_nos.clear()

# ------------------------------------------------------------------ quadro
var _n_real := 0
var _flash_ini := {}       # id do alvo -> [primeiro quadro real, último quadro real] do flash cheio
func passo(f: int) -> void:
	f_atual = f
	_n_real += 1
	for p in pools:
		p.n = 0
	_fitas = [[], [], []]
	_luzes.clear()
	_nos_usados.clear()
	_restaurar_alvos()
	for e in eventos:
		var k := f - int(e["f0"])
		if k >= -int(e["pre"]) and k < int(e["dur"]):
			_sem_arco = bool(e.get("sem_arco", false))
			call("_fx_" + String(e["tipo"]), e, k)
		elif e["tipo"] == "corrente" and e.get("agua") and not e.get("_desligou", false) and k >= int(e["dur"]):
			# v3 integração: a poça volta ao normal quando a Corrente acaba (o shader desenha as linhas com step)
			(e["agua"] as ShaderMaterial).set_shader_parameter("corrente", 0.0)
			(e["agua"] as ShaderMaterial).set_shader_parameter("carga", 0.0)
			e["_desligou"] = true
	_sem_arco = false
	for p in pools:
		p.fim()
	_montar_fitas()
	_aplicar_luzes()
	for key in _nos:
		var no: Node3D = _nos[key]
		no.visible = _nos_usados.has(key)
	est["part"] = [pools[0].n, pools[1].n, pools[2].n]
	est["fitas"] = [_fitas[0].size(), _fitas[1].size(), _fitas[2].size()]
	est["nos"] = _nos_usados.size()
	est["luzes"] = mini(_luzes.size(), 4)

# ------------------------------------------------------------------ primitivas
func pt(pool: int, forma: int, p: Vector3, tam: float, idade := 0.0, sem := 0.0, rot := 0.0, cor := Color.WHITE, brilho := 1.0) -> void:
	if tam <= 0.0005:
		return
	if forma == ANEL or forma == ANEL_CHAO or forma == ANEL_PLANO or forma == MAROLA:
		pool = ADD      # r2b: ondas e marolas finas precisam de alfa liso (o modo sólido recorta em 0,5)
	pools[pool].add(p, Vector3(tam * 0.5, 0, 0), tam * 0.5, forma, idade, sem, rot, Color(cor.r, cor.g, cor.b, brilho))

func pe(pool: int, forma: int, p: Vector3, eixo: Vector3, larg: float, idade := 0.0, sem := 0.0, cor := Color.WHITE, brilho := 1.0) -> void:
	# esticada: eixo = meio comprimento na direção do movimento
	if forma == ANEL_PLANO:
		# r2b: o anel de pressão no ar (escudo, soltura e impacto da flecha, cura) passa a ser desenhado: fino e discreto
		pool = ADD
		brilho *= 0.55
	elif larg <= 0.0005:
		return
	pools[pool].add(p, eixo, larg * 0.5, forma, idade, sem, 0.0, Color(cor.r, cor.g, cor.b, brilho))

func fita(pool: int, desenho: int, pts: Array, larg: Array, cor: Color, brilho := 1.0, idade := 0.0, sem := 0.0, lados: Array = [], u_metros := false) -> void:
	if pts.size() < 2:
		return
	_fitas[pool].append([desenho, pts, larg, Color(cor.r, cor.g, cor.b, brilho), idade, sem, lados, u_metros])

func _montar_fitas() -> void:
	var cp: Vector3 = cam.global_position
	for m in 3:
		var im: ImmediateMesh = ims[m]
		im.clear_surfaces()
		if _fitas[m].is_empty():
			continue
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in _fitas[m]:
			var des: int = it[0]; var pts: Array = it[1]; var L: Array = it[2]; var cor: Color = it[3]
			var idade: float = it[4]; var sem: float = it[5]; var lados: Array = it[6]; var um: bool = it[7]
			var uv2 := Vector2(float(des) + fposmod(sem, 1.0) * 0.099, idade)
			var n := pts.size()
			var comp := 0.0
			var us := [0.0]
			for i in range(1, n):
				comp += (pts[i] - pts[i - 1]).length()
				us.append(comp)
			var lat := []
			for i in n:
				var a: Vector3 = pts[maxi(i - 1, 0)]; var b: Vector3 = pts[mini(i + 1, n - 1)]
				var d := (b - a).normalized()
				var s: Vector3
				if lados.size() == n:
					s = lados[i]
				else:
					s = d.cross((cp - pts[i]).normalized()).normalized()
				lat.append(s)
			for i in n - 1:
				var u0: float = us[i] if um else us[i] / maxf(comp, 1e-4)
				var u1: float = us[i + 1] if um else us[i + 1] / maxf(comp, 1e-4)
				var a: Vector3 = pts[i]; var b: Vector3 = pts[i + 1]
				var wa: float = L[i] * 0.5; var wb: float = L[i + 1] * 0.5
				var sa: Vector3 = lat[i]; var sb: Vector3 = lat[i + 1]
				var q := [[a - sa * wa, u0, 0.0], [a + sa * wa, u0, 1.0], [b + sb * wb, u1, 1.0], [a - sa * wa, u0, 0.0], [b + sb * wb, u1, 1.0], [b - sb * wb, u1, 0.0]]
				if lados.size() == n:
					# fita no plano do golpe: o lado de fora (v = 1) é o gume
					q = [[a, u0, 0.0], [a + sa * wa * 2.0, u0, 1.0], [b + sb * wb * 2.0, u1, 1.0], [a, u0, 0.0], [b + sb * wb * 2.0, u1, 1.0], [b, u1, 0.0]]
				for v in q:
					im.surface_set_color(cor)
					im.surface_set_uv(Vector2(v[1], v[2]))
					im.surface_set_uv2(uv2)
					im.surface_add_vertex(v[0])
		im.surface_end()

func raio_pts(a: Vector3, b: Vector3, sem: int, amp := 0.22, niveis := 4, arco_h := 0.0) -> Array:
	# relâmpago por deslocamento do ponto médio; 'arco_h' levanta o meio (arco que salta sobre a água)
	var pts := [a, b]
	var L := (b - a).length()
	var d := (b - a).normalized()
	var s1 := d.cross(Vector3.UP)
	if s1.length() < 0.1:
		s1 = d.cross(Vector3.RIGHT)
	s1 = s1.normalized()
	var s2 := s1.cross(d).normalized()
	var esc := amp * L * 0.5
	for lv in niveis:
		var novo := [pts[0]]
		for i in pts.size() - 1:
			var m: Vector3 = (pts[i] + pts[i + 1]) * 0.5
			var r1 := hh(sem * 31 + lv * 7, i) - 0.5
			var r2 := hh(sem * 17 + lv * 3, i + 40) - 0.5
			m += s1 * r1 * 2.0 * esc + s2 * r2 * esc
			novo.append(m); novo.append(pts[i + 1])
		pts = novo
		esc *= 0.5
	if arco_h > 0.0:
		for i in pts.size():
			var t := float(i) / (pts.size() - 1)
			pts[i] += Vector3(0, 4.0 * arco_h * t * (1.0 - t), 0)
	return pts

func raio(a: Vector3, b: Vector3, sem: int, larg: float, cor := ELET, brilho := 1.0, ramos := 1, amp := 0.22, arco_h := 0.0, idade := 0.0) -> void:
	# r2b: relâmpago como FITA ADITIVA que afina ao longo do galho (1,0 -> 0,2), núcleo branco fino e halo largo
	# a 40%; os galhos secundários saem mais finos e mais curtos (metade dos de antes)
	var pts := raio_pts(a, b, sem, amp, 4, arco_h)
	var n := pts.size()
	var L := []
	var w0 := larg * 0.6
	for i in n:
		var t := float(i) / (n - 1)
		L.append(w0 * (1.0 - 0.8 * t) * (0.5 if i == 0 else 1.0))
	fita(ADD, D_RAIO2, pts, L, cor, 1.25 * brilho, idade)
	var L2 := []
	for w in L:
		L2.append(w * 3.2)
	fita(ADD, D_RAIO_HALO, pts, L2, cor, brilho, idade)
	for r in ramos:
		if hh(sem, 95 + r) < 0.5:
			continue
		var j := 3 + int(hh(sem, 90 + r) * (n - 7))
		var p0: Vector3 = pts[j]
		var dir: Vector3 = (b - a).normalized().rotated(Vector3.UP, (hh(sem, 91 + r) - 0.5) * 2.2) + Vector3(0, hh(sem, 92 + r) - 0.3, 0)
		var p1 := p0 + dir.normalized() * (b - a).length() * (0.18 + 0.15 * hh(sem, 93 + r))
		var q := raio_pts(p0, p1, sem * 7 + r, amp, 3)
		var Lq := []
		for i in q.size():
			Lq.append(float(L[j]) * 0.7 * (1.0 - 0.8 * float(i) / (q.size() - 1)))
		fita(ADD, D_RAIO2, q, Lq, cor, 1.1 * brilho, idade)

func luz(p: Vector3, cor: Color, energia: float, raio_m: float) -> void:
	if energia <= 0.01:
		return
	_luzes.append([p, cor, energia, raio_m])

func _aplicar_luzes() -> void:
	_luzes.sort_custom(func(a, b): return a[2] > b[2])
	for i in 4:
		if i < _luzes.size():
			var L: Array = _luzes[i]
			var p: Vector3 = L[0]; var c: Color = L[1]; var en: float = L[2]
			RenderingServer.global_shader_parameter_set("fxl%d" % i, Vector4(p.x, p.y, p.z, L[3]))
			RenderingServer.global_shader_parameter_set("fxc%d" % i, Vector4(c.r * en, c.g * en, c.b * en, 0.0))
			if pc:
				omni[i].visible = true
				omni[i].position = p
				omni[i].light_color = c
				omni[i].light_energy = en * 0.55
				omni[i].omni_range = L[3] * 0.9
				omni[i].omni_attenuation = 1.4
		else:
			RenderingServer.global_shader_parameter_set("fxl%d" % i, Vector4(0, -999, 0, 0))
			RenderingServer.global_shader_parameter_set("fxc%d" % i, Vector4(0, 0, 0, 0))
			if pc:
				omni[i].visible = false

# ---- nós de apoio (criados na primeira vez, escondidos quando o evento não está ativo)
func no(e: Dictionary, nome: String, criar: Callable) -> Node3D:
	var key := "%d:%s" % [e["id"], nome]
	if not _nos.has(key):
		var n: Node3D = criar.call()
		add_child(n)
		_nos[key] = n
	_nos_usados[key] = true
	return _nos[key]

func marca(e: Dictionary, nome: String, centro: Vector3, R: float, desenho: int, par := {}) -> void:
	# marca no chão sobre uma grade 12x12 que acompanha o relevo
	var mi: MeshInstance3D = no(e, nome, func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N := 12
		for j in N:
			for i in N:
				var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
				for v in q:
					var u := float(v[0]) / N; var w := float(v[1]) / N
					var x := centro.x + (u * 2.0 - 1.0) * R; var z := centro.z + (w * 2.0 - 1.0) * R
					st.set_uv(Vector2(u, w))
					st.add_vertex(Vector3(x, h(x, z) + 0.025, z) - centro)
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.position = centro
		var mat := ShaderMaterial.new(); mat.shader = load("res://fx/fx_chao.gdshader")
		mat.render_priority = 1
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 100.0
		return m)
	var mat: ShaderMaterial = mi.material_override
	mat.set_shader_parameter("desenho", desenho)
	mat.set_shader_parameter("R", R)
	mat.set_shader_parameter("semente", float(e["id"]) * 0.37 + 0.1)
	for k in par:
		mat.set_shader_parameter(k, par[k])

# r2b: CÍRCULO MÁGICO (fx/fx_circulo.gdshader + atlas SDF de tools/circulos.py) numa grade que acompanha o relevo.
# t_in = quadros desde que começa a desenhar; t_out = quadros desde que começa a apagar (< 0: ainda vivo).
# Desenha o traço em 'dur_in' quadros (ease-out), gira as camadas, solta faíscas finas que sobem das linhas,
# projeta luz real no entorno e, no PC, um anel de distorção do ar na entrada.
static var _atlas := {}
static func atlas_circulo(estilo: String) -> Texture2D:
	if not _atlas.has(estilo):
		var path := "res://assets/tex/circ_%s.png" % estilo
		var t2: Texture2D
		if ResourceLoader.exists(path):
			t2 = load(path)
		else:
			t2 = ImageTexture.create_from_image(Image.load_from_file(_U.gp(path)))
		_atlas[estilo] = t2
	return _atlas[estilo]

func circulo(e: Dictionary, nome: String, centro: Vector3, R: float, estilo: String, cor: Color, cor2: Color, t_in: float,
		t_out := -1.0, par := {}) -> void:
	var dur_in: float = par.get("dur_in", 13.0)
	var dur_out: float = par.get("dur_out", 20.0)
	if t_in < 0.0 or t_out >= dur_out:
		return
	var mi: MeshInstance3D = no(e, nome, func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N := 20
		for j in N:
			for i in N:
				var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
				for v in q:
					var u := float(v[0]) / N; var w := float(v[1]) / N
					var x := centro.x + (u * 2.0 - 1.0) * R; var z := centro.z + (w * 2.0 - 1.0) * R
					st.set_uv(Vector2(u, w))
					var y := centro.y if par.get("plano", false) else h(x, z)
					st.add_vertex(Vector3(x, y + 0.035, z) - centro)
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		var mat := ShaderMaterial.new(); mat.shader = load("res://fx/fx_circulo.gdshader")
		mat.render_priority = 3
		mat.set_shader_parameter("atlas", atlas_circulo(estilo))
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 100.0
		return m)
	mi.position = Vector3(centro.x, centro.y, centro.z)
	var prog := eo(t_in / dur_in)
	var apaga := cl(t_out / dur_out) if t_out >= 0.0 else 0.0
	var T := f_atual / 60.0
	var forca: float = par.get("forca", 1.0)
	var mat: ShaderMaterial = mi.material_override
	mat.set_shader_parameter("cor", cor)
	mat.set_shader_parameter("cor2", cor2)
	mat.set_shader_parameter("prog", prog)
	mat.set_shader_parameter("apaga", apaga)
	mat.set_shader_parameter("tempo", T + float(e["id"]) * 3.1)
	mat.set_shader_parameter("giro", par.get("giro", Vector3(0.15, -0.08, 0.3)))
	# pico de energia na entrada (o traço chega e o círculo "acende"), depois respira
	var pico := 1.0 + 0.45 * exp(-maxf(t_in - dur_in, 0.0) / 5.0) * step_f(t_in, dur_in * 0.7)
	mat.set_shader_parameter("forca", forca * pico * (1.0 - 0.35 * apaga) * (1.0 if pc else 0.8))
	mat.set_shader_parameter("furo", float(par.get("furo", 0.0)))
	mat.set_shader_parameter("px", float(par.get("px", 1.0 if pc else 0.9)))
	mat.set_shader_parameter("semente", float(e["id"]) * 0.37)
	mat.set_shader_parameter("fundo", float(par.get("fundo", 0.06)))
	mat.set_shader_parameter("alcance", float(par.get("alcance", 1.0)))
	# faíscas finas que sobem das linhas já desenhadas
	var nf: int = par.get("faiscas", 18)
	var raios_f := [0.905, 0.80, 0.555, 0.3]
	for i in nf:
		var per := 34.0 + 20.0 * hh(i, 701)
		var ph := fposmod((f_atual + hh(i, 702) * per) / per, 1.0)
		var a01 := hh(i, 703 + int(f_atual / per))
		if a01 > prog * 1.05:
			continue
		var ang := a01 * TAU
		var rr: float = raios_f[i % 4] * R
		var p0 := centro + Vector3(cos(ang) * rr, 0.0, sin(ang) * rr)
		p0.y = h(p0.x, p0.z) + 0.04
		var viva := (1.0 - apaga) * (1.0 - ph)
		var pp := p0 + Vector3(sin(ph * 7.0 + i) * 0.04, ph * (0.5 + 0.5 * hh(i, 704)), cos(ph * 6.0 + i) * 0.04)
		pe(ADD, FAISCA, pp, Vector3(0, 0.03 + 0.03 * (1.0 - ph), 0), 0.012, ph, hh(i, 705), cor.lerp(Color.WHITE, 0.4), 1.2 * viva * forca)
		if i % 3 == 0:
			pt(ADD, MOTE, pp, 0.05 * viva, ph, hh(i, 706), 0.0, cor, 0.9 * viva * forca)
	# luz real projetada no entorno (pintada nos dois níveis; OmniLight a mais no PC)
	var en: float = par.get("luz", 1.4)
	luz(centro + Vector3(0, 0.35, 0), cor, en * forca * prog * pico * (1.0 - apaga) * 0.8, R * 2.2)
	# distorção do ar na entrada (só PC): a energia "assenta" no chão
	if t_in < dur_in + 6.0:
		distorcer(e, nome + "_d", centro + Vector3(0, 0.25, 0), R * 2.4, 0, cl(t_in / (dur_in + 6.0)), 0.006 * forca)

static func step_f(x: float, a: float) -> float:
	return 1.0 if x >= a else 0.0

# r2b: marca chamada pela cena DEPOIS do passo (telegrafias): fica visível neste quadro
func marca_externa(id: int, nome: String, centro: Vector3, R: float, desenho: int, par := {}) -> void:
	marca({"id": id}, nome, centro, R, desenho, par)
	_nos["%d:%s" % [id, nome]].visible = true

func distorcer(e: Dictionary, nome: String, p: Vector3, tam: float, desenho: int, prog: float, forca: float) -> void:
	if not pc:
		return
	var mi: MeshInstance3D = no(e, nome, func():
		var m := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(1, 1)
		m.mesh = q
		var mat := ShaderMaterial.new(); mat.shader = load("res://fx/fx_dist.gdshader")
		mat.render_priority = 6
		m.material_override = mat
		m.extra_cull_margin = 100.0
		return m)
	mi.global_position = p
	mi.scale = Vector3.ONE * tam
	var mat: ShaderMaterial = mi.material_override
	mat.set_shader_parameter("desenho", desenho)
	mat.set_shader_parameter("prog", prog)
	mat.set_shader_parameter("forca", forca)
	mat.set_shader_parameter("tempo", f_atual / 60.0)

# ---- alvos: clarão, gelo, desfazer, escala (restaurados todo quadro)
func _tocar(alvo: Node3D) -> Dictionary:
	if not _toque.has(alvo):
		var mis := []
		for mi in alvo.find_children("*", "MeshInstance3D", true, false):
			var sup := []
			for i in mi.mesh.get_surface_count():
				var nome := ""
				var mm: Material = mi.mesh.surface_get_material(i)
				if mm:
					nome = mm.resource_name
				sup.append([mi.get_surface_override_material(i), nome])
			mis.append([mi, sup])
		_toque[alvo] = {"mis": mis, "escala": alvo.scale, "sujo": false}
	var t: Dictionary = _toque[alvo]
	t["sujo"] = true
	return t

func _restaurar_alvos() -> void:
	for alvo in _toque:
		var t: Dictionary = _toque[alvo]
		if not t["sujo"]:
			continue
		for par in t["mis"]:
			var mi: MeshInstance3D = par[0]
			mi.material_overlay = null
			var sup: Array = par[1]
			for i in sup.size():
				mi.set_surface_override_material(i, sup[i][0])
		alvo.scale = t["escala"]
		# só reacende o que o PRÓPRIO efeito escondeu (a visibilidade dada pela cena não é tocada)
		if t.get("escondeu", false):
			alvo.visible = true
			t["escondeu"] = false
		t["sujo"] = false

func _mat(chave: String, shader: String) -> ShaderMaterial:
	if not _mat_cache.has(chave):
		var m := ShaderMaterial.new(); m.shader = load("res://fx/%s.gdshader" % shader)
		_mat_cache[chave] = m
	return _mat_cache[chave]

func clarear(alvo: Node3D, forca: float, tom := Color(1.0, 0.85, 0.6)) -> void:
	if alvo == null or forca <= 0.0:
		return
	# v3 integração: o flash BRANCO dura no máximo 2 quadros REAIS (no hit-stop a história para, mas o flash não
	# fica congelado: depois dos 2 quadros vira um brilho tingido fraco até o golpe seguir)
	if forca >= 0.7:
		var id := alvo.get_instance_id()
		var fi: Array = _flash_ini.get(id, [-99, -99])
		if int(fi[1]) < _n_real - 1:
			fi = [_n_real, _n_real]
		else:
			fi[1] = _n_real
		_flash_ini[id] = fi
		if _n_real - int(fi[0]) >= 2:
			return
	var t := _tocar(alvo)
	var m := _mat("flash:%d" % alvo.get_instance_id(), "fx_flash")
	m.set_shader_parameter("forca", forca)
	m.set_shader_parameter("tom", tom)
	for par in t["mis"]:
		(par[0] as MeshInstance3D).material_overlay = m

func cristalizar(alvo: Node3D, par: Dictionary) -> void:
	# casca de gelo (aliado) ou bloco de gelo (inimigo congelado) por cima de qualquer malha
	var t := _tocar(alvo)
	var m := _mat("gelo:%d" % alvo.get_instance_id(), "fx_gelo")
	for k in par:
		m.set_shader_parameter(k, par[k])
	for p in t["mis"]:
		(p[0] as MeshInstance3D).material_overlay = m

func desfazer(alvo: Node3D, par: Dictionary) -> void:
	var t := _tocar(alvo)
	var m := _mat("desfaz:%d" % alvo.get_instance_id(), "fx_desfaz")
	var mc := _mat("desfazc:%d" % alvo.get_instance_id(), "fx_desfaz_casca")
	for k in par:
		m.set_shader_parameter(k, par[k]); mc.set_shader_parameter(k, par[k])
	for p in t["mis"]:
		var mi: MeshInstance3D = p[0]
		var sup: Array = p[1]
		for i in sup.size():
			mi.set_surface_override_material(i, mc if sup[i][1] == "contorno" else m)

func escalar(alvo: Node3D, s: Vector3) -> void:
	var t := _tocar(alvo)
	alvo.scale = t["escala"] * s

func esconder(alvo: Node3D) -> void:
	var t := _tocar(alvo)
	if alvo.visible:
		t["escondeu"] = true
	alvo.visible = false

# ================================================================== EFEITOS
# ------------------------------------------------------------------ (a) Corrente
# {o: ponto do toque na água, ponta: ponta do cajado, alvos: [Node3D], agua: ShaderMaterial (fx_agua), alcance}
func _fx_corrente(e: Dictionary, k: int) -> void:
	var o: Vector3 = e["o"]
	var ag: ShaderMaterial = e.get("agua")
	var pre: int = e["pre"]
	var carga := cl(1.0 + float(k) / pre) if k < 0 else 0.0
	var env := 0.0
	if k >= 0:
		env = 1.0 if k < 4 else exp(-float(k - 4) / 34.0)
		env *= cl(float(int(e["dur"]) - k) / 20.0)
	if ag:
		ag.set_shader_parameter("corrente", env)
		ag.set_shader_parameter("corrente_t", float(k))
		ag.set_shader_parameter("corrente_o", o)
		ag.set_shader_parameter("carga", carga)
		ag.set_shader_parameter("semente", float(k / 2))
		ag.set_shader_parameter("semente_forma", float(e["id"]) * 3.1 + 0.7)
		ag.set_shader_parameter("alcance", float(e["alcance"]))
	var tip: Vector3 = e.get("ponta", o + Vector3(0, 1.0, 0))
	if k < 0:
		# antecipação: fagulhas puxadas para a ponta do cajado, estrela crescendo, estalos curtos
		for i in 18:
			var ang := hh(i, 1) * TAU
			var dir := Vector3(cos(ang), (hh(i, 2) - 0.35) * 1.4, sin(ang)).normalized()
			var ph := fposmod(carga * 1.4 + hh(i, 3), 1.0)
			var r := (1.0 - ph) * 1.2
			var p := tip + dir * r
			pe(SOLIDO, RISCO, p, -dir * (0.05 + 0.08 * ph), 0.014, 0.0, hh(i, 4), ELET, 1.1)
			pt(ADD, MOTE, p, 0.08 * (0.4 + ph), ph, hh(i, 5), 0.0, ELET, 1.2 * ph)
		pt(ADD, HALO, tip, 0.2 + 0.4 * carga, 0.0, 0.0, 0.0, ELET, 0.6 * carga)
		pt(SOLIDO, ESTRELA, tip, 0.08 + 0.22 * carga * (0.8 + 0.2 * float(k % 2)), 0.0, 1.0, k * 0.25, ELET, 1.2)
		if carga > 0.35:
			for j in 2:
				var a2 := hh(k / 2, j + 7) * TAU
				raio(tip, tip + Vector3(cos(a2), hh(k / 2, j + 9) - 0.5, sin(a2)) * 0.35, k / 2 * 5 + j, 0.025, ELET, 1.0, 0, 0.3)
		luz(tip, ELET_LUZ, 1.8 * carga, 3.0)
		# r2b: o círculo arcano se desenha sob a Maga durante a carga
		circulo(e, "circ", Vector3(o.x, o.y - 0.02, o.z), float(e.get("circ_R", 1.45)), "arcano", ELET, Color(0.16, 0.42, 1.0), float(k + pre), -1.0, {"dur_in": maxf(pre - 1.0, 8.0), "luz": 1.0, "faiscas": 14, "plano": true, "furo": float(e.get("furo", 0.0))})
		return
	var flick := 0.8 + 0.2 * hh(k / 2, 3)
	circulo(e, "circ", Vector3(o.x, o.y - 0.02, o.z), float(e.get("circ_R", 1.45)), "arcano", ELET, Color(0.16, 0.42, 1.0), float(k + pre), float(k - 22), {"dur_in": maxf(pre - 1.0, 8.0), "dur_out": 22.0, "luz": 0.6, "faiscas": 14, "forca": 1.0 + 0.8 * exp(-k / 6.0), "plano": true, "furo": float(e.get("furo", 0.0))})
	# pico: estrela de contato, anel na água, clarão
	if k < 3:
		pt(SOLIDO, ESTRELA, o + Vector3(0, 0.2, 0), [1.5, 1.05, 0.6][k], float(k) / 3.0, 2.0, 0.3, ELET, 1.3)
		pt(ADD, HALO, o + Vector3(0, 0.3, 0), 1.2, 0.0, 0.0, 0.0, ELET, 1.0 * (1.0 - k / 3.0))
	if k < 11:
		# r2b: onda de choque fina e rápida (afina enquanto cresce) + distorção do ar no PC
		pt(ADD, ANEL_CHAO, o + Vector3(0, 0.04, 0), 2.0 * (0.4 + float(e["alcance"]) * eo(k / 11.0)), k / 11.0, 3.0, 0.0, ELET, 1.4)
		distorcer(e, "dist", o + Vector3(0, 0.4, 0), 6.0, 0, k / 11.0, 0.012)
	# arcos que saltam para os inimigos (piscam 2 de cada 3 quadros)
	var alvos: Array = e.get("alvos", [])
	for i in alvos.size():
		var alvo: Node3D = alvos[i]
		var ki := k - i
		if ki >= 0 and ki < 70 and env > 0.08 and ((k + i) % 3 != 2 or ki < 8):
			var tgt := alvo.global_position + Vector3(0, 0.45, 0)
			var chao := alvo.global_position.lerp(o, 0.35)
			chao.y = o.y + 0.02
			raio(chao, tgt, (k / 2) * 31 + i * 7, 0.055 * (0.55 + 0.45 * env), ELET, 1.1, 1, 0.3)
			for j in 2:
				var a3 := hh(k * 3 + i, j) * TAU
				pe(SOLIDO, FAISCA, tgt + Vector3(cos(a3), 0.4, sin(a3)) * 0.18, Vector3(cos(a3), 0.6, sin(a3)) * 0.08, 0.03, 0.2, hh(k, j), ELET, 1.2)
		if ki >= 0 and ki < 2:
			clarear(alvo, 1.0, ELET)
		elif ki >= 2 and ki < 4:
			clarear(alvo, 0.45, ELET)
	# arcos que pulam por cima da água
	for j in 3:
		var seg := (k + j * 2) / 3
		var sm := seg * 13 + j * 101 + int(e["id"]) * 7
		if k >= 1 and hh(sm, 1) < env * 1.15:
			var ang := hh(sm, 2) * TAU
			var r1 := 1.0 + hh(sm, 3) * float(e["alcance"]) * 0.65
			var p1 := o + Vector3(cos(ang) * r1, 0.03, sin(ang) * r1 * 0.85)
			var p2 := p1 + Vector3(cos(ang + 1.3), 0.0, sin(ang + 1.3)) * (0.5 + 0.5 * hh(sm, 4))
			if Vector2(p2.x - o.x, p2.z - o.z).length() < 0.9:
				continue
			raio(p1, p2, sm, 0.035 * (0.6 + 0.4 * env), ELET, 1.0, 0, 0.35, 0.18 + 0.15 * hh(sm, 5))
	# faíscas que saltam da água (nascimentos com distribuição exponencial: muitas no começo, poucas no fim)
	for i in 70:
		var b := -26.0 * log(1.0 - hh(i, 11) * 0.95)
		var vida := 10.0 + 10.0 * hh(i, 12)
		var t := float(k) - b
		if t < 0.0 or t >= vida:
			continue
		var ang := hh(i, 13) * TAU
		var r := (0.3 + 0.7 * sqrt(hh(i, 14))) * float(e["alcance"]) * 0.85
		var p0 := o + Vector3(cos(ang) * r, 0.02, sin(ang) * r * 0.85)
		var v0 := Vector3(cos(ang) * 0.8, 2.2 + 2.4 * hh(i, 15), sin(ang) * 0.8)
		var s := t / 60.0
		var ea := exp(-3.0 * s)
		var p := p0 + v0 * (1.0 - ea) / 3.0 + Vector3(0, -4.5 * s * s, 0)
		var v := v0 * ea + Vector3(0, -9.0 * s, 0)
		pe(SOLIDO, FAISCA, p, v * 0.03, 0.035, t / vida, hh(i, 16), ELET, 1.2)
	# vapor de ozônio no decaimento (véu chapado, frio)
	# r1: vapor curto e contido (7 fios, 22 quadros, 0,6x), escuro e iluminado pela própria Corrente
	for i in 7:
		var b := 10.0 + hh(i, 21) * 30.0
		var t := float(k) - b
		if t < 0.0 or t >= 22.0:
			continue
		var ang := hh(i, 22) * TAU
		var r := sqrt(hh(i, 23)) * float(e["alcance"]) * 0.7
		var p := o + Vector3(cos(ang) * r, 0.12 + 0.02 * t, sin(ang) * r * 0.85)
		pt(VEU, SOPRO, p, 0.2 + 0.3 * eo(t / 22.0), t / 22.0, hh(i, 24), 0.0, Color(0.32, 0.4, 0.48), 1.0)
	# luz: a caverna acende em azul (pintada nos dois renderers; OmniLight a mais no PC)
	var en := 4.5 if k < 2 else 3.4 * env * flick
	luz(o + Vector3(0, 0.8, 0), ELET_LUZ, en, 4.0 + 6.0 * eo(k / 6.0))

# ------------------------------------------------------------------ (b) Visgo
# {de: mão de quem joga, alvo: Node3D aliado, alt: altura do impacto, choque_k: quadro do choque, choque_de: Vector3}

# ================================================================== GOLPES DAS CLASSES CLÁSSICAS
# A arma segue um ARCO analítico em função do quadro (determinista; a folha salta para qualquer quadro). O mesmo arco
# posiciona o adereço da arma na cena de prova (arma_xf) e desenha o smear: o que se vê e o rastro nunca discordam.
# No jogo, passe "arma_fn": Callable(kf: float) -> Transform3D (o osso da arma amostrado; y = ao longo da lâmina)
# e o smear usa essa função no lugar do arco.

func _w(q: Dictionary, th: float) -> Vector3:
	var r := deg_to_rad(th)
	return (Vector3(q["X"]) * cos(r) + Vector3(q["Y"]) * sin(r)).normalized()

func _golpe_par(e: Dictionary) -> Dictionary:
	var q0 := _golpe_par0(e)
	# v3 integração: com a arma real (arma_fn), o raio do smear vem do comprimento da lâmina do personagem
	if e.has("r1"):
		q0["r0"] = float(e.get("r0", float(e["r1"]) * 0.3)); q0["r1"] = float(e["r1"])
	return q0

func _golpe_par0(e: Dictionary) -> Dictionary:
	var H: Vector3 = e["heroi"]
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var R := Vector3.UP.cross(D).normalized()
	var g := int(e.get("golpe", 3))
	if String(e["tipo"]) == "maca":
		# maça: arco por cima, largo e pesado; a cabeça (r 0,62 a 0,86) é o que pesa
		return {"piv": H + Vector3.UP * 0.82 + R * 0.08, "X": D, "Y": Vector3.UP, "r0": 0.5, "r1": 0.9, "pega": 0.1,
			"g": 75.0, "s": 168.0, "c": -40.0, "e": -47.0, "a": 4, "fo": 5, "rec": 46}
	if g == 3:
		# golpe descendente: sobe por cima da cabeça, segura, desce reto até o chão à frente
		return {"piv": H + Vector3.UP * 0.86 + R * 0.06, "X": D, "Y": Vector3.UP, "r0": 0.32, "r1": 1.04, "pega": 0.12,
			"g": 40.0, "s": 150.0, "c": -48.0, "e": -60.0, "a": 3, "fo": 6, "rec": 40}
	var sg := 1.0 if g == 1 else -1.0
	# cortes 1 e 2: horizontais, um para cada lado (o 1 desce um pouco, o 2 sobe)
	return {"piv": H + Vector3.UP * 0.66 + R * 0.12 * sg, "X": (D - Vector3.UP * 0.1).normalized(),
		"Y": (R * sg + Vector3.UP * (0.32 if g == 1 else -0.12)).normalized(), "r0": 0.34, "r1": 1.0, "pega": 0.12,
		"g": 50.0, "s": 118.0, "c": 0.0, "e": -105.0, "a": 3, "fo": 8, "rec": 26}

func _ang(q: Dictionary, kf: float, pre: int) -> float:
	var a: float = q["a"]; var fo: float = q["fo"]
	if kf < -a:
		# enrola devagar (ease-out) e SEGURA os últimos quadros no alto: a pausa que vende o peso
		var t := cl((kf + pre) / maxf(pre - a, 1.0))
		return lerpf(q["g"], q["s"], eo(t / 0.78))
	if kf < 0.0:
		# a descida: acelera (ease-in) e chega no contato na velocidade máxima
		var t := cl((kf + a) / a)
		return lerpf(q["s"], q["c"], pow(t, 1.7))
	if kf < fo:
		return lerpf(q["c"], q["e"], eo(kf / fo))
	var t := cl((kf - fo) / float(q["rec"]))
	return lerpf(q["e"], q["g"], t * t * (3.0 - 2.0 * t))

func arma_xf(e: Dictionary, kf: float) -> Transform3D:
	# posição do adereço da arma no quadro kf (relativo ao contato). Origem = pegada; +Y = ao longo da arma.
	var tipo := String(e["tipo"])
	if tipo == "espada" or tipo == "maca":
		var q := _golpe_par(e)
		var th := _ang(q, kf, int(e["pre"]))
		var w := _w(q, th)
		var N := Vector3(q["X"]).cross(Vector3(q["Y"])).normalized()
		var T := N.cross(w).normalized()
		return Transform3D(Basis(T, w, N), Vector3(q["piv"]) + w * float(q["pega"]))
	if tipo == "escudo":
		var r := _escudo_par(e, kf)
		var D: Vector3 = r["D"]
		var lado := Vector3.UP.cross(D).normalized()
		var b := Basis(lado, Vector3.UP, D).rotated(Vector3.UP, r["giro"])
		b = b.rotated(lado, r["inclina"])
		return Transform3D(b, r["c"])
	if tipo == "flecha":
		var r := _arco_par(e, kf)
		var D: Vector3 = r["D"]
		var lado := Vector3.UP.cross(D).normalized()
		return Transform3D(Basis(lado, Vector3.UP, D).rotated(lado, r["recuo"] * 0.25), r["B"] - D * r["recuo"] * 0.05)
	return Transform3D(Basis(), e.get("heroi", Vector3.ZERO))

func rot_tela(d: Vector3) -> float:
	# rotação (no plano da tela) que faz o +Y da forma apontar para a direção d do mundo
	var b := cam.global_transform.basis
	return atan2(d.dot(b.y), d.dot(b.x)) - PI * 0.5

func _smear(e: Dictionary, q: Dictionary, k: int, hue: Color, brilho: float, ra: float, rb: float) -> void:
	if e.has("arma_fn"):
		_rastro_osso(e, k, hue, brilho, ra, rb)
		return
	var pre := int(e["pre"])
	var a: float = q["a"]; var fo: float = q["fo"]
	if k < -int(a) - 1 or k > int(fo) + 3:
		return
	var span := minf(a + 1.6, 2.8)
	var piv: Vector3 = q["piv"]
	var pts := []; var L := []; var lados := []
	var idade := cl(float(k) / (fo + 3.0)) if k > 0 else 0.0
	for j in 22:
		var u := j / 21.0
		var kf := maxf(float(k) - span * u, -a - 0.6)
		var w := _w(q, _ang(q, kf, pre))
		if e.has("arma_fn"):
			var xf: Transform3D = (e["arma_fn"] as Callable).call(kf)
			w = xf.basis.y.normalized(); piv = xf.origin
		pts.append(piv + w * ra); lados.append(w); L.append(rb - ra)
	fita(SOLIDO, D_LAMINA, pts, L, hue, brilho, idade, float(e["id"]) * 0.137, lados)
	if pc:
		fita(ADD, D_LAMINA, pts, L, hue, 0.4 * brilho, idade, float(e["id"]) * 0.137, lados)

# r1: RASTRO da arma real: fita pelas últimas 6 posições do osso da arma (amostradas a cada meio quadro), do 'ra' ao
# 'rb' ao longo da lâmina; a largura acompanha a VELOCIDADE da ponta (some na pausa, cheia no golpe) e o rastro
# nunca passa da lâmina. Só existe enquanto a arma corre (antes do contato e 4 quadros depois).
func _rastro_osso(e: Dictionary, k: int, hue: Color, brilho: float, ra: float, rb: float) -> void:
	# r2b: smear CURTO (3 quadros de amostras, vida de 3-4 quadros depois do contato), curva Catmull-Rom (sem quina),
	# largura de 60% da anterior, alfa em gradiente (forte no gume e na cabeça, some para a cauda e para dentro),
	# borda de fuga comida por ruído que rola, cor do metal e núcleo branco só no 1º quadro do contato.
	# Antes do contato, o rastro é CORTADO onde entraria no corpo do alvo (ele não pode atravessar o alvo antes
	# do quadro do golpe); o primeiro quadro em que a cabeça toca o alvo fica em e["_smear_toque"].
	var fn: Callable = e["arma_fn"]
	if k < -10 or k > 3:
		return
	var vmax := 0.0
	var amostras := []
	for j in 7:
		var kf := float(k) - j * 0.5
		var xf: Transform3D = fn.call(kf)
		var xf2: Transform3D = fn.call(kf - 0.5)
		var w := xf.basis.y.normalized()
		var tip := xf.origin + w * rb
		var tip2 := xf2.origin + xf2.basis.y.normalized() * rb
		var v := (tip - tip2).length() * 120.0
		vmax = maxf(vmax, v)
		amostras.append([xf.origin, w, v, tip])
	if vmax < 2.0:
		return
	var alvo: Node3D = e.get("alvo")
	if alvo and k < 0:
		var ax := alvo.global_position
		var corte := amostras.size()
		for j in amostras.size():
			var tp: Vector3 = amostras[j][3]
			var mid: Vector3 = (amostras[j][0] as Vector3) + (amostras[j][1] as Vector3) * (rb * 0.7)
			for q in [tp, mid]:
				var dq: Vector3 = q - ax
				if Vector2(dq.x, dq.z).length() < 0.26 and dq.y > 0.0 and dq.y < 1.1:
					corte = mini(corte, j)
		if corte < amostras.size():
			if corte == 0 and not e.has("_smear_toque"):
				e["_smear_toque"] = k
			amostras = amostras.slice(0, maxi(corte, 1))
	if amostras.size() < 2:
		return
	# Catmull-Rom em 3 subdivisões por trecho (origem e direção da lâmina)
	var suaves := []
	var n := amostras.size()
	for j in n - 1:
		var a0: Array = amostras[maxi(j - 1, 0)]; var a1: Array = amostras[j]; var a2: Array = amostras[j + 1]; var a3: Array = amostras[mini(j + 2, n - 1)]
		for s_ in 3:
			var t := s_ / 3.0
			var o := _cr(a0[0], a1[0], a2[0], a3[0], t)
			var w := _cr(a0[1], a1[1], a2[1], a3[1], t).normalized()
			suaves.append([o, w, lerpf(float(a1[2]), float(a2[2]), t)])
	suaves.append([amostras[n - 1][0], amostras[n - 1][1], amostras[n - 1][2]])
	var idade := cl(float(k) / 4.0) if k > 0 else 0.0
	var pts := []; var L := []; var lados := []
	var m := suaves.size()
	for j in m:
		var a: Array = suaves[j]
		var u := j / float(m - 1)
		var cheio := cl((float(a[2]) - 1.5) / 5.0) * (1.0 - u * u * 0.6)
		var larg := (rb - ra) * 0.6 * cheio
		pts.append((a[0] as Vector3) + (a[1] as Vector3) * (rb - larg)); lados.append(a[1]); L.append(larg)
	fita(VEU, D_LAMINA2, pts, L, hue, brilho, idade, float(e["id"]) * 0.137, lados)
	if k == 0 or k == 1:
		# núcleo branco só no quadro do contato (e meio quadro depois): fio fino no gume, aditivo
		var pg := []; var Lg := []
		for j in mini(m, 7):
			pg.append((pts[j] as Vector3) + (lados[j] as Vector3) * float(L[j]) * 1.7); Lg.append(float(L[j]) * 0.3 * (1.0 - j / 7.0))
		fita(ADD, D_LAMINA2, pg, Lg, Color(1.0, 0.97, 0.9), (1.2 if k == 0 else 0.5) * brilho, 0.0, float(e["id"]) * 0.137, lados.slice(0, pg.size()))

static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t; var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

# faíscas de metal num cone (balística com arrasto); 'esp' = abertura do cone
func _faiscas(p: Vector3, dir: Vector3, k: int, n: int, vel: float, cor: Color, larg: float, s0: int, esp := 1.3, vida0 := 10.0) -> void:
	var t := k / 60.0
	for i in n:
		var vida := vida0 + 9.0 * hh(i + s0, 61)
		if k < 0 or k >= vida:
			continue
		var dv := (dir + Vector3(hh(i + s0, 62) - 0.5, hh(i + s0, 63) * 0.8, hh(i + s0, 64) - 0.5) * esp).normalized()
		var v0 := dv * vel * (0.55 + 0.6 * hh(i + s0, 65))
		var ea := exp(-5.0 * t)
		var pp := p + v0 * (1.0 - ea) / 5.0 + Vector3(0, -3.5 * t * t, 0)
		var v := v0 * ea + Vector3(0, -7.0 * t, 0)
		pe(SOLIDO, FAISCA, pp, v * 0.04, larg, k / vida, hh(i + s0, 66), cor, 1.3)

# poeira que rola pelo chão em anel (ou num setor, se 'dir' tiver comprimento) e sobe devagar
func _poeira(p: Vector3, k: int, n: int, R: float, tam: float, dur: float, s0: int, dir := Vector3.ZERO, abre := 1.0, cor := POEIRA) -> void:
	# r1: fumaça curta e contida: no máximo 8 sopros, vida de 18 a 24 quadros, 0,6x do tamanho, raio 0,7x
	n = mini(n, 8); dur = clampf(dur * 0.36, 18.0, 24.0); tam *= 0.6; R *= 0.7
	var tt := float(k) / dur
	if tt < 0.0 or tt >= 1.0:
		return
	var yaw0 := atan2(dir.x, dir.z) if dir.length() > 0.1 else 0.0
	for i in n:
		var ang := (float(i) / n * TAU + hh(i + s0, 111) * 0.4) if dir.length() < 0.1 else yaw0 + (float(i) / maxf(n - 1, 1) - 0.5) * abre * 2.0 + (hh(i + s0, 111) - 0.5) * 0.2
		var r := (0.2 + R * (1.0 - exp(-tt * 5.0))) * (0.8 + 0.35 * hh(i + s0, 113))
		var pp := p + Vector3(sin(ang) * r, 0.0, cos(ang) * r)
		pp.y = h(pp.x, pp.z) + 0.1 + 0.3 * eo(tt) * (0.6 + 0.6 * hh(i + s0, 114))
		pt(SOLIDO, SOPRO, pp, tam * (0.6 + 0.9 * eo(tt)) * (0.8 + 0.4 * hh(i + s0, 115)), tt, hh(i + s0, 112) + 3.0, 0.0, cor * (0.9 + 0.25 * hh(i + s0, 116)), 1.0)

# detritos (pedrinhas) com física simples: sobem, quicam uma vez e assentam
func _detritos(p: Vector3, k: int, n: int, vel: float, s0: int, dir := Vector3.ZERO, cor := ROCHA) -> void:
	if k < 0:
		return
	var t := k / 60.0
	for i in n:
		var ang := hh(i + s0, 101) * TAU
		var out := Vector3(cos(ang), 0, sin(ang))
		if dir.length() > 0.1:
			out = (out * 0.6 + dir * 0.9).normalized()
		var v0 := out * vel * (0.4 + 0.8 * hh(i + s0, 102)) + Vector3(0, vel * (0.9 + 0.9 * hh(i + s0, 103)), 0)
		var pp := _voo(p + out * 0.15 + Vector3(0, 0.05, 0), v0, t, 14.0, 0.35)
		var tam := 0.05 + 0.08 * hh(i + s0, 104)
		pt(SOLIDO, LASCA, pp, tam, cl((k - 60) / 50.0), hh(i + s0, 105), hh(i + s0, 106) * 6.0 + t * 12.0 * (1.0 - cl(t * 1.2)), cor * (0.85 + 0.3 * hh(i + s0, 108)), 1.0)

# tinta do inimigo (o "sangue" deles é tinta magenta escura): gotas que caem e mancham o chão
func _tinta(p: Vector3, dir: Vector3, k: int, n: int, s0: int) -> void:
	for i in n:
		var vida := 26.0
		if k < 0 or k >= vida:
			continue
		var dv := (dir + Vector3(hh(i + s0, 71) - 0.5, 0.6 + hh(i + s0, 72) * 0.5, hh(i + s0, 73) - 0.5)).normalized()
		var v0 := dv * (1.8 + 1.4 * hh(i + s0, 74))
		var t := k / 60.0
		var pp := p + v0 * t + Vector3(0, -4.9 * t * t, 0)
		var g := h(pp.x, pp.z) + 0.02
		if pp.y < g:
			pp.y = g
			pt(SOLIDO, TINTA, pp, 0.08, 0.2 + k / vida * 0.7, hh(i + s0, 75), 0.0, MAGENTA, 1.0)
		else:
			pe(SOLIDO, GOTA, pp, (v0 + Vector3(0, -9.8 * t, 0)) * 0.025, 0.055, 0.0, hh(i + s0, 76), Color(0.3, 0.06, 0.2), 1.0)

# ------------------------------------------------------------------ (c1) ESPADA do Cavaleiro
# {heroi: pé do herói, dir: para onde golpeia, golpe: 1 | 2 | 3 (3 = descendente, pesado), alvo: Node3D, p: ponto do
#  contato (opcional; senão a ponta da lâmina no contato)}. Corte-corte-golpe descendente: 8, 8 e 16 quadros de
#  antecipação; o 3º planta no chão (rachas, poeira, detritos, estrela grande).
func _fx_espada(e: Dictionary, k: int) -> void:
	var q := _golpe_par(e)
	var g := int(e["golpe"])
	# demo: hierarquia de impacto. nivel 0 = básico leve (1º/2º), 1 = médio (3º do combo), 2 = pesado (especiais)
	var nv := int(e.get("nivel", 2 if g == 3 else 0))
	var pesado := nv >= 2
	var s: float = [0.6, 1.1, 1.6][nv]
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var wc := _w(q, float(q["c"]))
	var ponta_c: Vector3 = e.get("ponta_c", Vector3(q["piv"]) + wc * float(q["r1"]))
	var p: Vector3 = e.get("p", ponta_c)
	var alvo: Node3D = e.get("alvo")
	# brilho no gume no alto do enrolar ("ting"): diz ao jogador que o golpe vem
	var a: float = q["a"]
	var kg := k + int(e["pre"]) - int(round((float(e["pre"]) - a) * 0.78))
	if kg >= 0 and kg < 5:
		var wt := _w(q, _ang(q, k, int(e["pre"])))
		var pv: Vector3 = q["piv"]
		if e.has("arma_fn"):
			var xg: Transform3D = (e["arma_fn"] as Callable).call(float(k))
			wt = xg.basis.y.normalized(); pv = xg.origin
		pt(SOLIDO, ESTRELA, pv + wt * float(q["r1"]) * 0.92, [0.12, 0.3, 0.22, 0.12, 0.06][kg] * s, kg / 5.0, 3.0, 0.4, Color(0.85, 0.92, 1.0), 1.3)
	_smear(e, q, k, ACO, 1.0, float(q["r1"]) * 0.45, float(q["r1"]))
	if k < 0:
		return
	var tang := (_w(q, float(q["c"]) - 10.0) - _w(q, float(q["c"]) + 10.0)).normalized()
	if e.has("tang"):
		tang = e["tang"]
	if g == 3:
		tang = (D * 0.5 + Vector3.DOWN * 0.3).normalized()
	# contato: estrela no tom quente do metal, talho atravessando o alvo, faíscas no sentido do golpe
	if k < 3:
		pt(SOLIDO, ESTRELA, p, [0.62, 0.44, 0.24][k] * s, k / 3.0, 11.0 + g, hh(int(e["id"]), 1) * PI, FAGULHA, 1.35)
	if k < 2:
		pt(ADD, HALO, p, 0.5 * s, 0.0, 0.0, 0.0, FAGULHA, [0.22, 0.4, 0.45][nv])
	if k < 9 and not pesado:
		var lado := tang.cross(D).normalized()
		if lado.length() < 0.1:
			lado = Vector3.UP
		var A := p - tang * 0.48; var B := p + tang * 0.48
		var w := 0.08 * s * (1.0 - k / 9.0)
		fita(SOLIDO, D_RAIO, [A * 1.0 + (p - A) * (0.4 if nv == 0 else 0.0), p + lado * 0.03, B + (p - B) * (0.4 if nv == 0 else 0.0)], [0.0, w, 0.0], Color(1.0, 0.9, 0.75), 1.1 if nv == 0 else 1.25, k / 9.0)
	_faiscas(p, (tang + D * 0.6).normalized(), k, [5, 12, 24][nv], 6.5 * s, FAGULHA, 0.03 * s, 7 * g, 1.2)
	_tinta(p, (tang + D).normalized(), k, [2, 4, 6][nv], 3 * g)
	if nv == 1:
		# médio (3º golpe): anel curto e poeira no chão, sem rachas, sem detritos, sem distorção
		var pm_ := ponta_c; pm_.y = h(pm_.x, pm_.z)
		if k < 8:
			pt(ADD, ANEL_CHAO, pm_ + Vector3(0, 0.05, 0), 1.2 * (0.4 + 1.2 * eo(k / 8.0)), k / 8.0, 22.0, 0.0, FAGULHA, 1.1)
		_poeira(pm_, k - 1, 6, 0.9, 0.32, 44.0, 5)
	if pesado:
		# o golpe descendente planta no chão: rachas em brasa, anel, poeira que rola, coluna e detritos
		var pc_ := ponta_c; pc_.y = h(pc_.x, pc_.z)
		if k < 10:
			pt(ADD, ANEL_CHAO, pc_ + Vector3(0, 0.05, 0), 2.0 * (0.4 + 1.6 * eo(k / 10.0)), k / 10.0, 22.0, 0.0, FAGULHA, 1.5)
		marca(e, "rachas", pc_, 1.2, 1, {"prog": eo(k / 4.0), "calor": cl(1.0 - k / 22.0), "some": cl((k - 50) / 60.0), "cor": ROCHA, "cor2": FAGULHA})
		marca(e, "choque", pc_, 1.6, 0, {"prog": eo(k / 12.0), "idade": cl(k / 14.0), "cor": Color(0.5, 0.46, 0.42), "setor": -1.0})
		_poeira(pc_, k - 1, 12, 1.5, 0.42, 64.0, 5)
		_detritos(pc_, k, 12, 3.2, 9)
		distorcer(e, "dist", pc_ + Vector3(0, 0.4, 0), 4.5, 0, cl(k / 16.0), 0.025)
	elif alvo:
		_poeira(alvo.global_position, k - 2, 3, 0.35, 0.3, 36.0, 40 + g * 3, D, 0.5)
	if alvo and k < 2:
		clarear(alvo, 1.0)
	luz(p, FAGULHA, [0.6, 1.6, 2.6][nv] * pow(1.0 - cl(k / (12.0 if pesado else 7.0)), 2.0), 2.4 * s)

# ------------------------------------------------------------------ (c2) PANCADA DE ESCUDO
# {heroi, dir, alvo}: puxa o escudo para trás e agacha (12 quadros), investida curta de 0,55 m em 4 quadros, contato.
func _escudo_par(e: Dictionary, kf: float) -> Dictionary:
	var H: Vector3 = e["heroi"]
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var R := Vector3.UP.cross(D).normalized()
	var pre := float(e["pre"])
	var desl := 0.0       # quanto o herói já avançou
	var frente := 0.3     # escudo à frente do herói
	var y := 0.5
	var giro := 0.0; var inclina := 0.0
	if kf < -4.0:
		var t := cl((kf + pre) / (pre - 4.0))
		frente = lerpf(0.3, 0.1, eo(t)); y = lerpf(0.5, 0.44, eo(t)); giro = 0.5 * eo(t); inclina = -0.15 * eo(t)
	elif kf < 0.0:
		var t := cl((kf + 4.0) / 4.0)
		desl = 0.55 * ei(t); frente = lerpf(0.1, 0.36, t); y = 0.47; giro = 0.5 * (1.0 - t); inclina = 0.1 * t
	else:
		var t := cl(kf / 30.0)
		desl = 0.55 + 0.08 * eo(cl(kf / 6.0)) - 0.0 * t
		frente = lerpf(0.42, 0.3, eo(t)); y = lerpf(0.5, 0.5, t); inclina = 0.1 * exp(-kf / 6.0) * cos(kf * 0.6)
	var c: Vector3 = H + D * (desl + frente) + Vector3.UP * y - R * 0.05
	if e.has("c_fn"):
		# v3 integração: o centro do escudo é o osso real do personagem; o avanço também
		c = (e["c_fn"] as Callable).call(kf)
		desl = maxf((c - H).dot(D) - 0.3, 0.0)
	return {"c": c, "D": D, "giro": giro, "inclina": inclina, "desl": desl}

func _fx_escudo(e: Dictionary, k: int) -> void:
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var H: Vector3 = e["heroi"]
	var r := _escudo_par(e, float(k))
	var c: Vector3 = r["c"]
	var alvo: Node3D = e.get("alvo")
	var pre := int(e["pre"])
	# v4: a Pancada é AÇO FRIO (azul-acinzentado), não branco-creme: lê diferente da Investida e do Grito
	var aco := ACO_FRIO
	var aco_claro := ACO_FRIO.lerp(Color(0.9, 0.96, 1.0), 0.55)
	if k < 0:
		if k < -4:
			# planta os pés: dois sopros pequenos de poeira e pedrinhas que tremem
			var t := float(k + pre) / (pre - 4)
			if t > 0.3:
				_poeira(H, int((t - 0.3) * 30.0), 3, 0.35, 0.22, 40.0, 60, -D, 0.9)
			return
		# investida: riscos de velocidade atrás do escudo, rastro de poeira nos pés, sulco no chão
		var lado := Vector3.UP.cross(D).normalized()
		for j in 6:
			var off := lado * (hh(j, 141) - 0.5) * 0.7 + Vector3(0, (hh(j, 142) - 0.3) * 0.5, 0)
			pe(SOLIDO, RISCO, c - D * (0.35 + 0.18 * j) + off, D * 0.16, 0.014, 0.0, j, aco_claro, 1.0)
		var pf := H + D * float(r["desl"]); pf.y = h(pf.x, pf.z)
		for j in 4:
			var pp := pf - D * (0.1 + 0.22 * j) + lado * (hh(j, 143) - 0.5) * 0.3
			pp.y = h(pp.x, pp.z) + 0.08
			pt(SOLIDO, SOPRO, pp, 0.16 + 0.05 * j, 0.15 * j, hh(j, 144) + 2.0, 0.0, POEIRA, 1.0)
		return
	var p := c + D * 0.12
	# contato: estrela, dois anéis de pressão no plano do escudo, faíscas do aro de ferro
	if k < 3:
		pt(SOLIDO, ESTRELA, p, [0.72, 0.5, 0.28][k], k / 3.0, 13.0, 0.785, aco_claro, 1.3)
	if k < 12:
		pe(SOLIDO, ANEL_PLANO, p + D * (0.1 + 0.4 * eo(k / 12.0)), D * (0.25 + 0.55 * eo(k / 12.0)), 0.0, k / 12.0, 14.0, aco_claro, 1.15)
	if k < 22:
		pe(SOLIDO, ANEL_PLANO, p + D * (0.05 + 0.7 * eo(k / 22.0)), D * (0.2 + 0.9 * eo(k / 22.0)), 0.0, k / 22.0, 15.0, POEIRA * 1.6, 1.0)
	_faiscas(p, D, k, 6, 4.5, Color(0.72, 0.88, 1.0), 0.028, 21, 1.6)
	_faiscas(p, D, k, 3, 3.6, FAGULHA, 0.024, 27, 1.4)
	# a pancada empurra o AR: duas meias-luas de choque que correm para a frente e se quebram
	for j in 2:
		var kj := k - j * 3
		if kj >= 0 and kj < 11:
			var u := eo(kj / 11.0)
			pt(SOLIDO, CRESCENTE, p + D * (0.15 + 0.9 * u) + Vector3.UP * 0.05, (0.6 + 0.6 * u) * (1.0 - 0.25 * j) * (1.2 if e.get("aparou", false) else 1.0), kj / 11.0, 16.0 + j, rot_tela(D), aco if j == 0 else POEIRA * 1.8, 1.05)
	# a ONDA DE POEIRA: um leque que corre pelo chão para a frente e se abre (sopros grandes + marca no chão)
	var pg := H + D * (float(r["desl"]) + 0.5); pg.y = h(pg.x, pg.z)
	_poeira(pg, k, 11, 1.7, 0.5, 70.0, 31, D, 0.85)
	_poeira(pg - D * 0.3, k - 4, 6, 1.0, 0.36, 50.0, 47, D, 1.3)
	marca(e, "choque", pg - D * 0.4, 2.3, 0, {"prog": eo(k / 12.0), "idade": cl(k / 15.0), "cor": Color(0.5, 0.46, 0.42), "setor": 0.35, "setor_dir": Vector2(D.x, D.z)})
	_detritos(pg, k, 8, 2.2, 13, D)
	distorcer(e, "dist", p + D * 0.3, 2.6, 0, cl(k / 12.0), 0.03)
	if alvo and k < 2:
		clarear(alvo, 1.0, aco_claro)
	# aparou: a resposta sai com um corte de aço que atravessa o alvo (fio claro + halo frio)
	if e.get("aparou", false) and k < 10:
		var lado2 := Vector3.UP.cross(D).normalized()
		var u2 := eo(k / 10.0)
		fita(ADD, D_RAIO2, [p - lado2 * 0.7 * u2 + Vector3.UP * 0.1, p + lado2 * 0.7 * u2 - Vector3.UP * 0.05], [0.05, 0.05], ACO_FRIO, 1.4 * (1.0 - k / 10.0))
		pt(ADD, HALO, p, 0.9, 0.0, 0.0, 0.0, ACO_FRIO, 0.7 * (1.0 - k / 10.0))
	luz(p, ACO_FRIO, 1.8 * pow(1.0 - cl(k / 9.0), 2.0), 2.6)

# ------------------------------------------------------------------ (c3) FLECHA da Arqueira
# {de: mão do arco, alvo: Node3D (ou para: Vector3), carga: 0 (tiro rápido) a 1 (carregado), tipo: "comum" | "gelo" |
#  "agua"}. k = 0 é o IMPACTO; a soltura acontece em k = -voo; puxar dura 9 + 24 x carga quadros (com pausa no pico).
func _arco_par(e: Dictionary, kf: float) -> Dictionary:
	var B: Vector3 = e["de"]
	var para := _alvo_pos(e)
	var D := para - B; D.y = 0.0; D = D.normalized()
	var voo := float(e["voo"]); var puxar := float(e["puxar"])
	var ks := kf + voo         # 0 = soltura
	var tensao := 0.0; var recuo := 0.0
	if ks < 0.0:
		var t := cl((ks + puxar) / puxar)
		# puxa com o corpo inteiro: rápido no começo, devagar no fim, e SEGURA (tremendo) no tiro carregado
		tensao = eo(t / 0.7) if t < 0.7 else 1.0
	else:
		recuo = exp(-ks / 5.0) * cos(ks * 0.9)
	return {"B": B, "D": D, "tensao": tensao, "recuo": recuo, "ks": ks, "para": para}

func _corda(B: Vector3, D: Vector3, nock: Vector3, vib: float, ks: float) -> void:
	if _sem_arco:
		return
	var lado := Vector3.UP.cross(D).normalized()
	var top := B + Vector3.UP * 0.58 - D * 0.1
	var bot := B - Vector3.UP * 0.58 - D * 0.1
	var pts := []; var L := []
	for j in 9:
		var u := j / 8.0
		var p: Vector3 = top.lerp(nock, u * 2.0) if u <= 0.5 else nock.lerp(bot, (u - 0.5) * 2.0)
		p += lado * vib * sin(PI * u * 2.0) * sin(ks * 2.6) * 0.04
		pts.append(p); L.append(0.012)
	fita(SOLIDO, D_CORDA, pts, L, Color(0.85, 0.8, 0.68), 1.0, 0.0, 0.0, [], true)

func _flecha_no(e: Dictionary) -> Node3D:
	return no(e, "flecha", func():
		var raiz := Node3D.new()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.8
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# haste ao longo de -Z (ponta em -Z para look_at), seção hexagonal
		var cores := [Color(0.55, 0.38, 0.2), Color(0.62, 0.66, 0.72), Color(0.92, 0.9, 0.84)]
		var anel := func(z: float, r: float) -> Array:
			var a := []
			for i in 6:
				var t := TAU * i / 6.0
				a.append(Vector3(cos(t) * r, sin(t) * r, z))
			return a
		var tubo := func(z0: float, z1: float, r0: float, r1: float, cor: Color) -> void:
			var A: Array = anel.call(z0, r0); var Bb: Array = anel.call(z1, r1)
			for i in 6:
				var j := (i + 1) % 6
				for v in [A[i], Bb[i], Bb[j], A[i], Bb[j], A[j]]:
					st.set_color(cor); st.set_normal(Vector3(v.x, v.y, 0).normalized()); st.add_vertex(v)
		tubo.call(0.32, -0.3, 0.009, 0.009, cores[0])
		tubo.call(-0.3, -0.33, 0.02, 0.022, cores[1])
		tubo.call(-0.33, -0.4, 0.022, 0.001, cores[1])
		# penas: 3 aletas
		for i in 3:
			var t := TAU * i / 3.0
			var dv := Vector3(cos(t), sin(t), 0)
			var q := [Vector3(0, 0, 0.3), dv * 0.05 + Vector3(0, 0, 0.27), dv * 0.045 + Vector3(0, 0, 0.16), Vector3(0, 0, 0.18)]
			for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
				st.set_color(cores[2]); st.set_normal(dv.cross(Vector3(0, 0, 1))); st.add_vertex(v)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		raiz.add_child(mi)
		return raiz)

func _fx_flecha(e: Dictionary, k: int) -> void:
	var r := _arco_par(e, float(k))
	var B: Vector3 = r["B"]; var D: Vector3 = r["D"]; var para: Vector3 = r["para"]
	var carga: float = e["carga"]
	var tipo := String(e["tipo"])
	var ks: float = r["ks"]
	var cor_r := ACO.lerp(Color(0.7, 0.95, 1.0), carga)
	if tipo == "gelo":
		cor_r = GELO
	elif tipo == "agua":
		cor_r = AGUA
	var voo := float(e["voo"])
	var fl := _flecha_no(e)
	var alvo: Node3D = e.get("alvo")
	if ks < 0.0:
		# puxando: corda até o nock, flecha encaixada, (carregado) a ponta junta luz
		var ten: float = r["tensao"]
		var nock := B - D * (0.04 + 0.42 * ten)
		var trem := Vector3.UP * sin(ks * 3.1) * 0.006 * carga * (1.0 if ten >= 0.99 else 0.0)
		_corda(B, D, nock + trem, 0.0, 0.0)
		fl.global_position = nock + trem + D * 0.32
		fl.look_at(fl.global_position + D, Vector3.UP)
		var tip := nock + D * 0.72
		if carga > 0.0:
			var g := ten * carga
			for i in 12:
				var ang := hh(i, 301) * TAU
				var dir := Vector3(cos(ang), sin(ang) * 0.8, sin(ang * 1.3) * 0.6).normalized()
				var ph := fposmod(ten * 1.6 + hh(i, 302), 1.0)
				pe(SOLIDO, RISCO, tip + dir * (1.0 - ph) * 0.7, -dir * 0.05 * (0.5 + ph), 0.012, 0.0, hh(i, 303), cor_r, 1.15)
			pe(SOLIDO, ANEL_PLANO, tip, D * (0.32 - 0.22 * g), 0.0, 0.5 - 0.4 * g, 304.0, cor_r, 1.1)
			pt(SOLIDO, ESTRELA, tip, 0.1 + 0.18 * g * (0.85 + 0.15 * sin(ks * 1.7)), 0.2, 305.0, ks * 0.2, cor_r, 1.3)
			pt(ADD, HALO, tip, 0.5 * g, 0.0, 0.0, 0.0, cor_r, 0.5 * g)
			luz(tip, cor_r, 1.4 * g, 2.4)
		if _sem_arco:
			_nos_usados.erase("%d:flecha" % e["id"])
		return
	# soltou: corda vibra, anel de ar no arco, o arco recua
	_corda(B, D, B - D * 0.04, exp(-ks / 6.0), ks)
	if ks < 8.0:
		pe(SOLIDO, ANEL_PLANO, B + D * (0.15 + 0.3 * eo(ks / 8.0)), D * (0.12 + 0.2 * eo(ks / 8.0)), 0.0, ks / 8.0, 306.0, Color(0.9, 0.92, 0.95), 1.0)
	var tip0 := B + D * 0.68
	var alvo_p := para
	if k < 0:
		var t := cl(ks / voo)
		var pos := tip0.lerp(alvo_p, t) + Vector3(0, 0.25 * t * (1.0 - t) * (1.0 - carga), 0)
		fl.global_position = pos - (alvo_p - tip0).normalized() * 0.4
		fl.look_at(pos + (alvo_p - tip0).normalized(), Vector3.UP)
		# rastro: fita fina de 2 tons (+ espiral de vento no carregado; + geada que cai da flecha de gelo)
		var pts := []; var L := []
		for j in 10:
			var tj := maxf(t - j * 0.07, 0.0)
			pts.append(tip0.lerp(alvo_p, tj) + Vector3(0, 0.25 * tj * (1.0 - tj) * (1.0 - carga), 0) - (alvo_p - tip0).normalized() * 0.35)
			L.append((0.05 + 0.06 * carga) * (1.0 - j / 10.0) + 0.006)
		fita(SOLIDO, D_RASTRO, pts, L, cor_r, 1.1, 0.0, 0.4)
		if carga > 0.3:
			var lado := Vector3.UP.cross(D).normalized()
			for hlx in 2:
				var sp := []; var sl := []
				for j in 12:
					var tj := maxf(t - j * 0.05, 0.0)
					var ang := tj * 22.0 + hlx * PI
					sp.append(tip0.lerp(alvo_p, tj) - (alvo_p - tip0).normalized() * 0.3 + (lado * cos(ang) + Vector3.UP * sin(ang)) * 0.12 * (1.0 - j / 12.0))
					sl.append(0.025 * (1.0 - j / 12.0))
				fita(SOLIDO, D_RASTRO, sp, sl, cor_r.lerp(Color.WHITE, 0.3), 1.2, 0.0, 0.7 + hlx * 0.1)
		if tipo == "gelo":
			for j in 7:
				var tj := maxf(t - 0.06 - j * 0.07, 0.0)
				var pj := tip0.lerp(alvo_p, tj) + Vector3(sin(j * 2.3) * 0.05, -0.04 * (j + 1) * 0.5, cos(j * 1.7) * 0.05)
				pt(ADD, MOTE, pj, 0.07 * (1.0 - j / 7.0), j / 7.0, hh(j, 801), 0.0, GELO_CLARO, 1.2)
				if j % 2 == 0:
					pt(SOLIDO, LASCA, pj, 0.04, 0.2, hh(j, 802), f_atual * 0.4 + j, GELO, 1.0)
		luz(pos, cor_r, 0.5 + 1.2 * carga, 1.8)
		return
	# impacto: a flecha crava e TREME; estrela, lascas de madeira e faíscas; o alvo pisca
	var dirv := (alvo_p - tip0).normalized()
	var prof := 0.12
	if tipo == "gelo":
		_estilhas_gelo(alvo_p, -dirv, k, 10, 0.9)
	if false:
		pass
	else:
		var trem := exp(-k / 7.0) * sin(k * 1.9) * 0.22
		var ancora := alvo_p + dirv * prof
		if alvo:
			ancora = alvo.global_position + (alvo_p - alvo.global_position) + dirv * prof
		var lado := Vector3.UP.cross(dirv).normalized()
		var dir_t := (dirv + lado * trem + Vector3.UP * trem * 0.5).normalized()
		fl.global_position = ancora - dir_t * 0.4
		fl.look_at(ancora, Vector3.UP)
		if k > 60:
			_nos_usados.erase("%d:flecha" % e["id"])
	var s := (1.0 + 0.7 * carga) * (0.65 if int(e.get("nivel", 1)) == 0 else 1.0)
	if k < 3:
		pt(SOLIDO, ESTRELA, alvo_p, [0.42, 0.3, 0.16][k] * s, k / 3.0, 307.0, 0.4, cor_r if carga > 0.3 else Color(1.0, 0.88, 0.7), 1.3)
	if k < 12 and carga > 0.3:
		pe(SOLIDO, ANEL_PLANO, alvo_p, dirv * (0.2 + 0.7 * eo(k / 12.0)), 0.0, k / 12.0, 308.0, cor_r, 1.15)
	if tipo != "gelo":
		_faiscas(alvo_p, -dirv + Vector3.UP * 0.4, k, (3 if int(e.get("nivel", 1)) == 0 else 5) + int(6 * carga), 3.5, FAGULHA, 0.022, 31, 1.4, 8.0)
		_tinta(alvo_p, dirv, k, 3, 33)
		# lascas de madeira da haste/escudo do alvo
		var t := k / 60.0
		for i in 4:
			if k >= 30:
				break
			var dv := (-dirv + Vector3(hh(i, 311) - 0.5, 0.8, hh(i, 312) - 0.5)).normalized()
			var pp := alvo_p + dv * 2.0 * t + Vector3(0, -4.9 * t * t, 0)
			pe(SOLIDO, FAISCA, pp, dv * 0.05, 0.025, k / 30.0, hh(i, 313), MADEIRA, 1.0)
	if alvo and k < 2:
		clarear(alvo, 1.0 if carga > 0.3 else 0.8, GELO if tipo == "gelo" else Color(1.0, 0.85, 0.6))
	luz(alvo_p, cor_r, (1.0 + 1.6 * carga) * s * pow(1.0 - cl(k / 8.0), 2.0), 2.2)

# ------------------------------------------------------------------ (c4) ESTALO, o raio da Maga
# {ponta: cristal do cajado (Vector3) ou ponta_fn: Callable(f) -> Vector3, alvo: Node3D, cadeia: [Node3D]}
func _fx_estalo(e: Dictionary, k: int) -> void:
	var tip: Vector3 = (e["ponta_fn"] as Callable).call(f_atual) if e.has("ponta_fn") else e["ponta"]
	var alvo: Node3D = e["alvo"]
	var pre := int(e["pre"])
	var tp := alvo.global_position + Vector3(0, 0.5, 0)
	var nv := int(e.get("nivel", 2))
	var s: float = [0.55, 0.8, 1.0][nv]
	if k < 0:
		# carga: o cristal junta faíscas, a luz sobe, anel de runas se fecha em volta do cajado, estalos curtos
		var carga := cl(1.0 + float(k) / pre)
		for i in 16:
			var ang := hh(i, 321) * TAU
			var dir := Vector3(cos(ang), (hh(i, 322) - 0.4) * 1.4, sin(ang)).normalized()
			var ph := fposmod(carga * 1.5 + hh(i, 323), 1.0)
			pe(SOLIDO, RISCO, tip + dir * (1.0 - ph) * 1.1, -dir * (0.05 + 0.08 * ph), 0.013, 0.0, hh(i, 324), ELET, 1.15)
		var pchao := Vector3(tip.x, h(tip.x, tip.z), tip.z)
		if e.has("pe_fn"):
			pchao = (e["pe_fn"] as Callable).call()
		if nv >= 2:
			e["_pchao"] = pchao
		if nv >= 2:
			circulo(e, "circ", pchao, 0.95, "arcano", ELET, Color(0.16, 0.42, 1.0), float(k + pre), -1.0, {"dur_in": minf(float(pre) - 2.0, 13.0), "luz": 0.8, "faiscas": 10, "giro": Vector3(0.3, -0.16, 0.6)})
		pt(SOLIDO, ESTRELA, tip, (0.08 + 0.26 * carga * (0.8 + 0.2 * float(k % 2))) * s, 0.0, 326.0, k * 0.3, ELET, 1.3)
		pt(ADD, HALO, tip, (0.25 + 0.5 * carga) * s, 0.0, 0.0, 0.0, ELET, 0.6 * carga * s)
		if carga > 0.4 and nv >= 1:
			for j in 2:
				var a2 := hh(k / 2, j + 330) * TAU
				raio(tip, tip + Vector3(cos(a2), hh(k / 2, j + 331) - 0.5, sin(a2)) * 0.32, k / 2 * 5 + j, 0.024, ELET, 1.0, 0, 0.3)
		luz(tip, ELET_LUZ, 2.0 * carga * s, 3.2)
		return
	var env := 1.0 if k < 3 else exp(-float(k - 3) / 10.0)
	# o raio principal: grosso nos 3 primeiros quadros, depois pisca (2 de cada 3) e afina até sumir
	if k < 3 or (k < 16 and k % 3 != 2):
		raio(tip, tp, (k / 2) * 17 + 3, 0.11 * s * (0.35 + 0.65 * env), ELET, 1.25, 3 if nv >= 1 else 1, 0.18)
	if k < 3:
		pt(SOLIDO, ESTRELA, tp, [0.95, 0.7, 0.4][k] * s, k / 3.0, 333.0, 0.2, ELET, 1.35)
		pt(SOLIDO, ESTRELA, tip, [0.5, 0.36, 0.2][k] * s, k / 3.0, 334.0, 0.6, ELET, 1.3)
		pt(ADD, HALO, tp, 1.0 * s, 0.0, 0.0, 0.0, ELET, 0.7 * s * (1.0 - k / 3.0))
	if k < 10 and nv >= 1:
		pt(ADD, ANEL, tp, (0.3 + 1.2 * eo(k / 10.0)) * s, k / 10.0, 335.0, 0.0, ELET, 1.3)
	if e.has("_pchao"):
		circulo(e, "circ", e["_pchao"], 0.95, "arcano", ELET, Color(0.16, 0.42, 1.0), float(k + pre), float(k - 4), {"dur_in": minf(float(pre) - 2.0, 13.0), "dur_out": 16.0, "luz": 0.6, "faiscas": 10, "giro": Vector3(0.3, -0.16, 0.6), "forca": 1.0 + exp(-k / 4.0)})
	if k < 2:
		clarear(alvo, 1.0, ELET)
	elif k < 5:
		clarear(alvo, 0.4, ELET)
	# arcos residuais correndo pelo corpo do alvo
	if k >= 2 and k < (40 if nv >= 1 else 16) and k % 2 == 0:
		for j in (2 if nv >= 1 else 1):
			var a3 := hh(k + j * 7, 341) * TAU
			var p1 := alvo.global_position + Vector3(cos(a3) * 0.25, 0.15 + hh(k, 342 + j) * 0.6, sin(a3) * 0.25)
			raio(p1, p1 + Vector3(cos(a3 + 1.4), 0.3 * (hh(k, 343) - 0.5), sin(a3 + 1.4)) * 0.3, k * 3 + j, 0.022 * (1.0 - k / 40.0), ELET, 1.1, 0, 0.35)
	_faiscas(tp, Vector3.UP * 0.5, k, [5, 9, 14][nv], 4.0 * s, ELET, 0.03, 51, 2.2, 12.0)
	# corrente em cadeia: salta para o próximo a cada 4 quadros
	var cad: Array = e.get("cadeia", [])
	var ant := tp
	for i in cad.size():
		var o: Node3D = cad[i]
		var ki := k - 4 * (i + 1)
		var tq := o.global_position + Vector3(0, 0.5, 0)
		if ki >= 0 and ki < 12 and ki % 3 != 2:
			raio(ant, tq, ki / 2 * 11 + i * 5, 0.06 * (1.0 - ki / 14.0), ELET, 1.2, 1, 0.25, 0.25)
		if ki >= 0 and ki < 3:
			pt(SOLIDO, ESTRELA, tq, [0.6, 0.42, 0.22][ki], ki / 3.0, 336.0 + i, 0.2, ELET, 1.3)
		if ki >= 0 and ki < 2:
			clarear(o, 1.0, ELET)
		ant = tq
	# ozônio e o cristal esfriando
	for i in 8:
		var b := 4.0 + hh(i, 351) * 20.0
		var t := float(k) - b
		if t < 0.0 or t >= 60.0:
			continue
		var pp := tp + Vector3((hh(i, 352) - 0.5) * 0.5, 0.1 + 0.012 * t, (hh(i, 353) - 0.5) * 0.5)
		pt(VEU, SOPRO, pp, 0.25 + 0.4 * eo(t / 60.0), t / 60.0, hh(i, 354), 0.0, Color(0.48, 0.6, 0.7), 1.0)
	pt(ADD, HALO, tip, 0.5 * s * exp(-k / 12.0), 0.0, 0.0, 0.0, ELET, 0.5 * s)
	luz(tp, ELET_LUZ, (4.2 if k < 2 else 3.0 * env) * s * s, 4.5 * s)
	luz(tip, ELET_LUZ, 1.6 * s * exp(-k / 8.0), 2.6)

# ------------------------------------------------------------------ (c5) MAÇA do Clérigo
# {heroi, dir, alvo}: arco largo por cima (18 quadros de antecipação), a cabeça atrasa, contato ESMAGADOR no chão
# com faíscas douradas que sobem (a maça é abençoada), rachas em brasa dourada, poeira que rola e detritos.
func _fx_maca(e: Dictionary, k: int) -> void:
	var q := _golpe_par(e)
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var wc := _w(q, float(q["c"]))
	var cab: Vector3 = e.get("ponta_c", Vector3(q["piv"]) + wc * 0.76)
	var p: Vector3 = e.get("p", cab)
	var alvo: Node3D = e.get("alvo")
	var pc_ := cab; pc_.y = h(pc_.x, pc_.z)
	var nv := int(e.get("nivel", 2))
	var s: float = [0.5, 0.8, 1.0][nv]
	if k < 0:
		# a sombra da maça cresce no chão (o golpe avisa) e a cabeça brilha no alto
		var s0 := float(k + int(e["pre"])) / int(e["pre"])
		if nv >= 1:
			marca(e, "sombra", pc_, 0.9, 6, {"prog": eo(s0) * 0.8, "idade": 0.0})
		if k >= -10:
			var wt := _w(q, _ang(q, k, int(e["pre"])))
			pt(ADD, HALO, Vector3(q["piv"]) + wt * 0.76, 0.35 * s0 * s, 0.0, 0.0, 0.0, SAGRADO, 0.5 * s0 * s)
	_smear(e, q, k, LATAO, 1.0, float(e.get("r0", 0.58)), float(e.get("r1", 0.9)))
	if k < 0:
		return
	if k < 4:
		pt(SOLIDO, ESTRELA, p + Vector3(0, 0.1, 0), [1.15, 0.85, 0.55, 0.3][k] * s, k / 4.0, 361.0, 0.785, SAGRADO, 1.35)
		pt(ADD, HALO, p + Vector3(0, 0.2, 0), 0.9 * s, 0.0, 0.0, 0.0, SAGRADO, 0.6 * s * (1.0 - k / 4.0))
	if k < 11 and nv >= 1:
		pt(ADD, ANEL_CHAO, pc_ + Vector3(0, 0.05, 0), 2.0 * s * (0.45 + 2.0 * eo(k / 11.0)) * (0.6 if nv == 1 else 1.0), k / 11.0, 362.0, 0.0, SAGRADO, 1.5)
	if nv == 0:
		# básico leve: estrela, poucas faíscas douradas e um sopro de poeira; nada de rachas, anel ou detritos
		_poeira(pc_, k - 1, 3, 0.5, 0.26, 36.0, 71)
		_faiscas(pc_ + Vector3(0, 0.1, 0), Vector3.UP, k, 5, 3.2, FAGULHA, 0.03, 91, 2.0, 10.0)
		if alvo:
			if k < 2:
				clarear(alvo, 0.8, SAGRADO)
			var sq0 := exp(-k / 4.0) * cos(k * 0.7)
			escalar(alvo, Vector3(1.0 + 0.14 * sq0, 1.0 - 0.18 * sq0, 1.0 + 0.14 * sq0))
		luz(pc_ + Vector3(0, 0.7, 0), SAGRADO_LUZ, 1.3 * exp(-k / 6.0), 3.0)
		return
	if nv == 1:
		# médio (esmagamento, 3º golpe): anel, marca de choque, poeira e faíscas; sem rachas, detritos ou distorção
		marca(e, "choque", pc_, 1.8, 0, {"prog": eo(k / 12.0), "idade": cl(k / 15.0), "cor": Color(0.5, 0.46, 0.42), "setor": -1.0})
		_poeira(pc_, k - 1, 9, 1.3, 0.4, 56.0, 71)
		_faiscas(pc_ + Vector3(0, 0.1, 0), Vector3.UP, k, 8, 4.0, FAGULHA, 0.035, 91, 2.4, 12.0)
		if alvo:
			if k < 2:
				clarear(alvo, 1.0, SAGRADO)
			var sq1 := exp(-k / 5.0) * cos(k * 0.55)
			escalar(alvo, Vector3(1.0 + 0.26 * sq1, 1.0 - 0.32 * sq1, 1.0 + 0.26 * sq1))
		luz(pc_ + Vector3(0, 0.7, 0), SAGRADO_LUZ, 2.6 if k < 2 else 2.0 * exp(-k / 8.0), 4.0)
		return
	marca(e, "rachas", pc_, 1.5, 1, {"prog": eo(k / 4.0), "calor": cl(1.0 - k / 30.0), "some": cl((k - 70) / 60.0), "cor": ROCHA, "cor2": SAGRADO})
	marca(e, "choque", pc_, 2.6, 0, {"prog": eo(k / 12.0), "idade": cl(k / 15.0), "cor": Color(0.5, 0.46, 0.42), "setor": -1.0})
	_poeira(pc_, k - 1, 14, 1.9, 0.5, 72.0, 71)
	# coluna de poeira que sobe no meio
	for i in 4:
		var tt := float(k - 3) / 22.0
		if tt < 0.0 or tt >= 1.0:
			continue
		var pp := pc_ + Vector3((hh(i, 371) - 0.5) * 0.4, 0.15 + 0.6 * (1.0 - exp(-tt * 3.5)) * (0.5 + 0.5 * hh(i, 372)), (hh(i, 373) - 0.5) * 0.4)
		pt(SOLIDO, SOPRO, pp, (0.25 + 0.27 * eo(tt)), tt, hh(i, 374) + 7.0, 0.0, POEIRA, 1.0)
	_detritos(pc_, k, 16, 3.4, 81)
	_faiscas(pc_ + Vector3(0, 0.1, 0), Vector3.UP, k, 10, 4.5, FAGULHA, 0.04, 91, 2.6, 14.0)
	# luz sagrada que escapa do golpe: motes dourados sobem devagar
	for i in 12:
		var b := 2.0 + hh(i, 381) * 12.0
		var t := (float(k) - b) / 60.0
		if t < 0.0 or t > 1.4:
			continue
		var ang := hh(i, 382) * TAU
		var pp := pc_ + Vector3(cos(ang) * (0.3 + 0.5 * hh(i, 383)), 0.15 + 0.9 * t, sin(ang) * (0.3 + 0.5 * hh(i, 383)))
		pt(ADD, MOTE, pp, 0.08 * (1.0 - t / 1.4), t / 1.4, hh(i, 384), 0.0, SAGRADO, 1.3)
		pt(SOLIDO, BRILHO, pp, 0.07 * (1.0 - t / 1.4), t / 1.4, hh(i, 385), 0.0, SAGRADO, 1.2)
	distorcer(e, "dist", pc_ + Vector3(0, 0.5, 0), 6.0, 0, cl(k / 18.0), 0.035)
	if alvo:
		if k < 2:
			clarear(alvo, 1.0, SAGRADO)
		# achatamento do alvo: esmaga e volta com mola
		var sq := exp(-k / 5.0) * cos(k * 0.55)
		escalar(alvo, Vector3(1.0 + 0.35 * sq, 1.0 - 0.42 * sq, 1.0 + 0.35 * sq))
	luz(pc_ + Vector3(0, 0.7, 0), SAGRADO_LUZ, 4.0 if k < 2 else 3.0 * exp(-k / 10.0), 5.0)

# ------------------------------------------------------------------ (c6) BÊNÇÃO, a luz sagrada / cura do Clérigo
# {p: símbolo erguido (Vector3), base: centro no chão, aliados: [Node3D], R: raio do círculo consagrado}
func _fx_bencao(e: Dictionary, k: int) -> void:
	var p: Vector3 = e["p"]
	var base: Vector3 = e["base"]
	var R: float = e["R"]
	var pre := int(e["pre"])
	var al: Array = e.get("aliados", [])
	var T := f_atual / 60.0
	if k < 0:
		# os motes dourados sobem em espiral e entram no símbolo; anéis sobem do chão até ele
		var s := cl(float(k + pre) / pre)
		for i in 22:
			var ph := fposmod(s * 1.2 + hh(i, 401), 1.0)
			var ang := hh(i, 402) * TAU + ph * 4.0
			var r := (1.0 - ph) * (0.6 + 0.9 * hh(i, 403))
			var pp := base.lerp(p, ph) + Vector3(cos(ang) * r, 0, sin(ang) * r)
			pt(ADD, MOTE, pp, 0.07 * (0.5 + ph), ph, hh(i, 404), 0.0, SAGRADO, 1.3)
			if i % 3 == 0:
				pt(SOLIDO, BRILHO, pp, 0.06, 0.0, hh(i, 405), 0.0, SAGRADO, 1.2)
		for j in 2:
			var ph := fposmod(s * 2.0 + j * 0.5, 1.0)
			pe(SOLIDO, ANEL_PLANO, base.lerp(p, ph) + Vector3(0, 0.05, 0), Vector3.UP * (0.6 * (1.0 - ph) + 0.15), 0.0, 0.3 + 0.6 * ph, 406.0 + j, SAGRADO, 1.1)
		pt(SOLIDO, SOL, p, 0.15 + 0.35 * ei(s), 0.0, 0.0, T * 0.5, SAGRADO, 1.3)
		pt(ADD, HALO, p, 0.3 + 0.6 * s, 0.0, 0.0, 0.0, SAGRADO, 0.6 * s)
		luz(p, SAGRADO_LUZ, 0.8 + 2.2 * ei(s), 3.5)
		circulo(e, "consagra", base, R, "sagrado", SAGRADO, Color(1.0, 0.55, 0.18), float(k + 14), -1.0, {"dur_in": 14.0, "luz": 0.9, "faiscas": 20, "giro": Vector3(0.05, -0.04, 0.1), "fundo": 0.09})
		return
	var env := 1.0 if k < 4 else exp(-float(k - 4) / 22.0)
	# o estouro: sol de 12 raios, anel, halo
	if k < 6:
		pt(SOLIDO, SOL, p, [1.5, 1.3, 1.1, 0.95, 0.85, 0.75][k], k / 8.0, 0.3, T * 0.5, SAGRADO, 1.4)
	elif k < 50:
		pt(SOLIDO, SOL, p, (0.55 + 0.05 * sin(T * 6.0)) * (1.0 - cl((k - 30) / 20.0)), cl(0.4 + k / 80.0), 0.3, T * 0.5, SAGRADO, 1.3 * (0.5 + 0.5 * env))
	pt(ADD, HALO, p, 1.2 * (0.6 + 0.4 * env), 0.0, 0.0, 0.0, SAGRADO, 0.7 * env)
	if k < 10:
		pt(ADD, ANEL, p, 0.4 + 1.8 * eo(k / 10.0), k / 10.0, 411.0, 0.0, SAGRADO, 1.3)
	# r2b (fim): FEIXES finos de luz sagrada no lugar dos pilares-cilindro grossos (e do FogVolume). Cinco feixes
	# estreitos (núcleo de 1-2 px + halo estreito) DESCEM do escuro em 5 quadros, escalonados de 2 em 2, tocam o chão
	# com um brilho curto e faíscas, ficam um pouco e saem afinando e se desfazendo por erosão (fx_pilar.gdshader)
	for j in 5:
		var ang := (j + 0.35 * hh(j, 412)) / 5.0 * TAU + 0.6
		var r := R * (0.5 + 0.4 * hh(j, 413))
		var chao := base + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var k0 := j * 2
		var desc := cl(float(k - k0) / 5.0)
		var sai := cl(float(k - (12 + 3 * j)) / 18.0)
		var pil: MeshInstance3D = no(e, "feixe%d" % j, func():
			var m := MeshInstance3D.new()
			var qm := QuadMesh.new(); qm.size = Vector2(1.0, 1.0)
			m.mesh = qm
			var mat := ShaderMaterial.new(); mat.shader = load("res://fx/fx_pilar.gdshader"); mat.render_priority = 4
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.extra_cull_margin = 50.0
			return m)
		pil.global_position = chao + Vector3(0, -0.02, 0)
		pil.visible = k >= k0 and sai < 1.0
		var pm: ShaderMaterial = pil.material_override
		pm.set_shader_parameter("forca", 0.9 + 0.25 * hh(j, 414))
		pm.set_shader_parameter("descida", desc * desc)
		pm.set_shader_parameter("saida_t", sai)
		pm.set_shader_parameter("tempo", T)
		pm.set_shader_parameter("semente", hh(j, 415) * 7.0)
		pm.set_shader_parameter("largura", 0.36 + 0.12 * hh(j, 416))
		pm.set_shader_parameter("altura", 4.2 + 0.8 * hh(j, 417))
		pm.set_shader_parameter("cor", SAGRADO)
		# o toque no chão: brilho curto, 5 faíscas que sobem e um sopro de luz
		var kt := k - (k0 + 5)
		if kt >= 0 and kt < 8:
			var u := kt / 8.0
			pt(ADD, HALO, chao + Vector3(0, 0.08, 0), 0.32 * (1.0 - u * 0.5), 0.0, 0.0, 0.0, SAGRADO, 0.9 * (1.0 - u) * (1.0 - u))
			for i in 5:
				var t := (kt + 1) / 14.0
				var aa := hh(i + j * 5, 418) * TAU
				var pp := chao + Vector3(cos(aa) * 0.12 * (0.4 + t), 0.05 + 0.9 * t * (0.6 + 0.6 * hh(i + j * 5, 419)), sin(aa) * 0.12 * (0.4 + t))
				pt(SOLIDO, BRILHO, pp, 0.045 * (1.0 - u), u, hh(i + j * 5, 420), 0.0, Color(1.0, 0.92, 0.66), 1.3)
		if kt >= 0 and sai < 1.0:
			luz(chao + Vector3(0, 0.5, 0), SAGRADO_LUZ, (1.4 if kt < 3 else 0.7) * (1.0 - sai), 2.2)
	# r2b: o CHÃO CONSAGRADO é um círculo sagrado desenhado (atlas SDF): começa a se desenhar 14 quadros antes do
	# estouro, acende no pico, respira e apaga por erosão a partir do quadro 34
	circulo(e, "consagra", base, R, "sagrado", SAGRADO, Color(1.0, 0.55, 0.18), float(k + 14), float(k - 34), {"dur_in": 14.0, "dur_out": 24.0, "luz": 0.9, "faiscas": 20, "giro": Vector3(0.05, -0.04, 0.1), "forca": 1.0 + 0.7 * exp(-k / 6.0), "fundo": 0.09})
	# cura nos aliados: anel que sobe pelo corpo, losangos de luz subindo, clarão dourado suave
	for i in al.size():
		var a: Node3D = al[i]
		var ka := k - 4 - i * 3
		if ka < 0:
			continue
		var ap := a.global_position
		if ka < 34:
			var u := eo(ka / 34.0)
			pe(SOLIDO, ANEL_PLANO, ap + Vector3(0, 0.05 + 1.1 * u, 0), Vector3.UP * (0.42 - 0.15 * u), 0.0, u * 0.9, 420.0 + i, SAGRADO, 1.2)
		if ka < 8:
			clarear(a, 0.45 * (1.0 - ka / 8.0), SAGRADO)
		for j in 10:
			var b := hh(j + i * 10, 421) * 50.0
			var t := (float(ka) - b) / 60.0
			if t < 0.0 or t > 1.1:
				continue
			var ang := hh(j + i * 10, 422) * TAU + t * 2.0
			var pp := ap + Vector3(cos(ang) * 0.3, 0.2 + 1.1 * t, sin(ang) * 0.3)
			pt(SOLIDO, BRILHO, pp, 0.1 * (1.0 - t / 1.1), t / 1.1, hh(j + i, 423), 0.0, Color(1.0, 0.9, 0.55), 1.3)
			pt(ADD, MOTE, pp, 0.08 * (1.0 - t / 1.1), 0.0, hh(j + i, 424), 0.0, SAGRADO, 1.2)
		luz(ap + Vector3(0, 0.6, 0), SAGRADO_LUZ, 1.6 * exp(-ka / 20.0), 2.4)
	# motes que continuam subindo do círculo
	for i in 18:
		var ph := fposmod(T * 0.35 + hh(i, 431), 1.0)
		var ang := hh(i, 432) * TAU
		var r := sqrt(hh(i, 433)) * R * eo(k / 14.0)
		var pp := base + Vector3(cos(ang) * r, 0.05 + ph * 1.6, sin(ang) * r)
		pt(ADD, MOTE, pp, 0.06 * (1.0 - ph) * (1.0 - cl((k - 40) / 30.0)), ph, hh(i, 434), 0.0, SAGRADO, 1.2)
	luz(p, SAGRADO_LUZ, 4.5 if k < 3 else 1.2 + 2.8 * env, 4.5)
	luz(base + Vector3(0, 0.3, 0), SAGRADO_LUZ, 1.8 * env * (1.0 - cl((k - 30) / 30.0)), R * 1.6)



# ================================================================== v4 HABILIDADES REDESENHADAS (combate.gd)
# Aparar (Pancada de Escudo), Salto do Juízo (Esmagamento), Santuário (Bênção) e Flecha-Arpão (Tiro Carregado).
# Sem entrada no PADRAO: a cena passa pre/dur no disparar. Cada uma tem SILHUETA e COR próprias:
#   aparar = lampejo de aço FRIO em cruz + faíscas azuis (Pancada inteira em aço azulado);
#   juízo  = mira dourada de pouso, arco do salto, CRATERA com rachas e PEDRAS QUE LEVITAM e caem (nada de estrela);
#   santuário = disco branco-quente com folhas verdes e MURETA de luz baixa com 8 pilares (dentro/fora claros);
#   arpão = arpão 3D grosso de ponta larga com CORDA, túnel de vento, crava na parede.
const ACO_FRIO := Color(0.55, 0.72, 0.95)
const ACO_CLARO := Color(0.82, 0.92, 1.0)
const SANT_COR := Color(1.0, 0.95, 0.82)
const SANT_VIDA := Color(0.6, 1.0, 0.62)
const CORDA_COR := Color(0.66, 0.52, 0.32)
static var _malha_arpao: ArrayMesh
static var _mat_arpao: StandardMaterial3D

# grade no chão (a mesma de marca) com um shader próprio
func _chao_sh(e: Dictionary, nome: String, centro: Vector3, R: float, shader: String, prio := 1) -> MeshInstance3D:
	var mi: MeshInstance3D = no(e, nome, func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N := 14
		for j in N:
			for i in N:
				var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
				for v in q:
					var u := float(v[0]) / N; var w := float(v[1]) / N
					var x := centro.x + (u * 2.0 - 1.0) * R; var z := centro.z + (w * 2.0 - 1.0) * R
					st.set_uv(Vector2(u, w))
					st.add_vertex(Vector3(x, h(x, z) + 0.03, z) - centro)
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.position = centro
		var mat := ShaderMaterial.new(); mat.shader = load(shader)
		mat.render_priority = prio
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 100.0
		return m)
	return mi

# ------------------------------------------------------------------ APARAR: o golpe bate no escudo na hora certa
# {p: ponto no escudo, dir: para o atacante, no: Cavaleiro, alvo: atacante}. Lampejo de aço em CRUZ (dois fios longos
# que encolhem), estrela fria, 2 anéis no plano do escudo, faíscas azuis (e 3 laranja do metal quente), luz fria.
func _fx_aparar(e: Dictionary, k: int) -> void:
	if k < 0:
		return
	var p: Vector3 = e["p"]
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized() if D.length() > 0.01 else Vector3.FORWARD
	var lado := Vector3.UP.cross(D).normalized()
	var alvo: Node3D = e.get("alvo")
	var no_: Node3D = e.get("no")
	if k < 9:
		var u := k / 9.0
		var L := 1.3 * (1.0 - u * u) + 0.05
		# o "ting": cruz de luz fria (horizontal larga, vertical menor), núcleo branco
		fita(ADD, D_RAIO2, [p - lado * L, p + lado * L], [0.06 * (1.0 - u), 0.06 * (1.0 - u)], ACO_CLARO, 1.5 * (1.0 - u))
		fita(ADD, D_RAIO2, [p - Vector3.UP * L * 0.7, p + Vector3.UP * L * 0.7], [0.06 * (1.0 - u), 0.06 * (1.0 - u)], ACO_CLARO, 1.5 * (1.0 - u))
		fita(ADD, D_RAIO_HALO, [p - lado * L * 0.8, p + lado * L * 0.8], [0.45 * (1.0 - u), 0.45 * (1.0 - u)], ACO_FRIO, 1.4 * (1.0 - u))
		fita(ADD, D_RAIO_HALO, [p - Vector3.UP * L * 0.5, p + Vector3.UP * L * 0.5], [0.35 * (1.0 - u), 0.35 * (1.0 - u)], ACO_FRIO, 1.2 * (1.0 - u))
	if k < 3:
		pt(SOLIDO, ESTRELA, p, [0.95, 0.7, 0.4][k], k / 3.0, 501.0, 0.0, ACO_FRIO.lerp(ACO_CLARO, 0.4), 1.4)
		pt(ADD, HALO, p, 1.6, 0.0, 0.0, 0.0, ACO_FRIO, 1.0 * (1.0 - k / 3.0))
	# o escudo deflete: meia-lua de aço que abre para o atacante (silhueta própria, não a meia-lua de choque)
	if k < 12:
		var u4 := eo(k / 12.0)
		pt(SOLIDO, CRESCENTE, p + D * (0.1 + 0.35 * u4) + Vector3.UP * 0.1, 0.7 + 0.5 * u4, k / 12.0, 504.0, rot_tela(D), ACO_FRIO, 1.2)
	if k < 10:
		pe(SOLIDO, ANEL_PLANO, p + D * 0.05, D * (0.15 + 0.75 * eo(k / 10.0)), 0.0, k / 10.0, 502.0, ACO_CLARO, 1.4)
	if k < 18:
		pe(SOLIDO, ANEL_PLANO, p + D * (0.05 + 0.3 * eo(k / 18.0)), D * (0.1 + 1.1 * eo(k / 18.0)), 0.0, k / 18.0, 503.0, ACO_FRIO, 1.0)
	# faíscas: leque frio para o atacante e para cima, poucas laranja (metal quente)
	_faiscas(p, (D + Vector3.UP * 0.5).normalized(), k, 14, 6.5, ACO_CLARO, 0.03, 511, 1.5, 12.0)
	_faiscas(p, (D + Vector3.UP * 0.2).normalized(), k, 4, 4.0, FAGULHA, 0.026, 517, 1.0, 9.0)
	if k < 2 and alvo and is_instance_valid(alvo):
		clarear(alvo, 1.0, ACO_CLARO)
	if k < 5 and no_ and is_instance_valid(no_):
		clarear(no_, 0.5 * (1.0 - k / 5.0), ACO_FRIO)
	distorcer(e, "dist", p, 2.0, 0, cl(k / 10.0), 0.03)
	luz(p, ACO_FRIO, 3.2 * pow(1.0 - cl(k / 12.0), 2.0), 3.0)

# ------------------------------------------------------------------ SALTO DO JUÍZO
# {no: Clérigo, p0/p1: chão da partida e do pouso, dir, R (dano), R_puxa, pre (= contato), q_ar (quadros no ar),
#  g: ponto do impacto (a cena põe no pouso), alvos: [inimigos puxados]}. k = 0 é o pouso.
func _fx_juizo(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	var p0: Vector3 = e["p0"]; var p1: Vector3 = e["p1"]
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var R: float = e["R"]
	var q_ar := int(e.get("q_ar", 24))
	var T := f_atual / 60.0
	if k < 0:
		if k < -q_ar:
			# agacha: poeira presa nos pés e motes dourados entrando na cabeça da maça
			var s0 := cl(float(k + int(e["pre"])) / float(int(e["pre"]) - q_ar))
			if b and is_instance_valid(b):
				var mc: Vector3 = b.osso_global("maca_cabeca").origin
				for i in 8:
					var ph := fposmod(s0 * 1.4 + hh(i, 601), 1.0)
					var ang := hh(i, 602) * TAU
					var pp := mc + Vector3(cos(ang), 0.4 * sin(ang * 2.0), sin(ang)) * 0.55 * (1.0 - ph)
					pt(ADD, MOTE, pp, 0.06 * (0.4 + ph), ph, hh(i, 603), 0.0, SAGRADO, 1.2 * s0)
				pt(ADD, HALO, mc, 0.45 * s0, 0.0, 0.0, 0.0, SAGRADO, 0.5 * s0)
			return
		# NO AR: a mira dourada fecha no ponto de pouso; arco do salto atrás do Clérigo; sombra que encolhe
		var u := cl(float(k + q_ar) / float(q_ar))
		var mk := _chao_sh(e, "pouso", p1, R * 0.9, "res://fx/fx_juizo.gdshader", 2)
		var mm: ShaderMaterial = mk.material_override
		mm.set_shader_parameter("modo", 0)
		mm.set_shader_parameter("prog", u)
		mm.set_shader_parameter("tempo", T)
		mm.set_shader_parameter("semente", float(e["id"]) * 0.37)
		mm.set_shader_parameter("R", R)
		mm.set_shader_parameter("cor", SAGRADO)
		luz(p1 + Vector3(0, 0.3, 0), SAGRADO_LUZ, 0.6 + 1.2 * u, R * 1.4)
		if b and is_instance_valid(b):
			var alt := 4.0 * float(e.get("alt", 0.9)) * u * (1.0 - u)
			# arco: fita dourada do ponto de partida até o corpo (no ar), afinando para trás
			var pts := []; var L := []
			for j in 10:
				var t := u * (1.0 - j / 9.0) * 0.999
				var hp := p0.lerp(p1, t)
				hp.y = h(hp.x, hp.z) + 0.7 + 4.0 * float(e.get("alt", 0.9)) * t * (1.0 - t)
				pts.append(hp)
				L.append(0.3 * (1.0 - j / 9.0) + 0.02)
			fita(ADD, D_RASTRO, pts, L, LATAO.lerp(SAGRADO, 0.6), 1.3, 0.0, 0.2)
			var L2 := []
			for w in L:
				L2.append(float(w) * 0.35)
			fita(SOLIDO, D_RASTRO, pts, L2, SAGRADO.lerp(Color.WHITE, 0.3), 1.2, 0.0, 0.25)
			var mc2: Vector3 = b.osso_global("maca_cabeca").origin
			pt(ADD, HALO, mc2, 0.5, 0.0, 0.0, 0.0, SAGRADO, 0.6)
		return
	# POUSO
	var g: Vector3 = e.get("g", p1 + D * 0.45)
	if k == 0 and not e.has("g"):
		e["g"] = g
	var cr := _chao_sh(e, "cratera", g, R * 1.05, "res://fx/fx_juizo.gdshader", 1)
	var cm: ShaderMaterial = cr.material_override
	cm.set_shader_parameter("modo", 1)
	cm.set_shader_parameter("prog", eo(k / 5.0))
	cm.set_shader_parameter("calor", cl(1.0 - k / 40.0))
	cm.set_shader_parameter("some", cl((k - 100) / 50.0))
	cm.set_shader_parameter("semente", float(e["id"]) * 0.53)
	cm.set_shader_parameter("R", R)
	cm.set_shader_parameter("cor", SAGRADO)
	cm.set_shader_parameter("cor2", ROCHA * 1.25)
	# clarão curto (sem estrela): halo dourado no chão e um único anel saturado
	if k < 5:
		pt(ADD, HALO, g + Vector3(0, 0.25, 0), 2.2 * (1.0 - k / 6.0), 0.0, 0.0, 0.0, SAGRADO, 1.0 - k / 5.0)
	if k < 16:
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.06, 0), 2.0 * R * (0.25 + 0.9 * eo(k / 16.0)), k / 16.0, 611.0, 0.0, Color(1.0, 0.7, 0.25), 1.6)
	# poeira em anel rolando para fora, rasteira
	_poeira(g, k - 1, 8, R * 1.2, 0.6, 70.0, 621)
	# PEDRAS QUE LEVITAM: sobem da cratera, pairam com aura dourada girando devagar e caem quicando
	for i in 9:
		var ang := (i + 0.4 * hh(i, 631)) / 9.0 * TAU
		var r0 := 0.45 + 0.9 * hh(i, 632)
		var base := g + Vector3(cos(ang) * r0, 0.0, sin(ang) * r0)
		base.y = h(base.x, base.z) + 0.04
		var topo := 0.6 + 0.6 * hh(i, 633)
		var tam := 0.2 + 0.14 * hh(i, 634)
		var k_up := 10.0 + 4.0 * hh(i, 635)
		var k_cai := 30.0 + 10.0 * hh(i, 636)
		var pp: Vector3
		var rot := hh(i, 637) * 6.0
		var aura := 0.0
		if k < k_up:
			pp = base + Vector3(0, topo * eo(k / k_up), 0)
			rot += k * 0.12
		elif k < k_cai:
			var kk := k - k_up
			pp = base + Vector3(0, topo + 0.05 * sin(kk * 0.25 + i), 0)
			rot += k_up * 0.12 + kk * 0.04
			aura = 1.0
		else:
			var t := (k - k_cai) / 60.0
			var out := Vector3(cos(ang), 0, sin(ang)) * (0.4 + 0.5 * hh(i, 638))
			pp = _voo(base + Vector3(0, topo, 0), out + Vector3(0, -0.5, 0), t, 14.0, 0.3)
			rot += k_up * 0.12 + (k_cai - k_up) * 0.04 + t * 8.0 * (1.0 - cl(t * 1.5))
			if k > k_cai + 60:
				continue
		pt(SOLIDO, LASCA, pp, tam, cl((k - k_cai - 30) / 30.0), hh(i, 639) + 5.0, rot, ROCHA * (0.55 + 0.2 * hh(i, 640)), 1.0)
		if k >= 3 and k < k_cai + 4:
			# a terra obedece: aro dourado girando embaixo da pedra e um fio de luz até o chão
			var ka := cl((k - 3) / 6.0) * (1.0 - cl((k - k_cai) / 4.0))
			pe(ADD, ANEL_PLANO, pp - Vector3(0, tam * 0.45, 0), Vector3.UP * tam * (1.0 + 0.15 * sin(T * 6.0 + i)), 0.0, 0.3, 642.0 + i, Color(1.0, 0.62, 0.18), 1.6 * ka)
			pt(ADD, HALO, pp, tam * 2.0, 0.0, 0.0, 0.0, SAGRADO, 0.35 * ka)
			fita(ADD, D_RAIO2, [base, pp - Vector3(0, tam * 0.5, 0)], [0.035 * ka, 0.012 * ka], SAGRADO, 0.9 * ka)
			pt(ADD, MOTE, pp + Vector3(cos(T * 3.0 + i) * tam * 1.3, -tam * 0.4, sin(T * 3.0 + i) * tam * 1.3), 0.07, 0.0, hh(i, 641), 0.0, SAGRADO, 1.3 * ka)
	# o PUXÃO: riscos rasteiros correndo dos puxados PARA o centro (a Pancada empurra; o Salto junta)
	if k < 18:
		var al: Array = e.get("alvos", [])
		for i in al.size():
			var c: Node3D = al[i]
			if not is_instance_valid(c):
				continue
			var dv: Vector3 = g - c.global_position; dv.y = 0.0
			if dv.length() < 0.1:
				continue
			var dn := dv.normalized()
			for j in 3:
				var kj := k - j * 2
				if kj < 0 or kj > 12:
					continue
				var lado := Vector3.UP.cross(dn) * (j - 1) * 0.18
				var pr := c.global_position + lado + dn * (0.2 + 0.5 * eo(kj / 12.0))
				pr.y = h(pr.x, pr.z) + 0.12
				pe(SOLIDO, RISCO, pr, dn * 0.32 * (1.0 - kj / 12.0), 0.045, kj / 12.0, hh(i * 3 + j, 651), SAGRADO.lerp(Color.WHITE, 0.3), 1.3)
			var pf := c.global_position - dn * 0.25; pf.y = h(pf.x, pf.z) + 0.1
			if k < 14:
				pt(SOLIDO, SOPRO, pf, 0.22 + 0.1 * eo(k / 14.0), k / 14.0, hh(i, 652) + 9.0, 0.0, POEIRA, 1.0)
	if b and is_instance_valid(b) and k < 3:
		clarear(b, 0.6, SAGRADO)
	distorcer(e, "dist", g + Vector3(0, 0.4, 0), 5.0, 0, cl(k / 16.0), 0.035)
	luz(g + Vector3(0, 0.6, 0), SAGRADO_LUZ, 4.2 if k < 2 else 3.0 * exp(-k / 10.0), 5.0)

# ------------------------------------------------------------------ SANTUÁRIO
# {base: centro no chão, no: Clérigo, R, pre (= contato), dura (quadros no chão), dentro: [heróis dentro agora],
#  curas: [[k, herói]]}. Antecipação: o símbolo junta luz verde e branca; no pico, uma onda verde corre do centro
#  até a borda e a MURETA de luz sobe do chão; enquanto dura, folhas giram, feixes finos SOBEM de dentro e o aro
#  pulsa a cada regeneração; quem está dentro ganha um anel verde nos pés.
func _fx_santuario(e: Dictionary, k: int) -> void:
	var base: Vector3 = e["base"]
	var R: float = e["R"]
	var dura := int(e.get("dura", 300))
	var T := f_atual / 60.0
	var b: Node3D = e.get("no")
	if k < 0:
		var s0 := cl(float(k + int(e["pre"])) / float(int(e["pre"])))
		if b and is_instance_valid(b):
			var mao: Vector3 = b.global_position + Vector3(0, 0.9 - 0.4 * s0, 0) + b.global_transform.basis.z * 0.25
			for i in 10:
				var ph := fposmod(s0 * 1.3 + hh(i, 701), 1.0)
				var ang := hh(i, 702) * TAU + ph * 3.0
				var pp := mao + Vector3(cos(ang), 0.2 * sin(ang * 3.0), sin(ang)) * 0.9 * (1.0 - ph)
				pt(ADD, MOTE, pp, 0.07 * (0.4 + ph), ph, hh(i, 703), 0.0, SANT_VIDA if i % 2 == 0 else SANT_COR, 1.2 * s0)
			pt(ADD, HALO, mao, 0.6 * s0, 0.0, 0.0, 0.0, SANT_COR, 0.6 * s0)
			luz(mao, SANT_COR, 0.6 + 1.4 * s0, 2.5)
		return
	var nasce := eo(k / 14.0)
	var sai := cl(float(k - dura) / 30.0)
	if sai >= 1.0:
		return
	var pulso := 0.0
	var curas: Array = e.get("curas", [])
	if k < 20:
		pulso = 1.0 - k / 20.0
	elif k % 30 < 10:
		pulso = 0.6 * (1.0 - (k % 30) / 10.0)
	# CHÃO: disco claro com folhas e o aro
	var ch := _chao_sh(e, "chao", base, R, "res://fx/fx_santuario.gdshader", 1)
	var cm: ShaderMaterial = ch.material_override
	cm.set_shader_parameter("modo", 0)
	cm.set_shader_parameter("prog", nasce)
	cm.set_shader_parameter("some", sai)
	cm.set_shader_parameter("pulso", pulso)
	cm.set_shader_parameter("tempo", T)
	cm.set_shader_parameter("semente", float(e["id"]) * 0.41)
	cm.set_shader_parameter("R", R)
	cm.set_shader_parameter("forca", 1.0 if pc else 0.9)
	cm.set_shader_parameter("cor", SANT_COR)
	cm.set_shader_parameter("cor2", SANT_VIDA)
	# MURETA de luz com 8 pilares baixos (cilindro aberto que segue o relevo)
	var mu: MeshInstance3D = no(e, "mureta", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N := 48
		const ALT := 1.0
		for i in N:
			var a0 := TAU * i / N; var a1 := TAU * (i + 1) / N
			var x0 := base.x + cos(a0) * R; var z0 := base.z + sin(a0) * R
			var x1 := base.x + cos(a1) * R; var z1 := base.z + sin(a1) * R
			var y0 := h(x0, z0) + 0.02; var y1 := h(x1, z1) + 0.02
			var v00 := Vector3(x0, y0, z0) - base; var v10 := Vector3(x1, y1, z1) - base
			var v01 := v00 + Vector3(0, ALT, 0); var v11 := v10 + Vector3(0, ALT, 0)
			var u0 := float(i) / N; var u1 := float(i + 1) / N
			for vv in [[v00, u0, 0.0], [v10, u1, 0.0], [v11, u1, 1.0], [v00, u0, 0.0], [v11, u1, 1.0], [v01, u0, 1.0]]:
				st.set_uv(Vector2(vv[1], vv[2]))
				st.add_vertex(vv[0])
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.position = base
		var mat := ShaderMaterial.new(); mat.shader = load("res://fx/fx_santuario.gdshader")
		mat.render_priority = 4
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 100.0
		return m)
	var mmat: ShaderMaterial = mu.material_override
	mmat.set_shader_parameter("modo", 1)
	mmat.set_shader_parameter("prog", eo(k / 10.0) * (1.0 - sai))
	mmat.set_shader_parameter("some", sai)
	mmat.set_shader_parameter("pulso", pulso)
	mmat.set_shader_parameter("tempo", T)
	mmat.set_shader_parameter("semente", float(e["id"]) * 0.23)
	mmat.set_shader_parameter("alt_mureta", 0.3)
	mmat.set_shader_parameter("forca", 1.0 if pc else 0.85)
	mmat.set_shader_parameter("cor", SANT_COR)
	mmat.set_shader_parameter("cor2", SANT_VIDA)
	# o pico: onda verde que corre do centro até a borda e uma coroa de feixes subindo dos pilares
	if k < 14:
		pt(ADD, ANEL_CHAO, base + Vector3(0, 0.05, 0), 2.0 * R * (0.1 + 0.9 * eo(k / 14.0)), k / 14.0, 711.0, 0.0, SANT_VIDA, 1.5)
		pt(ADD, HALO, base + Vector3(0, 0.3, 0), 1.6 * (1.0 - k / 14.0), 0.0, 0.0, 0.0, SANT_COR, 0.8 * (1.0 - k / 14.0))
	# feixes finos que SOBEM de dentro (riscos verticais), e motes brancos e verdes
	var viva := nasce * (1.0 - sai)
	for i in 14:
		var per := 50.0 + 30.0 * hh(i, 721)
		var ph := fposmod((k + hh(i, 722) * per) / per, 1.0)
		var ciclo := int(floor((k + hh(i, 722) * per) / per))
		var ang := hh(i, 723 + ciclo) * TAU
		var r := sqrt(hh(i, 724 + ciclo)) * R * 0.92
		var pp := base + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		pp.y = h(pp.x, pp.z) + 0.1 + 1.4 * ph
		pe(ADD, RISCO, pp, Vector3.UP * (0.18 + 0.1 * hh(i, 725)) * (1.0 - ph * 0.5), 0.02, ph, hh(i, 726), SANT_COR if i % 3 else SANT_VIDA, 1.1 * viva * (1.0 - ph))
		if i % 2 == 0:
			pt(ADD, MOTE, pp + Vector3(0, 0.1, 0), 0.06 * (1.0 - ph), ph, hh(i, 727), 0.0, SANT_VIDA, 1.1 * viva)
	# quem está DENTRO: anel verde nos pés e um brilho a cada regeneração
	var dentro: Array = e.get("dentro", [])
	for a in dentro:
		if not is_instance_valid(a):
			continue
		var ap: Vector3 = a.global_position; ap.y = h(ap.x, ap.z) + 0.05
		pt(ADD, ANEL_CHAO, ap, 1.0 + 0.1 * sin(T * 4.0), 0.35, 731.0, 0.0, SANT_VIDA, 0.9 * viva)
		if k % 30 < 8 and k >= 20:
			var u2 := (k % 30) / 8.0
			pe(SOLIDO, ANEL_PLANO, ap + Vector3(0, 0.1 + 0.9 * u2, 0), Vector3.UP * (0.36 - 0.12 * u2), 0.0, u2, 732.0, SANT_VIDA, 1.0)
	# cura na hora: anel que sobe pelo corpo e losangos verdes
	for cu in curas:
		var a2: Node3D = cu[1]
		var ka := k - int(cu[0])
		if ka < 0 or ka > 40 or not is_instance_valid(a2):
			continue
		var ap2 := a2.global_position
		var u3 := eo(ka / 30.0)
		if ka < 30:
			pe(SOLIDO, ANEL_PLANO, ap2 + Vector3(0, 0.05 + 1.1 * u3, 0), Vector3.UP * (0.45 - 0.15 * u3), 0.0, u3 * 0.9, 741.0, SANT_VIDA, 1.2)
		if ka < 8:
			clarear(a2, 0.4 * (1.0 - ka / 8.0), SANT_VIDA)
		for j in 6:
			var t := (ka - hh(j, 742) * 20.0) / 30.0
			if t < 0.0 or t > 1.0:
				continue
			var an := hh(j, 743) * TAU + t * 2.0
			pt(SOLIDO, BRILHO, ap2 + Vector3(cos(an) * 0.3, 0.2 + 1.0 * t, sin(an) * 0.3), 0.1 * (1.0 - t), t, hh(j, 744), 0.0, SANT_VIDA, 1.3)
	luz(base + Vector3(0, 0.4, 0), SANT_COR, (2.4 if k < 6 else 1.0 + 0.5 * pulso) * viva, R * 1.5)

# ------------------------------------------------------------------ FLECHA-ARPÃO
# {no: Arqueira, dir, de: arco na soltura, L: até a parede/fim (m), parede: bool, voo: quadros, vel (m/q),
#  furos: [[k, ponto, inimigo]], pregados: [[k, inimigo, chão da parede, duração]], batidas: [[k, ponto]], solto}.
# k = 0 é a SOLTURA. Puxada: vento juntando na ponta e o arpão no arco. Voo: arpão grosso + CORDA até o arco +
# túnel de vento (anéis e espirais). Crava: treme, pó e lascas da parede; fica ARPAO_FICA e cai.
static func malha_arpao() -> ArrayMesh:
	if _malha_arpao != null:
		return _malha_arpao
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# ao longo de -Z (ponta em -Z, para look_at), tons chapados por face (luz fria de cima), sem iluminação
	var madeira := Color(0.36, 0.24, 0.14); var ferro := Color(0.3, 0.34, 0.4)
	var lamina := Color(0.62, 0.72, 0.84); var gume := Color(0.9, 0.96, 1.0); var corda := Color(0.72, 0.58, 0.36)
	var tubo := func(z0: float, z1: float, r0: float, r1: float, cor: Color, n := 6) -> void:
		for i in n:
			var a0 := TAU * i / n; var a1 := TAU * (i + 1) / n
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, z0); var p01 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var p10 := Vector3(cos(a0) * r1, sin(a0) * r1, z1); var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
			var lit := 0.6 + 0.55 * maxf(sin((a0 + a1) * 0.5), 0.0)
			var cc := Color(cor.r * lit, cor.g * lit, cor.b * lit)
			for v in [p00, p10, p11, p00, p11, p01]:
				st.set_color(cc); st.add_vertex(v)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, cor: Color) -> void:
		for v in [a, b, c, a, c, b]:
			st.set_color(cor); st.add_vertex(v)
	# haste de madeira com 2 cintas de ferro; a ponta de trás com a corda enrolada e o olhal
	tubo.call(0.62, -0.34, 0.03, 0.03, madeira)
	tubo.call(0.12, 0.06, 0.038, 0.038, ferro)
	tubo.call(-0.16, -0.22, 0.038, 0.038, ferro)
	for i in 4:
		tubo.call(0.6 - i * 0.045, 0.57 - i * 0.045, 0.042, 0.042, corda)
	tubo.call(0.68, 0.62, 0.05, 0.03, ferro)
	# colar e a LÂMINA larga (losango achatado) com 2 farpas para trás
	tubo.call(-0.34, -0.4, 0.045, 0.03, ferro)
	var tip := Vector3(0, 0, -0.82); var bs := Vector3(0, 0, -0.38)
	var le := Vector3(-0.14, 0, -0.52); var ld := Vector3(0.14, 0, -0.52)
	var cima := Vector3(0, 0.035, -0.56); var baixo := Vector3(0, -0.035, -0.56)
	tri.call(tip, le, cima, gume); tri.call(tip, cima, ld, lamina)
	tri.call(tip, ld, baixo, lamina * 0.6); tri.call(tip, baixo, le, lamina * 0.5)
	tri.call(bs, cima, le, lamina * 0.9); tri.call(bs, ld, cima, lamina * 0.8)
	tri.call(bs, baixo, ld, lamina * 0.45); tri.call(bs, le, baixo, lamina * 0.4)
	for sg in [-1.0, 1.0]:
		var f0 := Vector3(0.12 * sg, 0, -0.5); var f1 := Vector3(0.2 * sg, 0, -0.33); var f2 := Vector3(0.07 * sg, 0, -0.44)
		tri.call(f0, f1, f2, lamina * 0.75)
		tri.call(f0 + Vector3(0, 0.012, 0), f1, f2 + Vector3(0, 0.012, 0), gume * 0.85)
	_malha_arpao = st.commit()
	_mat_arpao = StandardMaterial3D.new()
	_mat_arpao.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_arpao.vertex_color_use_as_albedo = true
	_mat_arpao.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _malha_arpao

const ARP_ESC := 0.85                   # escala da malha (1,27 m de ponta a ponta)
const ARP_PONTA := 0.82 * ARP_ESC        # da origem da malha até a ponta
const ARP_RABO := 0.68 * ARP_ESC         # da origem até o rabo (olhal da corda)
func _arpao_no(e: Dictionary, nome: String) -> Node3D:
	return no(e, nome, func():
		var raiz := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.scale = Vector3.ONE * ARP_ESC
		mi.mesh = malha_arpao()
		mi.material_override = _mat_arpao
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(mi)
		return raiz)

func _corda_arpao(a: Vector3, b2: Vector3, frouxa: float, corte: float, vib: float, sem: float) -> void:
	# corda de fios torcidos do rabo do arpão (a) até a mão (b2); 'frouxa' faz a barriga cair; 'corte' 0..1 recolhe a
	# ponta solta para o arpão (a Arqueira largou a corda e ela cai)
	if corte >= 0.98:
		return
	var pts := []; var L := []
	var n := 14
	var lado := Vector3.UP.cross((b2 - a).normalized()).normalized()
	for j in n:
		var u := j / float(n - 1) * (1.0 - corte)
		var p := a.lerp(b2, u)
		p += Vector3.DOWN * frouxa * 4.0 * u * (1.0 - u)
		p += lado * vib * sin(u * PI * 3.0 + f_atual * 1.7) * 0.05 * (1.0 - u)
		var gy := h(p.x, p.z) + 0.03
		if p.y < gy:
			p.y = gy
		pts.append(p)
		L.append(0.036 * (1.0 - 0.5 * corte))
	fita(SOLIDO, D_CORDA, pts, L, CORDA_COR, 1.0, 0.0, sem, [], true)

func _fx_arpao(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	var vivo_b: bool = b != null and is_instance_valid(b)
	var T := f_atual / 60.0
	var fl := _arpao_no(e, "arpao")
	if k < 0:
		# PUXADA: o arpão encaixado no arco, vento juntando na ponta (riscos que entram), anel que aperta
		if not vivo_b:
			_nos_usados.erase("%d:arpao" % e["id"])
			return
		var s0 := cl(float(k + int(e["pre"])) / float(int(e["pre"])))
		var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
		var B: Vector3 = b.osso_global("arco").origin
		var nock := B - fw * (0.1 + 0.35 * eo(s0 / 0.8))
		fl.global_position = nock + fw * ARP_RABO
		fl.look_at(fl.global_position + fw, Vector3.UP)
		var tip := fl.global_position + fw * ARP_PONTA
		for i in 12:
			var ang := hh(i, 801) * TAU
			var dir := Vector3(cos(ang), sin(ang) * 0.8, sin(ang * 1.3) * 0.6).normalized()
			var ph := fposmod(s0 * 1.8 + hh(i, 802), 1.0)
			pe(SOLIDO, RISCO, tip + dir * (1.0 - ph) * 0.8, -dir * 0.06 * (0.5 + ph), 0.014, 0.0, hh(i, 803), ACO_CLARO, 1.1 * s0)
		pe(SOLIDO, ANEL_PLANO, tip, fw * (0.4 - 0.28 * s0), 0.0, 0.5 - 0.4 * s0, 804.0, ACO_CLARO, 1.1)
		pt(ADD, HALO, tip, 0.5 * s0, 0.0, 0.0, 0.0, ACO_FRIO, 0.6 * s0)
		# a corda já pende do rabo do arpão até a mão
		_corda_arpao(nock, B - fw * 0.05 + Vector3(0, -0.25, 0), 0.08, 0.0, 0.0, 0.3)
		luz(tip, ACO_FRIO, 1.2 * s0, 2.2)
		return
	if not e.get("solto", false):
		_nos_usados.erase("%d:arpao" % e["id"])
		return
	var de: Vector3 = e["de"]
	var D: Vector3 = e["dir"]
	var Lm: float = e["L"]
	var voo := int(e["voo"])
	var vel := Lm / maxf(float(voo), 1.0)
	var parede: bool = e["parede"]
	var fica := int(e.get("fica", 110))
	# posição da CABEÇA (a ponta) e do rabo; sem parede, desce e crava no chão inclinado no fim
	var t := cl(float(k) / float(voo))
	var cab := de + D * Lm * t
	var dir_v := D
	var g_fim := de + D * Lm
	if e.get("beira", false):
		g_fim -= D * 0.35          # na beira: crava no chão de cá, antes do vazio
	g_fim.y = h(g_fim.x, g_fim.z)
	if not parede:
		var q := cl((t - 0.55) / 0.45)
		cab.y = lerpf(de.y, g_fim.y - 0.12, q * q)
		dir_v = (D + Vector3.DOWN * (0.15 + 1.3 * q)).normalized()
	var trem := 0.0
	if k >= voo:
		var kf := k - voo
		trem = exp(-kf / 6.0) * sin(kf * 2.1) * 0.12
		if k > voo + fica:
			_nos_usados.erase("%d:arpao" % e["id"])
	var lado := Vector3.UP.cross(D).normalized()
	var dir_t := (dir_v + lado * trem + Vector3.UP * trem * 0.4).normalized()
	fl.global_position = cab - dir_t * ARP_PONTA
	fl.look_at(fl.global_position + dir_t, Vector3.UP)
	var rabo := cab - dir_t * (ARP_PONTA + ARP_RABO)
	# CORDA: esticada no voo (presa na mão da Arqueira), depois afrouxa, ela larga e a corda cai recolhendo
	if vivo_b and k < voo + 50:
		var mao: Vector3 = b.osso_global("arco").origin
		var kf2 := maxi(k - voo, 0)
		var frouxa := 0.02 + 0.3 * eo(cl((kf2 - 8) / 24.0))
		_corda_arpao(rabo, mao, frouxa, cl((kf2 - 16) / 30.0), 1.0 - t, 0.3)
	# túnel de vento na soltura (3 anéis em sequência) e espirais atrás do arpão no voo
	for j in 3:
		var kj := k - j
		if kj >= 0 and kj < 10:
			var pj := de + D * (0.6 + 0.8 * j)
			pe(SOLIDO, ANEL_PLANO, pj, D * (0.18 + 0.25 * j + 0.35 * eo(kj / 10.0)), 0.0, kj / 10.0, 811.0 + j, ACO_CLARO, 1.2)
	if k < voo + 2:
		for hl in 2:
			var sp := []; var sl := []
			for j in 12:
				var tj := maxf(t - j * 0.035, 0.0)
				var ang := tj * Lm * 2.6 + hl * PI
				var pj := de + D * Lm * tj + (lado * cos(ang) + Vector3.UP * sin(ang)) * 0.16 * (1.0 - j / 12.0)
				if not parede:
					pj.y = lerpf(pj.y, g_fim.y + 0.3, cl((tj - 0.55) / 0.45))
				sp.append(pj)
				sl.append(0.03 * (1.0 - j / 12.0) + 0.004)
			fita(SOLIDO, D_RASTRO, sp, sl, ACO_CLARO, 1.1, 0.0, 0.6 + hl * 0.1)
		var pts := []; var L := []
		for j in 8:
			var tj := maxf(t - j * 0.05, 0.0)
			pts.append(de + D * Lm * tj)
			L.append(0.1 * (1.0 - j / 8.0) + 0.01)
		fita(ADD, D_RASTRO, pts, L, ACO_FRIO, 0.8, 0.0, 0.4)
		luz(cab, ACO_FRIO, 1.2, 2.0)
	# furos: estrela fria na entrada e jato de faíscas e tinta SAINDO pelas costas
	for fu in e.get("furos", []):
		var kk := k - int(fu[0])
		if kk < 0 or kk > 30:
			continue
		var pc: Vector3 = fu[1]
		if kk < 3:
			pt(SOLIDO, ESTRELA, pc, [0.6, 0.42, 0.22][kk], kk / 3.0, 821.0, 0.3, ACO_CLARO, 1.3)
		_faiscas(pc + D * 0.25, (D + Vector3.UP * 0.25).normalized(), kk, 8, 5.0, ACO_CLARO, 0.026, 823 + int(fu[0]), 0.6, 9.0)
		_tinta(pc + D * 0.2, D, kk, 4, 827 + int(fu[0]))
		var al: Node3D = fu[2]
		if kk < 2 and al and is_instance_valid(al):
			clarear(al, 1.0, ACO_CLARO)
	# cravou: na PAREDE, estrela + pó + lascas de pedra voltando; no CHÃO, poeira
	if k >= voo and k < voo + 40:
		var kf3 := k - voo
		if parede:
			if kf3 < 3:
				pt(SOLIDO, ESTRELA, cab, [0.7, 0.5, 0.26][kf3], kf3 / 3.0, 831.0, 0.0, ACO_CLARO, 1.3)
			if kf3 < 12:
				pe(SOLIDO, ANEL_PLANO, cab - D * 0.05, -D * (0.2 + 0.7 * eo(kf3 / 12.0)), 0.0, kf3 / 12.0, 832.0, POEIRA * 1.6, 1.0)
			_detritos(cab - D * 0.1, kf3, 8, 2.4, 833, -D)
			_faiscas(cab, (-D + Vector3.UP * 0.4).normalized(), kf3, 8, 4.0, FAGULHA, 0.024, 835, 1.4, 9.0)
			var pb := cab - D * 0.2; pb.y = h(pb.x, pb.z)
			_poeira(pb, kf3, 5, 0.6, 0.4, 50.0, 837, -D, 1.2)
		else:
			_poeira(g_fim, kf3, 6, 0.7, 0.4, 50.0, 838)
			_detritos(g_fim, kf3, 5, 1.8, 839)
		if kf3 < 10:
			luz(cab, ACO_FRIO, 2.0 * (1.0 - kf3 / 10.0), 2.4)
	# PREGADO: o inimigo bate na parede: estrela grande, anel de pó na parede, lascas, e o alvo achata contra ela
	for pr in e.get("pregados", []):
		var kp := k - int(pr[0])
		var al2: Node3D = pr[1]
		var muro: Vector3 = pr[2]
		var durq := int(pr[3])
		if kp < 0 or kp > durq + 10:
			continue
		var pm := muro + Vector3(0, 0.6, 0)
		if kp < 4:
			pt(SOLIDO, ESTRELA, pm, [1.0, 0.8, 0.5, 0.28][kp], kp / 4.0, 841.0, 0.785, ACO_CLARO, 1.4)
			pt(ADD, HALO, pm, 1.4, 0.0, 0.0, 0.0, ACO_FRIO, 0.8 * (1.0 - kp / 4.0))
		if kp < 16:
			pe(SOLIDO, ANEL_PLANO, pm - D * 0.1, -D * (0.3 + 1.0 * eo(kp / 16.0)), 0.0, kp / 16.0, 842.0, ACO_CLARO, 1.2)
		_detritos(pm - D * 0.15, kp, 10, 2.8, 843 + int(pr[0]), -D)
		_poeira(muro - D * 0.3, kp, 6, 0.9, 0.5, 60.0, 845 + int(pr[0]), -D, 1.4)
		if al2 and is_instance_valid(al2):
			if kp < 2:
				clarear(al2, 1.0, ACO_CLARO)
			var sq := exp(-kp / 6.0) * cos(kp * 0.6)
			escalar(al2, Vector3(1.0 - 0.25 * sq, 1.0 + 0.18 * sq, 1.0 - 0.25 * sq))
			# enquanto está pregado: 3 riscos frios girando na cabeça (tonto contra a parede)
			if kp < durq:
				var cab2 := al2.global_position + Vector3(0, float(pr[4]) + 0.15 if pr.size() > 4 else 1.15, 0)
				for j in 3:
					var an := T * 5.0 + j * TAU / 3.0
					pt(ADD, MOTE, cab2 + Vector3(cos(an) * 0.28, 0.0, sin(an) * 0.28), 0.09, 0.0, hh(j, 847), 0.0, ACO_CLARO, 1.2)
		if kp < 10:
			luz(pm, ACO_FRIO, 2.6 * (1.0 - kp / 10.0), 3.0)
	# BATEU: dois inimigos se chocam (estrela quente pequena e faíscas)
	for bt in e.get("batidas", []):
		var kb2 := k - int(bt[0])
		if kb2 < 0 or kb2 > 20:
			continue
		var pbt: Vector3 = bt[1]
		if kb2 < 3:
			pt(SOLIDO, ESTRELA, pbt, [0.6, 0.42, 0.22][kb2], kb2 / 3.0, 851.0, 0.4, Color(1.0, 0.86, 0.55), 1.3)
		_faiscas(pbt, Vector3.UP, kb2, 8, 3.5, FAGULHA, 0.026, 853 + int(bt[0]), 2.0, 9.0)

func _voo(p0: Vector3, v0: Vector3, t: float, g: float, rest: float) -> Vector3:
	# balística com um quique e assentamento (analítica: serve para qualquer quadro)
	var yg := h(p0.x, p0.z) + 0.03
	var dy := p0.y - yg
	var th := (v0.y + sqrt(maxf(v0.y * v0.y + 2.0 * g * dy, 0.0))) / g
	if t < th:
		return p0 + v0 * t + Vector3(0, -0.5 * g * t * t, 0)
	var p1 := p0 + v0 * th + Vector3(0, -0.5 * g * th * th, 0)
	var vh := Vector3(v0.x, 0, v0.z) * 0.45
	var vy := (g * th - v0.y) * rest
	var th2 := 2.0 * vy / g
	var t2 := t - th
	if t2 < th2:
		var q := p1 + vh * t2
		q.y = h(q.x, q.z) + 0.03 + vy * t2 - 0.5 * g * t2 * t2
		return q
	var q := p1 + vh * th2 + vh * 0.35 * (1.0 - exp(-(t2 - th2) * 4.0))
	q.y = h(q.x, q.z) + 0.03
	return q

# ================================================================== v4 VARIAÇÕES DE ATAQUE (combate.gd)
# Carga do Ataque, os 4 golpes carregados, o golpe de esquiva e os finalizadores ritmados. Sem entrada no PADRAO:
# a cena passa pre/dur no disparar. Reaproveitam as primitivas (pt/pe/fita/raio/luz/marca) e os ajudantes
# (_faiscas, _poeira, _detritos); a cena atualiza os campos vivos do evento (k, cheia, fim, trilha, hits, p, exp).

# CARGA: {no, cor, k (0..1), cheia (quadro em que encheu, -1), janela (q da soltura perfeita), fim (quadro em que
# soltou), ponta_fn: Callable() -> Vector3 (ponta da arma)}. Relógio de 16 contas no chão em volta dos pés que acendem
# no sentido do relógio DA TELA; o anel fecha nos pés; motes convergem para a arma e o brilho dela cresce. Cheia: as
# contas e o anel pulsam (brancos na janela da soltura perfeita: "solte agora"). Soltou: tudo some em 14 q.
func _fx_carga(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	if not is_instance_valid(b) or not b.visible:
		return
	var u := cl(float(e.get("k", 0.0)))
	var cor: Color = e["cor"]
	var claro := cor.lerp(Color(1.0, 0.95, 0.82), 0.5)
	var fim := int(e.get("fim", -1))
	var some := cl(float(f_atual - fim) / 14.0) if fim >= 0 else 0.0
	var ch := int(e.get("cheia", -1))
	var kc := f_atual - ch if ch >= 0 else -1
	var perf := kc >= 0 and kc <= int(e.get("janela", 10)) and fim < 0
	var g := b.global_position; g.y = h(g.x, g.z) + 0.04
	var fw := -cam.global_transform.basis.z; fw.y = 0.0
	fw = fw.normalized() if fw.length() > 0.01 else Vector3(0, 0, -1)
	var dr := Vector3(-fw.z, 0, fw.x)
	if dr.dot(cam.global_transform.basis.x) < 0.0:
		dr = -dr
	var pulso := (0.5 + 0.5 * sin(float(k) * 0.6)) if kc >= 0 else 0.0
	var n := 16
	var R := 0.86
	for i in n:
		var a := (float(i) + 0.5) / n * TAU
		var rd := fw * cos(a) + dr * sin(a)
		var tg := -fw * sin(a) + dr * cos(a)
		var p := g + rd * R
		var aceso := cl(u * n - i)
		if aceso > 0.0 and some < 1.0:
			# traço aceso do relógio (losango na tangente), maior e branco na janela da soltura perfeita
			var tam := (0.1 + 0.04 * pulso + (0.04 if perf else 0.0)) * (0.55 + 0.45 * aceso) * (1.0 - some)
			pe(SOLIDO, RISCO, p + Vector3(0, 0.03, 0), tg * tam * 0.9, tam * 0.75, 0.0, float(i), Color(1.0, 0.98, 0.9) if perf else claro, 1.25)
		elif some <= 0.0:
			pe(ADD, RISCO, p, tg * 0.05, 0.04, 0.3, float(i), cor, 0.22)
	# anel que fecha nos pés enquanto carrega; cheio, respira; na cheia, uma onda que abre
	if kc < 0:
		pt(ADD, ANEL_CHAO, g, 2.0 * R * (1.9 - 0.9 * u), 0.55 - 0.3 * u, 1101.0, 0.0, cor, (0.5 + 0.6 * u) * (1.0 - some))
	else:
		pt(ADD, ANEL_CHAO, g, 2.0 * R * (1.05 + 0.1 * pulso), 0.3, 1102.0, 0.0, Color(1.0, 0.98, 0.9) if perf else claro, 1.0 - some)
		if kc < 12:
			pt(ADD, ANEL_CHAO, g, 2.0 * R * (1.0 + 1.6 * eo(kc / 12.0)), kc / 12.0, 1103.0, 0.0, Color(1.0, 0.95, 0.8), 1.4)
	if fim >= 0:
		return
	var tip: Vector3 = (e["ponta_fn"] as Callable).call() if e.has("ponta_fn") else b.global_position + Vector3(0, 0.9, 0)
	# motes que convergem para a arma (a carga junta força) e o brilho na arma
	for i in 10:
		var ph := fposmod(float(k) / 26.0 + hh(i, 1104), 1.0)
		var ang := hh(i, 1105) * TAU
		var dir := Vector3(cos(ang), (hh(i, 1106) - 0.3) * 1.2, sin(ang)).normalized()
		var p2 := tip + dir * (1.0 - eo(ph)) * (0.8 + 0.4 * hh(i, 1107))
		pe(SOLIDO, RISCO, p2, -dir * 0.05 * (0.5 + ph), 0.014, 0.0, hh(i, 1108), claro, 1.15)
	pt(SOLIDO, ESTRELA, tip, 0.06 + 0.16 * u + 0.08 * pulso + (0.1 if perf else 0.0), 0.2, 1109.0, float(k) * 0.15, Color(1.0, 0.98, 0.9) if perf else claro, 1.3)
	pt(ADD, HALO, tip, 0.3 + 0.5 * u, 0.0, 0.0, 0.0, cor, 0.35 + 0.35 * u)
	luz(tip, cor.lerp(Color(1.0, 0.9, 0.7), 0.3), 0.5 + 1.3 * u + 0.6 * pulso, 2.4)

# estrelas e faíscas dos acertos de um golpe que pega vários ({hits: [[quadro, ponto]]}); 'c' = centro de quem bate
func _acertos_v4(e: Dictionary, c: Vector3, cor: Color) -> void:
	for it in e.get("hits", []):
		var kh := f_atual - int(it[0])
		if kh < 0 or kh > 22:
			continue
		var p: Vector3 = it[1]
		var fora_ := p - c; fora_.y = 0.0
		fora_ = fora_.normalized() if fora_.length() > 0.01 else Vector3.UP
		if kh < 3:
			pt(SOLIDO, ESTRELA, p, [0.52, 0.38, 0.2][kh], kh / 3.0, 1195.0, hh(int(it[0]), 1196) * PI, cor, 1.35)
		_faiscas(p, (fora_ + Vector3.UP * 0.3).normalized(), kh, 9, 5.0, cor, 0.03, int(it[0]) % 89, 1.2)
		_tinta(p, fora_, kh, 3, int(it[0]) % 53)
		if kh < 2:
			luz(p, cor, 1.4, 2.0)

# CORTE GIRATÓRIO (Cavaleiro): {no, R, q (quadros do giro), cheia, cor, trilha: [[quadro, ângulo da lâmina]] (a cena
# anota a lâmina real a cada quadro), hits}. Meia-lua de aço que segue a lâmina (a fita deita no plano do giro: a câmera
# de cima lê o círculo), um fio na cor do herói no ALCANCE real (R), faíscas nos acertos, anel e poeira no fim.
func _fx_giro(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	if not is_instance_valid(b):
		return
	var tr: Array = e["trilha"]
	var R := float(e["R"])
	var q := float(e["q"])
	var cheia := bool(e.get("cheia", false))
	var cor: Color = e.get("cor", FAGULHA)
	var c := b.global_position
	var g := c; g.y = h(c.x, c.z)
	if tr.size() >= 2 and k <= int(q) + 6:
		var a1: float = tr[-1][1]
		var sp := clampf(a1 - float(tr[0][1]), -2.3, 2.3)
		var env := 1.0 - cl((k - q) / 6.0)
		var idade := cl((k - q) / 6.0)
		if absf(sp) > 0.05:
			var n := 20
			var pts := []; var L := []; var lados := []
			var pf := []; var Lf := []; var lf := []
			for j in n:
				var u := j / float(n - 1)
				var a := a1 - sp * u
				var rd := Vector3(sin(a), 0, cos(a))
				var cheio := (1.0 - u * u) * env
				var larg := 0.72 * cheio
				pts.append(Vector3(c.x, g.y + 0.55, c.z) + rd * (1.05 - larg)); lados.append(rd); L.append(larg)
				var lr := 0.11 * cheio
				pf.append(Vector3(c.x, g.y + 0.12, c.z) + rd * (R - lr)); lf.append(rd); Lf.append(lr)
			fita(VEU, D_LAMINA2, pts, L, ACO.lerp(Color(0.85, 0.92, 1.0), 0.35), 1.0, idade, float(e["id"]) * 0.137, lados)
			fita(ADD, D_LAMINA2, pf, Lf, cor.lerp(Color(1.0, 0.92, 0.7), 0.4), 1.1 if cheia else 0.8, idade, float(e["id"]) * 0.21, lf)
			# fio branco no gume (só no começo do giro) e riscos que escapam da ponta
			var ra := Vector3(sin(a1), 0, cos(a1))
			var tip := Vector3(c.x, g.y + 0.55, c.z) + ra * 1.05
			var tg := Vector3(cos(a1), 0, -sin(a1)) * signf(sp)
			if k < 6:
				pt(ADD, HALO, tip, 0.5, 0.0, 0.0, 0.0, Color(1.0, 0.95, 0.85), 0.5 * env)
			for j in 3:
				pe(SOLIDO, RISCO, tip + tg * (0.1 + 0.15 * j) + Vector3(0, hh(k, 1171 + j) * 0.2 - 0.1, 0), tg * 0.14, 0.016, 0.2 * j, hh(k, 1174 + j), Color(0.92, 0.95, 1.0), 1.1)
		luz(Vector3(c.x, g.y + 0.6, c.z), cor.lerp(Color(1.0, 0.9, 0.7), 0.5), (1.4 if cheia else 1.0) * env, R + 0.6)
	# fim do giro: anel no alcance e a poeira que rola para fora
	var kf := k - int(q)
	if kf >= -2 and kf < 12:
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.05, 0), 2.0 * R * (0.9 + 0.2 * eo((kf + 2) / 14.0)), 0.4 + 0.6 * cl((kf + 2) / 14.0), 1176.0, 0.0, cor.lerp(Color(1.0, 0.9, 0.7), 0.5), 0.9)
	_poeira(g, kf, 10, R * 0.9, 0.42, 56.0, 1177)
	_acertos_v4(e, c, FAGULHA)

# LEQUE D'ÁGUA (Arqueira): {no, dirs: [direções das flechas]}: na soltura, um borrifo em leque sai do arco (gotas e
# riscos d'água ao longo de cada flecha), anel de ar no arco e luz fria curta. As flechas são as de sempre (tipo água).
func _fx_leque(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	if not is_instance_valid(b) or k < 0 or k >= 18:
		return
	var B: Vector3 = b.osso_global("arco").origin if b.has_method("osso_global") else b.global_position + Vector3(0, 0.9, 0)
	var t := k / 60.0
	var dirs: Array = e["dirs"]
	for di in dirs.size():
		var D: Vector3 = dirs[di]
		for j in 5:
			var s0 := di * 7 + j
			var v0 := (D * (4.0 + 3.0 * hh(s0, 1221)) + Vector3((hh(s0, 1222) - 0.5) * 0.8, 0.6 + hh(s0, 1223) * 0.8, (hh(s0, 1224) - 0.5) * 0.8))
			var pp := B + D * 0.25 + v0 * t + Vector3(0, -4.9 * t * t, 0)
			if pp.y < h(pp.x, pp.z):
				continue
			pe(SOLIDO, GOTA, pp, (v0 + Vector3(0, -9.8 * t, 0)) * 0.025, 0.05 * (1.0 - k / 18.0), 0.0, hh(s0, 1225), AGUA, 1.05)
		if k < 6:
			pe(SOLIDO, RISCO, B + D * (0.45 + 0.5 * eo(k / 6.0)), D * 0.3, 0.02, k / 6.0, float(di), Color(0.75, 0.88, 1.0), 1.15)
	if k < 8:
		var D0: Vector3 = dirs[dirs.size() >> 1]
		pe(SOLIDO, ANEL_PLANO, B + D0 * (0.15 + 0.3 * eo(k / 8.0)), D0 * (0.2 + 0.35 * eo(k / 8.0)), 0.0, k / 8.0, 1226.0, Color(0.8, 0.92, 1.0), 1.1)
	luz(B + Vector3(0, 0.1, 0), Color(0.6, 0.8, 1.0), 1.4 * pow(1.0 - cl(k / 10.0), 2.0), 2.4)

# GLOBO DE FAÍSCAS (Maga): {p (a cena move), R, exp (quadro da explosão; -1 = voando), cheio}. Voando: esfera
# crepitante (duas estrelas que giram em sentidos opostos, halo, arcos curtos), luz no chão embaixo e uma trilha de
# motes; explosão: estrela grande, onda no chão até R, 6 raios radiais, faíscas, marca de choque e luz forte.
func _fx_globo(e: Dictionary, k: int) -> void:
	var p: Vector3 = e["p"]
	var ex := int(e.get("exp", -1))
	var R := float(e["R"])
	var g := Vector3(p.x, h(p.x, p.z), p.z)
	if ex < 0 or f_atual < ex:
		var pulso := 0.5 + 0.5 * sin(k * 0.7)
		var s := 1.15 if bool(e.get("cheio", false)) else 1.0
		pt(SOLIDO, ESTRELA, p, (0.3 + 0.06 * pulso) * s, 0.5, 1121.0, -k * 0.2, ELET, 1.2)
		pt(SOLIDO, ESTRELA, p, (0.2 + 0.05 * pulso) * s, 0.15, 1122.0, k * 0.35, Color(0.85, 0.98, 1.0), 1.35)
		pt(ADD, HALO, p, (0.9 + 0.2 * pulso) * s, 0.0, 0.0, 0.0, ELET, 0.55)
		if k % 2 == 0:
			for j in 3:
				var a := hh(k / 2, 1123 + j) * TAU
				raio(p, p + Vector3(cos(a), hh(k / 2, 1126 + j) - 0.4, sin(a)) * 0.4, k * 5 + j, 0.02, ELET, 1.1, 0, 0.3)
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.04, 0), 0.75 + 0.1 * pulso, 0.6, 1127.0, 0.0, ELET, 0.5)
		var hist: Array = e.get("hist", [])
		if hist.is_empty() or int(hist[-1][0]) != f_atual:
			hist.append([f_atual, p])
			if hist.size() > 10:
				hist.pop_front()
			e["hist"] = hist
		for j in hist.size():
			var u := float(j) / hist.size()
			pt(ADD, MOTE, (hist[j][1] as Vector3) + Vector3(0, -0.06 * (1.0 - u), 0), 0.08 * u, 1.0 - u, float(j), 0.0, ELET, 1.0)
		luz(p, ELET_LUZ, 1.5 + 0.6 * pulso, 3.0)
		return
	var kx := f_atual - ex
	var cx := g + Vector3(0, 0.45, 0)
	if kx < 3:
		pt(SOLIDO, ESTRELA, cx, [1.2, 0.85, 0.5][kx], kx / 3.0, 1131.0, 0.0, Color(0.85, 0.98, 1.0), 1.4)
		pt(ADD, HALO, cx, 2.2, 0.0, 0.0, 0.0, ELET, 0.8 * (1.0 - kx / 3.0))
	if kx < 14:
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.05, 0), 2.0 * R * (0.3 + 0.8 * eo(kx / 14.0)), kx / 14.0, 1132.0, 0.0, ELET, 1.4)
		if kx % 2 == 0:
			for j in 6:
				var a3 := float(j) / 6.0 * TAU + hh(kx, 1133) * 0.8
				raio(cx, g + Vector3(cos(a3) * R, 0.1, sin(a3) * R), kx * 9 + j, 0.045 * (1.0 - kx / 14.0), ELET, 1.2, 1, 0.3)
	_faiscas(cx, Vector3.UP, kx, 16, 4.8, ELET, 0.03, 1134, 2.6, 12.0)
	marca(e, "choque", g, R * 1.2, 0, {"prog": eo(kx / 12.0), "idade": cl(kx / 15.0), "cor": Color(0.45, 0.5, 0.62), "setor": -1.0})
	distorcer(e, "dist", cx, 3.5, 0, cl(kx / 14.0), 0.025)
	luz(cx, ELET_LUZ, 4.5 * pow(1.0 - cl(kx / 16.0), 2.0), R + 2.5)

# FISSURA da Onda Sísmica (Clérigo): {p, dir, R, i (0..3), cheia}: o chão racha em brasa (dourada na carga cheia) e
# esfria, pedras saltam para a frente, espinhos de rocha furam o chão e afundam, poeira, estrela e luz quente.
func _fx_fissura(e: Dictionary, k: int) -> void:
	if k < 0:
		return
	var p: Vector3 = e["p"]
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var R := float(e["R"])
	var i := int(e.get("i", 0))
	var cheia := bool(e.get("cheia", false))
	var gp := Vector3(p.x, h(p.x, p.z), p.z)
	marca(e, "rachas", gp, R * 1.15, 1, {"prog": eo(k / 5.0), "calor": cl(1.0 - k / 26.0), "some": cl((k - 32) / 22.0), "cor": ROCHA, "cor2": SAGRADO if cheia else FAGULHA})
	if k < 3:
		pt(SOLIDO, ESTRELA, gp + Vector3(0, 0.2, 0), [0.75, 0.52, 0.3][k], k / 3.0, 1141.0 + i, 0.0, SAGRADO, 1.3)
	if k < 9:
		pt(ADD, ANEL_CHAO, gp + Vector3(0, 0.05, 0), 2.0 * R * (0.4 + 0.9 * eo(k / 9.0)), k / 9.0, 1142.0 + i, 0.0, SAGRADO, 1.3)
	_detritos(gp, k, 8, 2.6, 1143 + i * 13, D)
	_poeira(gp, k, 7, R, 0.38, 50.0, 1150 + i * 13, D, 1.3)
	var cresce := eo(cl(k / 4.0)) * (1.0 - cl((k - 14) / 12.0))
	if cresce > 0.01:
		for j in 4:
			var a := hh(j + i * 5, 1160) * TAU
			var r := 0.12 + 0.42 * hh(j + i * 5, 1161)
			var base := gp + Vector3(cos(a) * r, 0, sin(a) * r)
			base.y = h(base.x, base.z)
			var alt := (0.22 + 0.22 * hh(j + i * 5, 1162)) * cresce
			pe(SOLIDO, LASCA, base + Vector3(0, alt * 0.5, 0), Vector3(0, alt * 0.5, 0) + D * 0.05, 0.18 * cresce, 0.15, hh(j + i * 5, 1163), ROCHA * 1.15, 1.0)
	luz(gp + Vector3(0, 0.5, 0), SAGRADO_LUZ, 2.2 * pow(1.0 - cl(k / 14.0), 2.0), 3.0)

# GOLPE DE ESQUIVA: {no, dir, cor, q (quadros até o contato), contra}: riscos de velocidade (cor do herói) atrás do
# corpo e sopros de poeira nos pés na arrancada; no contra-ataque, um anel frio que abre no começo.
func _fx_arranque(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	if not is_instance_valid(b):
		return
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var q := int(e["q"])
	var H := b.global_position
	var lado := Vector3.UP.cross(D).normalized()
	var claro := (e["cor"] as Color).lerp(Color(1.0, 0.95, 0.85), 0.55)
	if not e.has("p0"):
		e["p0"] = Vector3(H.x, h(H.x, H.z), H.z)
	if k < q + 3:
		for j in 7:
			var ph := fposmod(k * 0.3 + hh(j, 1181), 1.0)
			var off := lado * (hh(j, 1182) - 0.5) * 0.8 + Vector3(0, 0.15 + hh(j, 1183) * 0.85, 0)
			pe(SOLIDO, RISCO, H + off - D * (0.25 + 1.0 * ph), D * (0.22 + 0.12 * hh(j, 1184)), 0.016, ph, j, claro if j % 2 == 0 else Color(0.92, 0.9, 0.85), 1.1)
		if k % 2 == 0:
			var pf := H - D * 0.15; pf.y = h(pf.x, pf.z) + 0.08
			pt(SOLIDO, SOPRO, pf + lado * (hh(k, 1185) - 0.5) * 0.3, 0.2, 0.25, hh(k, 1186) + 2.0, 0.0, POEIRA, 1.0)
	_poeira(e["p0"], k, 5, 0.6, 0.3, 40.0, 1187, -D, 0.9)
	if bool(e.get("contra", false)) and k < 14:
		var c := H + Vector3(0, 0.7, 0)
		pt(ADD, ANEL, c, 0.5 + 1.4 * eo(k / 14.0), k / 14.0, 1188.0, 0.0, Color(0.7, 0.95, 1.0), 1.3)
		luz(c, Color(0.7, 0.95, 1.0), 1.6 * (1.0 - k / 14.0), 2.5)

# ESTOCADA (finalizador ritmado do Cavaleiro): {no, dir, L, hits}. Antecipação: um fio que corre no chão até onde a
# estocada vai; pico: lança de luz fina que sai da espada e fura a linha toda, cunhas de ar na ponta; decai afinando.
func _fx_estocada(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	if not is_instance_valid(b):
		return
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var L := float(e["L"])
	var o := b.global_position + Vector3(0, 0.62, 0)
	if k < 0:
		var t := cl(float(k + int(e["pre"])) / float(e["pre"]))
		var g := b.global_position
		var pts := []; var Ls := []
		for j in 8:
			var u := j / 7.0
			var p := g + D * (0.3 + (L - 0.3) * u * eo(t))
			p.y = h(p.x, p.z) + 0.05
			pts.append(p); Ls.append(0.03 * (1.0 - u * 0.6))
		fita(ADD, D_RASTRO, pts, Ls, Color(1.0, 0.85, 0.55), 0.6 * t, 0.0, 0.3)
		return
	if k < 10:
		var env := 1.0 - k / 10.0
		var a := o + D * 0.35
		var bp := o + D * L
		fita(SOLIDO, D_RAIO, [a, a.lerp(bp, 0.45), bp], [0.16 * env, 0.1 * env, 0.0], Color(0.92, 0.95, 1.0), 1.25, k / 10.0)
		fita(ADD, D_RAIO, [a, a.lerp(bp, 0.5), bp], [0.06 * env, 0.04 * env, 0.0], Color(1.0, 0.9, 0.7), 1.0, k / 10.0)
		for j in 2:
			var kj := k - j * 2
			if kj >= 0 and kj < 8:
				pt(SOLIDO, CRESCENTE, o + D * (L * (0.6 + 0.5 * eo(kj / 8.0))), (0.5 + 0.4 * eo(kj / 8.0)) * (1.0 - 0.3 * j), kj / 8.0, 1191.0 + j, rot_tela(D), Color(0.9, 0.88, 0.82), 1.05)
		luz(o + D * L * 0.5, Color(1.0, 0.88, 0.6), 1.6 * env, 2.6)
	_acertos_v4(e, b.global_position, FAGULHA)

# BADALADA (finalizador ritmado do Clérigo): {no, R}: a maça bate como um sino: 3 ondas douradas que abrem no chão até
# R (o alcance), anéis no ar na altura do peito (o som), estrela no chão, motes que sobem e luz quente.
func _fx_badalada(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	if not is_instance_valid(b):
		return
	var R := float(e["R"])
	var g := b.global_position; g.y = h(g.x, g.z)
	if k < 0:
		var t := cl(1.0 + float(k) / float(e["pre"]))
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.05, 0), 2.0 * R * (1.0 - 0.15 * t), 0.75 - 0.2 * t, 1201.0, 0.0, SAGRADO, 0.5 * t)
		return
	for j in 3:
		var kj := k - j * 4
		if kj >= 0 and kj < 16:
			pt(ADD, ANEL_CHAO, g + Vector3(0, 0.05, 0), 2.0 * R * (0.25 + 0.85 * eo(kj / 16.0)) * (1.0 - 0.12 * j), kj / 16.0, 1202.0 + j, 0.0, SAGRADO if j == 0 else Color(1.0, 0.9, 0.62), 1.4 - 0.3 * j)
			pt(ADD, ANEL, g + Vector3(0, 0.8, 0), 2.0 * R * (0.2 + 0.7 * eo(kj / 16.0)) * (1.0 - 0.15 * j), kj / 16.0, 1205.0 + j, 0.0, SAGRADO, 0.9 - 0.25 * j)
	if k < 3:
		pt(SOLIDO, ESTRELA, g + Vector3(0, 0.3, 0), [0.8, 0.55, 0.3][k], k / 3.0, 1208.0, 0.0, SAGRADO, 1.35)
	for i in 10:
		var t2 := (float(k) - hh(i, 1209) * 8.0) / 40.0
		if t2 < 0.0 or t2 >= 1.0:
			continue
		var ang := hh(i, 1210) * TAU
		var pp := g + Vector3(cos(ang) * R * (0.4 + 0.5 * hh(i, 1211)), 0.15 + 1.1 * t2, sin(ang) * R * (0.4 + 0.5 * hh(i, 1211)))
		pt(ADD, MOTE, pp, 0.08 * (1.0 - t2), t2, hh(i, 1212), 0.0, SAGRADO, 1.2)
	marca(e, "choque", g, R * 1.1, 0, {"prog": eo(k / 14.0), "idade": cl(k / 16.0), "cor": Color(0.55, 0.5, 0.42), "setor": -1.0})
	luz(g + Vector3(0, 0.8, 0), SAGRADO_LUZ, 2.6 * pow(1.0 - cl(k / 16.0), 2.0), R + 1.5)

# ------------------------------------------------------------------ (d) Prumo voando
# {de, para, no_prumo: Node3D, cor_lanc, cor_rec, alt_arco}
func _fx_prumo(e: Dictionary, k: int) -> void:
	var de: Vector3 = e["de"]; var para: Vector3 = e["para"]
	var pre: int = e["pre"]
	var cl_ := Color(e.get("cor_lanc", Color("38d4e4")))
	var cr := Color(e.get("cor_rec", Color("3e7cf0")))
	var al: float = e["alt_arco"]
	var pr: Node3D = e.get("no_prumo")
	if pr:
		pr.visible = true
	if k < 0:
		var tt := float(k + pre) / pre
		var pos := arco(de, para, al, tt)
		var prox := arco(de, para, al, minf(tt + 0.02, 1.0))
		var vel := (prox - pos) / 0.02
		if pr:
			pr.global_position = pos
			pr.rotation = Vector3(k * 0.7, 0.0, k * 0.2)
		var pts := []; var L := []
		for j in 14:
			var tj := maxf(tt - j * 0.028, 0.0)
			pts.append(arco(de, para, al, tj)); L.append(0.07 * (1.0 - j / 14.0) + 0.006)
		# r2b: rastro fino e aditivo (núcleo claro, halo na cor de quem lança), no lugar da fita branca grossa
		fita(ADD, D_RAIO2, pts, L, Color(0.85, 0.9, 1.0), 0.9, 0.0, 0.2)
		var L2 := []
		for w in L:
			L2.append(w * 3.0)
		fita(ADD, D_RAIO_HALO, pts, L2, cl_, 0.7)
		var lado := vel.cross(Vector3.UP).normalized()
		for j in 4:
			var off := lado * (hh(j, 141) - 0.5) * 0.4 + Vector3(0, (hh(j, 142) - 0.5) * 0.3, 0)
			pe(SOLIDO, RISCO, pos - vel.normalized() * (0.45 + 0.2 * j) + off, vel * 0.022, 0.012, 0.0, j, Color(0.85, 0.9, 1.0), 1.0)
		if (k + 60) % 6 < 2:
			pt(SOLIDO, ESTRELA, pos + Vector3(0, 0.08, 0), 0.24, 0.1, 31.0, k * 0.4, Color(1, 0.95, 0.8), 1.3)
		# a linha do Prumo (corda com barriga que diminui)
		var cpts := []; var cL := []
		for j in 16:
			var u := j / 15.0
			cpts.append(de.lerp(pos, u) + Vector3(0, -0.35 * (1.0 - tt) * sin(PI * u), 0)); cL.append(0.028)
		fita(SOLIDO, D_CORDA, cpts, cL, Color(0.66, 0.5, 0.3), 1.0, 0.0, 0.0, [], true)
		luz(pos, Color(0.85, 0.92, 1.0), 0.9, 1.8)
		return
	if pr:
		pr.global_position = para
		pr.rotation = Vector3(0, 0, 0.3 * exp(-k / 8.0) * cos(k * 0.8))
	var cpts := []; var cL := []
	for j in 16:
		var u := j / 15.0
		cpts.append(de.lerp(para, u) + Vector3(0, -0.4 * sin(PI * u) * (1.0 - exp(-k / 6.0)), 0)); cL.append(0.028)
	fita(SOLIDO, D_CORDA, cpts, cL, Color(0.66, 0.5, 0.3), 1.0, 0.0, 0.0, [], true)
	var cc := cr.lerp(Color.WHITE, 0.25)
	if k < 3:
		pt(SOLIDO, ESTRELA, para, [0.95, 0.65, 0.35][k], k / 3.0, 32.0, 0.6, cc, 1.3)
		pt(ADD, HALO, para, 0.8, 0.0, 0.0, 0.0, cr, 0.6 * (1.0 - k / 3.0))
	if k < 11:
		pt(ADD, ANEL, para, 0.3 + 1.4 * eo(k / 11.0), k / 11.0, 33.0, 0.0, cr, 1.2)
	var t := k / 60.0
	for i in 10:
		var vida := 14.0 + 8.0 * hh(i, 151)
		if k >= vida:
			continue
		var dv := Vector3(hh(i, 152) - 0.5, hh(i, 153) - 0.2, hh(i, 154) - 0.5).normalized()
		var v0 := dv * 3.2
		var ea := exp(-7.0 * t)
		var pp := para + v0 * (1.0 - ea) / 7.0 + Vector3(0, -1.0 * t * t, 0)
		pe(SOLIDO, FAISCA, pp, v0 * ea * 0.04, 0.03, k / vida, hh(i, 155), cc, 1.2)
	for i in 8:
		var vida := 56.0
		if k >= vida:
			continue
		var ang := float(i) / 8.0 * TAU + k * 0.09
		var r := 0.25 + 0.3 * eo(k / 40.0)
		var pp := para + Vector3(cos(ang) * r, 0.1 * sin(k * 0.2 + i) - 0.35 * t * t, sin(ang) * r)
		pt(ADD, MOTE, pp, 0.1 * (1.0 - k / vida), k / vida, hh(i, 156), 0.0, cc, 1.3)
		pt(SOLIDO, MOTE, pp, 0.05 * (1.0 - k / vida), k / vida, hh(i, 157), 0.0, cr, 1.1)
	luz(para, cc, 2.2 * exp(-k / 7.0) + 0.3, 3.0)

# ------------------------------------------------------------------ (e) esporos / Respiração do abismo
# {centro, caps: [Vector3 topo dos chapéus], beira: Vector3 (opcional, beira do abismo)}
func _fx_esporos(e: Dictionary, k: int) -> void:
	var c: Vector3 = e["centro"]
	var pre: int = e["pre"]
	var caps: Array = e.get("caps", [])
	var t := k / 60.0
	var s := cl(float(k + pre) / pre)
	var frente := 0.6 * k + 0.035 * k * k if k >= 0 else -10.0
	RenderingServer.global_shader_parameter_set("resp", Vector4(-1.0 if k < 0 else 1.0, frente, c.x, c.z))
	# campo de esporos: na Inspira descem e se juntam; na Expira sobem dançando
	for i in 200:
		var ang := hh(i, 161) * TAU
		var r := sqrt(hh(i, 162)) * 5.0
		var base := c + Vector3(cos(ang) * r, 0.15 + hh(i, 163) * 2.6, sin(ang) * r)
		var p: Vector3
		if k < 0:
			p = base.lerp(c + Vector3(0, -0.2, 0), 0.4 * ei(s)) + Vector3(0, -0.3 * s, 0)
			if i % 2 == 0:
				var vin := (c - base).normalized() * 0.5 + Vector3(0, -0.6, 0)
				pe(SOLIDO, RISCO, p - vin * 0.12, vin * 0.12 * (0.3 + s), 0.018, 0.0, hh(i, 168), ESPORO * 0.9, 1.0)
		else:
			var sp := 0.6 + 0.8 * hh(i, 164)
			p = base + Vector3(sin(t * 1.3 + i) * 0.15, (0.12 * t + 0.7 * (1.0 - exp(-t * 1.6))) * sp, cos(t * 1.1 + i * 0.7) * 0.15)
		var tw := 0.6 + 0.4 * sin(f_atual * 0.15 + i * 1.7)
		var br := (0.45 + 0.25 * s) if k < 0 else 1.0
		pt(ADD, MOTE, p, (0.1 + 0.08 * hh(i, 165)) * tw, 0.0, hh(i, 166), 0.0, ESPORO, 1.3 * br)
		if i % 3 == 0:
			pt(SOLIDO, MOTE, p, 0.06, 0.0, hh(i, 167), 0.0, ESPORO * 0.85, 1.0)
	# os chapéus cospem nuvens de esporos na Expira
	for ci in caps.size():
		var cp: Vector3 = caps[ci]
		if k >= 0 and k < 40:
			var tt := k / 40.0
			pt(VEU, SOPRO, cp + Vector3(0, 0.15 + 0.6 * eo(tt), 0), 0.4 + 0.9 * eo(tt), tt, ci * 3.3, 0.0, Color(0.32, 0.68, 0.6), 1.0)
		if k < 0 and k > -14:
			pt(ADD, HALO, cp, 0.6, 0.0, 0.0, 0.0, ESPORO, 0.5 * (1.0 + k / 14.0))
		for i in 18:
			if k < 0:
				break
			var dv := Vector3(hh(i + ci * 30, 171) - 0.5, 1.6, hh(i + ci * 30, 172) - 0.5).normalized()
			var v0 := dv * (1.8 + 1.6 * hh(i + ci * 30, 173))
			var ea := exp(-2.4 * t)
			var p := cp + v0 * (1.0 - ea) / 2.4 + Vector3(sin(t * 2.0 + i) * 0.12 * t, 0.15 * t, cos(t * 1.7 + i) * 0.12 * t)
			var vida := 3.0 + 1.5 * hh(i, 174)
			if t > vida:
				continue
			pt(ADD, MOTE, p, 0.14 * (1.0 - t / vida), t / vida, hh(i + ci, 175), 0.0, ESPORO, 1.4)
			if i % 2 == 0:
				pt(SOLIDO, MOTE, p, 0.07 * (1.0 - t / vida), 0.0, hh(i + ci, 176), 0.0, ESPORO * 0.9, 1.0)
			if i % 5 == 0:
				pt(ADD, HALO, p, 0.28 * (1.0 - t / vida), 0.0, 0.0, 0.0, ESPORO, 0.35)
	# a frente da Respiração corre pelo chão
	if k >= 0 and frente < 9.0:
		marca(e, "frente", c, 9.0, 5, {"prog": frente / 9.0, "idade": cl((frente - 5.0) / 4.0), "cor": Color(0.12, 0.4, 0.36), "cor2": Color(0.6, 1.0, 0.85)})
	# a névoa sobe do abismo pela beira
	if e.has("beira"):
		var bp: Vector3 = e["beira"]
		for i in 12:
			var ph := fposmod(t * 0.12 + hh(i, 181), 1.0) if k >= 0 else fposmod(hh(i, 181) - (1.0 - s) * 0.2, 1.0)
			var p := bp + Vector3((hh(i, 182) - 0.5) * 6.0, -1.5 + ph * 3.0, (hh(i, 183) - 0.5) * 1.5)
			pt(VEU, SOPRO, p, 1.0 + 1.2 * ph, ph * 0.9, hh(i, 184), 0.0, Color(0.42, 0.5, 0.58), 1.0)
	var en := (0.9 - 0.6 * s) if k < 0 else (3.5 * exp(-k / 22.0) + 1.0)
	luz(c + Vector3(0, 1.2, 0), Color(0.4, 1.0, 0.8), en, 7.0)

# ------------------------------------------------------------------ (f) chama de vela/lanterna
# {p: base da chama, escala} ou {alvo: Boneco, osso: "chama"} (a vela no chapéu do Escorador)
func _fx_chama(e: Dictionary, k: int) -> void:
	var p: Vector3 = e.get("p", Vector3.ZERO)
	var dono = e.get("alvo")
	if dono and dono.has_method("osso_global"):
		p = dono.osso_global(String(e.get("osso", "chama"))).origin + Vector3(0, 0.02, 0)
	var esc: float = e["escala"]
	var T := f_atual / 60.0
	var aviva := 0.0; var inclina := 0.0; var apaga := 0.0
	if k < 0 and k >= -int(e["pre"]):
		var s := float(k + int(e["pre"])) / float(e["pre"])
		inclina = 0.9 * ei(s); apaga = 0.5 * sin(s * PI * 0.5)
	elif k >= 0:
		aviva = exp(-k / 16.0)
		inclina = 0.9 * exp(-k / 6.0) * cos(k * 0.45)
	var ch: MeshInstance3D = no(e, "chama", func():
		var m := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(1, 2); q.center_offset = Vector3(0, 0.5, 0)
		m.mesh = q
		var mat := ShaderMaterial.new(); mat.shader = load("res://fx/fx_chama.gdshader")
		m.material_override = mat
		m.extra_cull_margin = 10.0
		return m)
	ch.global_position = p
	ch.scale = Vector3.ONE * esc
	var mat: ShaderMaterial = ch.material_override
	mat.set_shader_parameter("tempo", T)
	mat.set_shader_parameter("aviva", aviva)
	mat.set_shader_parameter("inclina", inclina)
	mat.set_shader_parameter("apaga", apaga)
	mat.set_shader_parameter("semente", float(e["id"]) * 0.31)
	var fl := 1.0 + 0.08 * sin(T * 13.0) + 0.06 * sin(T * 29.0 + 1.0)
	pt(ADD, HALO, p + Vector3(0, esc * 0.7, 0), esc * (2.2 + 2.0 * aviva) * fl, 0.0, 0.0, 0.0, Color(1.0, 0.6, 0.22), 0.35 + 0.45 * aviva)
	# brasas que sobem (sempre) e um jorro na labareda
	for i in 8:
		var ph := fposmod(T * 0.55 + hh(i, 191), 1.0)
		var pp := p + Vector3(sin(T * 3.0 + i) * 0.05 * ph + inclina * 0.1 * ph, esc * 1.2 + ph * 0.7, cos(T * 2.3 + i) * 0.05 * ph)
		pt(ADD, MOTE, pp, 0.035 * (1.0 - ph), ph, hh(i, 192), 0.0, Color(1.0, 0.6, 0.2), 1.3)
	if k >= 0 and k < 50:
		var t := k / 60.0
		for i in 14:
			var dv := Vector3(hh(i, 193) - 0.5, 1.5, hh(i, 194) - 0.5).normalized()
			var v0 := dv * (1.2 + 1.4 * hh(i, 195))
			var ea := exp(-2.0 * t)
			var pp := p + Vector3(0, esc, 0) + v0 * (1.0 - ea) / 2.0
			pt(ADD, MOTE, pp, 0.05 * (1.0 - k / 50.0), k / 50.0, hh(i, 196), 0.0, Color(1.0, 0.65, 0.25), 1.4)
			if i < 5:
				pt(SOLIDO, MOTE, pp, 0.03 * (1.0 - k / 50.0), 0.0, hh(i, 197), 0.0, Color(1.0, 0.5, 0.15), 1.2)
	# fumaça fina depois da labareda (véu escuro que sobe e se enrola)
	if k >= 6 and k < 110:
		for i in 7:
			var t := float(k - 6 - i * 6) / 60.0
			if t < 0.0 or t > 1.2:
				continue
			var pp := p + Vector3(sin(t * 4.0 + i) * 0.08 + t * 0.12, esc * 1.6 + t * 0.9, cos(t * 3.0 + i) * 0.05)
			pt(VEU, SOPRO, pp, 0.1 + 0.25 * t, t / 1.2, hh(i, 198) + 2.0, 0.0, Color(0.2, 0.2, 0.22), 1.0)
	distorcer(e, "calor", p + Vector3(0, esc * 2.2, 0), esc * 5.0, 1, 0.0, 0.006 + 0.01 * aviva)
	luz(p + Vector3(0, esc * 0.8, 0), Color(1.0, 0.62, 0.26), (1.3 * fl) * (1.0 - apaga * 0.7) + 1.8 * aviva, 3.0 + 1.4 * aviva)

# ------------------------------------------------------------------ (f) geodo aceso
# {alvo: Boneco com osso "geodo" (ou p: Vector3)}
func _fx_geodo(e: Dictionary, k: int) -> void:
	var alvo = e.get("alvo")
	var gp: Vector3 = alvo.osso_global("geodo").origin if alvo and alvo.has_method("osso_global") else e["p"]
	var pre: int = e["pre"]
	var cor := Color(1.0, 0.72, 0.32)
	var en := 1.6
	if k < 0:
		var s := float(k + pre) / pre
		en = 1.6 - 1.0 * sin(s * PI * 0.5) + 2.0 * ei(s)
		for i in 16:
			var ang := hh(i, 201) * TAU
			var dir := Vector3(cos(ang), hh(i, 202) * 1.2 - 0.3, sin(ang)).normalized()
			var ph := fposmod(s * 1.3 + hh(i, 203), 1.0)
			var p := gp + dir * (1.0 - ph) * 0.9
			pe(SOLIDO, RISCO, p, -dir * 0.04 * (1.0 + ph), 0.012, 0.0, hh(i, 204), cor, 1.1)
			pt(ADD, MOTE, p, 0.06 * ph, 0.0, hh(i, 205), 0.0, cor, 1.2)
		pt(SOLIDO, ANEL, gp, 0.25 + 1.3 * (1.0 - s), 0.4 + 0.5 * s, 41.0, 0.0, cor, 1.0)
		luz(gp, cor, 1.0 + 1.5 * ei(s), 3.2)
	else:
		en = 1.6 + 4.5 * exp(-k / 10.0) + 0.6 * exp(-k / 60.0)
		if k < 3:
			pt(SOLIDO, ESTRELA, gp, [1.1, 0.8, 0.45][k], k / 3.0, 42.0, 0.785, cor.lerp(Color.WHITE, 0.3), 1.35)
			pt(ADD, HALO, gp, 0.9, 0.0, 0.0, 0.0, cor, 0.6 * (1.0 - k / 3.0))
		if k < 18:
			pt(SOLIDO, ANEL, gp, 0.35 + 1.7 * eo(k / 18.0), k / 18.0, 43.0, 0.0, cor, 1.1)
		# lascas de luz (raios desenhados) que saltam do geodo e se recolhem
		var Lr := eo(k / 4.0) * (1.0 - cl((k - 5) / 14.0))
		for i in 9:
			var ang := float(i) / 9.0 * TAU + 0.2
			var dir := Vector3(cos(ang), 0.35 * sin(ang * 3.0) + 0.15, sin(ang)).normalized()
			pe(SOLIDO, FAISCA, gp + dir * (0.18 + 0.3 * Lr), dir * 0.28 * Lr, 0.06 * Lr, 0.2, hh(i, 206), cor, 1.2)
		# cintilação nas faces e brilhos que orbitam
		for i in 4:
			if (k + i * 5) % 14 < 3:
				var o := Vector3(hh(i + k / 14, 207) - 0.5, hh(i + k / 14, 208) - 0.3, hh(i + k / 14, 209) - 0.5) * 0.16
				pt(SOLIDO, ESTRELA, gp + o, 0.16, 0.2, 44.0 + i, 0.3, Color(1, 0.95, 0.8), 1.3)
		for i in 10:
			var ang := float(i) / 10.0 * TAU + k * 0.05
			var pp := gp + Vector3(cos(ang) * 0.35, 0.08 * sin(k * 0.1 + i), sin(ang) * 0.35)
			pt(ADD, MOTE, pp, 0.06 * (1.0 - cl(k / 120.0)), 0.0, hh(i, 210), 0.0, cor, 1.2)
		luz(gp, cor, 1.2 + 2.6 * exp(-k / 9.0), 3.5 + 2.0 * exp(-k / 12.0))
	if alvo and alvo.has_method("param"):
		alvo.param(["emis"], "energia", en)

# ------------------------------------------------------------------ (g) cascata / goteira
# {p: chão sob a cortina, larg, topo (altura do rasgo)}
func _fx_goteira(e: Dictionary, k: int) -> void:
	var p: Vector3 = e["p"]
	var larg: float = e["larg"]
	var topo: float = e["topo"]
	var T := f_atual / 60.0
	var g := h(p.x, p.z)
	var pre: int = e["pre"]
	# o bojo (jorro) desce pela cortina na antecipação e bate no chão no pico
	var yb := g + topo - 0.5 * 9.8 * pow(float(k + pre) / 60.0, 2.0) * 1.6
	var jorro := 0.0
	if k >= 0:
		jorro = exp(-k / 25.0)
	# r1: a cortina é uma FITA CURVA em 3 camadas (malha própria, UV rolando em velocidades diferentes, bordas
	# desfiadas, erosão que parte a água em fios embaixo, névoa macia na base); FogVolume de névoa no PC
	for cam_i in 3:
		var mi: MeshInstance3D = no(e, "cortina%d" % cam_i, func():
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var NX := 14; var NY := 18
			var lg: float = larg * float([1.0, 1.25, 0.8][cam_i])
			var dz: float = float([0.0, -0.16, 0.12][cam_i])
			for jy in NY:
				for ix in NX:
					var qq := [[ix, jy], [ix + 1, jy], [ix + 1, jy + 1], [ix, jy], [ix + 1, jy + 1], [ix, jy + 1]]
					for v in qq:
						var u := float(v[0]) / NX; var w := float(v[1]) / NY
						var xx: float = (u - 0.5) * lg
						var zz: float = dz + 0.25 * (1.0 - pow((u - 0.5) * 2.0, 2.0)) * (0.4 + 0.6 * w) + 0.35 * w * w
						st.set_uv(Vector2(u, w))
						st.add_vertex(Vector3(xx, topo * (1.0 - w), zz))
			var m := MeshInstance3D.new(); m.mesh = st.commit()
			var mat := ShaderMaterial.new(); mat.shader = load("res://fx/fx_cortina2.gdshader"); mat.render_priority = 3 - cam_i
			m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.extra_cull_margin = 50.0
			if pc and cam_i == 0:
				var fv := FogVolume.new(); fv.size = Vector3(larg * 1.6, 1.6, 1.4); fv.position = Vector3(0, 0.6, 0.2)
				var fm := FogMaterial.new(); fm.density = 0.35; fm.albedo = Color(0.55, 0.65, 0.75); fm.edge_fade = 0.6
				fv.material = fm; m.add_child(fv)
			return m)
		mi.global_position = Vector3(p.x, g, p.z)
		var mt: ShaderMaterial = mi.material_override
		mt.set_shader_parameter("tempo", T)
		mt.set_shader_parameter("vel", [1.0, 0.7, 1.35][cam_i] * (1.0 + 0.6 * jorro))
		mt.set_shader_parameter("semente", float(cam_i) * 3.1 + hh(int(p.x * 10.0), 9) * 5.0)
		mt.set_shader_parameter("alfa", [0.62, 0.32, 0.5][cam_i])
		mt.set_shader_parameter("alt", topo)
		mt.set_shader_parameter("larg", larg * [1.0, 1.25, 0.8][cam_i])
		mt.set_shader_parameter("cor", Color(0.34, 0.47, 0.56).lerp(Color(0.42, 0.55, 0.64), float(cam_i) * 0.5))
	# gotas caindo e a coroa de respingo quando batem
	for i in 30:
		var per := 0.7 + 0.6 * hh(i, 221)
		var ph := fposmod(T / per + hh(i, 222), 1.0)
		var x := p.x + (hh(i, 223) - 0.5) * larg * 0.85
		var z := p.z + (hh(i, 224) - 0.5) * 0.3
		var y := g + topo * (1.0 - ph * ph)
		pe(SOLIDO, GOTA, Vector3(x, y, z), Vector3(0, -0.06 - 0.08 * ph, 0), 0.04, 0.0, hh(i, 225), Color(0.48, 0.62, 0.72), 1.0)
		var idade_imp := ph * per
		var gi := h(x, z) + 0.02
		if idade_imp < 0.3:
			var q := idade_imp / 0.3
			pt(ADD, MAROLA, Vector3(x, gi, z), 0.12 + 0.45 * eo(q), q, hh(i, 226), 0.0, Color(0.45, 0.58, 0.68), 0.7)
		if idade_imp < 0.22:
			for c in 4:
				var a := hh(i * 4 + c, 227) * TAU
				var tt := idade_imp
				var pp := Vector3(x + cos(a) * 0.6 * tt, gi + 1.5 * tt - 4.9 * tt * tt, z + sin(a) * 0.6 * tt)
				if pp.y > gi:
					pe(SOLIDO, GOTA, pp, Vector3(cos(a) * 0.6, 1.5 - 9.8 * tt, sin(a) * 0.6) * 0.02, 0.02, 0.0, c, AGUA * 1.2, 1.0)
	# marola na base: anéis que abrem devagar no pé da cortina
	for i in 3:
		var ph := fposmod(T * 0.6 + i / 3.0, 1.0)
		pt(ADD, MAROLA, Vector3(p.x + (hh(i, 234) - 0.5) * larg * 0.6, g + 0.025, p.z + 0.2), 0.5 + 1.3 * eo(ph), ph, 235.0 + i, 0.0, Color(0.42, 0.54, 0.64), 0.6)
	if k < 0:
		pe(SOLIDO, GOTA, Vector3(p.x, yb, p.z), Vector3(0, -0.3, 0), 0.22, 0.0, 3.0, AGUA, 1.05)
		for j in 6:
			pe(SOLIDO, GOTA, Vector3(p.x + (hh(j, 241) - 0.5) * larg * 0.6, yb + 0.4 + j * 0.25, p.z), Vector3(0, -0.12, 0), 0.07, 0.0, j, AGUA, 1.0)
	else:
		var t := k / 60.0
		for i in 26:
			var vida := 0.45 + 0.35 * hh(i, 251)
			if t > vida:
				continue
			var a := hh(i, 252) * TAU
			var v0 := Vector3(cos(a) * (1.2 + 1.8 * hh(i, 253)), 2.2 + 2.2 * hh(i, 254), sin(a) * (1.0 + 1.2 * hh(i, 253)))
			var pp := Vector3(p.x, g + 0.05, p.z) + v0 * t + Vector3(0, -4.9 * t * t, 0)
			if pp.y < h(pp.x, pp.z):
				continue
			pe(SOLIDO, GOTA, pp, (v0 + Vector3(0, -9.8 * t, 0)) * 0.025, 0.045, 0.0, i, AGUA * 1.15, 1.0)
		if k < 26:
			pt(ADD, ANEL_CHAO, Vector3(p.x, g + 0.03, p.z), 0.4 + 3.2 * eo(k / 12.0), k / 12.0, 51.0, 0.0, AGUA, 1.0)
		marca(e, "ondas", p, 1.8, 4, {"prog": 1.0 - cl((k - 60) / 80.0), "tempo": T, "cor": AGUA * 0.8})
		luz(p + Vector3(0, 0.5, 0), Color(0.65, 0.8, 0.95), 1.4 * jorro, 2.6)

# ------------------------------------------------------------------ (h) morte de inimigo
# {alvo: Node3D, altura}
func _fx_morte(e: Dictionary, k: int) -> void:
	var alvo: Node3D = e["alvo"]
	var base := alvo.global_position
	var alt: float = e["altura"]
	var prog := 0.0
	var dz: float = float(e.get("dissolve", 56))      # r1: o Guarda some em 30 quadros por erosão de ruído
	if k >= 2 and k < 14:
		prog = 0.22 * eo((k - 2) / 12.0)
	elif k >= 14:
		prog = 0.25 + 0.75 * pow(cl((k - 14) / dz), 1.25)
	if k < 18 + int(dz):
		desfazer(alvo, {"prog": prog, "clarao_k": 0.0, "base_y": base.y, "altura": alt, "brasa": MAGENTA})
		if not e.get("sem_pulo", false):
			var sq := exp(-k / 3.5) * cos(k * 0.9)
			var afunda := 1.0 - 0.15 * cl((k - 14) / dz)
			escalar(alvo, Vector3(1.0 + 0.12 * sq, (1.0 - 0.16 * sq) * afunda, 1.0 + 0.12 * sq))
	else:
		esconder(alvo)
	var hf := base.y + alt * (1.0 - cl((k - 14) / float(e.get("dissolve", 56))))
	if k < 3:
		pt(SOLIDO, ESTRELA, base + Vector3(0, 0.5, 0), [1.0, 0.7, 0.4][k], k / 3.0, 61.0, 0.5, Color(1.0, 0.8, 0.9), 1.3)
	if k < 16:
		pt(SOLIDO, ANEL, base + Vector3(0, 0.5, 0), 0.4 + 1.4 * eo(k / 16.0), k / 16.0, 62.0, 0.0, MAGENTA, 1.1)
	# peças: lascas de tinta que se soltam na frente do desfazer, caem e quicam
	for i in 18:
		var b := 14.0 + i * 3.0
		var t := (float(k) - b) / 60.0
		if t < 0.0 or t > 0.95:
			continue
		var ang := hh(i, 271) * TAU
		var hb := base.y + alt * (1.0 - cl((b - 14.0) / 56.0)) * 0.9
		var p0 := Vector3(base.x + cos(ang) * 0.22, hb, base.z + sin(ang) * 0.22)
		var v0 := Vector3(cos(ang), 0, sin(ang)) * (0.8 + 1.4 * hh(i, 272)) + Vector3(0, 1.4 + 1.6 * hh(i, 273), 0)
		var pp := _voo(p0, v0, t, 9.8, 0.3)
		var forma := LASCA if i % 3 != 0 else TINTA
		pt(SOLIDO, forma, pp, 0.08 + 0.07 * hh(i, 274), cl((t - 0.45) / 0.5), hh(i, 275), t * 10.0 + i, TINTA_COR if forma == LASCA else MAGENTA, 1.0)
	# fuligem que sobe e se come
	for i in 16:
		var b := 10.0 + i * 3.5
		var t := (float(k) - b) / 60.0
		if t < 0.0 or t > 1.1:
			continue
		var hb := base.y + alt * (1.0 - cl((b - 14.0) / 56.0)) * 0.85
		var pp := Vector3(base.x + (hh(i, 281) - 0.5) * 0.4 + sin(t * 3.0 + i) * 0.1, hb + 0.55 * t, base.z + (hh(i, 282) - 0.5) * 0.4)
		pt(SOLIDO, TINTA, pp, 0.2 + 0.35 * eo(t), cl(t / 1.1), hh(i, 283) + 9.0, 0.0, MAGENTA * 0.75, 1.0)
	for i in 24:
		var b := 12.0 + i * 2.0
		var t := (float(k) - b) / 60.0
		if t < 0.0 or t > 0.8:
			continue
		var pp := Vector3(base.x + (hh(i, 291) - 0.5) * 0.5 + sin(t * 5.0 + i) * 0.1, hf + 0.8 * t, base.z + (hh(i, 292) - 0.5) * 0.5)
		pt(ADD, MOTE, pp, 0.07 * (1.0 - t / 0.8), t / 0.8, hh(i, 293), 0.0, MAGENTA, 1.4)
	marca(e, "mancha", base, 1.1, 2, {"prog": eo((k - 2) / 10.0), "idade": cl(k / 80.0), "some": cl((k - 85) / 60.0), "cor2": MAGENTA})
	luz(base + Vector3(0, 0.5, 0), MAGENTA, 1.2 if k < 3 else 1.2 * (1.0 - cl((k - 10) / 64.0)), 2.8)

# ------------------------------------------------------------------ (v3 integração) gancho da cena
# {fn: Callable(k)}: a cena desenha partículas e fitas próprias DENTRO do passo (poeira do knockback, respingos na
# poça, a linha do Prumo), com as mesmas formas e pools; dura enquanto 'dur' deixar.
func _fx_cb(e: Dictionary, k: int) -> void:
	(e["fn"] as Callable).call(k)

# ================================================================== v3 COMBATE: GELO, HABILIDADES E JUICE
# Todos ancorados: o que é do corpo lê o nó/osso vivo a cada quadro ("no", "alvo"); o que é do chão usa a altura
# do chão (h) no ponto; projéteis saem do osso da arma (a cena atualiza "de" enquanto puxa).

# estilhas de gelo: lascas que voam num cone e quicam no chão, estrela fria e motes de neve
func _estilhas_gelo(p: Vector3, dir: Vector3, k: int, n: int, forca: float, s0 := 0) -> void:
	if k < 0:
		return
	if k < 3:
		pt(SOLIDO, ESTRELA, p, [0.55, 0.4, 0.22][k] * forca, k / 3.0, 811.0 + s0, 0.3, GELO_CLARO, 1.35)
		pt(ADD, HALO, p, 0.7 * forca, 0.0, 0.0, 0.0, GELO, 0.5 * (1.0 - k / 3.0))
	if k < 10:
		pt(ADD, ANEL, p, (0.25 + 0.9 * eo(k / 10.0)) * forca, k / 10.0, 812.0, 0.0, GELO_CLARO, 1.1)
	var t := k / 60.0
	for i in n:
		var vida := 26.0 + 16.0 * hh(i + s0, 821)
		if k >= vida:
			continue
		var dv := (dir * 0.6 + Vector3(hh(i + s0, 822) - 0.5, 0.5 + hh(i + s0, 823) * 0.8, hh(i + s0, 824) - 0.5)).normalized()
		var v0 := dv * (2.0 + 2.6 * hh(i + s0, 825)) * forca
		var pp := p + v0 * t + Vector3(0, -4.9 * t * t, 0)
		var g := h(pp.x, pp.z) + 0.02
		pp.y = maxf(pp.y, g)
		var cor := GELO.lerp(GELO_CLARO, hh(i + s0, 826))
		pt(SOLIDO, LASCA, pp, (0.05 + 0.06 * hh(i + s0, 827)) * forca * (1.0 - 0.5 * k / vida), k / vida, hh(i + s0, 828), t * 14.0 + i, cor, 1.1)
	for i in 6:
		var ph := cl(k / 40.0 + hh(i + s0, 829) * 0.2)
		if ph >= 1.0:
			continue
		var pp2 := p + Vector3((hh(i + s0, 830) - 0.5) * 0.8, 0.1 + ph * 0.6, (hh(i + s0, 831) - 0.5) * 0.8)
		pt(ADD, MOTE, pp2, 0.06 * (1.0 - ph), ph, hh(i, 832), 0.0, GELO_CLARO, 1.2)

# espinhos de gelo que crescem do chão em volta de um ponto (cristais para cima)
func _espinhos_gelo(c: Vector3, R: float, n: int, cresce: float, some: float, s0: int) -> void:
	if cresce <= 0.0 or some >= 1.0:
		return
	for i in n:
		var ang := hh(i + s0, 841) * TAU
		var rr := R * (0.55 + 0.5 * hh(i + s0, 842))
		var b := c + Vector3(cos(ang) * rr, 0, sin(ang) * rr)
		b.y = h(b.x, b.z)
		var alt := (0.12 + 0.22 * hh(i + s0, 843)) * eo(cl(cresce * 1.3 - hh(i + s0, 844) * 0.3)) * (1.0 - some)
		if alt < 0.01:
			continue
		var inc := Vector3(cos(ang), 0, sin(ang)) * 0.35 * alt
		var eixo := (Vector3.UP * alt + inc) * 0.5
		pe(SOLIDO, RISCO, b + eixo, eixo, 0.05 + 0.03 * hh(i + s0, 845), 0.0, hh(i + s0, 846), GELO.lerp(GELO_CLARO, 0.4 * hh(i, 847)), 1.15)

# ------------------------------------------------------------------ FLECHA DE GELO no ALIADO: CASCA DE GELO
# {de: arco (a cena atualiza enquanto puxa), alvo: aliado, alt, dur_casca: quadros até derreter (3 s = 180),
#  choques: [k...] quadros em que a casca absorveu um raio, choque_de: de onde o raio veio, rachar: 0..1}
func _fx_gelo(e: Dictionary, k: int) -> void:
	var alvo: Node3D = e["alvo"]
	var hit := alvo.global_position + Vector3(0, float(e["alt"]), 0)
	var de: Vector3 = e["de"]
	var voo := float(e["voo"])
	var ks := float(k) + voo
	var dirv := (hit - de).normalized()
	if k < 0:
		var fl := _flecha_no(e)
		if ks < 0.0:
			var ten := eo(cl((ks + float(e["puxar"])) / float(e["puxar"])) / 0.8)
			var nock := de - dirv * (0.04 + 0.4 * ten)
			fl.global_position = nock + dirv * 0.32
			fl.look_at(fl.global_position + dirv, Vector3.UP)
			var tip := nock + dirv * 0.74
			# a ponta congela: cristal que cresce e motes de geada puxados para a ponta
			pt(SOLIDO, ESTRELA, tip, 0.06 + 0.12 * ten, 0.2, 851.0, ks * 0.2, GELO_CLARO, 1.25)
			for i in 6:
				var ang := hh(i, 852) * TAU
				var ph := fposmod(ten * 1.4 + hh(i, 853), 1.0)
				pt(ADD, MOTE, tip + Vector3(cos(ang), sin(ang * 1.3) * 0.6, sin(ang)) * (1.0 - ph) * 0.4, 0.05, ph, hh(i, 854), 0.0, GELO_CLARO, 1.1)
			pt(ADD, HALO, tip, 0.35 * ten, 0.0, 0.0, 0.0, GELO, 0.5 * ten)
			luz(tip, GELO, 0.5 + 0.8 * ten, 1.8)
			if _sem_arco:
				_nos_usados.erase("%d:flecha" % e["id"])
			return
		var t := cl(ks / voo)
		var pos := arco(de, hit, 0.12, t)
		var prox := arco(de, hit, 0.12, minf(t + 0.05, 1.0))
		var vd := (prox - pos).normalized()
		fl.global_position = pos - vd * 0.4
		fl.look_at(pos + vd, Vector3.UP)
		var pts := []; var L := []
		for j in 10:
			var tj := maxf(t - j * 0.06, 0.0)
			pts.append(arco(de, hit, 0.12, tj) - vd * 0.3); L.append(0.06 * (1.0 - j / 10.0) + 0.008)
		fita(SOLIDO, D_RASTRO, pts, L, GELO, 1.15, 0.0, 0.3)
		for j in 6:
			var tj := maxf(t - 0.05 - j * 0.07, 0.0)
			pt(ADD, MOTE, arco(de, hit, 0.12, tj) + Vector3(0, -0.03 * j, 0), 0.06, j / 6.0, hh(j, 855), 0.0, GELO_CLARO, 1.2)
		luz(pos, GELO, 1.0, 2.0)
		return
	_nos_usados.erase("%d:flecha" % e["id"])
	var t_end := float(e.get("dur_casca", 180))
	var derrete := cl((k - t_end) / 24.0)
	if derrete >= 1.0:
		return
	# impacto: estoura em estilhas e o gelo cresce sobre o corpo
	_estilhas_gelo(hit, -dirv, k, 12, 0.9, 7)
	var choque := 0.0
	var kk_ch := -1
	for ck in e.get("choques", []):
		var kk := k - int(ck)
		if kk >= 0 and kk < 28:
			choque = maxf(choque, eo(kk / 3.0) * (1.0 - cl((kk - 14) / 14.0)))
			kk_ch = kk
	var trem: float = exp(-k / 8.0) + choque * 0.6
	var rachar: float = float(e.get("rachar", 0.0))
	cristalizar(alvo, {"centro": hit, "cobre": eo(k / 8.0) * 1.15, "choque_v": choque, "rachar": maxf(rachar, derrete * 0.6), "derrete": derrete,
		"opaco": 0.0, "tempo": k / 60.0, "espessura": 0.045, "tremor": trem})
	var sq := exp(-k / 6.0) * cos(k * 0.8)
	escalar(alvo, Vector3(1.0 + 0.08 * sq, 1.0 - 0.1 * sq, 1.0 + 0.08 * sq))
	var ab := alvo.global_position
	_espinhos_gelo(ab, 0.45, 9, k / 10.0, derrete, int(e["id"]))
	marca(e, "geada", ab, 0.8, 9, {"prog": eo(k / 10.0), "idade": derrete, "some": derrete, "cor": GELO * 0.9, "cor2": GELO_CLARO, "tempo": k / 60.0})
	_nos["%d:geada" % e["id"]].global_position = ab
	circulo(e, "selo", ab, float(e.get("selo_R", 0.9)), "gelo", Color(0.62, 0.9, 1.0), Color(0.3, 0.6, 1.0), float(k - 2), float(k) - t_end + 6.0,
		{"dur_in": 12.0, "dur_out": 20.0, "luz": 0.6, "faiscas": 8, "forca": 0.7 + 1.4 * choque, "giro": Vector3(0.05, -0.03, 0.1), "fundo": 0.04})
	# respiração fria: motes que sobem da casca
	for i in 6:
		var ph := fposmod(k / 50.0 + hh(i, 861), 1.0)
		var ang := hh(i, 862) * TAU
		pt(ADD, MOTE, ab + Vector3(cos(ang) * 0.3, 0.2 + ph * 1.1, sin(ang) * 0.3), 0.045 * (1.0 - ph) * (1.0 - derrete), ph, hh(i, 863), 0.0, GELO_CLARO, 1.0)
	# o raio bate e é absorvido: faíscas presas no gelo, anel, a casca acende
	if choque > 0.0:
		var src: Vector3 = e.get("choque_de", hit + Vector3(1.6, 0.6, -1.0))
		if kk_ch < 24 and kk_ch % 3 != 2:
			raio(src, hit + Vector3(0, 0.1, 0), kk_ch / 2 * 13 + 5, 0.05, ELET, 1.1, 1, 0.25)
		if kk_ch < 10:
			pt(ADD, ANEL, hit, 0.5 + 1.2 * eo(kk_ch / 10.0), kk_ch / 10.0, 864.0, 0.0, GELO_CLARO, 1.3)
		pt(ADD, HALO, hit, 0.9, 0.0, 0.0, 0.0, GELO, 0.4 * choque)
		luz(hit, GELO_CLARO, 2.2 * choque, 3.2)
	# derretendo: gotas que pingam
	if derrete > 0.0:
		for i in 8:
			var ph2 := fposmod(k / 14.0 + hh(i, 865), 1.0)
			var ang2 := hh(i, 866) * TAU
			var pq := ab + Vector3(cos(ang2) * 0.25, 0.7 * (1.0 - ph2), sin(ang2) * 0.25)
			pe(SOLIDO, GOTA, pq, Vector3(0, -0.04, 0), 0.04, 0.0, float(i), AGUA, 1.0)
	luz(hit, GELO, 1.4 * (1.0 - cl(k / 12.0)) + 0.4 * (1.0 - derrete), 2.6)

# ------------------------------------------------------------------ CONGELADO: bloco de gelo no inimigo
# {alvo, dura (quadros congelado), alt, estilhaco_k: quadro em que quebrou (a cena preenche)}
func _fx_congela(e: Dictionary, k: int) -> void:
	var alvo: Node3D = e["alvo"]
	if not is_instance_valid(alvo) or not alvo.visible:
		return
	var dur := float(e["dura"])
	var ek := int(e.get("estilhaco_k", -1))
	if ek >= 0 and k >= ek:
		return
	var derrete := cl((k - dur) / 18.0)
	if derrete >= 1.0:
		return
	var ab := alvo.global_position
	var alt := float(e.get("alt", 1.0))
	var c := ab + Vector3(0, alt * 0.5, 0)
	cristalizar(alvo, {"centro": c, "cobre": eo(k / 7.0) * 1.5, "choque_v": 0.0, "rachar": 0.25 + 0.6 * cl(k / dur) + derrete * 0.4, "derrete": derrete,
		"opaco": 1.0, "tempo": k / 60.0, "espessura": 0.03 * (1.0 + 0.3 * alt), "tremor": exp(-k / 5.0)})
	if k < 4:
		clarear(alvo, 0.9 - 0.2 * k, GELO_CLARO)
	_espinhos_gelo(ab, 0.42 + 0.1 * alt, 10, k / 8.0, derrete, int(e["id"]) + 3)
	marca(e, "base", ab, 0.75 + 0.15 * alt, 9, {"prog": eo(k / 8.0), "idade": 0.3, "some": derrete, "cor": GELO * 0.85, "cor2": GELO_CLARO, "tempo": k / 60.0})
	_nos["%d:base" % e["id"]].global_position = ab
	# névoa fria que escorre do bloco
	for i in 5:
		var ph := fposmod(k / 70.0 + hh(i, 871), 1.0)
		var ang := hh(i, 872) * TAU
		var pp := ab + Vector3(cos(ang) * (0.3 + 0.5 * ph), 0.12 + 0.1 * sin(ph * PI), sin(ang) * (0.3 + 0.5 * ph))
		pt(VEU, SOPRO, pp, 0.3 + 0.3 * ph, ph * 0.9, hh(i, 873) + 5.0, 0.0, Color(0.75, 0.88, 1.0), 0.7 * (1.0 - derrete))
	if k < 12:
		_estilhas_gelo(c, Vector3.UP, k, 6, 0.6, 31)
	luz(c, GELO, 0.9 * (1.0 - derrete), 2.0)

# ------------------------------------------------------------------ ESTILHAÇO: o congelado quebra (Gelo + Estalo)
# {p: centro, R: raio das lascas}
func _fx_estilhaco(e: Dictionary, k: int) -> void:
	var p: Vector3 = e["p"]
	var R := float(e.get("R", 2.0))
	_estilhas_gelo(p, Vector3.UP, k, 26, 1.0 + 0.3 * R, 51)
	if k < 3:
		pt(SOLIDO, ESTRELA, p, [1.4, 1.0, 0.55][k], k / 3.0, 881.0, 0.0, Color(1, 1, 1), 1.4)
	if k < 14:
		var g := p; g.y = h(g.x, g.z)
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.05, 0), R * 1.3 * (0.3 + eo(k / 14.0)), k / 14.0, 882.0, 0.0, GELO_CLARO, 1.5)
		pt(ADD, ANEL, p, R * (0.3 + eo(k / 14.0)), k / 14.0, 883.0, 0.0, ELET, 1.2)
	if k < 8 and k % 2 == 0:
		for j in 3:
			var a := hh(j, 884 + k) * TAU
			raio(p, p + Vector3(cos(a), 0.2 * (hh(j, 885) - 0.5), sin(a)) * R * 0.6, k * 5 + j, 0.035, ELET, 1.1, 0, 0.3)
	var g2 := p; g2.y = h(g2.x, g2.z)
	marca(e, "gelo", g2, R * 0.6, 9, {"prog": eo(k / 6.0), "idade": 0.2, "some": cl((k - 40) / 40.0), "cor": GELO * 0.9, "cor2": GELO_CLARO, "tempo": k / 60.0})
	distorcer(e, "dist", p, 3.0, 0, cl(k / 14.0), 0.025)
	luz(p, GELO_CLARO, 4.0 * pow(1.0 - cl(k / 16.0), 2.0), 4.0)

# ------------------------------------------------------------------ VAPOR: Gelo + Brasa (nuvem que esconde e escalda)
# {p, R, dur}
func _fx_vapor(e: Dictionary, k: int) -> void:
	var p: Vector3 = e["p"]
	var R := float(e.get("R", 2.0))
	var dur := float(e["dur"])
	var a := cl(k / 10.0) * cl((dur - k) / 40.0)
	for i in 16:
		var ang := hh(i, 891) * TAU + k * 0.004
		var r := sqrt(hh(i, 892)) * R * (0.5 + 0.5 * cl(k / 20.0))
		var pp := p + Vector3(cos(ang) * r, 0.2 + 0.9 * hh(i, 893) + 0.003 * k, sin(ang) * r)
		pt(VEU, SOPRO, pp, (0.6 + 0.5 * hh(i, 894)) * (1.0 + 0.003 * k), cl(k / dur) * 0.8, hh(i, 895) + 9.0, 0.0, Color(0.88, 0.92, 0.96), a)
	if k < 12:
		pt(ADD, ANEL, p + Vector3(0, 0.3, 0), R * (0.3 + eo(k / 12.0)), k / 12.0, 896.0, 0.0, Color(1.0, 0.9, 0.8), 1.0)

# ------------------------------------------------------------------ GELO NO CHÃO (a poça congelada, a investida gelada)
# {p, R, dura}
func _fx_gelo_chao(e: Dictionary, k: int) -> void:
	var p: Vector3 = e["p"]
	var R := float(e.get("R", 1.5))
	var dur := float(e["dura"])
	var some := cl((k - dur) / 30.0)
	if some >= 1.0:
		return
	var g := p; g.y = maxf(h(g.x, g.z), float(e.get("y_min", -99.0)))
	marca(e, "gelo", g, R, 9, {"prog": eo(k / 12.0), "idade": cl(k / dur) * 0.6, "some": some, "cor": GELO * 0.82, "cor2": GELO_CLARO, "tempo": k / 60.0})
	_espinhos_gelo(g, R * 0.95, int(6 + 4 * R), k / 14.0, some, int(e["id"]))
	for i in 5:
		var ph := fposmod(k / 80.0 + hh(i, 901), 1.0)
		var ang := hh(i, 902) * TAU
		var rr := sqrt(hh(i, 903)) * R
		pt(ADD, MOTE, g + Vector3(cos(ang) * rr, 0.05 + ph * 0.5, sin(ang) * rr), 0.04 * (1.0 - ph) * (1.0 - some), ph, hh(i, 904), 0.0, GELO_CLARO, 1.0)
	if k < 10:
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.04, 0), R * 2.0 * (0.3 + eo(k / 10.0)), k / 10.0, 905.0, 0.0, GELO_CLARO, 1.2)

# ------------------------------------------------------------------ INVESTIDA do Cavaleiro (segue o corpo)
# {no: herói, dir, dur}
func _fx_investida(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	var D: Vector3 = e["dir"]; D.y = 0.0; D = D.normalized()
	var dur := int(e["dur"])
	var H := b.global_position
	var lado := Vector3.UP.cross(D).normalized()
	if k < 0:
		_poeira(H, k + int(e["pre"]), 3, 0.3, 0.22, 40.0, 911, -D, 0.9)
		return
	if k < dur:
		for j in 8:
			var off := lado * (hh(j, 912) - 0.5) * 0.9 + Vector3(0, 0.15 + hh(j, 913) * 0.9, 0)
			var ph := fposmod(k * 0.25 + hh(j, 914), 1.0)
			pe(SOLIDO, RISCO, H + off - D * (0.3 + 1.2 * ph), D * (0.25 + 0.15 * hh(j, 915)), 0.016, ph, j, Color(0.92, 0.88, 0.8), 1.1)
		# escudo à frente: brilho e cunha de ar
		var pe_ := H + D * 0.45 + Vector3(0, 0.55, 0)
		pt(SOLIDO, CRESCENTE, pe_ + D * 0.1, 0.7, cl(k / float(dur)) * 0.5, 916.0, rot_tela(D), Color(0.95, 0.9, 0.8), 1.1)
		pt(ADD, HALO, pe_, 0.6, 0.0, 0.0, 0.0, Color(1.0, 0.85, 0.55), 0.35)
		luz(pe_, Color(1.0, 0.8, 0.55), 1.2, 2.4)
		if k % 2 == 0:
			var pf := H - D * 0.2; pf.y = h(pf.x, pf.z) + 0.08
			pt(SOLIDO, SOPRO, pf + lado * (hh(k, 917) - 0.5) * 0.4, 0.22, 0.2, hh(k, 918) + 2.0, 0.0, POEIRA, 1.0)
	elif k < dur + 24:
		_poeira(H + D * 0.4, k - dur, 8, 0.9, 0.36, 50.0, 919, D, 1.2)

# ------------------------------------------------------------------ GRITO DE GUERRA (provocar) do Cavaleiro
# {no: herói, R, dur (armadura)}
func _fx_grito(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	var H := b.global_position
	var R := float(e.get("R", 6.0))
	var dur := int(e["dur"])
	var peito := H + Vector3(0, 0.8, 0)
	if k < 0:
		pt(ADD, HALO, peito, 0.4 * cl(1.0 + k / float(e["pre"])), 0.0, 0.0, 0.0, Color(1.0, 0.45, 0.25), 0.6)
		return
	for j in 3:
		var kj := k - j * 5
		if kj >= 0 and kj < 22:
			var u := eo(kj / 22.0)
			var g := H; g.y = h(g.x, g.z)
			pt(ADD, ANEL_CHAO, g + Vector3(0, 0.05, 0), R * 1.1 * (0.15 + 0.85 * u), kj / 22.0, 921.0 + j, 0.0, Color(1.0, 0.55, 0.3) if j != 1 else Color(1.0, 0.85, 0.5), 1.0)
			pt(ADD, ANEL, peito, R * 0.35 * (0.2 + u), kj / 22.0, 924.0 + j, 0.0, Color(1.0, 0.7, 0.4), 0.8)
	if k < 3:
		pt(SOLIDO, ESTRELA, peito, [0.9, 0.65, 0.35][k], k / 3.0, 927.0, 0.0, Color(1.0, 0.75, 0.45), 1.3)
	if k < 16:
		marca(e, "choque", H, R * 0.5, 0, {"prog": eo(k / 14.0), "idade": cl(k / 16.0), "cor": Color(0.5, 0.46, 0.42), "setor": -1.0})
	# armadura: brasas que sobem e um contorno quente que pulsa enquanto durar
	if k < dur:
		var fim := cl((k - dur + 30) / 30.0)
		for i in 8:
			var ph := fposmod(k / 40.0 + hh(i, 928), 1.0)
			var ang := hh(i, 929) * TAU + k * 0.03
			pt(ADD, MOTE, H + Vector3(cos(ang) * 0.4, 0.1 + ph * 1.3, sin(ang) * 0.4), 0.06 * (1.0 - ph) * (1.0 - fim), ph, hh(i, 930), 0.0, Color(1.0, 0.6, 0.3), 1.3)
		clarear(b, 0.18 + 0.1 * sin(k * 0.3), Color(1.0, 0.55, 0.25))
		luz(peito, Color(1.0, 0.55, 0.3), 0.8 * (1.0 - fim), 2.2)
	luz(peito, Color(1.0, 0.6, 0.35), 3.0 * pow(1.0 - cl(k / 14.0), 2.0), 5.0)

# ------------------------------------------------------------------ CHUVA DE FLECHAS (Arqueira, depois do salto)
# {de: arco no salto, centro, R, quedas: [[k, Vector3 ponto no chão]...], alvo_cor}
func _fx_chuva(e: Dictionary, k: int) -> void:
	var c: Vector3 = e["centro"]
	var R := float(e["R"])
	var quedas: Array = e["quedas"]
	var ult := int(quedas[-1][0]) if quedas.size() > 0 else 0
	# a área no chão (telegrafia curta) até a última flecha
	marca(e, "area", c, R, 6, {"prog": eo(cl((k + int(e["pre"])) / float(int(e["pre"]) + ult))), "idade": cl((k - ult) / 20.0), "cor": Color(0.55, 0.9, 1.0)})
	_nos["%d:area" % e["id"]].global_position = c
	# as flechas sobem do arco
	var de: Vector3 = e["de"]
	if k < 0 and k > -14:
		for j in 3:
			var u := cl((k + 14 - j * 3) / 8.0)
			if u > 0.0 and u < 1.0:
				pe(SOLIDO, RISCO, de + Vector3(0, 3.0 * u, 0) + Vector3(0.1 * j, 0, 0), Vector3(0, 0.35, 0), 0.02, 0.0, j, PENA, 1.1)
	for i in quedas.size():
		var kq := k - int(quedas[i][0])
		var p: Vector3 = quedas[i][1]
		if kq < -10 or kq > 50:
			continue
		if kq < 0:
			var u := cl((kq + 10) / 10.0)
			var pp := p + Vector3(0.6, 6.0, 0.2) * (1.0 - u * u)
			pe(SOLIDO, RISCO, pp, Vector3(-0.05, -0.25, -0.015), 0.025, 0.0, i, PENA, 1.2)
			pe(ADD, RISCO, pp + Vector3(0.03, 0.4, 0.01), Vector3(-0.03, -0.25, -0.01), 0.012, 0.3, i, Color(0.7, 0.9, 1.0), 0.6)
			continue
		# cravada: haste curta no chão, estrela, poeira e faíscas
		var g := p; g.y = h(g.x, g.z)
		pe(SOLIDO, RISCO, g + Vector3(0.05, 0.18, 0.02), Vector3(0.05, 0.18, 0.02), 0.022, cl((kq - 30) / 20.0), i, MADEIRA * 1.3, 1.0)
		if kq < 3:
			pt(SOLIDO, ESTRELA, g + Vector3(0, 0.1, 0), [0.4, 0.28, 0.15][kq], kq / 3.0, 931.0 + i, 0.0, Color(1.0, 0.92, 0.75), 1.3)
		_poeira(g, kq, 3, 0.3, 0.22, 30.0, 932 + i * 3)
		_faiscas(g + Vector3(0, 0.05, 0), Vector3.UP, kq, 3, 2.5, FAGULHA, 0.02, 933 + i, 1.6, 8.0)
		luz(g + Vector3(0, 0.3, 0), Color(1.0, 0.85, 0.6), 0.8 * pow(1.0 - cl(kq / 8.0), 2.0), 1.6)

# ------------------------------------------------------------------ CORRENTE EM CADEIA (Maga)
# {ponta_fn: Callable -> Vector3 (cristal), saltos: [Node3D...] em ordem, passo: quadros entre saltos}
func _fx_cadeia(e: Dictionary, k: int) -> void:
	var tip: Vector3 = (e["ponta_fn"] as Callable).call(f_atual) if e.has("ponta_fn") else e["ponta"]
	var saltos: Array = e["saltos"]
	var passo := int(e.get("passo", 5))
	if k < 0:
		var carga := cl(1.0 + float(k) / int(e["pre"]))
		pt(SOLIDO, ESTRELA, tip, 0.1 + 0.25 * carga, 0.0, 941.0, k * 0.4, ELET, 1.3)
		pt(ADD, HALO, tip, 0.3 + 0.5 * carga, 0.0, 0.0, 0.0, ELET, 0.6 * carga)
		for j in 2:
			var a2 := hh(k / 2, j + 942) * TAU
			raio(tip, tip + Vector3(cos(a2), hh(k / 2, j + 943) - 0.5, sin(a2)) * 0.35, k / 2 * 5 + j, 0.02, ELET, 1.0, 0, 0.3)
		luz(tip, ELET_LUZ, 1.8 * carga, 3.0)
		return
	var ant := tip
	for i in saltos.size():
		var o: Node3D = saltos[i]
		if not is_instance_valid(o):
			break
		var ki := k - passo * i
		var tq := o.global_position + Vector3(0, 0.55, 0)
		var larg := 0.09 * pow(0.82, i)
		if ki >= 0 and ki < 14 and ki % 3 != 2:
			raio(ant, tq, ki / 2 * 11 + i * 7, larg * (1.0 - ki / 16.0), ELET, 1.25, 2, 0.22, 0.2)
		if ki >= 0 and ki < 3:
			pt(SOLIDO, ESTRELA, tq, [0.75, 0.5, 0.28][ki] * pow(0.9, i), ki / 3.0, 944.0 + i, 0.2, ELET, 1.35)
			pt(ADD, ANEL, tq, 0.3 + 0.6 * ki, ki / 3.0, 945.0 + i, 0.0, ELET, 1.2)
		if ki >= 0 and ki < 2:
			clarear(o, 1.0, ELET)
		_faiscas(tq, Vector3.UP * 0.5, ki, 6, 3.5, ELET, 0.026, 946 + i * 9, 2.2, 10.0)
		if ki >= 0:
			luz(tq, ELET_LUZ, 3.0 * pow(1.0 - cl(ki / 12.0), 2.0), 3.2)
		ant = tq

# ------------------------------------------------------------------ LAMPEJO (Maga): teleporte curto que deixa uma faísca
# {de, para, k_exp: quadro da explosão da faísca, R}
func _fx_lampejo(e: Dictionary, k: int) -> void:
	var de: Vector3 = e["de"]
	var para: Vector3 = e["para"]
	var ke := int(e["k_exp"])
	var R := float(e.get("R", 1.4))
	var c0 := de + Vector3(0, 0.6, 0)
	var c1 := para + Vector3(0, 0.6, 0)
	if k < 0:
		pt(ADD, HALO, c0, 0.5 * cl(1.0 + k / float(e["pre"])), 0.0, 0.0, 0.0, ELET, 0.7)
		return
	if k < 5:
		# o rastro do salto: raio fino e riscos entre a origem e o destino
		raio(c0, c1, k * 7 + 1, 0.06 * (1.0 - k / 5.0), ELET, 1.3, 1, 0.12)
		for j in 6:
			var u := hh(j, 951)
			pe(ADD, RISCO, c0.lerp(c1, u) + Vector3(0, (hh(j, 952) - 0.5) * 0.6, 0), (c1 - c0).normalized() * 0.3, 0.02, k / 5.0, j, ELET, 1.1)
	if k < 3:
		pt(SOLIDO, ESTRELA, c1, [0.8, 0.55, 0.3][k], k / 3.0, 953.0, 0.4, Color(0.8, 0.97, 1.0), 1.35)
		pt(SOLIDO, ESTRELA, c0, [0.6, 0.4, 0.2][k], k / 3.0, 954.0, 0.1, ELET, 1.3)
	if k < 10:
		pt(ADD, ANEL, c1, 0.3 + 0.9 * eo(k / 10.0), k / 10.0, 955.0, 0.0, ELET, 1.2)
	_faiscas(c1, Vector3.UP * 0.3, k, 8, 3.0, ELET, 0.025, 956, 2.4, 10.0)
	# a faísca deixada: uma esfera crepitante que pulsa cada vez mais rápido e estoura
	if k < ke:
		var u2 := cl(k / float(ke))
		var pulso := 0.5 + 0.5 * sin(k * (0.4 + 1.2 * u2))
		var g := de; g.y = h(g.x, g.z)
		var cm := g + Vector3(0, 0.35, 0)
		pt(SOLIDO, ESTRELA, cm, 0.12 + 0.12 * pulso, 0.1, 957.0, k * 0.3, ELET, 1.3)
		pt(ADD, HALO, cm, 0.5 + 0.3 * pulso, 0.0, 0.0, 0.0, ELET, 0.5)
		if k % 3 == 0:
			var a := hh(k, 958) * TAU
			raio(cm, cm + Vector3(cos(a), hh(k, 959) - 0.3, sin(a)) * 0.35, k * 3, 0.018, ELET, 1.0, 0, 0.35)
		marca(e, "aviso", g, R, 6, {"prog": eo(u2), "idade": 0.0, "cor": ELET})
		_nos["%d:aviso" % e["id"]].global_position = g
		luz(cm, ELET_LUZ, 0.8 + 0.6 * pulso, 2.0)
	else:
		var kx := k - ke
		var g2 := de; g2.y = h(g2.x, g2.z)
		var cx := g2 + Vector3(0, 0.35, 0)
		if kx < 3:
			pt(SOLIDO, ESTRELA, cx, [1.1, 0.8, 0.45][kx], kx / 3.0, 960.0, 0.0, Color(0.85, 0.98, 1.0), 1.4)
		if kx < 12:
			pt(ADD, ANEL_CHAO, g2 + Vector3(0, 0.05, 0), R * 2.0 * (0.3 + eo(kx / 12.0)), kx / 12.0, 961.0, 0.0, ELET, 1.4)
			if kx % 2 == 0:
				for j in 4:
					var a3 := hh(j, 962 + kx) * TAU
					raio(cx, cx + Vector3(cos(a3), 0.1, sin(a3)) * R, kx * 9 + j, 0.04, ELET, 1.2, 1, 0.3)
		_faiscas(cx, Vector3.UP, kx, 14, 4.5, ELET, 0.03, 963, 2.6, 12.0)
		marca(e, "choque", g2, R * 1.2, 0, {"prog": eo(kx / 12.0), "idade": cl(kx / 15.0), "cor": Color(0.45, 0.5, 0.6), "setor": -1.0})
		luz(cx, ELET_LUZ, 4.0 * pow(1.0 - cl(kx / 14.0), 2.0), 4.0)

# ------------------------------------------------------------------ MARTELO SAGRADO (Clérigo): cai do céu com atraso
# {p: ponto no chão, R}
func _martelo_no(e: Dictionary) -> Node3D:
	return no(e, "martelo", func():
		var raiz := Node3D.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.86, 0.5)
		var mat2 := StandardMaterial3D.new()
		mat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat2.albedo_color = Color(1.0, 0.97, 0.85)
		var cabo := MeshInstance3D.new(); var cm := CylinderMesh.new()
		cm.top_radius = 0.07; cm.bottom_radius = 0.07; cm.height = 1.8; cm.radial_segments = 8
		cabo.mesh = cm; cabo.material_override = mat2; cabo.position = Vector3(0, 1.1, 0)
		raiz.add_child(cabo)
		var cab := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.95, 0.55, 0.55)
		cab.mesh = bm; cab.material_override = mat; cab.position = Vector3(0, 0.28, 0)
		raiz.add_child(cab)
		for sx in [-1.0, 1.0]:
			var faixa := MeshInstance3D.new(); var fm := BoxMesh.new(); fm.size = Vector3(0.08, 0.6, 0.6)
			faixa.mesh = fm; faixa.material_override = mat2; faixa.position = Vector3(0.3 * sx, 0.28, 0)
			raiz.add_child(faixa)
		for mi in raiz.get_children():
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return raiz)

func _fx_martelo(e: Dictionary, k: int) -> void:
	var p: Vector3 = e["p"]
	var g := p; g.y = h(g.x, g.z)
	var R := float(e.get("R", 1.8))
	var pre := int(e["pre"])
	var queda := 12
	circulo(e, "circ", g, R, "sagrado", SAGRADO, Color(1.0, 0.55, 0.2), float(k + pre), float(k - 10), {"dur_in": float(pre) * 0.6, "dur_out": 24.0, "luz": 1.0, "faiscas": 14, "forca": 1.0 + (exp(-k / 6.0) if k >= 0 else 0.0)})
	if k < 0:
		# coluna de luz fina que desce e o martelo que cai acelerando nos últimos quadros
		var u := cl((k + pre) / float(pre))
		var topo := g + Vector3(0, 7.0, 0)
		fita(ADD, D_FEIXE, [topo, g + Vector3(0, 0.05, 0)], [0.12 + 0.3 * u, 0.12 + 0.3 * u], SAGRADO, 0.35 + 0.5 * u, 0.0, 0.2)
		if k >= -queda:
			var t := cl((k + queda) / float(queda))
			var y := 7.0 * (1.0 - t * t)
			var mt := _martelo_no(e)
			mt.global_position = g + Vector3(0, y, 0)
			mt.rotation = Vector3(0.0, float(e["id"]) * 0.7, 0.15 * (1.0 - t))
			for j in 4:
				pe(ADD, RISCO, g + Vector3((hh(j, 971) - 0.5) * 0.8, y + 1.0 + j * 0.4, (hh(j, 972) - 0.5) * 0.8), Vector3(0, 0.6, 0), 0.03, 0.0, j, SAGRADO, 1.0)
			pt(ADD, HALO, g + Vector3(0, y + 0.3, 0), 1.2, 0.0, 0.0, 0.0, SAGRADO, 0.6)
		luz(g + Vector3(0, 0.6, 0), SAGRADO_LUZ, 0.5 + 1.0 * u, R * 2.0)
		return
	# impacto: o martelo crava, a coluna explode em luz, rachas douradas, anel, poeira e detritos
	if k < 22:
		var mt2 := _martelo_no(e)
		mt2.global_position = g + Vector3(0, -0.12 * eo(k / 4.0), 0)
		mt2.scale = Vector3.ONE * (1.0 - cl((k - 12) / 10.0))
	if k < 3:
		pt(SOLIDO, ESTRELA, g + Vector3(0, 0.4, 0), [2.0, 1.4, 0.8][k], k / 3.0, 973.0, 0.785, SAGRADO, 1.4)
	if k < 14:
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.05, 0), R * 2.4 * (0.3 + eo(k / 14.0)), k / 14.0, 974.0, 0.0, SAGRADO, 1.6)
	if k < 26:
		var w := (0.6 + 0.8 * eo(k / 6.0)) * (1.0 - cl(k / 26.0))
		fita(ADD, D_FEIXE, [g + Vector3(0, 7.0, 0), g + Vector3(0, 0.05, 0)], [w, w * 1.3], SAGRADO_LUZ, 1.2 * (1.0 - cl(k / 26.0)), 0.0, 0.2)
	marca(e, "rachas", g, R * 0.9, 1, {"prog": eo(k / 4.0), "calor": cl(1.0 - k / 30.0), "some": cl((k - 70) / 60.0), "cor": ROCHA, "cor2": SAGRADO})
	marca(e, "choque", g, R * 1.5, 0, {"prog": eo(k / 12.0), "idade": cl(k / 15.0), "cor": Color(0.5, 0.46, 0.42), "setor": -1.0})
	_poeira(g, k - 1, 14, R * 1.1, 0.5, 72.0, 975)
	_detritos(g, k, 16, 3.6, 976)
	_faiscas(g + Vector3(0, 0.1, 0), Vector3.UP, k, 14, 5.0, SAGRADO, 0.04, 977, 2.6, 14.0)
	for i in 10:
		var b := 2.0 + hh(i, 978) * 10.0
		var t2 := (float(k) - b) / 60.0
		if t2 < 0.0 or t2 > 1.3:
			continue
		var ang := hh(i, 979) * TAU
		pt(ADD, MOTE, g + Vector3(cos(ang) * R * 0.6 * hh(i, 980), 0.15 + 1.1 * t2, sin(ang) * R * 0.6 * hh(i, 980)), 0.09 * (1.0 - t2 / 1.3), t2 / 1.3, hh(i, 981), 0.0, SAGRADO, 1.3)
	distorcer(e, "dist", g + Vector3(0, 0.5, 0), 6.5, 0, cl(k / 18.0), 0.04)
	luz(g + Vector3(0, 0.8, 0), SAGRADO_LUZ, 5.0 if k < 2 else 3.5 * exp(-k / 10.0), 6.0)

# ------------------------------------------------------------------ RASTRO DA ESQUIVA (fitas na cor do herói)
# {no: herói, cor, dur, hist: [[k, pos]...] (a cena grava a posição a cada quadro)}
func _fx_rastro(e: Dictionary, k: int) -> void:
	var hist: Array = e.get("hist", [])
	if hist.size() < 2:
		return
	var cor: Color = e["cor"]
	var vivos := []
	for q in hist:
		if f_atual - int(q[0]) < 8:
			vivos.append(q)
	if vivos.size() < 2:
		return
	for alt_i in 3:
		var yy: float = [0.3, 0.62, 0.92][alt_i]
		var pts := []; var L := []
		for j in vivos.size():
			var q: Array = vivos[vivos.size() - 1 - j]
			var u := clampf(float(f_atual - int(q[0])) / 8.0, 0.0, 1.0)
			pts.append((q[1] as Vector3) + Vector3(0, yy, 0))
			L.append((0.07 - 0.015 * alt_i) * (1.0 - u) * (1.0 - u))
		fita(ADD, D_RASTRO, pts, L, cor.lerp(Color.WHITE, 0.35), 0.75, 0.0, 0.5 + alt_i * 0.1)
	if k < 6:
		var p0: Vector3 = hist[0][1]
		_poeira(p0, k, 4, 0.4, 0.26, 36.0, 991, (p0 - (hist[-1][1] as Vector3)).normalized(), 0.8)

# ------------------------------------------------------------------ ESQUIVA PERFEITA (o tempo prende o fôlego)
# {no: herói}
func _fx_perfeita(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	var c := b.global_position + Vector3(0, 0.6, 0)
	if k < 3:
		pt(SOLIDO, ESTRELA, c, [1.0, 0.7, 0.4][k], k / 3.0, 995.0, 0.0, Color(0.85, 0.97, 1.0), 1.4)
	if k < 18:
		pt(ADD, ANEL, c, 0.4 + 1.8 * eo(k / 18.0), k / 18.0, 996.0, 0.0, Color(0.7, 0.95, 1.0), 1.3)
		var g := b.global_position; g.y = h(g.x, g.z)
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.05, 0), 3.0 * eo(k / 18.0), k / 18.0, 997.0, 0.0, Color(0.7, 0.95, 1.0), 1.2)
	for i in 10:
		var ph := cl(k / 36.0 + hh(i, 998) * 0.2)
		var ang := hh(i, 999) * TAU
		pt(ADD, MOTE, c + Vector3(cos(ang), (hh(i, 1000) - 0.4) * 0.8, sin(ang)) * (0.3 + 0.7 * ph), 0.07 * (1.0 - ph), ph, hh(i, 1001), 0.0, Color(0.8, 0.97, 1.0), 1.3)
	luz(c, Color(0.75, 0.95, 1.0), 2.5 * pow(1.0 - cl(k / 16.0), 2.0), 3.0)

# ------------------------------------------------------------------ PENDURICALHO ganho (anel e motes na cor da matéria)
# {no: herói, cor}
func _fx_reliquia(e: Dictionary, k: int) -> void:
	var b: Node3D = e["no"]
	var cor: Color = e["cor"]
	var c := b.global_position + Vector3(0, 0.7, 0)
	if k < 3:
		pt(SOLIDO, ESTRELA, c + Vector3(0, 0.6, 0), [0.8, 0.55, 0.3][k], k / 3.0, 1011.0, 0.0, cor.lerp(Color.WHITE, 0.5), 1.4)
	if k < 24:
		var g := b.global_position; g.y = h(g.x, g.z)
		pt(ADD, ANEL_CHAO, g + Vector3(0, 0.05, 0), 2.4 * eo(k / 24.0), k / 24.0, 1012.0, 0.0, cor, 1.3)
	for i in 14:
		var ph := cl(k / 50.0 + hh(i, 1013) * 0.3)
		if ph >= 1.0:
			continue
		var ang := hh(i, 1014) * TAU + ph * 3.0
		pt(ADD, MOTE, c + Vector3(cos(ang) * 0.5 * (1.0 - ph), -0.5 + ph * 1.6, sin(ang) * 0.5 * (1.0 - ph)), 0.07 * (1.0 - ph), ph, hh(i, 1015), 0.0, cor.lerp(Color.WHITE, 0.3), 1.3)
	luz(c, cor, 2.0 * pow(1.0 - cl(k / 30.0), 2.0), 3.0)

# ------------------------------------------------------------------ PROVOCADO: marca acima do inimigo que agora vem no Cavaleiro
# {alvo, dur}
func _fx_provocado(e: Dictionary, k: int) -> void:
	var a: Node3D = e["alvo"]
	if not is_instance_valid(a) or not a.visible or k > int(e["dur"]):
		return
	var c := a.global_position + Vector3(0, float(e.get("alt", 1.2)) + 0.25, 0)
	var pop := 1.0 + 0.6 * exp(-k / 4.0)
	pe(SOLIDO, RISCO, c + Vector3(0, 0.12, 0), Vector3(0, 0.1, 0) * pop, 0.06 * pop, 0.0, 1021.0, Color(1.0, 0.45, 0.25), 1.2)
	pt(SOLIDO, ESTRELA, c - Vector3(0, 0.04, 0), 0.07 * pop, 0.0, 1022.0, 0.0, Color(1.0, 0.45, 0.25), 1.2)
