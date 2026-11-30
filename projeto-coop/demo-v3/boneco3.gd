extends Node3D
const _U = preload("res://util.gd")
# Boneco v3b: personagem de malha contínua com skinning (pesos suaves, ossos auxiliares assados), atlas pintado
# (albedo, ORM, máscara, normal), shader 'heroi' + contorno de casca como passe seguinte, olhos de botão, blend shapes
# de rosto (sobr_brava, sobr_triste, sobr_ergue, boca_grito, boca_dor, boca_alegre) e corretivas acionadas pelo
# ângulo da junta (corr_cotovelo.*, corr_joelho.*, corr_ombro.*), lanterna do cinto que acende o próprio herói,
# molas secundárias, piscar, flash e achatamento de impacto. API compatível com boneco.gd da v3 (setup, pose, dur,
# tem, passo, flash, impacto, springs_default, segurar, soltar, osso_global, param, todos, olhos, ficha).
const Mola = preload("res://mola.gd")
const A := "res://assets/"
static var shaders := {}
static var fichas := {}
static var texs := {}
static var glbs := {}

static var M_FLASH := 1
const HEROIS := ["cavaleiro", "arqueira", "maga", "clerigo"]
const BICHOS := ["afogado", "lanterneiro", "guarda", "aranha", "cultista", "brotado", "carrasco", "treino"]
# cor escura do contorno: própria de cada personagem (não depende da cor do jogador)
const CONTORNO := {"cavaleiro": Color("1e1214"), "arqueira": Color("141a10"), "maga": Color("1a1020"), "clerigo": Color("1e160e"),
	"afogado": Color("0c0a10"), "lanterneiro": Color("0a0810"), "guarda": Color("0a0a0e"), "aranha": Color("0a0810"),
	"cultista": Color("100810"), "brotado": Color("0c0a08"), "carrasco": Color("0a0608"), "treino": Color("140e0a")}
const EMIS := {"cavaleiro": Color("ffc070"), "arqueira": Color("ffc070"), "maga": Color("9ee8ff"), "clerigo": Color("ffd890")}
# v2 chibi: tom da cena multiplicado na parte "sem luz" da pintura dos inimigos (um degrau abaixo dos heróis, para
# os heróis lerem primeiro; o magenta da emissão fica por cima)
const AMB_BICHO := Color(1.05, 1.02, 1.18)
# variações de pele (mesma UV, outro atlas de cor)
const VARIANTES := {"afogado": ["", "afogado_b_cor.png", "afogado_c_cor.png"]}
const COR_PADRAO := {"cavaleiro": Color("f0a030"), "arqueira": Color("38d4e4"), "maga": Color("3e7cf0"), "clerigo": Color("c8323c")}

var nome := ""
var ap: AnimationPlayer
var skel: Skeleton3D
var malha: MeshInstance3D
var mola
var mats := {}
var anim := ""
var t := 0.0
var heroi := false
var anexo: BoneAttachment3D = null
var item: Node3D = null
var jogo := false
var cena_raiz: Node3D
var escala_base := Vector3.ONE
var cor_jogador := Color.WHITE
var luz_lanterna: OmniLight3D = null
var sq := Vector3.ZERO
var sqv := Vector3.ZERO
var flash_q := 0
var pisca_f := 0
var pisca_prox := 90
var abertura_base := 1.0
var rng := RandomNumberGenerator.new()
var expr := {}          # blend shape -> alvo
var expr_atual := {}    # blend shape -> valor suavizado
var bs := {}            # nome -> índice
var corr := []          # [indice_forma, osso_a, osso_b, ang0, ang1]
var i_lant := -1

static func sh(n: String) -> Shader:
	if not shaders.has(n):
		shaders[n] = load("res://shaders/%s.gdshader" % n)
	return shaders[n]

static func ficha(n: String, a: String) -> Dictionary:
	if fichas.is_empty() and FileAccess.file_exists(A + "fichas3.json"):
		fichas = JSON.parse_string(FileAccess.get_file_as_string(A + "fichas3.json"))
	return fichas.get(n, {}).get(a, {})

