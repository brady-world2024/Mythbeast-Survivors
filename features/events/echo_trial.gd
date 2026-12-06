extends RefCounted
## Owns one optional elite encounter on the survival clock.

signal resolved(won: bool)

enum State { IDLE, WARNING, FIGHT }

const EliteVariantDefinition = preload("res://data/definitions/elite_variant_definition.gd")
const WaveSpawner = preload("res://features/enemies/wave_spawner.gd")
const EnemyActor = preload("res://features/enemies/enemy_actor.gd")

const WARNING_SECONDS := 0.9
const SPAWN_WINDOW := 5.9
const RETRY_INTERVAL := 0.25
const FIGHT_SECONDS := 25.0
const MIN_SURVIVAL_REMAINING := 35.0

var state := State.IDLE
var remaining := 0.0
var spawn_bounds := Rect2()

var _spawner: WaveSpawner
var _variant: EliteVariantDefinition
var _opponent: EnemyActor
var _shots: Node2D
var _random: RandomNumberGenerator
var _warning_elapsed := 0.0
var _next_spawn_attempt := 0.0


func begin(spawner: WaveSpawner, variant: EliteVariantDefinition, random: RandomNumberGenerator = null) -> bool:
	if is_active() or not is_instance_valid(spawner) or not spawner.encounter_is_live() \
		or variant == null or variant.enemy_scene == null or not variant.enemy_scene.can_instantiate():
		return false
	_spawner = spawner
	_variant = variant
	_random = random
	if _random == null:
		_random = RandomNumberGenerator.new()
		_random.randomize()
	state = State.WARNING
	remaining = WARNING_SECONDS
	_warning_elapsed = 0.0
	_next_spawn_attempt = WARNING_SECONDS
	_spawner.reserve_trial_slot(true)
	return true


func is_active() -> bool:
	return state != State.IDLE


func advance(delta: float) -> void:
	if not is_active() or delta <= 0.0:
		return
	if not is_instance_valid(_spawner) or not _spawner.encounter_is_live():
		_finish(false)
		return
	if not _spawner.can_process():
		return
	if state == State.WARNING:
		_advance_warning(delta)
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining == 0.0 or not is_instance_valid(_opponent) or _opponent.is_queued_for_deletion():
		_finish(false)


func _advance_warning(delta: float) -> void:
	_warning_elapsed += delta
	remaining = maxf(0.0, WARNING_SECONDS - _warning_elapsed)
	if _warning_elapsed >= SPAWN_WINDOW:
		_finish(false)
		return
	if _warning_elapsed < _next_spawn_attempt:
		return
	_next_spawn_attempt = _warning_elapsed + RETRY_INTERVAL
	_opponent = _spawner.spawn_trial_elite(_variant, _random, spawn_bounds)
	if _opponent == null:
		return
	_spawner.reserve_trial_slot(false)
	# Top-level shots stay in world space and are removed with this trial.
	_shots = Node2D.new()
	_shots.name = "TrialProjectiles"
	_shots.top_level = true
	_opponent.add_child(_shots)
	_opponent.projectile_parent = _shots
	_opponent.health.depleted.connect(_on_combat_defeat, CONNECT_ONE_SHOT)
	state = State.FIGHT
	remaining = FIGHT_SECONDS


func _on_combat_defeat() -> void:
	if state == State.FIGHT and remaining > 0.0:
		_finish(is_instance_valid(_spawner) and _spawner.encounter_is_live())


func _finish(won: bool) -> void:
	_close(not won)
	resolved.emit(won)


func cancel() -> void:
	if is_active():
		_close(true)


func _close(dismiss_opponent: bool) -> void:
	state = State.IDLE
	remaining = 0.0
	if is_instance_valid(_spawner):
		_spawner.reserve_trial_slot(false)
	if is_instance_valid(_shots):
		_shots.hide()
		_shots.process_mode = Node.PROCESS_MODE_DISABLED
		_shots.queue_free()
	if is_instance_valid(_opponent):
		if _opponent.health.depleted.is_connected(_on_combat_defeat):
			_opponent.health.depleted.disconnect(_on_combat_defeat)
		if dismiss_opponent and not _opponent.is_queued_for_deletion():
			_opponent.dismiss()
	_shots = null
	_opponent = null
	_spawner = null
	_variant = null
	_random = null
