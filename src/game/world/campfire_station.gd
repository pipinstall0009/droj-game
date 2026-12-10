class_name CampfireStation
extends Node3D
## Интерактивный костёр: каменное кольцо, скрещённые поленья, динамическое топливо (CampfireFuelModel) и точка крафта.

const WARMTH_RADIUS: float = 5.5
const INTERACT_RADIUS: float = 3.2

var fuel_model: CampfireFuelModel = CampfireFuelModel.new(200.0, 240.0)

var _light: OmniLight3D = null
var _flame_mesh: MeshInstance3D = null
var _ember_particles: GPUParticles3D = null
var _flicker_phase: float = 0.0
var _base_energy: float = 2.6


func _ready() -> void:
	add_to_group(&"campfires")
	add_to_group(&"crafting_stations")
	_build_visuals()


func _process(delta: float) -> void:
	fuel_model.tick(delta, 0.15)
	_flicker_phase += delta * 9.5
	var flicker: float = sin(_flicker_phase) * 0.22 + cos(_flicker_phase * 2.3) * 0.14
	var energy_mult: float = fuel_model.get_light_energy_factor()
	var flame_mult: float = fuel_model.get_flame_scale_factor()

	if _light != null:
		_light.light_energy = maxf((_base_energy + flicker) * energy_mult, 0.0)
		_light.omni_range = maxf(fuel_model.get_warmth_radius() * 1.9, 1.5)
	if _flame_mesh != null:
		_flame_mesh.visible = fuel_model.is_lit
		var scale_y: float = (1.0 + flicker * 0.18) * flame_mult
		var scale_xz: float = (1.0 - flicker * 0.06) * flame_mult
		_flame_mesh.scale = Vector3(scale_xz, scale_y, scale_xz)
	if _ember_particles != null:
		_ember_particles.emitting = fuel_model.is_lit


func interact_from_player(_player: Node3D) -> void:
	fuel_model.stoke(55.0)
	EventBus.crafting_panel_requested.emit(true)


func get_current_warmth_radius() -> float:
	return fuel_model.get_warmth_radius()


func _build_visuals() -> void:
	var stone_parts: Array[Dictionary] = []
	var stone_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.94)
	var stone_dark := Color(0.28, 0.30, 0.34)
	var stone_ash := Color(0.45, 0.46, 0.50)
	var wood_charred := Color(0.20, 0.13, 0.09)
	var wood_bark := Color(0.32, 0.20, 0.12)

	for i: int in range(8):
		var angle: float = (float(i) / 8.0) * TAU
		var rock: ArrayMesh = MeshMergerUtils.build_faceted_rock(
			Vector3(0.20, 0.14, 0.18), 700 + i * 19, stone_dark, stone_ash
		)
		var r_pos := Vector3(cos(angle) * 0.68, 0.10, sin(angle) * 0.68)
		var r_xf := Transform3D(Basis.from_euler(Vector3(0.0, angle, 0.0)), r_pos)
		stone_parts.append({"mesh": rock, "transform": r_xf, "color": Color.WHITE})

	for j: int in range(4):
		var log_angle: float = float(j) * (TAU * 0.25) + 0.35
		var log_mesh: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.09, 0.07, 0.95, 6, wood_charred, wood_bark)
		var log_basis := Basis.from_euler(Vector3(1.18, log_angle, 0.0))
		var log_pos := Vector3(cos(log_angle) * 0.18, 0.18, sin(log_angle) * 0.18)
		stone_parts.append({"mesh": log_mesh, "transform": Transform3D(log_basis, log_pos), "color": Color.WHITE})

	var ash_bed: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.56, 0.42, 0.08, 8, Color(0.14, 0.12, 0.12), Color(0.85, 0.32, 0.08))
	stone_parts.append({"mesh": ash_bed, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.0)), "color": Color.WHITE})

	var base_mi := MeshInstance3D.new()
	base_mi.mesh = MeshMergerUtils.merge_primitives(stone_parts, stone_mat)
	add_child(base_mi)

	var flame_parts: Array[Dictionary] = []
	var flame_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, Color(1.0, 0.52, 0.14), 3.2)
	var outer_tongue: ArrayMesh = MeshMergerUtils.build_spire_segment(0.28, 0.72, 6, Vector3(0.03, 0.0, -0.02), Color(0.95, 0.38, 0.08), Color(1.0, 0.84, 0.32))
	flame_parts.append({"mesh": outer_tongue, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), "color": Color.WHITE})

	var inner_tongue_a: ArrayMesh = MeshMergerUtils.build_spire_segment(0.18, 0.52, 5, Vector3(-0.04, 0.0, 0.04), Color(1.0, 0.55, 0.12), Color(1.0, 0.95, 0.65))
	flame_parts.append({"mesh": inner_tongue_a, "transform": Transform3D(Basis.from_euler(Vector3(0.1, 0.9, 0.0)), Vector3(0.08, 0.12, 0.04)), "color": Color.WHITE})

	var inner_tongue_b: ArrayMesh = MeshMergerUtils.build_spire_segment(0.16, 0.48, 5, Vector3(0.04, 0.0, 0.03), Color(1.0, 0.50, 0.10), Color(1.0, 0.90, 0.55))
	flame_parts.append({"mesh": inner_tongue_b, "transform": Transform3D(Basis.from_euler(Vector3(-0.1, 2.4, 0.0)), Vector3(-0.07, 0.12, -0.05)), "color": Color.WHITE})

	_flame_mesh = MeshInstance3D.new()
	_flame_mesh.mesh = MeshMergerUtils.merge_primitives(flame_parts, flame_mat)
	add_child(_flame_mesh)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.15, 0.0)
	_light.light_color = Color(1.0, 0.64, 0.30)
	_light.light_energy = _base_energy
	_light.omni_range = 11.5
	add_child(_light)

	_ember_particles = GPUParticles3D.new()
	_ember_particles.position = Vector3(0.0, 0.45, 0.0)
	_ember_particles.amount = 18
	_ember_particles.lifetime = 1.6
	var p_mat := ParticleProcessMaterial.new()
	p_mat.direction = Vector3(0.0, 1.0, 0.0)
	p_mat.spread = 22.0
	p_mat.initial_velocity_min = 0.8
	p_mat.initial_velocity_max = 1.8
	p_mat.gravity = Vector3(0.0, 0.4, 0.0)
	_ember_particles.process_material = p_mat
	var spark_mesh: ArrayMesh = MeshMergerUtils.build_spire_segment(0.025, 0.06, 4, Vector3.ZERO, Color(1.0, 0.72, 0.25), Color(1.0, 0.95, 0.6))
	var spark_mat: StandardMaterial3D = MaterialKit.flat(Color(1.0, 0.75, 0.30), 0.1, 0.0, Color(1.0, 0.65, 0.20), 3.0)
	spark_mat.vertex_color_use_as_albedo = true
	spark_mesh.surface_set_material(0, spark_mat)
	_ember_particles.draw_pass_1 = spark_mesh
	add_child(_ember_particles)
