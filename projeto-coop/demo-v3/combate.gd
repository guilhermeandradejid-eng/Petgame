extends "res://jogo.gd"
# COMBATE v3 (resposta ao teste do usuário: "os ataques ficam com o personagem fixo no chão, a gameplay é meio travada",
# "efeitos de ataques saindo do ar", "mais habilidades", "a mecânica de passar a corda não fez sentido").
#   - Controle FLUIDO estilo Hades: corrida com aceleração e freio, andar e mirar DURANTE o combo (cada golpe dá um
#     avanço curto na direção do input), qualquer golpe cancela em esquiva (básicos a qualquer quadro; especiais
#     depois do ativo), buffer de entrada de 150 ms, esquiva com i-frames, rastro e esquiva perfeita, mira assistida.
#   - 3 HABILIDADES por classe com recarga (K, L, U no PC; 3 botões em volta do Ataque no toque), cada uma com clipe
#     próprio (anim_habilidades.gd), hierarquia de impacto e som. O "Passar item" saiu: o co-op está nas reações de
#     matéria (Gelo + Raio, raio na água...), em reviver e nas Metades.
#   - EFEITOS ANCORADOS: o golpe nasce no osso da arma / no ponto de contato no alvo; o que é do chão nasce no chão;
#     flechas e raios saem do arco / do cristal; golpe no vazio não desenha impacto no ar.
#   - JUICE: hit-stop por peso, tremor direcional, flash, knockback com fricção, partículas no ponto, números
#     estilizados (crítico, matéria, reação), câmera que antecipa o input, vibração, esquiva perfeita, recarga pronta.
#   - PENDURICALHOS (relíquias, reliquias/*.gd + dados/): Cinto e Status em cada herói, Status em cada inimigo,
#     BarramentoCombate (ganchos), Quimica (reações e chão) e Sorteio; escolha 1 de 3 (baú: tecla G).
# API para a fase (veja COMBATE.md): conceder_penduricalho(), abrir_bau(), fase_respiracao(), carga_mudou(),
# pintar_celula(), e os sinais penduricalho_escolhido / habilidade_usada / reacao.
signal penduricalho_escolhido(heroi, id)
signal habilidade_usada(heroi, id)
signal reacao_ocorreu(nome, ctx)

const Cinto = preload("res://reliquias/cinto.gd")
const StatusN = preload("res://reliquias/status.gd")
const AH = preload("res://anim_habilidades.gd")

# ---- movimento (m/s, m/s², quadros de 60 Hz)
const VEL_CORRE := 4.1
const VEL_ANDA := 1.7
const ACEL := 32.0
const FREIO := 40.0
const VEL_GOLPE := 0.42        # fração da corrida enquanto ataca (anda e mira durante o combo)
const BUFFER_Q := 9            # 150 ms
const ESQ_DIST := 2.8
const ESQ_Q := 13
const ESQ_IFRAME := 13
const ESQ_CARGAS := 2
const ESQ_RECARGA := 54        # quadros por carga
const PERFEITA_Q := 8          # o golpe chegou até 8 quadros depois do início da esquiva = perfeita
const RECARGA_POR_ACERTO := 0.1  # s tirados das recargas a cada acerto (a habilidade também carrega batendo)
const COMBO_H := {"cavaleiro": ["ataque1", "ataque2", "ataque3", "ataque2"], "arqueira": ["ataque2", "ataque1", "ataque2", "ataque1"],
	"maga": ["ataque1", "ataque2", "ataque1", "ataque2"], "clerigo": ["ataque1", "ataque2", "ataque3", "ataque1"]}
# alcance e cone da mira assistida dos básicos
const MIRA := {"cavaleiro": [2.6, 0.45], "clerigo": [2.5, 0.45], "arqueira": [11.0, 0.8], "maga": [9.0, 0.7]}
# HABILIDADES: id, nome, recarga (quadros), tecla. Números de dano em "golpes" (golpe leve = 1).
const HABS := {
	"cavaleiro": [{"id": "pancada", "nome": "Pancada de Escudo", "curto": "Aparar", "cd": 150}, {"id": "investida", "nome": "Investida", "curto": "Investida", "cd": 300},
		{"id": "grito", "nome": "Grito de Guerra", "curto": "Grito", "cd": 600}],
	"arqueira": [{"id": "tiro_carregado", "nome": "Flecha-Arpão", "curto": "Arpão", "cd": 180}, {"id": "flecha_gelo", "nome": "Flecha de Gelo", "curto": "Gelo", "cd": 300},
		{"id": "salto_chuva", "nome": "Salto e Chuva", "curto": "Chuva", "cd": 420}],
	"maga": [{"id": "arco_voltaico", "nome": "Arco Voltaico", "curto": "Arco", "cd": 300}, {"id": "cadeia", "nome": "Corrente em Cadeia", "curto": "Cadeia", "cd": 240},
		{"id": "lampejo", "nome": "Lampejo", "curto": "Lampejo", "cd": 200}],
	"clerigo": [{"id": "esmagamento", "nome": "Salto do Juízo", "curto": "Juízo", "cd": 240}, {"id": "bencao", "nome": "Santuário", "curto": "Santuário", "cd": 540},
		{"id": "martelo", "nome": "Martelo Sagrado", "curto": "Martelo", "cd": 540}],
}
# hierarquia de impacto das habilidades: [nível 0/1/2, hit-stop, tremor, zoom, câmera lenta, knockback m, atordoa q]
const IMPACTO := {
	"pancada": [2, 10, 0.62, 0.05, 12, 1.1, 60], "investida": [1, 4, 0.26, 0.012, 0, 1.3, 34], "grito": [1, 6, 0.45, 0.03, 0, 0.8, 30],
	"tiro_carregado": [2, 8, 0.55, 0.045, 12, 1.0, 50], "flecha_gelo": [1, 4, 0.2, 0.02, 0, 0.2, 20], "chuva": [0, 2, 0.08, 0.0, 0, 0.15, 14],
	"arco_voltaico": [2, 10, 0.7, 0.06, 16, 0.6, 50], "cadeia": [1, 4, 0.28, 0.015, 0, 0.2, 30], "lampejo": [1, 5, 0.3, 0.02, 0, 0.5, 36],
	"esmagamento": [2, 9, 0.7, 0.05, 12, 0.0, 60], "bencao": [1, 4, 0.3, 0.02, 0, 0.8, 30], "martelo": [2, 12, 0.8, 0.06, 16, 1.2, 70],
	"estilhaco": [2, 8, 0.6, 0.05, 8, 0.6, 50], "corrente": [1, 5, 0.32, 0.02, 0, 0.2, 50],
	# v4 variações de ataque: carga (parcial / cheia), golpe de esquiva, contra-ataque e finalizadores ritmados
	"giro": [1, 4, 0.34, 0.015, 0, 0.8, 26], "giro_cheio": [2, 6, 0.5, 0.035, 0, 1.15, 40],
	"leque": [1, 3, 0.16, 0.0, 0, 0.35, 18], "leque_cheio": [1, 4, 0.24, 0.012, 0, 0.5, 26],
	"globo_choque": [0, 1, 0.04, 0.0, 0, 0.08, 8], "globo": [1, 5, 0.4, 0.025, 0, 0.6, 30], "globo_cheio": [2, 8, 0.6, 0.045, 10, 0.9, 44],
	"onda": [1, 5, 0.38, 0.02, 0, 0.7, 28], "onda_cheia": [2, 7, 0.55, 0.04, 8, 1.0, 44],
	"golpe_esquiva": [1, 4, 0.3, 0.015, 0, 0.6, 24], "contra": [2, 8, 0.6, 0.05, 12, 1.1, 40],
	"estocada": [2, 6, 0.48, 0.03, 0, 1.0, 34], "badalada": [2, 7, 0.52, 0.035, 0, 0.9, 36],
	"tiro_duplo": [1, 4, 0.22, 0.012, 0, 0.45, 22], "leque_voltaico": [1, 5, 0.3, 0.015, 0, 0.3, 30],
	# v4 habilidades redesenhadas: aparar (Pancada no tempo certo) e pregar (Flecha-Arpão contra a parede)
	"aparar": [2, 8, 0.4, 0.04, 14, 0.6, 80], "pregado": [2, 7, 0.5, 0.035, 8, 0.0, 90],
}
const COR_MATERIA := {"gelo": Color(0.6, 0.9, 1.0), "estalo": Color(0.55, 0.92, 1.0), "agua": Color(0.45, 0.65, 1.0), "brasa": Color(1.0, 0.55, 0.25),
	"sal": Color(1.0, 0.96, 0.85), "esporo": Color(0.55, 1.0, 0.65), "fundo": Color(0.65, 0.4, 0.8), "neutra": Color(1.0, 0.95, 0.85)}
# ---- v4 VARIAÇÕES DE ATAQUE (quadros de 60 Hz; COMBATE.md, "v4: variações de ataque")
const CARGA_INI := 12           # segurando o Ataque 12 q (0,2 s) entra na carga (teclado / controle)
const CARGA_INI_TOQUE := 16     # no toque o polegar descansa no botão entre toques: limiar maior
const CARGA_Q := 40             # carga cheia (0,67 s)
const CARGA_MIN := 0.3          # soltar antes de 30% não solta golpe (volta ao normal)
const JANELA_PERF := 10         # soltar até 10 q depois de encher = soltura PERFEITA (crítico)
const CARGA_MAX := 180          # segurando 3 s, solta sozinho
const VEL_CARGA := 0.35         # carregando, anda a 35% da corrida
const ESQ_GOLPE_Q := 12         # atacar durante a esquiva (o buffer segura) ou até 12 q depois = GOLPE DE ESQUIVA
const CONTRA_Q := 45            # depois de uma esquiva perfeita, o golpe de esquiva vira CONTRA-ATAQUE (x2)
const RITMO_Q := 14             # pausa de 14+ q antes do 3º golpe troca o finalizador (FINALIZADOR RITMADO)
const TONTO_Q := 20             # quem apanhou indefeso continua "tonto" (vale a EXECUÇÃO) 20 q depois que passa
const OSSO_ARMA := {"cavaleiro": ["espada", 0.62], "arqueira": ["arco", 0.0], "maga": ["cristal", 0.0], "clerigo": ["maca_cabeca", 0.06]}
const NOME_CARGA := {"cavaleiro": "Corte Giratório", "arqueira": "Leque d'Água", "maga": "Globo de Faíscas", "clerigo": "Onda Sísmica"}
const DICA_CARGA := {"cavaleiro": "gira 360° · cheia: mais longe e mais forte", "arqueira": "3 flechas d'água em leque (molham)",
	"maga": "globo lento que dá choques e explode em Estalo", "clerigo": "3 fissuras em linha · cheia: Sal no chão"}
const NOME_RITMO := {"cavaleiro": "Estocada", "arqueira": "Tiro Duplo", "maga": "Leque Voltaico", "clerigo": "Badalada"}
const DICA_RITMO := {"cavaleiro": "atravessa a fila em 2,8 m", "arqueira": "duas flechas seguidas no alvo",
	"maga": "3 raios em 3 alvos", "clerigo": "um anel de 1,8 m em volta"}

var vel := {}               # herói -> Vector3 (m/s)
var intencao := {}          # herói -> Vector3 (direção * 0..1)
var correndo := {}          # herói -> bool
var buffer := {}            # herói -> {acao, t}
var token := {}             # herói -> int (a ação em curso; contatos de ações canceladas não acertam)
var ev_acao := {}           # herói -> [eventos de fx da ação em curso] (cancelados junto)
var esq_cargas := {}
var esq_rec := {}           # herói -> quadro em que volta 1 carga
var esq_ev := {}            # herói -> evento de rastro
var hab_cargas := {}        # herói -> [n, n, n]
var hab_prox := {}          # herói -> [quadro, quadro, quadro] (próxima carga)
var hab_pronta_ant := {}    # herói -> [bool...] (feedback de "pronta")
var armadura_ate := {}
var casca_ev := {}          # herói -> evento fx "gelo" (a casca)
var congela_ev := {}        # inimigo -> evento fx "congela"
var ultimo_acerto := {}     # [herói, alvo] -> tempo (s) (Velas Gêmeas)
var vapores: Array = []     # [{p, R, ate}]
var celulas_fx := {}        # célula -> evento fx
var escolha_aberta := {}    # {heroi, cartas: [ids], fonte}
var carga_kg := {}          # herói -> kg (a fase informa por carga_mudou)
var cam_lead := Vector3.ZERO
var gatilho_esq := {}       # herói -> quadro do início da esquiva (perfeita)
var log_ancora := false
var roteiro: Array = []     # testes: [[quadro real, ação]]
var roteiro_i := 0
var roteiro_dir := Vector2.ZERO
var abates_hab := 0
# v4 variações de ataque
var carga_h := {}           # herói -> {s0, cheia, vida, ev, anda, ia_solta} (segurando o Ataque)
var atk_desde := {}         # herói -> quadro (história) em que o Ataque desceu; sai quando solta
var toque_atk := false      # o último Ataque veio do toque (limiar de carga maior)
var roteiro_segura := false # testes: atk_segura / atk_solta
var roteiro_carga_ate := -1 # testes: carga=N (segura N quadros reais)
var esq_fim := {}           # herói -> quadro em que a última esquiva acabou (golpe de esquiva)
var contra_ate := {}        # herói -> até quando o golpe de esquiva vira contra-ataque
var ultimo_basico := {}     # herói -> {s0, combo_q, i} (finalizador ritmado)
var orbes: Array = []       # Globos de Faíscas em voo
var rotulo_tk := {}         # [herói, rótulo] -> token da ação que já mostrou CONTRA!/EXECUÇÃO! (1x por golpe)
var dicas := {}             # dicas de primeira vez já mostradas
var conta_dica := {}        # contadores das dicas (combos, esquivas)
var dica_ate := -1          # dicas de descoberta não aparecem coladas umas nas outras
var ia_carga_cd := {}       # aliado de IA -> quadro em que pode carregar de novo
var indefeso_ate := {}      # inimigo -> até quando ainda está tonto (folga da Execução depois do atordoamento)

# ------------------------------------------------------------------ montagem
func montar(main) -> void:
	super.montar(main)
	BarramentoCombate.executor = self
	Quimica.executor = self
	Sorteio.andar = 1
	log_ancora = main.arg("ancora", 0) == 1
	BarramentoCombate.log_ativo = main.arg("log_rel", 0) == 1
	Quimica.log_ativo = BarramentoCombate.log_ativo
	BarramentoCombate.disparou.connect(_penduricalho_disparou)
	var sem: int = main.arg("semente", 20261130)
	BarramentoCombate.rng.seed = sem
	Sorteio.iniciar_corrida(sem, herois, true)
	var rel: String = main.arg("reliquias", "")
	if rel != "":
		for id in rel.split(","):
			conceder_penduricalho(heroi(), StringName(id), &"teste")
	var rt: String = main.arg("roteiro", "")
	if rt != "":
		carregar_roteiro(rt)

func elenco() -> void:
	super.elenco()
	for b in herois:
		AH.aplicar(b)
		var c = Cinto.new(); c.classe = b.nome; c.heroi = b
		b.add_child(c)
		var st = StatusN.new(); st.dono = b
		b.add_child(st)
		vel[b] = Vector3.ZERO; intencao[b] = Vector3.ZERO; token[b] = 0
		esq_cargas[b] = ESQ_CARGAS; esq_rec[b] = -1
		hab_cargas[b] = [1, 1, 1]; hab_prox[b] = [-1, -1, -1]; hab_pronta_ant[b] = [true, true, true]
		c.penduricalho_ganho.connect(func(id, n): _ganhou(b, id, n))
		c.conjunto_mudou.connect(func(cj, nv): _conjunto(b, cj, nv))
		c.maldicao_quebrada.connect(func(id): hud.aviso("Maldição quebrada!", "%s: o PREÇO sumiu, o benefício caiu pela metade" % BancoPenduricalhos.get_def(id)["nome"], 2.4))
	for c in inimigos:
		var st2 = StatusN.new(); st2.dono = c
		st2.chefe = bool(FI.get(c.nome, {}).get("chefe", false)) or bool(FI.get(c.nome, {}).get("elite", false))
		c.add_child(st2)

func status_de(no):
	return no.get_node_or_null("Status") if no != null and is_instance_valid(no) else null

func cinto_de(no):
	return no.get_node_or_null("Cinto") if no != null and is_instance_valid(no) else null

func stat(b, nome: String) -> float:
	var c = cinto_de(b)
	return c.stat(nome) if c != null else 0.0

func fw_de(b) -> Vector3:
	return Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))

func e_heroi(no) -> bool:
	return no in herois

func na_agua_no(no) -> bool:
	if not na_agua(no.global_position):
		return false
	return Quimica.celula_em(no.global_position, "gelo").is_empty()

func vibrar(forca: float, ms: int) -> void:
	# controle (gamepad) e celular (Android: navigator.vibrate; o Safari do iPhone não vibra pela web)
	if Input.get_connected_joypads().size() > 0:
		Input.start_joy_vibration(0, clampf(forca * 0.6, 0.0, 1.0), clampf(forca, 0.0, 1.0), ms / 1000.0)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("navigator.vibrate && navigator.vibrate(%d)" % ms, true)

func nivel_hab(fc: Dictionary, chave: String) -> Dictionary:
	var t: Array = IMPACTO[chave]
	var o := fc.duplicate()
	o["nivel"] = int(t[0]); o["peso"] = PESO_TXT[int(t[0])]
	o["hitstop"] = int(t[1]); o["tremor"] = float(t[2]); o["zoom"] = float(t[3]); o["camera_lenta"] = int(t[4])
	o["kb_m"] = float(t[5]); o["atordoa"] = int(t[6])
	return o

func ficha_h(b, clipe: String) -> Dictionary:
	var f := AH.ficha(b.nome, clipe)
	if f.is_empty():
		f = ficha(b, clipe)
	return f

# ================================================================== QUADRO DOS HERÓIS (chamado por jogo.passo)
func herois_passo() -> void:
	var dt := ds / 60.0
	BarramentoCombate.avancar(dt)
	Quimica.passo(dt)
	for b in herois:
		intencao[b] = Vector3.ZERO
		correndo[b] = true
	if true:
		if not auto:
			if roteiro.size() > 0:
				roteiro_passo()
			else:
				entrada_jogador()
			executar_buffer(heroi())
		for b in herois:
			if fora(b):
				continue
			if b != heroi() or auto:
				ia_heroi(b)
	for b in herois:
		carga_passo(b)
		if fora(b):
			continue
		if esquiva.has(b):
			passo_esquiva(b)
		else:
			motor(b)
		recargas_passo(b)
	status_passo(dt)
	orbes_passo()
	if sf % 15 == 0:
		metades_passo()
	vapores = vapores.filter(func(v): return float(v["ate"]) > Quimica.tempo)

# ------------------------------------------------------------------ estado da ação
func livre(b) -> bool:
	var st: Dictionary = estado[b]
	return st["acao"] in ["", "anda", "corre", "idle"] or sf >= int(st["fim"])

func tipo_acao(b) -> String:
	return String(estado[b].get("tipo", "")) if not livre(b) else ""

func pode_atacar(b) -> bool:
	if caido.has(b) or esquiva.has(b):
		return false
	if livre(b):
		return true
	var st: Dictionary = estado[b]
	match String(st.get("tipo", "")):
		"basico":
			return sf >= int(st["s0"]) + int(st.get("combo_q", 20))
		"especial", "hab_mov":
			return sf >= int(st.get("trava_ate", st["fim"])) + 4
		"dano":
			return sf >= int(st["s0"]) + 14
	return false

func pode_esquivar(b) -> bool:
	if caido.has(b) or esquiva.has(b):
		return false
	if livre(b):
		return true
	var st: Dictionary = estado[b]
	match String(st.get("tipo", "")):
		"basico":
			return true                         # básico: cancela em esquiva a qualquer quadro
		"especial", "hab_mov":
			return sf >= int(st.get("trava_ate", st["fim"]))   # especial: trava só o ativo
		"dano":
			return sf >= int(st["s0"]) + 8
	return true

func pode_hab(b) -> bool:
	if caido.has(b) or esquiva.has(b):
		return false
	if livre(b):
		return true
	var st: Dictionary = estado[b]
	match String(st.get("tipo", "")):
		"basico":
			return sf >= int(st["s0"]) + int(st.get("ativo_fim", 10))
		"especial", "hab_mov":
			return sf >= int(st.get("trava_ate", st["fim"])) + 2
		"dano":
			return sf >= int(st["s0"]) + 14
	return true

func cancelar_acao(b) -> void:
	# a ação em curso é interrompida: o contato dela não acerta e o smear/impacto que não aconteceu some
	token[b] = int(token.get(b, 0)) + 1
	for e in ev_acao.get(b, []):
		if sf < int(e["f0"]):
			fx.eventos.erase(e)
	ev_acao[b] = []

func iniciar_h(b, anim: String, fc: Dictionary, combo: int, tipo: String, yaw_alvo, vel_anim := 1.0) -> int:
	cancelar_acao(b)
	var s0 := sf + 1
	agenda[b] = []
	tocar(b, s0, anim, vel_anim, false, 0.0)
	var dur_clip := int(b.dur(anim) * 60.0 / vel_anim)
	var rec: Array = fc.get("recuperacao", [0, dur_clip])
	var fim := s0 + int(float(rec[1]) / vel_anim)
	tocar(b, fim, "idle", 1.0, true)
	var ativo: Array = fc.get("ativo", [fc.get("contato", 8), int(fc.get("contato", 8)) + 2])
	var ativo_fim := int(float(ativo[1]) / vel_anim)
	var canc := int(float(fc.get("cancelamento", rec[1])) / vel_anim)
	estado[b] = {"acao": anim, "s0": s0, "fc": fc, "combo": combo, "fim": fim, "tipo": tipo,
		"combo_q": mini(canc, ativo_fim + 3), "ativo_fim": ativo_fim, "trava_ate": s0 + ativo_fim,
		"mov_q": ativo_fim + (6 if tipo == "basico" else 4), "yaw_alvo": yaw_alvo, "contato_q": int(float(fc.get("contato", 8)) / vel_anim)}
	return s0

func contato_h(b, f: int, fn: Callable) -> void:
	# contato que só acontece se a ação ainda for a mesma (cancelar em esquiva desfaz o golpe)
	var tk: int = token[b]
	contato(f, func():
		if int(token.get(b, -1)) == tk and not caido.has(b):
			fn.call())

func reg_ev(b, e: Dictionary) -> Dictionary:
	if not ev_acao.has(b):
		ev_acao[b] = []
	ev_acao[b].append(e)
	return e

# ------------------------------------------------------------------ MOTOR: aceleração, freio, giro, mira, avanço
func motor(b) -> void:
	if caido.has(b):
		vel[b] = Vector3.ZERO
		return
	var st: Dictionary = estado[b]
	var dt := ds / 60.0
	var v: Vector3 = vel.get(b, Vector3.ZERO)
	var it: Vector3 = intencao.get(b, Vector3.ZERO)
	var lv := livre(b)
	var tp := String(st.get("tipo", ""))
	if not lv and tp == "hab_mov" and st.has("passo_fn"):
		(st["passo_fn"] as Callable).call(b, st)
		return
	# mover cancela a recuperação (depois do ativo): ninguém fica preso no chão
	if not lv and tp in ["basico", "especial"] and it.length() > 0.25 and sf >= int(st["s0"]) + int(st.get("mov_q", 99)):
		_voltar_livre(b)
		lv = true
	var fator := 1.0
	if not lv:
		match tp:
			"basico":
				fator = VEL_GOLPE if sf >= int(st["s0"]) + int(st.get("contato_q", 0)) - 2 else VEL_GOLPE * 1.25
			"especial":
				fator = 0.0 if sf < int(st.get("trava_ate", 0)) else 0.3
			"carga":
				fator = VEL_CARGA
			"dano", "caido":
				fator = 0.0
	var vmax := VEL_CORRE if correndo.get(b, true) else VEL_ANDA
	if sf < int(preso_ate.get(b, -1)):
		vmax = 0.0
	elif sf < int(lento_ate.get(b, -1)):
		vmax *= float(lento_k.get(b, 1.0))
	vmax *= mult_vel(b)
	var alvo_v := it * vmax * fator
	var acel := ACEL if alvo_v.length() >= v.length() else FREIO
	v = v.move_toward(alvo_v, acel * dt)
	# base = a trilha (sem o knockback/avanço em curso; position - kb_soma erraria 1 quadro e comeria o avanço)
	var base: Vector3 = trilha[b][-1][1]
	base.y = 0.0
	var p := limitar(base + v * dt, base)
	if (p - (base + v * dt)).length() > 0.001:
		v *= 0.5      # bateu no limite da arena
	# giro: livre segue a velocidade; no golpe, mira no alvo (assistência) até o contato e depois segue o input devagar
	var yaw: float = b.rotation.y
	if lv:
		if v.length() > 0.3:
			yaw = lerp_angle(yaw, atan2(v.x, v.z), clampf(0.34 * ds, 0.0, 1.0))
	else:
		var ya = st.get("yaw_alvo")
		if tp == "carga":
			# carregando: mira pelo direcional ou pela mira assistida
			yaw = lerp_angle(yaw, carga_yaw(b), clampf(0.2 * ds, 0.0, 1.0))
		elif ya != null and sf < int(st["s0"]) + int(st.get("contato_q", 0)) + 1:
			yaw = lerp_angle(yaw, float(ya), clampf(0.42 * ds, 0.0, 1.0))
		elif it.length() > 0.25 and tp == "basico":
			yaw = lerp_angle(yaw, atan2(it.x, it.z), clampf(0.07 * ds, 0.0, 1.0))
	trilha[b] = [[0, Vector3(p.x, 0, p.z), yaw]]
	vel[b] = v
	if lv:
		_locomocao(b, v.length())

# velocidade extra por herói (a expedição: quem carrega o Badalo anda a 55%)
func mult_vel(_b) -> float:
	return 1.0

func _voltar_livre(b) -> void:
	token[b] = int(token.get(b, 0)) + 1
	ev_acao[b] = []
	estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": int(estado[b].get("combo", -1)), "fim": sf, "tipo": "", "fim_combo": sf}
	agenda[b] = []
	tocar(b, sf, "idle", 1.0, true)

func _locomocao(b, spd: float) -> void:
	var st: Dictionary = estado[b]
	var anim := "idle"
	var va := 1.0
	if spd > 2.4:
		anim = "corre"; va = clampf(spd / 2.8, 1.0, 1.5)
	elif spd > 0.25:
		anim = "anda"; va = clampf(spd / 1.1, 0.8, 1.6)
	var atual := String(st["acao"])
	if sf >= int(st["fim"]) and atual not in ["", "anda", "corre", "idle"]:
		atual = "idle_fim"
	var era := "idle" if atual in ["", "idle"] else atual
	if era != anim:
		agenda[b] = []
		tocar(b, sf, anim, va, true)
		estado[b] = {"acao": anim if anim != "idle" else "", "s0": sf, "fc": {}, "combo": int(st.get("combo", -1)), "fim": sf, "tipo": "",
			"fim_combo": int(st.get("fim", sf)) if atual == "idle_fim" else int(st.get("fim_combo", -999))}
	if anim != "idle":
		var periodo := 15.0 if anim == "corre" else 21.0
		passo_som[b] = float(passo_som.get(b, 0.0)) + ds
		if float(passo_som[b]) >= periodo:
			passo_som[b] = 0.0
			if b == heroi() or randf() < 0.4:
				var ag := na_agua(b.position)
				Som.tocar("passo_agua" if ag else "passo_pedra", b.global_position, 0.8, {"volume_db": -4.0 if b != heroi() else 0.0})
				if ag and anim == "corre":
					respingo(b.global_position, 4, 0.35)

# compatibilidade com a IA herdada: andar/parar dos heróis viram INTENÇÃO (o motor aplica)
func andar(b, dir: Vector3, v: float, anim: String, giro := 0.25) -> void:
	if b in herois:
		dir.y = 0.0
		intencao[b] = dir.normalized() * clampf(v / VEL_CORRE * 1.3, 0.3, 1.0)
		correndo[b] = anim == "corre" or v > 2.2
		return
	# inimigos: lentidão pelos status (gelado, geada) e preso (gelo no chão)
	var st = status_de(b)
	if st != null:
		if st.tem(&"preso") or st.tem(&"congelado"):
			parar_i(b); return
		if st.tem(&"gelado"):
			v *= 0.5
		if st.tem(&"santuario"):
			v *= float(StatusN.DEF["santuario"]["lento"])      # v4: inimigo dentro do Santuário
	super.andar(b, dir, v, anim, giro)

func parar(b) -> void:
	if b in herois:
		intencao[b] = Vector3.ZERO
		return
	super.parar(b)

# ------------------------------------------------------------------ mira assistida
func mira(b, dir: Vector3, alcance: float, cone: float, incluir_aliados := false):
	# melhor alvo no cone em volta da direção pedida (input ou frente): pesa distância e ângulo
	if dir.length() < 0.1:
		dir = fw_de(b)
	dir = dir.normalized()
	var melhor = null; var md := 1e9
	var lista: Array = vivos().filter(func(c): return not (ia[c]["st"] == "surge" and s - float(ia[c]["t0"]) < 20.0))
	if incluir_aliados:
		lista += em_campo().filter(func(h_): return h_ != b and not caido.has(h_))
	for c in lista:
		var d: Vector3 = c.global_position - b.global_position; d.y = 0
		var L := d.length()
		if L > alcance or L < 0.05:
			continue
		var cs := d.normalized().dot(dir)
		if cs < cone:
			continue
		var custo := L * (1.8 - cs) * (0.75 if c in herois else 1.0)
		if custo < md:
			md = custo; melhor = c
	return melhor

func dir_mira(b) -> Vector3:
	var it: Vector3 = intencao.get(b, Vector3.ZERO)
	return it.normalized() if it.length() > 0.2 else fw_de(b)