static func tex(path: String, normal := false) -> Texture2D:
	# importada (VRAM: S3TC/BPTC no PC, ETC2/ASTC na web) quando existir; senão carrega a imagem com mipmaps
	if texs.has(path):
		return texs[path]
	var t2: Texture2D = null
	if ResourceLoader.exists(path):
		t2 = load(path)
	else:
		var img := Image.load_from_file(_U.gp(path))
		img.generate_mipmaps()
		t2 = ImageTexture.create_from_image(img)
	texs[path] = t2
	return t2

func setup(n: String, cor = null, mask_col = null, variante := 0):
	nome = n
	heroi = n in HEROIS
	rng.seed = hash(n)
	cor_jogador = cor if cor != null else COR_PADRAO.get(n, Color(0.8, 0.2, 0.6))
	var arq := "guarda" if n == "treino" else n
	# v2: o GLB é lido uma vez por tipo (vários Afogados saem do mesmo estado; malha e animações compartilhadas)
	if not glbs.has(arq):
		var doc0 := GLTFDocument.new()
		var st0 := GLTFState.new()
		if doc0.append_from_file(_U.gp(A + "glb/" + arq + ".glb"), st0) != OK:
			push_error("glb " + n)
		glbs[arq] = [doc0, st0]
	var sc := (glbs[arq][0] as GLTFDocument).generate_scene(glbs[arq][1], 60.0) as Node3D
	add_child(sc)
	cena_raiz = sc
	escala_base = sc.scale
	var aps := sc.find_children("*", "AnimationPlayer", true, false)
	ap = aps[0] if aps.size() > 0 else null
	if ap:
		# r1: o mixer só aplica pose quando a cena pede (seek): assim a reação aditiva e as peças soltas, aplicadas
		# depois da pose, não são sobrescritas pelo processamento do AnimationPlayer no mesmo quadro
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var sks := sc.find_children("*", "Skeleton3D", true, false)
	skel = sks[0] if sks.size() > 0 else null
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = mi.mesh
		var eh_contorno: bool = String(mi.name).begins_with("contorno")
		if not eh_contorno:
			malha = mi
		for i in m.get_surface_count():
			var mat0: Material = m.surface_get_material(i)
			if mask_col != null:
				var s0 := StandardMaterial3D.new()
				s0.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				s0.albedo_color = mask_col
				mi.set_surface_override_material(i, s0)
				continue
			var alb: Texture2D = (mat0 as BaseMaterial3D).albedo_texture if mat0 is BaseMaterial3D else null
			var sm := ShaderMaterial.new()
			if heroi:
				# v2 chibi: o atlas pintado carrega o volume (quase sem luz), rosto de anime trocado por UV, contorno fino
				sm.shader = sh("chibi")
				sm.set_shader_parameter("tex_albedo", alb)
				sm.set_shader_parameter("cor_jogador", cor_jogador)
				sm.set_shader_parameter("emis_cor", EMIS.get(n, Color.WHITE))
				sm.set_shader_parameter("rosto_du", 0.25)
				var ct := ShaderMaterial.new()
				ct.shader = sh("chibi_contorno")
				ct.set_shader_parameter("cor", CONTORNO.get(n, Color(0.08, 0.05, 0.06)))
				ct.set_shader_parameter("px", 1.8)
				sm.next_pass = ct
				_reg("corpo", sm)
				_reg("contorno", ct)
			elif eh_contorno:
				# casca invertida do próprio GLB (normais suaves): espessura constante em tela
				sm.shader = sh("contorno_chibi")
				sm.set_shader_parameter("cor", CONTORNO.get(n, Color(0.06, 0.04, 0.08)))
				sm.set_shader_parameter("px", 1.6)
				_reg("contorno", sm)
			else:
				sm.shader = sh("chibi_bicho")
				var vs: Array = VARIANTES.get(n, [])
				if variante > 0 and variante < vs.size():
					alb = tex(A + "tex/" + String(vs[variante]))
				sm.set_shader_parameter("cor", alb)
				sm.set_shader_parameter("emis", (mat0 as BaseMaterial3D).emission_texture if mat0 is BaseMaterial3D else null)
				sm.set_shader_parameter("amb", AMB_BICHO if n != "treino" else Color(0.85, 0.78, 0.66))
				sm.set_shader_parameter("plano", 0.8)
				sm.set_shader_parameter("emis_k", 1.0 if n != "treino" else 0.0)
				_reg("corpo", sm)
			mi.set_surface_override_material(i, sm)
		mi.extra_cull_margin = 2.0
		for k in m.get_blend_shape_count():
			bs[String(m.get_blend_shape_name(k))] = k
	if skel:
		mola = Mola.new()
		skel.add_child(mola)
		i_lant = skel.find_bone("lanterna")
		if i_lant >= 0 and mask_col == null and heroi:
			param(["corpo"], "lanterna_k", 0.08 if nome == "clerigo" else 0.22)
	pisca_prox = 60 + rng.randi_range(0, 120)
	return self

