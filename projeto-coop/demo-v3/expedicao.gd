extends "res://combate.gd"
# EXPEDIÇÃO (modo principal da demo): a guilda desce pela corda até o Andar 1 (Mata de Lume), atravessa 4 áreas
# ligadas (Mata dos Cogumelos, Ruína de Thessimor, Poça sob a Cascata, Ponte e Ninho), abre baús (relíquias e
# ouro), vence o mini-chefe Carrasco, pega o Badalo de Thessimor (saque pesado) e sobe com ele sob perseguição até
# o guincho do Pouso. O mundo, os gatilhos e as cinemáticas são do módulo fase/ (fase.gd, FASE.md); o combate,
# as habilidades e os Penduricalhos são os de combate.gd. Este arquivo liga os dois:
#   título: "Expedição" (padrão) ou "Arena" (as ondas e o boneco de treino de antes), com ou sem aliados de IA
#   mundo: h/na_agua/limitar do jogo passam a consultar o terreno da fase; o cenário da arena sai da árvore
#   encontros: a fase pede os inimigos (encontro_iniciado) e recebe os abates (registrar_abate)
#   baús: a escolha 1 de 3 é a do combate (Sorteio + cartas do HUD); cada baú também solta ouro
#   interação: botão "Interagir" do HUD (tecla E / LB): abre baú, pega/larga o Badalo, segura o guincho
#   aliados de IA: seguem, lutam, pisam na outra placa do cofre e ajudam no guincho; teleportam se ficarem presos
# Testes: -- jogar=1 modo=expedicao|arena piloto=1 (o herói do jogador anda a rota inteira sozinho, luta com a IA
#   do combate, abre os baús, resolve as placas e o segredo, pega o Badalo e sobe) turbo=1 (sem limite de fps;
#   use com --fixed-fps 60) forte=N (dano dos heróis xN) deus=1 (heróis não tomam dano) fotos=<pasta> sair_fim=1
const Fase = preload("res://fase/fase.gd")
const DF = preload("res://fase/dados.gd")
const DIFIC := {"pouso": 1, "mata": 1, "ruina": 2, "poca": 3, "ninho": 4, "volta": 4}
const OURO_BAU := {"comum": 15, "trancado": 40, "raro": 30}
const FONTE_BAU := {"bau": "bau", "cofre": "bau", "chefe": "chefe"}
const POOL_EXTRA := [["afogado", 4], ["guarda", 1], ["aranha", 1]]

# o cenário da arena sai; jogo.gd ainda chama mundo.passo() e o combate lê mundo.agua_mat
class MundoVazio:
	extends RefCounted
	var agua_mat: ShaderMaterial
	var halos_postes: Array = []
	var postes: Array = []
	func passo(_t: float) -> void:
		pass

var modo := "expedicao"           # expedicao | arena
var mapa = null                   # o nó fase.gd (só na expedição)
var exp_fila: Array = []          # inimigos pedidos pela fase: [{tipo, pos, yaw, surge, chefe, enc, t0}]
var enc_de := {}                  # inimigo -> id do encontro
var minimapa: Control = null
var tela_res: Control = null
var chances := 1                  # a guilda inteira caiu: 1 segunda chance, depois a expedição acaba
var cinematica := false
var exp_fim := false
var int_apertou := false
var int_segura := false
var musica := ""
var calmo_ate := -1
var longe_s := {}
var preso_ref := {}               # aliado -> [quadro, posição] (preso numa quina)
var log_exp: Array = []
var forte := 1.0
var deus := false
var sair_fim := false
var fotos_t: Array = []           # [quadro real, nome]
var btn_modo: Array = []
var btn_aliados_t: Button
var btn_recomecar: Button
var btn_voltar: Button
var cofre_aliado = null
# piloto automático (teste): a rota inteira da expedição
var piloto := false
var pil_i := 0
var pil_t := 0
var pil_melhor := 1e9
var pil_melhor_t := 0
var pil_presos := 0
var pil_esc_t := -1.0
var pil_espera := 0
const ROTA := [
	[Vector2(4.4, 2.2), ""], [Vector2(-3.0, -1.5), ""], [Vector2(-8.0, -5.0), ""], [Vector2(-13.0, -8.5), ""],
	[Vector2(-19.0, -11.5), ""], [Vector2(-25.0, -14.5), ""], [Vector2(-30.0, -13.0), ""], [Vector2(-33.7, -8.9), "bau:bau_mata"],
	[Vector2(-30.0, -14.0), ""], [Vector2(-31.0, -20.6), ""], [Vector2(-23.5, -19.0), ""], [Vector2(-17.6, -19.4), ""],
	[Vector2(-21.0, -22.0), ""], [Vector2(-24.0, -29.0), ""], [Vector2(-26.0, -37.0), ""], [Vector2(-27.0, -42.0), ""],
	[Vector2(-27.0, -45.5), ""], [Vector2(-33.5, -46.5), "placa"], [Vector2(-20.5, -46.5), "placa"], [Vector2(-26.6, -50.5), "bau:bau_ruina"],
	[Vector2(-19.2, -50.8), ""], [Vector2(-27.0, -46.0), ""], [Vector2(-35.6, -45.0), "segredo"], [Vector2(-38.0, -44.5), ""],
	[Vector2(-43.0, -41.5), ""], [Vector2(-44.6, -42.1), ""], [Vector2(-45.4, -40.4), "bau:bau_segredo"], [Vector2(-43.0, -41.5), ""],
	[Vector2(-38.0, -44.5), ""], [Vector2(-27.0, -45.5), ""], [Vector2(-20.5, -46.5), ""], [Vector2(-16.0, -46.0), ""],
	[Vector2(-10.0, -49.0), ""], [Vector2(-5.0, -51.0), ""], [Vector2(1.0, -50.0), ""], [Vector2(4.0, -50.0), "fim:poca_ondas"],
	[Vector2(10.2, -56.8), "bau:bau_poca"], [Vector2(15.4, -46.8), ""], [Vector2(16.5, -50.5), ""], [Vector2(24.5, -48.5), ""],
	[Vector2(32.5, -45.5), ""], [Vector2(38.0, -44.0), ""], [Vector2(40.0, -43.5), "fim:ninho_carrasco"], [Vector2(37.3, -46.5), "bau:bau_chefe"],
	[Vector2(42.0, -42.0), ""], [Vector2(46.2, -40.8), ""], [Vector2(43.4, -46.0), "badalo"], [Vector2(38.0, -40.0), ""],
	[Vector2(37.0, -35.0), ""], [Vector2(31.0, -28.0), ""], [Vector2(24.0, -21.0), ""], [Vector2(17.4, -15.6), ""],
	[Vector2(17.0, -13.5), ""], [Vector2(10.0, -7.0), ""], [Vector2(5.0, -3.0), ""], [Vector2(2.6, -3.4), "guincho"],
]

