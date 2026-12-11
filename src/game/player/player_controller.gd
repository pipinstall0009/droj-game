class_name PlayerController
extends CharacterBody3D
## Контроллер игрока: комбо, способности (Q/R), быстрые слоты (1-3), Area3D-сенсор без опроса групп, пул VFX.

const GRAVITY: float = 18.0
const AIM_LERP_SPEED: float = 14.0
const ENEMY_GROUP: StringName = &"enemies"
const CAMPFIRE_GROUP: StringName = &"campfires"
const LOOT_GROUP: StringName = &"loot_pickups"
const NPC_GROUP: StringName = &"npcs"
const SWING_ARC_RAD: float = 1.6
const INTERACT_RANGE: float = 3.0
const WARMTH_RADIUS: float = 5.5
const DASH_TRAIL_INTERVAL_SEC: float = 0.06
const DEFAULT_ARMOR: ArmorDef = preload("res://data/armor/winter_cloak.tres")
const HERB_ITEM: ItemDef = preload("res://data/items/herb_warmth.tres")
const ABILITY_NOVA: AbilityDef = preload("res://data/abilities/ability_frost_nova.tres")
const ABILITY_BOLT: AbilityDef = preload("res://data/abilities/ability_frost_bolt.tres")

@export var stats: ActorStatsDef
@export var weapon: WeaponDef

@onready var _visual_rig: HeroVisualRig = $HeroVisualRig
@onready var _camera_ctrl: TpsCameraController = $CameraPivot

var domain_state: PlayerDomainState = null
var loadout: EquipmentLoadout = EquipmentLoadout.new()
var ability_system: AbilitySystem = AbilitySystem.new()
var quick_slots: QuickSlotModel = QuickSlotModel.new()
var codex: ExplorationCodexModel = ExplorationCodexModel.new()

var _registry: ContentRegistry = ContentRegistry.new()
var _fsm: PlayerStateMachine = PlayerStateMachine.new()
var _input_buffer: InputCommandBuffer = InputCommandBuffer.new()
var _combo_chain: ComboChainModel = ComboChainModel.new()
var _damage_calc: DamageCalculator = DamageCalculator.new()
var _combat_rng: RandomNumberGenerator = null
var _biome_model: BiomeLayoutModel = null
var _weather_model: WeatherFrontModel = null
var _interaction_sensor: Area3D = null

var _nearby_campfires: Array[Node3D] = []
var _nearby_loots: Array[LootPickup] = []
var _nearby_npcs: Array[NpcController] = []
var _nearby_chests: Array[InteractableChest] = []
var _parry_shield: ParryShieldController = null

var _dash_dir: Vector3 = Vector3.ZERO
var _dash_timer: float = 0.0
var _dash_trail_timer: float = 0.0
var _attack_timer: float = 0.0
var _swing_tween: Tween = null
var _last_zone: int = -1
var _last_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group(&"player")
	if stats == null:
		stats = ActorStatsDef.new()
	if weapon == null:
		weapon = WeaponDef.new()
	loadout.equip_weapon(weapon)
	loadout.equip_armor(DEFAULT_ARMOR)
	_registry.register_item(HERB_ITEM)

	ability_system.equip_ability(0, ABILITY_NOVA)
	ability_system.equip_ability(1, ABILITY_BOLT)

	domain_state = PlayerDomainState.new(stats)
	_last_pos = global_position
	_setup_interaction_sensor()
	_setup_parry_shield()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_emit_initial_hud_state()


func setup(biome_model: BiomeLayoutModel, rng: RandomNumberGenerator, weather_model: WeatherFrontModel = null) -> void:
	_biome_model = biome_model
	_combat_rng = rng
	_weather_model = weather_model


