extends "res://cena_arena.gd"
# Estresse v3 da prévia web (Compatibility, 1280x720, câmera de jogo): os 4 heróis clássicos com anel e luz de
# borda na cor do jogador, 20 inimigos (14 Afogados, 3 Lanterneiros Cegos, 3 Guardas Afundados) e 3 efeitos v3 no
# mesmo quadro: a Corrente na poça (Maga), o Golpe Descendente do Cavaleiro no Guarda e a Bênção do Clérigo.
# mascara=1 renderiza a máscara dos portões (heróis em vermelho, inimigos em verde, identidade no azul).
var mask := false
var poses := {}          # boneco -> [anim, t]
var S := 120
var mascs := {}

func montar(main) -> void:
	mask = main.arg("mascara", 0) == 1
	super.montar(main)
	if mask:
		if pos:
			pos.visible = false
		mundo.visible = false
		fx.visible = false
		M.sol.visible = false
		for l in luzes_postes:
			l.visible = false
		for b in bases:
			bases[b].visible = false
		for c in cam.get_children():
			c.visible = false
		var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR
		e.background_color = Color.BLACK
		env.environment = e; add_child(env)

func novo_m(n: String, p: Vector3, yaw: float, cor, mc):
	var b = Boneco3.new()
	add_child(b)
	b.setup(n, cor, mc)
	b.position = chao(p)
	if na_agua(p) and n != "guarda":
		b.position.y = POCA_Y - 0.04
	b.rotation.y = yaw
	if mc == null:
		b.springs_default()
		if pc:
			b.luz_propria(0.55, 1.3)
	agenda[b] = []; trilha[b] = [[0, p, yaw]]; kb[b] = []
	bonecos.append(b)
	mascs[b] = mc
	return b

func elenco() -> void:
	var hp := [["cavaleiro", P_CAV, yaw_para(P_CAV, P_GUA)], ["arqueira", P_ARQ, yaw_para(P_ARQ, P_ISCA)],
		["maga", P_MAG, yaw_para(P_MAG, Vector3(-1.7, 0, -0.5))], ["clerigo", P_CLE, yaw_para(P_CLE, P_CAV) - 0.3]]
	for i in 4:
		var mc = Color8(255, 0, [60, 110, 160, 210][i]) if mask else null
		var b = novo_m(hp[i][0], hp[i][1], hp[i][2], CORES[hp[i][0]], mc)
		herois.append(b)
		base_jogador(b, CORES[b.nome], SINAL[b.nome])
	cav = herois[0]; arq = herois[1]; mag = herois[2]; cle = herois[3]
	var rr := RandomNumberGenerator.new(); rr.seed = 11
	var j := 0
	for k in 14:
		var a := TAU * k / 14.0 + rr.randf_range(-0.15, 0.15)
		var r := rr.randf_range(2.0, 5.2)
		var p := Vector3(0.3 + cos(a) * r * 1.3, 0, 0.2 + sin(a) * r * 0.8)
		if p.distance_to(P_CAV) < 1.2 or p.distance_to(P_CLE) < 1.2 or p.distance_to(P_ARQ) < 1.2:
			p += (p - Vector3(0.3, 0, 0.2)).normalized() * 1.3
		var mc = Color8(0, 255, 40 + j * 9) if mask else null
		var c = novo_m("carnical", p, yaw_para(p, P_MAG), null, mc)
		carn.append(c)
		j += 1
	for k in 3:
		var p: Vector3 = [Vector3(-4.6, 0, -3.2), Vector3(1.6, 0, -3.9), Vector3(5.8, 0, -2.2)][k]
		var mc = Color8(0, 255, 40 + j * 9) if mask else null
		var b2 = novo_m("isca", p, yaw_para(p, P_MAG), null, mc)
		if k == 1:
			isca = b2
		j += 1
	for k in 3:
		var p: Vector3 = [P_GUA, Vector3(-6.4, 0, 0.6), Vector3(6.4, 0, 1.2)][k]
		var mc = Color8(0, 255, 40 + j * 9) if mask else null
		var g = novo_m("guarda", p, yaw_para(p, P_CAV if k == 0 else P_MAG), null, mc)
		if k == 0:
			guarda = g
		j += 1
	if mask:
		for b in bonecos:
			var mi := MeshInstance3D.new()
			var q := CylinderMesh.new(); var rad := 0.3 if b.nome in Boneco3.HEROIS else (0.45 if b.nome == "guarda" else 0.28)
			q.top_radius = rad; q.bottom_radius = rad; q.height = 0.01
			mi.mesh = q
			var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = mascs[b]
			mi.material_override = m
			mi.position = b.position + Vector3(0, 0.03, 0)
			add_child(mi)
	prumo = Node3D.new(); add_child(prumo)

