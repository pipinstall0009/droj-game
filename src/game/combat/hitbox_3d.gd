class_name Hitbox3D
extends Area3D
## Изолированный компонент хитбокса атаки: хранит параметры урона, статус-эффекта и attack_id.

signal hit_delivered(hurtbox: Hurtbox3D)

@export var base_damage: float = 20.0
@export var knockback_strength: float = 5.0
@export var apply_frostbite: bool = false
@export var frostbite_duration: float = 3.0
@export var frostbite_dps: float = 3.5

var attack_id: int = 0
var source_node: Node3D = null


func _ready() -> void:
	monitorable = true
	monitoring = false


func activate_swing(new_attack_id: int, dmg: float, origin_node: Node3D) -> void:
	attack_id = new_attack_id
	base_damage = dmg
	source_node = origin_node
	monitoring = true


func deactivate_swing() -> void:
	monitoring = false