func _unhandled_input(event: InputEvent) -> void:
	if domain_state == null or not domain_state.alive:
		return
	if event.is_action_pressed(&"dash"):
		_input_buffer.push(InputCommandBuffer.Command.DASH)
	elif event.is_action_pressed(&"attack"):
		_input_buffer.push(InputCommandBuffer.Command.ATTACK)
	elif event.is_action_pressed(&"interact"):
		_input_buffer.push(InputCommandBuffer.Command.INTERACT)
	elif event.is_action_pressed(&"ability_1"):
		_cast_ability_slot(0)
	elif event.is_action_pressed(&"ability_2"):
		_cast_ability_slot(1)
	elif event.is_action_pressed(&"quick_slot_1"):
		_use_quick_slot(0)
	elif event.is_action_pressed(&"quick_slot_2"):
		_use_quick_slot(1)
	elif event.is_action_pressed(&"quick_slot_3"):
		_use_quick_slot(2)
	elif event.is_action_pressed(&"guard") and _parry_shield != null:
		_parry_shield.set_guarding(true)
	elif event.is_action_released(&"guard") and _parry_shield != null:
		_parry_shield.set_guarding(false)


func _physics_process(delta: float) -> void:
	if domain_state == null or not domain_state.alive:
		return

	var moved_dist: float = global_position.distance_to(_last_pos)
	if moved_dist > 0.01:
		codex.record_distance(moved_dist)
		_last_pos = global_position

	var weather_delta: float = _weather_model.get_ambient_temp_delta() if _weather_model != null else 0.0
	var ambient: float = (_resolve_ambient_temp() + weather_delta) * (1.0 - loadout.get_cold_resistance())
	var near_fire: bool = is_near_campfire()
	var prev_hp: float = domain_state.hp

	domain_state.tick(delta, ambient, near_fire)
	ability_system.tick(delta)
	quick_slots.tick(delta)
	_input_buffer.tick(delta)
	_combo_chain.tick(delta)

	if _visual_rig != null:
		_visual_rig.set_frost_shield_visible(ability_system.is_shield_active())

	if not is_equal_approx(prev_hp, domain_state.hp):
		EventBus.player_hp_changed.emit(domain_state.hp, stats.max_hp)
		if not domain_state.alive:
			_handle_death()
			return

	EventBus.player_stamina_changed.emit(domain_state.stamina, stats.max_stamina)
	EventBus.player_warmth_changed.emit(domain_state.temperature.body_temp, domain_state.temperature.get_frost_ratio())
	EventBus.player_dash_cooldown_changed.emit(domain_state.dash_cooldown_remaining, stats.dash_cooldown)
	EventBus.ability_slots_updated.emit(ability_system.get_slot_snapshots())

	_update_timers(delta)
	_process_buffered_commands()
	_update_movement(delta)
	_update_aim(delta)
	_update_interaction_prompt(near_fire)


func take_damage(amount: float) -> void:
	if domain_state == null:
		return
	var incoming: float = amount
	if _parry_shield != null:
		var parry_res: Dictionary[String, Variant] = _parry_shield.resolve_hit(incoming)
		incoming = float(parry_res.get("damage_taken", incoming))
		if incoming <= 0.0:
			return
	var after_shield: float = ability_system.absorb_damage_with_shield(incoming)
	var mitigated: float = after_shield * (1.0 - loadout.get_damage_reduction())
	var dealt: float = domain_state.apply_damage(mitigated)
	if dealt <= 0.0:
		return
	AudioService.play_synth(&"hit", global_position, true)
	EventBus.player_hp_changed.emit(domain_state.hp, stats.max_hp)
	EventBus.camera_impulse_requested.emit(Vector3.BACK, 0.35)
	if not domain_state.alive:
		_handle_death()


func is_near_campfire() -> bool:
	for fire: Node3D in _nearby_campfires:
		if is_instance_valid(fire) and fire.global_position.distance_to(global_position) <= WARMTH_RADIUS:
			return true
	return false


func apply_saved_state(
	saved_pos: Vector3,
	saved_hp: float,
	saved_warmth: float,
	saved_coins: int,
	saved_inv: Array[Dictionary]
) -> void:
	global_position = saved_pos
	_last_pos = saved_pos
	domain_state.restore_from_save(saved_hp, saved_warmth, saved_coins, saved_inv)
	_emit_initial_hud_state()