func agendar() -> void:
	S = int(M.arg("s", 120))
	var fcor := S - 6
	var fesp := S - 2
	var fben := S - 30
	var c3 := ficha(cav, "ataque3")
	var m3 := ficha(mag, "ataque3")
	var bf := ficha(cle, "bencao")
	poses[cav] = ["ataque3", (float(c3.get("contato", 18)) + 2.0) / 60.0]
	poses[mag] = ["ataque3", (float(m3.get("contato", 36)) + 6.0) / 60.0]
	poses[cle] = ["bencao", (float(bf.get("contato", 16)) + 30.0) / 60.0]
	poses[arq] = ["ataque2", 0.15]
	var alvos: Array = []
	for i in carn.size():
		var c = carn[i]
		if na_agua(c.position) or c.position.distance_to(P_MAG) < 3.6:
			if alvos.size() < 4:
				alvos.append(c)
				poses[c] = ["dano", 0.08]
				continue
		poses[c] = ["telegrafa", 0.3] if i % 3 == 0 else (["anda", 0.1 * i] if i % 3 == 1 else ["idle", 0.07 * i])
	for b in bonecos:
		if not poses.has(b):
			poses[b] = ["telegrafa", 0.4] if b == isca else ["idle", 0.1]
	poses[guarda] = ["dano", 0.04]
	var o := chao(P_MAG); o.y = POCA_Y + 0.03
	ev["corrente"] = fx.disparar("corrente", fcor, {"o": o, "ponta": o + Vector3(0, 1.0, 0), "alvos": alvos, "agua": mundo.agua_mat, "alcance": 4.2, "dur": 110})
	var dirC := (P_GUA - P_CAV); dirC.y = 0; dirC = dirC.normalized()
	ev["espada3"] = fx.disparar("espada", fesp, {"heroi": chao(P_CAV), "dir": dirC, "golpe": 3, "alvo": guarda, "r0": 0.14, "r1": float(c3.get("ponta", 0.6)) + 0.02, "dur": 100})
	ev["bencao"] = fx.disparar("bencao", fben, {"p": chao(P_CLE) + Vector3(0, 1.3, 0), "base": chao(P_CLE), "aliados": herois, "R": 2.1, "dur": 170})
	for c in alvos:
		tremelica[c] = [fcor, fcor + 40]

func passo(f_real: int) -> void:
	var frames: int = M.arg("frames", 30)
	s = float(S) - float(frames - 1 - f_real) * 0.0
	sf = S
	var t := f_real / 60.0
	M.gset("vento", Vector4(0.6, -0.3, 0.4, t))
	M.gset("resp", Vector4(0.25, -10.0, 0.0, 0.0))
	mundo.passo(t)
	for b in bonecos:
		var pz: Array = poses[b]
		b.pose(pz[0], minf(float(pz[1]), b.dur(pz[0]) - 0.001))
		b.passo(false)
	if not mask:
		var e3: Dictionary = ev["espada3"]
		var tr: Transform3D = cav.osso_global("espada")
		var ponta: Vector3 = tr * Vector3(0, 0.55, 0)
		e3["p"] = ponta.lerp(guarda.global_position + Vector3(0, 0.75, 0), 0.35)
		var pc_ := ponta; pc_.y = h(pc_.x, pc_.z); e3["ponta_c"] = pc_
		ev["corrente"]["ponta"] = mag.osso_global("cristal").origin
		ev["bencao"]["p"] = cle.osso_global("prop").origin + Vector3(0, 0.12, 0)
		luzes_herois()
		bases_passo()
		fx.passo(sf)
	telegrafia()
	var gm := [Vector3(0.6, 0.0, 1.3), 16.0, 46.0, 0.0, 28.0]
	var alvo: Vector3 = gm[0]; var dist: float = gm[1]; var pitch := deg_to_rad(gm[2]); var yaw := deg_to_rad(gm[3])
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var pos := alvo + back * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0)
	cam.global_transform = Transform3D(Basis.looking_at(alvo - pos, Vector3.UP), pos)
	cam.fov = gm[4]

func telegrafia() -> void:
	for b in bonecos:
		if b.nome in Boneco3.HEROIS:
			continue
		b.todos("emis_k", 2.6 if poses[b][0] == "telegrafa" else 1.0)