# ================================================================== montagem
func montar(main) -> void:
	modo = String(main.arg("modo", "expedicao"))
	piloto = main.arg("piloto", 0) == 1
	forte = float(main.arg("forte", 1.0))
	deus = main.arg("deus", 0) == 1
	sair_fim = main.arg("sair_fim", 0) == 1
	super.montar(main)
	if main.arg("turbo", 0) == 1:
		Engine.max_fps = 0
	reacao_ocorreu.connect(_ex_reacao)
	habilidade_usada.connect(_ex_habilidade)
	penduricalho_escolhido.connect(_ex_escolheu)
	textos_pausa()

func elenco() -> void:
	super.elenco()
	# a expedição pede mais Afogados ao mesmo tempo (perseguição) e um segundo Guarda (emboscada da volta)
	var k := inimigos.size()
	for d in POOL_EXTRA:
		for j in int(d[1]):
			var c = novo_bicho(d[0], Vector3(-30.0 - k * 2.0, 0, -30.0), j % 3 if d[0] == "afogado" else 0)
			c.visible = false
			inimigos.append(c)
			tipo[c] = d[0]
			estado[c] = {"acao": "", "s0": 0, "fc": {}, "combo": -1, "fim": 0}
			ia[c] = {"st": "fora", "t0": 0}
			var st2 = StatusN.new(); st2.dono = c
			st2.chefe = bool(FI.get(c.nome, {}).get("elite", false))
			c.add_child(st2)
			k += 1
	carn = inimigos.filter(func(c): return c.nome == "afogado")

func modo_arena() -> bool:
	return mapa == null

# ------------------------------------------------------------------ título: Expedição / Arena, com ou sem aliados
func montar_titulo() -> void:
	super.montar_titulo()
	var topo: VBoxContainer = titulo_ui.get_child(0)
	(topo.get_child(1) as Label).text = "A Guilda do Prumo · expedição ao Andar 1"
	titulo_dica.text = "Escolha um herói (toque ou 1-4), ligue ou desligue os aliados de IA e o modo."
	var modos: HBoxContainer = titulo_v.get_child(titulo_v.get_child_count() - 1)
	for c in modos.get_children():
		c.queue_free()
	btn_aliados_t = Button.new(); btn_aliados_t.custom_minimum_size = Vector2(230, 72)
	estilo_botao(btn_aliados_t, Color(0.75, 0.85, 1.0), 22)
	btn_aliados_t.pressed.connect(func(): aliados = not aliados; Som.tocar("ui_navegar"); textos_titulo())
	modos.add_child(btn_aliados_t)
	var ba := Button.new(); ba.text = "Arena\ntreino e ondas"; ba.custom_minimum_size = Vector2(200, 72)
	estilo_botao(ba, Color(0.85, 0.75, 0.95), 20)
	ba.pressed.connect(func(): _iniciar("arena"))
	modos.add_child(ba)
	var be := Button.new(); be.text = "EXPEDIÇÃO"; be.custom_minimum_size = Vector2(300, 72)
	estilo_botao(be, Color(0.98, 0.86, 0.6), 30)
	be.pressed.connect(func(): _iniciar("expedicao"))
	modos.add_child(be)
	btn_modo = [btn_aliados_t, ba, be]
	textos_titulo()

func textos_titulo() -> void:
	if btn_aliados_t:
		btn_aliados_t.text = "Aliados de IA:\n" + ("ligados (co-op)" if aliados else "desligados (sozinho)")

func ajustar_tela() -> void:
	super.ajustar_tela()
	var s2 := get_tree().root.size
	var ret := s2.y > s2.x
	if btn_modo.size() == 3:
		(btn_modo[0] as Button).custom_minimum_size = Vector2(210 if ret else 240, 76)
		(btn_modo[1] as Button).custom_minimum_size = Vector2(180 if ret else 200, 76)
		(btn_modo[2] as Button).custom_minimum_size = Vector2(270 if ret else 320, 76)

func _iniciar(m: String) -> void:
	if fase != "titulo":
		return
	modo = m
	iniciar_modo(aliados)

func montar_pausa() -> void:
	super.montar_pausa()
	for b in pausa_ui.find_children("*", "Button", true, false):
		if (b as Button).text == "Recomeçar ondas":
			btn_recomecar = b
	if btn_recomecar:
		btn_voltar = Button.new(); btn_voltar.text = "Voltar ao título"; btn_voltar.custom_minimum_size = Vector2(196, 52)
		estilo_botao(btn_voltar, Color(0.95, 0.75, 0.55), 20)
		btn_voltar.pressed.connect(func(): get_tree().reload_current_scene())
		btn_recomecar.get_parent().add_child(btn_voltar)

func textos_pausa() -> void:
	super.textos_pausa()
	if btn_treino:
		btn_treino.visible = modo_arena()
	if btn_recomecar:
		btn_recomecar.visible = modo_arena()

func ligar_treino(on: bool) -> void:
	if mapa != null:
		return
	super.ligar_treino(on)

# ------------------------------------------------------------------ começo da expedição
func comecar(i: int) -> void:
	if modo != "expedicao":
		super.comecar(i)
		return
	ativo = i
	fase = "jogo"; t_fase = 0.0
	titulo_ui.visible = false
	hud.visible = true
	_montar_mapa()
	for b in herois:
		trilha[b] = [[0, Vector3.ZERO, PI]]; agenda[b] = []; kb[b] = []
		tocar(b, sf, "idle", 1.0, true)
		estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
		vida_h[b] = float(HP_MAX[b.nome])
		b.visible = true
	if not aliados:
		for b in herois:
			if b != herois[ativo]:
				esconder_heroi(b)
	prox_onda = -1
	onda = 1
	textos_pausa()
	cinematica = true
	hud.controles_visiveis = false
	mapa.iniciar_descida(_lista_herois(), cam)
	if M.arg("pular_descida", 0) == 1:
		mapa.pular_descida()
	_musica("exploracao")
	_log("inicio %s %s" % [herois[ativo].nome, "com aliados" if aliados else "sozinho"])
	print("JOGO expedicao comecou %s %s" % [herois[ativo].nome, "com aliados" if aliados else "sozinho"])

func _lista_herois() -> Array:
	var l := [heroi()]
	for b in herois:
		if b != heroi() and not fora(b):
			l.append(b)
	return l