func _setup_interaction_sensor() -> void:
	_interaction_sensor = Area3D.new()
	_interaction_sensor.name = "InteractionSensor"
	_interaction_sensor.monitorable = false
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = WARMTH_RADIUS
	col.shape = sphere
	_interaction_sensor.add_child(col)
	add_child(_interaction_sensor)
	_interaction_sensor.area_entered.connect(_on_sensor_area_entered)
	_interaction_sensor.area_exited.connect(_on_sensor_area_exited)
	_interaction_sensor.body_entered.connect(_on_sensor_body_entered)
	_interaction_sensor.body_exited.connect(_on_sensor_body_exited)


func _on_sensor_area_entered(area: Area3D) -> void:
	if area.get_script() != null and area.get_script().get_global_name() == "LootPickup":
		var loot: LootPickup = area as LootPickup
		if not _nearby_loots.has(loot):
			_nearby_loots.append(loot)
	elif area.get_parent() is InteractableChest:
		var chest := area.get_parent() as InteractableChest
		if not _nearby_chests.has(chest):
			_nearby_chests.append(chest)


func _on_sensor_area_exited(area: Area3D) -> void:
	if area.get_script() != null and area.get_script().get_global_name() == "LootPickup":
		var loot: LootPickup = area as LootPickup
		_nearby_loots.erase(loot)
	elif area.get_parent() is InteractableChest:
		_nearby_chests.erase(area.get_parent() as InteractableChest)


func _on_sensor_body_entered(body: Node3D) -> void:
	if body.is_in_group(CAMPFIRE_GROUP) and not _nearby_campfires.has(body):
		_nearby_campfires.append(body)
	elif body is NpcController and not _nearby_npcs.has(body as NpcController):
		_nearby_npcs.append(body as NpcController)


func _on_sensor_body_exited(body: Node3D) -> void:
	if body.is_in_group(CAMPFIRE_GROUP):
		_nearby_campfires.erase(body)
	elif body is NpcController:
		_nearby_npcs.erase(body as NpcController)


func _use_quick_slot(slot_index: int) -> void:
	var res: Dictionary[String, Variant] = quick_slots.try_use_slot(slot_index, domain_state, stats.max_hp, _registry)
	if not bool(res.get("ok", false)):
		return
	AudioService.play_synth(&"craft", global_position, false)
	EventBus.player_hp_changed.emit(domain_state.hp, stats.max_hp)
	EventBus.player_warmth_changed.emit(domain_state.temperature.body_temp, domain_state.temperature.get_frost_ratio())
	EventBus.inventory_changed.emit(domain_state.inventory.get_slots(), domain_state.inventory.coins)


func _handle_death() -> void:
	_fsm.transition_to(PlayerStateMachine.State.DEAD)
	EventBus.player_died.emit()


func _emit_initial_hud_state() -> void:
	EventBus.player_hp_changed.emit(domain_state.hp, stats.max_hp)
	EventBus.player_stamina_changed.emit(domain_state.stamina, stats.max_stamina)
	EventBus.player_warmth_changed.emit(domain_state.temperature.body_temp, domain_state.temperature.get_frost_ratio())
	EventBus.inventory_changed.emit(domain_state.inventory.get_slots(), domain_state.inventory.coins)
	EventBus.ability_slots_updated.emit(ability_system.get_slot_snapshots())


