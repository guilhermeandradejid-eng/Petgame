extends "res://cena_arena.gd"
# Ataques v3 na arena: os combos de cada classe contra bonecos de treino (Afogados), com os EFEITOS v3 e o JUICE
# central disparados no MESMO quadro de contato da ficha (assets/fichas3.json). Uma faixa por classe:
#   Cavaleiro: corte, revés, GOLPE DESCENDENTE e PANCADA DE ESCUDO ("tchá-tchá...TUM ... PUM")
#   Arqueira: tiro rápido (água), tiro firme (resina) e TIRO CARREGADO ("tic, tic...tuuum")
#   Maga: faísca, faísca e ARCO VOLTAICO/Corrente na poça ("ti-ti...CRAC")
#   Clérigo: maçada, revés e ESMAGAMENTO, depois a BÊNÇÃO ("TUM...TUM......TUMM-uá")
# Uma legenda mostra a ficha do golpe em curso (antecipação, ativo, contato, hit-stop, cancelamento, câmera lenta).
var faixas: Array = []      # [s0, s1, heroi, alvos, cam]
var golpes: Array = []      # [s0, s1, rótulo, ficha]
var leg: Label
var leg2: Label
var log_c: Array = []
const SEG := 175
var ombro_ini := -1
var ombro_fim := -1

func elenco() -> void:
	cav = novo("cavaleiro", P_CAV, yaw_para(P_CAV, P_GUA), CORES["cavaleiro"])
	arq = novo("arqueira", P_ARQ, yaw_para(P_ARQ, Vector3(-0.6, 0, 3.4)), CORES["arqueira"])
	mag = novo("maga", P_MAG, yaw_para(P_MAG, P_CARN[1]), CORES["maga"])
	cle = novo("clerigo", P_CAV, yaw_para(P_CAV, P_GUA), CORES["clerigo"])
	herois = [cav, arq, mag, cle]
	for b in herois:
		base_jogador(b, CORES[b.nome], SINAL[b.nome])
	# bonecos de treino: um por faixa (o da Maga são três, na beira da poça)
	var dC := (P_GUA - P_CAV); dC.y = 0; dC = dC.normalized()
	var pt := P_CAV + dC * 1.05
	var pa := [pt, Vector3(-0.6, 0, 3.4), P_CARN[1], P_CARN[3], P_CARN[0], pt + dC * 0.15]
	for i in pa.size():
		var p: Vector3 = pa[i]
		var c = novo("carnical", p, 0.0)
		carn.append(c)
	carn[0].rotation.y = yaw_para(pt, P_CAV); trilha[carn[0]][0][2] = carn[0].rotation.y
	carn[1].rotation.y = yaw_para(pa[1], P_ARQ); trilha[carn[1]][0][2] = carn[1].rotation.y
	for i in [2, 3, 4]:
		carn[i].rotation.y = yaw_para(pa[i], P_MAG); trilha[carn[i]][0][2] = carn[i].rotation.y
	carn[5].rotation.y = yaw_para(pa[5], P_CAV); trilha[carn[5]][0][2] = carn[5].rotation.y
	guarda = carn[0]; isca = carn[1]
	prumo = Node3D.new(); add_child(prumo)
	var cl := CanvasLayer.new(); add_child(cl)
	leg = Label.new(); cl.add_child(leg)
	leg.position = Vector2(28, 20)
	leg.add_theme_font_size_override("font_size", 30)
	leg.add_theme_color_override("font_color", Color(0.96, 0.9, 0.78))
	leg.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06))
	leg.add_theme_constant_override("outline_size", 8)
	leg2 = Label.new(); cl.add_child(leg2)
	leg2.position = Vector2(28, 62)
	leg2.add_theme_font_size_override("font_size", 21)
	leg2.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
	leg2.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06))
	leg2.add_theme_constant_override("outline_size", 6)

