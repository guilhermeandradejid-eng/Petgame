extends Node3D
# "A Poça sob a Cascata" v3: a interação-assinatura com as classes clássicas, os efeitos v3 e o juice central.
#   1. A Arqueira acerta uma FLECHA DE RESINA na Maga (Visgo isolante: a resina cobre o corpo, fios até a poça).
#   2. A Maga carrega o cajado DENTRO da poça e solta: a Corrente corre pela água e salta para os carniçais
#      (dois se desfazem em tinta magenta); o Visgo acende âmbar e o choque passa por ela sem ferir.
#   3. O Cavaleiro corta o Guarda Afundado: corte, revés e GOLPE DESCENDENTE (câmera lenta), e fecha com a
#      PANCADA DE ESCUDO (investida e empurrão forte).
#   4. O Clérigo ergue o símbolo: a BÊNÇÃO estoura e ele passa o Prumo pela linha; o Cavaleiro pega no alto e crava.
# Tudo é agenda em quadros da HISTÓRIA (60 por segundo); o juice central (juice.gd) congela a história no
# hit-stop, desacelera na câmera lenta e treme/soca a câmera. Efeitos (fx.gd) são disparados com o MESMO quadro de
# contato da ficha da animação (assets/fichas3.json): contato, hitbox, hit-stop, flash, faísca, tremor e luz juntos.
# Modos: modo=clipe (padrão; com frames=N salva o último quadro), modo=quadro s=<quadro da história> (beauty).
const Boneco3 = preload("res://boneco3.gd")
const BonecoV = preload("res://boneco.gd")
const Mundo = preload("res://mundo.gd")
const Fx = preload("res://fx/fx.gd")
const Juice = preload("res://juice.gd")

var M
var cam: Camera3D
var mundo
var fx
var J
var pc := false
var alt := {}
var cav; var arq; var mag; var cle
var herois: Array = []
var carn: Array = []
var guarda; var isca
var prumo: Node3D
var bonecos: Array = []
var s := 0.0
var sf := 0
var sf_ant := -1
var fr := 0
var agenda := {}        # boneco -> [[f0, anim, vel, loop, avanco]]
var trilha := {}        # boneco -> [[f, pos, yaw]]
var contatos: Array = []  # [f, Callable]
var hist := {}          # chave -> {quadro: Transform3D}
var kb := {}            # boneco -> [[f0, desloc, dur]]
var tremelica := {}     # boneco -> [f0, f1] (eletrocutado)
var respingos: Array = []  # [f0, pos, n, forca]
var bases := {}
var luzes_postes: Array = []
var halos0: Array = []
var pos = null
var morto := {}
var rosto_ate := {}
var n_esporos := 40

const CORES := {"cavaleiro": Color("f0a030"), "arqueira": Color("38d4e4"), "maga": Color("3e7cf0"), "clerigo": Color("c8323c")}
const SINAL := {"cavaleiro": 0, "arqueira": 1, "maga": 2, "clerigo": 3}
const POCA_Y := -0.07
# posições (metros; x à direita, z para a câmera de jogo)
const P_MAG := Vector3(0.1, 0, 0.5)
const P_ARQ := Vector3(-4.3, 0, 2.7)
const P_CAV := Vector3(2.9, 0, 4.35)
const P_CLE := Vector3(1.45, 0, 5.3)
const P_GUA0 := Vector3(6.6, 0, 5.4)
const P_GUA := Vector3(4.45, 0, 4.55)
const P_ISCA := Vector3(1.6, 0, -3.9)
const P_CARN := [Vector3(-1.7, 0, -0.5), Vector3(1.9, 0, -0.9), Vector3(-0.6, 0, -1.9), Vector3(2.3, 0, 1.4)]

# ---- agenda (quadros da história)
const F_ARQ := 16            # Arqueira começa o tiro rápido (ataque1: soltura no 14)
const F_SOLTA := 30
var F_VISGO := 0             # impacto da flecha (soltura + voo)
var F_MAG := 0               # Maga começa a conjuração (ataque3: contato no 36)
var F_COR := 0               # a Corrente
const F_C1 := 112            # Cavaleiro: corte (contato +10)
const F_FIM := 372
var F_C2 := 0; var F_C3 := 0; var F_ESC := 0
var c_contato := {}
const F_BEN := 226           # Clérigo: bênção (contato +16) e o lance do Prumo
var F_PEGA := 0
var F_REC := 0
const F_ARQ2 := 302          # a Arqueira atira na isca no plano aberto
var ev := {}

func h(x: float, z: float) -> float:
	var a: Dictionary = alt
	var gx: float = (x - float(a["x0"])) / float(a["res"])
	var gy: float = (-z - float(a["y0"])) / float(a["res"])
	var ix := clampi(int(gx), 0, int(a["nx"]) - 2); var iy := clampi(int(gy), 0, int(a["ny"]) - 2)
	var fx_ := clampf(gx - ix, 0, 1); var fy := clampf(gy - iy, 0, 1)
	var Z: Array = a["z"]; var nx := int(a["nx"])
	var z00: float = Z[iy * nx + ix]; var z10: float = Z[iy * nx + ix + 1]; var z01: float = Z[(iy + 1) * nx + ix]; var z11: float = Z[(iy + 1) * nx + ix + 1]
	return maxf(lerpf(lerpf(z00, z10, fx_), lerpf(z01, z11, fx_), fy), -0.07)

func chao(p: Vector3) -> Vector3:
	return Vector3(p.x, h(p.x, p.z), p.z)

func na_agua(p: Vector3) -> bool:
	var q := Vector2((p.x - Mundo.POCA.x) / 4.4, (p.z - Mundo.POCA.z) / 3.0)
	return q.length() < 0.86

static func yaw_para(a: Vector3, b: Vector3) -> float:
	return atan2(b.x - a.x, b.z - a.z)

static func eo(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)

static func sst(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

# ------------------------------------------------------------------ montagem
func montar(main) -> void:
	M = main
	pc = M.arg("pc", 0) == 1
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 2500.0
	add_child(cam)
	cam.current = true
	M.cam = cam
	ambiente()
	mundo = Mundo.new()
	add_child(mundo)
	mundo.construir({"pc": pc, "lite": M.arg("lite", 0) == 1})
	alt = mundo.dados["altura"]
	# as cortinas de goteira antigas saem: a goteira v3 é um efeito (fio d'água com corpo)
	for mi in mundo.get_children():
		if mi is MeshInstance3D and mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader and (mi.material_override as ShaderMaterial).shader.resource_path.ends_with("cortina.gdshader"):
			mi.visible = false
	for hl in mundo.halos_postes:
		halos0.append(hl.position)
	print("POSTES ", mundo.postes)
	vinheta()
	# r2 (cenário): pós-processamento de tela (LUT de gradação, vinheta fria, aberração nos golpes pesados)
	if M.arg("pos", 1) == 1:
		pos = load("res://pos.gd").new()
		add_child(pos)
		pos.construir(M.arg("lut_k", 1.0), M.arg("vinheta_pos", 0.42))
		for c in cam.get_children():
			if c is MeshInstance3D:
				c.visible = false     # a vinheta 3D antiga sai: a do pós faz o papel
	fx = Fx.new()
	add_child(fx)
	fx.iniciar(pc, cam, Callable(self, "h"))
	J = Juice.new()
	add_child(J)
	elenco()
	if pc:
		for i in mundo.postes.size():
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.62, 0.28); l.omni_range = 5.4; l.omni_attenuation = 1.9; l.light_energy = 2.1
			l.light_volumetric_fog_energy = 1.5
			l.shadow_enabled = i < 3
			l.position = mundo.postes[i]
			add_child(l)
			luzes_postes.append(l)
	agendar()

