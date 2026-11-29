extends Node3D
# Banco de prova dos EFEITOS v3, no terraço da Poça (o mundo da v2). Modos:
#   modo=folha   13 linhas (Corrente, Visgo, espada, escudo, flecha, Estalo, maça, bênção, Prumo, esporos,
#                chama+geodo, goteira, morte) x 3 momentos
#                (antecipação, pico, decaimento); salva um PNG por célula em celulas=<pasta>
#   modo=um      uma célula só: efeito=<nome> k=<quadro relativo ao pico>
#   modo=clipe   os efeitos em sequência, com hit-stop, tremor por trauma² e câmera que acompanha
#   modo=mapa    vista de cima do terraço (para posicionar as estações)
const Boneco = preload("res://boneco.gd")
const Mundo = preload("res://mundo.gd")
const Fx = preload("res://fx/fx.gd")

var M
var cam: Camera3D
var mundo
var fx
var pc := false
var alt := {}
var cri; var cri2; var gan; var esc; var cov
var ouv := []          # Ouvidores na poça
var alvoP; var alvoV; var alvoM
var prumo: Node3D
var armas := {}       # adereços de arma da cena de prova (no jogo, a arma é do personagem)
var cam_alvo := Vector3.ZERO
var resp_x := 0.25

const CP := Vector3(0.3, 0, 0.2)
const G0 := Vector3(-4.6, 0, 2.3)
const E0 := Vector3(1.2, 0, 5.6)
const POSTE_I := 2
const CORT := Vector3(-13.0, 0.0, 5.5)
const FUNGOS := Vector3(-6.5, 0.0, 8.5)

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

func montar(main) -> void:
	M = main
	pc = M.arg("pc", 0) == 1
	Fx.registrar_globais()
	cam = Camera3D.new()
	cam.fov = M.arg("fov", 30.0)
	cam.near = 0.2
	cam.far = 2500.0
	add_child(cam)
	cam.current = true
	ambiente()
	mundo = Mundo.new()
	add_child(mundo)
	mundo.construir({"pc": pc, "lite": false})
	alt = mundo.dados["altura"]
	# a água passa a usar o shader novo (mesmos parâmetros + Corrente v3)
	mundo.agua_mat.shader = load("res://fx/fx_agua.gdshader")
	# as cortinas de goteira antigas saem (a goteira v3 é um efeito)
	for mi in mundo.get_children():
		if mi is MeshInstance3D and mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader and (mi.material_override as ShaderMaterial).shader.resource_path.ends_with("cortina.gdshader"):
			mi.visible = false
	vinheta()
	fx = Fx.new()
	add_child(fx)
	fx.iniciar(pc, cam, Callable(self, "h"))
	elenco()
	if pc:
		for i in mundo.postes.size():
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.64, 0.3); l.omni_range = 3.8; l.omni_attenuation = 1.4; l.light_energy = 1.3
			l.light_volumetric_fog_energy = 1.5
			l.position = mundo.postes[i]
			add_child(l)

func vinheta() -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(2, 2)
	mi.mesh = q
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/vinheta.gdshader")
	m.set_shader_parameter("forca", M.arg("vinheta", 0.5))
	m.render_priority = 100
	mi.material_override = m
	mi.extra_cull_margin = 10000.0
	mi.position = Vector3(0, 0, -1.0)
	cam.add_child(mi)

func ambiente() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("1a2230")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.BLACK
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if pc:
		# [PC] glow controlado (só o que passa de 1,0: miolos de efeito e chamas), névoa volumétrica que pega a luz
		e.glow_enabled = true
		e.glow_intensity = M.arg("glow", 0.55)
		e.glow_bloom = 0.0
		e.glow_hdr_threshold = 1.0
		e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		e.set_glow_level(0, 0.0); e.set_glow_level(1, 1.0); e.set_glow_level(2, 0.8); e.set_glow_level(3, 0.5); e.set_glow_level(4, 0.3)
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = M.arg("vol_dens", 0.008)
		e.volumetric_fog_albedo = Color(0.35, 0.4, 0.5)
		e.volumetric_fog_length = 40.0
		e.volumetric_fog_detail_spread = 1.5
		e.volumetric_fog_anisotropy = 0.5
		e.volumetric_fog_temporal_reprojection_enabled = M.arg("modo", "folha") == "clipe"
	env.environment = e
	add_child(env)
	M.gset("nevoa_cor", Vector4(0.055, 0.075, 0.115, 1.0) if pc else Vector4(0.03, 0.045, 0.075, 1.0))
	M.gset("nevoa_par", Vector4(25.0, 250.0, 0.3, 0.4))
	M.gset("nevoa_alt", Vector4(-1.5, 0.012, 0.0, 4.0))
	M.gset("nevoa_alt_cor", Vector4(0.075, 0.1, 0.14, 1.0) if pc else Vector4(0.045, 0.065, 0.095, 1.0))
	M.gset("vento", Vector4(0.6, -0.3, 0.4, 0.0))
	M.base_luz(150.0, 62.0, 1.0)
	M.sol.light_color = Color("9fb4d0")
	M.sol.shadow_enabled = pc
	M.sol.directional_shadow_max_distance = 40.0

