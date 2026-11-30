extends Node3D
# FASE DA EXPEDIÇÃO (Plumbdeep, Andar 1): uma descida curta de 10 a 15 minutos, montada por código.
#   DESCIDA: a guilda sai do Posto (estaca e guincho, 26 m acima) e escorrega pela corda até o Pouso.
#   EXPLORAÇÃO: 4 áreas ligadas por caminhos (Mata dos Cogumelos -> Ruína de Thessimor -> Poça sob a Cascata ->
#     Ponte e Ninho do Carrasco), encontros por gatilho, baús (comum, raro, trancado por 2 placas), sacos de ouro,
#     um segredo (parede rachada que quebra com golpe médio ou pesado).
#   SAQUE PESADO: o Badalo de Thessimor no berço do ninho; quem pega fica lento, o ninho desaba e abre a Trilha do
#     Desabamento (atalho de volta ao Pouso). Começa a SUBIDA: ondas perseguem em ritmo crescente.
#   EXTRAÇÃO: no Pouso, segurar no guincho (2 heróis giram 1,7x mais rápido); o cesto sobe; tela de resultado.
# Este nó NÃO tem combate: ele pede inimigos (sinal encontro_iniciado) e a frente de combate avisa os abates
# (registrar_abate). Veja FASE.md para a API completa.
const D = preload("res://fase/dados.gd")
const Terreno = preload("res://fase/terreno.gd")
const P = preload("res://fase/pecas.gd")
const CACHE := "res://fase/cache/terreno.res"

# ------------------------------------------------------------------ sinais (gatilhos para a integração)
signal entrou_area(area_id: String, nome: String)
signal encontro_iniciado(encontro_id: String, onda: int, lista: Array)   # lista: [{tipo, pos, yaw, surge, chefe}]
signal encontro_concluido(encontro_id: String)
signal bau_aberto(bau_id: String, tipo: String, ofertas: Array, heroi)
signal reliquia_escolhida(bau_id: String, reliquia: Dictionary, heroi)
signal ouro_pego(qtd: int, total: int, pos: Vector3)
signal placa_mudou(placa_id: String, afundada: bool)
signal cofre_destrancado(bau_id: String)
signal segredo_aberto()
signal saque_pesado_pego(heroi)
signal saque_pesado_solto(heroi, pos: Vector3)
signal subida_iniciada()
signal chegou_na_corda(heroi)
signal guincho_progresso(k: float)
signal descida_concluida()
signal extracao_concluida(resultado: Dictionary)
signal aviso(texto: String)

# ------------------------------------------------------------------ ganchos da frente de combate (opcionais)
# fonte_reliquias.call(heroi, fonte: String ("bau"|"cofre"|"chefe"), garantia: String ("" | "prata")) -> Array[Dictionary]
#   cada oferta: {id, nome, raridade, materia, texto}. Sem o gancho, sorteia da reserva em dados.gd.
var fonte_reliquias := Callable()
# conceder_reliquia.call(heroi, oferta: Dictionary) -> void   (põe no Cinto do herói)
var conceder_reliquia := Callable()

# ------------------------------------------------------------------ estado
var pc := false
var lite := false
var ter: Terreno
var cam: Camera3D = null
var herois: Array = []
var lider = null                     # o herói do jogador (área atual, câmera)
var fase := "montando"               # descida | exploracao | subida | extraindo | resultado
var t := 0.0
var t_inicio := 0.0
var area_atual := ""
var areas_visitadas := {}
var nos_area := {}                   # area_id -> Node3D (streaming)
var blocos_chao: Array = []
var mat_chao: ShaderMaterial
var obstaculos := {}                 # id -> [Vector2 centro, raio]  (colisão circular)
var encontros := {}                  # id -> estado {st: "espera"|"ativo"|"feito", onda, vivos, total}
var baus := {}                       # id -> {def, no, tampa, aberto, trancado, visivel, ofertas}
var sacos := {}                      # id -> {def, no, pego}
var placas := {}                     # id -> {def, topo, ate, afundada}
var selos := {}                      # encontro_id -> [nós]
var pesado := {"estado": "berco", "no": null, "portador": null, "pos": Vector3.ZERO}
var escombros_no: Node3D
var parede_no: Node3D
var segredo_aberto_ := false
var ouro := 0
var reliquias_ganhas: Array = []     # [{heroi, reliquia}]
var abates := 0
var abates_tipo := {}
var guincho_k := 0.0
var guincho_girando := {}            # heroi -> t do último giro
var persegue_t := 0.0
var persegue_prox := 8.0
var persegue_vivos := 0
var luzes_lq: Array = []             # postes (posições das lanternas) para as poças de luz pintadas
var pocas_frias: Array = []          # colônias de cogumelos: Vector4(x, y, z, raio) para lb0..lb3 (luz fria pintada no chão)
var animas: Array = []               # animações de peças [{fn: Callable, t0, dur}]
var corda_no: MeshInstance3D
var cesto_no: Node3D
var posto_no: Node3D
var cascata_mat: ShaderMaterial
var agua_mat: ShaderMaterial
var gelo_mat: ShaderMaterial
var poca := {"gelo_ate": -1.0, "gelo_k": 0.0, "corrente": 0.0, "corrente_t": 0.0}
var nevoa_baixa: MeshInstance3D
var cine := {}                       # estado da descida/subida cinematográfica
var t_resultado := 0.0
var resultado_ := {}
var cam_mira := Vector3.ZERO
var cam_lim := Rect2()
var rng := RandomNumberGenerator.new()
# v4: onde a vegetação NÃO nasce (lajes da ruína, props grandes, acampamento...). Cada frente de cenário registra um
# Callable(p: Vector3) -> bool (true = ocupado) em preparar_filtros(); a grama e o espalho consultam chao_livre(p).
var filtros_chao: Array = []

# ================================================================== montagem
static var _globais_ok := false
static func registrar_globais() -> void:
	# os globais que os shaders do cenário usam. NA DEMO NÃO CHAME: o main.gd da demo já registra todos (e o
	# fx.gd registra fxl/fxc). Aqui é só para rodar a fase sozinha.
	if _globais_ok:
		return
	_globais_ok = true
	var V4 := RenderingServer.GLOBAL_VAR_TYPE_VEC4
	var defs := {"nevoa_cor": Vector4(0.025, 0.035, 0.06, 1.0), "nevoa_par": Vector4(25.0, 250.0, 0.3, 0.4),
		"nevoa_alt": Vector4(-1.5, 0.012, 0.0, 4.0), "nevoa_alt_cor": Vector4(0.035, 0.05, 0.075, 1.0), "vento": Vector4(0.6, -0.3, 0.4, 0.0),
		"resp": Vector4.ZERO, "flash": Vector4.ZERO, "flash_cor": Vector4(0.4, 0.9, 1.0, 1.0), "choque": Vector4(0, -999, 0, 0),
		"rajada": Vector4(0, 0, 0, 1), "lb_cor": Vector4(0.16, 0.62, 0.66, 0.0), "choque_b": Vector4(99, 3, 0, 0)}
	for i in 10:
		defs["lq%d" % i] = Vector4(0, -999, 0, 0)
	for i in 4:
		defs["lb%d" % i] = Vector4(0, -999, 0, 0)
	for k in defs:
		RenderingServer.global_shader_parameter_add(k, V4, defs[k])
	RenderingServer.global_shader_parameter_add("dbg", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)

# opts: pc (bool), lite (bool), gerar (bool: refaz o cache), cam (Camera3D)
func construir(opts := {}) -> void:
	pc = opts.get("pc", false)
	lite = opts.get("lite", false)
	cam = opts.get("cam", null)
	P.nivel_pc = pc
	rng.seed = 99
	registrar_globais()
	ter = Terreno.new()
	var t0 := Time.get_ticks_msec()
	if opts.get("gerar", false) or not ter.carregar(CACHE):
		ter.gerar()
		if opts.get("salvar_cache", true):
			ter.salvar(CACHE)
	print("FASE terreno pronto em %d ms (%d blocos)" % [Time.get_ticks_msec() - t0, ter.blocos.size()])
	for an in D.ORDEM_AREAS:
		var n := Node3D.new(); n.name = "area_" + an
		add_child(n)
		nos_area[an] = n
	preparar_filtros()
	montar_chao()
	montar_espalho()
	montar_agua()
	montar_marcos()
	montar_ponte_e_ninho()
	montar_baus_sacos_placas()
	montar_composicao()
	montar_clima()
	for e in D.ENCONTROS:
		encontros[e["id"]] = {"st": "espera", "onda": -1, "vivos": 0, "total": 0, "def": e}
	print("FASE montada em %d ms" % (Time.get_ticks_msec() - t0))

# v4: registre aqui os filtros de chão (antes de montar_chao/montar_espalho). Uma linha por frente de cenário.
func preparar_filtros() -> void:
	# o espalho vem do cache (um Resource que pode seguir vivo de uma corrida anterior): copia antes de qualquer
	# frente tirar ou acrescentar peças, senão as mudanças se acumulam a cada corrida
	var E: Dictionary = ter.espalho.duplicate()
	for cat in E:
		E[cat] = (E[cat] as Array).duplicate()
	ter.espalho = E
	# v4 (props): a colunata e o piso da Ruína se planejam antes da grama e do espalho; a vegetação só nasce nas
	# juntas e nos buracos das lajes (nunca em cima de laje, coluna, placa ou do estrado do cofre)
	colunata = Colunata.new()
	colunata.planejar(ter)
	pavimento = Pavimento.new()
	pavimento.planejar(ter, colunata.reservas() + _reservas_ruina())
	filtros_chao.append(pavimento.sobre_laje)
	pavimento.limpar_espalho(ter)
	# frente ninho/composição: o anel do ninho, o acampamento do Pouso e as peças da composição não levam grama;
	# o pré-passo põe pedregulhos e montes da guilda no espalho (as MultiMesh que já existem)
	filtros_chao.append(_ocupado_frente_ninho)
	_prepasso_composicao()

func chao_livre(p: Vector3) -> bool:
	for f in filtros_chao:
		if (f as Callable).call(p):
			return false
	return true

func no_de(area_id: String) -> Node3D:
	return nos_area.get(area_id, self)

func area_nome(i: int) -> String:
	return D.ORDEM_AREAS[clampi(i, 0, D.ORDEM_AREAS.size() - 1)]

# v4: gramados (fase/grama.gd): manchas de grama pelo mapa do chão, leito pintado, pisadas e cortes
const Grama = preload("res://fase/grama.gd")
var grama: Grama = null

# qualidade do jogo (0 baixa/iPhone, 1 média): a média liga a camada extra de grama
func definir_qualidade(q: int) -> void:
	if grama:
		grama.extra(pc or q == 1)

func montar_chao() -> void:
	mat_chao = P.mat_para("chao", {"real_k": 0.2, "caustica_k": 1.0, "poca_c": Vector4(D.POCA_AGUA["c"].x, D.POCA_AGUA["c"].y, D.POCA_AGUA["r"].x, D.POCA_AGUA["r"].y)})
	grama = Grama.new()
	grama.preparar(self)
	grama.ligar_mapa(mat_chao)
	for b in ter.blocos:
		var mi := MeshInstance3D.new()
		mi.mesh = b["mesh"]
		mi.material_override = mat_chao
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# streaming do chão: some pela distância (o bloco é a unidade); o resto vai pela área
		mi.visibility_range_end = 78.0 if pc else 60.0
		mi.visibility_range_end_margin = 6.0
		add_child(mi)
		blocos_chao.append(mi)

func _por_area(lista: Array) -> Dictionary:
	var r := {}
	for it in lista:
		var an := area_nome(int(it[5]))
		if not r.has(an):
			r[an] = []
		r[an].append(it)
	return r