func ambiente() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("10151d")       # r1: fundo mais escuro (valor ~0,12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.BLACK
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if pc and M.arg("aces", 1) == 1:
		# r2: tonemap ACES no PC (ombro filmico nos brilhos do efeito e dos cogumelos), exposição para manter os meios
		e.tonemap_mode = Environment.TONE_MAPPER_ACES
		e.tonemap_exposure = M.arg("expo", 1.08)
		e.tonemap_white = 6.0
	if pc:
		e.glow_enabled = true
		e.glow_intensity = M.arg("glow", 0.55)
		e.glow_bloom = 0.0
		e.glow_hdr_threshold = 1.0
		e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		e.set_glow_level(0, 0.0); e.set_glow_level(1, 1.0); e.set_glow_level(2, 0.8); e.set_glow_level(3, 0.5); e.set_glow_level(4, 0.3)
		e.ssao_enabled = M.arg("ssao", 1) == 1
		e.ssao_radius = 0.6; e.ssao_intensity = 1.4; e.ssao_power = 1.3; e.ssao_light_affect = 0.15; e.ssao_detail = 0.5
		if M.arg("vol", 1) == 1:
			e.volumetric_fog_enabled = true
			e.volumetric_fog_density = M.arg("vol_dens", 0.0048)
			e.volumetric_fog_albedo = Color(0.24, 0.28, 0.36)   # r1: névoa menos lavada
			e.volumetric_fog_length = 40.0
			e.volumetric_fog_detail_spread = 1.5
			e.volumetric_fog_anisotropy = 0.5
			e.volumetric_fog_temporal_reprojection_enabled = M.arg("modo", "clipe") == "clipe"
		if M.arg("dof", 1) == 1:
			var ca := CameraAttributesPractical.new()
			ca.dof_blur_far_enabled = true
			ca.dof_blur_far_distance = 24.0
			ca.dof_blur_far_transition = 18.0
			ca.dof_blur_near_enabled = false
			ca.dof_blur_amount = M.arg("dof_amt", 0.04)
			cam.attributes = ca
	env.environment = e
	add_child(env)
	M.gset("nevoa_cor", Vector4(0.04, 0.055, 0.085, 1.0) if pc else Vector4(0.025, 0.035, 0.06, 1.0))
	M.gset("nevoa_par", Vector4(25.0, 250.0, 0.3, 0.4))
	M.gset("nevoa_alt", Vector4(-1.5, 0.012, 0.0, 4.0))
	M.gset("nevoa_alt_cor", Vector4(0.055, 0.075, 0.105, 1.0) if pc else Vector4(0.035, 0.05, 0.075, 1.0))
	M.gset("vento", Vector4(0.6, -0.3, 0.4, 0.0))
	M.base_luz(150.0, 62.0, M.arg("sol_e", 0.74))   # r1: chave fria 26% mais fraca; as poças quentes mandam
	M.sol.light_color = Color("9fb4d0")
	M.sol.shadow_enabled = pc
	M.sol.shadow_bias = 0.03
	M.sol.shadow_normal_bias = 0.8
	M.sol.directional_shadow_max_distance = 40.0

func vinheta() -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(2, 2)
	mi.mesh = q
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/vinheta.gdshader")
	m.set_shader_parameter("forca", M.arg("vinheta", 0.5))
	m.render_priority = 100
	mi.material_override = m
	mi.extra_cull_margin = 10000.0
	mi.position = Vector3(0, 0, -0.5)
	cam.add_child(mi)

func novo(n: String, p: Vector3, yaw: float, cor = null):
	var b = Boneco3.new()
	add_child(b)
	b.setup(n, cor)
	b.position = chao(p)
	b.rotation.y = yaw
	b.springs_default()
	b.chao_fn = Callable(self, "h")
	if pc:
		b.luz_propria(0.55, 1.3)
	agenda[b] = []
	trilha[b] = [[0, p, yaw]]
	kb[b] = []
	bonecos.append(b)
	return b

func base_jogador(b, cor: Color, sinal: int) -> void:
	# anel do jogador no chão (cor do jogador só como acento: anel fino e o sinal de forma)
	var an := MeshInstance3D.new(); var aq := PlaneMesh.new(); aq.size = Vector2(0.95, 0.95); an.mesh = aq
	var am := ShaderMaterial.new(); am.shader = load("res://shaders/anel_chao.gdshader")
	am.set_shader_parameter("cor", cor); am.set_shader_parameter("sinal", sinal); am.render_priority = 40
	an.material_override = am
	an.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(an)
	bases[b] = an

func elenco() -> void:
	mag = novo("maga", P_MAG, yaw_para(P_MAG, P_ARQ) + 0.9, CORES["maga"])
	arq = novo("arqueira", P_ARQ, yaw_para(P_ARQ, P_MAG), CORES["arqueira"])
	cav = novo("cavaleiro", P_CAV, yaw_para(P_CAV, P_GUA), CORES["cavaleiro"])
	cle = novo("clerigo", P_CLE, yaw_para(P_CLE, P_CAV) - 0.3, CORES["clerigo"])
	herois = [cav, arq, mag, cle]
	for b in herois:
		base_jogador(b, CORES[b.nome], SINAL[b.nome])
	for i in P_CARN.size():
		var p: Vector3 = P_CARN[i] + (P_CARN[i] - P_MAG).normalized() * 0.9
		var c = novo("carnical", p, yaw_para(p, P_MAG))
		carn.append(c)
	guarda = novo("guarda", P_GUA0, yaw_para(P_GUA0, P_CAV))
	isca = novo("isca", P_ISCA, yaw_para(P_ISCA, P_MAG))
	prumo = BonecoV.new()
	add_child(prumo)
	prumo.setup("prumo")
	prumo.scale = Vector3.ONE * 0.75

func tocar(b, f0: int, anim: String, vel := 1.0, loop := false, avanco := 0.0) -> void:
	var a: Array = agenda[b]
	a.append([f0, anim, vel, loop, avanco])
	a.sort_custom(func(x, y): return x[0] < y[0])

func mover(b, f: int, p: Vector3, yaw = null) -> void:
	var tr: Array = trilha[b]
	var y: float = yaw if yaw != null else float(tr[-1][2])
	tr.append([f, p, y])
	tr.sort_custom(func(x, y2): return x[0] < y2[0])

func ficha(b, a: String) -> Dictionary:
	return Boneco3.ficha(b.nome, a)

