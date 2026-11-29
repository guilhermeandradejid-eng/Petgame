extends "res://demo.gd"
# DEMO JOGÁVEL v3 (iPhone e PC): a Poça sob a Cascata em ondas.
#   Título: os 4 heróis em idle; toque num para jogar com ele. Os outros 3 viram companheiros de IA (co-op).
#   Jogo: joystick virtual + Ataque (combo de 3 no ritmo da classe), Habilidade (especial), Esquiva (invulnerável),
#   Passar (o Prumo voa para o companheiro, que pega e crava), Resina (Arqueira: Visgo isolante num aliado).
#   Ondas de Afogados (comum), Iscas (suporte: cura e enfurece) e o Guarda Afundado (elite), que chegam, telegrafam,
#   atacam, apanham com flash/knockback/achatamento e morrem desfeitos em tinta. Herói caído: um aliado perto levanta.
#   A interação-assinatura: o Arco Voltaico da Maga DENTRO da poça vira a Corrente e eletrocuta quem está na água,
#   inimigo ou aliado; quem está coberto de Visgo (flecha de resina) não toma dano e a resina acende.
# Teclado: WASD/setas anda, Shift corre, J ataque, K habilidade, Espaço esquiva, L passar, I resina, B bloqueio
#          (Cavaleiro), 1-4 troca de classe, Esc/P pausa, F mostra FPS.  Controle: X ataque, Y habilidade,
#          B esquiva, A passar, RB resina, LB bloqueio, Start pausa, gatilho direito corre.
# Args de teste: auto=1 (todos os heróis na IA, sem título), q=0/1 (qualidade), heroi=0..3, onda=N.
const Hud = preload("res://hud.gd")
const HP_MAX := {"cavaleiro": 10, "arqueira": 7, "maga": 7, "clerigo": 9}
const NOME_UI := {"cavaleiro": "Cavaleiro", "arqueira": "Arqueira", "maga": "Maga", "clerigo": "Clérigo"}
const PAPEL := {"cavaleiro": "Tanque · espada e escudo", "arqueira": "Distância · flechas de matéria",
	"maga": "Controle · raio e Corrente", "clerigo": "Suporte · maça e luz sagrada"}
const HAB_CD := {"cavaleiro": 150, "arqueira": 150, "maga": 300, "clerigo": 480}
const RESINA_CD := 360
# HIERARQUIA DE IMPACTO (feedback: "ataques básicos tão poderosos quanto os pesados"). Sobrepõe só o juice da ficha
# (o timing da animação não muda). [nivel 0 leve / 1 médio / 2 pesado, hit-stop (quadros), tremor (trauma),
# zoom (soco de FOV), câmera lenta (quadros), knockback (m), atordoa (quadros)]. Tabela também no LEIAME.md.
const INTENSIDADE := {
	"cavaleiro:0": [0, 2, 0.05, 0.0, 0, 0.14, 10], "cavaleiro:1": [0, 2, 0.06, 0.0, 0, 0.16, 10],
	"cavaleiro:2": [1, 5, 0.24, 0.0, 0, 0.45, 24], "cavaleiro:hab": [2, 10, 0.62, 0.05, 12, 1.1, 60],
	"arqueira:0": [0, 1, 0.0, 0.0, 0, 0.1, 8], "arqueira:1": [0, 2, 0.03, 0.0, 0, 0.12, 8],
	"arqueira:2": [1, 4, 0.18, 0.0, 0, 0.35, 20], "arqueira:hab": [2, 8, 0.55, 0.045, 12, 1.0, 50],
	"maga:0": [0, 1, 0.03, 0.0, 0, 0.08, 10], "maga:1": [0, 2, 0.04, 0.0, 0, 0.1, 10],
	"maga:2": [1, 4, 0.2, 0.0, 0, 0.3, 22], "maga:hab": [2, 10, 0.7, 0.06, 16, 0.6, 50],
	"clerigo:0": [0, 3, 0.08, 0.0, 0, 0.18, 12], "clerigo:1": [0, 3, 0.09, 0.0, 0, 0.2, 12],
	"clerigo:2": [1, 6, 0.3, 0.0, 0, 0.5, 26], "clerigo:hab": [2, 8, 0.55, 0.045, 12, 0.8, 30],
}
const PESO_TXT := ["leve", "medio", "pesado"]
const ESQ_CD := 36
const SOM_GOLPE := {
	"cavaleiro": {"swing": ["gancheiro_swing", "gancheiro_swing", "escorador_swing_pesado"], "hit": ["gancheiro_impacto_final", "gancheiro_impacto_final", "escorador_impacto_final"]},
	"clerigo": {"swing": ["coveira_swing", "coveira_swing", "coveira_swing"], "hit": ["coveira_impacto_leve", "coveira_impacto_leve", "coveira_impacto_final"]},
}
const SPAWN := [Vector3(-8.2, 0, -3.6), Vector3(-8.4, 0, 3.2), Vector3(8.3, 0, -2.6), Vector3(8.4, 0, 4.6), Vector3(-3.2, 0, -5.4),
	Vector3(3.6, 0, -5.4), Vector3(0.2, 0, -5.6), Vector3(-6.2, 0, 7.6), Vector3(6.0, 0, 7.8)]
const P_TITULO := Vector3(0.6, 0, 5.2)
const INICIO := [Vector3(1.0, 0, 3.6), Vector3(-1.4, 0, 4.6), Vector3(0.2, 0, 5.4), Vector3(2.2, 0, 4.8)]

var hud
var fase := "titulo"
var t_real := 0.0
var t_fase := 0.0
var pausado := false
var qualidade := 1
var mostrar_fps := false
var auto := false
var ds := 1.0                      # quadros da história neste quadro real
var vida_h := {}
var caido := {}
var rev := {}
var invul := {}
var esquiva := {}
var protegido := {}
var cd_hab := {}
var cd_res := {}
var cd_esq := {}
var ia_prox := {}
var bloqueia := {}
var inimigos: Array = []
var tipo := {}
var ia := {}
var em_jogo := {}
var onda := 0
var abates := 0
var fila: Array = []
var prox_spawn := 0
var prox_onda := -1
var portador = null
var prumo_ev = null
var prumo_para = null
var prumo_pega := -1
var derrota_ate := -1
var passo_som := {}
var cam_olho_j := Vector3.ZERO
var cam_mira_j := Vector3.ZERO
var cam_ok_j := false
var ui_layer: CanvasLayer
var titulo_ui: Control
var titulo_baixo: HFlowContainer
var titulo_dica: Label
var pausa_ui: Control
var amb: Node3D
var teclas_j := {}
var joy_ant := {}

func ui_nova() -> void:
	pass

# ------------------------------------------------------------------ montagem
func montar(main) -> void:
	auto = main.arg("auto", 0) == 1
	qualidade = main.arg("q", 0 if (OS.has_feature("web_ios") or OS.has_feature("web_android")) else 1)
	super.montar(main)
	ui_layer = CanvasLayer.new(); ui_layer.layer = 10; add_child(ui_layer)
	hud = Hud.new()
	ui_layer.add_child(hud)
	hud.cam = cam
	hud.visible = false
	montar_titulo()
	montar_pausa()
	get_tree().root.size_changed.connect(ajustar_tela)
	ajustar_tela()
	aplicar_qualidade()
	# som da caverna: camas, gotas e emissores (cortinas de goteira, lanternas, fungos)
	amb = load("res://audio/godot/ambiente.gd").new()
	amb.profundidade = 0.45
	amb.amplitude_espaco = 0.7
	add_child(amb)
	for c in Mundo.CORTINAS:
		var n := Node3D.new(); n.position = c[0]; add_child(n); n.add_to_group("som_cascata")
	for p in mundo.postes:
		var n2 := Node3D.new(); n2.position = p; add_child(n2); n2.add_to_group("som_lanterna")
	for p in [Vector3(-4.5, 0.4, -2.0), Vector3(5.0, 0.4, -1.0), Vector3(-6.0, 0.4, 5.0)]:
		var n3 := Node3D.new(); n3.position = p; add_child(n3); n3.add_to_group("som_fungo")
	Som.tocar_musica("exploracao", 1.5)
	if auto:
		var hi: int = main.arg("heroi", 0)
		comecar(hi)
		t_fase = 999.0

func ajustar_tela() -> void:
	var s := get_tree().root.size
	get_tree().root.content_scale_size = Vector2i(1280, 720) if s.x >= s.y else Vector2i(720, 1280)
	# retrato (iPhone em pé): os 4 botões de classe em 2 linhas, acima da barra do sistema
	if titulo_baixo:
		var ret := s.y > s.x
		titulo_baixo.offset_top = -290 if ret else -150
		titulo_baixo.offset_bottom = -40 if ret else -20
		titulo_dica.offset_top = -334 if ret else -190
		titulo_dica.offset_bottom = -300 if ret else -156

func aplicar_qualidade() -> void:
	# baixa: 3D em 60% da resolução, sem pós de tela, menos esporos e inimigos; média: 85%, pós e tudo
	get_viewport().scaling_3d_scale = 0.6 if qualidade == 0 else 0.85
	if pos:
		pos.visible = qualidade == 1
	n_esporos = 14 if qualidade == 0 else 40

func elenco() -> void:
	var nomes := ["cavaleiro", "arqueira", "maga", "clerigo"]
	for i in 4:
		var p: Vector3 = P_TITULO + Vector3(-1.65 + i * 1.1, 0, 0.18 * absf(i - 1.5))
		var b = novo(nomes[i], p, 0.0, CORES[nomes[i]])
		herois.append(b)
	cav = herois[0]; arq = herois[1]; mag = herois[2]; cle = herois[3]
	for b in herois:
		base_jogador(b, CORES[b.nome], SINAL[b.nome])
		estado[b] = {"acao": "", "s0": 0, "fc": {}, "combo": -1, "fim": 0}
		vida_h[b] = float(HP_MAX[b.nome])
	var defs := [["carnical", "comum", 6], ["isca", "isca", 2], ["guarda", "elite", 1]]
	var k := 0
	for d in defs:
		for j in int(d[2]):
			var p := Vector3(-30.0 - k * 2.0, 0, -30.0)
			var c = novo(d[0], p, 0.0)
			c.visible = false
			inimigos.append(c)
			tipo[c] = d[1]
			estado[c] = {"acao": "", "s0": 0, "fc": {}, "combo": -1, "fim": 0}
			k += 1
	carn = inimigos.duplicate()
	guarda = inimigos[-1]
	isca = inimigos[6]
	prumo = BonecoV.new()
	add_child(prumo)
	prumo.setup("prumo")
	prumo.scale = Vector3.ONE * 0.6
	portador = herois[0]

func agendar() -> void:
	var i := 0
	for b in bonecos:
		tocar(b, -i * 13, "idle", 1.0, true)
		i += 1
	fx.disparar("cb", 0, {"fn": Callable(self, "cb_cena"), "dur": 100000000})
	for c in Mundo.CORTINAS:
		var p: Vector3 = c[0]
		fx.disparar("goteira", -40 + int(p.x * 3.0), {"p": chao(p), "larg": float(c[1]) * 0.8, "topo": 9.0, "dur": 100000000})

