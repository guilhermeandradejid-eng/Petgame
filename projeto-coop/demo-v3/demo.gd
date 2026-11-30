extends "res://cena_ataques3.gd"
# DEMO JOGÁVEL de Plumbdeep v3 (rodada 2b): o mesmo mundo, os mesmos heróis, animações, fichas, efeitos e juice das
# provas, agora no controle do jogador. Treino na beira da Poça sob a Cascata contra Afogados que reagem e voltam.
#   1-4 ou Tab: troca de herói (Cavaleiro, Arqueira, Maga, Clérigo)
#   WASD / setas: anda; Shift: corre
#   J: ataque (combo: aperte de novo na janela de cancelamento)
#   K: especial (Cavaleiro: pancada de escudo; Arqueira: tiro carregado; Maga: Arco Voltaico / Corrente; Clérigo: Bênção)
#   L: Cavaleiro: bloqueio; Arqueira: Flecha de Gelo (Casca de Gelo) num aliado
#   Q / E: gira a câmera; roda do mouse ou +/-: zoom;  R: os Afogados voltam;  F1: esconde a ajuda;  Esc: sai
# Toque (celular/tablet): botões na tela (heróis, Ataque, Especial, Extra) e TOQUE NO CHÃO para andar até lá.
# Rode:  godot --path proj -- cena=demo pc=1        (pc=1 = nível PC: névoa volumétrica, SSAO, luzes reais)
#        godot --path proj --rendering-method gl_compatibility -- cena=demo   (nível iPhone)
const NOMES := ["cavaleiro", "arqueira", "maga", "clerigo"]
const COMBO := {"cavaleiro": ["ataque1", "ataque2", "ataque3"], "arqueira": ["ataque2", "ataque1", "ataque2"],
	"maga": ["ataque1", "ataque2", "ataque1"], "clerigo": ["ataque1", "ataque2", "ataque3"]}
const ROTULO := {"cavaleiro": ["Corte", "Revés", "Golpe Descendente", "Pancada de Escudo"],
	"arqueira": ["Tiro Rápido", "Tiro Firme", "Tiro Rápido", "Tiro Carregado"],
	"maga": ["Faísca", "Faísca (revés)", "Faísca", "Arco Voltaico"],
	"clerigo": ["Maçada", "Revés de Maça", "Esmagamento", "Bênção"]}
var ativo := 0
var estado := {}          # herói -> {acao, s0, fc, combo, fim}
var teclas := {}
var cam_yaw := 0.0
var cam_dist := 8.5
var cam_olho2 := Vector3.ZERO
var cam_mira2 := Vector3.ZERO
var cam_iniciada := false
var vida := {}            # inimigo -> golpes que ainda aguenta
var origem := {}          # inimigo -> [pos, yaw]
var volta := {}           # inimigo -> quadro em que volta
var ajuda: Label
var mostrar_ajuda := true
var botoes := {}          # ação -> apertado neste quadro (toque/mouse nos botões da tela)
var destino = null        # toque no chão: o herói anda até lá
var barra_h: HBoxContainer
var barra_a: HBoxContainer

func montar(main) -> void:
	Engine.max_fps = 60
	super.montar(main)
	if has_method("ui_nova"):
		return      # jogo.gd monta a própria interface (HUD de toque, título, pausa)
	var cl := CanvasLayer.new(); add_child(cl)
	ajuda = Label.new(); cl.add_child(ajuda)
	ajuda.position = Vector2(28, 110)
	ajuda.add_theme_font_size_override("font_size", 18)
	ajuda.add_theme_color_override("font_color", Color(0.9, 0.88, 0.82))
	ajuda.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.06))
	ajuda.add_theme_constant_override("outline_size", 6)
	# botões de toque (também respondem ao mouse)
	var ui := Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(ui)
	var hb := HBoxContainer.new(); ui.add_child(hb)
	hb.add_theme_constant_override("separation", 10)
	barra_h = hb
	for i in 4:
		hb.add_child(botao(["Cavaleiro", "Arqueira", "Maga", "Clérigo"][i], "h%d" % i, CORES[NOMES[i]]))
	var hb2 := HBoxContainer.new(); ui.add_child(hb2)
	hb2.add_theme_constant_override("separation", 10)
	barra_a = hb2
	hb2.add_child(botao("Ataque", "J", Color(0.95, 0.85, 0.6)))
	hb2.add_child(botao("Especial", "K", Color(0.95, 0.7, 0.4)))
	hb2.add_child(botao("Extra", "L", Color(0.7, 0.8, 0.95)))
	ajuda.text = "1-4 / Tab: herói    WASD: anda    Shift: corre    J: ataque (combo)    K: especial\nL: bloqueio (Cavaleiro) / Casca de Gelo num aliado (Arqueira)    Q/E: gira a câmera    roda/+/-: zoom    R: Afogados voltam    F1: ajuda    Esc: sai"