func montar_espalho() -> void:
	var E: Dictionary = ter.espalho
	var mats := {}
	for k in 3:
		mats["rocha%d" % k] = P.malha("rocha%d" % k, {"esc": 1.2, "curv_k": 3.0, "tom": 0.8, "caustica_k": 0.0, "tex_esc": 0.26})
		mats["fungo_med%d" % k] = P.malha("fungo%d" % k, {"esc": 2.0, "energia": 1.0, "dessat": 0.34, "base_acesa": 0.5, "reage": 1.0, "reage_alt": 0.9, "pulsa": 1.0, "oclui": 1.0}, "mini")
		mats["fungo_gig%d" % k] = P.malha("fungo%d" % k, {"esc": 2.0, "energia": 1.0, "dessat": 0.34, "base_acesa": 0.5, "reage": 1.0, "reage_alt": 0.9, "pulsa": 1.0, "oclui": 1.0}, "mini")
	var cores := [[Color(0.18, 0.78, 0.78), 1.0], [Color(0.42, 0.36, 0.95), 0.9], [Color(0.55, 0.95, 0.35), 0.8]]
	for k in 3:
		var c: Color = cores[k][0]
		mats["cogu%d" % k] = P.malha("cogu%d" % k, {"cor_luz": Vector3(c.r, c.g, c.b), "energia": float(cores[k][1]) * (1.35 if pc else 1.0), "altura": 0.2})
	mats["flor"] = P.malha("flor", {"cor_luz": Vector3(0.95, 0.72, 0.42), "energia": 0.9 if pc else 0.7, "cor_base": Vector3(0.02, 0.035, 0.02), "altura": 0.15})
	# v4: almofada e samambaia procedurais (fase/grama.gd): 18 e 119 triângulos no lugar de 324 e 574 das GLB
	mats["musgo"] = Grama.com_material(Grama.malha_almofada(), P.mat_para("tufo", {"altura": 0.08, "vento_k": 0.3, "tom": 0.5}))
	mats["samambaia"] = Grama.com_material(Grama.malha_samambaia(), P.mat_para("planta", {"altura": 0.45, "base_cor": Vector3(0.010, 0.02, 0.016), "meio_cor": Vector3(0.03, 0.068, 0.045), "ponta_cor": Vector3(0.075, 0.15, 0.09)}))
	mats["pendente0"] = P.malha("pendente_musgo", {"pendente": 1.0, "altura": 1.2, "base_cor": Vector3(0.02, 0.03, 0.02), "meio_cor": Vector3(0.05, 0.08, 0.045), "ponta_cor": Vector3(0.09, 0.13, 0.07)})
	mats["pendente1"] = P.malha("pendente_raiz", {"pendente": 1.0, "altura": 1.6, "base_cor": Vector3(0.016, 0.011, 0.008), "meio_cor": Vector3(0.05, 0.035, 0.022), "ponta_cor": Vector3(0.075, 0.055, 0.035)})
	# v4 (props): ladrilhos e colunas do cache viram o piso de lajes encaixadas e a colunata procedurais
	montar_pavimento()
	montar_colunata()
	mats["pedrisco"] = mats["rocha1"]
	grama.montar(self)
	grama.montar_juntas(E.get("grama_junta", []))   # v4: a grama nas juntas das lajes da Ruína
	var jq = get_parent().get("qualidade") if get_parent() != null else null
	definir_qualidade(int(jq) if jq != null else 0)
	var poste := P.malha("poste2", {}, "mini")
	var escala := {"fungo_gig0": 5.0, "fungo_gig1": 5.0, "fungo_gig2": 5.0, "fungo_med0": 1.7, "fungo_med1": 1.7, "fungo_med2": 1.7}
	for cat in E:
		var por := _por_area(E[cat])
		for an in por:
			var its: Array = por[an]
			var pai := no_de(an)
			if cat.begins_with("grama"):
				continue           # v4: a grama é de fase/grama.gd (gramados)
			if cat == "poste":
				P.multi(pai, poste, its, 1.0, pc)
				for it in its:
					var lp := Vector3(it[0], it[1], it[2]) + Basis(Vector3.UP, float(it[3])) * Vector3(0.33, 1.36, 0.0)
					luzes_lq.append(lp)
				continue
			if not mats.has(cat):
				continue
			var mmi := P.multi(pai, mats[cat], its, float(escala.get(cat, 1.0)), pc and (cat.begins_with("rocha") or cat.begins_with("fungo") or cat == "coluna"), cat == "coluna_caida")
			if cat in ["flor", "musgo", "pedrisco", "samambaia"] or cat.begins_with("cogu"):
				mmi.visibility_range_end = 40.0 if pc else 30.0
			# colisão das peças grandes dentro do andável
			for it in its:
				if float(it[6]) > 0.5:
					var r := 0.3 * float(it[4]) * float(escala.get(cat, 1.0)) if cat.begins_with("fungo") else (0.55 * float(it[4]) if cat == "coluna" else 0.9 * float(it[4]))
					obstaculos["%s_%d_%d" % [cat, int(it[0] * 10), int(it[2] * 10)]] = [Vector2(it[0], it[2]), r]
	# colônias de cogumelos (células de 3 m com mais cogumelos) -> poças de luz fria pintadas no chão
	var soma := {}
	for k in 3:
		for it in E.get("cogu%d" % k, []):
			var cel := Vector2i(roundi(float(it[0]) / 3.0), roundi(float(it[2]) / 3.0))
			soma[cel] = soma.get(cel, []) + [Vector3(it[0], it[1], it[2])]
	for cel in soma:
		var lst: Array = soma[cel]
		if lst.size() < 3:
			continue
		var cc := Vector3.ZERO
		for q in lst:
			cc += q
		cc /= lst.size()
		pocas_frias.append(Vector4(cc.x, cc.y + 0.1, cc.z, 1.4 + 0.22 * minf(lst.size(), 8)))
	# halos das lanternas dos postes (1 chamada) e mariposas
	var hp := []
	for lp in luzes_lq:
		hp.append(lp)
	if hp.size() > 0:
		P.halos(self, hp, Color(1.0, 0.62, 0.25), 1.1, 0.9 if pc else 0.6)
		var mp := []
		for lp in hp:
			for k in 3:
				mp.append([lp + Vector3(0, -0.05, 0), rng.randf_range(1.2, 1.6)])
		P.cartoes(self, "vagalume", [], {})  # (aquecimento do shader; sem instâncias)
		var mt := P.malha("mariposa", {"tipo": 0, "cor": Vector3(0.06, 0.05, 0.04)})
		var its := []
		for e in mp:
			its.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(e[1])), e[0]))
		P.multi(self, mt, its)

func montar_agua() -> void:
	var pa: Dictionary = D.POCA_AGUA
	var pai := no_de("poca")
	var ag := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(pa["r"].x * 2.6, pa["r"].y * 2.6)
	ag.mesh = pm
	var c3 := Vector3(pa["c"].x, -0.1, pa["c"].y)
	ag.position = c3
	agua_mat = ShaderMaterial.new(); agua_mat.shader = load("res://fx/fx_agua.gdshader")
	agua_mat.set_shader_parameter("centro", c3)
	agua_mat.set_shader_parameter("raio", pa["r"])
	agua_mat.set_shader_parameter("tex_caustica", P.tex_cen("caustica"))
	agua_mat.set_shader_parameter("caustica_k", 1.0)
	# v4: profundidade real assada do terreno (a margem, a espuma e o raso casam com o chão de verdade)
	var ret := Rect2(Vector2(c3.x, c3.z) - pm.size * 0.5, pm.size)
	agua_mat.set_shader_parameter("prof_tex", _tex_profundidade(ret, c3.y))
	agua_mat.set_shader_parameter("prof_ret", Vector4(ret.position.x, ret.position.y, ret.size.x, ret.size.y))
	agua_mat.set_shader_parameter("tem_prof", 1.0)
	agua_mat.set_shader_parameter("queda", Vector3(D.CASCATA["x"], c3.y, float(D.CASCATA["z"]) + 1.9))
	agua_mat.set_shader_parameter("cortina", Vector2(D.CASCATA["x"], float(D.CASCATA["larg"]) * 0.5))
	ag.material_override = agua_mat
	ag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(ag)
	# a placa de gelo da reação Gelo + Água (escondida até congelar_poca)
	var gl := MeshInstance3D.new()
	var gm := PlaneMesh.new(); gm.size = pm.size
	gl.mesh = gm
	gl.position = c3 + Vector3(0, 0.03, 0)
	gelo_mat = ShaderMaterial.new(); gelo_mat.shader = load("res://fase/gelo_poca.gdshader")
	gelo_mat.set_shader_parameter("centro", c3); gelo_mat.set_shader_parameter("raio", pa["r"])
	for k in ["prof_tex", "prof_ret", "tem_prof"]:
		gelo_mat.set_shader_parameter(k, agua_mat.get_shader_parameter(k))
	gelo_mat.render_priority = 2
	gl.material_override = gelo_mat
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gl.visible = false
	gl.name = "gelo"
	pai.add_child(gl)
	# a cascata: duas cortinas d'água em faixas (o shader das goteiras), névoa na base e o fio de luz fria
	var C: Dictionary = D.CASCATA
	for k in 2:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(float(C["larg"]) * (1.0 - 0.3 * k), 44.0)
		mi.mesh = q
		cascata_mat = ShaderMaterial.new(); cascata_mat.shader = P.sh("cortina")
		cascata_mat.set_shader_parameter("y_baixo", -0.1)
		cascata_mat.set_shader_parameter("y_alto0", 26.0); cascata_mat.set_shader_parameter("y_alto1", 40.0)
		cascata_mat.set_shader_parameter("colunas", 26.0 - 8.0 * k)
		cascata_mat.set_shader_parameter("alfa", 1.0 - 0.35 * k)
		mi.material_override = cascata_mat
		mi.position = Vector3(float(C["x"]) + 0.4 * k, 21.9, float(C["z"]) + 0.5 * k)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pai.add_child(mi)
	P.cartao_nevoa(pai, Vector3(C["x"], 0.35, C["z"] + 1.6), Vector2(10, 5), 0.45, 0.35, true, Color(0.5, 0.58, 0.66))
	var fx := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 1.6; cm.bottom_radius = 3.2; cm.height = 34.0; cm.cap_top = false; cm.cap_bottom = false
	fx.mesh = cm
	var fm := ShaderMaterial.new(); fm.shader = P.sh("feixe")
	fm.set_shader_parameter("forca", 0.05 if pc else 0.03)
	fm.set_shader_parameter("cor", Color(0.55, 0.72, 0.85))
	fm.set_shader_parameter("y0", -1.0); fm.set_shader_parameter("y1", 34.0)
	fx.material_override = fm
	fx.position = Vector3(C["x"], 16.0, C["z"] + 2.0)
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(fx)
	# peixes cegos na poça
	var px := []
	for k in 6:
		px.append([c3 + Vector3(0, 0.07, 0), rng.randf_range(0.22, 0.34)])
	P.cartoes(pai, "peixe", px, {"cor": Vector3(0.3, 0.5, 0.55), "forca": 0.35, "raio": pa["r"] * 0.7})

func montar_marcos() -> void:
	# v4: dividida em funções (cada frente de cenário mexe só na sua)
	montar_posto()
	montar_pouso()
	montar_sino()
	montar_escombros()
	montar_parede_segredo()

func montar_posto() -> void:
	# ---- o Posto da guilda, no alto do penhasco: estaca na beira, guincho com o cesto pendurado, postes, flâmula
	posto_no = Node3D.new(); posto_no.name = "posto"; add_child(posto_no)
	var yp := ter.h(Vector2(D.POSTO.x, D.POSTO.z))
	var base := Vector3(D.POSTO.x, yp, D.POSTO.z)
	P.inst(posto_no, P.malha("guincho2", {}, "mini"), base + Vector3(-3.2, 0, -2.0), PI * 0.5, 1.0, pc)
	var estaca := P.inst(posto_no, P.malha("estaca", {}, "mini"), base + Vector3(0.2, 0, 2.2), 0.3, 1.0, pc)
	var poste := P.malha("poste2", {}, "mini")
	for q in [Vector3(2.4, 0, 0.6), Vector3(-1.8, 0, 2.6)]:
		var pos: Vector3 = base + q
		pos.y = ter.h(Vector2(pos.x, pos.z))
		P.inst(posto_no, poste, pos, 2.6)
		var lp: Vector3 = pos + Basis(Vector3.UP, 2.6) * Vector3(0.33, 1.36, 0.0)
		P.luz_cartao(posto_no, lp, Color(1.0, 0.62, 0.25), 1.4, 0.9 if pc else 0.7)
		luzes_lq.append(lp)
	# farol do Posto (marco visível de todo o andar: a luz da guilda lá em cima)
	P.luz_cartao(posto_no, base + Vector3(0, 3.0, 1.0), Color(1.0, 0.65, 0.3), 10.0, 0.35)
	# ---- a corda: da estaca do Posto até o chão do Pouso
	var topo := estaca.position + Vector3(0, 1.2, 0)
	var chao := Vector3(D.CORDA.x, ter.h(D.CORDA), D.CORDA.y)
	corda_no = P.corda(self, topo, chao, 0.035)
	cine["corda_topo"] = topo
	cine["corda_chao"] = chao

func montar_pouso() -> void:
	var chao: Vector3 = cine["corda_chao"]
	# ---- Pouso: guincho de mão (a manivela da subida), o cesto ao pé da corda, estaca de ancoragem
	var pp := no_de("pouso")
	var mv := Vector3(D.MANIVELA.x, ter.h(D.MANIVELA), D.MANIVELA.y)
	P.inst(pp, P.malha("guincho2", {}, "mini"), mv, -0.4, 0.5, pc)
	obstaculos["manivela"] = [D.MANIVELA, 0.55]
	cesto_no = Node3D.new(); cesto_no.name = "cesto"
	pp.add_child(cesto_no)
	cesto_no.position = chao + Vector3(0, 0.0, 0)
	# v4: cesto de vime trançado (fase/acampamento.gd) no lugar da gaiola de arame; a argola fica em y = 2,25
	P.inst(cesto_no, Acampamento.cesto(pc), Vector3.ZERO, 0.2, 1.0, pc)
	obstaculos["cesto"] = [D.CORDA, 0.75]
	P.inst(pp, P.malha("estaca", {}, "mini"), Vector3(-2.6, ter.h(Vector2(-2.6, -4.6)), -4.6), -0.6, 0.8, pc)
	# v4: o acampamento da guilda (fogueira, sacos de dormir, caixotes, barris, rolo de corda, placa com as rotas)
	var ac: Dictionary = Acampamento.construir(pp, ter, pc)
	obstaculos.merge(ac["obstaculos"])
	luzes_lq.append(ac["luz"])
	fogo_mat = ac["chama"]
	P.luz_cartao(pp, ac["halo"], Color(1.0, 0.55, 0.2), 1.3, 0.55 if pc else 0.45)