func novo(n: String, p: Vector3, yaw: float) -> Node3D:
	var b = Boneco.new()
	add_child(b)
	b.setup(n)
	b.jogo = true
	b.position = chao(p)
	b.rotation.y = yaw
	if b.has_method("springs_default"):
		b.springs_default()
	return b

func yaw_para(a: Vector3, b: Vector3) -> float:
	return atan2(b.x - a.x, b.z - a.z)

func elenco() -> void:
	cri = novo("cristaleira", CP, deg_to_rad(-15.0))
	cri.position.y = h(CP.x, CP.z) - 0.04
	for o in [Vector3(-1.6, 0, 0.9), Vector3(1.5, 0, -1.0), Vector3(1.8, 0, 1.0), Vector3(-1.2, 0, -1.3)]:
		var p: Vector3 = CP + o
		ouv.append(novo("ouvidor", p, yaw_para(p, CP)))
	gan = novo("gancheiro", G0, deg_to_rad(110.0))
	alvoP = novo("ouvidor", G0 + Vector3(0.85, 0, -0.3), deg_to_rad(-70.0))
	esc = novo("escorador", E0, deg_to_rad(90.0))
	alvoV = novo("ouvidor", E0 + Vector3(1.25, 0, 0.0), deg_to_rad(-90.0))
	cri2 = novo("cristaleira", E0 + Vector3(0.2, 0, -0.95), deg_to_rad(80.0))
	cov = novo("coveira", G0 + Vector3(-0.2, 0, 0.9), deg_to_rad(100.0))
	alvoM = alvoV
	prumo = Boneco.new()
	add_child(prumo)
	prumo.setup("prumo")
	prumo.scale = Vector3.ONE * 0.9
	prumo.visible = false
	for b in [cri, cri2, gan, esc, cov, alvoP, alvoV] + ouv:
		if b.ap:
			b.pose("idle", 0.0)
	armas["espada"] = arma_espada()
	armas["escudo"] = arma_escudo()
	armas["arco"] = arma_arco()
	armas["maca"] = arma_maca()
	armas["simbolo"] = arma_simbolo()
	for k in armas:
		add_child(armas[k])
		armas[k].visible = false

# ---- os heróis de prova são os da v2 (a frente de personagens entrega os das classes clássicas); aqui eles
# ganham a ARMA da classe e escondem o adereço antigo, para o efeito ler no contexto certo.
const OSSOS_FORA := {"escorador": ["viga", "prop"], "gancheiro": ["gancho", "adaga", "prop"], "coveira": ["prop"]}
func sem_aderecos() -> void:
	for b in [esc, gan, cov]:
		for o in OSSOS_FORA.get(b.nome, []):
			var i: int = b.skel.find_bone(o)
			if i >= 0:
				b.skel.set_bone_pose_scale(i, Vector3.ONE * 0.001)