func botao(txt: String, acao: String, cor: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(140, 76)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", cor)
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.06, 0.08, 0.55); sb.set_corner_radius_all(14)
	sb.border_color = Color(cor.r, cor.g, cor.b, 0.7); sb.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate(); sb2.bg_color = Color(cor.r, cor.g, cor.b, 0.35)
	b.add_theme_stylebox_override("pressed", sb2); b.add_theme_stylebox_override("hover", sb)
	b.button_down.connect(func(): botoes[acao] = true)
	return b

func elenco() -> void:
	cav = novo("cavaleiro", Vector3(2.6, 0, 4.2), 0.4, CORES["cavaleiro"])
	arq = novo("arqueira", Vector3(-3.6, 0, 3.0), 0.4, CORES["arqueira"])
	mag = novo("maga", P_MAG, 0.4, CORES["maga"])
	cle = novo("clerigo", Vector3(0.9, 0, 5.0), 0.4, CORES["clerigo"])
	herois = [cav, arq, mag, cle]
	for b in herois:
		base_jogador(b, CORES[b.nome], SINAL[b.nome])
		estado[b] = {"acao": "", "s0": 0, "fc": {}, "combo": -1, "fim": 0}
	var pts := [P_CARN[0], P_CARN[1], P_CARN[2], P_CARN[3], Vector3(4.3, 0, 2.6), Vector3(-1.8, 0, 3.0), Vector3(-5.2, 0, 0.6), Vector3(-1.2, 0, 6.0)]
	for p in pts:
		var c = novo("carnical", p, yaw_para(p, Vector3(0.5, 0, 3.5)))
		carn.append(c)
		vida[c] = 4
		origem[c] = [p, c.rotation.y]
	guarda = novo("guarda", Vector3(5.6, 0, 5.6), yaw_para(Vector3(5.6, 0, 5.6), P_CAV))
	vida[guarda] = 6
	origem[guarda] = [Vector3(5.6, 0, 5.6), guarda.rotation.y]
	isca = carn[7]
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

func agendar() -> void:
	var i := 0
	for b in bonecos:
		tocar(b, -i * 13, "idle", 1.0, true)
		i += 1
	fx.disparar("cb", 0, {"fn": Callable(self, "cb_cena"), "dur": 100000000})
	for c in Mundo.CORTINAS:
		var p: Vector3 = c[0]
		fx.disparar("goteira", -40 + int(p.x * 3.0), {"p": chao(p), "larg": float(c[1]) * 0.8, "topo": 9.0, "dur": 100000000})

# ------------------------------------------------------------------ entrada
func apertou(k: int) -> bool:
	var agora := Input.is_physical_key_pressed(k)
	var antes: bool = teclas.get(k, false)
	teclas[k] = agora
	return agora and not antes

func _unhandled_input(ev_: InputEvent) -> void:
	# toque/clique no chão (fora dos botões): o herói anda até lá
	if ev_ is InputEventMouseButton and ev_.pressed and ev_.button_index == MOUSE_BUTTON_LEFT:
		var o := cam.project_ray_origin(ev_.position); var d := cam.project_ray_normal(ev_.position)
		if absf(d.y) > 0.05:
			var t := -(o.y - 0.0) / d.y
			if t > 0.0:
				destino = o + d * t
	if ev_ is InputEventMouseButton and ev_.pressed:
		if ev_.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = clampf(cam_dist - 0.6, 3.5, 18.0)
		elif ev_.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = clampf(cam_dist + 0.6, 3.5, 18.0)

func heroi():
	return herois[ativo]

# reposiciona a trilha do boneco onde ele está (assume o avanço dos golpes) e limpa a agenda
func assentar(b, yaw = null) -> void:
	var p: Vector3 = b.position
	trilha[b] = [[0, Vector3(p.x, 0, p.z), b.rotation.y if yaw == null else float(yaw)]]
	agenda[b] = []