func _montar_mapa() -> void:
	if mapa != null:
		return
	var t0 := Time.get_ticks_msec()
	Fase._globais_ok = true          # o main.gd e o fx.gd da demo já registraram os globais dos shaders
	mapa = Fase.new()
	mapa.name = "Expedicao"
	add_child(mapa)
	mapa.construir({"pc": pc, "lite": M.arg("lite", 0) == 1, "cam": cam})
	mapa.fonte_reliquias = Callable(self, "_fonte_rel")
	mapa.entrou_area.connect(_ex_area)
	mapa.encontro_iniciado.connect(_ex_encontro)
	mapa.encontro_concluido.connect(_ex_concluido)
	mapa.bau_aberto.connect(_ex_bau)
	mapa.ouro_pego.connect(_ex_ouro)
	mapa.perigo_ambiente.connect(_ex_perigo)
	mapa.placa_mudou.connect(func(id, af): _log("placa %s %s" % [id, "afundou" if af else "soltou"]))
	mapa.cofre_destrancado.connect(func(id): _log("cofre destrancado " + id); _foto_em("ruina_cofre", 20))
	mapa.segredo_aberto.connect(func(): _log("segredo aberto"); _foto_em("ruina_segredo", 30))
	mapa.saque_pesado_pego.connect(_ex_pegou)
	mapa.saque_pesado_solto.connect(func(hr, _p): _log("badalo solto"); hud.aviso("O Badalo caiu!", "pegue de novo (Interagir)", 2.0))
	mapa.subida_iniciada.connect(func(): _log("subida iniciada"); _musica("tensao"); _foto_em("subida_desaba", 60))
	mapa.chegou_na_corda.connect(func(_hr): _log("chegou na corda"))
	mapa.descida_concluida.connect(_ex_descida_fim)
	mapa.extracao_concluida.connect(func(r): _log("extracao concluida"); _fim(r, false))
	mapa.aviso.connect(func(tx): hud.aviso(tx, "", 2.4))
	# o cenário da arena sai (memória e desenho); o resto do jogo continua chamando mundo.*
	var arena = mundo
	var mv := MundoVazio.new()
	mv.agua_mat = mapa.agua_mat
	mundo = mv
	halos0.clear()
	if arena is Node:
		arena.queue_free()
	for l in luzes_postes:
		l.queue_free()
	luzes_postes.clear()
	fx.eventos = fx.eventos.filter(func(e): return e["tipo"] != "goteira")
	# o som da caverna: emissores novos (cascata, lanternas, colônias de fungo)
	for g in ["som_cascata", "som_lanterna", "som_fungo"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	var nc := Node3D.new(); nc.position = Vector3(DF.CASCATA["x"], 0.5, DF.CASCATA["z"]); mapa.add_child(nc); nc.add_to_group("som_cascata")
	for i in mini(mapa.luzes_lq.size(), 14):
		var nl := Node3D.new(); nl.position = mapa.luzes_lq[i]; mapa.add_child(nl); nl.add_to_group("som_lanterna")
	for i in mini(mapa.pocas_frias.size(), 10):
		var v4: Vector4 = mapa.pocas_frias[i]
		var nf := Node3D.new(); nf.position = Vector3(v4.x, v4.y + 0.4, v4.z); mapa.add_child(nf); nf.add_to_group("som_fungo")
	# névoa da fase (mais curta que a da arena: o andar é grande)
	M.gset("nevoa_cor", Vector4(0.04, 0.055, 0.085, 1.0) if pc else Vector4(0.03, 0.04, 0.068, 1.0))
	M.gset("nevoa_par", Vector4(26.0, 170.0, 0.3, 0.45))
	M.gset("nevoa_alt", Vector4(-3.0, 0.03, 0.0, 6.0))
	M.gset("nevoa_alt_cor", Vector4(0.05, 0.068, 0.098, 1.0) if pc else Vector4(0.04, 0.055, 0.08, 1.0))
	minimapa = mapa.criar_minimapa(Vector2(210, 160))
	ui_layer.add_child(minimapa)
	ui_layer.move_child(minimapa, 0)
	minimapa.visible = false
	print("EXPEDICAO montada em %d ms" % (Time.get_ticks_msec() - t0))

# ================================================================== o mundo da fase no lugar da arena
func h(x: float, z: float) -> float:
	if mapa != null:
		return mapa.altura(Vector3(x, 0, z))
	return super.h(x, z)

func na_agua(p: Vector3) -> bool:
	if mapa != null:
		return mapa.na_agua(p)
	return super.na_agua(p)

func limitar(p: Vector3, de = null) -> Vector3:
	if mapa == null:
		return super.limitar(p, de)
	var d0: Vector3 = de if de != null else p
	var r: Vector3 = mapa.limitar(Vector3(d0.x, 0, d0.z), Vector3(p.x, 0, p.z), 0.32)
	return Vector3(r.x, p.y, r.z)

func mult_vel(b) -> float:
	return mapa.mult_velocidade(b) if mapa != null else 1.0

func podar_kb(b) -> void:
	super.podar_kb(b)
	# o knockback acumulado não pode jogar ninguém no abismo nem dentro de uma coluna
	if mapa != null and kb[b].is_empty() and trilha[b].size() == 1 and b.visible and not (cinematica and b in herois):
		var p: Vector3 = trilha[b][0][1]
		var q := limitar(p, p)
		trilha[b][0][1] = Vector3(q.x, 0, q.z)

func pose_em(b, t: float) -> void:
	super.pose_em(b, t)
	if mapa != null and b.visible and not (cinematica and b in herois):
		var p: Vector3 = b.position
		if mapa.ter.d_andavel(Vector2(p.x, p.z)) > -0.3:
			var q: Vector3 = mapa.limitar(p, p, 0.32)
			b.position = Vector3(q.x, p.y if na_agua(q) else q.y, q.z)

func ferir(c, n: float, fonte = null) -> void:
	if forte != 1.0 and fonte != null and fonte in herois:
		n *= forte
	var v0: float = float(vida.get(c, 0.0))
	super.ferir(c, n, fonte)
	if FI[c.nome].get("elite", false) and int(v0 / 10.0) != int(float(vida.get(c, 0.0)) / 10.0):
		print("ELITE %s vida %.1f / %.1f (st %s)" % [c.nome, float(vida.get(c, 0.0)), float(vida_max.get(c, 0.0)), ia[c]["st"]])

func dano_heroi(b, n: float, dir: Vector3, fonte := "") -> void:
	if deus or cinematica or exp_fim:
		return
	super.dano_heroi(b, n, dir, fonte)

func cair(b, dir: Vector3) -> void:
	if mapa != null and mapa.pesado["portador"] == b:
		mapa.soltar_pesado(b.global_position)
	super.cair(b, dir)
	if mapa != null and de_pe().is_empty():
		hud.aviso("A guilda caiu", "a corda ainda segura..." if chances > 0 else "a expedição acabou", 3.4)
		_log("guilda caiu (chances %d)" % chances)

func esconder_heroi(b) -> void:
	if mapa != null and mapa.pesado["portador"] == b:
		mapa.soltar_pesado(b.global_position)
	super.esconder_heroi(b)

func morrer(c) -> void:
	super.morrer(c)
	if enc_de.has(c):
		var en: String = enc_de[c]
		enc_de.erase(c)
		if mapa != null:
			mapa.registrar_abate(en, c.nome)

# o 3º golpe do combo e as habilidades quebram a parede rachada do segredo (golpe médio/pesado); v4: todo golpe avisa
# a fase (força 1 = leve) para as urnas quebrarem com qualquer acerto
func atacar(b) -> bool:
	var ok := super.atacar(b)
	if ok and mapa != null:
		var fw := fw_de(b)
		var forca := 2 if int(estado[b].get("combo", 0)) >= 2 else 1
		contato(sf + (12 if forca == 2 else 8), func(): mapa.golpe_em(b.global_position + fw * (1.2 if forca == 2 else 0.9), 1.4 if forca == 2 else 1.0, forca))
	return ok

# v4: o golpe carregado também quebra (o giro do Cavaleiro em volta; os outros na frente)
func soltar_carga(b) -> void:
	var tinha: bool = not carga_h.get(b, {}).is_empty()
	var k := float(nivel_carga(b)["k"]) if tinha else 0.0
	super.soltar_carga(b)
	if not tinha or mapa == null or k < CARGA_MIN:
		return
	var fw := fw_de(b)
	var giro: bool = b.nome == "cavaleiro"
	contato(sf + 10, func():
		if is_instance_valid(b):
			mapa.golpe_em(b.global_position + (Vector3.ZERO if giro else fw * 1.5), 2.2 if giro else 1.5, 3 if k >= 0.99 else 2))

# ================================================================== quadro
func passo(f_real: int) -> void:
	if fase == "titulo":
		if tecla(KEY_ENTER) or tecla(KEY_SPACE) or joybtn(JOY_BUTTON_A):
			_iniciar("expedicao")
		elif tecla(KEY_R) or joybtn(JOY_BUTTON_Y):
			_iniciar("arena")
		elif tecla(KEY_T) or joybtn(JOY_BUTTON_X):
			aliados = not aliados
			textos_titulo()
	if piloto and not escolha_aberta.is_empty():
		if pil_esc_t < 0.0:
			pil_esc_t = t_real
			_foto_em("bau_escolha", 2)
		elif t_real - pil_esc_t > 50.0:
			hud.apertou["carta0"] = true
			pil_esc_t = -1.0
	super.passo(f_real)
	if mapa != null:
		_exp_passo()
	for ft in fotos_t.duplicate():
		if f_real >= int(ft[0]):
			fotos_pedidas.append(ft[1])
			fotos_t.erase(ft)
	if not fotos_pedidas.is_empty():
		for nm in fotos_pedidas:
			_foto(nm)
		fotos_pedidas.clear()

func herois_passo() -> void:
	if cinematica:
		return
	super.herois_passo()

func _exp_passo() -> void:
	var lista := _lista_herois()
	if not exp_fim and not pausado and escolha_aberta.is_empty():
		if mapa.fase == "descida" and (tecla(KEY_SPACE) or tecla(KEY_ENTER) or joybtn(JOY_BUTTON_A) or hud.apertou.has("pular")):
			mapa.pular_descida()
		hud.apertou.erase("pular")
		mapa.lider = heroi()
		mapa.atualizar(ds / 60.0, lista)
		if mapa.fase == "extraindo" and not cinematica:
			cinematica = true
			hud.controles_visiveis = false
			_foto_em("extracao_cesto", 150)
		if cinematica:
			# a fase move os heróis (corda, cesto): a trilha acompanha (luzes de cinto, anéis, câmera depois)
			for b in lista:
				var p: Vector3 = b.global_position
				trilha[b] = [[0, Vector3(p.x, 0, p.z), b.rotation.y]]
			for b in bases:
				bases[b].visible = false
		else:
			_interacao()
			_tarefas_aliados()
			if sf % 30 == 0:
				_longe()
			_musica_passo()
	var jp: Vector3 = heroi().global_position
	M.gset("oclusao", Vector4(jp.x, jp.y, jp.z, 0.0 if cinematica or exp_fim else 1.0))
	if minimapa:
		var s: Vector2 = hud.size
		var ret := s.y > s.x
		minimapa.size = Vector2(176, 136) if ret else Vector2(210, 160)
		minimapa.position = Vector2(s.x - minimapa.size.x - 14.0, 92.0)
		minimapa.visible = not cinematica and not exp_fim and hud.visible

func _log(tx: String) -> void:
	var tm: float = mapa.t if mapa != null else 0.0
	log_exp.append("%6.1f  %s" % [tm, tx])
	print("EXP %6.1f %s" % [tm, tx])

func _foto_em(nm: String, atraso: int) -> void:
	if String(M.arg("fotos", "")) != "":
		fotos_t.append([fr + atraso, nm])

func _musica(nm: String) -> void:
	if musica != nm:
		musica = nm
		Som.tocar_musica(nm, 2.0)

func _musica_passo() -> void:
	if mapa.fase == "subida":
		_musica("tensao")
		return
	if not vivos().is_empty() or not exp_fila.is_empty():
		calmo_ate = sf + 300
		_musica("tensao")
	elif sf > calmo_ate:
		_musica("exploracao")

# ------------------------------------------------------------------ sinais da fase
func _ex_descida_fim() -> void:
	cinematica = false
	hud.controles_visiveis = true
	cam_ok_j = false
	for b in _lista_herois():
		var p: Vector3 = b.global_position
		trilha[b] = [[0, Vector3(p.x, 0, p.z), PI]]; agenda[b] = []; kb[b] = []
		tocar(b, sf, "idle", 1.0, true)
		estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	hud.aviso("Pouso da Corda", "explore o andar, ache o Badalo de Thessimor e volte para a corda", 3.2)
	_log("descida concluida")
	# teste: começa direto numa parte da rota (ir=ruina|poca|ninho)
	var ir: String = String(M.arg("ir", ""))
	if ir != "":
		var ini := {"ruina": 15, "poca": 31, "ninho": 39}.get(ir, 0) as int
		pil_i = ini
		var q: Vector2 = ROTA[ini][0]
		for k in _lista_herois().size():
			var b = _lista_herois()[k]
			var p: Vector3 = limitar(Vector3(q.x + 0.8 * k, 0, q.y + 0.5 * k), Vector3(q.x, 0, q.y))
			trilha[b] = [[0, Vector3(p.x, 0, p.z), PI]]
			b.position = chao(p)
	_foto_em("pouso", 40)

func _ex_area(id: String, nome: String) -> void:
	_log("area %s" % id)
	Sorteio.andar = 1
	if id in ["mata", "ruina", "poca", "ninho", "volta"]:
		_foto_em("area_" + id, 90)

func _ex_encontro(id: String, ond: int, lista: Array) -> void:
	_log("encontro %s onda %d: %s" % [id, ond, ", ".join(lista.map(func(x): return String(x["tipo"])))])
	for it in lista:
		var d: Dictionary = (it as Dictionary).duplicate()
		d["enc"] = id
		d["t0"] = sf
		exp_fila.append(d)
	prox_spawn = mini(prox_spawn, sf + 8) if prox_spawn > sf else sf + 8
	if id != "perseguicao":
		_foto_em("luta_" + id + "_%d" % ond, 170)

func _ex_concluido(id: String) -> void:
	_log("encontro concluido %s" % id)
	Som.tocar("stinger_vitoria")
	# o grupo recupera o fôlego (como no fim de uma onda da arena)
	for b in em_campo():
		if caido.has(b):
			levantar(b, 0.6, true)
		else:
			curar(b, 2.0)

func _fonte_rel(_heroi, _fonte: String, _garantia: String) -> Array:
	return []      # a escolha 1 de 3 é a do combate (Sorteio + cartas do HUD), aberta em _ex_bau

func _ex_bau(bid: String, tp: String, _ofertas: Array, quem) -> void:
	var b = quem if quem != null else heroi()
	var def: Dictionary = mapa.baus[bid]["def"]
	var fonte: String = FONTE_BAU.get(String(def.get("fonte", "bau")), "bau")
	var q: int = int(OURO_BAU.get(tp, 15)) + (30 if fonte == "chefe" else 0)
	mapa.ouro += q
	hud.numero(mapa.baus[bid]["no"].global_position + Vector3(0, 1.3, 0), "+%d ouro" % q, Color(1.0, 0.82, 0.3), 30, "habilidade")
	Som.tocar("reliquia_tilintar", b.global_position, 1.0)
	_log("bau aberto %s (%s, fonte %s) +%d ouro" % [bid, tp, fonte, q])
	abrir_bau(b, fonte)

func _ex_escolheu(b, id) -> void:
	if mapa == null:
		return
	var d: Dictionary = BancoPenduricalhos.get_def(id)
	mapa.reliquias_ganhas.append({"heroi": NOME_UI[b.nome], "reliquia": {"id": String(id), "nome": d.get("nome", String(id)), "raridade": hud._nome_rar(String(d.get("raridade", "")))}})
	_log("reliquia %s -> %s" % [String(id), b.nome])

func _ex_ouro(q: int, total: int, pos: Vector3) -> void:
	hud.numero(pos + Vector3(0, 1.0, 0), "+%d ouro" % q, Color(1.0, 0.82, 0.3), 26, "habilidade")
	_log("ouro +%d (total %d)" % [q, total])

# v4: o cenário fere (estalactite da Poça): quem estiver no raio toma o golpe, herói ou inimigo
func _ex_perigo(pos: Vector3, raio: float, dano: float) -> void:
	for b in em_campo():
		var d := Vector3(b.global_position.x - pos.x, 0, b.global_position.z - pos.z)
		if d.length() < raio:
			dano_heroi(b, dano, d.normalized() if d.length() > 0.05 else Vector3.BACK, "estalactite")
	for c in vivos():
		if Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length() < raio + 0.2:
			ferir(c, dano * 3.0)
	_log("estalactite caiu em %.1f, %.1f" % [pos.x, pos.z])

func _ex_pegou(hr) -> void:
	_log("badalo pego por %s" % hr.nome)
	hud.aviso("O Badalo de Thessimor", "pesado: você anda devagar. Leve até a corda!" if hr == heroi() else "%s carrega o Badalo" % NOME_UI[hr.nome], 2.6)
	_foto_em("badalo_pego", 30)

func _ex_reacao(nome: String, ctx: Dictionary) -> void:
	if mapa == null:
		return
	var a = ctx.get("alvo")
	var p: Vector3 = ctx.get("posicao", Vector3.ZERO)
	if a != null and is_instance_valid(a):
		p = a.global_position
	if nome == "congelar" and mapa.na_agua(p):
		# Gelo + Água: a poça inteira congela; quem está dentro fica preso
		mapa.congelar_poca(6.0)
		for c in vivos():
			if mapa.na_agua(c.global_position) and status_de(c) != null:
				status_de(c).aplicar(&"preso", ctx.get("fonte"), 2.5, 1.0)
		_log("reacao poca congelada")
	elif nome == "corrente" and mapa.na_agua(p):
		mapa.eletrificar_poca(1.0, p)

func _ex_habilidade(b, id) -> void:
	if mapa == null:
		return
	var fw := fw_de(b)
	contato(sf + 14, func():
		if is_instance_valid(b):
			mapa.golpe_em(b.global_position + fw * 1.3, 1.7, 3))
	if String(id) == "arco_voltaico" and mapa.na_agua(b.global_position):
		mapa.eletrificar_poca(1.0, b.global_position)

# ------------------------------------------------------------------ inimigos pedidos pela fase
func ondas_passo() -> void:
	if mapa == null:
		super.ondas_passo()
		return
	if exp_fim or cinematica:
		return
	if derrota_ate > 0:
		if sf >= derrota_ate:
			derrota_ate = -1
			_segunda_chance()
		return
	if exp_fila.is_empty() or sf < prox_spawn:
		return
	var maxv := 8 if qualidade == 0 else 10
	var it: Dictionary = exp_fila[0]
	if vivos().size() < maxv and surgir_em(it):
		exp_fila.pop_front()
		prox_spawn = sf + 6 + randi() % 8
		return
	prox_spawn = sf + 15
	if sf - int(it["t0"]) > 900:
		# 15 s sem instância livre desse tipo: a perseguição desiste; o encontro troca por um tipo livre
		if it["enc"] == "perseguicao":
			exp_fila.pop_front()
			mapa.persegue_vivos = maxi(mapa.persegue_vivos - 1, 0)
		else:
			for tp in ["afogado", "aranha", "cultista", "brotado", "lanterneiro"]:
				if inimigos.any(func(x): return tipo[x] == tp and livre_pool(x)):
					_log("troca %s -> %s (sem instância livre)" % [it["tipo"], tp])
					it["tipo"] = tp; it["t0"] = sf
					break

func surgir_em(it: Dictionary) -> bool:
	var tp: String = it["tipo"]
	var c = null
	for x in inimigos:
		if tipo[x] == tp and livre_pool(x):
			c = x; break
	if c == null:
		return false
	recolher(c)
	var en: String = it["enc"]
	var area: String = "volta" if en == "perseguicao" else mapa.area_em(it["pos"])
	onda = int(DIFIC.get(area, 2)) + (1 if mapa.fase == "subida" else 0)
	var p: Vector3 = it["pos"]; p.y = 0.0
	p = limitar(p, p)
	var alvo = mais_perto(p, de_pe())
	var yaw := yaw_para(p, alvo.global_position) if alvo != null else float(it.get("yaw", 0.0))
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
		"fase": 1, "foge_n": 0, "guarda_cd": sf + 120, "firme": -1, "i": inimigos.find(c), "dific": onda}
	estado[c] = {"acao": "surge", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	c.todos("emis_k", 1.0)
	# v4: afixo de elite pela dificuldade da área (Mata 0, Ruína 12%, Poça 18%, Ninho e subida 25%)
	aplicar_afixo(c, sortear_afixo(tp, float(AFIXO_CHANCE[clampi(onda, 0, AFIXO_CHANCE.size() - 1)])))
	enc_de[c] = en
	longe_s.erase(c)
	poeira_em(chao(p), 8, 0.8)
	if na_agua(p):
		respingo(chao(p), 6, 0.6)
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
			_foto_em("carrasco", 120)
	return true

func _baixa_sem_abate(c) -> void:
	# inimigo que ficou para trás (longe de todo mundo): sai sem contar abate, a fase não espera por ele
	var en: String = enc_de.get(c, "")
	enc_de.erase(c)
	recolher(c)
	if en == "perseguicao":
		mapa.persegue_vivos = maxi(mapa.persegue_vivos - 1, 0)
	elif en != "" and mapa.encontros.has(en):
		var e: Dictionary = mapa.encontros[en]
		e["vivos"] = maxi(int(e["vivos"]) - 1, 0)
		if int(e["vivos"]) == 0 and e["st"] == "ativo":
			mapa._proxima_onda(en)

func _longe() -> void:
	for c in vivos():
		var dmin := 1e9
		for b in em_campo():
			dmin = minf(dmin, dist2(c, b))
		if dmin > 40.0:
			longe_s[c] = float(longe_s.get(c, 0.0)) + 0.5
			if float(longe_s[c]) > 6.0:
				_log("inimigo %s ficou para trás (%.0f m): sai" % [c.nome, dmin])
				_baixa_sem_abate(c)
		else:
			longe_s.erase(c)

func _segunda_chance() -> void:
	if chances > 0:
		chances -= 1
		for b in em_campo():
			levantar(b, 0.6, true)
		var j = heroi()
		for c in vivos():
			var dv: Vector3 = c.global_position - j.global_position; dv.y = 0
			if dv.length() < 5.0:
				kb[c].append([sf, dv.normalized() * (5.0 - dv.length()) * 0.6, 16])
				atordoar(c, 60)
		J.golpe({"tremor": 0.5, "hitstop": 6, "zoom": 0.04, "peso": "pesado"}, j.global_position + Vector3(0, 0.5, 0), Vector3.DOWN, null, j, "chance")
		hud.aviso("A corda ainda segura", "a guilda se levanta: é a última chance", 2.8)
		_log("segunda chance")
	else:
		var r: Dictionary = mapa.resultado()
		r["badalo"] = false
		_fim(r, true)

func _fim(r: Dictionary, derrota: bool) -> void:
	if exp_fim:
		return
	exp_fim = true
	fase = "fim"
	cinematica = true
	r["derrota"] = derrota
	if derrota:
		mapa.fase = "resultado"
		Som.tocar("stinger_derrota")
	hud.visible = false
	tela_res = mapa.criar_tela_resultado(r)
	ui_layer.add_child(tela_res)
	tela_res.continuar.connect(func(): get_tree().reload_current_scene())
	_log("FIM %s ouro %d reliquias %d inimigos %d baus %d/%d badalo %s segredo %s tempo %.0f s" % ["DERROTA" if derrota else "VITORIA",
		int(r.get("ouro", 0)), (r.get("reliquias", []) as Array).size(), int(r.get("inimigos", 0)), int(r.get("baus", 0)), int(r.get("baus_total", 0)),
		str(r.get("badalo", false)), str(r.get("segredo", false)), float(r.get("tempo", 0.0))])
	_foto_em("resultado", 40)
	if sair_fim:
		get_tree().create_timer(3.0 if String(M.arg("fotos", "")) != "" else 0.3).timeout.connect(func():
			print("EXP RESUMO piloto presos=%d" % pil_presos)
			get_tree().quit())

# ------------------------------------------------------------------ interação (botão do HUD / E / LB)
func entrada_jogador() -> void:
	if mapa != null:
		if hud.apertou.has("int") or tecla(KEY_E) or joybtn(JOY_BUTTON_LEFT_SHOULDER):
			int_apertou = true
		int_segura = hud.segura.has("int") or Input.is_physical_key_pressed(KEY_E) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)
		if tecla(KEY_F8):
			_ir_ao_bau()
		if piloto:
			hud.apertou.clear()
			_piloto(heroi())
			return
	super.entrada_jogador()

