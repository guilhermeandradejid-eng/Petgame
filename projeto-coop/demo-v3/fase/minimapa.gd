extends Control
# Minimapa da expedição (e a planta completa em modo 'planta'): o chão andável pintado pela cor da área a partir
# do campo de distância do terreno, caminhos, baús (comum/raro/trancado), sacos, placas, o Badalo, a corda,
# heróis e o objetivo. No modo planta também: gatilhos e pontos de entrada dos encontros, nomes e legenda.
const D = preload("res://fase/dados.gd")
const Terreno = preload("res://fase/terreno.gd")

var fase                    # o nó fase.gd
var planta := false         # mapa completo (entrega mapa.png)
var tex: ImageTexture
var escala := 1.0
var origem := Vector2.ZERO
var mostrar_tudo := false   # minimapa: só as áreas visitadas aparecem (névoa de guerra); planta: tudo
var fonte: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fonte = ThemeDB.fallback_font
	_gerar_textura()

func _gerar_textura() -> void:
	var ter = fase.ter
	var px := 2 if planta else 1      # pixels por metro
	var w := int((Terreno.X1 - Terreno.X0) * px); var h := int((Terreno.Z1 - Terreno.Z0) * px)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for j in h:
		for i in w:
			var p := Vector2(Terreno.X0 + (i + 0.5) / px, Terreno.Z0 + (j + 0.5) / px)
			var d: float = ter.d_andavel(p)
			var hh: float = ter.h(p)
			var c := Color(0, 0, 0, 0)
			if d < 0.0:
				var an: String = D.ORDEM_AREAS[ter.area_de(p)]
				var ca: Color = D.AREAS[an]["cor"]
				c = Color(0.16, 0.17, 0.2).lerp(ca, 0.38)
				c.a = 0.92
				if d > -0.5:
					c = c.lightened(0.35)
				if ter.dist_trilha(p) < 0.8:
					c = c.lerp(Color(0.62, 0.52, 0.38), 0.45)
				if (((p - D.POCA_AGUA["c"]) / D.POCA_AGUA["r"]).length() < 1.0):
					c = Color(0.25, 0.45, 0.62, 0.95)
			elif hh > 0.8:
				c = Color(0.1, 0.11, 0.13, 0.75 if planta else 0.55)   # crista e paredões
			elif planta:
				c = Color(0.03, 0.035, 0.05, 0.9)                     # abismo
			img.set_pixel(i, j, c)
	tex = ImageTexture.create_from_image(img)

func _process(_d: float) -> void:
	queue_redraw()

func m2t(p: Vector2) -> Vector2:
	return origem + (p - Vector2(Terreno.X0, Terreno.Z0)) * escala

