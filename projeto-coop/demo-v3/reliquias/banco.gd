extends Node
# Autoload BancoPenduricalhos: lê os dados dos Penduricalhos (relíquias) de res://dados/penduricalhos/*.json,
# conjuntos.json e sorteio.json, VALIDA o esquema na carga (em depuração, um erro de dado para o jogo com
# push_error + assert: "falha alto em dev") e entrega get_def(id).
# Esquema de um Penduricalho: id, nome, raridade (chumbo|cobre|prata|ouro_goela|amaldicoada), materia
# (gelo|estalo|agua|brasa|sal|esporo|fundo|neutra), estilo (fio|passo|oracao|laco|peso), papel (fonte|ponte|colheita),
# pilha_max, classe, metade_de {par, distancia_max, outro_heroi}, maldicao {preco[], escopo, quebra{evento, filtro,
# contagem}, apos_quebra{escala_beneficio, remove_preco}}, texto_curto, efeitos[] (e efeitos_ligado[] das Metades).
# Efeito: {gancho, filtro, acao, params, pilha{modo: linear|decrescente|teto|recarga, fatores}, alvo_efeito}.

const RARIDADES := ["chumbo", "cobre", "prata", "ouro_goela", "amaldicoada"]
const MATERIAS := ["gelo", "estalo", "agua", "brasa", "sal", "esporo", "fundo", "neutra"]
const ESTILOS := ["fio", "passo", "oracao", "laco", "peso"]
const PAPEIS := ["fonte", "ponte", "colheita"]
const GANCHOS := ["passivo", "pre_hit", "on_hit", "on_kill", "on_dodge", "on_skill", "on_skill_acertou", "on_reaction",
	"on_status_aplicado", "on_status_absorveu", "on_aliado_ferido", "on_reviver", "on_fase_respiracao", "on_carga_mudou"]
const MODOS := ["linear", "decrescente", "teto", "recarga"]
# categoria de cada ação: ordem dentro de um gancho = mod, depois gatilho, depois colheita
const ACOES := {
	"mod_stat": "mod", "mult_dano": "mod", "aplicar_materia": "mod", "chance_materia": "mod", "critico": "mod",
	"gastar_juramento": "mod", "bloquear_acao": "mod",
	"disparar_reacao": "gatilho", "pintar_celula": "gatilho", "estender_status": "gatilho", "carregar_proximo_golpe": "gatilho",
	"atordoar_extra": "gatilho", "empurrar_para_celula": "gatilho", "buff": "gatilho", "explodir": "gatilho",
	"rastro_celulas": "gatilho", "lascas": "gatilho", "parar_tempo": "gatilho",
	"curar": "colheita", "recarga_devolver": "colheita", "juramento": "colheita", "escudo": "colheita",
}
const ORDEM_CAT := {"mod": 0, "gatilho": 1, "colheita": 2}
const CORES_MATERIA := {"gelo": Color(0.55, 0.86, 1.0), "estalo": Color(0.45, 0.88, 1.0), "agua": Color(0.3, 0.55, 0.95),
	"brasa": Color(1.0, 0.5, 0.18), "sal": Color(0.96, 0.94, 0.86), "esporo": Color(0.45, 1.0, 0.6), "fundo": Color(0.42, 0.22, 0.5),
	"neutra": Color(0.78, 0.74, 0.66)}
const CORES_RARIDADE := {"chumbo": Color(0.52, 0.55, 0.6), "cobre": Color(0.8, 0.48, 0.26), "prata": Color(0.82, 0.88, 0.96),
	"ouro_goela": Color(0.85, 0.82, 0.32), "amaldicoada": Color(0.08, 0.06, 0.08)}
const NOME_MATERIA := {"gelo": "Gelo", "estalo": "Estalo", "agua": "Água", "brasa": "Brasa", "sal": "Sal", "esporo": "Esporo", "fundo": "Fundo", "neutra": "Neutra"}
const NOME_ESTILO := {"fio": "Fio", "passo": "Passo", "oracao": "Oração", "laco": "Laço", "peso": "Peso"}
const NOME_RARIDADE := {"chumbo": "Chumbo", "cobre": "Cobre", "prata": "Prata", "ouro_goela": "Ouro-de-Goela", "amaldicoada": "Amaldiçoada"}

var defs := {}
var conjuntos := {}
var sorteio := {}
var erros: Array = []
var carregado := false

func _ready() -> void:
	carregar()

