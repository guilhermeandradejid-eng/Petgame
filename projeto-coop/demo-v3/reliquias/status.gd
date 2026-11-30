extends Node
# Status de uma entidade (herói ou inimigo): Node filho chamado "Status". Cada entrada:
#   {id, fonte, forca, restante (s), pilhas, dados}
# A cena chama passo(dt) com o tempo da HISTÓRIA (o hit-stop congela os status junto com o golpe).
# Escala da demo: dano em golpes (golpe leve = 1); os números do design entram x0,1.
const DEF := {
	"molhado": {"dur": 6.0},                       # conduz a Corrente; apaga a queimadura
	"queimando": {"dur": 4.0, "dps": 0.35},        # dano por segundo; não acumula, renova
	"congelado": {"dur": 2.0},                     # parado; Estalo ou golpe pesado estilhaça; chefes 40%
	"gelado": {"dur": 3.0, "lento": 0.5},          # 1ª camada de Gelo sem água: lento; a 2ª congela
	"casca_gelo": {"dur": 3.0, "absorve": 4.0},    # aliado: absorve 4 (40 no design), anula Corrente/Estática; derrete
	"eletrificado": {"dur": 0.6},                  # atordoado curto; encadeia em molhados
	"atordoado": {"dur": 1.0},
	"preso": {"dur": 1.5},
	"consagrado": {"dur": 6.0},
	"esporado": {"dur": 6.0},
	"afundado": {"dur": 6.0},
	"juramento": {"dur": 9999.0, "max": 5},
	"escudo": {"dur": 5.0, "absorve": 2.0},
	"armadura": {"dur": 4.0, "reduz": 0.5},
	# v4 Santuário (Bênção do Clérigo): dentro do círculo. Aliado: -30% de dano; inimigo: anda a 60%. A cena renova
	# enquanto a entidade está dentro (some 0,3 s depois de sair).
	"santuario": {"dur": 0.3, "reduz": 0.3, "lento": 0.6},
}
signal aplicado(id: StringName, entrada: Dictionary)
signal removido(id: StringName)
signal absorveu(id: StringName, materia: StringName, quantidade: float)

var dono: Node3D
var entradas := {}
var chefe := false
var _rede := {}      # replicável: {id: [restante, pilhas]}

static func de(no: Node) -> Node:
	if no == null or not is_instance_valid(no):
		return null
	return no.get_node_or_null("Status")

func _ready() -> void:
	name = "Status"
	if dono == null:
		dono = get_parent()

func aplicar(id: StringName, fonte: Node, duracao: float, forca := 1.0, pilhas := 1) -> void:
	var d: Dictionary = DEF.get(String(id), {})
	if duracao <= 0.0:
		duracao = float(d.get("dur", 1.0))
	if chefe and (id == &"congelado" or id == &"preso"):
		duracao *= 0.4
	var novo := not entradas.has(id)
	if novo:
		var e := {"id": id, "fonte": fonte, "forca": forca, "restante": duracao, "pilhas": mini(pilhas, int(d.get("max", 99))), "dados": {}, "dur0": duracao}
		if d.has("absorve"):
			e["dados"]["hp"] = float(d["absorve"]) * forca
		entradas[id] = e
	else:
		var e2: Dictionary = entradas[id]
		e2["restante"] = maxf(float(e2["restante"]), duracao)
		e2["dur0"] = maxf(float(e2["dur0"]), duracao)
		e2["pilhas"] = mini(int(e2["pilhas"]) + pilhas, int(d.get("max", 99)))
		e2["forca"] = maxf(float(e2["forca"]), forca)
		e2["fonte"] = fonte
		if d.has("absorve"):
			e2["dados"]["hp"] = maxf(float(e2["dados"].get("hp", 0.0)), float(d["absorve"]) * forca)
	_rede[id] = [entradas[id]["restante"], entradas[id]["pilhas"]]
	aplicado.emit(id, entradas[id])
	var bc = Engine.get_main_loop().root.get_node_or_null("BarramentoCombate") if Engine.get_main_loop() else null
	if bc:
		bc.emitir("on_status_aplicado", {"fonte": fonte, "alvo": dono, "status": String(id), "duracao": duracao, "novo": novo,
			"posicao": dono.global_position if dono is Node3D else Vector3.ZERO})

func remover(id: StringName) -> void:
	if entradas.erase(id):
		_rede.erase(id)
		removido.emit(id)

func tem(id: StringName) -> bool:
	return entradas.has(id)

func restante(id: StringName) -> float:
	return float(entradas[id]["restante"]) if entradas.has(id) else 0.0

func pilhas(id: StringName) -> int:
	return int(entradas[id]["pilhas"]) if entradas.has(id) else 0

func estender(id: StringName, segundos: float) -> void:
	if entradas.has(id):
		entradas[id]["restante"] = float(entradas[id]["restante"]) + segundos
		entradas[id]["dur0"] = float(entradas[id]["dur0"]) + segundos

# devolve o que SOBROU depois da casca/escudo. A Casca de Gelo anula a matéria Estalo (Corrente, Estática Morta)
# por inteiro; o resto do dano gasta o "hp" da casca (4 = 40 no design) e a casca quebra quando acaba.
func absorver(materia: StringName, quantidade: float, conduz := false) -> float:
	var sobra := quantidade
	for sid in [&"casca_gelo", &"escudo"]:
		if not entradas.has(sid) or sobra <= 0.0:
			continue
		var e: Dictionary = entradas[sid]
		if sid == &"casca_gelo" and (materia == &"estalo" or materia == &"estatica") and not conduz:
			absorveu.emit(sid, materia, sobra)
			_avisar_absorveu(sid, materia, sobra, e)
			return 0.0
		var hp: float = float(e["dados"].get("hp", 0.0))
		var usa := minf(hp, sobra)
		e["dados"]["hp"] = hp - usa
		sobra -= usa
		absorveu.emit(sid, materia, usa)
		_avisar_absorveu(sid, materia, usa, e)
		if float(e["dados"]["hp"]) <= 0.001:
			remover(sid)
	return sobra

func _avisar_absorveu(sid: StringName, materia: StringName, q: float, e: Dictionary) -> void:
	var bc = Engine.get_main_loop().root.get_node_or_null("BarramentoCombate")
	if bc:
		bc.emitir("on_status_absorveu", {"fonte": dono, "alvo": dono, "status": String(sid), "materia_absorvida": String(materia), "quantidade": q,
			"fonte_status": e.get("fonte"), "portador": dono, "posicao": dono.global_position if dono is Node3D else Vector3.ZERO})

func passo(dt: float) -> Array:
	# devolve [[id, dano]] dos status com dano por segundo (a cena aplica)
	var danos: Array = []
	for id in entradas.keys():
		var e: Dictionary = entradas[id]
		e["restante"] = float(e["restante"]) - dt
		var d: Dictionary = DEF.get(String(id), {})
		if d.has("dps") and dt > 0.0:
			danos.append([id, float(d["dps"]) * float(e["forca"]) * dt, e.get("fonte")])
		if float(e["restante"]) <= 0.0:
			remover(id)
		else:
			_rede[id] = [e["restante"], e["pilhas"]]
	return danos

func limpar() -> void:
	for id in entradas.keys():
		remover(id)

func lista() -> Array:
	return entradas.keys()
