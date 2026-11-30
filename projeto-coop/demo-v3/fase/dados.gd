extends RefCounted
# FASE DA EXPEDIÇÃO (Andar 1, Mata de Lume): a planta do andar em dados. Tudo em metros, no plano do chão
# (Vector2 = (x, z) do Godot; z negativo = mais fundo na caverna, longe da câmera).
#
#   POSTO (no alto)  guincho e estaca da guilda, 26 m acima do Pouso
#        |  corda
#   POUSO ──p1── MATA DOS COGUMELOS ──p2── RUÍNA DE THESSIMOR ──p3── POÇA SOB A CASCATA ══ponte══ NINHO DO CARRASCO
#     ^                                       (segredo a oeste)                                        |
#     └──────────────── TRILHA DO DESABAMENTO (abre quando o Badalo sai do berço) ─────────────────────┘
#
# Cada forma andável pertence a uma área (o "entrou na área" do jogo e o streaming usam isso).

const VERSAO := 15          # sobe quando a planta muda: o cache do terreno é refeito

const AREAS := {
	"pouso": {"nome": "Pouso da Corda", "c": Vector2(0, 0), "r": Vector2(7.5, 6.0), "viz": ["mata", "volta"], "cor": Color(0.85, 0.72, 0.5)},
	"mata": {"nome": "Mata dos Cogumelos", "c": Vector2(-24, -14), "r": Vector2(14.0, 11.0), "viz": ["pouso", "ruina"], "cor": Color(0.3, 0.75, 0.72)},
	"ruina": {"nome": "Ruína de Thessimor", "c": Vector2(-27, -45), "r": Vector2(12.5, 9.5), "viz": ["mata", "poca"], "cor": Color(0.78, 0.76, 0.7)},
	"poca": {"nome": "Poça sob a Cascata", "c": Vector2(6, -51), "r": Vector2(12.0, 9.5), "viz": ["ruina", "ninho"], "cor": Color(0.45, 0.65, 0.9)},
	"ninho": {"nome": "Ponte e Ninho do Carrasco", "c": Vector2(41, -43), "r": Vector2(9.5, 8.5), "viz": ["poca", "volta"], "cor": Color(0.9, 0.35, 0.55)},
	"volta": {"nome": "Trilha do Desabamento", "c": Vector2(24, -21), "r": Vector2(6.5, 5.5), "viz": ["ninho", "pouso"], "cor": Color(0.62, 0.7, 0.45)},
}
const ORDEM_AREAS := ["pouso", "mata", "ruina", "poca", "ninho", "volta"]

# caminhos: polilinhas com raio (meia-largura). 'ponte' = andável sobre o vazio (o terreno não sobe ali).
const CAMINHOS := [
	{"id": "p1", "area": "mata", "pts": [Vector2(-3, -1.5), Vector2(-8, -5), Vector2(-13, -8.5)], "r": 2.4},
	{"id": "p2", "area": "ruina", "pts": [Vector2(-21, -22), Vector2(-24, -29), Vector2(-26, -37)], "r": 2.3},
	{"id": "p3", "area": "poca", "pts": [Vector2(-16, -46), Vector2(-10, -49), Vector2(-5, -51)], "r": 2.4},
	{"id": "ponte", "area": "ninho", "pts": [Vector2(16.5, -50.5), Vector2(24.5, -48.5), Vector2(32.5, -45.5)], "r": 1.1, "ponte": true},
	{"id": "volta", "area": "volta", "pts": [Vector2(37, -35), Vector2(31, -28), Vector2(24, -21), Vector2(17, -13.5), Vector2(10, -7), Vector2(5, -3)], "r": 2.4},
	{"id": "segredo", "area": "ruina", "pts": [Vector2(-38, -44.5), Vector2(-43, -41.5)], "r": 1.15},
]
# formas extras (elipses andáveis que não são áreas)
const EXTRAS := [
	{"id": "nicho", "area": "ruina", "c": Vector2(-45.5, -40.0), "r": Vector2(3.0, 2.6)},
]
# trilhas batidas dentro das áreas (só pintura do chão e regra de espalhamento)
const TRILHAS := [
	[Vector2(-13, -8.5), Vector2(-19, -11.5), Vector2(-25, -14.5), Vector2(-30, -13), Vector2(-34, -9)],
	[Vector2(-25, -14.5), Vector2(-23.5, -19), Vector2(-21, -22)],
	[Vector2(-26, -37), Vector2(-27, -42), Vector2(-27, -49)],
	[Vector2(-33.5, -46.5), Vector2(-27, -45.5), Vector2(-20.5, -46.5), Vector2(-16, -46)],
	[Vector2(-5, -51), Vector2(0, -50), Vector2(10, -49.5), Vector2(16.5, -50.5)],
	[Vector2(32.5, -45.5), Vector2(38, -44), Vector2(43.5, -46.5)],
	[Vector2(-3, -1.5), Vector2(0, -3), Vector2(5, -3)],
]