func _reg(k: String, sm) -> void:
	if not mats.has(k):
		mats[k] = []
	mats[k].append(sm)

func _corr(forma: String, a: String, b: String, a0: float, a1: float) -> void:
	if bs.has(forma) and skel.find_bone(a) >= 0 and skel.find_bone(b) >= 0:
		corr.append([bs[forma], skel.find_bone(a), skel.find_bone(b), a0, a1])

func luz_propria(energia := 0.9, alcance := 1.4) -> void:
	# PC: OmniLights presas aos ossos (lanterna do cinto, cristal da Maga, lanterna sagrada, isca); iPhone: luz pintada
	var cfg := {"maga": [["cristal", Color("9ee8ff"), 0.9, 1.6, 0.05]], "clerigo": [["lanterna", Color("ffd890"), 0.5, 1.4, 0.142]],
		"lanterneiro": [["isca", Color("ff3cae"), 1.2, 2.0, 0.12]], "afogado": [["head", Color("ff3cae"), 0.25, 0.6, 0.15]],
		"guarda": [["head", Color("ff3cae"), 0.5, 0.9, 0.2]], "carrasco": [["machado", Color("ff3cae"), 0.6, 1.4, 0.4]]}
	var lista: Array = cfg.get(nome, [])
	if i_lant >= 0 and nome != "clerigo":
		lista = lista + [["lanterna", Color("ffb060"), energia, alcance, 0.05]]
	for c in lista:
		var oi := osso_i(c[0])
		if oi < 0:
			continue
		var at := BoneAttachment3D.new(); skel.add_child(at); at.bone_name = skel.get_bone_name(oi)
		var l := OmniLight3D.new()
		l.light_color = c[1]; l.light_energy = c[2]; l.omni_range = c[3]; l.omni_attenuation = 1.6; l.shadow_enabled = false
		at.add_child(l)
		l.position = Vector3(0, c[4], 0)
		if c[0] == "lanterna":
			luz_lanterna = l

func param(mat_names: Array, k: String, v) -> void:
	for mn in mat_names:
		if mats.has(mn):
			for m in mats[mn]:
				m.set_shader_parameter(k, v)

func todos(k: String, v) -> void:
	param(["corpo"], k, v)

func cor(c: Color) -> void:
	cor_jogador = c
	param(["corpo"], "cor_jogador", c)

func pose(a: String, tt: float) -> void:
	if ap == null:
		return
	if not ap.has_animation(a):
		push_error("sem animacao %s em %s" % [a, nome])
		return
	if anim != a:
		ap.play(a)
		anim = a
	t = tt
	ap.seek(clampf(tt, 0.0, ap.get_animation(a).length), true)
	ap.pause()

func dur(a: String) -> float:
	return ap.get_animation(a).length if ap and ap.has_animation(a) else 0.0

func tem(a: String) -> bool:
	return ap != null and ap.has_animation(a)

