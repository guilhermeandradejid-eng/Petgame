extends Node3D
# Oficina v3b dos personagens (heróis clássicos com skinning e atlas pintado): folha de modelo, close de rosto,
# vista de jogo e silhueta, cores de jogador, deformação, tiras de poses, anim.mp4 e ataques.mp4.
const Boneco3 = preload("res://boneco3.gd")
const CORES_J := [Color("f0a030"), Color("3e7cf0"), Color("38d4e4"), Color("c8323c")]
var M
var bonecos: Array = []
var luzes: Array = []
var modo := ""
var cam: Camera3D
var passo_cena := Callable()

func montar(m, cena: String) -> void:
	M = m
	modo = cena
	call(cena)

func pc() -> bool:
	return M.arg("pc", 1) == 1

func caverna(bg: Color, key := 1.6, quente := 1.0, chao := true) -> void:
	# luz da caverna: chave fria de cima (a Coluna), lanterna quente baixa ao lado, contra-luz fria fraca
	M.ambiente(bg)
	var e: Environment = M.env.environment
	if pc():
		e.ssao_enabled = true
		e.ssao_radius = 0.35; e.ssao_intensity = 1.6; e.ssao_power = 1.4; e.ssao_light_affect = 0.25; e.ssao_detail = 0.6
		e.glow_enabled = true; e.glow_intensity = 0.35; e.glow_bloom = 0.0; e.glow_hdr_threshold = 1.25
	M.base_luz(M.arg("az", 155.0), M.arg("el", 58.0), M.arg("key", key))
	M.sol.light_color = Color(M.arg("keycor", "a9bcd8"))
	M.sol.shadow_enabled = M.arg("sombra", 1) == 1
	M.sol.shadow_bias = 0.02
	M.sol.shadow_normal_bias = 0.6
	M.sol.directional_shadow_max_distance = M.arg("smax", 30.0)
	M.sol.directional_shadow_mode = M.arg("smode", 0)
	M.sol.shadow_blur = 0.6
	omni(Vector3(M.arg("qx", -2.2), M.arg("qy", 1.0), M.arg("qz", 1.8)), Color("ffa850"), M.arg("quente", quente), 9.0, pc())
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-20, 20, 0); rim.light_color = Color("6f8cc0")
	rim.light_energy = M.arg("contra", 0.45); add_child(rim)
	if chao:
		var c := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); c.mesh = pm
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/chao_neutro.gdshader")
		c.material_override = sm; add_child(c)

