extends Node
# JUICE CENTRAL do jogo (v3). Uma chamada no quadro de contato — golpe(ficha, ...) — dispara, no MESMO quadro:
#   hit-stop (a história para; a câmera, a água e as partículas de ambiente continuam),
#   câmera lenta curta (golpe final / ultimate),
#   tremor de tela DIRECIONAL por trauma² com decaimento, rolagem leve e soco de zoom (punch) com mola,
#   flash branco de 1-2 quadros e achatamento (squash & stretch) no alvo, tranco nas molas do atacante,
#   onda de choque no cenário (globais 'choque'/'choque_b': fungos, musgo e grama achatam e balançam com mola).
# Tudo proporcional ao peso da ficha (tremor, hitstop, zoom, camera_lenta, knockback de assets/fichas3.json).
# Uso por quadro REAL:  var passo_historia := juice.avancar()   (0 no hit-stop, lento_k na câmera lenta, 1 normal)
#                       juice.aplicar_camera(cam, xf_base, fov_base)   (depois de posicionar a câmera de jogo)
# Funciona igual no Forward+ e no Compatibility (só mexe em transformações e uniformes globais).

var congela := 0.0          # quadros reais de hit-stop restantes (demo: fracionário, segue o delta real)
var lento := 0.0            # quadros reais de câmera lenta restantes
var kf := 1.0               # demo: quadros de 60 Hz neste quadro real (2 a 30 fps)
var lento_k := 0.35
var trauma := 0.0
var trauma_dir := Vector3.ZERO
var punch := 0.0            # zoom de soco (0..~0.12), com mola
var punch_v := 0.0
var rol := 0.0
var t_real := 0
var choque_s := 99.0
var choque_p := Vector3(0, -999, 0)
var choque_w := 0.0
var choque_r := 3.0
var decai := 0.028          # trauma perdido por quadro real
var log_contatos: Array = [] # [quadro real, nome, ficha resumida] (para a folha de timing)

func avancar(k_real := 1.0) -> float:
	# chame 1x por quadro real, ANTES de animar; devolve quanto a história anda neste quadro.
	# demo: k_real = delta * 60 (o jogo anda no mesmo ritmo a 30 ou 60 fps)
	kf = k_real
	t_real += 1
	choque_s += k_real / 60.0
	var k := k_real
	if congela > 0.0:
		var usa := minf(congela, k_real)
		congela -= usa
		k = k_real - usa
	elif lento > 0.0:
		lento -= k_real
		k = lento_k * k_real
	_globais()
	return k

func congelado() -> bool:
	return congela > 0.0

# ------------------------------------------------------------------ o golpe
func golpe(fc: Dictionary, pos: Vector3, dir: Vector3, alvo = null, atacante = null, nome := "") -> void:
	var peso: float = float(fc.get("tremor", 0.3))
	var hs: int = int(fc.get("hitstop", 0))
	congela = maxf(congela, float(hs))
	var cl: int = int(fc.get("camera_lenta", 0))
	if cl > 0:
		# a câmera lenta começa DEPOIS do hit-stop e dura cl quadros da história
		lento = maxf(lento, ceil(cl / lento_k))
	tremer(peso, dir if String(fc.get("peso", "")) != "pesado" or dir.y < -0.5 else (dir + Vector3.DOWN * 0.8).normalized())
	# demo (hierarquia de impacto): soco de zoom só em golpe com zoom na ficha (especiais/pesados); básicos sem zoom
	var z := float(fc.get("zoom", 0.0))
	if z > 0.0:
		soco(z + 0.012 + 0.03 * peso)
	if alvo:
		if alvo.has_method("flash"):
			alvo.flash(1 if peso < 0.15 else (2 if peso < 0.5 else 3))
		if alvo.has_method("impacto"):
			alvo.impacto(0.45 + peso, 0.12 + 0.2 * peso)
		if alvo.has_method("reagir"):
			alvo.reagir(dir, 0.5 + 1.1 * peso)
	if atacante and atacante.get("mola"):
		atacante.mola.empurrao(dir * (0.6 + peso))
	choque_cenario(Vector3(pos.x, pos.y, pos.z), clampf(0.15 + 1.1 * peso, 0.0, 1.0), 1.4 + 4.0 * peso)
	log_contatos.append([t_real, nome, hs, peso])

func tremer(forca: float, dir := Vector3.ZERO) -> void:
	trauma = clampf(trauma + forca, 0.0, 1.0)
	if dir.length() > 0.01:
		trauma_dir = dir.normalized()

func soco(k: float) -> void:
	punch_v += k * 9.0

func choque_cenario(p: Vector3, forca: float, raio := 3.0) -> void:
	choque_p = p; choque_w = forca; choque_r = raio; choque_s = 0.0

func _globais() -> void:
	var w := choque_w * clampf(1.0 - choque_s / 1.6, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("choque", Vector4(choque_p.x, choque_p.y, choque_p.z, w))
	RenderingServer.global_shader_parameter_set("choque_b", Vector4(choque_s, choque_r, 0, 0))

# ------------------------------------------------------------------ câmera
func aplicar_camera(cam: Camera3D, base: Transform3D, fov0: float, escala := 1.0) -> void:
	# escala: distância da câmera ao alvo / 5 m (o tremor é medido em tela, não em metros)
	# tremor: trauma² (pequenos impactos quase não tremem, grandes tremem muito), ruído suave de senos com fases
	# primas + componente DIRECIONAL que segue o golpe (o quadro "vai junto" com a pancada) e decai
	var s := trauma * trauma
	var f := float(t_real)
	var ruido := Vector3(sin(f * 2.9) * 0.6 + sin(f * 7.3) * 0.25, sin(f * 3.7 + 1.0) * 0.5 + sin(f * 9.1) * 0.15, cos(f * 2.3) * 0.35)
	var dist := escala
	var off := (base.basis * (ruido * 0.12)) * s + trauma_dir * 0.16 * s * cos(f * 1.7)
	rol = sin(f * 2.1 + 0.5) * 1.6 * s
	# punch: mola amortecida (sobe rápido, volta com um leve repique)
	var nsub := 2 if kf > 1.4 else 1
	for _i in nsub:
		var dt := kf / 60.0 / nsub
		punch_v += (-punch * 260.0 - punch_v * 18.0) * dt
		punch += punch_v * dt
	cam.global_transform = Transform3D(base.basis, base.origin + off * dist)
	cam.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(rol))
	cam.fov = fov0 * (1.0 - clampf(punch, -0.03, 0.08))   # r1: soco de zoom limitado a 8% do FOV
	trauma = maxf(trauma - decai * kf, 0.0)
