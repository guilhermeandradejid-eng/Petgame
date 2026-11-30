extends Node
# Autoload BarramentoCombate: todos os eventos de combate passam por aqui como GANCHOS com um dicionário de contexto
# (ctx) de chaves fixas: fonte, alvo, dano, materia, forca, posicao, tags (+ extras de cada gancho, veja COMBATE.md).
# Para cada gancho roda os efeitos dos Penduricalhos dos cintos envolvidos, na ordem: mod -> gatilho -> colheita
# (empate: ordem de chegada no cinto). Os efeitos 'pre_*' podem MUDAR o ctx (dano, matérias, crítico).
# Ações que mexem no mundo são executadas pelo 'executor' (a cena de combate): executor.reliq_<acao>(heroi, it, ctx).
# Anti-laço: um efeito disparado por outro leva ctx.profundidade + 1; acima de 3 nada roda; e cada efeito tem
# recarga interna (padrão 0,5 s nos que disparam reação).
signal gancho(nome: String, ctx: Dictionary)
signal disparou(cinto: Node, id: StringName, acao: String)

const PROF_MAX := 3
const RECARGA_PADRAO := 0.5

var executor: Object = null
var cintos: Array = []
var tempo := 0.0                 # relógio em segundos (a cena avança com o tempo da história)
var rng := RandomNumberGenerator.new()
var _recargas := {}
var log_ativo := false
var contagem := {}               # gancho -> vezes (testes e depuração)

func _ready() -> void:
	name = "BarramentoCombate"
	rng.seed = 1

func registrar(c: Node) -> void:
	if not c in cintos:
		cintos.append(c)

func remover_cinto(c: Node) -> void:
	cintos.erase(c)

func cinto_de(no) -> Node:
	if no == null or not is_instance_valid(no):
		return null
	return no.get_node_or_null("Cinto")

func avancar(dt: float) -> void:
	tempo += dt

func ctx_novo(extra := {}) -> Dictionary:
	var c := {"fonte": null, "alvo": null, "dano": 0.0, "materia": "", "forca": 1.0, "posicao": Vector3.ZERO, "tags": [],
		"profundidade": 0, "materias": []}
	c.merge(extra, true)
	return c

# quais cintos ouvem cada gancho
func _ouvintes(nome: String, ctx: Dictionary) -> Array:
	match nome:
		"on_aliado_ferido", "on_reaction", "on_status_absorveu", "on_fase_respiracao", "on_reviver", "on_status_aplicado":
			return cintos.duplicate()
	var c = cinto_de(ctx.get("fonte"))
	return [c] if c != null else []

func emitir(nome: String, ctx: Dictionary) -> Dictionary:
	for k in ["fonte", "alvo", "dano", "materia", "forca", "posicao", "tags", "profundidade", "materias"]:
		if not ctx.has(k):
			ctx[k] = ctx_novo()[k]
	contagem[nome] = int(contagem.get(nome, 0)) + 1
	if int(ctx["profundidade"]) > PROF_MAX:
		if log_ativo:
			print("BARRAMENTO corte de laço em ", nome, " profundidade ", ctx["profundidade"])
		return ctx
	var itens: Array = []
	for c in _ouvintes(nome, ctx):
		if not is_instance_valid(c):
			continue
		var ci: int = cintos.find(c)
		for it in c.efeitos(nome):
			it["cinto"] = c
			it["ci"] = ci
			itens.append(it)
	itens.sort_custom(func(a, b):
		var oa: int = BancoPenduricalhos.ORDEM_CAT.get(a["cat"], 1)
		var ob: int = BancoPenduricalhos.ORDEM_CAT.get(b["cat"], 1)
		if oa != ob:
			return oa < ob
		if int(a["ci"]) != int(b["ci"]):
			return int(a["ci"]) < int(b["ci"])
		return int(a["ordem"]) < int(b["ordem"]))
	for it in itens:
		var c: Node = it["cinto"]
		var ef: Dictionary = it["ef"]
		if not filtro_ok(ef.get("filtro", {}), ctx, c):
			continue
		var chave := "%d:%s:%s:%s" % [c.get_instance_id(), it["id"], ef["gancho"], ef["acao"]]
		var rec := float(ef.get("recarga_interna", RECARGA_PADRAO if String(ef["acao"]) == "disparar_reacao" else 0.0))
		if String((ef.get("pilha", {}) as Dictionary).get("modo", "")) == "recarga":
			rec = c.valor_empilhado(rec, "recarga", int(it["n"]), ef["pilha"].get("fatores", []))
		if rec > 0.0:
			if tempo < float(_recargas.get(chave, -1.0)):
				continue
			_recargas[chave] = tempo + rec
		_executar(it, ctx, c)
	# maldições: o evento de quebra conta
	for c in cintos:
		for id in c.maldicoes.keys():
			var m: Dictionary = c.maldicoes[id]
			if m["quebrada"]:
				continue
			var q: Dictionary = BancoPenduricalhos.get_def(id)["maldicao"]["quebra"]
			if String(q["evento"]) == nome and filtro_ok(q.get("filtro", {}), ctx, c):
				var conta_fonte: bool = not q.get("filtro", {}).has("fonte") or ctx.get("fonte") == c.heroi
				if conta_fonte:
					c.contar_maldicao(id)
	gancho.emit(nome, ctx)
	return ctx

