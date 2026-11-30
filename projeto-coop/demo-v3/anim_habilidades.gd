extends RefCounted
# v3 combate: clipes próprios das habilidades e da esquiva, compostos no rig de cada herói (boneco3.compor).
# Cada clipe tem uma ficha (mesmos campos de assets/fichas3.json) para o combate saber antecipação, contato e
# recuperação. Tempos em segundos do clipe de origem; extras em graus (eixos locais do osso).
const FICHAS := {
	"cavaleiro": {
		"investida": {"antecipacao": [0, 6], "ativo": [6, 24], "contato": 6, "recuperacao": [24, 38], "cancelamento": 26},
		"grito": {"antecipacao": [0, 16], "ativo": [16, 20], "contato": 17, "recuperacao": [20, 52], "cancelamento": 28},
	},
	"arqueira": {
		"tiro_gelo": {"antecipacao": [0, 20], "ativo": [20, 22], "contato": 20, "recuperacao": [22, 44], "cancelamento": 28},
		"arpao": {"antecipacao": [0, 38], "ativo": [38, 40], "contato": 38, "recuperacao": [40, 68], "cancelamento": 52},
		"salto_tras": {"antecipacao": [0, 4], "ativo": [4, 20], "contato": 12, "recuperacao": [20, 34], "cancelamento": 24},
	},
	"maga": {
		"cadeia": {"antecipacao": [0, 12], "ativo": [12, 15], "contato": 13, "recuperacao": [15, 36], "cancelamento": 22},
		"lampejo": {"antecipacao": [0, 4], "ativo": [4, 8], "contato": 4, "recuperacao": [8, 22], "cancelamento": 12},
	},
	"clerigo": {
		"esmagamento": {"antecipacao": [0, 40], "ativo": [40, 42], "contato": 41, "recuperacao": [42, 74], "cancelamento": 56},
		# v4: Salto do Juízo (ativo = o voo; contato = o pouso) e Santuário (ajoelha e planta o símbolo)
		"salto_juizo": {"antecipacao": [0, 14], "ativo": [14, 38], "contato": 38, "recuperacao": [38, 72], "cancelamento": 52},
		"santuario": {"antecipacao": [0, 20], "ativo": [20, 26], "contato": 20, "recuperacao": [26, 52], "cancelamento": 34},
		"invocar": {"antecipacao": [0, 18], "ativo": [18, 22], "contato": 20, "recuperacao": [22, 46], "cancelamento": 30},
	},
	"todos": {
		"esquiva": {"antecipacao": [0, 0], "ativo": [0, 13], "contato": 0, "recuperacao": [13, 16], "cancelamento": 13},
	},
}

static func ficha(nome: String, clipe: String) -> Dictionary:
	var f: Dictionary = FICHAS.get(nome, {}).get(clipe, FICHAS["todos"].get(clipe, FICHAS_CARGA.get(nome, {}).get(clipe, {})))
	return f.duplicate(true)