func montar_sino() -> void:
	# ---- o Sino de Thessimor lá no fundo do abismo, aceso pela Forja (visto pelas fendas ao sul)
	var sino := P.inst(self, P.malha("sino", {}, "mini"), Vector3(14.0, -70.0, 2.0), 0.0, 6.0)
	var smat := ShaderMaterial.new(); smat.shader = P.sh("emis"); smat.set_shader_parameter("energia", 1.2)
	smat.set_shader_parameter("apagado", Color(0.5, 0.3, 0.12))
	for i in sino.mesh.get_surface_count():
		sino.set_surface_override_material(i, smat)
	P.luz_cartao(self, Vector3(14.0, -66.0, 2.0), Color(0.85, 0.55, 0.22), 30.0, 0.35)

func montar_escombros() -> void:
	# ---- escombros que fecham a Trilha do Desabamento (caem no abismo quando o Badalo sai do berço)
	escombros_no = Node3D.new(); escombros_no.name = "escombros"
	no_de("volta").add_child(escombros_no)
	var ec := Vector3(D.ESCOMBROS["p"].x, ter.h(D.ESCOMBROS["p"]), D.ESCOMBROS["p"].y)
	escombros_no.position = ec
	for k in 9:
		var a := rng.randf() * TAU; var r := rng.randf_range(0.2, 2.3)
		P.inst(escombros_no, P.malha("rocha%d" % (k % 3), {"esc": 1.2, "curv_k": 3.0, "tom": 0.75, "tex_esc": 0.26}), Vector3(cos(a) * r, rng.randf_range(-0.2, 0.6), sin(a) * r), rng.randf() * TAU, rng.randf_range(0.45, 0.9), pc)
	var tmat := P.mat_para("mini", {"lavagem": 0.85, "tex_k": 1.0, "tex_esc": 0.35})
	for k in 2:
		var tb := Colunata.malha_tambor(1.1 - k * 0.3, k).commit(null, tmat)
		var m := P.inst(escombros_no, tb, Vector3(-1.0 + k * 1.8, 0.4, 0.3 - k * 0.6), 0.8 + k, 1.5)
		m.rotation.x = PI * 0.5
	obstaculos["escombros"] = [D.ESCOMBROS["p"], float(D.ESCOMBROS["r"])]

func montar_parede_segredo() -> void:
	# ---- a parede rachada do segredo (v4: alvenaria de blocos em junta corrida, pilastras, entulho no pé e uma fenda
	# em zigue-zague que vaza luz fria e pulsa quando um herói chega perto: a dica de que ela cede)
	parede_no = Node3D.new(); parede_no.name = "parede_segredo"
	no_de("ruina").add_child(parede_no)
	var pw := Vector3(D.PAREDE_SEGREDO["p"].x, ter.h(D.PAREDE_SEGREDO["p"]), D.PAREDE_SEGREDO["p"].y)
	parede_no.position = pw
	parede_no.rotation.y = atan2(D.CAMINHOS[5]["pts"][1].x - D.CAMINHOS[5]["pts"][0].x, D.CAMINHOS[5]["pts"][1].y - D.CAMINHOS[5]["pts"][0].y)
	parede_def = Colunata.planejar_parede()
	parede_mat = P.mat_para("mini", {"lavagem": 0.9, "tex_k": 1.0, "tex_esc": 0.45})
	var alv := MeshInstance3D.new(); alv.name = "alvenaria"
	alv.mesh = Colunata.malha_blocos(parede_def["blocos"])          # inteira: 1 malha (os pedaços só nascem ao quebrar)
	alv.material_override = parede_mat
	alv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pc else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parede_no.add_child(alv)
	fenda_mat = P.mat_para("emis", {"energia": 1.2})
	var fd := MeshInstance3D.new(); fd.name = "fenda"
	fd.mesh = Colunata.malha_fenda(parede_def)
	fd.material_override = fenda_mat
	fd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parede_no.add_child(fd)
	# pilastras e entulho num nó irmão: ficam de pé quando a parede cai
	var mold := MeshInstance3D.new(); mold.name = "parede_moldura"
	mold.mesh = Colunata.malha_moldura(parede_def)
	mold.material_override = parede_mat
	mold.cast_shadow = alv.cast_shadow
	no_de("ruina").add_child(mold)
	mold.transform = parede_no.transform
	var hal := P.luz_cartao(parede_no, Vector3(0.1, 1.0, 0.45), Color(0.5, 0.8, 1.0), 1.6, 0.5)
	hal.name = "halo"
	var hal2 := P.luz_cartao(parede_no, Vector3(0.1, 1.0, -0.45), Color(0.5, 0.8, 1.0), 1.4, 0.35)
	hal2.name = "halo2"
	obstaculos["parede_segredo"] = [D.PAREDE_SEGREDO["p"], float(D.PAREDE_SEGREDO["r"])]
	var pil := {}
	for lado in [-1.0, 1.0]:
		var q: Vector3 = parede_no.transform * Vector3(lado * (float(parede_def["larg"]) * 0.5 + 0.3), 0, 0)
		obstaculos["pilastra_%d" % int(lado)] = [Vector2(q.x, q.z), 0.4]
		pil[lado] = Vector2(q.x, q.z)
	# entulho ao norte da pilastra (+1): fecha a faixa estreita na beira do abismo por onde se contornava a parede
	# e se abria o baú do nicho sem quebrá-la; fica depois que a parede cai (o caminho do segredo passa longe dele)
	var en := Vector2(-38.9, -41.6)
	obstaculos["parede_segredo_n"] = [en, 1.2]
	var re := RandomNumberGenerator.new(); re.seed = 4242          # rng próprio: não muda o sorteio do resto da fase
	var postas := 0
	for k in 30:
		if postas >= 6:
			break
		# 2 pedras na emenda com a pilastra, o resto espalhado no disco do colisor (só onde há chão)
		var q2: Vector2 = (pil[1.0] as Vector2).lerp(en, 0.45 + 0.25 * k) if k < 2 else en + Vector2.from_angle(re.randf() * TAU) * re.randf_range(0.0, 0.85)
		if ter.d_andavel(q2) > 0.15:
			continue
		P.inst(no_de("ruina"), P.malha("rocha%d" % (postas % 2), {"esc": 1.2, "curv_k": 3.0, "tom": 0.75, "tex_esc": 0.26}),
			Vector3(q2.x, altura(Vector3(q2.x, 0, q2.y)) - 0.1, q2.y), re.randf() * TAU, re.randf_range(0.38, 0.58), pc)
		postas += 1

func montar_ponte_e_ninho() -> void:
	# v4: dividida em ponte e ninho
	montar_ponte()
	montar_ninho()

func montar_ponte() -> void:
	var pai := no_de("ninho")
	var pts: Array = D.CAMINHOS[3]["pts"]
	var seg := P.malha("ponte_seg", {"madeira_k": 1.0, "madeira_eixo": 2.0}, "mini")   # v4: veio de madeira nas tábuas
	var its := []
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]
		var L := (b - a).length()
		var n := int(ceil(L / 2.0))
		for k in n:
			var u := (k + 0.5) / n
			var p := a.lerp(b, u)
			var yaw := atan2(-(b - a).y, (b - a).x)
			var sag := -0.25 * sin(PI * (float(i) + u) / (pts.size() - 1))
			var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(L / n / 2.0, 1, 1)), Vector3(p.x, 0.02 + sag, p.y))
			its.append(xf)
	P.multi(pai, seg, its, 1.0, pc)
	# postes de cabeceira com lanterna nas duas pontas da ponte
	var poste := P.malha("poste2", {}, "mini")
	for q in [pts[0] + Vector2(-0.6, 1.6), pts[-1] + Vector2(0.2, 1.8)]:
		var pos := Vector3(q.x, ter.h(q), q.y)
		P.inst(pai, poste, pos, 0.4)
		var lp := pos + Basis(Vector3.UP, 0.4) * Vector3(0.33, 1.36, 0.0)
		P.luz_cartao(pai, lp, Color(1.0, 0.62, 0.25), 1.2, 0.9 if pc else 0.65)
		luzes_lq.append(lp)

func montar_ninho() -> void:
	var pai := no_de("ninho")
	# o ninho do Carrasco (v4: procedural, fase/ninho_proc.gd) e o berço com o Badalo
	var ninho: Dictionary = NinhoProc.construir(pai, ter, D.NINHO_C, pc)
	obstaculos.merge(ninho["obstaculos"])
	var bp := Vector3(D.PESADO["p"].x, ter.h(D.PESADO["p"]), D.PESADO["p"].y)
	P.inst(pai, P.malha("berco", {}, "mini"), bp, 0.2, 1.0, pc)
	obstaculos["berco"] = [D.PESADO["p"], 0.75]
	var rel := Node3D.new(); rel.name = "badalo"
	pai.add_child(rel)
	rel.position = bp + Vector3(0, 0.64, 0)
	P.inst(rel, P.malha("reliquia", {}, "mini"), Vector3.ZERO, 0.0, 1.0, pc)
	var hal := P.luz_cartao(rel, Vector3(0, 0.35, 0), Color(1.0, 0.75, 0.35), 2.6, 0.8)
	hal.name = "halo"
	pesado["no"] = rel
	pesado["pos"] = rel.position
	# feixe de luz sobre o berço (marco: dá para ver da poça)
	var fx := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.6; cm.bottom_radius = 1.4; cm.height = 18.0; cm.cap_top = false; cm.cap_bottom = false
	fx.mesh = cm
	var fm := ShaderMaterial.new(); fm.shader = P.sh("feixe")
	fm.set_shader_parameter("forca", 0.08 if pc else 0.05)
	fm.set_shader_parameter("cor", Color(1.0, 0.72, 0.38))
	fm.set_shader_parameter("y0", -1.0); fm.set_shader_parameter("y1", 18.0)
	fx.material_override = fm
	fx.position = bp + Vector3(0, 9.0, 0)
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.name = "feixe_badalo"
	pai.add_child(fx)

# ================================================================== v4: frente ninho/água/pouso/composição
# (funções desta frente: ninho procedural, composição das bordas, acampamento do Pouso, Mata e Trilha)
const NinhoProc = preload("res://fase/ninho_proc.gd")
const Acampamento = preload("res://fase/acampamento.gd")
const Composicao = preload("res://fase/composicao.gd")
const Interativos = preload("res://fase/interativos.gd")
# v4: o cenário fere (estalactite que cai na luta da Poça): a frente de combate aplica em quem estiver no raio
# (heróis: dano; inimigos: dano x 3)
signal perigo_ambiente(pos: Vector3, raio: float, dano: float)
var fogo_mat: ShaderMaterial        # a chama da fogueira do Pouso (o tempo anda em _poca_passo)
var interativos = null              # urnas quebráveis e estalactites (fase/interativos.gd)
var _ocupa_grade := {}              # célula de 2 m -> [[centro, raio]]: onde a vegetação não nasce (esta frente)

func _ocupar(c: Vector2, r: float) -> void:
	for gx in range(floori((c.x - r) / 2.0), floori((c.x + r) / 2.0) + 1):
		for gz in range(floori((c.y - r) / 2.0), floori((c.y + r) / 2.0) + 1):
			var k := Vector2i(gx, gz)
			if not _ocupa_grade.has(k):
				_ocupa_grade[k] = []
			_ocupa_grade[k].append([c, r])

