extends Node
# Autoload Quimica: a TABELA DE REAÇÕES de matéria (sem resina: o Gelo entrou no lugar), as células de chão pintadas
# e o Veio do andar. A cena aplica uma matéria com aplicar(materia, alvo, fonte, forca, ctx); a Quimica olha os status
# do alvo (e o chão embaixo dele), decide a reação e a dispara: emite reacao_disparada, passa pelo BarramentoCombate
# (gancho on_reaction, que alimenta os Penduricalhos) e chama executor.reacao_<nome>(ctx) para o efeito no mundo.
#
#   Matéria nova   + estado do alvo            = reação
#   Gelo   (aliado)                            = casca_gelo   Casca de Gelo: absorve 4, anula Corrente e Estática; 3 s
#   Gelo           + molhado / na água         = congelar     2 s parado (chefe 40%); na poça: chão de gelo 6 s
#   Gelo           + gelado (2ª camada)        = congelar     (sem água: a 1ª flecha deixa "gelado", lento)
#   Gelo           + queimando                 = vapor        nuvem 4 m por 5 s: esconde e escalda 0,6/s
#   Gelo           + esporado                  = geada_fungica  lentidão 40% em 3 m por 4 s
#   Gelo           + chão de sal               = salmoura     parede de sal e gelo 3 x 1,5 m por 8 s
#   Gelo           + chão de fundo / afundado  = gelo_negro   (ruim) todos escorregam 2 m para o centro
#   Estalo         + congelado                 = estilhaco    4,5 de dano (45 no design), lascas em 2 m
#   Estalo         + molhado / na água         = corrente     atordoa e salta para molhados vizinhos
#   Estalo         + Casca de Gelo (aliado)    = absorvida (a casca acende e devolve uma faísca)
#   Brasa          + molhado                   = apaga (vira um sopro de vapor)
#   Água           + queimando                 = apaga
signal reacao_disparada(reacao: String, ctx: Dictionary)

const REACOES := ["casca_gelo", "congelar", "vapor", "estilhaco", "salmoura", "geada_fungica", "gelo_negro", "corrente",
	"apaga", "clarao"]
const VEIOS := {
	"": {"nome": "Sem Veio"},
	"degelo": {"nome": "Degelo", "texto": "A Casca de Gelo em aliado cura 0,4/s enquanto derrete."},
	"cinza_fria": {"nome": "Cinza Fria", "texto": "A queimadura dura metade."},
	"agua_viva": {"nome": "Água Viva", "texto": "Poças pintadas duram +3 s."},
}

var executor: Object = null
var celulas: Array = []          # [{materia, p: Vector3, R, ate: s}]
var veio := ""
var tempo := 0.0
var log_ativo := false

func _ready() -> void:
	name = "Quimica"

func passo(dt: float) -> void:
	tempo += dt
	celulas = celulas.filter(func(c): return float(c["ate"]) > tempo)

func pintar_celula(materia: String, p: Vector3, R: float, dur: float, fonte = null) -> Dictionary:
	if veio == "agua_viva" and materia == "agua":
		dur += 3.0
	# gelo em cima de água congela a água (a célula vira gelo)
	if materia == "gelo":
		for c in celulas:
			if c["materia"] == "agua" and Vector2(c["p"].x - p.x, c["p"].z - p.z).length() < float(c["R"]) + R:
				c["materia"] = "gelo"; c["ate"] = tempo + maxf(dur, 6.0)
	var c2 := {"materia": materia, "p": p, "R": R, "ate": tempo + dur, "fonte": fonte, "t0": tempo}
	celulas.append(c2)
	if executor != null and executor.has_method("celula_pintada"):
		executor.celula_pintada(c2)
	return c2

func celula_em(p: Vector3, materia := "") -> Dictionary:
	var melhor := {}
	for c in celulas:
		if materia != "" and c["materia"] != materia:
			continue
		if Vector2(c["p"].x - p.x, c["p"].z - p.z).length() <= float(c["R"]):
			melhor = c
	return melhor

func _status(no: Node) -> Node:
	return no.get_node_or_null("Status") if no != null and is_instance_valid(no) else null

func _molhado(alvo: Node3D, st: Node) -> bool:
	if st != null and st.tem(&"molhado"):
		return true
	if not celula_em(alvo.global_position, "agua").is_empty():
		return true
	return executor != null and executor.has_method("na_agua_no") and executor.na_agua_no(alvo)