# ------------------------------------------------------------------ entrada do jogador (teclado, controle, toque)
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
	if tecla(KEY_Y) and modo_arena():
		ligar_treino(not treino_on)
	if tecla(KEY_G) and modo_arena():
		abrir_bau(b, "bau")
	for i in 4:
		if tecla(KEY_1 + i):
			trocar_classe(i)
	b = heroi()
	var d := dir_entrada()
	var md := mundo_dir(d)
	intencao[b] = md.normalized() * clampf(d.length() * 1.4, 0.0, 1.0) if d.length() > 0.12 else Vector3.ZERO
	correndo[b] = d.length() > 0.55 or Input.is_physical_key_pressed(KEY_SHIFT)
	if tecla(KEY_SPACE) or joybtn(JOY_BUTTON_A) or ap.has("esq"):
		pedir(b, "esq")
	if tecla(KEY_J) or joybtn(JOY_BUTTON_X) or ap.has("atk"):
		pedir(b, "atk")
		atk_desde[b] = s
		toque_atk = ap.has("atk")
	if tecla(KEY_K) or joybtn(JOY_BUTTON_Y) or ap.has("h0"):
		pedir(b, "h0")
	if tecla(KEY_L) or joybtn(JOY_BUTTON_B) or ap.has("h1"):
		pedir(b, "h1")
	if tecla(KEY_U) or tecla(KEY_I) or joybtn(JOY_BUTTON_RIGHT_SHOULDER) or ap.has("h2"):
		pedir(b, "h2")
	hud.apertou.clear()
	# v4: segurar o Ataque (J, X/Quadrado ou o dedo no botão) carrega o golpe da classe
	carga_entrada(b, Input.is_physical_key_pressed(KEY_J) or Input.is_joy_button_pressed(0, JOY_BUTTON_X) or hud.segura.has("atk"))

func pedir(b, acao: String) -> void:
	# toda entrada vai para o buffer (150 ms): se a ação não pode agora, ela sai assim que puder dentro da janela
	buffer[b] = {"acao": acao, "t": s}       # em quadros da HISTÓRIA: o hit-stop não come a janela
	print("JOGADOR pede %s (%s) q%d" % [acao, b.nome, sf])

func executar_buffer(b) -> void:
	var bf: Dictionary = buffer.get(b, {})
	if bf.is_empty():
		return
	if s - float(bf["t"]) > BUFFER_Q:
		if esquiva.has(b) and String(bf["acao"]) != "esq":
			# v4: a esquiva segura o ataque e as habilidades até acabar (o golpe de esquiva sai na saída)
			bf["t"] = s
		else:
			buffer.erase(b)
			return
	var ok := false
	match String(bf["acao"]):
		"esq":
			ok = esquivar(b, intencao[b])
		"atk":
			ok = atacar(b)
		"h0":
			ok = usar_hab(b, 0)
		"h1":
			ok = usar_hab(b, 1)
		"h2":
			ok = usar_hab(b, 2)
	if ok:
		buffer.erase(b)

# roteiro de teste: entrada simulada por quadro real ("q:acao" com acao = atk, esq, h0..h2, mov=x,y, solta, bau, carta=N,
# rel=id, heroi=N, treino, aliados, onda=N, foto=nome; v4: atk_segura / atk_solta = aperta e segura / solta o Ataque,
# carga=N = aperta e segura N quadros)
func carregar_roteiro(txt: String) -> void:
	if FileAccess.file_exists(txt):
		txt = FileAccess.get_file_as_string(txt)
	for parte in txt.replace("\n", ";").split(";", false):
		var kv := parte.strip_edges().split(":", true, 1)
		if kv.size() == 2:
			roteiro.append([int(kv[0]), kv[1].strip_edges()])
	roteiro.sort_custom(func(a, c): return a[0] < c[0])
	print("ROTEIRO %d passos" % roteiro.size())

var fotos_pedidas: Array = []
func roteiro_passo() -> void:
	var b = heroi()
	while roteiro_i < roteiro.size() and int(roteiro[roteiro_i][0]) <= fr:
		var a: String = roteiro[roteiro_i][1]
		roteiro_i += 1
		print("ROTEIRO q%d %s" % [fr, a])
		if a.begins_with("mov="):
			var xy := a.substr(4).split(",")
			roteiro_dir = Vector2(float(xy[0]), float(xy[1]))
		elif a == "solta":
			roteiro_dir = Vector2.ZERO
		elif a in ["atk", "esq", "h0", "h1", "h2"]:
			pedir(b, a)
			if a == "atk":
				atk_desde[b] = s; toque_atk = false
		elif a == "atk_segura":
			pedir(b, "atk"); atk_desde[b] = s; toque_atk = false
			roteiro_segura = true
		elif a == "atk_solta":
			roteiro_segura = false; roteiro_carga_ate = -1
		elif a.begins_with("carga="):
			pedir(b, "atk"); atk_desde[b] = s; toque_atk = false
			roteiro_carga_ate = fr + int(a.substr(6))
		elif a.begins_with("fev="):
			# testes v4: foto relativa a um evento das habilidades: fev=evento:atraso_q_reais:nome
			var pf := a.substr(4).split(":")
			if not fotos_evento.has(pf[0]):
				fotos_evento[pf[0]] = []
			(fotos_evento[pf[0]] as Array).append([int(pf[1]), pf[2]])
		elif a == "apara":
			roteiro_apara = true      # testes v4: aperta a Pancada quando o próximo golpe de frente estiver a 8 q
		elif a == "esq_perfeita" and esquiva.has(b):
			esquiva_perfeita(b, "roteiro")      # testes: um golpe "passou" dentro da janela da esquiva
		elif a == "fx_est":
			# testes de custo: uso atual e pico dos pools de partículas (sólido, véu, aditivo) e fitas
			print("FX est %s pico %d/%d/%d" % [str(fx.est), fx.pools[0].pico, fx.pools[1].pico, fx.pools[2].pico])
		elif a == "bau":
			abrir_bau(b, "bau")
		elif a.begins_with("rel="):
			conceder_penduricalho(b, StringName(a.substr(4)), &"teste")
		elif a.begins_with("heroi="):
			trocar_classe(int(a.substr(6)))
		elif a == "treino":
			ligar_treino(not treino_on)
		elif a == "aliados":
			ligar_aliados(not aliados)
		elif a.begins_with("onda="):
			recomecar(int(a.substr(5)))
		elif a.begins_with("foto="):
			fotos_pedidas.append(a.substr(5))
		elif a.begins_with("tp="):
			# teletransporta o grupo (tour de capturas): tp=x,z[,yaw em graus]
			var xz := a.substr(3).split(",")
			var yaw_tp := deg_to_rad(float(xz[2])) if xz.size() > 2 else PI
			var k_tp := 0
			for h_ in em_campo():
				var p_tp: Vector3 = limitar(Vector3(float(xz[0]) + 0.9 * k_tp, 0, float(xz[1]) + 0.6 * k_tp), Vector3(float(xz[0]), 0, float(xz[1])))
				trilha[h_] = [[0, Vector3(p_tp.x, 0, p_tp.z), yaw_tp]]; agenda[h_] = []; kb[h_] = []
				h_.position = chao(p_tp)
				h_.rotation.y = yaw_tp          # o motor gira a partir da rotação atual (sem isto o yaw do tp se perdia)
				k_tp += 1
			cam_ok_j = false
		elif a.begins_with("inim="):
			# põe um inimigo na frente do herói: inim=tipo,dist[,lado]
			var ps := a.substr(5).split(",")
			var dd_i := float(ps[1]) if ps.size() > 1 else 2.5
			var lado_i := float(ps[2]) if ps.size() > 2 else 0.0
			var fw_i := fw_de(b)
			var p_i: Vector3 = limitar(b.global_position + fw_i * dd_i + Vector3(fw_i.z, 0, -fw_i.x) * lado_i)
			if has_method("surgir_em") and get("mapa") != null:
				call("surgir_em", {"tipo": ps[0], "pos": p_i, "yaw": 0.0, "enc": "teste", "surge": false, "chefe": false})
			else:
				surgir(ps[0])
		elif a.begins_with("perto="):
			# põe o inimigo vivo mais perto a N m na frente do herói (testes de contato)
			var c = mais_perto(b.global_position, vivos())
			if c != null:
				var pp: Vector3 = limitar(b.global_position + fw_de(b) * float(a.substr(6)))
				trilha[c] = [[0, Vector3(pp.x, 0, pp.z), yaw_para(pp, b.global_position)]]; agenda[c] = []; kb[c] = []
				tocar(c, sf, "idle", 1.0, true)
		elif a == "fim":
			get_tree().quit()
	var md := mundo_dir(roteiro_dir)
	intencao[b] = md.normalized() * clampf(roteiro_dir.length(), 0.0, 1.0) if roteiro_dir.length() > 0.1 else Vector3.ZERO
	correndo[b] = true
	carga_entrada(b, roteiro_segura or fr < roteiro_carga_ate)

# ================================================================== ESQUIVA (i-frames, rastro, perfeita, cargas)
func esquivar(b, dir: Vector3) -> bool:
	if not pode_esquivar(b):
		return false
	if int(esq_cargas.get(b, 0)) <= 0:
		return false
	var c = cinto_de(b)
	if c != null and c.bloqueios.get("esquiva", false):
		if b == heroi():
			hud.numero(b.global_position + Vector3(0, 1.5, 0), "PREÇO: sem esquiva", Color(1.0, 0.3, 0.3), 20)
		return false
	cancelar_acao(b)
	if dir.length() < 0.1:
		dir = fw_de(b)
	dir.y = 0.0
	dir = dir.normalized()
	esq_cargas[b] = int(esq_cargas[b]) - 1
	if int(esq_rec.get(b, -1)) < sf:
		esq_rec[b] = sf + int(ESQ_RECARGA * (1.0 + stat(b, "recarga_esquiva_pct") / 100.0))
	if sf < int(preso_ate.get(b, -1)):
		hud.numero(b.global_position + Vector3(0, 1.4, 0), "soltou!", Color(0.8, 0.95, 1.0), 20)
	preso_ate.erase(b)
	var tombo: bool = stat(b, "esquiva_tombo") > 0.0
	var tele: bool = c != null and c.tem_buff("esquiva_teleporte", BarramentoCombate.tempo)
	var dist := 1.5 if tombo else ESQ_DIST
	var p0: Vector3 = b.global_position
	if tele:
		# Anel de Fulgurito: a esquiva vira teleporte de 4 m (deixa um raio no caminho)
		c.buffs.erase("esquiva_teleporte")
		var para := limitar(p0 + dir * 4.0, p0)
		trilha[b] = [[0, Vector3(para.x, 0, para.z), atan2(dir.x, dir.z)]]
		fx.disparar("lampejo", sf, {"de": chao(p0), "para": chao(para), "k_exp": 9999, "R": 1.0, "dur": 10})
		Som.tocar("lampejo", para, 0.8)
		invul[b] = sf + 10
		estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf, "tipo": ""}
		esq_fim[b] = sf
		_ganchar_esquiva(b, p0, false)
		return true
	esquiva[b] = {"s0": s, "dir": dir, "ult": s, "dist": dist}
	gatilho_esq[b] = sf
	agenda[b] = []
	tocar(b, sf, "esquiva", 1.0, false)
	estado[b] = {"acao": "esquiva", "s0": sf, "fc": {"cancelamento": ESQ_Q}, "combo": -1, "fim": sf + ESQ_Q + 2, "tipo": "esquiva"}
	if not tombo:
		invul[b] = sf + ESQ_IFRAME
	b.rotation.y = atan2(dir.x, dir.z)
	b.sq.x = 0.16; b.sqv.x = 0.0
	if b.mola:
		b.mola.empurrao(-dir * 1.4)
	esq_ev[b] = fx.disparar("rastro", sf, {"no": b, "cor": CORES[b.nome], "hist": [[sf, chao(p0)]], "dur": ESQ_Q + 14})
	poeira_em(p0, 5, 0.5)
	if na_agua(b.position):
		respingo(p0, 10, 0.6)
	Som.tocar("esquiva", p0, 1.0, {"volume_db": 0.0 if b == heroi() else -5.0, "pitch": 1.1})
	if b == heroi():
		vibrar(0.15, 30)
	_ganchar_esquiva(b, p0, false)
	return true

func _ganchar_esquiva(b, p0: Vector3, perfeita: bool) -> void:
	BarramentoCombate.emitir("on_dodge", {"fonte": b, "perfeita": perfeita, "posicao": chao(p0), "na_agua": na_agua(p0), "celula": Quimica.celula_em(p0)})

func passo_esquiva(b) -> void:
	var q: Dictionary = esquiva[b]
	var u0 := clampf((float(q["ult"]) - float(q["s0"])) / float(ESQ_Q), 0.0, 1.0)
	var u1 := clampf((s - float(q["s0"])) / float(ESQ_Q), 0.0, 1.0)
	q["ult"] = s
	var d: Vector3 = q["dir"]
	var base: Vector3 = trilha[b][0][1]
	var p: Vector3 = limitar(base + d * float(q["dist"]) * (eo(u1) - eo(u0)), base)
	trilha[b] = [[0, Vector3(p.x, 0, p.z), atan2(d.x, d.z)]]
	var e = esq_ev.get(b)
	if e != null:
		(e["hist"] as Array).append([sf, chao(p)])
	if u1 >= 1.0:
		esquiva.erase(b)
		b.impacto(0.5, 0.15)
		# sai correndo: o impulso continua (a esquiva emenda na corrida ou no golpe)
		vel[b] = d * VEL_CORRE * 0.75
		estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf, "tipo": ""}
		agenda[b] = []
		tocar(b, sf, "corre", 1.3, true)
		estado[b]["acao"] = "corre"
		poeira_em(b.global_position, 3, 0.35)
		# v4: atacar agora (ou nos próximos 12 q) sai como golpe de esquiva
		esq_fim[b] = sf
		if b == heroi() and not auto:
			conta_dica["esquiva"] = int(conta_dica.get("esquiva", 0)) + 1
			if int(conta_dica["esquiva"]) >= 3 and not dicas.has("usou_golpe_esquiva"):
				dica("golpe_esquiva", "Ataque logo depois da esquiva", "golpe de investida · depois de uma PERFEITA vira CONTRA-ATAQUE", 2.6, true)

func esquiva_perfeita(b, fonte_nome: String) -> void:
	# o golpe passou dentro da janela: câmera lenta curta, anel, som, carga de esquiva devolvida
	print("JOGADOR esquiva perfeita %s contra %s" % [b.nome, fonte_nome])
	fx.disparar("perfeita", sf, {"no": b})
	hud.numero(b.global_position + Vector3(0, 1.6, 0), "PERFEITA!", Color(0.7, 0.95, 1.0), 30, "perfeita")
	J.lento = maxf(J.lento, 22.0)
	J.soco(0.025)
	Som.tocar("esquiva_perfeita", b.global_position, 1.0)
	esq_cargas[b] = mini(int(esq_cargas[b]) + 1, ESQ_CARGAS)
	contra_ate[b] = sf + CONTRA_Q       # v4: o golpe de esquiva agora vira CONTRA-ATAQUE
	if b == heroi():
		vibrar(0.35, 60)
	_ganchar_esquiva(b, b.global_position, true)

# ================================================================== ATAQUE BÁSICO (combo de 3, ou 4 com o conjunto Fio 3)
func atacar(b) -> bool:
	if not pode_atacar(b):
		return false
	var st: Dictionary = estado[b]
	# v4: atacar saindo da esquiva = GOLPE DE ESQUIVA (investida média; depois de uma perfeita, CONTRA-ATAQUE)
	if sf - int(esq_fim.get(b, -999)) <= ESQ_GOLPE_Q and String(st.get("tipo", "")) != "basico":
		return golpe_esquiva(b)
	var n_combo := 4 if stat(b, "combo_extra") > 0.0 else 3
	var i := 0
	var fim_ref := int(st["fim"]) if String(st.get("tipo", "")) == "basico" else int(st.get("fim_combo", -999))
	if int(st.get("combo", -1)) >= 0 and sf < fim_ref + 14:
		i = (int(st["combo"]) + 1) % n_combo
	# v4: uma pausa de 14+ q antes do 3º golpe troca o finalizador (FINALIZADOR RITMADO)
	var ub: Dictionary = ultimo_basico.get(b, {})
	if i == 2 and int(ub.get("i", -1)) == 1 and sf >= int(ub["s0"]) + int(ub["combo_q"]) + RITMO_Q:
		return finalizador_ritmo(b)
	var anim: String = COMBO_H[b.nome][i]
	var nv_i := mini(i, 2)
	var fc := nivel(ficha(b, anim), "%s:%d" % [b.nome, nv_i])
	if i == 3:
		fc = nivel(ficha(b, anim), "%s:2" % b.nome)       # o 4º golpe (conjunto Fio 3) pesa como o 3º
	var nv: int = fc["nivel"]
	var vel_anim := 1.15 if (b.nome == "clerigo" and anim == "ataque3") else 1.0
	var dirm := dir_mira(b)
	var mr: Array = MIRA[b.nome]
	var alvo = mira(b, dirm, mr[0], -0.1 if b.nome in ["cavaleiro", "clerigo"] else 0.55)
	var yaw_alvo = yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)
	var s0 := iniciar_h(b, anim, fc, i, "basico", yaw_alvo, vel_anim)
	ultimo_basico[b] = {"s0": s0, "combo_q": int(estado[b]["combo_q"]), "i": i}
	if b == heroi():
		print("JOGADOR ataque %s golpe %d (%s) nivel %d" % [b.nome, i + 1, anim, nv])
		if i == 2 and not auto:
			conta_dica["combo"] = int(conta_dica.get("combo", 0)) + 1
			if int(conta_dica["combo"]) >= 2 and not dicas.has("usou_carga"):
				dica("segure", "Segure o Ataque", "carrega um golpe forte · solte quando brilhar = PERFEITA", 2.6, true)
			elif int(conta_dica["combo"]) >= 6 and not dicas.has("usou_ritmo"):
				dica("ritmo", "Pause antes do 3º golpe", "troca o finalizador: " + NOME_RITMO[b.nome], 2.6, true)
	var fcon: int = s0 + int(float(fc["contato"]) / vel_anim)
	var golpe_idx := i + 1
	# AVANÇO curto do golpe na direção da mira (os corpo a corpo encostam no alvo, sem atravessar)
	var corpo: bool = b.nome in ["cavaleiro", "clerigo"]
	var dir_av := Vector3(sin(float(yaw_alvo)), 0, cos(float(yaw_alvo)))
	var L := float(ficha(b, anim).get("avanco", 0.1)) * 1.5 + (0.22 if intencao[b].length() > 0.2 else 0.0)
	if corpo and alvo != null:
		L = clampf(dist2(alvo, b) - (0.8 if elite(alvo) or alvo.nome == "treino" else 0.7), 0.0, L + 0.5)
	if not corpo:
		L = 0.0
	if L > 0.02:
		kb[b].append([sf, dir_av * L, maxi(fcon - sf, 4)])
	match b.nome:
		"cavaleiro":
			var e: Dictionary = reg_ev(b, fx.disparar("espada", fcon, {"heroi": chao(b.position), "dir": dir_av, "golpe": 3 if anim == "ataque3" else (1 if anim == "ataque1" else 2), "alvo": alvo, "nivel": nv,
				"r0": 0.14, "r1": float(fc.get("ponta", 0.62)) + 0.02, "dur": 60 if nv < 1 else 100, "segue": b}))
			e["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cav:espada", float(fcon) + kf)
			Som.tocar_antes_do_contato(SOM_GOLPE["cavaleiro"]["swing"][nv_i], b.global_position, float(fcon - sf) / 60.0, 1.0 if nv < 1 else 1.2)
			contato_h(b, fcon - int(fc["antecipacao"][1]), func(): b.rosto("esforco"); rosto_ate[b] = fcon)
			contato_h(b, fcon, func(): golpe_melee(b, fc, e, "espada", golpe_idx, SOM_GOLPE["cavaleiro"]["hit"][nv_i], 2.0, ""))
		"clerigo":
			var em: Dictionary = reg_ev(b, fx.disparar("maca", fcon, {"heroi": chao(b.position), "dir": dir_av, "alvo": alvo, "pre": int(fc["antecipacao"][1]), "nivel": nv,
				"dur": 90 if nv < 1 else 130, "r0": 0.36, "r1": 0.6, "segue": b}))
			em["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cle:maca", float(fcon) + kf)
			Som.tocar_antes_do_contato("coveira_swing", b.global_position, float(fcon - sf) / 60.0, 1.0 if nv < 1 else 1.3)
			contato_h(b, fcon - int(fc["antecipacao"][1]), func(): b.rosto("esforco"); rosto_ate[b] = fcon)
			contato_h(b, fcon, func(): golpe_melee(b, fc, em, "maca", golpe_idx, SOM_GOLPE["clerigo"]["hit"][nv_i], 1.9, ""))
		"arqueira":
			tiro_h(b, fc, alvo, ["agua", "comum", "agua", "comum"][i], golpe_idx, "")
		"maga":
			Som.tocar("cristaleira_carga", b.global_position, 0.6, {"volume_db": -6.0})
			if alvo != null:
				var outro = null
				for c in vivos():
					if c != alvo and c.global_position.distance_to(alvo.global_position) < 3.0:
						outro = c; break
				var e3: Dictionary = reg_ev(b, fx.disparar("estalo", fcon, {"ponta_fn": func(_f) -> Vector3: return b.osso_global("cristal").origin, "alvo": alvo, "nivel": nv,
					"cadeia": [outro] if (outro != null and nv >= 1) else [], "pre": int(fc["antecipacao"][1]), "dur": 70}))
				contato_h(b, fcon, func():
					if not em_jogo.has(alvo) or morto.has(alvo):
						return
					var pc: Vector3 = ponto_no_corpo(alvo, b.osso_global("cristal").origin)
					acertar_h(b, alvo, fc, e3, "estalo", golpe_idx, "", "estalo" if nv >= 1 else "", pc)
					Som.tocar("cristaleira_impacto_leve", alvo.global_position, 0.7 + 0.3 * nv, {"alvo": "carne"})
					if outro != null and nv >= 1 and em_jogo.has(outro) and not morto.has(outro):
						acertar_h(b, outro, nivel(fc, "maga:0"), {}, "estalo", golpe_idx, "", "", ponto_no_corpo(outro, alvo.global_position)))
			else:
				contato_h(b, fcon, func():
					var tip: Vector3 = b.osso_global("cristal").origin
					fx.disparar("estalo", sf - 1, {"ponta": tip, "alvo": b, "nivel": 0, "cadeia": [], "pre": 0, "dur": 1}))
	return true

# ponto de contato na superfície do corpo do alvo, na altura do peito, do lado de quem bate
func ponto_no_corpo(alvo, de: Vector3) -> Vector3:
	var alt: float = float(FI.get(alvo.nome, {}).get("alt", 1.0)) if alvo.nome in FI else 1.0
	var c: Vector3 = alvo.global_position + Vector3(0, alt * 0.45, 0)
	var d := de - c; d.y = 0.0
	var r := 0.22 if alt < 1.3 else 0.34
	return c + (d.normalized() * r if d.length() > 0.01 else Vector3.ZERO)

# golpe corpo a corpo no quadro de contato: hitbox em arco na frente, ponto de contato na ARMA real
func golpe_melee(b, fc: Dictionary, e: Dictionary, arma: String, golpe_idx: int, som: String, alcance: float, tecnica: String) -> Array:
	var nv := int(fc.get("nivel", 0))
	var fw := fw_de(b)
	var acertos: Array = []
	for c in vivos():
		var d: Vector3 = c.global_position - b.global_position; d.y = 0
		var R := alcance + (0.25 if elite(c) else 0.0)
		if d.length() < R and (d.length() < 0.5 or d.normalized().dot(fw) > (0.1 if nv >= 1 else 0.3)):
			acertos.append(c)
	acertos.sort_custom(func(x, y): return dist2(x, b) < dist2(y, b))
	var osso := "espada" if arma == "espada" else ("maca_cabeca" if arma == "maca" else "escudo")
	if acertos.is_empty():
		# golpe no vazio: sem estrela no ar. Pesado: a arma bate no CHÃO (os efeitos de chão nascem embaixo dela)
		e["whiff"] = true
		var ponta: Vector3 = b.osso_global(osso) * Vector3(0, 0.6 if arma == "espada" else 0.06, 0)
		ponta.y = h(ponta.x, ponta.z)
		e["ponta_c"] = ponta
		e["p"] = ponta
		if log_ancora:
			print("ANCORA %s vazio: arma no chão em %s" % [arma, ponta.snapped(Vector3.ONE * 0.01)])
		Som.tocar(som, b.global_position + Vector3(0, 0.5, 0), 0.4, {"alvo": "nada", "volume_db": -10.0})
		return acertos
	var principal = acertos[0]
	e["alvo"] = principal
	for c in acertos:
		var pc: Vector3
		if arma == "espada":
			pc = ponto_na_lamina(b, "espada", 0.2, 0.64, c, 0.28)
		elif arma == "maca":
			pc = ponto_na_lamina(b, "maca_cabeca", -0.04, 0.12, c, 0.3)
		else:
			pc = b.osso_global("escudo").origin + (c.global_position - b.global_position).normalized() * 0.12
		# a arma está no corpo do alvo? (validação da âncora: distância do ponto ao eixo do alvo)
		var eixo: Vector3 = c.global_position
		var dh := Vector2(pc.x - eixo.x, pc.z - eixo.z).length()
		if dh > 0.6:
			pc = ponto_no_corpo(c, b.global_position)
		if c == principal:
			e["p"] = pc
			var pt_: Vector3 = b.osso_global(osso) * Vector3(0, 0.64 if arma == "espada" else 0.06, 0)
			pt_.y = h(pt_.x, pt_.z)
			e["ponta_c"] = pt_
			if arma == "espada":
				var antes: Vector3 = osso_hist("cav:espada", float(sf) - 2.0) * Vector3(0, 0.64, 0)
				var agora: Vector3 = b.osso_global("espada") * Vector3(0, 0.64, 0)
				if (agora - antes).length() > 0.02:
					e["tang"] = (agora - antes).normalized()
		if log_ancora:
			print("ANCORA %s em %s: contato %s, %.2f m do eixo (antes da correção %.2f) heroi %s alvo %s dist %.2f frente·alvo %.2f" % [arma, c.nome, pc.snapped(Vector3.ONE * 0.01), Vector2(pc.x - eixo.x, pc.z - eixo.z).length(), dh, b.global_position.snapped(Vector3.ONE * 0.01), eixo.snapped(Vector3.ONE * 0.01), dist2(b, c), fw.dot((c.global_position - b.global_position).normalized())])
		var fc2 := fc if c == principal else nivel(fc, "%s:0" % b.nome)
		acertar_h(b, c, fc2, e if c == principal else {}, arma, golpe_idx, tecnica, "", pc)
	Som.tocar(som, principal.global_position + Vector3(0, 0.5, 0), 0.65 + 0.35 * float(nv), {"alvo": "carne", "volume_db": -4.0 if nv == 0 else 0.0})
	if b == heroi():
		print("JOGADOR golpe %s nivel=%d hitstop=%d alvos=%d" % [arma, nv, int(fc.get("hitstop", 0)), acertos.size()])
	return acertos