func _cast_ability_slot(slot_index: int) -> void:
	var result: Dictionary[String, Variant] = ability_system.try_cast(
		slot_index, domain_state, stats.attack_damage, loadout.equipped_weapon, _combat_rng
	)
	if not bool(result.get("ok", false)):
		return
	var ability: AbilityDef = result["ability"] as AbilityDef
	var dmg: float = float(result["damage"])
	var is_crit: bool = bool(result["is_crit"])
	var status_type: StatusEffectSystem.EffectType = int(result["status_effect"]) as StatusEffectSystem.EffectType
	var status_dur: float = float(result["status_duration"])
	var status_dps: float = float(result["status_dps"])

	AudioService.play_synth(&"frost", global_position, true)
	EventBus.ability_cast.emit(ability.ability_id)
	var attack_id: int = _damage_calc.allocate_attack_id()
	var forward: Vector3 = -_visual_rig.global_transform.basis.z

	if ability.ability_type == AbilityDef.AbilityType.NOVA_AOE:
		_spawn_nova_ring_vfx(ability.radius_m, ability.tint_color)
		EventBus.camera_impulse_requested.emit(Vector3.UP, 0.28)
		for node: Node in get_tree().get_nodes_in_group(ENEMY_GROUP):
			if not is_instance_valid(node) or not (node is EnemyController):
				continue
			var enemy: EnemyController = node as EnemyController
			if HitboxMath.is_in_aoe_circle(global_position, enemy.global_position, ability.radius_m):
				var knock_dir: Vector3 = HitboxMath.compute_knockback_dir(global_position, enemy.global_position)
				enemy.receive_hit(dmg, attack_id, knock_dir, is_crit)
				if enemy.domain_state != null:
					enemy.domain_state.statuses.apply_effect(status_type, status_dur, status_dps, 0.6)
				EventBus.player_strike_landed.emit(enemy, dmg, is_crit)
	elif ability.ability_type == AbilityDef.AbilityType.PROJECTILE:
		var pool_mgr: VfxPoolManager = _find_vfx_pool()
		var spawn_pos: Vector3 = global_position + Vector3(0.0, 1.15, 0.0) + forward * 0.75
		if pool_mgr != null:
			pool_mgr.spawn_projectile(
				spawn_pos, forward, ability.projectile_speed, dmg, ability.range_m, ENEMY_GROUP, attack_id, ability.tint_color
			)
		elif get_parent() != null:
			var proj := FrostProjectile.new()
			get_parent().add_child(proj)
			proj.setup(spawn_pos, forward, ability.projectile_speed, dmg, ability.range_m, ENEMY_GROUP, attack_id, ability.tint_color)


func _spawn_nova_ring_vfx(radius: float, tint: Color) -> void:
	if get_parent() == null:
		return
	var ring_mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 1.0
	torus.rings = 16
	torus.ring_segments = 8
	ring_mi.mesh = torus
	var mat: StandardMaterial3D = MaterialKit.flat(tint, 0.1, 0.0, tint, 2.8)
	ring_mi.material_override = mat
	ring_mi.global_position = global_position + Vector3(0.0, 0.25, 0.0)
	ring_mi.scale = Vector3(0.4, 0.35, 0.4)
	get_parent().add_child(ring_mi)

	var tw: Tween = ring_mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring_mi, "scale", Vector3(radius, 0.35, radius), 0.32)
	tw.tween_property(ring_mi, "transparency", 1.0, 0.32)
	tw.chain().tween_callback(ring_mi.queue_free)


func _update_timers(delta: float) -> void:
	if _dash_timer > 0.0:
		_dash_timer = maxf(_dash_timer - delta, 0.0)
		_dash_trail_timer -= delta
		if _dash_trail_timer <= 0.0:
			_dash_trail_timer = DASH_TRAIL_INTERVAL_SEC
			var pool_mgr: VfxPoolManager = _find_vfx_pool()
			if pool_mgr != null and _visual_rig != null:
				pool_mgr.spawn_dash_trail(global_position, _visual_rig.rotation.y)
		if _dash_timer == 0.0:
			_fsm.transition_to(PlayerStateMachine.State.IDLE)

	if _attack_timer > 0.0:
		_attack_timer = maxf(_attack_timer - delta, 0.0)
		if _attack_timer == 0.0 and _fsm.current == PlayerStateMachine.State.ATTACK:
			_fsm.transition_to(PlayerStateMachine.State.IDLE)


func _process_buffered_commands() -> void:
	var cmd: InputCommandBuffer.Command = _input_buffer.peek()
	if cmd == InputCommandBuffer.Command.NONE:
		return
	if cmd == InputCommandBuffer.Command.DASH and _fsm.current != PlayerStateMachine.State.DASH:
		if domain_state.try_start_dash():
			_input_buffer.consume()
			_start_dash()
		return
	if cmd == InputCommandBuffer.Command.ATTACK and _attack_timer <= 0.0:
		var cost: float = _combo_chain.get_current_stamina_cost()
		if domain_state.stamina >= cost and _fsm.transition_to(PlayerStateMachine.State.ATTACK):
			domain_state.stamina -= cost
			_input_buffer.consume()
			_perform_attack()
		return
	if cmd == InputCommandBuffer.Command.INTERACT:
		_input_buffer.consume()
		_try_interact_nearest()


