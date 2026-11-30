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
# v2 BALANÇO (feedback: "com a máquina junto os inimigos morrem muito rápido"). Vida em golpes básicos de UM herói
# (leve 1, médio 2, pesado 3); a vida escala com os heróis em campo (escala_vida) e cresce um pouco por onda.
# Aliados de IA: dano x0,5, knockback/atordoamento x0,6, habilidade x1,6 mais lenta, atacam mais devagar.
const FI := {
	"afogado": {"nome": "Afogado", "vida": 8.0, "onda": 0.5, "vel": 1.35, "corre": 2.3, "alt": 1.05, "kb": 1.0},
	"lanterneiro": {"nome": "Lanterneiro Cego", "vida": 9.0, "onda": 0.5, "vel": 1.15, "corre": 2.0, "alt": 1.05, "kb": 1.0},
	"guarda": {"nome": "Guarda Afundado", "vida": 32.0, "onda": 2.0, "vel": 1.05, "corre": 1.7, "alt": 1.6, "kb": 0.35, "elite": true},
	"aranha": {"nome": "Aranha-de-teia", "vida": 6.0, "onda": 0.4, "vel": 1.9, "corre": 3.2, "alt": 0.75, "kb": 1.4},
	"cultista": {"nome": "Cultista da Boca", "vida": 7.0, "onda": 0.5, "vel": 1.1, "corre": 1.9, "alt": 1.15, "kb": 1.1},
	"brotado": {"nome": "Brotado", "vida": 10.0, "onda": 0.6, "vel": 1.0, "corre": 1.6, "alt": 1.15, "kb": 0.8},
	"carrasco": {"nome": "Carrasco de Thessimor", "vida": 90.0, "onda": 0.0, "vel": 1.0, "corre": 1.9, "alt": 1.95, "kb": 0.2, "elite": true, "chefe": true},
	"treino": {"nome": "Inimigo de treino", "vida": 99999.0, "onda": 0.0, "vel": 0.0, "corre": 0.0, "alt": 1.6, "kb": 0.15},
}
# golpes: telegrafia, dano, forma da área (cone/arco/area/linha/giro/salto/piche/teia/nuvem/puxa) e recarga em quadros
const GOLPES := {
	"afogado": {"ataque": {"tele": "telegrafa", "dano": 1.0, "forma": "cone", "alc": 1.3, "cone": 0.2, "cd": [70, 130]},
		"ataque2": {"tele": "telegrafa2", "dano": 1.0, "forma": "cone", "alc": 1.45, "cone": 0.45, "cd": [240, 360]}},
	"lanterneiro": {"ataque": {"tele": "telegrafa", "dano": 1.0, "forma": "cone", "alc": 1.2, "cone": 0.3, "cd": [90, 150]},
		"ataque2": {"tele": "telegrafa2", "dano": 0.0, "forma": "puxa", "alc": 4.0, "cd": [420, 600]}},
	"guarda": {"ataque": {"tele": "telegrafa", "dano": 3.0, "forma": "area", "alc": 1.0, "raio": 1.3, "cd": [110, 170], "kb": 0.9},
		"ataque2": {"tele": "telegrafa2", "dano": 2.0, "forma": "arco", "alc": 1.9, "cone": -0.17, "cd": [150, 220], "kb": 0.7}},
	"aranha": {"ataque": {"tele": "telegrafa", "dano": 1.0, "forma": "cone", "alc": 1.0, "cone": 0.3, "cd": [100, 160]},
		"ataque2": {"tele": "telegrafa2", "dano": 0.0, "forma": "teia", "alc": 6.0, "cd": [300, 420]}},
	"cultista": {"ataque": {"tele": "telegrafa", "dano": 1.0, "forma": "piche", "alc": 7.0, "cd": [120, 200]},
		"ataque2": {"tele": "telegrafa2", "dano": 1.0, "forma": "cone", "alc": 1.15, "cone": 0.2, "cd": [80, 120]}},
	"brotado": {"ataque": {"tele": "telegrafa", "dano": 2.0, "forma": "area", "alc": 0.75, "raio": 0.9, "cd": [110, 170], "kb": 0.5},
		"ataque2": {"tele": "telegrafa2", "dano": 0.5, "forma": "nuvem", "alc": 1.8, "cd": [300, 420]}},
	"carrasco": {"ataque": {"tele": "telegrafa", "dano": 3.0, "forma": "linha", "alc": 2.2, "larg": 0.6, "cd": [120, 180], "kb": 1.1},
		"ataque2": {"tele": "telegrafa2", "dano": 2.0, "forma": "giro", "raio": 1.6, "cd": [200, 280], "kb": 0.9},
		"ataque3": {"tele": "telegrafa3", "dano": 3.0, "forma": "salto", "raio": 2.2, "alc": 1.6, "cd": [260, 360], "kb": 1.3}},
}
# velocidade da telegrafia (o clipe de carga esticado: < 1 = mais tempo para ler)
const TELE_VEL := {"afogado": 0.8, "lanterneiro": 0.8, "guarda": 0.7, "aranha": 0.75, "cultista": 0.85, "brotado": 0.8, "carrasco": 0.72}
const PITCH_VOZ := {"afogado": 1.0, "lanterneiro": 1.15, "aranha": 1.6, "cultista": 0.8, "brotado": 0.65, "guarda": 0.8, "carrasco": 0.7}
# ondas: mistura de tipos; mini-chefe na 5
const ONDAS := [
	["afogado", "afogado", "afogado", "afogado"],
	["afogado", "afogado", "lanterneiro", "afogado", "afogado", "afogado"],
	["afogado", "aranha", "afogado", "aranha", "afogado"],
	["afogado", "cultista", "afogado", "brotado", "cultista", "afogado", "afogado"],
	["carrasco", "afogado", "afogado", "afogado"],
	["guarda", "afogado", "lanterneiro", "afogado", "aranha", "afogado"],
	["brotado", "aranha", "cultista", "afogado", "brotado", "aranha", "cultista", "afogado"],
]
const ONDA_TXT := ["os Afogados sobem da poça", "o Lanterneiro cura e enfurece: derrube-o primeiro", "Aranhas-de-teia: esquive do novelo",
	"Cultistas cospem piche · o Brotado estoura ao morrer", "MINI-CHEFE: o Carrasco de Thessimor", "o Guarda Afundado: ataque pelas costas",
	"todos juntos"]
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
var vida_max := {}
var aliados := true          # companheiros de IA em campo (título: "Jogar sozinho" / "Jogar com aliados"; pausa: liga/desliga)
var treino_on := false       # inimigo de treino (não ataca, mostra o dano)
var treino_boneco = null
var treino_total := 0.0
var treino_ultimo := 0.0
var treino_golpes: Array = []
var preso_ate := {}          # herói -> quadro (teia / agarrado)
var lento_ate := {}
var lento_k := {}
var projeteis: Array = []
var pocas: Array = []
var pocas_id := 0
var nuvens: Array = []
var sel_heroi := 0
var alvo_jog = null
var titulo_btns: Array = []
var btn_aliados: Button
var btn_treino: Button
var titulo_v: VBoxContainer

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
	aliados = main.arg("sozinho", 0) != 1
	if auto or main.arg("jogar", 0) == 1:
		var hi: int = main.arg("heroi", 0)
		comecar(hi)
		t_fase = 999.0
		var o0: int = main.arg("onda", 0)
		if o0 > 1:
			onda = o0 - 1
		if main.arg("treino", 0) == 1:
			ligar_treino(true)
		if main.arg("pausa", 0) == 1:
			pausar(true)

func ajustar_tela() -> void:
	var s2 := get_tree().root.size
	get_tree().root.content_scale_size = Vector2i(1280, 720) if s2.x >= s2.y else Vector2i(720, 1280)
	# retrato (iPhone em pé): os 4 botões de classe em 2 linhas, acima da barra do sistema
	if titulo_v:
		var ret := s2.y > s2.x
		titulo_v.offset_bottom = -40 if ret else -14
		for b in titulo_btns:
			(b as Button).custom_minimum_size = Vector2(300, 84) if ret else Vector2(250, 78)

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
	# v2: um conjunto fixo de inimigos chibi (escondidos até surgirem); o Afogado alterna 3 peles
	var defs := [["afogado", 6], ["lanterneiro", 2], ["guarda", 1], ["aranha", 3], ["cultista", 3], ["brotado", 2], ["carrasco", 1], ["treino", 1]]
	var k := 0
	for d in defs:
		for j in int(d[1]):
			var p := Vector3(-30.0 - k * 2.0, 0, -30.0)
			var c = novo_bicho(d[0], p, j % 3 if d[0] == "afogado" else 0)
			c.visible = false
			inimigos.append(c)
			tipo[c] = d[0]
			estado[c] = {"acao": "", "s0": 0, "fc": {}, "combo": -1, "fim": 0}
			ia[c] = {"st": "fora", "t0": 0}
			if d[0] == "treino":
				treino_boneco = c
			k += 1
	carn = inimigos.filter(func(c): return c.nome == "afogado")
	for c in inimigos:
		if c.nome == "guarda":
			guarda = c
		if c.nome == "lanterneiro" and isca == null:
			isca = c
	prumo = BonecoV.new()
	add_child(prumo)
	prumo.setup("prumo")
	prumo.scale = Vector3.ONE * 0.6
	portador = herois[0]

func novo_bicho(n: String, p: Vector3, variante: int):
	var b = Boneco3.new()
	add_child(b)
	b.setup(n, null, null, variante)
	b.position = chao(p)
	b.chao_fn = Callable(self, "h")
	if pc:
		b.luz_propria(0.55, 1.3)
	agenda[b] = []
	trilha[b] = [[0, p, 0.0]]
	kb[b] = []
	bonecos.append(b)
	return b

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
	# v2: embaixo, a dica, os 4 heróis (toque escolhe) e os dois modos de jogo
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.offset_left = 16; v.offset_right = -16; v.offset_bottom = -14
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titulo_ui.add_child(v)
	titulo_v = v
	var dica := rotulo("Escolha um herói (toque ou 1-4) e o modo: sozinho ou com 3 aliados de IA.", 20, Color(0.8, 0.82, 0.86))
	dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(dica)
	titulo_dica = dica
	var baixo := HFlowContainer.new()
	baixo.alignment = FlowContainer.ALIGNMENT_CENTER
	baixo.add_theme_constant_override("h_separation", 12)
	baixo.add_theme_constant_override("v_separation", 10)
	v.add_child(baixo)
	titulo_baixo = baixo
	var nomes := ["cavaleiro", "arqueira", "maga", "clerigo"]
	for i in 4:
		var b := Button.new()
		b.text = "%s\n%s" % [NOME_UI[nomes[i]], PAPEL[nomes[i]]]
		b.custom_minimum_size = Vector2(250, 78)
		estilo_botao(b, CORES[nomes[i]], 17)
		b.pressed.connect(func(): escolher(i))
		baixo.add_child(b)
		titulo_btns.append(b)
	var modos := HBoxContainer.new()
	modos.alignment = BoxContainer.ALIGNMENT_CENTER
	modos.add_theme_constant_override("separation", 16)
	v.add_child(modos)
	var bs := Button.new(); bs.text = "Jogar sozinho"; bs.custom_minimum_size = Vector2(280, 72)
	estilo_botao(bs, Color(0.75, 0.85, 1.0), 26)
	bs.pressed.connect(func(): iniciar_modo(false))
	modos.add_child(bs)
	var ba := Button.new(); ba.text = "Jogar com aliados"; ba.custom_minimum_size = Vector2(280, 72)
	estilo_botao(ba, Color(0.98, 0.86, 0.6), 26)
	ba.pressed.connect(func(): iniciar_modo(true))
	modos.add_child(ba)
	marcar_sel()