func alvo_perto(b, alcance: float, cone := 0.35):
	var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
	var melhor = null; var md := 1e9
	for c in carn + [guarda]:
		if not c.visible or morto.has(c):
			continue
		var d: Vector3 = c.global_position - b.global_position; d.y = 0
		var L := d.length()
		if L > alcance or L < 0.05:
			continue
		var custo := L * (1.6 - d.normalized().dot(fw))
		if d.normalized().dot(fw) < cone - 1.0:
			continue
		if custo < md:
			md = custo; melhor = c
	return melhor

func iniciar(b, anim: String, fc: Dictionary, combo: int, alvo = null) -> int:
	var yaw: float = b.rotation.y
	if alvo != null:
		yaw = yaw_para(b.global_position, alvo.global_position)
	assentar(b, yaw)
	var s0 := sf + 1
	tocar(b, s0, anim, 1.0, false, float(fc.get("avanco", 0.0)))
	var fim := s0 + int(fc.get("recuperacao", [0, 40])[1])
	tocar(b, fim, "idle", 1.0, true)
	estado[b] = {"acao": anim, "s0": s0, "fc": fc, "combo": combo, "fim": fim}
	b.rotation.y = yaw
	return s0

func pode_agir(b) -> bool:
	var st: Dictionary = estado[b]
	if st["acao"] == "" or sf >= int(st["fim"]):
		return true
	return sf >= int(st["s0"]) + int(st["fc"].get("cancelamento", 30))

# ------------------------------------------------------------------ ações
func ataque(b) -> void:
	if not pode_agir(b):
		return
	var st: Dictionary = estado[b]
	var i := 0
	if st["acao"] != "" and int(st["combo"]) >= 0 and sf < int(st["fim"]) + 12:
		i = (int(st["combo"]) + 1) % 3
	var anim: String = COMBO[b.nome][i]
	var fc := ficha(b, anim)
	match b.nome:
		"cavaleiro":
			var alvo = alvo_perto(b, 2.4)
			var s0 := iniciar(b, anim, fc, i, alvo)
			var fcon: int = s0 + int(fc["contato"])
			var gi := i + 1
			var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
			var e: Dictionary = fx.disparar("espada", fcon, {"heroi": chao(b.position), "dir": fw, "golpe": gi, "alvo": alvo,
				"r0": 0.14, "r1": float(fc.get("ponta", 0.62)) + 0.02, "dur": 60 if gi < 3 else 100})
			e["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cav:espada", float(fcon) + kf)
			contato(fcon - int(fc["antecipacao"][1]), func(): b.rosto("esforco"); rosto_ate[b] = fcon)
			contato(fcon, func(): acertar(b, alvo, fc, e, "espada%d" % gi, gi == 3))
		"clerigo":
			var alvo = alvo_perto(b, 2.3)
			var s0 := iniciar(b, anim, fc, i, alvo)
			var fcon: int = s0 + int(fc["contato"])
			var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
			var em: Dictionary = fx.disparar("maca", fcon, {"heroi": chao(b.position), "dir": fw, "alvo": alvo, "pre": int(fc["antecipacao"][1]),
				"dur": 90 if anim != "ataque3" else 130, "r0": 0.36, "r1": 0.6})
			em["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cle:maca", float(fcon) + kf)
			contato(fcon - int(fc["antecipacao"][1]), func(): b.rosto("esforco"); rosto_ate[b] = fcon)
			contato(fcon, func(): acertar(b, alvo, fc, em, "maca", anim == "ataque3"))
		"arqueira":
			tiro(b, anim, fc, i, 0.0, ["agua", "comum", "agua"][i])
		"maga":
			var alvo = alvo_perto(b, 9.0, 0.6)
			var s0 := iniciar(b, anim, fc, i, alvo)
			var fcon: int = s0 + int(fc["contato"])
			if alvo != null:
				var outro = null
				for c in carn + [guarda]:
					if c != alvo and c.visible and not morto.has(c) and c.global_position.distance_to(alvo.global_position) < 3.5:
						outro = c; break
				var e3: Dictionary = fx.disparar("estalo", fcon, {"ponta_fn": func(_f) -> Vector3: return b.osso_global("cristal").origin, "alvo": alvo,
					"cadeia": [outro] if outro != null else [], "pre": int(fc["antecipacao"][1]), "dur": 70})
				contato(fcon, func(): acertar(b, alvo, fc, e3, "estalo", false))

