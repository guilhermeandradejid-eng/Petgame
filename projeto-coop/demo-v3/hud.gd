extends Control
# HUD de toque da demo: joystick virtual flutuante (metade esquerda), botões de ação (direita: Ataque grande com as
# 3 HABILIDADES em volta e a Esquiva), barra do grupo, contador de ondas e abates, faixas de aviso, números de dano
# ESTILIZADOS (pulam, derivam, crítico maior e dourado, cor da matéria, reação), o CINTO de Penduricalhos (ícones
# pintados por código: cor da matéria, recorte do estilo, símbolo do papel, moldura da raridade, argolas das
# pilhas, contas dos conjuntos) e a ESCOLHA 1 DE 3 do baú (cartas com fio dourado quando completam um conjunto).
# Multitoque: cada dedo é seguido pelo índice; o mouse do PC também aperta os botões e arrasta o joystick.
# Os toques emulados como mouse (device -1) são ignorados para não contar duas vezes.

var joy := Vector2.ZERO            # -1..1 (y para baixo = para a câmera)
var apertou := {}                  # id -> true no quadro em que o botão desceu (o jogo consome)
var segura := {}                   # id -> true enquanto o dedo está no botão
var dedos := {}                    # índice -> id do controle ("joy" ou botão)
var joy_c := Vector2.ZERO
var joy_p := Vector2.ZERO
var joy_ativo := false
var botoes: Array = []             # [{id, txt, c, r, cor, visivel, carga}]
var controles_visiveis := true
var cam: Camera3D
var dados := {}                    # preenchido pelo jogo a cada quadro
var numeros: Array = []            # [pos3d, texto, cor, idade, tam, estilo, deriva]
var escolha := {}                  # {cartas: [...], heroi} (a cena preenche; os toques viram apertou["cartaN"])
var cartas_rect: Array = []
var pisca := {}                    # id do Penduricalho -> brilho (disparou)
var dano_flash := 0.0
var banner := ""
var banner_sub := ""
var banner_t := 0.0
var fonte: Font
var vinheta: GradientTexture2D
const R_JOY := 104.0
const R_PINO := 46.0
const LATAO := Color(0.86, 0.66, 0.36)
const TINTA := Color(0.04, 0.045, 0.06)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fonte = ThemeDB.fallback_font
	var g := Gradient.new()
	g.set_color(0, Color(0.6, 0.02, 0.02, 0.0))
	g.set_color(1, Color(0.55, 0.0, 0.0, 0.85))
	g.set_offset(0, 0.55)
	vinheta = GradientTexture2D.new()
	vinheta.gradient = g
	vinheta.fill = GradientTexture2D.FILL_RADIAL
	vinheta.fill_from = Vector2(0.5, 0.5)
	vinheta.fill_to = Vector2(1.0, 0.5)
	vinheta.width = 128; vinheta.height = 128
	botoes = [
		{"id": "atk", "txt": "Ataque", "r": 80.0, "cor": Color(0.98, 0.86, 0.6)},
		{"id": "h0", "txt": "Habilidade 1", "r": 50.0, "cor": Color(0.98, 0.7, 0.4)},
		{"id": "h1", "txt": "Habilidade 2", "r": 50.0, "cor": Color(0.98, 0.7, 0.4)},
		{"id": "h2", "txt": "Habilidade 3", "r": 50.0, "cor": Color(0.98, 0.7, 0.4)},
		{"id": "esq", "txt": "Esquiva", "r": 56.0, "cor": Color(0.66, 0.86, 1.0)},
		{"id": "pausa", "txt": "", "r": 32.0, "cor": Color(0.9, 0.88, 0.82)},
		{"id": "int", "txt": "Interagir", "r": 46.0, "cor": Color(1.0, 0.86, 0.5)},     # expedição: baú, Badalo, guincho
	]
	for b in botoes:
		b["c"] = Vector2.ZERO
		b["visivel"] = true
		b["carga"] = 1.0
		b["brilho"] = 0.0
		b["pronta"] = 0.0
		b["cargas"] = 1
		b["cargas_max"] = 1
	botao("int")["visivel"] = false

func botao(id: String) -> Dictionary:
	for b in botoes:
		if b["id"] == id:
			return b
	return {}

func layout() -> void:
	# o HUD fica num CanvasLayer (sem Control pai): o tamanho vem do retângulo visível (já na escala do conteúdo)
	var vr := get_viewport_rect().size
	if size != vr:
		position = Vector2.ZERO
		size = vr
	var s := size
	var retrato := s.y > s.x
	var m := 26.0
	var base := Vector2(s.x - m - 88.0, s.y - m - 92.0)
	if retrato:
		base = Vector2(s.x - m - 88.0, s.y - m - 150.0)
	# as 3 habilidades num arco em volta do Ataque (polegar alcança sem esticar); a esquiva embaixo à esquerda
	var raio := 140.0
	for i in 3:
		var ang := deg_to_rad(-180.0 + 50.0 * i)      # -180 (esquerda), -130, -80 (em cima)
		botao("h%d" % i)["c"] = base + Vector2(cos(ang), sin(ang)) * raio + Vector2(0, -4.0)
	botao("atk")["c"] = base
	botao("esq")["c"] = base + Vector2(-150.0, 92.0) if not retrato else base + Vector2(-268.0, 70.0)
	if not retrato:
		botao("esq")["c"] = base + Vector2(-236.0, 38.0)
	botao("pausa")["c"] = Vector2(s.x - 48.0, 48.0)
	# interagir (expedição): acima e à esquerda do arco das habilidades, longe do Ataque (não aperta sem querer)
	botao("int")["c"] = base + (Vector2(-262.0, -112.0) if not retrato else Vector2(-250.0, -150.0))

func _process(_d: float) -> void:
	layout()
	dano_flash = maxf(dano_flash - 0.045, 0.0)
	if banner_t > 0.0:
		banner_t -= 1.0 / 60.0
	for n in numeros:
		n[3] = float(n[3]) + 1.0 / 60.0
	numeros = numeros.filter(func(n): return float(n[3]) < (1.25 if String(n[5]) in ["critico", "reacao", "perfeita"] else 1.0))
	for b in botoes:
		b["pronta"] = maxf(float(b["pronta"]) - 1.0 / 30.0, 0.0)
	for k in pisca.keys():
		pisca[k] = float(pisca[k]) - 1.0 / 20.0
		if float(pisca[k]) <= 0.0:
			pisca.erase(k)
	queue_redraw()

