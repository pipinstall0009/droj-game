class_name PlayerDomainState
extends RefCounted
## Полное доменное состояние игрока: HP, выносливость, температура, статусы и рывок.

var stats: ActorStatsDef
var hp: float = 0.0
var stamina: float = 0.0
var alive: bool = true
var dash_cooldown_remaining: float = 0.0
var invuln_remaining: float = 0.0

var temperature: TemperatureModel = TemperatureModel.new()
var statuses: StatusEffectSystem = StatusEffectSystem.new()
var inventory: InventoryModel = InventoryModel.new()


func _init(initial_stats: ActorStatsDef) -> void:
	stats = initial_stats
	hp = stats.max_hp
	stamina = stats.max_stamina
	alive = true


func tick(delta: float, ambient_celsius: float, near_fire: bool) -> void:
	if not alive:
		return
	var dt: float = maxf(delta, 0.0)
	if dash_cooldown_remaining > 0.0:
		dash_cooldown_remaining = maxf(dash_cooldown_remaining - dt, 0.0)
	if invuln_remaining > 0.0:
		invuln_remaining = maxf(invuln_remaining - dt, 0.0)

	stamina = minf(stamina + stats.stamina_regen_per_sec * dt, stats.max_stamina)

	var dot_dmg: float = statuses.tick(dt)
	var cold_dmg: float = temperature.tick(dt, ambient_celsius, near_fire)
	var env_dmg: float = dot_dmg + cold_dmg
	if env_dmg > 0.0:
		_apply_raw_damage(env_dmg)


func try_start_dash() -> bool:
	if not alive or dash_cooldown_remaining > 0.0:
		return false
	if stamina < stats.dash_stamina_cost:
		return false
	stamina -= stats.dash_stamina_cost
	dash_cooldown_remaining = stats.dash_cooldown
	invuln_remaining = maxf(invuln_remaining, stats.dash_iframes)
	return true


func apply_damage(amount: float) -> float:
	if not alive or invuln_remaining > 0.0 or amount <= 0.0:
		return 0.0
	var dealt: float = _apply_raw_damage(amount)
	if alive:
		invuln_remaining = stats.post_hit_iframes
	return dealt


func heal(amount: float) -> float:
	if not alive or amount <= 0.0:
		return 0.0
	var prev: float = hp
	hp = minf(hp + amount, stats.max_hp)
	return hp - prev


func use_consumable(item_def: ItemDef) -> bool:
	if item_def == null or item_def.category != ItemDef.Category.CONSUMABLE:
		return false
	if not inventory.remove_item(item_def.item_id, 1):
		return false
	if item_def.heal_hp > 0.0:
		heal(item_def.heal_hp)
	if item_def.restore_warmth > 0.0:
		temperature.add_warmth(item_def.restore_warmth)
	return true


func get_effective_move_speed() -> float:
	return stats.move_speed * statuses.get_speed_multiplier()


func restore_from_save(saved_hp: float, saved_warmth: float, saved_coins: int, saved_inv: Array[Dictionary]) -> void:
	hp = clampf(saved_hp, 0.0, stats.max_hp)
	alive = hp > 0.0
	temperature.body_temp = clampf(saved_warmth, TemperatureModel.MIN_BODY_TEMP, TemperatureModel.MAX_BODY_TEMP)
	inventory.coins = maxi(saved_coins, 0)
	inventory.restore(saved_inv)


func _apply_raw_damage(amount: float) -> float:
	var prev: float = hp
	hp = maxf(hp - amount, 0.0)
	if hp <= 0.0:
		alive = false
	return prev - hp