static func aplicar(b) -> void:
	var n: String = b.nome
	# esquiva (todos): o corpo deita para a frente na arrancada (corre acelerado + tronco e cabeça baixos, braços atrás)
	b.compor("esquiva", [["corre", 0.0, b.dur("corre"), 0.27]], {"pernas": "corre",
		"extras": {"spine": [[0.0, Vector3(14, 0, 0)], [0.1, Vector3(26, 0, 0)], [0.27, Vector3(10, 0, 0)]],
			"chest": [[0.0, Vector3(8, 0, 0)], [0.1, Vector3(14, 0, 0)], [0.27, Vector3(4, 0, 0)]],
			"head": [[0.0, Vector3(-14, 0, 0)], [0.27, Vector3(-6, 0, 0)]]},
		"quadril": [[0.0, Vector3(0, -0.04, 0)], [0.1, Vector3(0, -0.08, 0)], [0.27, Vector3(0, 0, 0)]]})
	match n:
		"cavaleiro":
			# Investida: escudo na frente (pose do contato da pancada) sobre as pernas correndo; tronco inclinado
			b.compor("investida", [["escudo", 0.0, 0.2, 0.1], ["escudo", 0.2, 0.24, 0.3], ["escudo", 0.24, 0.6, 0.24]], {"pernas": "corre",
				"extras": {"spine": [[0.0, Vector3(0, 0, 0)], [0.1, Vector3(18, 0, 0)], [0.4, Vector3(18, 0, 0)], [0.64, Vector3(0, 0, 0)]]}})
			# Grito de Guerra: ergue os braços (recepção no alto), segura com o peito aberto e a cabeça para cima, crava
			b.compor("grito", [["recepcao", 0.0, 0.3, 0.27], ["recepcao", 0.3, 0.33, 0.2], ["recepcao", 0.33, 0.93, 0.4]], {
				"extras": {"chest": [[0.2, Vector3(0, 0, 0)], [0.3, Vector3(-16, 0, 0)], [0.47, Vector3(-16, 0, 0)], [0.6, Vector3(0, 0, 0)]],
					"head": [[0.2, Vector3(0, 0, 0)], [0.3, Vector3(-22, 0, 0)], [0.47, Vector3(-22, 0, 0)], [0.6, Vector3(0, 0, 0)]]}})
		"arqueira":
			# Flecha de Gelo: o tiro carregado na metade do tempo (puxada curta e firme)
			b.compor("tiro_gelo", [["tiro_carregado", 0.0, 0.63, 0.34], ["tiro_carregado", 0.63, 1.13, 0.4]])
			# v4 Flecha-Arpão: a puxada do tiro carregado com o corpo jogado para trás (peso do arpão) e o tranco da soltura
			b.compor("arpao", [["tiro_carregado", 0.0, 0.6, 0.6], ["tiro_carregado", 0.6, 0.64, 0.04], ["tiro_carregado", 0.64, 1.13, 0.49]], {
				"extras": {"spine": [[0.0, Vector3(0, 0, 0)], [0.3, Vector3(-8, 0, 0)], [0.6, Vector3(-12, 0, 0)], [0.66, Vector3(-22, 0, 0)], [0.8, Vector3(-6, 0, 0)], [1.0, Vector3(0, 0, 0)]],
					"chest": [[0.0, Vector3(0, 0, 0)], [0.6, Vector3(-6, 0, 0)], [0.66, Vector3(-10, 0, 0)], [0.9, Vector3(0, 0, 0)]]},
				"quadril": [[0.0, Vector3(0, 0, 0)], [0.3, Vector3(0, -0.06, 0)], [0.62, Vector3(0, -0.08, 0)], [0.7, Vector3(0, -0.03, 0)], [1.0, Vector3(0, 0, 0)]]})
			# Salto para trás: recua agachando, pula (quadril sobe e vai para trás) mirando para o alto, aterrissa
			b.compor("salto_tras", [["queda", 0.0, 0.12, 0.08], ["tiro_carregado", 0.45, 0.62, 0.25], ["tiro_carregado", 0.62, 1.0, 0.27]], {
				"extras": {"spine": [[0.0, Vector3(0, 0, 0)], [0.12, Vector3(-18, 0, 0)], [0.3, Vector3(-24, 0, 0)], [0.6, Vector3(0, 0, 0)]],
					"thigh.L": [[0.05, Vector3(0, 0, 0)], [0.15, Vector3(-40, 0, 0)], [0.3, Vector3(-30, 0, 0)], [0.4, Vector3(0, 0, 0)]],
					"thigh.R": [[0.05, Vector3(0, 0, 0)], [0.15, Vector3(-30, 0, 0)], [0.3, Vector3(-40, 0, 0)], [0.4, Vector3(0, 0, 0)]],
					"shin.L": [[0.05, Vector3(0, 0, 0)], [0.15, Vector3(60, 0, 0)], [0.3, Vector3(50, 0, 0)], [0.4, Vector3(0, 0, 0)]],
					"shin.R": [[0.05, Vector3(0, 0, 0)], [0.15, Vector3(50, 0, 0)], [0.3, Vector3(60, 0, 0)], [0.4, Vector3(0, 0, 0)]]},
				"quadril": [[0.0, Vector3(0, 0, 0)], [0.06, Vector3(0, -0.06, 0)], [0.2, Vector3(0, 0.22, 0)], [0.36, Vector3(0, 0.08, 0)], [0.44, Vector3(0, -0.05, 0)], [0.6, Vector3(0, 0, 0)]]})
		"maga":
			# Corrente em Cadeia: o golpe curto do cajado segurado no fim (o raio salta enquanto o braço fica estendido)
			b.compor("cadeia", [["ataque1", 0.0, 0.17, 0.2], ["ataque1", 0.17, 0.2, 0.22], ["ataque1", 0.2, 0.53, 0.3]], {
				"extras": {"chest": [[0.15, Vector3(0, 0, 0)], [0.25, Vector3(6, 0, 0)], [0.42, Vector3(6, 0, 0)], [0.6, Vector3(0, 0, 0)]]}})
			# Lampejo: agacha (carga), estoura de pé (a pose some no clarão) e se recompõe
			b.compor("lampejo", [["ataque3", 0.0, 0.25, 0.07], ["ataque3", 0.6, 0.62, 0.06], ["ataque3", 0.9, 1.1, 0.25]], {
				"quadril": [[0.0, Vector3(0, 0, 0)], [0.06, Vector3(0, -0.1, 0)], [0.12, Vector3(0, 0.04, 0)], [0.25, Vector3(0, 0, 0)]]})
		"clerigo":
			# Esmagamento: segura a maça no alto (carga), pula um pouco e desce com tudo
			b.compor("esmagamento", [["ataque3", 0.0, 0.5, 0.45], ["ataque3", 0.5, 0.53, 0.22], ["ataque3", 0.53, 1.13, 0.6]], {
				"quadril": [[0.0, Vector3(0, 0, 0)], [0.45, Vector3(0, -0.05, 0)], [0.6, Vector3(0, 0.12, 0)], [0.68, Vector3(0, -0.06, 0)], [0.85, Vector3(0, 0, 0)]]})
			# v4 Salto do Juízo: agacha com a maça subindo, salta encolhido com a maça no alto (o corpo sobe pela cena_raiz),
			# desce arqueando para a frente e crava a maça no pouso; recupera agachado
			b.compor("salto_juizo", [["ataque3", 0.0, 0.4, 0.233], ["ataque3", 0.4, 0.52, 0.367], ["ataque3", 0.52, 0.58, 0.033], ["ataque3", 0.58, 1.13, 0.567]], {
				"extras": {"spine": [[0.0, Vector3(0, 0, 0)], [0.2, Vector3(14, 0, 0)], [0.4, Vector3(-22, 0, 0)], [0.58, Vector3(-10, 0, 0)], [0.64, Vector3(30, 0, 0)], [0.8, Vector3(22, 0, 0)], [1.1, Vector3(0, 0, 0)]],
					"head": [[0.0, Vector3(0, 0, 0)], [0.4, Vector3(-12, 0, 0)], [0.64, Vector3(-16, 0, 0)], [1.0, Vector3(0, 0, 0)]],
					"thigh.L": [[0.18, Vector3(0, 0, 0)], [0.3, Vector3(-50, 0, 0)], [0.58, Vector3(-40, 0, 0)], [0.66, Vector3(-30, 0, 0)], [0.95, Vector3(0, 0, 0)]],
					"thigh.R": [[0.18, Vector3(0, 0, 0)], [0.3, Vector3(-36, 0, 0)], [0.58, Vector3(-30, 0, 0)], [0.66, Vector3(-22, 0, 0)], [0.95, Vector3(0, 0, 0)]],
					"shin.L": [[0.18, Vector3(0, 0, 0)], [0.3, Vector3(75, 0, 0)], [0.58, Vector3(60, 0, 0)], [0.66, Vector3(48, 0, 0)], [0.95, Vector3(0, 0, 0)]],
					"shin.R": [[0.18, Vector3(0, 0, 0)], [0.3, Vector3(60, 0, 0)], [0.58, Vector3(50, 0, 0)], [0.66, Vector3(40, 0, 0)], [0.95, Vector3(0, 0, 0)]]},
				"quadril": [[0.0, Vector3(0, 0, 0)], [0.2, Vector3(0, -0.1, 0)], [0.26, Vector3(0, 0.04, 0)], [0.6, Vector3(0, 0.02, 0)], [0.65, Vector3(0, -0.14, 0)], [0.85, Vector3(0, -0.05, 0)], [1.1, Vector3(0, 0, 0)]]})
			# v4 Santuário: a Bênção numa reverência funda, joelhos dobrados, plantando o símbolo no chão (o círculo nasce dali)
			b.compor("santuario", [["bencao", 0.0, 0.25, 0.3], ["bencao", 0.25, 0.3, 0.12], ["bencao", 0.3, 0.73, 0.45]], {
				"extras": {"spine": [[0.0, Vector3(0, 0, 0)], [0.25, Vector3(12, 0, 0)], [0.36, Vector3(32, 0, 0)], [0.62, Vector3(26, 0, 0)], [0.85, Vector3(0, 0, 0)]],
					"chest": [[0.0, Vector3(0, 0, 0)], [0.36, Vector3(10, 0, 0)], [0.62, Vector3(8, 0, 0)], [0.85, Vector3(0, 0, 0)]],
					"head": [[0.0, Vector3(0, 0, 0)], [0.36, Vector3(18, 0, 0)], [0.62, Vector3(14, 0, 0)], [0.85, Vector3(0, 0, 0)]],
					"thigh.L": [[0.1, Vector3(0, 0, 0)], [0.34, Vector3(-20, 0, 0)], [0.62, Vector3(-18, 0, 0)], [0.85, Vector3(0, 0, 0)]],
					"shin.L": [[0.1, Vector3(0, 0, 0)], [0.34, Vector3(32, 0, 0)], [0.62, Vector3(28, 0, 0)], [0.85, Vector3(0, 0, 0)]],
					"thigh.R": [[0.1, Vector3(0, 0, 0)], [0.34, Vector3(-16, 0, 0)], [0.62, Vector3(-14, 0, 0)], [0.85, Vector3(0, 0, 0)]],
					"shin.R": [[0.1, Vector3(0, 0, 0)], [0.34, Vector3(28, 0, 0)], [0.62, Vector3(24, 0, 0)], [0.85, Vector3(0, 0, 0)]]},
				"quadril": [[0.0, Vector3(0, 0, 0)], [0.25, Vector3(0, -0.03, 0)], [0.36, Vector3(0, -0.07, 0)], [0.62, Vector3(0, -0.06, 0)], [0.85, Vector3(0, 0, 0)]]})
			# Invocar o Martelo Sagrado: a Bênção com o símbolo erguido e segurado (o martelo cai depois, com atraso)
			b.compor("invocar", [["bencao", 0.0, 0.27, 0.3], ["bencao", 0.27, 0.3, 0.2], ["bencao", 0.3, 0.73, 0.32]], {
				"extras": {"head": [[0.2, Vector3(0, 0, 0)], [0.32, Vector3(-20, 0, 0)], [0.5, Vector3(-20, 0, 0)], [0.7, Vector3(0, 0, 0)]]}})
	aplicar_cargas(b)