func marcar_sel() -> void:
	for i in titulo_btns.size():
		var b: Button = titulo_btns[i]
		b.modulate = Color(1, 1, 1, 1) if i == sel_heroi else Color(0.62, 0.62, 0.66, 0.85)
		b.text = ("> %s <" if i == sel_heroi else "%s") % NOME_UI[NOMES[i]] + "\n" + PAPEL[NOMES[i]]

func montar_pausa() -> void:
	pausa_ui = Control.new(); pausa_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(pausa_ui)
	var fundo := ColorRect.new(); fundo.color = Color(0.01, 0.015, 0.025, 0.72); fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	pausa_ui.add_child(fundo)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); pausa_ui.add_child(cc)
	var pn := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.055, 0.075, 0.96); sb.set_corner_radius_all(14)
	sb.border_color = Color(0.86, 0.66, 0.36, 0.8); sb.set_border_width_all(2); sb.set_content_margin_all(18)
	pn.add_theme_stylebox_override("panel", sb)
	cc.add_child(pn)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 9); pn.add_child(v)
	v.add_child(rotulo("Pausa", 36, Color(0.98, 0.86, 0.6)))
	v.add_child(rotulo("Trocar classe", 18, Color(0.8, 0.82, 0.86)))
	var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for i in 4:
		var b := Button.new(); b.text = NOME_UI[NOMES[i]]; b.custom_minimum_size = Vector2(150, 54)
		estilo_botao(b, CORES[NOMES[i]], 20)
		b.pressed.connect(func(): trocar_classe(i); pausar(false))
		g.add_child(b)
	# v2: testar o herói sozinho (liga/desliga os aliados a qualquer momento) e o boneco de treino
	var ht := HBoxContainer.new(); ht.add_theme_constant_override("separation", 10); v.add_child(ht)
	btn_aliados = Button.new(); btn_aliados.custom_minimum_size = Vector2(300, 56); estilo_botao(btn_aliados, Color(0.75, 0.85, 1.0), 21)
	btn_aliados.pressed.connect(func(): ligar_aliados(not aliados); pausar(false))
	ht.add_child(btn_aliados)
	btn_treino = Button.new(); btn_treino.custom_minimum_size = Vector2(300, 56); estilo_botao(btn_treino, Color(1.0, 0.8, 0.5), 21)
	btn_treino.pressed.connect(func(): ligar_treino(not treino_on); pausar(false))
	ht.add_child(btn_treino)
	textos_pausa()
	var hv := HBoxContainer.new(); hv.add_theme_constant_override("separation", 10); v.add_child(hv)
	var lv := rotulo("Volume", 20); hv.add_child(lv)
	var sl := HSlider.new(); sl.min_value = 0.0; sl.max_value = 1.0; sl.step = 0.05; sl.value = 0.8
	sl.custom_minimum_size = Vector2(260, 44); sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(x): AudioServer.set_bus_volume_db(0, linear_to_db(maxf(x, 0.001))); AudioServer.set_bus_mute(0, x <= 0.01))
	AudioServer.set_bus_volume_db(0, linear_to_db(0.8))
	hv.add_child(sl)
	var hq := HBoxContainer.new(); hq.add_theme_constant_override("separation", 10); v.add_child(hq)
	var bq := Button.new(); bq.custom_minimum_size = Vector2(196, 52); estilo_botao(bq, Color(0.7, 0.8, 0.95), 20)
	var txt_q := func(): bq.text = "Qualidade: " + ("baixa" if qualidade == 0 else "média")
	txt_q.call()
	bq.pressed.connect(func(): qualidade = 1 - qualidade; aplicar_qualidade(); txt_q.call())
	hq.add_child(bq)
	var bf := Button.new(); bf.custom_minimum_size = Vector2(196, 52); estilo_botao(bf, Color(0.7, 0.95, 0.7), 20)
	bf.text = "FPS: não"
	bf.pressed.connect(func(): mostrar_fps = not mostrar_fps; bf.text = "FPS: " + ("sim" if mostrar_fps else "não"))
	hq.add_child(bf)
	var br := Button.new(); br.text = "Recomeçar ondas"; br.custom_minimum_size = Vector2(196, 52); estilo_botao(br, Color(0.95, 0.6, 0.5), 20)
	br.pressed.connect(func(): ligar_treino(false); recomecar(1); pausar(false))
	hq.add_child(br)
	var bc := Button.new(); bc.text = "Continuar"; bc.custom_minimum_size = Vector2(300, 56); estilo_botao(bc, Color(0.98, 0.86, 0.6), 24)
	bc.pressed.connect(func(): pausar(false))
	bc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(bc)
	v.add_child(rotulo("Teclado: WASD anda · Shift corre · J ataque · K habilidade · Espaço esquiva · L passa o Prumo\nI resina · B bloqueio · 1-4 classe · T aliados · Y treino · Esc pausa", 15, Color(0.7, 0.72, 0.78)))
	pausa_ui.visible = false

func textos_pausa() -> void:
	if btn_aliados:
		btn_aliados.text = "Aliados: " + ("ligados" if aliados else "desligados (sozinho)")
	if btn_treino:
		btn_treino.text = "Inimigo de treino: " + ("ligado" if treino_on else "desligado")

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
	# título: toque num herói o escolhe (ele comemora); o jogo começa nos botões de modo
	if fase != "titulo":
		return
	Som.tocar("ui_navegar")
	sel_heroi = i
	ativo = i
	marcar_sel()
	var b = herois[i]
	b.rosto("alegria"); rosto_ate[b] = sf + 40
	b.impacto(0.8, 0.25)

func iniciar_modo(com_aliados: bool) -> void:
	if fase != "titulo":
		return
	aliados = com_aliados
	Som.tocar("ui_confirmar")
	ativo = sel_heroi
	var b = herois[ativo]
	b.rosto("alegria"); rosto_ate[b] = sf + 60
	b.impacto(1.0, 0.3)
	J.soco(0.04)
	fx.disparar("bencao", sf + 2, {"p": b.global_position + Vector3(0, 1.2, 0), "base": b.global_position, "aliados": [b], "R": 0.9, "dur": 70})
	print("TITULO modo %s heroi %s" % ["aliados" if com_aliados else "sozinho", b.nome])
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
	if not aliados:
		ligar_aliados(false, false)
	textos_pausa()
	Som.tocar_musica("tensao", 3.0)
	print("JOGO comecou %s %s" % [herois[ativo].nome, "com aliados" if aliados else "sozinho"])

func fora(b) -> bool:
	return b in herois and not aliados and b != heroi()

func em_campo() -> Array:
	return herois.filter(func(h_): return not fora(h_))

func esconder_heroi(b) -> void:
	caido.erase(b); rev.erase(b); esquiva.erase(b); preso_ate.erase(b)
	b.visible = false
	trilha[b] = [[0, Vector3(-40, 0, 40), 0.0]]; agenda[b] = []; kb[b] = []
	tocar(b, sf, "idle", 1.0, true)
	estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}

func mostrar_heroi(b, p: Vector3, yaw: float) -> void:
	b.visible = true
	trilha[b] = [[0, Vector3(p.x, 0, p.z), yaw]]; agenda[b] = []; kb[b] = []
	tocar(b, sf, "idle", 1.0, true)
	b.position = chao(p); b.rotation.y = yaw
	estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	vida_h[b] = maxf(float(vida_h[b]), float(HP_MAX[b.nome]) * 0.6)

func ligar_aliados(on: bool, aviso := true) -> void:
	# liga/desliga os 3 companheiros de IA; a vida dos inimigos vivos acompanha a escala
	var antes := escala_vida()
	aliados = on
	var j = heroi()
	var bas := Basis(Vector3.UP, j.rotation.y)
	var offs := [Vector3(1.3, 0, -1.0), Vector3(-1.3, 0, -1.0), Vector3(0.0, 0, -1.8)]
	var n := 0
	for b in herois:
		if b == j:
			continue
		if on:
			if not b.visible:
				mostrar_heroi(b, limitar(j.global_position + bas * offs[n]), j.rotation.y)
		else:
			esconder_heroi(b)
		n += 1
	if portador == null or fora(portador):
		portador = j
	var depois := escala_vida()
	for c in vivos():
		if c.nome != "treino":
			vida[c] = float(vida[c]) * depois / antes
			vida_max[c] = float(vida_max[c]) * depois / antes
	textos_pausa()
	print("ALIADOS ", "ligados" if on else "desligados")
	if aviso:
		hud.aviso("Aliados ligados" if on else "Sozinho", "os 3 companheiros de IA voltam" if on else "os companheiros saem: teste o herói sozinho", 1.8)

func ligar_treino(on: bool) -> void:
	# o boneco de treino: não ataca, mostra o dano de cada golpe, o total e o dano por segundo; as ondas param
	if on == treino_on:
		return
	treino_on = on
	var c = treino_boneco
	if on:
		for x in inimigos:
			if em_jogo.has(x) or morto.has(x):
				recolher(x)
		fila.clear(); projeteis.clear(); pocas.clear(); nuvens.clear()
		prox_onda = -1
		var j = heroi()
		var fw := Vector3(sin(j.rotation.y), 0, cos(j.rotation.y))
		var p: Vector3 = limitar(j.global_position + fw * 2.2)
		trilha[c] = [[0, Vector3(p.x, 0, p.z), yaw_para(p, j.global_position)]]; agenda[c] = []; kb[c] = []
		tocar(c, sf, "idle", 1.0, true)
		c.position = chao(p); c.visible = true
		vida[c] = 99999.0; vida_max[c] = 99999.0
		em_jogo[c] = true
		ia[c] = {"st": "persegue", "t0": sf, "cd": {}, "cd_geral": sf, "alvo": null, "furia": -1, "fase": 1, "firme": -1, "i": 0}
		estado[c] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
		treino_total = 0.0; treino_ultimo = 0.0; treino_golpes.clear()
		poeira_em(p, 8, 0.8)
		hud.aviso("Inimigo de treino", "não ataca · mostra o dano de cada golpe · as ondas param", 2.2)
	else:
		recolher(c)
		if fase == "jogo":
			recomecar(maxi(onda, 1))
	textos_pausa()
	print("TREINO ", "ligado" if on else "desligado")

func trocar_classe(i: int) -> void:
	if i == ativo:
		return
	var velho = heroi()
	ativo = i
	destino = null
	Som.tocar("ui_navegar")
	var b = herois[i]
	if not aliados:
		# sozinho: o novo herói entra no lugar do anterior
		var p: Vector3 = velho.global_position - kb_soma(velho)
		mostrar_heroi(b, p, velho.rotation.y)
		vida_h[b] = maxf(float(vida_h[b]), float(vida_h[velho]))
		if caido.has(velho):
			vida_h[b] = float(HP_MAX[b.nome]) * 0.5
		esconder_heroi(velho)
		portador = b
	b.rosto("alegria"); rosto_ate[b] = sf + 30
	b.impacto(0.8, 0.25)
	hud.aviso(NOME_UI[b.nome], PAPEL[b.nome], 1.4)

