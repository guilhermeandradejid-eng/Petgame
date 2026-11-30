extends Node
# CINTO: os Penduricalhos de um herói (Node filho chamado "Cinto").
#   conceder(id, origem) -> bool    empilha até pilha_max no MESMO espaço; false se não couber (cinto cheio / pilha cheia)
#   remover(id, pilhas)  desatar(id, para)  pilhas(id)  tem(id)  espacos_livres()  nivel_conjunto(c)
#   valor_empilhado(base, modo, n, fatores)   stat(nome) (soma dos mod_stat passivos, com cache)
# Regras de empilhamento: porcentagem soma linear; chance soma com teto de 60%; duração decrescente (1,0/0,7/0,5);
# recarga interna -20% por cópia; efeitos de "transforma" ganham área/alvos na cópia 2 (a cena lê "pilhas").
# Rede: o host é a autoridade (conceder/remover só no servidor); o cliente pede com pedir_*() e recebe o cinto
# replicado como {id: pilhas} na propriedade 'estado_rede' (MultiplayerSynchronizer criado por criar_sincronizador()).
signal penduricalho_ganho(id: StringName, pilhas: int)
signal penduricalho_perdido(id: StringName)
signal conjunto_mudou(conjunto: StringName, nivel: int)
signal maldicao_quebrada(id: StringName)

const ESPACOS_INICIO := 4
const ESPACOS_MAX := 7

var heroi: Node3D
var classe := ""
var espacos := ESPACOS_INICIO
var _pilhas := {}            # id -> n
var ordem: Array = []        # ids em ordem de chegada
var andar_ganho := {}        # id -> andar em que entrou (passar de graça no mesmo andar)
var maldicoes := {}          # id -> {contagem, quebrada}
var juramento := 0
var metade_ligada := {}      # id -> fator (1 = ligada com o colega; 0,5 = jogando solo; o host checa a cada 0,25 s)
var buffs := {}              # nome -> {ate (s do relógio), params}
var proximo_golpe: Array = []   # [{materia, forca}] carregado por um efeito, gasto no próximo acerto
var bloqueios := {}          # ação -> true (preço de maldição ativo agora)
var estado_rede := {}        # {id: pilhas} replicado
var _cache := {}
var _cache_ok := false
var _niveis := {}
var andar_atual := 1

func _ready() -> void:
	name = "Cinto"
	if heroi == null:
		heroi = get_parent()
	var bc = _bc()
	if bc:
		bc.registrar(self)

func _exit_tree() -> void:
	var bc = _bc()
	if bc:
		bc.remover_cinto(self)

func _bc():
	return get_tree().root.get_node_or_null("BarramentoCombate") if is_inside_tree() else null

func _banco():
	return get_tree().root.get_node_or_null("BancoPenduricalhos") if is_inside_tree() else null

func _autoridade() -> bool:
	return not is_inside_tree() or multiplayer.multiplayer_peer == null or multiplayer.is_server()

# ------------------------------------------------------------------ API
func conceder(id, origem := &"bau") -> bool:
	id = StringName(id)
	if not _autoridade():
		pedir_conceder.rpc_id(1, String(id), String(origem))
		return false
	var d: Dictionary = _banco().get_def(id)
	if d.is_empty():
		push_warning("Cinto: penduricalho desconhecido " + String(id))
		return false
	if d.get("classe") != null and String(d["classe"]) != classe and classe != "":
		return false
	var n := pilhas(id)
	if n > 0:
		if n >= int(d["pilha_max"]):
			return false
		_pilhas[id] = n + 1
	else:
		if espacos_livres() <= 0:
			return false
		_pilhas[id] = 1
		ordem.append(id)
		andar_ganho[id] = andar_atual
		if d.get("maldicao") != null:
			maldicoes[id] = {"contagem": 0, "quebrada": false}
	_mudou()
	penduricalho_ganho.emit(id, _pilhas[id])
	print("CINTO %s +%s (%d) origem=%s" % [classe, id, _pilhas[id], origem])
	return true

