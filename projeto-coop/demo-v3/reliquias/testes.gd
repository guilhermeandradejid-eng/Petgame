extends SceneTree
# Testes automáticos do sistema de Penduricalhos (sem gráficos):
#   godot --headless --path demo -s res://reliquias/testes.gd
# 1) empilhar além de pilha_max devolve false e não muda nada; 2) valor_empilhado nos modos linear, decrescente,
# teto e recarga; 3) o laço Estilhaço -> Corrente -> Congelar -> Estilhaço para na profundidade 3;
# 4) Amaldiçoada: a quebra remove o preço e escala o benefício; 5) sorteio com semente fixa repete as 3 cartas e
# respeita a garantia de Prata; 6) conjuntos e stat(); 7) Status: casca absorve Estalo e dano.
const Cinto = preload("res://reliquias/cinto.gd")
const Status = preload("res://reliquias/status.gd")
var falhas := 0
var oks := 0

func checa(cond: bool, txt: String) -> void:
	if cond:
		oks += 1
		print("  ok   ", txt)
	else:
		falhas += 1
		print("  FALHA ", txt)

func heroi_fake(nome: String) -> Node3D:
	var sc := GDScript.new()
	sc.source_code = "extends Node3D\nvar nome := \"\"\n"
	sc.reload()
	var h: Node3D = Node3D.new()
	h.set_script(sc)
	h.set("nome", nome)
	root.add_child(h)
	var c = Cinto.new(); c.classe = nome; c.heroi = h
	h.add_child(c)
	var st = Status.new(); st.dono = h
	h.add_child(st)
	return h