# r1: CONTATO DE VERDADE. Posa o boneco no quadro de contato da ficha (antes de a cena rodar) e devolve, no espaço do
# próprio boneco, o ponto da arma que deve tocar o alvo (fração da lâmina, ou o centro da cabeça da maça/escudo).
# A cena põe o alvo ali: a arma ALCANÇA o alvo no quadro do contato, nunca o contrário.
func local_contato(b, anim: String, osso: String, ao_longo: float) -> Vector3:
	var fc := ficha(b, anim)
	b.pose(anim, float(fc.get("contato", 10)) / 60.0)
	var tr: Transform3D = b.osso_global(osso)
	var p: Vector3 = tr * Vector3(0, ao_longo, 0)
	var loc: Vector3 = b.global_transform.affine_inverse() * p
	b.pose("idle", 0.0)
	return loc

# ponto da lâmina (segmento cabo->ponta) mais perto do eixo do alvo; avisa se o contato cairia no ar
func ponto_na_lamina(b, osso: String, L0: float, L1: float, alvo, raio := 0.3) -> Vector3:
	var tr: Transform3D = b.osso_global(osso)
	var a: Vector3 = tr * Vector3(0, L0, 0); var c: Vector3 = tr * Vector3(0, L1, 0)
	var ax: Vector3 = alvo.global_position
	var best := a; var bd := 1e9
	for i in 21:
		var q := a.lerp(c, i / 20.0)
		var d := Vector2(q.x - ax.x, q.z - ax.z).length()
		if q.y > ax.y + 1.6 or q.y < ax.y - 0.1:
			d += 1.0
		if d < bd:
			bd = d; best = q
	if bd > raio + 0.15 and OS.is_debug_build() and false:
		print("AVISO contato no ar: %s %.2f m do eixo de %s" % [b.nome, bd, alvo.nome])
	return best

func contato(f: int, fn: Callable) -> void:
	contatos.append([f, fn])