# r1: pontos onde o boneco de treino deve estar em cada contato (a arma ALCANÇA o alvo; o avanço da raiz conta)
func alvos_combo(b, anims: Array, ossos: Array, ao_longo: Array, folga: Array, raiz0: Vector3, fwd: Vector3) -> Array:
	var out := []
	var av := 0.0
	for i in anims.size():
		var loc: Vector3 = local_contato(b, anims[i], ossos[i], ao_longo[i])
		var w: Vector3 = raiz0 + fwd * av + b.global_transform.basis * loc
		w.y = 0.0
		var proj := (w - raiz0).dot(fwd)
		var lat := (w - raiz0) - fwd * proj
		var q: Vector3 = raiz0 + fwd * (proj + float(folga[i])) + lat * 0.5
		if i > 0:
			var ant: Vector3 = out[-1]
			if (q - raiz0).dot(fwd) < (ant - raiz0).dot(fwd) + 0.06:
				q = ant + fwd * 0.06
		out.append(q)
		av += float(ficha(b, anims[i]).get("avanco", 0.0))
	return out

# empurra o boneco de treino de Ta até Tb (tranco rápido e assenta)
func empurra(alvo, f: int, Ta: Vector3, Tb: Vector3, yaw: float, gira := 0.0) -> void:
	mover(alvo, f, Ta, yaw)
	mover(alvo, f + 3, Ta.lerp(Tb, 0.7), yaw + gira)
	mover(alvo, f + 12, Tb, yaw)

func golpe_reg(s0: int, b, anim: String, rot: String) -> Dictionary:
	var fc := ficha(b, anim)
	golpes.append([s0, s0 + int(fc.get("recuperacao", [0, 40])[1]), rot, fc, b.nome])
	return fc

