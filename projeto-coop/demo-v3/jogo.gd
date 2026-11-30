extends "res://demo.gd"
# DEMO JOGÁVEL v3 (iPhone e PC): a Poça sob a Cascata em ondas.
#   Título: os 4 heróis em idle; toque num para jogar com ele. Os outros 3 viram companheiros de IA (co-op).
#   Jogo: joystick virtual + Ataque (combo de 3), 3 Habilidades por classe com recarga e Esquiva (combate.gd).
#   Ondas de Afogados (comum), Iscas (suporte: cura e enfurece) e o Guarda Afundado (elite), que chegam, telegrafam,
#   atacam, apanham com flash/knockback/achatamento e morrem desfeitos em tinta. Herói caído: um aliado perto levanta.
#   A interação-assinatura: o Arco Voltaico da Maga DENTRO da poça vira a Corrente e eletrocuta quem está na água,
#   inimigo ou aliado; quem está com Casca de Gelo (Flecha de Gelo da Arqueira num aliado) não toma o raio.
# Este arquivo cuida do mundo, dos inimigos, das ondas, do título e da pausa. O COMBATE dos heróis (controle fluido,
# combo, esquiva, habilidades, juice, Penduricalhos) fica em combate.gd, que estende este script (veja COMBATE.md).
# Args de teste: auto=1 (todos os heróis na IA, sem título), q=0/1 (qualidade), heroi=0..3, onda=N.
const Hud = preload("res://hud.gd")
const HP_MAX := {"cavaleiro": 10, "arqueira": 7, "maga": 7, "clerigo": 9}
const NOME_UI := {"cavaleiro": "Cavaleiro", "arqueira": "Arqueira", "maga": "Maga", "clerigo": "Clérigo"}
const PAPEL := {"cavaleiro": "Tanque · espada e escudo", "arqueira": "Distância · flechas de matéria",
	"maga": "Controle · raio e Corrente", "clerigo": "Suporte · maça e luz sagrada"}
const HAB_CD := {"cavaleiro": 150, "arqueira": 150, "maga": 300, "clerigo": 480}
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
# golpes: telegrafia, dano, forma da área (cone/arco/area/linha/giro/salto/piche/teia/nuvem/puxa/investida/chuva) e
# recarga em quadros. v4 (repertório novo): a CHAVE é o nome do golpe e "clip" o clipe tocado (padrão: a chave), assim
# um golpe novo reaproveita os clipes que existem. Campos opcionais: clip_vel (velocidade do clipe), tele_vel (x na
# carga), min (dificuldade mínima: 1 Mata, 2 Ruína, 3 Poça, 4 Ninho e subida; na Arena, metade da onda; os golpes
# novos têm "min" e recarga x1,4 na Mata), n + padrao (vários projéteis, uma marca por projétil), investida (m) +
# inv_q (quadros) + larg (meia largura) + clip_fim (golpe no fim da corrida) + cansa (atordoado se errar), pulo
# (altura do arco) + salto_min/salto_max, onda (anel do pouso), seq/seq_p/seq_tele/seq_fase/seq_min/seq_dist (encadeia).
const GOLPES := {
	"afogado": {"ataque": {"tele": "telegrafa", "dano": 1.0, "forma": "cone", "alc": 1.3, "cone": 0.2, "cd": [70, 130]},
		"ataque2": {"tele": "telegrafa2", "dano": 1.0, "forma": "cone", "alc": 1.45, "cone": 0.45, "cd": [240, 360]},
		# bote: corre 2,4 m em linha e termina num tapa; os Afogados em volta seguem com 8-16 q de atraso (bando)
		"bote": {"clip": "corre", "clip_vel": 1.6, "clip_fim": "ataque", "tele": "telegrafa2", "tele_vel": 0.9, "dano": 1.0,
			"forma": "investida", "investida": 2.4, "inv_q": 17, "larg": 0.5, "alc": 0.9, "cone": 0.2, "cd": [340, 500], "kb": 0.5, "min": 1}},
	"lanterneiro": {"ataque": {"tele": "telegrafa", "dano": 1.0, "forma": "cone", "alc": 1.2, "cone": 0.3, "cd": [90, 150]},
		"ataque2": {"tele": "telegrafa2", "dano": 0.0, "forma": "puxa", "alc": 4.0, "cd": [420, 600]}},
	"guarda": {"ataque": {"tele": "telegrafa", "dano": 3.0, "forma": "area", "alc": 1.0, "raio": 1.3, "cd": [110, 170], "kb": 0.9},
		# a varrida encadeia na pancada (50%, carga curta de 18 q)
		"ataque2": {"tele": "telegrafa2", "dano": 2.0, "forma": "arco", "alc": 1.9, "cone": -0.17, "cd": [150, 220], "kb": 0.7,
			"seq": "ataque", "seq_p": 0.5, "seq_tele": 18, "seq_min": 2, "seq_dist": [0.0, 2.3]},
		# investida de escudo: carga de 4,5 m; se não acertar ninguém fica cansado 60 q, de costas para quem desviou
		"investida": {"clip": "corre", "clip_vel": 1.4, "tele": "telegrafa2", "tele_vel": 0.85, "dano": 2.0, "forma": "investida",
			"investida": 4.5, "inv_q": 32, "larg": 0.6, "alc": 0.4, "cansa": 60, "cd": [440, 620], "kb": 1.0, "min": 2}},
	"aranha": {"ataque": {"tele": "telegrafa", "dano": 1.0, "forma": "cone", "alc": 1.0, "cone": 0.3, "cd": [100, 160]},
		"ataque2": {"tele": "telegrafa2", "dano": 0.0, "forma": "teia", "alc": 6.0, "cd": [300, 420]},
		# salto: pula de 2-5,5 m e cai na marca do alvo (o bote esticado, com arco de 0,9 m)
		"salto": {"clip": "ataque", "clip_vel": 0.62, "tele": "telegrafa", "tele_vel": 0.85, "dano": 1.0, "forma": "salto", "raio": 0.9,
			"pulo": 0.9, "salto_min": 2.0, "salto_max": 5.5, "cd": [380, 540], "kb": 0.5, "min": 1}},
	"cultista": {"ataque": {"tele": "telegrafa", "dano": 1.0, "forma": "piche", "alc": 7.0, "cd": [120, 200]},
		"ataque2": {"tele": "telegrafa2", "dano": 1.0, "forma": "cone", "alc": 1.15, "cone": 0.2, "cd": [80, 120]},
		# rajada: 3 piches em cerco (no alvo e a 1,3 m de cada lado: corta a fuga lateral)
		"rajada": {"clip": "ataque", "tele": "telegrafa", "tele_vel": 0.8, "dano": 1.0, "forma": "piche", "n": 3, "padrao": "cerco",
			"lado": 1.3, "alc": 7.0, "cd": [500, 680], "min": 2}},
	"brotado": {"ataque": {"tele": "telegrafa", "dano": 2.0, "forma": "area", "alc": 0.75, "raio": 0.9, "cd": [110, 170], "kb": 0.5},
		"ataque2": {"tele": "telegrafa2", "dano": 0.5, "forma": "nuvem", "alc": 1.8, "cd": [300, 420]},
		# chuva de esporos: 4 bolas em arco caem a até 2,2 m do alvo e viram nuvens pequenas
		"chuva": {"clip": "ataque2", "tele": "telegrafa2", "tele_vel": 0.85, "dano": 0.5, "forma": "chuva", "n": 4, "padrao": "chuva",
			"alc": 2.2, "raio": 0.85, "cd": [540, 740], "min": 2}},
	"carrasco": {"ataque": {"tele": "telegrafa", "dano": 3.0, "forma": "linha", "alc": 2.2, "larg": 0.6, "cd": [120, 180], "kb": 1.1,
			"seq": "decap2", "seq_p": 1.0, "seq_tele": 28, "seq_fase": 2, "seq_dist": [0.0, 3.6]},
		# o giro encadeia no salto se o alvo fugir para mais de 2,6 m (fase 2)
		"ataque2": {"tele": "telegrafa2", "dano": 2.0, "forma": "giro", "raio": 1.6, "cd": [200, 280], "kb": 0.9,
			"seq": "ataque3", "seq_p": 0.4, "seq_tele": 26, "seq_fase": 2, "seq_dist": [2.6, 6.0]},
		# o salto solta a ONDA DE CHOQUE da ficha: anel que cresce até 4,5 m (atravessa-se com a esquiva)
		"ataque3": {"tele": "telegrafa3", "dano": 3.0, "forma": "salto", "raio": 2.2, "alc": 1.6, "cd": [260, 360], "kb": 1.3,
			"salto_min": 1.0, "salto_max": 3.2, "onda": {"r0": 1.2, "v": 0.09, "rmax": 4.5, "dano": 1.0}},
		# fase 2: a decapitação vem em dupla, com nova mira e mais alcance (o 1º golpe empurra o alvo)
		"decap2": {"clip": "ataque", "tele": "telegrafa", "dano": 2.0, "forma": "linha", "alc": 2.8, "larg": 0.6, "cd": [1, 1], "kb": 1.1}},
}
# formas "à distância" para o diretor de ataques (as outras contam como corpo a corpo)
const VEZ_DIST := ["piche", "teia", "chuva", "nuvem", "puxa"]
# v4 AFIXOS DE ELITE (inimigos comuns): contorno colorido e mais grosso, o nome ao surgir. Chance pela dificuldade
# da área (Mata 0, Ruína 12%, Poça 18%, Ninho e subida 25%; Arena a partir da onda 4); 1 vivo no iPhone, 2 no PC.
const AFIXOS := {
	"blindado": {"nome": "Blindado", "vida": 1.6, "escala": 1.12, "cor": Color(0.95, 0.78, 0.35), "px": 3.2,
		"dica": "contorno dourado: mais vida, só golpe pesado o interrompe"},
	"veloz": {"nome": "Veloz", "vel_k": 1.35, "tele_k": 1.25, "cd_k": 0.7, "cor": Color(0.35, 0.9, 1.0), "px": 2.8,
		"dica": "contorno ciano: anda, carrega e ataca mais rápido"},
	"explosivo": {"nome": "Explosivo", "pavio": 54, "cor": Color(1.0, 0.25, 0.4), "px": 2.8,
		"dica": "contorno magenta: estoura ao morrer e fere todos em volta"},
}
const AFIXO_CHANCE := [0.0, 0.0, 0.12, 0.18, 0.25, 0.25]   # por dificuldade (0..5)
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
var cd_hab := {}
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
var ondas: Array = []        # v4: ondas de choque no chão (salto do Carrasco): {p, r0, v, rmax, dano, f0, acertados, id}
var ondas_id := 0
var proj_n := 0              # v4: contador dos projéteis (marca de pouso de cada um)
var afixos_vistos := {}      # v4: afixo -> true (a dica aparece na primeira vez)
var sel_heroi := 0
var alvo_jog = null
var titulo_btns: Array = []
var btn_aliados: Button
var btn_treino: Button
var titulo_v: VBoxContainer

