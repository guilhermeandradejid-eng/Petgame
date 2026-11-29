extends CanvasLayer
# Rodada 2 (cenário): pós-processamento de tela nos dois renderers. Monta a LUT 3D (33^3) por código a partir de uma
# gradação cinematográfica em espaço de exibição: sombras frias (azul-petróleo), luzes quentes (âmbar), curva em S
# suave com o preto preservado, saturação um pouco maior nos meios-tons e um ombro que segura os altos.
var rect: ColorRect
var mat: ShaderMaterial
var lut: ImageTexture3D

static func gradar(c: Color) -> Color:
	var r := c.r; var g := c.g; var b := c.b
	var l := 0.2126 * r + 0.7152 * g + 0.0722 * b
	# split-toning: sombras frias, altas quentes
	var ws := pow(1.0 - l, 3.0)
	var wh := pow(l, 1.6)
	r += ws * -0.010 + wh * 0.040
	g += ws * 0.004 + wh * 0.012
	b += ws * 0.016 + wh * -0.045
	# curva em S em volta de 0,4 (o preto e o branco ficam), mistura de 35%
	var s := func(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		var y := x * x * (3.0 - 2.0 * x)
		var k := 0.4
		var z := k * pow(x / k, 1.35) if x < k else 1.0 - (1.0 - k) * pow((1.0 - x) / (1.0 - k), 1.15)
		return lerpf(x, lerpf(z, y, 0.15), 0.35)
	r = s.call(r); g = s.call(g); b = s.call(b)
	# saturação +10% nos meios-tons
	var l2 := 0.2126 * r + 0.7152 * g + 0.0722 * b
	var sk := 1.0 + 0.10 * (1.0 - absf(l2 * 2.0 - 1.0))
	r = l2 + (r - l2) * sk; g = l2 + (g - l2) * sk; b = l2 + (b - l2) * sk
	# ombro: segura os altos para o glow não lavar
	var om := func(x: float) -> float:
		return x if x < 0.82 else 0.82 + (1.0 - 0.82) * (1.0 - exp(-(x - 0.82) / (1.0 - 0.82) * 1.2)) / (1.0 - exp(-1.2))
	return Color(clampf(om.call(r), 0, 1), clampf(om.call(g), 0, 1), clampf(om.call(b), 0, 1))

func construir(forca := 1.0, vinheta := 0.5) -> void:
	layer = 50
	var N := 33
	var imgs: Array[Image] = []
	for z in N:
		var im := Image.create(N, N, false, Image.FORMAT_RGB8)
		for y in N:
			for x in N:
				im.set_pixel(x, y, gradar(Color(float(x) / (N - 1), float(y) / (N - 1), float(z) / (N - 1))))
		imgs.append(im)
	lut = ImageTexture3D.new()
	lut.create(Image.FORMAT_RGB8, N, N, N, false, imgs)
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/pos.gdshader")
	mat.set_shader_parameter("lut", lut)
	mat.set_shader_parameter("lut_k", forca)
	mat.set_shader_parameter("vinheta", vinheta)
	rect.material = mat
	add_child(rect)

func passo(f: int, ab := 0.0) -> void:
	mat.set_shader_parameter("quadro", float(f % 97))
	mat.set_shader_parameter("ab", ab)