func _draw() -> void:
	if tex == null:
		return
	var W := Vector2(Terreno.X1 - Terreno.X0, Terreno.Z1 - Terreno.Z0)
	escala = minf(size.x / W.x, size.y / W.y)
	origem = (size - W * escala) * 0.5
	if not planta:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.06, 0.55))
	draw_texture_rect(tex, Rect2(origem, W * escala), false)
	var vis: Dictionary = fase.areas_visitadas
	# névoa de guerra no minimapa: áreas não visitadas ficam escuras
	if not planta and not mostrar_tudo:
		for an in D.ORDEM_AREAS:
			if vis.has(an):
				continue
			var A: Dictionary = D.AREAS[an]
			var c := m2t(A["c"])
			var r: Vector2 = A["r"] * escala * 1.15
			_elipse(c, r, Color(0.03, 0.04, 0.06, 0.82))
	var fs := 13 if planta else 9
	# encontros (planta): gatilho e pontos de entrada
	if planta:
		for e in D.ENCONTROS:
			var g: Dictionary = e["gatilho"]
			if g.has("p"):
				draw_arc(m2t(g["p"]), float(g["r"]) * escala, 0, TAU, 32, Color(0.94, 0.24, 0.62, 0.8), 2.0)
			for s in e["spawns"]:
				_x(m2t(s), 4.0, Color(0.94, 0.24, 0.62))
			if g.has("p"):
				var txt := "%s" % e["id"]
				var n := 0
				for onda in e["ondas"]:
					for par in onda:
						n += int(par[1])
				txt += " (%d ondas, %d)" % [e["ondas"].size(), n] if e["ondas"].size() > 1 else " (%d)" % n
				draw_string(fonte, m2t(g["p"]) + Vector2(-20, float(g["r"]) * escala + 13), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.6, 0.8))
		for s in D.ENCONTROS[4].get("selos", []) + D.ENCONTROS[6].get("selos", []):
			draw_rect(Rect2(m2t(s) - Vector2(5, 5), Vector2(10, 10)), Color(0.94, 0.24, 0.62, 0.5), false, 2.0)
	# marcos
	var corda := m2t(D.CORDA)
	draw_circle(corda, 6.0 if planta else 4.0, Color(1.0, 0.8, 0.4))
	draw_circle(corda, 3.0 if planta else 2.0, Color(0.2, 0.15, 0.1))
	if planta:
		draw_string(fonte, corda + Vector2(9, 4), "corda / guincho", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.85, 0.6))
	for pl in D.PLACAS:
		var c := m2t(pl["p"])
		var af: bool = fase.placas.get(pl["id"], {}).get("afundada", false)
		draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), Color(0.4, 0.95, 0.9) if af else Color(0.3, 0.6, 0.6), not planta)
	for bid in fase.baus:
		var b: Dictionary = fase.baus[bid]
		if not planta and (not b["visivel"] or not vis.has(b["def"]["area"])):
			continue
		var c := m2t(b["def"]["p"])
		var cor: Color = {"comum": Color(0.95, 0.7, 0.35), "raro": Color(0.55, 0.8, 1.0), "trancado": Color(0.4, 0.95, 0.9)}[b["def"]["tipo"]]
		if b["aberto"]:
			cor = cor.darkened(0.6)
		var s := 6.0 if planta else 4.0
		draw_rect(Rect2(c - Vector2(s, s * 0.7), Vector2(s * 2, s * 1.4)), cor)
		draw_rect(Rect2(c - Vector2(s, s * 0.7), Vector2(s * 2, s * 1.4)), Color(0.05, 0.05, 0.06), false, 1.0)
		if planta:
			var extra := ""
			if b["def"].has("apos"):
				extra = " após " + b["def"]["apos"]
			if b["def"].has("placas"):
				extra = " (2 placas)"
			if b["def"].get("segredo", false):
				extra = " (segredo)"
			draw_string(fonte, c + Vector2(-20, -10), "baú %s%s" % [b["def"]["tipo"], extra], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, cor.lightened(0.3))
	for sid in fase.sacos:
		var s: Dictionary = fase.sacos[sid]
		if s["pego"] or (not planta and not vis.has(s["def"]["area"])):
			continue
		draw_circle(m2t(s["def"]["p"]), 3.5 if planta else 2.2, Color(1.0, 0.85, 0.3))
		if planta:
			draw_string(fonte, m2t(s["def"]["p"]) + Vector2(5, 4), "%d" % int(s["def"]["ouro"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.85, 0.3))
	# o Badalo
	var bp: Vector3 = fase.pesado["pos"]
	var bc := m2t(Vector2(bp.x, bp.z))
	_diamante(bc, 7.0 if planta else 5.0, Color(1.0, 0.72, 0.3))
	if planta:
		draw_string(fonte, bc + Vector2(-140, 26), "Badalo de Thessimor (saque pesado)", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.8, 0.45))
		var e := m2t(D.ESCOMBROS["p"])
		_x(e, 7.0, Color(0.8, 0.8, 0.75))
		draw_string(fonte, e + Vector2(10, 4), "escombros (abrem na subida)", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.85, 0.8))
		var pw := m2t(D.PAREDE_SEGREDO["p"])
		_x(pw, 5.0, Color(0.5, 0.8, 1.0))
		draw_string(fonte, pw + Vector2(-150, -8), "parede rachada (segredo)", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.85, 1.0))
		# nomes das áreas
		for an in D.ORDEM_AREAS:
			var A: Dictionary = D.AREAS[an]
			var c := m2t(A["c"]) + Vector2(-60, -A["r"].y * escala - 6)
			draw_string(fonte, c + Vector2(1, 1), A["nome"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0, 0, 0, 0.8))
			draw_string(fonte, c, A["nome"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, (A["cor"] as Color).lightened(0.35))
		# rota da subida (seta tracejada pela trilha da volta)
		var vp: Array = D.CAMINHOS[4]["pts"]
		for i in vp.size() - 1:
			_tracejado(m2t(vp[i]), m2t(vp[i + 1]), Color(1.0, 0.72, 0.3, 0.9))
	# objetivo (minimapa)
	if not planta and fase.fase != "resultado":
		var ob: Dictionary = fase.objetivo()
		if ob.has("pos"):
			var op: Vector3 = ob["pos"]
			var oc := m2t(Vector2(op.x, op.z))
			draw_arc(oc, 5.0 + 1.5 * sin(fase.t * 5.0), 0, TAU, 16, Color(1.0, 0.9, 0.5), 1.5)
	# heróis
	var cores := [Color("f0a030"), Color("38d4e4"), Color("3e7cf0"), Color("c8323c")]
	for i in fase.herois.size():
		var hr: Node3D = fase.herois[i]
		var hp := m2t(Vector2(hr.global_position.x, hr.global_position.z))
		draw_circle(hp, 4.5 if i == 0 else 3.2, cores[i % 4])
		draw_arc(hp, 4.5 if i == 0 else 3.2, 0, TAU, 12, Color(0.05, 0.05, 0.06), 1.2)
	if not planta:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.75, 0.6, 0.5), false, 1.5)

func _elipse(c: Vector2, r: Vector2, cor: Color) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, cor)

func _x(c: Vector2, s: float, cor: Color) -> void:
	draw_line(c - Vector2(s, s), c + Vector2(s, s), cor, 2.0)
	draw_line(c - Vector2(s, -s), c + Vector2(s, -s), cor, 2.0)

func _diamante(c: Vector2, s: float, cor: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)]), cor)
	draw_polyline(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0), c + Vector2(0, -s)]), Color(0.1, 0.06, 0.02), 1.2)

func _tracejado(a: Vector2, b: Vector2, cor: Color) -> void:
	var L := (b - a).length()
	var n := int(L / 8.0)
	for k in n:
		if k % 2 == 0:
			draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), cor, 2.5)