func tiro(b, anim: String, fc: Dictionary, combo: int, carga: float, tipo: String) -> void:
	var alvo = alvo_perto(b, 11.0, 0.7)
	var s0 := iniciar(b, anim, fc, combo, alvo)
	var fs: int = s0 + int(fc["contato"])
	if alvo == null:
		return
	var de: Vector3 = chao(b.position) + Vector3(0, 0.55, 0)
	var ap: Vector3 = alvo.global_position + Vector3(0, 0.45, 0)
	var vq: int = maxi(3, int(round((ap - de).length() / 0.36 * (0.6 if carga > 0.5 else 1.0))))
	var fh: int = fs + vq
	var e2: Dictionary = fx.disparar("flecha", fh, {"de": de, "alvo": alvo, "alt": 0.45, "carga": carga, "tipo": tipo, "sem_arco": true, "dur": 70,
		"pre": int(fc["contato"]) + vq})
	contato(fs - 4, func(): b.rosto("esforco"); rosto_ate[b] = fs + 2)
	contato(fs, func(): J.tremer(0.08 + 0.2 * carga, Vector3(1, 0, 0)); J.soco(0.01 + 0.03 * carga))
	contato(fh, func(): acertar(b, alvo, fc, e2, "flecha", carga > 0.5))

func especial(b) -> void:
	if not pode_agir(b):
		return
	match b.nome:
		"cavaleiro":
			var fc := ficha(b, "escudo")
			var alvo = alvo_perto(b, 2.6)
			var s0 := iniciar(b, "escudo", fc, -1, alvo)
			var fesc: int = s0 + int(fc["contato"])
			var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
			var ee: Dictionary = fx.disparar("escudo", fesc, {"heroi": chao(b.position), "dir": fw, "alvo": alvo, "pre": int(fc["antecipacao"][1]) + 1, "dur": 90})
			ee["c_fn"] = func(kf: float) -> Vector3: return osso_hist("cav:escudo", float(fesc) + kf).origin
			contato(fesc, func(): acertar(b, alvo, fc, ee, "escudo", true))
		"arqueira":
			tiro(b, "tiro_carregado", ficha(b, "tiro_carregado"), -1, 1.0, "comum")
		"maga":
			var fc := ficha(b, "ataque3")
			var s0 := iniciar(b, "ataque3", fc, -1, alvo_perto(b, 6.0, 0.9))
			var fcor: int = s0 + int(fc["contato"])
			var o := chao(b.position)
			var agua := na_agua(b.position)
			if agua:
				o.y = POCA_Y + 0.03
			var am := []
			for c in carn + [guarda]:
				if c.visible and not morto.has(c) and c.global_position.distance_to(b.global_position) < 4.4:
					am.append(c)
			var ec: Dictionary = fx.disparar("corrente", fcor, {"o": o, "ponta": o + Vector3(0, 1.0, 0), "alvos": am, "agua": mundo.agua_mat if agua else null,
				"alcance": 4.2, "dur": 100, "pre": 24, "circ_R": 1.6})
			contato(s0 + 4, func(): b.rosto("esforco"); rosto_ate[b] = fcor)
			contato(fcor, func():
				J.golpe(fc, o, Vector3.DOWN, null, b, "corrente")
				b.rosto("grito"); rosto_ate[b] = fcor + 26
				respingo(o, 24, 1.0)
				for c in am:
					c.flash(2); c.impacto(1.0, 0.3)
					tocar(c, sf, "dano", 0.5); tocar(c, sf + 40, "idle", 1.0, true)
					tremelica[c] = [sf, sf + 36]
					ferir(c, 2))
		"clerigo":
			var fc := ficha(b, "bencao")
			var s0 := iniciar(b, "bencao", fc, -1)
			var fb: int = s0 + int(fc["contato"])
			var base := chao(b.position)
			var al := []
			for h_ in herois:
				if h_.global_position.distance_to(b.global_position) < 2.6:
					al.append(h_)
			fx.disparar("bencao", fb, {"p": base + Vector3(0, 1.3, 0), "base": base, "aliados": al, "R": 2.1, "dur": 120})
			contato(fb, func():
				J.golpe({"tremor": 0.25, "hitstop": 2, "zoom": 0.02, "peso": "leve"}, base + Vector3(0, 1.3, 0), Vector3.UP, null, b, "bencao")
				b.rosto("alegria"); rosto_ate[b] = fb + 50)