func _ocupado_frente_ninho(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	if NinhoProc.no_anel(q - D.NINHO_C):
		return true
	for o in _ocupa_grade.get(Vector2i(floori(q.x / 2.0), floori(q.y / 2.0)), []):
		if q.distance_squared_to(o[0]) < float(o[1]) * float(o[1]):
			return true
	return false

# pré-passo (antes de montar_espalho): peças da composição nas categorias que já existem (sem chamada nova)
func _prepasso_composicao() -> void:
	var t0 := Time.get_ticks_usec()
	# o espalho vem do cache (um Resource que pode seguir vivo de uma corrida anterior): copia antes de acrescentar
	var E: Dictionary = ter.espalho.duplicate()
	for cat in E:
		E[cat] = (E[cat] as Array).duplicate()
	ter.espalho = E
	for o in Acampamento.ocupado():
		_ocupar(o[0], o[1])
	for o in Composicao.enriquecer(ter, ter.espalho):
		_ocupar(o[0], o[1])
	print("FASE v4 pré-passo da composição em %d ms" % ((Time.get_ticks_usec() - t0) / 1000))

# montagem das peças novas da composição (cristais, estalagmites, Mata e Trilha); chamada de construir()
func montar_composicao() -> void:
	var t0 := Time.get_ticks_usec()
	var r: Dictionary = Composicao.montar(self, ter, pc)
	interativos = Interativos.new()
	obstaculos.merge(interativos.montar(self, ter, pc))
	print("FASE v4 composição (cristais, estalagmites, Mata e Trilha, interativos) em %d ms" % ((Time.get_ticks_usec() - t0) / 1000))
	obstaculos.merge(r.get("obstaculos", {}))
	pocas_frias.append_array(r.get("pocas_frias", []))

# profundidade da poça assada numa textura R8 (0,15 m por texel): v = 0,25 + prof/0,8 x 0,75, com sinal (acima
# da água fica abaixo de 0,25), assim a interpolação acha a linha d'água no lugar certo
func _tex_profundidade(ret: Rect2, y_agua: float) -> ImageTexture:
	var w := 112; var hh := 76
	var img := Image.create(w, hh, false, Image.FORMAT_R8)
	for j in hh:
		for i in w:
			var p := ret.position + Vector2((i + 0.5) / w * ret.size.x, (j + 0.5) / hh * ret.size.y)
			var prof := y_agua - ter.h(p)
			img.set_pixel(i, j, Color(clampf(0.25 + prof / 0.8 * 0.75, 0.0, 1.0), 0, 0))
	return ImageTexture.create_from_image(img)

func montar_baus_sacos_placas() -> void:
	# v4: dividida em baús, sacos e placas
	montar_baus()
	montar_sacos()
	montar_placas()

func montar_baus() -> void:
	for b in D.BAUS:
		var pai := no_de(b["area"])
		var no := Node3D.new(); no.name = b["id"]
		pai.add_child(no)
		var p2: Vector2 = b["p"]
		no.position = Vector3(p2.x, ter.h(p2), p2.y)
		no.rotation.y = float(b["yaw"])
		var tp: String = b["tipo"]
		# v4 (props): veio de madeira nos baús de tábua, pedra lavrada no cofre; todos assentados no chão (contato)
		var ex := {"contato": 1.0, "madeira_k": 1.0} if tp != "trancado" else {"contato": 1.0, "tex_k": 1.0, "tex_esc": 0.6}
		if tp == "trancado":
			no.position.y += 0.25          # o cofre fica em cima do estrado (montar_colunata)
		P.inst(no, P.malha("bau_" + tp, ex), Vector3.ZERO, 0.0, 1.0, pc)
		var dims := {"comum": [0.31, 0.46], "raro": [0.34, 0.5], "trancado": [0.4, 0.56]}
		var dd: Array = dims[tp]
		var tampa := Node3D.new(); tampa.name = "tampa"
		no.add_child(tampa)
		tampa.position = Vector3(0, float(dd[1]) + (0.12 if tp == "trancado" else 0.0), -float(dd[0]))
		var ex_t := ex.duplicate(); ex_t.erase("contato")     # a tampa não encosta no chão
		P.inst(tampa, P.malha("bau_" + tp + "_tampa", ex_t), Vector3.ZERO, 0.0, 1.0, pc)
		var cor: Color = {"comum": Color(1.0, 0.75, 0.4), "raro": Color(0.55, 0.8, 1.0), "trancado": Color(0.4, 0.95, 0.9)}[tp]
		var hal := P.luz_cartao(no, Vector3(0, 0.45, 0.2), cor, 2.2 if tp != "comum" else 1.6, 0.55)
		hal.name = "halo"
		var trancado: bool = b.has("placas")
		var visivel: bool = not b.has("apos")
		no.visible = visivel
		baus[b["id"]] = {"def": b, "no": no, "tampa": tampa, "aberto": false, "trancado": trancado, "visivel": visivel, "ofertas": [], "t_abre": -1.0}
		if visivel:
			obstaculos[b["id"]] = [p2, 0.6]
		if trancado:
			_correntes(no)
			# o estrado: um círculo só (convexo, ninguém fica preso), puxado para trás: pela frente o herói ainda
			# encosta a ~0,95 m do cofre para abrir
			obstaculos[b["id"]] = [p2 + Vector2(0.0, -0.35).rotated(-float(b["yaw"])), 0.95]

func montar_sacos() -> void:
	var saco := P.malha("saco_ouro", {}, "mini")
	for s in D.SACOS:
		var pai := no_de(s["area"])
		var p2: Vector2 = s["p"]
		var no := P.inst(pai, saco, Vector3(p2.x, ter.h(p2), p2.y), rng.randf() * TAU, 1.0)
		var hal := P.luz_cartao(no, Vector3(0, 0.25, 0), Color(1.0, 0.8, 0.4), 0.9, 0.45)
		sacos[s["id"]] = {"def": s, "no": no, "pego": false}

func montar_placas() -> void:
	# v4 (props): placas de runa redondas (aro de pedra com 4 dentes, disco com a runa entalhada que acende) e as
	# canaletas que levam a luz de cada placa até o cofre
	var mat := P.mat_para("mini", {"lavagem": 0.85, "tex_k": 1.0, "tex_esc": 0.5})
	var pb := Colunata.malha_placa_base()
	pb.surface_set_material(0, mat)
	var pt := Colunata.malha_placa_topo()
	pt.surface_set_material(0, mat)
	var qr := Colunata.malha_runa()
	var celulas := [Vector2(2, 0), Vector2(2, 2)]
	var i := 0
	for pl in D.PLACAS:
		var pai := no_de("ruina")
		var p2: Vector2 = pl["p"]
		var no := P.inst(pai, pb, Vector3(p2.x, ter.h(p2), p2.y), Pavimento.GIRO, 1.0)
		var topo := P.inst(no, pt, Vector3(0, 0.15, 0), 0.0, 1.0)
		var rm := ShaderMaterial.new(); rm.shader = P.sh("runa_fluxo")
		rm.set_shader_parameter("modo", 1.0)
		rm.set_shader_parameter("tex_runa", P.tex_cen("runa"))
		rm.set_shader_parameter("celula", celulas[i % 2])
		rm.set_shader_parameter("base", 0.12)
		var rq := P.inst(topo, qr, Vector3.ZERO, 0.0, 1.0)
		rq.material_override = rm
		var hal := P.luz_cartao(no, Vector3(0, 0.3, 0), Color(0.4, 0.95, 0.9), 1.8, 0.0)
		hal.name = "halo"
		placas[pl["id"]] = {"def": pl, "no": no, "topo": topo, "ate": -1.0, "afundada": false, "k": 0.0, "runa": rm, "canal": i, "fluxo": 0.0}
		i += 1
	# canaletas: a fita de luz no fundo dos sulcos (1 chamada para as duas)
	canal_mat = ShaderMaterial.new(); canal_mat.shader = P.sh("runa_fluxo")
	var cm := MeshInstance3D.new(); cm.name = "canaletas"
	cm.mesh = pavimento.malha_canais()
	cm.material_override = canal_mat
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no_de("ruina").add_child(cm)

# ================================================================== v4 (props): Ruína de pedra (piso, colunata, cofre)
const Pavimento = preload("res://fase/pavimento.gd")
const Colunata = preload("res://fase/colunata.gd")
const Geo = preload("res://fase/geo.gd")
var pavimento: Pavimento
var colunata: Colunata
var parede_def := {}
var parede_mat: ShaderMaterial
var fenda_mat: ShaderMaterial
var canal_mat: ShaderMaterial
var correntes: Array = []            # MultiMeshInstance3D das correntes do cofre (caem ao destrancar)
var chamas_mat: ShaderMaterial
var _malha_elo: ArrayMesh

# onde não entra laje além das colunas: placas, estrado do cofre, sacos, postes, parede do segredo
func _reservas_ruina() -> Array:
	var r := []
	for pl in D.PLACAS:
		r.append([pl["p"], 0.95, true])
	for b in D.BAUS:
		if b["area"] == "ruina" and b.has("placas"):
			r.append([b["p"], 1.4, true])
	for sc in D.SACOS:
		if sc["area"] == "ruina":
			r.append([sc["p"], 0.55, false])
	for it in ter.espalho.get("poste", []):
		if area_nome(int(it[5])) == "ruina":
			r.append([Vector2(it[0], it[2]), 0.35, false])
	r.append([D.PAREDE_SEGREDO["p"], 2.2, false])
	return r

func montar_pavimento() -> void:
	var mi := MeshInstance3D.new(); mi.name = "pavimento"
	mi.mesh = pavimento.malha()
	mi.material_override = P.mat_para("mini", {"lavagem": 0.92, "tex_k": 1.0, "tex_esc": 0.45, "aresta": 0.85})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no_de("ruina").add_child(mi)
	# o chão por baixo: dentro da praça só aparece pelas juntas e buracos (terra escura e úmida, sem laje pintada)
	if mat_chao:
		mat_chao.set_shader_parameter("praca", Vector4(Pavimento.RC.x, Pavimento.RC.y, Pavimento.RAIOS.x, Pavimento.RAIOS.y))

func montar_colunata() -> void:
	var m := Geo.Malha.new()
	colunata.preencher(m)
	# o estrado do cofre (2 degraus) com velas nos cantos entra na mesma malha
	var chamas := []
	for b in D.BAUS:
		if b["area"] == "ruina" and b.has("placas"):
			var p2: Vector2 = b["p"]
			var xf := Transform3D(Basis(Vector3.UP, float(b["yaw"])), Vector3(p2.x, ter.h(p2), p2.y))
			chamas = Colunata.estrado(m, xf)
	var mi := MeshInstance3D.new(); mi.name = "colunata"
	mi.mesh = m.commit()
	mi.material_override = P.mat_para("mini", {"lavagem": 0.85, "tex_k": 1.0, "tex_esc": 0.35, "oclui": 1.0})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pc else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no_de("ruina").add_child(mi)
	for o in colunata.obst:
		obstaculos[o[0]] = [o[1], float(o[2])]
	if not chamas.is_empty():
		chamas_mat = P.mat_para("emis", {"energia": 1.5})
		var ch := MeshInstance3D.new(); ch.name = "chamas"
		ch.mesh = Colunata.malha_chamas(chamas)
		ch.material_override = chamas_mat
		ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no_de("ruina").add_child(ch)
		var hp := []
		for c in chamas:
			hp.append(c + Vector3(0, 0.02, 0))
		P.halos(no_de("ruina"), hp, Color(1.0, 0.66, 0.3), 0.3, 0.42 if pc else 0.34)
		# uma poça de luz quente pintada atrás do estrado (as velas acendem o pórtico; o herói ilumina a frente)
		var cc := Vector3.ZERO
		for c in chamas:
			cc += c
		luzes_lq.append(cc / chamas.size() + Vector3(0, 0.0, -1.1))

# correntes cruzadas sobre a tampa do cofre (caem quando as duas placas destrancam)
func _correntes(no: Node3D) -> void:
	if _malha_elo == null:
		_malha_elo = Geo.elo(0.05, 0.013).commit(null, P.mat_para("metal", {"tom": 0.9}))
	correntes = []
	for lado in [-1.0, 1.0]:
		var a := Vector3(-0.8 * lado, 0.03, 0.46)
		var b := Vector3(-0.52 * lado, 0.95 + 0.03 * lado, 0.34)
		var c := Vector3(0.52 * lado, 0.95 + 0.03 * lado, -0.34)
		var d := Vector3(0.8 * lado, 0.03, -0.46)
		var its := Geo.pontos_corrente(a, b, 0.02) + Geo.pontos_corrente(b, c, 0.01) + Geo.pontos_corrente(c, d, 0.02)
		var nc := Node3D.new(); nc.name = "corrente"
		no.add_child(nc)
		P.multi(nc, _malha_elo, its)
		correntes.append(nc)

# a fenda da parede do segredo respira e acende quando um herói chega perto (de 4 m a 1,5 m)
func _parede_passo(_dt: float) -> void:
	if segredo_aberto_ or fenda_mat == null or parede_no == null:
		return
	var perto := 0.0
	for hr in herois:
		var d := (Vector2(hr.global_position.x, hr.global_position.z) - D.PAREDE_SEGREDO["p"]).length()
		perto = maxf(perto, smoothstep(4.5, 1.5, d))
	var resp := 0.5 + 0.5 * sin(t * (1.6 + 3.0 * perto))
	fenda_mat.set_shader_parameter("energia", lerpf(0.9, 2.4, perto) * (0.8 + 0.2 * resp))
	var hal: MeshInstance3D = parede_no.get_node_or_null("halo")
	if hal:
		hal.material_override.set_shader_parameter("forca", lerpf(0.4, 0.95, perto) * (0.85 + 0.15 * resp))

func _cofre_livre() -> bool:
	for bid in baus:
		var b: Dictionary = baus[bid]
		if b["def"].has("placas"):
			return not b["trancado"]
	return false

# as correntes do cofre se soltam quando a luz das canaletas chega: escorregam para os lados e somem no estrado
func _soltar_correntes() -> void:
	var k := 0
	for nc in correntes:
		var lado := -1.0 if k == 0 else 1.0
		k += 1
		var p0: Vector3 = nc.position
		_anima(nc, 1.5, func(u: float, n: Node3D):
			var w := clampf((u * 1.5 - 0.55) / 0.95, 0.0, 1.0)
			n.position = p0 + Vector3(0.35 * lado * w, -0.9 * w * w, 0.25 * w)
			n.rotation = Vector3(0.5 * w, 0.0, 0.8 * lado * w)
			if u >= 1.0: n.visible = false)
	if chamas_mat:
		_anima(self, 1.2, func(u: float, _n: Node3D): chamas_mat.set_shader_parameter("energia", 1.5 + 1.5 * sin(u * PI)))

# selo de arena: 5 espinhos de pedra facetados em arco atravessando a saída, com faixas magenta acesas, e um véu
# magenta entre eles (shader veu_selo). Sobem com mola; na saída afundam esfarelando.
func _malha_selo(base: Vector3, giro: float) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = int(absf(base.x * 13.0 + base.z * 7.0))
	var pedra := Geo.Malha.new()
	var faixa := Geo.Malha.new()
	var b := Basis(Vector3.UP, giro)
	for k in 5:
		var x := -2.2 + 1.1 * k + r.randf_range(-0.12, 0.12)
		var z := 0.4 * (1.0 - pow(x / 2.2, 2.0))
		var w := base + b * Vector3(x, 0, z)
		var pw := Vector2(w.x, w.z)
		if ter.d_andavel(pw) > 0.15:
			continue
		var y := ter.h(pw) - base.y - 0.15
		var h := r.randf_range(1.6, 2.4) * (1.0 if k != 2 else 1.12)
		var r0 := r.randf_range(0.32, 0.44)
		var incl := Vector2(r.randf_range(-0.14, 0.14), 0.12 + r.randf_range(0.0, 0.14))
		var xf := Transform3D(b, b * Vector3(x, y, z))
		# lasca de pedra escura e torta (5 faces, anéis lascados), brotada do chão
		Geo.cone(pedra, xf, r0, h, 5, 3, Color(0.1, 0.095, 0.1), r, {"lasca": 0.26, "torcao": 0.7, "inclina": incl, "luz_k": 0.3})
		# uma faixa de runa acesa (anel fino um pouco por fora da pedra)
		var fy := r.randf_range(0.3, 0.42)
		var rr := r0 * pow(1.0 - fy, 0.85) * 1.22
		var c := Vector3(incl.x * fy * h, fy * h, incl.y * fy * h)
		Geo.torno(faixa, xf.translated_local(c), [[rr, -0.025, 1.0, 0.0], [rr * 0.96, 0.025, 1.0, 0.0]], Color(0.94, 0.24, 0.62), {"lados": 5, "a0": 0.3, "luz_k": 0.0})
	var m := pedra.commit(null, P.mat_para("mini", {"lavagem": 0.8, "tex_k": 1.0, "tex_esc": 0.5, "tom": 0.85}))
	faixa.commit(m, P.mat_para("emis", {"energia": 1.6}))
	return m

func montar_clima() -> void:
	# névoa baixa que rasteja (1 cartão que acompanha o foco) e lâminas sobre o abismo (profundidade)
	nevoa_baixa = MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(60, 40)
	nevoa_baixa.mesh = q
	var m := ShaderMaterial.new(); m.shader = P.sh("nevoa_baixa")
	m.set_shader_parameter("densidade", 0.26 if pc else 0.2)
	m.set_shader_parameter("escala", 0.25)
	m.set_shader_parameter("prof_suave", 1.0 if pc else 0.0)
	m.set_shader_parameter("cor", Vector3(0.15, 0.19, 0.24) if pc else Vector3(0.13, 0.17, 0.22))
	nevoa_baixa.material_override = m
	nevoa_baixa.rotation_degrees.x = -90.0
	nevoa_baixa.position = Vector3(0, 0.15, 0)
	nevoa_baixa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nevoa_baixa)
	var defs := [[Vector3(0, -9.0, -28.0), Vector2(150, 110), 0.42, 0.05], [Vector3(0, -21.0, -28.0), Vector2(170, 130), 0.55, 0.03]]
	for d in defs:
		P.cartao_nevoa(self, d[0], d[1], d[2], d[3])
	# vagalumes e esporos-luz na mata e na volta
	var vg := []
	var E: Dictionary = ter.espalho
	var alta: Array = grama.pontos_alta()
	for i in range(0, alta.size(), maxi(1, alta.size() / (40 if pc else 22))):
		vg.append([alta[i][0] + Vector3(0, rng.randf_range(0.3, 1.4), 0), alta[i][1]])
	for cat in ["cogu0", "cogu1"]:
		var L: Array = E.get(cat, [])
		for i in range(0, L.size(), maxi(1, L.size() / (40 if pc else 22))):
			var it: Array = L[i]
			var an := area_nome(int(it[5]))
			vg.append([Vector3(it[0], it[1] + rng.randf_range(0.3, 1.4), it[2]), an])
	var por := {}
	for v in vg:
		if not por.has(v[1]):
			por[v[1]] = []
		por[v[1]].append(v[0])
	for an in por:
		P.cartoes(no_de(an), "vagalume", por[an], {"cor": Vector3(0.6, 1.0, 0.75) if an != "ruina" else Vector3(0.85, 1.0, 0.45), "forca": 0.8, "tam": 0.06, "raio": 1.3, "piscar": 1.0})
	# morcegos no alto do abismo
	var mb := []
	while mb.size() < 7:
		var qb := Vector2(rng.randf_range(-40, 55), rng.randf_range(-62.0, 8.0))
		if ter.d_andavel(qb) < 5.0:
			continue
		var o := Vector3(qb.x, rng.randf_range(-5.0, 1.5), qb.y)
		var k := mb.size()
		mb.append([o, rng.randf_range(1.8, 3.0), Vector3(1.0 if k % 2 == 0 else -1.0, 0, rng.randf_range(-0.3, 0.3)).normalized()])
	var bt := P.malha("morcego", {"tipo": 1, "cor": Vector3(0.012, 0.012, 0.016), "vao": 46.0})
	var its := []
	for e in mb:
		var dv: Vector3 = e[2]
		its.append(Transform3D(Basis(dv, Vector3.UP, dv.cross(Vector3.UP)).scaled(Vector3.ONE * float(e[1])), e[0]))
	P.multi(self, bt, its)

