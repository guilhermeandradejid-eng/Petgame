extends Node3D
# A VISTA DO MIRANTE (v3): exploração num andar do abismo (Mata de Lume). Mostra o "mundo aberto": a língua de
# pedra do mirante com os heróis, a garganta à frente, o zigue-zague talhado na parede da direita até a ponte de
# corda, a agulha, a rede de lanternas da guilda que desce ao vale e segue até o Dente (o destino aceso), e, em
# profundidades diferentes: a cascata de 900 m, a Pendura de Baixo, a Coluna do Meio-Dia e a capital tombada de
# Thessimor no fundo. Névoa em camadas e a Respiração do abismo (esporos subindo).
# Parâmetros (main.gd, "chave=valor"): pc=1 (nível PC: névoa volumétrica, FogVolumes, glow, SSAO, DOF, luzes),
# modo=vista|sobrevoo, frames, t0 (s de animação no 1º quadro), fov, e cam=x,y,z / alvo=x,y,z (Blender) para
# enquadrar à mão; herois=0 tira os marcadores; vinheta=0.
const Boneco = preload("res://boneco3.gd")
const Mundo = preload("res://mundo.gd")
const A := "res://assets/"

var M
var cam: Camera3D
var pc := false
var d := {}
var alt := {}
var herois := []
var t0 := 0.0
var modo := "vista"
var luzes := []
var lanternas_lq := []      # posições das poças de luz pintadas (heróis e postes de perto)
var halo_mats := []
var nevoas := []
var fps := 60.0
var pos = null
var mundo_r2 = null
var ka := 1.0       # aditivos no Forward+ somam em espaço linear: precisam de ~2,4x para ler como no Compatibility

static func bl(p: Array) -> Vector3:
	return Vector3(float(p[0]), float(p[2]), -float(p[1]))

func h(x: float, z: float) -> float:
	var a: Dictionary = alt
	var gx: float = (x - float(a["x0"])) / float(a["res"])
	var gy: float = (-z - float(a["y0"])) / float(a["res"])
	var ix := clampi(int(gx), 0, int(a["nx"]) - 2); var iy := clampi(int(gy), 0, int(a["ny"]) - 2)
	var fx := clampf(gx - ix, 0, 1); var fy := clampf(gy - iy, 0, 1)
	var Z: Array = a["z"]; var nx := int(a["nx"])
	return lerpf(lerpf(Z[iy * nx + ix], Z[iy * nx + ix + 1], fx), lerpf(Z[(iy + 1) * nx + ix], Z[(iy + 1) * nx + ix + 1], fx), fy)

func vec(s: String, dflt: Vector3) -> Vector3:
	var v = M.arg(s, "")
	if v == "":
		return dflt
	var p: PackedStringArray = String(v).split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func montar(main) -> void:
	M = main
	pc = M.arg("pc", 0) == 1
	ka = M.arg("ka", 2.4) if pc else 1.0
	modo = M.arg("modo", "vista")
	t0 = M.arg("t0", 3.0)
	fps = M.arg("fps", 60.0)
	d = JSON.parse_string(FileAccess.get_file_as_string(A + "vista.json"))
	alt = d["altura"]
	cam = Camera3D.new()
	cam.fov = M.arg("fov", 55.0)
	cam.near = 0.3
	cam.far = 6000.0
	add_child(cam)
	cam.current = true
	por_camera(0.0)
	ambiente()
	Mundo.nivel_pc = pc
	construir()
	if M.arg("herois", 1) == 1:
		elenco()
	if M.arg("pos", 1) == 1:
		pos = load("res://pos.gd").new()
		add_child(pos)
		pos.construir(M.arg("lut_k", 1.0), M.arg("vinheta_pos", 0.42))
	elif M.arg("vinheta", 1) == 1:
		vinheta()
	if M.arg("custo", 0) == 1:
		relatorio_custo()

# ------------------------------------------------------------------ câmera
# quadro da vista: grua sobre o platô, atrás e à direita da língua; olha para o Dente
const CAM_VISTA := Vector3(-2.0, 3.0, 11.0)
const ALVO_VISTA := Vector3(60.0, 420.0, -135.0)
# sobrevoo: parte de trás dos heróis, passa por cima da língua, sai sobre a garganta e desce para o vale
const ROTA := [[0.0, Vector3(-10.5, 3.0, 2.6), Vector3(-7.0, 60.0, -10.0)],
	[0.32, Vector3(-9.0, 15.0, 3.6), Vector3(-2.0, 120.0, -35.0)],
	[0.64, Vector3(-4.0, 44.0, -6.0), Vector3(40.0, 420.0, -150.0)],
	[1.0, Vector3(4.0, 96.0, -36.0), Vector3(220.0, 1300.0, -330.0)]]

func suave(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)

func rota(u: float) -> Array:
	# Catmull-Rom nas posições e nos alvos, com o tempo amaciado (câmera lenta e cinematográfica)
	u = clampf(u, 0.0, 1.0)
	var k := 0
	while k < ROTA.size() - 2 and u > ROTA[k + 1][0]:
		k += 1
	var a = ROTA[maxi(k - 1, 0)]; var b = ROTA[k]; var c = ROTA[k + 1]; var e = ROTA[mini(k + 2, ROTA.size() - 1)]
	var t: float = (u - float(b[0])) / (float(c[0]) - float(b[0]))
	var p := cr(a[1], b[1], c[1], e[1], t)
	var q := cr(a[2], b[2], c[2], e[2], t)
	return [p, q]

func cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t; var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