# ------------------------------------------------------------------ interface: título e pausa
func estilo_botao(b: Button, cor: Color, tam := 24) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", tam)
	b.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	b.add_theme_color_override("font_hover_color", Color(1, 0.96, 0.88))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.04, 0.045, 0.06, 0.78); sb.set_corner_radius_all(10)
	sb.border_color = Color(cor, 0.85); sb.set_border_width_all(2); sb.content_margin_left = 14; sb.content_margin_right = 14
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	b.add_theme_stylebox_override("normal", sb)
	var sb2: StyleBoxFlat = sb.duplicate(); sb2.bg_color = Color(cor.r * 0.4, cor.g * 0.4, cor.b * 0.4, 0.9)
	b.add_theme_stylebox_override("pressed", sb2)
	b.add_theme_stylebox_override("hover", sb2)

func rotulo(txt: String, tam: int, cor := Color(0.96, 0.92, 0.84)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func montar_titulo() -> void:
	titulo_ui = Control.new(); titulo_ui.set_anchors_preset(Control.PRESET_FULL_RECT); titulo_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(titulo_ui)
	var topo := VBoxContainer.new(); topo.set_anchors_preset(Control.PRESET_TOP_WIDE); topo.offset_top = 26
	topo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titulo_ui.add_child(topo)
	topo.add_child(rotulo("PLUMBDEEP", 64, Color(0.98, 0.86, 0.6)))
	topo.add_child(rotulo("A Guilda do Prumo · demo de combate", 24, Color(0.85, 0.87, 0.92)))
	var baixo := HFlowContainer.new()
	baixo.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	baixo.offset_top = -150; baixo.offset_bottom = -20; baixo.offset_left = 20; baixo.offset_right = -20
	baixo.alignment = FlowContainer.ALIGNMENT_CENTER
	baixo.add_theme_constant_override("h_separation", 12)
	baixo.add_theme_constant_override("v_separation", 10)
	titulo_ui.add_child(baixo)
	titulo_baixo = baixo
	var nomes := ["cavaleiro", "arqueira", "maga", "clerigo"]
	for i in 4:
		var b := Button.new()
		b.text = "%s\n%s" % [NOME_UI[nomes[i]], PAPEL[nomes[i]]]
		b.custom_minimum_size = Vector2(240, 92)
		estilo_botao(b, CORES[nomes[i]], 18)
		b.pressed.connect(func(): escolher(i))
		baixo.add_child(b)
	var dica := rotulo("Escolha um herói (toque ou 1-4). Os outros três lutam com você.", 20, Color(0.8, 0.82, 0.86))
	dica.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); dica.offset_top = -190; dica.offset_bottom = -156
	titulo_ui.add_child(dica)
	titulo_dica = dica

func montar_pausa() -> void:
	pausa_ui = Control.new(); pausa_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(pausa_ui)
	var fundo := ColorRect.new(); fundo.color = Color(0.01, 0.015, 0.025, 0.72); fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	pausa_ui.add_child(fundo)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); pausa_ui.add_child(cc)
	var pn := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.055, 0.075, 0.96); sb.set_corner_radius_all(14)
	sb.border_color = Color(0.86, 0.66, 0.36, 0.8); sb.set_border_width_all(2); sb.set_content_margin_all(22)
	pn.add_theme_stylebox_override("panel", sb)
	cc.add_child(pn)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); pn.add_child(v)
	v.add_child(rotulo("Pausa", 40, Color(0.98, 0.86, 0.6)))
	v.add_child(rotulo("Trocar classe", 20, Color(0.8, 0.82, 0.86)))
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	var nomes := ["cavaleiro", "arqueira", "maga", "clerigo"]
	for i in 4:
		var b := Button.new(); b.text = NOME_UI[nomes[i]]; b.custom_minimum_size = Vector2(200, 60)
		estilo_botao(b, CORES[nomes[i]])
		b.pressed.connect(func(): trocar_classe(i); pausar(false))
		g.add_child(b)
	var hv := HBoxContainer.new(); hv.add_theme_constant_override("separation", 10); v.add_child(hv)
	var lv := rotulo("Volume", 22); hv.add_child(lv)
	var sl := HSlider.new(); sl.min_value = 0.0; sl.max_value = 1.0; sl.step = 0.05; sl.value = 0.8
	sl.custom_minimum_size = Vector2(260, 48); sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(x): AudioServer.set_bus_volume_db(0, linear_to_db(maxf(x, 0.001))); AudioServer.set_bus_mute(0, x <= 0.01))
	AudioServer.set_bus_volume_db(0, linear_to_db(0.8))
	hv.add_child(sl)
	var hq := HBoxContainer.new(); hq.add_theme_constant_override("separation", 10); v.add_child(hq)
	var bq := Button.new(); bq.custom_minimum_size = Vector2(200, 56); estilo_botao(bq, Color(0.7, 0.8, 0.95), 22)
	var txt_q := func(): bq.text = "Qualidade: " + ("baixa" if qualidade == 0 else "média")
	txt_q.call()
	bq.pressed.connect(func(): qualidade = 1 - qualidade; aplicar_qualidade(); txt_q.call())
	hq.add_child(bq)
	var bf := Button.new(); bf.custom_minimum_size = Vector2(200, 56); estilo_botao(bf, Color(0.7, 0.95, 0.7), 22)
	bf.text = "FPS: não"
	bf.pressed.connect(func(): mostrar_fps = not mostrar_fps; bf.text = "FPS: " + ("sim" if mostrar_fps else "não"))
	hq.add_child(bf)
	var hr := HBoxContainer.new(); hr.add_theme_constant_override("separation", 10); v.add_child(hr)
	var br := Button.new(); br.text = "Recomeçar ondas"; br.custom_minimum_size = Vector2(200, 56); estilo_botao(br, Color(0.95, 0.6, 0.5), 22)
	br.pressed.connect(func(): recomecar(1); pausar(false))
	hr.add_child(br)
	var bc := Button.new(); bc.text = "Continuar"; bc.custom_minimum_size = Vector2(200, 56); estilo_botao(bc, Color(0.98, 0.86, 0.6), 22)
	bc.pressed.connect(func(): pausar(false))
	hr.add_child(bc)
	v.add_child(rotulo("Teclado: WASD anda · Shift corre · J ataque · K habilidade · Espaço esquiva\nL passa o Prumo · I resina (Arqueira) · B bloqueio (Cavaleiro) · 1-4 classe · Esc pausa", 16, Color(0.7, 0.72, 0.78)))
	pausa_ui.visible = false

func pausar(sim: bool) -> void:
	if fase != "jogo":
		return
	pausado = sim
	pausa_ui.visible = sim
	hud.soltar_tudo()
	hud.controles_visiveis = not sim
	Som.abafar(sim, 600.0)
	Som.tocar("ui_confirmar" if sim else "ui_cancelar")

func escolher(i: int) -> void:
	if fase != "titulo":
		return
	Som.tocar("ui_confirmar")
	ativo = i
	var b = herois[i]
	b.rosto("alegria"); rosto_ate[b] = sf + 60
	b.impacto(1.0, 0.3)
	J.soco(0.04)
	fx.disparar("bencao", sf + 2, {"p": b.global_position + Vector3(0, 1.2, 0), "base": b.global_position, "aliados": [b], "R": 0.9, "dur": 70})
	fase = "escolha"; t_fase = 0.0

func comecar(i: int) -> void:
	ativo = i
	fase = "jogo"; t_fase = 0.0
	titulo_ui.visible = false
	hud.visible = true
	for k in 4:
		var b = herois[k]
		var p: Vector3 = INICIO[(k - ativo + 4) % 4]
		trilha[b] = [[0, p, PI]]; agenda[b] = []; kb[b] = []
		tocar(b, sf, "idle", 1.0, true)
		b.position = chao(p)
		estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	portador = herois[ativo]
	prox_onda = sf + 100
	Som.tocar_musica("tensao", 3.0)

func trocar_classe(i: int) -> void:
	if i == ativo:
		return
	ativo = i
	destino = null
	Som.tocar("ui_navegar")
	var b = herois[i]
	b.rosto("alegria"); rosto_ate[b] = sf + 30
	b.impacto(0.8, 0.25)
	hud.aviso(NOME_UI[b.nome], PAPEL[b.nome], 1.4)

func recomecar(n: int) -> void:
	for c in inimigos:
		recolher(c)
	fila.clear()
	for b in herois:
		levantar(b, 1.0, false)
	abates = 0 if n == 1 else abates
	onda = n - 1
	prox_onda = sf + 90

# ------------------------------------------------------------------ utilidades de corpo
func kb_soma(b) -> Vector3:
	var o := Vector3.ZERO
	for e in kb[b]:
		var k := (s - float(e[0])) / float(e[2])
		if k > 0.0:
			o += (e[1] as Vector3) * eo(k)
	return o

func podar_kb(b) -> void:
	var resto := []
	for e in kb[b]:
		if s - float(e[0]) > float(e[2]) + 1.0:
			for pt_ in trilha[b]:
				pt_[1] = (pt_[1] as Vector3) + (e[1] as Vector3)
		else:
			resto.append(e)
	kb[b] = resto

func assentar(b, yaw = null) -> void:
	var p: Vector3 = b.position - kb_soma(b)
	trilha[b] = [[0, Vector3(p.x, 0, p.z), b.rotation.y if yaw == null else float(yaw)]]
	agenda[b] = []

func limitar(p: Vector3) -> Vector3:
	p.x = clampf(p.x, -8.8, 8.8)
	p.z = clampf(p.z, -5.9, 8.6)
	return p

func andar(b, dir: Vector3, vel: float, anim: String, giro := 0.25) -> void:
	# anda pela trilha (a mesma da demo): base sem o knockback em curso, avança, gira suave e troca o ciclo
	var st: Dictionary = estado[b]
	var base: Vector3 = b.position - kb_soma(b)
	var p := limitar(base + dir * vel / 60.0 * ds)
	var yaw := lerp_angle(b.rotation.y, atan2(dir.x, dir.z), clampf(giro * ds, 0.0, 1.0))
	trilha[b] = [[0, Vector3(p.x, 0, p.z), yaw]]
	if st["acao"] != anim:
		agenda[b] = []
		tocar(b, sf, anim, 1.0, true)
		estado[b] = {"acao": anim, "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	# passos: som no ritmo do ciclo (pedra ou água)
	var periodo := 15.0 if anim == "corre" else 21.0
	passo_som[b] = float(passo_som.get(b, 0.0)) + ds
	if float(passo_som[b]) >= periodo:
		passo_som[b] = 0.0
		if b in herois or tipo.get(b, "") == "elite":
			var ag := na_agua(b.position)
			if b in herois and b != heroi() and randf() < 0.5:
				return
			Som.tocar("passo_agua" if ag else "passo_pedra", b.global_position, 0.8 if tipo.get(b, "") != "elite" else 1.3, {"volume_db": -4.0 if b != heroi() else 0.0})
			if ag and anim == "corre":
				respingo(b.global_position, 4, 0.35)

func parar(b) -> void:
	var st: Dictionary = estado[b]
	if st["acao"] == "anda" or st["acao"] == "corre":
		assentar(b)
		tocar(b, sf, "idle", 1.0, true)
		estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}

