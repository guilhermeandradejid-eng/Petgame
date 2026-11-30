extends Node
# Autoload Sorteio (roda SÓ NO HOST): rolar_escolha(heroi, fonte) -> Array[StringName] com 3 Penduricalhos.
#   - pesos por andar e raridade (sorteio.json: Chumbo 60/50/40/30, Cobre 30/34/38/40, Prata 9/14/18/22, Ouro 1/2/4/8);
#   - só entra o que está REGISTRADO no Livro da Guilda e não foi BANIDO; relíquia de classe só para a classe;
#     Ouro-de-Goela é única por grupo; Amaldiçoada só no Altar/Explorador;
#   - garantia contra má sorte: 4 baús seguidos sem Prata ou melhor -> o próximo tem pelo menos 1 Prata;
#   - escolha de 3: pelo menos 1 da matéria da classe (ou de uma que o herói já tem) e pelo menos 1 de família nova;
#   - a "outra Metade" de um Penduricalho que um colega tem pesa em dobro;
#   - RNG com semente por corrida e por herói (replay e depuração): semente(corrida) e o contador de cada herói.
var semente_corrida := 12345
var andar := 1
var registrados := {}        # id -> true (Livro da Guilda)
var banidos := {}            # id -> true (Bancada do Ourives)
var sem_prata := 0           # baús seguidos sem Prata+ (do grupo)
var _cont := {}              # herói -> nº de rolagens
var herois: Array = []       # os heróis do grupo (para Metades e Ouro único)
var log_ativo := false

const ORDEM_RAR := ["chumbo", "cobre", "prata", "ouro_goela"]

func _ready() -> void:
	name = "Sorteio"

func iniciar_corrida(semente: int, lista_herois: Array, registro_inicial := true) -> void:
	semente_corrida = semente
	herois = lista_herois
	_cont.clear()
	sem_prata = 0
	registrados.clear()
	var bco = get_tree().root.get_node("BancoPenduricalhos")
	for id in bco.ids():
		var d: Dictionary = bco.get_def(id)
		if not registro_inicial or d.get("registro_inicial", true):
			registrados[id] = true

func registrar(id) -> void:
	registrados[StringName(id)] = true

func banir(id) -> void:
	banidos[StringName(id)] = true

func _rng_de(heroi) -> RandomNumberGenerator:
	var nome := String(heroi.nome) if heroi != null and heroi.get("nome") != null else "?"
	var n := int(_cont.get(nome, 0))
	_cont[nome] = n + 1
	var r := RandomNumberGenerator.new()
	r.seed = hash([semente_corrida, nome, n])
	return r

func _classe(heroi) -> String:
	return String(heroi.nome) if heroi != null and heroi.get("nome") != null else ""

func _cinto(heroi):
	return heroi.get_node_or_null("Cinto") if heroi != null else null

func candidatos(heroi, fonte := "bau") -> Array:
	var bco = get_tree().root.get_node("BancoPenduricalhos")
	var cl := _classe(heroi)
	var c = _cinto(heroi)
	var ouro_no_grupo := {}
	for h in herois:
		var ch = _cinto(h)
		if ch:
			for id in ch.lista():
				if String(bco.get_def(id)["raridade"]) == "ouro_goela":
					ouro_no_grupo[id] = true
	var out: Array = []
	for id in bco.ids():
		var d: Dictionary = bco.get_def(id)
		var rar := String(d["raridade"])
		if not registrados.has(id) or banidos.has(id):
			continue
		if d.get("classe") != null and String(d["classe"]) != cl:
			continue
		if fonte in ["altar", "explorador"]:
			if rar != "amaldicoada":
				continue
		elif rar == "amaldicoada":
			continue
		if rar == "ouro_goela" and ouro_no_grupo.has(id):
			continue
		if c != null and c.pilhas(id) >= int(d["pilha_max"]):
			continue
		out.append(id)
	return out