# ------------------------------------------------------------------ a coreografia
func agendar() -> void:
	# --- ambiente: idle de todo mundo (com fase própria), postes, goteiras, esporos
	for b in bonecos:
		tocar(b, -int(fmod(absf(b.position.x * 37.0 + b.position.z * 11.0), 90.0)), "idle", 1.0, true)
	for c in Mundo.CORTINAS:
		var p: Vector3 = c[0]
		fx.disparar("goteira", -40 + int(p.x * 3.0), {"p": chao(p), "larg": float(c[1]) * 0.8, "topo": 9.0})
	fx.disparar("cb", 0, {"fn": Callable(self, "cb_cena"), "dur": 100000})
	# --- 1. a flecha de resina (Visgo isolante) na Maga
	tocar(arq, F_ARQ, "ataque1")
	tocar(arq, F_ARQ + 38, "idle", 1.0, true)
	var de0: Vector3 = chao(P_ARQ) + Vector3(0, 0.55, 0)
	var hit0: Vector3 = chao(P_MAG) + Vector3(0, 0.5, 0)
	var voo := maxi(3, int(round((hit0 - de0).length() / 0.36)))
	F_VISGO = F_SOLTA + voo
	F_MAG = F_VISGO + 10
	F_COR = F_MAG + int(ficha(mag, "ataque3").get("contato", 36))
	ev["visgo"] = fx.disparar("visgo", F_VISGO, {"de": de0, "alvo": mag, "alt": 0.5, "choque_k": F_COR - F_VISGO, "choque_de": chao(P_MAG) + Vector3(0.6, 0.1, -0.4), "sem_arco": true, "selo_R": 0.72})
	contato(F_SOLTA, func(): J.tremer(0.1, Vector3(1, 0, -0.4)); J.soco(0.01))
	contato(F_VISGO, func():
		J.golpe({"tremor": 0.22, "hitstop": 3, "zoom": 0.015, "peso": "leve"}, mag.global_position + Vector3(0, 0.5, 0), (mag.global_position - arq.global_position).normalized(), null, null, "visgo")
		mag.rosto("surpresa"); rosto_ate[mag] = F_VISGO + 20
		respingo(chao(P_MAG), 10, 0.6))
	# --- 2. a Corrente
	tocar(mag, F_MAG, "ataque3")
	tocar(mag, F_MAG + 66, "idle", 1.0, true)
	mover(mag, F_MAG - 6, P_MAG, yaw_para(P_MAG, P_ARQ) + 0.9)
	mover(mag, F_MAG + 6, P_MAG, yaw_para(P_MAG, (P_CARN[0] + P_CARN[2]) * 0.5))
	var o := chao(P_MAG) + Vector3(0, 0.0, 0)
	o.y = POCA_Y + 0.03
	ev["corrente"] = fx.disparar("corrente", F_COR, {"o": o, "ponta": o + Vector3(0, 1.0, 0), "alvos": carn, "agua": mundo.agua_mat, "alcance": 4.2, "dur": 110, "circ_R": 1.75, "furo": 0.42})
	contato(F_MAG + 4, func(): mag.rosto("esforco"); rosto_ate[mag] = F_COR)
	contato(F_COR, func():
		var fc := ficha(mag, "ataque3")
		J.golpe(fc, o, Vector3.DOWN, null, mag, "corrente")
		mag.rosto("grito"); rosto_ate[mag] = F_COR + 26
		respingo(o, 24, 1.0))
	for i in carn.size():
		var c = carn[i]
		var p0: Vector3 = trilha[c][0][1]
		var p1: Vector3 = P_CARN[i]
		tocar(c, 6 + i * 5, "anda", 1.0, true)
		mover(c, 6 + i * 5, p0, yaw_para(p0, P_MAG))
		mover(c, F_COR - 22 + i * 3, p1, yaw_para(p1, P_MAG))
		tocar(c, F_COR - 22 + i * 3, "telegrafa")
		var fi := F_COR + i
		tocar(c, fi, "dano", 0.35)
		tremelica[c] = [fi, fi + 40]
		contato(fi, func():
			c.flash(2); c.impacto(1.0, 0.3)
			c.reagir(c.global_position - P_MAG, 1.0)
			respingo(c.global_position, 6, 0.5))
		if i == 0 or i == 2:
			# dois se desfazem em tinta magenta
			tocar(c, fi + 30, "morte")
			fx.disparar("morte", fi + 34, {"alvo": c, "altura": 1.0})
			morto[c] = fi + 34 + 74
		else:
			tocar(c, fi + 30, "dano")
			kb[c].append([fi + 30, (c.position - P_MAG).normalized() * 0.7 * Vector3(1, 0, 1), 16])
			tocar(c, fi + 60, "idle", 1.0, true)
			tocar(c, F_FIM - 70 + i * 6, "anda", 1.0, true)
			mover(c, F_FIM - 70 + i * 6, p1 + (p1 - P_MAG).normalized() * 0.7, yaw_para(p1, P_MAG))
			mover(c, F_FIM, p1 + (p1 - P_MAG).normalized() * 0.15, yaw_para(p1, P_MAG))
	# --- 3. Cavaleiro x Guarda Afundado
	# r1: o Guarda fica ONDE a arma do Cavaleiro chega em cada contato (medido nas animações), e cada golpe o empurra
	# até o ponto do golpe seguinte (o Cavaleiro avança 0,24 + 0,2 + 0,36 m com a raiz)
	var fwdC := (P_GUA - P_CAV); fwdC.y = 0; fwdC = fwdC.normalized()
	var avs := [0.0]
	for an in ["ataque1", "ataque2", "ataque3"]:
		avs.append(float(avs[-1]) + float(ficha(cav, an)["avanco"]))
	var T_gua := []
	var anims := ["ataque1", "ataque2", "ataque3", "escudo"]
	for i in 4:
		var loc: Vector3 = local_contato(cav, anims[i], "escudo" if i == 3 else "espada", 0.0 if i == 3 else (0.4 if i < 2 else 0.5))
		var raiz: Vector3 = P_CAV + fwdC * float(avs[i])
		var w: Vector3 = raiz + cav.global_transform.basis * loc
		w.y = 0.0
		# o eixo do Guarda fica um pouco além do ponto da arma (ela entra no corpo, raio ~0,3 m)
		var proj := (w - P_CAV).dot(fwdC)
		var lat := (w - P_CAV) - fwdC * proj
		var alvo_p: Vector3 = P_CAV + fwdC * (proj + (0.22 if i < 3 else 0.38)) + lat * 0.5
		if i > 0:
			var ant: Vector3 = T_gua[-1]
			if (alvo_p - P_CAV).dot(fwdC) < (ant - P_CAV).dot(fwdC) + 0.08:
				alvo_p = ant + fwdC * 0.08
		T_gua.append(alvo_p)
	print("GUARDA alvos ", T_gua)
	tocar(guarda, 4, "anda", 1.0, true)
	mover(guarda, 4, P_GUA0, yaw_para(P_GUA0, P_CAV))
	mover(guarda, F_C1 - 30, T_gua[0], yaw_para(P_GUA, P_CAV))
	tocar(guarda, F_C1 - 30, "telegrafa", 0.75)
	tocar(cav, F_C1 - 34, "bloqueio")   # ergue o escudo vendo o Guarda chegar
	var c1 := ficha(cav, "ataque1"); var c2 := ficha(cav, "ataque2"); var c3 := ficha(cav, "ataque3"); var ce := ficha(cav, "escudo")
	F_C2 = F_C1 + int(c1["cancelamento"])
	F_C3 = F_C2 + int(c2["cancelamento"])
	F_ESC = F_C3 + int(c3["cancelamento"])
	tocar(cav, F_C1, "ataque1", 1.0, false, float(c1["avanco"]))
	tocar(cav, F_C2, "ataque2", 1.0, false, float(c2["avanco"]))
	tocar(cav, F_C3, "ataque3", 1.0, false, float(c3["avanco"]))
	tocar(cav, F_ESC, "escudo", 1.0, false, float(ce["avanco"]))
	tocar(cav, F_ESC + 42, "idle", 1.0, true)
	var dirC := (P_GUA - P_CAV); dirC.y = 0; dirC = dirC.normalized()
	var golpes := [[F_C1, c1, 1], [F_C2, c2, 2], [F_C3, c3, 3]]
	for g in golpes:
		var fcon: int = int(g[0]) + int(g[1]["contato"])
		var gi: int = g[2]
		var e: Dictionary = fx.disparar("espada", fcon, {"heroi": chao(P_CAV), "dir": dirC, "golpe": gi, "alvo": guarda,
			"r0": 0.14, "r1": float(c1["ponta"]) + 0.02, "dur": 60 if gi < 3 else 100})
		e["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cav:espada", float(fcon) + kf)
		ev["espada%d" % gi] = e
		c_contato["espada%d" % gi] = fcon
		contato(fcon - int(g[1]["antecipacao"][1]), func(): cav.rosto("esforco"); rosto_ate[cav] = fcon)
		contato(fcon, func(): golpe_espada(e, g[1], gi))
		# empurrão: o Guarda recua até o ponto do golpe seguinte (tranco rápido, assenta com atrito)
		var Ta: Vector3 = T_gua[gi - 1]; var Tb: Vector3 = T_gua[gi]
		mover(guarda, fcon, Ta, yaw_para(P_GUA, P_CAV))
		mover(guarda, fcon + 3, Ta.lerp(Tb, 0.7), yaw_para(P_GUA, P_CAV) + (0.12 if gi == 1 else -0.12))
		mover(guarda, fcon + 12, Tb, yaw_para(P_GUA, P_CAV))
	var fesc: int = F_ESC + int(ce["contato"])
	var TE: Vector3 = T_gua[3]
	mover(guarda, fesc, TE, yaw_para(P_GUA, P_CAV))
	mover(guarda, fesc + 4, TE + fwdC * 0.85, yaw_para(P_GUA, P_CAV) + 0.25)
	mover(guarda, fesc + 22, TE + fwdC * 1.5, yaw_para(P_GUA, P_CAV) + 0.35)
	c_contato["escudo"] = fesc
	var ee: Dictionary = fx.disparar("escudo", fesc, {"heroi": chao(P_CAV), "dir": dirC, "alvo": guarda, "pre": int(ce["antecipacao"][1]) + 1, "dur": 90})
	ee["c_fn"] = func(kf: float) -> Vector3: return osso_hist("cav:escudo", float(fesc) + kf).origin
	ev["escudo"] = ee
	contato(F_ESC + 2, func(): cav.rosto("brava"); rosto_ate[cav] = fesc)
	contato(fesc, func(): golpe_escudo(ee, ce))
	# r1: o Guarda DESMONTA: tranco, o elmo salta (q+6), cai de joelhos (q+20), a ombreira despenca, e só então a
	# tinta magenta e a fuligem o tomam e o corpo some por erosão de ruído em 30 quadros (nada de "puf")
	contato(fesc + 6, func(): guarda.soltar_peca("elmo", "elmo", fwdC * 1.6 + Vector3(0, 4.6, 0) + fwdC.cross(Vector3.UP) * 0.8, 11.0))
	contato(fesc + 21, func():
		guarda.soltar_peca("ombreira", "ombreira_L", fwdC * 0.6 + Vector3(0, 1.2, 0) - fwdC.cross(Vector3.UP) * 0.9, 5.0)
		J.tremer(0.25, Vector3.DOWN); J.choque_cenario(guarda.global_position, 0.5, 2.5)
		poeira_em(guarda.global_position, 8, 0.9))
	fx.disparar("morte", fesc + 46, {"alvo": guarda, "altura": 1.5, "dissolve": 30, "sem_pulo": true})
	morto[guarda] = fesc + 46 + 34
	# --- 4. a bênção e o Prumo passado de mão em mão
	var bf := ficha(cle, "bencao")
	var fb: int = F_BEN + int(bf.get("contato", 16))
	tocar(cle, F_BEN, "bencao")
	tocar(cle, F_BEN + 44, "idle", 1.0, true)
	F_PEGA = fb + 26
	F_REC = F_PEGA - 16
	tocar(cav, F_REC, "recepcao")
	tocar(cav, F_REC + 56, "idle", 1.0, true)
	mover(cav, F_REC - 10, P_CAV, null)
	ev["bencao"] = fx.disparar("bencao", fb, {"p": chao(P_CLE) + Vector3(0, 1.3, 0), "base": chao(P_CLE), "aliados": [cav, mag, arq, cle], "R": 2.1, "dur": 170})
	ev["prumo"] = fx.disparar("prumo", F_PEGA, {"de": chao(P_CLE) + Vector3(0, 1.0, 0), "para": chao(P_CAV) + Vector3(0, 1.0, 0), "no_prumo": prumo,
		"cor_lanc": CORES["clerigo"], "cor_rec": CORES["cavaleiro"], "alt_arco": 1.0, "dur": 64})
	contato(F_BEN, func(): cle.rosto("brava", 0.6); rosto_ate[cle] = fb)
	contato(fb, func():
		J.golpe({"tremor": 0.25, "hitstop": 2, "zoom": 0.02, "peso": "leve"}, chao(P_CLE) + Vector3(0, 1.3, 0), Vector3.UP, null, cle, "bencao")
		cle.rosto("alegria"); rosto_ate[cle] = F_FIM)
	contato(F_PEGA, func():
		J.golpe({"tremor": 0.18, "hitstop": 4, "zoom": 0.02, "peso": "leve"}, prumo.global_position, Vector3.DOWN, null, cav, "pega")
		cav.rosto("surpresa"); rosto_ate[cav] = F_PEGA + 6)
	var fcr: int = F_REC + int(ficha(cav, "recepcao")["contato"])
	contato(fcr, func():
		var fc := ficha(cav, "recepcao")
		var pt: Vector3 = osso_hist("cav:espada", float(fcr)) * Vector3(0, 0.45, 0)
		pt.y = h(pt.x, pt.z)
		J.golpe(fc, pt, Vector3.DOWN, null, cav, "crava")
		cav.rosto("grito"); rosto_ate[cav] = fcr + 18
		poeira_em(pt, 10, 1.0))
	for b in [mag, arq]:
		contato(fb + 20, func(): b.rosto("alegria"); rosto_ate[b] = F_FIM)
	contato(fcr + 22, func(): cav.rosto("alegria"); rosto_ate[cav] = F_FIM)
	# --- a Arqueira fecha no plano aberto: tiro rápido na isca
	var a2 := ficha(arq, "ataque2")
	tocar(arq, F_ARQ2, "ataque2")
	tocar(arq, F_ARQ2 + 34, "idle", 1.0, true)
	mover(arq, F_ARQ2 - 8, P_ARQ, yaw_para(P_ARQ, P_MAG))
	mover(arq, F_ARQ2 + 2, P_ARQ, yaw_para(P_ARQ, P_ISCA))
	var de2: Vector3 = chao(P_ARQ) + Vector3(0, 0.55, 0)
	var voo2 := maxi(3, int(round(((chao(P_ISCA) + Vector3(0, 0.4, 0)) - de2).length() / 0.36)))
	var fis: int = F_ARQ2 + int(a2["contato"]) + voo2
	ev["flecha"] = fx.disparar("flecha", fis, {"de": de2, "alvo": isca, "alt": 0.4, "carga": 0.0, "tipo": "comum", "sem_arco": true, "dur": 60})
	tocar(isca, F_COR - 12, "telegrafa", 0.6)
	tocar(isca, F_COR + 40, "idle", 1.0, true)
	tocar(isca, fis, "dano")
	tocar(isca, fis + 30, "idle", 1.0, true)
	contato(fis, func():
		J.golpe({"tremor": 0.15, "hitstop": 3, "zoom": 0.01, "peso": "leve"}, isca.global_position + Vector3(0, 0.4, 0), (isca.global_position - arq.global_position).normalized(), isca, null, "flecha")
		kb[isca].append([fis, (isca.global_position - arq.global_position).normalized() * Vector3(1, 0, 1) * 0.35, 12]))
	contatos.sort_custom(func(x, y): return x[0] < y[0])
	print("AGENDA visgo=%d corrente=%d c1=%d c2=%d c3=%d escudo=%d bencao=%d pega=%d crava=%d isca=%d" % [F_VISGO, F_COR, c_contato["espada1"], c_contato["espada2"], c_contato["espada3"], fesc, fb, F_PEGA, fcr, fis])