func virar_para(b, p: Vector3) -> void:
	var y := yaw_para(b.global_position, p)
	b.rotation.y = y
	if trilha[b].size() == 1:
		trilha[b][0][2] = y

func vivos() -> Array:
	return inimigos.filter(func(c): return em_jogo.has(c) and not morto.has(c))

func de_pe() -> Array:
	return herois.filter(func(h): return not caido.has(h))

func ocupado(b) -> bool:
	return not pode_agir(b)

func alvo_perto(b, alcance: float, cone := 0.35):
	var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
	var melhor = null; var md := 1e9
	for c in vivos():
		if ia[c]["st"] == "surge" and s - float(ia[c]["t0"]) < 20.0:
			continue
		var d: Vector3 = c.global_position - b.global_position; d.y = 0
		var L := d.length()
		if L > alcance or L < 0.05:
			continue
		if d.normalized().dot(fw) < cone - 1.0:
			continue
		var custo := L * (1.6 - d.normalized().dot(fw))
		if custo < md:
			md = custo; melhor = c
	return melhor

func mais_perto(p: Vector3, lista: Array, maxd := 1e9):
	var melhor = null; var md := maxd
	for c in lista:
		var d: float = Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length()
		if d < md:
			md = d; melhor = c
	return melhor

func dist2(a, b) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()

func pronto(cd: Dictionary, b) -> bool:
	return sf >= int(cd.get(b, 0))

# ------------------------------------------------------------------ ações dos heróis
func nivel(fc: Dictionary, chave: String) -> Dictionary:
	# cópia da ficha com o juice do nível de impacto (hit-stop, tremor, zoom, câmera lenta, knockback, atordoamento)
	var t: Array = INTENSIDADE[chave]
	var o := fc.duplicate()
	o["nivel"] = int(t[0]); o["peso"] = PESO_TXT[int(t[0])]
	o["hitstop"] = int(t[1]); o["tremor"] = float(t[2]); o["zoom"] = float(t[3]); o["camera_lenta"] = int(t[4])
	o["kb_m"] = float(t[5]); o["atordoa"] = int(t[6])
	return o

func pode_agir(b) -> bool:
	if caido.has(b):
		return false
	return super.pode_agir(b)

func ataque(b) -> void:
	if not pode_agir(b):
		return
	if b == heroi():
		print("JOGADOR ataque ", b.nome)
	var st: Dictionary = estado[b]
	var i := 0
	if st["acao"] != "" and int(st["combo"]) >= 0 and sf < int(st["fim"]) + 12:
		i = (int(st["combo"]) + 1) % 3
	var anim: String = COMBO[b.nome][i]
	var fc := nivel(ficha(b, anim), "%s:%d" % [b.nome, i])
	var nv: int = fc["nivel"]
	match b.nome:
		"cavaleiro":
			var alvo = alvo_perto(b, 2.4)
			var s0 := iniciar(b, anim, fc, i, alvo)
			var fcon: int = s0 + int(fc["contato"])
			var gi := i + 1
			var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
			var e: Dictionary = fx.disparar("espada", fcon, {"heroi": chao(b.position), "dir": fw, "golpe": gi, "alvo": alvo, "nivel": nv,
				"r0": 0.14, "r1": float(fc.get("ponta", 0.62)) + 0.02, "dur": 60 if gi < 3 else 100})
			e["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cav:espada", float(fcon) + kf)
			Som.tocar_antes_do_contato(SOM_GOLPE["cavaleiro"]["swing"][i], b.global_position, float(fcon - sf) / 60.0, 1.0 if gi < 3 else 1.2)
			contato(fcon - int(fc["antecipacao"][1]), func(): b.rosto("esforco"); rosto_ate[b] = fcon)
			contato(fcon, func(): golpe_melee(b, fc, e, "espada%d" % gi, nv >= 1, SOM_GOLPE["cavaleiro"]["hit"][i], 2.4))
		"clerigo":
			var alvo = alvo_perto(b, 2.3)
			var s0 := iniciar(b, anim, fc, i, alvo)
			var fcon: int = s0 + int(fc["contato"])
			var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
			var em: Dictionary = fx.disparar("maca", fcon, {"heroi": chao(b.position), "dir": fw, "alvo": alvo, "pre": int(fc["antecipacao"][1]), "nivel": nv,
				"dur": 90 if anim != "ataque3" else 130, "r0": 0.36, "r1": 0.6})
			em["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cle:maca", float(fcon) + kf)
			Som.tocar_antes_do_contato("coveira_swing", b.global_position, float(fcon - sf) / 60.0, 1.0 if i < 2 else 1.3)
			contato(fcon - int(fc["antecipacao"][1]), func(): b.rosto("esforco"); rosto_ate[b] = fcon)
			contato(fcon, func(): golpe_melee(b, fc, em, "maca", nv >= 1, SOM_GOLPE["clerigo"]["hit"][i], 2.3))
		"arqueira":
			tiro(b, anim, fc, i, 0.0, ["agua", "comum", "agua"][i])
		"maga":
			var alvo = alvo_perto(b, 9.0, 0.6)
			var s0 := iniciar(b, anim, fc, i, alvo)
			var fcon: int = s0 + int(fc["contato"])
			Som.tocar("cristaleira_carga", b.global_position, 0.6, {"volume_db": -6.0})
			if alvo != null:
				var outro = null
				for c in vivos():
					if c != alvo and c.global_position.distance_to(alvo.global_position) < 3.5:
						outro = c; break
				var e3: Dictionary = fx.disparar("estalo", fcon, {"ponta_fn": func(_f) -> Vector3: return b.osso_global("cristal").origin, "alvo": alvo, "nivel": nv,
					"cadeia": [outro] if outro != null else [], "pre": int(fc["antecipacao"][1]), "dur": 70})
				contato(fcon, func():
					acertar(b, alvo, fc, e3, "estalo", nv >= 1)
					Som.tocar("cristaleira_impacto_leve", alvo.global_position, 0.7 + 0.3 * nv, {"alvo": "carne"})
					if outro != null and em_jogo.has(outro) and not morto.has(outro):
						outro.flash(2); outro.impacto(0.6, 0.2); ferir(outro, 1))

func golpe_melee(b, fc: Dictionary, e: Dictionary, nome: String, final: bool, som: String, alcance: float) -> void:
	if b == heroi():
		print("JOGADOR golpe %s nivel=%d hitstop=%d" % [nome, int(fc.get("nivel", -1)), int(fc.get("hitstop", 0))])
	# o alvo principal leva a reação inteira; no golpe final, quem estiver no arco da frente leva junto
	var alvo = e.get("alvo")
	if alvo == null or not em_jogo.has(alvo) or morto.has(alvo) or dist2(alvo, b) > alcance + 0.4:
		alvo = alvo_perto(b, alcance * 0.75, 0.5)
		e["alvo"] = alvo
	if alvo == null:
		Som.tocar(som, b.global_position + Vector3(0, 0.5, 0), 0.4, {"alvo": "nada", "volume_db": -10.0})
		return
	acertar(b, alvo, fc, e, nome, final)
	Som.tocar(som, alvo.global_position + Vector3(0, 0.5, 0), 0.65 + 0.35 * float(fc.get("nivel", 2)), {"alvo": "carne", "volume_db": -4.0 if int(fc.get("nivel", 2)) == 0 else 0.0})
	if final:
		var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
		for c in vivos():
			if c == alvo:
				continue
			var d: Vector3 = c.global_position - b.global_position; d.y = 0
			if d.length() < 1.9 and d.normalized().dot(fw) > 0.0:
				c.reagir(d.normalized(), 0.6)
				empurrar(c, d, 0.3, 10, 1, 18)

func acertar(b, alvo, fc: Dictionary, e: Dictionary, nome: String, final: bool) -> void:
	if alvo == null or not em_jogo.has(alvo) or morto.has(alvo):
		J.tremer(0.05)
		return
	assentar(alvo)
	reacao(b, alvo, fc, e, nome, final)
	var dir: Vector3 = alvo.global_position - b.global_position; dir.y = 0; dir = dir.normalized()
	var elite: bool = tipo.get(alvo, "") == "elite"
	var nv := int(fc.get("nivel", 2 if final else 0))
	# knockback, dano e atordoamento proporcionais ao nível do golpe (leve curto, médio, pesado longo)
	var kbm := float(fc.get("kb_m", 0.7 if final else 0.25)) * (0.4 if elite else 1.0)
	kb[alvo].append([sf, dir * kbm, [6, 10, 16][nv]])
	var dano: int = [1, 2, 3][nv]
	ferir(alvo, dano)
	var st_: int = int(fc.get("atordoa", 30 if final else 18))
	atordoar(alvo, st_ if not elite else (st_ if nv >= 2 else int(st_ * 0.3)))
	if b == heroi() and nv >= 2:
		hud.numero(alvo.global_position + Vector3(0, 1.1, 0), "!", Color(1.0, 0.85, 0.5), 26)

func tiro(b, anim: String, fc: Dictionary, combo: int, carga: float, tipo_f: String) -> void:
	fc = nivel(fc, "arqueira:%s" % ("hab" if carga > 0.5 else str(combo)))
	var nv: int = fc["nivel"]
	var alvo = alvo_perto(b, 11.0, 0.7)
	var s0 := iniciar(b, anim, fc, combo, alvo)
	var fs: int = s0 + int(fc["contato"])
	var de: Vector3 = chao(b.position) + Vector3(0, 0.55, 0)
	var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
	var para: Vector3 = alvo.global_position + Vector3(0, 0.45, 0) if alvo != null else de + fw * 8.0
	var vq: int = maxi(3, int(round((para - de).length() / 0.36 * (0.6 if carga > 0.5 else 1.0))))
	var fh: int = fs + vq
	var par := {"de": de, "alt": 0.45, "carga": carga, "tipo": tipo_f, "sem_arco": true, "dur": 70, "pre": int(fc["contato"]) + vq, "nivel": nv}
	if alvo != null:
		par["alvo"] = alvo
	else:
		par["para"] = Vector3(para.x, h(para.x, para.z) + 0.1, para.z)
	var e2: Dictionary = fx.disparar("flecha", fh, par)
	contato(fs - 4, func(): b.rosto("esforco"); rosto_ate[b] = fs + 2)
	contato(fs, func():
		# soltura: só o carregado treme e dá soco de zoom; o tiro rápido é seco
		if carga > 0.5:
			J.tremer(0.25, Vector3(1, 0, 0)); J.soco(0.04)
		Som.tocar("gancho_lancar", b.global_position, 0.7 + 0.6 * carga, {"pitch": 1.15 - 0.2 * carga, "volume_db": -3.0 if carga < 0.5 else 0.0}))
	contato(fh, func():
		if alvo != null and em_jogo.has(alvo) and not morto.has(alvo):
			acertar(b, alvo, fc, e2, "flecha", nv >= 1)
			Som.tocar(["acerto_carne_leve", "acerto_carne_medio", "acerto_carne_pesado"][nv], alvo.global_position, 1.0))

