class_name ActorStatsDef
extends Resource
## Конфигурация характеристик актёра (игрока или врага) в данных (.tres).

@export var actor_id: StringName = &"default_actor"
@export var archetype_name: String = "Actor"
@export_range(1.0, 10000.0, 1.0) var max_hp: float = 150.0
@export_range(10.0, 500.0, 5.0) var max_stamina: float = 100.0
@export_range(1.0, 60.0, 1.0) var stamina_regen_per_sec: float = 22.0
@export_range(0.5, 30.0, 0.1) var move_speed: float = 7.2
@export_range(0.0, 500.0, 0.5) var attack_damage: float = 35.0
@export_range(0.5, 10.0, 0.1) var attack_range: float = 2.4
@export_range(0.05, 5.0, 0.05) var attack_cooldown: float = 0.35
@export_range(0.05, 2.0, 0.01) var dash_duration: float = 0.22
@export_range(0.1, 5.0, 0.05) var dash_cooldown: float = 0.50
@export_range(5.0, 40.0, 0.5) var dash_speed: float = 18.0
@export_range(0.0, 100.0, 1.0) var dash_stamina_cost: float = 25.0
@export_range(0.0, 2.0, 0.05) var dash_iframes: float = 0.35
@export_range(0.0, 2.0, 0.05) var post_hit_iframes: float = 0.50
@export_range(0.0, 2.0, 0.05) var stagger_duration: float = 0.40
@export_range(0.0, 20.0, 0.5) var knockback_resistance: float = 0.0
@export var body_color: Color = Color(0.32, 0.36, 0.44)
@export var eye_color: Color = Color(1.0, 0.2, 0.15)


## Проверяет инварианты конфигурации. Возвращает OK или ERR_INVALID_DATA.
func validate() -> Error:
	if actor_id == &"":
		return ERR_INVALID_DATA
	if max_hp <= 0.0 or max_stamina <= 0.0 or move_speed <= 0.0:
		return ERR_INVALID_DATA
	if attack_damage < 0.0 or attack_range <= 0.0 or attack_cooldown <= 0.0:
		return ERR_INVALID_DATA
	if dash_duration <= 0.0 or dash_speed <= 0.0:
		return ERR_INVALID_DATA
	return OK
