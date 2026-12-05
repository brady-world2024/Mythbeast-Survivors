extends SceneTree

const ARENA := preload("res://features/levels/whispering_grove/whispering_grove.tscn")
const EMERALD := preload("res://data/elites/emerald_slime.tres")
const PLAYER := preload("res://features/player/player.tscn")
const XP_GEM := preload("res://features/progression/xp_gem.tscn")
const AppFixture := preload("res://tests/support/app_fixture.gd")
const ProgressionService := preload("res://core/persistence/progression_service.gd")
const CHESTS := &"treasure_chests"
const ENEMIES := &"combat_enemies"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena := ARENA.instantiate()
	root.add_child(arena)
	var player := arena.get_node("%Player") as Node2D
	player.get_node("BasicAttack").set_physics_process(false)
	var timeline := arena.get_node("%RunTimeline")
	timeline.call("advance", 45.0)
	await _ticks(4)
	var emerald := _elite(&"emerald_slime")
	if _check(emerald != null, "The chest fixture reaches an active Emerald Slime encounter"):
		var health := emerald.get_node("Health")
		health.call("damage", 1000)
		health.call("damage", 1000)
		var chests := get_nodes_in_group(CHESTS)
		if _check(chests.size() == 1, "A real elite death creates exactly one chest"):
			var chest := chests[0] as Node2D
			var collected: Array[bool] = []
			chest.connect("collected", func(): collected.append(true))
			await _ticks(3)
			_check(collected.is_empty(), "A distant player cannot pick up a chest")
			player.global_position = chest.global_position
			_add_overlapping_level_gem(arena, player)
			await _ticks(4)
			_check(collected.size() == 1 and get_nodes_in_group(CHESTS).is_empty(),
				"One physics step registers both overlapping pickups and consumes the chest once")
			await _check_modal_order(arena, timeline)

	paused = false
	arena.queue_free()
	await process_frame
	await _check_chest_visibility()
	await _check_reward_effects()
	print("Treasure chest smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_chest_visibility() -> void:
	var portrait := SubViewport.new()
	portrait.size = Vector2i(540, 1200)
	root.add_child(portrait)
	var arena := ARENA.instantiate()
	portrait.add_child(arena)
	await process_frame
	await process_frame
	var bounds: Rect2 = arena.get("_field_bounds")
	var layer := arena.get_node("%Chests") as Node2D
	var movement_area := arena.get_node("%HUD/%MovementArea") as Control
	for screen_y in [19.0, 166.0]:
		arena.elite_defeated.emit(EMERALD, Vector2(bounds.get_center().x, bounds.position.y + screen_y))
	if _check(layer.get_child_count() == 2, "Elite drops near the north wall and under the HUD both create chests"):
		for chest: Node2D in layer.get_children():
			_check(_chest_is_visible(chest, movement_area), "The closed chest artwork stays below the HUD on a tall viewport")
		portrait.size = Vector2i(540, 960)
		await process_frame
		await process_frame
		for chest: Node2D in layer.get_children():
			_check(_chest_is_visible(chest, movement_area), "Resizing to 9:16 keeps the existing chest artwork below the HUD")
	portrait.queue_free()
	await process_frame


func _chest_is_visible(chest: Node2D, movement_area: Control) -> bool:
	var center := chest.get_global_transform_with_canvas().origin
	# The closed chest's lid and upper sparkles reach higher than its ground footprint.
	var artwork := Rect2(center + Vector2(-21.0, -36.0), Vector2(42.0, 47.0))
	return movement_area.get_global_rect().encloses(artwork)


func _add_overlapping_level_gem(arena: Node, player: Node2D) -> void:
	var layer := arena.get_node("%Rewards") as Node2D
	var gem := XP_GEM.instantiate()
	gem.position = layer.to_local(player.global_position)
	gem.setup(player, 20)
	gem.collected.connect(arena._collect_xp.bind(gem), CONNECT_ONE_SHOT)
	layer.add_child(gem)
	# Bypass the attraction-area activation delay so both pickups tick together.
	gem.set_physics_process(true)


func _check_reward_effects() -> void:
	var path := "res://features/progression/treasure_rewards.gd"
	if not _check(ResourceLoader.exists(path), "A run-owned reward service applies chest selections"):
		return
	var script := load(path) as Script
	var treasure: RefCounted = script.new()
	var player := PLAYER.instantiate()
	root.add_child(player)
	var abilities := player.get_node("%Abilities")
	var health := player.get_node("Health")
	var rng := RandomNumberGenerator.new()
	rng.seed = 194
	var full_health: Array = treasure.call("roll", player, rng, 4)
	_check(full_health.size() == 3 and not _option(full_health, &"healing_dew").size(),
		"Full health excludes Healing Dew and the remaining categories are distinct")
	health.call("damage", 6)
	var wounded: Array = treasure.call("roll", player, rng, 4)
	_check(wounded.size() == 4 and treasure.call("apply", player, _option(wounded, &"healing_dew"))
		and health.get("current") == health.get("maximum"), "Healing Dew restores missing health with no overheal")
	var boost := _option(wounded, &"ability_boost")
	var id := StringName(boost.get("ability_id", &""))
	var rank := int(abilities.call("rank_of", id))
	_check(treasure.call("apply", player, boost) and abilities.call("rank_of", id) == rank + 1
		and not treasure.call("apply", player, boost), "A disclosed Ability Boost grants only its offered next rank")
	var surge := _option(wounded, &"arcane_surge")
	_check(treasure.call("apply", player, surge) and abilities.call("magic_damage", 100.0) == 112
		and treasure.call("apply", player, surge) and abilities.call("magic_damage", 100.0) == 124
		and not treasure.call("apply", player, surge), "Arcane Surge adds twelve percent per stack and caps at two")
	var save_path := AppFixture.isolated_path()
	var service := ProgressionService.new(save_path)
	var run: Dictionary = service.begin_run(&"whispering_grove", &"normal")
	_check(treasure.call("apply", player, _option(wounded, &"star_essence_cache")) and service.balance() == 0
		and treasure.get("pending_essence") == 10, "Star Essence remains in the run ledger during combat")
	var result: Dictionary = service.call("settle", run.run_id, false, 0, 1, 20.0, treasure.get("pending_essence"))
	_check(result.status == &"ok" and result.earned == 10 and result.chest_essence == 10
		and service.call("settle", run.run_id, false, 0, 1, 20.0, 10).status == &"duplicate",
		"Confirmed chest essence settles once even on an early defeat")
	abilities.call("stop")
	_check(abilities.call("magic_damage", 100.0) == 100, "Run-only magic modifiers clear when combat stops")
	player.queue_free()
	await process_frame


func _check_modal_order(arena: Node, timeline: Node) -> void:
	var upgrade := arena.get_node("%UpgradePicker") as Control
	var treasure := arena.get_node_or_null("%TreasurePicker") as Control
	if not _check(is_instance_valid(treasure), "The arena owns a dedicated treasure selection"):
		return
	_check(paused and upgrade.visible and not treasure.visible,
		"Level-up has priority over a chest collected in the same frame")
	var elapsed: float = timeline.get("elapsed")
	_press_option(upgrade, 0)
	await _ticks(4)
	_check(paused and not upgrade.visible and treasure.visible and timeline.get("elapsed") == elapsed,
		"Reward choices keep the active clock paused and only one picker visible")
	var offered: Array = treasure.get("_offered_ids")
	var cache := offered.find(&"star_essence_cache")
	if _check(cache >= 0, "A full-health hero is offered the cache among three valid rewards"):
		_press_option(treasure, cache)
		_press_option(treasure, cache)
		await _ticks(4)
		var rewards: RefCounted = arena.get("_treasure_rewards")
		_check(not paused and not treasure.visible and rewards.get("pending_essence") == 10,
			"Two presses grant one cache then resume the world")


func _press_option(picker: Control, index: int) -> void:
	var button := picker.get_node("%%Choice%d" % (index + 1)) as Button
	button.pressed.emit()


func _option(choices: Array, id: StringName) -> Dictionary:
	for choice: Dictionary in choices:
		if choice.id == id:
			return choice
	return {}


func _elite(id: StringName) -> Node2D:
	for enemy in get_nodes_in_group(ENEMIES):
		var variant := enemy.get("elite") as Resource
		if variant != null and variant.id == id:
			return enemy as Node2D
	return null


func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