# ================================================================== API de consulta (combate, câmera, HUD)
func altura(p: Vector3) -> float:
	var y := ter.h(Vector2(p.x, p.z))
	# na ponte o chão é a tábua
	var c: Dictionary = D.CAMINHOS[3]
	if Terreno.sd_poli(Vector2(p.x, p.z), c["pts"]) < float(c["r"]) + 0.3:
		y = maxf(y, 0.0)
	# v4: sobre o piso de lajes da Ruína o chão é a pedra
	if pavimento != null and Pavimento.k_praca(Vector2(p.x, p.z)) < 1.3:
		y += pavimento.elevacao(p)
	return y

func andavel(p: Vector3, raio := 0.0) -> bool:
	var q := Vector2(p.x, p.z)
	if ter.d_andavel(q) > -raio:
		return false
	for k in obstaculos:
		var o: Array = obstaculos[k]
		if (q - o[0]).length() < float(o[1]) + raio:
			return false
	return true

# move de 'de' para 'para' deslizando pela beira e pelos obstáculos (colisão do herói e dos inimigos)
func limitar(de: Vector3, para: Vector3, raio := 0.35) -> Vector3:
	var q := Vector2(para.x, para.z)
	# v4: são ~100 obstáculos e isto roda 20-30 vezes por quadro; uma passada barata separa os que q pode alcançar
	# (o passo de 'de' a 'para', o raio e 2 m de folga para o empurrão da beira) e as 3 iterações só olham esses
	var folga := absf(para.x - de.x) + absf(para.z - de.z) + raio + 2.0
	var perto: Array = []
	for o in obstaculos.values():
		var c: Vector2 = o[0]
		var m := float(o[1]) + folga
		if absf(c.x - q.x) < m and absf(c.y - q.y) < m:
			perto.append(o)
	for it in 3:
		var d := ter.d_andavel(q) + raio
		if d > 0.0:
			var g := ter.grad(q)
			if g == Vector2.ZERO:
				q = Vector2(de.x, de.z); break
			q -= g * (d + 0.01)
		for o: Array in perto:
			var v: Vector2 = q - o[0]
			var L := v.length()
			var r := float(o[1]) + raio
			if L < r:
				q = o[0] + (v / maxf(L, 1e-4)) * r if L > 1e-4 else Vector2(de.x, de.z)
	if ter.d_andavel(q) + raio > 0.25:
		q = Vector2(de.x, de.z)
	return Vector3(q.x, altura(Vector3(q.x, 0, q.y)), q.y)

func na_agua(p: Vector3) -> bool:
	return ((Vector2(p.x, p.z) - D.POCA_AGUA["c"]) / D.POCA_AGUA["r"]).length() < 1.0

func area_em(p: Vector3) -> String:
	if ter.d_andavel(Vector2(p.x, p.z)) > 1.5:
		return ""
	return area_nome(ter.area_de(Vector2(p.x, p.z)))

# ------------------------------------------------------------------ a poça e as reações de matéria (Gelo, Raio)
# Gelo + Água: a poça congela por 'segundos' (chão escorregadio; quem está dentro fica preso — a frente de combate
# consulta poca_congelada() / na_agua()). Gelo + Raio em inimigo congelado = estilhaçar é do combate.
func congelar_poca(segundos := 6.0) -> void:
	poca["gelo_ate"] = t + segundos
	var gl: Node3D = no_de("poca").get_node("gelo")
	gl.visible = true
	_som("gelo_chao", gl.global_position)

func poca_congelada() -> bool:
	return float(poca["gelo_k"]) > 0.5

# Raio na água: a Corrente (o shader da poça acende as linhas elétricas); forca 0..1, decai sozinha
func eletrificar_poca(forca := 1.0, origem = null) -> void:
	poca["corrente"] = clampf(forca, 0.0, 1.0)
	poca["corrente_t"] = 0.0
	if origem != null:
		agua_mat.set_shader_parameter("corrente_o", origem)

func _poca_passo(dt: float) -> void:
	var alvo := 1.0 if t < float(poca["gelo_ate"]) else 0.0
	poca["gelo_k"] = move_toward(float(poca["gelo_k"]), alvo, dt * (2.5 if alvo > 0.5 else 0.6))
	gelo_mat.set_shader_parameter("k", poca["gelo_k"]); gelo_mat.set_shader_parameter("tempo", t)
	if float(poca["gelo_k"]) <= 0.0:
		var gl: Node3D = no_de("poca").get_node_or_null("gelo")
		if gl: gl.visible = false
	poca["corrente"] = maxf(float(poca["corrente"]) - dt * 1.2, 0.0)
	agua_mat.set_shader_parameter("corrente", poca["corrente"])
	poca["corrente_t"] = float(poca["corrente_t"]) + dt * 60.0
	agua_mat.set_shader_parameter("corrente_t", poca["corrente_t"])
	if fogo_mat:
		fogo_mat.set_shader_parameter("tempo", t)
	if interativos != null and fase == "exploracao":
		interativos.passo(dt)

func mult_velocidade(heroi) -> float:
	return float(D.PESADO["lento"]) if pesado["portador"] == heroi and heroi != null else 1.0

func ponto_inicio(i: int) -> Vector3:
	var c := D.CORDA + Vector2(-1.6 + 1.1 * i, 2.2 + 0.25 * absf(i - 1.5))
	return Vector3(c.x, ter.h(c), c.y)

# pontos de entrada dos inimigos de um encontro (tipos e quantidades) — para a integração inspecionar
func spawns_de(encontro_id: String) -> Dictionary:
	for e in D.ENCONTROS:
		if e["id"] == encontro_id:
			var pts := []
			for s in e["spawns"]:
				pts.append(Vector3(s.x, ter.h(s), s.y))
			return {"ondas": e["ondas"], "pontos": pts, "surge": e.get("surge", false), "arena": e.get("arena", false), "area": e["area"]}
	return {}

func lista_baus() -> Array:
	var r := []
	for id in baus:
		var b: Dictionary = baus[id]
		var d: Dictionary = b["def"]
		r.append({"id": id, "tipo": d["tipo"], "pos": b["no"].global_position, "area": d["area"], "fonte": d["fonte"],
			"garante": d.get("garante", ""), "aberto": b["aberto"], "trancado": b["trancado"], "visivel": b["visivel"],
			"solta": "escolha 1 de 3 relíquias" + (" (Prata garantida)" if d.get("garante", "") == "prata" else "")})
	return r

func objetivo() -> Dictionary:
	# o que a trilha pede agora (o HUD mostra a seta e o texto)
	if fase == "subida" or fase == "extraindo":
		return {"texto": "Leve o Badalo até a corda", "pos": Vector3(D.CORDA.x, 0, D.CORDA.y)}
	if pesado["estado"] == "berco":
		if encontros["ninho_carrasco"]["st"] != "feito" and areas_visitadas.has("poca"):
			return {"texto": "Atravesse a ponte até o ninho", "pos": Vector3(D.NINHO_C.x, 0, D.NINHO_C.y)}
		for an in ["mata", "ruina", "poca", "ninho"]:
			if not areas_visitadas.has(an):
				var c: Vector2 = D.AREAS[an]["c"]
				return {"texto": "Explore: " + D.AREAS[an]["nome"], "pos": Vector3(c.x, 0, c.y)}
		return {"texto": "Pegue o Badalo de Thessimor", "pos": pesado["pos"]}
	return {"texto": "Leve o Badalo até a corda", "pos": Vector3(D.CORDA.x, 0, D.CORDA.y)}

# ================================================================== câmera (segue com limites por área)
func limites_camera(area_id: String) -> Rect2:
	var A: Dictionary = D.AREAS.get(area_id, D.AREAS["pouso"])
	var c: Vector2 = A["c"]; var r: Vector2 = A["r"]
	return Rect2(c - r * 0.75, r * 1.5)

# devolve a mira da câmera (foco) presa aos limites da área atual, com transição suave entre áreas e caminhos
func camera_mira(foco: Vector3, dt := 1.0 / 60.0) -> Vector3:
	var an := area_em(foco)
	if an == "":
		an = area_atual
	var alvo_lim := limites_camera(an)
	if cam_lim.size == Vector2.ZERO:
		cam_lim = alvo_lim
	var k := 1.0 - pow(0.02, dt)
	cam_lim = Rect2(cam_lim.position.lerp(alvo_lim.position, k), cam_lim.size.lerp(alvo_lim.size, k))
	# nos caminhos (fora da elipse) a câmera solta: o limite cresce até o foco
	var lim := cam_lim.expand(Vector2(foco.x, foco.z)) if ter.d_andavel(Vector2(foco.x, foco.z)) < 0.0 else cam_lim
	var q := Vector2(clampf(foco.x, lim.position.x, lim.end.x), clampf(foco.z, lim.position.y, lim.end.y))
	q = q.lerp(Vector2(foco.x, foco.z), 0.6)       # o herói nunca sai do quadro: o limite só puxa 40%
	return Vector3(q.x, foco.y, q.y)