# ================================================================== ACERTO CENTRAL (herói -> inimigo)
# pre_hit (Penduricalhos mudam o ctx) -> dano/guarda/costas -> juice no ponto -> knockback com fricção -> matérias
# (Quimica: reações) -> on_hit / on_kill. 'dano' = fc.dano (habilidades) ou o do nível do golpe (1/2/3).
func acertar_h(b, alvo, fc: Dictionary, e: Dictionary, arma: String, golpe_idx := 0, tecnica := "", materia := "", pc = null) -> bool:
	if alvo == null or not em_jogo.has(alvo) or morto.has(alvo):
		return false
	var nv := int(fc.get("nivel", 0))
	var ia_k := 0.5 if (b != heroi() and not auto) else 1.0
	var dir: Vector3 = alvo.global_position - b.global_position; dir.y = 0
	dir = dir.normalized() if dir.length() > 0.01 else fw_de(b)
	if pc == null:
		pc = ponto_no_corpo(alvo, b.global_position)
	var base := float(fc.get("dano", [1.0, 2.0, 3.0][nv])) * ia_k
	var ctx := BarramentoCombate.ctx_novo({"fonte": b, "alvo": alvo, "dano": base, "materia": materia, "posicao": pc, "golpe_idx": golpe_idx,
		"e_finalizador": golpe_idx >= 3, "e_critico": false, "tecnica_id": tecnica, "tags": [arma]})
	var c = cinto_de(b)
	if c != null and not c.proximo_golpe.is_empty():
		for m in c.proximo_golpe:
			(ctx["materias"] as Array).append(m)
		c.proximo_golpe.clear()
	var pct := stat(b, "dano_pct") + stat(b, "dano_pct_por_10kg") * float(carga_kg.get(b, 0.0)) / 10.0
	if tecnica != "":
		pct += stat(b, "dano_tecnica_pct")
	ctx["dano"] = float(ctx["dano"]) * (1.0 + pct / 100.0)
	# v4: CONTRA-ATAQUE e soltura PERFEITA trazem fc.crit_mult; EXECUÇÃO = finalizador (3º golpe, carga) em alvo indefeso
	var bonus := float(fc.get("crit_mult", 1.0))
	var indef := indefeso(alvo)        # (todo acerto anota a folga de "tonto" do alvo)
	var execucao := golpe_idx >= 3 and tecnica == "" and indef
	if execucao:
		bonus = maxf(bonus, 1.3 if elite(alvo) else 1.75)
	ctx["bonus_critico"] = bonus
	BarramentoCombate.emitir("pre_hit", ctx)
	var dano := float(ctx["dano"])
	var crit: bool = ctx.get("e_critico", false)
	if bonus > 1.0:
		# não soma com o crítico do Olho de Carrasco (x2): vale o maior dos dois
		dano *= maxf(bonus / 2.0, 1.0) if crit else bonus
		crit = true
		ctx["e_critico"] = true
	if execucao:
		nv = 2          # vira pesado: atravessa a hiper-armadura e estilhaça congelado
		_rotulo(b, alvo, "EXECUÇÃO!", Color(1.0, 0.5, 0.32))
		J.lento = maxf(J.lento, 10.0)
		if b == heroi():
			dica("nome_execucao", "EXECUÇÃO!", "finalizador em inimigo atordoado, congelado ou preso: x1,75", 2.0)
	elif fc.get("contra", false):
		_rotulo(b, alvo, "CONTRA!", Color(0.7, 0.95, 1.0))
		J.lento = maxf(J.lento, 12.0)
		if b == heroi():
			dica("nome_contra", "CONTRA-ATAQUE!", "esquiva perfeita + Ataque: x2", 1.8)
	var blind := blindado(alvo, nv)
	if not blind:
		assentar(alvo)
	var d: Dictionary = ia.get(alvo, {})
	var fa := Vector3(sin(alvo.rotation.y), 0, cos(alvo.rotation.y))
	var de_frente: bool = fa.dot(-dir) > 0.5
	if d.get("st", "") == "guarda" and de_frente:
		dano *= 0.15
		hud.numero(alvo.global_position + Vector3(0, 1.9, 0), "bloqueou", Color(0.8, 0.85, 0.95), 22)
		agenda[alvo] = []
		tocar(alvo, sf, "guarda_choque", 1.0)
		tocar(alvo, sf + 22, "guarda_alta", 1.0, true)
		Som.tocar("guarda_bloqueio", alvo.global_position + Vector3(0, 0.8, 0), 1.0)
		kb[b].append([sf, -dir * 0.2, 8])
	elif elite(alvo) and not de_frente and fa.dot(dir) > 0.3:
		dano *= 1.5
		if d.get("st", "") == "guarda":
			hud.numero(alvo.global_position + Vector3(0, 2.0, 0), "guarda quebrada!", Color(1.0, 0.85, 0.4), 24)
			d["st"] = "persegue"; d["guarda_cd"] = sf + 240
			blind = false
			nv = 2
	# juice no PONTO de contato (hit-stop, tremor na direção do golpe, flash, achatamento, poeira)
	juice_acerto(b, alvo, fc, e, arma, nv, pc, dir, crit)
	# knockback com fricção (ease-out); no gelo o inimigo escorrega mais longe
	var st_a = status_de(alvo)
	var kbm := float(fc.get("kb_m", [0.2, 0.45, 0.9][nv])) * float(FI[alvo.nome]["kb"]) * (0.6 if ia_k < 1.0 else 1.0)
	if not Quimica.celula_em(alvo.global_position, "gelo").is_empty():
		kbm *= 1.7
	if st_a != null and st_a.tem(&"congelado"):
		kbm *= 0.3
	kb[alvo].append([sf, dir * kbm, [6, 10, 16][nv]])
	estilo_num = "critico" if crit else ("pesado" if nv >= 2 else ("medio" if nv == 1 else ""))
	if materia != "":
		cor_num = COR_MATERIA.get(materia, Color.WHITE)
	ferir(alvo, dano, b)
	estilo_num = ""; cor_num = Color(0, 0, 0, 0)
	var matou: bool = morto.has(alvo) or not em_jogo.has(alvo)
	if b == heroi():
		alvo_jog = alvo
	var st_q: int = int(fc.get("atordoa", 30 if nv >= 1 else 12))
	if not matou and d.get("st", "") != "guarda" and not (st_a != null and st_a.tem(&"congelado")):
		atordoar(alvo, st_q, b)
		if st_q >= 45 and st_a != null:
			st_a.aplicar(&"atordoado", b, st_q / 60.0)
	# matérias do golpe e dos Penduricalhos -> Quimica (reações)
	var mats: Array = []
	if materia != "":
		mats.append({"materia": materia, "forca": 1.0})
	mats.append_array(ctx["materias"])
	var reagiu := false
	if not matou:
		for m in mats:
			var r := Quimica.aplicar(String(m["materia"]), alvo, b, float(m.get("forca", 1.0)), ctx)
			if r != "":
				reagiu = true
			if not em_jogo.has(alvo) or morto.has(alvo):
				break
		# golpe pesado em congelado também estilhaça
		if nv >= 2 and st_a != null and st_a.tem(&"congelado") and em_jogo.has(alvo) and not morto.has(alvo):
			st_a.remover(&"congelado")
			Quimica.disparar("estilhaco", {"fonte": b, "alvo": alvo, "posicao": alvo.global_position, "forca": 1.0, "profundidade": int(ctx["profundidade"])})
	matou = morto.has(alvo) or not em_jogo.has(alvo)
	ctx["dano_final"] = dano
	ctx["matou"] = matou
	BarramentoCombate.emitir("on_hit", ctx)
	if matou:
		var lst: Array = []
		if st_a != null:
			lst = st_a.lista()
		BarramentoCombate.emitir("on_kill", {"fonte": b, "alvo": alvo, "posicao": alvo.global_position, "status_no_alvo": lst, "tecnica_id": tecnica,
			"status": "queimando" if "queimando" in lst else ""})
		if tecnica != "":
			abates_hab += 1
	ultimo_acerto[[b, alvo]] = BarramentoCombate.tempo
	# a habilidade também carrega batendo (recarga híbrida)
	var corte := RECARGA_POR_ACERTO + stat(b, "recarga_por_acerto_s")
	if tecnica == "":
		reduzir_recargas(b, corte)
	if b == heroi():
		vibrar(0.12 + 0.18 * nv, 20 + 25 * nv)
	return true

var estilo_num := ""
var cor_num := Color(0, 0, 0, 0)

func ferir(c, n: float, fonte = null) -> void:
	# o mesmo de jogo.gd, com o número de dano ESTILIZADO (crítico, pesado, matéria, aliado)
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
	var est := estilo_num
	var tam := int(22 + 5 * n)
	if cor_num.a > 0.0:
		cor = cor_num
	if est == "critico":
		cor = Color(1.0, 0.86, 0.3); tam += 10
	if fonte != null and fonte != heroi() and fonte in herois:
		cor = Color(0.75, 0.8, 0.9); tam = 18; est = "aliado"
	hud.numero(c.global_position + Vector3(0, float(FI[c.nome]["alt"]), 0), fmt(n) + ("!" if est == "critico" else ""), cor, tam, est)
	if float(vida[c]) <= 0.0:
		var st = status_de(c)
		if st != null and st.tem(&"congelado"):
			# morreu congelado: estilhaça em lascas
			fx.disparar("estilhaco", sf, {"p": c.global_position + Vector3(0, 0.5, 0), "R": 1.4})
			Som.tocar("gelo_estilhaco", c.global_position, 0.9)
			var ev = congela_ev.get(c)
			if ev != null:
				ev["estilhaco_k"] = sf - int(ev["f0"])
		morrer(c)
		if st != null:
			st.limpar()
		return
	if c.nome == "carrasco" and int(d.get("fase", 1)) == 1 and float(vida[c]) < float(vida_max[c]) * 0.5:
		urro_carrasco(c)
		return
	if randf() < 0.3:
		Som.tocar("ouvidor_dor", c.global_position, 0.7, {"volume_db": -8.0, "pitch": PITCH_VOZ.get(c.nome, 1.0)})

func juice_acerto(b, alvo, fc: Dictionary, e: Dictionary, arma: String, nv: int, pc: Vector3, dir: Vector3, crit: bool) -> void:
	var fj := fc.duplicate()
	if crit:
		fj["hitstop"] = int(fj.get("hitstop", 2)) + 3
		fj["tremor"] = float(fj.get("tremor", 0.1)) + 0.15
		fj["zoom"] = maxf(float(fj.get("zoom", 0.0)), 0.015)
	J.golpe(fj, pc, dir if nv < 2 else (dir + Vector3.DOWN * 0.6).normalized(), alvo, b, arma)
	alvo.reagir(dir, 0.6 + 1.2 * float(fj.get("tremor", 0.3)))
	b.rosto("grito"); rosto_ate[b] = sf + (12 if nv < 2 else 22)
	if not e.is_empty():
		e["p"] = pc
	if arma in ["espada", "escudo", "maca"]:
		poeira_em(alvo.global_position, 2 + nv, 0.5 + 0.2 * nv)

# ================================================================== TIROS DA ARQUEIRA (saem do ARCO)
func tiro_h(b, fc: Dictionary, alvo, tipo_f: String, golpe_idx: int, tecnica: String, extra := {}) -> Dictionary:
	var anim: String = String(estado[b]["acao"])
	var nv: int = fc.get("nivel", 0)
	var s0: int = estado[b]["s0"]
	var va: float = float(extra.get("vel_anim", 1.0))
	var fs: int = s0 + int(float(fc["contato"]) / va) + int(extra.get("atraso", 0))
	var de: Vector3 = b.osso_global("arco").origin
	# v4: o Leque e o Tiro Duplo passam a direção de cada flecha (extra.dir) e o atraso da segunda (extra.atraso)
	var fw: Vector3 = extra.get("dir", Vector3(sin(float(estado[b]["yaw_alvo"])), 0, cos(float(estado[b]["yaw_alvo"]))))
	var para: Vector3 = alvo.global_position + Vector3(0, 0.45, 0) if alvo != null else de + fw * 8.0
	var carga: float = float(extra.get("carga", 0.0))
	var vq: int = maxi(3, int(round((para - de).length() / 0.36 * (0.6 if carga > 0.5 else 1.0))))
	var fh: int = fs + vq
	var par := {"de": de, "alt": 0.45, "carga": carga, "tipo": tipo_f, "sem_arco": true, "dur": 70, "pre": int(fc["contato"]) + vq, "nivel": nv, "segue_arco": b}
	if alvo != null:
		par["alvo"] = alvo
	else:
		par["para"] = Vector3(para.x, h(para.x, para.z) + 0.1, para.z)
	var e2: Dictionary = reg_ev(b, fx.disparar("flecha", fh, par))
	e2["solta"] = fs
	contato_h(b, fs - 4, func(): b.rosto("esforco"); rosto_ate[b] = fs + 2)
	if not extra.get("mudo", false):
		contato_h(b, fs, func():
			if carga > 0.5:
				J.tremer(0.25, -fw); J.soco(0.04)
			Som.tocar("gancho_lancar", b.global_position, 0.7 + 0.6 * carga, {"pitch": 1.15 - 0.2 * carga, "volume_db": -3.0 if carga < 0.5 else 0.0}))
	# o impacto acontece mesmo se a Arqueira esquivar depois de soltar: a flecha já voou
	var tk: int = token[b]
	contato(fh, func():
		if int(e2.get("_cancelada", 0)) == 1:
			return
		if alvo != null and em_jogo.has(alvo) and not morto.has(alvo):
			var mat := "agua" if tipo_f == "agua" else ("gelo" if tipo_f == "gelo" else "")
			acertar_h(b, alvo, fc, e2, "flecha", golpe_idx, tecnica, mat, ponto_no_corpo(alvo, b.global_position))
			Som.tocar(["acerto_carne_leve", "acerto_carne_medio", "acerto_carne_pesado"][nv], alvo.global_position, 1.0)
			if tecnica == "" and stat(b, "ricochete") > 0.0:
				ricochete(b, alvo, int(stat(b, "ricochete"))))
	# soltou = a flecha não some mais num cancelamento (só a puxada é cancelável)
	contato(fs, func():
		if int(token.get(b, -1)) != tk:
			e2["_cancelada"] = 1
			fx.eventos.erase(e2)
		else:
			ev_acao[b].erase(e2))
	return e2

func ricochete(b, de_alvo, n: int) -> void:
	var visto := [de_alvo]
	var orig = de_alvo
	for i in n:
		var prox = null; var md := 4.0
		for c in vivos():
			if c in visto:
				continue
			var dd := dist2(c, orig)
			if dd < md:
				md = dd; prox = c
		if prox == null:
			return
		visto.append(prox)
		var de: Vector3 = orig.global_position + Vector3(0, 0.5, 0)
		var voo: int = maxi(3, int(md / 0.4))
		var alvo2 = prox
		fx.disparar("flecha", sf + voo, {"de": de, "alvo": alvo2, "alt": 0.45, "carga": 0.0, "tipo": "comum", "sem_arco": true, "dur": 60, "pre": voo, "nivel": 0})
		contato(sf + voo, func(): acertar_h(b, alvo2, nivel({"contato": 0}, "arqueira:0"), {}, "flecha", 0, "", "", ponto_no_corpo(alvo2, de)))
		orig = prox

# ================================================================== v4: VARIAÇÕES DE ATAQUE
# Resposta ao teste ("gameplay repetitiva sem variações de ataques"): o Ataque deixa de ser só o combo fixo de 3.
#   SEGURAR o Ataque: o toque sai como o golpe do combo; segurando 0,2 s entra na CARGA (anda a 35%, mira, o botão e o
#   chão enchem em 40 q) e, ao soltar, sai o golpe carregado da classe (Cavaleiro CORTE GIRATÓRIO, Arqueira LEQUE
#   D'ÁGUA, Maga GLOBO DE FAÍSCAS, Clérigo ONDA SÍSMICA). Soltar até 10 q depois de encher = PERFEITA (crítico x1,5).
#   GOLPE DE ESQUIVA: atacar durante a esquiva ou até 12 q depois = investida média; depois de uma esquiva perfeita
#   vira CONTRA-ATAQUE (x2). EXECUÇÃO (em acertar_h): finalizador em alvo indefeso. FINALIZADOR RITMADO: uma pausa
#   antes do 3º golpe troca o finalizador. Todos são golpes básicos (tecnica ""): carregam as habilidades batendo e
#   os de golpe_idx 3 valem para as relíquias de finalizador.

# ------------------------------------------------------------------ carga (segurar o Ataque)
func carga_entrada(b, seg: bool) -> void:
	# o jogador (ou o roteiro) segura o Ataque neste quadro? soltou: solta a carga
	if not seg:
		atk_desde.erase(b)
		if carga_h.has(b):
			soltar_carga(b)
		return
	if carga_h.has(b) or not atk_desde.has(b):
		return
	var limiar := CARGA_INI_TOQUE if toque_atk else CARGA_INI
	if s - float(atk_desde[b]) >= limiar and pode_carregar(b):
		iniciar_carga(b)

func pode_carregar(b) -> bool:
	if caido.has(b) or esquiva.has(b) or fora(b):
		return false
	if livre(b):
		return true
	# o golpe do toque sai na hora e a carga emenda DEPOIS do ativo dele (o polegar parado entre toques não corta o golpe)
	var st: Dictionary = estado[b]
	return String(st.get("tipo", "")) == "basico" and sf >= int(st["s0"]) + int(st.get("ativo_fim", 10))

func iniciar_carga(b) -> void:
	# o combo do básico que a carga interrompeu: soltar cedo (k < CARGA_MIN) o devolve (o polegar que descansa no
	# botão entre toques não pode zerar o combo e tirar o finalizador)
	var combo_ant := int(estado[b].get("combo", -1)) if tipo_acao(b) == "basico" else -1
	var fim_ant := int(estado[b].get("fim", sf))
	cancelar_acao(b)
	var s0 := sf
	agenda[b] = []
	tocar(b, s0, "carga", 1.0, false)
	estado[b] = {"acao": "carga", "s0": s0, "fc": {}, "combo": -1, "fim": s0 + 100000, "tipo": "carga", "yaw_alvo": null}
	var oa: Array = OSSO_ARMA[b.nome]
	var ev: Dictionary = fx.disparar("carga", s0, {"no": b, "cor": CORES[b.nome], "k": 0.0, "cheia": -1, "janela": JANELA_PERF, "pre": 0, "dur": 100000,
		"ponta_fn": func() -> Vector3: return b.osso_global(String(oa[0])) * Vector3(0, float(oa[1]), 0)})
	carga_h[b] = {"s0": s0, "cheia": -1, "vida": float(vida_h[b]), "ev": ev, "anda": false, "ia_solta": -1, "combo_bas": combo_ant, "fim_bas": fim_ant}
	var pit: float = {"cavaleiro": 0.7, "arqueira": 1.2, "maga": 1.0, "clerigo": 0.6}[b.nome]
	Som.tocar("cristaleira_carga", b.global_position, 0.6, {"volume_db": -9.0 if b == heroi() else -15.0, "pitch": pit})
	b.rosto("esforco"); rosto_ate[b] = s0 + 100000
	if b == heroi():
		dicas["usou_carga"] = true
		print("JOGADOR carga inicia %s q%d" % [b.nome, sf])

func carga_k(b) -> float:
	var cg: Dictionary = carga_h.get(b, {})
	return 0.0 if cg.is_empty() else clampf((s - float(cg["s0"])) / float(CARGA_Q), 0.0, 1.0)

func nivel_carga(b) -> Dictionary:
	# k (0..1); kq (0 em 30% .. 1 cheia: escala o golpe); cheia; perfeita (soltou até JANELA_PERF q depois de encher)
	var k := carga_k(b)
	var cg: Dictionary = carga_h.get(b, {})
	var ch := int(cg.get("cheia", -1))
	return {"k": k, "kq": clampf((k - CARGA_MIN) / (1.0 - CARGA_MIN), 0.0, 1.0), "cheia": k >= 1.0, "perfeita": ch >= 0 and sf - ch <= JANELA_PERF}

func carga_yaw(b) -> float:
	var dirm := dir_mira(b)
	var alc: float = {"cavaleiro": 3.0, "clerigo": 4.0, "arqueira": 11.0, "maga": 8.0}[b.nome]
	var alvo = mira(b, dirm, alc, 0.3)
	return yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)

func carga_passo(b) -> void:
	var cg: Dictionary = carga_h.get(b, {})
	if cg.is_empty():
		return
	if fora(b) or caido.has(b) or String(estado[b].get("tipo", "")) != "carga":
		# esquiva, habilidade, queda ou troca de herói: a carga se desfaz sem golpe
		encerrar_carga(b)
		return
	# levar um golpe forte (1+ de dano de uma vez, sem armadura) quebra a carga
	var v := float(vida_h[b])
	if float(cg["vida"]) - v >= 0.99 and sf >= int(armadura_ate.get(b, -1)):
		encerrar_carga(b)
		cancelar_acao(b)
		agenda[b] = []
		tocar(b, sf, "dano", 1.0)
		tocar(b, sf + 26, "idle", 1.0, true)
		estado[b] = {"acao": "dano", "s0": sf, "fc": {"cancelamento": 20}, "combo": -1, "fim": sf + 22, "tipo": "dano"}
		vel[b] = Vector3.ZERO
		hud.numero(b.global_position + Vector3(0, 1.7, 0), "carga perdida", Color(1.0, 0.6, 0.5), 20)
		if b == heroi():
			print("JOGADOR carga perdida (dano) q%d" % sf)
		return
	cg["vida"] = v
	var k := carga_k(b)
	var ev: Dictionary = cg["ev"]
	ev["k"] = k
	if k >= 1.0 and int(cg["cheia"]) < 0:
		# CHEIA: anel e motes na cor do herói, tique, o corpo treme e (no controle/celular) vibra
		cg["cheia"] = sf
		ev["cheia"] = sf
		fx.disparar("reliquia", sf, {"no": b, "cor": CORES[b.nome].lerp(Color(1.0, 0.92, 0.7), 0.4), "pre": 0, "dur": 60})
		Som.tocar("recarga_pronta", b.global_position, 1.0, {"pitch": 1.3, "volume_db": 0.0 if b == heroi() else -8.0})
		tremelica[b] = [sf, sf + 6]
		b.impacto(0.5, 0.12)
		if b == heroi():
			vibrar(0.25, 40)
			print("JOGADOR carga cheia %s q%d" % [b.nome, sf])
	# andando: as pernas andam (mesmo tempo de clipe); parado: a pose firme
	var anda: bool = (vel.get(b, Vector3.ZERO) as Vector3).length() > 0.35
	if anda != bool(cg["anda"]):
		cg["anda"] = anda
		agenda[b] = [[int(cg["s0"]), "carga_anda" if anda else "carga", 1.0, false, 0.0]]
	# aliado de IA (ou o herói que virou IA) solta na hora marcada; segurando demais, solta sozinho
	var ia_ctrl: bool = b != heroi() or auto
	if ia_ctrl and int(cg["ia_solta"]) < 0:
		cg["ia_solta"] = sf
	if (ia_ctrl and sf >= int(cg["ia_solta"])) or sf - int(cg["s0"]) >= CARGA_MAX:
		soltar_carga(b)

func encerrar_carga(b) -> void:
	var cg: Dictionary = carga_h.get(b, {})
	if cg.is_empty():
		return
	carga_h.erase(b)
	var ev: Dictionary = cg["ev"]
	ev["fim"] = sf
	ev["dur"] = sf - int(ev["f0"]) + 14       # o relógio do chão some em 14 q
	rosto_ate[b] = sf + 6

func cancelar_carga(b) -> void:
	# pausa: desfaz sem golpe e volta ao normal
	if not carga_h.has(b):
		return
	encerrar_carga(b)
	if tipo_acao(b) == "carga":
		_voltar_livre(b)

func soltar_carga(b) -> void:
	var cg: Dictionary = carga_h.get(b, {})
	if cg.is_empty():
		return
	var nc := nivel_carga(b)
	encerrar_carga(b)
	if float(nc["k"]) < CARGA_MIN:
		_voltar_livre(b)
		# soltou cedo: o combo segue de onde o básico parou, com a mesma janela que ele teria (veja iniciar_carga)
		estado[b]["combo"] = int(cg.get("combo_bas", -1))
		estado[b]["fim_combo"] = maxi(sf, int(cg.get("fim_bas", sf)))
		if b == heroi():
			print("JOGADOR carga solta cedo k=%.2f: sem golpe" % float(nc["k"]))
		return
	if b == heroi():
		print("JOGADOR carga solta %s nivel=%s k=%.2f q%d" % [b.nome, "perfeita" if nc["perfeita"] else ("cheia" if nc["cheia"] else "parcial"), float(nc["k"]), sf])
	if nc["perfeita"]:
		hud.numero(b.global_position + Vector3(0, 1.8, 0), "PERFEITA!", Color(1.0, 0.9, 0.55), 28, "perfeita")
		J.lento = maxf(J.lento, 8.0)
		Som.tocar("esquiva_perfeita", b.global_position, 0.7, {"pitch": 1.25, "volume_db": -4.0})
		if b == heroi():
			vibrar(0.4, 60)
	match b.nome:
		"cavaleiro":
			golpe_giro(b, nc)
		"arqueira":
			golpe_leque(b, nc)
		"maga":
			golpe_globo(b, nc)
		"clerigo":
			golpe_onda(b, nc)
	habilidade_usada.emit(b, "carga")      # a expedição quebra a parede rachada do segredo com ela também
	if b == heroi():
		dica("nome_carga_" + b.nome, NOME_CARGA[b.nome].to_upper(), DICA_CARGA[b.nome], 1.8)

func pausar(sim: bool) -> void:
	super.pausar(sim)
	if sim:
		# a pausa solta os dedos do HUD: a carga se desfaz sem golpe (não dispara sozinha na volta)
		for b in herois:
			cancelar_carga(b)
		atk_desde.clear()

# ------------------------------------------------------------------ Cavaleiro: CORTE GIRATÓRIO
func golpe_giro(b, nc: Dictionary) -> void:
	# o revés solto e o corpo gira 360° em 14 q (yaw da trilha, não eixo de osso); cada inimigo leva o golpe quando a
	# lâmina passa por ele. R 1,9 a 2,4 m, dano 2 a 4, empurra para fora; os seguintes travam menos (o giro não para)
	var kq: float = nc["kq"]
	var cheia: bool = nc["cheia"]
	var fc := nivel_hab(AH.ficha("cavaleiro", "solta_giro"), "giro_cheio" if cheia else "giro")
	fc["dano"] = lerpf(2.0, 4.0, kq)
	if nc["perfeita"]:
		fc["crit_mult"] = 1.5
	var yaw0: float = trilha[b][0][2]
	var s0 := iniciar_h(b, "solta_giro", fc, -1, "hab_mov", null)
	var st: Dictionary = estado[b]
	st["q0"] = s0 + int(fc["contato"]); st["q1"] = int(st["q0"]) + 14
	st["yaw0"] = yaw0; st["R"] = lerpf(1.9, 2.4, kq); st["atingidos"] = []; st["lam"] = null
	st["passo_fn"] = Callable(self, "giro_passo")
	st["trava_ate"] = st["q1"]
	st["ev"] = reg_ev(b, fx.disparar("giro", int(st["q0"]), {"no": b, "R": float(st["R"]), "q": 14, "cheia": cheia, "cor": CORES[b.nome],
		"trilha": [], "hits": [], "pre": 0, "dur": 46}))
	Som.tocar_antes_do_contato("escorador_swing_pesado", b.global_position, float(int(st["q0"]) + 5 - sf) / 60.0, 1.0 + 0.3 * kq, {"pitch": 1.2})
	contato_h(b, int(st["q0"]), func():
		b.rosto("grito"); rosto_ate[b] = int(st["q1"]) + 6
		J.tremer(0.15 + 0.15 * kq, Vector3.DOWN))
	if b == heroi():
		print("JOGADOR golpe giro R=%.2f dano=%.1f" % [float(st["R"]), float(fc["dano"])])

func giro_passo(b, st: Dictionary) -> void:
	var q0: int = st["q0"]; var q1: int = st["q1"]
	var u := clampf((s - float(q0)) / float(q1 - q0), 0.0, 1.0)
	var yaw: float = float(st["yaw0"]) + TAU * eo(u)
	var base: Vector3 = trilha[b][0][1]
	var it: Vector3 = intencao.get(b, Vector3.ZERO)
	var p := limitar(base + it * VEL_CORRE * 0.3 * ds / 60.0, base)
	trilha[b] = [[0, Vector3(p.x, 0, p.z), yaw]]
	vel[b] = Vector3.ZERO
	if sf < q0:
		return
	if u >= 1.0 and sf >= q1 + 4 and it.length() > 0.25:
		_voltar_livre(b)      # depois do giro, mover cancela a recuperação
		return
	# a lâmina: ângulo real da espada em volta do corpo (pose do quadro anterior) somado ao giro deste quadro
	var tip: Vector3 = b.osso_global("espada") * Vector3(0, 0.62, 0)
	var dv: Vector3 = tip - b.global_position
	var off := wrapf(atan2(dv.x, dv.z) - b.rotation.y, -PI, PI) if Vector2(dv.x, dv.z).length() > 0.15 else PI * 0.5
	var lam := yaw + off
	var ant = st["lam"]
	st["lam"] = lam
	var e: Dictionary = st["ev"]
	if int(e.get("ult", -1)) != sf:
		e["ult"] = sf
		(e["trilha"] as Array).append([sf, lam])
	if ant == null or (u >= 1.0 and st.get("fim_feito", false)):
		return
	var R: float = st["R"]
	var varre := lam - float(ant)
	for c in vivos():
		if c in st["atingidos"]:
			continue
		var dc: Vector3 = c.global_position - p; dc.y = 0
		if dc.length() > R + (0.25 if elite(c) else 0.0):
			continue
		var rel := fposmod(atan2(dc.x, dc.z) - float(ant), TAU)
		if rel <= varre + 0.12 or u >= 1.0:
			_giro_acerta(b, c, st)
	if u >= 1.0:
		st["fim_feito"] = true
		J.choque_cenario(chao(p), 0.7, 3.0)
		poeira_em(chao(p), 8, 0.8)

func _giro_acerta(b, c, st: Dictionary) -> void:
	var at: Array = st["atingidos"]
	at.append(c)
	var fci: Dictionary = (st["fc"] as Dictionary).duplicate()
	if at.size() > 1:
		fci["hitstop"] = mini(int(fci["hitstop"]), 2); fci["camera_lenta"] = 0; fci["zoom"] = 0.0
	var pc: Vector3 = ponto_na_lamina(b, "espada", 0.2, 0.64, c, 0.28)
	if Vector2(pc.x - c.global_position.x, pc.z - c.global_position.z).length() > 0.6:
		pc = ponto_no_corpo(c, b.global_position)
	acertar_h(b, c, fci, {}, "espada", 3, "", "", pc)
	Som.tocar("gancheiro_impacto_final", pc, 0.9, {"alvo": "carne", "pitch": 0.88 + 0.08 * at.size(), "volume_db": -2.0})
	((st["ev"] as Dictionary)["hits"] as Array).append([sf, pc])
	if b == heroi():
		print("JOGADOR giro acerta %s (%d)" % [c.nome, at.size()])

# ------------------------------------------------------------------ Arqueira: LEQUE D'ÁGUA
func golpe_leque(b, nc: Dictionary) -> void:
	# 3 flechas d'água a ±16° (5 na perfeita, só no PC), cada uma no seu alvo; 1 a 2 de dano cada; molham
	var kq: float = nc["kq"]
	var cheia: bool = nc["cheia"]
	var fc := nivel_hab(AH.ficha("arqueira", "solta_leque"), "leque_cheio" if cheia else "leque")
	fc["dano"] = lerpf(1.0, 2.0, kq)
	if nc["perfeita"]:
		fc["crit_mult"] = 1.5
	var yaw: float = trilha[b][0][2]
	var s0 := iniciar_h(b, "solta_leque", fc, -1, "especial", yaw)
	var n := 5 if (nc["perfeita"] and pc) else 3
	var meio := (n - 1) >> 1
	var usados: Array = []
	var dirs: Array = []
	for i in n:
		var a := yaw + deg_to_rad(16.0) * float(i - meio)
		dirs.append(Vector3(sin(a), 0, cos(a)))
	# a flecha do meio escolhe primeiro (o alvo da mira), depois as dos lados, de dentro para fora
	var ordem: Array = range(n)
	ordem.sort_custom(func(x, y): return absi(x - meio) < absi(y - meio))
	for i in ordem:
		var d: Vector3 = dirs[i]
		var alvo = _mira_unica(b, d, 10.0, 0.93, usados)
		if alvo != null:
			usados.append(alvo)
		tiro_h(b, fc, alvo, "agua", 3, "", {"dir": d, "mudo": i != meio})
	reg_ev(b, fx.disparar("leque", s0 + int(fc["contato"]), {"no": b, "dirs": dirs, "pre": 0, "dur": 20}))
	var fw := Vector3(sin(yaw), 0, cos(yaw))
	contato_h(b, s0 + int(fc["contato"]), func():
		Som.tocar("chuva_lancar", b.global_position, 0.8, {"pitch": 1.35, "volume_db": -4.0})
		J.tremer(0.14 + 0.1 * kq, -fw))
	if b == heroi():
		print("JOGADOR golpe leque flechas=%d alvos=%d dano=%.1f" % [n, usados.size(), float(fc["dano"])])

func _mira_unica(b, d: Vector3, alcance: float, cone: float, usados: Array):
	# o melhor alvo no cone em volta de d que ainda não foi escolhido (uma flecha / um raio por alvo)
	var melhor = null; var md := 1e9
	for c in vivos():
		if c in usados or (ia[c]["st"] == "surge" and s - float(ia[c]["t0"]) < 20.0):
			continue
		var dv: Vector3 = c.global_position - b.global_position; dv.y = 0
		var L := dv.length()
		if L > alcance or L < 0.05:
			continue
		var cs := dv.normalized().dot(d)
		if cs < cone:
			continue
		var custo := L * (1.8 - cs)
		if custo < md:
			md = custo; melhor = c
	return melhor