# teste (F8): leva o grupo para perto do baú fechado mais próximo (o teste web não tem tempo de andar até lá)
func _ir_ao_bau() -> void:
	var j = heroi()
	var melhor = null; var md := 1e9
	for bid in mapa.baus:
		var bd: Dictionary = mapa.baus[bid]
		if bd["aberto"] or not bd["visivel"] or bd["trancado"]:
			continue
		var d: float = (bd["no"] as Node3D).global_position.distance_to(j.global_position)
		if d < md:
			md = d; melhor = bd
	if melhor == null:
		return
	var c: Vector3 = (melhor["no"] as Node3D).global_position
	var p: Vector3 = limitar(c + Vector3(0.0, 0, 1.25), c + Vector3(0, 0, 3.0))
	trilha[j] = [[0, Vector3(p.x, 0, p.z), PI]]; agenda[j] = []; kb[j] = []
	j.position = chao(p)
	for b in em_campo():
		if b != j:
			_teleporte(b)
	cam_ok_j = false
	print("TESTE F8: grupo levado ao baú ", melhor["def"]["id"])

func _ponto(b) -> Dictionary:
	var pi: Dictionary = mapa.ponto_interacao(b)
	if pi.is_empty() and mapa.pesado["portador"] == b:
		pi = {"tipo": "soltar", "id": "badalo", "texto": "Largar o Badalo", "pode": true}
	return pi