# câmera de jogo padrão (3/4 de cima, como a demo): olho e mira
func camera_jogo(foco: Vector3, dt := 1.0 / 60.0, retrato := false) -> Transform3D:
	var mira := camera_mira(foco, dt) + Vector3(0, 0.55, 0)
	var dist := 10.5 if not retrato else 11.5
	var pitch := deg_to_rad(48.0)
	var olho := mira + Vector3(0, sin(pitch) * dist, cos(pitch) * dist)
	if cam_mira == Vector3.ZERO:
		cam_mira = mira
	cam_mira = cam_mira.lerp(mira, 1.0 - pow(0.004, dt))
	olho = cam_mira + Vector3(0, sin(pitch) * dist, cos(pitch) * dist)
	return Transform3D(Basis.looking_at(cam_mira - olho, Vector3.UP), olho)

# ================================================================== laço por quadro
# herois_: Array de Node3D (o primeiro é o do jogador). Chame 1x por quadro.
func atualizar(dt: float, herois_: Array) -> void:
	herois = herois_
	if lider == null and herois.size() > 0:
		lider = herois[0]
	t += dt
	_animas(dt)
	_luzes()
	grama.passo(dt, herois)
	if agua_mat:
		agua_mat.set_shader_parameter("tempo", t)
		_poca_passo(dt)
	match fase:
		"descida":
			_descida_passo(dt)
			return
		"extraindo":
			_extraindo_passo(dt)
			return
		"resultado":
			return
	if lider == null:
		return
	var lp: Vector3 = lider.global_position
	nevoa_baixa.position = Vector3(lp.x, ter.h(Vector2(lp.x, lp.z)) + 0.15, lp.z)
	# área atual e streaming
	var an := area_em(lp)
	if an != "" and an != area_atual:
		_entrar_area(an)
	# gatilhos de encontro (círculo; qualquer herói)
	for id in encontros:
		var e: Dictionary = encontros[id]
		if e["st"] != "espera":
			continue
		var g: Dictionary = e["def"]["gatilho"]
		if not g.has("p"):
			continue
		if e["def"].has("fase") and e["def"]["fase"] != fase:
			continue
		for hr in herois:
			if (Vector2(hr.global_position.x, hr.global_position.z) - g["p"]).length() < float(g["r"]):
				_iniciar_encontro(id)
				break
	_placas(dt)
	_sacos()
	_pesado_passo()
	if fase == "subida":
		_perseguicao(dt)
		for hr in herois:
			if (Vector2(hr.global_position.x, hr.global_position.z) - D.CORDA).length() < 4.5 and not cine.has("aviso_corda"):
				cine["aviso_corda"] = true
				chegou_na_corda.emit(hr)
				aviso.emit("Na corda! Segure no guincho para subir")
	# guincho: decai devagar se ninguém gira
	if fase == "subida" and guincho_k > 0.0:
		var alguem := false
		for hr in guincho_girando:
			if t - float(guincho_girando[hr]) < 0.15:
				alguem = true
		if not alguem:
			guincho_k = maxf(guincho_k - dt * 0.02, 0.0)

func _entrar_area(an: String) -> void:
	area_atual = an
	var primeira := not areas_visitadas.has(an)
	areas_visitadas[an] = true
	_streaming(an)
	entrou_area.emit(an, D.AREAS[an]["nome"])
	if primeira:
		aviso.emit(D.AREAS[an]["nome"])

func _streaming(an: String) -> void:
	# streaming: a área atual e as vizinhas ficam ligadas; as outras saem da árvore de render e de processo
	var lig := [an] + Array(D.AREAS[an]["viz"])
	for k in nos_area:
		var on: bool = k in lig
		var n: Node3D = nos_area[k]
		n.visible = on
		n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

func ligar_todas_areas() -> void:
	for k in nos_area:
		nos_area[k].visible = true

# planta/depuração: tira o corte por distância (LOD e streaming do chão) e a névoa baixa
func sem_corte_distancia(no: Node = self) -> void:
	for c in no.get_children():
		if c is GeometryInstance3D:
			c.visibility_range_end = 0.0
			c.visibility_range_begin = 0.0
		sem_corte_distancia(c)
	if no == self:
		nevoa_baixa.visible = false

func _luzes() -> void:
	# as 6 lanternas mais perto do foco viram poças de luz quente pintadas (lq4..lq9); as 4 colônias de
	# cogumelos mais perto, poças de luz fria (lb0..lb3)
	var foco: Vector3 = lider.global_position if lider != null else Vector3.ZERO
	if cine.has("foco"):
		foco = cine["foco"]
	var pf := pocas_frias.duplicate()
	pf.sort_custom(func(a, b): return Vector2(a.x - foco.x, a.z - foco.z).length_squared() < Vector2(b.x - foco.x, b.z - foco.z).length_squared())
	for i in 4:
		RenderingServer.global_shader_parameter_set("lb%d" % i, pf[i] if i < pf.size() else Vector4(0, -999, 0, 0))
	RenderingServer.global_shader_parameter_set("lb_cor", Vector4(0.16, 0.62, 0.66, 1.0))
	var ord := luzes_lq.duplicate()
	ord.sort_custom(func(a, b): return a.distance_squared_to(foco) < b.distance_squared_to(foco))
	for i in 6:
		if i < ord.size():
			var lp: Vector3 = ord[i]
			var tremor := 1.0 + 0.04 * sin(t * 11.0 + i * 2.1) + 0.03 * sin(t * 17.0 + i)
			RenderingServer.global_shader_parameter_set("lq%d" % (i + 4), Vector4(lp.x, lp.y, lp.z, 2.7 * tremor))
		else:
			RenderingServer.global_shader_parameter_set("lq%d" % (i + 4), Vector4(0, -999, 0, 0))
	RenderingServer.global_shader_parameter_set("rajada", _rajada(t))

# v4: a respiração do abismo na expedição: a cada ~10 s uma rajada sobe do lábio sul (o abismo) para o norte e
# atravessa os gramados com a crista clara (a mesma conta da Arena, mundo.gd rajada_em, na direção deste andar)
static func _rajada(tt: float) -> Vector4:
	var u := fmod(tt + 6.5, 10.0)
	var env := smoothstep(0.0, 1.1, u) * exp(-maxf(u - 1.1, 0.0) / 2.2)
	var u2 := fmod(tt + 1.5, 10.0)
	env = maxf(env, 0.35 * smoothstep(0.0, 0.8, u2) * exp(-maxf(u2 - 0.8, 0.0) / 1.4))
	var dir := Vector2(0.1, -1.0).rotated(0.3 * sin(tt * 0.13)).normalized()
	return Vector4(env, u, dir.x, dir.y)

# ------------------------------------------------------------------ encontros
func _iniciar_encontro(id: String) -> void:
	var e: Dictionary = encontros[id]
	e["st"] = "ativo"
	if e["def"].get("arena", false):
		_selar(id, true)
	_proxima_onda(id)

func _proxima_onda(id: String) -> void:
	var e: Dictionary = encontros[id]
	var def: Dictionary = e["def"]
	e["onda"] = int(e["onda"]) + 1
	if e["onda"] >= def["ondas"].size():
		e["st"] = "feito"
		_concluir_encontro(id)
		return
	var lista := []
	var sp: Array = def["spawns"]
	var k := 0
	for par in def["ondas"][e["onda"]]:
		for j in int(par[1]):
			var s: Vector2 = sp[k % sp.size()] + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
			var p3 := Vector3(s.x, ter.h(s), s.y)
			var alvo: Vector3 = lider.global_position if lider != null else p3
			lista.append({"tipo": par[0], "pos": p3, "yaw": atan2(alvo.x - p3.x, alvo.z - p3.z),
				"surge": def.get("surge", false) and par[0] == "afogado", "chefe": par[0] == def.get("chefe", "")})
			k += 1
	e["vivos"] = lista.size()
	e["total"] = int(e["total"]) + lista.size()
	if def["ondas"].size() > 1:
		aviso.emit("Onda %d de %d" % [e["onda"] + 1, def["ondas"].size()])
	encontro_iniciado.emit(id, e["onda"], lista)

# a frente de combate chama a cada inimigo derrotado (encontro_id vem no sinal encontro_iniciado; "perseguicao" na subida)
func registrar_abate(encontro_id: String, tipo := "") -> void:
	abates += 1
	abates_tipo[tipo] = int(abates_tipo.get(tipo, 0)) + 1
	if encontro_id == "perseguicao":
		persegue_vivos = maxi(persegue_vivos - 1, 0)
		return
	if not encontros.has(encontro_id):
		return
	var e: Dictionary = encontros[encontro_id]
	e["vivos"] = maxi(int(e["vivos"]) - 1, 0)
	if e["vivos"] == 0 and e["st"] == "ativo":
		_proxima_onda(encontro_id)

# atalho: a frente de combate pode declarar a onda vencida de uma vez
func onda_vencida(encontro_id: String) -> void:
	if encontros.has(encontro_id) and encontros[encontro_id]["st"] == "ativo":
		encontros[encontro_id]["vivos"] = 0
		_proxima_onda(encontro_id)

func _concluir_encontro(id: String) -> void:
	if encontros[id]["def"].get("arena", false):
		_selar(id, false)
	encontro_concluido.emit(id)
	# baús que só aparecem depois do encontro
	for bid in baus:
		var b: Dictionary = baus[bid]
		if b["def"].get("apos", "") == id and not b["visivel"]:
			_revelar_bau(bid)
	if id == "ninho_carrasco":
		aviso.emit("O Carrasco caiu. O Badalo está no berço")

func _selar(id: String, on: bool) -> void:
	var def: Dictionary = encontros[id]["def"]
	if on:
		var nos := []
		var centro: Vector2 = D.AREAS[def["area"]]["c"]
		for s in def.get("selos", []):
			var no := Node3D.new()
			add_child(no)
			var base := Vector3(s.x, ter.h(s), s.y)
			var dv: Vector2 = (centro - s).normalized()
			var giro := atan2(dv.x, dv.y)
			no.position = base + Vector3(0, -2.6, 0)
			var mi := MeshInstance3D.new()
			mi.mesh = _malha_selo(base, giro)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pc else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			no.add_child(mi)
			var veu := MeshInstance3D.new(); veu.name = "veu"
			var q := QuadMesh.new(); q.size = Vector2(4.6, 2.3)
			veu.mesh = q
			var vm := ShaderMaterial.new(); vm.shader = P.sh("veu_selo")
			vm.set_shader_parameter("k", 0.0)
			veu.material_override = vm
			veu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			veu.position = Basis(Vector3.UP, giro) * Vector3(0, 1.15, 0.3)
			veu.rotation.y = giro
			no.add_child(veu)
			P.luz_cartao(no, Vector3(0, 2.2, 0), Color(0.94, 0.24, 0.62), 3.0, 0.45)
			nos.append(no)
			obstaculos["selo_%s_%d" % [id, nos.size()]] = [s, 2.6]
			_anima(no, 0.55, func(u: float, n: Node3D):
				n.position = base + Vector3(0, -2.6 * (1.0 - _eo_back(u)), 0)
				n.rotation.z = 0.04 * sin(u * 40.0) * (1.0 - u)
				vm.set_shader_parameter("k", clampf(u * 1.6 - 0.4, 0.0, 1.0)))
		selos[id] = nos
		aviso.emit("A saída se fechou!")
	else:
		var i := 0
		for no in selos.get(id, []):
			i += 1
			obstaculos.erase("selo_%s_%d" % [id, i])
			var base: Vector3 = no.position
			var veu: MeshInstance3D = no.get_node_or_null("veu")
			_anima(no, 0.85, func(u: float, n: Node3D):
				n.position = base + Vector3(0, -2.4 * u * u, 0)
				n.scale = Vector3(1.0, lerpf(1.0, 0.6, u), 1.0)
				n.rotation.z = 0.03 * sin(u * 50.0)
				if veu: veu.material_override.set_shader_parameter("k", 1.0 - minf(u * 3.0, 1.0))
				if u >= 1.0: n.queue_free())
		selos.erase(id)

# ------------------------------------------------------------------ baús e relíquias
func _revelar_bau(bid: String) -> void:
	var b: Dictionary = baus[bid]
	b["visivel"] = true
	var no: Node3D = b["no"]
	no.visible = true
	obstaculos[bid] = [b["def"]["p"], 0.6]
	var y0 := no.position.y
	no.position.y = y0 + 3.0
	_anima(no, 0.55, func(u: float, n: Node3D):
		n.position.y = y0 + 3.0 * (1.0 - u * u)
		if u >= 1.0: _som("aterrissagem_pesada", n.global_position))
	aviso.emit("Um baú %s apareceu!" % ("raro" if b["def"]["tipo"] == "raro" else ""))