func ui_nova() -> void:
	pass

# a expedição (expedicao.gd) desliga o boneco de treino e o baú de teste
func modo_arena() -> bool:
	return true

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
	if get("mapa") != null:
		get("mapa").definir_qualidade(qualidade)       # v4: a média liga a camada extra de grama da expedição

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
	prumo = Node3D.new()      # v3 combate: o "Passar item" saiu do jogo
	add_child(prumo)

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
	v.add_child(rotulo("Teclado: WASD anda · J ataque · K / L / U habilidades · Espaço esquiva · E interagir\n1-4 classe · T aliados · Esc pausa · na Arena: Y treino, G baú de relíquia", 15, Color(0.7, 0.72, 0.78)))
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
		fila.clear(); projeteis.clear(); pocas.clear(); nuvens.clear(); ondas.clear()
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
	b.rosto("alegria"); rosto_ate[b] = sf + 30
	b.impacto(0.8, 0.25)
	hud.aviso(NOME_UI[b.nome], PAPEL[b.nome], 1.4)

func recomecar(n: int) -> void:
	for c in inimigos:
		recolher(c)
	treino_on = false
	textos_pausa()
	fila.clear(); projeteis.clear(); pocas.clear(); nuvens.clear(); ondas.clear()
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

func limitar(p: Vector3, _de = null) -> Vector3:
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
	var base: Vector3 = trilha[b][-1][1] if trilha[b].size() == 1 else b.position - kb_soma(b)
	var p := limitar(base + dir * vel / 60.0 * ds, base)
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


# ------------------------------------------------------------------ ganchos do combate (combate.gd implementa)
func herois_passo() -> void:
	pass

func dano_heroi(_b, _n: float, _dir: Vector3, _fonte := "") -> void:
	pass

func hud_dados() -> void:
	pass

# ------------------------------------------------------------------ dano nos heróis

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
	# afixo Blindado: só golpe pesado (carga cheia, Execução, aparar) o interrompe
	if String(d.get("afixo", "")) == "blindado" and st in ["persegue", "tele", "ataca"] and nv < 2:
		return true
	# o nível que a reação teria em atordoar(): o elite segura até o médio e, na firmeza, tudo vira leve
	var ef: int = 0 if sf < int(d.get("firme", -1)) else (mini(nv, 1) if elite(c) and c.nome != "carrasco" else nv)
	# elite: golpe leve não renova a reação leve em curso nem emenda outra logo depois (30 q de cérebro); com os
	# aliados, os golpes leves em fila o prendiam em 'dano' e o Carrasco não atacava
	if elite(c) and ef == 0 and st in ["persegue", "dano"] and sf < int(d.get("firme_leve", -1)):
		return true
	if st == "ataca":
		return elite(c) or nv < 2
	if st == "tele":
		return nv == 0 or (elite(c) and nv < 2)
	# reação leve ou média não encurta uma mais longa em curso ('cansado' 60 q, queda do Carrasco, atordoado)
	if st == "dano" and ef < 2 and int(d["t0"]) + int(d["dur"]) - sf > [22, 44][ef]:
		return true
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
	if elite(c) and nv == 0:
		d["firme_leve"] = sf + dur + 30      # portão em blindado(): o elite volta a agir entre golpes leves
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
			if String(d.get("afixo", "")) == "explosivo":
				# afixo Explosivo: pavio de 0,9 s (anel no chão, o corpo pisca) e o estouro que fere heróis E inimigos
				var pv: int = int(AFIXOS["explosivo"]["pavio"])
				d["estouro"] = sf + pv
				d["estouro_t0"] = sf
				chao_q = maxi(chao_q, pv + 2)
				Som.tocar("criatura_grunhido", c.global_position, 0.9, {"pitch": 0.6})
				contato(sf + pv, func(): estouro(c))
				foto_golpe(c, "pavio", "a", 30)
				foto_golpe(c, "pavio", "b", pv + 3)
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
	if not ia.has(c) or ia[c].get("st", "") != "morto":
		return      # recolhido antes do pavio (recomeçar, treino)
	var p: Vector3 = c.global_position
	print("ESTOURO %s q%d" % [c.nome, sf])
	J.golpe({"tremor": 0.45, "hitstop": 5, "zoom": 0.03, "peso": "pesado"}, p + Vector3(0, 0.5, 0), Vector3.DOWN, null, c, "estouro")
	Som.tocar("brotado_estouro", p, 1.2)
	poeira_em(p, 12, 1.1)
	nuvens.append({"p": p + Vector3(0, 0.1, 0), "R": 1.4, "f0": sf, "f1": sf + 70, "dano": 0.0, "estouro": true,
		"cor": Color(0.7, 0.85, 0.45) if c.nome == "brotado" else Color(0.95, 0.35, 0.55)})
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
	# o evento 'morte' (150 q) dura mais que a reserva (f_fx + 52): sem tirá-lo, o rabo dele esconde (e desfaz) a
	# instância reaproveitada. O fx.passo seguinte restaura materiais e escala; a visibilidade volta a ser da cena.
	if fx != null:
		fx.eventos = fx.eventos.filter(func(e): return not (String(e["tipo"]) == "morte" and e.get("alvo") == c))
		if fx._toque.has(c):
			fx._toque[c]["escondeu"] = false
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
	limpar_afixo(c)      # o conjunto é reaproveitado: um Afogado comum não pode voltar dourado
	if ia.has(c):
		ia[c]["st"] = "fora"

# instância do conjunto fixo livre para surgir: fora de jogo e, se morreu, com a morte já desfeita
func livre_pool(c) -> bool:
	return not em_jogo.has(c) and (not morto.has(c) or sf >= int(morto[c]))