func _interacao() -> void:
	var b = heroi()
	var bt: Dictionary = hud.botao("int")
	var pi := {}
	if not caido.has(b) and mapa.fase in ["exploracao", "subida"]:
		pi = _ponto(b)
	bt["visivel"] = not pi.is_empty()
	if pi.is_empty():
		int_apertou = false
		return
	var tp: String = pi["tipo"]
	bt["txt"] = String(pi["texto"])
	bt["icone"] = "int_" + tp if not (tp == "bau" and not pi["pode"]) else "int_trancado"
	bt["cor"] = Color(1.0, 0.86, 0.5) if pi["pode"] else Color(0.7, 0.7, 0.74)
	if tp == "guincho":
		if int_segura:
			mapa.girar_guincho(b, ds / 60.0)
			# os aliados perto da manivela giram junto (1,7x)
			for x in em_campo():
				if x != b and not caido.has(x) and Vector2(x.global_position.x - DF.MANIVELA.x, x.global_position.z - DF.MANIVELA.y).length() < 2.2:
					mapa.girar_guincho(x, ds / 60.0)
	elif int_apertou:
		if not pi["pode"]:
			hud.numero(b.global_position + Vector3(0, 1.8, 0), String(pi["texto"]), Color(0.9, 0.85, 0.75), 20)
			Som.tocar("ui_cancelar")
		elif tp == "soltar":
			mapa.soltar_pesado(b.global_position)
		else:
			var r: Dictionary = mapa.interagir(b)
			_log("interagiu %s %s" % [r.get("tipo", ""), r.get("id", "")])
	int_apertou = false