func omni(p: Vector3, cor: Color, e: float, r: float, sombra := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = cor; l.light_energy = e; l.omni_range = r; l.shadow_enabled = sombra
	l.omni_attenuation = 1.3
	add_child(l); l.position = p
	luzes.append(l)
	return l

func novo(n: String, p: Vector3, yaw: float, cor = null, mask = null):
	var b = Boneco3.new()
	add_child(b)
	b.setup(n, cor, mask)
	b.position = p
	b.rotation_degrees.y = yaw
	if mask == null:
		b.springs_default()
		if pc():
			b.luz_propria(M.arg("luzp", 0.6), 1.2)
		if M.arg("barro", 0) == 1:
			b.barro()
	bonecos.append(b)
	return b

func orto(size: float, cy: float, pitch: float) -> void:
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	add_child(cam)
	cam.rotation_degrees = Vector3(-pitch, 0, 0)
	cam.position = Vector3(0, cy, 0) + cam.global_transform.basis.z * 20.0
	cam.current = true
	M.cam = cam

func lista(k: String, d: String) -> Array:
	var out: Array = []
	for s in String(M.arg(k, d)).split(","):
		out.append(s)
	return out

# ------------------------------------------------------------------ folha: cada personagem em vários ângulos
func folha() -> void:
	caverna(Color(M.arg("bg", "#1d1f26")), 1.6, M.arg("quente", 0.8), M.arg("chao", 0) == 1)
	var who := lista("who", "cavaleiro")
	var yaws := lista("yaws", "0,35,90")
	var dx: float = M.arg("dx", 1.1)
	var n := who.size() * yaws.size()
	var x0 := -dx * (n - 1) / 2.0
	var i := 0
	for w in who:
		for y in yaws:
			var b = novo(w, Vector3(x0 + i * dx, 0, 0), float(y))
			var an: String = M.arg("anim", "idle")
			if b.tem(an):
				b.pose(an, M.arg("t", 0.0))
			b.rosto(M.arg("rosto", ""))
			i += 1
	orto(M.arg("size", 1.6), M.arg("cy", 0.5), M.arg("pitch", 12.0))

# close de rosto e busto, perspectiva, luz da caverna (fria de cima + quente da lanterna)
func close() -> void:
	caverna(Color(M.arg("bg", "#15171d")), 1.5, M.arg("quente", 0.7), true)
	var who := lista("who", "cavaleiro")
	var dx: float = M.arg("dx", 1.4)
	var x0 := -dx * (who.size() - 1) / 2.0
	for i in who.size():
		var b = novo(who[i], Vector3(x0 + i * dx, 0, 0), M.arg("yaw", 20.0))
		if b.tem("idle"):
			b.pose("idle", M.arg("t", 0.0))
		b.rosto(M.arg("rosto", ""))
	cam = Camera3D.new(); cam.fov = M.arg("fov", 24.0); add_child(cam); cam.current = true; M.cam = cam
	var alvo := Vector3(M.arg("cx", 0.0), M.arg("cy", 0.55), 0)
	cam.position = alvo + Vector3(0, M.arg("ch", 0.25), M.arg("dist", 2.4))
	cam.look_at(alvo, Vector3.UP)

var f_cena := 0
func passo(f: int) -> void:
	if passo_cena.is_valid():
		passo_cena.call(f)
		return
	for b in bonecos:
		b.passo()

# ------------------------------------------------------------------ tiras de poses: itens nome:anim:quadro[:yaw]
func tiras() -> void:
	caverna(Color(M.arg("bg", "#1d1f26")), 1.6, M.arg("quente", 0.4), M.arg("chao", 1) == 1)
	var itens := lista("itens", "cavaleiro:idle:0")
	var dx: float = M.arg("dx", 1.0)
	var x0 := -dx * (itens.size() - 1) / 2.0
	for i in itens.size():
		var it: PackedStringArray = String(itens[i]).split(":")
		var yaw: float = float(it[3]) if it.size() > 3 else M.arg("yaw", 30.0)
		var b = novo(it[0], Vector3(x0 + i * dx, 0, 0), yaw)
		if b.tem(it[1]):
			b.pose(it[1], float(it[2]) / 60.0)
		b.rosto(M.arg("rosto", ""))
	orto(M.arg("size", 1.6), M.arg("cy", 0.5), M.arg("pitch", 14.0))

# ------------------------------------------------------------------ câmera de jogo (46°, 16 m) e silhueta preta
func jogo() -> void:
	var mask = Color.BLACK if M.arg("mask", 0) == 1 else null
	if mask == null:
		caverna(Color(M.arg("bg", "#2a2c33")), 1.7, M.arg("quente", 0.6), true)
	else:
		M.ambiente(Color.WHITE)
	var who := lista("who", "cavaleiro,arqueira,maga,clerigo")
	var dx: float = M.arg("dx", 1.4)
	var x0 := -dx * (who.size() - 1) / 2.0
	var cs := lista("cores", "")
	for i in who.size():
		var cj = Color(cs[i]) if cs.size() > i and cs[i] != "" else null
		var b = novo(who[i], Vector3(x0 + i * dx, 0, 0), M.arg("yaw", 20.0), cj, mask)
		var an: String = M.arg("anim", "idle")
		if b.tem(an):
			b.pose(an, M.arg("t", 0.0))
	var c := Camera3D.new(); c.fov = M.arg("fov", 28.0); add_child(c)
	var pr := deg_to_rad(M.arg("pitch", 46.0)); var dist: float = M.arg("dist", 16.0)
	var alvo := Vector3(0, 0.4, 0)
	c.position = alvo + Vector3(0, sin(pr) * dist, cos(pr) * dist)
	c.look_at(alvo, Vector3.UP); c.current = true; M.cam = c

# cada herói com as 4 cores de jogador (e dois da mesma classe lado a lado)
func cores() -> void:
	caverna(Color(M.arg("bg", "#1d1f26")), 1.6, M.arg("quente", 0.5), M.arg("chao", 1) == 1)
	var who := lista("who", "cavaleiro")
	var dx: float = M.arg("dx", 0.9)
	var n := who.size() * 4
	var x0 := -dx * (n - 1) / 2.0
	var i := 0
	for w in who:
		for c in CORES_J:
			var b = novo(w, Vector3(x0 + i * dx, 0, 0), M.arg("yaw", 20.0), c)
			var an: String = M.arg("anim", "idle")
			if b.tem(an):
				b.pose(an, M.arg("t", 0.0) + i * 0.37)
			i += 1
	orto(M.arg("size", 1.6), M.arg("cy", 0.5), M.arg("pitch", 14.0))

# close de uma junta numa pose (deformação): câmera perspectiva mirando um osso
func junta() -> void:
	caverna(Color(M.arg("bg", "#2a2c33")), 1.8, M.arg("quente", 0.3), M.arg("chao", 1) == 1)
	var b = novo(M.arg("who", "cavaleiro"), Vector3.ZERO, M.arg("yaw", 30.0))
	var an: String = M.arg("anim", "idle")
	if b.tem(an):
		b.pose(an, M.arg("t", 0.0) / 60.0)
	b.passo()
	var tr: Transform3D = b.osso_global(M.arg("osso", "forearm.R"))
	var alvo: Vector3 = tr.origin + Vector3(0, M.arg("oy", 0.0), 0)
	var c := Camera3D.new(); c.fov = M.arg("fov", 22.0); add_child(c); c.current = true; M.cam = c
	var az := deg_to_rad(M.arg("caz", 0.0)); var el := deg_to_rad(M.arg("cel", 15.0)); var dist: float = M.arg("dist", 1.0)
	c.position = alvo + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * dist
	c.look_at(alvo, Vector3.UP)

# ------------------------------------------------------------------ palco, juice, ataques.mp4 e anim.mp4
const Lutador = preload("res://lutador.gd")
const Juice = preload("res://juice_oficina.gd")
var J
var cam_fov := 30.0
const COR_GOLPE := {"cavaleiro": Color(1.0, 0.86, 0.6), "arqueira": Color(1.0, 0.8, 0.45), "maga": Color(0.55, 0.92, 1.0), "clerigo": Color(1.0, 0.9, 0.6)}

func palco() -> void:
	M.ambiente(Color("0e1016"))
	var e: Environment = M.env.environment
	e.fog_enabled = true
	e.fog_light_color = Color("1a2130")
	e.fog_density = 0.03
	e.fog_sky_affect = 0.0
	if pc():
		e.ssao_enabled = true
		e.ssao_radius = 0.35; e.ssao_intensity = 1.4; e.ssao_power = 1.3; e.ssao_light_affect = 0.2
		e.glow_enabled = true; e.glow_intensity = 0.45; e.glow_bloom = 0.04; e.glow_hdr_threshold = 1.15
		e.volumetric_fog_enabled = true; e.volumetric_fog_density = 0.016; e.volumetric_fog_albedo = Color("8c9cb4"); e.volumetric_fog_length = 24.0
	M.base_luz(155.0, 60.0, M.arg("key", 1.7))
	M.sol.light_color = Color("a9bcd8")
	M.sol.shadow_bias = 0.02; M.sol.shadow_normal_bias = 0.6; M.sol.shadow_blur = 0.6
	var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-20, 20, 0); rim.light_color = Color("6f8cc0"); rim.light_energy = 0.35; add_child(rim)
	var chao := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); chao.mesh = pm
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/chao_neutro.gdshader")
	chao.material_override = sm; add_child(chao)
	J = Juice.new(); add_child(J)