# ponto de interação mais perto do herói (o HUD mostra o botão): {tipo: "bau"|"pesado"|"guincho", id, texto, pos}
func ponto_interacao(heroi) -> Dictionary:
	var hp := Vector2(heroi.global_position.x, heroi.global_position.z)
	for bid in baus:
		var b: Dictionary = baus[bid]
		if b["aberto"] or not b["visivel"]:
			continue
		# o baú do nicho só depois de quebrar a parede (a mesma regra dos sacos em _sacos)
		if b["def"].get("segredo", false) and not segredo_aberto_:
			continue
		if (hp - b["def"]["p"]).length() < 1.6:
			if b["trancado"]:
				return {"tipo": "bau", "id": bid, "texto": "Trancado: pise nas duas placas", "pode": false, "pos": b["no"].global_position}
			return {"tipo": "bau", "id": bid, "texto": "Abrir baú", "pode": true, "pos": b["no"].global_position}
	if pesado["estado"] != "carregado" and (hp - Vector2(pesado["pos"].x, pesado["pos"].z)).length() < 1.8:
		if pesado["estado"] == "berco" and encontros["ninho_carrasco"]["st"] != "feito":
			return {"tipo": "pesado", "id": "badalo", "texto": "O Carrasco guarda o Badalo", "pode": false, "pos": pesado["pos"]}
		return {"tipo": "pesado", "id": "badalo", "texto": "Pegar o Badalo (pesado)", "pode": true, "pos": pesado["pos"]}
	if (hp - D.MANIVELA).length() < 2.0 and pesado["estado"] != "berco":
		return {"tipo": "guincho", "id": "guincho", "texto": "Segure para girar o guincho", "pode": true, "pos": Vector3(D.MANIVELA.x, 0, D.MANIVELA.y)}
	return {}

func interagir(heroi) -> Dictionary:
	var pi := ponto_interacao(heroi)
	if pi.is_empty() or not pi.get("pode", false):
		return pi
	match pi["tipo"]:
		"bau":
			abrir_bau(pi["id"], heroi)
		"pesado":
			pegar_pesado(heroi)
	return pi

func abrir_bau(bid: String, heroi = null) -> Array:
	var b: Dictionary = baus[bid]
	if b["aberto"] or b["trancado"] or not b["visivel"]:
		return []
	b["aberto"] = true
	var d: Dictionary = b["def"]
	var ofertas: Array = []
	if fonte_reliquias.is_valid():
		ofertas = fonte_reliquias.call(heroi, d["fonte"], d.get("garante", ""))
	else:
		ofertas = _ofertas_reserva(d.get("garante", ""))
	b["ofertas"] = ofertas
	var tampa: Node3D = b["tampa"]
	_anima(tampa, 0.5, func(u: float, n: Node3D): n.rotation.x = -1.9 * _eo_back(u))
	var hal: Node3D = b["no"].get_node("halo")
	_anima(hal, 1.2, func(u: float, n: Node3D): n.scale = Vector3.ONE * (1.0 + 2.5 * sin(u * PI)))
	_som("ui_confirmar", b["no"].global_position)
	bau_aberto.emit(bid, d["tipo"], ofertas, heroi)
	# o cofre da ruína acorda os Afogados do poço
	for id in encontros:
		var g: Dictionary = encontros[id]["def"]["gatilho"]
		if g.get("evento", "") == "bau_aberto:" + bid and encontros[id]["st"] == "espera":
			_iniciar_encontro(id)
	return ofertas

func escolher_reliquia(bid: String, i: int, heroi = null) -> Dictionary:
	var b: Dictionary = baus[bid]
	var of: Array = b.get("ofertas", [])
	if i < 0 or i >= of.size():
		return {}
	var r: Dictionary = of[i]
	b["ofertas"] = []
	reliquias_ganhas.append({"heroi": heroi.nome if heroi != null and "nome" in heroi else "", "reliquia": r})
	if conceder_reliquia.is_valid():
		conceder_reliquia.call(heroi, r)
	reliquia_escolhida.emit(bid, r, heroi)
	return r

func _ofertas_reserva(garante: String) -> Array:
	var pool: Array = D.RELIQUIAS_RESERVA.duplicate()
	pool.shuffle()
	var r := pool.slice(0, 3)
	if garante == "prata" and not r.any(func(x): return x["raridade"] == "prata"):
		for x in pool:
			if x["raridade"] == "prata":
				r[0] = x; break
	return r

# ------------------------------------------------------------------ placas de pressão (máquina em dupla)
func _placas(dt: float) -> void:
	for id in placas:
		var pl: Dictionary = placas[id]
		var em_cima := false
		for hr in herois:
			if (Vector2(hr.global_position.x, hr.global_position.z) - pl["def"]["p"]).length() < D.PLACA_RAIO:
				em_cima = true
		if em_cima:
			pl["ate"] = t + D.PLACA_MEMORIA
		var af := t < float(pl["ate"])
		if af != pl["afundada"]:
			pl["afundada"] = af
			placa_mudou.emit(id, af)
			_som("guarda_bloqueio" if af else "ui_cancelar", pl["no"].global_position)
		var alvo := 1.0 if af else 0.0
		pl["k"] = move_toward(float(pl["k"]), alvo, dt * 6.0)
		(pl["topo"] as Node3D).position.y = 0.15 - 0.09 * float(pl["k"])
		# a runa acende e, perto de soltar, pisca (o tempo do solo)
		var hal: MeshInstance3D = pl["no"].get_node("halo")
		var resta := float(pl["ate"]) - t
		var pisca := 1.0 if (resta > 1.5 or em_cima) else (0.5 + 0.5 * sin(t * 22.0))
		hal.material_override.set_shader_parameter("forca", 0.75 * float(pl["k"]) * pisca)
		# v4: a runa entalhada acende e a luz corre pelo sulco até o cofre (enche em ~0,8 s, esvazia em ~1,6 s)
		var livre := _cofre_livre()
		if livre:
			pisca = 1.0
		pl["fluxo"] = move_toward(float(pl["fluxo"]), 1.0 if (af or livre) else 0.0, dt * (1.25 if (af or livre) else 0.6))
		var rm: ShaderMaterial = pl.get("runa")
		if rm:
			rm.set_shader_parameter("k", Vector2(maxf(float(pl["k"]), 1.0 if livre else 0.0), 0.0))
			rm.set_shader_parameter("pisca", Vector2(pisca, 1.0))
		pl["pisca_v"] = pisca
	if canal_mat:
		var kk := Vector2.ZERO; var pp := Vector2.ONE
		for id in placas:
			var pl: Dictionary = placas[id]
			if int(pl.get("canal", 0)) == 0:
				kk.x = float(pl["fluxo"]); pp.x = float(pl.get("pisca_v", 1.0))
			else:
				kk.y = float(pl["fluxo"]); pp.y = float(pl.get("pisca_v", 1.0))
		canal_mat.set_shader_parameter("k", kk)
		canal_mat.set_shader_parameter("pisca", pp)
	_parede_passo(dt)
	# o cofre: as duas placas afundadas ao mesmo tempo
	for bid in baus:
		var b: Dictionary = baus[bid]
		if not b["trancado"]:
			continue
		var todas := true
		for pid in b["def"]["placas"]:
			if not placas[pid]["afundada"]:
				todas = false
		if todas:
			b["trancado"] = false
			cofre_destrancado.emit(bid)
			aviso.emit("O cofre de Thessimor destrancou!")
			_som("prumo_recepcao", b["no"].global_position)
			var hal: Node3D = b["no"].get_node("halo")
			_anima(hal, 1.0, func(u: float, n: Node3D): n.scale = Vector3.ONE * (1.0 + 3.0 * sin(u * PI)))
			_soltar_correntes()

func estado_placas() -> Dictionary:
	var r := {}
	for id in placas:
		r[id] = {"afundada": placas[id]["afundada"], "resta": maxf(float(placas[id]["ate"]) - t, 0.0)}
	return r

# ------------------------------------------------------------------ segredo (golpe médio/pesado na parede rachada)
# a frente de combate chama em todo golpe com área: forca 1 = leve, 2 = médio, 3 = pesado
func golpe_em(p: Vector3, raio: float, forca := 2) -> void:
	if interativos != null: interativos.golpe(p, raio, forca)   # v4: urnas quebráveis (qualquer golpe)
	if grama != null and forca >= 2: grama.cortar(p, raio * 0.8)   # v4: golpe médio/pesado corta e deita a grama
	if segredo_aberto_ or forca < 2:
		return
	if (Vector2(p.x, p.z) - D.PAREDE_SEGREDO["p"]).length() < raio + float(D.PAREDE_SEGREDO["r"]) + 0.3:
		abrir_segredo()

func abrir_segredo() -> void:
	if segredo_aberto_:
		return
	segredo_aberto_ = true
	obstaculos.erase("parede_segredo")
	_som("osso_quebra", parede_no.global_position)
	# v4: a alvenaria inteira (1 malha) vira pedaços só agora: blocos em duplas voam para dentro do nicho, quicam no
	# chão, assentam e afundam; as pilastras e o entulho ficam
	var alv: Node3D = parede_no.get_node_or_null("alvenaria")
	if alv:
		alv.visible = false
	var fd: Node3D = parede_no.get_node_or_null("fenda")
	if fd:
		fd.visible = false
	var r := RandomNumberGenerator.new(); r.seed = 41
	var bl: Array = parede_def.get("blocos", [])
	var i := 0
	while i < bl.size():
		var ids := [i]
		if i + 1 < bl.size() and r.randf() < 0.55:
			ids.append(i + 1)
		i += ids.size()
		var c := Vector3.ZERO
		for k in ids:
			c += (bl[k]["xf"] as Transform3D).origin
		c /= ids.size()
		var mi := MeshInstance3D.new()
		mi.mesh = Colunata.malha_blocos(bl, ids, c)
		mi.material_override = parede_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parede_no.add_child(mi)
		mi.position = c
		var st := {"p": c, "v": Vector3(r.randf_range(-1.6, 1.6) + c.x * 0.5, r.randf_range(0.8, 2.6), r.randf_range(1.6, 3.6)),
			"w": Vector3(r.randf_range(-5, 5), r.randf_range(-3, 3), r.randf_range(-5, 5)), "u": 0.0, "chao": r.randf_range(0.12, 0.2), "afunda": r.randf() < 0.7}
		var dur := 2.8
		_anima(mi, dur, func(u: float, n: Node3D):
			var dt_ := (u - float(st["u"])) * dur
			st["u"] = u
			var v: Vector3 = st["v"]
			var p: Vector3 = st["p"]
			v.y -= 9.8 * dt_
			p += v * dt_
			if p.y < float(st["chao"]):
				p.y = float(st["chao"])
				v = Vector3(v.x * 0.35, absf(v.y) * 0.25 if absf(v.y) > 1.5 else 0.0, v.z * 0.35)
				st["w"] = (st["w"] as Vector3) * 0.4
			st["v"] = v; st["p"] = p
			n.rotation += (st["w"] as Vector3) * dt_
			var sumir := clampf((u - 0.72) / 0.28, 0.0, 1.0) if st["afunda"] else 0.0
			n.position = p + Vector3(0, -0.5 * sumir, 0)
			if u >= 1.0 and st["afunda"]:
				n.visible = false)
	# clarão frio e o halo da fenda se abre
	for hn in ["halo", "halo2"]:
		var hal: MeshInstance3D = parede_no.get_node_or_null(hn)
		if hal:
			var f0 := float(hal.material_override.get_shader_parameter("forca"))
			_anima(hal, 1.1, func(u: float, n: Node3D):
				n.scale = Vector3.ONE * (1.0 + 3.5 * sin(u * PI * 0.5))
				(n as MeshInstance3D).material_override.set_shader_parameter("forca", f0 * 1.6 * (1.0 - u))
				if u >= 1.0: n.visible = false)
	segredo_aberto.emit()
	aviso.emit("Uma passagem escondida!")

# ------------------------------------------------------------------ ouro
func _sacos() -> void:
	for sid in sacos:
		var s: Dictionary = sacos[sid]
		if s["pego"]:
			continue
		if s["def"].get("segredo", false) and not segredo_aberto_:
			continue
		for hr in herois:
			if (Vector2(hr.global_position.x, hr.global_position.z) - s["def"]["p"]).length() < 1.0:
				s["pego"] = true
				var q := int(s["def"]["ouro"])
				ouro += q
				var no: Node3D = s["no"]
				var p0 := no.position
				_anima(no, 0.45, func(u: float, n: Node3D):
					n.position = p0 + Vector3(0, 1.4 * sin(u * PI * 0.5), 0)
					n.scale = Vector3.ONE * (1.0 - u)
					if u >= 1.0: n.visible = false)
				_som("prumo_recepcao", no.global_position)
				ouro_pego.emit(q, ouro, no.global_position)
				break

# ------------------------------------------------------------------ saque pesado
func pegar_pesado(heroi) -> bool:
	if pesado["estado"] == "carregado":
		return false
	if pesado["estado"] == "berco" and encontros["ninho_carrasco"]["st"] != "feito":
		return false
	var primeira: bool = pesado["estado"] == "berco"
	pesado["estado"] = "carregado"
	pesado["portador"] = heroi
	var rel: Node3D = pesado["no"]
	var gp := rel.global_position
	rel.get_parent().remove_child(rel)
	heroi.add_child(rel)
	rel.global_position = gp
	var alvo := Vector3(0, 1.05, -0.28)
	var r0 := rel.position
	_anima(rel, 0.35, func(u: float, n: Node3D):
		n.position = r0.lerp(alvo, _eo(u))
		n.scale = Vector3.ONE * lerpf(1.0, 0.75, u))
	var fx: Node3D = no_de("ninho").get_node_or_null("feixe_badalo")
	if fx:
		fx.visible = false
	_som("aterrissagem_pesada", heroi.global_position)
	saque_pesado_pego.emit(heroi)
	if primeira:
		_iniciar_subida()
	return true

# o portador caiu ou largou: o Badalo fica no chão até alguém pegar (co-op: passa adiante)
func soltar_pesado(pos = null) -> void:
	if pesado["estado"] != "carregado":
		return
	var hr = pesado["portador"]
	var rel: Node3D = pesado["no"]
	var p: Vector3 = pos if pos != null else hr.global_position
	rel.get_parent().remove_child(rel)
	add_child(rel)
	rel.scale = Vector3.ONE
	rel.position = Vector3(p.x, altura(p) + 0.1, p.z)
	pesado["estado"] = "chao"
	pesado["portador"] = null
	pesado["pos"] = rel.position
	saque_pesado_solto.emit(hr, rel.position)