func golpe_espada(e: Dictionary, fc: Dictionary, gi: int) -> void:
	print("CONTATO real=%d historia=%d cavaleiro espada%d" % [fr, sf, gi])
	# r1: a faísca e o flash nascem no ponto REAL da lâmina mais perto do corpo do Guarda (contato no mesmo quadro)
	var p: Vector3 = ponto_na_lamina(cav, "espada", 0.2, 0.64, guarda, 0.36)
	var tr: Transform3D = cav.osso_global("espada")
	var ponta: Vector3 = tr * Vector3(0, 0.64, 0)
	var antes: Vector3 = osso_hist("cav:espada", float(sf) - 2.0) * Vector3(0, 0.64, 0)
	if (ponta - antes).length() > 0.02:
		e["tang"] = (ponta - antes).normalized()
	e["p"] = p
	if gi == 3:
		var pc_ := ponta; pc_.y = h(pc_.x, pc_.z)
		e["ponta_c"] = pc_
	var dir: Vector3 = (guarda.global_position - cav.global_position); dir.y = 0; dir = dir.normalized()
	J.golpe(fc, p, dir if gi < 3 else Vector3.DOWN, guarda, cav, "espada%d" % gi)
	var lado := dir.cross(Vector3.UP) * (0.6 if gi == 1 else (-0.6 if gi == 2 else 0.0))
	guarda.reagir((dir + lado).normalized(), [0.7, 0.8, 1.4][gi - 1])
	cav.rosto("grito"); rosto_ate[cav] = sf + (10 if gi < 3 else 22)
	tocar(guarda, sf, "dano", 1.0 if gi < 3 else 0.7)
	tocar(guarda, sf + 30, "idle", 1.0, true)
	poeira_em(guarda.global_position, 3 if gi < 3 else 7, 0.6 if gi < 3 else 1.0)

func golpe_escudo(e: Dictionary, fc: Dictionary) -> void:
	var dir: Vector3 = (guarda.global_position - cav.global_position); dir.y = 0; dir = dir.normalized()
	var pe_: Vector3 = cav.osso_global("escudo").origin + dir * 0.12
	J.golpe(fc, pe_, dir, guarda, cav, "escudo")
	guarda.reagir(dir, 1.6)
	cav.rosto("grito"); rosto_ate[cav] = sf + 16
	tocar(guarda, sf, "desmonta", 1.0)
	poeira_em(guarda.global_position, 5, 0.9)

# ------------------------------------------------------------------ reações de cenário (desenhadas dentro do fx.passo)
func respingo(p: Vector3, n: int, forca: float) -> void:
	respingos.append([sf, p, n, forca, "agua" if na_agua(p) else "po"])

func poeira_em(p: Vector3, n: int, forca: float) -> void:
	respingos.append([sf, p, n, forca, "po"])