# ------------------------------------------------------------------ aliados de IA na expedição
func ia_heroi(b) -> void:
	if mapa == null or b == heroi() or caido.has(b) or fora(b) or esquiva.has(b):
		super.ia_heroi(b)
		return
	var j = heroi()
	var dj: float = dist2(b, j)
	# ficou muito para trás ou preso numa quina: reaparece atrás do jogador
	if dj > 16.0:
		_teleporte(b)
		return
	if sf % 90 == 0:
		var ref: Array = preso_ref.get(b, [])
		if not ref.is_empty() and (ref[1] as Vector3).distance_to(b.global_position) < 0.4 and dj > 4.5 and mais_perto(b.global_position, vivos(), 6.0) == null:
			_teleporte(b)
			return
		preso_ref[b] = [sf, b.global_position]
	var tarefa = _tarefa(b)
	if tarefa != null and mais_perto(b.global_position, vivos(), 6.0) == null:
		var dv: Vector3 = (tarefa as Vector3) - b.global_position; dv.y = 0
		if dv.length() > 0.35:
			andar(b, dv.normalized(), 3.0 if dv.length() > 2.0 else 1.4, "corre" if dv.length() > 2.0 else "anda")
		else:
			parar(b)
		return
	super.ia_heroi(b)

func _tarefa(b):
	var j = heroi()
	var jp := Vector2(j.global_position.x, j.global_position.z)
	# o cofre da ruína: o jogador numa placa, o aliado mais perto vai para a outra
	var bau_r: Dictionary = mapa.baus.get("bau_ruina", {})
	if not bau_r.is_empty() and bau_r["trancado"] and b == cofre_aliado:
		for pl in DF.PLACAS:
			if (jp - pl["p"]).length() < 2.6:
				for outra in DF.PLACAS:
					if outra["id"] != pl["id"]:
						return Vector3(outra["p"].x, 0, outra["p"].y)
	# o guincho: quem está perto ajuda a girar
	if mapa.fase == "subida" and (jp - DF.MANIVELA).length() < 3.5:
		var idx := herois.find(b)
		var a := TAU * idx / 4.0
		return Vector3(DF.MANIVELA.x + cos(a) * 1.3, 0, DF.MANIVELA.y + sin(a) * 1.3)
	return null

