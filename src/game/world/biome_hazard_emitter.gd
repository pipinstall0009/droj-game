class_name BiomeHazardEmitter
extends Node3D
## 3D-излучатель природных опасностей биома (ледяной гейзер/трещина) с телеграфом, отсечением вне экрана и уроном.

@export var hazard_kind: BiomeHazardModel.HazardKind = BiomeHazardModel.HazardKind.FROST_GEYSER
@export var initial_offset_sec: float = 0.0
@export var hazard_radius: float = 3.2

var model: BiomeHazardModel = null

var _vent_mesh: MeshInstance3D = null
var _telegraph_ring: MeshInstance3D = null
var _plume_mesh: MeshInstance3D = null
var _visibility_notifier: VisibleOnScreenNotifier3D = null
var _is_on_screen: bool = true
var _players_inside: Array[PlayerController] = []


func _ready() -> void:
	model = BiomeHazardModel.new(hazard_kind, initial_offset_sec, hazard_radius)
	_build_visuals()
	_setup_sensor_and_culling()


func _physics_process(delta: float) -> void:
	if model == null:
		return
	var phase: BiomeHazardModel.HazardPhase = model.tick(delta)
	if _is_on_screen:
		_update_visual_phase(phase, model.get_phase_progress())

	if phase == BiomeHazardModel.HazardPhase.ACTIVE and not _players_inside.is_empty():
		for pc: PlayerController in _players_inside:
			if not is_instance_valid(pc) or pc.domain_state == null or not pc.domain_state.alive:
				continue
			var dist: float = global_position.distance_to(pc.global_position)
			var exp_data: Dictionary[String, Variant] = model.compute_exposure(dist, delta)
			if bool(exp_data.get("hit", false)):
				pc.take_damage(float(exp_data["damage"]))
				pc.domain_state.temperature.add_warmth(-float(exp_data["chill"]))


func _update_visual_phase(phase: BiomeHazardModel.HazardPhase, progress: float) -> void:
	if _telegraph_ring != null:
		_telegraph_ring.visible = phase == BiomeHazardModel.HazardPhase.WARNING or phase == BiomeHazardModel.HazardPhase.ACTIVE
		if phase == BiomeHazardModel.HazardPhase.WARNING:
			var s: float = lerpf(0.55, 1.05, progress)
			_telegraph_ring.scale = Vector3(s, 1.0, s)
		else:
			_telegraph_ring.scale = Vector3.ONE
	if _plume_mesh != null:
		_plume_mesh.visible = phase == BiomeHazardModel.HazardPhase.ACTIVE
		if _plume_mesh.visible:
			var h: float = sin(progress * PI) * 1.4 + 0.3
			_plume_mesh.scale = Vector3(1.0, h, 1.0)


func _setup_sensor_and_culling() -> void:
	_visibility_notifier = VisibleOnScreenNotifier3D.new()
	_visibility_notifier.aabb = AABB(Vector3(-hazard_radius, -0.5, -hazard_radius), Vector3(hazard_radius * 2.0, 5.0, hazard_radius * 2.0))
	_visibility_notifier.screen_entered.connect(func() -> void: _is_on_screen = true)
	_visibility_notifier.screen_exited.connect(func() -> void: _is_on_screen = false)
	add_child(_visibility_notifier)

	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 1
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = hazard_radius
	cyl.height = 3.2
	col.shape = cyl
	col.position = Vector3(0.0, 1.2, 0.0)
	area.add_child(col)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		var pc := body as PlayerController
		if not _players_inside.has(pc):
			_players_inside.append(pc)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		_players_inside.erase(body as PlayerController)


func _build_visuals() -> void:
	var rock_dark := Color(0.24, 0.28, 0.34)
	var ice_blue := Color(0.45, 0.85, 1.0)

	# Кратер ледяного гейзера из кольцевых кристаллов
	var vent_parts: Array[Dictionary] = []
	for i: int in range(6):
		var a: float = (float(i) / 6.0) * TAU
		var shard: ArrayMesh = MeshMergerUtils.build_crystal_prism(0.24, 0.58, 5, rock_dark, ice_blue)
		var xf := Transform3D(Basis.from_euler(Vector3(0.25, a, 0.0)), Vector3(cos(a) * 0.55, 0.24, sin(a) * 0.55))
		vent_parts.append({"mesh": shard, "transform": xf, "color": Color.WHITE})

	var vent_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.45, 0.1)
	_vent_mesh = MeshInstance3D.new()
	_vent_mesh.mesh = MeshMergerUtils.merge_primitives(vent_parts, vent_mat)
	add_child(_vent_mesh)

	# Предупреждающее кольцо телеграфа
	var ring_parts: Array[Dictionary] = []
	for j: int in range(12):
		var ang: float = (float(j) / 12.0) * TAU
		var seg: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.14, 0.14, 0.55, 4, Color(0.35, 0.85, 1.0), Color(0.75, 0.96, 1.0))
		var seg_basis := Basis.from_euler(Vector3(PI * 0.5, ang + PI * 0.5, 0.0))
		var seg_pos := Vector3(cos(ang) * hazard_radius * 0.9, 0.06, sin(ang) * hazard_radius * 0.9)
		ring_parts.append({"mesh": seg, "transform": Transform3D(seg_basis, seg_pos), "color": Color.WHITE})

	var ring_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.2, 0.0, Color(0.35, 0.85, 1.0), 2.2)
	_telegraph_ring = MeshInstance3D.new()
	_telegraph_ring.mesh = MeshMergerUtils.merge_primitives(ring_parts, ring_mat)
	_telegraph_ring.visible = false
	add_child(_telegraph_ring)

	# Столб морозного пара при активной фазе
	var plume_parts: Array[Dictionary] = []
	for k: int in range(4):
		var pa: float = float(k) * (TAU * 0.25)
		var spire: ArrayMesh = MeshMergerUtils.build_spire_segment(0.45, 2.8, 6, Vector3(cos(pa) * 0.18, 0.0, sin(pa) * 0.18), ice_blue, Color.WHITE)
		plume_parts.append({"mesh": spire, "transform": Transform3D(Basis.IDENTITY, Vector3(cos(pa) * 0.2, 0.0, sin(pa) * 0.2)), "color": Color.WHITE})

	var plume_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, Color(0.5, 0.9, 1.0), 2.5)
	_plume_mesh = MeshInstance3D.new()
	_plume_mesh.mesh = MeshMergerUtils.merge_primitives(plume_parts, plume_mat)
	_plume_mesh.visible = false
	add_child(_plume_mesh)
