extends RefCounted
# Toca uma fila de golpes num boneco com hit-stop, cancelamento e avanço, lendo a ficha de cada golpe.
# No quadro de contato chama 'ao_contato' (o motor de juice, a reação do alvo, o som) — tudo no mesmo quadro.
var b                      # boneco
var fila: Array = []       # [[anim, cancelar_no_quadro_de_cancelamento: bool]]
var i := 0
var tf := 0.0              # tempo da ação atual em quadros
var congela := 0
var lento := 0             # quadros de câmera lenta restantes
var lento_k := 0.3
var ao_contato: Callable
var ao_fim: Callable
var parado := "idle"
var frente := Vector3(1, 0, 0)
var ativo := false
var feito := {}

func iniciar(boneco, lista: Array, dir: Vector3) -> void:
	b = boneco; fila = lista; i = 0; tf = 0.0; frente = dir; ativo = true; feito = {}

func atual() -> String:
	return fila[i][0] if ativo and i < fila.size() else parado

func ficha() -> Dictionary:
	return b.ficha(b.nome, atual())

func passo() -> bool:
	# devolve true se o boneco está congelado neste quadro
	if not ativo:
		tf += 1.0
		var d: float = b.dur(parado) * 60.0
		b.pose(parado, fmod(tf, max(d, 1.0)) / 60.0)
		return false
	if congela > 0:
		congela -= 1
		b.pose(atual(), tf / 60.0)
		return true
	var a := atual()
	var fc: Dictionary = ficha()
	var vel := 1.0
	if lento > 0:
		vel = lento_k; lento -= 1
	var t0 := tf
	tf += vel
	var c: float = fc.get("contato", -1)
	if c >= 0 and t0 < c and tf >= c and not feito.has(a + str(i)):
		tf = c
		feito[a + str(i)] = true
		congela = int(fc.get("hitstop", 0))
		if ao_contato.is_valid():
			ao_contato.call(self, a, fc)
		b.pose(a, tf / 60.0)
		return true
	var fim: float = b.dur(a) * 60.0
	var cancel: bool = fila[i][1]
	var ate: float = fc.get("cancelamento", fim) if cancel else fim
	if tf >= ate:
		if cancel and i + 1 < fila.size():
			# v3b: o passo do golpe acontece antes do cancelamento; o próximo golpe parte do lugar novo
			b.position += frente * float(fc.get("avanco", 0.0))
			i += 1; tf = 0.0
		else:
			# fim do golpe: o corpo avançou 'avanco' metros dentro da animação; o nó assume o avanço
			b.position += frente * float(fc.get("avanco", 0.0))
			ativo = false; tf = 0.0
			if ao_fim.is_valid():
				ao_fim.call(self)
			b.pose(parado, 0.0)
			return false
	b.pose(atual(), tf / 60.0)
	return false