# ------------------------------------------------------------------ Maga: GLOBO DE FAÍSCAS
func golpe_globo(b, nc: Dictionary) -> void:
	# projétil lento (4,5 m/s, até 5 m) que dá choque no inimigo mais perto a cada 10 q e explode no fim, numa parede
	# ou ao tocar um elite: 2 a 3,5 de dano em 1,6 m (2 m na perfeita) com Estalo (Corrente nos molhados)
	var kq: float = nc["kq"]
	var cheia: bool = nc["cheia"]
	var fc := nivel_hab(AH.ficha("maga", "solta_globo"), "globo_cheio" if cheia else "globo")
	fc["dano"] = lerpf(2.0, 3.5, kq)
	if nc["perfeita"]:
		fc["crit_mult"] = 1.5
	var perf: bool = nc["perfeita"]
	var yaw: float = trilha[b][0][2]
	var s0 := iniciar_h(b, "solta_globo", fc, -1, "especial", yaw)
	var fl: int = s0 + int(fc["contato"])
	contato_h(b, maxi(fl - 3, s0), func(): b.rosto("grito"); rosto_ate[b] = fl + 16)
	contato_h(b, fl, func():
		var d := Vector3(sin(b.rotation.y), 0, cos(b.rotation.y))
		# o globo vai até o alvo da mira e estoura nele (no caminho dá choque em quem passar perto); sem alvo, voa 5 m
		var alvo = mira(b, d, 6.0, 0.6)
		var mx := clampf(dist2(alvo, b) - 0.2, 1.2, 5.0) if alvo != null else 5.0
		_lancar_globo(b, b.osso_global("cristal").origin + d * 0.2, d, fc, kq, perf, mx))

func _lancar_globo(b, p0: Vector3, d: Vector3, fc: Dictionary, kq: float, perf: bool, mx := 5.0) -> void:
	var R := 2.0 if perf else 1.6
	var alt := clampf(p0.y - h(p0.x, p0.z), 0.5, 1.6)
	var ev: Dictionary = fx.disparar("globo", sf, {"p": p0, "R": R, "exp": -1, "cheio": kq >= 1.0, "pre": 0, "dur": 100000})
	orbes.append({"b": b, "p": p0, "d": d, "alt": alt, "perc": 0.0, "max": mx, "prox": sf + 8, "fc": fc, "kq": kq, "R": R, "ev": ev})
	Som.tocar("lampejo", p0, 0.8, {"pitch": 0.7, "volume_db": -3.0})
	J.tremer(0.12, d)
	if b == heroi():
		print("JOGADOR globo lançado R=%.1f dano=%.1f" % [R, float(fc["dano"])])

func orbes_passo() -> void:
	if orbes.is_empty():
		return
	var passo := 4.5 * ds / 60.0
	for o in orbes.duplicate():
		var p: Vector3 = o["p"]
		var g0 := Vector3(p.x, 0, p.z)
		var q := g0 + (o["d"] as Vector3) * passo
		var g := limitar(q, g0)
		var parede := Vector2(g.x - q.x, g.z - q.z).length() > 0.02
		o["perc"] = float(o["perc"]) + passo
		var alt := lerpf(float(o["alt"]), 0.8, clampf(float(o["perc"]) / 1.2, 0.0, 1.0))
		p = Vector3(g.x, h(g.x, g.z) + alt, g.z)
		o["p"] = p
		(o["ev"] as Dictionary)["p"] = p
		if sf >= int(o["prox"]):
			var c = mais_perto(p, vivos().filter(func(x): return ia[x]["st"] != "surge"), 2.2)
			if c != null:
				o["prox"] = sf + 10
				_globo_choque(o, c)
			else:
				o["prox"] = sf + 2
		var bate := false
		for c in vivos():
			if elite(c) and Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() < 0.75:
				bate = true
		if parede or bate or float(o["perc"]) >= float(o["max"]):
			orbes.erase(o)
			_globo_explode(o)

func _globo_choque(o: Dictionary, c) -> void:
	var fcz := nivel_hab({"contato": 0}, "globo_choque")
	fcz["dano"] = 0.35 + 0.15 * float(o["kq"])
	fx.disparar("estalo", sf, {"ponta_fn": func(_f) -> Vector3: return o["p"], "alvo": c, "nivel": 0, "cadeia": [], "pre": 0, "dur": 18})
	acertar_h(o["b"], c, fcz, {}, "estalo", 0, "", "", ponto_no_corpo(c, o["p"]))
	Som.tocar("cristaleira_impacto_leve", c.global_position, 0.5, {"pitch": 1.35, "volume_db": -7.0})
	tremelica[c] = [sf, sf + 10]

func _globo_explode(o: Dictionary) -> void:
	var b = o["b"]
	var g := chao(o["p"])
	var ev: Dictionary = o["ev"]
	ev["exp"] = sf
	ev["dur"] = sf - int(ev["f0"]) + 50
	var fc: Dictionary = o["fc"]
	var R: float = o["R"]
	J.golpe(fc, g + Vector3(0, 0.4, 0), Vector3.DOWN, null, b, "globo")
	Som.tocar("faisca_estouro", g, 1.1, {"pitch": 0.85})
	Som.tocar("cristaleira_impacto_final", g + Vector3(0, 0.5, 0), 0.9, {"pitch": 1.15, "volume_db": -3.0})
	var n := 0
	for c in vivos():
		if Vector2(c.global_position.x - g.x, c.global_position.z - g.z).length() < R + (0.2 if elite(c) else 0.0):
			acertar_h(b, c, fc, {}, "estalo", 3, "", "estalo", ponto_no_corpo(c, g + Vector3(0, 0.6, 0)))
			n += 1
	if b == heroi():
		vibrar(0.4, 70)
		print("JOGADOR globo explode alvos=%d" % n)

# ------------------------------------------------------------------ Clérigo: ONDA SÍSMICA
func golpe_onda(b, nc: Dictionary) -> void:
	# a maça crava e 3 fissuras correm em linha (1,2 / 2,1 / 3,0 m, uma a cada 6 q; 4 na perfeita): 2+k de dano na
	# primeira e 1,5+k nas outras (k = força da carga, 0..1); cada inimigo leva só uma; cheia deixa Sal no chão
	var kq: float = nc["kq"]
	var cheia: bool = nc["cheia"]
	var fc := nivel_hab(AH.ficha("clerigo", "solta_onda"), "onda_cheia" if cheia else "onda")
	if nc["perfeita"]:
		fc["crit_mult"] = 1.5
	var yaw: float = trilha[b][0][2]
	var s0 := iniciar_h(b, "solta_onda", fc, -1, "especial", yaw)
	var fcon: int = s0 + int(fc["contato"])
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var n := 4 if nc["perfeita"] else 3
	var em: Dictionary = reg_ev(b, fx.disparar("maca", fcon, {"heroi": chao(b.position), "dir": dir, "alvo": null, "pre": 6, "nivel": 2 if cheia else 1,
		"dur": 130, "r0": 0.36, "r1": 0.6, "segue": b}))
	em["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cle:maca", float(fcon) + kf)
	Som.tocar_antes_do_contato("coveira_swing", b.global_position, float(fcon - sf) / 60.0, 1.3)
	contato_h(b, fcon, func():
		var g0 := chao(b.osso_global("maca_cabeca") * Vector3(0, 0.06, 0))
		em["ponta_c"] = g0
		var d2 := fw_de(b)
		var o := chao(b.global_position)
		Som.tocar("coveira_impacto_final", g0, 1.2, {"alvo": "pedra", "pitch": 0.85})
		J.golpe(fc, g0, Vector3.DOWN, null, b, "maca")
		b.rosto("grito"); rosto_ate[b] = sf + 20
		if b == heroi():
			vibrar(0.5, 110)
		var atingidos: Array = []
		for i in n:
			var pi_: Vector3 = chao(limitar(o + d2 * (1.2 + 0.9 * i), o))
			fx.disparar("fissura", sf + 6 * i, {"p": pi_, "dir": d2, "R": 0.95, "i": i, "cheia": cheia, "pre": 0, "dur": 60})
			if i == 0:
				_fissura(b, pi_, 0, fc, kq, cheia, atingidos)
			else:
				var ii := i
				contato(sf + 6 * i, func(): _fissura(b, pi_, ii, fc, kq, cheia, atingidos)))
	if b == heroi():
		print("JOGADOR golpe onda fissuras=%d k=%.2f" % [n, kq])

func _fissura(b, p: Vector3, i: int, fc: Dictionary, kq: float, cheia: bool, atingidos: Array) -> void:
	var fci := fc.duplicate()
	fci["dano"] = (2.0 if i == 0 else 1.5) + kq
	if i > 0:
		fci["hitstop"] = mini(int(fci["hitstop"]), 3); fci["camera_lenta"] = 0
	Som.tocar("aterrissagem_pesada", p, 0.7 + 0.3 * kq, {"pitch": 1.1 + 0.12 * i, "volume_db": -3.0})
	J.choque_cenario(p, 0.55, 2.2)
	J.tremer(0.1 + 0.05 * kq, Vector3.DOWN)
	var n := 0
	for c in vivos():
		if c in atingidos:
			continue
		if Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() < 0.95 + (0.2 if elite(c) else 0.0):
			atingidos.append(c)
			acertar_h(b, c, fci, {}, "maca", 3, "", "", ponto_no_corpo(c, p))
			n += 1
	if cheia:
		pintar_celula("sal", p, 0.8, 4.0, b)
	if b == heroi():
		print("JOGADOR fissura %d alvos=%d" % [i + 1, n])

# ------------------------------------------------------------------ GOLPE DE ESQUIVA e CONTRA-ATAQUE
func golpe_esquiva(b) -> bool:
	# investida média saindo da esquiva: os corpo a corpo avançam até 2 m colando no alvo (1º golpe a 1,25x, dano 2);
	# Arqueira: tiro médio rápido; Maga: faísca média que salta para um 2º alvo. O combo segue para o golpe 2.
	# Depois de uma esquiva perfeita vira CONTRA-ATAQUE: x2, crítico, câmera lenta (acertar_h)
	var contra: bool = sf <= int(contra_ate.get(b, -1))
	contra_ate.erase(b)
	esq_fim.erase(b)
	var anim: String = COMBO_H[b.nome][0]
	var corpo: bool = b.nome in ["cavaleiro", "clerigo"]
	var va := 1.25 if corpo else 1.5
	var fc := nivel_hab(ficha(b, anim), "contra" if contra else "golpe_esquiva")
	fc["dano"] = 2.0
	if contra:
		fc["crit_mult"] = 2.0
		fc["contra"] = true
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 3.4 if corpo else float(MIRA[b.nome][0]), -0.1 if corpo else 0.55)
	var yaw_alvo: float = yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)
	var s0 := iniciar_h(b, anim, fc, 0, "basico", yaw_alvo, va)
	ultimo_basico[b] = {"s0": s0, "combo_q": int(estado[b]["combo_q"]), "i": 0}
	var fcon: int = s0 + int(float(fc["contato"]) / va)
	var dir_av := Vector3(sin(yaw_alvo), 0, cos(yaw_alvo))
	var nv := int(fc["nivel"])
	var pre := maxi(fcon - sf, 2)
	reg_ev(b, fx.disparar("arranque", sf, {"no": b, "dir": dir_av, "cor": CORES[b.nome], "q": pre, "contra": contra, "pre": 0, "dur": pre + 16}))
	Som.tocar("esquiva", b.global_position, 0.9, {"pitch": 1.35, "volume_db": -3.0})
	if b == heroi():
		dicas["usou_golpe_esquiva"] = true
		print("JOGADOR golpe de esquiva %s%s alvo=%s" % [b.nome, " CONTRA" if contra else "", alvo.nome if alvo != null else "-"])
	match b.nome:
		"cavaleiro", "clerigo":
			var L := 1.0
			if alvo != null:
				L = clampf(dist2(alvo, b) - (0.8 if elite(alvo) else 0.7), 0.4, 2.0)
			kb[b].append([sf, dir_av * L, maxi(fcon - sf, 5)])
			if b.nome == "cavaleiro":
				var e: Dictionary = reg_ev(b, fx.disparar("espada", fcon, {"heroi": chao(b.position), "dir": dir_av, "golpe": 1, "alvo": alvo, "nivel": nv,
					"r0": 0.14, "r1": 0.64, "dur": 100, "segue": b}))
				e["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cav:espada", float(fcon) + kf)
				Som.tocar_antes_do_contato(SOM_GOLPE["cavaleiro"]["swing"][1], b.global_position, float(fcon - sf) / 60.0, 1.15)
				contato_h(b, fcon, func():
					# corte horizontal: o que é do chão (anel, rachas do contra) nasce embaixo do alvo, não na ponta da espada
					if not golpe_melee(b, fc, e, "espada", 1, SOM_GOLPE["cavaleiro"]["hit"][2], 2.0, "").is_empty():
						e["ponta_c"] = chao(e["p"]))
			else:
				var em: Dictionary = reg_ev(b, fx.disparar("maca", fcon, {"heroi": chao(b.position), "dir": dir_av, "alvo": alvo, "pre": pre, "nivel": nv,
					"dur": 110, "r0": 0.36, "r1": 0.6, "segue": b}))
				em["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cle:maca", float(fcon) + kf)
				Som.tocar_antes_do_contato("coveira_swing", b.global_position, float(fcon - sf) / 60.0, 1.2)
				contato_h(b, fcon, func(): golpe_melee(b, fc, em, "maca", 1, SOM_GOLPE["clerigo"]["hit"][2], 1.9, ""))
			contato_h(b, maxi(fcon - 4, s0), func(): b.rosto("grito"); rosto_ate[b] = fcon + 10)
		"arqueira":
			# no contra-ataque a flecha sai carregada (espiral, anel e tranco na soltura)
			tiro_h(b, fc, alvo, "comum", 1, "", {"vel_anim": va, "carga": 0.7 if contra else 0.0})
		"maga":
			var outro = null
			if alvo != null:
				for c in vivos():
					if c != alvo and c.global_position.distance_to(alvo.global_position) < 3.0:
						outro = c; break
			Som.tocar("cristaleira_carga", b.global_position, 0.6, {"volume_db": -6.0, "pitch": 1.2})
			_raio_maga(b, fc, alvo, fcon, 1, [outro] if outro != null else [], "estalo")
	return true

func _raio_maga(b, fc: Dictionary, alvo, fcon: int, golpe_idx: int, cadeia: Array, mat := "") -> void:
	# raio do cristal até o alvo no quadro de contato (e para quem estiver na cadeia); sem alvo, estala no ar
	if alvo == null:
		contato_h(b, fcon, func():
			var tip: Vector3 = b.osso_global("cristal").origin
			fx.disparar("estalo", sf - 1, {"ponta": tip, "alvo": b, "nivel": 0, "cadeia": [], "pre": 0, "dur": 1}))
		return
	var nv := int(fc.get("nivel", 0))
	var e3: Dictionary = reg_ev(b, fx.disparar("estalo", fcon, {"ponta_fn": func(_f) -> Vector3: return b.osso_global("cristal").origin, "alvo": alvo, "nivel": nv,
		"cadeia": cadeia, "pre": clampi(fcon - sf, 2, int(fc["antecipacao"][1])), "dur": 70}))
	contato_h(b, fcon, func():
		if not em_jogo.has(alvo) or morto.has(alvo):
			return
		acertar_h(b, alvo, fc, e3, "estalo", golpe_idx, "", mat, ponto_no_corpo(alvo, b.osso_global("cristal").origin))
		Som.tocar("cristaleira_impacto_leve", alvo.global_position, 0.7 + 0.3 * nv, {"alvo": "carne"})
		for o in cadeia:
			if em_jogo.has(o) and not morto.has(o):
				acertar_h(b, o, nivel(fc, "maga:0"), {}, "estalo", golpe_idx, "", "", ponto_no_corpo(o, alvo.global_position)))

# ------------------------------------------------------------------ FINALIZADOR RITMADO (pausa antes do 3º golpe)
func finalizador_ritmo(b) -> bool:
	if b == heroi():
		dicas["usou_ritmo"] = true
		print("JOGADOR finalizador ritmado %s (%s)" % [NOME_RITMO[b.nome], b.nome])
		dica("nome_ritmo_" + b.nome, NOME_RITMO[b.nome].to_upper(), "finalizador ritmado · " + DICA_RITMO[b.nome], 1.8)
	match b.nome:
		"cavaleiro":
			_estocada(b)
		"clerigo":
			_badalada(b)
		"arqueira":
			_tiro_duplo(b)
		"maga":
			_leque_voltaico(b)
	ultimo_basico[b] = {"s0": int(estado[b]["s0"]), "combo_q": int(estado[b].get("combo_q", 20)), "i": 2}
	return true

func _estocada(b) -> void:
	# ESTOCADA: recolhe a espada e enfia reto com o corpo junto: atravessa todos numa linha de 2,8 m (3 de dano, pesado)
	var fc := nivel_hab(AH.ficha("cavaleiro", "estocada"), "estocada")
	fc["dano"] = 3.0
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 3.4, 0.3)
	var yaw: float = yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)
	var s0 := iniciar_h(b, "estocada", fc, 2, "basico", yaw)
	var fcon: int = s0 + int(fc["contato"])
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var L := 0.6
	if alvo != null:
		L = clampf(dist2(alvo, b) - 0.9, 0.15, 1.0)
	var e: Dictionary = reg_ev(b, fx.disparar("estocada", fcon, {"no": b, "dir": dir, "L": 2.8, "hits": [], "pre": 8, "dur": 40}))
	Som.tocar_antes_do_contato("gancheiro_swing", b.global_position, float(fcon - sf) / 60.0, 1.2, {"pitch": 0.8})
	contato_h(b, fcon - 10, func(): b.rosto("esforco"); rosto_ate[b] = fcon)
	contato_h(b, fcon - 4, func(): kb[b].append([sf, dir * L, 5]))     # o corpo vai junto na estocada
	contato_h(b, fcon, func():
		var o: Vector3 = b.global_position
		var d := fw_de(b)
		var lado := Vector3(d.z, 0, -d.x)
		var fila: Array = []
		for c in vivos():
			var dv: Vector3 = c.global_position - o; dv.y = 0
			var proj := dv.dot(d)
			var ex := 0.25 if elite(c) else 0.0
			if proj > -0.2 and proj < 2.8 + ex and absf(dv.dot(lado)) < 0.6 + ex:
				fila.append([proj, c])
		fila.sort_custom(func(x, y): return x[0] < y[0])
		var n := 0
		for it in fila:
			var c = it[1]
			var fci: Dictionary = fc if n == 0 else fc.duplicate()
			if n > 0:
				fci["hitstop"] = 2; fci["camera_lenta"] = 0
			var pc := ponto_no_corpo(c, o)
			acertar_h(b, c, fci, {}, "espada", 3, "", "", pc)
			(e["hits"] as Array).append([sf, pc])
			n += 1
		if n > 0:
			Som.tocar("gancheiro_impacto_final", o + d, 1.1, {"alvo": "carne", "pitch": 0.85})
		else:
			J.tremer(0.15, d)
		if b == heroi():
			print("JOGADOR estocada alvos=%d" % n))

func _badalada(b) -> void:
	# BADALADA: a maça bate como um sino: anel de 1,8 m em volta do Clérigo (2,5 de dano, pesado, empurra para fora)
	var va := 0.9
	var fc := nivel_hab(ficha(b, "ataque1"), "badalada")
	fc["dano"] = 2.5
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 2.6, -0.1)
	var yaw: float = yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)
	var s0 := iniciar_h(b, "ataque1", fc, 2, "basico", yaw, va)
	var fcon: int = s0 + int(float(fc["contato"]) / va)
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var pre := int(float(fc["antecipacao"][1]) / va)
	var em: Dictionary = reg_ev(b, fx.disparar("maca", fcon, {"heroi": chao(b.position), "dir": dir, "alvo": alvo, "pre": pre, "nivel": 1,
		"dur": 110, "r0": 0.36, "r1": 0.6, "segue": b}))
	em["arma_fn"] = func(kf: float) -> Transform3D: return osso_hist("cle:maca", float(fcon) + kf)
	reg_ev(b, fx.disparar("badalada", fcon, {"no": b, "R": 1.8, "pre": 10, "dur": 50}))
	Som.tocar_antes_do_contato("coveira_swing", b.global_position, float(fcon - sf) / 60.0, 1.2)
	contato_h(b, fcon - pre, func(): b.rosto("esforco"); rosto_ate[b] = fcon)
	contato_h(b, fcon, func():
		var o := chao(b.global_position)
		em["ponta_c"] = chao(b.osso_global("maca_cabeca") * Vector3(0, 0.06, 0))
		Som.tocar("coveira_impacto_final", o + Vector3(0, 0.8, 0), 1.1, {"alvo": "pedra", "pitch": 0.72})
		Som.tocar("martelo_impacto", o, 0.5, {"pitch": 1.7, "volume_db": -10.0})
		var n := 0
		for c in vivos():
			var dv: Vector3 = c.global_position - o; dv.y = 0
			if dv.length() < 1.8 + (0.2 if elite(c) else 0.0):
				var fci: Dictionary = fc if n == 0 else fc.duplicate()
				if n > 0:
					fci["hitstop"] = 3; fci["camera_lenta"] = 0
				acertar_h(b, c, fci, {}, "maca", 3, "", "", ponto_no_corpo(c, o + Vector3(0, 0.8, 0)))
				n += 1
		if n == 0:
			J.golpe(fc, o, Vector3.DOWN, null, b, "maca")
		J.choque_cenario(o, 0.6, 2.6)
		if b == heroi():
			print("JOGADOR badalada alvos=%d" % n))

func _tiro_duplo(b) -> void:
	# TIRO DUPLO: duas flechas seguidas no mesmo alvo (1,5 cada; a 2ª, d'água, sai 7 q depois)
	var fc := nivel_hab(ficha(b, "ataque2"), "tiro_duplo")
	fc["dano"] = 1.5
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, float(MIRA["arqueira"][0]), 0.55)
	var yaw: float = yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)
	iniciar_h(b, "ataque2", fc, 2, "basico", yaw)
	var st: Dictionary = estado[b]
	# a 2ª flecha sai antes do próximo golpe ou do movimento poderem cancelar
	st["combo_q"] = maxi(int(st["combo_q"]), int(fc["contato"]) + 9)
	st["mov_q"] = maxi(int(st["mov_q"]), int(fc["contato"]) + 9)
	# ... e antes da carga (segurar o Ataque) ou de uma habilidade: pode_carregar/pode_hab liberam no fim do ativo
	st["ativo_fim"] = maxi(int(st["ativo_fim"]), int(fc["contato"]) + 8)
	tiro_h(b, fc, alvo, "comum", 3, "")
	tiro_h(b, fc, alvo, "agua", 3, "", {"atraso": 7})
	contato_h(b, int(st["s0"]) + int(fc["contato"]) + 7, func(): b.impacto(0.4, 0.1))

func _leque_voltaico(b) -> void:
	# LEQUE VOLTAICO: três raios saem do cristal juntos para 3 alvos no cone de 8 m (1,5 cada, Estalo)
	var va := 0.9
	var fc := nivel_hab(ficha(b, "ataque2"), "leque_voltaico")
	fc["dano"] = 1.5
	var dirm := dir_mira(b)
	var usados: Array = []
	for i in 3:
		var c = _mira_unica(b, dirm, 8.0, 0.35, usados)
		if c == null:
			break
		usados.append(c)
	var yaw: float = yaw_para(b.global_position, usados[0].global_position) if not usados.is_empty() else atan2(dirm.x, dirm.z)
	var s0 := iniciar_h(b, "ataque2", fc, 2, "basico", yaw, va)
	var fcon: int = s0 + int(float(fc["contato"]) / va)
	Som.tocar("cristaleira_carga", b.global_position, 0.7, {"volume_db": -5.0, "pitch": 1.2})
	contato_h(b, fcon, func():
		Som.tocar("cadeia", b.global_position, 0.9, {"pitch": 1.2})
		if b == heroi():
			vibrar(0.3, 60)
			print("JOGADOR leque voltaico alvos=%d" % usados.size()))
	if usados.is_empty():
		_raio_maga(b, fc, null, fcon, 3, [])
	for c in usados:
		_raio_maga(b, fc, c, fcon, 3, [], "estalo")

# ------------------------------------------------------------------ EXECUÇÃO, rótulos e dicas de primeira vez
func indefeso(c) -> bool:
	# atordoado, congelado ou preso (status), ou derrubado por um golpe pesado ('atordoado' em laço, 50+ q). Quem
	# apanha indefeso fica TONTO mais 20 q depois que passa: habilidade que atordoa + combo de 3 chega a tempo
	var resta := 0.0
	var st = status_de(c)
	if st != null:
		for id in [&"atordoado", &"congelado", &"preso"]:
			resta = maxf(resta, float(st.restante(id)))
	var d: Dictionary = ia.get(c, {})
	var est := String(d.get("st", ""))
	if est == "congelado":
		resta = maxf(resta, 0.2)
	elif est == "dano" and int(d.get("dur", 0)) >= 50:
		resta = maxf(resta, (float(d.get("t0", 0)) + float(d["dur"]) - s) / 60.0)
	if resta > 0.0:
		indefeso_ate[c] = maxi(int(indefeso_ate.get(c, -1)), sf + int(resta * 60.0) + TONTO_Q)
		return true
	return sf <= int(indefeso_ate.get(c, -1))

func _rotulo(b, alvo, txt: String, cor: Color) -> void:
	# CONTRA! / EXECUÇÃO! aparecem uma vez por golpe (o giro e a fissura acertam vários)
	var k := [b, txt]
	var tk := int(token.get(b, 0))
	if int(rotulo_tk.get(k, -1)) == tk:
		return
	rotulo_tk[k] = tk
	hud.numero(alvo.global_position + Vector3(0, float(FI.get(alvo.nome, {}).get("alt", 1.0)) + 0.55, 0), txt, cor, 30, "reacao")
	if b == heroi():
		print("JOGADOR %s em %s q%d (real %d)" % [txt, alvo.nome, sf, fr])

func dica(id: String, txt: String, sub: String, dur := 2.0, descoberta := false) -> void:
	# dica de primeira vez (uma por mecânica por partida); as de descoberta esperam 8 s entre uma e outra
	if dicas.has(id) or auto or hud == null:
		return
	if descoberta and fr < dica_ate:
		return
	dicas[id] = true
	if descoberta:
		dica_ate = fr + 480
	hud.aviso(txt, sub, dur)
	print("DICA %s" % id)

func _ia_carga(b, alvo, inim: Array) -> bool:
	# os aliados de IA também carregam de vez em quando (mostra a mecânica): 35% das vezes em que atacariam, 5 a 8 s
	# entre uma carga e outra
	if alvo == null or not pode_carregar(b) or sf < int(ia_carga_cd.get(b, 0)) or randf() > 0.35:
		return false
	var da := dist2(alvo, b)
	var quer := false
	match b.nome:
		"cavaleiro":
			var n := 0
			for c in inim:
				if dist2(c, b) < 2.3:
					n += 1
			quer = n >= 2 or da < 1.6
		"clerigo":
			quer = da < 3.2
		"arqueira":
			quer = da > 3.0 and da < 10.0
		"maga":
			quer = da > 2.5 and da < 7.0
	if not quer:
		return false
	ia_carga_cd[b] = sf + randi_range(300, 480)
	b.rotation.y = yaw_para(b.global_position, alvo.global_position)
	trilha[b][0][2] = b.rotation.y
	iniciar_carga(b)
	carga_h[b]["ia_solta"] = sf + randi_range(28, 50)
	print("IA carga %s q%d" % [b.nome, sf])
	return true

# ================================================================== HABILIDADES (3 por classe, recarga com cargas)
func hab_def(b, slot: int) -> Dictionary:
	return HABS[b.nome][slot]

func cargas_max(b) -> int:
	return 1 + int(stat(b, "cargas_tecnica"))

func recarga_q(b, slot: int) -> int:
	var cd := float(hab_def(b, slot)["cd"])
	cd *= maxf(0.25, 1.0 + stat(b, "recarga_tecnica_pct") / 100.0)
	cd /= 1.0 + stat(b, "recarga_tecnica_bonus")
	if b != heroi() and not auto:
		cd *= 1.6          # aliados de IA mais lentos
	return int(cd)

func hab_pronta(b, slot: int) -> bool:
	return int(hab_cargas[b][slot]) > 0

func reduzir_recargas(b, seg: float) -> void:
	for i in 3:
		if int(hab_prox[b][i]) > 0:
			hab_prox[b][i] = int(hab_prox[b][i]) - int(seg * 60.0)

func recargas_passo(b) -> void:
	var mx := cargas_max(b)
	for i in 3:
		var n: int = hab_cargas[b][i]
		if n < mx:
			if int(hab_prox[b][i]) < 0:
				hab_prox[b][i] = sf + recarga_q(b, i)
			elif sf >= int(hab_prox[b][i]):
				hab_cargas[b][i] = n + 1
				hab_prox[b][i] = sf + recarga_q(b, i) if n + 1 < mx else -1
		else:
			hab_prox[b][i] = -1
		var pronta: bool = int(hab_cargas[b][i]) > 0
		if pronta and not bool(hab_pronta_ant[b][i]) and b == heroi():
			# feedback de recarga pronta: o botão pisca e um tique curto
			hud.pronta(i)
			Som.tocar("recarga_pronta")
		hab_pronta_ant[b][i] = pronta
	# esquiva: cargas
	if int(esq_cargas[b]) < ESQ_CARGAS and int(esq_rec.get(b, -1)) >= 0 and sf >= int(esq_rec[b]):
		esq_cargas[b] = int(esq_cargas[b]) + 1
		esq_rec[b] = sf + ESQ_RECARGA if int(esq_cargas[b]) < ESQ_CARGAS else -1

func carga_frac(b, slot: int) -> float:
	if int(hab_cargas[b][slot]) > 0:
		return 1.0
	var p: int = hab_prox[b][slot]
	if p < 0:
		return 1.0
	return clampf(1.0 - float(p - sf) / float(maxi(recarga_q(b, slot), 1)), 0.0, 1.0)