func especial(b) -> void:
	if not pode_agir(b) or not pronto(cd_hab, b):
		return
	if b == heroi():
		print("JOGADOR habilidade ", b.nome)
	cd_hab[b] = sf + int(HAB_CD[b.nome])
	match b.nome:
		"cavaleiro":
			var fc := nivel(ficha(b, "escudo"), "cavaleiro:hab")
			var alvo = alvo_perto(b, 2.6)
			var s0 := iniciar(b, "escudo", fc, -1, alvo)
			var fesc: int = s0 + int(fc["contato"])
			var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
			var ee: Dictionary = fx.disparar("escudo", fesc, {"heroi": chao(b.position), "dir": fw, "alvo": alvo, "pre": int(fc["antecipacao"][1]) + 1, "dur": 90})
			ee["c_fn"] = func(kf: float) -> Vector3: return osso_hist("cav:escudo", float(fesc) + kf).origin
			Som.tocar_antes_do_contato("escorador_swing_leve", b.global_position, float(fesc - sf) / 60.0, 1.0)
			contato(s0 + 2, func(): b.rosto("brava"); rosto_ate[b] = fesc)
			contato(fesc, func():
				var a2 = ee.get("alvo")
				if a2 == null or not em_jogo.has(a2) or morto.has(a2):
					a2 = alvo_perto(b, 2.0, 0.5); ee["alvo"] = a2
				Som.tocar("escorador_impacto_final", b.global_position + fw * 0.6 + Vector3(0, 0.5, 0), 1.1, {"alvo": "carne"})
				if a2 == null:
					J.golpe({"tremor": 0.3, "hitstop": 2, "zoom": 0.02, "peso": "medio"}, b.global_position + fw * 0.6, fw, null, b, "escudo")
					return
				acertar(b, a2, fc, ee, "escudo", true)
				atordoar(a2, 60)
				for c in vivos():
					if c != a2 and dist2(c, b) < 1.8 and (c.global_position - b.global_position).normalized().dot(fw) > 0.1:
						var d: Vector3 = (c.global_position - b.global_position); d.y = 0; d = d.normalized()
						empurrar(c, d, 0.9, 12, 1, 40))
		"arqueira":
			tiro(b, "tiro_carregado", ficha(b, "tiro_carregado"), -1, 1.0, "comum")
		"maga":
			arco_voltaico(b)
		"clerigo":
			var fc := ficha(b, "bencao")
			var s0 := iniciar(b, "bencao", fc, -1)
			var fb: int = s0 + int(fc["contato"])
			var base := chao(b.position)
			var al := []
			for h_ in herois:
				if h_.global_position.distance_to(b.global_position) < 2.8:
					al.append(h_)
			fx.disparar("bencao", fb, {"p": base + Vector3(0, 1.3, 0), "base": base, "aliados": al, "R": 2.1, "dur": 120})
			contato(fb, func():
				# a Bênção é o especial do Clérigo: impacto grande (hit-stop, tremor, zoom, câmera lenta curta, círculo consagrado)
				J.golpe(nivel(fc, "clerigo:hab"), base + Vector3(0, 0.3, 0), Vector3.DOWN, null, b, "bencao")
				poeira_em(base, 10, 0.9)
				Som.tocar("floracao", base + Vector3(0, 1.0, 0), 1.0)
				b.rosto("alegria"); rosto_ate[b] = fb + 50
				for h_ in al:
					if caido.has(h_):
						levantar(h_, 0.4, true)
					else:
						curar(h_, 3.0)
				for c in vivos():
					var d: Vector3 = c.global_position - b.global_position; d.y = 0
					if d.length() < 2.0:
						empurrar(c, d, 0.8, 14, 1, 30))

func arco_voltaico(b) -> void:
	var fc := nivel(ficha(b, "ataque3"), "maga:hab")
	var s0 := iniciar(b, "ataque3", fc, -1, alvo_perto(b, 6.0, 0.9))
	var fcor: int = s0 + int(fc["contato"])
	var o := chao(b.position)
	var agua := na_agua(b.position)
	var alcance := 4.4 if agua else 2.6
	if agua:
		o.y = POCA_Y + 0.03
	var am := []
	for c in vivos():
		if c.global_position.distance_to(b.global_position) < alcance:
			am.append(c)
	var ec: Dictionary = fx.disparar("corrente", fcor, {"o": o, "ponta": o + Vector3(0, 1.0, 0), "alvos": am, "agua": mundo.agua_mat if agua else null,
		"alcance": 4.2 if agua else 2.4, "dur": 100, "pre": 24, "circ_R": 1.6 if agua else 1.1})
	ec["ponta_fn_b"] = b
	Som.tocar_antes_do_contato("cristaleira_carga", b.global_position, float(fcor - sf) / 60.0, 1.2)
	contato(s0 + 4, func(): b.rosto("esforco"); rosto_ate[b] = fcor)
	contato(fcor, func():
		J.golpe(fc, o, Vector3.DOWN, null, b, "corrente")
		Som.tocar("cristaleira_impacto_final", o + Vector3(0, 0.6, 0), 1.2, {"alvo": "carne"})
		b.rosto("grito"); rosto_ate[b] = fcor + 26
		respingo(o, 24 if agua else 8, 1.0)
		if agua:
			Som.tocar("corrente_reacao", o, 1.2)
			if b == heroi():
				hud.aviso("A Corrente!", "o raio correu pela poça", 1.3)
		for c in am:
			if not em_jogo.has(c) or morto.has(c):
				continue
			c.flash(2); c.impacto(1.0, 0.3)
			assentar(c)
			tocar(c, sf, "dano", 0.5)
			tremelica[c] = [sf, sf + 36]
			ferir(c, 2)
			atordoar(c, 50)
		# a Corrente também corre por quem está na água: o Visgo isola (a resina acende), sem ele o aliado sofre
		if agua:
			for h_ in herois:
				if caido.has(h_) or not na_agua(h_.position) or h_.global_position.distance_to(o) > 4.6:
					continue
				var vg = protegido.get(h_)
				if esta_protegido(h_):
					vg["choque_k"] = sf - int(vg["f0"])
					vg["choque_de"] = o + Vector3(0, 0.1, 0)
					hud.numero(h_.global_position + Vector3(0, 1.2, 0), "Isolado!", Color(1.0, 0.72, 0.3), 26)
					Som.tocar("ambar_visgo", h_.global_position, 0.8)
				else:
					tremelica[h_] = [sf, sf + 30]
					dano_heroi(h_, 1.0, (h_.global_position - o).normalized(), "corrente")
					hud.numero(h_.global_position + Vector3(0, 1.5, 0), "sem Visgo!", Color(0.6, 0.85, 1.0), 22))

func esta_protegido(h_) -> bool:
	var e = protegido.get(h_)
	if e == null:
		return false
	var k: int = sf - int(e["f0"])
	var ck: int = int(e["choque_k"])
	return k >= -2 and k < int(maxf(56.0, float(ck) + 22.0)) + 6

func resina(b, alvo_h = null) -> void:
	# a flecha de RESINA (Visgo isolante) num aliado: o mais perto na água, senão o mais perto
	if b.nome != "arqueira" or not pode_agir(b) or not pronto(cd_res, b):
		return
	var melhor = alvo_h
	if melhor == null:
		var md := 1e9
		for h_ in herois:
			if h_ == b or caido.has(h_):
				continue
			var d: float = dist2(h_, b) - (6.0 if na_agua(h_.position) else 0.0) - (3.0 if not esta_protegido(h_) else 0.0)
			if d < md and dist2(h_, b) < 12.0:
				md = d; melhor = h_
	if melhor == null:
		return
	cd_res[b] = sf + RESINA_CD
	var fc := ficha(b, "ataque1")
	var s0 := iniciar(b, "ataque1", fc, -1, melhor)
	var de: Vector3 = chao(b.position) + Vector3(0, 0.55, 0)
	var hit: Vector3 = melhor.global_position + Vector3(0, 0.5, 0)
	var voo := maxi(3, int(round((hit - de).length() / 0.36)))
	var fv: int = s0 + int(fc["contato"]) + voo
	var alvo_v = melhor
	var e: Dictionary = fx.disparar("visgo", fv, {"de": de, "alvo": alvo_v, "alt": 0.5, "choque_k": 330, "choque_de": chao(alvo_v.position) + Vector3(0.6, 0.1, -0.4), "sem_arco": true, "selo_R": 0.9, "dur": 420})
	protegido[alvo_v] = e
	contato(s0 + int(fc["contato"]), func(): Som.tocar("gancho_lancar", b.global_position, 0.8, {"pitch": 0.9}))
	contato(fv, func():
		J.golpe({"tremor": 0.22, "hitstop": 3, "zoom": 0.015, "peso": "leve"}, alvo_v.global_position + Vector3(0, 0.5, 0), (alvo_v.global_position - b.global_position).normalized(), null, null, "visgo")
		Som.tocar("ambar_visgo", alvo_v.global_position, 1.0)
		alvo_v.rosto("surpresa"); rosto_ate[alvo_v] = sf + 20
		hud.numero(alvo_v.global_position + Vector3(0, 1.3, 0), "Visgo", Color(1.0, 0.72, 0.3), 24)
		respingo(alvo_v.global_position, 8, 0.5))

func bloquear(b) -> void:
	if b.nome != "cavaleiro" or not pode_agir(b):
		return
	iniciar(b, "bloqueio", {"recuperacao": [0, 50], "cancelamento": 14}, -1)
	bloqueia[b] = sf + 50
	J.soco(0.01)

func esquivar(b, dir: Vector3) -> void:
	if caido.has(b) or esquiva.has(b) or not pronto(cd_esq, b):
		return
	var st: Dictionary = estado[b]
	# cancela a recuperação de um golpe (depois do contato), nunca a antecipação
	if st["acao"] not in ["", "anda", "corre", "dano", "bloqueio"] and sf < int(st["fim"]):
		var fc: Dictionary = st["fc"]
		if sf < int(st["s0"]) + int(fc.get("contato", 0)) + 2:
			return
	if dir.length() < 0.1:
		dir = Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
	dir = dir.normalized()
	cd_esq[b] = sf + ESQ_CD
	assentar(b, atan2(dir.x, dir.z))
	tocar(b, sf, "corre", 1.7, true)
	esquiva[b] = [s, dir, s]
	estado[b] = {"acao": "esquiva", "s0": sf, "fc": {"cancelamento": 17}, "combo": -1, "fim": sf + 18}
	invul[b] = sf + 15
	b.sq.x = 0.16; b.sqv.x = 0.0
	if b.mola:
		b.mola.empurrao(-dir * 1.2)
	poeira_em(b.global_position, 5, 0.5)
	if na_agua(b.position):
		respingo(b.global_position, 10, 0.6)
	Som.tocar("esquiva", b.global_position, 1.0, {"volume_db": 0.0 if b == heroi() else -5.0})

func passo_esquiva(b) -> void:
	var q: Array = esquiva[b]
	var u0 := clampf((float(q[2]) - float(q[0])) / 16.0, 0.0, 1.0)
	var u1 := clampf((s - float(q[0])) / 16.0, 0.0, 1.0)
	q[2] = s
	var d: Vector3 = q[1]
	var p: Vector3 = limitar(trilha[b][0][1] + d * 2.5 * (eo(u1) - eo(u0)))
	trilha[b] = [[0, Vector3(p.x, 0, p.z), atan2(d.x, d.z)]]
	if u1 >= 1.0:
		esquiva.erase(b)
		b.impacto(0.5, 0.15)
		tocar(b, sf, "idle", 1.0, true)
		estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
		poeira_em(b.global_position, 3, 0.35)