func cb_cena(_k: int) -> void:
	var f := sf
	# respingos d'água e poeira de impacto (balística simples com quique)
	for r in respingos:
		var k: int = f - int(r[0])
		if k < 0 or k > 70:
			continue
		var p: Vector3 = r[1]; var n: int = r[2]; var fo: float = r[3]
		var agua: bool = r[4] == "agua"
		var g := chao(p)
		if agua:
			g.y = POCA_Y + 0.02
			if k < 18:
				fx.pt(Fx.ADD, Fx.MAROLA, g + Vector3(0, 0.02, 0), 2.0 * (0.2 + 0.9 * fo * eo(k / 18.0)), k / 18.0, 500.0 + float(r[0]), 0.0, Color(0.62, 0.74, 0.84), 0.8)
		for i in n:
			var ang := Fx.hh(i, 501 + int(r[0])) * TAU
			var v0 := Vector3(cos(ang) * (0.6 + 1.2 * Fx.hh(i, 502)), 1.4 + 2.2 * Fx.hh(i, 503), sin(ang) * (0.6 + 1.2 * Fx.hh(i, 502))) * (0.6 + 0.5 * fo)
			var t := k / 60.0
			var pp := g + Vector3(0, 0.05, 0) + v0 * t + Vector3(0, -4.9 * t * t, 0)
			if pp.y < g.y:
				continue
			if agua:
				fx.pe(Fx.SOLIDO, Fx.GOTA, pp, (v0 + Vector3(0, -9.8 * t, 0)) * 0.03, 0.05 * (1.0 - k / 70.0), 0.0, Fx.hh(i, 504), Color(0.6, 0.72, 0.82), 1.05)
			elif k < 22 and i < 8:
				# r1: poeira curta (22 quadros, no máximo 8 sopros, 0,6x)
				fx.pt(Fx.SOLIDO, Fx.SOPRO, g + Vector3(cos(ang), 0, sin(ang)) * (0.12 + 0.4 * fo * eo(k / 16.0)) + Vector3(0, 0.06 + 0.14 * eo(k / 20.0), 0), (0.11 + 0.16 * fo) * (0.6 + 0.4 * eo(k / 12.0)), k / 22.0, Fx.hh(i, 505) + 3.0, 0.0, Fx.POEIRA, 1.0)
	# trilha de poeira (ou espuma) do knockback: o pé raspa o chão
	for b in kb:
		for e in kb[b]:
			var k: int = f - int(e[0])
			if k < 0 or k > int(e[2]) + 4 or k % 2 == 1:
				continue
			var p: Vector3 = b.global_position
			var aq := na_agua(p)
			var gp := chao(p); gp.y = (POCA_Y + 0.02) if aq else gp.y
			var d: Vector3 = (e[1] as Vector3).normalized()
			for j in 2:
				var q := gp - d * (0.1 + 0.15 * j) + Vector3(0, 0.07, 0) + Vector3(d.z, 0, -d.x) * (Fx.hh(k, j + 40) - 0.5) * 0.35
				if aq:
					fx.pe(Fx.SOLIDO, Fx.GOTA, q + Vector3(0, 0.1, 0), Vector3(0, 0.05, 0) - d * 0.03, 0.06, 0.0, Fx.hh(k, j), Color(0.6, 0.72, 0.82), 1.0)
				else:
					fx.pt(Fx.SOLIDO, Fx.SOPRO, q, 0.13 + 0.04 * j, 0.25, Fx.hh(k, j + 50) + 4.0, 0.0, Fx.POEIRA, 1.0)
	# carniçais andando na água: marolas nos pés
	for c in carn:
		if not c.visible or not na_agua(c.global_position):
			continue
		var ph := int(absf(c.position.x * 50.0)) % 26
		var k := (f + ph) % 26
		if k < 18:
			var g: Vector3 = c.global_position; g.y = POCA_Y + 0.03
			fx.pt(Fx.ADD, Fx.MAROLA, g, 2.0 * (0.15 + 0.45 * eo(k / 18.0)), k / 18.0, 520.0 + ph, 0.0, Color(0.5, 0.6, 0.7), 0.7)
	for hi in herois.size():
		var hb = herois[hi]
		if not hb.visible or not na_agua(hb.global_position):
			continue
		var gm: Vector3 = hb.global_position; gm.y = POCA_Y + 0.03
		var km := (f + hi * 9) % 34
		if km < 26:
			fx.pt(Fx.ADD, Fx.MAROLA, gm, 2.0 * (0.2 + 0.5 * eo(km / 26.0)), km / 26.0, 530.0 + hi, 0.0, Color(0.5, 0.6, 0.7), 0.6)
	# esporos ambientes que flutuam e sobem (motes frios; acendem perto da luz)
	for i in n_esporos:
		var b := Fx.hh(i, 601) * 300.0
		var t := fposmod(float(f) + b, 300.0) / 300.0
		var x := -7.0 + Fx.hh(i, 602) * 15.0 + sin(t * 6.0 + i) * 0.4
		var z := -4.0 + Fx.hh(i, 603) * 10.0 + cos(t * 5.0 + i) * 0.3
		var y := h(x, z) + 0.1 + t * 2.6
		fx.pt(Fx.ADD, Fx.MOTE, Vector3(x, y, z), 0.05 * sin(t * PI), t, Fx.hh(i, 604), 0.0, Color(0.45, 1.0, 0.8), 0.8)

# ------------------------------------------------------------------ poses
func osso_hist(chave: String, q: float) -> Transform3D:
	var d: Dictionary = hist.get(chave, {})
	if d.is_empty():
		return Transform3D()
	var a := int(floor(q)); var b2 := a + 1
	var ks: Array = d.keys()
	if not d.has(a):
		# fora do gravado: o mais próximo
		var best = ks[0]
		for k in ks:
			if absi(int(k) - a) < absi(int(best) - a):
				best = k
		return d[best]
	if not d.has(b2):
		return d[a]
	var u := q - a
	var ta: Transform3D = d[a]; var tb: Transform3D = d[b2]
	return ta.interpolate_with(tb, u)

func gravar(chave: String, b, osso: String) -> void:
	if not hist.has(chave):
		hist[chave] = {}
	hist[chave][sf] = b.osso_global(osso)

func pose_em(b, t: float) -> void:
	var a: Array = agenda[b]
	var cur = null
	var av_total := 0.0
	for i in a.size():
		if float(a[i][0]) <= t:
			if cur != null:
				av_total += float(cur[4])
			cur = a[i]
	if cur == null:
		cur = a[0]
	var anim: String = cur[1]
	var tt := (t - float(cur[0])) * float(cur[2]) / 60.0
	var d: float = b.dur(anim)
	if cur[3]:
		tt = fposmod(tt, maxf(d, 0.01))
	else:
		tt = clampf(tt, 0.0, maxf(d - 0.0005, 0.0))
	b.pose(anim, tt)
	# posição: trilha (interpolada) + avanço acumulado dos golpes já cancelados + knockback
	var tr: Array = trilha[b]
	var p: Vector3 = tr[0][1]; var y: float = tr[0][2]
	for i in tr.size():
		if float(tr[i][0]) <= t:
			p = tr[i][1]; y = tr[i][2]
			if i + 1 < tr.size():
				var u := (t - float(tr[i][0])) / maxf(float(tr[i + 1][0]) - float(tr[i][0]), 1.0)
				u = clampf(u, 0.0, 1.0)
				var us := u * u * (3.0 - 2.0 * u)
				p = (tr[i][1] as Vector3).lerp(tr[i + 1][1], u)
				y = lerp_angle(float(tr[i][2]), float(tr[i + 1][2]), us)
	var fwd := Vector3(sin(y), 0, cos(y))
	p += fwd * av_total
	for e in kb[b]:
		var k := (t - float(e[0])) / float(e[2])
		if k > 0.0:
			p += (e[1] as Vector3) * eo(k)
	var g := chao(p)
	if na_agua(p) and b.nome != "guarda":
		g.y = POCA_Y - 0.04
	if tremelica.has(b):
		var tm: Array = tremelica[b]
		if t >= float(tm[0]) and t < float(tm[1]):
			var q := int(t) / 2
			g += Vector3(Fx.hh(q, 71) - 0.5, 0, Fx.hh(q, 72) - 0.5) * 0.05
	b.position = g
	b.rotation.y = y

