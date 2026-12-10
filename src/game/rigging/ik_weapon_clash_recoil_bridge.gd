class_name IkWeaponClashRecoilBridge
extends Node

## Связывает события столкновения клинков (WeaponClashAndSparkDirector) и блока
## с процедурной отдачей позвоночника/плеч (ProceduralBreathingAndRecoilRig) и камерой.

@export var clash_director_path: NodePath
@export var breathing_recoil_rig_path: NodePath
@export var camera_director_path: NodePath

var _clash_director: WeaponClashAndSparkDirector = null
var _recoil_rig: ProceduralBreathingAndRecoilRig = null
var _camera_director: CombatCameraAndFinisherDirector = null


func _ready() -> void:
	_clash_director = get_node_or_null(clash_director_path) as WeaponClashAndSparkDirector
	_recoil_rig = get_node_or_null(breathing_recoil_rig_path) as ProceduralBreathingAndRecoilRig
	_camera_director = get_node_or_null(camera_director_path) as CombatCameraAndFinisherDirector
	if _clash_director != null:
		_clash_director.clash_triggered.connect(_on_clash_triggered)


func _on_clash_triggered(_impact_pos: Vector3, is_perfect_deflect: bool, intensity: float) -> void:
	var scale_imp: float = clampf(intensity, 0.5, 2.0)
	if _recoil_rig != null:
		if is_perfect_deflect:
			_recoil_rig.trigger_combat_recoil(-1.8 * scale_imp, 1.4 * scale_imp, 0.9 * scale_imp)
		else:
			_recoil_rig.trigger_combat_recoil(-3.2 * scale_imp, -0.8 * scale_imp, -1.6 * scale_imp)
	if _camera_director != null:
		_camera_director.add_impact_trauma(0.45 if is_perfect_deflect else 0.65, -2.2 if is_perfect_deflect else -1.0)