# massas fora do andável (o que se vê além da beira): [centro, raio, altura]; o resto é o vazio do abismo
const MASSAS := [
	[Vector2(0, -15.5), 7.0, 26.0],        # o penhasco do Posto (a corda desce dele)
	[Vector2(6, -66.0), 9.0, 34.0],        # a parede da cascata
	[Vector2(-26, -64.0), 12.0, 16.0],     # paredão atrás da ruína
	[Vector2(42, -60.0), 11.0, 18.0],      # paredão atrás do ninho
	[Vector2(-50, -30.0), 9.0, 12.0],      # muralha oeste
	[Vector2(-9, -31.0), 2.6, 7.0],        # agulhas no abismo (marcos)
	[Vector2(18, -33.5), 2.4, 5.0],
	[Vector2(52, -26.0), 3.0, 9.0],
]
const ABISMO := -32.0

# ------------------------------------------------------------------ marcos e peças
const POSTO := Vector3(0.0, 26.0, -13.0)              # topo do penhasco: guincho, estaca, postes (descida)
const CORDA := Vector2(0.0, -3.4)                    # onde a corda toca o chão do Pouso
const MANIVELA := Vector2(2.8, -4.2)                 # o guincho de mão do Pouso (subida)
const CESTO := Vector2(-0.4, -2.4)                   # o cesto da subida
const POCA_AGUA := {"c": Vector2(6.0, -52.5), "r": Vector2(6.8, 4.6)}
const CASCATA := {"x": 6.0, "z": -60.2, "larg": 6.5, "topo": 40.0}
const ESCOMBROS := {"p": Vector2(35.4, -33.2), "r": 3.1}
const PAREDE_SEGREDO := {"p": Vector2(-38.4, -44.5), "r": 1.75}
const PESADO := {"id": "badalo", "nome": "Badalo de Thessimor", "p": Vector2(43.8, -47.2), "lento": 0.55}
const NINHO_C := Vector2(41.0, -43.5)

const PLACAS := [
	{"id": "placa_o", "p": Vector2(-33.5, -46.5)},
	{"id": "placa_l", "p": Vector2(-20.5, -46.5)},
]
const PLACA_MEMORIA := 4.5        # s que a placa fica afundada depois que o peso sai (solo: correr de uma à outra)
const PLACA_RAIO := 0.85