func passo(f_real: int) -> void:
	fr = f_real
	var modo: String = M.arg("modo", "clipe")
	var avanca: float = J.avancar()
	if modo == "quadro":
		# quadro fixo da história (beauty): roda a história até 'alvo' (frames-1 quadros antes) sem juice de tempo
		var alvo_s: float = M.arg("s", 90.0)
		var frames: int = M.arg("frames", 3)
		s = minf(alvo_s - float(frames - 1 - f_real), alvo_s)
	else:
		if f_real == 0:
			s = float(M.arg("s0", 0.0))
		else:
			s += avanca
	sf = int(floor(s + 0.0001))
	var t := f_real / 60.0
	M.gset("vento", Vector4(0.6, -0.3, 0.4, t))
	M.gset("resp", Vector4(0.25, -10.0, 0.0, 0.0))
	mundo.passo(t)
	# r1: posa ANTES dos contatos (a arma lida no contato é a do próprio quadro do contato)
	for b in bonecos:
		pose_em(b, s)
	# contatos: disparam no quadro da história em que a animação chega ao contato
	if sf != sf_ant:
		for c in contatos:
			if int(c[0]) > sf_ant and int(c[0]) <= sf:
				if modo == "quadro" and int(c[0]) < sf - 40:
					continue
				(c[1] as Callable).call()
		sf_ant = sf
	# poses de todos (tempo float: a câmera lenta é lisa)
	for b in bonecos:
		pose_em(b, s)
	for b in bonecos:
		b.passo(J.congelado())
		if rosto_ate.has(b) and sf >= int(rosto_ate[b]):
			b.rosto("")
			rosto_ate.erase(b)
		if morto.has(b) and sf >= int(morto[b]):
			b.visible = false
	telegrafia()
	# ossos para os smears (história)
	gravar("cav:espada", cav, "espada")
	gravar("cav:escudo", cav, "escudo")
	# eventos que seguem os ossos vivos
	var ve: Dictionary = ev["visgo"]
	if sf < F_SOLTA:
		ve["de"] = arq.osso_global("arco").origin
	var ec: Dictionary = ev["corrente"]
	ec["ponta"] = mag.osso_global("cristal").origin
	for i in 3:
		var e: Dictionary = ev["espada%d" % (i + 1)]
		e["heroi"] = cav.global_position
	ev["escudo"]["heroi"] = cav.global_position
	var fl: Dictionary = ev["flecha"]
	if sf < F_ARQ2 + 11:
		fl["de"] = arq.osso_global("arco").origin
	var eb: Dictionary = ev["bencao"]
	var pb: Vector3 = cle.osso_global("prop").origin + Vector3(0, 0.12, 0)
	if sf <= F_BEN + 16:
		eb["p"] = pb
	eb["base"] = cle.global_position
	var ep: Dictionary = ev["prumo"]
	ep["de"] = cle.osso_global("hand.L").origin
	ep["para"] = cav.osso_global("prop").origin
	if sf < F_BEN + 16:
		prumo.global_position = pb + Vector3(0, -0.05, 0)
		prumo.rotation = Vector3(0, 0, sin(t * 3.0) * 0.15)
	elif sf >= F_PEGA + 64:
		prumo.global_position = cav.osso_global("prop").origin
		prumo.rotation = Vector3(0, 0, sin(t * 4.0) * 0.12 * exp(-float(sf - F_PEGA - 64) / 40.0))
	luzes_herois()
	cenario(t)
	bases_passo()
	if M.arg("nofx", 0) == 0:
		fx.passo(sf)
		tele_chao = true
		telegrafia()
		tele_chao = false
	camera()
	if pos:
		pos.passo(f_real, clampf(J.trauma - 0.35, 0.0, 0.4) * 0.012)

var tele_chao := false
func telegrafia() -> void:
	# o magenta dos inimigos pulsa e cresce na telegrafia (o "vai bater")
	for b in carn + [guarda, isca]:
		var a: Array = agenda[b]
		var k := 1.0
		for c in a:
			if c[1] == "telegrafa" and s >= float(c[0]) and s < float(c[0]) + b.dur("telegrafa") * 60.0 / float(c[2]):
				k = 1.6 + 1.4 * (0.5 + 0.5 * sin(s * 0.9))
				# r2b: telegrafia no chão: preenchimento que cresce do centro até a borda (pelo tempo de carga),
				# borda de 1-2 px no magenta do inimigo; nada de traço grosso
				if (b == guarda or b == isca) and tele_chao:
					var dur_t: float = b.dur("telegrafa") * 60.0 / float(c[2])
					var u := clampf((s - float(c[0])) / maxf(dur_t, 1.0), 0.0, 1.0)
					var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
					var R := 1.05 if b == guarda else 0.8
					fx.marca_externa(900 + (1 if b == guarda else 2), "tele", chao(b.global_position + fw * R * 0.85), R, 6,
						{"prog": eo(u), "idade": 0.0, "cor": Color(0.94, 0.24, 0.62)})
		b.todos("emis_k", k)

func bases_passo() -> void:
	# r2b: o anel de cada jogador segue o herói e gira com ele (a cunha marca a frente)
	for b in bases:
		var an: MeshInstance3D = bases[b]
		var g: Vector3 = b.global_position
		var y := chao(g).y
		if na_agua(g):
			y = maxf(y, POCA_Y + 0.02)
		an.global_position = Vector3(g.x, y + 0.03, g.z)
		an.rotation.y = b.rotation.y

func luzes_herois() -> void:
	# poças de luz quente pintadas das lanternas de cinto (lq0..lq3): o chão em volta de cada herói esquenta
	for i in herois.size():
		var b = herois[i]
		var lp: Vector3 = b.osso_global("lanterna").origin if b.skel.find_bone("lanterna") >= 0 else b.global_position + Vector3(0, 0.5, 0)
		var trem := 1.0 + 0.05 * sin(fr * 0.31 + i * 1.7) + 0.03 * sin(fr * 0.77 + i)
		M.gset("lq%d" % i, Vector4(lp.x, lp.y - 0.55, lp.z, (1.15 if b.nome != "clerigo" else 1.5) * trem))


