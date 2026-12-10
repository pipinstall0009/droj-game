class_name SnowAccumulationSurfaceUpdater
extends Node
## Обновляет накопление снега на поверхности и передаёт параметры искрения и следов
## в snow_sparkle_pbr.gdshader на основе метели и шагов персонажа.

const GRID_SIZE: int = 32

var _depth_grid: PackedFloat32Array = PackedFloat32Array()
var _cell_size_m: float = 0.5
var _snow_material: ShaderMaterial = null

func _ready() -> void:
	_depth_grid.resize(GRID_SIZE * GRID_SIZE)
	_depth_grid.fill(0.25)

func bind_snow_material(mat: ShaderMaterial) -> void:
	_snow_material = mat

func deposit_snow(delta: float, blizzard_intensity: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	var rate: float = clampf(blizzard_intensity, 0.0, 1.0) * 0.04 * dt
	for i in range(_depth_grid.size()):
		_depth_grid[i] = clampf(_depth_grid[i] + rate, 0.0, 1.2)
	if _snow_material != null:
		_snow_material.set_shader_parameter("sparkle_intensity", lerpf(0.85, 0.25, blizzard_intensity))

func carve_step(world_x: float, world_z: float, radius_m: float = 0.4, depth_m: float = 0.18) -> void:
	var cx: float = world_x / _cell_size_m
	var cz: float = world_z / _cell_size_m
	var r_cells: int = maxi(1, int(ceil(radius_m / _cell_size_m)))
	var icx: int = int(floor(cx))
	var icz: int = int(floor(cz))

	for z in range(maxi(0, icz - r_cells), mini(GRID_SIZE - 1, icz + r_cells) + 1):
		for x in range(maxi(0, icx - r_cells), mini(GRID_SIZE - 1, icx + r_cells) + 1):
			var dx: float = (float(x) - cx) * _cell_size_m
			var dz: float = (float(z) - cz) * _cell_size_m
			var d2: float = dx * dx + dz * dz
			var r2: float = radius_m * radius_m
			if d2 < r2:
				var falloff: float = 1.0 - (d2 / maxf(0.0001, r2))
				var idx: int = z * GRID_SIZE + x
				_depth_grid[idx] = maxf(0.0, _depth_grid[idx] - depth_m * falloff)

func sample_depth(world_x: float, world_z: float) -> float:
	var ix: int = clampi(int(floor(world_x / _cell_size_m)), 0, GRID_SIZE - 1)
	var iz: int = clampi(int(floor(world_z / _cell_size_m)), 0, GRID_SIZE - 1)
	return _depth_grid[iz * GRID_SIZE + ix]