# número de dano estilizado: pula (escala), deriva para o lado, cai um pouco; crítico maior e tremido; reação com faixa
func numero(p: Vector3, txt: String, cor: Color, tam := 30, estilo := "") -> void:
	if numeros.size() > 28:
		numeros.pop_front()
	var deriva := randf_range(-0.35, 0.35)
	numeros.append([p, txt, cor, 0.0, tam, estilo, deriva])

func pronta(i: int) -> void:
	var b := botao("h%d" % i)
	b["pronta"] = 1.0

func usou(i: int) -> void:
	var b := botao("h%d" % i)
	b["brilho"] = 1.0

func piscar_reliquia(id) -> void:
	pisca[String(id)] = 1.0

func aviso(txt: String, sub := "", dur := 2.2) -> void:
	banner = txt; banner_sub = sub; banner_t = dur

# ------------------------------------------------------------------ entrada
func _input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev is InputEventScreenTouch:
		var p := _local(ev.position)
		if ev.pressed:
			if _tocar(ev.index, p):
				get_viewport().set_input_as_handled()
		else:
			_soltar(ev.index)
	elif ev is InputEventScreenDrag:
		if dedos.get(ev.index, "") == "joy":
			_mover_joy(_local(ev.position))
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.button_index == MOUSE_BUTTON_LEFT:
		var p2 := _local(ev.position)
		if ev.pressed:
			if _tocar(100, p2):
				get_viewport().set_input_as_handled()
		else:
			_soltar(100)
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if dedos.get(100, "") == "joy":
			_mover_joy(_local(ev.position))