func recomecar(n: int) -> void:
	for c in inimigos:
		recolher(c)
	treino_on = false
	textos_pausa()
	fila.clear(); projeteis.clear(); pocas.clear(); nuvens.clear()
	for b in em_campo():
		levantar(b, 1.0, false)
	preso_ate.clear(); lento_ate.clear()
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
	if b in herois:
		# teia / agarrado: preso no lugar; piche e isca: lento
		if sf < int(preso_ate.get(b, -1)):
			parar(b)
			return
		if sf < int(lento_ate.get(b, -1)):
			vel *= float(lento_k.get(b, 1.0))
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
		if b in herois or elite(b):
			var ag := na_agua(b.position)
			if b in herois and b != heroi() and randf() < 0.5:
				return
			Som.tocar("passo_agua" if ag else "passo_pedra", b.global_position, 0.8 if not elite(b) else 1.3, {"volume_db": -4.0 if b != heroi() else 0.0})
			if ag and anim == "corre":
				respingo(b.global_position, 4, 0.35)

func parar(b) -> void:
	var st: Dictionary = estado[b]
	if st["acao"] == "anda" or st["acao"] == "corre" or st["acao"] == "anda_f2":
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
	return herois.filter(func(h): return not caido.has(h) and not fora(h))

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
						outro.flash(2); outro.impacto(0.6, 0.2); ferir(outro, 1.0 if b == heroi() else 0.5, b))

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
				empurrar(c, d, 0.3, 10, 1, 18, b)

func acertar(b, alvo, fc: Dictionary, e: Dictionary, nome: String, final: bool) -> void:
	if alvo == null or not em_jogo.has(alvo) or morto.has(alvo):
		J.tremer(0.05)
		return
	var nv := int(fc.get("nivel", 2 if final else 0))
	var ia_k := 0.5 if (b != heroi() and not auto) else 1.0     # aliado de IA: metade do dano
	var blind := blindado(alvo, nv)
	if not blind:
		assentar(alvo)
	reacao(b, alvo, fc, e, nome, final)
	var dir: Vector3 = alvo.global_position - b.global_position; dir.y = 0; dir = dir.normalized()
	var dano: float = [1.0, 2.0, 3.0][nv] * ia_k
	var d: Dictionary = ia.get(alvo, {})
	var fa := Vector3(sin(alvo.rotation.y), 0, cos(alvo.rotation.y))
	var de_frente: bool = fa.dot(-dir) > 0.5
	if d.get("st", "") == "guarda" and de_frente:
		# guarda alta do Guarda: de frente o golpe quase não entra ("bloqueou"); flanquear quebra
		dano *= 0.15
		hud.numero(alvo.global_position + Vector3(0, 1.9, 0), "bloqueou", Color(0.8, 0.85, 0.95), 22)
		agenda[alvo] = []
		tocar(alvo, sf, "guarda_choque", 1.0)
		tocar(alvo, sf + 22, "guarda_alta", 1.0, true)
		Som.tocar("guarda_bloqueio", alvo.global_position + Vector3(0, 0.8, 0), 1.0)
		kb[b].append([sf, -dir * 0.2, 8])
	elif elite(alvo) and not de_frente and fa.dot(dir) > 0.3:
		dano *= 1.5      # pelas costas: o ponto fraco do elite
		if d.get("st", "") == "guarda":
			hud.numero(alvo.global_position + Vector3(0, 2.0, 0), "guarda quebrada!", Color(1.0, 0.85, 0.4), 24)
			d["st"] = "persegue"; d["guarda_cd"] = sf + 240
			blind = false
			nv = 2
	# knockback, dano e atordoamento proporcionais ao nível do golpe (leve curto, médio, pesado longo)
	var kbm := float(fc.get("kb_m", 0.7 if final else 0.25)) * float(FI[alvo.nome]["kb"]) * (0.6 if ia_k < 1.0 else 1.0)
	kb[alvo].append([sf, dir * kbm, [6, 10, 16][nv]])
	ferir(alvo, dano, b)
	if b == heroi():
		alvo_jog = alvo
	var st_: int = int(fc.get("atordoa", 30 if final else 18))
	if d.get("st", "") != "guarda":
		atordoar(alvo, st_, b)
	if b == heroi() and nv >= 2:
		hud.numero(alvo.global_position + Vector3(0, float(FI[alvo.nome]["alt"]) + 0.15, 0), "!", Color(1.0, 0.85, 0.5), 26)

func reacao(b, alvo, fc: Dictionary, e: Dictionary, nome: String, final: bool) -> void:
	# v2: só o juice do contato (a animação de reação do inimigo é escolhida em atordoar, pelo peso do golpe)
	var dir: Vector3 = (alvo.global_position - b.global_position); dir.y = 0; dir = dir.normalized()
	var pcont: Vector3 = alvo.global_position + Vector3(0, 0.55, 0)
	if nome.begins_with("espada"):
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
		var cm: Vector3 = b.osso_global("maca_cabeca") * Vector3(0, 0.06, 0)
		pcont = ponto_na_lamina(b, "maca_cabeca", -0.04, 0.12, alvo, 0.3)
		e["p"] = cm
		var pc_ := cm; pc_.y = h(pc_.x, pc_.z); e["ponta_c"] = pc_
	elif nome == "escudo":
		pcont = b.osso_global("escudo").origin + dir * 0.12
	J.golpe(fc, pcont, dir if not final else (dir + Vector3.DOWN).normalized(), alvo, b, nome)
	alvo.reagir(dir, 0.6 + 1.2 * float(fc.get("tremor", 0.3)))
	b.rosto("grito"); rosto_ate[b] = sf + (12 if not final else 22)
	if nome.begins_with("espada") or nome == "escudo":
		poeira_em(alvo.global_position, 2 if not final else 4, 0.5 if not final else 0.8)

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
	cd_hab[b] = sf + int(float(HAB_CD[b.nome]) * (1.0 if (b == heroi() or auto) else 1.6))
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
				atordoar(a2, 60, b)
				for c in vivos():
					if c != a2 and dist2(c, b) < 1.8 and (c.global_position - b.global_position).normalized().dot(fw) > 0.1:
						var d: Vector3 = (c.global_position - b.global_position); d.y = 0; d = d.normalized()
						empurrar(c, d, 0.9, 12, 1, 40, b))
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
			for h_ in em_campo():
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
						empurrar(c, d, 0.8, 14, 1, 60, b))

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
			tremelica[c] = [sf, sf + 36]
			ferir(c, 2.0 * (1.0 if (b == heroi() or auto) else 0.5), b)
			atordoar(c, 50, b)
		# a Corrente também corre por quem está na água: o Visgo isola (a resina acende), sem ele o aliado sofre
		if agua:
			for h_ in em_campo():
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
		for h_ in em_campo():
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
	if sf < int(preso_ate.get(b, -1)):
		hud.numero(b.global_position + Vector3(0, 1.4, 0), "soltou!", Color(0.8, 0.95, 1.0), 20)
	preso_ate.erase(b)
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
				empurrar(c, d, 0.9, 14, 1, 40, para_h))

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

# ------------------------------------------------------------------ inimigos (v2: chibi, IA por papel)
func elite(c) -> bool:
	return bool(FI.get(c.nome, {}).get("elite", false))

func fmt(n: float) -> String:
	return str(int(round(n))) if absf(n - round(n)) < 0.05 else "%.1f" % n

func escala_vida() -> float:
	# vida dos inimigos escalada pelos heróis EM CAMPO (1 sozinho = ficha; 4 = 2,35x)
	return 0.55 + 0.45 * float(em_campo().size())

func ferir(c, n: float, fonte = null) -> void:
	if not vida.has(c) or morto.has(c) or not em_jogo.has(c):
		return
	var d: Dictionary = ia.get(c, {})
	if d.get("st", "") == "urro" and s - float(d["t0"]) < 120.0:
		hud.numero(c.global_position + Vector3(0, float(FI[c.nome]["alt"]), 0), "imune", Color(0.9, 0.6, 0.8), 22)
		return
	if c.nome == "treino":
		treino_registrar(c, n, fonte)
		return
	vida[c] = float(vida[c]) - n
	var cor := Color(1.0, 0.95, 0.85) if n < 1.5 else Color(1.0, 0.78, 0.35)
	if fonte != null and fonte != heroi():
		cor = Color(0.75, 0.8, 0.9)      # golpe de aliado (IA): número menor e frio
	hud.numero(c.global_position + Vector3(0, float(FI[c.nome]["alt"]), 0), fmt(n), cor, int(22 + 5 * n) if fonte == null or fonte == heroi() else 18)
	if float(vida[c]) <= 0.0:
		morrer(c)
		return
	if c.nome == "carrasco" and int(d.get("fase", 1)) == 1 and float(vida[c]) < float(vida_max[c]) * 0.5:
		urro_carrasco(c)
		return
	if randf() < 0.3:
		Som.tocar("ouvidor_dor", c.global_position, 0.7, {"volume_db": -8.0, "pitch": PITCH_VOZ.get(c.nome, 1.0)})

func treino_registrar(c, n: float, fonte) -> void:
	if fonte != null and fonte != heroi():
		return
	treino_total += n
	treino_golpes.append([sf, n])
	treino_ultimo = n
	hud.numero(c.global_position + Vector3(0, 1.6, 0), fmt(n), Color(1.0, 0.88, 0.5) if n < 2.5 else Color(1.0, 0.6, 0.3), int(24 + 6 * n))

func blindado(c, nv: int) -> bool:
	# hiper-armadura: golpe leve não interrompe ataque nem telegrafia; elite segura até o médio
	if not ia.has(c) or c.nome == "treino":
		return false
	var d: Dictionary = ia[c]
	var st: String = d["st"]
	if st == "urro" or st == "guarda":
		return true
	if st == "ataca":
		return elite(c) or nv < 2
	if st == "tele":
		return nv == 0 or (elite(c) and nv < 2)
	return false

func empurrar(c, d: Vector3, m: float, q: int, dano: int, stun: int, fonte = null) -> void:
	# reação secundária (quem estava em volta do golpe): flash, achata, empurra, anima o dano
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1)
	c.flash(2); c.impacto(1.0, 0.3)
	var ia_k := 0.5 if (fonte != null and fonte != heroi() and not auto) else 1.0
	kb[c].append([sf, d * m * float(FI[c.nome]["kb"]) * (0.6 if ia_k < 1.0 else 1.0), q])
	ferir(c, float(dano) * ia_k, fonte)
	atordoar(c, stun, fonte)

func pose_em(b, t: float) -> void:
	if agenda[b].is_empty():
		tocar(b, int(t), "idle", 1.0, true)
	super.pose_em(b, t)

func anim_idle(c) -> String:
	return "idle_f2" if c.nome == "carrasco" and int(ia.get(c, {}).get("fase", 1)) == 2 else "idle"

func anim_anda(c, correr: bool) -> String:
	if c.nome == "carrasco" and int(ia.get(c, {}).get("fase", 1)) == 2:
		return "corre" if correr else "anda_f2"
	return "corre" if correr else "anda"

func voltar(c) -> void:
	var d: Dictionary = ia[c]
	d["st"] = "persegue"; d["t0"] = sf
	estado[c]["acao"] = ""
	assentar(c)
	tocar(c, sf, anim_idle(c), 1.0, true)

