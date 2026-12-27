extends CharacterBody2D

const CharacterDefinition = preload("res://data/definitions/character_definition.gd")
const CharacterTalent = preload("res://features/player/talents/character_talent.gd")
const Health = preload("res://features/combat/health.gd")
const RunAbilities = preload("res://features/abilities/run_abilities.gd")
const RunEventEffects = preload("res://features/player/run_event_effects.gd")
const CombatSilhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")

@export var definition: CharacterDefinition

@onready var health: Health = $Health
@onready var basic_attack: Node2D = $BasicAttack
@onready var abilities: RunAbilities = %Abilities

var move_direction := Vector2.ZERO
var event_effects: RunEventEffects

var _visual: Node
var _talent: CharacterTalent
var _bonus_health := 0
var _initial_magic_multiplier := 1.0
var _permanent_speed_multiplier := 1.0
var _invulnerability_remaining := 0.0
var _body_art: Sprite2D
var _last_speed_ratio := 0.0


func configure_run(character: CharacterDefinition, bonus_health: int = 0,
		magic_multiplier: float = 1.0, speed_multiplier: float = 1.0) -> bool:
	if is_inside_tree() or character == null or not character.validation_error().is_empty():
		return false
	definition = character
	_bonus_health = bonus_health
	_initial_magic_multiplier = magic_multiplier
	_permanent_speed_multiplier = speed_multiplier
	return true


func _ready() -> void:
	var issue := "Player requires a character definition." if definition == null else definition.validation_error()
	if not issue.is_empty():
		push_error(issue)
		stop_run()
		set_physics_process(false)
		return
	initialize_run_bonuses(_bonus_health, _initial_magic_multiplier, _permanent_speed_multiplier)
	if not abilities.initialize_loadout(definition.starting_abilities):
		stop_run()
		set_physics_process(false)
		return
	event_effects = RunEventEffects.new(health, abilities)
	add_child(event_effects)
	_visual = definition.visual_scene.instantiate()
	$VisualAnchor.add_child(_visual)
	_body_art = _visual.get_node("Body") as Sprite2D
	CombatSilhouette.warm_catalog()
	CombatSilhouette.bind(self, _body_art)
	add_to_group(&"player_hurtboxes")
	_visual.call(&"use_combat_pose")
	abilities.effect_cast.connect(play_cast)
	health.damaged.connect(_on_damaged)
	health.depleted.connect(_on_depleted)
	if definition.talent_script != null:
		_talent = definition.talent_script.new() as CharacterTalent
		_talent.configure(health, abilities, basic_attack, definition.talent_values)
		_talent.name = "CharacterTalent"
		add_child(_talent)


func stop_run() -> void:
	CombatSilhouette.unbind(self)
	if is_in_group(&"player_hurtboxes"):
		remove_from_group(&"player_hurtboxes")
	basic_attack.set_physics_process(false)
	if event_effects != null:
		event_effects.stop()
	if is_instance_valid(_talent):
		_talent.stop()
		_talent.queue_free()
		_talent = null
	abilities.stop()


func receive_damage(amount: int, context: Dictionary = {}) -> bool:
	if amount <= 0 or not health.is_alive():
		health.reject_damage(amount, &"dead" if not health.is_alive() else &"no_damage", context)
		return false
	if context.get("contact_confirmed", true) == false:
		health.reject_damage(amount, &"miss", context)
		return false
	if _invulnerability_remaining > 0.0:
		health.reject_damage(amount, &"invulnerable", context)
		return false
	var damage := abilities.damage_after_guard(amount)
	if damage < amount:
		abilities.play_guard_block()
	var hit := context.duplicate()
	hit["requested_damage"] = amount
	if damage > 0:
		_invulnerability_remaining = definition.damage_invulnerability
		_update_protection()
	return health.damage(damage, hit).accepted


func _update_protection() -> void:
	if _visual.has_method(&"set_protection"):
		_visual.call(&"set_protection", _invulnerability_remaining / maxf(definition.damage_invulnerability, 0.001))


func show_hazard_contact(first: Vector3, second: Vector3) -> void:
	if is_instance_valid(_visual) and _visual.has_method(&"set_danger"):
		_visual.call(&"set_danger", first, second)


func effective_move_speed() -> float:
	var event_bonus := event_effects.movement_bonus if event_effects != null else 0.0
	return abilities.movement_speed(definition.move_speed * _permanent_speed_multiplier, event_bonus)


func initialize_run_bonuses(bonus_hp: int, magic_multiplier: float, speed_multiplier: float) -> void:
	_permanent_speed_multiplier = speed_multiplier if is_finite(speed_multiplier) and speed_multiplier > 0.0 else 1.0
	health.configure(definition.max_health + maxi(0, bonus_hp))
	abilities.set_magic_multiplier(magic_multiplier)


func play_cast() -> void:
	if is_instance_valid(_visual) and _visual.has_method(&"play_cast"):
		_visual.call(&"play_cast")


func play_result(victory: bool) -> void:
	var pose := &"play_victory" if victory else &"play_defeat"
	if is_instance_valid(_visual) and _visual.has_method(pose):
		_visual.call(pose)


func _physics_process(delta: float) -> void:
	if not health.is_alive():
		return
	if _invulnerability_remaining > 0.0:
		_invulnerability_remaining = move_toward(_invulnerability_remaining, 0.0, delta)
		_update_protection()
	var direction := move_direction.limit_length()
	var speed := effective_move_speed()
	velocity = direction * speed
	var previous := CombatSilhouette.capture_pose(_body_art)
	_visual.call(&"set_motion", direction, _last_speed_ratio)
	_visual.call(&"advance_pose", delta)
	CombatSilhouette.retain_clear_pose(self, _body_art, previous)
	CombatSilhouette.move_actor(self, delta)
	_last_speed_ratio = minf(1.0, CombatSilhouette.real_velocity(self, delta).length() / maxf(1.0, speed))


func _on_damaged(_amount: int) -> void:
	if _visual.has_method(&"play_hit"):
		_visual.call(&"play_hit")


func _on_depleted() -> void:
	stop_run()
	move_direction = Vector2.ZERO
	velocity = Vector2.ZERO
