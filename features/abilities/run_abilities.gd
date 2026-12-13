extends Node2D
## The hero's ability ranks, derived stats, and automatic effects for this run.

signal effect_cast

const AbilityCatalog = preload("res://data/ability_catalog.gd")
const AbilityDefinition = preload("res://data/definitions/ability_definition.gd")
const EvolutionDefinition = preload("res://data/definitions/evolution_definition.gd")
const AbilityEffect = preload("res://features/abilities/ability_effect.gd")
const WeaponDefinition = preload("res://data/definitions/weapon_definition.gd")
const Health = preload("res://features/combat/health.gd")
const Targets = preload("res://features/combat/combat_targets.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const Feedback = preload("res://features/presentation/feedback.gd")

const BOLT_TEMPLATE: WeaponDefinition = preload("res://data/weapons/arcane_bolt.tres")
const ARCANE_BOLT := &"arcane_bolt"
const CHAIN_LIGHTNING := &"chain_lightning"
const FLAME_AURA := &"flame_aura"
const FROST_TOUCH := &"frost_touch"
const SWIFT_STEPS := &"swift_steps"
const IRON_GUARD := &"iron_guard"
const ENEMIES := &"combat_enemies"
const CHAIN_DURATION := 0.24
const GAIN_DURATION := 0.55
const AURA_PULSE_DURATION := 0.27
const SHIELD_DURATION := 0.24
const RETALIATION_PULSE_DURATION := 0.32

@export var catalog: Array[AbilityDefinition] = AbilityCatalog.DEFINITIONS.duplicate()
@export_range(1, 99) var base_ability_capacity := AbilityCatalog.BASE_CAPACITY
@export_range(0, 99) var evolution_capacity := 2
@export var evolution_catalog: Array[EvolutionDefinition] = [
	preload("res://data/evolutions/frozen_storm.tres"),
	preload("res://data/evolutions/inferno_barrier.tres"),
]

@onready var _hero: CharacterBody2D = get_parent()
@onready var _health: Health = _hero.get_node("Health")

var bolt: WeaponDefinition
var projectile_parent: Node2D:
	set(parent):
		projectile_parent = parent
		for effect in _effects.values():
			effect.projectile_parent = parent

var _definitions: Dictionary[StringName, AbilityDefinition] = {}
var _ranks: Dictionary[StringName, int] = {}
var _evolutions: Dictionary[StringName, EvolutionDefinition] = {}
var _effects: Dictionary[StringName, AbilityEffect] = {}
var _stopped := false
var _loadout_initialized := false
var _magic_multiplier := 1.0
var _run_magic_bonuses: Dictionary[StringName, float] = {}
var _run_magic_multiplier := 1.0
var _run_guard_bonuses: Dictionary[StringName, float] = {}
var _aura_cooldown := 0.0
var _aura_pulse := 0.0
var _retaliation_cooldown := 0.0
var _retaliation_pulse := 0.0
var _chain_points := PackedVector2Array()
var _chain_remaining := 0.0
var _gain_color := Color.WHITE
var _gain_remaining := 0.0
var _shield_remaining := 0.0
var _wind := Vector2.ZERO


func _ready() -> void:
	for definition in catalog:
		if definition == null or definition.id == &"" or _definitions.has(definition.id):
			continue
		_definitions[definition.id] = definition
	_health.depleted.connect(stop)
	_health.damaged.connect(_retaliate)
	_update_processing()


func initialize_loadout(loadout: Dictionary[StringName, int]) -> bool:
	if _loadout_initialized or not is_active():
		return false
	var issue := AbilityCatalog.loadout_error(loadout, base_ability_capacity, catalog)
	if not issue.is_empty():
		push_error(issue)
		return false
	_loadout_initialized = true
	_ranks.assign(loadout)
	for id in _ranks:
		_sync_effect(_definitions[id])
	_refresh_bolt()
	_update_processing()
	return true


func set_magic_multiplier(multiplier: float) -> void:
	_magic_multiplier = multiplier if is_finite(multiplier) and multiplier > 0.0 else 1.0
	_refresh_bolt()


func definition_for(id: StringName) -> AbilityDefinition:
	return _definitions.get(id)


func effect_for(id: StringName) -> AbilityEffect:
	return _effects.get(id)


func rank_of(id: StringName) -> int:
	return _ranks.get(id, 0)


func can_upgrade(id: StringName) -> bool:
	var definition := definition_for(id)
	if not is_active() or definition == null or not definition.available:
		return false
	if not definition.required_ability.is_empty() and rank_of(definition.required_ability) == 0:
		return false
	var rank := rank_of(id)
	return rank < _max_rank(definition) and (rank > 0 or _owned_count() < base_ability_capacity)


func apply_upgrade(id: StringName) -> bool:
	if not can_upgrade(id):
		return false
	_ranks[id] = rank_of(id) + 1
	_sync_effect(definition_for(id))
	match id:
		ARCANE_BOLT:
			_refresh_bolt()
		SWIFT_STEPS:
			_show_gain(Color("83d88b"))
		IRON_GUARD:
			_show_gain(Color("f5c471"))
	_update_processing()
	queue_redraw()
	return true


func roll_choices(rng: RandomNumberGenerator, count: int = 3) -> Array[AbilityDefinition]:
	return _sample_choices(_base_choices(), rng, count)


func roll_upgrade_choices(rng: RandomNumberGenerator, count: int = 3) -> Array[AbilityDefinition]:
	var choices := _base_choices()
	var seen: Dictionary[StringName, bool] = {}
	for evolution in evolution_catalog:
		if _can_evolve(evolution) and not seen.has(evolution.id):
			choices.append(evolution)
			seen[evolution.id] = true
	return _sample_choices(choices, rng, count)


func can_evolve(id: StringName) -> bool:
	return _can_evolve(_evolution_definition(id))


func has_evolution(id: StringName) -> bool:
	return _evolutions.has(id)


func apply_evolution(id: StringName) -> bool:
	var evolution := _evolution_definition(id)
	if not _can_evolve(evolution):
		return false
	_evolutions[id] = evolution
	_show_gain(Color("#f5c471"))
	_update_processing()
	queue_redraw()
	return true


func _evolution_definition(id: StringName) -> EvolutionDefinition:
	for evolution in evolution_catalog:
		if evolution != null and evolution.id == id:
			return evolution
	return null


func _evolution_for(ability_id: StringName) -> EvolutionDefinition:
	for evolution in _evolutions.values():
		if evolution.enhanced_ability == ability_id:
			return evolution
	return null


func _can_evolve(evolution: EvolutionDefinition) -> bool:
	if not is_active() or evolution == null or not evolution.available or evolution.id == &"" \
			or evolution.prerequisites.is_empty() or _definitions.has(evolution.id) \
			or not _definitions.has(evolution.enhanced_ability) or _evolutions.size() >= evolution_capacity \
			or has_evolution(evolution.id) or _evolution_for(evolution.enhanced_ability) != null:
		return false
	for required_id in evolution.prerequisites:
		if rank_of(required_id) < maxi(1, int(evolution.prerequisites[required_id])):
			return false
	return true


func _base_choices() -> Array[AbilityDefinition]:
	var choices: Array[AbilityDefinition] = []
	for definition: AbilityDefinition in _definitions.values():
		if can_upgrade(definition.id):
			choices.append(definition)
	return choices


func _sample_choices(choices: Array[AbilityDefinition], rng: RandomNumberGenerator, count: int) -> Array[AbilityDefinition]:
	choices.sort_custom(func(left: AbilityDefinition, right: AbilityDefinition) -> bool:
		return String(left.id) < String(right.id)
	)
	var offer_count := clampi(count, 0, choices.size())
	for index in range(offer_count):
		var pick := rng.randi_range(index, choices.size() - 1)
		var original := choices[index]
		choices[index] = choices[pick]
		choices[pick] = original
	choices.resize(offer_count)
	return choices


func is_active() -> bool:
	return not _stopped and _health.is_alive()


func magic_damage(base_damage: float) -> int:
	return maxi(0, roundi(base_damage * _magic_multiplier * _run_magic_multiplier))


func set_run_magic_bonus(source: StringName, bonus: float) -> bool:
	if not is_active() or source.is_empty() or not is_finite(bonus) or bonus < 0.0:
		return false
	if bonus == 0.0:
		_run_magic_bonuses.erase(source)
	else:
		_run_magic_bonuses[source] = bonus
	_run_magic_multiplier = 1.0
	for value in _run_magic_bonuses.values():
		_run_magic_multiplier += value
	_refresh_bolt()
	return true


func clear_transient_effects() -> void:
	for effect in _effects.values():
		effect.clear_transient()
	_clear_effects()


func stop() -> void:
	if _stopped:
		return
	_stopped = true
	_run_magic_bonuses.clear()
	_run_magic_multiplier = 1.0
	_run_guard_bonuses.clear()
	_refresh_bolt()
	clear_transient_effects()
	for effect in _effects.values():
		effect.hide()
		effect.set_physics_process(false)
		effect.queue_free()
	_effects.clear()
	_evolutions.clear()


func movement_speed(base_speed: float, event_bonus: float = 0.0) -> float:
	return base_speed * (1.0 + _value(SWIFT_STEPS, "bonus_percent") * 0.01 + event_bonus)


func play_stat_gain(color: Color) -> void:
	_show_gain(color)
	_update_processing()
	queue_redraw()


func set_run_guard_bonus(source: StringName, bonus_percent: float) -> bool:
	if source.is_empty() or not is_finite(bonus_percent) or bonus_percent < 0.0:
		return false
	if bonus_percent == 0.0:
		_run_guard_bonuses.erase(source)
	elif is_active():
		_run_guard_bonuses[source] = bonus_percent
	else:
		return false
	return true


func damage_after_guard(incoming: int) -> int:
	if incoming <= 0:
		return 0
	var total_percent := _value(IRON_GUARD, "reduction_percent")
	for bonus_percent in _run_guard_bonuses.values():
		total_percent += bonus_percent
	var limit := clampf(_limit(IRON_GUARD, "reduction_cap_percent", 40.0), 0.0, 100.0)
	var reduction := clampf(total_percent, 0.0, limit) * 0.01
	var blocked := incoming if reduction >= 1.0 else roundi(float(incoming) * reduction)
	return maxi(1, incoming - blocked)


func play_guard_block() -> void:
	_shield_remaining = SHIELD_DURATION
	Feedback.sound(self, &"guard")
	_update_processing()
	queue_redraw()


func on_bolt_hit(enemy: Node2D, origin: Vector2, bolt_damage: int) -> void:
	if not is_active():
		return
	if _apply_frost(enemy):
		Feedback.sound(self, &"frost")
	if rank_of(CHAIN_LIGHTNING) > 0:
		_chain(origin, enemy, bolt_damage)


func _physics_process(delta: float) -> void:
	var had_accent := _chain_remaining > 0.0 or _gain_remaining > 0.0 \
		or _shield_remaining > 0.0 or _aura_pulse > 0.0 or _retaliation_pulse > 0.0
	var previous_wind := _wind
	_chain_remaining = move_toward(_chain_remaining, 0.0, delta)
	_gain_remaining = move_toward(_gain_remaining, 0.0, delta)
	_shield_remaining = move_toward(_shield_remaining, 0.0, delta)
	_aura_pulse = move_toward(_aura_pulse, 0.0, delta)
	_retaliation_cooldown = move_toward(_retaliation_cooldown, 0.0, delta)
	_retaliation_pulse = move_toward(_retaliation_pulse, 0.0, delta)
	if _show_wind():
		_wind = _wind.move_toward((_hero.velocity / 240.0).limit_length(), delta * 10.0)
	if rank_of(FLAME_AURA) > 0:
		_aura_cooldown = move_toward(_aura_cooldown, 0.0, delta)
		if _aura_cooldown == 0.0:
			_pulse_aura()
	_update_processing()
	if had_accent or _aura_pulse > 0.0 or previous_wind != _wind:
		queue_redraw()


func _refresh_bolt() -> void:
	if rank_of(ARCANE_BOLT) == 0:
		bolt = null
		return
	bolt = BOLT_TEMPLATE.duplicate() as WeaponDefinition
	bolt.damage = maxi(1, magic_damage(BOLT_TEMPLATE.damage + _value(ARCANE_BOLT, "damage_bonus")))
	var floor_interval := minf(BOLT_TEMPLATE.attack_interval, _limit(ARCANE_BOLT, "minimum_interval", 0.25))
	var cooldown_scale := 1.0 - _value(ARCANE_BOLT, "cooldown_percent") * 0.01
	bolt.attack_interval = maxf(floor_interval, BOLT_TEMPLATE.attack_interval * cooldown_scale)


func _apply_frost(enemy: Node2D) -> bool:
	if rank_of(FROST_TOUCH) == 0 or Targets.living_health(enemy) == null or not enemy.has_method(&"apply_slow"):
		return false
	var slow := _value(FROST_TOUCH, "slow_percent") * 0.01
	var duration := _value(FROST_TOUCH, "duration")
	var minimum_speed := _limit(FROST_TOUCH, "minimum_speed_percent", 40.0) * 0.01
	enemy.call(&"apply_slow", slow, duration, minimum_speed)
	return true


func _chain(origin: Vector2, first_enemy: Node2D, bolt_damage: int) -> void:
	var candidates := get_tree().get_nodes_in_group(ENEMIES)
	var visited: Array[Node2D] = [first_enemy]
	var points := PackedVector2Array([origin])
	var evolution := _evolution_for(CHAIN_LIGHTNING)
	var bonus := evolution.damage_multiplier if evolution != null else 1.0
	var damage := maxi(1, roundi(float(bolt_damage) * _value(CHAIN_LIGHTNING, "damage_percent") * 0.01 * bonus))
	var radius := _value(CHAIN_LIGHTNING, "range")
	for jump in range(roundi(_value(CHAIN_LIGHTNING, "targets"))):
		var enemy := Targets.nearest(candidates, points[-1], radius, visited)
		if enemy == null:
			break
		visited.append(enemy)
		points.append(enemy.global_position)
		Targets.living_health(enemy).damage(damage)
		if evolution != null and evolution.slow_chain_targets:
			_apply_frost(enemy)
	if points.size() > 1:
		_chain_points = points
		_chain_remaining = CHAIN_DURATION
		Feedback.sound(self, &"chain")
		_update_processing()
		queue_redraw()


func _pulse_aura() -> void:
	_aura_cooldown = maxf(0.05, _value(FLAME_AURA, "interval", 1.0))
	_aura_pulse = AURA_PULSE_DURATION
	var evolution := _evolution_for(FLAME_AURA)
	var damage_scale := evolution.damage_multiplier if evolution != null else 1.0
	var radius := _aura_radius(evolution)
	var damage := magic_damage(_value(FLAME_AURA, "damage") * damage_scale)
	if Targets.damage_area(get_tree().get_nodes_in_group(ENEMIES), global_position, radius, damage, self) > 0:
		Feedback.sound(self, &"flame")


func _retaliate(_applied_damage: int) -> void:
	if not is_active() or get_tree().paused or _retaliation_cooldown > 0.0:
		return
	var evolution := _evolution_for(FLAME_AURA)
	if evolution == null or evolution.retaliation_damage <= 0.0:
		return
	_retaliation_cooldown = maxf(0.05, evolution.retaliation_interval)
	_retaliation_pulse = RETALIATION_PULSE_DURATION
	var damage := magic_damage(evolution.retaliation_damage)
	if Targets.damage_area(get_tree().get_nodes_in_group(ENEMIES), global_position, evolution.retaliation_radius, damage, self) > 0:
		Feedback.sound(self, &"flame")
	queue_redraw()


func _aura_radius(evolution: EvolutionDefinition) -> float:
	var scale_factor := evolution.radius_multiplier if evolution != null else 1.0
	return _value(FLAME_AURA, "radius") * scale_factor


func _show_gain(color: Color) -> void:
	_gain_color = color
	_gain_remaining = GAIN_DURATION


func _clear_effects() -> void:
	_chain_points.clear()
	_chain_remaining = 0.0
	_gain_remaining = 0.0
	_shield_remaining = 0.0
	_wind = Vector2.ZERO
	_aura_pulse = 0.0
	_retaliation_pulse = 0.0
	_update_processing()
	queue_redraw()


func _update_processing() -> void:
	set_physics_process(
		is_active() and (rank_of(FLAME_AURA) > 0 or _chain_remaining > 0.0
			or _gain_remaining > 0.0 or _shield_remaining > 0.0 or _show_wind())
	)


func _show_wind() -> bool:
	return not Comfort.reduced_effects and rank_of(SWIFT_STEPS) > 0


func _owned_count() -> int:
	var count := 0
	for rank in _ranks.values():
		if rank > 0:
			count += 1
	return count


func _sync_effect(definition: AbilityDefinition) -> void:
	if _stopped or definition.effect_script == null:
		return
	var effect := _effects.get(definition.id) as AbilityEffect
	if effect == null:
		effect = definition.effect_script.new() as AbilityEffect
		if effect == null:
			push_error("Ability effect must extend AbilityEffect: %s" % definition.id)
			return
		effect.name = String(definition.id).to_pascal_case()
		effect.configure(definition, _health, magic_damage)
		effect.cast.connect(effect_cast.emit)
		effect.projectile_parent = projectile_parent
		_effects[definition.id] = effect
		add_child(effect)
	effect.set_rank(rank_of(definition.id))


func _max_rank(definition: AbilityDefinition) -> int:
	return mini(definition.max_rank, definition.rank_values.size())


func _value(id: StringName, property: String, fallback: float = 0.0) -> float:
	var definition := definition_for(id)
	return definition.value_at(rank_of(id), property, fallback) if definition != null else fallback


func _limit(id: StringName, property: String, fallback: float) -> float:
	var definition := definition_for(id)
	return float(definition.limits.get(property, fallback)) if definition != null else fallback


func _draw() -> void:
	if _health == null or not is_active():
		return
	if rank_of(FLAME_AURA) > 0:
		_draw_aura()
	if _chain_remaining > 0.0:
		_draw_chain()
	if _gain_remaining > 0.0:
		_draw_gain()
	if _shield_remaining > 0.0:
		_draw_shield()
	if _show_wind() and _wind.length_squared() > 0.02:
		_draw_wind()


func _draw_aura() -> void:
	var evolution := _evolution_for(FLAME_AURA)
	var radius := _aura_radius(evolution)
	var pulse := _aura_pulse / AURA_PULSE_DURATION
	draw_arc(Vector2.ZERO, radius - 1.0, 0.0, TAU, 48, Color(1.0, 0.85, 0.43, 0.37 + 0.4 * pulse), 2.0, true)
	if evolution != null:
		draw_arc(Vector2.ZERO, radius - 7.0, 0.0, TAU, 48, Color(1.0, 0.76, 0.40, 0.55), 2.5, true)
		if _retaliation_pulse > 0.0:
			var fade := _retaliation_pulse / RETALIATION_PULSE_DURATION
			var wave_radius := lerpf(evolution.retaliation_radius, 26.0, fade)
			draw_arc(Vector2.ZERO, wave_radius, 0.0, TAU, 36, Color(1.0, 0.80, 0.45, fade), 5.0, true)
	if Comfort.reduced_effects:
		return
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 0.53, 0.22, 0.18 + 0.33 * pulse), 6.0, true)
	for index in range(8):
		var radial := Vector2.from_angle(index * TAU / 8.0)
		var spot := radial * (radius - 4.0)
		draw_line(spot - radial * (6.0 + pulse * 6.0), spot, Color(1.0, 0.64, 0.29, 0.43 + 0.33 * pulse), 3.0, true)
		draw_circle(spot, 2.5 + pulse, Color(1.0, 0.84, 0.53, 0.52 + 0.42 * pulse), true, -1.0, true)