# ------------------------------------------------------------------ o Prumo
func passar(de_h, para_h) -> void:
	if prumo_ev != null or de_h == null or para_h == null or de_h == para_h or caido.has(para_h) or caido.has(de_h):
		return
	if not pode_agir(para_h):
		return
	var voo := 26
	prumo_pega = sf + voo + 2
	prumo_para = para_h
	var f_rec := prumo_pega - 16
	prumo_ev = fx.disparar("prumo", prumo_pega, {"de": de_h.global_position + Vector3(0, 1.0, 0), "para": para_h.global_position + Vector3(0, 1.0, 0), "no_prumo": prumo,
		"cor_lanc": CORES[de_h.nome], "cor_rec": CORES[para_h.nome], "alt_arco": 1.1, "dur": 64, "pre": voo})
	de_h.impacto(0.7, 0.2)
	if de_h.mola:
		de_h.mola.empurrao((para_h.global_position - de_h.global_position).normalized() * 1.2)
	Som.tocar("prumo_lancar", de_h.global_position, 1.0)
	portador = null
	# quem recebe vira, para e faz a recepção (pega no alto e crava)
	parar(para_h)
	virar_para(para_h, de_h.global_position)
	var fcr := ficha(para_h, "recepcao")
	var yaw := yaw_para(para_h.global_position, de_h.global_position)
	contato(f_rec, func():
		if caido.has(para_h):
			return
		assentar(para_h, yaw)
		tocar(para_h, sf, "recepcao")
		tocar(para_h, sf + 56, "idle", 1.0, true)
		estado[para_h] = {"acao": "recepcao", "s0": sf, "fc": fcr, "combo": -1, "fim": sf + 50})
	contato(prumo_pega, func():
		portador = para_h
		prumo_ev = null
		J.golpe({"tremor": 0.18, "hitstop": 4, "zoom": 0.02, "peso": "leve"}, para_h.global_position + Vector3(0, 1.0, 0), Vector3.DOWN, null, para_h, "pega")
		Som.tocar("prumo_recepcao", para_h.global_position, 1.0)
		para_h.rosto("surpresa"); rosto_ate[para_h] = sf + 8)
	var fcrava: int = f_rec + int(fcr.get("contato", 22))
	contato(fcrava, func():
		if caido.has(para_h):
			return
		var pt_: Vector3 = para_h.global_position + Vector3(sin(yaw), 0, cos(yaw)) * 0.4
		pt_.y = h(pt_.x, pt_.z)
		J.golpe(fcr, pt_, Vector3.DOWN, null, para_h, "crava")
		Som.tocar("escorador_impacto_leve", pt_, 1.1, {"alvo": "pedra"})
		para_h.rosto("grito"); rosto_ate[para_h] = sf + 18
		poeira_em(pt_, 10, 1.0)
		# a cravada do Prumo empurra quem estiver em volta
		for c in vivos():
			var d: Vector3 = c.global_position - pt_; d.y = 0
			if d.length() < 1.9:
				empurrar(c, d, 0.9, 14, 1, 40))

func prumo_passo() -> void:
	if prumo_ev != null:
		var e: Dictionary = prumo_ev
		if prumo_para != null:
			e["para"] = prumo_para.global_position + Vector3(0, 1.0, 0)
		return
	if portador == null:
		return
	var b = portador
	var bas := Basis(Vector3.UP, b.rotation.y)
	prumo.global_position = b.global_position + bas * Vector3(0.16, 0.5, -0.2)
	prumo.rotation = Vector3(0.25 + sin(t_real * 0.07) * 0.08, b.rotation.y, sin(t_real * 0.09) * 0.12)

# ------------------------------------------------------------------ dano nos heróis
func dano_heroi(b, n: float, dir: Vector3, fonte := "") -> void:
	if caido.has(b):
		return
	if fonte != "corrente" and sf < int(invul.get(b, -1)):
		hud.numero(b.global_position + Vector3(0, 1.3, 0), "esquivou", Color(0.7, 0.9, 1.0), 20)
		return
	vida_h[b] = maxf(float(vida_h[b]) - n, 0.0)
	b.flash(2); b.impacto(0.9, 0.25); b.reagir(dir, 1.0)
	b.rosto("dor"); rosto_ate[b] = sf + 24
	invul[b] = sf + 40
	hud.numero(b.global_position + Vector3(0, 1.3, 0), "-%d" % int(n), Color(1.0, 0.4, 0.35), 30)
	Som.tocar("jogador_dano", b.global_position, 0.8 + 0.2 * n, {"volume_db": 0.0 if b == heroi() else -5.0})
	if b == heroi():
		hud.dano_flash = 0.9
		J.tremer(0.32, dir)
		J.congela = maxf(J.congela, 3.0)
	if esquiva.has(b):
		esquiva.erase(b)
	if float(vida_h[b]) <= 0.0:
		cair(b, dir)
		return
	var st: Dictionary = estado[b]
	var fc: Dictionary = st["fc"]
	# golpe pesado em curso não é interrompido depois do contato (hiper-armadura curta do heroi)
	if st["acao"] in ["", "anda", "corre", "dano", "bloqueio"] or sf < int(st["s0"]) + int(fc.get("contato", 0)) - 4:
		assentar(b)
		tocar(b, sf, "dano", 1.0)
		tocar(b, sf + 26, "idle", 1.0, true)
		estado[b] = {"acao": "dano", "s0": sf, "fc": {"cancelamento": 20}, "combo": -1, "fim": sf + 24}
		kb[b].append([sf, Vector3(dir.x, 0, dir.z).normalized() * 0.35, 10])

func cair(b, dir: Vector3) -> void:
	caido[b] = true
	rev[b] = 0.0
	assentar(b)
	tocar(b, sf, "queda", 1.0)
	estado[b] = {"acao": "caido", "s0": sf, "fc": {}, "combo": -1, "fim": sf + 100000}
	kb[b].append([sf, Vector3(dir.x, 0, dir.z).normalized() * 0.5, 14])
	J.golpe({"tremor": 0.3, "hitstop": 4, "zoom": 0.02, "peso": "medio"}, b.global_position, Vector3.DOWN, null, null, "queda")
	Som.tocar("aterrissagem_pesada", b.global_position, 1.0)
	poeira_em(b.global_position, 8, 0.8)
	if b == heroi():
		hud.aviso("Você caiu!", "um companheiro perto te levanta", 2.0)
	if de_pe().is_empty():
		derrota_ate = sf + 220
		hud.aviso("A expedição caiu", "recomeçando a onda...", 3.4)
		Som.tocar("stinger_derrota")
		J.lento = 90.0

func levantar(b, frac := 0.5, efeito := true) -> void:
	if not caido.has(b):
		vida_h[b] = maxf(float(vida_h[b]), float(HP_MAX[b.nome]) * frac)
		return
	caido.erase(b); rev.erase(b)
	vida_h[b] = float(HP_MAX[b.nome]) * frac
	assentar(b)
	tocar(b, sf, "idle", 1.0, true)
	estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	invul[b] = sf + 90
	if efeito:
		fx.disparar("bencao", sf + 2, {"p": b.global_position + Vector3(0, 1.2, 0), "base": b.global_position, "aliados": [b], "R": 1.0, "dur": 90})
		Som.tocar("ui_nivel", b.global_position, 1.0)
		J.soco(0.03)
		b.rosto("alegria"); rosto_ate[b] = sf + 50
		hud.numero(b.global_position + Vector3(0, 1.4, 0), "de pé!", Color(1.0, 0.9, 0.6), 26)

func curar(b, n: float) -> void:
	var antes: float = vida_h[b]
	vida_h[b] = minf(float(HP_MAX[b.nome]), float(vida_h[b]) + n)
	if float(vida_h[b]) > antes:
		hud.numero(b.global_position + Vector3(0, 1.4, 0), "+%d" % int(round(float(vida_h[b]) - antes)), Color(0.6, 1.0, 0.6), 26)

# ------------------------------------------------------------------ inimigos
func ferir(c, n: int) -> void:
	if not vida.has(c) or morto.has(c) or not em_jogo.has(c):
		return
	vida[c] = int(vida[c]) - n
	var cor := Color(1.0, 0.95, 0.85) if n < 2 else Color(1.0, 0.78, 0.35)
	hud.numero(c.global_position + Vector3(0, 1.0 if tipo[c] != "elite" else 1.6, 0), str(n), cor, 24 + 6 * n)
	if int(vida[c]) <= 0:
		morrer(c)
	else:
		if randf() < 0.35:
			Som.tocar("ouvidor_dor", c.global_position, 0.7, {"volume_db": -8.0})

func empurrar(c, d: Vector3, m: float, q: int, dano: int, stun: int) -> void:
	# reação secundária (quem estava em volta do golpe): flash, achata, empurra, anima o dano
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1)
	c.flash(2); c.impacto(1.0, 0.3)
	assentar(c)
	tocar(c, sf, "dano", 1.0)
	tocar(c, sf + 30, "idle", 1.0, true)
	if tipo.get(c, "") == "elite":
		m *= 0.4
	kb[c].append([sf, d * m, q])
	ferir(c, dano)
	atordoar(c, stun)

func pose_em(b, t: float) -> void:
	if agenda[b].is_empty():
		tocar(b, int(t), "idle", 1.0, true)
	super.pose_em(b, t)

func atordoar(c, q: int) -> void:
	if not ia.has(c) or morto.has(c):
		return
	var d: Dictionary = ia[c]
	if d["st"] == "surge":
		return
	if tipo[c] == "elite" and d["st"] == "ataca" and q < 25:
		return
	d["st"] = "dano"; d["t0"] = sf; d["dur"] = q
	estado[c]["acao"] = "dano"

func morrer(c) -> void:
	var elite: bool = tipo[c] == "elite"
	abates += 1
	ia[c]["st"] = "morto"
	assentar(c)
	if elite:
		tocar(c, sf, "desmonta", 1.0)
		var fw: Vector3 = (c.global_position - heroi().global_position); fw.y = 0; fw = fw.normalized()
		c.soltar_peca("elmo", "elmo", fw * 1.6 + Vector3(0, 4.6, 0) + fw.cross(Vector3.UP) * 0.8, 11.0)
		contato(sf + 21, func():
			c.soltar_peca("ombreira", "ombreira_L", fw * 0.6 + Vector3(0, 1.2, 0) - fw.cross(Vector3.UP) * 0.9, 5.0)
			J.tremer(0.25, Vector3.DOWN); J.choque_cenario(c.global_position, 0.5, 2.5)
			Som.tocar("osso_quebra", c.global_position, 1.2)
			poeira_em(c.global_position, 8, 0.9))
		fx.disparar("morte", sf + 46, {"alvo": c, "altura": 1.5, "dissolve": 30, "sem_pulo": true, "dur": 150})
		morto[c] = sf + 46 + 40
		Som.tocar("elite_rugido", c.global_position, 1.2, {"pitch": 0.8})
		hud.aviso("Guarda Afundado caiu!", "", 1.6)
	else:
		tocar(c, sf, "morte", 1.0)
		fx.disparar("morte", sf + 6, {"alvo": c, "altura": 1.0, "dur": 150})
		morto[c] = sf + 120
		Som.tocar("ouvidor_morte", c.global_position, 1.0)
	# o último da onda: câmera lenta curta e soco
	if vivos().is_empty() and fila.is_empty():
		J.lento = maxf(J.lento, 70.0)
		J.soco(0.05)