func usar_hab(b, slot: int) -> bool:
	if not pode_hab(b):
		return false
	if not hab_pronta(b, slot):
		return false
	var h: Dictionary = hab_def(b, slot)
	var ok: bool = call("hab_" + String(h["id"]), b)
	if not ok:
		return false
	hab_cargas[b][slot] = int(hab_cargas[b][slot]) - 1
	if int(hab_prox[b][slot]) < 0:
		hab_prox[b][slot] = sf + recarga_q(b, slot)
	if b == heroi():
		print("JOGADOR habilidade %s (%s)" % [h["id"], b.nome])
		hud.usou(slot)
	habilidade_usada.emit(b, h["id"])
	BarramentoCombate.emitir("on_skill", {"fonte": b, "tecnica_id": String(h["id"]), "cargas_restantes": hab_cargas[b][slot], "posicao": chao(b.global_position),
		"ponto": estado[b].get("ponto", chao(b.global_position))})
	return true

func area_k(b) -> float:
	return 1.0 + stat(b, "area_tecnica_pct") / 100.0

func skill_acertou(b, tecnica: String, alvos: Array) -> void:
	if alvos.is_empty():
		return
	BarramentoCombate.emitir("on_skill_acertou", {"fonte": b, "tecnica_id": tecnica, "alvos": alvos, "alvo": alvos[0], "n_alvos": alvos.size(),
		"posicao": alvos[0].global_position})

# ------------------------------------------------------------------ CAVALEIRO
func hab_pancada(b) -> bool:
	# Pancada de Escudo (o usuário gostou: mantida). Avança, o escudo bate, atordoa forte e empurra quem está na frente.
	# v4: APARAR. Golpe corpo a corpo de frente que chega nos APARAR_Q primeiros quadros = "APARADO!" (sem dano, o
	# atacante fica atordoado, a pancada sai +50% e crítica e devolve meia recarga): veja acerta_heroi e _aparou.
	var fc := nivel_hab(ficha(b, "escudo"), "pancada")
	fc["dano"] = 3.0
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 3.0, 0.2)
	# aparar: vira para quem está prestes a bater nele de frente (a mira assistida escolheria o mais perto)
	var ameaca = _ameaca_frente(b, 22, 3.0)
	if ameaca != null:
		alvo = ameaca
	var yaw = yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)
	var s0 := iniciar_h(b, "escudo", fc, -1, "especial", yaw)
	estado[b]["aparar_ate"] = s0 + APARAR_Q
	if ameaca != null:
		b.rotation.y = float(yaw)        # a guarda já sai virada para o golpe (o giro suave chegaria tarde)
	if b == heroi():
		dica("hab_aparar", "PANCADA DE ESCUDO = APARAR", "aperte logo antes do golpe chegar: atordoa quem bateu e a Pancada sai crítica", 2.6)
	var fesc: int = s0 + int(fc["contato"])
	var dir := Vector3(sin(float(yaw)), 0, cos(float(yaw)))
	var L := 0.6
	if alvo != null:
		L = clampf(dist2(alvo, b) - 0.85, 0.0, 1.2)
	kb[b].append([sf, dir * L, fesc - sf])
	var ee: Dictionary = reg_ev(b, fx.disparar("escudo", fesc, {"heroi": chao(b.position), "dir": dir, "alvo": alvo, "pre": int(fc["antecipacao"][1]) + 1, "dur": 90, "segue": b}))
	ee["c_fn"] = func(kf: float) -> Vector3: return osso_hist("cav:escudo", float(fesc) + kf).origin
	Som.tocar_antes_do_contato("escorador_swing_leve", b.global_position, float(fesc - sf) / 60.0, 1.0)
	contato_h(b, s0 + 2, func(): b.rosto("brava"); rosto_ate[b] = fesc)
	contato_h(b, fesc, func():
		Som.tocar("escorador_impacto_final", b.osso_global("escudo").origin, 1.1, {"alvo": "carne"})
		var aparados: Array = estado[b].get("aparados", [])
		if not aparados.is_empty():
			ee["aparou"] = true          # o fx troca a meia-lua de choque por um corte de aço frio
		var acertos := golpe_melee(b, fc, ee, "escudo", 0, "escorador_impacto_final", 1.7 * area_k(b), "pancada")
		# quem foi aparado leva a resposta mesmo um pouco fora do arco (ele estava batendo no escudo)
		for c in aparados:
			if not c in acertos and em_jogo.has(c) and not morto.has(c) and dist2(c, b) < 2.6:
				acertar_h(b, c, fc, {}, "escudo", 0, "pancada", "", ponto_no_corpo(c, b.global_position))
				acertos.append(c)
		if acertos.is_empty():
			J.golpe({"tremor": 0.3, "hitstop": 2, "zoom": 0.02, "peso": "medio"}, b.osso_global("escudo").origin, dir, null, b, "escudo")
		for c in acertos:
			if em_jogo.has(c) and not morto.has(c) and not c in aparados:
				atordoar(c, 60, b)
		skill_acertou(b, "pancada", acertos))
	return true

func hab_investida(b) -> bool:
	# Investida: arranca 4,2 m atravessando os inimigos com o escudo na frente; cada um leva 2, é jogado para o lado e
	# atordoado. Armadura durante a corrida (não é interrompido).
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 6.0, 0.6)
	if alvo != null and intencao[b].length() < 0.2:
		dirm = (alvo.global_position - b.global_position); dirm.y = 0; dirm = dirm.normalized()
	var fc := AH.ficha("cavaleiro", "investida")
	var s0 := iniciar_h(b, "investida", nivel_hab(fc, "investida"), -1, "hab_mov", atan2(dirm.x, dirm.z))
	var st: Dictionary = estado[b]
	st["dir"] = dirm
	st["p0"] = trilha[b][0][1]
	st["dist"] = 4.2 * area_k(b)
	st["q0"] = s0 + int(fc["ativo"][0])
	st["q1"] = s0 + int(fc["ativo"][1])
	st["atingidos"] = []
	st["ultimo_u"] = 0.0
	st["passo_fn"] = Callable(self, "investida_passo")
	st["trava_ate"] = st["q1"]
	armadura_ate[b] = st["q1"] + 4
	b.rotation.y = atan2(dirm.x, dirm.z)
	# v4: 'dash' é a arrancada; 'dur' inclui a frenagem e os sulcos; 'hits' recebe os atropelados (investida_passo)
	var dash: int = int(fc["ativo"][1]) - int(fc["ativo"][0])
	st["ev"] = reg_ev(b, fx.disparar("investida", int(st["q0"]), {"no": b, "dir": dirm, "dash": dash, "dur": dash + 60, "p0": st["p0"], "dist": st["dist"], "hits": []}))
	contato_h(b, int(st["q0"]), func():
		Som.tocar("investida", b.global_position, 1.0)
		J.tremer(0.2, dirm); J.soco(0.02)
		b.rosto("grito"); rosto_ate[b] = int(st["q1"]))
	return true

func investida_passo(b, st: Dictionary) -> void:
	var q0: int = st["q0"]; var q1: int = st["q1"]
	var u := clampf((s - float(q0)) / float(q1 - q0), 0.0, 1.0)
	var d: Vector3 = st["dir"]
	var p: Vector3 = limitar((st["p0"] as Vector3) + d * float(st["dist"]) * eo(u), trilha[b][0][1])
	trilha[b] = [[0, Vector3(p.x, 0, p.z), atan2(d.x, d.z)]]
	vel[b] = d * (VEL_CORRE * 1.6 if u < 1.0 else 0.0)
	# rastro de geada (Penduricalho): pinta gelo a cada ~0,8 m
	var c = cinto_de(b)
	if c != null and c.tem_buff("rastro_geada", BarramentoCombate.tempo) and u > float(st["ultimo_u"]) + 0.8 / float(st["dist"]):
		st["ultimo_u"] = u
		var bf: Dictionary = c.buffs["rastro_geada"]["params"]
		pintar_celula("gelo", chao(p), float(bf.get("R", 0.8)), float(bf.get("dur", 5.0)), b)
	if sf < q0 or u >= 1.0:
		return
	for x in vivos():
		if x in st["atingidos"]:
			continue
		var dv: Vector3 = x.global_position - p; dv.y = 0
		if dv.length() < 0.95 + (0.2 if elite(x) else 0.0):
			st["atingidos"].append(x)
			var lado := Vector3.UP.cross(d).normalized()
			var sg := 1.0 if dv.dot(lado) >= 0.0 else -1.0
			var fc := nivel_hab({"contato": 0}, "investida")
			fc["dano"] = 2.0
			fc["kb_m"] = 0.0
			var pc := ponto_no_corpo(x, b.global_position)
			acertar_h(b, x, fc, {}, "escudo", 0, "investida", "", pc)
			if em_jogo.has(x) and not morto.has(x):
				kb[x].append([sf, (lado * sg * 0.9 + d * 0.8) * 1.3 * float(FI[x.nome]["kb"]), 16])
			# v4: impacto lateral pequeno desenhado pela própria Investida (não mais uma Pancada inteira por inimigo)
			if st.has("ev"):
				(st["ev"]["hits"] as Array).append([sf - int(st["ev"]["f0"]), pc, sg])
			Som.tocar("escorador_impacto_final", pc, 0.9, {"alvo": "carne"})
	if u >= 0.999 and not st.get("fim_feito", false):
		st["fim_feito"] = true
		skill_acertou(b, "investida", st["atingidos"])

func hab_grito(b) -> bool:
	# Grito de Guerra (Provocar): atrai os inimigos a 6 m (eles mudam o alvo para o Cavaleiro), empurra quem está
	# colado e dá ARMADURA por 4 s (dano pela metade, não é interrompido).
	var fc := nivel_hab(AH.ficha("cavaleiro", "grito"), "grito")
	var s0 := iniciar_h(b, "grito", fc, -1, "especial", null)
	var fg: int = s0 + int(fc["contato"])
	var R := 6.0 * area_k(b)
	reg_ev(b, fx.disparar("grito", fg, {"no": b, "R": R, "dur": 240, "pre": 16}))
	contato_h(b, fg, func():
		Som.tocar("grito", b.global_position, 1.0)
		J.golpe(fc, b.global_position + Vector3(0, 0.8, 0), Vector3.DOWN, null, b, "grito")
		# v4 (efeito): a FOV abre por um instante e a grama e os fungos se curvam no raio inteiro do grito
		J.soco(-0.03)
		J.choque_cenario(b.global_position, 1.0, R)
		vibrar(0.4, 120)
		armadura_ate[b] = sf + 240
		var st = status_de(b)
		if st != null:
			st.aplicar(&"armadura", b, 4.0)
		hud.numero(b.global_position + Vector3(0, 1.7, 0), "ARMADURA", Color(1.0, 0.6, 0.3), 26, "habilidade")
		var atraidos: Array = []
		for c in vivos():
			var dd := dist2(c, b)
			if c.nome == "treino" or dd > R:
				continue
			ia[c]["alvo"] = b
			provocado[c] = [b, sf + 240]
			if ia[c]["st"] == "persegue":
				ia[c]["t0"] = sf
			atraidos.append(c)
			fx.disparar("provocado", sf, {"alvo": c, "alt": float(FI[c.nome]["alt"]), "dur": 240, "de": b})
			if dd < 1.8:
				var dv: Vector3 = c.global_position - b.global_position
				empurrar(c, dv, 0.8, 12, 0, 30, b)
		skill_acertou(b, "grito", atraidos))
	return true

# ------------------------------------------------------------------ ARQUEIRA
func hab_tiro_carregado(b) -> bool:
	# v4 FLECHA-ARPÃO (o id continua "tiro_carregado"): um arpão de ponta larga, com corda, atravessa a fila e EMPURRA
	# cada inimigo 1,4 m na linha do tiro. Se o empurrão bate em parede, coluna, obstáculo ou na beira do abismo, o
	# inimigo fica PREGADO (atordoa 90 q, +1 de dano); se bate em outro inimigo, os dois tomam 1 e ficam atordoados 40 q.
	# 3 de dano em cada um; o arpão crava na parede (ou no chão, no fim do alcance). Veja _arpao_solta.
	var fc := nivel_hab(ficha_h(b, "arpao"), "tiro_carregado")
	fc["dano"] = 3.0
	fc["kb_m"] = 0.0           # o empurrão é o do arpão (medido contra as paredes), não o do acerto
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 12.0, 0.75)
	# a IA (e o jogador sem direcional) prefere quem tem parede logo atrás
	var yaw = yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)
	var s0 := iniciar_h(b, "arpao", fc, -1, "especial", yaw)
	var fs: int = s0 + int(fc["contato"])
	var dir0 := Vector3(sin(float(yaw)), 0, cos(float(yaw)))
	var ev: Dictionary = reg_ev(b, fx.disparar("arpao", fs, {"no": b, "dir": dir0, "pre": int(fc["contato"]), "dur": ARPAO_FICA + 60, "fica": ARPAO_FICA,
		"L": 0.0, "parede": false, "voo": 0, "pregados": [], "batidas": [], "furos": [], "solto": false}))
	contato_h(b, s0 + 4, func(): b.rosto("esforco"); rosto_ate[b] = fs + 4)
	contato_h(b, fs, func(): _arpao_solta(b, fc, ev, alvo))
	if b == heroi():
		dica("hab_arpao", "FLECHA-ARPÃO", "empurra 1,4 m na linha: contra parede, coluna ou beira = PREGADO", 2.6)
	return true

func hab_flecha_gelo(b) -> bool:
	# Flecha de Gelo: no INIMIGO aplica Gelo (molhado/na água ou já gelado -> CONGELA 2 s); no ALIADO vira
	# CASCA DE GELO (absorve 4, deixa imune ao raio da Corrente, derrete em 3 s). Mira em inimigos e aliados.
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 12.0, 0.6, true)
	var fc := nivel_hab(AH.ficha("arqueira", "tiro_gelo"), "flecha_gelo")
	fc["dano"] = 1.0
	var yaw = yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)
	var s0 := iniciar_h(b, "tiro_gelo", fc, -1, "especial", yaw)
	if alvo != null and alvo in herois:
		var de: Vector3 = b.osso_global("arco").origin
		var fs: int = s0 + int(fc["contato"])
		var hit: Vector3 = alvo.global_position + Vector3(0, 0.55, 0)
		var voo := maxi(3, int(round((hit - de).length() / 0.36)))
		var fv: int = fs + voo
		var aliado = alvo
		var e: Dictionary = reg_ev(b, fx.disparar("gelo", fv, {"de": de, "alvo": aliado, "alt": 0.55, "sem_arco": true, "selo_R": 0.85, "dur_casca": 180, "dur": 240,
			"choques": [], "segue_arco": b}))
		contato_h(b, fs, func():
			Som.tocar("gancho_lancar", b.global_position, 0.8, {"pitch": 1.3})
			ev_acao[b].erase(e))
		contato(fv, func():
			if not fx.eventos.has(e):
				return
			casca_ev[aliado] = e
			Quimica.aplicar("gelo", aliado, b, 1.0)
			J.golpe({"tremor": 0.18, "hitstop": 3, "zoom": 0.015, "peso": "leve"}, hit, (aliado.global_position - b.global_position).normalized(), null, null, "gelo")
			aliado.rosto("surpresa"); rosto_ate[aliado] = sf + 20
			skill_acertou(b, "flecha_gelo", [aliado]))
		return true
	var e2 := tiro_h(b, fc, alvo, "gelo", 0, "flecha_gelo")
	# v4 (efeito): a flecha de gelo tem desenho próprio (cristal na ponta, trilha de cristais, flor no impacto)
	e2["tipo"] = "flecha_gelo"
	if alvo != null:
		contato(int(e2["f0"]), func():
			if int(e2.get("_cancelada", 0)) == 1:
				return
			Som.tocar("gelo_flecha", alvo.global_position, 1.0)
			skill_acertou(b, "flecha_gelo", [alvo]))
	return true

func hab_salto_chuva(b) -> bool:
	# Salto para trás com chuva de flechas: pula 2,6 m para trás (invulnerável no salto) e atira para o alto;
	# 7 flechas caem em 1,8 m em volta do alvo (1 de dano e um tranco cada).
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 8.0, 0.4)
	var frente: Vector3 = (alvo.global_position - b.global_position) if alvo != null else dirm
	frente.y = 0.0; frente = frente.normalized()
	var fc := AH.ficha("arqueira", "salto_tras")
	var s0 := iniciar_h(b, "salto_tras", nivel_hab(fc, "chuva"), -1, "hab_mov", atan2(frente.x, frente.z))
	var st: Dictionary = estado[b]
	st["dir"] = -frente
	st["p0"] = trilha[b][0][1]
	st["q0"] = s0 + 2; st["q1"] = s0 + 20
	st["passo_fn"] = Callable(self, "salto_passo")
	st["trava_ate"] = s0 + 16
	invul[b] = s0 + 18
	var centro: Vector3 = alvo.global_position if alvo != null else b.global_position + frente * 3.5
	centro = chao(limitar(centro))
	st["ponto"] = centro
	var R := 1.8 * area_k(b)
	var quedas: Array = []
	var rng := RandomNumberGenerator.new(); rng.seed = sf
	var n := 7
	for i in n:
		var ang := rng.randf() * TAU
		var r := sqrt(rng.randf()) * R
		if i == 0 and alvo != null:
			r = 0.15
		var p := centro + Vector3(cos(ang) * r, 0, sin(ang) * r)
		quedas.append([14 + i * 4, chao(p)])
	var f_lanca: int = s0 + int(fc["contato"])
	var ev: Dictionary = reg_ev(b, fx.disparar("chuva", f_lanca, {"de": b.global_position + Vector3(0, 0.9, 0), "centro": centro, "R": R, "quedas": quedas, "dur": 14 + n * 4 + 64,
		"no": b, "p0": st["p0"]}))
	contato_h(b, s0 + 2, func(): Som.tocar("esquiva", b.global_position, 1.0, {"pitch": 0.9}); poeira_em(b.global_position, 4, 0.5))
	contato_h(b, f_lanca, func():
		ev["de"] = b.osso_global("arco").origin
		ev_acao[b].erase(ev)
		Som.tocar("chuva_lancar", b.global_position, 1.0))
	var atingidos: Array = []
	for q in quedas:
		var fq: int = f_lanca + int(q[0])
		var pq: Vector3 = q[1]
		contato(fq, func():
			if not fx.eventos.has(ev):
				return
			Som.tocar("chuva_cai", pq, 0.8)
			J.tremer(0.05, Vector3.DOWN)
			for c in vivos():
				if Vector2(c.global_position.x - pq.x, c.global_position.z - pq.z).length() < 0.75:
					var fcc := nivel_hab({"contato": 0}, "chuva")
					fcc["dano"] = 1.0
					acertar_h(b, c, fcc, {}, "flecha", 0, "salto_chuva", "", ponto_no_corpo(c, pq + Vector3(0, 2, 0)))
					if not c in atingidos:
						atingidos.append(c))
	contato(f_lanca + int(quedas[-1][0]) + 1, func(): skill_acertou(b, "salto_chuva", atingidos))
	return true

func salto_passo(b, st: Dictionary) -> void:
	var u := clampf((s - float(st["q0"])) / float(int(st["q1"]) - int(st["q0"])), 0.0, 1.0)
	var d: Vector3 = st["dir"]
	var p: Vector3 = limitar((st["p0"] as Vector3) + d * 2.6 * eo(u), trilha[b][0][1])
	trilha[b] = [[0, Vector3(p.x, 0, p.z), atan2(-d.x, -d.z)]]
	vel[b] = Vector3.ZERO

# ------------------------------------------------------------------ MAGA
func hab_arco_voltaico(b) -> bool:
	# Arco Voltaico: o cajado bate no chão. Seco: descarga de 2,6 m. DENTRO DA POÇA vira a CORRENTE (4,4 m): corre pela
	# água e pega todo mundo molhado, inimigo ou aliado; a Casca de Gelo isola o aliado. Gelo no chão estilhaça.
	var fc := nivel_hab(ficha(b, "ataque3"), "arco_voltaico")
	fc["dano"] = 2.0
	var s0 := iniciar_h(b, "ataque3", fc, -1, "especial", null)
	var fcor: int = s0 + int(fc["contato"])
	var o0 := chao(b.position)
	var agua0 := na_agua(b.position)
	var ec: Dictionary = reg_ev(b, fx.disparar("corrente", fcor, {"o": o0, "ponta": o0 + Vector3(0, 1.0, 0), "alvos": [], "agua": mundo.agua_mat if agua0 else null,
		"alcance": 4.2 if agua0 else 2.4, "dur": 100, "pre": 24, "circ_R": 1.6 if agua0 else 1.1}))
	ec["ponta_fn_b"] = b
	Som.tocar_antes_do_contato("cristaleira_carga", b.global_position, float(fcor - sf) / 60.0, 1.2)
	contato_h(b, s0 + 4, func(): b.rosto("esforco"); rosto_ate[b] = fcor)
	contato_h(b, fcor, func():
		# o ponto do toque é o chão sob o cajado AGORA (ela pode ter andado na carga)
		var o: Vector3 = b.osso_global("cristal").origin
		o = chao(Vector3(o.x, 0, o.z))
		var agua := na_agua(o) and Quimica.celula_em(o, "gelo").is_empty()
		if agua:
			o.y = POCA_Y + 0.03
		ec["o"] = o
		var alcance := (4.4 if agua else 2.6) * area_k(b)
		var am: Array = []
		for c in vivos():
			if c.global_position.distance_to(o) < alcance:
				am.append(c)
		ec["alvos"] = am
		J.golpe(fc, o, Vector3.DOWN, null, b, "corrente")
		Som.tocar("cristaleira_impacto_final", o + Vector3(0, 0.6, 0), 1.2, {"alvo": "carne"})
		b.rosto("grito"); rosto_ate[b] = sf + 26
		respingo(o, 24 if agua else 8, 1.0)
		vibrar(0.5, 100)
		if agua:
			Som.tocar("corrente_reacao", o, 1.2)
			if b == heroi():
				hud.aviso("A Corrente!", "o raio correu pela poça", 1.3)
		for c in am:
			if not em_jogo.has(c) or morto.has(c):
				continue
			tremelica[c] = [sf, sf + 36]
			acertar_h(b, c, fc, {}, "estalo", 0, "arco_voltaico", "estalo" if not agua else "", ponto_no_corpo(c, o))
			if agua and em_jogo.has(c) and not morto.has(c):
				var stc = status_de(c)
				if stc:
					stc.aplicar(&"molhado", b, 6.0)
				atordoar(c, 50, b)
		if agua:
			BarramentoCombate.emitir("on_reaction", {"fonte": b, "reacao": "corrente", "forca": 1.0, "participantes": [b] + am, "posicao": o, "alvos": am, "materias_reacao": ["estalo", "agua"]})
		# gelo no chão ao alcance: o raio estilhaça a poça congelada
		for cel in Quimica.celulas.duplicate():
			if cel["materia"] == "gelo" and Vector2(cel["p"].x - o.x, cel["p"].z - o.z).length() < alcance + float(cel["R"]):
				Quimica.celulas.erase(cel)
				Quimica.disparar("estilhaco", {"fonte": b, "alvo": null, "posicao": cel["p"], "R": float(cel["R"]), "forca": 1.0, "celula": true})
		# a Corrente corre por quem está na água: a Casca de Gelo isola (acende e devolve uma faísca)
		if agua:
			for h_ in em_campo():
				if caido.has(h_) or not na_agua_no(h_) or h_.global_position.distance_to(o) > alcance + 0.2:
					continue
				var sth = status_de(h_)
				var conduz: bool = stat(h_, "casca_conduz") > 0.0 or _grupo_stat("casca_conduz") > 0.0
				var sobra: float = sth.absorver(&"estalo", 1.0, conduz) if sth != null else 1.0
				if sobra <= 0.0:
					var ev = casca_ev.get(h_)
					if ev != null:
						(ev["choques"] as Array).append(sf - int(ev["f0"]))
						ev["choque_de"] = o + Vector3(0, 0.1, 0)
					hud.numero(h_.global_position + Vector3(0, 1.3, 0), "Isolado!", Color(0.6, 0.92, 1.0), 26, "reacao")
					Som.tocar("gelo_absorve", h_.global_position, 0.9)
				elif h_ != b or true:
					tremelica[h_] = [sf, sf + 30]
					dano_heroi(h_, 1.0, (h_.global_position - o).normalized(), "corrente")
					hud.numero(h_.global_position + Vector3(0, 1.6, 0), "sem Casca de Gelo!", Color(0.6, 0.85, 1.0), 20)
		skill_acertou(b, "arco_voltaico", am))
	return true

func _grupo_stat(nome: String) -> float:
	var t := 0.0
	for h_ in herois:
		t += stat(h_, nome)
	return t

func hab_cadeia(b) -> bool:
	# Corrente em Cadeia: o raio pula de inimigo em inimigo (até 4 saltos, 3,5 m), 2 de dano caindo 20% por salto;
	# molhado recebe Corrente, CONGELADO ESTILHAÇA (Gelo + Estalo). Cristal Rachado: +1 salto só em molhados/congelados.
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 9.0, 0.5)
	var fc := nivel_hab(AH.ficha("maga", "cadeia"), "cadeia")
	var yaw = yaw_para(b.global_position, alvo.global_position) if alvo != null else atan2(dirm.x, dirm.z)
	var s0 := iniciar_h(b, "cadeia", fc, -1, "especial", yaw)
	var fcon: int = s0 + int(fc["contato"])
	if alvo == null:
		contato_h(b, fcon, func():
			var tip: Vector3 = b.osso_global("cristal").origin
			fx.disparar("estalo", sf, {"ponta": tip, "alvo": b, "nivel": 0, "cadeia": [], "pre": 0, "dur": 1})
			Som.tocar("cristaleira_impacto_leve", tip, 0.6))
		return true
	# a cadeia é escolhida no contato (os inimigos andam durante a carga)
	var saltos: Array = [alvo]
	var ec: Dictionary = reg_ev(b, fx.disparar("cadeia", fcon, {"ponta_fn": func(_f) -> Vector3: return b.osso_global("cristal").origin, "saltos": saltos, "passo": 5,
		"dur": 5 * 6 + 130}))
	Som.tocar_antes_do_contato("cristaleira_carga", b.global_position, float(fcon - sf) / 60.0, 1.0)
	contato_h(b, fcon, func():
		var n_max := 4
		var extra_molh := int(stat(b, "cadeia_saltos_molhados"))
		var atual = alvo
		while saltos.size() < n_max + 1 + extra_molh:
			var prox = null; var md := 3.5 * area_k(b)
			for c in vivos():
				if c in saltos:
					continue
				var dd := dist2(c, atual)
				var stc = status_de(c)
				var molh: bool = stc != null and (stc.tem(&"molhado") or stc.tem(&"congelado")) or na_agua_no(c)
				if saltos.size() >= n_max + 1 and not molh:
					continue
				if dd < md:
					md = dd; prox = c
			if prox == null:
				break
			saltos.append(prox)
			atual = prox
		ec["saltos"] = saltos
		Som.tocar("cadeia", alvo.global_position, 1.0)
		vibrar(0.3, 60)
		for i in saltos.size():
			var c = saltos[i]
			var fci := fc.duplicate()
			fci["dano"] = 2.0 * pow(0.8, i)
			if i > 0:
				fci["hitstop"] = 1; fci["tremor"] = 0.06
			var ci = c
			contato(sf + 5 * i, func():
				if em_jogo.has(ci) and not morto.has(ci):
					acertar_h(b, ci, fci, {}, "estalo", 0, "cadeia", "estalo", ponto_no_corpo(ci, b.global_position)))
		contato(sf + 5 * saltos.size(), func(): skill_acertou(b, "cadeia", saltos)))
	return true

func hab_lampejo(b) -> bool:
	# Lampejo: teleporte curto (3,6 m) para onde o direcional aponta (invulnerável no salto); deixa uma FAÍSCA no
	# lugar de onde saiu, que estoura em 0,6 s (2 de dano em 1,4 m, Estalo, atordoa).
	var d: Vector3 = intencao[b] if intencao[b].length() > 0.2 else -fw_de(b)
	d.y = 0.0; d = d.normalized()
	var fc := nivel_hab(AH.ficha("maga", "lampejo"), "lampejo")
	var s0 := iniciar_h(b, "lampejo", fc, -1, "especial", atan2(d.x, d.z) if intencao[b].length() > 0.2 else null)
	var p0: Vector3 = trilha[b][0][1]
	var p1 := limitar(p0 + d * 3.6 * area_k(b), p0)
	var fl: int = s0 + int(fc["contato"])
	var R := 1.4 * area_k(b)
	var ev: Dictionary = reg_ev(b, fx.disparar("lampejo", fl, {"de": chao(p0), "para": chao(p1), "k_exp": 36, "R": R, "dur": 120, "no": b}))
	invul[b] = fl + 12
	contato_h(b, fl, func():
		ev_acao[b].erase(ev)
		trilha[b] = [[0, Vector3(p1.x, 0, p1.z), b.rotation.y]]
		kb[b] = []
		vel[b] = Vector3.ZERO
		b.impacto(1.0, 0.3)
		J.soco(0.02); J.tremer(0.12, d)
		Som.tocar("lampejo", p1, 1.0)
		vibrar(0.25, 40))
	contato(fl + 36, func():
		var g := chao(p0)
		Som.tocar("faisca_estouro", g, 1.0)
		J.golpe(nivel_hab({}, "lampejo"), g + Vector3(0, 0.3, 0), Vector3.DOWN, null, b, "lampejo")
		var acertos: Array = []
		for c in vivos():
			if Vector2(c.global_position.x - g.x, c.global_position.z - g.z).length() < R:
				var fcc := nivel_hab({"contato": 0}, "lampejo")
				fcc["dano"] = 2.0
				acertar_h(b, c, fcc, {}, "estalo", 0, "lampejo", "estalo", ponto_no_corpo(c, g))
				acertos.append(c)
		skill_acertou(b, "lampejo", acertos))
	return true

