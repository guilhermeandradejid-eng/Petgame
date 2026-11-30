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
		"salto_tras": {"antecipacao": [0, 4], "ativo": [4, 20], "contato": 12, "recuperacao": [20, 34], "cancelamento": 24},
	},
	"maga": {
		"cadeia": {"antecipacao": [0, 12], "ativo": [12, 15], "contato": 13, "recuperacao": [15, 36], "cancelamento": 22},
		"lampejo": {"antecipacao": [0, 4], "ativo": [4, 8], "contato": 4, "recuperacao": [8, 22], "cancelamento": 12},
	},
	"clerigo": {
		"esmagamento": {"antecipacao": [0, 40], "ativo": [40, 42], "contato": 41, "recuperacao": [42, 74], "cancelamento": 56},
		"invocar": {"antecipacao": [0, 18], "ativo": [18, 22], "contato": 20, "recuperacao": [22, 46], "cancelamento": 30},
	},
	"todos": {
		"esquiva": {"antecipacao": [0, 0], "ativo": [0, 13], "contato": 0, "recuperacao": [13, 16], "cancelamento": 13},
	},
}

static func ficha(nome: String, clipe: String) -> Dictionary:
	var f: Dictionary = FICHAS.get(nome, {}).get(clipe, FICHAS["todos"].get(clipe, {}))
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
			# Invocar o Martelo Sagrado: a Bênção com o símbolo erguido e segurado (o martelo cai depois, com atraso)
			b.compor("invocar", [["bencao", 0.0, 0.27, 0.3], ["bencao", 0.27, 0.3, 0.2], ["bencao", 0.3, 0.73, 0.32]], {
				"extras": {"head": [[0.2, Vector3(0, 0, 0)], [0.32, Vector3(-20, 0, 0)], [0.5, Vector3(-20, 0, 0)], [0.7, Vector3(0, 0, 0)]]}})