func lanterna(p: Vector3, e := 1.6) -> void:
	omni(p, Color("ffb060"), e, 6.5, pc())
	var mi := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.05; sp.height = 0.1; mi.mesh = sp
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(2.0, 1.3, 0.6)
	mi.material_override = m; add_child(mi); mi.position = p

var lutas: Array = []
var seg_i := -1
var inimigo_k := {}
var t_seg := 0
var t_fim := 0
var cam_alvo := Vector3.ZERO
var cam_dist := 0.0
var projeteis: Array = []
var grito := {}

func ataques() -> void:
	palco()
	var C3 := [["cavaleiro", "guarda", 1.3, [["ataque1", true], ["ataque2", true], ["ataque3", false]]],
		["arqueira", "carnical", 2.6, [["ataque1", true], ["ataque2", true], ["ataque3", false]]],
		["maga", "isca", 1.9, [["ataque1", true], ["ataque2", true], ["ataque3", false]]],
		["clerigo", "carnical", 0.9, [["ataque1", true], ["ataque2", true], ["ataque3", false]]]]
	var so: String = M.arg("so", "")
	var z := 0.0
	for pl in C3:
		if so != "" and pl[0] != so:
			continue
		lanterna(Vector3(-1.4, 1.7, z - 1.4), 1.3)
		lanterna(Vector3(2.8, 1.7, z + 1.6), 0.9)
		var h = novo(pl[0], Vector3(0, 0, z), 90.0)
		var en = novo(pl[1], Vector3(pl[2], 0, z), -90.0)
		var L = Lutador.new()
		L.b = h
		L.ao_contato = func(lut, a, fc): contato(lut, en, a, fc)
		lutas.append({"h": h, "e": en, "lut": L, "dist": pl[2], "fila": pl[3], "z": z})
		h.pose("idle", 0.0); en.pose("idle", 0.0)
		inimigo_k[en] = {"v": 0.0, "anim": "idle", "tf": 0.0, "x0": pl[2]}
		h.visible = false; en.visible = false
		z -= 30.0
	cam = Camera3D.new(); cam.fov = 30.0; add_child(cam); cam.current = true; M.cam = cam
	passo_cena = passo_ataques