func agendar() -> void:
	for b in bonecos:
		tocar(b, 0, "idle", 1.0, true)
	fx.disparar("cb", 0, {"fn": Callable(self, "cb_cena"), "dur": 100000})
	for c in Mundo.CORTINAS:
		var p: Vector3 = c[0]
		fx.disparar("goteira", -40 + int(p.x * 3.0), {"p": chao(p), "larg": float(c[1]) * 0.8, "topo": 9.0})
	var dirC := (P_GUA - P_CAV); dirC.y = 0; dirC = dirC.normalized()
	# ---------------- 1. CAVALEIRO
	var T := 24
	var a1 := golpe_reg(T, cav, "ataque1", "Corte")
	var t2 := T + int(a1["cancelamento"])
	var a2 := golpe_reg(t2, cav, "ataque2", "Revés")
	var t3 := t2 + int(a2["cancelamento"])
	var a3 := golpe_reg(t3, cav, "ataque3", "Golpe Descendente")
	var t4 := t3 + int(a3["cancelamento"]) + 6
	var a4 := golpe_reg(t4, cav, "escudo", "Pancada de Escudo")
	var alvo0 = carn[0]
	var yaw0: float = yaw_para(P_GUA, P_CAV)
	var TC: Array = alvos_combo(cav, ["ataque1", "ataque2", "ataque3", "escudo"], ["espada", "espada", "espada", "escudo"], [0.4, 0.4, 0.5, 0.0], [0.16, 0.16, 0.16, 0.3], P_CAV, dirC)
	print("TREINO cavaleiro ", TC)
	mover(alvo0, 0, TC[0], yaw0)
	var ts := [[T, a1, 1, "ataque1"], [t2, a2, 2, "ataque2"], [t3, a3, 3, "ataque3"]]
	for g in ts:
		tocar(cav, g[0], g[3], 1.0, false, float(g[1]["avanco"]))
		var fcon: int = int(g[0]) + int(g[1]["contato"])
		var gi: int = g[2]
		var e: Dictionary = fx.disparar("espada", fcon, {"heroi": chao(P_CAV), "dir": dirC, "golpe": gi, "alvo": alvo0,
			"r0": 0.14, "r1": float(g[1]["ponta"]) + 0.02, "dur": 60 if gi < 3 else 100})
		e["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cav:espada", float(fcon) + kf)
		ev["espada%d" % gi] = e
		var fcg: Dictionary = g[1]
		contato(fcon - int(fcg["antecipacao"][1]), func(): cav.rosto("esforco"); rosto_ate[cav] = fcon)
		contato(fcon, func(): reacao(cav, alvo0, fcg, e, "espada%d" % gi, gi == 3))
		empurra(alvo0, fcon, TC[gi - 1], TC[gi], yaw0, 0.15 * (1 if gi == 1 else -1))
	tocar(cav, t4, "escudo", 1.0, false, float(a4["avanco"]))
	tocar(cav, t4 + 44, "idle", 1.0, true)
	var fesc: int = t4 + int(a4["contato"])
	var ee: Dictionary = fx.disparar("escudo", fesc, {"heroi": chao(P_CAV), "dir": dirC, "alvo": alvo0, "pre": int(a4["antecipacao"][1]) + 1, "dur": 90})
	ee["c_fn"] = func(kf: float) -> Vector3: return osso_hist("cav:escudo", float(fesc) + kf).origin
	contato(fesc, func(): reacao(cav, alvo0, a4, ee, "escudo", true))
	empurra(alvo0, fesc, TC[3], TC[3] + dirC * 1.3, yaw0, 0.3)
	faixas.append([0, SEG, cav, [alvo0], [chao(P_CAV).lerp(chao(P_GUA), 0.5) + Vector3(0, 0.55, 0), 5.4, 22.0, 8.0, 30.0]])
	# ---------------- 2. ARQUEIRA
	var S2 := SEG
	var alvo1 = carn[1]
	var de_a: Vector3 = chao(P_ARQ) + Vector3(0, 0.55, 0)
	var ap: Vector3 = alvo1.position + Vector3(0, 0.45, 0)
	var voo := maxi(3, int(round((ap - de_a).length() / 0.36)))
	var b1 := golpe_reg(S2 + 20, arq, "ataque2", "Tiro Rápido (flecha d'água)")
	var b2s := S2 + 20 + int(b1["cancelamento"]) + 8
	var b2 := golpe_reg(b2s, arq, "ataque1", "Tiro Firme (flecha de resina)")
	var b3s := b2s + int(b2["cancelamento"]) + 10
	var b3 := golpe_reg(b3s, arq, "tiro_carregado", "Tiro Carregado")
	var tiros := [[S2 + 20, b1, "ataque2", 0.0, "agua"], [b2s, b2, "ataque1", 0.0, "comum"], [b3s, b3, "tiro_carregado", 1.0, "comum"]]
	for tr in tiros:
		tocar(arq, tr[0], tr[2])
		var fc: Dictionary = tr[1]
		var vq: int = maxi(3, int(round(voo * (0.6 if float(tr[3]) > 0.5 else 1.0))))
		var fh: int = int(tr[0]) + int(fc["contato"]) + vq
		var e2: Dictionary = fx.disparar("flecha", fh, {"de": de_a, "alvo": alvo1, "alt": 0.45, "carga": tr[3], "tipo": tr[4], "sem_arco": true, "dur": 70,
			"pre": int(fc["contato"]) + vq})
		ev["flecha_%d" % int(tr[0])] = e2
		var fs: int = int(tr[0]) + int(fc["contato"])
		if float(tr[3]) > 0.5:
			ombro_ini = int(tr[0]); ombro_fim = fs + 1
		contato(fs - 4, func(): arq.rosto("esforco"); rosto_ate[arq] = fs + 2)
		contato(fs, func(): J.tremer(0.08 + 0.2 * float(tr[3]), Vector3(1, 0, 0)); J.soco(0.01 + 0.03 * float(tr[3])))
		contato(fh, func(): reacao(arq, alvo1, fc, e2, "flecha", float(tr[3]) > 0.5))
	tocar(arq, b3s + 70, "idle", 1.0, true)
	faixas.append([S2, S2 + SEG, arq, [alvo1], [chao(P_ARQ).lerp(alvo1.position, 0.62) + Vector3(0, 0.5, 0), 8.0, 30.0, 165.0, 30.0]])
	# ---------------- 3. MAGA
	var S3 := 2 * SEG
	var c1 := golpe_reg(S3 + 16, mag, "ataque1", "Faísca")
	var c2s := S3 + 16 + int(c1["cancelamento"]) + 6
	var c2 := golpe_reg(c2s, mag, "ataque2", "Faísca (revés)")
	var c3s := c2s + int(c2["cancelamento"]) + 10
	var c3 := golpe_reg(c3s, mag, "ataque3", "Arco Voltaico: a Corrente na poça")
	var am := [carn[2], carn[3], carn[4]]
	for k in 2:
		var s0: int = [S3 + 16, c2s][k]
		var fc: Dictionary = [c1, c2][k]
		tocar(mag, s0, ["ataque1", "ataque2"][k])
		var fcon: int = s0 + int(fc["contato"])
		var tgt = am[k]
		var e3: Dictionary = fx.disparar("estalo", fcon, {"ponta_fn": func(_f) -> Vector3: return mag.osso_global("cristal").origin, "alvo": tgt, "cadeia": [am[(k + 1) % 3]], "pre": int(fc["antecipacao"][1]), "dur": 70})
		contato(fcon, func(): reacao(mag, tgt, fc, e3, "estalo", false))
	tocar(mag, c3s, "ataque3")
	tocar(mag, c3s + 66, "idle", 1.0, true)
	var o := chao(P_MAG); o.y = POCA_Y + 0.03
	var fcor: int = c3s + int(c3["contato"])
	ev["corrente"] = fx.disparar("corrente", fcor, {"o": o, "ponta": o + Vector3(0, 1.0, 0), "alvos": am, "agua": mundo.agua_mat, "alcance": 4.2, "dur": 100, "pre": 24})
	contato(c3s + 4, func(): mag.rosto("esforco"); rosto_ate[mag] = fcor)
	contato(fcor, func():
		J.golpe(c3, o, Vector3.DOWN, null, mag, "corrente")
		mag.rosto("grito"); rosto_ate[mag] = fcor + 26
		respingo(o, 24, 1.0)
		for c in am:
			c.flash(2); c.impacto(1.0, 0.3)
			tocar(c, sf, "dano", 0.5); tocar(c, sf + 40, "idle", 1.0, true)
			tremelica[c] = [sf, sf + 36])
	faixas.append([S3, S3 + SEG, mag, am, [chao(P_MAG) + Vector3(0.6, 0.5, -0.4), 7.4, 30.0, -6.0, 30.0]])
	# ---------------- 4. CLÉRIGO
	var S4 := 3 * SEG
	var d1 := golpe_reg(S4 + 16, cle, "ataque1", "Maçada")
	var d2s := S4 + 16 + int(d1["cancelamento"])
	var d2 := golpe_reg(d2s, cle, "ataque2", "Revés de maça")
	var d3s := d2s + int(d2["cancelamento"])
	var d3 := golpe_reg(d3s, cle, "ataque3", "Esmagamento")
	var d4s := d3s + int(d3["cancelamento"]) + 8
	var d4 := golpe_reg(d4s, cle, "bencao", "Bênção")
	var alvo4 = carn[5]
	var TM: Array = alvos_combo(cle, ["ataque1", "ataque2", "ataque3"], ["maca_cabeca", "maca_cabeca", "maca_cabeca"], [0.06, 0.06, 0.06], [0.2, 0.2, 0.12], P_CAV, dirC)
	print("TREINO clerigo ", TM)
	mover(alvo4, 0, TM[0], yaw0)
	var ms := [[S4 + 16, d1, "ataque1"], [d2s, d2, "ataque2"], [d3s, d3, "ataque3"]]
	for gi in 3:
		var g: Array = ms[gi]
		var fcn: int = int(g[0]) + int(g[1]["contato"])
		empurra(alvo4, fcn, TM[gi], TM[mini(gi + 1, 2)] + (dirC * 0.6 if gi == 2 else Vector3.ZERO), yaw0, 0.12)
	for g in ms:
		tocar(cle, g[0], g[2], 1.0, false, float(g[1]["avanco"]))
		var fc: Dictionary = g[1]
		var fcon: int = int(g[0]) + int(fc["contato"])
		var em: Dictionary = fx.disparar("maca", fcon, {"heroi": chao(P_CAV), "dir": dirC, "alvo": alvo4, "pre": int(fc["antecipacao"][1]), "dur": 90 if g[2] != "ataque3" else 130, "r0": 0.36, "r1": 0.6})
		em["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cle:maca", float(fcon) + kf)
		contato(fcon - int(fc["antecipacao"][1]), func(): cle.rosto("esforco"); rosto_ate[cle] = fcon)
		contato(fcon, func(): reacao(cle, alvo4, fc, em, "maca", g[2] == "ataque3"))
	tocar(cle, d4s, "bencao")
	tocar(cle, d4s + 44, "idle", 1.0, true)
	var fb: int = d4s + int(d4["contato"])
	ev["bencao"] = fx.disparar("bencao", fb, {"p": chao(P_CAV) + Vector3(0, 1.3, 0), "base": chao(P_CAV), "aliados": [cle], "R": 2.1, "dur": 120})
	contato(fb, func():
		J.golpe({"tremor": 0.25, "hitstop": 2, "zoom": 0.02, "peso": "leve"}, chao(P_CAV) + Vector3(0, 1.3, 0), Vector3.UP, null, cle, "bencao")
		cle.rosto("alegria"); rosto_ate[cle] = fb + 50)
	faixas.append([S4, S4 + SEG + 20, cle, [alvo4], [chao(P_CAV).lerp(chao(P_GUA), 0.5) + Vector3(0, 0.6, 0), 5.6, 22.0, 8.0, 30.0]])
	contatos.sort_custom(func(x, y): return x[0] < y[0])
	print("ATAQUES fim=%d" % (S4 + SEG + 20))