func remover(id, n := 1) -> void:
	id = StringName(id)
	if not _pilhas.has(id) or not _autoridade():
		return
	_pilhas[id] = int(_pilhas[id]) - n
	if int(_pilhas[id]) <= 0:
		_pilhas.erase(id)
		ordem.erase(id)
		maldicoes.erase(id)
		metade_ligada.erase(id)
		penduricalho_perdido.emit(id)
	_mudou()

# Desatar: cai no chão (para == null: a cena cria o item no chão pelo sinal) ou vai para o colega.
# No mesmo andar em que foi pego não custa nada; depois, o item perde 1 cópia (uma argola fica no chão).
func desatar(id, para: Node = null) -> int:
	id = StringName(id)
	if not _pilhas.has(id):
		return 0
	var n := int(_pilhas[id])
	var leva := n
	if int(andar_ganho.get(id, andar_atual)) != andar_atual:
		leva = n - 1
	remover(id, n)
	if para != null and leva > 0:
		var c2 = para.get_node_or_null("Cinto")
		if c2:
			for i in leva:
				c2.conceder(id, &"colega")
	return leva

func pilhas(id) -> int:
	return int(_pilhas.get(StringName(id), 0))

func tem(id) -> bool:
	return _pilhas.has(StringName(id))

func espacos_livres() -> int:
	return espacos - ordem.size()

func lista() -> Array:
	return ordem.duplicate()

func nivel_conjunto(c) -> int:
	return int(_niveis.get(StringName(c), 0))

static func valor_empilhado(base: float, modo: String, n: int, fatores := []) -> float:
	if n <= 0:
		return 0.0
	match modo:
		"linear":
			return base * n
		"decrescente":
			var f: Array = fatores if fatores.size() > 0 else [1.0, 0.7, 0.5]
			var s := 0.0
			for i in n:
				s += float(f[mini(i, f.size() - 1)])
			return base * s
		"teto":
			var teto: float = float(fatores[0]) if fatores.size() > 0 else 60.0
			return minf(base * n, teto)
		"recarga":
			var k: float = float(fatores[0]) if fatores.size() > 0 else 0.8
			return base * pow(k, n - 1)
	return base * n

func escala(id) -> float:
	var m: Dictionary = maldicoes.get(StringName(id), {})
	if m.get("quebrada", false):
		var d: Dictionary = _banco().get_def(id)
		return float(d["maldicao"]["apos_quebra"].get("escala_beneficio", 0.5))
	return 1.0

func stat(nome: String) -> float:
	if not _cache_ok:
		_recalcular()
	return float(_cache.get(nome, 0.0))

# efeitos ativos de um gancho: [{id, def, ef, valor, cat, ordem, n}] (já com preço, conjuntos e Metades ligadas)
func efeitos(gancho: String) -> Array:
	var out: Array = []
	var bco = _banco()
	var i := 0
	for id in ordem:
		var d: Dictionary = bco.get_def(id)
		var n := pilhas(id)
		var esc := escala(id)
		var lista_ef: Array = d.get("efeitos", []).duplicate()
		var k_lig := float(metade_ligada.get(id, 0.0))
		if k_lig > 0.0:
			lista_ef += d.get("efeitos_ligado", [])
		var m = d.get("maldicao")
		if m != null and not (maldicoes.get(id, {}).get("quebrada", false) and m["apos_quebra"].get("remove_preco", true)):
			lista_ef += m.get("preco", [])
		for ef in lista_ef:
			if String(ef["gancho"]) != gancho:
				continue
			var e_lig: bool = ef in d.get("efeitos_ligado", [])
			out.append(_item(id, ef, n, esc * (k_lig if e_lig else 1.0), i))
		i += 1
	for c in _niveis:
		var nv: int = _niveis[c]
		var cj: Dictionary = bco.conjuntos.get(c, {})
		for lim in cj.get("limiares", {}):
			if nv >= int(lim):
				for ef in cj["limiares"][lim]:
					if String(ef["gancho"]) == gancho:
						out.append(_item(StringName("conjunto:%s:%s" % [c, lim]), ef, 1, 1.0, 100 + i))
		i += 1
	return out

