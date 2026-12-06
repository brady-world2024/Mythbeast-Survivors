extends SceneTree

const SCHEDULE_PATH := "res://features/events/event_schedule.gd"
const GROVE_POOL := "res://data/events/whispering_grove.tres"
const CAVE_POOL := "res://data/events/crystal_caverns.tres"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ready := ResourceLoader.exists(SCHEDULE_PATH) and ResourceLoader.exists(GROVE_POOL) and ResourceLoader.exists(CAVE_POOL)
	_check(ready, "The event scheduler and both authored world pools must exist")
	if ready:
		_check_schedule()
	print("World events smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_schedule() -> void:
	var script := load(SCHEDULE_PATH) as Script
	var grove := load(GROVE_POOL)
	var caves := load(CAVE_POOL)
	_check(grove.weights.values() == [35, 20, 20, 25] and caves.weights.values() == [25, 30, 30, 15],
		"Each world's authored event distribution is distinct")
	var sample := _sequence(script, grove, 21)
	_check(sample == _sequence(script, grove, 21), "A fixed seed repeats the times and selected events")
	_check(sample.size() == 2 and sample[0].time >= 35.0 and sample[0].time <= 65.0
		and sample[1].time >= 95.0 and sample[1].time <= 145.0, "Each authored opportunity has one time inside its window")
	_check(sample.size() == 2 and sample[0].kind != sample[1].kind, "By default a run cannot repeat the same event type")
	var variants := {}
	var kinds := {}
	for seed_value in range(1, 41):
		var run := _sequence(script, caves, seed_value)
		for entry in run:
			kinds[entry.kind] = true
		variants[str(run)] = true
	_check(variants.size() >= 10 and kinds.size() == 4, "Different seeds vary timing and can select all four kinds")
	var broken = grove.duplicate()
	var invalid_weights: Dictionary[StringName, int] = {&"mystic_shrine": 0, &"risk_altar": -4}
	broken.weights = invalid_weights
	_check(_sequence(script, broken, 21).is_empty(), "A pool with no positive eligible weights is safely skipped")
	broken = grove.duplicate()
	var invalid_windows: Array[Vector2] = [Vector2(35, 65), Vector2(170, 200), Vector2(20, 10)]
	broken.windows = invalid_windows
	_check(_sequence(script, broken, 21).size() == 1, "Invalid windows are excluded")


func _sequence(script: Script, config: Resource, seed_value: int) -> Array[Dictionary]:
	var schedule = script.new(config, &"crystal_caverns" if config == load(CAVE_POOL) else &"whispering_grove", 180.0, seed_value)
	var result: Array[Dictionary] = []
	while schedule.has_opportunity():
		var planned: float = schedule.due_at()
		var event: Resource = schedule.pick(planned)
		if event != null:
			result.append({"time": planned, "kind": event.kind})
		schedule.finish_opportunity(event)
	return result


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(description)