func _executar(it: Dictionary, ctx: Dictionary, c: Node) -> void:
	var ef: Dictionary = it["ef"]
	var acao := String(ef["acao"])
	var p: Dictionary = ef.get("params", {})
	var v: float = it["valor"]
	var feito := true
	match acao:
		"mod_stat":
			feito = false
		"mult_dano":
			ctx["dano"] = float(ctx["dano"]) * (1.0 + v / 100.0)
		"aplicar_materia":
			(ctx["materias"] as Array).append({"materia": String(p["materia"]), "forca": float(p.get("forca", 1.0)) * (1.0 + 0.25 * (int(it["n"]) - 1))})
		"chance_materia":
			if rng.randf() * 100.0 < v:
				(ctx["materias"] as Array).append({"materia": String(p["materia"]), "forca": float(p.get("forca", 1.0))})
			else:
				feito = false
		"critico":
			if rng.randf() * 100.0 < v:
				ctx["dano"] = float(ctx["dano"]) * float(p.get("mult", 2.0))
				ctx["e_critico"] = true
			else:
				feito = false
		"juramento":
			c.juramento = mini(c.juramento + 1, int(p.get("max", 5)))
		"gastar_juramento":
			if c.juramento > 0:
				ctx["dano"] = float(ctx["dano"]) * (1.0 + float(p.get("pct", 6)) * c.juramento / 100.0)
				ctx["juramento_gasto"] = c.juramento
				c.juramento = 0
			else:
				feito = false
		"bloquear_acao":
			c.bloqueios[String(p["acao"])] = true
		_:
			if executor != null and executor.has_method("reliq_" + acao):
				executor.call("reliq_" + acao, c.heroi, it, ctx)
			else:
				feito = false
	if feito:
		disparou.emit(c, StringName(it["id"]), acao)
		if log_ativo:
			print("BARRAMENTO %s -> %s %s (v=%.2f)" % [ef["gancho"], it["id"], acao, v])

func _alvo_status(ctx: Dictionary, s: String) -> bool:
	var a = ctx.get("alvo")
	if a == null or not is_instance_valid(a):
		return false
	var st = a.get_node_or_null("Status")
	return st != null and st.tem(StringName(s))

func filtro_ok(f: Dictionary, ctx: Dictionary, c: Node) -> bool:
	for k in f:
		var v = f[k]
		match k:
			"status":
				var lst: Array = v if v is Array else [v]
				var ok := false
				for s in lst:
					if _alvo_status(ctx, String(s)):
						ok = true
				if not ok:
					return false
			"tecnica_id":
				var lst2: Array = v if v is Array else [v]
				if not String(ctx.get("tecnica_id", "")) in lst2:
					return false
			"tecnica":
				if (String(ctx.get("tecnica_id", "")) != "") != bool(v):
					return false
			"fonte":
				if v == "eu" and ctx.get("fonte") != c.heroi:
					return false
			"fonte_status":
				if v == "eu" and ctx.get("fonte_status") != c.heroi:
					return false
			"alvo":
				if v == "aliado":
					var a = ctx.get("alvo")
					if a == null or a == c.heroi or a.get_node_or_null("Cinto") == null:
						return false
			"materia":
				var ms: Array = [String(ctx.get("materia", ""))]
				for m in ctx.get("materias", []):
					ms.append(String(m["materia"] if m is Dictionary else m))
				for m in ctx.get("materias_reacao", []):
					ms.append(String(m))
				if not String(v) in ms:
					return false
			"distancia":
				if float(ctx.get("distancia", 999.0)) > float(v):
					return false
			"parceiro_acertou_s":
				if executor == null or not executor.has_method("parceiro_acertou"):
					return false
				if not executor.parceiro_acertou(c.heroi, ctx, float(v)):
					return false
			_:
				if ctx.get(k) != v:
					if typeof(v) == TYPE_BOOL and bool(ctx.get(k, false)) == v:
						continue
					if (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and float(ctx.get(k, -999999)) == float(v):
						continue
					return false
	return true