# baús: tipo comum / raro / trancado. 'apos' = só aparece (ou destranca) quando o encontro termina.
const BAUS := [
	{"id": "bau_mata", "tipo": "comum", "p": Vector2(-34.5, -8.0), "yaw": 0.55, "area": "mata", "fonte": "bau"},
	{"id": "bau_segredo", "tipo": "comum", "p": Vector2(-46.2, -39.4), "yaw": 0.9, "area": "ruina", "fonte": "bau", "segredo": true},
	{"id": "bau_ruina", "tipo": "trancado", "p": Vector2(-27.0, -51.6), "yaw": 0.0, "area": "ruina", "fonte": "cofre", "placas": ["placa_o", "placa_l"]},
	{"id": "bau_poca", "tipo": "raro", "p": Vector2(10.5, -58.0), "yaw": -0.25, "area": "poca", "fonte": "bau", "apos": "poca_ondas"},
	{"id": "bau_chefe", "tipo": "raro", "p": Vector2(36.6, -47.6), "yaw": 0.7, "area": "ninho", "fonte": "chefe", "apos": "ninho_carrasco", "garante": "prata"},
]
const SACOS := [
	{"id": "saco_pouso", "p": Vector2(4.6, 2.6), "ouro": 10, "area": "pouso"},
	{"id": "saco_mata", "p": Vector2(-17.5, -19.5), "ouro": 25, "area": "mata"},
	{"id": "saco_mata2", "p": Vector2(-31.0, -21.0), "ouro": 20, "area": "mata"},
	{"id": "saco_ruina", "p": Vector2(-19.0, -51.0), "ouro": 30, "area": "ruina"},
	{"id": "saco_segredo", "p": Vector2(-44.6, -42.2), "ouro": 60, "area": "ruina", "segredo": true},
	{"id": "saco_poca", "p": Vector2(15.5, -46.5), "ouro": 25, "area": "poca"},
	{"id": "saco_ninho", "p": Vector2(46.5, -40.5), "ouro": 40, "area": "ninho"},
	{"id": "saco_volta", "p": Vector2(17.5, -15.8), "ouro": 30, "area": "volta"},
]

# encontros: gatilho (círculo ou evento), ondas [[tipo, qtd], ...] e pontos de entrada. 'arena' sela as saídas.
# 'surge' = sai do chão/da água com a animação surge (Afogado) ; 'fase' = só dispara nessa fase da expedição.
const ENCONTROS := [
	{"id": "mata_trilha", "area": "mata", "gatilho": {"p": Vector2(-13.5, -9.0), "r": 4.0}, "ondas": [[["afogado", 3]]],
		"spawns": [Vector2(-18.5, -6.5), Vector2(-18.0, -13.5), Vector2(-12.0, -14.0)], "surge": true},
	{"id": "mata_clareira", "area": "mata", "gatilho": {"p": Vector2(-27.0, -15.0), "r": 5.5}, "ondas": [[["aranha", 2], ["brotado", 1]]],
		"spawns": [Vector2(-35.0, -17.0), Vector2(-30.5, -22.5), Vector2(-21.5, -21.0), Vector2(-33.0, -11.5)]},
	{"id": "ruina_guarda", "area": "ruina", "gatilho": {"p": Vector2(-26.5, -38.5), "r": 4.5}, "ondas": [[["guarda", 1], ["cultista", 2]]],
		"spawns": [Vector2(-31.5, -49.0), Vector2(-22.0, -49.5), Vector2(-27.0, -54.0)]},
	{"id": "ruina_cofre", "area": "ruina", "gatilho": {"evento": "bau_aberto:bau_ruina"}, "ondas": [[["afogado", 3], ["lanterneiro", 1]]],
		"spawns": [Vector2(-35.5, -50.5), Vector2(-18.5, -48.0), Vector2(-27.0, -39.5), Vector2(-33.0, -40.5)], "surge": true},
	{"id": "poca_ondas", "area": "poca", "gatilho": {"p": Vector2(4.0, -50.0), "r": 6.0}, "arena": true,
		"ondas": [[["afogado", 4]], [["afogado", 3], ["lanterneiro", 1]], [["afogado", 3], ["brotado", 1], ["cultista", 1]]],
		"spawns": [Vector2(3.0, -53.0), Vector2(8.5, -54.0), Vector2(1.0, -51.0), Vector2(10.5, -51.5), Vector2(6.0, -55.5), Vector2(13.5, -55.0)], "surge": true,
		"selos": [Vector2(-5.5, -51.0), Vector2(16.5, -50.5)]},
	{"id": "ponte_aranhas", "area": "ninho", "gatilho": {"p": Vector2(24.0, -48.6), "r": 2.4}, "ondas": [[["aranha", 2]]],
		"spawns": [Vector2(31.0, -46.0), Vector2(18.0, -50.2)]},
	{"id": "ninho_carrasco", "area": "ninho", "gatilho": {"p": Vector2(39.5, -43.5), "r": 5.5}, "arena": true, "chefe": "carrasco",
		"ondas": [[["carrasco", 1], ["afogado", 2]]],
		"spawns": [Vector2(43.0, -46.0), Vector2(37.5, -39.5), Vector2(46.0, -42.0)], "selos": [Vector2(32.6, -45.4)]},
	{"id": "volta_emboscada", "area": "volta", "gatilho": {"p": Vector2(24.0, -21.0), "r": 5.0}, "fase": "subida",
		"ondas": [[["guarda", 1], ["afogado", 3]]],
		"spawns": [Vector2(19.5, -17.0), Vector2(28.0, -18.0), Vector2(21.0, -25.0), Vector2(27.0, -24.5)], "surge": true},
]