func _tarefas_aliados() -> void:
	# quem vai para a outra placa do cofre (o aliado de pé mais perto dela)
	cofre_aliado = null
	var bau_r: Dictionary = mapa.baus.get("bau_ruina", {})
	if bau_r.is_empty() or not bau_r["trancado"] or not aliados:
		return
	var md := 1e9
	for x in de_pe():
		if x == heroi():
			continue
		var d: float = dist2(x, heroi())
		if d < md:
			md = d; cofre_aliado = x

func _teleporte(b) -> void:
	var j = heroi()
	var fw := fw_de(j)
	var lado := fw.cross(Vector3.UP) * (1.0 if herois.find(b) % 2 == 0 else -1.0)
	var p: Vector3 = limitar(j.global_position - fw * 1.6 + lado * 1.0, j.global_position)
	if not mapa.andavel(p, 0.2):
		p = j.global_position
	trilha[b] = [[0, Vector3(p.x, 0, p.z), j.rotation.y]]; agenda[b] = []; kb[b] = []
	tocar(b, sf, "idle", 1.0, true)
	estado[b] = {"acao": "", "s0": sf, "fc": {}, "combo": -1, "fim": sf}
	b.position = chao(p)
	vel[b] = Vector3.ZERO
	preso_ref.erase(b)
	poeira_em(chao(p), 6, 0.6)
	print("ALIADO %s reapareceu perto do jogador" % b.nome)

# ------------------------------------------------------------------ câmera: a da combate, com a mira presa à área
func camera_jogo(b, kf: float) -> void:
	if mapa == null:
		super.camera_jogo(b, kf)
		return
	if mapa.fase in ["descida", "extraindo", "resultado", "montando"] or exp_fim:
		var vp0 := get_viewport().get_visible_rect().size
		cam.keep_aspect = Camera3D.KEEP_HEIGHT if vp0.x >= vp0.y else Camera3D.KEEP_WIDTH
		cam.fov = 32.0 if vp0.x >= vp0.y else 50.0
		return
	var vp := get_viewport().get_visible_rect().size
	var retrato := vp.y > vp.x
	var alvo: Vector3 = mapa.camera_mira(b.global_position, kf / 60.0) + Vector3(0, 0.55, 0)
	var ini = mais_perto(b.global_position, vivos(), 6.0)
	if ini != null:
		alvo = alvo.lerp(ini.global_position + Vector3(0, 0.55, 0), 0.18)
	var lead_alvo: Vector3 = intencao.get(b, Vector3.ZERO) * 1.1 + (vel.get(b, Vector3.ZERO) as Vector3) * 0.12
	cam_lead = cam_lead.lerp(lead_alvo, 1.0 - pow(1.0 - 0.06, kf))
	alvo += cam_lead
	var dist := 10.2 if not retrato else 11.0
	var pitch := deg_to_rad(50.0)
	var back := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var olho := alvo + back * cos(pitch) * dist + Vector3(0, sin(pitch) * dist, 0)
	if not cam_ok_j:
		cam_olho_j = olho; cam_mira_j = alvo; cam_ok_j = true
	var k := 1.0 - pow(1.0 - 0.12, kf)
	cam_olho_j = cam_olho_j.lerp(olho, k); cam_mira_j = cam_mira_j.lerp(alvo, minf(k * 1.3, 1.0))
	cam.keep_aspect = Camera3D.KEEP_HEIGHT if not retrato else Camera3D.KEEP_WIDTH
	var xf := Transform3D(Basis.looking_at(cam_mira_j - cam_olho_j, Vector3.UP), cam_olho_j)
	J.aplicar_camera(cam, xf, 32.0 if not retrato else 50.0, dist / 5.0)

# ------------------------------------------------------------------ HUD
func hud_dados() -> void:
	super.hud_dados()
	if mapa == null or hud == null:
		return
	hud.dados["onda"] = 0
	var b = heroi()
	var ob: Dictionary = mapa.objetivo()
	var an: String = mapa.area_atual
	var ex := {"area": DF.AREAS.get(an, {}).get("nome", "") if an != "" else "", "objetivo": ob.get("texto", ""), "ouro": mapa.ouro,
		"badalo": mapa.pesado["portador"] == b, "inimigos": vivos().size() + exp_fila.size(), "eu3": b.global_position}
	if ob.has("pos"):
		var op: Vector3 = ob["pos"]
		ex["obj3"] = Vector3(op.x, h(op.x, op.z) + 0.5, op.z)
	if mapa.fase == "subida" and (mapa.guincho_k > 0.0 or Vector2(b.global_position.x - DF.MANIVELA.x, b.global_position.z - DF.MANIVELA.y).length() < 2.4):
		ex["guincho"] = mapa.guincho_k
		var n := 0
		for x in mapa.guincho_girando:
			if mapa.t - float(mapa.guincho_girando[x]) < 0.2:
				n += 1
		ex["guincho_txt"] = "%d girando%s" % [n, " (1,7x)" if n >= 2 else ""] if n > 0 else "segure Interagir"
	for en in mapa.encontros:
		var e: Dictionary = mapa.encontros[en]
		if e["st"] == "ativo" and e["def"].get("arena", false):
			var no_: int = (e["def"]["ondas"] as Array).size()
			ex["objetivo"] = ("Derrote o Carrasco" if e["def"].get("chefe", "") != "" else "Sobreviva às ondas") + ("  ·  onda %d de %d" % [int(e["onda"]) + 1, no_] if no_ > 1 else "")
	if mapa.fase == "descida":
		ex["objetivo"] = "Descendo pela corda...  (Espaço pula)"
	hud.dados["exp"] = ex
	if cinematica:
		hud.botao("int")["visivel"] = false

