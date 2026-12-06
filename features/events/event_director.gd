extends Node2D
## Survival-clock scheduler and single-owner interaction state for a run.

signal prompt_changed(display_name: String)
signal notice(message: String)
signal trial_time_changed(seconds: float)
signal reward_earned(kind: StringName)

const English = preload("res://data/localization/english.gd")
const EventDefinition = preload("res://data/definitions/event_definition.gd")
const EventSchedule = preload("res://features/events/event_schedule.gd")
const EventPlacement = preload("res://features/events/event_placement.gd")
const EventMarker = preload("res://features/events/event_marker.gd")
const EchoTrial = preload("res://features/events/echo_trial.gd")
const LevelDefinition = preload("res://data/definitions/level_definition.gd")
const Player = preload("res://features/player/player.gd")
const WaveSpawner = preload("res://features/enemies/wave_spawner.gd")
const HazardField = preload("res://features/levels/hazards/hazard_field.gd")
const TimedHazard = preload("res://features/levels/hazards/timed_hazard.gd")
const MAX_PLACEMENT_ATTEMPTS := 6
const PLACEMENT_RETRY := 1.25

var spawned := 0
var discovered := 0
var activated := 0
var completed := 0
var challenges_won := 0
var last_skip_reason: StringName

var _level: LevelDefinition
var _hero: Player
var _spawner: WaveSpawner
var _hazard_field: HazardField
var _play_area: Callable
var _reserved_spots: Callable
var _schedule: EventSchedule
var _placement := EventPlacement.new()
var _position_random := RandomNumberGenerator.new()
var _trial_random := RandomNumberGenerator.new()
var _trial: EchoTrial
var _current: EventDefinition
var _pending_spawn: EventDefinition
var _marker: EventMarker
var _marker_bounds := Rect2()
var _review_marker_site := false
var _elapsed := 0.0
var _expires := 0.0
var _next_attempt := 0.0
var _placement_attempts := 0
var _serial := 0
var _reserved_id := 0
var _seen := false
var _path_clear := false
var _prompt_name := ""
var _running := false


func start(level: LevelDefinition, player: Player, spawner: WaveSpawner, hazard_field: HazardField,
		play_area: Callable, reserved_spots: Callable, seed_value: int) -> void:
	_level = level
	_hero = player
	_spawner = spawner
	_hazard_field = hazard_field
	if _hazard_field != null:
		_hazard_field.layout_changed.connect(_on_hazard_layout_changed)
	_play_area = play_area
	_reserved_spots = reserved_spots
	_schedule = EventSchedule.new(level.event_pool, level.id, level.survival_duration, seed_value)
	_position_random.seed = seed_value ^ 0x389532e1
	_trial_random.seed = seed_value ^ 0x8bc71d23
	_trial = EchoTrial.new()
	_trial.resolved.connect(_trial_resolved)
	_running = true


func advance(delta: float, elapsed: float) -> void:
	if not _running or get_tree().paused:
		return
	_elapsed = elapsed
	if _trial.is_active():
		_trial.spawn_bounds = _play_area.call()
		_trial.advance(delta)
		if _trial.is_active():
			trial_time_changed.emit(_trial.remaining if _trial.state == EchoTrial.State.FIGHT else -1.0)
	if _current != null:
		if _reserved_id == 0 and (_elapsed >= _expires or _time_left() < _current.minimum_time_left):
			_remove_marker()
		elif _reserved_id == 0:
			_refresh_marker()
	if _current == null and not _trial.is_active():
		_try_spawn()


func reserve_interaction() -> int:
	if _reserved_id != 0 or not _can_interact() or get_tree().paused:
		return 0
	_serial += 1
	_reserved_id = _serial
	activated += 1
	_set_prompt("")
	return _reserved_id


func kind_for_reservation(ticket: int) -> StringName:
	return _current.kind if ticket > 0 and ticket == _reserved_id and _can_interact() else &""


func release_interaction(ticket: int) -> void:
	if ticket == _reserved_id:
		_reserved_id = 0


func complete_interaction(ticket: int) -> bool:
	var kind := kind_for_reservation(ticket)
	if kind.is_empty():
		return false
	if kind == EventDefinition.ALTAR:
		if _time_left() < EchoTrial.MIN_SURVIVAL_REMAINING or not _trial.begin(_spawner, _level.event_pool.trial_elite, _trial_random):
			release_interaction(ticket)
			return false
		_remove_marker()
		notice.emit(English.TRIAL_PREPARE)
	else:
		completed += 1
		_remove_marker()
		if kind == EventDefinition.CACHE:
			reward_earned.emit(kind)
	return true


func stop() -> void:
	_running = false
	_remove_marker()
	_pending_spawn = null
	if is_instance_valid(_trial):
		_trial.cancel()
	trial_time_changed.emit(-1.0)