func _start_dash() -> void:
	if not _fsm.transition_to(PlayerStateMachine.State.DASH):
		return
	var move_input: Vector3 = _read_move_vector()
	_dash_dir = move_input if move_input.length_squared() > 0.01 else -_visual_rig.global_transform.basis.z
	_dash_dir.y = 0.0
	_dash_dir = _dash_dir.normalized()
	_dash_timer = stats.dash_duration
	_dash_trail_timer = 0.0
	AudioService.play_synth(&"slash", global_position, true)
	EventBus.camera_impulse_requested.emit(_dash_dir, 0.22)


func _perform_attack() -> void:
	_attack_timer = stats.attack_cooldown
	var attack_id: int = _damage_calc.allocate_attack_id()
	var combo_info: Dictionary[String, Variant] = _combo_chain.advance_attack()
	var step: int = int(combo_info["step"])
	var rhythm_mult: float = 1.15 if bool(combo_info["rhythm_bonus"]) else 1.0

	var hit_info: Dictionary[String, Variant] = DamageCalculator.compute_hit(
		stats.attack_damage, step, false, loadout.equipped_weapon, _combat_rng
	)
	var dmg: float = float(hit_info["damage"]) * rhythm_mult
	var is_crit: bool = bool(hit_info["is_crit"])
	AudioService.play_synth(&"slash", global_position, true)
	EventBus.player_rhythm_triggered.emit(&"attack", step)
	_play_sword_swing(step)

	var active_weapon: WeaponDef = loadout.equipped_weapon if loadout.equipped_weapon != null else weapon
	var forward: Vector3 = -_visual_rig.global_transform.basis.z
	for node: Node in get_tree().get_nodes_in_group(ENEMY_GROUP):
		if not is_instance_valid(node) or not (node is EnemyController):
			continue
		var enemy: EnemyController = node as EnemyController
		if HitboxMath.is_in_melee_cone(global_position, forward, enemy.global_position, active_weapon.reach, active_weapon.arc_dot_threshold):
			var knock_dir: Vector3 = HitboxMath.compute_knockback_dir(global_position, enemy.global_position)
			enemy.receive_hit(dmg, attack_id, knock_dir, is_crit)
			AudioService.play_synth(&"hit", enemy.global_position, true)
			EventBus.player_strike_landed.emit(enemy, dmg, is_crit)


func _try_interact_nearest() -> void:
	for chest: InteractableChest in _nearby_chests:
		if is_instance_valid(chest) and not chest.is_opened and chest.global_position.distance_to(global_position) <= INTERACT_RANGE:
			chest.interact_from_player(self)
			return

	for pickup: LootPickup in _nearby_loots:
		if is_instance_valid(pickup) and pickup.global_position.distance_to(global_position) <= INTERACT_RANGE:
			pickup.collect_into(domain_state.inventory)
			AudioService.play_synth(&"ui_click", global_position, false)
			EventBus.inventory_changed.emit(domain_state.inventory.get_slots(), domain_state.inventory.coins)
			return

	for npc: NpcController in _nearby_npcs:
		if is_instance_valid(npc) and npc.global_position.distance_to(global_position) <= NpcController.INTERACT_RANGE:
			npc.interact_from_player(self)
			return

	for fire: Node3D in _nearby_campfires:
		if is_instance_valid(fire) and fire is CampfireStation:
			var station: CampfireStation = fire as CampfireStation
			if station.global_position.distance_to(global_position) <= CampfireStation.INTERACT_RADIUS:
				station.interact_from_player(self)
				return


func _play_sword_swing(combo_step: int) -> void:
	if _visual_rig == null or _visual_rig.sword_pivot == null:
		return
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()
	var dir_sign: float = -1.0 if combo_step % 2 == 0 else 1.0
	_visual_rig.sword_pivot.rotation.y = -SWING_ARC_RAD * 0.5 * dir_sign
	_swing_tween = create_tween()
	_swing_tween.tween_property(_visual_rig.sword_pivot, "rotation:y", SWING_ARC_RAD * 0.5 * dir_sign, 0.14)


