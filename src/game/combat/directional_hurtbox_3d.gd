class_name DirectionalHurtbox3D
extends Area3D
## Направленный хёртбокс с зонами (HEAD/TORSO/LIMB/SHIELD) и проверкой угла атаки
## (удар в спину против фронтального блока).

signal damage_received(final_hp_damage: float, posture_damage: float, hit_zone: int, is_backstab: bool)

enum HitZone {
	TORSO = 0,
	HEAD = 1,
	LIMB = 2,
	SHIELD = 3,
}

@export var hit_zone: int = HitZone.TORSO
@export var owner_body_path: NodePath = NodePath()

var _owner_body: Node3D = null

func _ready() -> void:
	_owner_body = get_node_or_null(owner_body_path) as Node3D

func apply_incoming_hit(
	base_damage: float,
	posture_damage: float,
	attack_direction: Vector3
) -> Dictionary:
	var zone_mult: float = get_zone_multiplier(hit_zone)
	var fwd: Vector3 = -_owner_body.global_transform.basis.z if _owner_body != null else -global_transform.basis.z
	var atk_n: Vector3 = attack_direction.normalized() if attack_direction.length_squared() > 0.001 else Vector3.FORWARD
	var dot_f: float = fwd.dot(atk_n)

	var is_backstab: bool = dot_f > 0.45
	var is_frontal_shield: bool = (hit_zone == HitZone.SHIELD) and (dot_f < -0.25)

	var final_dmg: float = base_damage * zone_mult * (1.5 if is_backstab else 1.0)
	var final_posture: float = posture_damage * (0.65 if is_frontal_shield else 1.0)

	damage_received.emit(final_dmg, final_posture, hit_zone, is_backstab)
	return {
		"final_damage": final_dmg,
		"posture_damage": final_posture,
		"is_backstab": is_backstab,
		"frontal_shield": is_frontal_shield,
	}

static func get_zone_multiplier(zone: int) -> float:
	match zone:
		HitZone.HEAD:
			return 1.65
		HitZone.TORSO:
			return 1.0
		HitZone.LIMB:
			return 0.78
		HitZone.SHIELD:
			return 0.35
		_:
			return 1.0