func _can_interact() -> bool:
	return _running and _current != null and is_instance_valid(_marker) and _hero.health.is_alive() \
		and _seen and _path_clear and not _review_marker_site and _elapsed < _expires \
		and _time_left() >= _current.minimum_time_left \
		and _marker.global_position.distance_squared_to(_hero.global_position) <= _current.interaction_radius * _current.interaction_radius


func _time_left() -> float:
	return _level.survival_duration - _elapsed


func _refresh_marker() -> void:
	var bounds: Rect2 = _play_area.call()
	if _review_marker_site or not bounds.is_equal_approx(_marker_bounds):
		_review_marker_site = false
		_marker_bounds = bounds
		if not _placement.visible_sites(bounds).has_point(_marker.global_position) \
			or not _placement.has_hazard_clearance(_marker.global_position, _live_hazards()):
			var spot := _find_site()
			if not spot.is_finite():
				last_skip_reason = &"layout_changed"
				_remove_marker()
				return
			_marker.global_position = spot
	var distance := _marker.global_position.distance_squared_to(_hero.global_position)
	if not _seen and distance <= _current.discovery_radius * _current.discovery_radius:
		_seen = true
		discovered += 1
		_marker.set_discovered(true)
	_path_clear = distance <= _current.interaction_radius * _current.interaction_radius \
		and _placement.has_clear_route(_hero, _marker.global_position)
	_set_prompt(_current.display_name if _can_interact() else "")


func _try_spawn() -> void:
	if not _schedule.has_opportunity() or _elapsed < maxf(_schedule.due_at(), _next_attempt):
		return
	if _elapsed > _schedule.deadline():
		_finish_opportunity(&"window_elapsed")
		return
	if _pending_spawn == null:
		_pending_spawn = _schedule.pick(_elapsed)
		if _pending_spawn == null:
			_finish_opportunity(&"no_eligible_event")
			return
	if _time_left() < _pending_spawn.minimum_time_left:
		_finish_opportunity(&"not_enough_survival_time")
		return
	var spot := _find_site()
	if not spot.is_finite():
		_placement_attempts += 1
		if _placement_attempts >= MAX_PLACEMENT_ATTEMPTS:
			_finish_opportunity(&"no_safe_site")
		else:
			_next_attempt = _elapsed + PLACEMENT_RETRY
		return
	var prop := _pending_spawn.world_scene.instantiate()
	_marker = prop as EventMarker
	if _marker == null:
		prop.free()
		_finish_opportunity(&"invalid_marker")
		return
	_current = _pending_spawn
	_marker.configure(_current.kind, _level.world_id)
	_marker.position = to_local(spot)
	add_child(_marker)
	_marker_bounds = _play_area.call()
	_review_marker_site = false
	spawned += 1
	_expires = _elapsed + _current.lifetime
	_schedule.finish_opportunity(_current)
	_pending_spawn = null
	_placement_attempts = 0
	notice.emit(English.EVENT_DISCOVERY)
	_refresh_marker()


func _find_site() -> Vector2:
	var occupied: Array[Vector2] = _reserved_spots.call()
	for chest: Node2D in get_tree().get_nodes_in_group(&"treasure_chests"):
		if not chest.is_queued_for_deletion():
			occupied.append(chest.global_position)
	return _placement.find_site(_hero, _play_area.call(), occupied, _live_hazards(), _position_random)


func _live_hazards() -> Array[TimedHazard]:
	var hazards: Array[TimedHazard] = []
	if is_instance_valid(_hazard_field):
		hazards.assign(_hazard_field.get_children())
	return hazards


func _on_hazard_layout_changed() -> void:
	if _current != null and _reserved_id == 0:
		_review_marker_site = true


func _finish_opportunity(reason: StringName) -> void:
	last_skip_reason = reason
	_schedule.finish_opportunity()
	_pending_spawn = null
	_placement_attempts = 0
	_next_attempt = 0.0


func _remove_marker() -> void:
	if is_instance_valid(_marker):
		remove_child(_marker)
		_marker.queue_free()
	_marker = null
	_current = null
	_seen = false
	_path_clear = false
	_review_marker_site = false
	_reserved_id = 0
	_set_prompt("")


func _set_prompt(value: String) -> void:
	if value != _prompt_name:
		_prompt_name = value
		prompt_changed.emit(value)


func _trial_resolved(won: bool) -> void:
	trial_time_changed.emit(-1.0)
	if not _running or not _hero.health.is_alive():
		return
	if won:
		completed += 1
		challenges_won += 1
		reward_earned.emit(EventDefinition.ALTAR)
	notice.emit(English.TRIAL_SUCCESS if won else English.TRIAL_FAILED)
