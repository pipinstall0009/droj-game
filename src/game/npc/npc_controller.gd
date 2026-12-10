class_name NpcController
extends Node3D
## Интерактивный NPC (Старейшина деревни S0): составной риг, поворот к игроку и запуск ветвящегося диалога.

const INTERACT_RANGE: float = 3.2
const DEFAULT_DIALOGUE: DialogueDef = preload("res://data/dialogues/elder_dialogue.tres")

@export var dialogue_def: DialogueDef = DEFAULT_DIALOGUE
@export var npc_title_key: StringName = &"NPC_ELDER_NAME"

var _body_pivot: Node3D = null
var _head_pivot: Node3D = null
var _breath_phase: float = 0.0
var _player_ref: Node3D = null


func _ready() -> void:
	add_to_group(&"npcs")
	_build_composite_npc_rig()


func setup(player: Node3D) -> void:
	_player_ref = player


func _process(delta: float) -> void:
	_breath_phase += delta * 2.2
	if _body_pivot != null:
		_body_pivot.position.y = sin(_breath_phase) * 0.025
	if _head_pivot != null and is_instance_valid(_player_ref):
		var dist: float = global_position.distance_to(_player_ref.global_position)
		if dist <= 8.0:
			var to_player: Vector3 = _player_ref.global_position - global_position
			to_player.y = 0.0
			if to_player.length_squared() > 0.01:
				var target_yaw: float = atan2(-to_player.x, -to_player.z)
				rotation.y = lerp_angle(rotation.y, target_yaw, 4.5 * delta)


func interact_from_player(_player: Node3D) -> void:
	if dialogue_def != null:
		EventBus.dialogue_started.emit(dialogue_def)


func get_display_name() -> String:
	return tr(npc_title_key)


func _build_composite_npc_rig() -> void:
	_body_pivot = Node3D.new()
	_body_pivot.name = "ElderBody"
	add_child(_body_pivot)

	var robe_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.90)
	var parts: Array[Dictionary] = []
	var robe_dark := Color(0.18, 0.24, 0.30)
	var fur_col := Color(0.74, 0.78, 0.84)
	var wood_col := Color(0.32, 0.21, 0.14)

	var skirt: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.42, 0.28, 1.05, 8, robe_dark, Color(0.24, 0.32, 0.40))
	parts.append({"mesh": skirt, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.525, 0.0)), "color": Color.WHITE})

	var mantle: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.36, 0.22, 0.32, 8, fur_col, fur_col)
	parts.append({"mesh": mantle, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 1.15, 0.0)), "color": Color.WHITE})

	var staff: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.04, 0.035, 1.65, 6, wood_col, wood_col)
	parts.append({"mesh": staff, "transform": Transform3D(Basis.IDENTITY, Vector3(0.42, 0.825, -0.18)), "color": Color.WHITE})

	var body_mi := MeshInstance3D.new()
	body_mi.mesh = MeshMergerUtils.merge_primitives(parts, robe_mat)
	_body_pivot.add_child(body_mi)

	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 1.42, 0.0)
	_body_pivot.add_child(_head_pivot)

	var head_parts: Array[Dictionary] = []
	var hood: ArrayMesh = MeshMergerUtils.build_spire_segment(0.24, 0.42, 7, Vector3(0.0, 0.0, 0.08), robe_dark, fur_col)
	head_parts.append({"mesh": hood, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, 0.0)), "color": Color.WHITE})

	var beard: ArrayMesh = MeshMergerUtils.build_spire_segment(0.11, 0.28, 5, Vector3.ZERO, Color(0.82, 0.85, 0.90), Color(0.70, 0.74, 0.80))
	head_parts.append({"mesh": beard, "transform": Transform3D(Basis.from_euler(Vector3(PI, 0.0, 0.0)), Vector3(0.0, 0.02, -0.16)), "color": Color.WHITE})

	var head_mi := MeshInstance3D.new()
	head_mi.mesh = MeshMergerUtils.merge_primitives(head_parts, robe_mat)
	_head_pivot.add_child(head_mi)

	var lantern_parts: Array[Dictionary] = []
	var gem_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, Color(1.0, 0.76, 0.32), 2.4)
	var orb: ArrayMesh = MeshMergerUtils.build_spire_segment(0.08, 0.22, 6, Vector3.ZERO, Color(1.0, 0.72, 0.28), Color(1.0, 0.95, 0.65))
	lantern_parts.append({"mesh": orb, "transform": Transform3D(Basis.IDENTITY, Vector3(0.42, 1.66, -0.18)), "color": Color.WHITE})
	var gem_mi := MeshInstance3D.new()
	gem_mi.mesh = MeshMergerUtils.merge_primitives(lantern_parts, gem_mat)
	_body_pivot.add_child(gem_mi)