func recolher(c) -> void:
	em_jogo.erase(c)
	morto.erase(c)
	c.visible = false
	if bases.has(c):
		bases[c].visible = false
	for sl in c.soltas:
		(sl[0] as Node3D).queue_free()
		c.skel.set_bone_pose_scale(int(sl[5]), Vector3.ONE)
	c.soltas.clear()
	trilha[c] = [[0, Vector3(-40, 0, -40), 0.0]]; agenda[c] = []; kb[c] = []
	tocar(c, sf, "idle", 1.0, true)

func surgir(tp: String) -> bool:
	var livre = null
	for c in inimigos:
		if tipo[c] == tp and not em_jogo.has(c) and not morto.has(c):
			livre = c; break
	if livre == null:
		return false
	var c = livre
	recolher(c)
	# o ponto de surgimento mais longe do grupo (e fora da poça, para o Visgo ter sentido)
	var melhor := Vector3.ZERO; var md := -1.0
	for i in 4:
		var p: Vector3 = SPAWN[randi() % SPAWN.size()]
		var dmin := 1e9
		for h_ in herois:
			dmin = minf(dmin, Vector2(h_.global_position.x - p.x, h_.global_position.z - p.z).length())
		if dmin > md:
			md = dmin; melhor = p
	var p: Vector3 = melhor + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
	var alvo = mais_perto(p, de_pe())
	var yaw := yaw_para(p, alvo.global_position) if alvo != null else 0.0
	trilha[c] = [[0, p, yaw]]; agenda[c] = []; kb[c] = []
	tocar(c, sf, "telegrafa", 0.7)
	c.position = chao(p); c.rotation.y = yaw
	var hp: int = int({"comum": 4, "isca": 5, "elite": 16}[tp]) + int(onda / 3)
	vida[c] = hp
	em_jogo[c] = true
	c.visible = true
	ia[c] = {"st": "surge", "t0": sf, "cd": sf + 60 + randi() % 60, "alvo": alvo, "furia": -1, "pulso": sf + 240}
	estado[c] = {"acao": "surge", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	poeira_em(p, 8, 0.8)
	respingo(p, 6, 0.6)
	J.choque_cenario(chao(p), 0.4, 2.2)
	match tp:
		"comum": Som.tocar("criatura_grunhido", p, 0.9)
		"isca": Som.tocar("bocalume_gorgolejo", p, 1.0)
		"elite":
			Som.tocar("chefe_rugido", p, 1.3)
			hud.aviso("O Guarda Afundado", "elite blindado: esquive da pancada", 2.2)
			J.tremer(0.35, Vector3.DOWN)
	return true

func ia_inimigo(c) -> void:
	var d: Dictionary = ia[c]
	var st: String = d["st"]
	var tp: String = tipo[c]
	var k := s - float(d["t0"])
	if st == "morto":
		return
	var furia: bool = sf < int(d["furia"])
	c.todos("emis_k", 2.6 + sin(t_real * 0.5) if furia else 1.0)
	match st:
		"surge":
			if k >= 40.0:
				d["st"] = "anda"; d["t0"] = sf
		"dano":
			if k >= float(d["dur"]):
				d["st"] = "anda"; d["t0"] = sf
				tocar(c, sf, "idle", 1.0, true)
				estado[c]["acao"] = ""
		"anda":
			var hs := de_pe()
			if hs.is_empty():
				parar(c)
				return
			var alvo = d.get("alvo")
			if alvo == null or caido.has(alvo) or int(sf) % 90 == 0:
				# prefere quem está perto; o Guarda caça o jogador
				alvo = heroi() if tp == "elite" and not caido.has(heroi()) else mais_perto(c.global_position, hs)
				d["alvo"] = alvo
			var dv: Vector3 = alvo.global_position - c.global_position; dv.y = 0
			var L := dv.length()
			var alcance: float = {"comum": 1.05, "isca": 1.0, "elite": 1.45}[tp]
			var vel: float = float({"comum": 1.35, "isca": 1.15, "elite": 1.05}[tp]) * (1.5 if furia else 1.0)
			if tp == "isca":
				# suporte: fica a meia distância e pulsa a isca (cura e enfurece os Afogados perto)
				if sf >= int(d["pulso"]):
					d["st"] = "pulso"; d["t0"] = sf
					parar(c); assentar(c)
					tocar(c, sf, "telegrafa", 0.6)
					Som.tocar("bocalume_gorgolejo", c.global_position, 1.0)
					return
				if L < 1.3 and sf >= int(d["cd"]):
					iniciar_ataque(c, alvo)
					return
				var quer := 5.0
				if absf(L - quer) > 0.8:
					var dirm := dv.normalized() * (1.0 if L > quer else -1.0)
					andar(c, (dirm + separacao(c)).normalized(), vel, "anda", 0.2)
				else:
					parar(c)
					virar_suave(c, alvo.global_position)
				return
			if L > alcance:
				var anim := "corre" if L > 5.0 and tp != "elite" else "anda"
				var v2: float = vel * (1.7 if anim == "corre" else 1.0)
				andar(c, (dv.normalized() + separacao(c)).normalized(), v2, anim, 0.2)
			else:
				parar(c)
				virar_suave(c, alvo.global_position)
				if sf >= int(d["cd"]):
					iniciar_ataque(c, alvo)
		"tele":
			var alvo = d["alvo"]
			if alvo != null and k < float(d["tele"]) * 0.6:
				virar_suave(c, alvo.global_position)
			if k >= float(d["tele"]):
				d["st"] = "ataca"; d["t0"] = sf
				var fc := ficha(c, "ataque")
				assentar(c)
				tocar(c, sf, "ataque", 1.0)
				tocar(c, sf + int(fc.get("recuperacao", [0, 40])[1]), "idle", 1.0, true)
				d["contato"] = sf + int(fc.get("contato", 6))
				d["fim"] = sf + int(fc.get("recuperacao", [0, 40])[1])
				var av: float = {"comum": 0.35, "isca": 0.3, "elite": 0.5}[tp]
				var fw := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
				mover(c, sf + int(fc.get("contato", 6)), trilha[c][0][1] + fw * av, c.rotation.y)
				Som.tocar("bocalume_ataque" if tp != "elite" else "escorador_swing_pesado", c.global_position, 1.0 if tp != "elite" else 1.3)
		"ataca":
			if sf >= int(d.get("contato", 0)) and not d.get("bateu", false):
				d["bateu"] = true
				golpe_inimigo(c)
			if sf >= int(d["fim"]):
				d["st"] = "anda"; d["t0"] = sf; d["bateu"] = false
				d["cd"] = sf + int({"comum": 70, "isca": 90, "elite": 110}[tp]) + randi() % 60
				estado[c]["acao"] = ""
				assentar(c)
				tocar(c, sf, "idle", 1.0, true)
		"pulso":
			var dur := 46.0
			fx.marca_externa(200000 + c.get_instance_id() % 100000, "pulso", chao(c.global_position), 3.6, 6, {"prog": eo(k / dur), "idade": 0.0, "cor": Color(0.94, 0.24, 0.62)})
			if k >= dur:
				d["st"] = "anda"; d["t0"] = sf; d["pulso"] = sf + 360 + randi() % 120
				tocar(c, sf, "idle", 1.0, true)
				Som.tocar("ouvidor_guincho", c.global_position, 1.0)
				J.choque_cenario(c.global_position, 0.6, 3.5)
				for o in vivos():
					if o != c and dist2(o, c) < 3.8:
						vida[o] = int(vida[o]) + 2
						ia[o]["furia"] = sf + 300
						o.flash(2); o.impacto(0.6, 0.2)
						hud.numero(o.global_position + Vector3(0, 1.1, 0), "fúria", Color(0.95, 0.35, 0.7), 22)

func virar_suave(c, p: Vector3) -> void:
	var y := lerp_angle(c.rotation.y, yaw_para(c.global_position, p), clampf(0.15 * ds, 0.0, 1.0))
	if trilha[c].size() == 1:
		trilha[c][0][2] = y

func separacao(c) -> Vector3:
	var o := Vector3.ZERO
	for x in vivos():
		if x == c:
			continue
		var d: Vector3 = c.global_position - x.global_position; d.y = 0
		var L := d.length()
		if L < 1.1 and L > 0.01:
			o += d / L * (1.1 - L) * 1.6
	return o

func iniciar_ataque(c, alvo) -> void:
	var d: Dictionary = ia[c]
	var tp: String = tipo[c]
	d["st"] = "tele"; d["t0"] = sf; d["alvo"] = alvo; d["bateu"] = false
	var vel: float = {"comum": 1.0, "isca": 1.0, "elite": 0.7}[tp]
	d["tele"] = clampf(c.dur("telegrafa") * 60.0 / vel, 24.0, 70.0) if tp != "elite" else 58.0
	if sf < int(d["furia"]):
		d["tele"] = float(d["tele"]) * 0.7
	assentar(c)
	tocar(c, sf, "telegrafa", vel)
	estado[c]["acao"] = "tele"
	if tp == "elite":
		Som.tocar("elite_rugido", c.global_position, 1.0)
	elif randf() < 0.6:
		Som.tocar("criatura_grunhido", c.global_position, 0.8, {"volume_db": -3.0})

func golpe_inimigo(c) -> void:
	var tp: String = tipo[c]
	var alcance: float = {"comum": 1.25, "isca": 1.15, "elite": 1.85}[tp]
	var dano: float = {"comum": 1.0, "isca": 1.0, "elite": 3.0}[tp]
	var fw := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
	var pc_: Vector3 = c.global_position + fw * 0.6 + Vector3(0, 0.5, 0)
	if tp == "elite":
		J.golpe({"tremor": 0.35, "hitstop": 3, "zoom": 0.015, "peso": "pesado"}, chao(c.global_position + fw * 1.0), Vector3.DOWN, null, c, "guarda")
		poeira_em(c.global_position + fw * 1.0, 8, 0.9)
		Som.tocar("escorador_impacto_final", pc_, 1.0, {"alvo": "pedra", "volume_db": -3.0})
	var acertou := false
	for b in de_pe():
		var dv: Vector3 = b.global_position - c.global_position; dv.y = 0
		if dv.length() > alcance or dv.normalized().dot(fw) < (0.1 if tp != "elite" else -0.2):
			continue
		acertou = true
		# Cavaleiro de frente e parado (ou no bloqueio): o escudo segura
		var fb := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
		var st: Dictionary = estado[b]
		var de_frente: bool = fb.dot(-dv.normalized()) > 0.35
		if b.nome == "cavaleiro" and de_frente and (sf < int(bloqueia.get(b, -1)) or st["acao"] in ["", "bloqueio"]) and tp != "elite":
			assentar(b)
			tocar(b, sf, "bloqueio_choque", 1.0)
			tocar(b, sf + 20, "idle", 1.0, true)
			estado[b] = {"acao": "bloqueio", "s0": sf, "fc": ficha(b, "bloqueio_choque"), "combo": -1, "fim": sf + 14}
			kb[b].append([sf, dv.normalized() * 0.18, 8])
			J.golpe({"tremor": 0.18, "hitstop": 4, "zoom": 0.01, "peso": "leve"}, b.osso_global("escudo").origin, dv.normalized(), null, b, "bloqueio")
			Som.tocar("escorador_impacto_leve", b.global_position + Vector3(0, 0.6, 0), 0.9, {"alvo": "pedra"})
			hud.numero(b.global_position + Vector3(0, 1.3, 0), "bloqueou", Color(0.9, 0.85, 0.7), 20)
			c.impacto(0.6, 0.2); atordoar(c, 30)
			continue
		dano_heroi(b, dano, dv.normalized(), tp)
		if tp == "elite" and not caido.has(b):
			kb[b].append([sf, dv.normalized() * 0.9, 14])
	if acertou and tp != "elite":
		Som.tocar("acerto_carne_leve", pc_, 0.8)

# ------------------------------------------------------------------ IA dos companheiros
func ia_heroi(b) -> void:
	if caido.has(b) or esquiva.has(b):
		return
	var st: Dictionary = estado[b]
	if st["acao"] == "recepcao" and sf < int(st["fim"]):
		return
	var busy := not pode_agir(b)
	if busy and st["acao"] not in ["anda", "corre"]:
		return
	if sf < int(ia_prox.get(b, 0)) and st["acao"] not in ["anda", "corre", ""]:
		return
	var p: Vector3 = b.global_position
	# 1) levantar um aliado caído
	var cai = mais_perto(p, herois.filter(func(x): return caido.has(x) and x != b), 14.0)
	if cai != null:
		var dv: Vector3 = cai.global_position - p; dv.y = 0
		if dv.length() > 0.95:
			andar(b, dv.normalized(), 3.0, "corre")
		else:
			parar(b)
			virar_para(b, cai.global_position)
		return
	var inim := vivos().filter(func(c): return ia[c]["st"] != "surge" or s - float(ia[c]["t0"]) > 20.0)
	# 2) habilidades por situação
	if pronto(cd_hab, b) and not busy:
		match b.nome:
			"clerigo":
				for x in herois:
					if not caido.has(x) and float(vida_h[x]) < float(HP_MAX[x.nome]) * 0.55 and dist2(x, b) < 2.6:
						especial(b); ia_prox[b] = sf + 20; return
			"maga":
				if na_agua(b.position):
					var n := 0
					for c in inim:
						if dist2(c, b) < 4.2: n += 1
					if n >= 2:
						especial(b); ia_prox[b] = sf + 20; return
	if b.nome == "arqueira" and pronto(cd_res, b) and not busy:
		for x in herois:
			if x != b and not caido.has(x) and na_agua(x.position) and not esta_protegido(x) and dist2(x, b) < 11.0 and (x.nome == "maga" or x == heroi()):
				virar_para(b, x.global_position)
				resina(b, x); ia_prox[b] = sf + 20; return
	# 3) lutar perto de quem o jogador enfrenta
	var foco: Vector3 = heroi().global_position if not caido.has(heroi()) else p
	var alvo = mais_perto(foco, inim, 9.0)
	if alvo == null:
		alvo = mais_perto(p, inim, 7.0)
	var corpo: bool = b.nome in ["cavaleiro", "clerigo"]
	if alvo != null:
		var dv: Vector3 = alvo.global_position - p; dv.y = 0
		var L := dv.length()
		if corpo:
			if L > 1.15:
				andar(b, (dv.normalized() + separacao_h(b) * 0.6).normalized(), 3.0 if L > 3.0 else 1.6, "corre" if L > 3.0 else "anda")
				return
		else:
			if L > 7.5:
				andar(b, dv.normalized(), 3.0, "corre"); return
			if L < 2.6:
				andar(b, (-dv.normalized() + separacao_h(b)).normalized(), 1.8, "anda"); return
		if busy:
			parar(b)
		virar_para(b, alvo.global_position)
		if pronto(cd_hab, b) and randf() < (0.25 if b.nome == "cavaleiro" else 0.12) and b.nome in ["cavaleiro", "arqueira"]:
			especial(b)
		else:
			ataque(b)
		ia_prox[b] = sf + randi_range(2, 12) + (10 if not corpo else 0)
		return
	# 4) sem inimigos: segue o jogador em formação
	if b == heroi():
		parar(b); return
	var j = heroi()
	var idx := herois.find(b)
	var off: Vector3 = Basis(Vector3.UP, j.rotation.y) * [Vector3(1.3, 0, -1.0), Vector3(-1.3, 0, -1.0), Vector3(0.0, 0, -1.8), Vector3(1.6, 0, 0.2)][idx]
	var alvo_p: Vector3 = j.global_position + off
	var dv2: Vector3 = alvo_p - p; dv2.y = 0
	if dv2.length() > 0.6:
		andar(b, (dv2.normalized() + separacao_h(b) * 0.5).normalized(), 3.0 if dv2.length() > 3.0 else 1.5, "corre" if dv2.length() > 3.0 else "anda")
	else:
		parar(b)

func separacao_h(b) -> Vector3:
	var o := Vector3.ZERO
	for x in herois:
		if x == b:
			continue
		var d: Vector3 = b.global_position - x.global_position; d.y = 0
		var L := d.length()
		if L < 1.0 and L > 0.01:
			o += d / L * (1.0 - L) * 2.0
	return o

# ------------------------------------------------------------------ entrada do jogador
func tecla(k: int) -> bool:
	var agora := Input.is_physical_key_pressed(k)
	var antes: bool = teclas_j.get(k, false)
	teclas_j[k] = agora
	return agora and not antes

func joybtn(bt: int) -> bool:
	var agora := Input.is_joy_button_pressed(0, bt)
	var antes: bool = joy_ant.get(bt, false)
	joy_ant[bt] = agora
	return agora and not antes

func dir_entrada() -> Vector2:
	var d := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): d.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): d.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): d.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): d.x += 1
	var js := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if js.length() > 0.2:
		d += js
	if hud.joy.length() > 0.12:
		d += hud.joy
	return d.limit_length(1.0)

