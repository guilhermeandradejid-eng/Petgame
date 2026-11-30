extends Control
# HUD de toque da demo: joystick virtual flutuante (metade esquerda), botões de ação (direita), barra do grupo,
# contador de ondas e abates, faixas de aviso, números de dano e o clarão vermelho quando o herói apanha.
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
var numeros: Array = []            # [pos3d, texto, cor, idade, tam]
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
		{"id": "atk", "txt": "Ataque", "r": 82.0, "cor": Color(0.98, 0.86, 0.6)},
		{"id": "hab", "txt": "Habilidade", "r": 58.0, "cor": Color(0.98, 0.66, 0.36)},
		{"id": "esq", "txt": "Esquiva", "r": 54.0, "cor": Color(0.66, 0.86, 1.0)},
		{"id": "pas", "txt": "Passar", "r": 44.0, "cor": Color(0.82, 0.9, 0.7)},
		{"id": "res", "txt": "Resina", "r": 42.0, "cor": Color(1.0, 0.7, 0.28)},
		{"id": "pausa", "txt": "", "r": 32.0, "cor": Color(0.9, 0.88, 0.82)},
	]
	for b in botoes:
		b["c"] = Vector2.ZERO
		b["visivel"] = true
		b["carga"] = 1.0
		b["brilho"] = 0.0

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
	var base := Vector2(s.x - m - 92.0, s.y - m - 96.0)
	if retrato:
		base = Vector2(s.x - m - 92.0, s.y - m - 150.0)
	botao("atk")["c"] = base
	botao("hab")["c"] = base + Vector2(-34.0, -150.0)
	botao("esq")["c"] = base + Vector2(-168.0, 14.0)
	botao("pas")["c"] = base + Vector2(-150.0, -112.0)
	botao("res")["c"] = base + Vector2(-252.0, -64.0)
	botao("pausa")["c"] = Vector2(s.x - 48.0, 48.0)

func _process(_d: float) -> void:
	layout()
	dano_flash = maxf(dano_flash - 0.045, 0.0)
	if banner_t > 0.0:
		banner_t -= 1.0 / 60.0
	for n in numeros:
		n[3] = float(n[3]) + 1.0 / 60.0
	numeros = numeros.filter(func(n): return float(n[3]) < 1.0)
	queue_redraw()