func terceira(b) -> void:
	if not pode_agir(b):
		return
	if b.nome == "cavaleiro":
		var fc := ficha(b, "bloqueio")
		var s0 := iniciar(b, "bloqueio", {"recuperacao": [0, 60], "cancelamento": 20}, -1)
		J.soco(0.01)
	elif b.nome == "arqueira":
		# FLECHA DE GELO (Casca de Gelo isolante) no aliado mais perto à frente
		var melhor = null; var md := 1e9
		for h_ in herois:
			if h_ == b:
				continue
			var d: float = h_.global_position.distance_to(b.global_position)
			if d < md and d < 12.0:
				md = d; melhor = h_
		if melhor == null:
			return
		var fc := ficha(b, "ataque1")
		var s0 := iniciar(b, "ataque1", fc, -1, melhor)
		var de: Vector3 = chao(b.position) + Vector3(0, 0.55, 0)
		var hit: Vector3 = melhor.global_position + Vector3(0, 0.5, 0)
		var voo := maxi(3, int(round((hit - de).length() / 0.36)))
		var fv: int = s0 + int(fc["contato"]) + voo
		var alvo_v = melhor
		fx.disparar("gelo", fv, {"de": de, "alvo": alvo_v, "alt": 0.5, "choques": [60], "choque_de": chao(alvo_v.position) + Vector3(0.6, 0.1, -0.4), "sem_arco": true, "selo_R": 0.9})
		contato(fv, func():
			J.golpe({"tremor": 0.22, "hitstop": 3, "zoom": 0.015, "peso": "leve"}, alvo_v.global_position + Vector3(0, 0.5, 0), (alvo_v.global_position - b.global_position).normalized(), null, null, "gelo")
			alvo_v.rosto("surpresa"); rosto_ate[alvo_v] = sf + 20)

func acertar(b, alvo, fc: Dictionary, e: Dictionary, nome: String, final: bool) -> void:
	if alvo == null or not alvo.visible or morto.has(alvo):
		J.tremer(0.05)
		return
	# o alvo fica onde está: a reação (empurrão) entra pela trilha
	assentar(alvo)
	reacao(b, alvo, fc, e, nome, final)
	var dir: Vector3 = alvo.global_position - b.global_position; dir.y = 0; dir = dir.normalized()
	var kbm := (0.25 if not final else 0.7) * (1.4 if nome == "escudo" else 1.0)
	kb[alvo].append([sf, dir * kbm, 8 if not final else 14])
	ferir(alvo, 2 if final else 1)

func ferir(c, n: float, _fonte = null) -> void:
	if not vida.has(c) or morto.has(c):
		return
	vida[c] = int(vida[c]) - n
	if int(vida[c]) <= 0:
		fx.disparar("morte", sf + 6, {"alvo": c, "altura": 1.6 if c == guarda else 1.0, "dur": 150})
		morto[c] = sf + 150
		volta[c] = sf + 330

func reviver(c) -> void:
	morto.erase(c); volta.erase(c)
	vida[c] = 6 if c == guarda else 4
	var o: Array = origem[c]
	trilha[c] = [[0, o[0], o[1]]]; agenda[c] = []; kb[c] = []
	tocar(c, sf, "idle", 1.0, true)
	c.visible = true
	c.flash(2)