# ------------------------------------------------------------------ rosto
var rosto_q := 0.0      # v2 chibi: quadro de expressão pintado (0 neutro, 1 pisca, 2 bravo/grito, 3 dor)
func rosto(e: String, k := 1.0) -> void:
	# expressões prontas: no chibi o rosto é pintado (4 quadros no atlas, trocados por deslocamento de UV)
	expr = {}
	match e:
		"brava", "esforco", "grito":
			rosto_q = 2.0
		"dor":
			rosto_q = 3.0
		_:
			rosto_q = 0.0

func forma(n: String, v: float) -> void:
	if bs.has(n) and malha:
		malha.set_blend_shape_value(bs[n], v)

# ------------------------------------------------------------------ juice por boneco (chamar passo() 1x por quadro)
func flash(q := 2) -> void:
	flash_q = q

func impacto(forca: float, achata := 0.25) -> void:
	# r1: achatamento no contato (0,85 / 1,15 no golpe médio), volta com mola
	sq.x = minf(sq.x, -clampf(achata * forca * 0.45, 0.06, 0.2))
	sqv.x = 0.0
	if mola:
		mola.empurrao(Vector3(0, -1.5 * forca, 0))

# r1: REAÇÃO ADITIVA ao golpe (como um AnimationNodeAdd2 com a pose de dano): a coluna, o peito e a cabeça dobram
# para LONGE do golpe, por cima da animação que estiver tocando, com peso 1 -> 0 em 12 quadros e um repique.
var react_dir := Vector3.ZERO
var react_k := 0.0
var react_t := 99.0
func reagir(dir_mundo: Vector3, forca: float) -> void:
	react_dir = dir_mundo.normalized(); react_k = clampf(forca, 0.0, 1.6); react_t = 0.0

func _reacao_aditiva(congelado: bool) -> void:
	if skel == null or react_t > 16.0:
		return
	if not congelado:
		react_t += 1.0
	var u := react_t / 12.0
	var w := react_k * (pow(maxf(1.0 - u, 0.0), 2.0) - 0.12 * sin(clampf(u, 0.0, 1.33) * PI * 1.5) * maxf(1.0 - u * 0.75, 0.0))
	var inv := skel.global_transform.basis.inverse()
	var d := (inv * react_dir); d.y = 0.0
	if d.length() < 0.01:
		return
	d = d.normalized()
	var eixo := Vector3.UP.cross(d).normalized()       # dobra o alto do corpo no sentido do golpe (para longe do atacante)
	for par in [["spine", 0.32], ["chest", 0.26], ["neck", 0.2], ["head", 0.38]]:
		var i := osso_i(par[0])
		if i < 0:
			continue
		var gp := skel.get_bone_global_pose(i).basis.orthonormalized()
		var ax_local := (gp.inverse() * eixo).normalized()
		var q := skel.get_bone_pose_rotation(i) * Quaternion(ax_local, w * float(par[1]))
		skel.set_bone_pose_rotation(i, q)

