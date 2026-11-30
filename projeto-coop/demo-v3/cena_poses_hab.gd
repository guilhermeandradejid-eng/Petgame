extends Node3D
# Folha de poses dos clipes compostos das habilidades (anim_habilidades.gd): uma linha por clipe, 6 instantes.
# godot --path demo -- cena=poses_hab out=folha.png who=cavaleiro
const Boneco3 = preload("res://boneco3.gd")
const AH = preload("res://anim_habilidades.gd")
var M
func montar(main) -> void:
	M = main
	main.ambiente(Color(0.18, 0.19, 0.22))
	main.base_luz(-135.0, 55.0, 1.0)
	var who: String = M.arg("who", "cavaleiro")
	var clipes: Array = String(M.arg("clipes", "")).split(",", false)
	var b0 = Boneco3.new(); add_child(b0); b0.setup(who); AH.aplicar(b0)
	if clipes.is_empty():
		clipes = ["esquiva"] + (AH.FICHAS.get(who, {}) as Dictionary).keys()
	b0.queue_free()
	var cols := 6
	for li in clipes.size():
		for ci in cols:
			var b = Boneco3.new(); add_child(b); b.setup(who); AH.aplicar(b)
			var c: String = clipes[li]
			b.position = Vector3((ci - (cols - 1) * 0.5) * 1.0, -li * 1.35, 0)
			b.rotation.y = deg_to_rad(float(M.arg("yaw", 50.0)))
			b.pose(c, b.dur(c) * ci / float(cols - 1))
			b.passo()
	var cam := Camera3D.new(); add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.45 * clipes.size() + 0.4
	cam.position = Vector3(0, 0.55 - (clipes.size() - 1) * 0.675, 10)
	cam.current = true
	M.cam = cam
func passo(_f: int) -> void:
	pass