func atordoar(c, q: int, fonte = null) -> void:
	# reação do inimigo pelo peso do golpe: leve -> 'dano' (24 q), médio -> 'dano_forte' (44 q, recuo),
	# pesado -> 'atordoado' em laço (q quadros). Depois de uma reação forte, 50 q de firmeza (sem travar em cadeia).
	if not ia.has(c) or morto.has(c):
		return
	var d: Dictionary = ia[c]
	if d["st"] in ["surge", "morto"]:
		return
	if fonte != null and fonte != heroi() and not auto:
		q = int(q * 0.6)
	var nv := 0 if q < 20 else (1 if q < 45 else 2)
	var n: String = c.nome
	if n == "lanterneiro" and d["st"] == "pulso" and nv >= 1:
		nv = 2; q = 90        # o ponto fraco: golpe firme na isca cancela o pulso e atordoa
	if blindado(c, nv):
		return
	if elite(c):
		nv = mini(nv, 1)
		if n == "carrasco" and q >= 55 and d["st"] != "ataca":
			nv = 2; q = 70       # só a pancada de escudo e a Bênção derrubam o Carrasco
	if sf < int(d.get("firme", -1)) and nv >= 1:
		nv = 0
	var anim: String = ["dano", "dano_forte", "atordoado"][nv]
	var dur: int = [22, 44, maxi(q, 50)][nv]
	if n == "treino":
		anim = ["dano", "dano_forte", "dano_forte"][nv]
		dur = [22, 44, 44][nv]
	assentar(c)
	tocar(c, sf, anim, 1.0, nv == 2)
	d["st"] = "dano"; d["t0"] = sf; d["dur"] = dur
	if nv >= 1:
		d["firme"] = sf + dur + 50
		if n != "treino":
			hud.numero(c.global_position + Vector3(0, float(FI[n]["alt"]) + 0.35, 0), "atordoado" if nv == 2 else "", Color(1.0, 0.9, 0.5), 18)
	estado[c]["acao"] = "dano"

func morrer(c) -> void:
	var n: String = c.nome
	abates += 1
	var d: Dictionary = ia[c]
	print("MORTE %s onda %d q%d (vida max %.1f)" % [n, onda, sf, float(vida_max.get(c, 0.0))])
	d["st"] = "morto"
	assentar(c)
	var fw: Vector3 = (c.global_position - heroi().global_position); fw.y = 0; fw = fw.normalized() if fw.length() > 0.01 else Vector3(0, 0, 1)
	var anim := "morte" if randf() < 0.5 else "morte2"
	var fm := ficha(c, anim)
	var chao_q: int = int(fm.get("chao", 22))
	match n:
		"guarda":
			anim = "desmonta"
			chao_q = 27
			tocar(c, sf, "desmonta", 1.0)
			c.soltar_peca("elmo", "elmo", fw * 1.6 + Vector3(0, 4.6, 0) + fw.cross(Vector3.UP) * 0.8, 11.0)
			contato(sf + 21, func():
				c.soltar_peca("ombreira", "ombreira.L", fw * 0.6 + Vector3(0, 1.2, 0) - fw.cross(Vector3.UP) * 0.9, 5.0)
				J.tremer(0.25, Vector3.DOWN); J.choque_cenario(c.global_position, 0.5, 2.5)
				Som.tocar("osso_quebra", c.global_position, 1.2)
				poeira_em(c.global_position, 8, 0.9))
			Som.tocar("elite_rugido", c.global_position, 1.2, {"pitch": 0.8})
			hud.aviso("Guarda Afundado caiu!", "", 1.6)
		"brotado":
			tocar(c, sf, anim, 1.0)
			var fx_q: int = int(fm.get("explode", 49))
			d["estouro"] = sf + fx_q
			d["estouro_t0"] = sf + int((fm.get("telegrafa", [0, fx_q]) as Array)[0])
			chao_q = fx_q + 2
			Som.tocar("criatura_grunhido", c.global_position, 0.9, {"pitch": 0.7})
			contato(sf + fx_q, func(): estouro(c))
		"carrasco":
			tocar(c, sf, anim, 1.0)
			Som.tocar("carrasco_urro", c.global_position, 1.0, {"pitch": 1.15})
			hud.aviso("O Carrasco de Thessimor caiu!", "o mini-chefe foi derrotado", 2.6)
			J.lento = maxf(J.lento, 90.0); J.soco(0.06); J.tremer(0.5, Vector3.DOWN)
			contato(sf + chao_q, func():
				Som.tocar("aterrissagem_pesada", c.global_position, 1.3)
				poeira_em(c.global_position, 14, 1.2); J.tremer(0.4, Vector3.DOWN))
		_:
			tocar(c, sf, anim, 1.0)
			Som.tocar("ouvidor_morte", c.global_position, 1.0, {"pitch": PITCH_VOZ.get(n, 1.0)})
			contato(sf + chao_q, func(): poeira_em(c.global_position, 4, 0.5))
	# a morte toca até o chão e só então desfaz em tinta
	var f_fx: int = sf + chao_q + 10
	fx.disparar("morte", f_fx, {"alvo": c, "altura": float(FI[n]["alt"]) + 0.2, "dissolve": 36, "sem_pulo": true, "dur": 150})
	morto[c] = f_fx + 52
	# o último da onda: câmera lenta curta e soco
	if vivos().is_empty() and fila.is_empty():
		J.lento = maxf(J.lento, 70.0)
		J.soco(0.05)

func estouro(c) -> void:
	# o Brotado incha e estoura: fere heróis E inimigos em 1,6 m (cadeia com outros Brotados)
	var p: Vector3 = c.global_position
	J.golpe({"tremor": 0.45, "hitstop": 5, "zoom": 0.03, "peso": "pesado"}, p + Vector3(0, 0.5, 0), Vector3.DOWN, null, c, "estouro")
	Som.tocar("brotado_estouro", p, 1.2)
	poeira_em(p, 12, 1.1)
	nuvens.append({"p": p + Vector3(0, 0.1, 0), "R": 1.4, "f0": sf, "f1": sf + 70, "dano": 0.0, "estouro": true})
	for b in de_pe():
		var dv: Vector3 = b.global_position - p; dv.y = 0
		if dv.length() < 1.6:
			dano_heroi(b, 2.0, dv.normalized(), "estouro")
			if not caido.has(b):
				kb[b].append([sf, dv.normalized() * 0.7, 14])
	for o in vivos():
		if o == c or o.nome == "treino":
			continue
		var dv2: Vector3 = o.global_position - p; dv2.y = 0
		if dv2.length() < 1.6:
			o.flash(2); o.impacto(1.0, 0.3)
			kb[o].append([sf, dv2.normalized() * 0.6 * float(FI[o.nome]["kb"]), 12])
			ferir(o, 2.0)
			atordoar(o, 40)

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
	if ia.has(c):
		ia[c]["st"] = "fora"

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
		for h_ in em_campo():
			dmin = minf(dmin, Vector2(h_.global_position.x - p.x, h_.global_position.z - p.z).length())
		if dmin > md:
			md = dmin; melhor = p
	var p: Vector3 = melhor + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
	var alvo = mais_perto(p, de_pe())
	var yaw := yaw_para(p, alvo.global_position) if alvo != null else 0.0
	trilha[c] = [[0, p, yaw]]; agenda[c] = []; kb[c] = []
	var surge_q := 44
	if tp == "afogado":
		tocar(c, sf, "surge", 1.0); surge_q = 52
	elif tp == "carrasco":
		tocar(c, sf, "telegrafa", 0.5); surge_q = 80
	else:
		tocar(c, sf, "telegrafa", 0.7)
	c.position = chao(p); c.rotation.y = yaw
	var fi: Dictionary = FI[tp]
	var hp: float = float(fi["vida"]) * escala_vida() + float(fi["onda"]) * maxf(float(onda - 1), 0.0)
	vida[c] = hp
	vida_max[c] = hp
	em_jogo[c] = true
	c.visible = true
	var cds := {}
	for a in GOLPES.get(tp, {}):
		cds[a] = sf + 60 + randi() % 90
	ia[c] = {"st": "surge", "t0": sf, "dur": surge_q, "cd": cds, "cd_geral": sf + 50, "alvo": alvo, "furia": -1, "pulso": sf + 240 + randi() % 120,
		"fase": 1, "foge_n": 0, "guarda_cd": sf + 120, "firme": -1, "i": inimigos.find(c)}
	estado[c] = {"acao": "surge", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	c.todos("emis_k", 1.0)
	poeira_em(p, 8, 0.8)
	respingo(p, 6, 0.6)
	J.choque_cenario(chao(p), 0.4, 2.2)
	match tp:
		"afogado": Som.tocar("criatura_grunhido", p, 0.9)
		"lanterneiro": Som.tocar("bocalume_gorgolejo", p, 1.0)
		"aranha": Som.tocar("aranha_chiado", p, 1.0)
		"cultista": Som.tocar("bocalume_gorgolejo", p, 0.9, {"pitch": 0.75})
		"brotado": Som.tocar("floracao", p, 0.8, {"pitch": 0.6})
		"guarda":
			Som.tocar("chefe_rugido", p, 1.3)
			hud.aviso("O Guarda Afundado", "elite blindado: ataque pelas costas e esquive da pancada", 2.4)
			J.tremer(0.35, Vector3.DOWN)
		"carrasco":
			Som.tocar("carrasco_urro", p, 1.0, {"pitch": 1.1})
			hud.aviso("O Carrasco de Thessimor", "mini-chefe: puna depois do golpe cravado e do giro", 2.8)
			J.tremer(0.45, Vector3.DOWN); J.soco(0.04)
	return true

# ---- IA: máquina de estados por papel
func pode(c, atk: String) -> bool:
	var d: Dictionary = ia[c]
	return sf >= int(d["cd"].get(atk, 0)) and sf >= int(d["cd_geral"])

func ir(c, p: Vector3, correr: bool, giro := 0.2) -> void:
	var d: Dictionary = ia[c]
	var dv: Vector3 = p - c.global_position; dv.y = 0
	if dv.length() < 0.05:
		parar_i(c); return
	var fi: Dictionary = FI[c.nome]
	var furia: bool = sf < int(d["furia"])
	var v: float = float(fi["corre"] if correr else fi["vel"]) * (1.45 if furia else 1.0)
	if c.nome == "carrasco" and int(d["fase"]) == 2:
		v *= 1.2
	andar(c, (dv.normalized() + separacao(c)).normalized(), v, anim_anda(c, correr), giro)

func parar_i(c) -> void:
	var st: Dictionary = estado[c]
	if st["acao"] in ["anda", "corre", "anda_f2"]:
		assentar(c)
		tocar(c, sf, anim_idle(c), 1.0, true)
		estado[c] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}

func ficar(c, alvo) -> void:
	parar_i(c)
	if alvo != null:
		virar_suave(c, alvo.global_position)

func alvo_de(c):
	var hs := de_pe()
	if hs.is_empty():
		return null
	var d: Dictionary = ia[c]
	var a = d.get("alvo")
	if a == null or caido.has(a) or fora(a) or int(sf + int(d["i"]) * 7) % 90 == 0:
		if c.nome in ["guarda", "carrasco"] and not caido.has(heroi()):
			a = heroi()
		elif c.nome == "aranha":
			# prefere quem está preso na teia; senão o mais perto
			a = null
			for h_ in hs:
				if sf < int(preso_ate.get(h_, -1)):
					a = h_
			if a == null:
				a = mais_perto(c.global_position, hs)
		else:
			a = mais_perto(c.global_position, hs)
		d["alvo"] = a
	return a