func passo(congelado := false) -> void:
	var fk := (1.0 if flash_q > 0 else 0.0) * float(M_FLASH)
	param(["corpo"], "flash_k", fk)
	param(["contorno"], "flash_k", fk * 0.8)
	if flash_q > 0:
		flash_q -= 1
	if not congelado:
		var k := 380.0; var c := 16.0
		sqv.x += (-sq.x * k - sqv.x * c) / 60.0
		sq.x += sqv.x / 60.0
	var sy := clampf(1.0 + sq.x, 0.6, 1.4)
	var sxz := 1.0 / sqrt(sy)
	if cena_raiz:
		cena_raiz.scale = escala_base * Vector3(sxz, sy, sxz)
	if mola:
		mola.time_scale = 0.0 if congelado else 1.0
	# expressões (suavizadas; o golpe troca em 2-3 quadros)
	for n in ["sobr_brava", "sobr_triste", "sobr_ergue", "boca_grito", "boca_dor", "boca_alegre"]:
		var alvo: float = expr.get(n, 0.0)
		var v: float = expr_atual.get(n, 0.0)
		if not congelado:
			v = lerpf(v, alvo, 0.45)
		expr_atual[n] = v
		forma(n, v)
	# corretivas pelo ângulo da junta
	if skel and malha:
		for c2 in corr:
			var ga := skel.get_bone_global_pose(c2[1]).basis.orthonormalized()
			var gb := skel.get_bone_global_pose(c2[2]).basis.orthonormalized()
			var ang := rad_to_deg(ga.y.angle_to(gb.y))
			malha.set_blend_shape_value(c2[0], clampf((ang - c2[3]) / (c2[4] - c2[3]), 0.0, 1.0))
		if i_lant >= 0:
			var gl := skel.global_transform * skel.get_bone_global_pose(i_lant)
			param(["corpo"], "lanterna_pos", gl * Vector3(0, 0.142 if nome == "clerigo" else 0.05, 0))
	_reacao_aditiva(congelado)
	_soltas_passo(congelado)
	# piscar (quadro 1 do rosto pintado) quando o rosto está neutro
	if heroi:
		var q := rosto_q
		if not congelado:
			pisca_f += 1
			var d := pisca_f - pisca_prox
			if d >= 0 and d < 6:
				if q == 0.0 and d >= 1 and d < 5:
					q = 1.0
			elif d >= 6:
				pisca_f = 0
				pisca_prox = 70 + rng.randi_range(0, 150)
		param(["corpo"], "rosto", q)

func olhos(k: String, v) -> void:
	param(["olho"], k, v)

func barro() -> void:
	# argila lisa iluminada (para ler a deformação sem a textura)
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color(0.62, 0.6, 0.58); bm.roughness = 0.75
	for i in malha.mesh.get_surface_count():
		malha.set_surface_override_material(i, bm)

func spring(b: String, f: float, z: float, g := 0.0, w := 0.6) -> void:
	if mola and osso_i(b) >= 0:
		mola.add_spring(skel, skel.get_bone_name(osso_i(b)), f, z, g, w)

func springs_default() -> void:
	match nome:
		"cavaleiro":
			spring("pluma", 2.4, 0.22, 1.2, 0.8); spring("lanterna", 2.2, 0.18, 3.0, 0.8)
		"arqueira":
			spring("capuz", 2.6, 0.28, 0.8, 0.5); spring("tranca", 2.0, 0.2, 2.0, 0.7); spring("aljava", 3.2, 0.35, 0.5, 0.3)
			spring("lanterna", 2.2, 0.18, 3.0, 0.8)
		"maga":
			spring("chapeu1", 3.0, 0.3, 0.3, 0.3); spring("chapeu2", 2.4, 0.24, 0.8, 0.5); spring("chapeu3", 2.0, 0.2, 1.0, 0.7)
			spring("manto", 2.8, 0.32, 0.6, 0.4); spring("tranca", 2.0, 0.2, 2.0, 0.7)
			spring("amuleto", 2.0, 0.16, 3.0, 0.8); spring("lanterna", 2.2, 0.18, 3.0, 0.8)
		"clerigo":
			spring("tabardo", 2.6, 0.32, 0.8, 0.5); spring("lanterna", 1.6, 0.14, 3.5, 0.9); spring("barba", 3.0, 0.3, 0.5, 0.3)
			spring("maca_cabeca", 5.0, 0.35, 0.0, 0.6)

func segurar(a: Node3D, osso := "prop") -> void:
	if anexo == null:
		anexo = BoneAttachment3D.new()
		skel.add_child(anexo)
		anexo.bone_name = osso
	if a.get_parent():
		a.get_parent().remove_child(a)
	anexo.add_child(a)
	a.transform = Transform3D.IDENTITY
	item = a

func soltar() -> Node3D:
	var a := item
	if a:
		var gt := a.global_transform
		anexo.remove_child(a)
		get_parent().add_child(a)
		a.global_transform = gt
	item = null
	return a