func numero(p: Vector3, txt: String, cor: Color, tam := 30) -> void:
	if numeros.size() > 24:
		numeros.pop_front()
	numeros.append([p, txt, cor, 0.0, tam])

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
		w = 600.0
		p.x -= 300.0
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
			var p2 := _local(cam.unproject_position(p3))
			var t := float(n[3])
			var esc := 1.0 + 0.6 * exp(-t * 14.0)
			var a := 1.0 - smoothstep(0.6, 1.0, t)
			var c: Color = n[2]
			_texto(p2, n[1], int(float(n[4]) * esc), Color(c, a), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 7)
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
		var y := s.y * 0.36
		draw_rect(Rect2(0, y - 58, s.x, 96 if banner_sub != "" else 76), Color(0.02, 0.025, 0.035, 0.55 * a))
		draw_rect(Rect2(0, y - 58, s.x, 2), Color(LATAO, 0.7 * a))
		draw_rect(Rect2(0, y + (38 if banner_sub != "" else 18), s.x, 2), Color(LATAO, 0.7 * a))
		_texto(Vector2(s.x * 0.5, y), banner, 46, Color(0.98, 0.9, 0.74, a))
		if banner_sub != "":
			_texto(Vector2(s.x * 0.5, y + 28), banner_sub, 22, Color(0.85, 0.86, 0.9, a))
	_controles()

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
		if h.get("prumo", false):
			_texto(Vector2(px + w - 8, py + 22), "Prumo", 14, Color(0.95, 0.78, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 4)
		if h.get("preso", false):
			_texto(Vector2(px + w - 8, py + 42), "preso", 14, Color(0.9, 0.9, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 4)
		if h.get("visgo", false):
			_texto(Vector2(px + w - 8, py + 42), "Visgo", 14, Color(1.0, 0.7, 0.28), HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 4)

func _controles() -> void:
	for b in botoes:
		if not b["visivel"] or (not controles_visiveis and b["id"] != "pausa"):
			continue
		var c: Vector2 = b["c"]
		var r: float = b["r"]
		var cor: Color = b["cor"]
		var aperto: bool = segura.has(b["id"])
		b["brilho"] = maxf(float(b["brilho"]) - 0.08, 0.0)
		var rr := r * (0.92 if aperto else 1.0)
		draw_circle(c, rr, Color(0.03, 0.035, 0.05, 0.5 + 0.2 * float(b["brilho"])))
		draw_circle(c, rr, Color(cor, 0.1 + 0.25 * float(b["brilho"]) + (0.12 if aperto else 0.0)))
		var carga: float = b["carga"]
		draw_arc(c, rr - 2.0, 0.0, TAU, 48, Color(cor, 0.25), 3.0, true)
		if carga < 1.0:
			draw_arc(c, rr - 2.0, -PI * 0.5, -PI * 0.5 + TAU * carga, 48, Color(cor, 0.85), 4.0, true)
		else:
			draw_arc(c, rr - 2.0, 0.0, TAU, 48, Color(cor, 0.8), 3.0, true)
		if b["id"] == "pausa":
			draw_rect(Rect2(c + Vector2(-9, -11), Vector2(6, 22)), Color(cor, 0.9))
			draw_rect(Rect2(c + Vector2(3, -11), Vector2(6, 22)), Color(cor, 0.9))
			continue
		_icone(b["id"], c, r, cor if carga >= 1.0 else Color(cor, 0.45))
		_texto(c + Vector2(0, r * 0.62), b["txt"], 17 if r > 50 else 15, Color(cor, 0.95 if carga >= 1.0 else 0.6), HORIZONTAL_ALIGNMENT_CENTER, -1.0, 5)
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

func _icone(id: String, c: Vector2, r: float, cor: Color) -> void:
	# ícones desenhados (traço grosso, leitura imediata): lâmina, estrela de habilidade, seta de esquiva, arco do lance
	var k := r / 60.0
	var o := c + Vector2(0, -r * 0.12)
	match id:
		"atk":
			draw_line(o + Vector2(-22, 22) * k, o + Vector2(20, -20) * k, cor, 7.0 * k, true)
			draw_line(o + Vector2(-26, 8) * k, o + Vector2(-8, 26) * k, cor, 6.0 * k, true)
			draw_line(o + Vector2(-30, 30) * k, o + Vector2(-20, 20) * k, cor, 8.0 * k, true)
		"hab":
			var pts := PackedVector2Array()
			for i in 8:
				var a := i * TAU / 8.0 - PI * 0.5
				pts.append(o + Vector2(cos(a), sin(a)) * (22.0 if i % 2 == 0 else 9.0) * k)
			draw_colored_polygon(pts, cor)
		"esq":
			draw_arc(o, 18.0 * k, PI * 0.9, PI * 2.1, 20, cor, 6.0 * k, true)
			draw_line(o + Vector2(14, -4) * k, o + Vector2(26, 6) * k, cor, 6.0 * k, true)
			draw_line(o + Vector2(14, -4) * k, o + Vector2(10, 12) * k, cor, 6.0 * k, true)
		"pas":
			draw_arc(o + Vector2(0, 10) * k, 22.0 * k, PI * 1.1, PI * 1.9, 20, cor, 5.0 * k, true)
			draw_circle(o + Vector2(18, -4) * k, 6.0 * k, cor)
		"res":
			draw_circle(o + Vector2(0, 4) * k, 12.0 * k, cor)
			draw_colored_polygon(PackedVector2Array([o + Vector2(-9, -2) * k, o + Vector2(0, -22) * k, o + Vector2(9, -2) * k]), cor)