# ================================================================== piloto automático (teste da expedição inteira)
func _piloto(b) -> void:
	intencao[b] = Vector3.ZERO
	correndo[b] = true
	if caido.has(b) or mapa.fase not in ["exploracao", "subida"] or pil_i >= ROTA.size():
		return
	var p: Vector3 = b.global_position
	var wp: Array = ROTA[pil_i]
	var acao: String = wp[1]
	# luta: inimigo perto = a IA de combate (a mesma dos aliados, no herói do jogador)
	var inim := vivos().filter(func(c): return c.nome != "treino")
	var mp = mais_perto(p, inim, 18.0)
	# o Badalo caiu no chão (o carregador caiu): volta para pegar
	if mapa.fase == "subida" and mapa.pesado["estado"] == "chao":
		var pp: Vector3 = mapa.pesado["pos"]
		var dvp: Vector3 = pp - p; dvp.y = 0
		if dvp.length() > 1.2:
			intencao[b] = dvp.normalized()
		elif sf % 20 == 0:
			int_apertou = true
		return
	# na subida o piloto foge: só bate (andando) em quem encosta
	if mapa.fase == "subida":
		if mp != null and dist2(mp, b) < 2.2 and sf % 24 == 0:
			pedir(b, "atk")
		mp = null
	if mp != null and acao != "guincho" and not (acao == "badalo" and mapa.pesado["portador"] == b):
		var dv0: Vector3 = mp.global_position - p; dv0.y = 0
		if dv0.length() > 6.0:
			intencao[b] = dv0.normalized()
		else:
			super.ia_heroi(b)
		pil_melhor_t = sf
		return
	if mapa.pesado["portador"] == b and acao != "guincho" and pil_i < 47:
		pil_i = 47
		wp = ROTA[pil_i]; acao = wp[1]
	# depois de uma luta: se o ponto seguinte da rota já está mais perto, segue dali (não volta atrás)
	while acao == "" and pil_i + 1 < ROTA.size() and (ROTA[pil_i + 1][0] as Vector2).distance_to(Vector2(p.x, p.z)) < (wp[0] as Vector2).distance_to(Vector2(p.x, p.z)):
		_pil_prox()
		wp = ROTA[pil_i]; acao = wp[1]
	var alvo := Vector3(wp[0].x, 0, wp[0].y)
	var no_ponto := false
	if acao.begins_with("bau:"):
		alvo = mapa.baus[acao.get_slice(":", 1)]["no"].global_position
		no_ponto = mapa.ponto_interacao(b).get("id", "") == acao.get_slice(":", 1)
	elif acao == "badalo" and mapa.pesado["estado"] == "berco":
		alvo = mapa.pesado["pos"]
		no_ponto = mapa.ponto_interacao(b).get("tipo", "") == "pesado"
	alvo.y = 0.0
	var dv: Vector3 = alvo - p; dv.y = 0
	var L := 0.0 if no_ponto else dv.length()
	# preso: sem chegar mais perto do ponto por 8 s -> registra e teleporta (o teste não trava)
	if L < pil_melhor - 0.3:
		pil_melhor = L; pil_melhor_t = sf
	elif sf - pil_melhor_t > 480 and acao != "guincho" and not acao.begins_with("fim:"):
		pil_presos += 1
		_log("PILOTO PRESO no ponto %d %s em %s (faltam %.1f m)" % [pil_i, str(wp[0]), str(Vector2(p.x, p.z)), L])
		# v4: quem está no caminho (obstáculos a menos de 1,5 m do herói) — ajuda a achar prop mal posto
		var perto_o := []
		for k_o in mapa.obstaculos:
			var ob: Array = mapa.obstaculos[k_o]
			if (ob[0] as Vector2).distance_to(Vector2(p.x, p.z)) < float(ob[1]) + 1.5:
				perto_o.append(k_o)
		_log("PILOTO obstáculos perto: %s" % str(perto_o))
		trilha[b] = [[0, limitar(alvo, alvo), b.rotation.y]]
		pil_melhor = 1e9; pil_melhor_t = sf
		return
	var raio := 0.45 if acao in ["placa", "segredo", "guincho"] else (1.0 if acao.begins_with("bau:") or acao == "badalo" else 0.9)
	if L > raio:
		intencao[b] = dv.normalized() * (1.0 if L > 1.2 else 0.5)
		correndo[b] = L > 1.2
		return
	match acao.get_slice(":", 0):
		"":
			_pil_prox()
		"placa":
			pil_espera += 1
			if pil_espera > 6:
				_pil_prox()
		"fim":
			var en := acao.get_slice(":", 1)
			if mapa.encontros[en]["st"] == "feito":
				_pil_prox()
			elif mapa.encontros[en]["st"] == "espera":
				intencao[b] = Vector3(1, 0, 0) * 0.4
		"bau":
			var bid := acao.get_slice(":", 1)
			var bd: Dictionary = mapa.baus[bid]
			if bd["aberto"]:
				_pil_prox()
			elif bd["visivel"] and not bd["trancado"]:
				pil_espera += 1
				if pil_espera % 20 == 5:
					int_apertou = true
			elif bd["trancado"]:
				# o cofre: as placas soltaram antes de chegar; volta para a primeira placa
				pil_espera += 1
				if pil_espera > 60:
					_log("piloto: cofre ainda trancado, refaz as placas")
					pil_i = 17
					pil_espera = 0
		"segredo":
			if mapa.segredo_aberto_:
				_pil_prox()
			else:
				b.rotation.y = lerp_angle(b.rotation.y, -PI * 0.5, 0.5)
				trilha[b][0][2] = -PI * 0.5
				pil_espera += 1
				if pil_espera % 40 == 1:
					pedir(b, "h0" if pil_espera % 80 == 1 else "atk")
				if pil_espera > 600:
					_log("piloto: segredo não abriu")
					_pil_prox()
		"badalo":
			if mapa.pesado["portador"] == b:
				_pil_prox()
			elif mapa.encontros["ninho_carrasco"]["st"] == "feito":
				pil_espera += 1
				if pil_espera % 20 == 5:
					int_apertou = true
		"guincho":
			int_segura = true

func _pil_prox() -> void:
	_log("piloto ponto %d ok" % pil_i)
	pil_i += 1
	pil_espera = 0
	pil_melhor = 1e9
	pil_melhor_t = sf