func frente_n(c, R: float, cone := 0.2) -> int:
	var fw := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
	var n := 0
	for b in de_pe():
		var dv: Vector3 = b.global_position - c.global_position; dv.y = 0
		if dv.length() < R and dv.normalized().dot(fw) > cone:
			n += 1
	return n

func ia_inimigo(c) -> void:
	var d: Dictionary = ia[c]
	var st: String = d["st"]
	var n: String = c.nome
	var k := s - float(d["t0"])
	if st == "morto" or st == "fora":
		return
	if n == "treino":
		if st == "dano" and k >= float(d["dur"]):
			voltar(c)
		if st == "persegue" and is_instance_valid(heroi()):
			virar_suave(c, heroi().global_position)
		return
	var furia: bool = sf < int(d["furia"])
	if st != "tele":
		var ek := 1.0
		if furia:
			ek = 2.6 + sin(t_real * 0.5)
		elif n == "carrasco" and int(d["fase"]) == 2:
			ek = 2.0 + 0.4 * sin(t_real * 0.2)
		c.todos("emis_k", ek)
	match st:
		"surge":
			if k >= float(d["dur"]):
				voltar(c)
		"dano":
			if k >= float(d["dur"]):
				voltar(c)
		"urro":
			if k >= 150.0:
				d["fase"] = 2
				voltar(c)
		"foge":
			if k >= 42.0:
				voltar(c)
		"guarda":
			var alvo = alvo_de(c)
			if alvo == null:
				voltar(c); return
			# gira devagar (90°/s): flanquear funciona
			var y: float = c.rotation.y
			var alvo_y := yaw_para(c.global_position, alvo.global_position)
			var dy := wrapf(alvo_y - y, -PI, PI)
			if trilha[c].size() == 1:
				trilha[c][0][2] = y + clampf(dy, -0.026 * ds, 0.026 * ds)
			if k >= float(d["dur"]) or (dist2(c, alvo) < 1.6 and pode(c, "ataque") and k > 30.0):
				d["guarda_cd"] = sf + 200 + randi() % 120
				voltar(c)
		"pulso":
			var dur := 76.0
			fx.marca_externa(200000 + c.get_instance_id() % 100000, "pulso", chao(c.global_position), 3.6, 6, {"prog": eo(k / 36.0), "idade": 0.0, "cor": Color(0.94, 0.24, 0.62)})
			if int(k) == 36:
				Som.tocar("lanterneiro_pulso", c.global_position, 1.0)
				J.choque_cenario(c.global_position, 0.6, 3.5)
				for o in vivos():
					if o != c and o.nome != "treino" and dist2(o, c) < 3.6:
						vida[o] = minf(float(vida[o]) + 3.0, float(vida_max[o]) * 1.2)
						ia[o]["furia"] = sf + 300
						o.flash(2); o.impacto(0.6, 0.2)
						hud.numero(o.global_position + Vector3(0, float(FI[o.nome]["alt"]), 0), "fúria +3", Color(0.95, 0.35, 0.7), 22)
			if k >= dur:
				d["pulso"] = sf + 360 + randi() % 120
				voltar(c)
		"tele":
			tele_passo(c, d, k)
		"ataca":
			var cs: Array = d["contatos"]
			while int(d["feitos"]) < cs.size() and sf >= int(cs[int(d["feitos"])]):
				golpe_inimigo(c, String(d["atk"]), int(d["feitos"]))
				d["feitos"] = int(d["feitos"]) + 1
			if sf >= int(d["fim"]):
				var g: Dictionary = GOLPES[n][d["atk"]]
				var cd: Array = g["cd"]
				var mult := 0.7 if (n == "carrasco" and int(d["fase"]) == 2) else 1.0
				d["cd"][d["atk"]] = sf + int(float(randi_range(int(cd[0]), int(cd[1]))) * mult)
				d["cd_geral"] = sf + 24 + randi() % 30
				if n == "aranha" and d["atk"] == "ataque":
					d["recua_ate"] = sf + 120
				voltar(c)
		"persegue":
			cerebro(c, d)

func cerebro(c, d: Dictionary) -> void:
	var alvo = alvo_de(c)
	if alvo == null:
		parar_i(c); return
	var n: String = c.nome
	var dv: Vector3 = alvo.global_position - c.global_position; dv.y = 0
	var L := dv.length()
	var dir := dv.normalized() if L > 0.01 else Vector3(0, 0, 1)
	match n:
		"afogado":
			if L <= 1.1:
				ficar(c, alvo)
				if absf(wrapf(yaw_para(c.global_position, alvo.global_position) - c.rotation.y, -PI, PI)) < 0.6:
					var de_costas: bool = Vector3(sin(alvo.rotation.y), 0, cos(alvo.rotation.y)).dot(-dir) < 0.0
					if pode(c, "ataque2") and (de_costas or estado[alvo]["acao"] == "") and randf() < 0.4:
						iniciar_golpe(c, "ataque2", alvo)
					elif pode(c, "ataque"):
						iniciar_golpe(c, "ataque", alvo)
				return
			# bando: no máximo 2 atacando o mesmo herói; os outros rondam num anel de 1,8 m
			var atacando := 0
			for o in vivos():
				if o != c and ia.has(o) and ia[o].get("alvo") == alvo and ia[o]["st"] in ["tele", "ataca"]:
					atacando += 1
			if atacando >= 2 and L < 3.4:
				var ang: float = float(d["i"]) * 2.39 + t_real * 0.004
				var anel: Vector3 = alvo.global_position + Vector3(cos(ang), 0, sin(ang)) * 1.9
				if c.global_position.distance_to(anel) > 0.4:
					ir(c, anel, false)
				else:
					ficar(c, alvo)
				return
			ir(c, alvo.global_position, L > 4.5)
		"lanterneiro":
			if sf >= int(d["pulso"]):
				var perto := 0
				for o in vivos():
					if o != c and o.nome != "treino" and dist2(o, c) < 3.6:
						perto += 1
				if perto >= 2:
					d["st"] = "pulso"; d["t0"] = sf
					assentar(c)
					tocar(c, sf, "pulso", 1.0)
					estado[c]["acao"] = "pulso"
					Som.tocar("bocalume_gorgolejo", c.global_position, 1.0)
					return
			if L < 1.3 and pode(c, "ataque"):
				ficar(c, alvo); iniciar_golpe(c, "ataque", alvo); return
			if pode(c, "ataque2") and L < 3.8 and L > 1.8:
				ficar(c, alvo); iniciar_golpe(c, "ataque2", alvo); return
			# fica a ~5 m, atrás do aliado mais perto
			var aliado = null; var md := 1e9
			for o in vivos():
				if o != c and o.nome not in ["treino", "lanterneiro"]:
					var dd: float = dist2(o, c)
					if dd < md:
						md = dd; aliado = o
			var quer: Vector3 = alvo.global_position - dir * 5.0
			if aliado != null:
				var da: Vector3 = aliado.global_position - alvo.global_position; da.y = 0
				quer = aliado.global_position + da.normalized() * 1.6
			if c.global_position.distance_to(quer) > 0.8:
				ir(c, limitar(quer), c.global_position.distance_to(quer) > 4.0)
			else:
				ficar(c, alvo)
		"aranha":
			var preso: bool = sf < int(preso_ate.get(alvo, -1))
			if (L < 1.7 or (preso and L < 2.1)) and pode(c, "ataque"):
				ficar(c, alvo); iniciar_golpe(c, "ataque", alvo); return
			if preso:
				ir(c, alvo.global_position, true); return
			if pode(c, "ataque2") and L < 6.0 and L > 2.4:
				ficar(c, alvo); iniciar_golpe(c, "ataque2", alvo); return
			# ronda a 4,5 m em zigue-zague (recua mais depois do bote)
			var R := 5.5 if sf < int(d.get("recua_ate", -1)) else 4.2
			var lado := Vector3(-dir.z, 0, dir.x) * sin(t_real * 0.03 + float(d["i"])) * 1.6
			var quer2: Vector3 = limitar(alvo.global_position - dir * R + lado)
			if c.global_position.distance_to(quer2) > 0.5:
				ir(c, quer2, true, 0.3)
			else:
				ficar(c, alvo)
		"cultista":
			if L > 4.0:
				d["foge_n"] = 0
			if L < 2.4 and int(d["foge_n"]) < 2:
				d["foge_n"] = int(d["foge_n"]) + 1
				d["st"] = "foge"; d["t0"] = sf
				assentar(c, yaw_para(c.global_position, alvo.global_position))
				tocar(c, sf, "foge", 1.0)
				var atras: Vector3 = limitar(c.global_position - dir * 1.0)
				mover(c, sf + 30, Vector3(atras.x, 0, atras.z), yaw_para(c.global_position, alvo.global_position))
				estado[c]["acao"] = "foge"
				Som.tocar("cultista_foge", c.global_position, 0.8)
				return
			if L < 1.3 and pode(c, "ataque2"):
				ficar(c, alvo); iniciar_golpe(c, "ataque2", alvo); return
			if L <= 7.0 and L >= 2.4 and pode(c, "ataque"):
				var cuspindo := 0
				for o in vivos():
					if o != c and o.nome == "cultista" and ia[o]["st"] == "tele" and ia[o].get("alvo") == alvo:
						cuspindo += 1
				if cuspindo < 2:
					ficar(c, alvo); iniciar_golpe(c, "ataque", alvo); return
			if L < 4.6:
				ir(c, limitar(c.global_position - dir * 1.5), false)
			elif L > 6.8:
				ir(c, alvo.global_position, L > 9.0)
			else:
				ficar(c, alvo)
		"brotado":
			var pouca: bool = float(vida[c]) < float(vida_max[c]) * 0.3
			if L < 1.15:
				ficar(c, alvo)
				if pode(c, "ataque2") and (frente_n(c, 1.8) >= 2 or randf() < 0.3):
					iniciar_golpe(c, "ataque2", alvo)
				elif pode(c, "ataque"):
					iniciar_golpe(c, "ataque", alvo)
				return
			if L < 1.8 and pode(c, "ataque2"):
				ficar(c, alvo); iniciar_golpe(c, "ataque2", alvo); return
			# anda até o meio do grupo de heróis (a bomba lenta)
			var centro := Vector3.ZERO
			var hs := de_pe()
			for h_ in hs:
				centro += h_.global_position
			centro /= float(hs.size())
			ir(c, centro.lerp(alvo.global_position, 0.5), pouca)
		"guarda":
			if L < 3.2 and L > 1.7 and sf >= int(d["guarda_cd"]):
				d["st"] = "guarda"; d["t0"] = sf; d["dur"] = 90 + randi() % 60
				assentar(c)
				tocar(c, sf, "guarda_alta", 1.0, true)
				estado[c]["acao"] = "guarda"
				return
			if L <= 1.7:
				ficar(c, alvo)
				if frente_n(c, 1.9, -0.17) >= 2 and pode(c, "ataque2"):
					iniciar_golpe(c, "ataque2", alvo)
				elif pode(c, "ataque"):
					iniciar_golpe(c, "ataque", alvo)
				return
			ir(c, alvo.global_position, L > 6.0)
		"carrasco":
			var f2: bool = int(d["fase"]) == 2
			if f2 and pode(c, "ataque3") and L > 2.6 and L < 6.0:
				ficar(c, alvo); iniciar_golpe(c, "ataque3", alvo); return
			if L < 1.9:
				ficar(c, alvo)
				var n_perto := 0
				for b in de_pe():
					if dist2(b, c) < 1.9:
						n_perto += 1
				if pode(c, "ataque2") and (n_perto >= 2 or randf() < 0.3):
					iniciar_golpe(c, "ataque2", alvo)
				elif pode(c, "ataque"):
					iniciar_golpe(c, "ataque", alvo)
				return
			ir(c, alvo.global_position, L > 5.0)