func mundo_dir(d: Vector2) -> Vector3:
	var fwd := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	return Vector3(cos(cam_yaw), 0, -sin(cam_yaw)) * d.x + fwd * d.y

func entrada_jogador() -> void:
	var b = heroi()
	var ap: Dictionary = hud.apertou
	if tecla(KEY_ESCAPE) or tecla(KEY_P) or joybtn(JOY_BUTTON_START) or ap.has("pausa"):
		hud.apertou.clear()
		pausar(not pausado)
		return
	if tecla(KEY_F):
		mostrar_fps = not mostrar_fps
	for i in 4:
		if tecla(KEY_1 + i):
			trocar_classe(i)
	b = heroi()
	var d := dir_entrada()
	var correr: bool = Input.is_physical_key_pressed(KEY_SHIFT) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5 or hud.joy.length() > 0.8
	if tecla(KEY_SPACE) or joybtn(JOY_BUTTON_B) or ap.has("esq"):
		esquivar(b, mundo_dir(d) if d.length() > 0.2 else Vector3.ZERO)
	if tecla(KEY_J) or joybtn(JOY_BUTTON_X) or ap.has("atk"):
		ataque(b)
	if tecla(KEY_K) or joybtn(JOY_BUTTON_Y) or ap.has("hab"):
		especial(b)
	if tecla(KEY_I) or joybtn(JOY_BUTTON_RIGHT_SHOULDER) or ap.has("res"):
		resina(b)
	if tecla(KEY_B) or joybtn(JOY_BUTTON_LEFT_SHOULDER):
		bloquear(b)
	if tecla(KEY_L) or joybtn(JOY_BUTTON_A) or ap.has("pas"):
		if portador == b:
			var alvo = null; var md := 1e9
			var fw := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
			for x in de_pe():
				if x == b:
					continue
				var dv: Vector3 = x.global_position - b.global_position; dv.y = 0
				var custo := dv.length() * (1.5 - 0.5 * dv.normalized().dot(fw))
				if custo < md:
					md = custo; alvo = x
			passar(b, alvo)
		elif portador != null and prumo_ev == null:
			passar(portador, b)
			hud.numero(portador.global_position + Vector3(0, 1.4, 0), "lá vai!", Color(0.9, 0.95, 0.8), 22)
	hud.apertou.clear()
	# andar
	if esquiva.has(b) or caido.has(b):
		return
	var st: Dictionary = estado[b]
	var livre: bool = st["acao"] in ["", "anda", "corre"] or sf >= int(st["fim"])
	if not livre:
		return
	if d.length() < 0.12 or J.congelado():
		if st["acao"] in ["anda", "corre"] and not J.congelado():
			print("JOGADOR parou %s em %s" % [b.nome, b.global_position.snapped(Vector3.ONE * 0.01)])
		parar(b)
		return
	if st["acao"] not in ["anda", "corre"]:
		print("JOGADOR anda %s de %s" % [b.nome, b.global_position.snapped(Vector3.ONE * 0.01)])
	andar(b, mundo_dir(d).normalized(), (3.1 if correr else 1.6) * clampf(d.length() * 1.3, 0.5, 1.0), "corre" if correr else "anda")

# ------------------------------------------------------------------ ondas
func composicao(n: int) -> Array:
	var f := []
	var nc := mini(2 + n, 6)
	for i in nc:
		f.append("comum")
	if n >= 2:
		f.insert(2, "isca")
	if n >= 4:
		f.append("isca")
	if n >= 3 and n % 2 == 1:
		f.insert(3, "elite")
	return f

func ondas_passo() -> void:
	if derrota_ate > 0:
		if sf >= derrota_ate:
			derrota_ate = -1
			recomecar(maxi(onda, 1))
		return
	if prox_onda > 0 and sf >= prox_onda:
		prox_onda = -1
		onda += 1
		fila = composicao(onda)
		prox_spawn = sf + 30
		hud.aviso("Onda %d" % onda, ["os Afogados sobem da poça", "uma Isca cura e enfurece os Afogados", "o Guarda Afundado vem caçar você", "eles não param de subir"][mini(onda - 1, 3)], 2.2)
		Som.tocar("ui_nivel")
		return
	var maxv := 5 if qualidade == 0 else 8
	if not fila.is_empty() and sf >= prox_spawn and vivos().size() < maxv:
		if surgir(fila[0]):
			fila.pop_front()
		else:
			fila.pop_front()
		prox_spawn = sf + 55 + randi() % 40
	if fila.is_empty() and prox_onda < 0 and onda > 0 and vivos().is_empty():
		hud.aviso("Onda %d vencida" % onda, "o grupo recupera o fôlego", 2.4)
		Som.tocar("stinger_vitoria")
		for b in herois:
			if caido.has(b):
				levantar(b, 0.6, true)
			else:
				curar(b, 3.0)
		prox_onda = sf + 240