var _ossos := {}
func osso_i(b: String) -> int:
	# o importador do glTF renomeia ossos que colidem com nomes de nós (ex.: 'isca' -> 'isca2'): procura pelo prefixo
	if _ossos.has(b):
		return _ossos[b]
	var i := skel.find_bone(b)
	if i < 0:
		for k in skel.get_bone_count():
			if skel.get_bone_name(k).begins_with(b):
				i = k
				break
		if i < 0:
			push_warning("osso %s ausente em %s" % [b, nome])
	_ossos[b] = i
	return i

func osso_global(b: String) -> Transform3D:
	var i := osso_i(b)
	if i < 0:
		return global_transform
	return skel.global_transform * skel.get_bone_global_pose(i)

func osso_pose(b: String, q: Quaternion) -> void:
	var i := skel.find_bone(b)
	if i >= 0:
		skel.set_bone_pose_rotation(i, skel.get_bone_rest(i).basis.get_rotation_quaternion() * q)

func xray(_cor: Color) -> void:
	pass
func xray_passo(_cam: Camera3D) -> void:
	pass


# ------------------------------------------------------------------ r1: peças que se soltam na morte (elmo, ombreira)
# O osso da peça encolhe a zero no corpo (a peça some do skinning) e uma cópia RÍGIDA (guarda_<peça>.glb, mesma UV
# do atlas) nasce na pose atual do osso e voa com física simples: impulso, gravidade, giro, quique amortecido no chão.
var soltas := []    # [no, vel, giro_eixo, giro_vel, idade]
var chao_fn := Callable()
func soltar_peca(peca: String, osso: String, impulso: Vector3, giro: float) -> void:
	var i := osso_i(osso)
	if i < 0:
		return
	var path := _U.gp(A + "glb/%s_%s.glb" % [nome, peca])
	if not FileAccess.file_exists(path):
		push_warning("sem " + path)
		return
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		return
	var sc := doc.generate_scene(st) as Node3D
	var xf := skel.global_transform * skel.get_bone_global_pose(i) * skel.get_bone_global_rest(i).affine_inverse()
	var raiz := Node3D.new()
	get_parent().add_child(raiz)
	raiz.add_child(sc)
	# pivô no centro da peça (o giro fica natural)
	var aabb := AABB()
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		aabb = (mi as MeshInstance3D).get_aabb()
		var sm: ShaderMaterial = mats["corpo"][0].duplicate()
		for k in (mi as MeshInstance3D).mesh.get_surface_count():
			(mi as MeshInstance3D).set_surface_override_material(k, sm)
	var c := aabb.get_center()
	sc.position = -c
	raiz.global_transform = Transform3D(xf.basis, xf * c)
	raiz.scale = cena_raiz.scale if cena_raiz else Vector3.ONE
	skel.set_bone_pose_scale(i, Vector3.ONE * 0.001)
	print("SOLTA %s osso %s (%d) em %s aabb %s escala %s cabeca %s" % [peca, skel.get_bone_name(i), i, raiz.global_position, aabb, raiz.scale, osso_global("head").origin])
	soltas.append([raiz, impulso, impulso.cross(Vector3.UP).normalized() if impulso.cross(Vector3.UP).length() > 0.01 else Vector3.RIGHT, giro, 0.0, i])

func _soltas_passo(congelado: bool) -> void:
	for s in soltas:
		var i: int = s[5]
		skel.set_bone_pose_scale(i, Vector3.ONE * 0.001)
		if congelado:
			continue
		var no: Node3D = s[0]
		var v: Vector3 = s[1]
		var dt := 1.0 / 60.0
		v.y -= 9.8 * dt
		no.global_position += v * dt
		var gy := 0.0
		if chao_fn.is_valid():
			gy = chao_fn.call(no.global_position.x, no.global_position.z)
		if no.global_position.y < gy + 0.08:
			no.global_position.y = gy + 0.08
			if v.y < -0.6:
				v = Vector3(v.x * 0.55, -v.y * 0.35, v.z * 0.55)
				s[3] = float(s[3]) * 0.5
			else:
				v = Vector3(v.x * 0.8, 0.0, v.z * 0.8)
				s[3] = float(s[3]) * 0.85
		no.rotate(s[2], float(s[3]) * dt)
		s[1] = v
		s[4] = float(s[4]) + 1.0