func _pesado_passo() -> void:
	if pesado["estado"] == "carregado":
		pesado["pos"] = pesado["portador"].global_position
	var rel: Node3D = pesado["no"]
	var hal: Node3D = rel.get_node_or_null("halo")
	if hal:
		hal.scale = Vector3.ONE * (1.0 + 0.12 * sin(t * 3.0))

func _iniciar_subida() -> void:
	fase = "subida"
	persegue_t = 0.0
	persegue_prox = 6.0
	# o ninho desaba: os escombros caem no abismo e a Trilha do Desabamento abre
	obstaculos.erase("escombros")
	var i := 0
	for c in escombros_no.get_children():
		i += 1
		var p0: Vector3 = c.position
		var dv := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.5, 1.5), rng.randf_range(1.0, 3.0))
		var atraso := i * 0.06
		_anima(c, 1.4 + atraso, func(u: float, n: Node3D):
			var w := clampf((u * (1.4 + atraso) - atraso) / 1.4, 0.0, 1.0)
			n.position = p0 + dv * w * 3.0 + Vector3(0, -14.0 * w * w, 0)
			n.rotation.x += 0.05 * w
			if u >= 1.0: n.visible = false)
	_som("chefe_rugido", escombros_no.global_position)
	subida_iniciada.emit()
	aviso.emit("O ninho desaba! A trilha de volta abriu: leve o Badalo até a corda")
	var som = _som_no()
	if som:
		som.tocar_musica("tensao", 1.0)

# ------------------------------------------------------------------ perseguição (subida)
func _perseguicao(dt: float) -> void:
	persegue_t += dt
	var R: Dictionary = D.PERSEGUICAO
	var u := clampf(persegue_t / float(R["rampa"]), 0.0, 1.0)
	persegue_prox -= dt
	if persegue_prox > 0.0 or persegue_vivos >= int(R["max_vivos"]):
		return
	persegue_prox = lerpf(R["intervalo"][0], R["intervalo"][1], u)
	var grupo: Array = R["tabela"][0][1]
	for linha in R["tabela"]:
		if persegue_t >= float(linha[0]):
			grupo = linha[1]
	var portador = pesado["portador"] if pesado["portador"] != null else lider
	if portador == null:
		return
	var pp: Vector3 = portador.global_position
	var rumo := (Vector3(D.CORDA.x, 0, D.CORDA.y) - pp); rumo.y = 0
	rumo = rumo.normalized() if rumo.length() > 0.1 else Vector3.FORWARD
	var frente := rng.randf() < float(R["frente"])
	var lista := []
	for par in grupo:
		for j in int(par[1]):
			var pos := _ponto_perseguicao(pp, rumo, frente)
			lista.append({"tipo": par[0], "pos": pos, "yaw": atan2(pp.x - pos.x, pp.z - pos.z), "surge": par[0] == "afogado", "chefe": false})
	persegue_vivos += lista.size()
	encontro_iniciado.emit("perseguicao", int(persegue_t), lista)

func _ponto_perseguicao(pp: Vector3, rumo: Vector3, frente: bool) -> Vector3:
	var R: Dictionary = D.PERSEGUICAO
	var melhor := pp; var mc := -1e9
	for k in 40:
		var a := rng.randf() * TAU
		var dist := rng.randf_range(R["atras"][0], R["atras"][1])
		var q := Vector2(pp.x + cos(a) * dist, pp.z + sin(a) * dist)
		if ter.d_andavel(q) > -0.8:
			continue
		var v := Vector3(q.x - pp.x, 0, q.y - pp.z).normalized()
		var c := -v.dot(rumo) if not frente else v.dot(rumo)
		c += rng.randf() * 0.3
		if c > mc:
			mc = c; melhor = Vector3(q.x, ter.h(q), q.y)
	return melhor

# ------------------------------------------------------------------ guincho e extração
# chame enquanto o botão de interagir estiver SEGURADO perto da manivela; devolve o progresso 0..1
func girar_guincho(heroi, dt: float) -> float:
	if fase != "subida" and fase != "exploracao":
		return guincho_k
	if (Vector2(heroi.global_position.x, heroi.global_position.z) - D.MANIVELA).length() > 2.2:
		return guincho_k
	guincho_girando[heroi] = t
	var n := 0
	for hr in guincho_girando:
		if t - float(guincho_girando[hr]) < 0.15:
			n += 1
	var vel := 1.0 / float(D.PERSEGUICAO["guincho_s"]) * (1.7 if n >= 2 else 1.0)
	guincho_k = minf(guincho_k + dt * vel, 1.0)
	guincho_progresso.emit(guincho_k)
	if guincho_k >= 1.0:
		_iniciar_extracao()
	return guincho_k

func _iniciar_extracao() -> void:
	if fase == "extraindo" or fase == "resultado":
		return
	fase = "extraindo"
	cine = {"t": 0.0, "corda_topo": cine.get("corda_topo"), "corda_chao": cine.get("corda_chao")}
	obstaculos.erase("cesto")
	for i in herois.size():
		var hr: Node3D = herois[i]
		cine["h%d" % i] = hr.global_position
	_som("prumo_lancar", cesto_no.global_position)
	aviso.emit("Subindo!")

func _extraindo_passo(dt: float) -> void:
	var ct: float = cine["t"] + dt
	cine["t"] = ct
	var topo: Vector3 = cine["corda_topo"]
	var chao: Vector3 = cine["corda_chao"]
	# 0-0.8 s: os heróis pulam para o cesto ; 0.8-6 s: o cesto sobe pela corda ; depois: resultado
	var u := clampf((ct - 0.8) / 5.2, 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	var pc_ := chao.lerp(topo - Vector3(0, 1.2, 0), e)
	cesto_no.position = pc_ + Vector3(sin(ct * 2.0) * 0.08 * (1.0 - e), 0, 0)
	P.esticar(corda_no, topo, cesto_no.position + Vector3(0, 2.2, 0))
	for i in herois.size():
		var hr: Node3D = herois[i]
		var lugar := cesto_no.position + Vector3(-0.35 + 0.7 * (i % 2), 0.05, -0.3 + 0.6 * (i / 2))
		var k := clampf(ct / 0.8, 0.0, 1.0)
		var p0: Vector3 = cine["h%d" % i]
		hr.global_position = p0.lerp(lugar, k) + Vector3(0, sin(k * PI) * 1.0, 0) if k < 1.0 else lugar
	cine["foco"] = cesto_no.position
	if cam:
		var mira := cesto_no.position + Vector3(0, 0.6, 0)
		var olho := mira + Vector3(0, 4.0 + 3.0 * (1.0 - e), 10.0 + 2.0 * e)
		cam.global_transform = Transform3D(Basis.looking_at(mira - olho, Vector3.UP), olho)
	if ct > 6.6:
		fase = "resultado"
		resultado_ = resultado()
		_som("stinger_vitoria", null)
		extracao_concluida.emit(resultado_)

func resultado() -> Dictionary:
	var abertos := 0
	for bid in baus:
		if baus[bid]["aberto"]:
			abertos += 1
	return {"ouro": ouro, "reliquias": reliquias_ganhas.duplicate(), "tempo": t - t_inicio, "inimigos": abates, "por_tipo": abates_tipo.duplicate(),
		"badalo": pesado["estado"] == "carregado", "baus": abertos, "baus_total": baus.size(), "segredo": segredo_aberto_,
		"areas": areas_visitadas.keys()}

# ================================================================== descida (cinemática curta)
# põe os heróis no Posto e escorrega um a um pela corda até o Pouso; a câmera desce junto (5,5 s)
func iniciar_descida(herois_: Array, camera: Camera3D = null) -> void:
	herois = herois_
	lider = herois[0] if herois.size() > 0 else null
	if camera:
		cam = camera
	fase = "descida"
	t_inicio = t
	var topo: Vector3 = cine["corda_topo"]
	cine = {"t": 0.0, "corda_topo": topo, "corda_chao": cine["corda_chao"]}
	var base := Vector3(D.POSTO.x, ter.h(Vector2(D.POSTO.x, D.POSTO.z)), D.POSTO.z)
	for i in herois.size():
		var hr: Node3D = herois[i]
		hr.global_position = base + Vector3(-1.5 + i * 1.0, 0, 1.2 - absf(i - 1.5) * 0.3)
		hr.global_position.y = ter.h(Vector2(hr.global_position.x, hr.global_position.z))
		hr.rotation.y = 0.0
		cine["h%d" % i] = hr.global_position
	_streaming("pouso")
	_som_musica("exploracao")

func _descida_passo(dt: float) -> void:
	var ct: float = cine["t"] + dt
	cine["t"] = ct
	var topo: Vector3 = cine["corda_topo"]
	var chao: Vector3 = cine["corda_chao"]
	var fim := 0.0
	for i in herois.size():
		var hr: Node3D = herois[i]
		var t0 := 0.9 + 0.55 * i
		var p0: Vector3 = cine["h%d" % i]
		var dest := ponto_inicio(i)
		if ct < t0:
			if hr.has_method("pose"):
				hr.pose("idle", ct)
			continue
		var u := clampf((ct - t0) / 0.35, 0.0, 1.0)          # vai até a estaca
		var v := clampf((ct - t0 - 0.35) / 1.9, 0.0, 1.0)    # escorrega
		var w := clampf((ct - t0 - 2.25) / 0.45, 0.0, 1.0)   # aterrissa e se espalha
		var na_corda := topo.lerp(chao + Vector3(0, 0.9, 0), v * v * (3.0 - 2.0 * v) * 0.35 + v * 0.65)
		var p: Vector3
		if v <= 0.0:
			p = p0.lerp(topo - Vector3(0, 0.9, 0), u)
		elif w <= 0.0:
			p = na_corda - Vector3(0, 0.9, 0) + Vector3(sin(ct * 6.0 + i) * 0.12, 0, 0.18)
		else:
			p = chao.lerp(dest, _eo(w))
			p.y = ter.h(Vector2(p.x, p.z))
		hr.global_position = p
		if hr.has_method("pose"):
			if v > 0.0 and w <= 0.0:
				hr.pose("idle", 0.0)
			elif w > 0.0 and hr.has_method("tem") and hr.tem("recepcao"):
				hr.pose("recepcao", w * 0.5)
		if w > 0.0 and not cine.has("pousou%d" % i):
			cine["pousou%d" % i] = true
			_som("aterrissagem_pesada", p)
		fim = maxf(fim, t0 + 2.7)
	# câmera: do Posto (alto, de lado) descendo até o enquadramento de jogo no Pouso
	var k := clampf((ct - 0.6) / 3.8, 0.0, 1.0)
	var ek := k * k * (3.0 - 2.0 * k)
	var mira0 := topo + Vector3(0, -0.5, 0)
	var olho0 := topo + Vector3(9.0, 3.0, 13.0)
	var mira1 := chao + Vector3(0, 0.6, 2.0)
	var olho1 := mira1 + Vector3(0, sin(deg_to_rad(48.0)) * 10.5, cos(deg_to_rad(48.0)) * 10.5)
	var mira := mira0.lerp(mira1, ek)
	var olho := olho0.lerp(olho1, ek) + Vector3(0, 4.0 * sin(ek * PI), 0)
	cine["foco"] = mira
	if cam:
		cam.global_transform = Transform3D(Basis.looking_at(mira - olho, Vector3.UP), olho)
	cam_mira = mira
	if ct > maxf(fim, 4.6) + 0.3:
		fase = "exploracao"
		cine.erase("foco")
		_entrar_area("pouso")
		descida_concluida.emit()

func pular_descida() -> void:
	if fase != "descida":
		return
	for i in herois.size():
		herois[i].global_position = ponto_inicio(i)
	cine["t"] = 99.0
	_descida_passo(0.0)

# ================================================================== utilidades
func _anima(no: Node3D, dur: float, fn: Callable) -> void:
	animas.append({"no": no, "t0": t, "dur": dur, "fn": fn})

func _animas(_dt: float) -> void:
	var resta := []
	for a in animas:
		if not is_instance_valid(a["no"]):
			continue
		var u := clampf((t - float(a["t0"])) / float(a["dur"]), 0.0, 1.0)
		a["fn"].call(u, a["no"])
		if u < 1.0:
			resta.append(a)
	animas = resta

static func _eo(x: float) -> float:
	x = clampf(x, 0.0, 1.0); return 1.0 - (1.0 - x) * (1.0 - x) * (1.0 - x)

static func _eo_back(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c := 1.7
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3.0) + c * pow(x - 1.0, 2.0)

func _som_no():
	return get_node_or_null("/root/Som")

func _som(ev: String, pos) -> void:
	var s = _som_no()
	if s:
		s.tocar(ev, pos)

func _som_musica(nome: String) -> void:
	var s = _som_no()
	if s:
		s.tocar_musica(nome, 1.5)

# ================================================================== minimapa e tela de resultado
func criar_minimapa(tam := Vector2(220, 170)) -> Control:
	var M = load("res://fase/minimapa.gd").new()
	M.fase = self
	M.custom_minimum_size = tam
	M.size = tam
	return M

func criar_tela_resultado(res: Dictionary = {}) -> Control:
	var R = load("res://fase/resultado.gd").new()
	R.montar(res if not res.is_empty() else resultado())
	return R