func urro_carrasco(c) -> void:
	# fase 2: urro de transição (invulnerável 120 q, empurra 2,6 m), o machado acende e entra o salto
	var d: Dictionary = ia[c]
	d["st"] = "urro"; d["t0"] = sf; d["fase"] = 1
	assentar(c)
	tocar(c, sf, "urro_fase2", 1.0)
	estado[c]["acao"] = "urro"
	hud.aviso("O Carrasco se enfurece!", "fase 2: o machado acende · cuidado com o salto", 2.4)
	contato(sf + 74, func():
		if morto.has(c):
			return
		Som.tocar("carrasco_urro", c.global_position, 1.2)
		J.golpe({"tremor": 0.55, "hitstop": 6, "zoom": 0.04, "peso": "pesado", "camera_lenta": 10}, c.global_position + Vector3(0, 1.0, 0), Vector3.DOWN, null, c, "urro")
		J.choque_cenario(c.global_position, 0.9, 5.0)
		poeira_em(c.global_position, 16, 1.3)
		nuvens.append({"p": c.global_position + Vector3(0, 0.1, 0), "R": 2.6, "f0": sf, "f1": sf + 40, "dano": 0.0, "estouro": true, "cor": Fx.MAGENTA})
		for b in de_pe():
			var dv: Vector3 = b.global_position - c.global_position; dv.y = 0
			if dv.length() < 2.6:
				kb[b].append([sf, dv.normalized() * 1.4, 18])
				b.reagir(dv.normalized(), 1.0)
				b.rosto("dor"); rosto_ate[b] = sf + 20)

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
		var r := 1.1 if not (elite(x) or elite(c)) else 1.6
		if L < r and L > 0.01:
			o += d / L * (r - L) * 1.6
	return o

func iniciar_golpe(c, atk: String, alvo) -> void:
	var d: Dictionary = ia[c]
	var n: String = c.nome
	var g: Dictionary = GOLPES[n][atk]
	d["st"] = "tele"; d["t0"] = sf; d["alvo"] = alvo; d["atk"] = atk
	d["mira"] = alvo.global_position if alvo != null else c.global_position
	var tele_anim: String = g["tele"]
	# telegrafia legível: o clipe de carga esticado (elites mais devagar); fúria e fase 2 encurtam
	var vel: float = float(TELE_VEL.get(n, 0.8))
	if sf < int(d["furia"]):
		vel *= 1.4
	if n == "carrasco" and int(d["fase"]) == 2:
		vel *= 1.25
	d["tele"] = maxf(c.dur(tele_anim) * 60.0 / vel, 18.0)
	assentar(c)
	tocar(c, sf, tele_anim, vel)
	estado[c]["acao"] = "tele"
	match n:
		"guarda": Som.tocar("elite_rugido", c.global_position, 1.0)
		"carrasco": Som.tocar("elite_rugido", c.global_position, 1.1, {"pitch": 0.7})
		"aranha": Som.tocar("aranha_chiado", c.global_position, 0.8)
		"lanterneiro":
			if atk == "ataque2":
				Som.tocar("lanterneiro_isca", c.global_position, 1.0)
		"cultista": Som.tocar("bocalume_gorgolejo", c.global_position, 0.8, {"pitch": 0.7, "volume_db": -3.0})
		"brotado":
			if atk == "ataque2":
				Som.tocar("floracao", c.global_position, 0.6, {"pitch": 0.5, "volume_db": -6.0})
		_:
			if randf() < 0.6:
				Som.tocar("criatura_grunhido", c.global_position, 0.8, {"volume_db": -3.0})

func tele_passo(c, d: Dictionary, k: float) -> void:
	var alvo = d["alvo"]
	var atk: String = d["atk"]
	var g: Dictionary = GOLPES[c.nome][atk]
	var forma: String = g["forma"]
	if alvo != null and not caido.has(alvo) and k < float(d["tele"]) * (0.5 if elite(c) else 0.7):
		virar_suave(c, alvo.global_position)
		if forma in ["piche", "teia", "salto"]:
			d["mira"] = alvo.global_position
	if k < float(d["tele"]):
		return
	# fim da carga: o golpe
	var n: String = c.nome
	d["st"] = "ataca"; d["t0"] = sf
	var fc := ficha(c, atk)
	var av: float = float(fc.get("avanco", 0.0))
	if forma == "salto" and alvo != null:
		# o salto cai na marca (a distância do pulo vem da animação; a cena ajusta o alcance)
		var dm: Vector3 = d["mira"] - c.global_position; dm.y = 0
		av = clampf(dm.length(), 1.0, 3.2)
		var yaw := atan2(dm.x, dm.z)
		assentar(c, yaw)
		c.rotation.y = yaw
	else:
		assentar(c)
	var rec: Array = fc.get("recuperacao", [0, int(c.dur(atk) * 60.0)])
	var fim: int = sf + maxi(int(rec[1]), int(c.dur(atk) * 60.0) - 2)
	tocar(c, sf, atk, 1.0, false, av)
	tocar(c, fim, anim_idle(c), 1.0, true)
	if forma == "salto":
		var fw := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
		var fav := float(ficha(c, atk).get("avanco", 1.6))
		if absf(av - fav) > 0.05:
			# o pulo da animação é de 1,6 m: o resto vai pela trilha até o contato
			mover(c, sf + int(fc.get("contato", 18)), trilha[c][0][1] + fw * (av - fav), c.rotation.y)
	var cs := []
	if fc.has("contatos"):
		for q in fc["contatos"]:
			cs.append(sf + int(q))
	else:
		cs.append(sf + int(fc.get("contato", 6)))
	d["contatos"] = cs; d["feitos"] = 0; d["fim"] = fim; d["av"] = av
	match n:
		"guarda", "carrasco":
			Som.tocar("carrasco_swing" if n == "carrasco" else "escorador_swing_pesado", c.global_position, 1.2, {"atraso_s": maxf(float(cs[0] - sf) / 60.0 - 0.12, 0.0)})
		"aranha":
			Som.tocar("aranha_bote" if atk == "ataque" else "teia_lancar", c.global_position, 1.0)
		"cultista":
			if atk == "ataque":
				Som.tocar("cultista_cuspe", c.global_position, 1.0)
			else:
				Som.tocar("bocalume_ataque", c.global_position, 0.9, {"pitch": 1.2})
		"brotado":
			Som.tocar("brotado_esporos" if atk == "ataque2" else "bocalume_ataque", c.global_position, 1.0, {"pitch": 0.75 if atk == "ataque" else 1.0})
		"lanterneiro":
			if atk == "ataque":
				Som.tocar("bocalume_ataque", c.global_position, 1.0)
		_:
			Som.tocar("bocalume_ataque", c.global_position, 1.0)

func acerta_heroi(c, b, dano: float, dv: Vector3, kbm: float, bloqueavel := true) -> bool:
	# Cavaleiro de frente e parado (ou no bloqueio): o escudo segura (golpes comuns; o elite atravessa)
	var fb := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
	var st: Dictionary = estado[b]
	var de_frente: bool = fb.dot(-dv.normalized()) > 0.35
	if bloqueavel and b.nome == "cavaleiro" and de_frente and (sf < int(bloqueia.get(b, -1)) or st["acao"] in ["", "bloqueio"]) and not elite(c):
		assentar(b)
		tocar(b, sf, "bloqueio_choque", 1.0)
		tocar(b, sf + 20, "idle", 1.0, true)
		estado[b] = {"acao": "bloqueio", "s0": sf, "fc": ficha(b, "bloqueio_choque"), "combo": -1, "fim": sf + 14}
		kb[b].append([sf, dv.normalized() * 0.18, 8])
		J.golpe({"tremor": 0.18, "hitstop": 4, "zoom": 0.01, "peso": "leve"}, b.osso_global("escudo").origin, dv.normalized(), null, b, "bloqueio")
		Som.tocar("escorador_impacto_leve", b.global_position + Vector3(0, 0.6, 0), 0.9, {"alvo": "pedra"})
		hud.numero(b.global_position + Vector3(0, 1.3, 0), "bloqueou", Color(0.9, 0.85, 0.7), 20)
		c.impacto(0.6, 0.2); atordoar(c, 30)
		return false
	if dano > 0.0:
		dano_heroi(b, dano, dv.normalized(), c.nome)
	if kbm > 0.0 and not caido.has(b):
		kb[b].append([sf, dv.normalized() * kbm, 14])
	return true