# ------------------------------------------------------------------ v3 combate: ANIMAÇÕES COMPOSTAS no próprio rig
# Monta um clipe novo (Animation) a partir dos clipes do GLB, sem sair do Godot:
#   segs:  [[clipe, t0, t1, dur], ...]  trechos concatenados com o tempo remapeado (segura, acelera, volta);
#   op.pernas: clipe em laço para quadril e pernas (ex.: "corre" sob a pose de escudo da Investida);
#   op.extras: {osso: [[t, Vector3 graus], ...]}  rotação somada por cima (local do osso), interpolada;
#   op.quadril: [[t, Vector3 m], ...]  deslocamento do quadril (salto, agachar) no espaço do esqueleto.
# O clipe entra na biblioteca do AnimationPlayer do boneco e toca como qualquer outro (pose(), dur(), tem()).
const PERNAS := ["hips", "thigh.L", "joelho.L", "shin.L", "foot.L", "thigh.R", "joelho.R", "shin.R", "foot.R", "quadril_aux.L", "quadril_aux.R"]

func compor(nome_clipe: String, segs: Array, op := {}) -> void:
	if ap == null or ap.has_animation(nome_clipe):
		return
	var total := 0.0
	for sg in segs:
		total += float(sg[3])
	var an := Animation.new()
	an.length = total
	an.loop_mode = Animation.LOOP_LINEAR if op.get("loop", false) else Animation.LOOP_NONE
	var fonte: Animation = ap.get_animation(String(segs[0][0]))
	var pernas: Animation = ap.get_animation(String(op["pernas"])) if op.has("pernas") else null
	var extras: Dictionary = op.get("extras", {})
	var quad: Array = op.get("quadril", [])
	var passo := 1.0 / 30.0
	var nq := int(ceil(total / passo)) + 1
	# v4: op.salto = N amostra 1 a cada N quadros de 30 Hz depois de op.denso_ate s (o trecho SEGURADO da carga, 3,4 s
	# de pose quase parada, custava a 30 Hz uns 4x todos os outros clipes juntos na montagem do elenco). As pernas em
	# laço (op.pernas) ficam a 30 Hz: o 'anda' tem viradas rápidas do pé que um passo maior amacia
	var salto := int(op.get("salto", 1))
	var denso := float(op.get("denso_ate", total))
	# trilhas por (osso, tipo): as do clipe-fonte + ossos dos extras/quadril que não tenham trilha.
	# (a busca é pelo NOME DO OSSO, não pelo caminho: instâncias do mesmo GLB podem ter caminhos diferentes)
	var caminhos := {}
	var pref := ""
	for t in fonte.get_track_count():
		var tp := fonte.track_get_type(t)
		if tp == Animation.TYPE_POSITION_3D or tp == Animation.TYPE_ROTATION_3D or tp == Animation.TYPE_SCALE_3D:
			var ps := String(fonte.track_get_path(t))
			if pref == "":
				pref = ps.split(":")[0]
			caminhos["%s|%d" % [ps.split(":")[1], tp]] = [ps.split(":")[1], tp, fonte.track_get_path(t)]
	for osso in extras:
		var bn := skel.get_bone_name(osso_i(osso))
		if not caminhos.has("%s|%d" % [bn, Animation.TYPE_ROTATION_3D]):
			caminhos["%s|%d" % [bn, Animation.TYPE_ROTATION_3D]] = [bn, Animation.TYPE_ROTATION_3D, NodePath("%s:%s" % [pref, bn])]
	var hips := skel.get_bone_name(osso_i("hips"))
	if not quad.is_empty() and not caminhos.has("%s|%d" % [hips, Animation.TYPE_POSITION_3D]):
		caminhos["%s|%d" % [hips, Animation.TYPE_POSITION_3D]] = [hips, Animation.TYPE_POSITION_3D, NodePath("%s:%s" % [pref, hips])]
	var mapas := {}
	for k in caminhos:
		var osso: String = caminhos[k][0]
		var tp: int = caminhos[k][1]
		var pth: NodePath = caminhos[k][2]
		var bi := skel.find_bone(osso)
		var nt := an.add_track(tp)
		an.track_set_path(nt, pth)
		var base := _base_osso(osso)
		var usa_pernas: bool = pernas != null and base in PERNAS
		for qi in nq:
			var t := minf(qi * passo, total)
			if salto > 1 and t > denso and t < total and qi % salto != 0 and not usa_pernas:
				continue
			var acc := 0.0
			var clip := String(segs[0][0]); var ts := float(segs[0][1])
			for sg in segs:
				var d := float(sg[3])
				if t <= acc + d + 1e-5:
					var u := (t - acc) / maxf(d, 1e-4)
					clip = String(sg[0]); ts = lerpf(float(sg[1]), float(sg[2]), clampf(u, 0.0, 1.0))
					break
				acc += d
			var a_src: Animation = ap.get_animation(clip)
			if usa_pernas:
				a_src = pernas
				ts = fposmod(t, pernas.length)
			var ti := _trilha_osso(a_src, osso, tp, mapas)
			match tp:
				Animation.TYPE_ROTATION_3D:
					var q: Quaternion = a_src.rotation_track_interpolate(ti, ts) if ti >= 0 else (skel.get_bone_rest(bi).basis.get_rotation_quaternion() if bi >= 0 else Quaternion())
					if extras.has(base):
						var ev := _interp(extras[base], t)
						q = q * Quaternion.from_euler(ev * (PI / 180.0))
					an.rotation_track_insert_key(nt, t, q)
				Animation.TYPE_POSITION_3D:
					var p: Vector3 = a_src.position_track_interpolate(ti, ts) if ti >= 0 else (skel.get_bone_rest(bi).origin if bi >= 0 else Vector3.ZERO)
					if base == "hips" and not quad.is_empty():
						p += _interp(quad, t)
					an.position_track_insert_key(nt, t, p)
				Animation.TYPE_SCALE_3D:
					var s3: Vector3 = a_src.scale_track_interpolate(ti, ts) if ti >= 0 else Vector3.ONE
					an.scale_track_insert_key(nt, t, s3)
	var lib: AnimationLibrary = ap.get_animation_library("")
	lib.add_animation(nome_clipe, an)

