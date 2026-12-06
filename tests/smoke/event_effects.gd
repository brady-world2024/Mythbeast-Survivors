extends SceneTree

const Player = preload("res://features/player/player.gd")
const Roster = preload("res://data/character_roster.gd")
const Rewards = preload("res://features/progression/treasure_rewards.gd")
const PLAYER := preload("res://features/player/player.tscn")
const XP_GEM := preload("res://features/progression/xp_gem.tscn")
const ASTER := &"aster"
const BRAM := &"bram"
const LUMI := &"lumi"
const ASTRAL := &"astral_might"
const WINDS := &"swift_winds"
const BLOOM := &"vital_bloom"

var _world: Node2D
var _player: Player
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_build(ASTER)
	if _check(_player.get_node_or_null("RunEventEffects") != null, "The shared Player owns run-only event effects"):
		_shrine()
		await _swift_winds()
		await _wandering_spirit()
		_build(ASTER)
		_check(is_equal_approx(_player.effective_move_speed(), _player.definition.move_speed)
			and _effects().get("attraction_multiplier") == 1.0 and _offered(ASTRAL),
			"A new player starts with fresh effect state")
	print("Event effect smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _shrine() -> void:
	_check(_offered(ASTRAL) and _offered(WINDS) and not _offered(BLOOM),
		"Healing is hidden when full health and the other blessings are available")
	var basic_damage := _player.abilities.bolt.damage
	_player.initialize_run_bonuses(10, 1.2, 1.0)
	_check(_apply(ASTRAL) and _player.abilities.bolt.damage == roundi(basic_damage * 1.2 * 1.12),
		"Aster's actual Arcane Bolt uses Astral Might and the permanent magic bonus")
	var rewards := Rewards.new()
	_check(rewards.apply(_player, {"id": Rewards.ARCANE_SURGE}) and _player.abilities.magic_damage(100.0) == 149,
		"Arcane Surge and Astral Might add together before the permanent multiplier")
	_check(_apply(ASTRAL) and _player.abilities.magic_damage(100.0) == 163
		and not _apply(ASTRAL) and not _offered(ASTRAL),
		"Two Astral Might stacks are usable and a third is neither offered nor applied")
	_player.health.damage(55)
	_check(_offered(BLOOM) and _apply(BLOOM) and _player.health.current == 83,
		"Vital Bloom restores 25 percent of maximum HP using the player's health component")
	_player.health.heal(1000)
	_player.health.damage(9)
	_check(_apply(BLOOM) and _player.health.current == 110 and not _apply(BLOOM) and not _offered(BLOOM),
		"Vital Bloom clamps healing and rejects a stale full-health choice")
	_player.health.damage(1000)
	_check(not _apply(BLOOM) and not _apply(ASTRAL) and not bool(_effects().call("grant_spirit"))
		and _player.health.current == 0 and _player.abilities.magic_damage(100.0) == 120,
		"Death clears the run magic bonus and rejects all new effects")


func _swift_winds() -> void:
	_build(BRAM)
	_player.initialize_run_bonuses(0, 1.0, 1.2)
	_player.abilities.apply_upgrade(&"swift_steps")
	_player.abilities.apply_upgrade(&"iron_guard")
	var guarded_damage := _player.abilities.damage_after_guard(100)
	var base_speed := _player.definition.move_speed * 1.2
	var speed_with_steps := _player.effective_move_speed()
	_check(_apply(WINDS) and is_equal_approx(_player.effective_move_speed(), speed_with_steps + base_speed * 0.10),
		"Swift Winds adds ten percent alongside Swift Steps using the permanent speed baseline")
	_check(guarded_damage < 100 and _player.abilities.damage_after_guard(100) == guarded_damage,
		"A movement blessing leaves the existing guard calculation intact")
	await _ticks(600)
	var remaining := float(_effects().get("swift_remaining"))
	_check(absf(remaining - 25.0) < 0.05, "Swift Winds uses actual physics time")
	paused = true
	await _ticks(90)
	_check(is_equal_approx(float(_effects().get("swift_remaining")), remaining), "Pause holds the Swift Winds timer")
	paused = false
	_check(_apply(WINDS) and is_equal_approx(float(_effects().get("swift_remaining")), 35.0)
		and is_equal_approx(_player.effective_move_speed(), speed_with_steps + base_speed * 0.10),
		"Swift Winds refreshes to thirty-five seconds at the same speed")
	await _ticks(2102)
	_check(is_equal_approx(_player.effective_move_speed(), speed_with_steps) and _effects().get("swift_remaining") == 0.0,
		"After thirty-five active seconds speed returns to its previous value")


func _wandering_spirit() -> void:
	_build(LUMI)
	var healing_sprite := _player.abilities.effect_for(&"healing_sprite")
	var gem := _spawn_gem(Vector2(117, 0))
	var collected: Array[int] = []
	gem.connect("collected", func(amount: int) -> void: collected.append(amount))
	await _ticks(6)
	_check(is_equal_approx(gem.position.x, 117.0), "An ordinary gem outside the base range waits for the hero")
	var applied := bool(_effects().call("grant_spirit"))
	_check(applied and is_equal_approx(float(_effects().get("attraction_multiplier")), 1.35),
		"The spirit grows the attraction radius by 35 percent")
	await _ticks(40)
	_check(collected == [8], "One existing XP gem enters the enlarged radius and grants its original value once")
	var fresh_gem := _spawn_gem(Vector2(116, 0))
	await _ticks(4)
	_check(fresh_gem.position.x < 116.0, "New gems inherit the active spirit range")
	_check(is_instance_valid(healing_sprite) and _player.abilities.effect_for(&"healing_sprite") == healing_sprite,
		"The event spirit leaves Lumi's existing Healing Sprite in place")
	var remaining := float(_effects().get("spirit_remaining"))
	paused = true
	await _ticks(100)
	_check(is_equal_approx(float(_effects().get("spirit_remaining")), remaining), "Pause holds the spirit timer")
	paused = false
	_check(bool(_effects().call("grant_spirit")) and is_equal_approx(float(_effects().get("spirit_remaining")), 30.0)
		and is_equal_approx(float(_effects().get("attraction_multiplier")), 1.35)
		and _player.find_children("RunEventEffects", "Node2D", false, false).size() == 1,
		"Reapplying Spirit's Gift refreshes its duration and keeps one radius multiplier")
	_player.health.damage(10)
	await _ticks(722)
	_check(_player.health.current == _player.health.maximum - 6 and float(_effects().get("spirit_remaining")) > 0.0,
		"Healing Sprite still heals while the attraction effect is active")
	await _ticks(1080)
	_check(_effects().get("spirit_remaining") == 0.0 and _effects().get("attraction_multiplier") == 1.0,
		"After thirty active seconds the spirit and its attraction modifier expire")
	var late_gem := _spawn_gem(Vector2(117, 0))
	await _ticks(6)
	_check(is_equal_approx(late_gem.position.x, 117.0), "Expired attraction leaves a distant gem stationary")
	_effects().call("grant_spirit")
	_apply(WINDS)
	_player.stop_run()
	_check(_effects().get("spirit_remaining") == 0.0 and _effects().get("swift_remaining") == 0.0,
		"Terminal cleanup removes both timed effects immediately")


func _build(id: StringName) -> void:
	if is_instance_valid(_world):
		_world.free()
	_world = Node2D.new()
	root.add_child(_world)
	_player = PLAYER.instantiate() as Player
	_player.configure_run(Roster.new().find(id))
	_world.add_child(_player)
	_player.abilities.projectile_parent = _world
	_player.basic_attack.set("projectile_parent", _world)


func _spawn_gem(at: Vector2) -> Area2D:
	var gem := XP_GEM.instantiate() as Area2D
	gem.position = at
	gem.call("setup", _player, 8)
	_world.add_child(gem)
	return gem


func _effects() -> Node:
	return _player.get_node("RunEventEffects")


func _offered(id: StringName) -> bool:
	for card: Dictionary in _effects().call("blessing_cards"):
		if card.get("id") == id:
			return true
	return false


func _apply(id: StringName) -> bool:
	return bool(_effects().call("apply_blessing", id))


func _ticks(count: int) -> void:
	for index in count:
		await physics_frame


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(label)
	return condition