func _draw_chain() -> void:
	var frozen := _evolution_for(CHAIN_LIGHTNING) != null
	var arc_color := Color("#a8edff") if frozen else Color("#c9e0ff")
	var fade := _chain_remaining / CHAIN_DURATION
	for index in range(_chain_points.size() - 1):
		var start := to_local(_chain_points[index]) + Vector2(0.0, -28.0)
		var end := to_local(_chain_points[index + 1]) + Vector2(0.0, -28.0)
		var offset := (end - start).normalized().orthogonal() * 7.0
		var path := PackedVector2Array([start, start.lerp(end, 0.3) + offset, start.lerp(end, 0.65) - offset, end])
		if not Comfort.reduced_effects:
			draw_polyline(path, Color(0.44, 0.47, 1.0, 0.34 * fade), 8.0, true)
			draw_line(end - Vector2(0, 8), end + Vector2(0, 8), Color(0.82, 0.9, 1.0, fade), 2.0, true)
		draw_polyline(path, Color(arc_color, fade), 3.3, true)
		if frozen:
			for ray in range(3):
				var sliver := Vector2.from_angle(float(ray) * PI / 3.0) * 9.0
				draw_line(end - sliver, end + sliver, Color(arc_color, fade), 2.0, true)
		draw_circle(end, 6.0 * fade, Color(0.8, 0.9, 1.0, fade), true, -1.0, true)