# ------------------------------------------------------------------ quadro
func passo(f_real: int) -> void:
	fr = f_real
	if Input.is_physical_key_pressed(KEY_ESCAPE):
		get_tree().quit()
	for i in 4:
		if apertou(KEY_1 + i) or botoes.get("h%d" % i, false):
			ativo = i; destino = null
	if apertou(KEY_TAB):
		ativo = (ativo + 1) % 4
	if apertou(KEY_F1):
		mostrar_ajuda = not mostrar_ajuda
	if apertou(KEY_R):
		for c in carn + [guarda]:
			reviver(c)
	if Input.is_physical_key_pressed(KEY_Q):
		cam_yaw += 1.6 / 60.0
	if Input.is_physical_key_pressed(KEY_E):
		cam_yaw -= 1.6 / 60.0
	if Input.is_physical_key_pressed(KEY_EQUAL) or Input.is_physical_key_pressed(KEY_KP_ADD):
		cam_dist = clampf(cam_dist - 0.08, 3.5, 18.0)
	if Input.is_physical_key_pressed(KEY_MINUS) or Input.is_physical_key_pressed(KEY_KP_SUBTRACT):
		cam_dist = clampf(cam_dist + 0.08, 3.5, 18.0)
	ajuda.visible = mostrar_ajuda
	var vp := get_viewport().get_visible_rect().size
	barra_h.position = Vector2(20, vp.y - 96)
	barra_a.position = Vector2(vp.x - barra_a.size.x - 20, vp.y - 96)
	s += J.avancar()
	sf = int(floor(s + 0.0001))
	var b = heroi()
	if M.arg("auto", 0) == 1:
		# modo vitrine (e teste automático): cada herói faz o combo e o especial, em sequência
		var roteiro := [[20, 0, "J"], [50, 0, "J"], [80, 0, "J"], [150, 0, "K"], [230, 1, "J"], [270, 1, "K"], [360, 1, "L"], [450, 2, "J"],
			[490, 2, "J"], [540, 2, "K"], [660, 3, "J"], [700, 3, "J"], [745, 3, "J"], [820, 3, "K"]]
		for r in roteiro:
			if f_real == int(r[0]):
				ativo = int(r[1]); b = heroi()
				var nb = b
				var alvo = alvo_perto(nb, 12.0, 1.0)
				if alvo != null and String(r[2]) != "L" and not (nb.nome == "maga" and String(r[2]) == "K"):
					var pa: Vector3 = alvo.global_position
					var dd: Vector3 = (pa - nb.global_position); dd.y = 0
					var perto: float = 1.0 if nb.nome in ["cavaleiro", "clerigo"] else 4.5
					var np_: Vector3 = pa - dd.normalized() * minf(perto, dd.length())
					trilha[nb] = [[0, Vector3(np_.x, 0, np_.z), yaw_para(np_, pa)]]; agenda[nb] = []
					tocar(nb, sf, "idle", 1.0, true)
					nb.position = chao(np_); nb.rotation.y = yaw_para(np_, pa)
				match String(r[2]):
					"J": ataque(nb)
					"K": especial(nb)
					"L": terceira(nb)
	if apertou(KEY_J) or botoes.get("J", false):
		ataque(b); destino = null
	if apertou(KEY_K) or botoes.get("K", false):
		especial(b); destino = null
	if apertou(KEY_L) or botoes.get("L", false):
		terceira(b); destino = null
	botoes.clear()
	movimento(b)
	for c in volta.keys():
		if sf >= int(volta[c]):
			reviver(c)
	var t := f_real / 60.0
	M.gset("vento", Vector4(0.6, -0.3, 0.4, t))
	M.gset("resp", Vector4(0.25, -10.0, 0.0, 0.0))
	mundo.passo(t)
	for bb in bonecos:
		if bb.visible:
			pose_em(bb, s)
	if sf != sf_ant:
		for c in contatos:
			if int(c[0]) > sf_ant and int(c[0]) <= sf:
				(c[1] as Callable).call()
		contatos = contatos.filter(func(c): return int(c[0]) > sf)
		sf_ant = sf
	for bb in bonecos:
		if morto.has(bb) and sf >= int(morto[bb]):
			bb.visible = false
		if bb.visible:
			pose_em(bb, s)
			bb.passo(J.congelado())
		if rosto_ate.has(bb) and sf >= int(rosto_ate[bb]):
			bb.rosto("")
			rosto_ate.erase(bb)
	gravar("cav:espada", cav, "espada")
	gravar("cav:escudo", cav, "escudo")
	gravar("cle:maca", cle, "maca")
	for k in hist:
		var d: Dictionary = hist[k]
		if d.size() > 400:
			for q in d.keys():
				if int(q) < sf - 300:
					d.erase(q)
	podar_eventos()
	luzes_herois()
	cenario(t)
	bases_passo()
	fx.passo(sf)
	legenda(b)
	camera_demo(b)
	if pos:
		pos.passo(f_real, clampf(J.trauma - 0.35, 0.0, 0.4) * 0.012)

