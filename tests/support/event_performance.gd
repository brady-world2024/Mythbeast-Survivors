extends SceneTree
## Measures real rendered event load. Tests stage time and seed so each sample is repeatable.

const Grove := preload("res://features/levels/whispering_grove/whispering_grove.tscn")
const Caverns := preload("res://features/levels/crystal_caverns/crystal_caverns.tscn")
const Roster := preload("res://data/character_roster.gd")
const Schedule := preload("res://features/events/event_schedule.gd")
const Director := preload("res://features/events/event_director.gd")
const Definition := preload("res://data/definitions/event_definition.gd")
const Timeline := preload("res://features/levels/run_timeline.gd")
const Trial := preload("res://features/events/echo_trial.gd")
const Player := preload("res://features/player/player.gd")
const SAMPLE_SIZE := 150
const HEROES := [&"aster", &"bram", &"lumi"]

var _arena: Node2D
var _player: Player
var _director: Director
var _timeline: Timeline
var _transitions := 0
var _claims := 0
var _expiries := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var key := String(OS.get_cmdline_user_args()[0]).to_upper() if not OS.get_cmdline_user_args().is_empty() else ""
	if key not in ["A", "B", "C", "D", "E", "F", "G", "H"]:
		quit(2)
		return
	if not await _prepare(key):
		push_error("Could not prepare event profile %s." % key)
		quit(2)
		return

	var samples: Array[float] = []
	var actor_peak := 0
	var marker_peak := 0
	var projectile_peak := 0
	var node_peak := 0
	var physics_peak := 0.0
	var draw_peak := 0
	var hazard_peak := 0
	var picker_frames := 0
	for frame in SAMPLE_SIZE:
		var start := Time.get_ticks_usec()
		if frame == 38 and key in ["C", "E"]:
			_press_choice("%EventPicker" if key == "C" else "%TreasurePicker", &"swift_winds" if key == "C" else &"")
		if key == "H" and frame in [0, 26, 52, 78, 104, 130]:
			var slot := _transitions
			_switch_stage(slot % 2 == 1, HEROES[floori(slot / 2.0)])
			_set_test_event(Definition.SPIRIT, Vector2(0.08, 0.27))
			_transitions += 1
		if key == "H" and frame % 26 >= 16 and _director.get_child_count() == 1:
			if _transitions % 2 == 1:
				_player.global_position = (_director.get_child(0) as Node2D).global_position
				if bool(_arena.call("_request_event")):
					_claims += 1
			else:
				_director.set("_expires", _timeline.elapsed)
				_expiries += 1
		await process_frame
		samples.append(float(Time.get_ticks_usec() - start) * 0.001)
		actor_peak = maxi(actor_peak, get_nodes_in_group(&"combat_enemies").size())
		marker_peak = maxi(marker_peak, _director.get_child_count())
		projectile_peak = maxi(projectile_peak, get_nodes_in_group(&"arcane_bolts").size()
			+ get_nodes_in_group(&"thorn_projectiles").size() + get_nodes_in_group(&"enemy_projectiles").size())
		node_peak = maxi(node_peak, get_node_count())
		physics_peak = maxf(physics_peak, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		draw_peak = maxi(draw_peak, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		if paused:
			picker_frames += 1
		var field := _arena.get_node_or_null("World/HazardField")
		if field != null:
			var pulses := 0
			for hazard in field.get_children():
				pulses += int(hazard.call("occupies_pulse_slot"))
			hazard_peak = maxi(hazard_peak, pulses)
	var average: float = samples.reduce(func(total: float, duration: float) -> float: return total + duration, 0.0) / SAMPLE_SIZE
	samples.sort()
	print("Event profile scenario=", key, " frames=", SAMPLE_SIZE, " fps=", 1000.0 / average,
		" p95_ms=", samples[floori(SAMPLE_SIZE * 0.95)], " max_ms=", samples.back(),
		" physics_peak_ms=", physics_peak, " actors=", actor_peak, " markers=", marker_peak,
		" peak_projectiles=", projectile_peak, " nodes=", node_peak, " draw_calls=", draw_peak,
		" active_hazards=", hazard_peak, " picker_frames=", picker_frames, " switches=", _transitions,
		" claims=", _claims, " expiries=", _expiries,
		" static_mib=", Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	quit()


func _prepare(key: String) -> bool:
	_switch_stage(key == "G", &"aster")
	await _ticks(36)
	if key in ["A", "H"]:
		return true
	var kind := StringName({
		"B": Definition.SHRINE, "C": Definition.SHRINE, "D": Definition.ALTAR, "E": Definition.CACHE,
		"F": Definition.SPIRIT, "G": Definition.CACHE,
	}.get(key, &""))
	_set_test_event(kind, Vector2(12.0, 15.0))
	_timeline.advance(12.0 - _timeline.elapsed)
	for frame in 260:
		if _director.get_child_count() == 1:
			break
		await physics_frame
	if _director.get_child_count() != 1:
		return false
	if key == "G":
		var field := _arena.get_node("World/HazardField")
		for hazard in field.get_children():
			hazard.set("_remaining", 0.15)
		return field.get_child_count() > 0
	if key == "B":
		return true
	var marker := _director.get_child(0) as Node2D
	_player.global_position = marker.global_position
	await _ticks(3)
	if not bool(_arena.call("_request_event")):
		return false
	await _ticks(3)
	if key == "D":
		_press_choice("%EventPicker", &"accept_trial")
		for frame in 220:
			var trial := _director.get("_trial") as Trial
			if trial.state == Trial.State.FIGHT:
				return true
			await physics_frame
		return false
	if key == "F":
		return _player.event_effects.spirit_remaining > 0.0
	return paused


func _set_test_event(kind: StringName, window: Vector2) -> void:
	var config = _arena.get("definition").event_pool.duplicate()
	var windows: Array[Vector2] = [window]
	var weights: Dictionary[StringName, int] = {kind: 100}
	config.weights = weights
	config.windows = windows
	_director.set("_schedule", Schedule.new(config, _arena.get("definition").id, 180.0, 11))


func _switch_stage(cave: bool, hero_id: StringName) -> void:
	paused = false
	if _arena != null:
		root.remove_child(_arena)
		_arena.queue_free()
	_arena = (Caverns if cave else Grove).instantiate() as Node2D
	_arena.set("event_seed", 11)
	_player = _arena.get_node("%Player") as Player
	_player.configure_run(Roster.new().find(hero_id))
	root.add_child(_arena)
	_player.health.configure(2000)
	_timeline = _arena.get_node("%RunTimeline") as Timeline
	_director = _arena.get_node("World/EventDirector") as Director


func _press_choice(path: NodePath, id: StringName) -> void:
	var picker := _arena.get_node(path)
	var offered: Array = picker.get("_offered_ids")
	var index := offered.find(id) if not id.is_empty() else 0
	if index < 0 or index >= offered.size():
		return
	var button := picker.get_node("%%Choice%d" % (index + 1)) as Button
	button.pressed.emit()


func _ticks(count: int) -> void:
	for frame in count:
		await physics_frame