func _peso(id, heroi, bco) -> float:
	var d: Dictionary = bco.get_def(id)
	var rar := String(d["raridade"])
	var tab: Dictionary = bco.sorteio.get("pesos_por_andar", {})
	var w := 1.0
	if tab.has(rar):
		var arr: Array = tab[rar]
		w = float(arr[clampi(andar - 1, 0, arr.size() - 1)])
	# a outra Metade pesa em dobro se um colega tem a primeira
	var md = d.get("metade_de")
	if md != null:
		for h in herois:
			if h == heroi:
				continue
			var ch = _cinto(h)
			if ch and ch.tem(md["par"]):
				w *= float(bco.sorteio.get("peso_metade_colega", 2.0))
	return w

func rolar_escolha(heroi, fonte := "bau") -> Array:
	var bco = get_tree().root.get_node("BancoPenduricalhos")
	var r := _rng_de(heroi)
	var cand := candidatos(heroi, fonte)
	var n := int(bco.sorteio.get("escolha", {}).get("n", 3))
	if fonte == "penhorista":
		n = 4
	var escolha: Array = []
	var garantir_prata: bool = fonte == "chefe" or sem_prata >= int(bco.sorteio.get("garantia_prata_apos", 4))
	var pool := cand.duplicate()
	for i in n:
		if pool.is_empty():
			break
		var id = _sortear(pool, heroi, bco, r)
		escolha.append(id)
		pool.erase(id)
	# regras da escolha de 3: matéria própria e família nova (troca a última carta se faltar)
	var mats_classe: Array = bco.sorteio.get("materia_classe", {}).get(_classe(heroi), [])
	var c = _cinto(heroi)
	var mats_heroi: Array = mats_classe.duplicate()
	var familias := {}
	if c:
		for id in c.lista():
			var d: Dictionary = bco.get_def(id)
			mats_heroi.append(String(d["materia"]))
			familias[String(d["materia"])] = true; familias[String(d["estilo"])] = true
	var regra := func(pred: Callable) -> void:
		for id in escolha:
			if pred.call(id):
				return
		var alt := pool.filter(pred)
		if alt.is_empty():
			return
		var novo = _sortear(alt, heroi, bco, r)
		escolha[escolha.size() - 1] = novo
		pool.erase(novo)
	if fonte in ["bau", "chefe"] and escolha.size() >= 3:
		regra.call(func(id): return String(bco.get_def(id)["materia"]) in mats_heroi)
		regra.call(func(id):
			var d: Dictionary = bco.get_def(id)
			return not familias.has(String(d["materia"])) or not familias.has(String(d["estilo"])))
	if garantir_prata and fonte in ["bau", "chefe"]:
		var tem_prata := false
		for id in escolha:
			if ORDEM_RAR.find(String(bco.get_def(id)["raridade"])) >= 2:
				tem_prata = true
		if not tem_prata:
			var pratas := pool.filter(func(id): return ORDEM_RAR.find(String(bco.get_def(id)["raridade"])) >= 2)
			if not pratas.is_empty() and not escolha.is_empty():
				escolha[0] = _sortear(pratas, heroi, bco, r)
	# contador de má sorte (do grupo)
	if fonte == "bau":
		var prata_saiu := false
		for id in escolha:
			if ORDEM_RAR.find(String(bco.get_def(id)["raridade"])) >= 2:
				prata_saiu = true
		sem_prata = 0 if prata_saiu else sem_prata + 1
	var out: Array[StringName] = []
	for id in escolha:
		out.append(StringName(id))
	if log_ativo:
		print("SORTEIO %s %s -> %s (sem_prata=%d)" % [_classe(heroi), fonte, out, sem_prata])
	return out

func _sortear(pool: Array, heroi, bco, r: RandomNumberGenerator):
	var tot := 0.0
	var ws: Array = []
	for id in pool:
		var w := _peso(id, heroi, bco)
		ws.append(w); tot += w
	var x := r.randf() * tot
	for i in pool.size():
		x -= float(ws[i])
		if x <= 0.0:
			return pool[i]
	return pool[-1]