# perseguição na subida: grupos que surgem ATRÁS do carregador (pela trilha da volta) e às vezes à frente,
# escalando de 2 Afogados a cada 13 s até grupos de 4 com elite a cada 5 s.
const PERSEGUICAO := {
	"intervalo": [13.0, 5.0],          # s entre grupos (início -> fim)
	"rampa": 120.0,                    # s até chegar no ritmo máximo
	"atras": [10.0, 16.0],             # m atrás do carregador, ao longo da trilha
	"frente": 0.25,                    # chance de o grupo surgir à frente (sobe pela beira)
	"tabela": [
		[0.0, [["afogado", 2]]],
		[25.0, [["afogado", 2], ["aranha", 1]]],
		[50.0, [["afogado", 3], ["cultista", 1]]],
		[75.0, [["afogado", 3], ["brotado", 1], ["aranha", 1]]],
		[100.0, [["guarda", 1], ["afogado", 3]]],
	],
	"guincho_s": 9.0,                  # s girando sozinho para o cesto subir (2 heróis: 1,7x mais rápido)
	"max_vivos": 9,
}

# relíquias de reserva (só quando a frente de combate não liga a função de sorteio): ids do reliquias_design.md
const RELIQUIAS_RESERVA := [
	{"id": "agulha_de_sincelo", "nome": "Agulha de Sincelo", "raridade": "chumbo", "materia": "gelo", "texto": "O 3º golpe do combo aplica Gelo"},
	{"id": "dente_rachado", "nome": "Dente Rachado", "raridade": "cobre", "materia": "gelo", "texto": "+40% contra congelados; estilhaçar cura 4"},
	{"id": "bolsa_de_neve_velha", "nome": "Bolsa de Neve Velha", "raridade": "prata", "materia": "gelo", "texto": "Casca de Gelo +2 s; ao absorver raio, carrega Estalo"},
	{"id": "fio_de_cobre_torcido", "nome": "Fio de Cobre Torcido", "raridade": "chumbo", "materia": "estalo", "texto": "15% de chance do golpe aplicar Estalo"},
	{"id": "dente_de_ouvidor", "nome": "Dente de Ouvidor", "raridade": "cobre", "materia": "estalo", "texto": "A Corrente atordoa +0,4 s"},
	{"id": "garrafa_de_tempestade", "nome": "Garrafa de Tempestade", "raridade": "prata", "materia": "estalo", "texto": "Esquivar na poça eletrifica a poça"},
	{"id": "cantil_furado", "nome": "Cantil Furado", "raridade": "chumbo", "materia": "agua", "texto": "A esquiva deixa uma célula molhada a cada 6 s"},
	{"id": "lagrima_de_poco", "nome": "Lágrima de Poço", "raridade": "prata", "materia": "agua", "texto": "Reação com Água devolve 2 acertos de recarga"},
	{"id": "pavio_de_lanterna", "nome": "Pavio de Lanterna", "raridade": "chumbo", "materia": "brasa", "texto": "O finalizador aplica Brasa"},
	{"id": "carvao_no_bolso", "nome": "Carvão no Bolso", "raridade": "cobre", "materia": "brasa", "texto": "+15% de dano em inimigos queimando"},
	{"id": "pitada_bento", "nome": "Pitada Bento", "raridade": "chumbo", "materia": "sal", "texto": "Esquiva perfeita consagra a célula"},
	{"id": "moeda_do_barqueiro", "nome": "Moeda do Barqueiro", "raridade": "cobre", "materia": "neutra", "texto": "+3% de dano a cada 10 kg de Carga"},
]