func passo_ataques(f: int) -> void:
	if seg_i >= 0 and not lutas[seg_i]["lut"].ativo:
		t_fim += 1
	if seg_i < 0 or (not lutas[seg_i]["lut"].ativo and t_fim > M.arg("cauda", 48)):
		if seg_i + 1 < lutas.size():
			seg_i += 1
			var L = lutas[seg_i]
			L["lut"].iniciar(L["h"], L["fila"], Vector3(1, 0, 0))
			L["lut"].tf = -16.0
			t_seg = 0
			t_fim = 0
			for L2 in lutas:
				L2["h"].visible = L2 == L; L2["e"].visible = L2 == L
			cam_alvo = Vector3.ZERO
	t_seg += 1
	var cong_any := false
	for L in lutas:
		var lut = L["lut"]
		var c := false
		if lut.ativo and lut.tf < 0.0:
			lut.tf += 1.0
			L["h"].pose("idle", 0.0)
		else:
			c = lut.passo()
		rosto_golpe(L["h"], lut)
		L["h"].passo(c)
		cong_any = cong_any or (c and L == lutas[max(seg_i, 0)])
		passo_inimigo(L["e"], c)
		var fc: Dictionary = lut.ficha() if lut.ativo else {}
		if fc.has("arma_osso") and L["h"].skel.find_bone(fc["arma_osso"]) >= 0:
			var tr: Transform3D = L["h"].osso_global(fc["arma_osso"])
			var ponta := tr * Vector3(0, float(fc["ponta"]), 0)
			var base := tr * Vector3(0, float(fc["ponta"]) * 0.3, 0)
			var sm: Array = fc.get("smear", [])
			var on: bool = sm.size() == 2 and lut.tf >= sm[0] - 1 and lut.tf <= sm[1] + 3
			J.rastro_ponto(L["h"].nome + str(L["z"]), base, ponta, on and not c, COR_GOLPE.get(L["h"].nome, Color(1, 0.9, 0.7)))
			# carga (o cristal e a lanterna acendem; a corda range)
			var cg: Array = fc.get("projetil", {}).get("carga", fc.get("projetil", {}).get("bencao", []))
			if cg.size() == 2 and lut.tf >= cg[0] and lut.tf <= cg[1] and int(lut.tf) % 3 == 0 and not c:
				var o: Vector3 = L["h"].osso_global(fc["arma_osso"]).origin
				J.faisca(o + Vector3(randf_range(-0.1, 0.1), randf_range(-0.05, 0.15), randf_range(-0.1, 0.1)), Vector3(0, 0.8, 0), 12, COR_GOLPE.get(L["h"].nome, Color.WHITE))
	J.passo(cong_any)
	passo_projeteis()
	var L0 = lutas[max(seg_i, 0)]
	var hx: float = L0["h"].position.x; var ex: float = L0["e"].position.x
	var mid := Vector3((hx + ex) * 0.5, 0.5, L0["z"])
	var span := absf(ex - hx) + 1.6
	cam_alvo = mid if cam_alvo == Vector3.ZERO else cam_alvo.lerp(mid, 0.08)
	var tq: Dictionary = J.tremor(f / 60.0)
	# tomada lateral próxima na primeira metade de cada luta, câmera de jogo na segunda
	var lado: bool = L0["lut"].ativo or t_fim < 14
	var pos: Vector3
	if lado:
		cam_dist = lerpf(cam_dist if cam_dist > 0.0 else 2.4, maxf(2.2, span * 0.92), 0.08)
		pos = cam_alvo + Vector3(0.2, 0.42, -cam_dist)
		cam.fov = 30.0 * (1.0 - J.zoom_k)
	else:
		var pr := deg_to_rad(46.0)
		pos = cam_alvo + Vector3(0, sin(pr) * 9.0, cos(pr) * 9.0)
		cam.fov = 26.0 * (1.0 - J.zoom_k)
	cam.position = pos + tq["off"]
	cam.look_at(cam_alvo + tq["off"] * 0.5, Vector3.UP)
	cam.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(tq["rol"]))