func _mat_arma(cor: Color, metal := 0.0, rug := 0.7, emis := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.metallic = metal
	m.roughness = rug
	# preenchimento: a caverna não tem luz ambiente; o adereço de prova ganha um pouco de luz própria
	m.emission_enabled = true
	m.emission = emis if emis != Color.BLACK else cor * 0.3
	return m

func _peca(pai: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, esc_ := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = mat
	mi.position = pos; mi.rotation = rot; mi.scale = esc_
	pai.add_child(mi)
	return mi

func _caixa(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(x, y, z); return b

func _cil(r0: float, r1: float, hh_: float, seg := 10) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r0; c.bottom_radius = r1; c.height = hh_; c.radial_segments = seg; c.rings = 1
	return c

func arma_espada() -> Node3D:
	# origem na pegada, +Y ao longo da lâmina (como fx.arma_xf)
	var r := Node3D.new()
	var aco := _mat_arma(Color(0.62, 0.66, 0.7), 0.75, 0.38)
	var couro := _mat_arma(Color(0.3, 0.19, 0.12), 0.0, 0.85)
	var latao := _mat_arma(Color(0.72, 0.52, 0.24), 0.7, 0.45)
	_peca(r, _caixa(0.085, 0.66, 0.016), aco, Vector3(0, 0.47, 0))
	var ponta := PrismMesh.new(); ponta.size = Vector3(0.085, 0.1, 0.016)
	_peca(r, ponta, aco, Vector3(0, 0.85, 0))
	_peca(r, _caixa(0.24, 0.035, 0.04), latao, Vector3(0, 0.13, 0))
	_peca(r, _cil(0.02, 0.022, 0.16, 8), couro, Vector3(0, 0.04, 0))
	var pomo := SphereMesh.new(); pomo.radius = 0.032; pomo.height = 0.064
	_peca(r, pomo, latao, Vector3(0, -0.05, 0))
	return r

func arma_escudo() -> Node3D:
	# escudo redondo de tábuas com aro de ferro e cravos; a face aponta para +Z (a direção do golpe)
	var r := Node3D.new()
	var mad := _mat_arma(Color(0.56, 0.36, 0.2), 0.0, 0.9)
	var ferro := _mat_arma(Color(0.42, 0.42, 0.45), 0.6, 0.55)
	_peca(r, _cil(0.34, 0.34, 0.05, 20), mad, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	var aro := TorusMesh.new(); aro.inner_radius = 0.31; aro.outer_radius = 0.36; aro.rings = 20; aro.ring_segments = 6
	_peca(r, aro, ferro, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	var bossa := SphereMesh.new(); bossa.radius = 0.08; bossa.height = 0.08; bossa.is_hemisphere = true
	_peca(r, bossa, ferro, Vector3(0, 0, 0.02), Vector3(PI * 0.5, 0, 0))
	for i in 8:
		var a := TAU * i / 8.0
		var cr := SphereMesh.new(); cr.radius = 0.018; cr.height = 0.036
		_peca(r, cr, ferro, Vector3(cos(a) * 0.26, sin(a) * 0.26, 0.03))
	return r

func arma_arco() -> Node3D:
	# arco longo: origem na empunhadura, +Y para cima, +Z para o alvo; as pontas encontram a corda de fx._corda
	var r := Node3D.new()
	var mad := _mat_arma(Color(0.36, 0.22, 0.12), 0.0, 0.75)
	var couro := _mat_arma(Color(0.2, 0.13, 0.09), 0.0, 0.9)
	var N := 12
	for i in N:
		var y0 := -0.58 + 1.16 * i / N; var y1 := -0.58 + 1.16 * (i + 1) / N
		var z0 := -0.1 + 0.1 * (1.0 - pow(y0 / 0.58, 2.0)); var z1 := -0.1 + 0.1 * (1.0 - pow(y1 / 0.58, 2.0))
		var a := Vector3(0, y0, z0); var b := Vector3(0, y1, z1)
		var L := (b - a).length()
		var rr := 0.022 - 0.01 * absf((y0 + y1) * 0.5) / 0.58
		var mi := _peca(r, _cil(rr, rr, L, 6), mad, (a + b) * 0.5)
		mi.look_at_from_position((a + b) * 0.5, b, Vector3.RIGHT)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_peca(r, _cil(0.028, 0.028, 0.14, 8), couro, Vector3.ZERO)
	return r

func arma_maca() -> Node3D:
	# maça de guerra: cabo de madeira com fita de couro, cabeça de flanges de ferro com aro de latão
	var r := Node3D.new()
	var mad := _mat_arma(Color(0.34, 0.22, 0.13), 0.0, 0.85)
	var ferro := _mat_arma(Color(0.36, 0.36, 0.38), 0.7, 0.5)
	var latao := _mat_arma(Color(0.75, 0.55, 0.25), 0.7, 0.45)
	_peca(r, _cil(0.024, 0.028, 0.7, 8), mad, Vector3(0, 0.3, 0))
	var cab := SphereMesh.new(); cab.radius = 0.09; cab.height = 0.2
	_peca(r, cab, ferro, Vector3(0, 0.68, 0))
	for i in 6:
		var a := TAU * i / 6.0
		_peca(r, _caixa(0.03, 0.2, 0.09), ferro, Vector3(cos(a) * 0.08, 0.68, sin(a) * 0.08), Vector3(0, -a, 0))
	var aro := TorusMesh.new(); aro.inner_radius = 0.035; aro.outer_radius = 0.055; aro.rings = 10; aro.ring_segments = 6
	_peca(r, aro, latao, Vector3(0, 0.56, 0))
	return r

func arma_simbolo() -> Node3D:
	# símbolo sagrado erguido: sol de latão com 8 raios num cabo curto
	var r := Node3D.new()
	var latao := _mat_arma(Color(0.85, 0.64, 0.3), 0.7, 0.4, Color(0.6, 0.4, 0.12))
	var mad := _mat_arma(Color(0.34, 0.22, 0.13), 0.0, 0.85)
	_peca(r, _cil(0.02, 0.02, 0.36, 8), mad, Vector3(0, -0.22, 0))
	_peca(r, _cil(0.075, 0.075, 0.025, 16), latao, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	for i in 8:
		var a := TAU * i / 8.0
		var L := 0.07 if i % 2 == 0 else 0.045
		_peca(r, _caixa(0.022, L, 0.02), latao, Vector3(cos(a), sin(a), 0) * (0.075 + L * 0.5), Vector3(0, 0, a - PI * 0.5))
	return r

func ponta_cajado(b) -> Vector3:
	# cristal na ponta do cajado da Maga (osso 'prop' da Cristaleira de prova)
	var xf: Transform3D = b.osso_global("prop")
	return xf.origin + xf.basis.z.normalized() * PONTA_CAJADO

# ------------------------------------------------------------------ estações (efeito -> evento e câmera)
var ESTACOES := {}
const PONTA_CAJADO := 0.62
const ALVO_FLECHA := Vector3(2.9, 0, 0.9)
func estacoes() -> void:
	var gp: Vector3 = chao(G0); var cp: Vector3 = chao(CP); cp.y = -0.07
	var ep: Vector3 = chao(E0)
	var dirV: Vector3 = (alvoV.global_position - ep); dirV.y = 0; dirV = dirV.normalized()
	var caps := []
	for q in mundo.dados["fungo_peq"]:
		var p := Mundo.bl(q)
		if p.distance_to(FUNGOS) < 3.2 and float(q[4]) > 0.9:
			caps.append(p + Vector3(0, 1.0 * float(q[4]), 0))
	caps = caps.slice(0, 5)
	var cvp: Vector3 = chao(cov.position)
	var dirC := Vector3(1, 0, -0.35).normalized()
	var mao_arco: Vector3 = gp + Vector3(0, 0.62, 0)
	ESTACOES = {
		"corrente": {"ev": {"o": cp, "ponta": cri.global_position + Vector3(0.35, 1.25, 0.2), "alvos": ouv, "agua": mundo.agua_mat}, "cam": [cp + Vector3(0, 0.5, 0), 8.5, 38.0, 0.0]},
		"visgo": {"ev": {"de": mao_arco + Vector3(0.2, 0.15, -0.05), "alvo": cri, "choque_de": ouv[2].global_position + Vector3(0, 0.4, 0)}, "cam": [cp + Vector3(-1.4, 0.7, 0.6), 5.8, 24.0, -20.0]},
		"espada": {"ev": {"heroi": ep, "dir": dirV, "golpe": 3, "alvo": alvoV}, "cam": [ep + dirV * 0.7 + Vector3(0, 0.6, 0), 4.6, 22.0, 25.0]},
		"escudo": {"ev": {"heroi": ep, "dir": dirV, "alvo": alvoV}, "cam": [ep + dirV * 0.8 + Vector3(0, 0.5, 0), 5.0, 22.0, 30.0]},
		"flecha": {"ev": {"de": mao_arco, "para": chao(G0 + ALVO_FLECHA) + Vector3(0, 0.5, 0), "alvo": alvoP, "carga": 1.0, "tipo": "comum"}, "cam": [gp + ALVO_FLECHA * 0.5 + Vector3(0, 0.6, 0), 5.0, 22.0, -15.0]},
		"estalo": {"ev": {"alvo": ouv[2], "cadeia": [ouv[1], ouv[0]], "ponta_fn": func(_f): return ponta_cajado(cri)}, "cam": [cp + Vector3(0.6, 0.6, 0.0), 6.2, 30.0, -15.0]},
		"maca": {"ev": {"heroi": cvp, "dir": dirC, "alvo": alvoP}, "cam": [cvp + dirC * 0.6 + Vector3(0, 0.6, 0), 4.6, 22.0, 62.0]},
		"bencao": {"ev": {"p": cvp + Vector3(0.12, 1.45, -0.05), "base": cvp, "aliados": [gan], "R": 1.8}, "cam": [cvp + Vector3(0.3, 0.8, -0.4), 6.0, 22.0, 75.0]},
		"prumo": {"ev": {"de": gp + Vector3(0.15, 0.85, 0.0), "para": cri.global_position + Vector3(0.25, 0.95, 0.25), "no_prumo": prumo, "cor_lanc": Color("7cd04a"), "cor_rec": Color("3e7cf0")}, "cam": [gp.lerp(cp, 0.5) + Vector3(0, 0.8, 0), 7.5, 30.0, 0.0]},
		"esporos": {"ev": {"centro": chao(FUNGOS), "caps": caps}, "cam": [chao(FUNGOS) + Vector3(0, 1.3, -1.0), 8.0, 20.0, 15.0]},
		"chama": {"ev": {"alvo": esc, "osso": "chama", "escala": 0.2}, "cam": [ep.lerp(cri2.global_position, 0.5) + Vector3(0, 0.9, 0), 4.2, 12.0, 90.0]},
		"goteira": {"ev": {"p": chao(CORT)}, "cam": [chao(CORT) + Vector3(0, 1.6, 0), 7.0, 14.0, 0.0]},
		"morte": {"ev": {"alvo": alvoM}, "cam": [alvoM.global_position + Vector3(0, 0.6, 0), 4.2, 26.0, 10.0]},
	}

func camera_em(c: Array, off := Vector3.ZERO) -> void:
	var alvo: Vector3 = c[0]
	var dist: float = c[1]; var pitch := deg_to_rad(float(c[2])); var yaw := deg_to_rad(float(c[3]))
	var back := Vector3(sin(yaw), 0, cos(yaw))
	cam.position = alvo + back * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0) + off
	cam.look_at(alvo + off * 0.6, Vector3.UP)

# ------------------------------------------------------------------ folha
const LINHAS := [["corrente", [-6, 2, 34]], ["visgo", [-6, 3, 76]], ["espada", [-5, 0, 9]], ["escudo", [-2, 1, 14]],
	["flecha", [-14, 0, 9]], ["estalo", [-6, 1, 12]], ["maca", [-4, 1, 16]], ["bencao", [-10, 3, 44]],
	["prumo", [-12, 0, 12]], ["esporos", [-30, 8, 90]], ["chama", [-8, 3, 40]], ["goteira", [-12, 3, 50]], ["morte", [0, 30, 70]]]
const F0 := 1000
var celulas := []
var ev_atual := {}
var evs := []

func preparar(nome: String, k: int, vazio := false) -> void:
	# coloca o mundo no quadro F0 + k com só este efeito ativo (e o geodo junto da chama); vazio = sem efeito (custo base)
	fx.limpar()
	evs.clear()
	var est: Dictionary = ESTACOES[nome]
	var d: Dictionary = (est["ev"] as Dictionary).duplicate()
	if not vazio:
		ev_atual = fx.disparar(nome, F0, d)
		evs.append(ev_atual)
	if nome == "chama" and not vazio:
		fx.disparar("geodo", F0, {"alvo": cri2})
	if nome == "morte" and not vazio:
		# o golpe que mata é o golpe descendente do Cavaleiro (o terceiro do combo)
		var e2: Dictionary = (ESTACOES["espada"]["ev"] as Dictionary).duplicate()
		e2["alvo"] = null
		evs.append(fx.disparar("espada", F0, e2))
	var f := F0 + k
	var t := f / 60.0
	M.gset("vento", Vector4(0.6, -0.3, 0.4, t))
	M.gset("resp", Vector4(0.25, -10.0, 0.0, 0.0))
	mundo.passo(t)
	mundo.agua_mat.set_shader_parameter("corrente", 0.0)
	mundo.agua_mat.set_shader_parameter("carga", 0.0)
	poses(nome, k)
	camera_em(est["cam"])
	fx.passo(f)

# arma de prova: segue fx.arma_xf (o mesmo arco do smear)
func mostrar_armas(f: int) -> void:
	for k in armas:
		armas[k].visible = false
	for e in evs:
		var k: int = f - int(e["f0"])
		if k < -int(e["pre"]) - 20 or k > int(e["dur"]):
			continue
		match String(e["tipo"]):
			"espada":
				armas["espada"].visible = true
				armas["espada"].global_transform = fx.arma_xf(e, float(k))
				armas["escudo"].visible = true
				var D: Vector3 = e["dir"]
				var R := Vector3.UP.cross(D).normalized()
				armas["escudo"].global_transform = Transform3D(Basis(R, Vector3.UP, D).rotated(Vector3.UP, 0.9), Vector3(e["heroi"]) + R * 0.3 + Vector3.UP * 0.5 + D * 0.08)
			"escudo":
				armas["escudo"].visible = true
				armas["escudo"].global_transform = fx.arma_xf(e, float(k))
			"flecha", "visgo":
				if k > 30:
					continue
				armas["arco"].visible = true
				var D: Vector3 = fx._alvo_pos(e) - Vector3(e["de"]); D.y = 0.0; D = D.normalized()
				var lado := Vector3.UP.cross(D).normalized()
				var rec := 0.0
				if e.has("voo") and float(k) + float(e["voo"]) >= 0.0:
					var ks := float(k) + float(e["voo"])
					rec = exp(-ks / 5.0) * cos(ks * 0.9)
				armas["arco"].global_transform = Transform3D(Basis(lado, Vector3.UP, D).rotated(lado, rec * 0.25), Vector3(e["de"]) - D * rec * 0.05)
			"maca":
				armas["maca"].visible = true
				armas["maca"].global_transform = fx.arma_xf(e, float(k))
			"bencao":
				armas["simbolo"].visible = true
				var pre := float(e["pre"])
				var sobe := Fx.eo(clampf((k + pre) / (pre * 0.7), 0.0, 1.0))
				var p: Vector3 = Vector3(e["base"]) + Vector3(0.05, 0.7, 0.05)
				armas["simbolo"].global_position = p.lerp(Vector3(e["p"]), sobe)
				armas["simbolo"].look_at(cam.global_position, Vector3.UP)

func poses(nome: String, k: int, f_abs := -1) -> void:
	var t := (F0 + k) / 60.0
	for b in [cri, cri2, gan, esc, cov, alvoP, alvoV]:
		if b.ap:
			b.pose("idle", t)
	for i in ouv.size():
		var eletro := (nome == "corrente" and k >= i and k < 70) or (nome == "estalo" and k >= 4 * i and k < 40)
		ouv[i].pose("eletro" if eletro else "idle", maxf(k - i, 0) / 60.0 if eletro else t + i)
	esc.position = chao(E0)
	alvoV.position = chao(E0 + Vector3(1.25, 0, 0.0))
	alvoP.position = chao(G0 + Vector3(0.85, 0, -0.3)); alvoP.rotation.y = deg_to_rad(-70.0)
	cov.rotation.y = deg_to_rad(100.0)
	if nome == "flecha":
		alvoP.position = chao(G0 + ALVO_FLECHA)
		alvoP.rotation.y = yaw_para(alvoP.position, gan.position)
		if k >= 0 and k < 30:
			alvoP.pose("golpeado", k / 60.0)
	if nome == "corrente":
		cri.pose("poca", (58 + k) / 60.0)
	if nome == "visgo":
		cri.pose("poca", (36 + clampi(k, -20, 30)) / 60.0)
	if nome == "estalo":
		pass
	if nome == "espada" or nome == "morte":
		esc.pose("escorar", (clampi(k + 16, 0, 60)) / 60.0)
		if k >= 0 and k < 40 and nome == "espada":
			alvoV.pose("golpeado", k / 60.0)
	if nome == "escudo":
		var r: Dictionary = fx._escudo_par(ev_atual, float(k))
		esc.position = chao(E0 + Vector3(r["D"]) * float(r["desl"]))
		if k >= 0 and k < 40:
			alvoV.pose("golpeado", k / 60.0)
			alvoV.position = chao(E0 + Vector3(1.25, 0, 0) + Vector3(r["D"]) * 0.9 * Fx.eo(k / 10.0))
	if nome == "maca":
		var dirC := Vector3(1, 0, -0.35).normalized()
		alvoP.position = chao(cov.position + dirC * 1.05)
		alvoP.rotation.y = yaw_para(alvoP.position, cov.position)
		cov.rotation.y = yaw_para(cov.position, alvoP.position)
	if nome == "bencao":
		cov.pose("incensar", clampf((k + 26) / 60.0, 0.0, 1.2))
	if nome == "prumo":
		gan.pose("poca", (136 + clampi(k, -26, 0) + 26) / 60.0 - 26.0 / 60.0)
		cri.pose("poca", (155 + k) / 60.0)
	alvoV.visible = nome != "chama"
	cri2.visible = nome == "chama"
	cov.visible = nome in ["maca", "bencao"]
	gan.visible = nome != "maca"
	alvoP.visible = not (nome in ["bencao"])
	sem_aderecos()
	mostrar_armas(F0 + k if f_abs < 0 else f_abs)

var fase := 0
func passo(fr: int) -> void:
	var modo: String = M.arg("modo", "folha")
	if fr == 0:
		estacoes()
	if modo == "mapa":
		cam.position = Vector3(-4, 40, 1); cam.look_at(Vector3(-4, 0, 1), Vector3(0, 0, -1)); cam.fov = 40.0
		return
	if modo == "um":
		var nome: String = M.arg("efeito", "corrente")
		preparar(nome, M.arg("k", 0))
		return
	if modo == "folha":
		await folha(fr)
		return
	clipe(fr)

func folha(fr: int) -> void:
	var lista := []
	var so: String = M.arg("so", "")
	var custo: bool = M.arg("custo", 0) == 1
	for L in LINHAS:
		if so != "" and not (L[0] in so.split(",")):
			continue
		if custo:
			lista.append([L[0], L[1][1], true])
		for k in L[1]:
			lista.append([L[0], k, false])
	var c := fr / 2
	if c >= lista.size():
		return
	preparar(lista[c][0], lista[c][1], lista[c][2])
	if fr % 2 == 1:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var pasta: String = M.arg("celulas", "/tmp")
		if not lista[c][2]:
			img.save_png("%s/%s_%d.png" % [pasta, lista[c][0], lista[c][1]])
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var ob := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("CELULA %s %d vazio=%s part=%s fitas=%s nos=%d luzes=%d draw=%d obj=%d prim=%d" % [lista[c][0], lista[c][1], str(lista[c][2]), str(fx.est["part"]), str(fx.est["fitas"]), fx.est["nos"], fx.est["luzes"], dc, ob, pr])

# ------------------------------------------------------------------ clipe
# Linha do tempo em quadros da HISTÓRIA (o que para no hit-stop). Cada trecho: [início, estação da câmera].
const TRECHOS := [[0, "chama"], [40, "goteira"], [90, "esporos"], [150, "escudo"], [200, "espada"], [295, "flecha"],
	[345, "visgo"], [395, "corrente"], [450, "estalo"], [490, "maca"], [540, "bencao"], [595, "prumo"]]
const FIM := 645
const PICOS := {"chama": [22], "goteira": [66], "esporos": [140], "escudo": [166], "espada": [213, 224, 248], "flecha": [337],
	"visgo": [372], "corrente": [408], "estalo": [468], "maca": [512], "bencao": [568], "prumo": [624]}
# hit-stop por peso do golpe (quadros reais parados) e câmera lenta curta no golpe final do combo
const HOLDS := {166: 6, 213: 3, 224: 3, 248: 9, 337: 4, 372: 3, 408: 7, 468: 4, 512: 10, 568: 3, 624: 4}
const LENTO := [249, 267]
# tremor (trauma, sobe no quadro de contato)
const TRAUMA := {22: 0.15, 66: 0.2, 140: 0.25, 166: 0.6, 213: 0.3, 224: 0.3, 248: 0.75, 337: 0.35, 372: 0.2, 408: 0.8,
	468: 0.45, 512: 0.9, 568: 0.3, 624: 0.25}
var mapa_t := []
var trauma := 0.0
var zoom := 0.0
var tr_dir := Vector3.ZERO

func montar_tempo() -> void:
	for sf in FIM:
		mapa_t.append(sf)
		if sf >= LENTO[0] and sf < LENTO[1]:
			mapa_t.append(sf)
		if HOLDS.has(sf):
			for i in HOLDS[sf]:
				mapa_t.append(sf)

func disparar_clipe() -> void:
	var E := ESTACOES
	fx.limpar()
	evs.clear()
	var ev := func(nome: String, f0: int, extra := {}) -> Dictionary:
		var d: Dictionary = (E[nome]["ev"] as Dictionary).duplicate() if E.has(nome) else {}
		d.merge(extra, true)
		var e: Dictionary = fx.disparar(nome, f0, d)
		evs.append(e)
		return e
	ev.call("chama", 22)
	evs.append(fx.disparar("geodo", 30, {"alvo": cri2}))
	ev.call("goteira", 66)
	ev.call("esporos", 140, {"dur": 110})
	ev.call("escudo", 166, {"dur": 34})
	for g in [[213, 1], [224, 2], [248, 3]]:
		ev.call("espada", g[0], {"golpe": g[1], "dur": 50 if g[1] < 3 else 90})
	evs.append(fx.disparar("morte", 248, {"alvo": alvoV}))
	ev.call("flecha", 337, {"dur": 40})
	ev.call("visgo", 372, {"choque_k": 408 - 372})
	ev.call("corrente", 408, {"dur": 90})
	ev.call("estalo", 468, {"dur": 40})
	ev.call("maca", 512, {"dur": 28})
	ev.call("bencao", 568, {"dur": 28})
	ev.call("prumo", 624)

func trecho_de(f: int) -> int:
	var ti := 0
	for i in TRECHOS.size():
		if f >= int(TRECHOS[i][0]):
			ti = i
	return ti

func clipe(fr: int) -> void:
	if fr == 0:
		montar_tempo()
		disparar_clipe()
		print("CLIPE quadros reais: ", mapa_t.size())
	var f: int = mapa_t[mini(fr, mapa_t.size() - 1)]
	var t := fr / 60.0
	M.gset("vento", Vector4(0.6, -0.3, 0.4, t))
	M.gset("resp", Vector4(0.25, -10.0, 0.0, 0.0))
	mundo.passo(t)
	mundo.agua_mat.set_shader_parameter("corrente", 0.0)
	mundo.agua_mat.set_shader_parameter("carga", 0.0)
	var ti := trecho_de(f)
	var nome: String = TRECHOS[ti][1]
	# k relativo ao pico mais próximo já passado (ou ao próximo, na antecipação)
	var picos: Array = PICOS[nome]
	var pk: int = picos[0]
	for q in picos:
		if f >= int(q) - 12:
			pk = q
	var ev_n := {}
	for e in evs:
		if String(e["tipo"]) == nome and int(e["f0"]) == pk:
			ev_n = e
	ev_atual = ev_n
	poses(nome, f - pk, f)
	if nome == "corrente" or nome == "visgo":
		cri.pose("poca", (36 + clampi(f - 372, -20, 30)) / 60.0 if f < 395 else (58 + f - 408) / 60.0)
	# o Ouvidor empurrado pelo escudo volta ao lugar antes do combo
	if nome == "escudo" and f - 166 > 18:
		var r: Dictionary = fx._escudo_par(ev_n, float(f - 166))
		alvoV.position = chao(E0 + Vector3(1.25, 0, 0) + Vector3(r["D"]) * 0.9 * (1.0 - Fx.eo((f - 184) / 16.0)))
	alvoV.visible = (f >= 40 and f < 330)
	cri2.visible = nome == "chama"
	cov.visible = nome in ["maca", "bencao"]
	gan.visible = nome != "maca"
	alvoP.visible = nome in ["prumo", "maca", "flecha"]
	# câmera: corte por trecho, empurrão lento dentro do trecho, punch no contato e tremor DIRECIONAL por trauma²
	var c: Array = (ESTACOES[nome]["cam"] as Array).duplicate()
	var f_ini: int = TRECHOS[ti][0]
	var f_fim: int = TRECHOS[ti + 1][0] if ti + 1 < TRECHOS.size() else FIM
	var u := clampf(float(f - f_ini) / float(f_fim - f_ini), 0.0, 1.0)
	if nome == "corrente":
		var cv: Array = ESTACOES["visgo"]["cam"]
		var a := Fx.eo(clampf(float(f - f_ini) / 18.0, 0.0, 1.0))
		c = [(cv[0] as Vector3).lerp(c[0], a), lerpf(cv[1], c[1], a), lerpf(cv[2], c[2], a), lerpf(cv[3], c[3], a)]
	if TRAUMA.has(f) and (fr == 0 or mapa_t[fr - 1] != f):
		trauma = maxf(trauma, TRAUMA[f])
		zoom = maxf(zoom, TRAUMA[f] * 0.1)
		tr_dir = Vector3.ZERO
		if ev_n.has("dir"):
			tr_dir = Vector3(ev_n["dir"])
		if nome in ["espada", "maca"] and int(ev_n.get("golpe", 3)) == 3:
			tr_dir = Vector3.DOWN
	c[1] = float(c[1]) * (1.0 - 0.06 * u) * (1.0 - zoom)
	var sh := trauma * trauma
	var ruido := Vector3(sin(fr * 2.9) * 0.22 + sin(fr * 7.3) * 0.08, sin(fr * 3.7 + 1.0) * 0.16, cos(fr * 2.3) * 0.12)
	var off := (ruido * 0.6 + tr_dir * 0.3 * cos(fr * 1.9)) * sh
	trauma = maxf(trauma - 0.03, 0.0)
	zoom *= 0.88
	camera_em(c, off)
	fx.passo(f)