func _update_movement(delta: float) -> void:
	var speed: float = domain_state.get_effective_move_speed()
	var is_dashing: bool = _fsm.current == PlayerStateMachine.State.DASH
	if is_dashing:
		velocity.x = _dash_dir.x * stats.dash_speed
		velocity.z = _dash_dir.z * stats.dash_speed
		_visual_rig.update_locomotion(1.4, delta, true)
	else:
		var move_vec: Vector3 = _read_move_vector()
		velocity.x = move_vec.x * speed
		velocity.z = move_vec.z * speed
		if _fsm.current == PlayerStateMachine.State.IDLE and move_vec.length_squared() > 0.01:
			_fsm.transition_to(PlayerStateMachine.State.MOVE)
		elif _fsm.current == PlayerStateMachine.State.MOVE and move_vec.length_squared() <= 0.01:
			_fsm.transition_to(PlayerStateMachine.State.IDLE)
		_visual_rig.update_locomotion(move_vec.length(), delta, false)

	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()


func _update_aim(delta: float) -> void:
	if _camera_ctrl == null or _visual_rig == null:
		return
	var cam: Camera3D = _camera_ctrl.get_camera()
	if cam == null:
		return
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = cam.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = cam.project_ray_normal(mouse_pos)
	var ground_plane := Plane(Vector3.UP, global_position.y)
	var hit: Variant = ground_plane.intersects_ray(ray_origin, ray_dir)
	if typeof(hit) != TYPE_VECTOR3:
		return
	var look_dir: Vector3 = (hit as Vector3) - global_position
	look_dir.y = 0.0
	if look_dir.length_squared() < 0.001:
		return
	_visual_rig.rotation.y = lerp_angle(_visual_rig.rotation.y, atan2(-look_dir.x, -look_dir.z), AIM_LERP_SPEED * delta)


func _resolve_ambient_temp() -> float:
	if _biome_model == null:
		return -12.0
	var zone: BiomeLayoutModel.Zone = _biome_model.get_zone_at(global_position.x, global_position.z)
	if zone != _last_zone:
		_last_zone = zone
		codex.record_zone_visit(int(zone))
		EventBus.zone_changed.emit(_biome_model.get_zone_title_key(zone))
	return _biome_model.get_ambient_temp(zone)


func _update_interaction_prompt(near_fire: bool) -> void:
	for chest: InteractableChest in _nearby_chests:
		if is_instance_valid(chest) and not chest.is_opened and chest.global_position.distance_to(global_position) <= INTERACT_RANGE:
			chest.interact_from_player(self)
			return

	for chest: InteractableChest in _nearby_chests:
		if is_instance_valid(chest) and not chest.is_opened and chest.global_position.distance_to(global_position) <= INTERACT_RANGE:
			EventBus.interaction_prompt_changed.emit(&"HUD_PROMPT_CHEST", "")
			return
	for pickup: LootPickup in _nearby_loots:
		if is_instance_valid(pickup) and pickup.global_position.distance_to(global_position) <= INTERACT_RANGE:
			EventBus.interaction_prompt_changed.emit(&"HUD_PROMPT_LOOT", pickup.get_display_name())
			return
	for npc: NpcController in _nearby_npcs:
		if is_instance_valid(npc) and npc.global_position.distance_to(global_position) <= NpcController.INTERACT_RANGE:
			EventBus.interaction_prompt_changed.emit(&"HUD_PROMPT_TALK", npc.get_display_name())
			return
	if near_fire:
		EventBus.interaction_prompt_changed.emit(&"HUD_PROMPT_CAMPFIRE", "")
	else:
		EventBus.interaction_prompt_changed.emit(&"", "")


func _find_vfx_pool() -> VfxPoolManager:
	var nodes: Array[Node] = get_tree().get_nodes_in_group(&"vfx_pool_manager")
	if nodes.is_empty():
		return null
	return nodes[0] as VfxPoolManager


func _read_move_vector() -> Vector3:
	var input_2d: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	return Vector3(input_2d.x, 0.0, input_2d.y).normalized()


func _setup_parry_shield() -> void:
	_parry_shield = ParryShieldController.new()
	_parry_shield.name = "ParryShieldController"
	if _visual_rig != null:
		_visual_rig.add_child(_parry_shield)
	else:
		add_child(_parry_shield)
