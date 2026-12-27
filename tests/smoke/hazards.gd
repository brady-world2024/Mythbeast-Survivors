extends SceneTree

const PLAYER := preload("res://features/player/player.tscn")
const SLIME := preload("res://features/enemies/forest_slime.tscn")
const TimedHazard = preload("res://features/levels/hazards/timed_hazard.gd")
const Player = preload("res://features/player/player.gd")
const FIELD_PATH := "res://features/levels/hazards/hazard_field.gd"
const CONFIG_PATH := "res://data/hazards/resonance_crystals.tres"
const BOUNDS := Rect2(-480, -340, 960, 680)
const IDLE := 0
const WARNING := 1
const RECOVERY := 2

var _checks := 0
var _failures := 0
var _field_script: Script
var _config: Resource


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if _check(ResourceLoader.exists(FIELD_PATH), "The reusable hazard field exists") and \
			_check(ResourceLoader.exists(CONFIG_PATH), "The Caverns provides authored Resonance Crystal content"):
		_field_script = load(FIELD_PATH) as Script
		_config = load(CONFIG_PATH) as Resource
		_check(_config.get("minimum_interval") == 18.0 and _config.get("maximum_interval") == 24.0 \
				and _config.get("warning_duration") == 0.9 and _config.get("radius") == 85.0 \
				and _config.get("damage") == 8 and _config.get("recovery_duration") == 1.2,
				"Caverns hazard radius, timing, and damage follow the authored M11 values")
		await _test_damage()
		await _test_warning_contact()
		await _test_lifecycle()
		await _test_safe_layout()
	print("Hazard smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_damage() -> void:
	var player := _make_player()
	var config := _fast_config([Vector2(0.5, 0.05)])
	var field := _make_field(player, config)
	await _ticks(2)
	if not _check(field.get_child_count() == 1, "One safe position instantiates one crystal"):
		field.free()
		player.free()
		return
	var crystal := field.get_child(0) as Node2D
	_check(crystal.get_node("Visual").get_script() != null, "The crystal scene provides its warning and pulse presentation")
	var enemy := SLIME.instantiate() as Node2D
	enemy.position = crystal.position
	root.add_child(enemy)
	var health := player.get_node("Health")
	var enemy_health := enemy.get_node("Health")
	var initial_enemy_hp: int = enemy_health.current
	var pulse_hits: Array[bool] = []
	crystal.connect("pulsed", func(hit: bool): pulse_hits.append(hit))

	_check(crystal.get("state") == IDLE and health.current == 100, "Sleeping crystals are harmless")
	await _advance_until(crystal, WARNING)
	_check(crystal.get("state") == WARNING and health.current == 100, "The warning begins before damage")
	player.position = crystal.position + Vector2(84.9, 0.0)
	await _ticks(1)
	var body := player.get("_body_art") as Sprite2D
	_check(body.material is ShaderMaterial and crystal.get_node("Visual").z_index < 0,
		"The live danger touches the hero's edge while the ring stays behind the face")
	paused = true
	await _ticks(32)
	paused = false
	_check(crystal.get("state") == WARNING and health.current == 100 and pulse_hits.is_empty(),
		"An active warning does not progress during any scene-tree pause")
	await _advance_until(crystal, RECOVERY)
	_check(crystal.get("state") == RECOVERY and health.current == 92 and pulse_hits == [true],
		"The full marked area hits the player once at the end of the warning")
	_check(enemy_health.current == initial_enemy_hp, "An environmental pulse cannot damage an enemy")
	await _ticks(8)
	_check(health.current == 92 and pulse_hits.size() == 1, "Recovery does not apply damage every frame")

	player.position = crystal.position + Vector2(145.0, 0.0)
	await _advance_until(crystal, WARNING)
	await _ticks(2)
	_check(body.material == null, "A clear hero has no lingering danger edge")
	await _advance_until(crystal, RECOVERY)
	_check(health.current == 92 and pulse_hits == [true, false],
		"A second pulse repeats and a player with the full silhouette outside the ring remains safe")
	field.free()
	enemy.free()
	player.free()


func _test_warning_contact() -> void:
	var player := _make_player() as Player
	var clear_player := _make_player() as Player
	clear_player.position = Vector2(-190, 0.0)
	player.set_physics_process(false)
	clear_player.set_physics_process(false)
	var crystal := _config.hazard_scene.instantiate() as TimedHazard
	crystal.configure(_config, 0.0)
	root.add_child(crystal)
	var random := RandomNumberGenerator.new()
	crystal.advance(0.0, true, player, random)
	player.move_direction = Vector2.DOWN
	var step := 1.0 / 60.0
	for frame in 53:
		player._physics_process(step)
		crystal.advance(step, true, player, random)
	var feet_are_clear := player.global_position.y > crystal.definition.radius
	_check(crystal.state == WARNING and feet_are_clear and player.health.current == 100,
		"Moving down at full speed from the center clears the feet before the pulse")
	if _check(crystal.has_method(&"warning_contact"), "The warning exposes the current exact visible contact"):
		var contact: Vector2 = crystal.call("warning_contact")
		_check(contact.is_finite() and contact.distance_to(crystal.position) < crystal.definition.radius,
			"A hero's overlapping head keeps the danger accent active after the feet are clear")
		crystal.advance(0.0, true, clear_player, random)
		contact = crystal.call("warning_contact")
		_check(not contact.is_finite(), "Clearing the actual silhouette removes the danger accent")
	player._physics_process(step)
	crystal.advance(step + 0.0001, true, player, random)
	_check(crystal.state == RECOVERY and player.health.current == 92,
		"The authored pulse still hits the visible overlapping head exactly once")
	crystal.free()
	player.free()
	clear_player.free()


func _test_lifecycle() -> void:
	var player := _make_player()
	var config := _fast_config([Vector2(0.05, 0.05), Vector2(0.9, 0.05), Vector2(0.85, 0.9)])
	var field := _make_field(player, config)
	await _ticks(2)
	var warned: Array[int] = []
	for child in field.get_children():
		child.connect("warning_started", func(): warned.append(1))
	await _ticks(58)
	var peak := 0
	for frame in 72:
		var current := 0
		for child in field.get_children():
			if child.get("state") != IDLE:
				current += 1
		peak = maxi(current, peak)
		await physics_frame
	_check(field.get_child_count() == 3 and peak == 2 and warned.size() >= 3,
		"Three independent crystal timers respect the two-pulse cap and can all activate")
	field.call("stop")
	_check(field.get_child_count() == 0, "Protected boss entry synchronously removes active warnings")
	await _ticks(40)
	_check(player.get_node("Health").current == 100, "A cancelled warning cannot resolve in the boss encounter")

	field.call("start", player, [config], BOUNDS, 92)
	await _ticks(2)
	_check(field.get_child_count() == 3 and field.get_child(0).get("state") == IDLE,
		"A fresh run creates freshly idle crystals")
	player.get_node("Health").call("damage", 1000)
	await _ticks(3)
	_check(field.get_child_count() == 0, "Player death stops and clears the hazard field")
	field.free()
	player.free()


func _test_safe_layout() -> void:
	var player := _make_player()
	var config := _fast_config([Vector2(0.5, 0.5), Vector2(0.03, 0.1), Vector2(0.1, 0.1)])
	var field := _make_field(player, config)
	await _ticks(2)
	if _check(field.get_child_count() == 1, "Spawn coverage and overlapping warnings are excluded at placement"):
		var crystal := field.get_child(0) as Node2D
		_check(BOUNDS.grow(-85.0).has_point(crystal.global_position) \
				and crystal.global_position.distance_to(player.global_position) > 85.0,
				"A complete visible warning fits away from the player start")
	field.call("set_safe_bounds", Rect2(-60, -60, 120, 120))
	_check(field.get_child_count() == 0, "A smaller viewport cancels placements that cannot be shown safely")
	field.call("set_safe_bounds", BOUNDS)
	await _ticks(2)
	_check(field.get_child_count() == 1, "A larger viewport restores valid sleeping placements")
	var blocker := StaticBody2D.new()
	var area := BOUNDS.grow(-89.0)
	blocker.position = area.position + Vector2(0.03, 0.1) * area.size
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 35.0
	shape.shape = circle
	blocker.add_child(shape)
	root.add_child(blocker)
	await _ticks(2)

	field.call("start", player, [config], BOUNDS, 92)
	await _ticks(2)
	_check(field.get_child_count() == 0, "Layer-one cavern obstacles cannot hide a crystal warning")
	blocker.free()
	field.free()
	player.free()
	await process_frame


func _fast_config(points: Array[Vector2]) -> Resource:
	var config := _config.duplicate()
	config.set("placements", points)
	config.set("minimum_interval", 0.65)
	config.set("maximum_interval", 0.65)
	config.set("warning_duration", 0.2)
	config.set("recovery_duration", 0.2)
	return config


func _make_player() -> Node2D:
	var player := PLAYER.instantiate() as Node2D
	root.add_child(player)
	player.get_node("BasicAttack").set_physics_process(false)
	return player


func _make_field(player: Node2D, config: Resource) -> Node:
	var field := _field_script.new() as Node
	root.add_child(field)
	field.call("start", player, [config], BOUNDS, 92)
	return field


func _advance_until(crystal: Node, state: int) -> void:
	for frame in 90:
		if crystal.get("state") == state:
			return
		await physics_frame


func _ticks(steps: int) -> void:
	for frame in steps:
		await physics_frame


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