# ------------------------------------------------------------------ CLÉRIGO
func hab_esmagamento(b) -> bool:
	# v4 SALTO DO JUÍZO (o id continua "esmagamento"): o Clérigo salta até 4,5 m para o alvo (ou para o direcional),
	# invulnerável no ar, com a marca dourada no ponto de pouso. No pouso: 4 no centro e 3 em 2 m, PUXA quem está a
	# 3 m 0,7 m para o centro (a Pancada empurra; o Salto junta), atordoa 1 s, estilhaça congelado e consagra o chão.
	var fc := nivel_hab(AH.ficha("clerigo", "salto_juizo"), "esmagamento")
	fc["dano"] = 4.0
	fc["kb_m"] = 0.0
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, JUIZO_MAX + 0.8, 0.3)
	var p0: Vector3 = trilha[b][0][1]; p0.y = 0.0
	var dir := dirm
	var dist := JUIZO_MAX if intencao[b].length() > 0.2 else 2.4
	if alvo != null:
		dir = alvo.global_position - p0; dir.y = 0.0
		dist = clampf(dir.length() - 0.75, 0.0, JUIZO_MAX)      # pousa logo antes: a maça cai em cima do alvo
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else fw_de(b)
	var p1 := _pouso_juizo(p0, dir, dist)
	var s0 := iniciar_h(b, "salto_juizo", fc, -1, "hab_mov", atan2(dir.x, dir.z))
	var st: Dictionary = estado[b]
	st["dir"] = dir
	st["p0"] = p0; st["p1"] = p1
	st["q0"] = s0 + int(fc["ativo"][0]); st["q1"] = s0 + int(fc["contato"])
	st["alt"] = 0.45 + 0.14 * p0.distance_to(p1)
	st["passo_fn"] = Callable(self, "juizo_passo")
	st["trava_ate"] = st["q1"] + 2
	st["ponto"] = chao(p1)
	invul[b] = int(st["q1"])
	b.rotation.y = atan2(dir.x, dir.z)
	_evento_teste("salto")
	var fcon: int = st["q1"]
	var R := JUIZO_R * area_k(b)
	var ej: Dictionary = reg_ev(b, fx.disparar("juizo", fcon, {"no": b, "p0": chao(p0), "p1": chao(p1), "dir": dir, "R": R, "R_puxa": JUIZO_PUXA_R * area_k(b),
		"pre": int(fc["contato"]), "q_ar": int(st["q1"]) - int(st["q0"]), "alt": st["alt"], "dur": 160, "alvos": []}))
	Som.tocar_antes_do_contato("coveira_swing", b.global_position, float(fcon - sf) / 60.0, 1.4)
	contato_h(b, s0 + 4, func(): b.rosto("esforco"); rosto_ate[b] = fcon)
	contato_h(b, int(st["q0"]), func():
		Som.tocar("esquiva", b.global_position, 1.0, {"pitch": 0.7})
		poeira_em(b.global_position, 6, 0.6)
		J.soco(0.015))
	contato_h(b, fcon, func(): _juizo_pouso(b, fc, ej))
	if b == heroi():
		dica("hab_juizo", "SALTO DO JUÍZO", "salta no alvo (ou no direcional), invulnerável no ar, e PUXA quem está em volta", 2.6)
	return true

func hab_bencao(b) -> bool:
	# v4 SANTUÁRIO (o id continua "bencao"): cura 2 na hora (levanta quem caiu) e deixa um círculo de 2,8 m no chão
	# por 5 s. Aliados dentro regeneram 0,5 a cada 0,5 s e tomam 30% menos dano; inimigos dentro andam a 60%. Só
	# empurra quem está colado (1,2 m). Veja santuarios_passo.
	var fc := nivel_hab(ficha_h(b, "santuario"), "bencao")
	var s0 := iniciar_h(b, "santuario", fc, -1, "especial", null)
	var fb: int = s0 + int(fc["contato"])
	var R := SANT_R * area_k(b)
	var es: Dictionary = reg_ev(b, fx.disparar("santuario", fb, {"base": chao(b.position), "no": b, "R": R, "pre": int(fc["contato"]), "dura": SANT_Q,
		"dur": SANT_Q + 40, "dentro": [], "curas": []}))
	contato_h(b, fb, func():
		var g := chao(b.position)
		es["base"] = g
		ev_acao[b].erase(es)        # plantado: o santuário fica mesmo se o Clérigo esquivar depois
		J.golpe(fc, g + Vector3(0, 0.3, 0), Vector3.DOWN, null, b, "bencao")
		Som.tocar("floracao", g + Vector3(0, 1.0, 0), 1.0)
		Som.tocar("martelo_carga", g, 0.5, {"pitch": 1.5, "volume_db": -8.0})
		b.rosto("alegria"); rosto_ate[b] = fb + 50
		vibrar(0.3, 80)
		var curados: Array = []
		for h_ in em_campo():
			if Vector2(h_.global_position.x - g.x, h_.global_position.z - g.z).length() > R:
				continue
			if caido.has(h_):
				levantar(h_, 0.4, true)
			else:
				curar(h_, SANT_CURA, b)
			curados.append(h_)
			(es["curas"] as Array).append([sf - int(es["f0"]), h_])
		var acertos: Array = []
		for c in vivos():
			var d: Vector3 = c.global_position - g; d.y = 0
			if d.length() < SANT_EMPURRA:
				empurrar(c, d, 0.9, 14, 1, 40, b)
				acertos.append(c)
		santuarios.append({"p": g, "R": R, "ate": sf + SANT_Q, "dono": b, "prox": sf + SANT_TIQUE, "ev": es})
		_evento_teste("santuario")
		if b == heroi():
			print("JOGADOR santuário: curou %d, empurrou %d" % [curados.size(), acertos.size()])
		skill_acertou(b, "bencao", curados + acertos))
	if b == heroi():
		dica("hab_santuario", "SANTUÁRIO", "fique dentro do círculo: regenera e toma 30% menos dano; inimigos ficam lentos", 2.6)
	return true

# ================================================================== v4: HABILIDADES REDESENHADAS (COMBATE.md, "v4: habilidades redesenhadas")
# Pancada de Escudo = APARAR, Esmagamento = SALTO DO JUÍZO, Bênção = SANTUÁRIO, Tiro Carregado = FLECHA-ARPÃO.
const APARAR_Q := 12            # o golpe que chega nos 12 primeiros quadros da Pancada é aparado
const APARAR_ATORDOA := 80      # o atacante aparado fica atordoado (elite/chefe: APARAR_ATORDOA_ELITE)
const APARAR_ATORDOA_ELITE := 45
const AVISO_APARAR_Q := 18      # o botão da Pancada pisca quando um golpe de frente vai chegar em até 18 q
const JUIZO_MAX := 4.5          # alcance do Salto do Juízo (m)
const JUIZO_R := 2.0            # área do pouso (4 no centro, 3 até aqui)
const JUIZO_CENTRO := 1.1
const JUIZO_PUXA_R := 3.0       # puxa quem está até aqui...
const JUIZO_PUXA := 0.7         # ...0,7 m para o centro
const SANT_R := 2.8             # raio do Santuário
const SANT_Q := 300             # dura 5 s
const SANT_CURA := 2.0          # cura na hora
const SANT_REGEN := 0.5         # e mais 0,5 a cada SANT_TIQUE quadros para quem está dentro
const SANT_TIQUE := 30
const SANT_EMPURRA := 1.2       # só empurra quem está colado
const ARPAO_ALCANCE := 11.0
const ARPAO_VEL := 0.5          # m por quadro (30 m/s)
const ARPAO_EMPURRA := 1.4
const ARPAO_PREGA := 90         # atordoa quem bate na parede (elite: ARPAO_PREGA_ELITE)
const ARPAO_PREGA_ELITE := 50
const ARPAO_BATE := 40          # dois inimigos que se chocam
const ARPAO_FICA := 110         # o arpão fica cravado na parede (quadros)
var santuarios: Array = []      # [{p, R, ate, dono, prox, ev}]
var roteiro_apara := false      # testes: o roteiro pediu "apara"
var fotos_evento := {}          # testes: evento -> [[atraso, nome]] (fev=)
var fotos_agenda: Array = []    # testes: [[quadro real, nome]]
func _evento_teste(ev: String) -> void:
	if fotos_evento.has(ev):
		for it in fotos_evento[ev]:
			fotos_agenda.append([fr + int(it[0]), it[1]])
		fotos_evento.erase(ev)

func _fotos_teste() -> void:
	var resto: Array = []
	for it in fotos_agenda:
		if fr >= int(it[0]):
			fotos_pedidas.append(it[1])
		else:
			resto.append(it)
	fotos_agenda = resto
var salto_alt := {}             # herói -> altura atual do Salto do Juízo (o modelo sobe; a trilha fica no chão)

# ---- atordoamento FORÇADO (aparar, pregar): ignora a hiper-armadura; durante ele, outro atordoamento não encurta
func _atordoar_forcado(c, q: int, fonte, anim := "atordoado") -> void:
	if not ia.has(c) or morto.has(c) or not em_jogo.has(c):
		return
	var d: Dictionary = ia[c]
	if d["st"] in ["surge", "morto", "fora", "urro"]:
		return
	if fonte != null and fonte != heroi() and not auto:
		q = int(q * 0.6)
	if c.nome == "treino":
		anim = "dano_forte"
	assentar(c)
	agenda[c] = []
	tocar(c, sf, anim, 1.0, anim == "atordoado")
	d["st"] = "dano"; d["t0"] = sf; d["dur"] = q
	d["firme"] = sf + q + 50
	d["forcado_ate"] = sf + q
	estado[c]["acao"] = "dano"
	var st = status_de(c)
	if st != null:
		st.aplicar(&"atordoado", fonte, q / 60.0)

func atordoar(c, q: int, fonte = null) -> void:
	# um atordoamento forçado (aparado, pregado) não é encurtado por um golpe comum no meio dele
	if ia.has(c) and sf < int(ia[c].get("forcado_ate", -1)):
		return
	super.atordoar(c, q, fonte)

# ---- APARAR (Pancada de Escudo)
func acerta_heroi(c, b, dano: float, dv: Vector3, kbm: float, bloqueavel := true) -> bool:
	if _pode_aparar(c, b, dv):
		_aparou(c, b, dv)
		return false
	return super.acerta_heroi(c, b, dano, dv, kbm, bloqueavel)

func _pode_aparar(c, b, dv: Vector3) -> bool:
	if b == null or c == null or b.nome != "cavaleiro" or caido.has(b):
		return false
	var st: Dictionary = estado.get(b, {})
	if String(st.get("acao", "")) != "escudo" or not st.has("aparar_ate") or sf > int(st["aparar_ate"]):
		return false
	# de frente: o golpe vem de onde o escudo olha, e quem bate está na frente e perto (corpo a corpo)
	var fb := fw_de(b)
	var dc: Vector3 = c.global_position - b.global_position; dc.y = 0.0
	if dc.length() > 3.4 + (0.6 if elite(c) else 0.0):
		return false
	var vindo := -dv.normalized() if dv.length() > 0.01 else dc.normalized()
	return fb.dot(vindo) > 0.2 and (dc.length() < 0.4 or fb.dot(dc.normalized()) > 0.2)

func _aparou(c, b, dv: Vector3) -> void:
	var st: Dictionary = estado[b]
	var lista: Array = st.get("aparados", [])
	if c in lista:
		return
	lista.append(c)
	st["aparados"] = lista
	# a Pancada que vem sai mais forte (+50%) e crítica (acertar_h lê crit_mult da ficha da ação)
	var fc: Dictionary = st["fc"]
	fc["crit_mult"] = 1.5
	# meia recarga de volta (uma vez por Pancada)
	if lista.size() == 1 and int(hab_prox[b][0]) >= 0:
		hab_prox[b][0] = int(hab_prox[b][0]) - recarga_q(b, 0) / 2
	var ch: bool = elite(c) or bool(FI.get(c.nome, {}).get("chefe", false))
	var fora_d: Vector3 = c.global_position - b.global_position; fora_d.y = 0.0
	fora_d = fora_d.normalized() if fora_d.length() > 0.01 else fw_de(b)
	_atordoar_forcado(c, APARAR_ATORDOA_ELITE if ch else APARAR_ATORDOA, b)
	if em_jogo.has(c):
		kb[c].append([sf, fora_d * 0.6 * clampf(float(FI[c.nome]["kb"]), 0.4, 1.0), 12])
	var pe_: Vector3 = b.osso_global("escudo").origin
	var pa := pe_ + fora_d * 0.18
	J.golpe(nivel_hab({}, "aparar"), pa, fora_d, c, b, "escudo")
	c.flash(3)
	b.impacto(0.6, 0.2)
	if b.mola:
		b.mola.empurrao(-fora_d * 0.8)
	fx.disparar("aparar", sf, {"p": pa, "dir": fora_d, "no": b, "alvo": c, "pre": 0, "dur": 46})
	_evento_teste("aparou")
	Som.tocar("guarda_bloqueio", pa, 1.2, {"pitch": 1.25})
	Som.tocar("escorador_impacto_final", pa, 0.9, {"alvo": "pedra", "pitch": 1.3, "volume_db": -3.0})
	hud.numero(c.global_position + Vector3(0, float(FI[c.nome]["alt"]) + 0.5, 0), "APARADO!", Color(0.62, 0.85, 1.0), 32, "perfeita")
	b.rosto("brava"); rosto_ate[b] = sf + 20
	if b == heroi():
		vibrar(0.5, 90)
		hud.usou(0)
		print("JOGADOR aparou %s q%d (pancada s0 %d)" % [c.nome, sf, int(st["s0"])])
		dica("nome_aparar", "APARADO!", "a Pancada sai crítica e devolve meia recarga", 1.8)

# quadros até o próximo golpe do inimigo chegar (telegrafia ou golpe em curso); 9999 = nenhum
func _q_ate_golpe(c) -> int:
	var d: Dictionary = ia.get(c, {})
	match String(d.get("st", "")):
		"tele":
			var g: Dictionary = GOLPES.get(c.nome, {}).get(String(d.get("atk", "")), {})
			var fc := ficha(c, String(g.get("clip", d.get("atk", ""))))
			return int(float(d.get("tele", 0.0)) - (s - float(d.get("t0", 0.0)))) + int(fc.get("contato", 8))
		"ataca":
			var cs: Array = d.get("contatos", [])
			var i := int(d.get("feitos", 0))
			if i < cs.size():
				return int(cs[i]) - sf
	return 9999

# ameaça de frente: inimigo que vai bater corpo a corpo no Cavaleiro em até 'janela' quadros
func _ameaca_frente(b, janela: int, alcance: float):
	var fb := fw_de(b)
	var melhor = null; var mq := janela + 1
	for c in vivos():
		var g: Dictionary = GOLPES.get(c.nome, {}).get(String(ia[c].get("atk", "")), {})
		if String(g.get("forma", "")) in ["piche", "teia", "nuvem", "puxa", "chuva"]:
			continue          # projéteis e áreas no chão não são aparáveis
		var dc: Vector3 = c.global_position - b.global_position; dc.y = 0.0
		if dc.length() > alcance + (0.6 if elite(c) else 0.0) or dc.length() < 0.05:
			continue
		var a = ia[c].get("alvo")
		if a != b and dc.length() > 1.8:
			continue
		var q := _q_ate_golpe(c)
		if q < 0 or q > janela:
			continue
		if fb.dot(dc.normalized()) < -0.2 and b != heroi():
			continue
		if q < mq:
			mq = q; melhor = c
	return melhor

func _aviso_aparar() -> void:
	# o botão K pisca (aço) quando um golpe corpo a corpo de frente vai chegar no Cavaleiro: é a hora de aparar
	var b = heroi()
	if b == null or b.nome != "cavaleiro" or caido.has(b) or hud == null or auto:
		return
	if not hab_pronta(b, 0):
		return
	var c = _ameaca_frente(b, AVISO_APARAR_Q, 3.0)
	if c == null:
		return
	var fb := fw_de(b)
	var dc: Vector3 = c.global_position - b.global_position; dc.y = 0.0
	if fb.dot(dc.normalized()) < 0.2:
		return
	hud.botao("h0")["aviso"] = 1.0
	_evento_teste("aviso")
	if roteiro_apara and _q_ate_golpe(c) <= 8:
		roteiro_apara = false
		pedir(b, "h0")
	dica("aviso_aparar", "O ESCUDO PISCOU: APARE!", "aperte a Pancada (K) agora: o golpe que chega é aparado", 2.4, true)

# ---- SALTO DO JUÍZO
func _pouso_juizo(p0: Vector3, dir: Vector3, dist: float) -> Vector3:
	# caminha pela linha com limitar() (nunca atravessa parede nem sai do chão) e recua até um ponto andável
	var cur := p0
	var t := 0.0
	while t < dist - 0.001:
		var passo_ := minf(0.2, dist - t)
		var nxt := p0 + dir * (t + passo_)
		var q := limitar(nxt, cur)
		q.y = 0.0
		if (q - cur).dot(dir) < passo_ * 0.4:
			break
		cur = q
		t += passo_
	var mp = get("mapa")
	if mp != null and mp.has_method("andavel"):
		var k := 0
		while not mp.andavel(cur, 0.3) and k < 12:
			cur = cur.lerp(p0, 0.25)
			k += 1
	return Vector3(cur.x, 0.0, cur.z)

func juizo_passo(b, st: Dictionary) -> void:
	var q0: int = st["q0"]; var q1: int = st["q1"]
	var u := clampf((s - float(q0)) / float(q1 - q0), 0.0, 1.0)
	var d: Vector3 = st["dir"]
	# trilha no chão (limitar a cada quadro); a altura é do modelo (cena_raiz), em parábola
	var alvo_p: Vector3 = (st["p0"] as Vector3).lerp(st["p1"], u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65)
	var p: Vector3 = limitar(alvo_p, trilha[b][0][1])
	trilha[b] = [[0, Vector3(p.x, 0, p.z), atan2(d.x, d.z)]]
	vel[b] = Vector3.ZERO
	var alt := 4.0 * float(st["alt"]) * u * (1.0 - u) if s >= float(q0) else 0.0
	salto_alt[b] = alt
	if b.cena_raiz:
		b.cena_raiz.position.y = alt

func _salto_alt_passo() -> void:
	# o modelo volta ao chão quando o salto acaba (ou é interrompido)
	for b in salto_alt.keys():
		var st: Dictionary = estado.get(b, {})
		if String(st.get("acao", "")) == "salto_juizo" and not livre(b) and not caido.has(b) and sf < int(st.get("q1", 0)) + 1:
			continue
		if is_instance_valid(b) and b.cena_raiz:
			b.cena_raiz.position.y = 0.0
		salto_alt.erase(b)

func _juizo_pouso(b, fc: Dictionary, ej: Dictionary) -> void:
	if b.cena_raiz:
		b.cena_raiz.position.y = 0.0
	salto_alt.erase(b)
	var fw := fw_de(b)
	var g := chao(b.global_position + fw * 0.45)
	ej["g"] = g
	ej["p1"] = chao(b.global_position)
	var R := JUIZO_R * area_k(b)
	var acertos: Array = []
	for c in vivos():
		var dd := Vector2(c.global_position.x - g.x, c.global_position.z - g.z).length()
		if dd > R + (0.2 if elite(c) else 0.0):
			continue
		var fcc := fc.duplicate()
		fcc["dano"] = 4.0 if dd < JUIZO_CENTRO else 3.0
		acertar_h(b, c, fcc, {}, "maca", 0, "esmagamento", "", ponto_no_corpo(c, g + Vector3(0, 2.0, 0)))
		acertos.append(c)
	# PUXA: quem está até 3 m escorrega 0,7 m para o centro (sem passar do centro nem entrar na parede)
	var puxados: Array = []
	for c in vivos():
		var dv: Vector3 = g - c.global_position; dv.y = 0.0
		var L := dv.length()
		if L > JUIZO_PUXA_R * area_k(b) or L < 0.5:
			continue
		var m := minf(JUIZO_PUXA, L - 0.45) * clampf(float(FI[c.nome]["kb"]), 0.45, 1.0)
		var p_ok: Vector3 = limitar(c.global_position + dv / L * m, c.global_position)
		var desl: Vector3 = p_ok - c.global_position; desl.y = 0.0
		if desl.length() > 0.02:
			kb[c].append([sf + 1, desl, 16])
			puxados.append(c)
	ej["alvos"] = puxados
	_evento_teste("juizo")
	if acertos.is_empty():
		J.golpe(fc, g, Vector3.DOWN, null, b, "maca")
	J.choque_cenario(g, 1.0, R * 1.6)
	Som.tocar("coveira_impacto_final", g, 1.3, {"alvo": "pedra"})
	Som.tocar("aterrissagem_pesada", g, 1.0, {"pitch": 0.8})
	vibrar(0.6, 140)
	poeira_em(g, 8, 1.0)
	pintar_celula("sal", g, 1.6 * area_k(b), 6.0, b)
	skill_acertou(b, "esmagamento", acertos)
	if b == heroi():
		print("JOGADOR salto do juizo: %d acertos, %d puxados, pouso %s" % [acertos.size(), puxados.size(), g.snapped(Vector3.ONE * 0.01)])

# ---- SANTUÁRIO
func santuarios_passo() -> void:
	var resto: Array = []
	for sa in santuarios:
		if sf >= int(sa["ate"]):
			continue
		resto.append(sa)
		var p: Vector3 = sa["p"]
		var R: float = sa["R"]
		var tique := sf >= int(sa["prox"])
		if tique:
			sa["prox"] = sf + SANT_TIQUE
		var dentro: Array = []
		for h_ in em_campo():
			if Vector2(h_.global_position.x - p.x, h_.global_position.z - p.z).length() > R:
				continue
			dentro.append(h_)
			if caido.has(h_):
				continue
			var st = status_de(h_)
			if st != null and st.restante(&"santuario") < 0.1:
				st.aplicar(&"santuario", sa["dono"], 0.3)
			if tique and float(vida_h[h_]) < float(HP_MAX[h_.nome]) * (1.0 + stat(h_, "vida_max_pct") / 100.0):
				curar(h_, SANT_REGEN, sa["dono"])
		for c in vivos():
			if Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() > R:
				continue
			var st2 = status_de(c)
			if st2 != null and st2.restante(&"santuario") < 0.1:
				st2.aplicar(&"santuario", sa["dono"], 0.3)
		var ev: Dictionary = sa["ev"]
		ev["dentro"] = dentro
		if tique and sa["dono"] == heroi() and log_ancora:
			print("SANTUARIO tique q%d: %d heróis dentro" % [sf, dentro.size()])
	santuarios = resto

# ---- IA dos aliados com as habilidades novas (chamada antes da espera entre ações: aparar é questão de quadro)
var ia_aparar_visto := {}       # inimigo -> início da telegrafia que o Cavaleiro de IA já decidiu aparar (ou não)
func _ia_v4(b) -> bool:
	if b == heroi() and not auto:
		return false
	if b.nome == "cavaleiro" and hab_pronta(b, 0) and pode_hab(b):
		var c = _ameaca_frente(b, 10, 2.6)
		if c != null and _q_ate_golpe(c) >= 2:
			var t0 := int(ia[c].get("t0", -1))
			if int(ia_aparar_visto.get(c, -99)) != t0:
				ia_aparar_visto[c] = t0
				if randf() < 0.7:          # a IA erra às vezes (o jogador apara melhor)
					var dc: Vector3 = c.global_position - b.global_position; dc.y = 0.0
					intencao[b] = dc.normalized() * 0.2
					return usar_hab(b, 0)
	if b.nome == "clerigo" and hab_pronta(b, 1) and livre(b):
		# um aliado bem ferido longe: vai até ele para plantar o Santuário no meio da briga
		var pior = null; var pf := 0.5
		for x in em_campo():
			if x == b or caido.has(x):
				continue
			var fr := float(vida_h[x]) / float(HP_MAX[x.nome])
			var dx := dist2(x, b)
			if fr < pf and dx > SANT_R * 0.7 and dx < 8.0:
				pf = fr; pior = x
		if pior != null:
			var dv: Vector3 = pior.global_position - b.global_position; dv.y = 0.0
			andar(b, dv.normalized(), 3.0, "corre")
			return true
	return false

func _bloqueio_atras(p: Vector3, d: Vector3, L: float) -> bool:
	# há parede / coluna / beira a menos de L m na direção d? (o mesmo teste do empurrão do arpão)
	var cur := Vector3(p.x, 0.0, p.z)
	var andou := 0.0
	while andou < L - 0.001:
		var passo_ := minf(0.2, L - andou)
		var nxt := cur + d * passo_
		var q := limitar(nxt, cur); q.y = 0.0
		if (q - cur).dot(d) < passo_ * 0.5:
			return true
		cur = nxt
		andou += passo_
	return false

# ---- FLECHA-ARPÃO
func _arpao_solta(b, fc: Dictionary, ev: Dictionary, alvo) -> void:
	var p0: Vector3 = b.global_position; p0.y = 0.0
	var d := fw_de(b)
	if alvo != null and em_jogo.has(alvo) and not morto.has(alvo):
		d = alvo.global_position - p0; d.y = 0.0
		d = d.normalized() if d.length() > 0.1 else fw_de(b)
	var de: Vector3 = b.osso_global("arco").origin
	# até onde vai: a primeira parede / coluna / beira na linha (limitar), ou o alcance
	var fim := ARPAO_ALCANCE
	var parede := false
	var beira := false
	var cur := p0
	var t := 0.0
	while t < ARPAO_ALCANCE:
		var nxt := p0 + d * (t + 0.25)
		var q := limitar(nxt, cur); q.y = 0.0
		if (q - cur).dot(d) < 0.1:
			fim = t + 0.3; parede = true
			# beira do abismo (o chão some além do bloqueio): o arpão crava no chão da beira, não no ar
			var alem := p0 + d * (t + 0.7)
			beira = h(alem.x, alem.z) < h(cur.x, cur.z) - 0.8
			break
		cur = nxt
		t += 0.25
	var lista: Array = []
	for c in vivos():
		var dv: Vector3 = c.global_position - p0; dv.y = 0
		var proj := dv.dot(d)
		var lat := absf(dv.dot(Vector3(d.z, 0, -d.x)))
		if proj > 0.2 and proj < fim + 0.4 and lat < 0.55 + (0.25 if elite(c) else 0.0):
			lista.append([proj, c])
	lista.sort_custom(func(x, y): return x[0] < y[0])
	var n_max := 3 + int(stat(b, "perfura_extra"))
	var atingidos: Array = []
	for i in mini(n_max, lista.size()):
		atingidos.append(lista[i][1])
	var off := (de - p0).dot(d)
	ev["de"] = de
	ev["dir"] = d
	ev["L"] = maxf(fim - off, 1.0)
	ev["parede"] = parede and not beira
	ev["beira"] = beira
	ev["voo"] = maxi(4, int(ceil(float(ev["L"]) / ARPAO_VEL)))
	ev["solto"] = true
	_evento_teste("arpao")
	ev_acao[b].erase(ev)        # soltou: o arpão não some mais se a Arqueira esquivar
	if b == heroi():
		print("JOGADOR arpão: %.1f m, parede=%s, beira=%s, %d na linha, de %s dir %s" % [float(ev["L"]), str(parede), str(beira), atingidos.size(), de.snapped(Vector3.ONE * 0.01), d.snapped(Vector3.ONE * 0.01)])
	J.tremer(0.3, -d); J.soco(0.045)
	Som.tocar("gancho_lancar", b.global_position, 1.3, {"pitch": 0.8})
	Som.tocar("gancheiro_swing", b.global_position, 1.0, {"pitch": 0.9, "volume_db": -4.0})
	if b.mola:
		b.mola.empurrao(-d * 1.2)
	for c in atingidos:
		var proj: float = (c.global_position - p0).dot(d)
		var fq := sf + maxi(1, int(round((proj - off) / ARPAO_VEL)))
		contato(fq, func(): _arpao_acerta(b, c, fc, d, ev, atingidos))
	contato(sf + int(ev["voo"]), func():
		Som.tocar("gancheiro_impacto_final" if parede and not beira else "aterrissagem_pesada", de + d * float(ev["L"]), 1.0, {"alvo": "pedra"})
		if parede and not beira:
			J.tremer(0.12, d)
		skill_acertou(b, "tiro_carregado", atingidos.filter(func(x): return is_instance_valid(x) and em_jogo.has(x))))

func _arpao_acerta(b, c, fc: Dictionary, d: Vector3, ev: Dictionary, atingidos: Array) -> void:
	if not em_jogo.has(c) or morto.has(c):
		return
	var pc := ponto_no_corpo(c, c.global_position - d)
	(ev["furos"] as Array).append([sf - int(ev["f0"]), pc, c])
	acertar_h(b, c, fc, {}, "flecha", 0, "tiro_carregado", "", pc)
	Som.tocar("acerto_carne_pesado", pc, 1.0)
	if not em_jogo.has(c) or morto.has(c):
		return
	# o empurrão na linha do tiro, medido passo a passo contra a parede (limitar) e contra os outros inimigos
	var L := ARPAO_EMPURRA * clampf(float(FI[c.nome]["kb"]), 0.5, 1.0)
	var cur: Vector3 = c.global_position; cur.y = 0.0
	var andou := 0.0
	var bateu := ""
	var outro = null
	while andou < L - 0.001:
		var passo_ := minf(0.15, L - andou)
		var nxt := cur + d * passo_
		var q := limitar(nxt, cur); q.y = 0.0
		if (q - cur).dot(d) < passo_ * 0.5:
			bateu = "parede"
			break
		for o in vivos():
			if o == c or o in atingidos:
				continue
			var r := 0.72 + (0.3 if elite(o) or elite(c) else 0.0)
			var dof: Vector3 = o.global_position - nxt; dof.y = 0.0
			if dof.length() < r and (o.global_position - cur).dot(d) > 0.0:
				outro = o
				break
		if outro != null:
			bateu = "inimigo"
			break
		cur = nxt
		andou += passo_
	if b == heroi():
		print("JOGADOR arpão acertou %s: empurrão %.2f m, bateu=%s" % [c.nome, andou, bateu])
	var q_kb := 8 + int(andou * 5.0)
	if andou > 0.02:
		kb[c].append([sf, d * andou, q_kb])
	var quando := sf + maxi(2, int(q_kb * 0.55))
	if bateu == "parede":
		var muro := cur + d * 0.32
		contato(quando, func(): _pregar(b, c, d, muro, ev))
	elif bateu == "inimigo":
		contato(quando, func(): _arpao_bate(b, c, outro, d, ev))