func rosto_golpe(h, lut) -> void:
	if grito.get(h, 0) > 0:
		grito[h] -= 1
		return
	if lut.ativo and lut.tf >= 0.0:
		var fc: Dictionary = lut.ficha()
		var an: Array = fc.get("antecipacao", [0, 0])
		h.rosto("esforco" if lut.tf >= an[0] and lut.tf <= fc.get("contato", 0) else "brava", 0.9)
	else:
		h.rosto("")

func passo_projeteis() -> void:
	var vivos: Array = []
	for pj in projeteis:
		pj["t"] += 1.0
		var k: float = pj["t"] / pj["dur"]
		var p: Vector3 = (pj["a"] as Vector3).lerp(pj["b"], k) + Vector3(0, sin(k * PI) * pj["arco"], 0)
		var n: Node3D = pj["n"]
		var d := p - n.global_position
		n.global_position = p
		if d.length() > 0.001:
			n.look_at(p + d, Vector3.UP)
		J.faisca(p, -d * 18.0 + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.5), randf_range(-0.4, 0.4)), 8, pj["cor"])
		if k >= 1.0:
			var fc2: Dictionary = (pj["fc"] as Dictionary).duplicate()
			fc2["_chegou"] = true
			contato(pj["lut"], pj["en"], pj["a_nome"], fc2)
			n.queue_free()
		else:
			vivos.append(pj)
	projeteis = vivos

func projetil(lut, en, a: String, fc: Dictionary) -> void:
	var h = lut.b
	var tipo: String = fc["projetil"].get("tipo", "")
	var ori: Vector3 = h.osso_global(fc.get("arma_osso", "hand.R")).origin
	var cor: Color = COR_GOLPE.get(h.nome, Color.WHITE)
	var n := Node3D.new(); add_child(n); n.global_position = ori
	var mi := MeshInstance3D.new(); n.add_child(mi)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if tipo.begins_with("flecha"):
		var cm := CylinderMesh.new(); cm.top_radius = 0.008; cm.bottom_radius = 0.008; cm.height = 0.45; mi.mesh = cm
		mi.rotation_degrees.x = 90.0
		m.albedo_color = Color(1.6, 1.2, 0.6) if tipo == "flecha_carregada" else Color(0.9, 0.75, 0.5)
	else:
		var sp := SphereMesh.new(); sp.radius = 0.06; sp.height = 0.12; mi.mesh = sp
		m.albedo_color = Color(cor.r * 2.0, cor.g * 2.0, cor.b * 2.0)
	mi.material_override = m
	var lz := OmniLight3D.new(); lz.light_color = cor; lz.light_energy = 1.6; lz.omni_range = 2.2; n.add_child(lz)
	J.golpe(ori, Vector3(1, 0, 0), {"tremor": 0.06, "zoom": 0.0}, cor)
	var alvo: Vector3 = en.global_position + Vector3(0, 0.45, 0)
	var vel: float = fc["projetil"].get("vel", 14.0)
	projeteis.append({"n": n, "a": ori, "b": alvo, "t": 0.0, "dur": maxf(6.0, ori.distance_to(alvo) / vel * 60.0), "fc": fc, "en": en, "lut": lut,
		"a_nome": a, "cor": cor, "arco": 0.12 if tipo.begins_with("flecha") else 0.25})

