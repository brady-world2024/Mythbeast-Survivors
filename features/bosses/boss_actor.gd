extends CharacterBody2D
## Combat lifetime shared by independently authored guardian encounters.

signal defeated
signal phase_changed(phase: int)
signal presentation_cue(cue: StringName)

const BossDefinition = preload("res://data/definitions/boss_definition.gd")
const Health = preload("res://features/combat/health.gd")
const Player = preload("res://features/player/player.gd")
const SlowStatus = preload("res://features/combat/slow_status.gd")
const BodySilhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")

const WORLD_LAYER := 1
const PLAYER_LAYER := 2
const ENEMY_LAYER := 4
const COMBAT_TARGETS := &"combat_enemies"

@export var definition: BossDefinition

@onready var health: Health = $Health
@onready var _footprint: CircleShape2D = $Footprint.shape
@onready var _visual: Node2D = $Visual
@onready var _body: Sprite2D = $Visual/Body

var spawn_radius: float:
	get:
		return ($Footprint.shape as CircleShape2D).radius

var health_bar_tint: Color:
	get:
		return definition.health_bar_tint

var phase := 1

var _target: Player
var _slow := SlowStatus.new()
var _arena_bounds := Rect2()
var _combat_active := false
var _stopped := false
var _defeat_emitted := false
var _run_health_multiplier := 1.0
var _run_damage_multiplier := 1.0


func configure_difficulty(hp_multiplier: float, damage_multiplier: float) -> void:
	_run_health_multiplier = hp_multiplier
	_run_damage_multiplier = damage_multiplier


func configure_arena(bounds: Rect2) -> void:
	_arena_bounds = bounds


func _ready() -> void:
	health.configure(roundi(definition.max_health * _run_health_multiplier))
	health.changed.connect(_on_health_changed)
	health.damaged.connect(_on_damaged)
	health.depleted.connect(_on_depleted)
	set_physics_process(false)


func start(player: Player) -> void:
	if _combat_active or _stopped or not health.is_alive() or not is_instance_valid(player) or not player.health.is_alive():
		return
	_target = player
	_combat_active = true
	collision_layer = ENEMY_LAYER
	collision_mask = WORLD_LAYER
	BodySilhouette.bind(self, _body)
	add_to_group(COMBAT_TARGETS)
	_begin_combat()
	set_physics_process(true)


func stop_combat() -> void:
	if _stopped:
		return
	_stopped = true
	_combat_active = false
	velocity = Vector2.ZERO
	if is_in_group(COMBAT_TARGETS):
		remove_from_group(COMBAT_TARGETS)
	BodySilhouette.unbind(self)
	collision_layer = 0
	collision_mask = 0
	_slow.clear()
	set_physics_process(false)
	_clear_attack()
	_update_body_tint()


func effective_move_speed() -> float:
	var speed := definition.phase_two_speed_multiplier if phase == 2 else 1.0
	return definition.move_speed * speed * _slow.multiplier


func apply_slow(ratio: float, duration: float, minimum_speed_ratio: float = 0.4) -> void:
	if not _combat_active:
		return
	_slow.apply(ratio, duration, minimum_speed_ratio)
	_update_body_tint()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target) or not _target.health.is_alive():
		stop_combat()
		return
	if _slow.tick(delta):
		_update_body_tint()
	_step_combat(delta)


func _scaled_damage(amount: int) -> int:
	return roundi(amount * _run_damage_multiplier)


func _damage_target(amount: int, context: Dictionary = {}) -> bool:
	return _target.receive_damage(_scaled_damage(amount), context)


func _on_health_changed(current: int, maximum: int) -> void:
	if not _combat_active or phase != 1 or current <= 0 or float(current) > maximum * definition.phase_threshold:
		return
	phase = 2
	_clear_attack()
	_begin_phase_two()
	_update_body_tint()
	presentation_cue.emit(&"boss_phase")
	phase_changed.emit(phase)


func _on_depleted() -> void:
	if not _combat_active:
		return
	stop_combat()
	_begin_defeat()


func _finish_defeat() -> void:
	if _defeat_emitted:
		return
	_defeat_emitted = true
	defeated.emit()
	queue_free()


func _begin_combat() -> void:
	pass


func _step_combat(_delta: float) -> void:
	pass


func _clear_attack() -> void:
	pass


func _begin_phase_two() -> void:
	pass


func _update_body_tint() -> void:
	pass


func _on_damaged(_amount: int) -> void:
	pass


func _begin_defeat() -> void:
	_finish_defeat()