func _local(p: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * p

func _tocar(i: int, p: Vector2) -> bool:
	if not escolha.is_empty():
		for k in cartas_rect.size():
			if (cartas_rect[k] as Rect2).has_point(p):
				apertou["carta%d" % k] = true
				return true
		return true
	if not controles_visiveis and p.distance_to(botao("pausa")["c"]) > 60.0:
		apertou["pular"] = true      # cinemática (descida): um toque pula
		return true
	for b in botoes:
		if not b["visivel"] or (not controles_visiveis and b["id"] != "pausa"):
			continue
		if p.distance_to(b["c"]) <= float(b["r"]) * 1.18:
			dedos[i] = b["id"]
			print("HUD botao ", b["id"])
			apertou[b["id"]] = true
			segura[b["id"]] = true
			b["brilho"] = 1.0
			return true
	if controles_visiveis and p.x < size.x * 0.5 and p.y > 110.0 and not joy_ativo:
		dedos[i] = "joy"
		joy_ativo = true
		joy_c = p
		joy_p = p
		joy = Vector2.ZERO
		print("HUD joystick em ", p)
		return true
	return false

func _soltar(i: int) -> void:
	var id: String = dedos.get(i, "")
	if id == "joy":
		joy_ativo = false
		joy = Vector2.ZERO
	elif id != "":
		segura.erase(id)
	dedos.erase(i)

func _mover_joy(p: Vector2) -> void:
	var d := p - joy_c
	if d.length() > R_JOY:
		# o joystick acompanha o dedo que passa da borda (não trava no canto)
		joy_c += d.normalized() * (d.length() - R_JOY)
		d = p - joy_c
	joy_p = p
	joy = d / R_JOY

func soltar_tudo() -> void:
	dedos.clear(); segura.clear(); joy_ativo = false; joy = Vector2.ZERO

# ------------------------------------------------------------------ desenho
func _texto(p: Vector2, txt: String, tam: int, cor: Color, alinhar := HORIZONTAL_ALIGNMENT_CENTER, larg := -1.0, contorno := 6) -> void:
	var w := larg
	if alinhar == HORIZONTAL_ALIGNMENT_CENTER and larg < 0.0:
		w = 1400.0
		p.x -= 700.0
	draw_string_outline(fonte, p, txt, alinhar, w, tam, contorno, Color(TINTA, 0.9 * cor.a))
	draw_string(fonte, p, txt, alinhar, w, tam, cor)

func _draw() -> void:
	var s := size
	if dano_flash > 0.0:
		draw_texture_rect(vinheta, Rect2(Vector2.ZERO, s), false, Color(1, 1, 1, dano_flash))
	# números de dano (projetados do mundo)
	if cam:
		for n in numeros:
			var p3: Vector3 = n[0] + Vector3(0, 0.25 + 0.9 * float(n[3]), 0)
			if cam.is_position_behind(p3):
				continue
			var t := float(n[3])
			var est := String(n[5])
			var dv: float = float(n[6])
			# pulo: sobe rápido, deriva para o lado e cai um pouco no fim (arco)
			var p3b: Vector3 = n[0] + Vector3(dv * t, 0.25 + 1.3 * t - 0.9 * t * t, 0)
			if est in ["reacao", "perfeita", "habilidade"]:
				p3b = n[0] + Vector3(0, 0.3 + 0.5 * t, 0)
			var p2 := _local(cam.unproject_position(p3b))
			var esc := 1.0 + (0.9 if est in ["critico", "pesado"] else 0.6) * exp(-t * 12.0)
			var a := 1.0 - smoothstep(0.75 if est in ["critico", "reacao", "perfeita"] else 0.6, 1.2 if est in ["critico", "reacao", "perfeita"] else 1.0, t)
			var c: Color = n[2]
			if est == "critico":
				p2 += Vector2(sin(t * 90.0), cos(t * 70.0)) * 3.0 * exp(-t * 6.0)
			if est in ["reacao", "perfeita"]:
				var w := float(n[4]) * 0.32 * String(n[1]).length() + 20.0
				draw_rect(Rect2(p2 + Vector2(-w * 0.5, -float(n[4]) * 0.95), Vector2(w, float(n[4]) * 1.2)), Color(0.02, 0.03, 0.05, 0.55 * a))
				draw_rect(Rect2(p2 + Vector2(-w * 0.5, float(n[4]) * 0.25 - 2.0), Vector2(w, 2.0)), Color(c, 0.9 * a))
			_texto(p2, n[1], int(float(n[4]) * esc), Color(c, a), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 8 if est in ["critico", "pesado", "reacao"] else 7)
	_grupo()
	# ondas e abates
	var oy := 0.0 if s.x > s.y else (128.0 if dados.get("herois", []).size() > 2 else 70.0)   # retrato: abaixo da barra do grupo
	if dados.get("treino", "") != "":
		_texto(Vector2(s.x * 0.5, 50 + oy), "Treino", 34, Color(1.0, 0.86, 0.55))
		_texto(Vector2(s.x * 0.5, 84 + oy), dados["treino"], 20 if s.x > s.y else 17, Color(0.9, 0.88, 0.8))
	elif dados.has("onda") and int(dados["onda"]) > 0:
		var no_: int = int(dados["onda"])
		var tot: int = int(dados.get("ondas", 0))
		var txt := ("Onda %d / %d" % [no_, tot]) if no_ <= tot else "Onda %d" % no_
		_texto(Vector2(s.x * 0.5, 50 + oy), txt, 34, Color(0.96, 0.9, 0.78))
		_texto(Vector2(s.x * 0.5, 84 + oy), "abates %d   ·   inimigos %d%s" % [int(dados.get("abates", 0)), int(dados.get("vivos", 0)), "   ·   sozinho" if dados.get("solo", false) else ""], 20, Color(0.78, 0.8, 0.86))
	_expedicao(oy)
	# barra do elite / mini-chefe
	var ch: Dictionary = dados.get("chefe", {})
	if not ch.is_empty():
		var w := minf(s.x * 0.5, 460.0)
		var y0 := 104.0 + oy
		var x0 := s.x * 0.5 - w * 0.5
		draw_rect(Rect2(x0 - 2, y0 - 2, w + 4, 16), Color(0.02, 0.02, 0.03, 0.8))
		var cf := Color(0.86, 0.2, 0.5) if int(ch.get("fase", 0)) < 2 else Color(1.0, 0.3, 0.62)
		draw_rect(Rect2(x0, y0, w * float(ch["frac"]), 12), cf)
		if int(ch.get("fase", 0)) >= 1:
			draw_rect(Rect2(x0 + w * 0.5 - 1, y0 - 2, 2, 16), Color(1, 0.9, 0.8, 0.8))
		_texto(Vector2(s.x * 0.5, y0 + 34), String(ch["nome"]) + ("  ·  fase 2" if int(ch.get("fase", 0)) == 2 else ""), 18, Color(0.98, 0.85, 0.9))
	if dados.get("fps", "") != "":
		_texto(Vector2(s.x - 96, 112), dados["fps"], 18, Color(0.7, 1.0, 0.7), HORIZONTAL_ALIGNMENT_LEFT, 200.0)
	# faixa de aviso
	if banner_t > 0.0:
		var a := clampf(banner_t / 0.4, 0.0, 1.0) * clampf((2.4 - banner_t) * 8.0 + 0.2, 0.0, 1.0)
		var y := s.y * (0.2 if s.x > s.y else 0.24)
		draw_rect(Rect2(0, y - 58, s.x, 96 if banner_sub != "" else 76), Color(0.02, 0.025, 0.035, 0.55 * a))
		draw_rect(Rect2(0, y - 58, s.x, 2), Color(LATAO, 0.7 * a))
		draw_rect(Rect2(0, y + (38 if banner_sub != "" else 18), s.x, 2), Color(LATAO, 0.7 * a))
		var tb := 46 if banner.length() <= 24 else (36 if banner.length() <= 36 else 28)
		if s.y > s.x:
			tb = mini(tb, 34 if banner.length() <= 22 else 26)
		_texto(Vector2(s.x * 0.5, y), banner, tb, Color(0.98, 0.9, 0.74, a))
		if banner_sub != "":
			_texto(Vector2(s.x * 0.5, y + 28), banner_sub, 22, Color(0.85, 0.86, 0.9, a))
	_cinto()
	_controles()
	_escolha()

# expedição: área e objetivo no alto, ouro, Badalo, seta para o objetivo e a barra do guincho
func _expedicao(oy: float) -> void:
	var ex: Dictionary = dados.get("exp", {})
	if ex.is_empty():
		return
	var s := size
	var retrato := s.y > s.x
	var cx := s.x * 0.5 if not retrato else s.x * 0.36
	_texto(Vector2(cx, 40 + oy), String(ex.get("area", "")), 20, Color(0.78, 0.82, 0.88))
	_texto(Vector2(cx, 72 + oy), String(ex.get("objetivo", "")), 26 if not retrato else 22, Color(0.98, 0.9, 0.74))
	var linha := "Ouro %d" % int(ex.get("ouro", 0))
	if int(ex.get("inimigos", 0)) > 0:
		linha += "   ·   inimigos %d" % int(ex["inimigos"])
	if ex.get("badalo", false):
		linha += "   ·   BADALO NAS COSTAS (lento)"
	_texto(Vector2(cx, 100 + oy), linha, 18, Color(1.0, 0.84, 0.45) if ex.get("badalo", false) else Color(0.86, 0.8, 0.62))
	# seta: aponta o objetivo quando ele está longe
	if cam and ex.has("obj3") and ex.has("eu3"):
		var o3: Vector3 = ex["obj3"]; var e3: Vector3 = ex["eu3"]
		if Vector2(o3.x - e3.x, o3.z - e3.z).length() > 7.0 and not cam.is_position_behind(e3):
			var pe := _local(cam.unproject_position(e3 + Vector3(0, 0.3, 0)))
			var po := _local(cam.unproject_position(o3)) if not cam.is_position_behind(o3) else pe + Vector2(o3.x - e3.x, o3.z - e3.z) * 10.0
			var d := (po - pe)
			if d.length() > 1.0:
				d = d.normalized()
				var t := Time.get_ticks_msec() / 1000.0
				var c := pe + d * (92.0 + 6.0 * sin(t * 5.0))
				var lado := Vector2(-d.y, d.x)
				draw_colored_polygon(PackedVector2Array([c + d * 18.0, c - d * 8.0 + lado * 13.0, c - d * 2.0, c - d * 8.0 - lado * 13.0]), Color(1.0, 0.85, 0.45, 0.85))
	# guincho: barra de progresso no meio
	var gk: float = float(ex.get("guincho", -1.0))
	if gk >= 0.0:
		var w := minf(s.x * 0.5, 420.0)
		var y0 := s.y * 0.62
		draw_rect(Rect2(s.x * 0.5 - w * 0.5 - 3, y0 - 3, w + 6, 22), Color(0.02, 0.02, 0.03, 0.8))
		draw_rect(Rect2(s.x * 0.5 - w * 0.5, y0, w * gk, 16), Color(1.0, 0.8, 0.4))
		_texto(Vector2(s.x * 0.5, y0 - 12), "Guincho %d%%%s" % [int(gk * 100.0), ("  ·  " + String(ex.get("guincho_txt", ""))) if String(ex.get("guincho_txt", "")) != "" else ""], 20, Color(1.0, 0.92, 0.75))

func _grupo() -> void:
	var hs: Array = dados.get("herois", [])
	var x := 22.0
	var y := 26.0
	var retrato := size.y > size.x
	for i in hs.size():
		var h: Dictionary = hs[i]
		var w := 210.0 if not retrato else 160.0
		var px := x + (i % 2) * (w + 10.0) if retrato else x
		var py := y + (i / 2) * 64.0 if retrato else y + i * 58.0
		var ativo: bool = h["ativo"]
		var cor: Color = h["cor"]
		draw_rect(Rect2(px, py, w, 50), Color(0.03, 0.035, 0.05, 0.62 if ativo else 0.42))
		draw_rect(Rect2(px, py, 5, 50), cor)
		if ativo:
			draw_rect(Rect2(px, py, w, 50), Color(LATAO, 0.9), false, 2.0)
		_texto(Vector2(px + 14, py + 22), h["nome"] + ("  (você)" if ativo else "  IA"), 18, Color(0.95, 0.92, 0.85) if not h["caido"] else Color(0.9, 0.5, 0.45), HORIZONTAL_ALIGNMENT_LEFT, w, 5)
		# vida em losangos
		var mx: int = h["max"]
		var hp: float = h["hp"]
		var lw := minf(15.0, (w - 26.0) / float(mx))
		for k in mx:
			var c := Vector2(px + 20 + k * lw, py + 37)
			var pts := PackedVector2Array([c + Vector2(0, -6), c + Vector2(5, 0), c + Vector2(0, 6), c + Vector2(-5, 0)])
			var cheio := clampf(hp - k, 0.0, 1.0)
			draw_colored_polygon(pts, Color(0.16, 0.1, 0.1, 0.9))
			if cheio > 0.0:
				draw_colored_polygon(pts, Color(0.86, 0.22, 0.2).lerp(Color(1.0, 0.55, 0.4), 0.3) * Color(1, 1, 1, cheio))
		if h["caido"]:
			var rv: float = h["rev"]
			_texto(Vector2(px + w - 8, py + 42), "caído" if rv <= 0.0 else "%d%%" % int(rv * 100.0), 15, Color(1.0, 0.75, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 4)
		if h.get("armadura", false):
			_texto(Vector2(px + w - 8, py + 22), "armadura", 14, Color(1.0, 0.6, 0.3), HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 4)
		if h.get("preso", false):
			_texto(Vector2(px + w - 8, py + 42), "preso", 14, Color(0.9, 0.9, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 4)
		if h.get("casca", false):
			_texto(Vector2(px + w - 8, py + 42), "Casca de Gelo", 14, Color(0.6, 0.9, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, 140.0, 4)

func _controles() -> void:
	for b in botoes:
		if not b["visivel"] or (not controles_visiveis and b["id"] != "pausa"):
			continue
		var c: Vector2 = b["c"]
		var r: float = b["r"]
		var cor: Color = b["cor"]
		var aperto: bool = segura.has(b["id"])
		b["brilho"] = maxf(float(b["brilho"]) - 0.08, 0.0)
		var pr: float = b["pronta"]
		var rr := r * (0.92 if aperto else 1.0) * (1.0 + 0.12 * sin(pr * PI))
		var carga: float = b["carga"]
		var cheio: bool = carga >= 1.0
		draw_circle(c, rr, Color(0.03, 0.035, 0.05, 0.55 + 0.2 * float(b["brilho"])))
		draw_circle(c, rr, Color(cor, (0.1 if cheio else 0.03) + 0.25 * float(b["brilho"]) + (0.12 if aperto else 0.0) + 0.35 * pr))
		# recarga: o fundo escuro "enche" de baixo para cima e o aro corre em volta
		if not cheio:
			var hh := rr * 2.0 * carga
			var pts := PackedVector2Array()
			for k in 25:
				var ang := PI * 0.5 + (k / 24.0 - 0.5) * 2.0 * acos(clampf(1.0 - 2.0 * carga, -1.0, 1.0))
				pts.append(c + Vector2(cos(ang), sin(ang)) * (rr - 3.0))
			if pts.size() > 2 and carga > 0.02:
				draw_colored_polygon(pts, Color(cor, 0.16))
			draw_arc(c, rr - 2.0, -PI * 0.5, -PI * 0.5 + TAU * carga, 48, Color(cor, 0.85), 4.0, true)
		else:
			draw_arc(c, rr - 2.0, 0.0, TAU, 48, Color(cor, 0.85), 3.0, true)
		if pr > 0.0:
			# recarga PRONTA: anel que abre e some
			draw_arc(c, rr + 14.0 * (1.0 - pr), 0.0, TAU, 48, Color(1, 1, 1, pr), 3.0 * pr + 1.0, true)
		var av: float = float(b.get("aviso", 0.0))
		if av > 0.0:
			# v4 APARAR: um golpe de frente vai chegar no Cavaleiro: o botão pisca em aço frio e pede "APARE!"
			b["aviso"] = maxf(av - 0.07, 0.0)
			var pu := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 24.0)
			var aco := Color(0.62, 0.84, 1.0)
			draw_circle(c, rr, Color(aco, 0.22 * av))
			draw_arc(c, rr + 5.0 + 5.0 * pu, 0.0, TAU, 48, Color(aco, (0.55 + 0.45 * pu) * av), 4.0 + 2.0 * pu, true)
			draw_arc(c, rr + 15.0 + 3.0 * pu, -PI * 0.75, -PI * 0.25, 16, Color(0.9, 0.97, 1.0, 0.8 * av), 3.0, true)
			_texto(c + Vector2(0, -rr - 22.0), "APARE!", 20, Color(0.88, 0.96, 1.0, av), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 6)
		if b["id"] == "atk" and float(b.get("carga_atk", 0.0)) > 0.0:
			_anel_carga(c, rr, b)
		if b["id"] == "pausa":
			draw_rect(Rect2(c + Vector2(-9, -11), Vector2(6, 22)), Color(cor, 0.9))
			draw_rect(Rect2(c + Vector2(3, -11), Vector2(6, 22)), Color(cor, 0.9))
			continue
		_icone(String(b.get("icone", b["id"])), c, r, cor if cheio else Color(cor, 0.45))
		# cargas (pips) das habilidades com 2 cargas e da esquiva
		var nm: int = int(b.get("cargas_max", 1))
		if nm > 1:
			for k in nm:
				var pp := c + Vector2((k - (nm - 1) * 0.5) * 13.0, -rr + 9.0)
				draw_circle(pp, 4.5, Color(0.02, 0.02, 0.03, 0.9))
				if k < int(b.get("cargas", 0)):
					draw_circle(pp, 3.5, Color(cor, 1.0))
		var ft := 16 if r > 60 else 13
		_texto(c + Vector2(0, rr + 15.0), b["txt"], ft, Color(cor, 0.95 if cheio else 0.6), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 5)
	# joystick
	if joy_ativo:
		draw_circle(joy_c, R_JOY, Color(0.03, 0.035, 0.05, 0.35))
		draw_arc(joy_c, R_JOY, 0.0, TAU, 64, Color(LATAO, 0.55), 3.0, true)
		draw_circle(joy_c + joy * R_JOY, R_PINO, Color(LATAO, 0.55))
		draw_arc(joy_c + joy * R_JOY, R_PINO, 0.0, TAU, 40, Color(1, 0.95, 0.85, 0.8), 2.5, true)
	elif controles_visiveis:
		var c0 := Vector2(170.0, size.y - 170.0)
		draw_arc(c0, R_JOY, 0.0, TAU, 64, Color(LATAO, 0.22), 2.0, true)
		draw_circle(c0, R_PINO, Color(LATAO, 0.16))
		_texto(c0 + Vector2(0, R_JOY + 30), "arraste para andar", 16, Color(0.85, 0.82, 0.75, 0.55), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 4)

# v4: CARGA do Ataque (segurar): anel dourado por fora do botão que enche no sentido do relógio; cheio, pulsa; na
# janela da soltura perfeita fica branco e mostra "SOLTE!"
func _anel_carga(c: Vector2, rr: float, b: Dictionary) -> void:
	var k: float = b["carga_atk"]
	var cheia: bool = b.get("carga_cheia", false)
	var perf: bool = b.get("carga_perf", false)
	var ra := rr + 10.0
	draw_arc(c, ra, 0.0, TAU, 56, Color(TINTA, 0.65), 9.0, true)
	if not cheia:
		draw_arc(c, ra, -PI * 0.5, -PI * 0.5 + TAU * k, 56, Color(1.0, 0.84, 0.42, 0.95), 6.0, true)
		return
	var pu := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 18.0)
	var cc := Color(1.0, 0.98, 0.9) if perf else Color(1.0, 0.84, 0.42)
	draw_arc(c, ra + 2.0 * pu, 0.0, TAU, 56, Color(cc, 0.8 + 0.2 * pu), 6.0 + 2.0 * pu, true)
	if perf:
		draw_arc(c, ra + 10.0, 0.0, TAU, 56, Color(1, 1, 1, 0.5 * pu), 2.0, true)
		_texto(c + Vector2(0, rr * 0.62), "SOLTE!", 22, Color(1.0, 0.97, 0.88), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 7)

func _l(o: Vector2, a: Vector2, b: Vector2, k: float, cor: Color, w := 6.0) -> void:
	draw_line(o + a * k, o + b * k, cor, w * k, true)

func _icone(id: String, c: Vector2, r: float, cor: Color) -> void:
	# ícones pintados por código (traço grosso, silhueta legível no polegar)
	var k := r / 60.0
	var o := c + Vector2(0, -r * 0.08)
	match id:
		"atk", "atk_cavaleiro":
			_l(o, Vector2(-22, 22), Vector2(20, -20), k, cor, 7); _l(o, Vector2(-26, 8), Vector2(-8, 26), k, cor); _l(o, Vector2(-30, 30), Vector2(-20, 20), k, cor, 8)
		"atk_arqueira":
			draw_arc(o + Vector2(-6, 0) * k, 26.0 * k, -PI * 0.42, PI * 0.42, 16, cor, 5.0 * k, true)
			_l(o, Vector2(-6, -24), Vector2(-6, 24), k, cor, 2); _l(o, Vector2(-14, 0), Vector2(26, 0), k, cor, 4)
			draw_colored_polygon(PackedVector2Array([o + Vector2(30, 0) * k, o + Vector2(20, -6) * k, o + Vector2(20, 6) * k]), cor)
		"atk_maga":
			_l(o, Vector2(-20, 26), Vector2(12, -14), k, cor, 6)
			draw_circle(o + Vector2(16, -18) * k, 9.0 * k, cor)
			_l(o, Vector2(22, -26), Vector2(30, -34), k, cor, 3); _l(o, Vector2(26, -14), Vector2(36, -12), k, cor, 3)
		"atk_clerigo":
			_l(o, Vector2(-20, 24), Vector2(10, -6), k, cor, 7)
			draw_rect(Rect2(o + Vector2(2, -26) * k, Vector2(24, 24) * k), cor)
		"esq":
			draw_arc(o, 18.0 * k, PI * 0.9, PI * 2.1, 20, cor, 6.0 * k, true)
			_l(o, Vector2(14, -4), Vector2(26, 6), k, cor); _l(o, Vector2(14, -4), Vector2(10, 12), k, cor)
		"pancada":
			draw_circle(o, 22.0 * k, cor)
			draw_circle(o, 15.0 * k, Color(0.03, 0.035, 0.05, 0.9))
			draw_circle(o, 7.0 * k, cor)
			for i in 3:
				_l(o, Vector2(26 + i * 2, -14 + i * 14), Vector2(34 + i * 2, -18 + i * 14), k, cor, 3)
		"investida":
			draw_colored_polygon(PackedVector2Array([o + Vector2(28, 0) * k, o + Vector2(4, -20) * k, o + Vector2(4, 20) * k]), cor)
			for i in 3:
				_l(o, Vector2(-30, -12 + i * 12), Vector2(-4, -12 + i * 12), k, cor, 4)
		"grito":
			draw_colored_polygon(PackedVector2Array([o + Vector2(-20, -10) * k, o + Vector2(-6, -10) * k, o + Vector2(8, -22) * k, o + Vector2(8, 22) * k, o + Vector2(-6, 10) * k, o + Vector2(-20, 10) * k]), cor)
			for i in 3:
				draw_arc(o + Vector2(8, 0) * k, (12.0 + i * 8.0) * k, -0.7, 0.7, 10, cor, 3.0 * k, true)
		"tiro_carregado":
			# v4 Flecha-Arpão: haste grossa, ponta larga com farpas e a corda enrolada atrás
			_l(o, Vector2(-16, 6), Vector2(18, -6), k, cor, 6)
			draw_colored_polygon(PackedVector2Array([o + Vector2(34, -12) * k, o + Vector2(16, -14) * k, o + Vector2(20, 0) * k]), cor)
			draw_colored_polygon(PackedVector2Array([o + Vector2(14, -16) * k, o + Vector2(8, -6) * k, o + Vector2(18, -8) * k]), cor)
			draw_colored_polygon(PackedVector2Array([o + Vector2(22, 2) * k, o + Vector2(12, -2) * k, o + Vector2(18, -10) * k]), cor)
			draw_arc(o + Vector2(-22, 14) * k, 9.0 * k, -PI * 0.3, PI * 1.5, 12, cor, 2.5 * k, true)
			draw_arc(o + Vector2(-26, 22) * k, 6.0 * k, PI * 0.2, PI * 1.9, 10, cor, 2.5 * k, true)
			draw_rect(Rect2(o + Vector2(-34, -24) * k, Vector2(5, 30) * k), Color(cor, 0.6))
		"flecha_gelo":
			_l(o, Vector2(-26, 18), Vector2(14, -10), k, cor, 4)
			for i in 6:
				var a := i * TAU / 6.0
				_l(o + Vector2(18, -14) * k, Vector2.ZERO, Vector2(cos(a), sin(a)) * 13.0, k, cor, 3)
		"salto_chuva":
			draw_arc(o + Vector2(6, 14) * k, 18.0 * k, PI, TAU, 12, cor, 4.0 * k, true)
			for i in 3:
				_l(o, Vector2(-18 + i * 14, -28), Vector2(-24 + i * 14, -10), k, cor, 3)
		"arco_voltaico":
			draw_arc(o, 22.0 * k, 0.0, TAU, 24, cor, 4.0 * k, true)
			draw_colored_polygon(PackedVector2Array([o + Vector2(4, -24) * k, o + Vector2(-10, 2) * k, o + Vector2(2, 2) * k, o + Vector2(-4, 24) * k, o + Vector2(12, -4) * k, o + Vector2(0, -4) * k]), cor)
		"cadeia":
			var pts := [Vector2(-28, 10), Vector2(-12, -14), Vector2(2, 8), Vector2(16, -16), Vector2(30, 6)]
			for i in 4:
				_l(o, pts[i], pts[i + 1], k, cor, 4)
			for q in pts:
				draw_circle(o + q * k, 5.0 * k, cor)
		"lampejo":
			draw_circle(o + Vector2(-18, 8) * k, 7.0 * k, Color(cor, 0.5))
			draw_circle(o + Vector2(18, -8) * k, 10.0 * k, cor)
			_l(o, Vector2(-12, 5), Vector2(8, -4), k, cor, 3)
			for i in 4:
				var a2 := i * TAU / 4.0 + 0.4
				_l(o + Vector2(18, -8) * k, Vector2(cos(a2), sin(a2)) * 13.0, Vector2(cos(a2), sin(a2)) * 20.0, k, cor, 3)
		"esmagamento":
			# v4 Salto do Juízo: arco do salto caindo numa cratera com setas que puxam para o centro
			draw_arc(o + Vector2(-6, 14) * k, 22.0 * k, PI * 1.05, PI * 1.85, 14, cor, 4.0 * k, true)
			draw_rect(Rect2(o + Vector2(8, -18) * k, Vector2(14, 12) * k), cor)
			_l(o, Vector2(15, -6), Vector2(12, 6), k, cor, 4)
			draw_arc(o + Vector2(12, 26) * k, 14.0 * k, PI, TAU, 12, cor, 4.0 * k, true)
			_l(o, Vector2(-30, 26), Vector2(-14, 26), k, cor, 4); _l(o, Vector2(-18, 22), Vector2(-14, 26), k, cor, 3)
			_l(o, Vector2(38, 26), Vector2(28, 26), k, cor, 4); _l(o, Vector2(32, 22), Vector2(28, 26), k, cor, 3)
		"bencao":
			# v4 Santuário: círculo no chão (elipse) com pilares de luz baixos e uma folha no meio
			var pts_e := PackedVector2Array()
			for i in 25:
				var ae := i * TAU / 24.0
				pts_e.append(o + Vector2(cos(ae) * 30.0, 14.0 + sin(ae) * 11.0) * k)
			draw_polyline(pts_e, cor, 3.0 * k, true)
			for i in 5:
				var xp := -24.0 + i * 12.0
				var yb := 14.0 + sqrt(maxf(1.0 - pow(xp / 30.0, 2.0), 0.0)) * 11.0 * (1.0 if i % 2 == 0 else -1.0)
				_l(o, Vector2(xp, yb), Vector2(xp, yb - 14.0), k, Color(cor, 0.85), 4)
			draw_colored_polygon(PackedVector2Array([o + Vector2(0, -26) * k, o + Vector2(9, -12) * k, o + Vector2(0, 4) * k, o + Vector2(-9, -12) * k]), cor)
		"int_bau":
			draw_rect(Rect2(o + Vector2(-24, -4) * k, Vector2(48, 26) * k), cor)
			draw_arc(o + Vector2(0, -4) * k, 24.0 * k, PI, TAU, 14, cor, 6.0 * k, true)
			draw_rect(Rect2(o + Vector2(-5, -2) * k, Vector2(10, 10) * k), Color(0.03, 0.035, 0.05, 0.9))
		"int_pesado":
			draw_arc(o + Vector2(0, -2) * k, 20.0 * k, PI * 1.05, TAU - PI * 0.05, 16, cor, 6.0 * k, true)
			draw_colored_polygon(PackedVector2Array([o + Vector2(-22, -2) * k, o + Vector2(22, -2) * k, o + Vector2(26, 20) * k, o + Vector2(-26, 20) * k]), cor)
			draw_circle(o + Vector2(0, 24) * k, 5.0 * k, cor)
		"int_soltar":
			draw_colored_polygon(PackedVector2Array([o + Vector2(-18, -8) * k, o + Vector2(18, -8) * k, o + Vector2(22, 10) * k, o + Vector2(-22, 10) * k]), Color(cor, 0.6))
			_l(o, Vector2(0, 14), Vector2(0, 30), k, cor, 5)
			_l(o, Vector2(-8, 22), Vector2(0, 30), k, cor, 5); _l(o, Vector2(8, 22), Vector2(0, 30), k, cor, 5)
		"int_guincho":
			draw_arc(o, 22.0 * k, 0.0, TAU, 24, cor, 5.0 * k, true)
			for i in 4:
				var a3 := i * TAU / 4.0 + 0.3
				_l(o, Vector2.ZERO, Vector2(cos(a3), sin(a3)) * 22.0, k, cor, 4)
			draw_circle(o, 6.0 * k, cor)
		"int_trancado":
			draw_rect(Rect2(o + Vector2(-16, -2) * k, Vector2(32, 26) * k), cor)
			draw_arc(o + Vector2(0, -4) * k, 12.0 * k, PI, TAU, 12, cor, 5.0 * k, true)
		"martelo":
			draw_rect(Rect2(o + Vector2(-16, -4) * k, Vector2(32, 18) * k), cor)
			_l(o, Vector2(0, -4), Vector2(0, -30), k, cor, 5)
			for i in 3:
				_l(o, Vector2(-20 + i * 20, 22), Vector2(-20 + i * 20, 32), k, cor, 3)
		_:
			var pts2 := PackedVector2Array()
			for i in 8:
				var a := i * TAU / 8.0 - PI * 0.5
				pts2.append(o + Vector2(cos(a), sin(a)) * (22.0 if i % 2 == 0 else 9.0) * k)
			draw_colored_polygon(pts2, cor)

# ------------------------------------------------------------------ Penduricalhos: ícone pintado por código
const COR_MAT := {"gelo": Color(0.55, 0.86, 1.0), "estalo": Color(0.45, 0.88, 1.0), "agua": Color(0.3, 0.55, 0.95), "brasa": Color(1.0, 0.5, 0.18),
	"sal": Color(0.96, 0.94, 0.86), "esporo": Color(0.45, 1.0, 0.6), "fundo": Color(0.55, 0.3, 0.68), "neutra": Color(0.78, 0.74, 0.66)}
const COR_RAR := {"chumbo": Color(0.52, 0.55, 0.6), "cobre": Color(0.85, 0.5, 0.26), "prata": Color(0.85, 0.9, 0.98), "ouro_goela": Color(0.86, 0.84, 0.3), "amaldicoada": Color(0.12, 0.08, 0.1)}

func icone_reliquia(c: Vector2, r: float, d: Dictionary, brilho := 0.0) -> void:
	var mat: Color = COR_MAT.get(String(d.get("materia", "neutra")), Color.WHITE)
	var rar := String(d.get("raridade", "chumbo"))
	var mold: Color = COR_RAR.get(rar, Color.GRAY)
	var est := String(d.get("estilo", "fio"))
	# moldura da raridade (Ouro-de-Goela respira; Amaldiçoada é preta com fio vermelho)
	var resp := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 400.0) if rar == "ouro_goela" else 0.0
	draw_circle(c, r, Color(0.02, 0.02, 0.03, 0.85))
	draw_arc(c, r - 1.5, 0.0, TAU, 32, mold.lerp(Color(1, 1, 0.7), resp * 0.5), 3.0, true)
	if rar == "amaldicoada":
		draw_arc(c, r - 4.5, 0.0, TAU, 32, Color(0.9, 0.12, 0.12), 1.5, true)
	# recorte do estilo, na cor da matéria
	var k := r / 22.0
	var pol := PackedVector2Array()
	match est:
		"fio":        # lâmina (losango alto)
			pol = PackedVector2Array([c + Vector2(0, -14) * k, c + Vector2(6, 0) * k, c + Vector2(0, 14) * k, c + Vector2(-6, 0) * k])
		"passo":      # bota / divisa dupla
			pol = PackedVector2Array([c + Vector2(-10, -10) * k, c + Vector2(0, -2) * k, c + Vector2(10, -10) * k, c + Vector2(10, 2) * k, c + Vector2(0, 10) * k, c + Vector2(-10, 2) * k])
		"oracao":     # estrela de 6
			for i in 12:
				var a := i * TAU / 12.0 - PI * 0.5
				pol.append(c + Vector2(cos(a), sin(a)) * (12.0 if i % 2 == 0 else 6.0) * k)
		"laco":       # anel (nó)
			draw_arc(c, 9.0 * k, 0.0, TAU, 20, mat, 4.5 * k, true)
			draw_arc(c + Vector2(5, 0) * k, 5.0 * k, 0.0, TAU, 12, mat, 2.5 * k, true)
		"peso":       # saco/peso (trapézio)
			pol = PackedVector2Array([c + Vector2(-5, -11) * k, c + Vector2(5, -11) * k, c + Vector2(12, 11) * k, c + Vector2(-12, 11) * k])
	if pol.size() > 2:
		draw_colored_polygon(pol, mat)
		draw_polyline(pol + PackedVector2Array([pol[0]]), mat.darkened(0.55), 1.5, true)
	# símbolo do papel (canto): gota = Fonte, elo = Ponte, foice = Colheita
	var cs := c + Vector2(r * 0.62, r * 0.62)
	draw_circle(cs, 6.0 * k, Color(0.02, 0.02, 0.03, 0.95))
	match String(d.get("papel", "fonte")):
		"fonte":
			draw_circle(cs + Vector2(0, 1) * k, 2.8 * k, Color(1, 1, 1, 0.9))
			draw_colored_polygon(PackedVector2Array([cs + Vector2(0, -4) * k, cs + Vector2(2.5, 0) * k, cs + Vector2(-2.5, 0) * k]), Color(1, 1, 1, 0.9))
		"ponte":
			draw_arc(cs + Vector2(-1.8, 0) * k, 2.6 * k, 0.0, TAU, 8, Color(1, 1, 1, 0.9), 1.4 * k, true)
			draw_arc(cs + Vector2(1.8, 0) * k, 2.6 * k, 0.0, TAU, 8, Color(1, 1, 1, 0.9), 1.4 * k, true)
		"colheita":
			draw_arc(cs, 3.6 * k, -PI * 0.9, PI * 0.1, 8, Color(1, 1, 1, 0.9), 1.6 * k, true)
			draw_line(cs + Vector2(0.5, 0.5) * k, cs + Vector2(-2.5, 4.5) * k, Color(1, 1, 1, 0.9), 1.4 * k, true)
	if brilho > 0.0:
		draw_arc(c, r + 5.0 * (1.0 - brilho), 0.0, TAU, 32, Color(mat, brilho), 3.0, true)

func _cinto() -> void:
	var ci: Array = dados.get("cinto", [])
	var esp: int = int(dados.get("espacos", 4))
	var s := size
	var retrato := s.y > s.x
	var r := 20.0
	var passo := 48.0
	var x0 := s.x * 0.5 - (esp - 1) * passo * 0.5
	var y0 := s.y - 40.0 if not retrato else s.y - 360.0
	for i in esp:
		var c := Vector2(x0 + i * passo, y0)
		if i >= ci.size():
			draw_arc(c, r - 2.0, 0.0, TAU, 24, Color(0.85, 0.82, 0.75, 0.25), 2.0, true)
			continue
		var d: Dictionary = ci[i]
		icone_reliquia(c, r, d, float(pisca.get(String(d["id"]), 0.0)))
		# argolas das pilhas
		var n: int = int(d["pilhas"])
		for k in n:
			draw_arc(c + Vector2((k - (n - 1) * 0.5) * 9.0, -r - 5.0), 3.5, 0.0, TAU, 10, Color(0.95, 0.85, 0.5), 1.6, true)
		if d.get("ligada", false):
			draw_arc(c, r + 3.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.35, 0.8), 1.5, true)
		if d.get("maldita", false) and not d.get("quebrada", false):
			_texto(c + Vector2(0, r + 13.0), "PREÇO", 10, Color(1.0, 0.25, 0.25), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 3)
	# conjuntos acesos (contas): "Gelo 2/3"
	var cj: Array = dados.get("conjuntos", [])
	var tx := ""
	for c2 in cj:
		tx += "%s %d/3   " % [String(c2[0]).capitalize(), int(c2[1])]
	if tx != "":
		_texto(Vector2(s.x * 0.5, y0 - r - 16.0), tx.strip_edges(), 14, Color(0.95, 0.88, 0.6), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 4)

