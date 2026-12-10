class_name ProjectileDeflectController
extends Node

## Контроллер снарядов (стрелы/болты/осколки пепла) с RK4-баллистикой,
## пулом переиспользования и отражением клинком в направлении камеры.

signal projectile_deflected(proj_id: int, hit_pos: Vector3, new_dir: Vector3)
signal projectile_impacted(proj_id: int, target: Object, hit_pos: Vector3, damage: float, poise_damage: float)

@export var gravity_mps2: float = 9.81
@export var wind_velocity: Vector3 = Vector3.ZERO
@export var collision_mask: int = 0xFFFF
@export var max_active: int = 96

var _active: Array[Dictionary] = []
var _next_id: int = 1


func _physics_process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0005, 0.05)
	var world3d: World3D = get_viewport().world_3d if get_viewport() != null else null
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state if world3d != null else null

	for i: int in range(_active.size() - 1, -1, -1):
		var p: Dictionary = _active[i]
		if not bool(p["active"]):
			_active.remove_at(i)
			continue

		_step_rk4(p, dt)
		if not bool(p["active"]):
			_active.remove_at(i)
			continue

		if space != null:
			var done: bool = _swept_ray_step(space, p)
			if done:
				_active.remove_at(i)
				continue

		var vis := p.get("visual") as Node3D
		if vis != null and is_instance_valid(vis):
			var pos: Vector3 = p["pos"]
			var vel: Vector3 = p["vel"]
			vis.global_position = pos
			if vel.length_squared() > 0.001:
				vis.look_at(pos + vel.normalized(), Vector3.UP)


func spawn_projectile(
	owner_id: int,
	origin: Vector3,
	velocity: Vector3,
	base_damage: float = 28.0,
	poise_damage: float = 18.0,
	drag_k: float = 0.0018,
	visual: Node3D = null
) -> int:
	if _active.size() >= max_active:
		_active.remove_at(0)
	var id: int = _next_id
	_next_id += 1
	_active.append({
		"id": id,
		"owner_id": owner_id,
		"pos": origin,
		"prev_pos": origin,
		"vel": velocity,
		"damage": base_damage,
		"poise_damage": poise_damage,
		"drag_k": drag_k,
		"elapsed": 0.0,
		"bounces": 0,
		"active": true,
		"visual": visual,
	})
	return id


func _compute_accel(vel: Vector3, drag_k: float) -> Vector3:
	var rel: Vector3 = vel - wind_velocity
	var spd: float = rel.length()
	var acc := Vector3(0.0, -gravity_mps2, 0.0)
	if spd > 0.0001:
		acc -= rel * (drag_k * spd)
	return acc


func _step_rk4(p: Dictionary, dt: float) -> void:
	var x1: Vector3 = p["pos"]
	var v1: Vector3 = p["vel"]
	var drag_k: float = float(p["drag_k"])
	p["prev_pos"] = x1

	var a1: Vector3 = _compute_accel(v1, drag_k)
	var v2: Vector3 = v1 + a1 * (0.5 * dt)
	var a2: Vector3 = _compute_accel(v2, drag_k)
	var v3: Vector3 = v1 + a2 * (0.5 * dt)
	var a3: Vector3 = _compute_accel(v3, drag_k)
	var v4: Vector3 = v1 + a3 * dt
	var a4: Vector3 = _compute_accel(v4, drag_k)

	p["pos"] = x1 + (v1 + v2 * 2.0 + v3 * 2.0 + v4) * (dt / 6.0)
	p["vel"] = v1 + (a1 + a2 * 2.0 + a3 * 2.0 + a4) * (dt / 6.0)
	p["elapsed"] = float(p["elapsed"]) + dt
	if float(p["elapsed"]) >= 6.5:
		p["active"] = false


func _swept_ray_step(space: PhysicsDirectSpaceState3D, p: Dictionary) -> bool:
	var query := PhysicsRayQueryParameters3D.create(p["prev_pos"] as Vector3, p["pos"] as Vector3, collision_mask)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false

	var collider: Object = hit["collider"]
	if collider != null and collider.get_instance_id() == int(p["owner_id"]):
		return false

	var hit_pos: Vector3 = hit["position"]
	var hit_normal: Vector3 = (hit["normal"] as Vector3).normalized()
	var vel: Vector3 = p["vel"]

	if collider != null and collider.has_meta(&"is_deflect_window_active") and bool(collider.get_meta(&"is_deflect_window_active")):
		var aim_dir: Vector3 = -vel.normalized()
		if collider.has_meta(&"deflect_aim_dir"):
			aim_dir = (collider.get_meta(&"deflect_aim_dir") as Vector3).normalized()
		var new_speed: float = maxf(vel.length() * 1.15, 24.0)
		p["pos"] = hit_pos + aim_dir * 0.14
		p["prev_pos"] = hit_pos
		p["vel"] = aim_dir * new_speed
		p["owner_id"] = collider.get_instance_id()
		p["elapsed"] = 0.0
		p["bounces"] = int(p["bounces"]) + 1
		projectile_deflected.emit(int(p["id"]), hit_pos, aim_dir)
		return false

	var dmg: float = float(p["damage"])
	var poise: float = float(p["poise_damage"])
	if collider != null and collider.has_meta(&"hit_zone_mult"):
		dmg *= float(collider.get_meta(&"hit_zone_mult"))

	p["pos"] = hit_pos
	p["active"] = false
	projectile_impacted.emit(int(p["id"]), collider, hit_pos, dmg, poise)
	return true