func contato(lut, en, a: String, fc: Dictionary) -> void:
	var h = lut.b
	if fc.has("projetil") and not fc.get("_chegou", false) and fc["projetil"].has("vel"):
		projetil(lut, en, a, fc)
		h.rosto("grito"); grito[h] = 14
		return
	var dir := Vector3(1, 0, 0)
	var corpo: Vector3 = en.global_position + Vector3(0, 0.45, 0)
	var pos := corpo
	if not fc.get("_chegou", false):
		var tr: Transform3D = h.osso_global(fc.get("arma_osso", "hand.R"))
		var ponta := tr * Vector3(0, float(fc.get("ponta", 0.2)), 0)
		pos = ponta.lerp(corpo, 0.4)
		h.rosto("grito"); grito[h] = 16
	var cor: Color = COR_GOLPE.get(h.nome, Color(1.0, 0.82, 0.5))
	J.golpe(pos, dir, fc, cor)
	if float(fc.get("raio", 0.0)) > 0.0:
		J.anel(Vector3(pos.x, 0.03, pos.z), Vector3.UP, float(fc["raio"]), 20, cor, true)
	en.flash(2)
	var peso: float = fc.get("tremor", 0.3)
	en.impacto(0.6 + peso, 0.2 + 0.15 * peso)
	var k: Dictionary = inimigo_k[en]
	var fim: bool = (a == "ataque3" or a == "") and fc.get("peso", "") == "pesado"
	k["anim"] = "morte" if fim and en.tem("morte") else "dano"
	k["tf"] = 0.0
	k["v"] = float(fc.get("knockback", 0.3)) * (0.03 if k["anim"] == "morte" else 0.05)
	k["cong"] = int(fc.get("hitstop", 0))
	if not fc.get("_chegou", false):
		lut.lento = int(fc.get("camera_lenta", 0))
	J.poeira(Vector3(en.position.x, 0.02, en.position.z), Vector3(-1, 0, 0), 0.45 + 0.5 * peso, 4 + int(6 * peso))

func passo_inimigo(en, cong_hero: bool) -> void:
	var k: Dictionary = inimigo_k[en]
	if k.get("cong", 0) > 0:
		k["cong"] -= 1
		en.passo(true)
		en.pose(k["anim"], k["tf"] / 60.0)
		return
	k["tf"] += 1.0
	if k["v"] > 0.001:
		en.position.x += k["v"]
		k["v"] *= 0.86
		if int(k["tf"]) % 4 == 0:
			J.poeira(Vector3(en.position.x, 0.02, en.position.z), Vector3(1, 0, 0), 0.35, 2)
	var d: float = en.dur(k["anim"]) * 60.0
	if k["anim"] == "dano" and k["tf"] >= d:
		k["anim"] = "idle"; k["tf"] = 0.0
	var tt: float = k["tf"]
	if k["anim"] == "idle":
		tt = fmod(tt, max(en.dur("idle") * 60.0, 1.0))
		en.position.x = lerpf(en.position.x, k["x0"], 0.02)
	elif k["anim"] == "morte":
		tt = minf(tt, d - 0.5)
	en.pose(k["anim"], tt / 60.0)
	en.passo(false)