func reacao(b, alvo, fc: Dictionary, e: Dictionary, nome: String, final: bool) -> void:
	var dir: Vector3 = (alvo.global_position - b.global_position); dir.y = 0; dir = dir.normalized()
	var pcont: Vector3 = alvo.global_position + Vector3(0, 0.55, 0)
	if nome.begins_with("espada"):
		# r1: contato no ponto REAL da lâmina mais perto do corpo do alvo
		pcont = ponto_na_lamina(b, "espada", 0.2, 0.64, alvo, 0.28)
		var tr: Transform3D = b.osso_global("espada")
		var ponta: Vector3 = tr * Vector3(0, 0.64, 0)
		var antes: Vector3 = osso_hist("cav:espada", float(sf) - 2.0) * Vector3(0, 0.64, 0)
		if (ponta - antes).length() > 0.02:
			e["tang"] = (ponta - antes).normalized()
		e["p"] = pcont
		if final:
			var pc_ := ponta; pc_.y = h(pc_.x, pc_.z); e["ponta_c"] = pc_
	elif nome == "maca":
		# r1: a cabeça da maça bate NO alvo (e o anel/rachas nascem embaixo dela, não ao lado)
		var cm: Vector3 = b.osso_global("maca_cabeca") * Vector3(0, 0.06, 0)
		pcont = ponto_na_lamina(b, "maca_cabeca", -0.04, 0.12, alvo, 0.3)
		e["p"] = cm
		var pc_ := cm; pc_.y = h(pc_.x, pc_.z); e["ponta_c"] = pc_
	elif nome == "escudo":
		pcont = b.osso_global("escudo").origin + dir * 0.12
	J.golpe(fc, pcont, dir if not final else (dir + Vector3.DOWN).normalized(), alvo, b, nome)
	alvo.reagir(dir, 0.6 + 1.2 * float(fc.get("tremor", 0.3)))
	b.rosto("grito"); rosto_ate[b] = sf + (12 if not final else 22)
	alvo.rosto("dor")
	tocar(alvo, sf, "dano", 1.0 if not final else 0.7)
	tocar(alvo, sf + 34, "idle", 1.0, true)
	if not (nome.begins_with("espada") or nome == "maca" or nome == "escudo"):
		var kbm: float = float(fc.get("knockback", 0.4)) * (0.25 if not final else 0.55)
		kb[alvo].append([sf, dir * kbm, 8 if not final else 16])
		kb[alvo].append([sf + 50, -dir * kbm, 40])
	if nome.begins_with("espada") or nome == "escudo":
		poeira_em(alvo.global_position, 2 if not final else 4, 0.5 if not final else 0.8)
	log_c.append([fr, sf, b.nome, nome])
	print("CONTATO real=%d historia=%d %s %s" % [fr, sf, b.nome, nome])