func cenario(t: float) -> void:
	# lanternas dos postes: balançam e tremulam com o choque do golpe (pêndulo amortecido)
	var cs: float = J.choque_s
	for i in mundo.halos_postes.size():
		var hl: MeshInstance3D = mundo.halos_postes[i]
		var p0: Vector3 = halos0[i]
		var d := Vector2(p0.x - J.choque_p.x, p0.z - J.choque_p.z).length()
		var tl := cs - d / 9.0
		var w := 0.0
		if tl > 0.0:
			w = J.choque_w * smoothstep(9.0, 1.0, d) * exp(-tl * 2.2)
		var sw := sin(tl * 9.0) * w
		var vento_sw := sin(t * 1.3 + i * 2.0) * 0.012
		hl.position = p0 + Vector3(sw * 0.07 + vento_sw, -absf(sw) * 0.01, sw * 0.04)
		var trem := 1.0 + 0.05 * sin(t * 11.0 + i * 2.1) + 0.03 * sin(t * 17.0 + i) - 0.35 * absf(sw) * (0.5 + 0.5 * sin(t * 40.0))
		hl.material_override.set_shader_parameter("forca", (0.9 if pc else 0.6) * trem)
		if i < luzes_postes.size():
			luzes_postes[i].position = hl.position
			luzes_postes[i].light_energy = 2.1 * trem
		if i + 3 < 10 and i + 5 <= 9 and i >= 2:
			pass

# ------------------------------------------------------------------ câmera cinematográfica
# chaves [s, alvo, distância, pitch, yaw, fov]; entre chaves, easing suave. Volta à câmera de jogo no fim.
func cam_chaves() -> Array:
	var gm := [Vector3(0.6, 0.0, 1.3), 16.0, 46.0, 0.0, 28.0]   # câmera de jogo
	var pa := chao(P_ARQ); var pm := chao(P_MAG); var pg := chao(P_GUA); var pcv := chao(P_CAV); var pcl := chao(P_CLE)
	var meio_am := pa.lerp(pm, 0.5)
	var meio_cg := pcv.lerp(pg, 0.5)
	return [
		[-30, meio_am + Vector3(0.2, 0.5, 0.2), 9.0, 34.0, -4.0, 32.0],
		[F_SOLTA - 2, pa.lerp(pm, 0.42) + Vector3(0, 0.55, 0), 7.8, 27.0, -2.0, 32.0],
		[F_VISGO + 2, pm.lerp(pa, 0.3) + Vector3(0, 0.5, 0), 6.2, 20.0, -16.0, 32.0],
		[F_COR - 6, pm + Vector3(0.1, 0.55, 0.0), 5.2, 18.0, -12.0, 32.0],
		[F_COR + 6, pm + Vector3(0.3, 0.3, -0.3), 10.5, 36.0, -4.0, 32.0],
		[F_COR + 34, pm + Vector3(0.6, 0.3, -0.2), 11.5, 38.0, 4.0, 32.0],
		[F_C1 - 14, meio_cg + Vector3(0, 0.55, 0), 6.4, 26.0, -8.0, 30.0],
		[F_C3 + 10, meio_cg + Vector3(0.1, 0.5, 0), 5.4, 22.0, -4.0, 30.0],
		[F_ESC + 14, meio_cg + Vector3(0.5, 0.5, 0), 6.0, 24.0, -10.0, 30.0],
		[F_BEN - 4, pcv.lerp(pcl, 0.5) + Vector3(0.2, 0.6, 0), 6.2, 24.0, -8.0, 30.0],
		[F_PEGA + 10, pcv.lerp(pcl, 0.4) + Vector3(0, 0.7, 0), 5.6, 30.0, -6.0, 30.0],
		[F_ARQ2 - 2, gm[0], gm[1], gm[2], gm[3], gm[4]],
		[F_FIM + 100, gm[0], gm[1], gm[2], gm[3], gm[4]],
	]

# r1: CAIXA SEGURA. Afasta a câmera até todos os pontos (atacante e alvo, pés e cabeça) caberem em 'caixa' da tela
# (0,7 = 70% do quadro, com folga para o soco de zoom de até 8%).
func enquadra(alvo: Vector3, dist: float, pitch: float, yaw: float, fov: float, pts: Array, caixa := 0.66) -> float:
	var asp := 16.0 / 9.0
	var tv := tan(deg_to_rad(fov) * 0.5); var th := tv * asp
	for it in 14:
		var back := Vector3(sin(yaw), 0, cos(yaw))
		var pos := alvo + back * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0)
		var b := Basis.looking_at(alvo - pos, Vector3.UP)
		var pior := 0.0
		for q in pts:
			var v: Vector3 = (q as Vector3) - pos
			var z := -v.dot(b.z)
			if z < 0.1:
				pior = 9.0; break
			pior = maxf(pior, maxf(absf(v.dot(b.x)) / (z * th), absf(v.dot(b.y)) / (z * tv)))
		if pior <= caixa:
			break
		dist *= 1.0 + minf(pior / caixa - 1.0, 0.5) * 0.8 + 0.02
	return dist

func par_pts(a: Node3D, b: Node3D, ha := 1.05, hb := 1.3) -> Array:
	return [a.global_position, a.global_position + Vector3(0, ha, 0), b.global_position, b.global_position + Vector3(0, hb, 0)]

func camera() -> void:
	var ch := cam_chaves()
	var a: Array = ch[0]; var b: Array = ch[-1]; var u := 0.0
	for i in ch.size() - 1:
		if s >= float(ch[i][0]) and s < float(ch[i + 1][0]):
			a = ch[i]; b = ch[i + 1]
			u = (s - float(a[0])) / (float(b[0]) - float(a[0]))
	if s >= float(ch[-1][0]):
		a = ch[-1]; b = ch[-1]
	u = u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	if M.arg("camjogo", 0) == 1:
		a = [0, Vector3(0.6, 0.0, 1.3), 16.0, 46.0, 0.0, 28.0]; b = a
	var alvo: Vector3 = (a[1] as Vector3).lerp(b[1], u)
	var dist := lerpf(a[2], b[2], u)
	var pitch := deg_to_rad(lerpf(a[3], b[3], u))
	var yaw := deg_to_rad(lerpf(a[4], b[4], u))
	var fov := lerpf(a[5], b[5], u)
	# r1: no duelo do Cavaleiro a câmera mira o MEIO entre ele e o Guarda (15% puxado para o lado do Guarda) e os dois
	# ficam sempre dentro da caixa segura, inclusive no golpe descendente e no soco de zoom
	var fim_duelo := float(F_ESC + 38)
	if s >= float(F_C1 - 20) and s < fim_duelo and guarda.visible:
		var w := clampf((s - float(F_C1 - 20)) / 14.0, 0.0, 1.0) * clampf((fim_duelo - s) / 14.0, 0.0, 1.0)
		var meio: Vector3 = cav.global_position.lerp(guarda.global_position, 0.65) + Vector3(0, 0.5, 0)
		alvo = alvo.lerp(meio, w)
		dist = lerpf(dist, minf(enquadra(alvo, dist, pitch, yaw, fov, par_pts(cav, guarda, 1.05, 1.5)), dist * 1.3), w)
	if M.args.has("cam"):
		var c: PackedStringArray = String(M.arg("cam", "")).split(",")
		alvo = Vector3(float(c[0]), float(c[1]), float(c[2])); dist = float(c[3]); pitch = deg_to_rad(float(c[4])); yaw = deg_to_rad(float(c[5])); fov = float(c[6])
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var pos := alvo + back * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0)
	var xf := Transform3D(Basis.looking_at(alvo - pos, Vector3.UP), pos)
	J.aplicar_camera(cam, xf, fov, dist / 5.0)
	if cam.attributes is CameraAttributesPractical:
		var ca: CameraAttributesPractical = cam.attributes
		ca.dof_blur_far_distance = dist + 10.0
