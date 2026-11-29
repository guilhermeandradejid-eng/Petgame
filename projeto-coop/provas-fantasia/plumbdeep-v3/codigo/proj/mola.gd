extends SkeletonModifier3D
# Molas de continuidade (follow-through) sobre a pose animada: chama, geodo, véu, capuz, corda, turíbulo, orelhas.
# Cada osso vira um ponto com massa na ponta, preso por mola amortecida à ponta animada. Roda a 60 Hz fixo,
# depois da AnimationPlayer; time_scale vai a 0 no congelamento de impacto (hit-stop) e a mola congela junto.
# v3: ossos achatados (squash) continuam com mola (a escala é preservada, só a direção balança); 'empurrao'
# dá um tranco nas molas no quadro de contato (o adereço sente o golpe).

static var vento := Vector3.ZERO   # rajada global (m/s²), escrita pela cena
var cfg: Array = []
var st: Dictionary = {}
var time_scale := 1.0
var dt_fixo := 1.0 / 60.0
var tranco := Vector3.ZERO          # impulso (m/s) aplicado uma vez em todas as molas

func add_spring(skel: Skeleton3D, name: String, freq: float, zeta: float, grav := 0.0, w := 0.6) -> void:
	var b := skel.find_bone(name)
	if b < 0:
		return
	var L := 0.15
	var kids := skel.get_bone_children(b)
	if kids.size() > 0:
		L = skel.get_bone_rest(kids[0]).origin.length()
	var om := TAU * freq
	cfg.append({"bone": b, "len": max(L, 0.08), "k": om * om, "c": 2.0 * zeta * om, "g": grav, "w": w})

func reset() -> void:
	st.clear()

func empurrao(v: Vector3) -> void:
	tranco += v

func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	var W := skel.global_transform
	var dt := dt_fixo * time_scale
	for c in cfg:
		var b: int = c["bone"]
		var G := W * skel.get_bone_global_pose(b)
		var head := G.origin
		var ob := G.basis.orthonormalized()
		var sc := G.basis.get_scale()
		var tgt: Vector3 = head + ob.y * c["len"] * sc.y
		if not st.has(b):
			st[b] = [tgt, Vector3.ZERO]
		var p: Vector3 = st[b][0]
		var v: Vector3 = st[b][1]
		if dt > 0.0:
			v += tranco * c["w"]
			var sub := 4
			var h := dt / sub
			for i in sub:
				var a: Vector3 = (tgt - p) * c["k"] - v * c["c"] + Vector3(0, -c["g"], 0) + vento * c["w"]
				v += a * h
				p += v * h
			p = head + (p - head).normalized() * (tgt - head).length()
		st[b] = [p, v]
		var d0 := (tgt - head).normalized()
		var d1 := (p - head).normalized()
		if d0.dot(d1) > 0.99999:
			continue
		var q := Quaternion(d0, d1)
		var nb := Basis(q) * G.basis
		var NG := W.affine_inverse() * Transform3D(nb, head)
		skel.set_bone_global_pose(b, NG)
	if dt > 0.0:
		tranco = Vector3.ZERO
