extends SceneTree

const Boss = preload("res://features/bosses/prismheart_guardian.gd")
const BossScene = preload("res://features/bosses/prismheart_guardian.tscn")
const CharacterDefinition = preload("res://data/definitions/character_definition.gd")
const HARD = preload("res://data/progression/hard.tres")
const Player = preload("res://features/player/player.gd")
const PlayerScene = preload("res://features/player/player.tscn")
const COMBAT_TARGETS := &"combat_enemies"
const HOSTILE_PROJECTILES := &"enemy_projectiles"
const ARENA := Rect2(-270.0, -480.0, 540.0, 960.0)

var _world: Node2D
var _boss: Boss
var _player: Player
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_intro_and_phase()
	await _test_crystal_lance()
	await _test_shardfall()
	await _test_resonance()
	_world.free()
	print("Prismheart guardian smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _test_intro_and_phase() -> void:
	_build_world(Vector2(176, 0))
	var maximum := _boss.health.maximum
	await _ticks(150)
	_check(maximum >= 650 and maximum <= 700 and not _boss.is_in_group(COMBAT_TARGETS)
		and _boss.collision_layer == 0 and _player.health.current == 100,
		"Prismheart stays harmless and untargetable during its introduction")
	var phases: Array[int] = []
	var victories: Array[int] = []
	_boss.phase_changed.connect(func(phase: int) -> void: phases.append(phase))
	_boss.defeated.connect(func() -> void: victories.append(1))
	_boss.start(_player)
	_boss.start(_player)
	_check(_boss.is_in_group(COMBAT_TARGETS) and _boss.collision_layer == 4,
		"The shared encounter activates the authored boss once")
	_boss.apply_slow(0.2, 1.0)
	_check(is_equal_approx(_boss.effective_move_speed(), 36.0),
		"Prismheart uses the shared Frost slow and authored 45 speed")
	var to_half := maximum - floori(maximum * 0.5)
	_boss.health.damage(to_half - 1)
	_check(_boss.phase == 1, "Prismheart stays in phase one above half health")
	_boss.health.damage(1)
	_check(_boss.phase == 2 and _boss.attack_state == Boss.State.TRANSFORM and phases == [2],
		"The first hit at or below half health transforms Prismheart once")
	paused = true
	await _ticks(100)
	_check(_boss.attack_state == Boss.State.TRANSFORM and _player.health.current == 100,
		"Pause freezes the crystal transformation and damage")
	paused = false
	_boss.health.heal(10)
	_boss.health.damage(12)
	_check(phases == [2], "Healing and crossing the threshold again does not repeat the transformation")
	_boss.health.damage(2000)
	_boss.health.damage(2000)
	_check(not _boss.is_in_group(COMBAT_TARGETS) and _boss.collision_layer == 0 and victories.is_empty(),
		"Lethal damage immediately disables combat before the defeat animation")
	await _ticks(50)
	_check(victories == [1] and not is_instance_valid(_boss),
		"The shared defeat signal emits once and removes Prismheart")


func _test_crystal_lance() -> void:
	_build_world(Vector2(164, 0))
	_add_wall(Vector2(225, 0), Vector2(20, 650))
	_boss.start(_player)
	var warned := await _until(Boss.State.LANCE_WARNING)
	_check(warned and _player.health.current == 100,
		"Crystal Lance gives a warning before firing")
	var end := _boss._origin + _boss._lance_direction * _boss._lance_distance
	_check(end.x < 205.0 and end.x >= 199.0,
		"The marked Lance lane stops a projectile radius before the wall")
	var direction := _boss._lance_direction
	var warning := _boss._remaining
	paused = true
	await _ticks(75)
	_check(_boss.attack_state == Boss.State.LANCE_WARNING and _boss._remaining == warning
		and get_nodes_in_group(HOSTILE_PROJECTILES).is_empty(),
		"Pause freezes the warning and prevents a projectile from spawning")
	paused = false
	_player.move_direction = Vector2.DOWN
	await _ticks(46)
	_player.move_direction = Vector2.ZERO
	var recovered := await _until(Boss.State.RECOVERY)
	_check(recovered and _boss._lance_direction == direction and _player.health.current == 100,
		"Normal movement off the marked lane dodges the locked Lance")

	for path in ["lumi", "bram"]:
		var character := load("res://data/characters/%s.tres" % path) as CharacterDefinition
		_build_world(Vector2(184, 0), 1.0, 1.0, character)
		_boss.start(_player)
		warned = await _until(Boss.State.LANCE_WARNING)
		var maximum := _player.health.maximum
		_player.move_direction = Vector2.DOWN
		await _ticks(49)
		_player.move_direction = Vector2.ZERO
		recovered = await _until(Boss.State.RECOVERY)
		_check(warned and recovered and _player.health.current == maximum,
			"%s can dodge the visible Lance from its warning at base movement speed" % path)

	_build_world(Vector2(164, 0), HARD.boss_hp_multiplier, HARD.boss_damage_multiplier)
	_boss.start(_player)
	_check(_boss.health.maximum == 844, "Hard health scales Prismheart exactly once")
	recovered = await _until(Boss.State.RECOVERY)
	await _ticks(12)
	_check(recovered and _player.health.current == 83,
		"A Hard Crystal Lance hits once for the scaled value of 17")

	_build_world(Vector2(192, 0))
	_boss.start(_player)
	var fired := await _until(Boss.State.LANCE_FLIGHT)
	_check(fired and get_nodes_in_group(HOSTILE_PROJECTILES).size() == 1,
		"Crystal Lance fires through the shared hostile-projectile path")
	_enter_phase_two()
	await _ticks(55)
	_check(get_nodes_in_group(HOSTILE_PROJECTILES).is_empty() and _player.health.current == 100,
		"The phase transition cancels a flying Lance before it hits the player")


func _test_shardfall() -> void:
	_build_world(Vector2(226, -430))
	_boss.start(_player)
	_boss._next_attack = 1
	var warned := await _until(Boss.State.SHARDFALL_WARNING)
	_check(warned and _player.health.current == 100 and _boss._shard_points.size() == 3,
		"Shardfall marks three separated impact sites near the arena corner")
	var all_valid := true
	var radius := _boss._config.shard_radius
	for index in range(_boss._shard_points.size()):
		var point := _boss._shard_points[index]
		all_valid = all_valid and ARENA.grow(-radius).has_point(point)
		for previous in range(index):
			all_valid = all_valid and point.distance_to(_boss._shard_points[previous]) > 2.0 * radius
	_check(all_valid, "Shardfall circles stay in bounds and provide space between impacts")
	var resolved := await _until(Boss.State.RECOVERY)
	_player._invulnerability_remaining = 0.0
	await _ticks(18)
	_check(resolved and _player.health.current == 88, "Staying in a Shardfall circle deals exactly 12 damage once")

	_build_world(Vector2(155, 0))
	_boss.start(_player)
	_boss._next_attack = 1
	await _until(Boss.State.SHARDFALL_WARNING)
	_player.move_direction = Vector2(1, -1).normalized()
	await _ticks(44)
	_player.move_direction = Vector2.ZERO
	resolved = await _until(Boss.State.RECOVERY)
	_check(resolved and _player.health.current == 100, "Walking out of a marked Shardfall circle avoids damage")

	for path in ["lumi", "bram"]:
		var character := load("res://data/characters/%s.tres" % path) as CharacterDefinition
		_build_world(Vector2(155, 0), 1.0, 1.0, character)
		_boss.start(_player)
		_boss._next_attack = 1
		warned = await _until(Boss.State.SHARDFALL_WARNING)
		var maximum := _player.health.maximum
		_player.move_direction = Vector2(1, -1).normalized()
		await _ticks(48)
		_player.move_direction = Vector2.ZERO
		resolved = await _until(Boss.State.RECOVERY)
		_check(warned and resolved and _player.health.current == maximum,
			"%s can clear every Shardfall disk from its warning at base movement speed" % path)


func _test_resonance() -> void:
	for path in ["grove_keeper", "lumi", "bram"]:
		var character := load("res://data/characters/%s.tres" % path) as CharacterDefinition
		_build_world(Vector2(228, 200), 1.0, 1.0, character)
		var maximum := _player.health.maximum
		_boss.start(_player)
		_enter_phase_two()
		var warned := await _until(Boss.State.RESONANCE_WARNING)
		var start := _player.global_position
		var distance := start.distance_to(_boss._origin)
		var safe_point := _boss._origin + Vector2.from_angle(_boss._gap_angle) * distance
		_player.move_direction = start.direction_to(safe_point)
		for frame in range(115):
			if _player.global_position.distance_to(safe_point) < 6.0:
				break
			await physics_frame
		_player.move_direction = Vector2.ZERO
		var resolved := await _until(Boss.State.RECOVERY)
		var bearing := _boss._origin.angle_to_point(_player.global_position)
		var in_gap := absf(angle_difference(bearing, _boss._gap_angle)) <= _boss._gap_half_angle()
		_check(warned and resolved and in_gap and _player.health.current == maximum,
			"%s reaches the displayed Resonance gap at base speed and takes no damage" % path)

	_build_world(Vector2(201, 0))
	_boss.start(_player)
	_enter_phase_two()
	await _until(Boss.State.RESONANCE_WARNING)
	var bearing := _boss._gap_angle + PI * 0.7
	_player.global_position = _boss._origin + Vector2.from_angle(bearing) * 195.0
	var waving := await _until(Boss.State.RESONANCE_WAVE)
	await _ticks(10)
	var radius := _boss._wave_radius
	paused = true
	await _ticks(55)
	_check(waving and _boss._wave_radius == radius and _player.health.current == 100,
		"Pause freezes the expanding ring before it reaches the player")
	paused = false
	await _ticks(42)
	_check(_player.health.current == 84 and _boss._wave_hit, "The marked danger sector deals 16 damage")
	_player._invulnerability_remaining = 0.0
	_player.global_position = _boss._origin + Vector2.from_angle(bearing) * (_boss._wave_radius + 10.0)
	await _ticks(10)
	_check(_player.health.current == 84, "Crossing the same expanding ring again cannot repeat its damage")
	await _until(Boss.State.RECOVERY)
	var second_warning := await _until(Boss.State.RESONANCE_WARNING, 720)
	_check(second_warning and _boss._next_attack == 4,
		"A second Resonance cast follows separate Lance and Shardfall recovery windows")
	await _until(Boss.State.RESONANCE_WAVE)
	_player._invulnerability_remaining = 0.0
	_player.global_position = _boss._origin + Vector2.from_angle(_boss._gap_angle + PI) * 85.0
	var before_defeat := _player.health.current
	_boss.health.damage(2000)
	await _ticks(35)
	_check(not is_instance_valid(_boss) and _player.health.current == before_defeat,
		"Defeating Prismheart during an expanding ring clears its damage immediately")


func _build_world(player_position: Vector2, hp_scale: float = 1.0, damage_scale: float = 1.0,
		character: CharacterDefinition = null) -> void:
	if is_instance_valid(_world):
		_world.free()
	_world = Node2D.new()
	root.add_child(_world)
	_player = PlayerScene.instantiate() as Player
	_player.position = player_position
	if character != null:
		_player.configure_run(character)
	_world.add_child(_player)
	_player.basic_attack.set_physics_process(false)
	_boss = BossScene.instantiate() as Boss
	_boss.configure_arena(ARENA)
	_boss.configure_difficulty(hp_scale, damage_scale)
	_world.add_child(_boss)


func _add_wall(center: Vector2, dimensions: Vector2) -> void:
	var wall := StaticBody2D.new()
	wall.position = center
	wall.collision_layer = 1
	wall.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = dimensions
	var collider := CollisionShape2D.new()
	collider.shape = shape
	wall.add_child(collider)
	_world.add_child(wall)


func _enter_phase_two() -> void:
	_boss.health.damage(_boss.health.maximum - floori(_boss.health.maximum * 0.5))


func _until(state: Boss.State, timeout: int = 250) -> bool:
	for frame in range(timeout):
		if not is_instance_valid(_boss):
			return false
		if _boss.attack_state == state:
			return true
		await physics_frame
	return false


func _ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("Prismheart check failed: " + label)
