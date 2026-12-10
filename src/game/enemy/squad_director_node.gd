class_name SquadDirectorNode
extends Node
## Сценовый координатор тактического ИИ отряда: распределяет токены атаки и углы окружения игрока.

@export var max_concurrent_attackers: int = 2
@export var token_ttl_sec: float = 2.8

var coordinator: SquadCoordinatorModel = null


func _ready() -> void:
	add_to_group(&"squad_director")
	coordinator = SquadCoordinatorModel.new(max_concurrent_attackers, token_ttl_sec)


func _physics_process(delta: float) -> void:
	if coordinator != null:
		coordinator.tick(delta)


func request_attack_slot(enemy: Node) -> bool:
	if coordinator == null or enemy == null:
		return true
	return coordinator.request_attack_token(enemy.get_instance_id())


func release_attack_slot(enemy: Node) -> void:
	if coordinator == null or enemy == null:
		return
	coordinator.release_attack_token(enemy.get_instance_id())


func unregister_enemy(enemy: Node) -> void:
	if coordinator == null or enemy == null:
		return
	coordinator.unregister_actor(enemy.get_instance_id())


func get_flank_target_offset(enemy: Node, ring_radius: float = 3.6) -> Vector3:
	if coordinator == null or enemy == null:
		return Vector3.ZERO
	var off: Vector2 = coordinator.get_flank_offset_xz(enemy.get_instance_id(), ring_radius)
	return Vector3(off.x, 0.0, off.y)
