extends Control
# Tela de resultado da expedição: ouro, relíquias, tempo, inimigos, o Badalo, baús e segredo.
# Uso: add_child(fase.criar_tela_resultado()) numa CanvasLayer. Sinal 'continuar' no botão.
signal continuar()

const NOMES := {"afogado": "Afogados", "lanterneiro": "Lanterneiros", "aranha": "Aranhas-de-teia", "cultista": "Cultistas",
	"brotado": "Brotados", "guarda": "Guardas Afundados", "carrasco": "Carrasco de Thessimor"}

func rot(txt: String, tam: int, cor := Color(0.96, 0.92, 0.84)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.05))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func montar(r: Dictionary) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new(); fundo.color = Color(0.02, 0.025, 0.04, 0.82)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var pn := PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.06, 0.07, 0.09, 0.94); sb.set_corner_radius_all(16)
	sb.border_color = Color(0.9, 0.72, 0.4, 0.7); sb.set_border_width_all(2); sb.content_margin_left = 34; sb.content_margin_right = 34
	sb.content_margin_top = 22; sb.content_margin_bottom = 22
	pn.add_theme_stylebox_override("panel", sb)
	cc.add_child(pn)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8)
	pn.add_child(v)
	var ok: bool = r.get("badalo", false)
	var derrota: bool = r.get("derrota", false)
	if derrota:
		v.add_child(rot("A GUILDA CAIU", 40, Color(0.95, 0.45, 0.4)))
		v.add_child(rot("o saque ficou no abismo; a corda puxou os corpos de volta", 18, Color(0.85, 0.75, 0.72)))
	else:
		v.add_child(rot("A GUILDA SUBIU" if ok else "SUBIDA SEM O BADALO", 40, Color(1.0, 0.82, 0.5) if ok else Color(0.8, 0.85, 0.95)))
	v.add_child(rot("Mata de Lume, Andar 1", 18, Color(0.7, 0.75, 0.8)))
	var tm := float(r.get("tempo", 0.0))
	var g := GridContainer.new(); g.columns = 2
	g.add_theme_constant_override("h_separation", 40); g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	var linhas := [
		["Ouro", "%d" % int(r.get("ouro", 0))],
		["Tempo", "%d:%02d" % [int(tm) / 60, int(tm) % 60]],
		["Inimigos derrotados", "%d" % int(r.get("inimigos", 0))],
		["Baús abertos", "%d de %d" % [int(r.get("baus", 0)), int(r.get("baus_total", 0))]],
		["Badalo de Thessimor", "trazido" if ok else "ficou no fundo"],
		["Segredo da ruína", "achado" if r.get("segredo", false) else "não achado"],
	]
	for l in linhas:
		var a := rot(l[0], 22, Color(0.78, 0.8, 0.84)); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var b := rot(l[1], 22, Color(1.0, 0.9, 0.7)); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(a); g.add_child(b)
	var rel: Array = r.get("reliquias", [])
	v.add_child(rot("Relíquias (%d)" % rel.size(), 22, Color(0.6, 0.85, 1.0)))
	for x in rel:
		var re: Dictionary = x["reliquia"]
		var quem: String = x.get("heroi", "")
		v.add_child(rot("%s  ·  %s%s" % [re.get("nome", re.get("id", "?")), re.get("raridade", ""), ("  (" + quem + ")") if quem != "" else ""], 18))
	var pt: Dictionary = r.get("por_tipo", {})
	var partes := []
	for k in pt:
		if NOMES.has(k):
			partes.append("%d %s" % [pt[k], NOMES[k]])
	if partes.size() > 0:
		var l := rot(", ".join(partes), 15, Color(0.7, 0.72, 0.76))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(520, 0)
		v.add_child(l)
	var bt := Button.new(); bt.text = "Voltar ao título" if derrota else "Voltar à Sede"
	bt.add_theme_font_size_override("font_size", 24)
	bt.custom_minimum_size = Vector2(260, 64)
	bt.focus_mode = Control.FOCUS_NONE
	bt.pressed.connect(func(): continuar.emit())
	var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(bt)
	v.add_child(hb)
