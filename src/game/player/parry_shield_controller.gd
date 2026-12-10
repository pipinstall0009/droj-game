class_name ParryShieldController
extends Node3D
## 3D-контроллер щита парирования: композитный меш через MeshMergerUtils, вспышка идеального парирования и стойкость.

signal perfect_parry_triggered(reflected_damage: float)
signal guard_broken_triggered

var model: ParryAndStaggerModel = ParryAndStaggerModel.new(100.0, 24.0)

var _shield_mesh: MeshInstance3D = null
var _parry_ring: MeshInstance3D = null
var _pulse_timer: float = 0.0
var _shield_base_pos := Vector3(-0.36, 1.05, -0.45)


func _ready() -> void:
	_build_composite_shield()
	visible = false


func _process(delta: float) -> void:
	model.tick(delta)
	if _pulse_timer > 0.0:
		_pulse_timer = maxf(_pulse_timer - delta, 0.0)
		if _parry_ring != null:
			var t: float = 1.0 - (_pulse_timer / 0.25)
			var s: float = lerpf(0.85, 1.85, t)
			_parry_ring.scale = Vector3(s, s, s)
			_parry_ring.visible = _pulse_timer > 0.0
	visible = model.is_guarding or _pulse_timer > 0.0
	if _shield_mesh != null:
		var state: ParryAndStaggerModel.GuardState = model.get_guard_state()
		if state == ParryAndStaggerModel.GuardState.PARRY_WINDOW:
			_shield_mesh.position = _shield_base_pos + Vector3(0.0, 0.0, -0.10)
		else:
			_shield_mesh.position = _shield_base_pos


func set_guarding(active: bool) -> void:
	if active:
		model.begin_guard()
	else:
		model.end_guard()


func resolve_hit(raw_damage: float, posture_impact: float = -1.0) -> Dictionary[String, Variant]:
	var res: Dictionary[String, Variant] = model.resolve_incoming_hit(raw_damage, posture_impact)
	var outcome: int = int(res["outcome"])
	if outcome == ParryAndStaggerModel.ParryOutcome.PERFECT_PARRY:
		_trigger_parry_flash()
		AudioService.play_synth(&"parry", global_position, true)
		EventBus.camera_impulse_requested.emit(Vector3.FORWARD, 0.28)
		perfect_parry_triggered.emit(float(res["reflected_damage"]))
	elif outcome == ParryAndStaggerModel.ParryOutcome.GUARD_BROKEN:
		AudioService.play_synth(&"hit", global_position, true)
		EventBus.camera_impulse_requested.emit(Vector3.BACK, 0.45)
		guard_broken_triggered.emit()
	elif outcome == ParryAndStaggerModel.ParryOutcome.BLOCKED:
		AudioService.play_synth(&"block", global_position, true)
	return res


func _trigger_parry_flash() -> void:
	_pulse_timer = 0.25
	if _parry_ring != null:
		_parry_ring.visible = true
		_parry_ring.scale = Vector3.ONE * 0.85


func _build_composite_shield() -> void:
	var parts: Array[Dictionary] = []
	var steel_dark := Color(0.24, 0.28, 0.36)
	var steel_rim := Color(0.56, 0.68, 0.82)
	var frost_core := Color(0.45, 0.88, 1.0)

	# Основная шестигранная пластина щита
	var plate: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.32, 0.26, 0.06, 6, steel_dark, steel_rim)
	var plate_xf := Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3.ZERO)
	parts.append({"mesh": plate, "transform": plate_xf, "color": Color.WHITE})

	# Верхний и нижний ледорубные гребни
	var top_crest: ArrayMesh = MeshMergerUtils.build_spire_segment(0.11, 0.24, 4, Vector3.ZERO, steel_rim, frost_core)
	parts.append({"mesh": top_crest, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.24, -0.02)), "color": Color.WHITE})

	var bot_crest: ArrayMesh = MeshMergerUtils.build_spire_segment(0.09, 0.22, 4, Vector3.ZERO, steel_rim, frost_core)
	parts.append({"mesh": bot_crest, "transform": Transform3D(Basis.from_euler(Vector3(PI, 0.0, 0.0)), Vector3(0.0, -0.24, -0.02)), "color": Color.WHITE})

	# Рунический умбон по центру
	var boss: ArrayMesh = MeshMergerUtils.build_crystal_prism(0.09, 0.14, 6, frost_core, Color(0.85, 0.98, 1.0))
	parts.append({"mesh": boss, "transform": Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3(0.0, 0.0, -0.05)), "color": Color.WHITE})

	var shield_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.32, 0.55)
	_shield_mesh = MeshInstance3D.new()
	_shield_mesh.mesh = MeshMergerUtils.merge_primitives(parts, shield_mat)
	_shield_mesh.position = _shield_base_pos
	add_child(_shield_mesh)

	# Кольцо импульса при идеальном парировании
	var ring_parts: Array[Dictionary] = []
	for i: int in range(8):
		var a: float = (float(i) / 8.0) * TAU
		var seg: ArrayMesh = MeshMergerUtils.build_crystal_prism(0.04, 0.16, 4, frost_core, Color.WHITE)
		var seg_basis := Basis.from_euler(Vector3(0.0, 0.0, a + PI * 0.5))
		var seg_pos := Vector3(cos(a) * 0.38, sin(a) * 0.38, 0.0)
		ring_parts.append({"mesh": seg, "transform": Transform3D(seg_basis, seg_pos), "color": Color.WHITE})

	var ring_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, frost_core, 2.8)
	_parry_ring = MeshInstance3D.new()
	_parry_ring.mesh = MeshMergerUtils.merge_primitives(ring_parts, ring_mat)
	_parry_ring.position = _shield_base_pos + Vector3(0.0, 0.0, -0.08)
	_parry_ring.visible = false
	add_child(_parry_ring)