func surgir(tp: String) -> bool:
	var livre = null
	for c in inimigos:
		if tipo[c] == tp and livre_pool(c):
			livre = c; break
	if livre == null:
		return false
	var c = livre
	recolher(c)
	# o ponto de surgimento mais longe do grupo (e fora da poça, para a Casca de Gelo ter sentido)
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
	ia[c] = {"st": "surge", "t0": sf, "dur": surge_q, "cd": cds_iniciais(tp), "cd_geral": sf + 50, "alvo": alvo, "furia": -1, "pulso": sf + 240 + randi() % 120,
		"fase": 1, "foge_n": 0, "guarda_cd": sf + 120, "firme": -1, "i": inimigos.find(c), "dific": clampi(int(float(onda + 1) * 0.5), 1, 4)}
	estado[c] = {"acao": "surge", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	c.todos("emis_k", 1.0)
	# v4: afixo de elite a partir da onda 4 (12% subindo até 25%)
	aplicar_afixo(c, sortear_afixo(tp, 0.0 if onda < 4 else minf(0.12 + 0.03 * float(onda - 4), 0.25)))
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

# recarga inicial ao surgir: os golpes novos (com "min") demoram mais para a primeira vez
func cds_iniciais(tp: String) -> Dictionary:
	var cds := {}
	for a in GOLPES.get(tp, {}):
		cds[a] = sf + (90 + randi() % 150 if (GOLPES[tp][a] as Dictionary).has("min") else 60 + randi() % 90)
	return cds

# ---- v4 AFIXOS DE ELITE
func sortear_afixo(tp: String, chance: float) -> String:
	# nunca no Carrasco, no Guarda (já são elite) nem no treino; teste: afixo=blindado|veloz|explosivo força (afixo=0 desliga)
	if bool(FI.get(tp, {}).get("elite", false)) or tp == "treino":
		return ""
	var forc := String(M.arg("afixo", "")) if M != null else ""
	if forc != "":
		chance = 1.0 if AFIXOS.has(forc) else 0.0
	if chance <= 0.0 or randf() >= chance:
		return ""
	var n := 0
	for o in vivos():
		if String(ia[o].get("afixo", "")) != "":
			n += 1
	if n >= (1 if qualidade == 0 else 2):
		return ""
	var ops := ["blindado", "veloz", "explosivo"]
	if tp == "brotado":
		ops.erase("explosivo")      # o Brotado já estoura
	if forc in ops:
		return forc
	return ops[randi() % ops.size()]

func aplicar_afixo(c, af: String) -> void:
	if af == "" or not AFIXOS.has(af):
		return
	var a: Dictionary = AFIXOS[af]
	var d: Dictionary = ia[c]
	d["afixo"] = af
	d["vel_k"] = float(a.get("vel_k", 1.0))
	d["tele_k"] = float(a.get("tele_k", 1.0))
	d["cd_k"] = float(a.get("cd_k", 1.0))
	var kv := float(a.get("vida", 1.0))
	vida[c] = float(vida[c]) * kv
	vida_max[c] = float(vida_max[c]) * kv
	# o contorno já é um passe do material: só mudam os uniformes (cor e espessura); o Blindado fica maior
	c.param(["contorno"], "cor", a["cor"])
	c.param(["contorno"], "px", float(a["px"]))
	c.scale = Vector3.ONE * float(a.get("escala", 1.0))
	if fx != null and fx._toque.has(c):
		fx._toque[c]["escala"] = c.scale      # o fx restaura a escala do 1º toque: a base passa a ser a do afixo
	var nm: String = a["nome"]
	hud.numero(c.global_position + Vector3(0, float(FI[c.nome]["alt"]) + 0.7, 0), nm, a["cor"], 26, "reacao")
	if not afixos_vistos.has(af):
		afixos_vistos[af] = true
		hud.aviso("%s %s" % [FI[c.nome]["nome"], nm], String(a["dica"]), 2.4)
	print("AFIXO %s %s vida %.1f q%d" % [c.nome, af, float(vida[c]), sf])

func limpar_afixo(c) -> void:
	c.param(["contorno"], "cor", Boneco3.CONTORNO.get(c.nome, Color(0.06, 0.04, 0.08)))
	c.param(["contorno"], "px", 1.6)
	c.scale = Vector3.ONE
	if fx != null and fx._toque.has(c):
		fx._toque[c]["escala"] = c.scale      # idem: o Blindado reaproveitado não pode voltar 1,12
	if ia.has(c):
		for k in ["afixo", "vel_k", "tele_k", "cd_k", "estouro", "estouro_t0"]:
			ia[c].erase(k)

# ---- IA: máquina de estados por papel
func pode(c, atk: String) -> bool:
	var d: Dictionary = ia[c]
	if sf < int(d["cd"].get(atk, 0)) or sf < int(d["cd_geral"]):
		return false
	if int(d.get("dific", 9)) < int(GOLPES[c.nome][atk].get("min", 0)):
		return false
	# E: diretor de ataques (comuns): sem vez, o golpe espera e o cérebro ronda em vez de ficar encostado
	if not elite(c) and _vez_ocupada(c, atk):
		d["sem_vez"] = sf
		return false
	return true

func _vez_ocupada(c, atk: String) -> bool:
	# conta na hora (sem estado) os OUTROS comuns que telegrafam ou atacam o mesmo herói: corpo a corpo, 2 no iPhone e
	# 3 no PC; à distância (piche, teia, chuva, nuvem, puxa), 1 por herói. Elites e chefe ficam de fora.
	var alvo = ia[c].get("alvo")
	if alvo == null:
		return false
	var dist: bool = String(GOLPES[c.nome][atk]["forma"]) in VEZ_DIST
	var n := 0
	for o in vivos():
		if o == c or elite(o) or not ia.has(o):
			continue
		var e: Dictionary = ia[o]
		if not (String(e["st"]) in ["tele", "ataca"]) or e.get("alvo") != alvo or not e.has("atk"):
			continue
		var go: Dictionary = GOLPES.get(o.nome, {}).get(String(e["atk"]), {})
		if go.is_empty():
			continue
		if (String(go["forma"]) in VEZ_DIST) == dist:
			n += 1
	return n >= (1 if dist else (2 if qualidade == 0 else 3))

func rondar(c, d: Dictionary, alvo, R: float) -> void:
	# sem vez (diretor) ou esperando o bando: ronda no anel de raio R, do próprio lado, indo e voltando de lado
	var dv: Vector3 = c.global_position - alvo.global_position; dv.y = 0
	var ang := atan2(dv.z, dv.x) + 0.5 * sin(t_real * 0.013 + float(d["i"]) * 1.7)
	var anel: Vector3 = limitar(alvo.global_position + Vector3(cos(ang), 0, sin(ang)) * R, c.global_position)
	if c.global_position.distance_to(anel) > 0.3:
		ir(c, anel, false)
	else:
		ficar(c, alvo)

func sorte(d: Dictionary) -> float:
	# um sorteio por inimigo que dura 30 q (o cérebro roda todo quadro: sem isto, "50%" viraria "sempre")
	if not d.has("sorte") or sf >= int(d.get("sorte_ate", 0)):
		d["sorte"] = randf()
		d["sorte_ate"] = sf + 30
	return float(d["sorte"])

func ir(c, p: Vector3, correr: bool, giro := 0.2) -> void:
	var d: Dictionary = ia[c]
	var dv: Vector3 = p - c.global_position; dv.y = 0
	if dv.length() < 0.05:
		parar_i(c); return
	var fi: Dictionary = FI[c.nome]
	var furia: bool = sf < int(d["furia"])
	var v: float = float(fi["corre"] if correr else fi["vel"]) * (1.45 if furia else 1.0) * float(d.get("vel_k", 1.0))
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
			# v4: investida e salto andam a cada quadro com limitar() (nunca jogam o inimigo no abismo)
			if d.has("inv"):
				investida_inimigo(c, d)
			if d.has("pulo"):
				pulo_inimigo(c, d)
			var cs: Array = d["contatos"]
			while int(d["feitos"]) < cs.size() and sf >= int(cs[int(d["feitos"])]):
				golpe_inimigo(c, String(d["atk"]), int(d["feitos"]))
				d["feitos"] = int(d["feitos"]) + 1
			if d.has("seq_em") and sf >= int(d["seq_em"]):
				d.erase("seq_em")
				if encadear(c, d):
					return
			if sf >= int(d["fim"]):
				var g: Dictionary = GOLPES[n][d["atk"]]
				recarga(c, d, String(d["atk"]))
				if n == "aranha" and d["atk"] in ["ataque", "salto"]:
					d["recua_ate"] = sf + 120
				if int(g.get("cansa", 0)) > 0 and not bool(d.get("acertou", false)):
					cansar(c, int(g["cansa"]))
					return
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
			# bote em bando: um Afogado deu o bote perto; este segue com 8-16 q de atraso (se o diretor deixar)
			if d.has("bando_em") and sf >= int(d["bando_em"]):
				var ba = d["bando_alvo"]
				var atraso := sf - int(d["bando_em"])
				d.erase("bando_em"); d.erase("bando_alvo")
				if ba != null and atraso < 40 and not caido.has(ba) and not fora(ba):
					d["alvo"] = ba
					var Lb := dist2(c, ba)
					# quem segue o bando não espera a própria recarga do bote (só a geral e a vez do diretor)
					if Lb > 1.0 and Lb < 4.4 and sf >= int(d["cd_geral"]) and not _vez_ocupada(c, "bote"):
						ficar(c, ba); iniciar_golpe(c, "bote", ba, 0, true); return
			var sem_vez := _vez_ocupada(c, "ataque")
			if L <= 1.1 and not sem_vez:
				ficar(c, alvo)
				if absf(wrapf(yaw_para(c.global_position, alvo.global_position) - c.rotation.y, -PI, PI)) < 0.6:
					var de_costas: bool = Vector3(sin(alvo.rotation.y), 0, cos(alvo.rotation.y)).dot(-dir) < 0.0
					if pode(c, "ataque2") and (de_costas or estado[alvo]["acao"] == "") and randf() < 0.4:
						iniciar_golpe(c, "ataque2", alvo)
					elif pode(c, "ataque"):
						iniciar_golpe(c, "ataque", alvo)
				return
			# bote: de 2 a 3,6 m, corre em linha até o alvo
			if L >= 2.0 and L <= 3.6 and sorte(d) < 0.4 and pode(c, "bote"):
				ficar(c, alvo); iniciar_golpe(c, "bote", alvo); return
			# bando: no máximo 2 atacando o mesmo herói (e o diretor); os outros rondam num anel de 1,9 m
			var atacando := 0
			for o in vivos():
				if o != c and ia.has(o) and ia[o].get("alvo") == alvo and ia[o]["st"] in ["tele", "ataca"]:
					atacando += 1
			if (atacando >= 2 or sem_vez) and L < 3.4:
				rondar(c, d, alvo, 1.9)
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
			# salto na marca (de longe) ou teia: quando os dois estão prontos, o sorteio decide
			var salto_ok: bool = L >= 2.6 and L <= 5.5 and sorte(d) < 0.55
			if salto_ok and pode(c, "salto"):
				ficar(c, alvo); iniciar_golpe(c, "salto", alvo); return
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
			if L <= 7.0 and L >= 2.4:
				var cuspindo := 0
				for o in vivos():
					if o != c and o.nome == "cultista" and ia[o]["st"] == "tele" and ia[o].get("alvo") == alvo:
						cuspindo += 1
				if cuspindo < 2:
					# rajada em cerco (às vezes) ou o piche de sempre
					if sorte(d) < 0.45 and pode(c, "rajada"):
						ficar(c, alvo); iniciar_golpe(c, "rajada", alvo); return
					if pode(c, "ataque"):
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
				if _vez_ocupada(c, "ataque"):
					rondar(c, d, alvo, 1.7); return
				ficar(c, alvo)
				if pode(c, "ataque2") and (frente_n(c, 1.8) >= 2 or randf() < 0.3):
					iniciar_golpe(c, "ataque2", alvo)
				elif pode(c, "ataque"):
					iniciar_golpe(c, "ataque", alvo)
				return
			if L < 1.8 and pode(c, "ataque2"):
				ficar(c, alvo); iniciar_golpe(c, "ataque2", alvo); return
			# chuva de esporos de meia distância
			if L >= 2.0 and L <= 5.0 and sorte(d) < 0.6 and pode(c, "chuva"):
				ficar(c, alvo); iniciar_golpe(c, "chuva", alvo); return
			# anda até o meio do grupo de heróis (a bomba lenta)
			var centro := Vector3.ZERO
			var hs := de_pe()
			for h_ in hs:
				centro += h_.global_position
			centro /= float(hs.size())
			ir(c, centro.lerp(alvo.global_position, 0.5), pouca)
		"guarda":
			# investida de escudo de média distância (antes de levantar a guarda)
			if L >= 2.8 and L <= 6.5 and sorte(d) < 0.6 and pode(c, "investida"):
				ficar(c, alvo); iniciar_golpe(c, "investida", alvo); return
			if L < 3.2 and L > 1.7 and sf >= int(d["guarda_cd"]):
				d["st"] = "guarda"; d["t0"] = sf; d["dur"] = 90 + randi() % 60
				assentar(c)
				tocar(c, sf, "guarda_alta", 1.0, true)
				estado[c]["acao"] = "guarda"
				return
			if L <= 1.7:
				ficar(c, alvo)
				# a varrida também sai contra um herói só (às vezes), e aí pode encadear na pancada
				if (frente_n(c, 1.9, -0.17) >= 2 or (sorte(d) < 0.35 and pode(c, "ataque"))) and pode(c, "ataque2"):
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
	if d.get("st", "") == "urro":
		return       # já urrando: cada golpe recomeçava o urro e o Carrasco ficava preso nele (sem fase 2)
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

func clip_golpe(n: String, atk: String) -> String:
	# v4: o clipe que o golpe toca (a chave do golpe não precisa ser o nome do clipe)
	return String((GOLPES[n][atk] as Dictionary).get("clip", atk))

func iniciar_golpe(c, atk: String, alvo, tele_q := 0, seguidor := false) -> void:
	# tele_q > 0: golpe encadeado (carga curta de tele_q quadros); seguidor: o bote de quem segue o bando
	var d: Dictionary = ia[c]
	var n: String = c.nome
	var g: Dictionary = GOLPES[n][atk]
	d["st"] = "tele"; d["t0"] = sf; d["alvo"] = alvo; d["atk"] = atk
	d["mira"] = alvo.global_position if alvo != null else c.global_position
	for k in ["inv", "pulo", "seq_em", "acertou", "miras"]:
		d.erase(k)
	var tele_anim: String = g["tele"]
	# telegrafia legível: o clipe de carga esticado (elites mais devagar); fúria, fase 2 e o afixo Veloz encurtam
	var vel: float = float(TELE_VEL.get(n, 0.8)) * float(g.get("tele_vel", 1.0))
	if sf < int(d["furia"]):
		vel *= 1.4
	if n == "carrasco" and int(d["fase"]) == 2:
		vel *= 1.25
	vel *= float(d.get("tele_k", 1.0))
	if tele_q > 0:
		vel = c.dur(tele_anim) * 60.0 / float(tele_q)
	d["tele"] = maxf(c.dur(tele_anim) * 60.0 / vel, 18.0 if tele_q <= 0 else float(tele_q))
	if int(g.get("n", 1)) > 1:
		d["miras"] = miras_de(c, d, g)
	assentar(c)
	tocar(c, sf, tele_anim, vel)
	estado[c]["acao"] = "tele"
	foto_golpe(c, atk, "t", int(float(d["tele"]) * 0.8))
	match n:
		"guarda": Som.tocar("elite_rugido", c.global_position, 1.0)
		"carrasco": Som.tocar("elite_rugido", c.global_position, 1.1, {"pitch": 0.7})
		"aranha": Som.tocar("aranha_chiado", c.global_position, 0.8, {"pitch": 1.25 if atk == "salto" else 1.0})
		"lanterneiro":
			if atk == "ataque2":
				Som.tocar("lanterneiro_isca", c.global_position, 1.0)
		"cultista": Som.tocar("bocalume_gorgolejo", c.global_position, 0.8, {"pitch": 0.7, "volume_db": -3.0})
		"brotado":
			if atk in ["ataque2", "chuva"]:
				Som.tocar("floracao", c.global_position, 0.6, {"pitch": 0.5 if atk == "ataque2" else 0.8, "volume_db": -6.0})
		_:
			if randf() < 0.6 or atk == "bote":
				Som.tocar("criatura_grunhido", c.global_position, 0.8, {"volume_db": -3.0, "pitch": 0.85 if atk == "bote" else 1.0})
	# bote em bando: os outros Afogados que rondam a até 4 m seguem com 8-16 q de atraso (não na Mata)
	if n == "afogado" and atk == "bote" and not seguidor and int(d.get("dific", 1)) >= 2:
		var nb := 0
		for o in vivos():
			if o != c and o.nome == "afogado" and ia[o]["st"] == "persegue" and dist2(o, c) < 4.0 and not ia[o].has("bando_em"):
				ia[o]["bando_em"] = sf + randi_range(8, 16)
				ia[o]["bando_alvo"] = alvo
				nb += 1
		if nb > 0:
			print("INIMIGO bando %d seguem o bote q%d" % [nb, sf])

func miras_de(c, d: Dictionary, g: Dictionary) -> Array:
	# vários projéteis: as marcas de pouso a partir da mira (cerco: no alvo e dos lados; chuva: em arco)
	var m: Vector3 = d["mira"]
	var dv: Vector3 = m - c.global_position; dv.y = 0
	var L := maxf(dv.length(), 0.6)
	var fw := dv / L
	var lado := Vector3(-fw.z, 0, fw.x)
	var r := []
	match String(g.get("padrao", "")):
		"cerco":
			var sl := float(g.get("lado", 1.3))
			r = [m, m + lado * sl, m - lado * sl]
		"chuva":
			var nn := int(g["n"])
			var passo := clampf(1.25 / L, 0.22, 0.6)
			for i in nn:
				var a := (float(i) - float(nn - 1) * 0.5) * passo
				var rr := L + (0.5 if i % 2 == 0 else -0.4)
				var q: Vector3 = c.global_position + (fw * cos(a) + lado * sin(a)) * rr
				var dq: Vector3 = q - m; dq.y = 0
				if dq.length() > float(g["alc"]):
					q = m + dq.normalized() * float(g["alc"])
				r.append(q)
		_:
			r = [m]
	for i in r.size():
		var q2: Vector3 = limitar(r[i], m)
		r[i] = Vector3(q2.x, 0, q2.z)
	return r

func tele_passo(c, d: Dictionary, k: float) -> void:
	var alvo = d["alvo"]
	var atk: String = d["atk"]
	var g: Dictionary = GOLPES[c.nome][atk]
	var forma: String = g["forma"]
	if alvo != null and not caido.has(alvo) and k < float(d["tele"]) * (0.5 if elite(c) else 0.7):
		virar_suave(c, alvo.global_position)
		if forma in ["piche", "teia", "salto", "chuva"]:
			d["mira"] = alvo.global_position
			if int(g.get("n", 1)) > 1:
				d["miras"] = miras_de(c, d, g)
	if k < float(d["tele"]):
		return
	# fim da carga: o golpe
	var n: String = c.nome
	d["st"] = "ataca"; d["t0"] = sf
	var clip := clip_golpe(n, atk)
	var cv := float(g.get("clip_vel", 1.0))
	var fw := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
	if forma == "investida":
		# corrida em linha: o clipe de corrida em laço; a trilha anda a cada quadro (investida_inimigo)
		assentar(c)
		var iq := int(g.get("inv_q", 20))
		d["inv"] = {"f0": sf, "f1": sf + iq, "fw": fw, "v": float(g["investida"]) / float(iq), "p0": trilha[c][0][1],
			"acertados": [], "fim_ok": false, "bateu": false}
		tocar(c, sf, clip, cv, true)
		d["contatos"] = []; d["feitos"] = 0; d["fim"] = sf + iq + 600; d["av"] = 0.0
		foto_golpe(c, atk, "g", int(iq * 0.5))
		if n == "guarda":
			Som.tocar("investida", c.global_position, 1.0, {"pitch": 0.75})
			Som.tocar("elite_rugido", c.global_position, 1.0, {"pitch": 0.9, "volume_db": -4.0})
		else:
			Som.tocar("aranha_bote", c.global_position, 0.9, {"pitch": 0.7})
		return
	var fc := ficha(c, clip)
	var av: float = float(fc.get("avanco", 0.0))
	if forma == "salto" and alvo != null:
		# o salto cai na marca: a animação leva 'avanco' m e a trilha leva o resto até o contato (limitar a cada passo)
		var dm: Vector3 = d["mira"] - c.global_position; dm.y = 0
		var dist := clampf(dm.length(), float(g.get("salto_min", 1.0)), float(g.get("salto_max", 3.2)))
		var yaw: float = atan2(dm.x, dm.z) if dm.length() > 0.05 else c.rotation.y
		assentar(c, yaw)
		c.rotation.y = yaw
		fw = Vector3(sin(yaw), 0, cos(yaw))
		var cq := maxi(int(float(fc.get("contato", 18)) / cv), 4)
		d["pulo"] = {"f0": sf, "f1": sf + cq, "de": trilha[c][0][1], "fw": fw, "dist": maxf(dist - av, 0.0), "h": float(g.get("pulo", 0.0))}
		d["mira"] = (trilha[c][0][1] as Vector3) + fw * dist      # a marca fica onde vai cair
	else:
		assentar(c)
	var dur_q: float = c.dur(clip) * 60.0 / cv
	var rec: Array = fc.get("recuperacao", [0, int(c.dur(clip) * 60.0)])
	var fim: int = sf + maxi(int(float(rec[1]) / cv), int(dur_q) - 2)
	tocar(c, sf, clip, cv, false, av)
	tocar(c, fim, anim_idle(c), 1.0, true)
	var cs := []
	if fc.has("contatos"):
		for q in fc["contatos"]:
			cs.append(sf + int(float(q) / cv))
	else:
		cs.append(sf + int(float(fc.get("contato", 6)) / cv))
	d["contatos"] = cs; d["feitos"] = 0; d["fim"] = fim; d["av"] = av
	foto_golpe(c, atk, "g", int((int(cs[0]) - sf) * 0.5) if forma == "salto" else int(cs[0]) - sf + 2)
	# encadear: decidido agora (sai depois do trecho ativo, antes da recuperação inteira)
	if g.has("seq") and int(d.get("dific", 9)) >= int(g.get("seq_min", 0)) and int(d.get("fase", 1)) >= int(g.get("seq_fase", 0)) \
			and randf() < float(g.get("seq_p", 1.0)):
		var ativo_f: int = int((fc.get("ativo", [0, 0]) as Array)[1])
		d["seq_em"] = maxi(int(cs[-1]), sf + int(float(ativo_f) / cv)) + 8
	match n:
		"guarda", "carrasco":
			Som.tocar("carrasco_swing" if n == "carrasco" else "escorador_swing_pesado", c.global_position, 1.2, {"atraso_s": maxf(float(cs[0] - sf) / 60.0 - 0.12, 0.0)})
		"aranha":
			Som.tocar("aranha_bote" if atk in ["ataque", "salto"] else "teia_lancar", c.global_position, 1.0, {"pitch": 0.85 if atk == "salto" else 1.0})
		"cultista":
			if atk == "ataque":
				Som.tocar("cultista_cuspe", c.global_position, 1.0)
			elif atk == "rajada":
				for i in 3:
					Som.tocar("cultista_cuspe", c.global_position, 1.0, {"atraso_s": 0.09 * i, "pitch": 1.0 + 0.08 * i})
			else:
				Som.tocar("bocalume_ataque", c.global_position, 0.9, {"pitch": 1.2})
		"brotado":
			Som.tocar("brotado_esporos" if atk in ["ataque2", "chuva"] else "bocalume_ataque", c.global_position, 1.0, {"pitch": 0.75 if atk == "ataque" else (1.2 if atk == "chuva" else 1.0)})
		"lanterneiro":
			if atk == "ataque":
				Som.tocar("bocalume_ataque", c.global_position, 1.0)
		_:
			Som.tocar("bocalume_ataque", c.global_position, 1.0)

var fotos_golpe := {}
func foto_golpe(c, atk: String, quando: String, atraso: int) -> void:
	# teste (fotos_golpes=N com fotos=<pasta>): as N primeiras cargas ("t") e golpes ("g") de cada golpe viram foto
	var nmax: int = int(M.arg("fotos_golpes", 0)) if M != null else 0
	if nmax <= 0:
		return
	var k := "%s_%s_%s" % [c.nome, atk, quando]
	var nf := int(fotos_golpe.get(k, 0))
	if nf >= nmax:
		return
	fotos_golpe[k] = nf + 1
	var nm := "%s%d" % [k, nf]
	contato(sf + maxi(atraso, 1), func():
		var fp = get("fotos_pedidas")
		if fp is Array:
			fp.append(nm))

func dist_seg(p: Vector3, a: Vector3, b: Vector3) -> float:
	# distância (no chão) do ponto ao segmento a-b
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return (ap - ab * t).length()

func investida_inimigo(c, d: Dictionary) -> void:
	# a corrida anda a cada quadro com limitar() (desliza na beira, para na parede) e acerta cada herói 1 vez
	var iv: Dictionary = d["inv"]
	if bool(iv["fim_ok"]):
		return
	var g: Dictionary = GOLPES[c.nome][d["atk"]]
	var fw: Vector3 = iv["fw"]
	if sf < int(iv["f1"]) and ds > 0.0:
		var p0: Vector3 = trilha[c][-1][1]
		var passo := float(iv["v"]) * ds
		var p1: Vector3 = limitar(p0 + fw * passo, p0); p1.y = 0.0
		trilha[c] = [[0, p1, atan2(fw.x, fw.z)]]
		if (p1 - p0).length() < passo * 0.35:
			iv["bateu"] = true       # parede, coluna ou beira: a investida para ali
			iv["f1"] = sf
		var larg := float(g.get("larg", 0.5))
		for b in de_pe():
			if b in iv["acertados"]:
				continue
			if dist_seg(b.global_position, p0 - fw * 0.1, p1 + fw * 0.45) < larg:
				(iv["acertados"] as Array).append(b)
				var dvb: Vector3 = b.global_position - p1; dvb.y = 0
				var lado := Vector3(-fw.z, 0, fw.x) * (1.0 if dvb.dot(Vector3(-fw.z, 0, fw.x)) >= 0.0 else -1.0)
				var esquivou: bool = sf < int(invul.get(b, -1))     # atravessou com a esquiva: conta como erro
				if acerta_heroi(c, b, float(g["dano"]), fw * 0.6 + lado * 0.8, float(g.get("kb", 0.5)), not elite(c)):
					if not esquivou:
						d["acertou"] = true
					if c.nome == "guarda":
						Som.tocar("escorador_impacto_final", b.global_position + Vector3(0, 0.6, 0), 1.0, {"alvo": "pedra"})
						J.tremer(0.3, fw)
				else:
					iv["f1"] = sf       # o escudo do Cavaleiro segurou: a corrida para
		if int(sf) % 4 == 0:
			poeira_em(chao(p1), 3 if c.nome != "guarda" else 5, 0.45)
		if c.nome == "guarda" and int(sf) % 9 == 0:
			Som.tocar("passo_pedra", c.global_position, 1.3, {"volume_db": -2.0})
	if sf >= int(iv["f1"]):
		iv["fim_ok"] = true
		assentar(c, atan2(fw.x, fw.z))
		var fim_clip := String(g.get("clip_fim", ""))
		if bool(iv["bateu"]) and c.nome == "guarda":
			J.tremer(0.25, fw); poeira_em(chao(c.global_position + fw * 0.5), 8, 0.8)
			Som.tocar("escorador_impacto_final", c.global_position + fw * 0.5, 0.9, {"alvo": "pedra", "volume_db": -3.0})
		if fim_clip != "":
			# termina num golpe curto (o tapa do Afogado): contato e recuperação do clipe
			var fc := ficha(c, fim_clip)
			var av := float(fc.get("avanco", 0.0))
			var fim: int = sf + maxi(int((fc.get("recuperacao", [0, 30]) as Array)[1]), int(c.dur(fim_clip) * 60.0) - 2)
			tocar(c, sf, fim_clip, 1.0, false, av)
			tocar(c, fim, anim_idle(c), 1.0, true)
			d["contatos"] = [sf + int(fc.get("contato", 6))]; d["feitos"] = 0; d["fim"] = fim; d["av"] = av
		else:
			tocar(c, sf, anim_idle(c), 1.0, true)
			var errou := int(g.get("cansa", 0)) > 0 and not bool(d.get("acertou", false))
			d["contatos"] = []; d["feitos"] = 0; d["fim"] = sf + (4 if errou else 28)
			print("INIMIGO golpe %s %s %s q%d" % [c.nome, d["atk"], "acertou" if d.get("acertou", false) else ("bateu" if iv["bateu"] else "errou"), sf])

func pulo_inimigo(c, d: Dictionary) -> void:
	# o salto anda pela trilha até o contato (limitar a cada passo: nunca cai no abismo); o arco vertical é do surge_y
	var pl: Dictionary = d["pulo"]
	if bool(pl.get("fim", false)) or ds <= 0.0:
		return
	var u := clampf((s - float(pl["f0"])) / maxf(float(int(pl["f1"]) - int(pl["f0"])), 1.0), 0.0, 1.0)
	var p0: Vector3 = trilha[c][-1][1]
	var quer: Vector3 = (pl["de"] as Vector3) + (pl["fw"] as Vector3) * float(pl["dist"]) * u
	var p1: Vector3 = limitar(quer, p0); p1.y = 0.0
	trilha[c] = [[0, p1, trilha[c][-1][2]]]
	if u >= 1.0:
		pl["fim"] = true

func recarga(c, d: Dictionary, atk: String) -> void:
	var g: Dictionary = GOLPES[c.nome][atk]
	var cd: Array = g["cd"]
	var mult := 0.7 if (c.nome == "carrasco" and int(d["fase"]) == 2) else 1.0
	mult *= float(d.get("cd_k", 1.0))                        # afixo Veloz
	if g.has("min") and int(d.get("dific", 4)) <= 1:
		mult *= 1.4                                           # golpes novos na Mata: mais espaçados
	d["cd"][atk] = sf + int(float(randi_range(int(cd[0]), int(cd[1]))) * mult)
	d["cd_geral"] = sf + 24 + randi() % 30

func encadear(c, d: Dictionary) -> bool:
	# sequência: o golpe seguinte sai com carga curta se o alvo estiver na faixa de distância (e com recarga pronta)
	var g: Dictionary = GOLPES[c.nome][d["atk"]]
	var prox: String = g["seq"]
	var alvo = d.get("alvo")
	if alvo == null or caido.has(alvo) or fora(alvo):
		return false
	var L := dist2(c, alvo)
	var faixa: Array = g.get("seq_dist", [0.0, 99.0])
	if L < float(faixa[0]) or L > float(faixa[1]) or sf < int(d["cd"].get(prox, 0)):
		return false
	recarga(c, d, String(d["atk"]))
	print("INIMIGO encadeia %s %s -> %s q%d" % [c.nome, d["atk"], prox, sf])
	iniciar_golpe(c, prox, alvo, int(g.get("seq_tele", 20)))
	return true

func cansar(c, q: int) -> void:
	# a investida do Guarda errou: sem fôlego, atordoado e de costas para quem desviou (punição pelas costas)
	var d: Dictionary = ia[c]
	assentar(c)
	agenda[c] = []
	tocar(c, sf, "atordoado", 1.0, true)
	d["st"] = "dano"; d["t0"] = sf; d["dur"] = q
	estado[c]["acao"] = "dano"
	hud.numero(c.global_position + Vector3(0, float(FI[c.nome]["alt"]) + 0.35, 0), "cansado!", Color(1.0, 0.9, 0.5), 22)
	Som.tocar("criatura_grunhido", c.global_position, 1.0, {"pitch": 0.6})
	print("INIMIGO cansado %s q%d" % [c.nome, sf])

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
	# o corpo no contato: a trilha + o avanço da animação (no salto a trilha já levou o resto do pulo)
	var o: Vector3 = c.global_position + fw * float(d.get("av", 0.0))
	var dano: float = float(g["dano"])
	var kbm: float = float(g.get("kb", 0.0))
	var acertou := false
	var ja: Array = (d["inv"]["acertados"] as Array) if d.has("inv") else []
	match forma:
		"piche", "teia":
			var de: Vector3 = c.osso_global("boca" if forma == "piche" else "fiandeira").origin
			# v4: vários projéteis (rajada em cerco), voo escalonado de 5 q; o piche deixa a marca de pouso no chão
			var lista: Array = d["miras"] if d.has("miras") else [d["mira"]]
			for i in lista.size():
				var para: Vector3 = lista[i]
				para = Vector3(para.x, h(para.x, para.z) + 0.05, para.z)
				var vel: float = 3.6 if forma == "piche" else 6.5
				var voo: int = maxi(8, int(de.distance_to(para) / vel * 60.0)) + 5 * i
				var pj := {"tipo": forma, "de": de, "para": para, "f0": sf, "f1": sf + voo, "dono": c, "arco": 1.0 if forma == "piche" else 0.25}
				if forma == "piche":
					pj["mk"] = proj_n
					proj_n += 1
				projeteis.append(pj)
			print("INIMIGO golpe %s %s lancou %d q%d" % [n, atk, lista.size(), sf])
			return
		"chuva":
			# v4: bolas de esporo em arco; cada uma vira uma nuvem pequena onde cai (perigos_passo)
			var de2: Vector3 = c.osso_global("saco1").origin
			var lista2: Array = d["miras"] if d.has("miras") else [d["mira"]]
			for i in lista2.size():
				var para2: Vector3 = lista2[i]
				para2 = Vector3(para2.x, h(para2.x, para2.z) + 0.05, para2.z)
				var voo2: int = maxi(16, int(de2.distance_to(para2) / 4.0 * 60.0)) + 4 * i
				projeteis.append({"tipo": "esporo", "de": de2, "para": para2, "f0": sf, "f1": sf + voo2, "dono": c, "arco": 1.5,
					"R": float(g.get("raio", 0.85)), "dano": dano, "mk": proj_n})
				proj_n += 1
			print("INIMIGO golpe %s %s lancou %d q%d" % [n, atk, lista2.size(), sf])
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
		"investida":
			forma = "cone"     # o tapa no fim da corrida (quem já foi atropelado não toma de novo)
	var atingidos := []
	for b in de_pe():
		if b in ja:
			continue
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
		atingidos.append(b)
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
		var pesado := forma == "salto" and n == "carrasco"      # o salto da Aranha é leve
		if pesado:
			tr = 0.75
		J.golpe({"tremor": tr, "hitstop": 3 if n != "carrasco" else 5, "zoom": 0.04 if pesado else 0.015, "peso": "pesado"}, chao(cen2), Vector3.DOWN, null, c, n)
		poeira_em(cen2, 16 if pesado else 8, 1.3 if pesado else 0.9)
		J.choque_cenario(chao(cen2), 0.4 + tr * 0.5, 3.0)
		if n == "carrasco":
			Som.tocar("carrasco_impacto", chao(cen2) + Vector3(0, 0.3, 0), 1.0 + 0.2 * float(forma == "salto"))
		elif n == "guarda":
			Som.tocar("escorador_impacto_final", pc_, 1.0, {"alvo": "pedra", "volume_db": -3.0})
		else:
			Som.tocar("aterrissagem_pesada", chao(cen2), 0.6, {"volume_db": -4.0})
	if bool(d.get("acertou", false)):
		acertou = true       # a investida já atropelou alguém na corrida
	print("INIMIGO golpe %s %s %s q%d" % [n, atk, "acertou" if acertou else "errou", sf])
	if acertou and not elite(c):
		Som.tocar("acerto_carne_leve", pc_, 0.8)
	# v4: o salto do Carrasco solta a onda de choque (quem já tomou o salto não toma a onda)
	if forma == "salto" and g.has("onda"):
		var od: Dictionary = g["onda"]
		ondas.append({"p": chao(o), "r0": float(od["r0"]), "v": float(od["v"]), "rmax": float(od["rmax"]), "dano": float(od["dano"]),
			"f0": sf, "acertados": atingidos, "id": ondas_id, "dono": c})
		ondas_id += 1
		Som.tocar("aterrissagem_pesada", chao(o), 0.8, {"volume_db": 2.0})
		foto_golpe(c, "onda", "a", 10)
		foto_golpe(c, "onda", "b", 24)
		print("INIMIGO golpe %s onda q%d" % [n, sf])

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
		elif p["tipo"] == "esporo":
			# a bola de esporo vira uma nuvem pequena (o 1º dano sai 20 q depois: dá para sair de dentro)
			nuvens.append({"p": para + Vector3(0, 0.1, 0), "R": float(p["R"]), "f0": sf, "f1": sf + 150, "dano": float(p["dano"]),
				"prox": sf + 20, "pequena": true})
			Som.tocar("chuva_cai", para, 0.7, {"volume_db": -9.0, "pitch": 0.7})
			poeira_em(para, 3, 0.35)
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
	# v4: onda de choque (salto do Carrasco): o anel cresce e fere quem a frente cruza; com i-frames (esquiva) atravessa
	var vivas := []
	for o in ondas:
		var r := float(o["r0"]) + float(o["v"]) * (s - float(o["f0"]))
		if r > float(o["rmax"]):
			continue
		vivas.append(o)
		var op: Vector3 = o["p"]
		for b in de_pe():
			if b in o["acertados"]:
				continue
			var dvb: Vector3 = b.global_position - op; dvb.y = 0
			if absf(dvb.length() - r) < 0.35:
				(o["acertados"] as Array).append(b)
				var esquivou: bool = sf < int(invul.get(b, -1))
				dano_heroi(b, float(o["dano"]), dvb.normalized(), "onda")
				if not esquivou and not caido.has(b):
					kb[b].append([sf, dvb.normalized() * 0.45, 12])
	ondas = vivas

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
		elif p["tipo"] == "esporo":
			# bola de esporo: tufo verde com um miolo que brilha e um rastro de pó
			fx.pt(Fx.VEU, Fx.SOPRO, pos, 0.3, 0.15, 35.0 + float(p["mk"]), f * 0.05, Color(0.62, 0.8, 0.4), 0.95)
			fx.pt(Fx.ADD, Fx.MOTE, pos, 0.1, 0.0, 36.0, 0.0, Color(0.85, 1.0, 0.55), 1.3)
			for i in 2:
				var uu2 := maxf(u - 0.06 * (i + 1), 0.0)
				var pp4: Vector3 = de.lerp(para, uu2) + Vector3(0, 4.0 * uu2 * (1.0 - uu2) * float(p["arco"]), 0)
				fx.pt(Fx.VEU, Fx.SOPRO, pp4, 0.16 - 0.04 * i, 0.5 + 0.2 * i, 37.0 + i, 0.0, Color(0.55, 0.7, 0.38), 0.6)
		else:
			fx.pt(Fx.SOLIDO, Fx.MOTE, pos, 0.2, 0.0, 33.0, 0.0, Color(0.92, 0.9, 0.98), 1.2)
			fx.pe(Fx.ADD, Fx.RISCO, pos - (para - de).normalized() * 0.25, (para - de).normalized() * 0.25, 0.03, 0.0, 34.0, Color(0.9, 0.9, 1.0), 0.8)
		# v4: a marca de pouso fica no chão durante o voo (piche e esporo): dá para ler o cerco e a chuva
		if p.has("mk"):
			var esp: bool = p["tipo"] == "esporo"
			var keyp := (440100 if esp else 440000) + int(p["mk"]) % 12
			var nmp := "voo_e" if esp else "voo_p"
			var cp := Vector3(para.x, h(para.x, para.z), para.z)
			fx.marca_externa(keyp, nmp, cp, float(p.get("R", 0.75)), 6, {"prog": 1.0, "idade": 0.0, "setor": -1.0, "larg": 0.0,
				"cor": Color(0.55, 0.85, 0.35) if esp else Color(0.94, 0.24, 0.62)})
			fx._nos["%d:%s" % [keyp, nmp]].global_position = cp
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
		var pequena: bool = q.get("pequena", false)
		var nn := (10 if not q.get("estouro", false) else 14) if not pequena else 6
		for i in nn:
			var ang := Fx.hh(i, 611) * TAU + kk * 0.01
			var r := sqrt(Fx.hh(i, 612)) * float(q["R"]) * (0.6 + 0.4 * clampf(kk / 20.0, 0.0, 1.0))
			var pp: Vector3 = (q["p"] as Vector3) + Vector3(cos(ang) * r, 0.2 + 0.5 * Fx.hh(i, 613) + 0.004 * kk, sin(ang) * r)
			fx.pt(Fx.VEU, Fx.SOPRO, pp, (0.45 + 0.35 * Fx.hh(i, 614)) * (1.0 + 0.004 * kk) * (0.75 if pequena else 1.0), clampf(kk / vida_q, 0.0, 0.9), Fx.hh(i, 615) + 7.0, 0.0, cn, a)
		if not q.get("estouro", false):
			for i in (6 if not pequena else 3):
				var ph := fposmod(kk / 70.0 + Fx.hh(i, 616), 1.0)
				var pp2: Vector3 = (q["p"] as Vector3) + Vector3((Fx.hh(i, 617) - 0.5) * 1.6, ph * 1.3, (Fx.hh(i, 618) - 0.5) * 1.6) * (0.6 if pequena else 1.0)
				fx.pt(Fx.ADD, Fx.MOTE, pp2, 0.05 * (1.0 - ph), ph, Fx.hh(i, 619), 0.0, Color(0.8, 1.0, 0.5), 1.2 * a)
	# heróis presos na teia: fios brancos em volta
	for b in herois:
		if b.visible and sf < int(preso_ate.get(b, -1)):
			for i in 6:
				var ang2 := i * TAU / 6.0 + f * 0.02
				var pp3: Vector3 = b.global_position + Vector3(cos(ang2) * 0.3, 0.25 + 0.12 * (i % 3), sin(ang2) * 0.3)
				fx.pe(Fx.SOLIDO, Fx.RISCO, pp3, Vector3(-sin(ang2), 0.15, cos(ang2)) * 0.14, 0.025, 0.0, 40.0 + i, Color(0.92, 0.92, 1.0), 1.1)
	# quem vai estourar (o Brotado e o afixo Explosivo): anel magenta crescendo no chão e o corpo piscando no pavio
	for c in inimigos:
		if ia.has(c) and ia[c]["st"] == "morto" and ia[c].has("estouro") and sf < int(ia[c]["estouro"]) and sf >= int(ia[c].get("estouro_t0", 0)):
			var u2 := clampf(float(sf - int(ia[c]["estouro_t0"])) / maxf(float(int(ia[c]["estouro"]) - int(ia[c]["estouro_t0"])), 1.0), 0.0, 1.0)
			var key := 420000 + inimigos.find(c)
			fx.marca_externa(key, "estouro", chao(c.global_position), 1.6, 6, {"prog": eo(u2), "idade": 0.0, "cor": Fx.MAGENTA, "setor": -1.0, "larg": 0.0})
			fx._nos["%d:estouro" % key].global_position = chao(c.global_position)
			if c.nome != "brotado" and (sf - int(ia[c]["estouro_t0"])) % maxi(12 - int(u2 * 8.0), 3) == 0:
				c.flash(2)
	# v4: onda de choque: anel magenta no chão (fx_chao desenho 6, modo anel) + poeira na frente
	for o in ondas:
		var r := float(o["r0"]) + float(o["v"]) * (s - float(o["f0"]))
		var R := float(o["rmax"])
		var op: Vector3 = o["p"]
		var keyo := 430000 + int(o["id"]) % 4
		fx.marca_externa(keyo, "onda", op, R, 6, {"prog": clampf(r / R, 0.0, 1.0), "idade": 0.0, "cor": Fx.MAGENTA, "setor": -1.0, "larg": -0.35 / R})
		fx._nos["%d:onda" % keyo].global_position = op
		var ko := f - int(o["f0"])
		if ko < 14:
			fx.pt(Fx.ADD, Fx.ANEL_CHAO, op + Vector3(0, 0.05, 0), (r + 0.3) / 0.43, float(ko) / 14.0, 38.0, 0.0, Fx.MAGENTA, 1.2)
		for i in 12:
			var ang3 := float(i) * TAU / 12.0 + Fx.hh(int(o["id"]), 620 + i) * 0.4
			var pq := op + Vector3(cos(ang3) * r, 0.0, sin(ang3) * r)
			pq.y = h(pq.x, pq.z) + 0.15
			fx.pt(Fx.VEU, Fx.SOPRO, pq, 0.35 + 0.15 * Fx.hh(i, 621), clampf(r / R, 0.0, 0.85), 39.0 + i, 0.0, Fx.POEIRA, 0.85 * (1.0 - r / R))

# ------------------------------------------------------------------ IA dos companheiros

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
		herois_passo()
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
	elif d["st"] == "ataca" and d.has("pulo"):
		# v4: o arco vertical do salto (a Aranha deixa de deslizar no chão)
		var pl: Dictionary = d["pulo"]
		var hp := float(pl["h"])
		if hp > 0.0:
			var u2 := clampf((s - float(pl["f0"])) / maxf(float(int(pl["f1"]) - int(pl["f0"])), 1.0), 0.0, 1.0)
			c.position.y += 4.0 * hp * u2 * (1.0 - u2)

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
	# o magenta dos inimigos pulsa na telegrafia e o chão marca a ÁREA do golpe que vem (cresce até a borda); a
	# investida e o salto mantêm a marca cheia enquanto se movem
	if diretor_dbg < 0:
		diretor_dbg = 1 if (M != null and M.arg("diretor", 0) == 1) else 0
		if M != null and int(M.arg("semente_ia", 0)) > 0:
			seed(int(M.arg("semente_ia", 0)))      # teste: sorteios da IA repetíveis (captura = corrida sem render)
	if diretor_dbg == 1 and fase == "jogo":
		diretor_conferir()
		medir_dano()
	for c in inimigos:
		if not em_jogo.has(c) or morto.has(c) or not ia.has(c):
			continue
		var d: Dictionary = ia[c]
		if d["st"] == "tele":
			var u := clampf((s - float(d["t0"])) / float(d["tele"]), 0.0, 1.0)
			c.todos("emis_k", 1.8 + 1.4 * (0.5 + 0.5 * sin(s * 0.9)) + 0.8 * u)
			tele_marcas(c, d, u)
		elif d["st"] == "ataca" and ((d.has("inv") and not bool(d["inv"]["fim_ok"])) or (d.has("pulo") and not bool(d["pulo"].get("fim", false)))):
			tele_marcas(c, d, 1.0)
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

var _md_prev := {}
var _md_tot := 0.0
var _md_quedas := 0
var _md_ult := -1
func medir_dano() -> void:
	# teste (diretor=1): dano total recebido pelos heróis e quedas, a cada 10 s (balanceamento)
	for b in herois:
		var v := float(vida_h.get(b, 0.0))
		var p := float(_md_prev.get(b, v))
		if v < p - 0.001:
			_md_tot += p - v
			if v <= 0.0:
				_md_quedas += 1
		_md_prev[b] = v
	if sf % 600 == 0 and sf != _md_ult:
		_md_ult = sf
		print("DANO q%d total %.1f quedas %d onda %d" % [sf, _md_tot, _md_quedas, onda])

var diretor_dbg := -1
var diretor_max := [0, 0]
func diretor_conferir() -> void:
	# teste (diretor=1): conta por quadro os comuns em carga/ataque contra cada herói e avisa se passar do limite
	for b in herois:
		var nc := 0; var nd := 0
		for c in vivos():
			if elite(c) or not ia.has(c) or not (String(ia[c]["st"]) in ["tele", "ataca"]) or ia[c].get("alvo") != b or not ia[c].has("atk"):
				continue
			if String(GOLPES[c.nome][ia[c]["atk"]]["forma"]) in VEZ_DIST:
				nd += 1
			else:
				nc += 1
		if nc > int(diretor_max[0]) or nd > int(diretor_max[1]):
			diretor_max = [maxi(nc, int(diretor_max[0])), maxi(nd, int(diretor_max[1]))]
			print("DIRETOR max corpo %d dist %d (q%d %s)" % [diretor_max[0], diretor_max[1], sf, b.nome])
		if nc > (2 if qualidade == 0 else 3) or nd > 1:
			print("DIRETOR EXCEDEU corpo %d dist %d q%d %s" % [nc, nd, sf, b.nome])

func tele_marcas(c, d: Dictionary, u: float) -> void:
	# v4: a marca tem a FORMA REAL do golpe (fx_chao desenho 6): cone e arco em SETOR a partir do corpo, linha e
	# investida em FAIXA (cresce do começo para a ponta), um disco por projétil. Chave por inimigo, golpe e marca
	# (300000 + i*32 + golpe*4 + j): cada nó tem um raio fixo (a grade da marca é criada no 1º uso).
	var n: String = c.nome
	var atk: String = d["atk"]
	var g: Dictionary = GOLPES[n][atk]
	var fw := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
	var p: Vector3 = c.global_position
	if d.has("inv"):
		fw = d["inv"]["fw"]
		p = d["inv"]["p0"]
	var base := 300000 + inimigos.find(c) * 32 + (GOLPES[n] as Dictionary).keys().find(atk) * 4
	var marcas := []      # [centro, R, {setor, larg}]
	match String(g["forma"]):
		"cone":
			var av := float(ficha(c, clip_golpe(n, atk)).get("avanco", 0.0))
			marcas.append([p + fw * av, float(g["alc"]), {"setor": float(g["cone"])}])
		"arco":
			marcas.append([p, float(g["alc"]), {"setor": float(g["cone"])}])
		"area":
			marcas.append([p + fw * float(g["alc"]), float(g["raio"]), {}])
		"linha":
			var av2 := float(ficha(c, clip_golpe(n, atk)).get("avanco", 0.0))
			var R := (float(g["alc"]) + 0.3) * 0.5
			marcas.append([p + fw * (av2 - 0.3 + R), R, {"larg": float(g["larg"]) / R}])
		"investida":
			var R2 := (float(g["investida"]) + float(g.get("alc", 0.5))) * 0.5
			marcas.append([p + fw * R2, R2, {"larg": float(g["larg"]) / R2}])
		"giro":
			marcas.append([p, float(g["raio"]), {}])
		"salto":
			# na carga, a marca já fica no alcance do pulo (salto_min..salto_max): fugir para além dele é desviar
			var cm: Vector3 = d["mira"]
			if d["st"] == "tele":
				var dm: Vector3 = cm - p; dm.y = 0
				if dm.length() > 0.05:
					cm = p + dm.normalized() * clampf(dm.length(), float(g.get("salto_min", 1.0)), float(g.get("salto_max", 3.2)))
			marcas.append([cm, float(g["raio"]), {}])
		"piche", "teia":
			for m in d.get("miras", [d["mira"]]):
				marcas.append([m, 0.75, {}])
		"chuva":
			for m in d.get("miras", [d["mira"]]):
				marcas.append([m, float(g.get("raio", 0.85)), {}])
		"nuvem":
			marcas.append([p + fw * 1.0, 1.15, {}])
		"puxa":
			marcas.append([p, 4.0, {}])
	var nome := "tele_" + atk
	for j in mini(marcas.size(), 4):
		var mk: Array = marcas[j]
		var centro := chao(mk[0])
		var par := {"prog": eo(u), "idade": 0.0, "cor": Color(0.94, 0.24, 0.62), "setor": -1.0, "larg": 0.0, "setor_dir": Vector2(fw.x, fw.z)}
		par.merge(mk[2], true)
		fx.marca_externa(base + j, nome, centro, float(mk[1]), 6, par)
		fx._nos["%d:%s" % [base + j, nome]].global_position = centro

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


