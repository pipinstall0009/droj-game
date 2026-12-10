class_name DashTrailVfx
extends Node3D
## Пулируемый составной ледяной след рывка героя (кристаллические отблески из MeshMergerUtils).

signal expired(node: Node3D)

const LIFETIME_SEC: float = 0.36

var _mesh_inst: MeshInstance3D = null
var _mat: StandardMaterial3D = null
var _elapsed: float = 0.0
var _active: bool = false


func _ready() -> void:
	_build_crystal_silhouette()


func reset() -> void:
	_elapsed = 0.0
	_active = false
	scale = Vector3.ONE
	if _mat != null:
		_mat.albedo_color.a = 0.65


func deactivate() -> void:
	_active = false


func spawn_at(world_pos: Vector3, yaw_rad: float) -> void:
	global_position = world_pos + Vector3(0.0, 0.15, 0.0)
	rotation = Vector3(0.0, yaw_rad, 0.0)
	_elapsed = 0.0
	_active = true
	if _mat != null:
		_mat.albedo_color.a = 0.65


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _elapsed >= LIFETIME_SEC:
		_active = false
		expired.emit(self)
		return
	var ratio: float = 1.0 - (_elapsed / LIFETIME_SEC)
	scale = Vector3(ratio, 0.8 + ratio * 0.4, ratio)
	if _mat != null:
		_mat.albedo_color.a = 0.65 * ratio


func _build_crystal_silhouette() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.45, 0.86, 1.0, 0.65)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.emission_enabled = true
	_mat.emission = Color(0.35, 0.82, 1.0)
	_mat.emission_energy_multiplier = 2.0
	_mat.vertex_color_use_as_albedo = true

	var parts: Array[Dictionary] = []
	for i: int in range(3):
		var offset_x: float = (float(i) - 1.0) * 0.24
		var spire: ArrayMesh = MeshMergerUtils.build_spire_segment(0.11, 1.25 - absf(offset_x) * 0.8, 5, Vector3.ZERO, Color(0.4, 0.85, 1.0), Color(0.9, 0.98, 1.0))
		parts.append({"mesh": spire, "transform": Transform3D(Basis.IDENTITY, Vector3(offset_x, 0.0, 0.0)), "color": Color.WHITE})

	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.mesh = MeshMergerUtils.merge_primitives(parts, _mat)
	add_child(_mesh_inst)