func _item(id, ef: Dictionary, n: int, esc: float, ord: int) -> Dictionary:
	var p: Dictionary = ef.get("params", {})
	var base := 0.0
	for k in ["pct", "valor", "chance", "segundos", "qtd", "dano", "forca"]:
		if p.has(k):
			base = float(p[k]); break
	var pil: Dictionary = ef.get("pilha", {"modo": "linear"})
	var v := valor_empilhado(base, String(pil.get("modo", "linear")), n, pil.get("fatores", [])) * esc
	var bco = _banco()
	return {"id": id, "ef": ef, "valor": v, "n": n, "cat": bco.categoria(String(ef["acao"])), "ordem": ord}

func _recalcular() -> void:
	_cache.clear()
	for it in efeitos("passivo"):
		var ef: Dictionary = it["ef"]
		if String(ef["acao"]) != "mod_stat":
			continue
		var st := String(ef["params"]["stat"])
		_cache[st] = float(_cache.get(st, 0.0)) + float(it["valor"])
	_cache_ok = true

func _mudou() -> void:
	_cache_ok = false
	# conjuntos (peças distintas com a mesma etiqueta; Neutra não conta)
	var antes := _niveis.duplicate()
	_niveis.clear()
	var bco = _banco()
	for id in ordem:
		var d: Dictionary = bco.get_def(id)
		for k in [d["materia"], d["estilo"]]:
			if String(k) == "neutra":
				continue
			_niveis[StringName(k)] = mini(int(_niveis.get(StringName(k), 0)) + 1, 3)
	for c in _niveis:
		if int(_niveis[c]) != int(antes.get(c, 0)) and int(_niveis[c]) >= 2:
			conjunto_mudou.emit(c, _niveis[c])
	for c in antes:
		if not _niveis.has(c) and int(antes[c]) >= 2:
			conjunto_mudou.emit(c, 0)
	estado_rede = _pilhas.duplicate()

func contar_maldicao(id, delta := 1) -> void:
	var m: Dictionary = maldicoes.get(StringName(id), {})
	if m.is_empty() or m["quebrada"]:
		return
	m["contagem"] = int(m["contagem"]) + delta
	var d: Dictionary = _banco().get_def(id)
	if int(m["contagem"]) >= int(d["maldicao"]["quebra"].get("contagem", 1)):
		m["quebrada"] = true
		bloqueios.clear()
		_cache_ok = false
		maldicao_quebrada.emit(StringName(id))
		print("CINTO maldição quebrada: ", id)

func tem_buff(nome: String, agora: float) -> bool:
	return buffs.has(nome) and float(buffs[nome]["ate"]) >= agora

# ------------------------------------------------------------------ rede (host autoridade; cliente manda intenção)
@rpc("any_peer", "call_remote", "reliable")
func pedir_conceder(id: String, origem: String) -> void:
	if _autoridade():
		conceder(StringName(id), StringName(origem))

@rpc("any_peer", "call_remote", "reliable")
func pedir_desatar(id: String, para_path: String) -> void:
	if _autoridade():
		desatar(StringName(id), get_node_or_null(para_path) if para_path != "" else null)

func criar_sincronizador() -> MultiplayerSynchronizer:
	var ms := MultiplayerSynchronizer.new()
	var cfg := SceneReplicationConfig.new()
	var path := NodePath(".:estado_rede")
	cfg.add_property(path)
	cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	ms.replication_config = cfg
	add_child(ms)
	ms.root_path = NodePath("..")
	return ms