# ------------------------------------------------------------------ v4: variações de ataque (segurar o Ataque e finalizador ritmado)
# 'carga' = enrola e SEGURA a pose (o trecho segurado dura mais que a carga máxima de 3 s; a cena troca para
# 'carga_anda', com as pernas andando, sem perder o tempo do clipe); 'solta_*' = o golpe solto.
const SEGURA := 3.4
const FICHAS_CARGA := {
	"cavaleiro": {
		"solta_giro": {"antecipacao": [0, 3], "ativo": [3, 18], "contato": 4, "recuperacao": [18, 40], "cancelamento": 24},
		"estocada": {"antecipacao": [0, 13], "ativo": [13, 17], "contato": 15, "recuperacao": [17, 46], "cancelamento": 30},
	},
	"arqueira": {
		"solta_leque": {"antecipacao": [0, 1], "ativo": [1, 3], "contato": 2, "recuperacao": [3, 27], "cancelamento": 14},
	},
	"maga": {
		"solta_globo": {"antecipacao": [0, 4], "ativo": [4, 7], "contato": 5, "recuperacao": [7, 30], "cancelamento": 16},
	},
	"clerigo": {
		"solta_onda": {"antecipacao": [0, 4], "ativo": [4, 6], "contato": 5, "recuperacao": [6, 36], "cancelamento": 22},
	},
}