# ------------------------------------------------------------------ quadro
func passo(f_real: int) -> void:
	fr = f_real
	var kf := clampf(get_process_delta_time() * 60.0, 0.5, 2.5)
	if Engine.get_write_movie_path() != "" or M.arg("out", "") != "":
		kf = 1.0
	t_real += kf
	t_fase += kf
	if fase == "titulo":
		for i in 4:
			if tecla(KEY_1 + i):
				escolher(i)
		if tecla(KEY_ENTER) or tecla(KEY_SPACE) or joybtn(JOY_BUTTON_A):
			escolher(0)
	if fase == "escolha" and t_fase > 50.0:
		comecar(ativo)
	if fase == "jogo" and pausado:
		entrada_pausa()
		# pausado: o mundo continua desenhando (água, névoa), a história para
		ds = 0.0
		mundo.passo(t_real / 60.0)
		fx.passo(sf)
		camera_jogo(heroi(), kf)
		hud_dados()
		return
	ds = J.avancar(kf)
	s += ds
	sf = int(floor(s + 0.0001))
	if fase == "jogo":
		if not auto:
			entrada_jogador()
		for b in herois:
			if b in esquiva:
				passo_esquiva(b)
			elif b != heroi() or auto:
				ia_heroi(b)
		for c in inimigos:
			if em_jogo.has(c) and not morto.has(c):
				ia_inimigo(c)
		reviver_passo()
		ondas_passo()
	for b in bonecos:
		podar_kb(b)
	var t := t_real / 60.0
	M.gset("vento", Vector4(0.6, -0.3, 0.4, t))
	M.gset("resp", Vector4(0.25, -10.0, 0.0, 0.0))
	mundo.passo(t)
	for bb in bonecos:
		if bb.visible:
			pose_em(bb, s)
	if sf != sf_ant:
		var agora := contatos.filter(func(c): return int(c[0]) > sf_ant and int(c[0]) <= sf)
		contatos = contatos.filter(func(c): return int(c[0]) > sf)
		for c in agora:
			(c[1] as Callable).call()
		sf_ant = sf
	for bb in bonecos:
		if morto.has(bb) and sf >= int(morto[bb]):
			bb.visible = false
			if em_jogo.has(bb):
				em_jogo.erase(bb)
		if bb.visible:
			pose_em(bb, s)
			surge_y(bb)
			bb.passo(J.congelado())
		if rosto_ate.has(bb) and sf >= int(rosto_ate[bb]):
			bb.rosto("")
			rosto_ate.erase(bb)
	gravar("cav:espada", cav, "espada")
	gravar("cav:escudo", cav, "escudo")
	gravar("cle:maca", cle, "maca")
	for k in hist:
		var dd: Dictionary = hist[k]
		if dd.size() > 400:
			for q in dd.keys():
				if int(q) < sf - 300:
					dd.erase(q)
	# efeitos que seguem os corpos vivos
	for e in fx.eventos:
		if e["tipo"] == "corrente" and e.has("ponta_fn_b") and sf <= int(e["f0"]):
			e["ponta"] = e["ponta_fn_b"].osso_global("cristal").origin
	podar_eventos()
	prumo_passo()
	luzes_herois()
	cenario(t)
	bases_passo()
	for b in bases:
		var an: MeshInstance3D = bases[b]
		an.visible = b.visible and fase != "titulo"
		an.scale = Vector3.ONE * (1.25 if b == heroi() else 0.85)
	fx.passo(sf)
	telegrafias()
	if fase == "titulo" or fase == "escolha":
		camera_titulo()
	else:
		camera_jogo(heroi(), kf)
	if pos:
		pos.passo(f_real, clampf(J.trauma - 0.35, 0.0, 0.4) * 0.012)
	hud_dados()

func entrada_pausa() -> void:
	if tecla(KEY_ESCAPE) or tecla(KEY_P) or joybtn(JOY_BUTTON_START) or hud.apertou.has("pausa"):
		pausar(false)
	hud.apertou.clear()

func surge_y(c) -> void:
	if not ia.has(c):
		return
	var d: Dictionary = ia[c]
	if d["st"] == "surge":
		var u := clampf((s - float(d["t0"])) / 36.0, 0.0, 1.0)
		c.position.y -= (1.0 - eo(u)) * 1.25

func reviver_passo() -> void:
	for b in herois:
		if not caido.has(b):
			continue
		var n := 0
		for x in de_pe():
			if dist2(x, b) < 1.4 and not esquiva.has(x):
				n += 1
		if n > 0:
			rev[b] = float(rev[b]) + ds / 150.0 * (1.0 + 0.5 * (n - 1))
			if int(sf) % 20 == 0:
				Som.tocar("ui_navegar", b.global_position, 0.5, {"volume_db": -8.0})
		else:
			rev[b] = maxf(float(rev[b]) - ds / 400.0, 0.0)
		if float(rev[b]) >= 1.0:
			levantar(b, 0.5, true)

func telegrafias() -> void:
	# o magenta dos inimigos pulsa na telegrafia e o chão marca a área do golpe (cresce do centro até a borda)
	for c in inimigos:
		if not em_jogo.has(c) or morto.has(c) or not ia.has(c):
			continue
		var d: Dictionary = ia[c]
		var key := 300000 + inimigos.find(c)
		if d["st"] == "tele":
			var u := clampf((s - float(d["t0"])) / float(d["tele"]), 0.0, 1.0)
			c.todos("emis_k", 1.6 + 1.4 * (0.5 + 0.5 * sin(s * 0.9)))
			var fw := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
			var R := 1.15 if tipo[c] == "elite" else 0.7
			var centro := chao(c.global_position + fw * R * 0.85)
			fx.marca_externa(key, "tele", centro, R, 6, {"prog": eo(u), "idade": 0.0, "cor": Color(0.94, 0.24, 0.62)})
			var no_: Node3D = fx._nos["%d:tele" % key]
			no_.global_position = centro
		elif d["st"] == "pulso":
			var no2 = fx._nos.get("%d:pulso" % (200000 + c.get_instance_id() % 100000))
			if no2:
				no2.global_position = chao(c.global_position)
	# anel de reviver sob o caído
	for b in herois:
		if caido.has(b):
			var key2 := 310000 + herois.find(b)
			fx.marca_externa(key2, "rev", chao(b.global_position), 0.9, 6, {"prog": clampf(float(rev[b]), 0.02, 1.0), "idade": 0.0, "cor": Color(1.0, 0.82, 0.42)})
			fx._nos["%d:rev" % key2].global_position = chao(b.global_position)

func podar_eventos() -> void:
	if sf % 120 != 0:
		return
	var manter := []
	var ids := {}
	for e in fx.eventos:
		if String(e["tipo"]) in ["cb", "goteira"] or sf - int(e["f0"]) < int(e["dur"]) + 30:
			manter.append(e)
			ids[int(e["id"])] = true
	fx.eventos = manter
	# os nós de apoio dos efeitos que acabaram (flechas, marcas, círculos) são liberados
	for key in fx._nos.keys():
		var id := int(String(key).split(":")[0])
		if id < 200000 and not ids.has(id):
			(fx._nos[key] as Node).queue_free()
			fx._nos.erase(key)

# ------------------------------------------------------------------ câmeras
func camera_titulo() -> void:
	var alvo := chao(P_TITULO) + Vector3(0, 0.62, 0)
	var retrato := get_viewport().get_visible_rect().size.y > get_viewport().get_visible_rect().size.x
	var dist := 5.6 if not retrato else 6.4
	var pitch := deg_to_rad(16.0)
	var yaw := deg_to_rad(sin(t_real / 60.0 * 0.25) * 4.0)
	var olho := alvo + Vector3(sin(yaw), 0, cos(yaw)) * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0)
	if fase == "escolha":
		var b = heroi()
		var u := eo(t_fase / 50.0)
		alvo = alvo.lerp(b.global_position + Vector3(0, 0.6, 0), u * 0.5)
		olho = olho.lerp(alvo + (olho - alvo) * 0.75, u)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT if not retrato else Camera3D.KEEP_WIDTH
	var xf := Transform3D(Basis.looking_at(alvo - olho, Vector3.UP), olho)
	cam_olho_j = olho; cam_mira_j = alvo; cam_ok_j = true
	J.aplicar_camera(cam, xf, 30.0 if not retrato else 44.0, 1.0)

func camera_jogo(b, kf: float) -> void:
	# segue o herói com um leve avanço para o lado da luta (o meio entre ele e o inimigo mais perto)
	var vp := get_viewport().get_visible_rect().size
	var retrato := vp.y > vp.x
	var alvo: Vector3 = b.global_position + Vector3(0, 0.55, 0)
	var ini = mais_perto(b.global_position, vivos(), 6.0)
	if ini != null:
		alvo = alvo.lerp(ini.global_position + Vector3(0, 0.55, 0), 0.25)
	var dist := 9.6 if not retrato else 10.0
	var pitch := deg_to_rad(46.0)
	var back := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var olho := alvo + back * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0)
	if not cam_ok_j:
		cam_olho_j = olho; cam_mira_j = alvo; cam_ok_j = true
	var k := 1.0 - pow(1.0 - 0.09, kf) if fase == "jogo" and t_fase > 60.0 else 1.0 - pow(1.0 - 0.05, kf)
	cam_olho_j = cam_olho_j.lerp(olho, k); cam_mira_j = cam_mira_j.lerp(alvo, k * 1.2)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT if not retrato else Camera3D.KEEP_WIDTH
	var xf := Transform3D(Basis.looking_at(cam_mira_j - cam_olho_j, Vector3.UP), cam_olho_j)
	J.aplicar_camera(cam, xf, 32.0 if not retrato else 50.0, dist / 5.0)

# ------------------------------------------------------------------ HUD
func hud_dados() -> void:
	if hud == null:
		return
	var hs := []
	for b in herois:
		hs.append({"nome": NOME_UI[b.nome], "hp": vida_h[b], "max": HP_MAX[b.nome], "cor": CORES[b.nome], "ativo": b == heroi(),
			"caido": caido.has(b), "rev": rev.get(b, 0.0), "prumo": portador == b, "visgo": esta_protegido(b)})
	var b = heroi()
	hud.dados = {"herois": hs, "onda": onda, "abates": abates, "vivos": vivos().size() + fila.size(),
		"fps": ("%d fps · 3D %d%%" % [Engine.get_frames_per_second(), int(get_viewport().scaling_3d_scale * 100.0)]) if mostrar_fps else ""}
	hud.botao("res")["visivel"] = b.nome == "arqueira"
	hud.botao("hab")["carga"] = clampf(1.0 - float(int(cd_hab.get(b, 0)) - sf) / float(HAB_CD[b.nome]), 0.0, 1.0)
	hud.botao("res")["carga"] = clampf(1.0 - float(int(cd_res.get(b, 0)) - sf) / float(RESINA_CD), 0.0, 1.0)
	hud.botao("esq")["carga"] = clampf(1.0 - float(int(cd_esq.get(b, 0)) - sf) / float(ESQ_CD), 0.0, 1.0)
	hud.botao("hab")["txt"] = {"cavaleiro": "Escudo", "arqueira": "Carregado", "maga": "Arco Voltaico", "clerigo": "Bênção"}[b.nome]
	hud.botao("pas")["txt"] = "Passar" if portador == b else "Pedir"
