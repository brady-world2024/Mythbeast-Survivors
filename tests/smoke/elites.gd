extends SceneTree

const SLIME := preload("res://features/enemies/forest_slime.tscn")
const FANG := preload("res://features/enemies/swift_fangling.tscn")
const ARENA := preload("res://features/levels/whispering_grove/whispering_grove.tscn")
const PLAYER := preload("res://features/player/player.tscn")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var enemy := SLIME.instantiate()
	if _check(enemy.has_method("configure_elite"), "Existing enemy scenes accept an elite variant"):
		var variant_script := load("res://data/definitions/elite_variant_definition.gd") as Script
		var variant: Resource = variant_script.new()
		variant.set("health_multiplier", 3.0)
		variant.set("damage_multiplier", 1.3)
		variant.set("speed_multiplier", 0.9)
		variant.set("xp_multiplier", 3.0)
		enemy.call("configure_spawn", 1.25, 1.05, 1.2)
		enemy.call("configure_elite", variant)
		root.add_child(enemy)
		_check(enemy.get_node("Health").get("maximum") == 113 and enemy.call("xp_reward") == 15,
			"Elite health and XP round once from their original data")
		_check(is_equal_approx(enemy.call("effective_move_speed"), 75.6) and enemy.call("contact_damage") == 12,
			"Elite and Hard speed and damage combine once")
		_check(enemy.get("definition").max_health == 30 and enemy.get("definition").xp_reward == 5,
			"The shared base enemy resource is unchanged")
		enemy.free()
		await _test_emerald()
		await _test_royal()
		await _test_schedule()
	else:
		enemy.free()
	print("Elite smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_emerald() -> void:
	var path := "res://data/elites/emerald_slime.tres"
	if not _check(ResourceLoader.exists(path), "Emerald Slime has an authored variant"):
		return
	var variant := load(path) as Resource
	var player := PLAYER.instantiate() as CharacterBody2D
	var slime := SLIME.instantiate() as CharacterBody2D
	slime.position = Vector2(38, 0)
	slime.set("target", player)
	slime.call("configure_elite", variant)
	root.add_child(player)
	root.add_child(slime)
	var health := player.get_node("Health")
	for frame in 5:
		await physics_frame
	_check(health.get("current") == 100 and float(slime.get("_contact_windup")) > 0.0,
		"Emerald warns before its stronger attack")
	player.position = Vector2(-150, 0)
	for frame in 22:
		await physics_frame
	_check(health.get("current") == 100, "Leaving Emerald's contact range cancels its strike")
	player.position = slime.position - Vector2(38, 0)
	for frame in 24:
		await physics_frame
	_check(health.get("current") == 90 and slime.call("xp_reward") == 15,
		"Remaining in the warning allows the ten damage strike and its XP remains configured")
	slime.queue_free()
	player.queue_free()


func _test_royal() -> void:
	var path := "res://data/elites/royal_fangling.tres"
	if not _check(ResourceLoader.exists(path), "Royal Fangling has an authored variant"):
		return
	var variant := load(path) as Resource
	var player := PLAYER.instantiate() as CharacterBody2D
	var fang := FANG.instantiate() as CharacterBody2D
	fang.position = Vector2(-115, 0)
	fang.set("target", player)
	fang.call("configure_elite", variant)
	root.add_child(player)
	root.add_child(fang)
	_check(fang.get_node("Health").get("maximum") == 50 and fang.call("xp_reward") == 21
		and is_equal_approx(fang.call("effective_move_speed"), 154.0) and fang.call("contact_damage") == 8,
		"Royal's modifiers match the authored Normal encounter")
	fang.set("_lunge_cooldown", 0.0)
	for frame in 38:
		await physics_frame
	_check(fang.get("_stage") == 1 and fang.position.is_equal_approx(Vector2(-115, 0)),
		"Royal uses a longer stationary lunge telegraph")
	player.position = Vector2(0, 102)
	for frame in 23:
		await physics_frame
	_check(absf(fang.position.y) < 0.1 and player.get_node("Health").get("current") == 100,
		"An off-line dodge avoids Royal's committed directional lunge")
	fang.queue_free()
	player.queue_free()


func _test_schedule() -> void:
	var arena := ARENA.instantiate()
	if not _check(arena.has_signal("elite_defeated"), "The real arena provides one combat defeat event for elite rewards"):
		arena.free()
		return
	root.add_child(arena)
	var timeline := arena.get_node("%RunTimeline")
	var player := arena.get_node("%Player")
	player.get_node("BasicAttack").set_physics_process(false)
	var defeats: Array[StringName] = []
	arena.connect("elite_defeated", func(variant: Resource, _where: Vector2): defeats.append(variant.get("id")))
	timeline.call("advance", 44.9)
	paused = true
	for frame in 15:
		await physics_frame
	_check(_living_elites().is_empty(), "Pause cannot advance past the first elite's scheduled time")
	paused = false
	for frame in 14:
		await physics_frame
	var active := _living_elites()
	if not _check(active.size() == 1 and active[0].get("elite").id == &"emerald_slime",
			"Emerald enters after 45 active seconds"):
		arena.queue_free()
		return
	var emerald := active[0]
	_check(emerald.global_position.distance_to(player.global_position) >= 130.0,
		"The elite uses the ordinary safe spawn distance")
	timeline.call("advance", 125.1 - float(timeline.get("elapsed")))
	for frame in 4:
		await physics_frame
	_check(_living_elites().size() == 1, "The second encounter waits while the active elite slot is full")
	emerald.get_node("Health").call("damage", 1000)
	emerald.get_node("Health").call("damage", 1000)
	for frame in 20:
		await physics_frame
	active = _living_elites()
	_check(defeats == [&"emerald_slime"] and int(timeline.get("elites_defeated")) == 1,
		"Real elite death records exactly one reward event")
	_check(active.size() == 1 and active[0].get("elite").id == &"royal_fangling",
		"Royal uses the released slot during the bounded deferral")
	timeline.call("advance", 180.0 - float(timeline.get("elapsed")))
	for frame in 5:
		await physics_frame
	_check(_living_elites().is_empty() and defeats == [&"emerald_slime"],
		"Boss introduction removes surviving elites without granting rewards")
	arena.queue_free()


func _living_elites() -> Array[CharacterBody2D]:
	var result: Array[CharacterBody2D] = []
	for candidate in get_nodes_in_group(&"combat_enemies"):
		var actor := candidate as CharacterBody2D
		if actor != null and "elite" in actor and actor.get("elite") != null:
			result.append(actor)
	return result


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