func _pregar(b, c, d: Vector3, muro: Vector3, ev: Dictionary) -> void:
	if not em_jogo.has(c) or morto.has(c):
		return
	var ch: bool = elite(c) or bool(FI.get(c.nome, {}).get("chefe", false))
	var q := ARPAO_PREGA_ELITE if ch else ARPAO_PREGA
	var ia_k := 0.5 if (b != heroi() and not auto) else 1.0
	_atordoar_forcado(c, q, b)
	var alt := float(FI[c.nome]["alt"])
	(ev["pregados"] as Array).append([sf - int(ev["f0"]), c, chao(muro), q if ia_k >= 1.0 else int(q * 0.6), alt])
	ev["dur"] = maxi(int(ev["dur"]), sf - int(ev["f0"]) + q + 20)
	cor_num = Color(0.75, 0.9, 1.0)
	estilo_num = "pesado"
	ferir(c, 1.0 * ia_k, b)
	cor_num = Color(0, 0, 0, 0); estilo_num = ""
	hud.numero(c.global_position + Vector3(0, alt + 0.55, 0), "PREGADO!", Color(0.7, 0.92, 1.0), 32, "reacao")
	_evento_teste("pregou")
	J.golpe(nivel_hab({}, "pregado"), chao(muro) + Vector3(0, 0.6, 0), d, c, b, "flecha")
	J.choque_cenario(chao(muro), 0.7, 2.2)
	Som.tocar("gancheiro_impacto_final", muro, 1.2, {"alvo": "pedra"})
	Som.tocar("osso_quebra", muro, 0.8, {"volume_db": -6.0})
	poeira_em(chao(muro), 6, 0.6)
	if b == heroi():
		vibrar(0.5, 110)
		print("JOGADOR pregou %s na parede q%d" % [c.nome, sf])
		dica("nome_pregado", "PREGADO!", "atordoado 1,5 s contra a parede: hora da EXECUÇÃO", 1.8)

func _arpao_bate(b, c, o, d: Vector3, ev: Dictionary) -> void:
	var ia_k := 0.5 if (b != heroi() and not auto) else 1.0
	var meio: Vector3 = (c.global_position + o.global_position) * 0.5
	(ev["batidas"] as Array).append([sf - int(ev["f0"]), meio + Vector3(0, 0.55, 0)])
	for x in [c, o]:
		if not em_jogo.has(x) or morto.has(x):
			continue
		ferir(x, 1.0 * ia_k, b)
		_atordoar_forcado(x, ARPAO_BATE, b, "dano_forte")
	if em_jogo.has(o) and not morto.has(o):
		kb[o].append([sf, d * 0.45 * clampf(float(FI[o.nome]["kb"]), 0.4, 1.0), 10])
	hud.numero(meio + Vector3(0, 1.6, 0), "BATEU!", Color(1.0, 0.85, 0.5), 28, "reacao")
	_evento_teste("bateu")
	J.golpe({"tremor": 0.3, "hitstop": 5, "zoom": 0.02, "peso": "medio"}, meio + Vector3(0, 0.55, 0), d, o, b, "flecha")
	Som.tocar("escorador_impacto_final", meio, 0.9, {"alvo": "carne"})

func hab_martelo(b) -> bool:
	# Martelo Sagrado: o Clérigo ergue o símbolo e um martelo de luz CAI DO CÉU no alvo 1 s depois: 5 de dano em
	# 1,8 m, atordoa 70 q, joga para fora e consagra. O Clérigo só trava a invocação: anda enquanto o martelo cai.
	var dirm := dir_mira(b)
	var alvo = mira(b, dirm, 7.5, 0.3)
	var p: Vector3 = alvo.global_position if alvo != null else b.global_position + dirm * 3.5
	p = chao(limitar(p))
	var fc := nivel_hab(AH.ficha("clerigo", "invocar"), "martelo")
	var s0 := iniciar_h(b, "invocar", fc, -1, "especial", yaw_para(b.global_position, p))
	estado[b]["ponto"] = p
	var fi: int = s0 + int(fc["contato"])
	var queda: int = fi + 44
	var R := 1.8 * area_k(b)
	var ev: Dictionary = reg_ev(b, fx.disparar("martelo", queda, {"p": p, "R": R, "pre": 60, "dur": 140}))
	Som.tocar("martelo_carga", p, 1.0)
	contato_h(b, fi, func():
		ev_acao[b].erase(ev)
		b.rosto("grito"); rosto_ate[b] = sf + 20
		J.soco(0.02))
	contato(queda, func():
		if not fx.eventos.has(ev):
			return
		Som.tocar("martelo_impacto", p, 1.2)
		J.golpe(fc, p + Vector3(0, 0.3, 0), Vector3.DOWN, null, b, "martelo")
		vibrar(0.8, 180)
		var acertos: Array = []
		for c in vivos():
			var dv: Vector3 = c.global_position - p; dv.y = 0
			if dv.length() < R:
				var fcc := fc.duplicate(); fcc["dano"] = 5.0; fcc["kb_m"] = 0.0
				acertar_h(b, c, fcc, {}, "maca", 0, "martelo", "sal", ponto_no_corpo(c, p + Vector3(0, 3, 0)))
				if em_jogo.has(c) and not morto.has(c):
					kb[c].append([sf, dv.normalized() * 1.2 * float(FI[c.nome]["kb"]), 18])
				acertos.append(c)
		pintar_celula("sal", p, R, 6.0, b)
		skill_acertou(b, "martelo", acertos))
	return true

# ================================================================== REAÇÕES (executor da Quimica)
func _num_reacao(p: Vector3, txt: String, cor: Color, tam := 28) -> void:
	hud.numero(p + Vector3(0, 1.5, 0), txt, cor, tam, "reacao")

func reacao_casca_gelo(ctx: Dictionary) -> void:
	var a = ctx["alvo"]
	var fonte = ctx["fonte"]
	var st = status_de(a)
	if st == null:
		return
	var dur := 3.0
	st.aplicar(&"casca_gelo", fonte, dur, float(ctx.get("forca", 1.0)))
	if not casca_ev.has(a) or sf - int(casca_ev[a]["f0"]) > 4:
		casca_ev[a] = fx.disparar("gelo", sf, {"de": a.global_position + Vector3(0, 0.6, 0), "alvo": a, "alt": 0.55, "sem_arco": true, "selo_R": 0.85,
			"dur_casca": int(dur * 60.0), "dur": int(dur * 60.0) + 40, "choques": []})
	casca_ev[a]["dur_casca"] = int(st.restante(&"casca_gelo") * 60.0) + (sf - int(casca_ev[a]["f0"]))
	_num_reacao(a.global_position, "Casca de Gelo", Color(0.65, 0.92, 1.0))
	Som.tocar("gelo_casca", a.global_position, 1.0)
	reacao_ocorreu.emit("casca_gelo", ctx)

func reacao_congelar(ctx: Dictionary) -> void:
	var a = ctx.get("alvo")
	var fonte = ctx.get("fonte")
	if a == null or not is_instance_valid(a) or not em_jogo.has(a) or morto.has(a):
		return
	var st = status_de(a)
	var dur := 2.0 + stat(fonte, "congelar_dur_s")
	st.aplicar(&"congelado", fonte, dur, 1.0)
	var durq := int(st.restante(&"congelado") * 60.0)
	congelar_ia(a, durq)
	congela_ev[a] = fx.disparar("congela", sf, {"alvo": a, "dura": durq, "alt": float(FI[a.nome]["alt"]), "dur": durq + 24,
		"y_min": (POCA_Y + 0.02) if na_agua(a.global_position) else -99.0})
	_num_reacao(a.global_position, "CONGELADO", Color(0.6, 0.92, 1.0), 30)
	Som.tocar("gelo_congela", a.global_position, 1.0)
	J.golpe(nivel_hab({}, "corrente"), a.global_position + Vector3(0, 0.5, 0), Vector3.DOWN, a, fonte, "congela")
	# na água: a poça congela em volta (chão de gelo: inimigos presos e escorregando)
	if na_agua(a.global_position) or not Quimica.celula_em(a.global_position, "agua").is_empty():
		pintar_celula("gelo", chao(a.global_position), 2.0, 6.0, fonte)
		Som.tocar("gelo_chao", a.global_position, 1.0)
	reacao_ocorreu.emit("congelar", ctx)

func congelar_ia(c, durq: int) -> void:
	if not ia.has(c):
		return
	var d: Dictionary = ia[c]
	d["st"] = "congelado"; d["t0"] = sf; d["dur"] = durq
	assentar(c)
	agenda[c] = []
	tocar(c, sf, "dano_forte" if c.tem("dano_forte") else "dano", 0.0, false)
	estado[c]["acao"] = "congelado"

func reacao_estilhaco(ctx: Dictionary) -> void:
	# Gelo + Estalo no congelado (ou golpe pesado): quebra com 4,5 de dano (45 no design) e lascas em 2 m
	var fonte = ctx.get("fonte")
	var p: Vector3 = ctx.get("posicao", Vector3.ZERO)
	var a = ctx.get("alvo")
	var R := float(ctx.get("R", 2.0))
	if a != null and is_instance_valid(a):
		p = a.global_position
		var ev = congela_ev.get(a)
		if ev != null:
			ev["estilhaco_k"] = sf - int(ev["f0"])
		if ia.has(a) and ia[a]["st"] == "congelado":
			voltar(a)
	fx.disparar("estilhaco", sf, {"p": p + Vector3(0, 0.5, 0), "R": R})
	Som.tocar("gelo_estilhaco", p, 1.0)
	J.golpe(nivel_hab({}, "estilhaco"), p + Vector3(0, 0.5, 0), Vector3.DOWN, a, fonte, "estilhaco")
	_num_reacao(p, "ESTILHAÇO!", Color(0.8, 0.97, 1.0), 34)
	vibrar(0.7, 150)
	if fonte != null and is_instance_valid(fonte) and fonte in herois:
		if a != null and em_jogo.has(a) and not morto.has(a):
			estilo_num = "critico"; cor_num = Color(0.75, 0.95, 1.0)
			ferir(a, 4.5 * (1.0 if fonte == heroi() or auto else 0.5), fonte)
			estilo_num = ""; cor_num = Color(0, 0, 0, 0)
			if em_jogo.has(a) and not morto.has(a):
				atordoar(a, 50, fonte)
		for c in vivos():
			if c == a:
				continue
			var dv: Vector3 = c.global_position - p; dv.y = 0
			if dv.length() < R:
				cor_num = Color(0.75, 0.95, 1.0)
				ferir(c, 1.5, fonte)
				cor_num = Color(0, 0, 0, 0)
				if em_jogo.has(c) and not morto.has(c):
					kb[c].append([sf, dv.normalized() * 0.6 * float(FI[c.nome]["kb"]), 12])
					var stc = status_de(c)
					if stc != null:
						stc.aplicar(&"gelado", fonte, 2.0)
	reacao_ocorreu.emit("estilhaco", ctx)

func reacao_corrente(ctx: Dictionary) -> void:
	# Estalo em molhado: atordoa e salta para os molhados vizinhos (2,5 m); sem água (Meia-Chave): em volta do ponto
	var fonte = ctx.get("fonte")
	var a = ctx.get("alvo")
	var p: Vector3 = ctx.get("posicao", Vector3.ZERO)
	if a != null and is_instance_valid(a):
		p = a.global_position
	var alvos: Array = []
	if a != null and is_instance_valid(a) and em_jogo.has(a):
		alvos.append(a)
	for c in vivos():
		if c in alvos:
			continue
		var stc = status_de(c)
		var molh: bool = (stc != null and stc.tem(&"molhado")) or na_agua_no(c) or ctx.get("sem_agua", false)
		var R := 2.5 + 1.5 * (1.0 if stat(fonte, "corrente_salto_molhado") > 0.0 else 0.0)
		if molh and dist2(c, a) < R if a != null else (molh and Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() < 2.5):
			alvos.append(c)
	var ev: Dictionary = fx.disparar("cadeia", sf, {"ponta": p + Vector3(0, 0.6, 0), "saltos": alvos, "passo": 3, "pre": 0, "estilo": "corrente",
		"y_agua": (POCA_Y + 0.02) if na_agua(p) else -99.0, "dur": 3 * alvos.size() + 30})
	ctx["alvos"] = alvos
	Som.tocar("corrente_reacao", p, 0.9)
	for i in alvos.size():
		var c = alvos[i]
		if not em_jogo.has(c) or morto.has(c):
			continue
		tremelica[c] = [sf, sf + 30]
		cor_num = Color(0.55, 0.92, 1.0)
		ferir(c, 1.5 * (1.0 if fonte == heroi() or auto else 0.5), fonte)
		cor_num = Color(0, 0, 0, 0)
		if em_jogo.has(c) and not morto.has(c):
			atordoar(c, 50, fonte)
			var stc = status_de(c)
			if stc != null:
				stc.aplicar(&"atordoado", fonte, 0.8)
	if not alvos.is_empty():
		_num_reacao(p, "CORRENTE", Color(0.55, 0.92, 1.0))
	reacao_ocorreu.emit("corrente", ctx)

func reacao_vapor(ctx: Dictionary) -> void:
	var p: Vector3 = ctx.get("posicao", Vector3.ZERO)
	var a = ctx.get("alvo")
	if a != null and is_instance_valid(a):
		p = a.global_position
	var R := 2.0 * float(ctx.get("forca", 1.0))
	fx.disparar("vapor", sf, {"p": chao(p), "R": R, "dur": 300})
	vapores.append({"p": p, "R": R, "ate": Quimica.tempo + 5.0, "fonte": ctx.get("fonte")})
	Som.tocar("vapor", p, 1.0)
	_num_reacao(p, "VAPOR", Color(0.92, 0.95, 1.0))
	reacao_ocorreu.emit("vapor", ctx)

func reacao_geada_fungica(ctx: Dictionary) -> void:
	var p: Vector3 = (ctx["alvo"] as Node3D).global_position if ctx.get("alvo") != null else ctx.get("posicao", Vector3.ZERO)
	for c in vivos():
		if Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() < 3.0:
			var st = status_de(c)
			if st:
				st.aplicar(&"gelado", ctx.get("fonte"), 4.0)
	fx.disparar("gelo_chao", sf, {"p": chao(p), "R": 3.0, "dura": 240, "dur": 280})
	_num_reacao(p, "GEADA FÚNGICA", Color(0.7, 1.0, 0.85))
	reacao_ocorreu.emit("geada_fungica", ctx)

func reacao_salmoura(ctx: Dictionary) -> void:
	var p: Vector3 = (ctx["alvo"] as Node3D).global_position if ctx.get("alvo") != null else ctx.get("posicao", Vector3.ZERO)
	pintar_celula("gelo", chao(p), 1.5, 8.0, ctx.get("fonte"))
	for c in vivos():
		if Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() < 1.5:
			var st = status_de(c)
			if st:
				st.aplicar(&"preso", ctx.get("fonte"), 1.5)
	_num_reacao(p, "SALMOURA", Color(0.95, 0.97, 1.0))
	reacao_ocorreu.emit("salmoura", ctx)

func reacao_gelo_negro(ctx: Dictionary) -> void:
	# reação ruim: todos em 3 m escorregam 2 m para o centro (o Coração de Goela poupa o grupo)
	var p: Vector3 = (ctx["alvo"] as Node3D).global_position if ctx.get("alvo") != null else ctx.get("posicao", Vector3.ZERO)
	var bom: bool = _grupo_stat("fundo_bom") > 0.0
	var lista: Array = vivos() + ([] if bom else de_pe())
	for x in lista:
		var dv: Vector3 = p - x.global_position; dv.y = 0
		if dv.length() < 3.0 and dv.length() > 0.2:
			kb[x].append([sf, dv.normalized() * minf(2.0, dv.length()), 20])
	fx.disparar("gelo_chao", sf, {"p": chao(p), "R": 3.0, "dura": 120, "dur": 160})
	_num_reacao(p, "GELO NEGRO", Color(0.6, 0.45, 0.8))
	reacao_ocorreu.emit("gelo_negro", ctx)

func reacao_apaga(ctx: Dictionary) -> void:
	var p: Vector3 = (ctx["alvo"] as Node3D).global_position if ctx.get("alvo") != null else ctx.get("posicao", Vector3.ZERO)
	fx.disparar("vapor", sf, {"p": chao(p), "R": 0.8, "dur": 90})

func reacao_clarao(ctx: Dictionary) -> void:
	# Clarão (Velas Gêmeas): interrompe a telegrafia e atordoa em 3 m
	var p: Vector3 = (ctx["alvo"] as Node3D).global_position if ctx.get("alvo") != null else ctx.get("posicao", Vector3.ZERO)
	fx.disparar("bencao", sf, {"p": p + Vector3(0, 1.0, 0), "base": chao(p), "aliados": [], "R": 1.6, "dur": 100})
	for c in vivos():
		if Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() < 3.0:
			atordoar(c, 70, ctx.get("fonte"))
	_num_reacao(p, "CLARÃO", Color(1.0, 0.9, 0.6))
	reacao_ocorreu.emit("clarao", ctx)

# ------------------------------------------------------------------ chão pintado (células)
func pintar_celula(materia: String, p: Vector3, R: float, dur: float, fonte = null) -> Dictionary:
	if materia == "agua":
		dur += stat(fonte, "poca_dur_s") if fonte != null else 0.0
	return Quimica.pintar_celula(materia, p, R, dur, fonte)

func celula_pintada(c: Dictionary) -> void:
	var m: String = c["materia"]
	var durq := int((float(c["ate"]) - Quimica.tempo) * 60.0)
	match m:
		"gelo":
			fx.disparar("gelo_chao", sf, {"p": c["p"], "R": float(c["R"]), "dura": durq, "dur": durq + 40, "y_min": POCA_Y + 0.02})
			for x in vivos():
				if Vector2(x.global_position.x - c["p"].x, x.global_position.z - c["p"].z).length() < float(c["R"]):
					var st = status_de(x)
					if st:
						st.aplicar(&"preso", c.get("fonte"), 1.5)
		"agua":
			respingo(c["p"], 8, 0.5)
		_:
			poeira_em(c["p"], 4, 0.4)
	celulas_fx[c] = true

func celulas_desenho() -> void:
	# marcas persistentes das células que não têm efeito próprio (água, sal, esporo, brasa, fundo)
	var i := 0
	for c in Quimica.celulas:
		var m: String = c["materia"]
		if m == "gelo":
			continue
		var resta := float(c["ate"]) - Quimica.tempo
		var cor: Color = COR_MATERIA.get(m, Color.WHITE)
		var key := 450000 + i
		var idade := clampf((Quimica.tempo - float(c.get("t0", Quimica.tempo))) / 0.3, 0.0, 1.0)
		var some := clampf(1.0 - resta / 1.0, 0.0, 1.0)
		var des := 4 if m == "agua" else (7 if m == "sal" else 2)
		fx.marca_externa(key, "c%d" % des, c["p"], float(c["R"]), des, {"prog": idade if m != "agua" else 1.0 - some, "idade": 0.3, "some": some, "tempo": sf / 60.0,
			"cor": (Color(0.35, 0.5, 0.75) if m == "agua" else cor * 0.6), "cor2": cor, "calor": 0.3})
		fx._nos["%d:c%d" % [key, des]].global_position = c["p"]
		i += 1

# ================================================================== STATUS, METADES, ARMADURA, CURA
func status_passo(dt: float) -> void:
	if not fotos_agenda.is_empty():
		_fotos_teste()          # testes v4 (fev=): também durante o hit-stop
	if dt <= 0.0:
		return
	for x in herois + inimigos:
		if not x.visible:
			continue
		var st = status_de(x)
		if st == null:
			continue
		var tinha_casca: bool = st.tem(&"casca_gelo")
		for dd in st.passo(dt):
			if x in inimigos and em_jogo.has(x) and not morto.has(x):
				ferir(x, float(dd[1]), dd[2])
		# Veio Degelo: a casca cura enquanto derrete
		if x in herois and tinha_casca and Quimica.veio == "degelo":
			curar(x, 0.4 * dt)
		if x in herois and tinha_casca and not st.tem(&"casca_gelo"):
			var ev = casca_ev.get(x)
			if ev != null:
				ev["dur_casca"] = sf - int(ev["f0"])
		if x in inimigos and ia.has(x) and ia[x]["st"] == "congelado" and not st.tem(&"congelado"):
			var ev2 = congela_ev.get(x)
			if ev2 != null:
				ev2["dura"] = sf - int(ev2["f0"])
			voltar(x)
		# poça congelada: quem está no gelo fica preso no primeiro instante e escorrega depois
		if x in inimigos and em_jogo.has(x) and not Quimica.celula_em(x.global_position, "gelo").is_empty() and not st.tem(&"preso") and sf % 30 == 0 and randf() < 0.25:
			st.aplicar(&"preso", null, 0.6)
	# vapor: quem está dentro escalda (inimigos) e fica cego (para de atacar)
	for v in vapores:
		for c in vivos():
			if Vector2(c.global_position.x - v["p"].x, c.global_position.z - v["p"].z).length() < float(v["R"]):
				if sf % 30 == 0:
					cor_num = Color(0.92, 0.95, 1.0)
					ferir(c, 0.3, v.get("fonte"))
					cor_num = Color(0, 0, 0, 0)
				if ia.has(c) and ia[c]["st"] == "tele":
					voltar(c)
	# v4 habilidades redesenhadas: Santuário (dentro/fora), aviso de aparar no botão K, altura do Salto do Juízo
	santuarios_passo()
	_aviso_aparar()
	_salto_alt_passo()

func metades_passo() -> void:
	# o host checa as Metades a cada 0,25 s: par em outro herói a até distancia_max (solo: liga com 50%)
	for b in herois:
		var c = cinto_de(b)
		if c == null:
			continue
		for id in c.lista():
			var d: Dictionary = BancoPenduricalhos.get_def(id)
			var md = d.get("metade_de")
			if md == null:
				continue
			var k := 0.0
			if not aliados or fora(b):
				k = 0.5
			else:
				for o in em_campo():
					if o == b:
						continue
					var co = cinto_de(o)
					if co != null and co.tem(md["par"]) and dist2(o, b) <= float(md.get("distancia_max", 8.0)):
						k = 1.0
			if float(c.metade_ligada.get(id, 0.0)) != k:
				c.metade_ligada[id] = k
				if k >= 1.0 and b == heroi():
					hud.aviso("Metades ligadas!", "%s + o colega" % d["nome"], 1.6)

func parceiro_acertou(heroi_no, ctx: Dictionary, janela: float) -> bool:
	for o in herois:
		if o == heroi_no:
			continue
		var t = ultimo_acerto.get([o, ctx.get("alvo")])
		if t != null and BarramentoCombate.tempo - float(t) <= janela:
			return true
	return false

func dano_heroi(b, n: float, dir: Vector3, fonte := "") -> void:
	if caido.has(b) or fora(b):
		return
	if fonte != "corrente" and sf < int(invul.get(b, -1)):
		# esquiva perfeita: o golpe chegou logo no começo da esquiva
		if esquiva.has(b) and sf - int(gatilho_esq.get(b, -99)) <= PERFEITA_Q:
			esquiva_perfeita(b, fonte)
		else:
			hud.numero(b.global_position + Vector3(0, 1.3, 0), "esquivou", Color(0.7, 0.9, 1.0), 20)
		return
	var st = status_de(b)
	var mat := &"estalo" if fonte == "corrente" else &"fisico"
	var arm: bool = sf < int(armadura_ate.get(b, -1))
	if arm:
		n *= 0.5
	if st != null and st.tem(&"santuario"):
		n *= 1.0 - float(StatusN.DEF["santuario"]["reduz"])      # v4: dentro do Santuário, -30%
	if st != null:
		var conduz: bool = _grupo_stat("casca_conduz") > 0.0
		var antes := n
		n = st.absorver(mat, n, conduz)
		if n < antes:
			var ev = casca_ev.get(b)
			if ev != null:
				ev["rachar"] = clampf(float(ev.get("rachar", 0.0)) + (antes - n) / 4.0, 0.0, 1.0)
				if mat == &"estalo":
					(ev["choques"] as Array).append(sf - int(ev["f0"]))
			hud.numero(b.global_position + Vector3(0, 1.3, 0), "absorveu", Color(0.65, 0.92, 1.0), 20)
			if n <= 0.0:
				return
	vida_h[b] = maxf(float(vida_h[b]) - n, 0.0)
	b.flash(2); b.impacto(0.9, 0.25); b.reagir(dir, 1.0)
	b.rosto("dor"); rosto_ate[b] = sf + 24
	invul[b] = sf + 40
	hud.numero(b.global_position + Vector3(0, 1.3, 0), "-" + fmt(n), Color(1.0, 0.4, 0.35), 30, "dano_heroi")
	Som.tocar("jogador_dano", b.global_position, 0.8 + 0.2 * n, {"volume_db": 0.0 if b == heroi() else -5.0})
	if b == heroi():
		hud.dano_flash = 0.9
		J.tremer(0.32, dir)
		J.congela = maxf(J.congela, 3.0)
		vibrar(0.6, 120)
	for o in em_campo():
		if o != b and not caido.has(o):
			BarramentoCombate.emitir("on_aliado_ferido", {"fonte": o, "alvo": b, "dano": n, "distancia": dist2(o, b), "posicao": b.global_position})
	if float(vida_h[b]) <= 0.0:
		cancelar_acao(b)
		esquiva.erase(b)
		cair(b, dir)
		return
	if arm:
		return      # armadura (Grito de Guerra): sem recuo
	var stt: Dictionary = estado[b]
	if livre(b) or tipo_acao(b) == "basico" and sf < int(stt["s0"]) + int(stt.get("contato_q", 0)) - 3:
		cancelar_acao(b)
		agenda[b] = []
		tocar(b, sf, "dano", 1.0)
		tocar(b, sf + 26, "idle", 1.0, true)
		estado[b] = {"acao": "dano", "s0": sf, "fc": {"cancelamento": 20}, "combo": -1, "fim": sf + 22, "tipo": "dano"}
		kb[b].append([sf, Vector3(dir.x, 0, dir.z).normalized() * 0.35, 10])
		vel[b] = Vector3.ZERO

func curar(b, n: float, fonte = null) -> void:
	var mx := float(HP_MAX[b.nome]) * (1.0 + stat(b, "vida_max_pct") / 100.0)
	var antes: float = vida_h[b]
	var novo := float(vida_h[b]) + n
	vida_h[b] = minf(mx, novo)
	var excesso := novo - mx
	var esc := stat(fonte, "cura_excesso_escudo") if fonte != null else 0.0
	if excesso > 0.0 and esc > 0.0:
		var st = status_de(b)
		if st:
			st.aplicar(&"escudo", fonte, 5.0, minf(excesso, esc) / 2.0)
			hud.numero(b.global_position + Vector3(0, 1.6, 0), "escudo", Color(1.0, 0.95, 0.7), 20)
	if float(vida_h[b]) - antes >= 0.5:
		hud.numero(b.global_position + Vector3(0, 1.4, 0), "+" + fmt(float(vida_h[b]) - antes), Color(0.6, 1.0, 0.6), 26, "cura")

func levantar(b, frac := 0.5, efeito := true) -> void:
	var estava: bool = caido.has(b)
	super.levantar(b, frac, efeito)
	if estava:
		vel[b] = Vector3.ZERO
		estado[b]["tipo"] = ""
		BarramentoCombate.emitir("on_reviver", {"fonte": b, "revivido": b, "quem_reviveu": mais_perto(b.global_position, de_pe().filter(func(x): return x != b)), "posicao": b.global_position})

func reviver_passo() -> void:
	# o mesmo de jogo.gd com o conjunto Laço 2 (reviver 25% mais rápido)
	for b in em_campo():
		if not caido.has(b):
			continue
		var n := 0
		var k := 1.0
		for x in de_pe():
			if dist2(x, b) < 1.4 and not esquiva.has(x):
				n += 1
				k = maxf(k, 1.0 + stat(x, "reviver_pct") / 100.0)
		if n > 0:
			rev[b] = float(rev[b]) + ds / 150.0 * (1.0 + 0.5 * (n - 1)) * k
			if int(sf) % 20 == 0:
				Som.tocar("ui_navegar", b.global_position, 0.5, {"volume_db": -8.0})
		else:
			rev[b] = maxf(float(rev[b]) - ds / 400.0, 0.0)
		if float(rev[b]) >= 1.0:
			levantar(b, 0.5, true)

# inimigos congelados ficam parados (a IA espera o gelo); cegos no vapor não atacam
func ia_inimigo(c) -> void:
	if ia.has(c) and ia[c]["st"] == "congelado":
		var st = status_de(c)
		if st == null or not st.tem(&"congelado"):
			voltar(c)
		return
	super.ia_inimigo(c)

var provocado := {}          # inimigo -> [herói, quadro final] (Grito de Guerra)
func alvo_de(c):
	# o Grito de Guerra prende o alvo no Cavaleiro enquanto durar
	var pv = provocado.get(c)
	if pv != null and sf < int(pv[1]) and not caido.has(pv[0]) and not fora(pv[0]):
		ia[c]["alvo"] = pv[0]
		return pv[0]
	return super.alvo_de(c)

# o pool reaproveita o nó do inimigo (surgir chama recolher): o estado por inimigo da vida anterior não pode passar
# para o recém-chegado (provocação e veia de raiva do Grito, tonto da Execução, aparar já decidido pela IA, tontura
# de pregado do arpão)
func recolher(c) -> void:
	provocado.erase(c)
	indefeso_ate.erase(c)
	ia_aparar_visto.erase(c)
	for e in (fx.eventos if fx != null else []):
		if e["tipo"] == "provocado" and e.get("alvo") == c:
			e["dur"] = mini(int(e["dur"]), sf - int(e["f0"]))
		elif e["tipo"] == "arpao":
			for pr in e.get("pregados", []):
				if pr[1] == c:
					pr[1] = null
	super.recolher(c)

