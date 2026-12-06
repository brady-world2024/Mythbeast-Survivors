extends RefCounted
## Chooses event timing and type independently from placement and other run RNG.

const EventPool = preload("res://data/definitions/event_pool.gd")
const EventDefinition = preload("res://data/definitions/event_definition.gd")

var _pool: EventPool
var _duration: float
var _random := RandomNumberGenerator.new()
var _entries: Array[EventDefinition] = []
var _windows: Array[Vector2] = []
var _due: Array[float] = []
var _picked_ids: Dictionary[StringName, int] = {}
var _picked_kinds: Dictionary[StringName, bool] = {}
var _index := 0


func _init(pool: EventPool, stage: StringName, duration: float, seed_value: int) -> void:
	_pool = pool
	_duration = duration
	if pool == null:
		return
	_random.seed = seed_value
	var seen: Dictionary[StringName, bool] = {}
	for event in pool.entries:
		if event == null or not event.is_eligible(stage) or seen.has(event.id) or int(pool.weights.get(event.id, 0)) <= 0:
			continue
		if event.kind == EventDefinition.ALTAR and (pool.trial_elite == null or pool.trial_elite.enemy_scene == null):
			continue
		seen[event.id] = true
		_entries.append(event)
	var end := -1.0
	for window in pool.windows:
		if not window.is_finite() or window.x < 0.0 or window.y < window.x or window.x <= end or window.y >= duration:
			continue
		_windows.append(window)
		_due.append(_random.randf_range(window.x, window.y))
		end = window.y


func has_opportunity() -> bool:
	return _pool != null and _index < _due.size() and _spawned_count() < _pool.maximum_events


func due_at() -> float:
	return _due[_index]


func deadline() -> float:
	return _windows[_index].y


func pick(elapsed: float) -> EventDefinition:
	if not has_opportunity() or elapsed < due_at() or elapsed > deadline():
		return null
	var eligible: Array[EventDefinition] = []
	var total := 0
	for event in _entries:
		if _picked_ids.get(event.id, 0) >= event.per_run_limit \
			or (not _pool.allow_repeat_kinds and _picked_kinds.has(event.kind)) \
			or _duration - elapsed < event.minimum_time_left:
			continue
		eligible.append(event)
		total += _pool.weights[event.id]
	if total <= 0:
		return null
	var choice := _random.randi_range(1, total)
	for event in eligible:
		choice -= _pool.weights[event.id]
		if choice <= 0:
			return event
	return null


func finish_opportunity(spawned: EventDefinition = null) -> void:
	_index += 1
	if spawned != null:
		_picked_ids[spawned.id] = _picked_ids.get(spawned.id, 0) + 1
		_picked_kinds[spawned.kind] = true


func _spawned_count() -> int:
	var count := 0
	for value: int in _picked_ids.values():
		count += value
	return count