func golpe_inimigo(c, atk: String, idx: int) -> void:
	var n: String = c.nome
	var d: Dictionary = ia[c]
	var g: Dictionary = GOLPES[n][atk]
	var forma: String = g["forma"]
	var fw := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
	var o: Vector3 = c.global_position + fw * float(d.get("av", 0.0)) * (1.0 if forma != "salto" else 0.0)
	if forma == "salto":
		o = c.global_position
	var dano: float = float(g["dano"])
	var kbm: float = float(g.get("kb", 0.0))
	var acertou := false
	match forma:
		"piche", "teia":
			var de: Vector3 = c.osso_global("boca" if forma == "piche" else "fiandeira").origin
			var para: Vector3 = d["mira"]
			para = Vector3(para.x, h(para.x, para.z) + 0.05, para.z)
			var vel: float = 3.6 if forma == "piche" else 6.5
			var voo: int = maxi(8, int(de.distance_to(para) / vel * 60.0))
			projeteis.append({"tipo": forma, "de": de, "para": para, "f0": sf, "f1": sf + voo, "dono": c, "arco": 1.0 if forma == "piche" else 0.25})
			return
		"nuvem":
			nuvens.append({"p": chao(c.global_position + fw * 1.0) + Vector3(0, 0.1, 0), "R": 1.15, "f0": sf, "f1": sf + 180, "dano": dano, "prox": sf})
			return
		"puxa":
			var n_puxa := 0
			for b in de_pe():
				var dv: Vector3 = c.global_position - b.global_position; dv.y = 0
				var fb := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
				# só puxa quem OLHA para a luz (vire as costas para não ser puxado)
				if dv.length() < 4.0 and dv.length() > 0.8 and fb.dot(dv.normalized()) > 0.2 and sf >= int(invul.get(b, -1)):
					kb[b].append([sf, dv.normalized() * minf(0.8 * 1.6, dv.length() - 0.7), 60])
					lento_ate[b] = sf + 80; lento_k[b] = 0.4
					hud.numero(b.global_position + Vector3(0, 1.4, 0), "puxado!", Color(0.95, 0.4, 0.75), 22)
					n_puxa += 1
			if n_puxa > 0:
				J.tremer(0.12)
			return
	for b in de_pe():
		var dv: Vector3 = b.global_position - c.global_position; dv.y = 0
		var L := dv.length()
		var ok := false
		match forma:
			"cone":
				var dvo: Vector3 = b.global_position - o; dvo.y = 0
				ok = dvo.length() < float(g["alc"]) and (dvo.length() < 0.35 or dvo.normalized().dot(fw) > float(g["cone"]))
			"arco":
				ok = L < float(g["alc"]) and dv.normalized().dot(fw) > float(g["cone"])
			"area":
				var cen: Vector3 = o + fw * float(g["alc"])
				ok = Vector2(b.global_position.x - cen.x, b.global_position.z - cen.z).length() < float(g["raio"])
			"linha":
				var dvo2: Vector3 = b.global_position - o; dvo2.y = 0
				var proj := dvo2.dot(fw)
				ok = proj > -0.3 and proj < float(g["alc"]) and absf(dvo2.dot(Vector3(fw.z, 0, -fw.x))) < float(g["larg"])
			"giro":
				ok = L < float(g["raio"])
			"salto":
				ok = Vector2(b.global_position.x - o.x, b.global_position.z - o.z).length() < float(g["raio"])
		if not ok:
			continue
		var dvh: Vector3 = b.global_position - o; dvh.y = 0
		if dvh.length() < 0.05:
			dvh = fw
		if acerta_heroi(c, b, dano, dvh, kbm, forma in ["cone"]):
			acertou = true
			if n == "afogado" and atk == "ataque2" and idx == 0 and not caido.has(b):
				preso_ate[b] = sf + 26
				hud.numero(b.global_position + Vector3(0, 1.5, 0), "agarrado!", Color(0.9, 0.7, 0.8), 20)
	# peso do golpe na cena (elites e área)
	var pc_: Vector3 = o + fw * 0.6 + Vector3(0, 0.5, 0)
	if forma in ["area", "linha", "salto", "giro"] or elite(c):
		var cen2: Vector3 = o + fw * float(g.get("alc", 0.8)) if forma in ["area", "linha"] else o
		if forma == "giro":
			cen2 = c.global_position
		var tr := 0.35 if n == "guarda" else (0.55 if n == "carrasco" else 0.22)
		if forma == "salto":
			tr = 0.75
		J.golpe({"tremor": tr, "hitstop": 3 if n != "carrasco" else 5, "zoom": 0.015 if forma != "salto" else 0.04, "peso": "pesado"}, chao(cen2), Vector3.DOWN, null, c, n)
		poeira_em(cen2, 8 if forma != "salto" else 16, 0.9 if forma != "salto" else 1.3)
		J.choque_cenario(chao(cen2), 0.4 + tr * 0.5, 3.0)
		if n == "carrasco":
			Som.tocar("carrasco_impacto", chao(cen2) + Vector3(0, 0.3, 0), 1.0 + 0.2 * float(forma == "salto"))
		elif n == "guarda":
			Som.tocar("escorador_impacto_final", pc_, 1.0, {"alvo": "pedra", "volume_db": -3.0})
		else:
			Som.tocar("aterrissagem_pesada", chao(cen2), 0.6, {"volume_db": -4.0})
	print("INIMIGO golpe %s %s %s" % [n, atk, "acertou" if acertou else "errou"])
	if acertou and not elite(c):
		Som.tocar("acerto_carne_leve", pc_, 0.8)

# ---- perigos no chão e no ar: piche, teia, esporos (desenhados no gancho da cena)
func perigos_passo() -> void:
	var resto := []
	for p in projeteis:
		if sf < int(p["f1"]):
			resto.append(p)
			continue
		var para: Vector3 = p["para"]
		if p["tipo"] == "piche":
			pocas.append({"p": para, "R": 0.9, "f0": sf, "f1": sf + 240, "id": 410000 + (pocas_id % 20)})
			pocas_id += 1
			Som.tocar("piche_poca", para, 1.0)
			respingo(para, 6, 0.4)
			for b in de_pe():
				if Vector2(b.global_position.x - para.x, b.global_position.z - para.z).length() < 0.75:
					dano_heroi(b, 1.0, (b.global_position - para).normalized(), "piche")
		else:
			var pegou := false
			for b in de_pe():
				if Vector2(b.global_position.x - para.x, b.global_position.z - para.z).length() < 0.8:
					if sf < int(invul.get(b, -1)) or esquiva.has(b):
						lento_ate[b] = sf + 90; lento_k[b] = 0.5
						hud.numero(b.global_position + Vector3(0, 1.4, 0), "raspão", Color(0.9, 0.9, 1.0), 20)
					else:
						preso_ate[b] = sf + 120
						assentar(b)
						tocar(b, sf, "dano", 1.0); tocar(b, sf + 26, "idle", 1.0, true)
						estado[b] = {"acao": "dano", "s0": sf, "fc": {"cancelamento": 20}, "combo": -1, "fim": sf + 24}
						hud.numero(b.global_position + Vector3(0, 1.4, 0), "preso na teia!", Color(0.92, 0.9, 1.0), 22)
						b.rosto("dor"); rosto_ate[b] = sf + 20
					pegou = true
			Som.tocar("teia_prende" if pegou else "piche_poca", para, 0.8, {"pitch": 1.4 if not pegou else 1.0})
	projeteis = resto
	pocas = pocas.filter(func(q): return sf < int(q["f1"]))
	nuvens = nuvens.filter(func(q): return sf < int(q["f1"]))
	# poça de piche: lento; nuvem de esporos: dano por segundo
	for q in pocas:
		var qp: Vector3 = q["p"]
		for b in de_pe():
			if Vector2(b.global_position.x - qp.x, b.global_position.z - qp.z).length() < float(q["R"]):
				lento_ate[b] = sf + 6; lento_k[b] = 0.45
	for q in nuvens:
		if float(q["dano"]) <= 0.0 or sf < int(q["prox"]):
			continue
		q["prox"] = sf + 60
		var qp2: Vector3 = q["p"]
		for b in de_pe():
			if Vector2(b.global_position.x - qp2.x, b.global_position.z - qp2.z).length() < float(q["R"]):
				dano_heroi(b, float(q["dano"]), (b.global_position - qp2).normalized(), "esporos")

func cb_cena(k: int) -> void:
	super.cb_cena(k)
	if fx == null:
		return
	var f := sf
	for p in projeteis:
		var u := clampf(float(s - float(p["f0"])) / maxf(float(p["f1"]) - float(p["f0"]), 1.0), 0.0, 1.0)
		var de: Vector3 = p["de"]; var para: Vector3 = p["para"]
		var pos: Vector3 = de.lerp(para, u) + Vector3(0, 4.0 * u * (1.0 - u) * float(p["arco"]), 0)
		if p["tipo"] == "piche":
			fx.pt(Fx.SOLIDO, Fx.TINTA, pos, 0.2, 0.1, 31.0, f * 0.3, Color(0.1, 0.05, 0.1), 1.0)
			fx.pt(Fx.ADD, Fx.HALO, pos, 0.3, 0.0, 0.0, 0.0, Fx.MAGENTA, 0.25)
			for i in 3:
				var uu := maxf(u - 0.05 * (i + 1), 0.0)
				var pp: Vector3 = de.lerp(para, uu) + Vector3(0, 4.0 * uu * (1.0 - uu) * float(p["arco"]), 0)
				fx.pt(Fx.SOLIDO, Fx.TINTA, pp, 0.09 - 0.02 * i, 0.4, 32.0 + i, 0.0, Color(0.12, 0.06, 0.12), 1.0)
		else:
			fx.pt(Fx.SOLIDO, Fx.MOTE, pos, 0.2, 0.0, 33.0, 0.0, Color(0.92, 0.9, 0.98), 1.2)
			fx.pe(Fx.ADD, Fx.RISCO, pos - (para - de).normalized() * 0.25, (para - de).normalized() * 0.25, 0.03, 0.0, 34.0, Color(0.9, 0.9, 1.0), 0.8)
	for q in pocas:
		var idade := float(f - int(q["f0"])) / 240.0
		fx.marca_externa(int(q["id"]), "piche", q["p"], float(q["R"]), 2, {"prog": eo(float(f - int(q["f0"])) / 10.0), "idade": 0.3, "some": clampf((idade - 0.8) / 0.2, 0.0, 1.0), "cor2": Color(0.45, 0.12, 0.35)})
		fx._nos["%d:piche" % int(q["id"])].global_position = q["p"]
		if (f + int(q["id"])) % 23 == 0:
			fx.pt(Fx.SOLIDO, Fx.TINTA, (q["p"] as Vector3) + Vector3(randf_range(-0.4, 0.4), 0.05, randf_range(-0.4, 0.4)), 0.08, 0.5, f * 0.1, 0.0, Color(0.1, 0.05, 0.1), 1.0)
	for q in nuvens:
		var kk := f - int(q["f0"])
		var vida_q := float(int(q["f1"]) - int(q["f0"]))
		var a := clampf(kk / 12.0, 0.0, 1.0) * clampf((vida_q - kk) / 30.0, 0.0, 1.0)
		var cn: Color = q.get("cor", Color(0.62, 0.78, 0.42) if not q.get("estouro", false) else Color(0.7, 0.85, 0.45))
		var nn := 10 if not q.get("estouro", false) else 14
		for i in nn:
			var ang := Fx.hh(i, 611) * TAU + kk * 0.01
			var r := sqrt(Fx.hh(i, 612)) * float(q["R"]) * (0.6 + 0.4 * clampf(kk / 20.0, 0.0, 1.0))
			var pp: Vector3 = (q["p"] as Vector3) + Vector3(cos(ang) * r, 0.2 + 0.5 * Fx.hh(i, 613) + 0.004 * kk, sin(ang) * r)
			fx.pt(Fx.VEU, Fx.SOPRO, pp, (0.45 + 0.35 * Fx.hh(i, 614)) * (1.0 + 0.004 * kk), clampf(kk / vida_q, 0.0, 0.9), Fx.hh(i, 615) + 7.0, 0.0, cn, a)
		if not q.get("estouro", false):
			for i in 6:
				var ph := fposmod(kk / 70.0 + Fx.hh(i, 616), 1.0)
				var pp2: Vector3 = (q["p"] as Vector3) + Vector3((Fx.hh(i, 617) - 0.5) * 1.6, ph * 1.3, (Fx.hh(i, 618) - 0.5) * 1.6)
				fx.pt(Fx.ADD, Fx.MOTE, pp2, 0.05 * (1.0 - ph), ph, Fx.hh(i, 619), 0.0, Color(0.8, 1.0, 0.5), 1.2 * a)
	# heróis presos na teia: fios brancos em volta
	for b in herois:
		if b.visible and sf < int(preso_ate.get(b, -1)):
			for i in 6:
				var ang2 := i * TAU / 6.0 + f * 0.02
				var pp3: Vector3 = b.global_position + Vector3(cos(ang2) * 0.3, 0.25 + 0.12 * (i % 3), sin(ang2) * 0.3)
				fx.pe(Fx.SOLIDO, Fx.RISCO, pp3, Vector3(-sin(ang2), 0.15, cos(ang2)) * 0.14, 0.025, 0.0, 40.0 + i, Color(0.92, 0.92, 1.0), 1.1)
	# Brotado que vai estourar: anel magenta crescendo no chão
	for c in inimigos:
		if c.nome == "brotado" and ia.has(c) and ia[c]["st"] == "morto" and ia[c].has("estouro") and sf < int(ia[c]["estouro"]) and sf >= int(ia[c].get("estouro_t0", 0)):
			var u2 := clampf(float(sf - int(ia[c]["estouro_t0"])) / maxf(float(int(ia[c]["estouro"]) - int(ia[c]["estouro_t0"])), 1.0), 0.0, 1.0)
			var key := 420000 + inimigos.find(c)
			fx.marca_externa(key, "estouro", chao(c.global_position), 1.6, 6, {"prog": eo(u2), "idade": 0.0, "cor": Fx.MAGENTA})
			fx._nos["%d:estouro" % key].global_position = chao(c.global_position)