func _quebrar(txt: String, n: int) -> Array:
	var out := []
	var linha := ""
	for w in txt.split(" "):
		if (linha + " " + w).length() > n and linha != "":
			out.append(linha); linha = w
		else:
			linha = (linha + " " + w).strip_edges()
	if linha != "":
		out.append(linha)
	return out

func _escolha() -> void:
	cartas_rect.clear()
	if escolha.is_empty():
		return
	var s := size
	var retrato := s.y > s.x
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.01, 0.012, 0.02, 0.72))
	_texto(Vector2(s.x * 0.5, 70.0 if not retrato else 150.0), "Escolha um Penduricalho", 34, Color(0.98, 0.9, 0.74))
	_texto(Vector2(s.x * 0.5, 100.0 if not retrato else 182.0), "%s  ·  toque numa carta (teclas 1, 2, 3 · Esc pula)" % escolha.get("heroi", ""), 17, Color(0.8, 0.82, 0.88))
	var cartas: Array = escolha.get("cartas", [])
	var w := 300.0 if not retrato else s.x - 80.0
	var hgt := 380.0 if not retrato else 250.0
	var t := Time.get_ticks_msec() / 1000.0
	for i in cartas.size():
		var d: Dictionary = cartas[i]
		var pos := Vector2(s.x * 0.5 + (i - 1) * (w + 28.0) - w * 0.5, 140.0) if not retrato else Vector2(40.0, 220.0 + i * (hgt + 16.0))
		# as cartas balançam penduradas (a Respiração do abismo)
		pos.y += sin(t * 1.3 + i * 1.7) * 4.0
		var rc := Rect2(pos, Vector2(w, hgt))
		cartas_rect.append(rc)
		var rar := String(d["raridade"])
		var mold: Color = COR_RAR.get(rar, Color.GRAY)
		if not retrato:
			draw_line(Vector2(pos.x + w * 0.5, 110.0), Vector2(pos.x + w * 0.5, pos.y), Color(0.6, 0.5, 0.35, 0.8), 2.0)
		draw_rect(rc, Color(0.05, 0.055, 0.07, 0.95))
		draw_rect(rc, mold if rar != "amaldicoada" else Color(0.85, 0.12, 0.12), false, 3.0)
		if String(d.get("sinergia", "")) != "":
			draw_rect(rc.grow(5.0), Color(1.0, 0.82, 0.3, 0.75 + 0.25 * sin(t * 4.0)), false, 2.0)
		var cx := pos.x + w * 0.5
		var cy := pos.y + (70.0 if not retrato else 60.0)
		if retrato:
			cx = pos.x + 60.0; cy = pos.y + hgt * 0.5
		icone_reliquia(Vector2(cx, cy), 40.0 if not retrato else 34.0, d, 0.0)
		var tx0 := pos.x + 18.0 if not retrato else pos.x + 118.0
		var tw := w - 36.0 if not retrato else w - 136.0
		var ty := pos.y + 140.0 if not retrato else pos.y + 34.0
		_texto(Vector2(tx0, ty), String(d["nome"]), 21, Color(0.98, 0.93, 0.8), HORIZONTAL_ALIGNMENT_LEFT, tw, 5)
		var nm_mat: String = {"gelo": "Gelo", "estalo": "Estalo", "agua": "Água", "brasa": "Brasa", "sal": "Sal", "esporo": "Esporo", "fundo": "Fundo", "neutra": "Neutra"}.get(String(d["materia"]), "")
		var nm_est: String = {"fio": "Fio", "passo": "Passo", "oracao": "Oração", "laco": "Laço", "peso": "Peso"}.get(String(d["estilo"]), "")
		var nm_pap: String = {"fonte": "Fonte", "ponte": "Ponte", "colheita": "Colheita"}.get(String(d["papel"]), "")
		_texto(Vector2(tx0, ty + 24.0), "%s  ·  %s · %s · %s" % [_nome_rar(rar), nm_mat, nm_est, nm_pap], 13, mold.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT, tw, 4)
		_texto(Vector2(tx0 + tw - 70.0, pos.y + hgt - 16.0), "pilha %d/%d" % [int(d["pilhas"]), int(d["max"])], 13, Color(0.75, 0.75, 0.82), HORIZONTAL_ALIGNMENT_LEFT, 80.0, 3)
		if String(d.get("troca", "")) != "":
			_texto(Vector2(tx0, pos.y + hgt - 62.0), "cinto cheio: troca por " + String(d["troca"]), 14, Color(1.0, 0.6, 0.4), HORIZONTAL_ALIGNMENT_LEFT, tw, 4)
		var ly := ty + 52.0
		for linha in _quebrar(String(d["texto"]), int(tw / 9.0)):
			var cor_l := Color(0.88, 0.9, 0.95)
			if "PREÇO" in linha:
				cor_l = Color(1.0, 0.45, 0.4)
			_texto(Vector2(tx0, ly), linha, 16, cor_l, HORIZONTAL_ALIGNMENT_LEFT, tw, 4)
			ly += 21.0
		if String(d.get("sinergia", "")) != "":
			_texto(Vector2(tx0, pos.y + hgt - 40.0), String(d["sinergia"]), 16, Color(1.0, 0.85, 0.35), HORIZONTAL_ALIGNMENT_LEFT, tw, 4)
		if String(d.get("preco", "")) != "":
			_texto(Vector2(tx0 + tw * 0.6, pos.y + hgt - 40.0), String(d["preco"]), 16, Color(1.0, 0.25, 0.25), HORIZONTAL_ALIGNMENT_LEFT, tw, 4)
		_texto(Vector2(tx0, pos.y + hgt - 16.0), "[%d]" % (i + 1), 15, Color(0.7, 0.72, 0.8), HORIZONTAL_ALIGNMENT_LEFT, tw, 3)

func _nome_rar(r: String) -> String:
	return {"chumbo": "Chumbo", "cobre": "Cobre", "prata": "Prata", "ouro_goela": "Ouro-de-Goela", "amaldicoada": "Amaldiçoada"}.get(r, r)
