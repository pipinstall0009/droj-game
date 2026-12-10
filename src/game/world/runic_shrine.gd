class_name RunicShrine
extends Node3D
## Интерактивное руническое святилище: композитный парящий обелиск, кольцо рун, отсечение вне экрана и благословение.

signal shrine_activated(shrine: RunicShrine, blessing: ShrineBlessingModel.BlessingType)

@export var blessing_type: ShrineBlessingModel.BlessingType = ShrineBlessingModel.BlessingType.FROST_WARD

var model: ShrineBlessingModel = ShrineBlessingModel.new()
var _obelisk: MeshInstance3D = null
var _rune_ring: MeshInstance3D = null
var _light: OmniLight3D = null
var _visibility_notifier: VisibleOnScreenNotifier3D = null
var _is_on_screen: bool = true
var _anim_phase: float = 0.0


func _ready() -> void:
	add_to_group(&"runic_shrines")
	_build_composite_shrine()
	_setup_culling_and_sensor()


func _process(delta: float) -> void:
	model.tick(delta)
	if not _is_on_screen:
		return
	_anim_phase += delta
	var ready_state: bool = model.shrine_cooldown_sec <= 0.0
	if _obelisk != null:
		_obelisk.position.y = 1.35 + sin(_anim_phase * 2.1) * 0.14
		_obelisk.rotation.y += delta * (0.65 if ready_state else 0.15)
	if _rune_ring != null:
		_rune_ring.rotation.y -= delta * (1.4 if ready_state else 0.3)
		_rune_ring.visible = ready_state
	if _light != null:
		_light.light_energy = 1.8 if ready_state else 0.35


func interact_from_player(player: Node3D) -> void:
	var err: Error = model.try_activate(blessing_type)
	if err != OK:
		return
	AudioService.play_synth(&"frost", global_position, true)
	if player is PlayerController:
		var pc := player as PlayerController
		if pc.domain_state != null:
			pc.domain_state.heal(25.0)
			pc.domain_state.temperature.add_warmth(18.0)
			EventBus.player_hp_changed.emit(pc.domain_state.hp, pc.stats.max_hp)
			EventBus.player_warmth_changed.emit(pc.domain_state.temperature.body_temp, pc.domain_state.temperature.get_frost_ratio())
	shrine_activated.emit(self, blessing_type)


func _setup_culling_and_sensor() -> void:
	_visibility_notifier = VisibleOnScreenNotifier3D.new()
	_visibility_notifier.aabb = AABB(Vector3(-2.0, 0.0, -2.0), Vector3(4.0, 4.5, 4.0))
	_visibility_notifier.screen_entered.connect(func() -> void: _is_on_screen = true)
	_visibility_notifier.screen_exited.connect(func() -> void: _is_on_screen = false)
	add_child(_visibility_notifier)

	var area := Area3D.new()
	area.name = &"ShrineSensor"
	area.collision_layer = 0
	area.collision_mask = 1
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.8
	col.shape = sphere
	area.add_child(col)
	add_child(area)


func _build_composite_shrine() -> void:
	var stone_dark := Color(0.22, 0.25, 0.31)
	var stone_light := Color(0.42, 0.48, 0.56)
	var rune_color := _resolve_blessing_color()

	var base_parts: Array[Dictionary] = []
	var plinth: ArrayMesh = MeshMergerUtils.build_tapered_prism(1.15, 0.85, 0.45, 6, stone_dark, stone_light)
	base_parts.append({"mesh": plinth, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.0)), "color": Color.WHITE})
	for i: int in range(6):
		var a: float = (float(i) / 6.0) * TAU
		var rock: ArrayMesh = MeshMergerUtils.build_faceted_rock(Vector3(0.28, 0.20, 0.24), 900 + i * 17, stone_dark, stone_light)
		base_parts.append({"mesh": rock, "transform": Transform3D(Basis.from_euler(Vector3(0.0, a, 0.0)), Vector3(cos(a) * 1.1, 0.12, sin(a) * 1.1)), "color": Color.WHITE})

	var stone_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.88, 0.05)
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = MeshMergerUtils.merge_primitives(base_parts, stone_mat)
	add_child(base_mi)

	var obelisk_parts: Array[Dictionary] = []
	var shaft: ArrayMesh = MeshMergerUtils.build_crystal_prism(0.32, 1.85, 4, stone_dark, rune_color)
	obelisk_parts.append({"mesh": shaft, "transform": Transform3D.IDENTITY, "color": Color.WHITE})
	var tip: ArrayMesh = MeshMergerUtils.build_spire_segment(0.24, 0.55, 4, Vector3.ZERO, rune_color, Color.WHITE)
	obelisk_parts.append({"mesh": tip, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.92, 0.0)), "color": Color.WHITE})

	var obelisk_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.25, 0.2, rune_color, 1.4)
	_obelisk = MeshInstance3D.new()
	_obelisk.mesh = MeshMergerUtils.merge_primitives(obelisk_parts, obelisk_mat)
	_obelisk.position = Vector3(0.0, 1.35, 0.0)
	add_child(_obelisk)

	var ring_parts: Array[Dictionary] = []
	for j: int in range(8):
		var ra: float = (float(j) / 8.0) * TAU
		var crystal: ArrayMesh = MeshMergerUtils.build_crystal_prism(0.07, 0.26, 4, rune_color, Color.WHITE)
		ring_parts.append({"mesh": crystal, "transform": Transform3D(Basis.from_euler(Vector3(0.2, ra, 0.0)), Vector3(cos(ra) * 0.85, 1.35, sin(ra) * 0.85)), "color": Color.WHITE})

	var ring_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.12, 0.0, rune_color, 2.6)
	_rune_ring = MeshInstance3D.new()
	_rune_ring.mesh = MeshMergerUtils.merge_primitives(ring_parts, ring_mat)
	add_child(_rune_ring)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.8, 0.0)
	_light.light_color = rune_color
	_light.light_energy = 1.8
	_light.omni_range = 7.5
	add_child(_light)


func _resolve_blessing_color() -> Color:
	match blessing_type:
		ShrineBlessingModel.BlessingType.VALKYRIE_HASTE:
			return Color(0.45, 0.95, 0.72)
		ShrineBlessingModel.BlessingType.HEARTH_FLAME:
			return Color(1.0, 0.62, 0.22)
		_:
			return Color(0.42, 0.86, 1.0)