# ------------------------------------------------------------------ IA dos companheiros
func ia_heroi(b) -> void:
	if caido.has(b) or esquiva.has(b) or fora(b):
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
	var cai = mais_perto(p, em_campo().filter(func(x): return caido.has(x) and x != b), 14.0)
	if cai != null:
		var dv: Vector3 = cai.global_position - p; dv.y = 0
		if dv.length() > 0.95:
			andar(b, dv.normalized(), 3.0, "corre")
		else:
			parar(b)
			virar_para(b, cai.global_position)
		return
	var inim := vivos().filter(func(c): return c.nome != "treino" and (ia[c]["st"] != "surge" or s - float(ia[c]["t0"]) > 20.0))
	# 2) habilidades por situação
	if pronto(cd_hab, b) and not busy:
		match b.nome:
			"clerigo":
				for x in em_campo():
					if not caido.has(x) and float(vida_h[x]) < float(HP_MAX[x.nome]) * 0.7 and dist2(x, b) < 2.6:
						especial(b); ia_prox[b] = sf + 20; return
			"maga":
				if na_agua(b.position):
					var n := 0
					for c in inim:
						if dist2(c, b) < 4.2: n += 1
					if n >= 2:
						especial(b); ia_prox[b] = sf + 20; return
	if b.nome == "arqueira" and pronto(cd_res, b) and not busy:
		for x in em_campo():
			if x != b and not caido.has(x) and na_agua(x.position) and not esta_protegido(x) and dist2(x, b) < 11.0 and (x.nome == "maga" or x == heroi()):
				virar_para(b, x.global_position)
				resina(b, x); ia_prox[b] = sf + 20; return
	# 3) v2: apoiar o jogador em vez de limpar a sala: o alvo é quem AMEAÇA o jogador (ou está perto dele),
	#    de preferência um diferente do que o jogador golpeia; sem pressa (reage depois da telegrafia começar)
	var j = heroi()
	var foco: Vector3 = j.global_position if not caido.has(j) else p
	var alvo = null; var melhor := 1e9
	for c in inim:
		var dj: float = Vector2(c.global_position.x - foco.x, c.global_position.z - foco.z).length()
		if dj > 6.5:
			continue
		var custo: float = dist2(c, b) + dj * 0.6
		if ia[c].get("alvo") == j and ia[c]["st"] in ["tele", "ataca", "persegue"]:
			custo -= 2.0
		if c == alvo_jog:
			custo += 2.5
		if custo < melhor:
			melhor = custo; alvo = c
	var corpo: bool = b.nome in ["cavaleiro", "clerigo"]
	if alvo != null:
		var dv: Vector3 = alvo.global_position - p; dv.y = 0
		var L := dv.length()
		if corpo:
			if L > 1.2:
				andar(b, (dv.normalized() + separacao_h(b) * 0.6).normalized(), 2.6 if L > 3.0 else 1.4, "corre" if L > 3.0 else "anda")
				return
		else:
			if L > 7.0:
				andar(b, dv.normalized(), 2.6, "corre"); return
			if L < 2.8:
				andar(b, (-dv.normalized() + separacao_h(b)).normalized(), 1.8, "anda"); return
		if busy:
			parar(b)
		virar_para(b, alvo.global_position)
		# tempo de reação: não corta a telegrafia logo no começo
		if ia[alvo]["st"] == "tele" and s - float(ia[alvo]["t0"]) < 18.0:
			ia_prox[b] = sf + 6
			return
		if pronto(cd_hab, b) and randf() < (0.12 if b.nome == "cavaleiro" else 0.06) and b.nome in ["cavaleiro", "arqueira"]:
			especial(b)
		else:
			ataque(b)
		# mais lentos que o jogador: pausas entre golpes (e entre combos)
		if b == heroi():
			ia_prox[b] = sf + randi_range(2, 12)     # modo auto: o "jogador" na IA segue o combo
		else:
			ia_prox[b] = int(estado[b]["fim"]) + randi_range(8, 30) + (14 if not corpo else 0)
		return
	# 4) sem inimigos: segue o jogador em formação
	if b == heroi():
		parar(b); return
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
	if tecla(KEY_T):
		ligar_aliados(not aliados)
	if tecla(KEY_Y):
		ligar_treino(not treino_on)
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
	if n <= ONDAS.size():
		return (ONDAS[n - 1] as Array).duplicate()
	# depois da 7: mistura sorteada que cresce, com um elite a cada duas ondas
	var tipos := ["afogado", "afogado", "afogado", "aranha", "cultista", "brotado", "lanterneiro"]
	var f := []
	for i in mini(5 + n / 2, 10):
		f.append(tipos[randi() % tipos.size()])
	if n % 2 == 1:
		f.insert(1, "carrasco" if n % 4 == 1 else "guarda")
	return f

func ondas_passo() -> void:
	if treino_on:
		return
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
		var sub: String = ONDA_TXT[onda - 1] if onda <= ONDA_TXT.size() else "eles não param de subir"
		hud.aviso("Onda %d" % onda, sub, 2.4)
		Som.tocar("ui_nivel")
		print("ONDA %d %s" % [onda, fila])
		return
	var maxv := 6 if qualidade == 0 else 8
	if not fila.is_empty() and sf >= prox_spawn and vivos().size() < maxv:
		if surgir(fila[0]):
			fila.pop_front()
			prox_spawn = sf + 50 + randi() % 40
		else:
			prox_spawn = sf + 20     # todos desse tipo em uso: espera um sumir
	if fila.is_empty() and prox_onda < 0 and onda > 0 and vivos().is_empty():
		hud.aviso("Onda %d vencida" % onda, "o grupo recupera o fôlego", 2.4)
		Som.tocar("stinger_vitoria")
		for b in em_campo():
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
			iniciar_modo(true)
		if tecla(KEY_Z) or joybtn(JOY_BUTTON_B):
			iniciar_modo(false)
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
			if fora(b):
				continue
			if b in esquiva:
				passo_esquiva(b)
			elif b != heroi() or auto:
				ia_heroi(b)
		for c in inimigos:
			if em_jogo.has(c) and not morto.has(c):
				ia_inimigo(c)
		perigos_passo()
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
	for b in em_campo():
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
	# o magenta dos inimigos pulsa na telegrafia e o chão marca a ÁREA do golpe que vem (cresce até a borda)
	for c in inimigos:
		if not em_jogo.has(c) or morto.has(c) or not ia.has(c):
			continue
		var d: Dictionary = ia[c]
		var key := 300000 + inimigos.find(c) * 4
		if d["st"] == "tele":
			var u := clampf((s - float(d["t0"])) / float(d["tele"]), 0.0, 1.0)
			c.todos("emis_k", 1.8 + 1.4 * (0.5 + 0.5 * sin(s * 0.9)) + 0.8 * u)
			var g: Dictionary = GOLPES[c.nome][d["atk"]]
			var fw := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
			var R := 0.7
			var centro: Vector3 = c.global_position + fw * 0.6
			match String(g["forma"]):
				"cone":
					R = float(g["alc"]) * 0.55; centro = c.global_position + fw * R * 0.9
				"arco":
					R = float(g["alc"]); centro = c.global_position
				"area":
					R = float(g["raio"]); centro = c.global_position + fw * float(g["alc"])
				"linha":
					R = float(g["alc"]) * 0.55; centro = c.global_position + fw * R * 0.95
				"giro":
					R = float(g["raio"]); centro = c.global_position
				"salto":
					R = float(g["raio"]); centro = d["mira"]
				"piche", "teia":
					R = 0.75; centro = d["mira"]
				"nuvem":
					R = 1.15; centro = c.global_position + fw * 1.0
				"puxa":
					R = 4.0; centro = c.global_position
			var ia_i: int = ["ataque", "ataque2", "ataque3"].find(d["atk"])
			var nome := "tele_" + String(d["atk"])
			centro = chao(centro)
			fx.marca_externa(key + ia_i, nome, centro, R, 6, {"prog": eo(u), "idade": 0.0, "cor": Color(0.94, 0.24, 0.62)})
			var no_: Node3D = fx._nos["%d:%s" % [key + ia_i, nome]]
			no_.global_position = centro
		elif d["st"] == "pulso":
			var no2 = fx._nos.get("%d:pulso" % (200000 + c.get_instance_id() % 100000))
			if no2:
				no2.global_position = chao(c.global_position)
	# anel de reviver sob o caído
	for b in em_campo():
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
	for b in em_campo():
		hs.append({"nome": NOME_UI[b.nome], "hp": vida_h[b], "max": HP_MAX[b.nome], "cor": CORES[b.nome], "ativo": b == heroi(),
			"caido": caido.has(b), "rev": rev.get(b, 0.0), "prumo": portador == b, "visgo": esta_protegido(b),
			"preso": sf < int(preso_ate.get(b, -1))})
	var b = heroi()
	var chefe := {}
	for c in vivos():
		if FI[c.nome].get("chefe", false) or c.nome == "guarda":
			chefe = {"nome": FI[c.nome]["nome"], "frac": clampf(float(vida[c]) / maxf(float(vida_max[c]), 1.0), 0.0, 1.0),
				"fase": int(ia[c].get("fase", 1)) if c.nome == "carrasco" else 0}
	var treino_txt := ""
	if treino_on:
		var janela := 0.0
		for gq in treino_golpes:
			if sf - int(gq[0]) < 180:
				janela += float(gq[1])
		treino_txt = "último golpe %s  ·  total %s  ·  dano em 3 s: %s" % [fmt(treino_ultimo), fmt(treino_total), fmt(janela)]
	hud.dados = {"herois": hs, "onda": onda, "ondas": ONDAS.size(), "abates": abates, "vivos": vivos().size() + fila.size() - (1 if treino_on else 0),
		"chefe": chefe, "treino": treino_txt, "solo": not aliados,
		"fps": ("%d fps · 3D %d%%" % [Engine.get_frames_per_second(), int(get_viewport().scaling_3d_scale * 100.0)]) if mostrar_fps else ""}
	hud.botao("res")["visivel"] = b.nome == "arqueira"
	hud.botao("pas")["visivel"] = aliados
	hud.botao("hab")["carga"] = clampf(1.0 - float(int(cd_hab.get(b, 0)) - sf) / float(HAB_CD[b.nome]), 0.0, 1.0)
	hud.botao("res")["carga"] = clampf(1.0 - float(int(cd_res.get(b, 0)) - sf) / float(RESINA_CD), 0.0, 1.0)
	hud.botao("esq")["carga"] = clampf(1.0 - float(int(cd_esq.get(b, 0)) - sf) / float(ESQ_CD), 0.0, 1.0)
	hud.botao("hab")["txt"] = {"cavaleiro": "Escudo", "arqueira": "Carregado", "maga": "Arco Voltaico", "clerigo": "Bênção"}[b.nome]
	hud.botao("pas")["txt"] = "Passar" if portador == b else "Pedir"