# ================================================================== IA DOS COMPANHEIROS (usa as mesmas ações do jogador)
func ia_heroi(b) -> void:
	if caido.has(b) or esquiva.has(b) or fora(b):
		return
	if tipo_acao(b) == "carga":
		return          # v4: carregando o Ataque (carga_passo solta na hora marcada)
	var st: Dictionary = estado[b]
	var busy := not livre(b)
	var p: Vector3 = b.global_position
	# 1) levantar um aliado caído
	var cai = mais_perto(p, em_campo().filter(func(x): return caido.has(x) and x != b), 14.0)
	if cai != null:
		var dv: Vector3 = cai.global_position - p; dv.y = 0
		if dv.length() > 0.95:
			andar(b, dv.normalized(), 3.0, "corre")
		elif b.nome == "clerigo" and hab_pronta(b, 1) and not busy:
			usar_hab(b, 1)
		return
	if _ia_v4(b):
		return          # v4: aparar uma telegrafia de frente / levar o Santuário até um aliado ferido
	if sf < int(ia_prox.get(b, 0)):
		if busy and tipo_acao(b) == "basico":
			pass
		else:
			return
	var inim := vivos().filter(func(c): return c.nome != "treino" and (ia[c]["st"] != "surge" or s - float(ia[c]["t0"]) > 20.0))
	var j = heroi()
	var foco: Vector3 = j.global_position if not caido.has(j) else p
	# 2) esquiva de reação: telegrafia pesada perto (pouca chance, a IA é mais fraca que o jogador)
	for c in inim:
		if ia[c]["st"] == "tele" and dist2(c, b) < 1.8 and s - float(ia[c]["t0"]) > float(ia[c]["tele"]) * 0.6 and randf() < 0.05:
			var fora_d: Vector3 = b.global_position - c.global_position; fora_d.y = 0
			intencao[b] = fora_d.normalized()
			esquivar(b, fora_d)
			ia_prox[b] = sf + 20
			return
	# 3) habilidades por situação
	if not busy:
		var u := _ia_habilidade(b, inim)
		if u:
			ia_prox[b] = sf + 24
			return
	# 4) alvo: quem ameaça o jogador (de preferência outro que o dele)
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
		if corpo and L > 1.6:
			andar(b, (dv.normalized() + separacao_h(b) * 0.6).normalized(), 3.0 if L > 3.0 else 1.6, "corre" if L > 3.0 else "anda")
			return
		if not corpo:
			if L > 7.0:
				andar(b, dv.normalized(), 3.0, "corre"); return
			if L < 2.6:
				andar(b, (-dv.normalized() + separacao_h(b)).normalized(), 2.0, "anda"); return
		intencao[b] = dv.normalized() * 0.15
		if ia[alvo]["st"] == "tele" and s - float(ia[alvo]["t0"]) < 18.0:
			ia_prox[b] = sf + 6
			return
		if _ia_carga(b, alvo, inim):
			return
		if atacar(b):
			if b == heroi():
				ia_prox[b] = sf + randi_range(2, 10)
			else:
				var st2: Dictionary = estado[b]
				ia_prox[b] = int(st2["s0"]) + int(st2.get("combo_q", 20)) + (randi_range(14, 40) if int(st2["combo"]) >= 2 else randi_range(0, 8))
		return
	# 5) sem inimigos: formação em volta do jogador
	if b == heroi():
		return
	var idx := herois.find(b)
	var off: Vector3 = Basis(Vector3.UP, j.rotation.y) * [Vector3(1.3, 0, -1.0), Vector3(-1.3, 0, -1.0), Vector3(0.0, 0, -1.8), Vector3(1.6, 0, 0.2)][idx]
	var dv2: Vector3 = (j.global_position + off) - p; dv2.y = 0
	if dv2.length() > 0.6:
		andar(b, (dv2.normalized() + separacao_h(b) * 0.5).normalized(), 3.0 if dv2.length() > 3.0 else 1.5, "corre" if dv2.length() > 3.0 else "anda")

func _ia_habilidade(b, inim: Array) -> bool:
	var perto := func(R: float, ponto: Vector3) -> int:
		var n := 0
		for c in inim:
			if Vector2(c.global_position.x - ponto.x, c.global_position.z - ponto.z).length() < R:
				n += 1
		return n
	var p: Vector3 = b.global_position
	var mp = mais_perto(p, inim, 99.0)
	var dmp: float = dist2(mp, b) if mp != null else 99.0
	if mp != null:
		intencao[b] = (mp.global_position - p).normalized() * 0.15
	match b.nome:
		"cavaleiro":
			if hab_pronta(b, 2) and (perto.call(5.0, p) >= 3 or _aliado_ferido(b, 0.5)):
				return usar_hab(b, 2)
			# v4: a Pancada é o APARAR (_ia_v4 apara as telegrafias de frente); colado, de vez em quando ela sai seca
			if hab_pronta(b, 0) and dmp < 1.6 and randf() < 0.08:
				return usar_hab(b, 0)
			if hab_pronta(b, 1) and dmp > 3.0 and dmp < 6.0 and randf() < 0.15:
				return usar_hab(b, 1)
		"arqueira":
			if hab_pronta(b, 2) and dmp < 1.8:
				return usar_hab(b, 2)
			# Casca de Gelo na Maga (ou no jogador) que está na água
			if hab_pronta(b, 1):
				for x in em_campo():
					if x != b and not caido.has(x) and na_agua_no(x) and not status_de(x).tem(&"casca_gelo") and dist2(x, b) < 11.0 and (x.nome == "maga" or x == heroi()):
						intencao[b] = (x.global_position - p).normalized() * 0.3
						b.rotation.y = yaw_para(p, x.global_position)
						return usar_hab(b, 1)
				if mp != null and (status_de(mp).tem(&"molhado") or na_agua_no(mp)) and dmp < 9.0:
					return usar_hab(b, 1)
			# v4 Flecha-Arpão: quando há parede/coluna/beira logo atrás do alvo (PREGA) ou 2+ inimigos na mesma linha
			if hab_pronta(b, 0):
				for c in inim:
					var dc := dist2(c, b)
					if dc < 2.2 or dc > 9.5:
						continue
					var dl: Vector3 = c.global_position - p; dl.y = 0.0
					dl = dl.normalized()
					var na_linha := 0
					for o in inim:
						var dv: Vector3 = o.global_position - p; dv.y = 0.0
						if dv.dot(dl) > 0.5 and absf(dv.dot(Vector3(dl.z, 0, -dl.x))) < 0.55:
							na_linha += 1
					if _bloqueio_atras(c.global_position, dl, ARPAO_EMPURRA) or (na_linha >= 2 and randf() < 0.5):
						intencao[b] = dl * 0.3
						b.rotation.y = atan2(dl.x, dl.z)
						return usar_hab(b, 0)
		"maga":
			if hab_pronta(b, 0) and ((na_agua(p) and perto.call(4.2, p) >= 2) or perto.call(2.6, p) >= 3):
				return usar_hab(b, 0)
			if hab_pronta(b, 2) and dmp < 1.3:
				intencao[b] = (p - mp.global_position).normalized()
				return usar_hab(b, 2)
			if hab_pronta(b, 1) and mp != null and dmp < 8.0 and perto.call(3.5, mp.global_position) >= 2:
				return usar_hab(b, 1)
		"clerigo":
			# v4 Santuário: 2+ feridos dentro, ou 1 ferido com inimigos em volta (_ia_v4 leva o Clérigo até o ferido)
			if hab_pronta(b, 1):
				var n_fer := 0
				for x in em_campo():
					if not caido.has(x) and dist2(x, b) < SANT_R * 0.8 and float(vida_h[x]) < float(HP_MAX[x.nome]) * 0.7:
						n_fer += 1
				if n_fer >= 2 or (n_fer >= 1 and perto.call(4.0, p) >= 1) or _aliado_ferido(b, 0.4):
					return usar_hab(b, 1)
			if hab_pronta(b, 2) and mp != null and dmp < 7.0 and perto.call(2.0, mp.global_position) >= 2:
				return usar_hab(b, 2)
			# v4 Salto do Juízo: salta no meio de um grupo de 2+ a até 4,5 m (puxa todo mundo para o pouso)
			if hab_pronta(b, 0):
				var melhor = null; var mn := 1
				for c in inim:
					var dc := dist2(c, b)
					if dc < 1.6 or dc > JUIZO_MAX + 0.6:
						continue
					var n: int = perto.call(JUIZO_R + 0.4, c.global_position)
					if n > mn:
						mn = n; melhor = c
				if melhor != null:
					var dj: Vector3 = melhor.global_position - p; dj.y = 0.0
					intencao[b] = dj.normalized()
					b.rotation.y = atan2(dj.x, dj.z)
					return usar_hab(b, 0)
				if dmp < 1.8 and randf() < 0.1:
					return usar_hab(b, 0)
	return false

func _aliado_ferido(b, frac: float) -> bool:
	for x in em_campo():
		if not caido.has(x) and float(vida_h[x]) < float(HP_MAX[x.nome]) * frac and dist2(x, b) < 3.0:
			return true
	return false

# ================================================================== CÂMERA (segue o movimento com antecipação do input)
func camera_jogo(b, kf: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var retrato := vp.y > vp.x
	var alvo: Vector3 = b.global_position + Vector3(0, 0.55, 0)
	var ini = mais_perto(b.global_position, vivos(), 6.0)
	if ini != null:
		alvo = alvo.lerp(ini.global_position + Vector3(0, 0.55, 0), 0.18)
	# antecipação: olha um pouco para onde o herói vai (input + velocidade), suavizado
	var lead_alvo: Vector3 = intencao.get(b, Vector3.ZERO) * 1.1 + (vel.get(b, Vector3.ZERO) as Vector3) * 0.12
	var kl := 1.0 - pow(1.0 - 0.06, kf)
	cam_lead = cam_lead.lerp(lead_alvo, kl)
	alvo += cam_lead
	var dist := 9.4 if not retrato else 10.0
	var pitch := deg_to_rad(47.0)
	var back := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var olho := alvo + back * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0)
	if not cam_ok_j:
		cam_olho_j = olho; cam_mira_j = alvo; cam_ok_j = true
	var k := 1.0 - pow(1.0 - 0.12, kf) if fase == "jogo" and t_fase > 60.0 else 1.0 - pow(1.0 - 0.05, kf)
	cam_olho_j = cam_olho_j.lerp(olho, k); cam_mira_j = cam_mira_j.lerp(alvo, minf(k * 1.3, 1.0))
	cam.keep_aspect = Camera3D.KEEP_HEIGHT if not retrato else Camera3D.KEEP_WIDTH
	var xf := Transform3D(Basis.looking_at(cam_mira_j - cam_olho_j, Vector3.UP), cam_olho_j)
	J.aplicar_camera(cam, xf, 32.0 if not retrato else 50.0, dist / 5.0)

# ================================================================== efeitos que seguem os corpos + desenhos depois do fx
func telegrafias() -> void:
	super.telegrafias()
	celulas_desenho()

func atualizar_fx() -> void:
	for e in fx.eventos:
		var k := sf - int(e["f0"])
		if e.has("segue") and k <= 0:
			var b = e["segue"]
			e["heroi"] = chao(b.global_position)
			e["dir"] = fw_de(b)
			if e["tipo"] == "bencao":
				e["base"] = chao(b.global_position); e["p"] = e["base"] + Vector3(0, 1.3, 0)
		if e.has("segue_arco") and k < -int(e.get("voo", 0)):
			e["de"] = e["segue_arco"].osso_global("arco").origin
		if e["tipo"] == "corrente" and e.has("ponta_fn_b") and k <= 0:
			e["ponta"] = e["ponta_fn_b"].osso_global("cristal").origin
			var pb: Vector3 = e["ponta_fn_b"].global_position
			e["o"] = Vector3(pb.x, (POCA_Y + 0.03) if na_agua(pb) else h(pb.x, pb.z), pb.z)

func passo(f_real: int) -> void:
	if fase == "jogo" and not pausado and not escolha_aberta.is_empty():
		# escolha 1 de 3 aberta: a história para (solo); o mundo continua desenhando
		fr = f_real
		var kf := 1.0 if M.arg("out", "") != "" else clampf(get_process_delta_time() * 60.0, 0.5, 2.5)
		t_real += kf
		ds = 0.0
		entrada_escolha()
		mundo.passo(t_real / 60.0)
		fx.passo(sf)
		camera_jogo(heroi(), kf)
		hud_dados()
		for nm in fotos_pedidas:
			_foto(nm)
		fotos_pedidas.clear()
		return
	if fase == "jogo" and not pausado:
		atualizar_fx()
	super.passo(f_real)
	for nm in fotos_pedidas:
		_foto(nm)
	fotos_pedidas.clear()

func _foto(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var dir_out := String(M.arg("fotos", ""))
	if dir_out == "":
		return
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir_out.path_join(nm + ".png"))
	print("FOTO ", nm)

# ================================================================== HUD
func hud_dados() -> void:
	if hud == null:
		return
	var hs := []
	for b in em_campo():
		var st = status_de(b)
		hs.append({"nome": NOME_UI[b.nome], "hp": vida_h[b], "max": int(round(float(HP_MAX[b.nome]) * (1.0 + stat(b, "vida_max_pct") / 100.0))), "cor": CORES[b.nome],
			"ativo": b == heroi(), "caido": caido.has(b), "rev": rev.get(b, 0.0), "casca": st != null and st.tem(&"casca_gelo"),
			"armadura": sf < int(armadura_ate.get(b, -1)), "preso": sf < int(preso_ate.get(b, -1))})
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
	# o cinto do herói ativo: ícones, pilhas, conjuntos acesos
	var cinto_ui := []
	var c = cinto_de(b)
	if c != null:
		for id in c.lista():
			var d: Dictionary = BancoPenduricalhos.get_def(id)
			cinto_ui.append({"id": id, "nome": d["nome"], "raridade": d["raridade"], "materia": d["materia"], "estilo": d["estilo"], "papel": d["papel"],
				"pilhas": c.pilhas(id), "max": d["pilha_max"], "ligada": float(c.metade_ligada.get(id, 0.0)) > 0.0, "maldita": d.get("maldicao") != null,
				"quebrada": c.maldicoes.get(id, {}).get("quebrada", false)})
	var conj := []
	if c != null:
		for cj in c._niveis:
			if int(c._niveis[cj]) >= 2:
				conj.append([String(cj), int(c._niveis[cj])])
	hud.dados = {"herois": hs, "onda": onda, "ondas": ONDAS.size(), "abates": abates, "vivos": vivos().size() + fila.size() - (1 if treino_on else 0),
		"chefe": chefe, "treino": treino_txt, "solo": not aliados, "cinto": cinto_ui, "conjuntos": conj, "espacos": c.espacos if c != null else 4,
		"esq_cargas": esq_cargas.get(b, 0), "esq_max": ESQ_CARGAS,
		"fps": ("%d fps · 3D %d%%" % [Engine.get_frames_per_second(), int(get_viewport().scaling_3d_scale * 100.0)]) if mostrar_fps else ""}
	for i in 3:
		var bt: Dictionary = hud.botao("h%d" % i)
		var hd: Dictionary = hab_def(b, i)
		bt["txt"] = hd.get("curto", hd["nome"])
		bt["icone"] = hd["id"]
		bt["carga"] = carga_frac(b, i)
		bt["cargas"] = int(hab_cargas[b][i])
		bt["cargas_max"] = cargas_max(b)
		bt["cor"] = CORES[b.nome].lerp(Color(1.0, 0.92, 0.8), 0.45)
	var be: Dictionary = hud.botao("esq")
	be["carga"] = 1.0 if int(esq_cargas.get(b, 0)) > 0 else clampf(1.0 - float(int(esq_rec.get(b, sf)) - sf) / float(ESQ_RECARGA), 0.0, 1.0)
	be["cargas"] = int(esq_cargas.get(b, 0)); be["cargas_max"] = ESQ_CARGAS
	var ba: Dictionary = hud.botao("atk")
	ba["icone"] = "atk_" + String(b.nome)
	# v4: anel de carga no Ataque (enche; cheio pulsa; na janela da soltura perfeita fica branco)
	var nc := nivel_carga(b)
	ba["carga_atk"] = float(nc["k"]) if carga_h.has(b) else 0.0
	ba["carga_cheia"] = bool(nc["cheia"])
	ba["carga_perf"] = bool(nc["perfeita"])

# ================================================================== PENDURICALHOS: API (a fase chama) e escolha 1 de 3
# conceder_penduricalho(heroi, id, origem) -> bool    dá um Penduricalho (o host decide; empilha até pilha_max)
# abrir_bau(heroi = jogador, fonte = "bau")           sorteia 3 (Sorteio) e abre a escolha; devolve os ids
# fase_respiracao(fase)                               "inspira" | "prende" | "expira" (ganchos dos Penduricalhos)
# carga_mudou(heroi, kg_antes, kg_depois, extra)      a Carga do herói mudou (Moeda do Barqueiro, Fome, Peso)
func conceder_penduricalho(b, id, origem := &"bau") -> bool:
	if b == null:
		b = heroi()
	var c = cinto_de(b)
	if c == null:
		return false
	var ok: bool = c.conceder(StringName(id), StringName(origem))
	if ok:
		var d: Dictionary = BancoPenduricalhos.get_def(id)
		var md = d.get("metade_de")
		# Velas Gêmeas: a outra vela vai para o colega mais perto
		if md != null and md.get("vem_em_par", false) and String(origem) != "par":
			var o = mais_perto(b.global_position, em_campo().filter(func(x): return x != b))
			if o != null:
				var co = cinto_de(o)
				if co != null:
					co.conceder(StringName(md["par"]), &"par")
	elif b == heroi():
		hud.aviso("Cinto cheio", "desate um Penduricalho para pegar outro", 1.6)
	return ok

func abrir_bau(b = null, fonte := "bau") -> Array:
	if b == null:
		b = heroi()
	var cartas: Array = Sorteio.rolar_escolha(b, fonte)
	if cartas.is_empty():
		return []
	escolha_aberta = {"heroi": b, "cartas": cartas, "fonte": fonte}
	hud.escolha = _cartas_ui(b, cartas)
	Som.tocar("ui_confirmar")
	print("BAU %s %s" % [b.nome, cartas])
	return cartas

func _cartas_ui(b, cartas: Array) -> Dictionary:
	var c = cinto_de(b)
	var lst := []
	for id in cartas:
		var d: Dictionary = BancoPenduricalhos.get_def(id)
		var sinergia := ""
		for k in [d["materia"], d["estilo"]]:
			if String(k) == "neutra" or c == null:
				continue
			var nv: int = c.nivel_conjunto(k)
			if c.tem(id):
				continue
			if nv >= 1:
				sinergia = "+1 → %s %d/3" % [BancoPenduricalhos.NOME_MATERIA.get(k, BancoPenduricalhos.NOME_ESTILO.get(k, k)), mini(nv + 1, 3)]
		var preco := ""
		if d.get("maldicao") != null:
			preco = "PREÇO" + (", grupo" if d["maldicao"].get("escopo", "") == "grupo" else "")
		var troca := ""
		if c != null and not c.tem(id) and c.espacos_livres() <= 0:
			var velho = _mais_antigo(c)
			if velho != null:
				troca = String(BancoPenduricalhos.get_def(velho)["nome"])
		lst.append({"troca": troca, "id": id, "nome": d["nome"], "raridade": d["raridade"], "materia": d["materia"], "estilo": d["estilo"], "papel": d["papel"],
			"texto": d["texto_curto"], "pilhas": c.pilhas(id) if c != null else 0, "max": d["pilha_max"], "sinergia": sinergia, "preco": preco,
			"classe": d.get("classe") if d.get("classe") != null else ""})
	return {"cartas": lst, "heroi": NOME_UI[b.nome]}

func entrada_escolha() -> void:
	var ap: Dictionary = hud.apertou
	var pick := -1
	for i in 3:
		if tecla(KEY_1 + i) or ap.has("carta%d" % i):
			pick = i
	if tecla(KEY_ESCAPE) or ap.has("carta_pular"):
		pick = 99
	if roteiro.size() > 0:
		while roteiro_i < roteiro.size() and int(roteiro[roteiro_i][0]) <= fr:
			var a: String = roteiro[roteiro_i][1]
			roteiro_i += 1
			if a.begins_with("carta="):
				pick = int(a.substr(6))
			elif a.begins_with("foto="):
				fotos_pedidas.append(a.substr(5))
	hud.apertou.clear()
	if pick < 0:
		return
	var b = escolha_aberta["heroi"]
	var cartas: Array = escolha_aberta["cartas"]
	escolha_aberta = {}
	hud.escolha = {}
	if pick == 99 or pick >= cartas.size():
		Som.tocar("ui_cancelar")
		return
	var id = cartas[pick]
	var cb = cinto_de(b)
	if cb != null and not cb.tem(id) and cb.espacos_livres() <= 0:
		var velho = _mais_antigo(cb)
		if velho != null:
			cb.desatar(velho, null)
			hud.numero(b.global_position + Vector3(0, 1.8, 0), "desatou " + String(BancoPenduricalhos.get_def(velho)["nome"]), Color(0.9, 0.8, 0.6), 18)
	if conceder_penduricalho(b, id, &"bau"):
		penduricalho_escolhido.emit(b, id)

func _mais_antigo(c):
	for id in c.lista():
		if BancoPenduricalhos.get_def(id).get("maldicao") == null:
			return id
	return null

func fase_respiracao(fase_r: String) -> void:
	for b in herois:
		var c = cinto_de(b)
		if c:
			c.bloqueios.clear()
	BarramentoCombate.emitir("on_fase_respiracao", {"fonte": heroi(), "fase": fase_r})

func carga_mudou(b, kg_antes: float, kg_depois: float, extra := {}) -> void:
	carga_kg[b] = kg_depois
	var ctx := {"fonte": b, "kg_antes": kg_antes, "kg_depois": kg_depois, "posicao": b.global_position}
	ctx.merge(extra, true)
	BarramentoCombate.emitir("on_carga_mudou", ctx)

func _ganhou(b, id, n: int) -> void:
	var d: Dictionary = BancoPenduricalhos.get_def(id)
	var cor: Color = BancoPenduricalhos.CORES_MATERIA.get(String(d["materia"]), Color.WHITE)
	fx.disparar("reliquia", sf, {"no": b, "cor": cor})
	Som.tocar("reliquia_ganho")
	if b == heroi():
		hud.aviso(String(d["nome"]) + ("  x%d" % n if n > 1 else ""), String(d["texto_curto"]), 2.6)
	if String(d["raridade"]) == "ouro_goela":
		J.soco(0.05); J.lento = maxf(J.lento, 40.0)
	# vida máxima (Âncora no Peito) entra na hora
	if stat(b, "vida_max_pct") > 0.0:
		vida_h[b] = minf(float(vida_h[b]) + float(HP_MAX[b.nome]) * stat(b, "vida_max_pct") / 100.0, float(HP_MAX[b.nome]) * (1.0 + stat(b, "vida_max_pct") / 100.0))

func _conjunto(b, cj, nv: int) -> void:
	if b == heroi() and nv >= 2:
		var nome: String = BancoPenduricalhos.NOME_MATERIA.get(String(cj), BancoPenduricalhos.NOME_ESTILO.get(String(cj), String(cj)))
		hud.aviso("Conjunto %s %d/3" % [nome, nv], "bônus de conjunto ligado", 1.8)

func _penduricalho_disparou(c, id, _acao) -> void:
	# o Penduricalho que disparou pisca no cinto e tilinta
	if c.heroi == heroi():
		hud.piscar_reliquia(id)
		if sf % 6 == 0:
			Som.tocar("reliquia_tilintar")

# ================================================================== AÇÕES DOS PENDURICALHOS (executor do BarramentoCombate)
func _filho(ctx: Dictionary, extra := {}) -> Dictionary:
	var c := {"profundidade": int(ctx.get("profundidade", 0)) + 1}
	c.merge(extra, true)
	return c

func _pos_ctx(h_, ctx: Dictionary) -> Vector3:
	var a = ctx.get("alvo")
	if a != null and is_instance_valid(a) and a is Node3D:
		return a.global_position
	var p = ctx.get("posicao")
	if p is Vector3 and p != Vector3.ZERO:
		return p
	return h_.global_position

func reliq_disparar_reacao(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	var r := String(p["reacao"])
	var a = ctx.get("alvo")
	if a != null and is_instance_valid(a) and a in herois:
		a = null
	Quimica.disparar(r, _filho(ctx, {"fonte": h_, "alvo": a, "posicao": _pos_ctx(h_, ctx), "forca": float(p.get("forca", 1.0)), "sem_agua": p.get("sem_agua", false)}))

func reliq_pintar_celula(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	var pos: Vector3 = ctx.get("ponto", ctx.get("posicao", h_.global_position)) if p.get("no_ponto", false) else ctx.get("posicao", h_.global_position)
	var dur := float(p.get("dur", 6.0))
	if String((it["ef"].get("pilha", {}) as Dictionary).get("modo", "")) == "decrescente":
		dur = Cinto.valor_empilhado(dur, "decrescente", int(it["n"]))
	pintar_celula(String(p["materia"]), chao(pos), float(p.get("R", 1.0)) * (1.0 + 0.25 * (int(it["n"]) - 1)), dur, h_)

func reliq_estender_status(h_, it: Dictionary, ctx: Dictionary) -> void:
	var a = ctx.get("alvo")
	var st = status_de(a)
	if st == null:
		return
	var sid := StringName(it["ef"]["params"].get("status", ctx.get("status", "")))
	st.estender(sid, float(it["valor"]))
	if sid == &"casca_gelo" and casca_ev.has(a):
		casca_ev[a]["dur_casca"] = int(casca_ev[a]["dur_casca"]) + int(float(it["valor"]) * 60.0)
		casca_ev[a]["dur"] = int(casca_ev[a]["dur"]) + int(float(it["valor"]) * 60.0)

func reliq_carregar_proximo_golpe(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	var quem: Array = [h_]
	if String(it["ef"].get("alvo_efeito", "")) == "portador_do_status" and ctx.get("portador") != null:
		quem = [ctx["portador"]]
	if p.has("aliados_raio"):
		quem = em_campo().filter(func(x): return dist2(x, h_) <= float(p["aliados_raio"]))
	var mat := String(p["materia"])
	for x in quem:
		var c = cinto_de(x)
		if c == null:
			continue
		var m := mat
		if m == "troca":
			m = String(BancoPenduricalhos.sorteio.get("materia_classe", {}).get(x.nome, ["neutra"])[0])
		c.proximo_golpe.append({"materia": m, "forca": float(p.get("forca", 1.0))})
		hud.numero(x.global_position + Vector3(0, 1.6, 0), "próximo golpe: " + BancoPenduricalhos.NOME_MATERIA.get(m, m), COR_MATERIA.get(m, Color.WHITE), 18)

func reliq_atordoar_extra(h_, it: Dictionary, ctx: Dictionary) -> void:
	var lst: Array = ctx.get("alvos", [])
	if lst.is_empty() and ctx.get("alvo") != null:
		lst = [ctx["alvo"]]
	for c in lst:
		if c in inimigos and em_jogo.has(c) and not morto.has(c):
			atordoar(c, int(50 + float(it["valor"]) * 60.0), h_)

func reliq_empurrar_para_celula(h_, it: Dictionary, ctx: Dictionary) -> void:
	var a = ctx.get("alvo")
	if a == null or not em_jogo.has(a):
		return
	var p: Dictionary = it["ef"]["params"]
	var melhor = null; var md := float(p.get("raio", 3.0))
	for cel in Quimica.celulas:
		if cel["materia"] != String(p["materia"]):
			continue
		var d := Vector2(cel["p"].x - a.global_position.x, cel["p"].z - a.global_position.z).length()
		if d < md:
			md = d; melhor = cel
	if melhor != null:
		var dv: Vector3 = (melhor["p"] as Vector3) - a.global_position; dv.y = 0
		kb[a].append([sf, dv, 14])

func reliq_buff(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	var c = cinto_de(h_)
	if c:
		c.buffs[String(p["buff"])] = {"ate": BarramentoCombate.tempo + float(p.get("segundos", 1.0)), "params": p}

func reliq_rastro_celulas(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	var c = cinto_de(h_)
	if c:
		c.buffs["rastro_geada"] = {"ate": BarramentoCombate.tempo + 0.6, "params": {"R": float(p.get("R", 0.8)), "dur": float(it["valor"]) if float(it["valor"]) > 0.0 else 5.0}}

func reliq_explodir(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	var pos: Vector3 = chao(_pos_ctx(h_, ctx))
	var atraso := int(float(p.get("atraso", 0.0)) * 60.0)
	var mat := String(p.get("materia", "neutra"))
	var R := float(p.get("R", 1.2))
	var dano := float(it["valor"])
	if mat == "estalo":
		fx.disparar("lampejo", sf + 1, {"de": pos, "para": pos, "k_exp": atraso, "R": R, "dur": atraso + 40})
	contato(sf + 1 + atraso, func():
		if mat != "estalo":
			fx.disparar("estilhaco" if mat == "gelo" else "perfeita", sf, {"p": pos + Vector3(0, 0.4, 0), "R": R, "no": h_})
		Som.tocar("faisca_estouro", pos, 0.8)
		J.golpe({"tremor": 0.2, "hitstop": 2, "zoom": 0.0, "peso": "leve"}, pos, Vector3.DOWN, null, h_, "explosao")
		for c in vivos():
			if Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length() < R:
				var fcc := {"nivel": 0, "dano": dano, "hitstop": 1, "tremor": 0.05, "atordoa": 20}
				acertar_h(h_, c, fcc, {}, "explosao", 0, "", mat if mat != "neutra" else "", ponto_no_corpo(c, pos)))

func reliq_lascas(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	var pos := _pos_ctx(h_, ctx)
	var lst := vivos().filter(func(c): return c != ctx.get("alvo") and Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length() < float(p.get("R", 2.0)))
	lst.sort_custom(func(a, b2): return a.global_position.distance_to(pos) < b2.global_position.distance_to(pos))
	for i in mini(int(p.get("n", 3)), lst.size()):
		Quimica.aplicar(String(p.get("materia", "gelo")), lst[i], h_, 1.0, _filho(ctx))

func reliq_parar_tempo(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	for c in vivos():
		if dist2(c, h_) < float(p.get("R", 1.5)):
			atordoar(c, int(float(p.get("segundos", 0.4)) * 60.0) + 20, h_)
			c.flash(2)

func reliq_curar(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	var q := float(it["valor"])
	if p.get("por_alvo", false):
		q *= float(ctx.get("n_alvos", 1))
	if p.get("por_segundo", false):
		q *= 0.25
	var quem: Array = [h_]
	if p.get("grupo", false):
		quem = em_campo().filter(func(x): return not caido.has(x) and (not p.has("raio") or dist2(x, h_) <= float(p["raio"])))
	for x in quem:
		curar(x, q, h_)

func reliq_recarga_devolver(h_, it: Dictionary, ctx: Dictionary) -> void:
	reduzir_recargas(h_, float(it["valor"]))

func reliq_escudo(h_, it: Dictionary, ctx: Dictionary) -> void:
	var p: Dictionary = it["ef"]["params"]
	var quem: Array = [h_]
	if p.get("grupo", false):
		quem = em_campo().filter(func(x): return not caido.has(x) and dist2(x, h_) <= float(p.get("raio", 3.0)))
	for x in quem:
		var st = status_de(x)
		if st:
			st.aplicar(&"escudo", h_, float(p.get("dur", 5.0)), float(it["valor"]) / 2.0)
			hud.numero(x.global_position + Vector3(0, 1.6, 0), "escudo", Color(1.0, 0.95, 0.7), 20)