# aplica uma matéria a um alvo; devolve o nome da reação disparada ("" se só pintou o status)
func aplicar(materia: String, alvo: Node3D, fonte: Node, forca := 1.0, ctx := {}) -> String:
	if alvo == null or not is_instance_valid(alvo) or materia == "" or materia == "neutra":
		return ""
	var st := _status(alvo)
	if st == null:
		return ""
	var aliado: bool = alvo.get_node_or_null("Cinto") != null
	var base := {"fonte": fonte, "alvo": alvo, "materia": materia, "forca": forca, "posicao": alvo.global_position,
		"participantes": [fonte, alvo], "profundidade": int(ctx.get("profundidade", 0))}
	if aliado:
		match materia:
			"gelo":
				if fonte != alvo:
					return disparar("casca_gelo", base)
			"estalo":
				return ""
		return ""
	match materia:
		"gelo":
			if st.tem(&"congelado"):
				st.estender(&"congelado", 0.5)
				return ""
			if st.tem(&"queimando"):
				st.remover(&"queimando")
				return disparar("vapor", base)
			if st.tem(&"esporado"):
				return disparar("geada_fungica", base)
			var cel := celula_em(alvo.global_position)
			if not cel.is_empty() and cel["materia"] == "sal":
				return disparar("salmoura", base)
			if (not cel.is_empty() and cel["materia"] == "fundo") or st.tem(&"afundado"):
				return disparar("gelo_negro", base)
			if _molhado(alvo, st) or st.tem(&"gelado"):
				st.remover(&"gelado"); st.remover(&"molhado")
				return disparar("congelar", base)
			st.aplicar(&"gelado", fonte, 3.0, forca)
		"estalo":
			if st.tem(&"congelado"):
				st.remover(&"congelado")
				return disparar("estilhaco", base)
			if _molhado(alvo, st):
				return disparar("corrente", base)
			st.aplicar(&"eletrificado", fonte, 0.6, forca)
		"agua":
			if st.tem(&"queimando"):
				st.remover(&"queimando")
				return disparar("apaga", base)
			st.aplicar(&"molhado", fonte, 6.0, forca)
		"brasa":
			if st.tem(&"congelado"):
				st.remover(&"congelado")
				return disparar("vapor", base)
			if st.tem(&"molhado") and not _fonte_stat(fonte, "queima_na_agua"):
				st.remover(&"molhado")
				return disparar("apaga", base)
			st.aplicar(&"queimando", fonte, 2.0 if veio == "cinza_fria" else 4.0, forca)
		"sal":
			st.aplicar(&"consagrado", fonte, 6.0, forca)
		"esporo":
			st.aplicar(&"esporado", fonte, 6.0, forca)
		"fundo":
			st.aplicar(&"afundado", fonte, 6.0, forca)
	return ""

func _fonte_stat(fonte, nome: String) -> bool:
	var c = fonte.get_node_or_null("Cinto") if fonte != null and is_instance_valid(fonte) else null
	return c != null and c.stat(nome) > 0.0

func disparar(reacao: String, ctx: Dictionary) -> String:
	ctx["reacao"] = reacao
	if not ctx.has("forca"):
		ctx["forca"] = 1.0
	var mats := {"casca_gelo": ["gelo"], "congelar": ["gelo", "agua"], "vapor": ["gelo", "brasa"], "estilhaco": ["gelo", "estalo"],
		"salmoura": ["gelo", "sal"], "geada_fungica": ["gelo", "esporo"], "gelo_negro": ["gelo", "fundo"], "corrente": ["estalo", "agua"],
		"apaga": ["agua", "brasa"], "clarao": ["brasa", "sal"]}
	ctx["materias_reacao"] = mats.get(reacao, [])
	if not ctx.has("celulas"):
		ctx["celulas"] = []
	if log_ativo:
		print("QUIMICA reação ", reacao, " prof ", ctx.get("profundidade", 0))
	if executor != null and executor.has_method("reacao_" + reacao):
		executor.call("reacao_" + reacao, ctx)
	reacao_disparada.emit(reacao, ctx)
	var bc = get_tree().root.get_node_or_null("BarramentoCombate") if is_inside_tree() else null
	if bc:
		var c2 := ctx.duplicate()
		bc.emitir("on_reaction", c2)
	return reacao