func anim() -> void:
	palco()
	lanterna(Vector3(-2.0, 1.7, 0.5), 1.3)
	lanterna(Vector3(2.5, 1.7, -1.5), 1.0)
	cam = Camera3D.new(); cam.fov = 28.0; add_child(cam); cam.current = true; M.cam = cam
	var nomes := ["cavaleiro", "arqueira", "maga", "clerigo"]
	for i in nomes.size():
		novo(nomes[i], Vector3(-3.0, 0, -1.65 + i * 1.1), 90.0)
	passo_cena = passo_anim

var herois_anim: Array = []
func passo_anim(f: int) -> void:
	if herois_anim.is_empty():
		for b in bonecos:
			var L = Lutador.new(); L.b = b
			L.ao_contato = func(lut, a, fc):
				var tr: Transform3D = lut.b.osso_global(fc.get("arma_osso", "hand.R"))
				var ponta := tr * Vector3(0, float(fc.get("ponta", 0.2)), 0)
				J.golpe(ponta + Vector3(0.25, 0, 0), Vector3(1, 0, 0), {"tremor": float(fc.get("tremor", 0.2)) * 0.5, "zoom": 0.0}, COR_GOLPE.get(lut.b.nome, Color.WHITE))
				lut.b.rosto("grito"); grito[lut.b] = 14
			herois_anim.append({"b": b, "L": L, "t": 0.0, "fase": ""})
	var soma := Vector3.ZERO
	var cong := false
	var F1: int = M.arg("f1", 170); var F2: int = M.arg("f2", 330)
	for i in herois_anim.size():
		var H: Dictionary = herois_anim[i]
		var b = H["b"]
		var fase := "anda" if f < F1 else ("corre" if f < F2 else "golpe")
		if fase != H["fase"]:
			H["fase"] = fase; H["t"] = 0.0
			if fase == "golpe":
				H["L"].iniciar(b, [["ataque1", true], ["ataque2", true], ["ataque3", false]], Vector3(1, 0, 0))
				H["L"].tf = -float(i * 10)
		var c := false
		if fase == "golpe":
			if H["L"].ativo and H["L"].tf < 0.0:
				H["L"].tf += 1.0; b.pose("idle", 0.0)
			else:
				c = H["L"].passo()
			rosto_golpe(b, H["L"])
		else:
			var fc: Dictionary = b.ficha(b.nome, fase)
			var v: float = fc.get("velocidade", 1.0)
			H["t"] += 1.0
			b.pose(fase, fmod(H["t"], b.dur(fase) * 60.0) / 60.0)
			b.position.x += v / 60.0
			b.rosto("" if fase == "anda" else "esforco", 0.5)
		b.passo(c)
		cong = cong or c
		soma += b.position
		var fc2: Dictionary = H["L"].ficha() if H["L"].ativo else {}
		if fc2.has("arma_osso") and b.skel.find_bone(fc2["arma_osso"]) >= 0:
			var tr: Transform3D = b.osso_global(fc2["arma_osso"])
			var sm: Array = fc2.get("smear", [])
			var on: bool = sm.size() == 2 and H["L"].tf >= sm[0] - 1 and H["L"].tf <= sm[1] + 3
			J.rastro_ponto(b.nome, tr * Vector3(0, float(fc2["ponta"]) * 0.3, 0), tr * Vector3(0, float(fc2["ponta"]), 0), on and not c, COR_GOLPE.get(b.nome, Color.WHITE))
	J.passo(cong)
	var centro := soma / herois_anim.size()
	cam_alvo = centro if cam_alvo == Vector3.ZERO else cam_alvo.lerp(centro, 0.1)
	var tq: Dictionary = J.tremor(f / 60.0)
	var perto := f >= F1 and f < F2
	var alvo := cam_alvo + Vector3(0, 0.4, 0)
	var pos: Vector3
	if perto:
		var u := float(f - F1) / float(F2 - F1)
		pos = alvo + Vector3(1.8 - u * 0.8, 1.0, 3.2)
		cam.fov = 34.0
	else:
		var pr := deg_to_rad(46.0); var dist := 9.5 if f < F1 else 8.0
		pos = alvo + Vector3(0, sin(pr) * dist, cos(pr) * dist)
		cam.fov = 28.0 * (1.0 - J.zoom_k)
	cam.position = pos + tq["off"]
	cam.look_at(alvo + tq["off"] * 0.5, Vector3.UP)
	cam.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(tq["rol"]))