func movimento(b) -> void:
	var st: Dictionary = estado[b]
	var livre: bool = st["acao"] == "" or st["acao"] == "anda" or st["acao"] == "corre" or sf >= int(st["fim"])
	var d := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): d.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): d.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): d.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): d.x += 1
	var correr := Input.is_physical_key_pressed(KEY_SHIFT)
	if d.length() > 0.1:
		destino = null
	elif destino != null:
		var dv: Vector3 = (destino as Vector3) - b.position; dv.y = 0
		if dv.length() < 0.25:
			destino = null
		else:
			# converte para o espaço da câmera (o resto do movimento é o mesmo do teclado)
			var fwd0 := Vector3(sin(cam_yaw), 0, cos(cam_yaw)); var rt0 := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
			d = Vector2(dv.dot(rt0), dv.dot(fwd0)).normalized()
			correr = dv.length() > 2.5
	if not livre:
		return
	if d.length() < 0.1 or J.congelado():
		if st["acao"] == "anda" or st["acao"] == "corre":
			assentar(b)
			tocar(b, sf, "idle", 1.0, true)
			estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
		return
	d = d.normalized()
	var fwd := Vector3(sin(cam_yaw), 0, cos(cam_yaw))       # para a câmera
	var dir := (Vector3(cos(cam_yaw), 0, -sin(cam_yaw)) * d.x + fwd * d.y).normalized()
	var vel := (3.1 if correr else 1.55) / 60.0
	var anim := "corre" if correr else "anda"
	var p: Vector3 = b.position + dir * vel
	if absf(p.x) > 9.0 or absf(p.z - 1.5) > 7.5:
		return
	var yaw := lerp_angle(b.rotation.y, atan2(dir.x, dir.z), 0.25)
	trilha[b] = [[0, Vector3(p.x, 0, p.z), yaw]]
	if st["acao"] != anim:
		agenda[b] = []
		tocar(b, sf, anim, 1.0, true)
		estado[b] = {"acao": anim, "s0": sf, "fc": {}, "combo": -1, "fim": sf}

func podar_eventos() -> void:
	if sf % 120 != 0:
		return
	var manter := []
	for e in fx.eventos:
		if String(e["tipo"]) in ["cb", "goteira"] or sf - int(e["f0"]) < int(e["dur"]) + 30:
			manter.append(e)
	fx.eventos = manter

func legenda(b) -> void:
	var st: Dictionary = estado[b]
	var nome := String(b.nome).capitalize()
	var txt := "%s  (jogador %d)" % [nome, ativo + 1]
	var txt2 := ""
	if st["acao"] != "" and st["acao"] != "anda" and st["acao"] != "corre" and sf < int(st["fim"]) + 20 and not (st["fc"] as Dictionary).is_empty():
		var fc: Dictionary = st["fc"]
		var rot: Array = ROTULO[b.nome]
		var c: int = int(st["combo"])
		var r := String(st["acao"]).capitalize()
		if c >= 0:
			r = rot[c]
		elif st["acao"] in ["escudo", "tiro_carregado", "ataque3", "bencao"]:
			r = rot[3]
		txt = "%s  ·  %s" % [nome, r]
		if fc.has("antecipacao"):
			txt2 = "antecipação %d q  ·  contato q%d  ·  hit-stop %d  ·  cancelamento q%d" % [int(fc["antecipacao"][1]), int(fc["contato"]), int(fc["hitstop"]), int(fc["cancelamento"])]
	leg.text = txt; leg2.text = txt2

func camera_demo(b) -> void:
	var alvo: Vector3 = b.global_position + Vector3(0, 0.55, 0)
	var pitch := deg_to_rad(44.0)
	var back := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var olho := alvo + back * cos(pitch) * cam_dist + Vector3(0, sin(pitch) * cam_dist, 0)
	if not cam_iniciada:
		cam_olho2 = olho; cam_mira2 = alvo; cam_iniciada = true
	cam_olho2 = cam_olho2.lerp(olho, 0.1); cam_mira2 = cam_mira2.lerp(alvo, 0.12)
	var xf := Transform3D(Basis.looking_at(cam_mira2 - cam_olho2, Vector3.UP), cam_olho2)
	J.aplicar_camera(cam, xf, 32.0, cam_dist / 5.0)
	if cam.attributes is CameraAttributesPractical:
		(cam.attributes as CameraAttributesPractical).dof_blur_far_distance = cam_dist + 9.0
