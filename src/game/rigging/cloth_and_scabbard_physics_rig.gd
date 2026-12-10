class_name ClothAndScabbardPhysicsRig
extends SkeletonModifier3D

## Процедурный Verlet-симулятор ткани (плащ, наплечная лента, ножны)
## с турбулентностью ветра, инерцией бега и капсульными коллайдерами тела.

@export var gravity_mps2: float = 9.81
@export var base_wind_dir: Vector3 = Vector3(0.8, 0.0, 0.35)
@export var wind_strength: float = 1.6
@export var solver_iterations: int = 3

var _chains: Array[Array] = []
var _colliders: Array[Dictionary] = []
var _wind_time: float = 0.0


func register_bone_chain(bone_names: Array[StringName], stiffness: float = 0.82, damping: float = 0.91) -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null or bone_names.size() < 2:
		return
	var skel_xform: Transform3D = skel.global_transform
	var chain: Array[Dictionary] = []
	var prev_pos: Vector3 = Vector3.ZERO

	for i: int in range(bone_names.size()):
		var idx: int = skel.find_bone(bone_names[i])
		if idx < 0:
			return
		var wpos: Vector3 = (skel_xform * skel.get_bone_global_pose(idx)).origin
		var rest_len: float = 0.0 if i == 0 else maxf(0.04, wpos.distance_to(prev_pos))
		chain.append({
			"idx": idx,
			"pos": wpos,
			"prev": wpos,
			"rest": rest_len,
			"stiff": stiffness,
			"damp": damping,
			"pinned": i == 0,
		})
		prev_pos = wpos
	_chains.append(chain)


func add_capsule_collider(bone_a: StringName, bone_b: StringName, radius: float) -> void:
	_colliders.append({"a": bone_a, "b": bone_b, "r": radius})


func _process_modification_with_delta(delta: float) -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null or _chains.is_empty():
		return
	var dt: float = clampf(delta, 0.0005, 0.0333)
	var dt_sq: float = dt * dt
	_wind_time += dt

	var skel_xform: Transform3D = skel.global_transform
	var gust: float = 0.6 + 0.4 * sin(_wind_time * 2.7) + 0.25 * cos(_wind_time * 5.1)
	var wind_acc: Vector3 = base_wind_dir.normalized() * (wind_strength * gust)

	var resolved_cols: Array[Dictionary] = []
	for c: Dictionary in _colliders:
		var ia: int = skel.find_bone(c["a"] as StringName)
		var ib: int = skel.find_bone(c["b"] as StringName)
		if ia >= 0 and ib >= 0:
			resolved_cols.append({
				"a": (skel_xform * skel.get_bone_global_pose(ia)).origin,
				"b": (skel_xform * skel.get_bone_global_pose(ib)).origin,
				"r": float(c["r"]),
			})

	for chain: Array in _chains:
		var root: Dictionary = chain[0]
		var root_pos: Vector3 = (skel_xform * skel.get_bone_global_pose(int(root["idx"]))).origin
		root["pos"] = root_pos
		root["prev"] = root_pos

		for i: int in range(1, chain.size()):
			var n: Dictionary = chain[i]
			var pos: Vector3 = n["pos"]
			var prev: Vector3 = n["prev"]
			var vel: Vector3 = (pos - prev) * float(n["damp"])
			n["prev"] = pos
			var accel: Vector3 = wind_acc + Vector3(0.0, -gravity_mps2, 0.0)
			n["pos"] = pos + vel + accel * dt_sq

		for _iter: int in range(solver_iterations):
			for i: int in range(1, chain.size()):
				var parent: Dictionary = chain[i - 1]
				var child: Dictionary = chain[i]
				var p_pos: Vector3 = parent["pos"]
				var c_pos: Vector3 = child["pos"]
				var d: Vector3 = c_pos - p_pos
				var dist: float = d.length()
				if dist > 1e-5:
					var diff: float = (dist - float(child["rest"])) / dist
					var corr: Vector3 = d * (diff * float(child["stiff"]))
					if bool(parent["pinned"]):
						c_pos -= corr
					else:
						p_pos += corr * 0.25
						c_pos -= corr * 0.75
						parent["pos"] = p_pos

				for col: Dictionary in resolved_cols:
					var ca: Vector3 = col["a"]
					var cb: Vector3 = col["b"]
					var ab: Vector3 = cb - ca
					var ab_sq: float = ab.length_squared()
					var t: float = clampf((c_pos - ca).dot(ab) / ab_sq, 0.0, 1.0) if ab_sq > 1e-6 else 0.0
					var closest: Vector3 = ca + ab * t
					var push: Vector3 = c_pos - closest
					var pd: float = push.length()
					var rad: float = float(col["r"])
					if pd < rad:
						var dir: Vector3 = push / pd if pd > 1e-5 else Vector3.UP
						c_pos = closest + dir * rad
				child["pos"] = c_pos

		_write_chain_to_skeleton(skel, skel_xform, chain)


func _write_chain_to_skeleton(skel: Skeleton3D, skel_xform: Transform3D, chain: Array) -> void:
	var inv_xform: Transform3D = skel_xform.affine_inverse()
	for i: int in range(chain.size() - 1):
		var curr: Dictionary = chain[i]
		var next: Dictionary = chain[i + 1]
		var p0: Vector3 = inv_xform * (curr["pos"] as Vector3)
		var p1: Vector3 = inv_xform * (next["pos"] as Vector3)
		var dir: Vector3 = (p1 - p0).normalized()
		if dir.length_squared() < 1e-5:
			continue
		var idx: int = int(curr["idx"])
		var pose: Transform3D = skel.get_bone_global_pose(idx)
		var target_basis: Basis = Basis.looking_at(dir, Vector3.UP)
		pose.basis = pose.basis.slerp(target_basis, influence)
		skel.set_bone_global_pose(idx, pose)