func _ler(path: String):
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func carregar(raiz := "res://dados") -> void:
	defs.clear(); conjuntos.clear(); erros.clear()
	var ids: Array = []
	var ind = _ler(raiz + "/penduricalhos/_indice.json")
	if ind is Dictionary:
		ids = ind.get("ids", [])
	else:
		var da := DirAccess.open(raiz + "/penduricalhos")
		if da:
			for f in da.get_files():
				if f.ends_with(".json") and not f.begins_with("_"):
					ids.append(f.get_basename())
	for id in ids:
		var d = _ler("%s/penduricalhos/%s.json" % [raiz, id])
		if not d is Dictionary:
			erros.append("%s: arquivo ausente ou JSON inválido" % id)
			continue
		var e := validar(d)
		if not e.is_empty():
			erros.append_array(e)
			continue
		defs[StringName(d["id"])] = d
	var cj = _ler(raiz + "/conjuntos.json")
	if cj is Array:
		for c in cj:
			for lim in (c.get("limiares", {}) as Dictionary):
				for ef in c["limiares"][lim]:
					erros.append_array(_validar_efeito(ef, "conjunto " + String(c.get("id", "?"))))
			conjuntos[StringName(c["id"])] = c
	else:
		erros.append("conjuntos.json ausente")
	var so = _ler(raiz + "/sorteio.json")
	if so is Dictionary:
		sorteio = so
	else:
		erros.append("sorteio.json ausente")
	carregado = true
	for e in erros:
		push_error("Penduricalhos: " + String(e))
	if OS.is_debug_build() and not erros.is_empty():
		assert(false, "dados de Penduricalhos inválidos: %s" % [erros])
	print("BANCO penduricalhos=%d conjuntos=%d erros=%d" % [defs.size(), conjuntos.size(), erros.size()])

func validar(d: Dictionary) -> Array:
	var e: Array = []
	var id := String(d.get("id", ""))
	for k in ["id", "nome", "raridade", "materia", "estilo", "papel", "pilha_max", "texto_curto", "efeitos"]:
		if not d.has(k):
			e.append("%s: falta o campo '%s'" % [id, k])
	if not e.is_empty():
		return e
	if not String(d["raridade"]) in RARIDADES: e.append("%s: raridade '%s'" % [id, d["raridade"]])
	if not String(d["materia"]) in MATERIAS: e.append("%s: materia '%s'" % [id, d["materia"]])
	if not String(d["estilo"]) in ESTILOS: e.append("%s: estilo '%s'" % [id, d["estilo"]])
	if not String(d["papel"]) in PAPEIS: e.append("%s: papel '%s'" % [id, d["papel"]])
	if int(d["pilha_max"]) < 1 or int(d["pilha_max"]) > 3: e.append("%s: pilha_max %s" % [id, d["pilha_max"]])
	if d.get("metade_de") != null:
		var m: Dictionary = d["metade_de"]
		if not m.has("par") or not m.has("distancia_max"): e.append("%s: metade_de sem par/distancia_max" % id)
	if d.get("maldicao") != null:
		var ml: Dictionary = d["maldicao"]
		for k in ["preco", "escopo", "quebra", "apos_quebra"]:
			if not ml.has(k): e.append("%s: maldicao sem '%s'" % [id, k])
		if String(d["raridade"]) != "amaldicoada": e.append("%s: maldição fora da raridade amaldicoada" % id)
		for ef in ml.get("preco", []):
			e.append_array(_validar_efeito(ef, id + " (preço)"))
	for ef in d["efeitos"]:
		e.append_array(_validar_efeito(ef, id))
	for ef in d.get("efeitos_ligado", []):
		e.append_array(_validar_efeito(ef, id + " (ligado)"))
	return e

func _validar_efeito(ef: Dictionary, onde: String) -> Array:
	var e: Array = []
	for k in ["gancho", "filtro", "acao", "params", "pilha"]:
		if not ef.has(k):
			e.append("%s: efeito sem '%s'" % [onde, k])
	if not e.is_empty():
		return e
	if not String(ef["gancho"]) in GANCHOS: e.append("%s: gancho '%s'" % [onde, ef["gancho"]])
	if not ACOES.has(String(ef["acao"])): e.append("%s: ação '%s'" % [onde, ef["acao"]])
	if not String((ef["pilha"] as Dictionary).get("modo", "")) in MODOS: e.append("%s: modo de pilha '%s'" % [onde, ef["pilha"]])
	if String(ef["acao"]) == "mod_stat" and not (ef["params"] as Dictionary).has("stat"): e.append("%s: mod_stat sem stat" % onde)
	return e

func get_def(id) -> Dictionary:
	return defs.get(StringName(id), {})

func ids() -> Array:
	return defs.keys()

func categoria(acao: String) -> String:
	return ACOES.get(acao, "gatilho")