static func _respira(t0: float, t1: float, amp: float) -> Array:
	# leve tremor de força enquanto segura a carga (o peito vai e volta a cada 0,18 s)
	var k := []
	var t := t0
	var i := 0
	while t < t1:
		k.append([t, Vector3(amp * (1.0 if i % 2 == 0 else -0.6), 0, 0)])
		t += 0.18
		i += 1
	return k

static func aplicar_cargas(b) -> void:
	var n: String = b.nome
	# [clipe, t enrola, t segura, duração do enrolar]
	var src: Array = {"cavaleiro": ["ataque1", 0.13, 0.135, 0.22], "arqueira": ["ataque3", 0.5, 0.52, 0.3],
		"maga": ["ataque3", 0.42, 0.44, 0.26], "clerigo": ["ataque3", 0.45, 0.47, 0.28]}.get(n, [])
	if src.is_empty():
		return
	var segs := [[src[0], 0.0, src[1], src[3]], [src[0], src[1], src[2], SEGURA]]
	var ex := {"chest": _respira(float(src[3]), float(src[3]) + SEGURA, 2.5)}
	var quad := [[0.0, Vector3.ZERO], [float(src[3]), Vector3(0, -0.04, 0)]]
	# o enrolar sai a 30 Hz e a pose segurada (quase parada) a 10 Hz; as pernas do 'carga_anda' seguem a 30 Hz. Os 3,4 s
	# a 30 Hz eram o maior custo da montagem dos clipes do elenco (boneco3.compor, op.salto)
	var denso := float(src[3]) + 0.1
	b.compor("carga", segs, {"extras": ex, "quadril": quad, "salto": 3, "denso_ate": denso})
	b.compor("carga_anda", segs, {"extras": ex, "pernas": "anda", "salto": 3, "denso_ate": denso})
	match n:
		"cavaleiro":
			# CORTE GIRATÓRIO: o revés solto e a espada estendida enquanto o corpo gira (o giro é o yaw da trilha)
			b.compor("solta_giro", [["ataque1", 0.135, 0.205, 0.07], ["ataque1", 0.205, 0.215, 0.24], ["ataque1", 0.215, 0.63, 0.36]], {
				"extras": {"spine": [[0.0, Vector3(0, 0, 0)], [0.06, Vector3(10, 0, 0)], [0.3, Vector3(10, 0, 0)], [0.45, Vector3(0, 0, 0)]]},
				"quadril": [[0.0, Vector3(0, -0.04, 0)], [0.06, Vector3(0, -0.07, 0)], [0.3, Vector3(0, -0.07, 0)], [0.5, Vector3.ZERO]]})
			# ESTOCADA (finalizador ritmado): recolhe a espada e enfia reto para a frente, com o corpo indo junto
			b.compor("estocada", [["ataque2", 0.0, 0.06, 0.22], ["ataque2", 0.06, 0.14, 0.04], ["ataque2", 0.14, 0.15, 0.14], ["ataque2", 0.15, 0.6, 0.36]], {
				"extras": {"spine": [[0.0, Vector3(0, 0, 0)], [0.2, Vector3(-8, 0, 0)], [0.26, Vector3(18, 0, 0)], [0.42, Vector3(18, 0, 0)], [0.66, Vector3(0, 0, 0)]]},
				"quadril": [[0.0, Vector3.ZERO], [0.22, Vector3(0, -0.05, 0)], [0.3, Vector3(0, -0.09, 0)], [0.44, Vector3(0, -0.07, 0)], [0.7, Vector3.ZERO]]})
		"arqueira":
			b.compor("solta_leque", [["ataque3", 0.6, 1.13, 0.45]])
		"maga":
			# GLOBO DE FAÍSCAS: o cajado sai do alto e estoca para a frente (lança o globo)
			b.compor("solta_globo", [["ataque2", 0.05, 0.24, 0.1], ["ataque2", 0.24, 0.26, 0.1], ["ataque2", 0.26, 0.57, 0.3]])
		"clerigo":
			# ONDA SÍSMICA: a maça desce do alto e crava (as fissuras saem do ponto onde ela bate)
			b.compor("solta_onda", [["ataque3", 0.47, 0.58, 0.08], ["ataque3", 0.58, 0.6, 0.1], ["ataque3", 0.6, 1.13, 0.42]], {
				"quadril": [[0.0, Vector3(0, -0.04, 0)], [0.1, Vector3(0, -0.1, 0)], [0.3, Vector3(0, -0.06, 0)], [0.55, Vector3.ZERO]]})