func _draw_gain() -> void:
	var fade := _gain_remaining / GAIN_DURATION
	var radius := lerpf(64.0, 28.0, fade)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(_gain_color, 0.7 * fade), 3.2, true)
	if Comfort.reduced_effects:
		return
	for index in range(6):
		var spot := Vector2.from_angle(index * TAU / 6.0) * radius + Vector2(0.0, -16.0)
		draw_circle(spot, 3.8 * fade, Color(_gain_color, fade), true, -1.0, true)


func _draw_shield() -> void:
	var fade := _shield_remaining / SHIELD_DURATION
	var origin := Vector2(0, -28)
	var shield := PackedVector2Array([Vector2(-32, -22), Vector2(0, -33), Vector2(32, -22),
		Vector2(27, 13), Vector2(0, 29), Vector2(-27, 13), Vector2(-32, -22)])
	for index in shield.size():
		shield[index] = origin + shield[index] * (1.0 + 0.12 * (1.0 - fade))
	draw_polyline(shield, Color(1.0, 0.84, 0.51, fade * 0.8), 3.0, true)


func _draw_wind() -> void:
	var trail := -_wind.normalized()
	var side := trail.orthogonal()
	for index: float in [-1.0, 1.0]:
		var anchor := trail * 18.0 + side * index * 13.0
		draw_line(anchor, anchor + trail * 23.0, Color(0.68, 0.94, 0.66, _wind.length() * 0.63), 3.0, true)