func _initialize() -> void:
	await process_frame
	var B = root.get_node("BancoPenduricalhos")
	var BC = root.get_node("BarramentoCombate")
	var Q = root.get_node("Quimica")
	var S = root.get_node("Sorteio")
	print("TESTES penduricalhos: %d carregados, erros de esquema: %d" % [B.ids().size(), B.erros.size()])
	checa(B.erros.is_empty() and B.ids().size() >= 20, "esquema válido e pelo menos 20 Penduricalhos (%d)" % B.ids().size())
	var n30 := 0
	for id in B.ids():
		if B.get_def(id).get("numero_design") != null:
			n30 += 1
	checa(n30 >= 20, "pelo menos 20 dos 30 do design (%d)" % n30)
	# --- 1. pilha
	print("1) limite de pilha")
	var a := heroi_fake("arqueira")
	var ca = a.get_node("Cinto")
	checa(ca.conceder(&"agulha_sincelo"), "1ª cópia entra")
	checa(ca.conceder(&"agulha_sincelo"), "2ª cópia empilha")
	checa(ca.conceder(&"agulha_sincelo"), "3ª cópia empilha")
	var livres0: int = ca.espacos_livres()
	checa(not ca.conceder(&"agulha_sincelo"), "4ª cópia devolve false (pilha_max 3)")
	checa(ca.pilhas(&"agulha_sincelo") == 3 and ca.espacos_livres() == livres0, "nada mudou depois do false")
	checa(livres0 == 3, "cópias ocupam o MESMO espaço (livres=%d)" % livres0)
	checa(not ca.conceder(&"esporao_arauto"), "relíquia de outra classe não entra")
	for id in [&"dente_rachado", &"carvao_bolso", &"fio_cobre_torcido"]:
		ca.conceder(id)
	checa(ca.espacos_livres() == 0 and not ca.conceder(&"cantil_furado"), "cinto cheio (4 espaços) devolve false")
	# --- 2. valor_empilhado
	print("2) valor_empilhado")
	checa(is_equal_approx(Cinto.valor_empilhado(15.0, "linear", 3), 45.0), "linear 15 x3 = 45")
	checa(is_equal_approx(Cinto.valor_empilhado(2.0, "decrescente", 3), 2.0 * 2.2), "decrescente 2 x (1+0,7+0,5) = 4,4")
	checa(is_equal_approx(Cinto.valor_empilhado(25.0, "teto", 3, [60.0]), 60.0), "chance 25 x3 com teto 60 = 60")
	checa(is_equal_approx(Cinto.valor_empilhado(15.0, "teto", 2, [60.0]), 30.0), "chance 15 x2 = 30 (abaixo do teto)")
	checa(is_equal_approx(Cinto.valor_empilhado(6.0, "recarga", 3, [0.8]), 6.0 * 0.64), "recarga 6 s com 3 cópias = 3,84 s (-20% por cópia)")
	checa(ca.nivel_conjunto(&"fio") == 3 and ca.nivel_conjunto(&"gelo") == 2, "conjuntos: Fio 3, Gelo 2")
	checa(is_equal_approx(ca.stat("congelar_dur_s"), 0.5), "stat() do conjunto Gelo 2 = +0,5 s")
	# --- 3. laço com profundidade
	print("3) laço Estilhaço -> Corrente -> Congelar -> Estilhaço")
	var m := heroi_fake("maga")
	var cm = m.get_node("Cinto")
	var laco := {"estilhaco": "corrente", "corrente": "congelar", "congelar": "estilhaco"}
	for r in laco:
		var id := StringName("teste_laco_" + r)
		B.defs[id] = {"id": String(id), "nome": "teste", "raridade": "chumbo", "materia": "neutra", "estilo": "fio", "papel": "ponte", "pilha_max": 1,
			"texto_curto": "", "efeitos": [{"gancho": "on_reaction", "filtro": {"reacao": r}, "acao": "disparar_reacao", "params": {"reacao": laco[r], "forca": 1.0},
			"pilha": {"modo": "linear", "fatores": []}, "alvo_efeito": "auto", "recarga_interna": 0.0}]}
		cm.conceder(id, &"teste")
	var reacoes: Array = []
	var exec := Exec.new()
	exec.Q = Q
	BC.executor = exec
	Q.executor = null
	var cb := func(r, ctx): reacoes.append([r, int(ctx.get("profundidade", 0))])
	Q.reacao_disparada.connect(cb)
	Q.disparar("estilhaco", {"fonte": m, "alvo": null, "profundidade": 0})
	Q.reacao_disparada.disconnect(cb)
	var prof_max := 0
	for x in reacoes:
		prof_max = maxi(prof_max, int(x[1]))
	print("   reações: ", reacoes)
	checa(reacoes.size() == 5 and prof_max == 4, "o laço roda 3 elos e corta acima da profundidade 3 (%d reações, prof máx %d)" % [reacoes.size(), prof_max])
	for r in laco:
		cm.remover(StringName("teste_laco_" + r)); B.defs.erase(StringName("teste_laco_" + r))
	# --- 4. maldição
	print("4) quebra de maldição")
	var c := heroi_fake("clerigo")
	var cc = c.get_node("Cinto")
	cc.conceder(&"dente_de_sino", &"altar")
	checa(is_equal_approx(cc.stat("recarga_tecnica_bonus"), 1.0) and is_equal_approx(cc.stat("dano_tecnica_pct"), 30.0), "benefício cheio: recarga x2, +30%")
	BC.emitir("on_fase_respiracao", {"fonte": c, "fase": "prende"})
	checa(cc.bloqueios.get("esquiva", false), "PREÇO ativo: na Prende a esquiva fica bloqueada")
	for i in 5:
		BC.emitir("on_skill_acertou", {"fonte": c, "fase": "prende", "sem_dano": true, "tecnica_id": "esmagamento"})
	checa(cc.maldicoes[&"dente_de_sino"]["quebrada"], "5 técnicas na Prende sem dano quebram a maldição")
	checa(is_equal_approx(cc.stat("recarga_tecnica_bonus"), 0.5) and is_equal_approx(cc.stat("dano_tecnica_pct"), 15.0), "benefício pela metade (recarga 1,5x, +15%%): %.2f / %.1f" % [cc.stat("recarga_tecnica_bonus"), cc.stat("dano_tecnica_pct")])
	cc.bloqueios.clear()
	BC.emitir("on_fase_respiracao", {"fonte": c, "fase": "prende"})
	checa(not cc.bloqueios.get("esquiva", false), "sem preço depois da quebra")
	# --- 5. sorteio
	print("5) sorteio com semente fixa e garantia de Prata")
	var k := heroi_fake("cavaleiro")
	S.iniciar_corrida(777, [k], false)
	var e1: Array = S.rolar_escolha(k, "bau")
	S.iniciar_corrida(777, [k], false)
	var e2: Array = S.rolar_escolha(k, "bau")
	print("   escolha: ", e1)
	checa(e1 == e2 and e1.size() == 3, "mesma semente, mesmas 3 cartas")
	var distintas := {}
	for id in e1:
		distintas[id] = true
	checa(distintas.size() == 3, "3 cartas diferentes")
	var ck = k.get_node("Cinto")
	var mats: Array = B.sorteio["materia_classe"]["cavaleiro"]
	var tem_mat := false
	for id in e1:
		if String(B.get_def(id)["materia"]) in mats:
			tem_mat = true
	checa(tem_mat, "pelo menos 1 carta da matéria da classe")
	# força a má sorte: só Chumbo/Cobre por 4 baús
	S.iniciar_corrida(99, [k], false)
	S.sem_prata = 4
	var e3: Array = S.rolar_escolha(k, "bau")
	var prata := false
	for id in e3:
		if String(B.get_def(id)["raridade"]) in ["prata", "ouro_goela"]:
			prata = true
	checa(prata, "depois de 4 baús sem Prata, a escolha traz Prata+ (%s)" % [e3])
	var sp := 0
	S.iniciar_corrida(5, [k], false)
	for i in 40:
		var ee: Array = S.rolar_escolha(k, "bau")
		var pr := false
		for id in ee:
			if String(B.get_def(id)["raridade"]) in ["prata", "ouro_goela"]:
				pr = true
		sp = 0 if pr else sp + 1
		if sp > 4:
			break
	checa(sp <= 4, "em 40 baús nunca passam 4 seguidos sem Prata")
	var cursed := false
	for id in S.candidatos(k, "bau"):
		if String(B.get_def(id)["raridade"]) == "amaldicoada":
			cursed = true
	checa(not cursed, "Amaldiçoada não sai em baú")
	checa(S.candidatos(k, "altar").size() >= 3, "o Altar só oferece Amaldiçoadas")
	# --- 6. Status
	print("6) Status e Casca de Gelo")
	var st = m.get_node("Status")
	st.aplicar(&"casca_gelo", a, 3.0)
	checa(is_equal_approx(st.absorver(&"estalo", 2.0), 0.0), "a casca anula o Estalo inteiro")
	var sobra: float = st.absorver(&"fisico", 5.0)
	checa(is_equal_approx(sobra, 1.0) and not st.tem(&"casca_gelo"), "a casca absorve 4 de dano e quebra (sobra 1)")
	# --- 7. Metade e desatar
	print("7) desatar para o colega")
	cm.conceder(&"meia_chave_sul")
	var leva: int = cm.desatar(&"meia_chave_sul", k)
	checa(leva == 1 and ck.tem(&"meia_chave_sul") and not cm.tem(&"meia_chave_sul"), "no mesmo andar passa inteiro para o colega")
	ck.andar_atual = 2
	ck.conceder(&"carvao_bolso"); ck.conceder(&"carvao_bolso")
	ck.andar_ganho[&"carvao_bolso"] = 1
	var leva2: int = ck.desatar(&"carvao_bolso", m)
	checa(leva2 == 1 and cm.pilhas(&"carvao_bolso") == 1, "em outro andar perde 1 cópia")
	print("TESTES fim: %d ok, %d falhas" % [oks, falhas])
	quit(1 if falhas > 0 else 0)

class Exec:
	var Q
	func reliq_disparar_reacao(_heroi, it: Dictionary, ctx: Dictionary) -> void:
		var p: Dictionary = it["ef"]["params"]
		Q.disparar(String(p["reacao"]), {"fonte": _heroi, "alvo": ctx.get("alvo"), "profundidade": int(ctx.get("profundidade", 0)) + 1})