func faixa_atual() -> Array:
	for fa in faixas:
		if s >= float(fa[0]) and s < float(fa[1]):
			return fa
	return faixas[-1]

var cam_faixa := -1
var cam_ombro := false
var cam_ok := false
var cam_olho := Vector3.ZERO
var cam_mira := Vector3.ZERO
var cam_fov := 30.0

func passo(f_real: int) -> void:
	fr = f_real
	var avanca: float = J.avancar()
	if M.arg("modo", "clipe") == "quadro":
		var alvo_s: float = M.arg("s", 90.0)
		var frames: int = M.arg("frames", 3)
		s = minf(alvo_s - float(frames - 1 - f_real), alvo_s)
	else:
		s = float(M.arg("s0", 0.0)) if f_real == 0 else s + avanca
	sf = int(floor(s + 0.0001))
	var t := f_real / 60.0
	M.gset("vento", Vector4(0.6, -0.3, 0.4, t))
	M.gset("resp", Vector4(0.25, -10.0, 0.0, 0.0))
	mundo.passo(t)
	# r1: posa ANTES dos contatos: a arma lida no contato é a do quadro do contato (não a do quadro anterior)
	var fa0 := faixa_atual()
	for b in bonecos:
		if b == fa0[2] or b in fa0[3]:
			pose_em(b, s)
	if sf != sf_ant:
		for c in contatos:
			if int(c[0]) > sf_ant and int(c[0]) <= sf:
				if M.arg("modo", "clipe") == "quadro" and int(c[0]) < sf - 30:
					continue
				(c[1] as Callable).call()
		sf_ant = sf
	var fa := faixa_atual()
	for b in bonecos:
		b.visible = b == fa[2] or b in fa[3]
		if bases.has(b):
			bases[b].visible = b.visible
	for b in bonecos:
		if b.visible:
			pose_em(b, s)
			b.passo(J.congelado())
		if rosto_ate.has(b) and sf >= int(rosto_ate[b]):
			b.rosto("")
			rosto_ate.erase(b)
	for c in carn:
		if c.visible and not rosto_ate.has(c):
			pass
	gravar("cav:espada", cav, "espada")
	gravar("cav:escudo", cav, "escudo")
	gravar("cle:maca", cle, "maca")
	luzes_herois()
	cenario(t)
	bases_passo()
	fx.passo(sf)
	# legenda: a ficha do golpe em curso
	var txt := ""; var txt2 := ""
	for g in golpes:
		if s >= float(g[0]) and s < float(g[1]) + 10.0 and g[4] == fa[2].nome:
			var fc: Dictionary = g[3]
			txt = "%s  ·  %s" % [String(g[4]).capitalize(), g[2]]
			txt2 = "antecipação %d q  ·  contato q%d  ·  ativo %d-%d  ·  hit-stop %d  ·  cancelamento q%d" % [int(fc["antecipacao"][1]), int(fc["contato"]), int(fc["ativo"][0]), int(fc["ativo"][1]), int(fc["hitstop"]), int(fc["cancelamento"])]
			if int(fc.get("camera_lenta", 0)) > 0:
				txt2 += "  ·  câmera lenta %d" % int(fc["camera_lenta"])
			txt2 += "  ·  tremor %.2f (%s)" % [float(fc["tremor"]), String(fc["peso"])]
	if txt == "":
		txt = String(fa[2].nome).capitalize()
	leg.text = txt; leg2.text = txt2
	# câmera da faixa + juice. r1: mira o meio entre o herói e o alvo (15% puxado para o alvo) e afasta até os dois
	# caberem na caixa segura; a Arqueira ganha uma câmera SOBRE O OMBRO na carga do tiro carregado
	var c: Array = fa[4]
	var her = fa[2]
	var alv = (fa[3] as Array)[0]
	var alvo: Vector3 = (c[0] as Vector3).lerp(her.global_position + Vector3(0, 0.55, 0), 0.25)
	var dist: float = c[1]; var pitch := deg_to_rad(c[2]); var yaw := deg_to_rad(c[3])
	var fovc: float = c[4]
	if her == arq:
		# r2b: a Arqueira de perto (5,5 m): a puxada, a tensão e o recuo do arco leem; o alvo fica na borda do quadro
		alvo = her.global_position.lerp(alv.global_position, 0.42) + Vector3(0, 0.5, 0)
		dist = 6.4
	elif her != mag:
		alvo = her.global_position.lerp(alv.global_position, 0.65) + Vector3(0, 0.5, 0)
		dist = enquadra(alvo, dist * 0.8, pitch, yaw, fovc, par_pts(her, alv, 1.05, 1.05))
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var pos := alvo + back * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0)
	var xf := Transform3D(Basis.looking_at(alvo - pos, Vector3.UP), pos)
	if her == arq and ombro_ini > 0 and s >= float(ombro_ini) and s < float(ombro_fim):
		var fw: Vector3 = alv.global_position - arq.global_position; fw.y = 0.0; fw = fw.normalized()
		var rt := fw.cross(Vector3.UP).normalized()
		var omb: Vector3 = arq.global_position + Vector3(0, 0.62, 0) - rt * 0.0
		var cp: Vector3 = omb - fw * 3.0 * cos(deg_to_rad(12.0)) - rt * 0.6 + Vector3(0, 3.0 * sin(deg_to_rad(12.0)), 0)
		var look: Vector3 = alv.global_position + Vector3(0, 0.45, 0)
		xf = Transform3D(Basis.looking_at(look - cp, Vector3.UP), cp)
		fovc = 34.0; dist = 3.0
	# r2b: câmera CONTÍNUA dentro da faixa (sem corte entre os golpes do combo): posição, alvo e fov amortecidos;
	# só corta quando a faixa muda ou na câmera de ombro da Arqueira
	var faixa_id: int = faixas.find(fa)
	var olho := xf.origin
	var mira := xf.origin - xf.basis.z * dist
	var ombro: bool = her == arq and ombro_ini > 0 and s >= float(ombro_ini) and s < float(ombro_fim)
	if cam_faixa != faixa_id or ombro != cam_ombro or not cam_ok:
		cam_olho = olho; cam_mira = mira; cam_fov = fovc
	else:
		var k_ := 0.14
		cam_olho = cam_olho.lerp(olho, k_); cam_mira = cam_mira.lerp(mira, k_); cam_fov = lerpf(cam_fov, fovc, k_)
	cam_faixa = faixa_id; cam_ombro = ombro; cam_ok = true
	xf = Transform3D(Basis.looking_at(cam_mira - cam_olho, Vector3.UP), cam_olho)
	fovc = cam_fov
	J.aplicar_camera(cam, xf, fovc, dist / 5.0)
	if cam.attributes is CameraAttributesPractical:
		(cam.attributes as CameraAttributesPractical).dof_blur_far_distance = dist + 8.0

func telegrafia() -> void:
	pass

func luzes_herois() -> void:
	for i in herois.size():
		var b = herois[i]
		if not b.visible:
			M.gset("lq%d" % i, Vector4(0, -999, 0, 0))
			continue
		var lp: Vector3 = b.osso_global("lanterna").origin
		var trem := 1.0 + 0.05 * sin(fr * 0.31 + i * 1.7) + 0.03 * sin(fr * 0.77 + i)
		M.gset("lq%d" % i, Vector4(lp.x, lp.y - 0.55, lp.z, (1.15 if b.nome != "clerigo" else 1.5) * trem))