func por_camera(tt: float) -> void:
	var p: Vector3; var q: Vector3
	if modo == "sobrevoo":
		var dur: float = M.arg("dur", 7.0)
		var u := suave(clampf(tt / dur, 0.0, 1.0))
		var r := rota(u)
		p = r[0]; q = r[1]
		# respiração da câmera de mão (muito leve)
		p += Vector3(sin(tt * 0.9) * 0.08, sin(tt * 0.7) * 0.06, sin(tt * 1.1) * 0.05)
	else:
		p = vec("cam", CAM_VISTA); q = vec("alvo", ALVO_VISTA)
	cam.position = bl([p.x, p.y, p.z])
	cam.look_at(bl([q.x, q.y, q.z]), Vector3.UP)
	if modo == "sobrevoo":
		cam.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(-2.0 * sin(clampf(tt / 7.0, 0, 1) * PI)))

func vinheta() -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(2, 2)
	mi.mesh = q
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/vinheta.gdshader")
	m.set_shader_parameter("forca", M.arg("vinheta_k", 0.5))
	m.render_priority = 100
	mi.material_override = m
	mi.extra_cull_margin = 10000.0
	mi.position = Vector3(0, 0, -1.0)
	cam.add_child(mi)

# ------------------------------------------------------------------ ambiente e luz
func ambiente() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var skm := ShaderMaterial.new(); skm.shader = load("res://shaders/ceu.gdshader")
	var nc0: Color = Color(M.arg("ncor", "#5b6a80"))
	skm.set_shader_parameter("horiz", Vector3(pow(nc0.r, 2.2), pow(nc0.g, 2.2), pow(nc0.b, 2.2)) * 0.95)
	sky.sky_material = skm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.BLACK
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if pc and M.arg("aces", 1) == 1:
		e.tonemap_mode = Environment.TONE_MAPPER_ACES
		e.tonemap_exposure = M.arg("expo", 1.2)
		e.tonemap_white = 6.0
	if pc:
		e.glow_enabled = true
		e.glow_intensity = M.arg("glow", 0.6)
		e.glow_bloom = 0.03
		e.glow_hdr_threshold = 0.85
		e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		e.set_glow_level(0, 0.0); e.set_glow_level(1, 0.8); e.set_glow_level(2, 0.9); e.set_glow_level(3, 0.7); e.set_glow_level(4, 0.5); e.set_glow_level(5, 0.3)
		if M.arg("ssao", 1) == 1:
			e.ssao_enabled = true
			e.ssao_radius = 1.6
			e.ssao_intensity = 2.2
			e.ssao_power = 1.4
			e.ssao_detail = 0.6
			e.ssao_light_affect = 0.0
			e.ssao_ao_channel_affect = 0.0
		if M.arg("vol", 1) == 1:
			e.volumetric_fog_enabled = true
			e.volumetric_fog_density = M.arg("vol_dens", 0.0006)
			e.volumetric_fog_albedo = Color(0.42, 0.5, 0.62)
			e.volumetric_fog_emission = Color(0.02, 0.026, 0.036)
			e.volumetric_fog_emission_energy = 1.0
			e.volumetric_fog_length = M.arg("vol_len", 320.0)
			e.volumetric_fog_detail_spread = M.arg("vol_spread", 2.0)
			e.volumetric_fog_gi_inject = 0.0
			e.volumetric_fog_ambient_inject = 0.0
			e.volumetric_fog_sky_affect = 0.0
			e.volumetric_fog_anisotropy = 0.6
		if M.arg("dof", 1) == 1:
			var ca := CameraAttributesPractical.new()
			ca.dof_blur_far_enabled = true
			ca.dof_blur_far_distance = M.arg("dof_far", 900.0)
			ca.dof_blur_far_transition = M.arg("dof_far_tr", 1500.0)
			ca.dof_blur_near_enabled = modo == "vista"
			ca.dof_blur_near_distance = M.arg("dof_near", 9.0)
			ca.dof_blur_near_transition = 5.0
			ca.dof_blur_amount = M.arg("dof_amt", 0.05)
			cam.attributes = ca
	env.environment = e
	add_child(env)
	# atmosfera pintada (material, igual nos dois renderers): perspectiva aérea que CLAREIA e esfria com a distância
	# (cada camada de profundidade fica um degrau mais clara: a silhueta do Dente sobre a de Thessimor) e névoa de
	# altura que enche o abismo abaixo de -150 m
	var nc: Color = Color(M.arg("ncor", "#5b6a80"))
	M.gset("nevoa_cor", Vector4(pow(nc.r, 2.2), pow(nc.g, 2.2), pow(nc.b, 2.2), 1.0))
	M.gset("nevoa_par", Vector4(30.0, 500.0, 0.22, 0.3))
	M.gset("nevoa_alt", Vector4(-170.0, M.arg("alt_dens", 0.0005), 0.0, 60.0))
	M.gset("nevoa_alt_cor", Vector4(0.085, 0.11, 0.15, 1.0))
	M.gset("vento", Vector4(0.6, -0.2, 0.4, t0))
	M.base_luz(150.0, 62.0, 1.0)
	M.sol.light_color = Color("9fb4d0")
	M.sol.shadow_enabled = pc
	M.sol.directional_shadow_max_distance = 160.0
	M.sol.light_volumetric_fog_energy = 0.0

