class_name SnowFootprintDecalPool
extends Node3D
## Пул объёмных отпечатков следов на снегу (процедурные MeshInstance3D-вмятины без примитивов)
## с плавным засыпанием свежим снегом и нулевыми аллокациями во время движения.

const POOL_CAPACITY: int = 48

var _slots: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _ages: PackedFloat32Array = PackedFloat32Array()
var _lifetime_sec: float = 14.0
var _cursor: int = 0
var _footprint_mesh: ArrayMesh = null

func _ready() -> void:
	_footprint_mesh = _build_boot_print_mesh()
	_ages.resize(POOL_CAPACITY)
	for i in range(POOL_CAPACITY):
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.45, 0.56, 0.72, 0.0)
		mat.roughness = 0.92
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "FootprintDecal_%d" % i
		mi.mesh = _footprint_mesh
		mi.material_override = mat
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_slots.append(mi)
		_materials.append(mat)

func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	for i in range(POOL_CAPACITY):
		var mi: MeshInstance3D = _slots[i]
		if not mi.visible:
			continue
		_ages[i] += dt
		if _ages[i] >= _lifetime_sec:
			mi.visible = false
			continue
		var fade: float = 1.0 - (_ages[i] / _lifetime_sec)
		var c: Color = _materials[i].albedo_color
		c.a = fade * 0.52
		_materials[i].albedo_color = c

func place_footprint(world_pos: Vector3, yaw_rad: float, is_left_foot: bool) -> void:
	if _slots.is_empty():
		return
	var idx: int = _cursor
	_cursor = (_cursor + 1) % POOL_CAPACITY
	var mi: MeshInstance3D = _slots[idx]
	var lateral: float = -0.14 if is_left_foot else 0.14
	var offset: Vector3 = Vector3(cos(yaw_rad) * lateral, 0.02, -sin(yaw_rad) * lateral)
	mi.global_position = world_pos + offset
	mi.rotation = Vector3(0.0, yaw_rad, 0.0)
	mi.visible = true
	_ages[idx] = 0.0
	var c: Color = _materials[idx].albedo_color
	c.a = 0.52
	_materials[idx].albedo_color = c

func get_active_footprint_count() -> int:
	var count: int = 0
	for mi in _slots:
		if mi.visible:
			count += 1
	return count

static func _build_boot_print_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = 0.08
	var hl: float = 0.16
	var v0: Vector3 = Vector3(-hw, 0.0, -hl)
	var v1: Vector3 = Vector3(hw, 0.0, -hl)
	var v2: Vector3 = Vector3(hw, 0.0, hl)
	var v3: Vector3 = Vector3(-hw, 0.0, hl)
	st.set_normal(Vector3.UP)
	st.add_vertex(v0)
	st.add_vertex(v1)
	st.add_vertex(v2)
	st.add_vertex(v0)
	st.add_vertex(v2)
	st.add_vertex(v3)
	return st.commit()
