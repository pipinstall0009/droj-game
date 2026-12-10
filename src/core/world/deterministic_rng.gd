class_name DeterministicRng
extends RefCounted
## Детерминированный миксер сидов и фабрика RandomNumberGenerator.

const FNV_OFFSET_BASIS: int = 2166136261
const FNV_PRIME: int = 16777619
const MASK_31_BIT: int = 0x7FFFFFFF


static func mix_seed(base_seed: int, cx: int, cz: int, salt: int = 0) -> int:
	var h: int = FNV_OFFSET_BASIS ^ (base_seed & MASK_31_BIT)
	h = ((h ^ cx) * FNV_PRIME) & MASK_31_BIT
	h = ((h ^ cz) * FNV_PRIME) & MASK_31_BIT
	h = ((h ^ salt) * FNV_PRIME) & MASK_31_BIT
	return maxi(h, 1)


static func create_rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = maxi(seed_value, 1)
	return rng


## Детерминированное перемешивание Фишера-Йейтса для массива Vector2.
static func shuffle_vec2(items: Array[Vector2], rng: RandomNumberGenerator) -> void:
	var idx: int = items.size() - 1
	while idx > 0:
		var swap_idx: int = rng.randi_range(0, idx)
		var tmp: Vector2 = items[idx]
		items[idx] = items[swap_idx]
		items[swap_idx] = tmp
		idx -= 1