func luz(p: Vector3, cor: Color, alcance: float, energia: float, sombra := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = cor
	l.omni_range = alcance
	l.omni_attenuation = 1.3
	l.light_energy = energia
	l.shadow_enabled = sombra
	l.light_volumetric_fog_energy = 2.0
	l.position = p
	add_child(l)
	luzes.append(l)
	return l

# ------------------------------------------------------------------ construção
func inst(mesh: Mesh, pos: Vector3, rot := 0.0, s := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = rot
	mi.scale = Vector3.ONE * s
	mi.extra_cull_margin = 4000.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pc else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func multi(mesh: Mesh, pts: Array, escala := 1.0, sombra := true, filtro := -1, inclina := false) -> MultiMeshInstance3D:
	var sel := []
	for p in pts:
		if filtro < 0 or int(p[5]) == filtro:
			sel.append(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = sel.size()
	for i in sel.size():
		var p: Array = sel[i]
		var b := Basis(Vector3.UP, float(p[3])).scaled(Vector3.ONE * float(p[4]) * escala)
		if inclina and p.size() > 8 and absf(float(p[8])) > 0.0:
			var ax := Vector3(float(p[6]), 0.0, float(p[7]))
			if ax.length() > 0.01:
				b = Basis(ax.normalized(), float(p[8])) * b
		mm.set_instance_transform(i, Transform3D(b, bl(p)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (sombra and pc) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

func pontos(pts: Array, cor: Color, tam: float, forca: float, nucleo := 0.5, tam_dist := 0.0) -> MultiMeshInstance3D:
	# halos de lanterna em MultiMesh (1 chamada): o tamanho cresce com a distância para a rede não sumir
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	var m := ShaderMaterial.new(); m.shader = Mundo.sh("halo")
	m.set_shader_parameter("cor", cor); m.set_shader_parameter("forca", forca * ka); m.set_shader_parameter("nucleo", nucleo)
	q.material = m
	halo_mats.append(m)
	mm.mesh = q
	mm.instance_count = pts.size()
	var c0 := bl([CAM_VISTA.x, CAM_VISTA.y, CAM_VISTA.z])
	for i in pts.size():
		var p := bl(pts[i])
		var s := tam + tam_dist * p.distance_to(c0)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	add_child(mmi)
	return mmi

func construir() -> void:
	# terreno: perto (mirante, garganta, parede, agulha), vale e teto
	inst(Mundo.malha("vista_perto", {"esc": 1.0, "estrato_h": 0.7}), Vector3.ZERO)
	var vale := inst(Mundo.malha("vista_vale", {"esc": 0.08, "estrato_h": 9.0, "tom": 1.05}), Vector3.ZERO)
	vale.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# rochas desenhadas (5 formas, com contorno)
	var R: Dictionary = d["rochas"]
	var c0 := bl([CAM_VISTA.x, CAM_VISTA.y, CAM_VISTA.z])
	for f in R:
		var me := Mundo.malha("vrocha_" + f, {"det": 0.35, "musgo_k": 1.0, "tex_esc": 0.09})
		if pc:
			multi(me, R[f], 1.0, true, -1, true)
			continue
		# [iPhone] rochas longe (> 160 m) sem a casca de contorno (no fundo ela teria menos de 1 px): metade dos triângulos
		var perto := []; var longe := []
		for q in R[f]:
			(perto if bl(q).distance_to(c0) < 160.0 else longe).append(q)
		if perto.size() > 0:
			multi(me, perto, 1.0, true, -1, true)
		if longe.size() > 0:
			var so := ArrayMesh.new()
			so.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, me.surface_get_arrays(0))
			so.surface_set_material(0, me.surface_get_material(0))
			multi(so, longe, 1.0, false, -1, true)
	multi(Mundo.malha("vrocha_agulha", {"det": 0.05, "musgo_k": 0.0, "tom": 0.7}), d["estalactites"], 1.0, false, -1, true)
	# fungos: colônias perto e a floresta gigante no vale (acesa)
	for k in 3:
		multi(Mundo.malha("fungo%d" % k, {"esc": 2.0, "energia": 0.9, "dessat": 0.35, "base_acesa": 0.5}, "mini"), d["fungo_peq"], 1.0, true, k)
		var gig: Array = d["fungo_gig"]
		if not pc:
			# [iPhone] metade da floresta gigante, mais graúda (a mesma mancha de luz com metade dos triângulos)
			var g2 := []
			for i in gig.size():
				if i % 2 == 0:
					var q: Array = gig[i].duplicate(); q[4] = float(q[4]) * 1.15; g2.append(q)
			gig = g2
		multi(Mundo.malha("fungo%d" % k, {"esc": 0.3, "energia": 1.45, "base_acesa": 0.6, "nevoa_k": 0.55, "dessat": 0.25}, "mini"), gig, 1.0, false, k)
	# musgo e grama de maquete no mirante
	var mus: Array = d["musgo"]
	if not pc:
		# [iPhone] um terço das almofadas de musgo, 30% maiores (o musgo pintado no chão segura a mancha)
		var m2 := []
		for i in mus.size():
			if i % 3 == 0:
				m2.append(mus[i])
		mus = m2
	var mm := multi(Mundo.malha("musgo", {"altura": 0.08, "vento_k": 0.3, "tom": 0.5}, "tufo"), mus, 1.0 if pc else 1.3, false)
	# o balcão velho de Thessimor nas bordas da língua, ladrilhos da ruína na ponta e dois tocos de coluna
	var bal := Mundo.malha("vista_balaustrada", {"tom": 0.62, "lavagem": 0.8, "tex_k": 1.0, "tex_esc": 0.4}, "mini")
	var bpts := [[-14.2, 9.5, 1.42], [-3.4, 16.0, 1.9], [-12.4, 21.5, 1.2]]
	for b in bpts:
		var x: float = b[0]; var y: float = b[1]
		var mi := inst(bal, Vector3(x, h(x, -y) - 0.05, -y), b[2], 1.0)
	var lad := []
	var rr := RandomNumberGenerator.new(); rr.seed = 12
	for i in range(-5, 6):
		for j in range(-4, 5):
			var x := -8.0 + i * 0.62 + 0.12 * j
			var y := 19.0 + j * 0.62 - 0.07 * i
			if rr.randf() < 0.28 or Vector2((x + 8.0) * 0.9, y - 19.0).length() > 3.2 + rr.randf() * 0.8:
				continue
			lad.append([x, y, h(x, -y) + 0.02, 0.07 + rr.randf_range(-0.05, 0.05), 1.0, rr.randi_range(0, 2), rr.randf_range(-1, 1), rr.randf_range(-1, 1), rr.randf_range(0.0, 0.08)])
	for k in 3:
		multi(Mundo.malha("ladrilho%d" % k, {"tom": 0.62, "lavagem": 0.8, "tex_k": 1.0, "tex_esc": 0.45}, "mini"), lad, 1.0, true, k, true)
	var cols := [[-12.6, 15.0, h(-12.6, -15.0), 0.3, 2.4, 0], [-3.6, 13.4, h(-3.6, -13.4), 1.1, 1.3, 0], [-11.0, 24.0, h(-11.0, -24.0) + 0.3, 0.2, 1.0, 0, 0.9, 0.4, 1.45]]
	var cm := Mundo.malha("coluna_ruina", {"tom": 0.6, "lavagem": 0.8, "tex_k": 1.0, "tex_esc": 0.35}, "mini")
	for c in cols:
		var mi := inst(cm, bl(c), c[3], 1.0)
		mi.scale = Vector3(1.0, c[4], 1.0)
		if c.size() > 8:
			mi.rotate(Vector3(c[6], 0, c[7]).normalized(), c[8])
			mi.scale = Vector3.ONE
	# o guincho da guilda na beira, à direita da língua, com a jaula pendurada sobre a garganta
	var gx := 4.0; var gy := 5.0
	inst(Mundo.malha("guincho2", {}, "mini"), Vector3(gx, h(gx, -gy), -gy), PI + 0.15, 1.0)
	# postes da guilda (mirante e zigue-zague) com o halo e a poça de luz
	var pm := Mundo.malha("poste2", {}, "mini")
	var pl := []
	for q in d["postes"]:
		var p := bl(q)
		var mi := inst(pm, p, float(q[3]), 1.3)
		var lp := p + Basis(Vector3.UP, float(q[3])) * Vector3(0.33, 1.36, 0.0) * 1.3
		pl.append([lp.x, -lp.z, lp.y])
		lanternas_lq.append(lp)
	pontos(pl, Color(1.0, 0.62, 0.26), 0.9, 1.2, 0.55, 0.012)
	# a ponte de corda (cabeça no fim do zigue-zague, pé na agulha) e as lanternas dela
	var pt := bl(d["ponte"])
	inst(Mundo.malha("vista_ponte", {}, "mini"), pt, 0.0, 1.0)
	var ag: Array = d["agulha"]
	var pa := Vector3(float(d["ponte"][0]), float(d["ponte"][1]), float(d["ponte"][2]))
	var pb := Vector3(float(ag[0]) + 5.0, float(ag[1]) - 1.0, float(ag[2]) + 0.15)
	var lpts := []
	for t in [0.25, 0.5, 0.75]:
		var p := pa.lerp(pb, t)
		var dv := (pb - pa).normalized()
		var side := Vector3(-dv.y, dv.x, 0).normalized()
		p += side * 0.72 + Vector3(0, 0, 1.05 - 0.4 * 4 * t * (1 - t) - 2.6 * 4 * t * (1 - t) - 0.47)
		lpts.append([p.x, p.y, p.z])
	pontos(lpts, Color(1.0, 0.62, 0.26), 1.2, 1.2, 0.55, 0.01)
	# a rede de lanternas para longe (até o Dente) e os fios em catenária
	pontos(d["rede"], Color(1.0, 0.6, 0.24), 3.0, 1.6, 0.7, 0.016)
	pontos(d["fios"], Color(1.0, 0.64, 0.3), 0.9, 1.0, 0.5, 0.01)
	# marcos distantes
	marcos()
	goteiras()
	nevoa_camadas()
	esporos()
	if pc:
		luzes_pc()
	# r2: grama estilizada em touceiras (canteiros em volta das sementes antigas), flora e fauna
	vida_r2()

func marcos() -> void:
	# o Dente: estalagmite do mosteiro (o destino), com farol no topo e janelas acesas
	var dn: Array = d["dente"]
	var dp := bl(dn)
	var dente := inst(Mundo.malha("dente", {"tom": 0.55, "nevoa_k": 0.72, "lavagem": 0.8}, "mini"), dp, 0.3, 1.0)
	dente.scale = Vector3(1.9, 1.5, 1.9)
	dente.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var topo := dp + Vector3(0, 480.0 * 1.5 - 30.0, 0)
	var farol := Mundo.new()
	add_child(farol)
	farol.luz_cartao(topo, Color(1.0, 0.66, 0.3), 90.0, 0.9 * ka)
	farol.luz_cartao(topo, Color(1.0, 0.85, 0.6), 22.0, 1.4 * ka)
	for k in 5:
		var hh := 80.0 + k * 95.0
		var r := (58.0 * pow(1.0 - hh / 480.0, 1.25) + 4.0) * 1.9
		farol.luz_cartao(dp + Vector3(-r * 0.4, hh * 1.5, r * 0.9), Color(1.0, 0.6, 0.25), 90.0 - k * 10.0, 0.3 * ka)
	# Pendura de Baixo: casas presas na parede, janelas e fios de lanterna
	var pen := inst(Mundo.malha("vista_pendura", {}, "mini"), Vector3.ZERO)
	pen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	janelas(d["janelas"], 2.6, 2.2)
	pontos(d["fios_pendura"], Color(1.0, 0.6, 0.26), 2.2, 0.9, 0.6, 0.004)
	var pp: Array = d["pendura"]
	farol.luz_cartao(bl([pp[0] - 10, pp[1], -150]), Color(1.0, 0.58, 0.22), 260.0, 0.22 * ka)
	# Thessimor tombada (transformação do bloco inclinado, Blender -> Godot)
	var th := inst(Mundo.malha("vista_thessimor", {"tom": 0.8, "nevoa_k": 0.8}, "mini"), Vector3.ZERO)
	th.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var X: Array = d["capital_xf"]
	var Bb := Basis(Vector3(X[0][0], X[1][0], X[2][0]), Vector3(X[0][1], X[1][1], X[2][1]), Vector3(X[0][2], X[1][2], X[2][2]))
	var C := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
	th.transform = Transform3D(C * Bb * C.inverse(), bl([X[0][3], X[1][3], X[2][3]]))
	janelas(d["janelas_capital"], 4.0, 1.6)
	farol.luz_cartao(bl(d["thessimor"]) + Vector3(0, 60, 0), Color(0.95, 0.55, 0.22), 420.0, 0.16 * ka)
	# a cascata de 900 m: véu do teto ao lago, nuvem de borrifo na base
	cascata()
	# a Coluna do Meio-Dia: lança de luz que desce do rasgo do teto até a floresta
	var cl: Array = d["coluna"]
	var fx := MeshInstance3D.new()
	var cy := CylinderMesh.new(); cy.top_radius = 18.0; cy.bottom_radius = 42.0; cy.height = 1000.0; cy.cap_top = false; cy.cap_bottom = false
	cy.radial_segments = 32
	fx.mesh = cy
	fx.position = bl([cl[0], cl[1], 0.0]) + Vector3(0, 0.0, 0)
	var fm := ShaderMaterial.new(); fm.shader = Mundo.sh("feixe")
	fm.set_shader_parameter("forca", 0.03 * (1.0 + (ka - 1.0) * 1.5))
	fm.set_shader_parameter("estrias", 9.0)
	fm.set_shader_parameter("y0", -560.0); fm.set_shader_parameter("y1", 480.0)
	fm.set_shader_parameter("cor", Color(1.0, 0.86, 0.62) if pc else Color(1.0, 0.74, 0.38))
	fx.material_override = fm
	fx.extra_cull_margin = 4000.0
	add_child(fx)
	farol.luz_cartao(bl([cl[0], cl[1], -470.0]), Color(1.0, 0.82, 0.5), 260.0, 0.3 * ka)

# cortinas de goteira que caem de rasgos do teto na garganta, cada uma com um fio de luz fria (no PC, um
# SpotLight com névoa volumétrica faz o raio de verdade)
const GOTEIRAS := [[-24.0, 66.0, 2.2]]
func goteiras() -> void:
	for g in GOTEIRAS:
		var base := bl([g[0], g[1], -95.0])
		var topo := 160.0
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(g[2], topo + 95.0)
		mi.mesh = q
		var m := ShaderMaterial.new(); m.shader = Mundo.sh("cortina")
		m.set_shader_parameter("y_baixo", -90.0); m.set_shader_parameter("y_fade", 30.0)
		m.set_shader_parameter("y_alto0", 90.0); m.set_shader_parameter("y_alto1", 150.0)
		m.set_shader_parameter("colunas", 14.0); m.set_shader_parameter("alfa", 0.45)
		mi.material_override = m
		mi.position = base + Vector3(0, (topo + 95.0) * 0.5, 0)
		mi.extra_cull_margin = 4000.0
		add_child(mi)
		var fx := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = g[2] * 0.3; cm.bottom_radius = g[2] * 0.9; cm.height = topo + 95.0; cm.cap_top = false; cm.cap_bottom = false
		fx.mesh = cm
		var fm := ShaderMaterial.new(); fm.shader = Mundo.sh("feixe")
		fm.set_shader_parameter("forca", 0.022 * ka)
		fm.set_shader_parameter("cor", Color(0.55, 0.72, 0.88))
		fm.set_shader_parameter("y0", -95.0); fm.set_shader_parameter("y1", topo)
		fx.material_override = fm
		fx.position = mi.position
		fx.extra_cull_margin = 4000.0
		add_child(fx)
		if pc:
			var sp := SpotLight3D.new()
			sp.position = bl([g[0], g[1], topo])
			sp.rotation_degrees = Vector3(-90, 0, 0)
			sp.spot_range = topo + 120.0
			sp.spot_angle = 2.2
			sp.light_energy = 3.0
			sp.light_color = Color(0.62, 0.78, 0.95)
			sp.light_volumetric_fog_energy = M.arg("feixe_v", 8.0)
			sp.spot_attenuation = 0.1
			add_child(sp)

func janelas(J: Array, tam: float, forca: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new(); q.size = Vector2(1, 1.4)
	var m := ShaderMaterial.new(); m.shader = Mundo.sh("janela")
	m.set_shader_parameter("forca", forca * (1.0 + (ka - 1.0) * 0.6))
	q.material = m
	mm.mesh = q
	mm.instance_count = J.size()
	for i in J.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * tam * float(J[i][3])), bl(J[i])))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	add_child(mmi)

func cascata() -> void:
	var c: Array = d["cascata"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cc := bl([c[0], c[1], 0.0])
	var N := 14
	var y0 := -460.0; var y1 := 470.0
	for i in N:
		var a0 := deg_to_rad(-60.0 + 120.0 * i / N); var a1 := deg_to_rad(-60.0 + 120.0 * (i + 1) / N)
		var p0 := cc + Vector3(sin(a0) * 30.0, 0, cos(a0) * 12.0)
		var p1 := cc + Vector3(sin(a1) * 30.0, 0, cos(a1) * 12.0)
		var u0 := float(i) / N; var u1 := float(i + 1) / N
		for v in [[p0, u0, y0], [p1, u1, y0], [p1, u1, y1], [p0, u0, y0], [p1, u1, y1], [p0, u0, y1]]:
			st.set_uv(Vector2(v[1], 0)); st.add_vertex(Vector3(v[0].x - (v[2] - y1) * 0.03, v[2], v[0].z))
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := ShaderMaterial.new(); m.shader = Mundo.sh("cascata")
	m.set_shader_parameter("y_some", -470.0); m.set_shader_parameter("y_topo", 470.0)
	m.set_shader_parameter("cor", Color(0.62, 0.7, 0.78))
	mi.material_override = m
	mi.extra_cull_margin = 4000.0
	add_child(mi)
	var f := Mundo.new(); add_child(f); f.pc = pc
	for k in 4:
		var nv: MeshInstance3D = f.cartao_nevoa(cc + Vector3((k - 1.5) * 50.0 + 25.0, -420.0 + k * 22.0, 20.0 + k * 6.0), Vector2(170, 110), 0.55, 0.012, false)
		nv.material_override.set_shader_parameter("vertical", 1.0)
		nv.material_override.set_shader_parameter("deriva", Vector2(0.2, 1.0))
		nevoas.append(nv)
	f.luz_cartao(cc + Vector3(0, -400.0, 30.0), Color(0.6, 0.75, 0.9), 220.0, 0.18 * ka)

func nevoa_camadas() -> void:
	# lâminas cel em profundidades diferentes: garganta, vale de cima, vale de baixo, pé da capital
	var f := Mundo.new(); add_child(f); f.pc = pc
	var defs := [[[0.0, 70.0, -82.0], Vector2(120, 110), 0.42, 0.05],
		[[0.0, 520.0, -230.0], Vector2(1300, 700), 0.5, 0.006],
		[[-60.0, 1250.0, -470.0], Vector2(1800, 900), 0.55, 0.004],
		[[-80.0, 2150.0, -640.0], Vector2(2200, 900), 0.6, 0.003]]
	for dd in defs:
		var nv: MeshInstance3D = f.cartao_nevoa(bl(dd[0]), dd[1], dd[2], dd[3])
		nv.material_override.set_shader_parameter("cor", Color(0.13, 0.16, 0.21))
		nv.material_override.set_shader_parameter("densidade", dd[2] * 0.7)
		nevoas.append(nv)
	# névoa que sobe da garganta e da queda para o vale (volumes em pé, cel)
	for k in 3:
		var nv: MeshInstance3D = f.cartao_nevoa(bl([-14.0 + k * 16.0, 40.0 + k * 30.0, -70.0]), Vector2(50, 40), 0.42, 0.04, false)
		nv.material_override.set_shader_parameter("vertical", 1.0)
		nv.material_override.set_shader_parameter("deriva", Vector2(0.3, -1.0))
		nv.material_override.set_shader_parameter("cor", Color(0.16, 0.2, 0.26))
		nevoas.append(nv)
	if pc:
		# [PC] FogVolumes: o abismo cheio de névoa em camadas, a garganta e a base da cascata
		for v in [[[0, 80, -110], Vector3(160, 60, 160), 0.012], [[0, 700, -300], Vector3(1800, 140, 1400), 0.004],
				[[-60, 1500, -560], Vector3(2400, 200, 1600), 0.003], [[-470, 980, -420], Vector3(300, 140, 300), 0.01]]:
			var fv := FogVolume.new()
			fv.size = v[1]
			fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			var fm := FogMaterial.new(); fm.density = v[2]; fm.albedo = Color(0.5, 0.58, 0.7); fm.emission = Color(0.01, 0.016, 0.024)
			fm.height_falloff = 0.02
			fv.material = fm
			fv.position = bl(v[0])
			add_child(fv)

func esporos() -> void:
	# a Respiração: esporos perto (em volta do mirante e da garganta) e colunas de esporos sobre a floresta do vale
	var defs := [[700, Vector3(-35, 0, -80), Vector3(80, 150, 30), 75.0, 0.7, 0.07, 0.0016, 0.7],
		[1100, Vector3(-500, 250, -600), Vector3(900, 1900, 220), 180.0, 5.0, 1.6, 0.0011, 0.4]]
	var rr := RandomNumberGenerator.new(); rr.seed = 7
	for dd in defs:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var q := QuadMesh.new(); q.size = Vector2(1, 1)
		var m := ShaderMaterial.new(); m.shader = Mundo.sh("esporo")
		m.set_shader_parameter("altura", dd[3]); m.set_shader_parameter("vel", dd[4]); m.set_shader_parameter("tam", dd[5])
		m.set_shader_parameter("px_min", dd[6]); m.set_shader_parameter("forca", dd[7] * ka)
		m.set_shader_parameter("deriva", 0.6 if dd[3] < 100 else 8.0)
		q.material = m
		mm.mesh = q
		mm.instance_count = dd[0]
		var o: Vector3 = dd[1]; var s: Vector3 = dd[2]
		for i in dd[0]:
			var p := o + Vector3(rr.randf() * s.x, rr.randf() * s.y, rr.randf() * s.z)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, bl([p.x, p.y, p.z])))
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
		add_child(mmi)

func luzes_pc() -> void:
	# [PC] luzes do motor nos postes de perto (sombra nos dois primeiros), nas lanternas dos heróis e na Coluna
	for i in mini(lanternas_lq.size(), 9):
		luz(lanternas_lq[i], Color(1.0, 0.62, 0.3), 9.0, 2.2, i < 2)
	var cl: Array = d["coluna"]
	var sp := SpotLight3D.new()
	sp.position = bl([cl[0], cl[1], 470.0])
	sp.rotation_degrees = Vector3(-90, 0, 0)
	sp.spot_range = 1200.0
	sp.spot_angle = 3.2
	sp.light_energy = M.arg("coluna_e", 40.0)
	sp.light_color = Color(1.0, 0.86, 0.6)
	sp.light_volumetric_fog_energy = M.arg("coluna_v", 3.0)
	sp.spot_attenuation = 0.2
	sp.shadow_enabled = false
	add_child(sp)

# ------------------------------------------------------------------ r2: grama, flora, fauna e clima da vista
func vida_r2() -> void:
	var W := Mundo.new()
	W.pc = pc
	add_child(W)
	mundo_r2 = W
	var rr := RandomNumberGenerator.new(); rr.seed = 99
	var c0 := bl([CAM_VISTA.x, CAM_VISTA.y, CAM_VISTA.z])
	var G := [[], [], []]; var gm := []; var sam := []; var cog := [[], [], []]; var flo := []
	# canteiros na língua do mirante (onde a câmera da vista mais olha): manchas por ruído, longe das lajes e dos pés
	var fn := FastNoiseLite.new(); fn.frequency = 0.12; fn.seed = 5
	var extra := []
	for i in 2600:
		var bx := rr.randf_range(-16.0, 0.0); var by := rr.randf_range(6.0, 27.0)
		if Vector2((bx + 8.0) * 0.9, by - 19.0).length() < 3.6:
			continue
		var perto_pe := false
		for p in POS:
			if Vector2(bx - float(p[1]), by - float(p[2])).length() < 0.7:
				perto_pe = true
		if perto_pe or fn.get_noise_2d(bx, by) < 0.05:
			continue
		extra.append([bx, by, h(bx, -by)])
	for q in extra + d["grama"] + d["musgo"]:
		var bx: float = q[0]; var by: float = q[1]
		var dc := Vector2(bx - CAM_VISTA.x, by - CAM_VISTA.y).length()
		if dc > 70.0:
			continue
		var n := (6 if dc < 30.0 else 3) if pc else (2 if dc < 30.0 else 1)
		for k in n:
			var a := rr.randf() * TAU; var r := sqrt(rr.randf()) * 0.9
			var x := bx + cos(a) * r; var y := by + sin(a) * r
			var z := h(x, -y)
			if absf(z - float(q[2])) > 0.6:
				continue
			var e := [x, y, z - 0.02, rr.randf() * TAU, rr.randf_range(0.8, 1.3) * (1.0 + dc * 0.01)]
			if pc:
				G[mini(2, int(rr.randf() * 2.4 + (0.6 if dc > 25.0 else 0.0)))].append(e)
			else:
				gm.append(e)
		var rk := rr.randf()
		var z0 := h(bx, -by)
		if rk < 0.05:
			sam.append([bx, by, z0, rr.randf() * TAU, rr.randf_range(0.9, 1.5)])
		elif rk < 0.1:
			cog[rr.randi_range(0, 2)].append([bx, by, z0, rr.randf() * TAU, rr.randf_range(1.0, 1.8)])
		elif rk < 0.15:
			flo.append([bx, by, z0, rr.randf() * TAU, 1.0])
	print("PROBE vista_r2 grama ", [G[0].size(), G[1].size(), G[2].size()], " iphone ", gm.size(), " samambaia ", sam.size())
	var gmm := Mundo.malha("grama_m", {"altura": 0.3})
	if pc:
		var mm := [Mundo.malha("grama0", {"altura": 0.19}), Mundo.malha("grama1", {"altura": 0.3}), Mundo.malha("grama2", {"altura": 0.44})]
		for k in 3:
			W.lod_blocos(mm[k], gmm if k > 0 else null, G[k], 10.0, 40.0)
	else:
		W.multi(gmm, gm, 1.0, false)
	W.multi(Mundo.malha("samambaia", {"altura": 0.45}), sam, 1.0, false)
	var cores := [Color(0.18, 0.78, 0.78), Color(0.42, 0.36, 0.95), Color(0.55, 0.95, 0.35)]
	for k in 3:
		W.multi(Mundo.malha("cogu%d" % k, {"cor_luz": Vector3(cores[k].r, cores[k].g, cores[k].b), "energia": 1.3 if pc else 0.9}), cog[k], 1.0, false)
	W.multi(Mundo.malha("flor", {"cor_luz": Vector3(0.95, 0.72, 0.42), "energia": 0.9}), flo, 1.0, false)
	# fauna: mariposas nas lanternas de perto, morcegos atravessando a garganta, vagalumes no mirante
	var mp := []
	for i in mini(lanternas_lq.size(), 8):
		for k in 3:
			mp.append([lanternas_lq[i] + Vector3(0, -0.1, 0), 2.6])
	W.mm_pontos(Mundo.malha("mariposa", {"tipo": 0, "cor": Vector3(0.06, 0.05, 0.04)}), mp)
	var mb := []
	for k in 9:
		var o := bl([rr.randf_range(-20, 40), rr.randf_range(40, 120), rr.randf_range(10, 60)])
		var dir := Vector3(1.0 if k % 2 == 0 else -1.0, 0, rr.randf_range(-0.4, 0.4)).normalized()
		mb.append([o, rr.randf_range(4.0, 7.0), dir])
	W.mm_pontos(Mundo.malha("morcego", {"tipo": 1, "cor": Vector3(0.012, 0.012, 0.016), "vao": 120.0}), mb)
	var vg := []
	for i in range(0, G[2].size() + gm.size(), 1):
		if vg.size() >= 60:
			break
		var lst: Array = G[2] if pc else gm
		if i * 7 >= lst.size():
			break
		vg.append(bl(lst[i * 7]) + Vector3(0, rr.randf_range(0.4, 1.4), 0))
	W.cartoes("vagalume", vg, {"cor": Vector3(0.85, 1.0, 0.45), "forca": 0.8, "tam": 0.07, "raio": 1.4, "piscar": 1.0})
	if pc:
		# a Coluna do Meio-Dia ganha volume de verdade: cone de névoa com densidade de ruído
		var cl: Array = d["coluna"]
		W.feixe_volume(bl([cl[0], cl[1], 470.0]), 900.0, 70.0, 0.012, Color(1.0, 0.85, 0.6))

# ------------------------------------------------------------------ heróis (marcadores: modelos da v2)
const POS := [["clerigo", -9.6, 19.0, 0.45], ["cavaleiro", -8.1, 22.6, 0.2], ["maga", -5.7, 21.8, -0.2], ["arqueira", -3.6, 20.4, -0.5]]
const CORES_J := {"cavaleiro": Color("f0a030"), "arqueira": Color("38d4e4"), "maga": Color("3e7cf0"), "clerigo": Color("c8323c")}
func elenco() -> void:
	for p in POS:
		var b = Boneco.new()
		add_child(b)
		b.setup(p[0], CORES_J[p[0]])
		var x: float = p[1]; var y: float = p[2]
		b.position = Vector3(x, h(x, -y), -y)
		b.rotation.y = PI + float(p[3])
		b.scale = Vector3.ONE * M.arg("heroi_k", 1.0)
		b.springs_default()
		herois.append(b)
		# lanterna do cinto: poça de luz quente pintada (os dois renderers) e luz real no PC
		lanternas_lq.push_front(b.position + Vector3(0, 0.6, 0))
		if pc:
			luz(b.position + Vector3(0.25, 0.7, 0.2), Color(1.0, 0.68, 0.36), 2.4 if p[0] != "clerigo" else 1.2, 1.6, false)

func passo(f: int) -> void:
	var tt := t0 + float(f) / fps
	M.gset("vento", Vector4(0.6, -0.2, 0.4, tt))
	M.gset("rajada", Mundo.rajada_em(tt))
	if pos:
		pos.passo(f)
	por_camera(float(f) / fps)
	# poças de luz pintadas: as 4 lanternas dos heróis e os 6 postes mais perto, com tremor de chama
	for i in mini(lanternas_lq.size(), 10):
		var lp: Vector3 = lanternas_lq[i]
		var tremor := 1.0 + 0.05 * sin(tt * 11.0 + i * 2.1) + 0.03 * sin(tt * 17.0 + i)
		var raio := 3.0 if i < 4 else 3.4
		M.gset("lq%d" % i, Vector4(lp.x, lp.y, lp.z, raio * tremor))
	for i in luzes.size():
		luzes[i].light_energy = (2.2 if i >= 0 else 1.0) * (1.0 + 0.06 * sin(tt * 13.0 + i * 1.7))
	for m in halo_mats:
		m.set_shader_parameter("forca", m.get_shader_parameter("forca"))
	for i in herois.size():
		var b = herois[i]
		if b.ap and b.ap.has_animation("idle"):
			var du: float = b.dur("idle")
			# a Maga e o Cavaleiro seguem andando pela trilha; o Clérigo e a Arqueira respiram olhando o vale
			var an := "anda" if i == 1 or i == 2 else "idle"
			b.pose(an, fmod(tt + i * 0.37, b.dur(an)))
			b.passo(false)

# ------------------------------------------------------------------ custo: triângulos por nó (custo=1)
func tris_de(m: Mesh) -> int:
	var t := 0
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var idx = a[Mesh.ARRAY_INDEX]
		t += (idx.size() if idx != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return t

func relatorio_custo() -> void:
	var linhas := []
	for n in find_children("*", "GeometryInstance3D", true, false):
		var tr := 0; var nome := ""
		if n is MultiMeshInstance3D:
			tr = tris_de(n.multimesh.mesh) * n.multimesh.instance_count
			nome = "MM %s x%d" % [n.multimesh.mesh.resource_name, n.multimesh.instance_count]
		elif n is MeshInstance3D and n.mesh:
			tr = tris_de(n.mesh)
			nome = "MI " + str(n.name)
		linhas.append([tr, nome])
	linhas.sort_custom(func(a, b): return a[0] > b[0])
	for l in linhas.slice(0, 14):
		print("PROBE custo %8d %s" % [l[0], l[1]])
