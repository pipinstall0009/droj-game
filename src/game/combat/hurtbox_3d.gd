class_name Hurtbox3D
extends Area3D
## Изолированный компонент приёма урона с дедупликацией attack_id и переадресацией владельцу.

signal damage_received(amount: float, attack_id: int, knock_dir: Vector3, apply_frostbite: bool, frost_dur: float, frost_dps: float)

const DEDUP_RING_SIZE: int = 16

var _recent_attack_ids: Array[int] = []


func _ready() -> void:
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)


func reset() -> void:
	_recent_attack_ids.clear()
	set_deferred("monitoring", true)


func _on_area_entered(area: Area3D) -> void:
	if not (area is Hitbox3D):
		return
	var hitbox: Hitbox3D = area as Hitbox3D
	if hitbox.attack_id != 0 and _recent_attack_ids.has(hitbox.attack_id):
		return

	if hitbox.attack_id != 0:
		_recent_attack_ids.append(hitbox.attack_id)
		if _recent_attack_ids.size() > DEDUP_RING_SIZE:
			_recent_attack_ids.pop_front()

	var origin_pos: Vector3 = hitbox.source_node.global_position if is_instance_valid(hitbox.source_node) else hitbox.global_position
	var knock_dir: Vector3 = HitboxMath.compute_knockback_dir(origin_pos, global_position)
	damage_received.emit(
		hitbox.base_damage,
		hitbox.attack_id,
		knock_dir,
		hitbox.apply_frostbite,
		hitbox.frostbite_duration,
		hitbox.frostbite_dps
	)
	hitbox.hit_delivered.emit(self)