# o GLTFDocument dá nomes únicos aos ossos das instâncias seguintes do mesmo GLB ("hips_2", "thigh.L_3")
static func _base_osso(n: String) -> String:
	var i := n.rfind("_")
	while i > 0 and n.substr(i + 1).is_valid_int():
		n = n.substr(0, i)
		i = n.rfind("_")
	return n

func _trilha_osso(a: Animation, osso: String, tp: int, mapas: Dictionary) -> int:
	if not mapas.has(a):
		var m := {}
		for t in a.get_track_count():
			var ps := String(a.track_get_path(t))
			if ps.contains(":"):
				m["%s|%d" % [ps.split(":")[1], a.track_get_type(t)]] = t
		mapas[a] = m
	return int(mapas[a].get("%s|%d" % [osso, tp], -1))

static func _interp(chaves: Array, t: float) -> Vector3:
	if chaves.is_empty():
		return Vector3.ZERO
	if t <= float(chaves[0][0]):
		return chaves[0][1]
	for i in chaves.size() - 1:
		var a: Array = chaves[i]; var b: Array = chaves[i + 1]
		if t <= float(b[0]):
			var u := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-4)
			u = u * u * (3.0 - 2.0 * u)
			return (a[1] as Vector3).lerp(b[1], u)
	return chaves[-1][1]
